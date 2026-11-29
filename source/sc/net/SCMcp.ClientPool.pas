/// <summary>외부 MCP 서버 호출 풀 — TSCMcpRegistry 의 서버 정의를 사용해
/// MCP(JSON-RPC 2.0 over Streamable HTTP) 호출. tools/list 결과 메모리 캐싱 (24h TTL).
/// 인증 헤더 자동 주입 (Bearer/Basic/Custom).
/// 전송은 공용 [[SCHttp.Mcp]] 의 TSCMcpClient 를 재사용한다 (SSE 응답 파싱·페이지네이션 포함).
/// 설계: docs/design/feature/core-mcp-agent.md.</summary>
unit SCMcp.ClientPool;

interface

{$REGION 'uses'}
uses
  System.SyncObjs,
  System.Generics.Collections,
  SCJson,
  SCMcp.Registry;
{$ENDREGION}

type
  /// <summary>도구 메타데이터 (tools/list 결과 단일 항목).</summary>
  TSCMcpToolDescriptor = record
    ServerId: string;
    Name: string;
    Description: string;
    InputSchemaJson: string;
  end;

  /// <summary>외부 MCP 서버 호출 결과.</summary>
  TSCMcpCallResult = record
    Success: Boolean;
    Text: string;          { 성공 시 결과 텍스트 (content[0].text) }
    ErrorMessage: string;  { 실패 시 메시지 }
    HttpStatus: Integer;
  end;

  /// <summary>외부 MCP 서버 호출 풀 + 캐시. 싱글톤.</summary>
  TSCMcpClientPool = class
  strict private
    class var FInstance: TSCMcpClientPool;

    class constructor Create;
    class destructor Destroy;
  private
    type
      TCacheEntry = record
        Tools: TArray<TSCMcpToolDescriptor>;
        FetchedAt: TDateTime;
      end;
    var
      FCache: TDictionary<string, TCacheEntry>;
      FCacheTtlSec: Integer;
      FLock: TCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>프로세스 전역 싱글톤 풀. 클래스 생성자에서 만들고 클래스 소멸자에서 해제한다.</summary>
    class property Instance: TSCMcpClientPool read FInstance;

    /// <summary>특정 서버의 도구 호출. 인증 헤더 자동 주입.</summary>
    function  CallTool(const AServerId, AToolName: string; AArgs: TJsonObject): TSCMcpCallResult;
    /// <summary>캐시 강제 무효화 (서버 등록/제거 후).</summary>
    procedure InvalidateCache(const AServerId: string = '');
    /// <summary>등록된 서버 id 의 도구 목록 조회 (캐시 우선).
    /// AForce = True 면 캐시 무시하고 재조회.</summary>
    function  ListTools(const AServerId: string; AForce: Boolean = False): TArray<TSCMcpToolDescriptor>;
    /// <summary>모든 활성 서버 + 로컬 자동 도구 통합 (호출자가 로컬을 별도 추가).
    /// 로컬은 ServerId='local' 또는 빈 문자열로 prefix 가 없음.
    /// 외부 서버는 ServerId.ToolName 형태로 상위에서 prefix 가능.</summary>
    function  ListAllTools: TArray<TSCMcpToolDescriptor>;

    /// <summary>캐시 TTL (초). 기본 86400 (24h).</summary>
    property CacheTtlSec: Integer read FCacheTtlSec write FCacheTtlSec;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.DateUtils,
  SCBase64,
  SCHttp.Mcp,
  SCLog;
{$ENDREGION}

{ 서버 정의의 인증 설정을 MCP 클라이언트에 적용 (Bearer/Basic/Custom 헤더). }
procedure ApplyAuth(const AClient: TSCMcpClient; const AInfo: TSCMcpServerInfo);
begin
  case AInfo.Auth.Kind of
  akBearer:
    if AInfo.Auth.Token <> '' then
    begin
      AClient.AccessToken := AInfo.Auth.Token;
    end;
  akBasic:
    if AInfo.Auth.Username <> '' then
    begin
      var LCreds := AInfo.Auth.Username + ':' + AInfo.Auth.Token;
      var LB64 := TBase64.Encode(TEncoding.UTF8.GetBytes(LCreds));
      AClient.SetAuthHeader('Authorization', 'Basic ' + LB64);
    end;
  akCustomHeader:
    if AInfo.Auth.HeaderName <> '' then
    begin
      AClient.SetAuthHeader(AInfo.Auth.HeaderName, AInfo.Auth.HeaderValue);
    end;
  end;
end;

{ TSCMcpClientPool }

class constructor TSCMcpClientPool.Create;
begin
  FInstance := TSCMcpClientPool.Create;
end;

class destructor TSCMcpClientPool.Destroy;
begin
  FreeAndNil(FInstance);
end;

constructor TSCMcpClientPool.Create;
begin
  inherited;

  FCache := TDictionary<string, TCacheEntry>.Create;
  FLock := TCriticalSection.Create;
  FCacheTtlSec := 86400; { 24h }
end;

destructor TSCMcpClientPool.Destroy;
begin
  FCache.Free;
  FLock.Free;

  inherited;
end;

function TSCMcpClientPool.ListTools(const AServerId: string; AForce: Boolean): TArray<TSCMcpToolDescriptor>;
begin
  Result := nil;

  var LInfo := TSCMcpRegistry.Instance.GetServer(AServerId);
  if LInfo.Id = '' then
  begin
    Exit;
  end;

  if not LInfo.Enabled then
  begin
    Exit;
  end;

  { 캐시 조회 }
  if not AForce then
  begin
    FLock.Enter;
    try
      var LEntry: TCacheEntry;
      if FCache.TryGetValue(AServerId, LEntry) then
      begin
        if SecondsBetween(Now, LEntry.FetchedAt) < FCacheTtlSec then
        begin
          Exit(LEntry.Tools);
        end;
      end;
    finally
      FLock.Leave;
    end;
  end;

  { 원격 조회 — tools/list (공용 TSCMcpClient 전송 재사용) }
  var LToolsArr: TJsonArray;
  var LClient := TSCMcpClient.Create(LInfo.Url);
  try
    ApplyAuth(LClient, LInfo);
    try
      LToolsArr := LClient.ListTools;
    except
      on E: Exception do
      begin
        TSCLog.Instance.Warn(Format('MCP %s tools/list failed: %s',
          [AServerId, E.Message]), 'MCP');
        Exit;
      end;
    end;
  finally
    LClient.Free;
  end;

  try
    SetLength(Result, LToolsArr.Count);
    for var I := 0 to LToolsArr.Count - 1 do
    begin
      var LTool := LToolsArr.O[I];
      Result[I].ServerId := AServerId;
      Result[I].Name := LTool.S['name'];
      Result[I].Description := LTool.S['description'];
      if not LTool.IsNull('inputSchema') then
      begin
        Result[I].InputSchemaJson := LTool.O['inputSchema'].ToJSON;
      end
      else
      begin
        Result[I].InputSchemaJson := '{}';
      end;
    end;

    { 필터 적용 }
    var LFiltered: TArray<TSCMcpToolDescriptor>;
    SetLength(LFiltered, 0);
    for var T in Result do
    begin
      if TSCMcpRegistry.Instance.IsToolAllowed(LInfo, T.Name) then
      begin
        LFiltered := LFiltered + [T];
      end;
    end;

    Result := LFiltered;

    { 캐시 갱신 }
    var LNew: TCacheEntry;
    LNew.Tools := Result;
    LNew.FetchedAt := Now;
    FLock.Enter;
    try
      FCache.AddOrSetValue(AServerId, LNew);
    finally
      FLock.Leave;
    end;
  finally
    LToolsArr.Free;
  end;
end;

function TSCMcpClientPool.ListAllTools: TArray<TSCMcpToolDescriptor>;
begin
  var LAll: TArray<TSCMcpToolDescriptor>;
  SetLength(LAll, 0);
  var LServers := TSCMcpRegistry.Instance.ListServers;
  for var S in LServers do
  begin
    if not S.Enabled then
    begin
      Continue;
    end;

    var LTools := ListTools(S.Id);
    LAll := LAll + LTools;
  end;

  Result := LAll;
end;

function TSCMcpClientPool.CallTool(const AServerId, AToolName: string; AArgs: TJsonObject): TSCMcpCallResult;
begin
  Result := Default(TSCMcpCallResult);

  var LInfo := TSCMcpRegistry.Instance.GetServer(AServerId);
  if LInfo.Id = '' then
  begin
    Result.ErrorMessage := 'Unknown server: ' + AServerId;
    Exit;
  end;

  if not LInfo.Enabled then
  begin
    Result.ErrorMessage := 'Server disabled: ' + AServerId;
    Exit;
  end;

  if not TSCMcpRegistry.Instance.IsToolAllowed(LInfo, AToolName) then
  begin
    Result.ErrorMessage := 'Tool not allowed by filter: ' + AToolName;
    Exit;
  end;

  var LResult: TJsonObject;
  var LClient := TSCMcpClient.Create(LInfo.Url);
  try
    ApplyAuth(LClient, LInfo);
    try
      { base CallTool 은 AArgs 소유권을 인수하므로 Clone 전달 (호출자 AArgs 보존) }
      if AArgs <> nil then
      begin
        LResult := LClient.CallTool(AToolName, AArgs.Clone as TJsonObject);
      end
      else
      begin
        LResult := LClient.CallTool(AToolName, nil);
      end;
    except
      on E: Exception do
      begin
        Result.Success := False;
        Result.ErrorMessage := E.Message;
        Exit;
      end;
    end;
  finally
    LClient.Free;
  end;

  try
    Result.Success := True;
    // MCP 표준: result.content = [{type, text}]
    if (not LResult.IsNull('content')) and (LResult.A['content'].Count > 0) then
    begin
      Result.Text := LResult.A['content'].O[0].S['text'];
    end
    else
    begin
      Result.Text := LResult.ToJSON;
    end;
  finally
    LResult.Free;
  end;
end;

procedure TSCMcpClientPool.InvalidateCache(const AServerId: string);
begin
  FLock.Enter;
  try
    if AServerId = '' then
    begin
      FCache.Clear;
    end
    else
    begin
      FCache.Remove(AServerId);
    end;
  finally
    FLock.Leave;
  end;
end;

end.
