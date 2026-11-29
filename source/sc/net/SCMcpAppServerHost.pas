unit SCMcpAppServerHost;

interface

{$REGION 'uses'}
uses
  SCMcp.Protocol,
  SCMcp.Registration,
  SCMcp.Server,
  SCMcp.ToolRegistry;
{$ENDREGION}

resourcestring
  SMcpHostTokenFailed = 'MCP 토큰을 준비하지 못해 서버를 시작하지 않습니다(%s: %s)';
  SMcpHostTokenFailedLog = 'MCP 토큰을 준비하지 못해 서버를 시작하지 않습니다: %s (%s: %s)';
  SMcpHostTokenOff = '토큰을 요구하지 않는 상태(RequireToken = False)에서는 토큰을 새로 만들 수 없습니다.';
  SMcpHostTokenEmpty = '토큰이 비어 있어 서버를 시작하지 않습니다.';
  SMcpHostBadClientId = 'ClientId 는 영문 소문자·숫자·하이픈·밑줄로 1~64자여야 합니다: %s';
  SMcpHostLegacyToken ='설정의 auth_token 이 우선하므로 토큰을 새로 만들 수 없습니다. 그 설정을 지운 뒤 다시 시도하십시오.';

type
  /// <summary>호스트가 도구 하나를 서버에 등록하는 방식을 바꾸는 훅.</summary>
  /// <remarks>
  ///   앱 공통 래퍼(종료 가드·감사 로그·소요시간 기록 등)로 핸들러를 감싼 뒤
  ///   <c>AServer.RegisterTool</c> 을 부르는 자리다. 주의: 훅이 <c>RegisterTool</c> 을 부르지 않으면
  ///   그 도구는 <b>조용히 빠진다</b> — 걸러 낼 의도가 아니라면 반드시 불러야 한다.
  /// </remarks>
  TSCMcpToolRegisterProc = reference to procedure(AServer: TSCMcpServer;
    const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);

  /// <summary>표준적인 MCP 서버 조립(서버 생성 → 설정 로드 → 카탈로그 전체 등록 →
  /// Start/Stop)을 감싼 앱 호스트. 도구는 각 앱이 유닛 initialization 에서
  /// TSCMcpToolCatalog.Add 로 자가등록해두면 이 클래스가 전부 배선한다.</summary>
  /// <remarks>
  ///   리소스·프롬프트 공급자, 로깅, 등록 래퍼(<see cref="OnRegisterTool"/>), RTTI 자동 도구
  ///   (<see cref="AutoToolNamespaces"/>)는 전부 선택이다 — 아무것도 설정하지 않으면 카탈로그
  ///   도구만 그대로 등록한다.
  ///   주의: 도구 등록은 <b>첫 <see cref="Start"/>(또는 <see cref="RegisterTools"/>) 때 한 번</b> 일어난다.
  ///   훅·공급자·네임스페이스는 그 전에 설정해야 한다 — 서버는 시작 후 등록을 거부하고, 등록이
  ///   끝난 뒤 바꾼 훅은 반영되지 않는다.
  /// </remarks>
  TSCMcpAppServerHost = class
  private
    FAllowSystemTools: Boolean;
    FAutoToolNamespaces: TArray<string>;
    FClientId: string;
    FLegacyToken: string;
    FRequireToken: Boolean;
    FServer: TSCMcpServer;
    FSettingsSection: string;
    FSystemAutoToolNamespaces: TArray<string>;
    FToken: string;
    FTokenFile: string;
    FToolsRegistered: Boolean;

    FOnRegisterTool: TSCMcpToolRegisterProc;
    function  EnsureToken: string;
    function  GetActive: Boolean;
    function  GetLoggingEnabled: Boolean;
    function  ResolveTokenFile: string;
    function  GetPort: Integer;
    function  GetPromptProvider: ISCMcpPromptProvider;
    function  GetResourceProvider: ISCMcpResourceProvider;
    function  IsAutoNamespaceExposed(const ANamespace: string): Boolean;
    procedure RegisterAutoTool(const AName, ADescription, ASchemaJson: string);
    function  RegisterAutoTools: Integer;
    procedure RegisterCatalogTools(out ARegistered, ASkipped: Integer);
    procedure SetClientId(const AValue: string);
    procedure SetLoggingEnabled(AValue: Boolean);
    procedure SetPromptProvider(const AValue: ISCMcpPromptProvider);
    procedure SetResourceProvider(const AValue: ISCMcpResourceProvider);
  protected
    /// <summary>도구 하나를 서버에 등록한다. <see cref="OnRegisterTool"/> 이 있으면 그것에 맡기고,
    /// 없으면 <c>TSCMcpServer.RegisterTool</c> 을 그대로 부른다.</summary>
    /// <param name="AName">도구 이름</param>
    /// <param name="ADescription">도구 설명</param>
    /// <param name="ASchemaJson">입력 JSON Schema 문자열</param>
    /// <param name="AHandler">도구 핸들러</param>
    procedure DoRegisterTool(const AName, ADescription, ASchemaJson: string;
      const AHandler: TSCMcpToolHandler); virtual;
  public
    /// <summary>서버를 만들고 설정 섹션에서 포트·인증 토큰을 읽는다. 도구는 아직 등록하지 않는다.</summary>
    /// <param name="AAppName">MCP 클라이언트에 보고되는 서버 이름</param>
    /// <param name="AAppVersion">서버 버전 문자열</param>
    /// <param name="APort">기본 포트</param>
    /// <param name="ASettingsSection">SCSettings 섹션명 — 'port'/'auth_token' 키를 여기서 읽는다.
    /// 'port' 키가 있으면 APort 보다 우선한다. 'auth_token' 이 있으면 그것이 토큰이다(옛 앱 호환). 없으면
    /// 토큰 파일 &lt;config&gt;\mcp\&lt;섹션&gt;.token 을 쓴다.</param>
    /// <param name="AAllowSystemTools">True 면 IsSystem 태그 도구(와 <see cref="SystemAutoToolNamespaces"/>)
    /// 까지 등록. 기본 False — 시스템 도구는 명시 opt-in 없이는 노출하지 않는다.</param>
    constructor Create(const AAppName, AAppVersion: string; APort: Integer;
      const ASettingsSection: string = 'mcp'; AAllowSystemTools: Boolean = False);
    destructor Destroy; override;

    /// <summary>카탈로그 도구와 자동 도구를 서버에 등록한다. 이미 등록했으면 아무 일도 하지 않는다.</summary>
    /// <remarks><see cref="Start"/> 가 처음 불릴 때 자동으로 호출된다. 등록 시점을 앞당기고 싶을 때만
    /// 직접 부른다.</remarks>
    procedure RegisterTools;

    /// <summary>토큰을 새로 만들어 파일을 덮는다. 실행 중이면 멈췄다가 새 토큰으로 다시 켠다.</summary>
    /// <remarks>HTTP 로 등록한 AI 앱(Gemini·Codex·VS Code·Cursor)은 다시 등록해야 한다. 다리(--token-file)는
    ///   요청마다 파일을 읽으므로 그대로 된다. 메인 스레드에서 부른다(Stop 이 동기화 큐를 펌핑한다).</remarks>
    /// <exception cref="ESCMcpError">설정에 옛 auth_token 이 있는 경우 — 그 값이 이기므로 새 토큰은 쓰이지 않는다</exception>
    procedure RegenerateToken;
    /// <summary>AI 앱 하나에 넣을 등록 재료(명령줄 또는 설정 조각)를 만든다.</summary>
    /// <param name="AKind">AI 앱.</param>
    /// <param name="ABridgeExe">다리 exe 전체 경로. 다리를 쓰지 않는 앱이면 빈 글이어도 된다.</param>
    /// <returns>등록 재료. RequireToken 이 False 면 토큰·토큰 파일이 하나도 실리지 않는다.</returns>
    /// <remarks>RequireToken 이 True 면 토큰을 아직 만들지 않았을 때 여기서 만든다(파일이 생긴다).</remarks>
    /// <exception cref="ESCMcpError">토큰을 준비하지 못한 경우</exception>
    function  Registration(AKind: TSCMcpClientKind; const ABridgeExe: string): TSCMcpClientRegistration;

    /// <summary>도구를 등록(최초 1회)하고, RequireToken 이면 토큰을 걸어 서버를 시작한다.</summary>
    /// <remarks>Server.AuthToken 은 여기서 정해진다 — 앱이 직접 쓴 값은 덮인다. 끄려면 RequireToken := False.</remarks>
    /// <exception cref="ESCMcpError">포트 점유 등으로 시작 실패 시, 또는 토큰을 준비하지 못한 경우</exception>
    procedure Start; virtual;

    /// <summary>서버를 정지한다. 실행 중이 아니면 아무 동작도 하지 않는다. 소멸자도 이것을 부른다.</summary>
    procedure Stop; virtual;

    /// <summary>서버가 리스닝 중인지 여부.</summary>
    property Active: Boolean read GetActive;
    /// <summary>생성자에서 받은 시스템 도구 허용 여부.</summary>
    property AllowSystemTools: Boolean read FAllowSystemTools;
    /// <summary>등록 재료에 들어가는 서버 이름. 기본은 앱 이름을 소문자로 하고 영숫자·-·_ 만 남긴 것이며,
    /// 비면(한글 이름 등) 설정 섹션 이름, 그다음 exe 이름, 그래도 비면 'mcp' 다.</summary>
    /// <exception cref="EArgumentException">[a-z0-9_-]+ (1~64자) 가 아닌 값을 대입한 경우</exception>
    property ClientId: string read FClientId write SetClientId;
    /// <summary>RTTI 자동 도구(<c>SCMcp.AutoTools</c>)로 노출할 네임스페이스. 기본 빈 배열 = 자동 도구 없음.</summary>
    /// <remarks>
    ///   비어 있지 않으면 등록 시 <see cref="AllowSystemTools"/> 로 <see cref="SystemAutoToolNamespaces"/>
    ///   를 걸러 <c>SCMcpAutoNamespaces</c> 에 주입하고, <c>TSCMcpAutoTools.BuildToolList</c> 의 도구를
    ///   <see cref="DoRegisterTool"/> 로 등록한다. <c>SCMcpScriptHostGetter</c> 는 앱이 따로 주입한다.
    ///   주의: <c>SCMcpAutoNamespaces</c> 는 <b>프로세스 전역</b>이다 — 호스트 둘이 서로 다른 목록을 주면
    ///   나중에 등록한 쪽이 이긴다.
    /// </remarks>
    property AutoToolNamespaces: TArray<string> read FAutoToolNamespaces write FAutoToolNamespaces;
    /// <summary>MCP logging 능력 광고 여부(<c>TSCMcpServer.LoggingEnabled</c> 위임). 기본 False.</summary>
    property LoggingEnabled: Boolean read GetLoggingEnabled write SetLoggingEnabled;
    /// <summary>현재 포트.</summary>
    property Port: Integer read GetPort;
    /// <summary>프롬프트 공급자(<c>TSCMcpServer.PromptProvider</c> 위임). 기본 nil. Start 전에 설정한다.</summary>
    property PromptProvider: ISCMcpPromptProvider read GetPromptProvider write SetPromptProvider;
    /// <summary>리소스 공급자(<c>TSCMcpServer.ResourceProvider</c> 위임). 기본 nil. Start 전에 설정한다.</summary>
    property ResourceProvider: ISCMcpResourceProvider read GetResourceProvider write SetResourceProvider;
    /// <summary>요청에 Bearer 토큰을 요구하는가. 기본 True(설계 D4 — 꺼야 위험해지게).</summary>
    /// <remarks>Start 때 반영한다. 실행 중에 바꾸면 다음 Start 부터다. 등록 재료를 보여 줄 화면이 없는 앱만
    ///   False 로 두고 그 까닭을 앱 코드에 적는다.</remarks>
    property RequireToken: Boolean read FRequireToken write FRequireToken;
    /// <summary>감싼 서버. 바인드 주소·인증 훅·자동완성 공급자처럼 호스트가 따로 내지 않는 설정에 쓴다.</summary>
    /// <remarks>주의: 여기서 <c>RegisterTool</c> 을 직접 부르면 <see cref="OnRegisterTool"/> 래퍼를 거치지 않는다.</remarks>
    property Server: TSCMcpServer read FServer;
    /// <summary><see cref="AutoToolNamespaces"/> 중 OS·네트워크 표면이라 <see cref="AllowSystemTools"/>
    /// 가 False 면 빼는 네임스페이스. 기본 빈 배열.</summary>
    property SystemAutoToolNamespaces: TArray<string> read FSystemAutoToolNamespaces write FSystemAutoToolNamespaces;

    /// <summary>도구 등록 래퍼 훅. nil(기본)이면 <c>TSCMcpServer.RegisterTool</c> 을 그대로 부른다.</summary>
    property OnRegisterTool: TSCMcpToolRegisterProc read FOnRegisterTool write FOnRegisterTool;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  SCJson,
  SCLang,
  SCLog,
  SCMcp.AutoTools,
  SCMcp.Token,
  SCMcp.ToolCatalog,
  SCSettings;
{$ENDREGION}

const
  CLIENT_ID_MAX_LENGTH = 64;

function KeepIdChars(const AText: string): string;
begin
  var LBuilder := TStringBuilder.Create;
  try
    for var LChar in AText.ToLower do
    begin
      if CharInSet(LChar, ['a'..'z', '0'..'9', '-', '_']) then
      begin
        LBuilder.Append(LChar);
      end;
    end;

    Result := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

// 주의: 한글 이름처럼 영숫자가 하나도 없으면 늘 같은 대체값으로 떨어져, 그런 앱 둘이 서로의 등록(claude mcp add 이름·
//   Codex 환경 변수)을 덮는다. 앱 이름 → 설정 섹션 → exe 이름 차례로 시도해 앱마다 달라지게 한다.
function MakeClientId(const AAppName, ASettingsSection: string): string;
begin
  Result := KeepIdChars(AAppName);

  if Result = '' then
  begin
    Result := KeepIdChars(ASettingsSection);
  end;

  if Result = '' then
  begin
    Result := KeepIdChars(TPath.GetFileNameWithoutExtension(ParamStr(0)));
  end;

  if Result = '' then
  begin
    Result := 'mcp';
  end;

  if Result.Length > CLIENT_ID_MAX_LENGTH then
  begin
    Result := Result.Substring(0, CLIENT_ID_MAX_LENGTH);
  end;
end;

constructor TSCMcpAppServerHost.Create(const AAppName, AAppVersion: string; APort: Integer;
  const ASettingsSection: string; AAllowSystemTools: Boolean);
begin
  inherited Create;
  FAllowSystemTools := AAllowSystemTools;
  FSettingsSection := ASettingsSection;
  FRequireToken := True;
  FClientId := MakeClientId(AAppName, ASettingsSection);
  // 토큰은 여기서 만들지 않는다 — 생성 직후 RequireToken := False 를 거는 앱이 쓸모없는 파일을 남기지 않게.
  FLegacyToken := TSCSettings.Instance.GetStr(ASettingsSection, 'auth_token', '');

  var LPort := TSCSettings.Instance.GetInt(ASettingsSection, 'port', APort);
  FServer := TSCMcpServer.Create(LPort);
  FServer.ServerName := AAppName;
  FServer.ServerVersion := AAppVersion;
  FServer.MarshalToMainThread := True;
end;

destructor TSCMcpAppServerHost.Destroy;
begin
  Stop;
  FreeAndNil(FServer);
  inherited;
end;

procedure TSCMcpAppServerHost.DoRegisterTool(const AName, ADescription, ASchemaJson: string;
  const AHandler: TSCMcpToolHandler);
begin
  if Assigned(FOnRegisterTool) then
  begin
    FOnRegisterTool(FServer, AName, ADescription, ASchemaJson, AHandler);
  end
  else
  begin
    FServer.RegisterTool(AName, ADescription, ASchemaJson, AHandler);
  end;
end;

function TSCMcpAppServerHost.EnsureToken: string;
begin
  if FToken <> '' then
  begin
    Exit(FToken);
  end;

  var LFile := ResolveTokenFile;

  try
    if FLegacyToken <> '' then
    begin
      // 옛 설정이 이긴다 — 다리는 파일을 읽으므로 같은 값을 파일에도 둔다.
      var LStored: string;

      if not TSCMcpToken.ReadFile(LFile, LStored) or not TSCMcpToken.SameToken(LStored, FLegacyToken) then
      begin
        TSCMcpToken.WriteFile(LFile, FLegacyToken);
      end;

      FToken := FLegacyToken;
    end
    else
    begin
      FToken := TSCMcpToken.EnsureFile(LFile);
    end;
  except
    // 부르는 쪽(앱)은 ESCMcpError 만 받는다 — 토큰 실패를 같은 종류로 올려 토큰 없는 서버가 뜨지 않게 한다.
    // 로그에는 경로만 싣는다(토큰 값은 어디에도 싣지 않는다).
    on E: Exception do
    begin
      TSCLog.Instance.Error(SRes(@SMcpHostTokenFailedLog, [LFile, E.ClassName, E.Message]), 'MCP');
      raise ESCMcpError.Create(SRes(@SMcpHostTokenFailed, [E.ClassName, E.Message]));
    end;
  end;

  Result := FToken;
end;

function TSCMcpAppServerHost.GetActive: Boolean;
begin
  Result := FServer.Active;
end;

function TSCMcpAppServerHost.GetLoggingEnabled: Boolean;
begin
  Result := FServer.LoggingEnabled;
end;

function TSCMcpAppServerHost.GetPort: Integer;
begin
  Result := FServer.Port;
end;

function TSCMcpAppServerHost.GetPromptProvider: ISCMcpPromptProvider;
begin
  Result := FServer.PromptProvider;
end;

function TSCMcpAppServerHost.GetResourceProvider: ISCMcpResourceProvider;
begin
  Result := FServer.ResourceProvider;
end;

function TSCMcpAppServerHost.IsAutoNamespaceExposed(const ANamespace: string): Boolean;
begin
  if FAllowSystemTools then
  begin
    Exit(True);
  end;

  for var LSystem in FSystemAutoToolNamespaces do
  begin
    if SameText(ANamespace, LSystem) then
    begin
      Exit(False);
    end;
  end;

  Result := True;
end;

procedure TSCMcpAppServerHost.RegenerateToken;
begin
  if FLegacyToken <> '' then
  begin
    raise ESCMcpError.Create(SRes(@SMcpHostLegacyToken));
  end;

  if not FRequireToken then
  begin
    raise ESCMcpError.Create(SRes(@SMcpHostTokenOff));
  end;

  // 실행 중에 AuthToken 을 바꾸면 워커 스레드가 읽는 문자열과 겹친다 — 멈췄다가 다시 켠다.
  var LWasActive := Active;

  if LWasActive then
  begin
    Stop;
  end;

  // Registration 이 EnsureToken 의 조기 반환으로 TokenFile 을 비우지 않게, 경로도 여기서 정한다.
  var LFile := ResolveTokenFile;

  try
    FToken := TSCMcpToken.Regenerate(FSettingsSection);
  except
    on E: Exception do
    begin
      TSCLog.Instance.Error(SRes(@SMcpHostTokenFailedLog, [LFile, E.ClassName, E.Message]), 'MCP');
      raise ESCMcpError.Create(SRes(@SMcpHostTokenFailed, [E.ClassName, E.Message]));
    end;
  end;

  if LWasActive then
  begin
    Start;
  end;
end;

function TSCMcpAppServerHost.ResolveTokenFile: string;
begin
  if FTokenFile = '' then
  begin
    try
      // FilePath 도 섹션명이 잘못되면 던진다 — 같은 로그·ESCMcpError 경로를 타도록 try 안에서 부른다.
      FTokenFile := TSCMcpToken.FilePath(FSettingsSection);
    except
      on E: Exception do
      begin
        TSCLog.Instance.Error(SRes(@SMcpHostTokenFailedLog, [FSettingsSection, E.ClassName, E.Message]), 'MCP');
        raise ESCMcpError.Create(SRes(@SMcpHostTokenFailed, [E.ClassName, E.Message]));
      end;
    end;
  end;

  Result := FTokenFile;
end;

// 이름을 파라미터로 받아 캡처한다 — 호출마다 따로 잡히므로, 루프 변수를 직접 캡처했을 때처럼
// 모든 핸들러가 마지막 도구 이름을 보는 일이 없다.
procedure TSCMcpAppServerHost.RegisterAutoTool(const AName, ADescription, ASchemaJson: string);
begin
  DoRegisterTool(AName, ADescription, ASchemaJson,
    function(AArgs: TJsonObject): string
    begin
      Result := TSCMcpAutoTools.Dispatch(AName, AArgs);
    end);
end;

function TSCMcpAppServerHost.RegisterAutoTools: Integer;
begin
  Result := 0;
  if Length(FAutoToolNamespaces) = 0 then
  begin
    Exit;
  end;

  var LExposed := TList<string>.Create;
  try
    for var LNamespace in FAutoToolNamespaces do
    begin
      if IsAutoNamespaceExposed(LNamespace) then
      begin
        LExposed.Add(LNamespace);
      end;
    end;

    SCMcpAutoNamespaces := LExposed.ToArray;
  finally
    LExposed.Free;
  end;

  var LTools := TSCMcpAutoTools.BuildToolList;
  try
    for var I := 0 to LTools.Count - 1 do
    begin
      var LTool := LTools.O[I];
      RegisterAutoTool(LTool.S['name'], LTool.S['description'], LTool.O['inputSchema'].ToJSON);
      Inc(Result);
    end;
  finally
    LTools.Free;
  end;
end;

procedure TSCMcpAppServerHost.RegisterCatalogTools(out ARegistered, ASkipped: Integer);
begin
  ARegistered := 0;
  ASkipped := 0;
  for var LEntry in TSCMcpToolCatalog.All do
  begin
    // 시스템 도구는 명시 허용 없이는 등록하지 않는다(DataChat allow_system_tools 보존).
    if LEntry.IsSystem and not FAllowSystemTools then
    begin
      Inc(ASkipped);
      Continue;
    end;

    DoRegisterTool(LEntry.Name, LEntry.Description, LEntry.SchemaJson, LEntry.Handler);

    // 주의: 등록 훅(OnRegisterTool)을 거쳐도 표시는 이름에 붙으므로 여기서 건다 — 훅의 모양을 바꾸지 않는다.
    if LEntry.OnWorkerThread then
    begin
      FServer.SetToolRunsOnWorkerThread(LEntry.Name, True);
    end;

    Inc(ARegistered);
  end;
end;

procedure TSCMcpAppServerHost.RegisterTools;
var
  LRegistered: Integer;
  LSkipped: Integer;
begin
  if FToolsRegistered then
  begin
    Exit;
  end;

  FToolsRegistered := True;
  RegisterCatalogTools(LRegistered, LSkipped);
  var LAuto := RegisterAutoTools;

  // 도구가 조용히 빠지면(uses 매니페스트에서 유닛 누락 등) 개수로라도 드러나게 남긴다.
  TSCLog.Instance.Info(Format('MCP 도구 등록: 카탈로그 %d개, 자동 %d개, 게이트 제외 %d개 (allow_system_tools=%s)',
    [LRegistered, LAuto, LSkipped, BoolToStr(FAllowSystemTools, True)]), 'MCP');
end;

function TSCMcpAppServerHost.Registration(AKind: TSCMcpClientKind;
  const ABridgeExe: string): TSCMcpClientRegistration;
begin
  var LInput := Default(TSCMcpRegistrationInput);
  LInput.ServerId := FClientId;
  LInput.Port := FServer.Port;
  LInput.BridgeExe := ABridgeExe;

  if FRequireToken then
  begin
    LInput.Token := EnsureToken;
    LInput.TokenFile := ResolveTokenFile;
  end;

  Result := SCMcpBuildRegistration(AKind, LInput);
end;

procedure TSCMcpAppServerHost.SetClientId(const AValue: string);
begin
  var LValid := (AValue.Length >= 1) and (AValue.Length <= CLIENT_ID_MAX_LENGTH);

  if LValid then
  begin
    for var LChar in AValue do
    begin
      if not CharInSet(LChar, ['a'..'z', '0'..'9', '-', '_']) then
      begin
        LValid := False;
        Break;
      end;
    end;
  end;

  if not LValid then
  begin
    raise EArgumentException.Create(SRes(@SMcpHostBadClientId, [AValue]));
  end;

  FClientId := AValue;
end;

procedure TSCMcpAppServerHost.SetLoggingEnabled(AValue: Boolean);
begin
  FServer.LoggingEnabled := AValue;
end;

procedure TSCMcpAppServerHost.SetPromptProvider(const AValue: ISCMcpPromptProvider);
begin
  FServer.PromptProvider := AValue;
end;

procedure TSCMcpAppServerHost.SetResourceProvider(const AValue: ISCMcpResourceProvider);
begin
  FServer.ResourceProvider := AValue;
end;

procedure TSCMcpAppServerHost.Start;
begin
  RegisterTools;

  // 이미 켜져 있으면 AuthToken 을 건드리지 않는다 — 워커 스레드가 읽는 값이고,
  // 곧 FServer.Start 가 「이미 시작됨」 예외를 내므로 토큰만 지워진 채 계속 도는 일이 없어야 한다.
  if not FServer.Active then
  begin
    if FRequireToken then
    begin
      var LToken := EnsureToken;

      if LToken = '' then
      begin
        raise ESCMcpError.Create(SRes(@SMcpHostTokenEmpty));
      end;

      FServer.AuthToken := LToken;
    end
    else
    begin
      FServer.AuthToken := '';
    end;
  end;

  FServer.Start;
end;

procedure TSCMcpAppServerHost.Stop;
begin
  if Assigned(FServer) and FServer.Active then
  begin
    FServer.Stop;
  end;
end;

end.
