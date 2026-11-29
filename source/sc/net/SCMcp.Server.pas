/// <summary>MCP(Model Context Protocol) 표준 서버 — HTTP 전송(SCHttpServer)에 프로토콜 코어
/// (SCMcpProtocol)와 도구 레지스트리(SCMcpToolRegistry)를 조립해 단일 클래스로 제공한다.</summary>
/// <remarks>
///   Transport: Streamable HTTP (POST /mcp → JSON-RPC 2.0), sc_httpserver.dll 기반.
///   바인딩: <c>Start</c> 에서 <c>TSCHttpServer.SetBindAddress(BindAddress)</c> 를 명시 호출해
///   '127.0.0.1'(기본값, <c>BindAddress</c> 프로퍼티)로 고정 바인딩한다(DLL 기본값에 암묵 의존하지 않음).
///   보안: Origin 헤더가 localhost 계열(IPv6 루프백 [::1] 포함)이 아니면 403,
///   Host 헤더 이름이 AllowedHosts 에 없으면 403(DNS 리바인딩),
///   AuthToken 설정 시 Bearer 토큰 불일치면 401(고정 시간 비교).
/// </remarks>
unit SCMcp.Server;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  SCJson,
  SCLog,
  SCHttpServer,
  SCMcp.Types,
  SCMcp.Protocol,
  SCMcp.ToolRegistry;
{$ENDREGION}

resourcestring
  SServerCannotRegisterToolAfterStart = '서버 시작 후에는 도구를 등록할 수 없습니다';
  SMcpServerAlreadyStarted = 'MCP 서버가 이미 시작되었습니다';
  SMcpServerStartFailed = 'MCP 서버 시작 실패: %s';

const
  /// <summary>구독 스트림 keep-alive 주기(밀리초).</summary>
  /// <remarks>조용한 구간에 중간자·클라이언트 유휴 타임아웃이 연결을 끊는 것을 막는다.</remarks>
  SUBSCRIPTION_KEEPALIVE_MS = 15000;

  /// <summary>구독 스트림 기본 수명(밀리초). 0 이하면 무제한.</summary>
  /// <remarks>
  ///   주의: 끊김 감지가 불가능해서 두는 안전판이다 — 자세한 이유는
  ///   <see cref="TSCMcpServer.SubscriptionTimeoutMs"/> 참조.
  /// </remarks>
  SUBSCRIPTION_TIMEOUT_MS_DEFAULT = 30 * 60 * 1000;

type
  /// <summary>MCP 서버 관련 오류(시작 실패, 시작 후 등록 시도 등).</summary>
  ESCMcpError = class(Exception);

  /// <summary>인증 전략 훅 — 요청마다 호출되어 허가 여부를 반환한다. False 면 401.
  /// AuthToken 단일 Bearer 대신 다중키/스코프/커스텀 헤더 등 임의 정책을 구현할 수 있다.
  /// 설정 시 AuthToken 검사를 대체한다(우선).</summary>
  TSCMcpAuthProc = reference to function(const AReq: TSCHttpRequest): Boolean;

  /// <summary>MCP(Model Context Protocol) 표준 서버. <c>TSCHttpServer</c> 위에 JSON-RPC 2.0
  /// 프로토콜(<c>TSCMcpProtocol</c>)과 도구 레지스트리(<c>TSCMcpToolRegistry</c>)를 조립해
  /// <c>POST /mcp</c> 단일 엔드포인트로 노출한다.</summary>
  /// <remarks><b>스레딩</b>: MCP 요청은 HTTP <b>워커 스레드</b>(최대 10개)에서 처리되므로, 등록된
  /// 도구 메서드와 <c>OnToolCall</c> 는 메인/UI 스레드가 아닌 워커 스레드에서 — 잠재적으로 동시에 —
  /// 실행된다. VCL/FMX UI 나 스레드 안전하지 않은 상태에 접근한다면 <c>TThread.Synchronize</c> 를
  /// 쓰거나 <c>MarshalToMainThread</c> 를 켜야 한다.</remarks>
  TSCMcpServer = class
  private
    FAllowedHosts: TArray<string>;
    FAuthToken: string;
    FBindAddress: string;
    FSubscriptionTimeoutMs: Integer;
    FHttpServer: TSCHttpServer;
    FOnAuthorize: TSCMcpAuthProc;
    FPort: Integer;
    FProtocol: TSCMcpProtocol;
    FRegistry: TSCMcpToolRegistry;
    FServerName: string;
    FServerVersion: string;

    function  GetActive: Boolean;
    function  GetCompletionProvider: ISCMcpCompletionProvider;
    function  GetLoggingEnabled: Boolean;
    function  GetMarshalToMainThread: Boolean;
    function  GetOnToolCall: TSCMcpToolCallEvent;
    function  GetPromptProvider: ISCMcpPromptProvider;
    function  GetResourceProvider: ISCMcpResourceProvider;
    procedure HandleMcp(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
    procedure HandleRemovedMethod(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
    function  SubscriptionIdOf(const ABody: string): string;
    function  IsAuthorized(const AReq: TSCHttpRequest): Boolean;
    function  IsLocalhostOrigin(const AOrigin: string): Boolean;
    procedure SetCompletionProvider(const AValue: ISCMcpCompletionProvider);
    procedure SetLoggingEnabled(AValue: Boolean);
    function  WantsSSE(const ABody: string): Boolean;
    procedure SetMarshalToMainThread(AValue: Boolean);
    procedure SetOnToolCall(const AValue: TSCMcpToolCallEvent);
    procedure SetPort(AValue: Integer);
    procedure SetPromptProvider(const AValue: ISCMcpPromptProvider);
    procedure SetResourceProvider(const AValue: ISCMcpResourceProvider);
    procedure SetServerName(const AValue: string);
    procedure SetServerVersion(const AValue: string);
  public
    /// <summary>MCP 서버를 생성한다. 도구 레지스트리/프로토콜 코어를 함께 생성하며,
    /// HTTP 리스너는 <c>Start</c> 호출 전까지 만들지 않는다.</summary>
    /// <param name="APort">HTTP 리스닝 포트(기본 3900)</param>
    constructor Create(APort: Integer = 3900);
    destructor Destroy; override;

    /// <summary>RTTI 클래스를 도구로 등록한다(내부적으로 <c>FRegistry.RegisterRttiClass</c> 위임).
    /// <c>Start</c> 이후 호출하면 예외가 발생한다.</summary>
    /// <param name="AClass">등록할 클래스(인자 없는 생성자 필요)</param>
    /// <exception cref="ESCMcpError">서버가 이미 시작된 상태에서 호출한 경우 발생</exception>
    /// <remarks>등록된 클래스의 메서드는 MCP 요청 시 HTTP <b>워커 스레드</b>에서 호출된다(메인/UI
    /// 스레드가 아님). UI/비스레드안전 상태 접근은 <c>TThread.Synchronize</c> 또는
    /// <c>MarshalToMainThread</c> 를 사용한다.</remarks>
    procedure RegisterClass(AClass: TClass);
    /// <summary>이미 생성된 인스턴스를 도구로 등록한다(내부적으로 <c>FRegistry.RegisterInstance</c> 위임).
    /// 앱 서비스(폼/DB/설정)에 전역 없이 접근하는 도구를 노출할 때 쓴다. <c>Start</c> 이후 호출하면
    /// 예외가 발생한다.</summary>
    /// <param name="AInstance">노출할 인스턴스. 이 인스턴스의 상태가 도구 호출에 그대로 반영된다.</param>
    /// <param name="AOwnsInstance">True 면 레지스트리가 해제 책임을 진다. False(기본)면 앱이 소유한다.</param>
    /// <exception cref="ESCMcpError">서버가 이미 시작된 상태에서 호출한 경우 발생</exception>
    /// <remarks>등록된 인스턴스의 메서드는 MCP 요청 시 HTTP <b>워커 스레드</b>에서 호출된다(메인/UI
    /// 스레드가 아님). UI/비스레드안전 상태 접근은 <c>TThread.Synchronize</c> 또는
    /// <c>MarshalToMainThread</c> 를 사용한다.</remarks>
    procedure RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean = False);
    /// <summary>도구를 수동으로 등록한다(내부적으로 <c>FRegistry.RegisterTool</c> 위임).
    /// <c>Start</c> 이후에도 된다(늦게 로드되는 설계 패키지). 클라이언트는 다음 <c>tools/list</c> 에서 본다
    /// (HTTP 전송은 <c>list_changed</c> 를 밀어 보내지 않는다).</summary>
    /// <param name="AName">도구 이름</param>
    /// <param name="ADescription">도구 설명</param>
    /// <param name="ASchemaJson">JSON Schema 문자열(inputSchema)</param>
    /// <param name="AHandler">호출 시 실행할 핸들러</param>
    /// <remarks>핸들러는 MCP 요청 시 HTTP <b>워커 스레드</b>에서 실행된다(메인/UI 스레드가 아님).
    /// UI/비스레드안전 상태 접근은 <c>TThread.Synchronize</c> 또는 <c>MarshalToMainThread</c> 를 사용한다.</remarks>
    procedure RegisterTool(const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);
    /// <summary>수동 등록 도구를 뺀다(서버가 도는 중에도). 주의: 핸들러가 든 패키지를 언로드하기 전에 부른다.</summary>
    function  UnregisterTool(const AName: string): Boolean;
    /// <summary>도구 하나를 메인 스레드로 넘기지 않고 요청을 받은 워커 스레드에서 부르도록 표시한다.</summary>
    /// <param name="AName">도구 이름(대소문자 무시). 등록 전후 어느 쪽이어도 된다.</param>
    /// <param name="AValue">True 면 워커 스레드, False 면 <c>MarshalToMainThread</c> 를 따른다.</param>
    /// <exception cref="ESCMcpError">서버가 이미 시작된 상태에서 호출한 경우 발생</exception>
    /// <remarks>쓰임과 약속은 <c>TSCMcpToolRegistry.SetRunsOnWorkerThread</c> 참조 — 그 핸들러는 직렬화되지
    ///   않으므로 UI·앱 상태는 <c>TThread.Synchronize</c> 안에서만 만지고, <c>TSCMcpContext.Current.IsCancelled</c>
    ///   를 짧은 간격으로 본다(서버가 멈출 때도 True 가 된다).</remarks>
    procedure SetToolRunsOnWorkerThread(const AName: string; AValue: Boolean);
    /// <summary>HTTP 서버를 생성해 <c>/mcp</c> 라우트를 등록하고 리스닝을 시작한다.</summary>
    /// <exception cref="ESCMcpError">리스너 시작에 실패한 경우 발생(포트 점유 등)</exception>
    procedure Start;
    /// <summary>HTTP 서버를 정지하고 해제한다. 실행 중이 아니면 아무 동작도 하지 않는다.</summary>
    procedure Stop;

    /// <summary>서버가 현재 리스닝 중인지 여부.</summary>
    property Active: Boolean read GetActive;
    /// <summary>받을 Host 헤더 이름 목록(포트는 보지 않는다). 기본 127.0.0.1 · localhost · [::1].
    /// 빈 배열이면 Host 를 보지 않는다.</summary>
    /// <remarks>DNS 리바인딩을 막는다 — 공격 페이지의 도메인이 127.0.0.1 로 풀려도 브라우저가 보내는 Host 는
    ///   그 도메인이다. BindAddress 를 바깥 인터페이스로 열거나 컨테이너 안에서 돌리면 그 주소·이름을 넣는다.
    ///   워커 스레드가 읽으므로 Start 전에 정한다.</remarks>
    property AllowedHosts: TArray<string> read FAllowedHosts write FAllowedHosts;
    /// <summary>Bearer 토큰. 빈 문자열이면 토큰 검사를 하지 않는다.</summary>
    property AuthToken: string read FAuthToken write FAuthToken;
    /// <summary>True 면 tools/call 의 앱 부착 디스패치(OnToolCall + 도구 호출)를 <c>TThread.Synchronize</c>
    /// 로 메인 스레드에서 실행한다. 기본 False.</summary>
    /// <remarks><b>교착 주의</b>: True 로 쓰려면 <c>Start</c>/<c>Stop</c> 을 메인 스레드에서 호출하고 앱의
    /// 메시지 루프(<c>CheckSynchronize</c>)가 돌아야 한다 — 그렇지 않으면 Synchronize 가 블록되어 교착한다.
    /// True 인 경우 <c>Stop</c> 은 그레이스풀 정지를 배경 스레드에서 돌리고 <b>메인 스레드에서 직접
    /// <c>CheckSynchronize</c> 를 펌핑</b>해 파킹된 마셜 클로저를 드레인한다(진행 중 tools/call 이
    /// 메인을 기다리며 워커가 파킹된 채로 하드 해제되어 <c>FProtocol</c>/<c>FRegistry</c> 를 UAF 하는
    /// 것을 막는다). 따라서 이 경우에도 <c>Stop</c> 은 반드시 메인 스레드에서 호출해야 한다.</remarks>
    property MarshalToMainThread: Boolean read GetMarshalToMainThread write SetMarshalToMainThread;
    /// <summary>프로토콜 처리기 — 메인 스레드 시간 제한(MainThreadTimeoutMs·OnMainThreadBusy) 같은 세부 설정에 쓴다.</summary>
    property Protocol: TSCMcpProtocol read FProtocol;
    /// <summary>HTTP 바인드 주소. 기본 '127.0.0.1'(로컬호스트 전용). <c>Start</c> 호출 시
    /// <c>TSCHttpServer.SetBindAddress</c> 로 명시 전달되어 외부 인터페이스 노출을 차단한다.</summary>
    property BindAddress: string read FBindAddress write FBindAddress;
    /// <summary>HTTP 리스닝 포트. <c>Start</c> 이후 변경해도 재시작 전까지 반영되지 않는다.</summary>
    property Port: Integer read FPort write SetPort;
    /// <summary><c>subscriptions/listen</c> 스트림 하나가 붙잡힐 수 있는 최대 시간(밀리초).
    /// 기본 30분. 0 이하면 무제한.</summary>
    /// <remarks>
    ///   주의: <b>안전판이지 규격 요구사항이 아니다.</b> 네이티브 SSE 전송이 쓰기 실패를
    ///   알려 주지 않아 클라이언트가 사라져도 서버가 알 수 없다 — 제한이 없으면 죽은
    ///   구독이 워커 스레드를 영구히 묶는다. 시간이 다 되면 정상 종료 응답을 보내고
    ///   닫으므로, 클라이언트는 그 신호를 보고 다시 <c>subscriptions/listen</c> 하면 된다
    ///   (스펙도 재연결 시 재구독을 요구한다).
    ///   무제한으로 두려면 클라이언트 수와 워커 풀 크기를 함께 고려할 것.
    /// </remarks>
    property SubscriptionTimeoutMs: Integer read FSubscriptionTimeoutMs write FSubscriptionTimeoutMs;
    /// <summary>initialize 응답의 serverInfo.name. 프로토콜 코어에 즉시 반영된다.</summary>
    property ServerName: string read FServerName write SetServerName;
    /// <summary>initialize 응답의 serverInfo.version. 프로토콜 코어에 즉시 반영된다.</summary>
    property ServerVersion: string read FServerVersion write SetServerVersion;

    /// <summary>tools/call 처리 직전에 발생(<c>FProtocol.OnToolCall</c> 로 위임).</summary>
    /// <remarks>핸들러는 HTTP <b>워커 스레드</b>에서 실행된다(메인/UI 스레드가 아님). UI/비스레드안전
    /// 상태 접근은 <c>TThread.Synchronize</c> 또는 <c>MarshalToMainThread</c> 를 사용한다.</remarks>
    property OnToolCall: TSCMcpToolCallEvent read GetOnToolCall write SetOnToolCall;

    /// <summary>리소스 공급자(<c>FProtocol.ResourceProvider</c> 로 위임). 주입하면 initialize 가
    /// capabilities.resources 를 광고하고 resources/list·read 를 처리한다. Start 전에 설정한다.</summary>
    property ResourceProvider: ISCMcpResourceProvider read GetResourceProvider write SetResourceProvider;
    /// <summary>프롬프트 공급자(<c>FProtocol.PromptProvider</c> 로 위임). 주입하면 initialize 가
    /// capabilities.prompts 를 광고하고 prompts/list·get 를 처리한다. Start 전에 설정한다.</summary>
    property PromptProvider: ISCMcpPromptProvider read GetPromptProvider write SetPromptProvider;
    /// <summary>True 면 logging 능력 광고 + logging/setLevel 처리(FProtocol 로 위임).</summary>
    property LoggingEnabled: Boolean read GetLoggingEnabled write SetLoggingEnabled;
    /// <summary>인자 자동완성 공급자(FProtocol 로 위임). 주입하면 completions 능력 광고 + completion/complete 처리.</summary>
    property CompletionProvider: ISCMcpCompletionProvider read GetCompletionProvider write SetCompletionProvider;
    /// <summary>인증 전략 훅. 설정하면 AuthToken(Bearer) 대신 이 함수로 요청 허가를 판정한다
    /// (다중키/스코프/커스텀 헤더 등). nil(기본)이면 AuthToken 규칙을 쓴다.</summary>
    property OnAuthorize: TSCMcpAuthProc read FOnAuthorize write FOnAuthorize;
  end;

/// <summary>기본 허용 Host 이름 — 127.0.0.1 · localhost · [::1].</summary>
/// <returns>새 배열.</returns>
function SCMcpDefaultAllowedHosts: TArray<string>;

/// <summary>Host 헤더에서 이름(포트를 뗀 것)을 꺼낸다.</summary>
/// <param name="AHostHeader">Host 헤더 값(예: 127.0.0.1:7710, [::1]:7710, localhost).</param>
/// <returns>이름. IPv6 는 대괄호째. 포트 자리에 숫자가 아닌 것이 있거나 대괄호가 닫히지 않으면 빈 글.</returns>
function SCMcpHostName(const AHostHeader: string): string;

/// <summary>Host 헤더가 허용 목록의 이름인가(대소문자 무시, 포트 무시).</summary>
/// <param name="AHostHeader">Host 헤더 값.</param>
/// <param name="AAllowed">허용 이름 목록. 비어 있으면 늘 True.</param>
/// <returns>받으면 True. 이름을 꺼낼 수 없으면 False.</returns>
function SCMcpIsAllowedHost(const AHostHeader: string; const AAllowed: TArray<string>): Boolean;

implementation

{$REGION 'uses'}
uses
  SCLang,
  SCMcp.Token;
{$ENDREGION}

resourcestring
  SMcpServer_01 = 'method not allowed: MCP 2026-07-28 은 POST 만 받습니다';
  SMcpServer_02 = 'MCP 서버 그레이스풀 정지 타임아웃(5초) — 하드 정지로 전환합니다';
  SMcpServer_03 = 'MCP 서버 그레이스풀 정지가 하드 캡(15초)을 초과 — 하드 정지로 강제합니다';
  SMcpServer_04 = 'MCP 서버 그레이스풀 정지 타임아웃(5초) — 하드 정지로 전환합니다';

function SCMcpDefaultAllowedHosts: TArray<string>;
begin
  Result := ['127.0.0.1', 'localhost', '[::1]'];
end;

function SCMcpHostName(const AHostHeader: string): string;
begin
  Result := '';

  var LHost := AHostHeader.Trim;
  var LName := '';
  var LPort := '';

  if LHost.StartsWith('[') then
  begin
    var LClose := LHost.IndexOf(']');

    if LClose < 0 then
    begin
      Exit;
    end;

    LName := LHost.Substring(0, LClose + 1);
    var LRest := LHost.Substring(LClose + 1);

    if LRest <> '' then
    begin
      if not LRest.StartsWith(':') then
      begin
        Exit;
      end;

      LPort := LRest.Substring(1);
    end;
  end
  else
  begin
    var LColon := LHost.IndexOf(':');

    if LColon < 0 then
    begin
      LName := LHost;
    end
    else
    begin
      LName := LHost.Substring(0, LColon);
      LPort := LHost.Substring(LColon + 1);
    end;
  end;

  // 포트 자리에 숫자가 아닌 것이 오면 이름도 믿지 않는다 — 'localhost:80@evil.com' 을 이름 비교까지 끌고 가지 않는다.
  for var LChar in LPort do
  begin
    if not CharInSet(LChar, ['0'..'9']) then
    begin
      Exit;
    end;
  end;

  Result := LName;
end;

function SCMcpIsAllowedHost(const AHostHeader: string; const AAllowed: TArray<string>): Boolean;
begin
  if Length(AAllowed) = 0 then
  begin
    Exit(True);
  end;

  var LName := SCMcpHostName(AHostHeader);

  if LName = '' then
  begin
    Exit(False);
  end;

  for var LAllowed in AAllowed do
  begin
    if SameText(LName, LAllowed) then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

{$REGION 'TSCMcpServer'}

constructor TSCMcpServer.Create(APort: Integer);
begin
  inherited Create;

  FServerName := 'SCMcpServer';
  FServerVersion := '1.0';
  FPort := APort;
  FBindAddress := '127.0.0.1';
  FAllowedHosts := SCMcpDefaultAllowedHosts;
  FSubscriptionTimeoutMs := SUBSCRIPTION_TIMEOUT_MS_DEFAULT;

  FRegistry := TSCMcpToolRegistry.Create;
  FProtocol := TSCMcpProtocol.Create(FRegistry, FServerName, FServerVersion);
end;

destructor TSCMcpServer.Destroy;
begin
  Stop;
  FreeAndNil(FProtocol);
  FreeAndNil(FRegistry);

  inherited;
end;

function TSCMcpServer.GetActive: Boolean;
begin
  Result := Assigned(FHttpServer);
end;

function TSCMcpServer.GetMarshalToMainThread: Boolean;
begin
  Result := FProtocol.MarshalToMainThread;
end;

function TSCMcpServer.GetOnToolCall: TSCMcpToolCallEvent;
begin
  Result := FProtocol.OnToolCall;
end;

function TSCMcpServer.GetPromptProvider: ISCMcpPromptProvider;
begin
  Result := FProtocol.PromptProvider;
end;

function TSCMcpServer.GetResourceProvider: ISCMcpResourceProvider;
begin
  Result := FProtocol.ResourceProvider;
end;

procedure TSCMcpServer.SetPromptProvider(const AValue: ISCMcpPromptProvider);
begin
  FProtocol.PromptProvider := AValue;
end;

procedure TSCMcpServer.SetResourceProvider(const AValue: ISCMcpResourceProvider);
begin
  FProtocol.ResourceProvider := AValue;
end;

/// <summary>Origin 이 로컬호스트 계열(localhost / 127.0.0.1 / [::1])인지 정확 호스트 매칭으로 판정한다.
/// StartsWith 만 쓰면 'http://localhost.attacker.com' 이 통과(DNS 리바인딩 우회)하므로, 스킴 뒤 호스트
/// 토큰이 정확히 일치하고 그 다음 문자가 포트(:)·경로(/)·문자열 끝일 때만 허용한다.</summary>
function TSCMcpServer.IsLocalhostOrigin(const AOrigin: string): Boolean;

  function HostMatches(const AScheme, AHost: string): Boolean;
  begin
    Result := False;

    if not AOrigin.StartsWith(AScheme, True) then
    begin
      Exit;
    end;

    var LRest := AOrigin.Substring(AScheme.Length);
    if not LRest.StartsWith(AHost, True) then
    begin
      Exit;
    end;

    { 호스트 토큰이 곧 문자열 끝이면 허용(포트/경로 없음). }
    if LRest.Length = AHost.Length then
    begin
      Result := True;
      Exit;
    end;

    { 호스트 바로 뒤 문자는 포트(:) 또는 경로(/) 만 허용 — 'localhost.evil.com' 같은 접미어 부착 거부. }
    var LNext := LRest.Chars[AHost.Length];
    Result := (LNext = ':') or (LNext = '/');
  end;

begin
  Result :=
    HostMatches('http://', 'localhost')
    or HostMatches('http://', '127.0.0.1')
    or HostMatches('http://', '[::1]')
    or HostMatches('https://', 'localhost')
    or HostMatches('https://', '127.0.0.1')
    or HostMatches('https://', '[::1]');
end;

function TSCMcpServer.GetCompletionProvider: ISCMcpCompletionProvider;
begin
  Result := FProtocol.CompletionProvider;
end;

procedure TSCMcpServer.SetCompletionProvider(const AValue: ISCMcpCompletionProvider);
begin
  FProtocol.CompletionProvider := AValue;
end;

function TSCMcpServer.GetLoggingEnabled: Boolean;
begin
  Result := FProtocol.LoggingEnabled;
end;

procedure TSCMcpServer.SetLoggingEnabled(AValue: Boolean);
begin
  FProtocol.LoggingEnabled := AValue;
end;

function TSCMcpServer.IsAuthorized(const AReq: TSCHttpRequest): Boolean;
begin
  { 인증 전략 훅이 있으면 우선(다중키/스코프/커스텀). 없으면 AuthToken(단일 Bearer),
    그것도 없으면 인증 없음(허용). }
  if Assigned(FOnAuthorize) then
  begin
    Result := FOnAuthorize(AReq);
    Exit;
  end;

  if FAuthToken <> '' then
  begin
    var LHeader := AReq.Header('Authorization');
    Result := LHeader.StartsWith('Bearer ', True) and TSCMcpToken.SameToken(LHeader.Substring(7).Trim, FAuthToken);
    Exit;
  end;

  Result := True;
end;

function TSCMcpServer.WantsSSE(const ABody: string): Boolean;
begin
  { SSE(Streamable HTTP)로 응답할지 판정 — tools/call 이고 진행률 토큰을 준 경우에만.
    그 외는 단일 JSON 응답으로 처리해 오버헤드를 피한다. }
  Result := False;
  try
    var LObj := TJsonObject.Parse(ABody) as TJsonObject;
    try
      if LObj.S['method'] <> 'tools/call' then
      begin
        Exit;
      end;

      var LMeta := LObj.O['params'].O['_meta'];
      Result := (LMeta <> nil) and (LMeta.S['progressToken'] <> '');
    finally
      LObj.Free;
    end;
  except
    Result := False;
  end;
end;

function TSCMcpServer.SubscriptionIdOf(const ABody: string): string;
begin
  { modern subscriptions/listen 이면 그 요청의 id 를(구독 식별자로) 돌려준다. 아니면 빈 문자열. }
  Result := '';
  try
    var LObj := TJsonObject.Parse(ABody) as TJsonObject;
    try
      if LObj.S['method'] <> 'subscriptions/listen' then
      begin
        Exit;
      end;

      if LObj.O['params'].O['_meta'].S[MCP_META_PROTOCOL_VERSION] = '' then
      begin
        Exit;
      end;

      var LId := LObj.Values['id'];
      case LId.Typ of
        jdtNone:
          Exit;
        jdtInt, jdtLong, jdtULong:
          Result := IntToStr(LId.LongValue);
      else
        Result := LId.Value;
      end;
    finally
      LObj.Free;
    end;
  except
    Result := '';
  end;
end;

procedure TSCMcpServer.HandleRemovedMethod(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
begin
  { GET(구 SSE 스트림)·DELETE(구 세션 종료) — modern 규격에서 사라진 진입점이다. }
  ARes.Send(405, 'text/plain', SRes(@SMcpServer_01));
end;

procedure TSCMcpServer.HandleMcp(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
begin
  { 1) Origin 검사 — 비어있지 않고 localhost 계열이 아니면 403(DNS 리바인딩/CSRF 방지). }
  var LOrigin := AReq.Header('Origin');
  if (LOrigin <> '') and not IsLocalhostOrigin(LOrigin) then
  begin
    ARes.Send(403, 'text/plain', 'forbidden origin');
    Exit;
  end;

  // 1-b) Host 검사 — 브라우저가 아닌 클라이언트는 Origin 을 보내지 않으므로 Origin 만으로는 리바인딩을 못 막는다.
  if not SCMcpIsAllowedHost(AReq.Header('Host'), FAllowedHosts) then
  begin
    ARes.Send(403, 'text/plain', 'forbidden host');
    Exit;
  end;

  { 2) 인증 — 전략 훅 또는 AuthToken(Bearer). 불허 시 401. }
  if not IsAuthorized(AReq) then
  begin
    ARes.Send(401, 'text/plain', 'unauthorized');
    Exit;
  end;

  { 2-b) 표준 요청 헤더 검사(MCP modern 규격). modern 요청에만 적용되고 legacy 는 그대로
    통과한다 — 이 규칙 자체가 구 클라이언트에는 없던 것이다.
    헤더와 본문이 어긋나면 400 + -32020. 중간자(LB·게이트웨이)가 헤더로 라우팅하고
    서버가 본문으로 실행하는 어긋남을 막는 것이 이 검사의 목적이다. }
  var LHeaderError := '';
  if not SCMcpValidateHttpHeaders(AReq.Body,
       function(AName: string): string
       begin
         Result := AReq.Header(AName);
       end, LHeaderError) then
  begin
    ARes.Json(400, SCMcpBuildHeaderMismatch(AReq.Body, LHeaderError));
    Exit;
  end;

  var LIsNotif: Boolean;

  { 3-SUB) subscriptions/listen — 응답이 곧 <b>장수명 알림 스트림</b>이다. 구독이 닫힐
    때까지 이 스레드가 스트림을 붙잡고 있는다.

    주의: 끊김을 감지할 수 없다. 네이티브 SSE 전송(SCHS_RespondSSESend)이 쓰기 실패를 알려
    주지 않아, 클라이언트가 사라져도 서버는 모른다. 그래서 SubscriptionTimeoutMs 로
    수명을 제한해 워커 스레드가 영영 묶이는 것을 막는다 — 클라이언트는 끊기면 다시
    subscriptions/listen 을 보내면 된다(스펙도 재연결 시 재구독을 요구한다). }
  var LSubId := SubscriptionIdOf(AReq.Body);
  if LSubId <> '' then
  begin
    var LRes := ARes;
    LRes.SetHeader('X-Accel-Buffering', 'no');
    LRes.StartSSE;
    try
      FProtocol.Handle(AReq.Body, LIsNotif,
        procedure(AJson: string)
        begin
          LRes.SendSSE('message', AJson);
        end);

      var LWaited := 0;
      while FProtocol.IsSubscriptionOpen(LSubId) and Assigned(FHttpServer) and
            ((FSubscriptionTimeoutMs <= 0) or (LWaited < FSubscriptionTimeoutMs)) do
      begin
        Sleep(SUBSCRIPTION_KEEPALIVE_MS);
        Inc(LWaited, SUBSCRIPTION_KEEPALIVE_MS);

        { SSE 주석 줄(':' 로 시작)은 데이터가 없는 keep-alive 다. 조용한 구간에
          중간자나 클라이언트 유휴 타임아웃이 연결을 끊는 것을 막는다. }
        if FProtocol.IsSubscriptionOpen(LSubId) then
        begin
          LRes.SendSSE('', ':');
        end;
      end;

      FProtocol.CloseSubscription(LSubId);
    finally
      LRes.EndSSE;
    end;

    Exit;
  end;

  { 3-SSE) Streamable HTTP — 진행률을 주는 tools/call 은 SSE 로 스트리밍한다:
    처리 중 notifications/progress/message 를 SSE 이벤트로 흘리고, 마지막에 응답을 이벤트로 보낸다.
    per-request sink 은 스레드-로컬로 격리되어 동시 요청과 충돌하지 않는다. }
  if WantsSSE(AReq.Body) then
  begin
    { 클로저는 var 파라미터(ARes)를 캡처하지 못한다. TSCHttpResponse 는 요청 id 기반이라
      로컬 복사본도 같은 SSE 스트림을 가리킨다 — 복사본을 캡처한다. }
    var LRes := ARes;
    { 역방향 프록시(nginx 등)가 SSE 를 버퍼링하면 진행률이 뭉쳐 있다가 한꺼번에 나온다 —
      스트리밍의 의미가 사라지므로 버퍼링을 끄라고 알린다(MCP modern 규격 권고). }
    LRes.SetHeader('X-Accel-Buffering', 'no');
    LRes.StartSSE;
    try
      var LResp := FProtocol.Handle(AReq.Body, LIsNotif,
        procedure(AJson: string)
        begin
          LRes.SendSSE('message', AJson);
        end);
      if not LIsNotif then
      begin
        LRes.SendSSE('message', LResp);
      end;
    finally
      LRes.EndSSE;
    end;

    Exit;
  end;

  { 3~4) 일반 경로 — 알림(id 없음)이면 202 Accepted(본문 없음), 아니면 JSON 응답.
    per-request sink 은 FNotifySink(HTTP 는 미설정이라 nil)이라 비-SSE 요청의 progress 는 드롭된다. }
  var LResp := FProtocol.Handle(AReq.Body, LIsNotif, nil);
  if LIsNotif then
  begin
    ARes.Send(202, 'application/json', '');
  end
  else
  begin
    { 주의: 상태 코드는 modern 요청에만 매핑한다. legacy 규격은 JSON-RPC 오류도 HTTP 200 으로
      싣고, 상태 코드를 바꾸면 구 클라이언트가 전송 실패로 오인한다. }
    if AReq.Header('MCP-Protocol-Version') = MCP_PROTOCOL_MODERN then
    begin
      ARes.Json(SCMcpHttpStatusFor(LResp), LResp);
    end
    else
    begin
      ARes.Json(200, LResp);
    end;
  end;
end;

procedure TSCMcpServer.RegisterClass(AClass: TClass);
begin
  if Assigned(FHttpServer) then
  begin
    raise ESCMcpError.Create(SRes(@SServerCannotRegisterToolAfterStart));
  end;

  FRegistry.RegisterRttiClass(AClass);
end;

procedure TSCMcpServer.RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean);
begin
  if Assigned(FHttpServer) then
  begin
    raise ESCMcpError.Create(SRes(@SServerCannotRegisterToolAfterStart));
  end;

  FRegistry.RegisterInstance(AInstance, AOwnsInstance);
end;

procedure TSCMcpServer.RegisterTool(const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);
begin
  { 수동 도구는 서버가 도는 중에도 등록할 수 있다 — 레지스트리가 잠근다(늦게 로드되는 설계 패키지).
    RTTI 클래스·인스턴스·워커 스레드 표시는 여전히 시작 전에만. 클라이언트는 다음 tools/list 에서 본다. }
  FRegistry.RegisterTool(AName, ADescription, ASchemaJson, AHandler);
end;

function TSCMcpServer.UnregisterTool(const AName: string): Boolean;
begin
  Result := FRegistry.UnregisterTool(AName);
end;

procedure TSCMcpServer.SetMarshalToMainThread(AValue: Boolean);
begin
  FProtocol.MarshalToMainThread := AValue;
end;

procedure TSCMcpServer.SetToolRunsOnWorkerThread(const AName: string; AValue: Boolean);
begin
  if Assigned(FHttpServer) then
  begin
    raise ESCMcpError.Create(SRes(@SServerCannotRegisterToolAfterStart));
  end;

  FRegistry.SetRunsOnWorkerThread(AName, AValue);
end;

procedure TSCMcpServer.SetOnToolCall(const AValue: TSCMcpToolCallEvent);
begin
  FProtocol.OnToolCall := AValue;
end;

procedure TSCMcpServer.SetPort(AValue: Integer);
begin
  FPort := AValue;
end;

{ ServerName/ServerVersion 은 Create 시점에 FProtocol 생성자로 복사되므로, 이후 변경은
  프로토콜에도 전파해야 initialize 응답에 반영된다 (구현: 필드만 바꾸던 죽은 setter 수정). }
procedure TSCMcpServer.SetServerName(const AValue: string);
begin
  FServerName := AValue;
  FProtocol.ServerName := AValue;
end;

procedure TSCMcpServer.SetServerVersion(const AValue: string);
begin
  FServerVersion := AValue;
  FProtocol.ServerVersion := AValue;
end;

procedure TSCMcpServer.Start;
begin
  if Assigned(FHttpServer) then
  begin
    raise ESCMcpError.Create(SRes(@SMcpServerAlreadyStarted));
  end;

  // 지난 Stop 이 세운 것을 내린다 — 다시 켠 서버의 요청이 처음부터 취소로 보이면 안 된다.
  FProtocol.Stopping := False;

  FHttpServer := TSCHttpServer.Create(FPort);
  FHttpServer.SetBindAddress(FBindAddress);
  FHttpServer.Post('/mcp', HandleMcp);

  { 주의: MCP modern 규격에는 GET 스트림 엔드포인트와 DELETE(세션 종료)가 없다. 그 방식으로
    접근하는 구 클라이언트에게 405 를 돌려줘 즉시 알아채게 한다 — 404 로 두면
    "엔드포인트가 아예 없다"로 읽혀 엉뚱한 폴백을 탄다. }
  FHttpServer.Get('/mcp', HandleRemovedMethod);
  FHttpServer.Delete('/mcp', HandleRemovedMethod);

  if not FHttpServer.Start then
  begin
    var LErr := FHttpServer.GetLastError;
    FreeAndNil(FHttpServer);
    raise ESCMcpError.Create(SRes(@SMcpServerStartFailed, [LErr]));
  end;
end;

procedure TSCMcpServer.Stop;
{ LGracefulOk/LBgDone 는 배경 스레드 클로저가 캡처하므로 인라인이 아니라 var 블록에 둔다. }
var
  LGracefulOk: Boolean;
  LBgDone: Boolean;
begin
  if not Assigned(FHttpServer) then
  begin
    Exit;
  end;

  // 주의: 먼저 세운다 — 콜백을 기다리는 워커 도구가 IsCancelled 로 곧바로 물러나야 드레인이 제때 끝난다.
  FProtocol.Stopping := True;

  { --- 비마셜 경로 --- : 워커는 크리티컬 섹션만 짧게 잡으므로 StopGraceful 이 드레인한다(재검토로 안전
    확인). MarshalToMainThread=False 이거나 Stop 이 메인 스레드 밖에서 호출된 경우가 여기에 해당한다. }
  if not (FProtocol.MarshalToMainThread and (TThread.CurrentThread.ThreadID = MainThreadID)) then
  begin
    if not FHttpServer.StopGraceful(5000) then
    begin
      TSCLog.Instance.Warn(SRes(@SMcpServer_02), 'MCP');
      FHttpServer.Stop;
    end;

    FreeAndNil(FHttpServer);
    Exit;
  end;

  { --- 마셜 경로(메인 스레드) --- : 진행 중 tools/call 이 TThread.Synchronize 로 메인을 기다리며 워커가
    파킹돼 있을 수 있다. StopGraceful 은 블로킹 네이티브 호출이라 Synchronize 큐를 펌핑하지 않으므로,
    메인에서 그대로 호출하면 파킹 워커가 영영 못 풀려 StopGraceful 이 타임아웃 → 하드 해제 → 큐에 남은
    마셜 클로저가 이미 해제된 FProtocol/FRegistry 를 참조하는 UAF(또는 하드 정지가 파킹 워커를 조인하며
    행)를 일으킨다. 따라서 StopGraceful 을 짧은 배경 스레드에서 돌리고, 메인은 CheckSynchronize 로
    파킹된 클로저를 서비스해 워커를 풀어준다 → 요청 드레인 → StopGraceful 이 반환한다. }
  LGracefulOk := False;
  LBgDone := False;

  var LBg := TThread.CreateAnonymousThread(
    procedure
    begin
      LGracefulOk := FHttpServer.StopGraceful(5000);
      LBgDone := True;
    end);
  LBg.FreeOnTerminate := False;
  try
    LBg.Start;

    { 배경 StopGraceful 이 끝날 때까지 메인에서 Synchronize 큐를 서비스한다(하드 캡 15초). }
    var LElapsed := 0;
    while (not LBgDone) and (LElapsed < 15000) do
    begin
      CheckSynchronize(50);
      Inc(LElapsed, 50);
    end;

    if not LBgDone then
    begin
      { 병리적: 네이티브 그레이스풀이 자체 타임아웃(5초)을 넘겨 멈춤 — 하드 정지로 강제 반환시킨다. }
      TSCLog.Instance.Warn(SRes(@SMcpServer_03), 'MCP');
      FHttpServer.Stop;
    end
    else
    if not LGracefulOk then
    begin
      { 배경 스레드는 반환했으나 드레인이 타임아웃(False) — 비마셜 경로와 동일하게 하드 정지로 전환. }
      TSCLog.Instance.Warn(SRes(@SMcpServer_04), 'MCP');
      FHttpServer.Stop;
    end;

    { 배경 스레드가 StopGraceful 에서 실제 반환·종료할 때까지 계속 펌핑하며 대기한다 — 하드 정지가
      파킹 워커를 조인하려 해도 메인이 큐를 계속 서비스하므로 교착하지 않는다. FHttpServer 를 아직
      참조 중인 배경 스레드가 살아있는 동안 해제하면 안 되므로, 종료를 보장한 뒤에 해제한다. }
    while not LBg.Finished do
    begin
      CheckSynchronize(50);
    end;

    LBg.WaitFor;
  finally
    LBg.Free;
  end;

  { 마지막으로 큐에 남은 클로저를 플러시(잔여 UAF 창 최소화)한 뒤 해제한다. }
  CheckSynchronize(0);
  FreeAndNil(FHttpServer);
end;

{$ENDREGION}

end.
