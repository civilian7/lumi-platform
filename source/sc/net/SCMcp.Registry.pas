/// <summary>외부 MCP 서버 레지스트리 — config/mcp-servers.json 영속화.
/// 각 서버: id, URL, 인증(Bearer 토큰 DPAPI 암호화), 도구 필터, 확인 필요 도구.
/// 설계: docs/design/feature/core-mcp-agent.md 참조.</summary>
unit SCMcp.Registry;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections;

type
  /// <summary>MCP 서버 인증 방식.</summary>
  TSCMcpAuthKind = (
    akNone,
    akBearer,
    akBasic,
    akCustomHeader
  );

  /// <summary>MCP 서버 인증 정보. Kind 에 따라 Token·Username·Header 필드 중 쓰는 것이 다르다.</summary>
  TSCMcpServerAuth = record
    Kind: TSCMcpAuthKind;
    Token: string;       { Bearer / Basic password }
    Username: string;    { Basic 사용자명 }
    HeaderName: string;  { CustomHeader 이름 }
    HeaderValue: string; { CustomHeader 값 }
  end;

  /// <summary>도구 필터 방식. tfmAll 은 전부 허용, tfmAllow·tfmDeny 는 FilterNames 목록 기준.</summary>
  TSCMcpToolFilterMode = (tfmAll, tfmAllow, tfmDeny);

  /// <summary>등록된 MCP 서버 한 개의 설정.</summary>
  TSCMcpServerInfo = record
    Id: string;
    DisplayName: string;
    Url: string;
    Enabled: Boolean;
    Auth: TSCMcpServerAuth;
    FilterMode: TSCMcpToolFilterMode;
    FilterNames: TArray<string>;     { allow/deny 리스트 }
    ConfirmTools: TArray<string>;     { 호출 전 사용자 확인 필요 }
  end;

  /// <summary>MCP 서버 등록 목록. 여러 스레드에서 접근할 수 있어 내부에서 잠근다.</summary>
  TSCMcpRegistry = class
  strict private
    class var FInstance: TSCMcpRegistry;
    class constructor Create;
    class destructor Destroy;
  private
    FFilePath: string;
    FServers: TList<TSCMcpServerInfo>;
    FLoaded: Boolean;
    FLock: TCriticalSection;   // FServers 동시 접근 보호(워커 GetServer/ListServers vs UI SaveServer)

    procedure EnsureLoaded;
    procedure DoLoad;
    procedure DoSave;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>프로세스 전체에서 쓰는 단일 인스턴스(클래스 생성자에서 만들고 클래스 소멸자에서 해제한다).</summary>
    class property Instance: TSCMcpRegistry read FInstance;

    /// <summary>id 로 서버 정보 조회. 없으면 Result.Id = ''.</summary>
    function  GetServer(const AId: string): TSCMcpServerInfo;
    /// <summary>특정 도구가 필터를 통과하는지 검사 (allow/deny/all).</summary>
    function  IsToolAllowed(const AInfo: TSCMcpServerInfo; const AToolName: string): Boolean;
    /// <summary>등록된 서버 목록 (복사본). 수정은 SaveServer/RemoveServer 사용.</summary>
    function  ListServers: TArray<TSCMcpServerInfo>;
    /// <summary>특정 도구가 호출 전 확인이 필요한지.</summary>
    function  NeedsConfirm(const AInfo: TSCMcpServerInfo; const AToolName: string): Boolean;
    /// <summary>디스크에서 강제 재로드 (외부 편집 후).</summary>
    procedure Reload;
    /// <summary>서버 제거.</summary>
    procedure RemoveServer(const AId: string);
    /// <summary>서버 추가 또는 갱신 (id 일치하면 갱신). 토큰은 자동 DPAPI 암호화.</summary>
    procedure SaveServer(const AInfo: TSCMcpServerInfo);
  end;

implementation

uses
  System.IOUtils,
  SCCrypt,
  SCGlobal,
  SCJson;

const
  AUTH_KIND_NAMES: array [TSCMcpAuthKind] of string = (
    'none', 'bearer', 'basic', 'header');
  FILTER_MODE_NAMES: array [TSCMcpToolFilterMode] of string = (
    'all', 'allow', 'deny');

function ParseAuthKind(const AStr: string): TSCMcpAuthKind;
begin
  for var i := Low(TSCMcpAuthKind) to High(TSCMcpAuthKind) do
    if SameText(AUTH_KIND_NAMES[i], AStr) then
      Exit(i);

  Result := akNone;
end;

function ParseFilterMode(const AStr: string): TSCMcpToolFilterMode;
begin
  for var M := Low(TSCMcpToolFilterMode) to High(TSCMcpToolFilterMode) do
    if SameText(FILTER_MODE_NAMES[M], AStr) then
      Exit(M);

  Result := tfmAll;
end;

{ TSCMcpRegistry }

class constructor TSCMcpRegistry.Create;
begin
  FInstance := TSCMcpRegistry.Create;
end;

class destructor TSCMcpRegistry.Destroy;
begin
  FreeAndNil(FInstance);
end;

constructor TSCMcpRegistry.Create;
begin
  inherited;

  FLock := TCriticalSection.Create;
  FServers := TList<TSCMcpServerInfo>.Create;
  FFilePath := TSCGlobal.GetFullPath('config', 'mcp-servers.json');
  FLoaded := False;
end;

destructor TSCMcpRegistry.Destroy;
begin
  FServers.Free;
  FLock.Free;
  inherited;
end;

procedure TSCMcpRegistry.EnsureLoaded;
begin
  if not FLoaded then
    DoLoad;
end;

procedure TSCMcpRegistry.DoLoad;
var
  LRoot: TJsonObject;
  LArr: TJsonArray;
  LObj, LAuth, LFilter: TJsonObject;
  LInfo: TSCMcpServerInfo;
begin
  FServers.Clear;
  FLoaded := True;

  if not TFile.Exists(FFilePath) then
    Exit;

  try
    var LBase := TJsonBaseObject.Parse(TFile.ReadAllText(FFilePath, TEncoding.UTF8));
    if not (LBase is TJsonObject) then
    begin
      { 루트가 객체가 아니면(배열 등) 'as' 하드캐스트가 EInvalidCast + 파싱 객체 누수 — 정리 후 종료. }
      LBase.Free;
      Exit;
    end;

    LRoot := TJsonObject(LBase);
  except
    Exit;
  end;

  try
    if LRoot.IsNull('servers') then
    begin
      Exit;
    end;

    LArr := LRoot.A['servers'];
    for var I := 0 to LArr.Count - 1 do
    begin
      LObj := LArr.O[I];
      LInfo := Default(TSCMcpServerInfo);
      LInfo.Id := LObj.S['id'];
      LInfo.DisplayName := LObj.S['displayName'];
      LInfo.Url := LObj.S['url'];
      LInfo.Enabled := LObj.B['enabled'];

      if not LObj.IsNull('auth') then
      begin
        LAuth := LObj.O['auth'];
        LInfo.Auth.Kind := ParseAuthKind(LAuth.S['type']);
        if LAuth.S['token'] <> '' then
          LInfo.Auth.Token := TSCCrypt.DecryptAPIKey(LAuth.S['token']);
        LInfo.Auth.Username := LAuth.S['username'];
        LInfo.Auth.HeaderName := LAuth.S['headerName'];
        LInfo.Auth.HeaderValue := LAuth.S['headerValue'];
      end;

      if not LObj.IsNull('toolFilter') then
      begin
        LFilter := LObj.O['toolFilter'];
        LInfo.FilterMode := ParseFilterMode(LFilter.S['mode']);
        if not LFilter.IsNull('names') then
        begin
          var LNames := LFilter.A['names'];
          SetLength(LInfo.FilterNames, LNames.Count);
          for var J := 0 to LNames.Count - 1 do
            LInfo.FilterNames[J] := LNames.S[J];
        end;
      end;

      if not LObj.IsNull('confirmTools') then
      begin
        var LCt := LObj.A['confirmTools'];
        SetLength(LInfo.ConfirmTools, LCt.Count);
        for var J := 0 to LCt.Count - 1 do
          LInfo.ConfirmTools[J] := LCt.S[J];
      end;

      FServers.Add(LInfo);
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TSCMcpRegistry.DoSave;
var
  LRoot: TJsonObject;
  LArr: TJsonArray;
  LObj, LAuth, LFilter: TJsonObject;
  LDir: string;
begin
  LRoot := TJsonObject.Create;
  try
    LArr := LRoot.A['servers'];
    for var LInfo in FServers do
    begin
      LObj := LArr.AddObject;
      LObj.S['id'] := LInfo.Id;
      LObj.S['displayName'] := LInfo.DisplayName;
      LObj.S['url'] := LInfo.Url;
      LObj.B['enabled'] := LInfo.Enabled;

      LAuth := LObj.O['auth'];
      LAuth.S['type'] := AUTH_KIND_NAMES[LInfo.Auth.Kind];
      if LInfo.Auth.Token <> '' then
        LAuth.S['token'] := TSCCrypt.EncryptAPIKey(LInfo.Auth.Token);

      if LInfo.Auth.Username <> '' then
        LAuth.S['username'] := LInfo.Auth.Username;

      if LInfo.Auth.HeaderName <> '' then
      begin
        LAuth.S['headerName'] := LInfo.Auth.HeaderName;
        LAuth.S['headerValue'] := LInfo.Auth.HeaderValue;
      end;

      LFilter := LObj.O['toolFilter'];
      LFilter.S['mode'] := FILTER_MODE_NAMES[LInfo.FilterMode];
      var LNames := LFilter.A['names'];
      for var N in LInfo.FilterNames do
        LNames.Add(N);

      var LCt := LObj.A['confirmTools'];
      for var C in LInfo.ConfirmTools do
        LCt.Add(C);
    end;

    LDir := TPath.GetDirectoryName(FFilePath);
    if not TDirectory.Exists(LDir) then
      TDirectory.CreateDirectory(LDir);
    TFile.WriteAllText(FFilePath, LRoot.ToJSON(False), TEncoding.UTF8);
  finally
    LRoot.Free;
  end;
end;

function TSCMcpRegistry.ListServers: TArray<TSCMcpServerInfo>;
begin
  FLock.Enter;
  try
    EnsureLoaded;
    Result := FServers.ToArray;
  finally
    FLock.Leave;
  end;
end;

function TSCMcpRegistry.GetServer(const AId: string): TSCMcpServerInfo;
begin
  FLock.Enter;
  try
    EnsureLoaded;
    for var LInfo in FServers do
      if SameText(LInfo.Id, AId) then
        Exit(LInfo);

    Result := Default(TSCMcpServerInfo);
  finally
    FLock.Leave;
  end;
end;

procedure TSCMcpRegistry.SaveServer(const AInfo: TSCMcpServerInfo);
var
  LIdx: Integer;
begin
  if AInfo.Id = '' then
    raise Exception.Create('TSCMcpRegistry.SaveServer: Id is required');

  FLock.Enter;
  try
    EnsureLoaded;

    LIdx := -1;
    for var I := 0 to FServers.Count - 1 do
      if SameText(FServers[I].Id, AInfo.Id) then
      begin
        LIdx := I;
        Break;
      end;

    if LIdx >= 0 then
      FServers[LIdx] := AInfo
    else
      FServers.Add(AInfo);

    DoSave;
  finally
    FLock.Leave;
  end;
end;

procedure TSCMcpRegistry.RemoveServer(const AId: string);
begin
  FLock.Enter;
  try
    EnsureLoaded;
    for var I := FServers.Count - 1 downto 0 do
      if SameText(FServers[I].Id, AId) then
      begin
        FServers.Delete(I);
        DoSave;
        Exit;
      end;
  finally
    FLock.Leave;
  end;
end;

function TSCMcpRegistry.IsToolAllowed(const AInfo: TSCMcpServerInfo; const AToolName: string): Boolean;
begin
  case AInfo.FilterMode of
    tfmAll:
      Result := True;
    tfmAllow:
      begin
        Result := False;
        for var LName in AInfo.FilterNames do
          if SameText(LName, AToolName) then
            Exit(True);
      end;
    tfmDeny:
      begin
        Result := True;
        for var LName in AInfo.FilterNames do
          if SameText(LName, AToolName) then
            Exit(False);
      end;
  else
    Result := True;
  end;
end;

function TSCMcpRegistry.NeedsConfirm(const AInfo: TSCMcpServerInfo; const AToolName: string): Boolean;
begin
  Result := False;
  for var LName in AInfo.ConfirmTools do
    if SameText(LName, AToolName) then
      Exit(True);
end;

procedure TSCMcpRegistry.Reload;
begin
  FLock.Enter;
  try
    FLoaded := False;
    EnsureLoaded;
  finally
    FLock.Leave;
  end;
end;

end.
