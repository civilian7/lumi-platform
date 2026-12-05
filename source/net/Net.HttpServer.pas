/// <summary>
///   HTTP 서버 래퍼 — 라우터 + 미들웨어 + 람다
/// </summary>
unit Net.HttpServer;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.NetEncoding,
  Net.HttpServer.Api,
  System.JsonDataObjects;
{$ENDREGION}

type
  /// <summary>문자열 키·값 사전. 키가 없으면 기본값을 돌려주는 Get 을 더한다.</summary>
  TSCStringMap = class(TDictionary<string, string>)
  public
    /// <summary>키의 값을 돌려준다. 키가 없으면 ADefault 를 돌려준다.</summary>
    function Get(const AKey: string; const ADefault: string = ''): string;
  end;

  /// <summary>
  ///   업로드된 파일
  /// </summary>
  TSCUploadedFile = record
    FieldName: string;
    FileName: string;
    ContentType: string;
    /// <summary>
    ///   파일 내용. 주의: <b>글자에만 쓸 수 있다</b> — 바이너리는 <see cref="TSCUploadedBinFile"/> 로.
    /// </summary>
    Data: string;
    Size: Integer;
  end;

  /// <summary>
  ///   올라온 파일 하나 — <b>바이트 그대로</b>.
  /// </summary>
  /// <remarks>
  ///   주의: <b>사진·zip 처럼 글자가 아닌 것은 반드시 이쪽을 쓴다.</b>
  ///   <see cref="TSCUploadedFile"/> 의 <c>Data: string</c> 은 네이티브가 UTF-8 로 디코드한
  ///   결과라, 유효한 UTF-8 이 아닌 바이트열이 U+FFFD 로 뭉개진 뒤다 — 되돌릴 수 없다.
  ///   텍스트만 올리는 동안에는 멀쩡해 보여서 더 위험하다.
  /// </remarks>
  TSCUploadedBinFile = record
    FieldName: string;
    FileName: string;
    ContentType: string;
    Data: TBytes;
  end;

  /// <summary>
  ///   HTTP 요청
  /// </summary>
  TSCHttpRequest = record
    ReqId: Integer;
    Method: string;
    Path: string;
    Query: string;
    Headers: string;
    Body: string;
    BodyLen: Integer;
    Params: TSCStringMap;
    Items: TSCStringMap;   // 미들웨어 간 데이터 전달용
    Claims: TObject;
    UserId: string;
    /// <summary>
    ///   붙은 쪽의 IP(<c>192.168.0.7</c>). 알 수 없으면 빈 문자열.
    /// </summary>
    /// <remarks>
    ///   주의: <b>핸들러 안에서만 뜻이 있다</b> — 응답을 보낸 뒤에는 빈 문자열이 온다.
    ///   들고 있어야 하면 <b>복사</b>해 둘 것.
    ///   <para>주의: <b>프록시·로드밸런서 뒤에서는 그 장비의 주소</b>다. 진짜 손님을 알려면
    ///   <c>X-Forwarded-For</c> 를 봐야 하는데 <b>그 헤더는 보내는 쪽이 지어낼 수 있다</b> —
    ///   앞단이 그것을 덮어쓴다고 확신할 때만 믿는다.</para>
    ///   <para>주의: <b>낡은 DLL 에는 이 통로가 없다</b> — 그때는 빈 문자열이다
    ///   (<c>SCHttpHasRemoteAddr</c>).</para>
    /// </remarks>
    function RemoteAddr: string;
    /// <summary>
    ///   쿠키 값 조회
    /// </summary>
    function Cookie(const AName: string): string;
    /// <summary>
    ///   헤더 값 조회
    /// </summary>
    function Header(const AName: string): string;
    /// <summary>
    ///   쿼리 파라미터 조회
    /// </summary>
    function QueryParam(const AName: string): string;
    /// <summary>
    ///   Content-Type 조회
    /// </summary>
    function ContentType: string;
    /// <summary>
    ///   multipart/form-data 파일 파싱
    /// </summary>
    function ParseFiles: TArray<TSCUploadedFile>;
    /// <summary>
    ///   요청 본문을 <b>바이트 그대로</b> 가져온다. 없으면 빈 배열.
    /// </summary>
    /// <remarks>
    ///   주의: <b>핸들러 안에서만 뜻이 있다</b> — 응답을 보내면 그 요청은 사라진다.
    ///   <para>주의: 낡은 <c>sc_httpserver.dll</c> 에는 이 통로가 없다.
    ///   그때는 빈 배열이 온다 — 예외를 던지지 않는다.</para>
    /// </remarks>
    function BodyBytes: TBytes;
    /// <summary>
    ///   multipart/form-data 파일 파싱 — <b>바이너리 안전</b>.
    /// </summary>
    /// <remarks>
    ///   주의: <see cref="ParseFiles"/> 와 달리 <see cref="BodyBytes"/> 위에서 판다.
    ///   사진·zip 을 받는 자리는 반드시 이쪽이다.
    /// </remarks>
    function ParseFilesBin: TArray<TSCUploadedBinFile>;
    /// <summary>
    ///   JSON 바디 파싱 (호출자가 Free)
    /// </summary>
    function BodyAsJson: TJsonObject;
  end;

  /// <summary>
  ///   쿠키 옵션
  /// </summary>
  TSCCookieOption = (coHttpOnly, coSecure, coSameSiteStrict, coSameSiteLax, coSameSiteNone);
  /// <summary>쿠키 옵션의 집합.</summary>
  TSCCookieOptions = set of TSCCookieOption;

  /// <summary>
  ///   HTTP 응답
  /// </summary>
  TSCHttpResponse = record
  private
    FReqId: Integer;
    FHeadersSent: Boolean;
    FCustomHeaders: string;
    FStatusCode: Integer;
    function BuildHeaders: PWideChar;
  public
    /// <summary>
    ///   텍스트 응답 전송
    /// </summary>
    procedure Send(AStatus: Integer; const AContentType, ABody: string); overload;
    /// <summary>
    ///   JSON 응답 전송 (문자열)
    /// </summary>
    procedure Json(AStatus: Integer; const AJson: string); overload;
    /// <summary>
    ///   JSON 응답 전송 (TJsonObject → 직렬화 후 Free)
    /// </summary>
    procedure Json(AStatus: Integer; AObj: TJsonObject); overload;
    /// <summary>
    ///   SSE 스트리밍 응답 시작 (Streamable HTTP)
    /// </summary>
    procedure StartSSE;
    /// <summary>
    ///   SSE 이벤트 전송
    /// </summary>
    procedure SendSSE(const AEvent, AData: string; const AId: string = '');
    /// <summary>
    ///   SSE 스트리밍 응답 종료
    /// </summary>
    procedure EndSSE;
    /// <summary>
    ///   바이너리 응답 전송
    /// </summary>
    procedure SendBinary(AStatus: Integer; const AContentType: string;
      AData: Pointer; ALen: Integer);
    /// <summary>
    ///   리다이렉트
    /// </summary>
    procedure Redirect(AStatus: Integer; const AUrl: string);
    /// <summary>
    ///   빈 응답
    /// </summary>
    procedure NoContent;
    /// <summary>
    ///   커스텀 헤더 추가 (Send 전에 호출)
    /// </summary>
    procedure SetHeader(const AName, AValue: string);
    /// <summary>
    ///   쿠키 설정
    /// </summary>
    /// <param name="AMaxAge">
    ///   초 단위 수명 (-1이면 세션 쿠키)
    /// </param>
    procedure SetCookie(const AName, AValue: string;
      AOptions: TSCCookieOptions = []; AMaxAge: Integer = -1;
      const APath: string = '/');
    /// <summary>
    ///   전송된 응답 상태 코드 (미들웨어 로깅용)
    /// </summary>
    property StatusCode: Integer read FStatusCode;
  end;

  /// <summary>
  ///   SSE 연결
  /// </summary>
  TSCSSEConnection = record
  private
    FConnId: Integer;
  public
    /// <summary>SSE 연결을 서버 안에서 가리키는 번호.</summary>
    property ConnId: Integer read FConnId;
    /// <summary>
    ///   이벤트 전송
    /// </summary>
    procedure Send(const AEvent, AData: string); overload;
    /// <summary>
    ///   이벤트 전송 (ID 포함)
    /// </summary>
    procedure Send(const AEvent, AData, AId: string); overload;
    /// <summary>
    ///   연결 종료
    /// </summary>
    procedure Close;
  end;

  /// <summary>
  ///   WebSocket 메시지 타입
  /// </summary>
  TSCWSMessageType = (wmOpen, wmText, wmBinary, wmClose);

  /// <summary>
  ///   WebSocket 연결
  /// </summary>
  TSCWSConnection = record
  private
    FConnId: Integer;
    function  GetRemoteAddr: string;
    function  GetRemotePort: Integer;
  public
    /// <summary>WebSocket 연결을 서버 안에서 가리키는 번호.</summary>
    property ConnId: Integer read FConnId;

    /// <summary>붙은 쪽의 IP(<c>192.168.0.7</c>). 연결이 끊겼으면 빈 문자열.</summary>
    /// <remarks>
    ///   주의: <b>연결이 맺어질 때 잡아 둔 값</b>이다. civetweb 의 요청 정보는 자기 스레드
    ///   안에서만 뜻이 있어, 나중에 물어보면 이미 늦다.
    ///   주의: <b>프록시·역방향 프록시 뒤라면 그 프록시의 주소</b>다. 원 클라이언트를 알려면
    ///   <c>X-Forwarded-For</c> 를 봐야 하는데, 그 헤더는 <b>보내는 쪽이 지어낼 수 있다</b>.
    /// </remarks>
    property RemoteAddr: string read GetRemoteAddr;

    /// <summary>붙은 쪽의 포트. 연결이 끊겼으면 <c>0</c>.</summary>
    property RemotePort: Integer read GetRemotePort;
    /// <summary>
    ///   텍스트 메시지 전송
    /// </summary>
    procedure Send(const AMessage: string);
    /// <summary>
    ///   바이너리 메시지 전송
    /// </summary>
    procedure SendBinary(AData: Pointer; ALen: Integer);
    /// <summary>
    ///   연결 종료
    /// </summary>
    procedure Close;
  end;

  /// <summary>
  ///   HTTP 라우트 핸들러
  /// </summary>
  TSCHttpRouteHandler = reference to procedure(
    const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);

  /// <summary>
  ///   SSE 연결 핸들러
  /// </summary>
  TSCSSEConnectHandler = reference to procedure(const AConn: TSCSSEConnection);

  /// <summary>
  ///   SSE 연결 해제 핸들러
  /// </summary>
  TSCSSEDisconnectHandler = reference to procedure(AConnId: Integer);

  /// <summary>
  ///   WebSocket 핸들러
  /// </summary>
  TSCWSHandler = reference to procedure(const AConn: TSCWSConnection;
    AMsgType: TSCWSMessageType; const AData: string);

  /// <summary>
  ///   미들웨어 Next 프로시저
  /// </summary>
  TSCNextProc = reference to procedure;

  /// <summary>
  ///   미들웨어
  /// </summary>
  TSCMiddleware = reference to procedure(
    const AReq: TSCHttpRequest; var ARes: TSCHttpResponse; ANext: TSCNextProc);

  /// <summary>
  ///   글로벌 에러 핸들러
  /// </summary>
  TSCErrorHandler = reference to procedure(
    const AReq: TSCHttpRequest; var ARes: TSCHttpResponse; AError: Exception);

  /// <summary>
  ///   인증 결과
  /// </summary>
  TSCAuthResult = record
    Authenticated: Boolean;
    UserId: string;
    ErrorMessage: string;
    Claims: TObject;
  end;

  /// <summary>
  ///   인증 인터페이스
  /// </summary>
  ISCAuth = interface
    ['{A1B2C3D4-E5F6-4A5B-8C9D-0E1F2A3B4C5D}']
    /// <summary>요청의 인증을 검사한다. Authenticated 가 False 면 401 로 거부하고 ErrorMessage 를 응답에 싣는다.</summary>
    function Authenticate(const AReq: TSCHttpRequest): TSCAuthResult;
  end;

  // Forward
  TSCRouteGroup = class;

  /// <summary>
  ///   라우트 컨텍스트 (람다 참조 보관)
  /// </summary>
  TSCRouteContext = class
    Server: TObject; // TSCHttpServer back-reference
    Handler: TSCHttpRouteHandler;
    Auth: ISCAuth;
    constructor Create(AServer: TObject; AHandler: TSCHttpRouteHandler; AAuth: ISCAuth = nil);
  end;

  /// <summary>SSE 라우트의 연결·해제 핸들러를 보관한다 (람다 참조 보관용).</summary>
  TSCSSERouteContext = class
    OnConnect: TSCSSEConnectHandler;
    OnDisconnect: TSCSSEDisconnectHandler;
    constructor Create(AOnConnect: TSCSSEConnectHandler;
      AOnDisconnect: TSCSSEDisconnectHandler);
  end;

  /// <summary>WebSocket 라우트의 핸들러를 보관한다 (람다 참조 보관용).</summary>
  TSCWSRouteContext = class
    Handler: TSCWSHandler;
    constructor Create(AHandler: TSCWSHandler);
  end;

  /// <summary>
  ///   라우트 그룹 등록 콜백
  /// </summary>
  TSCGroupSetup = reference to procedure(const AGroup: TSCRouteGroup);

  /// <summary>
  ///   라우트 그룹
  /// </summary>
  TSCRouteGroup = class
  private
    FServer: TObject; // TSCHttpServer (forward ref)
    FPrefix: string;
    FAuth: ISCAuth;
  public
    constructor Create(AServer: TObject; const APrefix: string; AAuth: ISCAuth);
    /// <summary>그룹 접두어를 붙인 경로로 등록한다. 그룹의 인증도 함께 건다.</summary>
    procedure Route(const AMethod, APattern: string; AHandler: TSCHttpRouteHandler);
  end;

  /// <summary>
  ///   HTTP 서버
  /// </summary>
  TSCHttpServer = class
  private
    FHandle: Integer;
    FPort: Integer;
    FContexts: TObjectList<TObject>;
    FMiddlewares: TList<TSCMiddleware>;
    FGlobalAuth: ISCAuth;
    FExcludePaths: TList<string>;
    FOnError: TSCErrorHandler;

    function IsExcluded(const APath: string): Boolean;
    procedure DispatchHTTP(AReqId: Integer; const AMethod, APath,
      APathParams, AQuery, AHeaders, ABody: string; ABodyLen: Integer;
      AContext: TSCRouteContext);
  public
    constructor Create(APort: Integer = 8080);
    destructor Destroy; override;

    { Configuration }
    /// <summary>HTTPS 인증서와 개인키 파일 경로를 지정한다.</summary>
    procedure SetTLS(const ACertPath, AKeyPath: string);
    /// <summary>URL 접두어 아래 요청을 로컬 폴더의 정적 파일로 응답한다.</summary>
    procedure SetStaticDir(const AUrlPrefix, ALocalPath: string);
    /// <summary>요청 타임아웃을 밀리초 단위로 지정한다.</summary>
    procedure SetTimeout(AMilliseconds: Integer);
    /// <summary>요청을 처리할 스레드 수를 지정한다.</summary>
    procedure SetThreads(ACount: Integer);
    /// <summary>CORS 허용 Origin 을 지정한다.</summary>
    procedure SetCORS(const AAllowOrigin: string);
    /// <summary>서버가 묶을 로컬 주소를 지정한다.</summary>
    procedure SetBindAddress(const AAddress: string);
    /// <summary>
    ///   자동 압축 활성화 (Brotli > gzip, AMinSize=최소 바이트)
    /// </summary>
    procedure SetCompression(AMinSize: Integer = 1024);

    { Router — HTTP }
    /// <summary>메서드·패턴에 핸들러를 등록한다. AAuth 가 nil 이면 전역 인증(UseAuth)을 따른다.</summary>
    procedure Route(const AMethod, APattern: string;
      AHandler: TSCHttpRouteHandler; AAuth: ISCAuth = nil);
    /// <summary>
    ///   GET 단축
    /// </summary>
    procedure Get(const APattern: string; AHandler: TSCHttpRouteHandler);
    /// <summary>
    ///   POST 단축
    /// </summary>
    procedure Post(const APattern: string; AHandler: TSCHttpRouteHandler);
    /// <summary>
    ///   PUT 단축
    /// </summary>
    procedure Put(const APattern: string; AHandler: TSCHttpRouteHandler);
    /// <summary>
    ///   Delete 단축
    /// </summary>
    procedure Delete(const APattern: string; AHandler: TSCHttpRouteHandler);

    { Router — SSE }
    /// <summary>SSE 경로를 등록한다. 연결·해제 때 각각의 핸들러가 호출된다.</summary>
    procedure RouteSSE(const APattern: string;
      AOnConnect: TSCSSEConnectHandler;
      AOnDisconnect: TSCSSEDisconnectHandler = nil);

    { Router — WebSocket }
    /// <summary>WebSocket 경로를 등록한다. 메시지 종류마다 핸들러가 호출된다.</summary>
    procedure RouteWS(const APattern: string; AHandler: TSCWSHandler);

    { Router — Group }
    /// <summary>라우트 그룹을 구성한다. ASetup 안에서 등록한 라우트는 APrefix 접두어와 AAuth 인증을 갖는다.</summary>
    procedure Group(const APrefix: string; AAuth: ISCAuth; ASetup: TSCGroupSetup);

    { Middleware }
    /// <summary>미들웨어를 추가한다. 등록 순서대로 실행된다.</summary>
    procedure UseMiddleware(AMiddleware: TSCMiddleware);
    /// <summary>전역 인증을 지정한다. 라우트에 자체 인증이 없고 제외 경로가 아니면 이 인증을 쓴다.</summary>
    procedure UseAuth(AAuth: ISCAuth);
    /// <summary>
    ///   서버 소유 객체 등록. 서버 해제 시 자동 Free.
    /// </summary>
    procedure OwnObject(AObj: TObject);

    { Auth exclusion }
    /// <summary>전역 인증에서 제외할 경로 패턴을 추가한다. 끝이 <c>*</c> 이면 접두어로 비교한다.</summary>
    procedure ExcludePath(const APattern: string);

    { Server Control }
    /// <summary>서버를 시작한다. 성공하면 True.</summary>
    function Start: Boolean;
    /// <summary>서버를 바로 멈춘다.</summary>
    procedure Stop;
    /// <summary>진행 중인 요청을 ATimeoutMs 밀리초까지 기다린 뒤 서버를 멈춘다.</summary>
    function StopGraceful(ATimeoutMs: Integer = 5000): Boolean;
    /// <summary>서버가 실행 중이면 True.</summary>
    function IsRunning: Boolean;
    /// <summary>마지막 오류 메시지. 없으면 빈 문자열.</summary>
    function GetLastError: string;

    { Error Handler }
    /// <summary>라우트 핸들러가 예외를 던지면 호출된다. 없으면 500 응답을 보낸다.</summary>
    property OnError: TSCErrorHandler read FOnError write FOnError;
    /// <summary>생성할 때 지정한 포트 번호.</summary>
    property Port: Integer read FPort;
    /// <summary>SCHS_* 함수에 넘기는 내부 서버 핸들.</summary>
    property Handle: Integer read FHandle;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,   { GetProcAddress — 낡은 DLL 에 새 함수가 있는지 먼저 본다 }
  System.DllLoader,
  System.Utils;
{$ENDREGION}

{ TSCStringMap }

{$REGION 'TSCStringMap'}
function TSCStringMap.Get(const AKey: string; const ADefault: string): string;
begin
  if not TryGetValue(AKey, Result) then
    Result := ADefault;
end;

{ TSCHttpRequest helpers }

{$ENDREGION}

{$REGION 'TSCHttpRequest'}
function TSCHttpRequest.Header(const AName: string): string;
begin
  Result := '';
  var LLines := Headers.Split([#13#10]);
  var LSearch := AName.ToLower + ':';
  for var LLine in LLines do
  begin
    if LLine.ToLower.StartsWith(LSearch) then
      Exit(LLine.Substring(Length(LSearch)).Trim);
  end;
end;

{ 이 DLL 에 <c>SCHS_GetRemoteAddr</c> 가 있는지. 주의: 한 번만 묻고 기억한다.

  주의: <b>있는지 <u>먼저</u> 확인해야 한다.</b> <c>delayed</c> 임포트가 실패하면 델파이가
    <b>SEH</b>(<c>0xC06D007F</c>)를 던지는데, 그것은 <c>Exception</c> 후손이 아니라
    <c>except on Exception do</c> 를 <b>그냥 통과해 프로세스를 죽인다</b>.
    잡으려 하지 말고 부르기 전에 본다(<c>sc_uia</c> 로 이미 겪은 함정이다).
  주의: <b>낡은 DLL 에는 이 함수가 없다</b> — 그런 DLL 을 쓰는 컴퓨터가 있다. }
var
  { 0 = 아직 안 봤다 · 1 = 있다 · 2 = 없다.
    주의: <b>여러 스레드가 동시에 재도 안전하다</b> — 답이 늘 같으므로 두 번 물어도 무해하다. }
  GRemoteAddrProbe: Integer = 0;

{ 이 DLL 에 <c>SCHS_GetRequestBody</c> 가 있는지. SCHttpHasRemoteAddr 와 같은 이유·같은 방식.
  주의: <b>낡은 DLL 에는 없다</b> — 그때는 없는 채로 조용히 지나가야 한다. }
var
  GRequestBodyProbe: Integer = 0;

function SCHttpHasRequestBody: Boolean;
begin
  if GRequestBodyProbe = 0 then
  begin
    var LLib := GetModuleHandle(SCHttpServerDll);
    if LLib = 0 then
    begin
      LLib := TSCDllLoader.Load(SCHttpServerDll);
    end;

    if (LLib <> 0) and Assigned(GetProcAddress(LLib, 'SCHS_GetRequestBody')) then
    begin
      GRequestBodyProbe := 1;
    end
    else
    begin
      GRequestBodyProbe := 2;
    end;
  end;

  Result := GRequestBodyProbe = 1;
end;

function SCHttpHasRemoteAddr: Boolean;
begin
  if GRemoteAddrProbe = 0 then
  begin
    var LLib := GetModuleHandle(SCHttpServerDll);
    if LLib = 0 then
    begin
      LLib := TSCDllLoader.Load(SCHttpServerDll);
    end;

    if (LLib <> 0) and Assigned(GetProcAddress(LLib, 'SCHS_GetRemoteAddr')) then
    begin
      GRemoteAddrProbe := 1;
    end
    else
    begin
      GRemoteAddrProbe := 2;
    end;
  end;

  Result := GRemoteAddrProbe = 1;
end;

function TSCHttpRequest.RemoteAddr: string;
begin
  Result := '';

  if not SCHttpHasRemoteAddr then
  begin
    Exit;
  end;

  { 주의: DLL 이 준 포인터는 <b>이 요청을 처리하는 동안만</b> 유효하다 — 곧바로 복사한다. }
  var LText := SCHS_GetRemoteAddr(ReqId);
  if LText = nil then
  begin
    Exit;
  end;

  Result := string(LText);
end;

function TSCHttpRequest.Cookie(const AName: string): string;
begin
  Result := '';
  var LCookieHeader := Header('Cookie');
  if LCookieHeader = '' then
  begin
    Exit;
  end;

  var LPairs := LCookieHeader.Split([';']);
  for var LPair in LPairs do
  begin
    var LTrimmed := LPair.Trim;
    var LPos := LTrimmed.IndexOf('=');
    if (LPos > 0) and (LTrimmed.Substring(0, LPos).Trim = AName) then
      Exit(LTrimmed.Substring(LPos + 1).Trim);
  end;
end;

function TSCHttpRequest.QueryParam(const AName: string): string;
begin
  Result := '';
  if Query = '' then
  begin
    Exit;
  end;

  var LPairs := Query.Split(['&']);
  for var LPair in LPairs do
  begin
    var LPos := LPair.IndexOf('=');
    if (LPos > 0) and (TNetEncoding.URL.Decode(LPair.Substring(0, LPos)) = AName) then
      Exit(TNetEncoding.URL.Decode(LPair.Substring(LPos + 1)));
  end;
end;

function TSCHttpRequest.ContentType: string;
begin
  Result := Header('Content-Type');
end;

function TSCHttpRequest.BodyAsJson: TJsonObject;
begin
  if Body.Trim = '' then
    Result := TJsonObject.Create
  else
    Result := TJsonObject.Parse(Body) as TJsonObject;
end;

function TSCHttpRequest.BodyBytes: TBytes;
begin
  Result := nil;

  if not SCHttpHasRequestBody then
  begin
    Exit;
  end;

  var LLen := SCHS_GetRequestBody(ReqId, nil, 0);
  if LLen <= 0 then
  begin
    Exit;
  end;

  SetLength(Result, LLen);

  { 주의: 두 번 부르는 사이에 요청이 사라질 수 있다 — 두 번째 값을 믿고 자른다. }
  var LGot := SCHS_GetRequestBody(ReqId, @Result[0], LLen);
  if LGot <> LLen then
  begin
    SetLength(Result, 0);
  end;
end;

{ 바이트 배열 안에서 부분열을 찾는다(1-based 아님 — 0 부터, 없으면 -1). }
function SCBytesIndexOf(const AHay: TBytes; const ANeedle: TBytes; AFrom: Integer): Integer;
begin
  Result := -1;

  if (Length(ANeedle) = 0) or (Length(AHay) < Length(ANeedle)) then
  begin
    Exit;
  end;

  for var I := AFrom to Length(AHay) - Length(ANeedle) do
  begin
    var LOk := True;

    for var J := 0 to Length(ANeedle) - 1 do
    begin
      if AHay[I + J] <> ANeedle[J] then
      begin
        LOk := False;
        Break;
      end;
    end;

    if LOk then
    begin
      Exit(I);
    end;
  end;
end;

{ Content-Disposition 의 파라미터 하나를 꺼낸다.

  주의: <b>따옴표가 없을 수 있다.</b> 브라우저는 RFC 7578 대로 늘 따옴표를 붙이지만, 다른
  클라이언트는 그렇지 않다 — PowerShell 의 <c>Invoke-WebRequest -Form</c> 은
  <c>name=file; filename=a.dat</c> 처럼 <b>맨값</b>으로 보낸다.
  따옴표만 보는 파서는 그때 <b>파일 이름을 조용히 빈 문자열로</b> 만든다.

  주의: <b>토큰 경계를 본다.</b> 그냥 <c>name=</c> 를 찾으면 <c>filename=</c> 안의 것을 먼저
  집는다 — 파라미터 순서가 뒤바뀐 클라이언트에서 필드명 자리에 파일명이 들어간다.

  주의: <c>filename*=UTF-8''%ED%95%9C</c>(RFC 5987)이 있으면 그쪽이 이긴다 — 비 ASCII 이름을
  그렇게 보내는 클라이언트가 있다. }
function SCDispositionParam(const ADisp, AName: string): string;

  function Decode5987(const AValue: string): string;
  begin
    { charset'lang'pct-encoded — 마지막 작은따옴표 뒤가 값이다. }
    var LAt := AValue.LastIndexOf('''');
    if LAt < 0 then
    begin
      Exit(AValue);
    end;

    var LEnc := AValue.Substring(LAt + 1);
    var LBytes: TBytes := [];
    var I := 0;

    while I < Length(LEnc) do
    begin
      if (LEnc[I + 1] = '%') and (I + 2 < Length(LEnc)) then
      begin
        var LHex := LEnc.Substring(I + 1, 2);
        var LB := 0;
        if TryStrToInt('$' + LHex, LB) then
        begin
          LBytes := LBytes + [Byte(LB)];
          Inc(I, 3);

          Continue;
        end;
      end;

      LBytes := LBytes + TEncoding.UTF8.GetBytes(LEnc[I + 1]);
      Inc(I);
    end;

    Result := TEncoding.UTF8.GetString(LBytes);
  end;

  function Find(const AKey: string): Integer;
  begin
    { 앞이 문자열 처음이거나 구분자(;·공백)여야 그 파라미터다. }
    var LFrom := 0;

    while True do
    begin
      Result := ADisp.IndexOf(AKey, LFrom);
      if Result < 0 then
      begin
        Exit;
      end;

      if Result = 0 then
      begin
        Exit;
      end;

      var LPrev := ADisp.Chars[Result - 1];
      if CharInSet(LPrev, [';', ' ', #9]) then
      begin
        Exit;
      end;

      LFrom := Result + 1;
    end;
  end;

  function ValueAt(APos: Integer; AKeyLen: Integer): string;
  begin
    var LRest := ADisp.Substring(APos + AKeyLen);

    if LRest.StartsWith('"') then
    begin
      LRest := LRest.Substring(1);
      var LEnd := LRest.IndexOf('"');
      if LEnd < 0 then
      begin
        Exit(LRest);
      end;

      Exit(LRest.Substring(0, LEnd));
    end;

    var LEnd := LRest.IndexOf(';');
    if LEnd < 0 then
    begin
      Exit(LRest.Trim);
    end;

    Result := LRest.Substring(0, LEnd).Trim;
  end;

begin
  Result := '';

  { RFC 5987 확장이 있으면 그쪽이 이긴다. }
  var LPos := Find(AName + '*=');
  if LPos >= 0 then
  begin
    Exit(Decode5987(ValueAt(LPos, Length(AName) + 2)));
  end;

  LPos := Find(AName + '=');
  if LPos >= 0 then
  begin
    Result := ValueAt(LPos, Length(AName) + 1);
  end;
end;

function TSCHttpRequest.ParseFilesBin: TArray<TSCUploadedBinFile>;
begin
  Result := [];

  var LCT := ContentType;
  if not LCT.Contains('multipart/form-data') then
  begin
    Exit;
  end;

  var LPos := LCT.IndexOf('boundary=');
  if LPos < 0 then
  begin
    Exit;
  end;

  var LRaw := BodyBytes;
  if Length(LRaw) = 0 then
  begin
    Exit;
  end;

  { 경계는 ASCII 다(RFC 2046) — 바이트로 바꿔 놓고 바이트만 다룬다. }
  var LBoundary := TEncoding.ANSI.GetBytes('--' + LCT.Substring(LPos + 9).Trim([' ', '"']));
  var LCrLf2 := TBytes.Create(13, 10, 13, 10);

  var LAt := SCBytesIndexOf(LRaw, LBoundary, 0);
  while LAt >= 0 do
  begin
    var LPartStart := LAt + Length(LBoundary);
    var LNext := SCBytesIndexOf(LRaw, LBoundary, LPartStart);

    var LPartEnd := LNext;
    if LPartEnd < 0 then
    begin
      LPartEnd := Length(LRaw);
    end;

    var LSep := SCBytesIndexOf(LRaw, LCrLf2, LPartStart);
    if (LSep >= 0) and (LSep < LPartEnd) then
    begin
      { 머리는 ASCII 범위라 그대로 디코드해도 안전하다. }
      var LHeadBytes := Copy(LRaw, LPartStart, LSep - LPartStart);
      var LHead := TEncoding.UTF8.GetString(LHeadBytes);

      var LDataStart := LSep + 4;
      var LDataEnd := LPartEnd;

      { 경계 앞의 CRLF 는 구분자이지 내용이 아니다. }
      if (LDataEnd - 2 >= LDataStart) and (LRaw[LDataEnd - 2] = 13) and (LRaw[LDataEnd - 1] = 10) then
      begin
        LDataEnd := LDataEnd - 2;
      end;

      var LDisp := '';
      for var LLine in LHead.Split([#13#10]) do
      begin
        if LLine.ToLower.StartsWith('content-disposition:') then
        begin
          LDisp := LLine;
        end;
      end;

      if LDisp.Contains('filename=') then
      begin
        var LFile := Default(TSCUploadedBinFile);

        LFile.FieldName := SCDispositionParam(LDisp, 'name');
        LFile.FileName := SCDispositionParam(LDisp, 'filename');

        for var LLine in LHead.Split([#13#10]) do
        begin
          if LLine.ToLower.StartsWith('content-type:') then
          begin
            LFile.ContentType := LLine.Substring(13).Trim;
          end;
        end;

        if LDataEnd > LDataStart then
        begin
          LFile.Data := Copy(LRaw, LDataStart, LDataEnd - LDataStart);
        end;

        Result := Result + [LFile];
      end;
    end;

    LAt := LNext;
  end;
end;

function TSCHttpRequest.ParseFiles: TArray<TSCUploadedFile>;
var
  LCT, LBoundary, LDisp, LHeaders, LData: string;
  LParts: TArray<string>;
  LBoundaryPos, LSep, LNamePos, LFilePos, LEndPos, I: Integer;
  LFile: TSCUploadedFile;
begin
  Result := [];
  LCT := ContentType;
  if not LCT.Contains('multipart/form-data') then
  begin
    Exit;
  end;

  LBoundaryPos := LCT.IndexOf('boundary=');
  if LBoundaryPos < 0 then
  begin
    Exit;
  end;

  LBoundary := '--' + LCT.Substring(LBoundaryPos + 9).Trim([' ', '"']);

  LParts := Body.Split([LBoundary]);
  for I := 0 to High(LParts) do
  begin
    if (LParts[I] = '') or (LParts[I] = '--'#13#10) or (LParts[I].StartsWith('--')) then
      Continue;

    LSep := LParts[I].IndexOf(#13#10#13#10);
    if LSep < 0 then
    begin
      Continue;
    end;

    LHeaders := LParts[I].Substring(0, LSep);
    LData := LParts[I].Substring(LSep + 4);
    if LData.EndsWith(#13#10) then
      LData := LData.Substring(0, LData.Length - 2);

    LFile := Default(TSCUploadedFile);
    LDisp := '';
    for var LLine in LHeaders.Split([#13#10]) do
    begin
      if LLine.ToLower.StartsWith('content-disposition:') then
        LDisp := LLine
      else
      if LLine.ToLower.StartsWith('content-type:') then
        LFile.ContentType := LLine.Substring(14).Trim;
    end;

    if LDisp = '' then
    begin
      Continue;
    end;

    LNamePos := LDisp.IndexOf('name="');
    if LNamePos >= 0 then
    begin
      LEndPos := LDisp.IndexOf('"', LNamePos + 6);
      if LEndPos > 0 then
        LFile.FieldName := LDisp.Substring(LNamePos + 6, LEndPos - LNamePos - 6);
    end;

    LFilePos := LDisp.IndexOf('filename="');
    if LFilePos >= 0 then
    begin
      LEndPos := LDisp.IndexOf('"', LFilePos + 10);
      if LEndPos > 0 then
        LFile.FileName := LDisp.Substring(LFilePos + 10, LEndPos - LFilePos - 10);
    end;

    LFile.Data := LData;
    LFile.Size := Length(LData);
    Result := Result + [LFile];
  end;
end;

{ TSCHttpResponse }

{$ENDREGION}

{$REGION 'TSCHttpResponse'}
function TSCHttpResponse.BuildHeaders: PWideChar;
begin
  if FCustomHeaders = '' then
    Result := nil
  else
    Result := PWideChar(FCustomHeaders);
end;

procedure TSCHttpResponse.SetHeader(const AName, AValue: string);
begin
  FCustomHeaders := FCustomHeaders + AName + ': ' + AValue + #13#10;
end;

procedure TSCHttpResponse.SetCookie(const AName, AValue: string;
  AOptions: TSCCookieOptions; AMaxAge: Integer; const APath: string);
begin
  var LCookie := AName + '=' + AValue;
  if APath <> '' then
    LCookie := LCookie + '; Path=' + APath;
  if AMaxAge >= 0 then
    LCookie := LCookie + '; Max-Age=' + AMaxAge.ToString;
  if coHttpOnly in AOptions then
    LCookie := LCookie + '; HttpOnly';
  if coSecure in AOptions then
    LCookie := LCookie + '; Secure';
  if coSameSiteStrict in AOptions then
    LCookie := LCookie + '; SameSite=Strict'
  else
  if coSameSiteLax in AOptions then
    LCookie := LCookie + '; SameSite=Lax'
  else
  if coSameSiteNone in AOptions then
    LCookie := LCookie + '; SameSite=None';
  FCustomHeaders := FCustomHeaders + 'Set-Cookie: ' + LCookie + #13#10;
end;

procedure TSCHttpResponse.Send(AStatus: Integer; const AContentType, ABody: string);
begin
  if FHeadersSent then
  begin
    Exit;
  end;

  FHeadersSent := True;
  FStatusCode := AStatus;
  SCHS_Respond(FReqId, AStatus, PWideChar(AContentType), BuildHeaders, PWideChar(ABody));
end;

procedure TSCHttpResponse.Json(AStatus: Integer; const AJson: string);
begin
  Send(AStatus, 'application/json', AJson);
end;

procedure TSCHttpResponse.Json(AStatus: Integer; AObj: TJsonObject);
begin
  try
    Send(AStatus, 'application/json', AObj.ToJSON);
  finally
    AObj.Free;
  end;
end;

procedure TSCHttpResponse.StartSSE;
begin
  if FHeadersSent then
  begin
    Exit;
  end;

  FHeadersSent := True;
  FStatusCode := 200;
  SCHS_RespondSSEStart(FReqId, BuildHeaders);
end;

procedure TSCHttpResponse.SendSSE(const AEvent, AData: string; const AId: string);
begin
  SCHS_RespondSSESend(FReqId, PWideChar(AEvent), PWideChar(AData),
    PWideChar(AId));
end;

procedure TSCHttpResponse.EndSSE;
begin
  SCHS_RespondSSEEnd(FReqId);
end;

procedure TSCHttpResponse.NoContent;
begin
  Send(204, 'text/plain', '');
end;

procedure TSCHttpResponse.Redirect(AStatus: Integer; const AUrl: string);
begin
  if FHeadersSent then
  begin
    Exit;
  end;

  SetHeader('Location', AUrl);
  FHeadersSent := True;
  FStatusCode := AStatus;
  SCHS_Respond(FReqId, AStatus, PWideChar('text/plain'), BuildHeaders, nil);
end;

procedure TSCHttpResponse.SendBinary(AStatus: Integer; const AContentType: string;
  AData: Pointer; ALen: Integer);
begin
  if FHeadersSent then
  begin
    Exit;
  end;

  FHeadersSent := True;
  FStatusCode := AStatus;
  SCHS_RespondBinary(FReqId, AStatus, PWideChar(AContentType), BuildHeaders, AData, ALen);
end;

{ TSCSSEConnection }

{$ENDREGION}

{$REGION 'TSCSSEConnection'}
procedure TSCSSEConnection.Send(const AEvent, AData: string);
begin
  SCHS_SSESend(FConnId, PWideChar(AEvent), PWideChar(AData));
end;

procedure TSCSSEConnection.Send(const AEvent, AData, AId: string);
begin
  SCHS_SSESendEx(FConnId, PWideChar(AEvent), PWideChar(AData), PWideChar(AId));
end;

procedure TSCSSEConnection.Close;
begin
  SCHS_SSEClose(FConnId);
end;

{ TSCWSConnection }

{$ENDREGION}

{$REGION 'TSCWSConnection'}
procedure TSCWSConnection.Send(const AMessage: string);
begin
  SCHS_WSSend(FConnId, PWideChar(AMessage));
end;

procedure TSCWSConnection.SendBinary(AData: Pointer; ALen: Integer);
begin
  SCHS_WSSendBinary(FConnId, AData, ALen);
end;

procedure TSCWSConnection.Close;
begin
  SCHS_WSClose(FConnId);
end;

function TSCWSConnection.GetRemoteAddr: string;
begin
  { 주의: DLL 이 준 포인터는 <b>연결이 살아 있는 동안만</b> 유효하다 — 여기서 곧바로
    복사한다. 보관해 두면 연결이 끊긴 뒤 죽은 메모리를 읽는다. }
  var LText := SCHS_WSGetRemoteAddr(FConnId);
  if LText = nil then
  begin
    Exit('');
  end;

  Result := string(LText);
end;

function TSCWSConnection.GetRemotePort: Integer;
begin
  Result := SCHS_WSGetRemotePort(FConnId);
end;

{ TSCRouteContext }

{$ENDREGION}

{$REGION 'TSCRouteContext'}
constructor TSCRouteContext.Create(AServer: TObject; AHandler: TSCHttpRouteHandler; AAuth: ISCAuth);
begin
  inherited Create;
  Server := AServer;
  Handler := AHandler;
  Auth := AAuth;
end;

{ TSCSSERouteContext }

{$ENDREGION}

{$REGION 'TSCSSERouteContext'}
constructor TSCSSERouteContext.Create(AOnConnect: TSCSSEConnectHandler;
  AOnDisconnect: TSCSSEDisconnectHandler);
begin
  inherited Create;
  OnConnect := AOnConnect;
  OnDisconnect := AOnDisconnect;
end;

{ TSCWSRouteContext }

{$ENDREGION}

{$REGION 'TSCWSRouteContext'}
constructor TSCWSRouteContext.Create(AHandler: TSCWSHandler);
begin
  inherited Create;
  Handler := AHandler;
end;

{ TSCRouteGroup }

{$ENDREGION}

{$REGION 'TSCRouteGroup'}
constructor TSCRouteGroup.Create(AServer: TObject; const APrefix: string; AAuth: ISCAuth);
begin
  inherited Create;
  FServer := AServer;
  FPrefix := APrefix;
  FAuth := AAuth;
end;

procedure TSCRouteGroup.Route(const AMethod, APattern: string;
  AHandler: TSCHttpRouteHandler);
begin
  TSCHttpServer(FServer).Route(AMethod, FPrefix + APattern, AHandler, FAuth);
end;

{ Helper: Build JSON error response with proper escaping }

function ErrorJson(const AMessage: string): string;
begin
Result := BuildJson(
  procedure(LObj: TJsonObject)
  begin
    LObj.S['error'] := AMessage;
  end);
end;
{ Helper: Parse "key=value\r\n" pairs into TSCStringMap }

function ParseParams(const AParams: string): TSCStringMap;
begin
  Result := TSCStringMap.Create;
  if AParams = '' then
  begin
    Exit;
  end;

  var LLines := AParams.Split([#13#10]);
  for var LLine in LLines do
  begin
    if LLine = '' then
    begin
      Continue;
    end;

    var LPos := LLine.IndexOf('=');
    if LPos > 0 then
      Result.AddOrSetValue(LLine.Substring(0, LPos), LLine.Substring(LPos + 1));
  end;
end;

{ stdcall callbacks — bridge DLL → Delphi lambdas }

procedure StdcallHTTPCallback(AReqId: Integer; AMethod, APath, APathParams,
  AQuery, AHeaders, ABody: PWideChar; ABodyLen: Integer;
  AUserData: Pointer); stdcall;
begin
  var LCtx := TSCRouteContext(AUserData);

  // Delegate to server's DispatchHTTP (middleware + auth chain)
  if Assigned(LCtx.Server) then
  begin
    TSCHttpServer(LCtx.Server).DispatchHTTP(AReqId,
      string(AMethod), string(APath), string(APathParams),
      string(AQuery), string(AHeaders), string(ABody), ABodyLen, LCtx);
  end;
end;

procedure StdcallSSEConnectCallback(AConnId: Integer; APath, APathParams,
  AQuery, AHeaders: PWideChar; AUserData: Pointer); stdcall;
begin
  var LCtx := TSCSSERouteContext(AUserData);
  var LConn: TSCSSEConnection;
  LConn.FConnId := AConnId;

  if Assigned(LCtx.OnConnect) then
    LCtx.OnConnect(LConn);
end;

procedure StdcallSSEDisconnectCallback(AConnId: Integer;
  AUserData: Pointer); stdcall;
begin
  var LCtx := TSCSSERouteContext(AUserData);
  if Assigned(LCtx.OnDisconnect) then
    LCtx.OnDisconnect(AConnId);
end;

procedure StdcallWSCallback(AConnId: Integer; AData: PWideChar;
  ADataLen: Integer; AMsgType: Integer; AUserData: Pointer); stdcall;
begin
  var LCtx := TSCWSRouteContext(AUserData);
  var LConn: TSCWSConnection;
  LConn.FConnId := AConnId;

  var LMsgType: TSCWSMessageType;
  case AMsgType of
    0: LMsgType := wmOpen;
    1: LMsgType := wmText;
    2: LMsgType := wmBinary;
  else
    LMsgType := wmClose;
  end;

  var LData := '';
  if (AData <> nil) then
  begin
    case AMsgType of
      1: LData := string(AData);                              // text: wchar_t*
      2: SetString(LData, PAnsiChar(AData), ADataLen);        // binary: raw bytes as AnsiString→string
    end;
  end;

  LCtx.Handler(LConn, LMsgType, LData);
end;

{ TSCHttpServer }

{$ENDREGION}

{$REGION 'TSCHttpServer'}
constructor TSCHttpServer.Create(APort: Integer);
begin
  inherited Create;
  FPort := APort;
  FContexts := TObjectList<TObject>.Create(True);
  FMiddlewares := TList<TSCMiddleware>.Create;
  FExcludePaths := TList<string>.Create;
  FHandle := SCHS_Create;
  SCHS_SetPort(FHandle, FPort);
end;

destructor TSCHttpServer.Destroy;
begin
  if IsRunning then
    Stop;
  SCHS_Destroy(FHandle);
  FExcludePaths.Free;
  FMiddlewares.Free;
  FContexts.Free;
  inherited;
end;

procedure TSCHttpServer.SetTLS(const ACertPath, AKeyPath: string);
begin
  SCHS_SetTLS(FHandle, PWideChar(ACertPath), PWideChar(AKeyPath));
end;

procedure TSCHttpServer.SetStaticDir(const AUrlPrefix, ALocalPath: string);
begin
  SCHS_SetStaticDir(FHandle, PWideChar(AUrlPrefix), PWideChar(ALocalPath));
end;

procedure TSCHttpServer.SetTimeout(AMilliseconds: Integer);
begin
  SCHS_SetTimeout(FHandle, AMilliseconds);
end;

procedure TSCHttpServer.SetThreads(ACount: Integer);
begin
  SCHS_SetThreads(FHandle, ACount);
end;

procedure TSCHttpServer.SetCORS(const AAllowOrigin: string);
begin
  Net.HttpServer.Api.SCHS_SetCORS(FHandle, PWideChar(AAllowOrigin));
end;

procedure TSCHttpServer.SetBindAddress(const AAddress: string);
begin
  SCHS_SetBindAddress(FHandle, PWideChar(AAddress));
end;

procedure TSCHttpServer.SetCompression(AMinSize: Integer);
begin
  SCHS_SetCompression(FHandle, AMinSize);
end;

procedure TSCHttpServer.Get(const APattern: string; AHandler: TSCHttpRouteHandler);
begin
  Route('GET', APattern, AHandler);
end;

procedure TSCHttpServer.Post(const APattern: string; AHandler: TSCHttpRouteHandler);
begin
  Route('POST', APattern, AHandler);
end;

procedure TSCHttpServer.Put(const APattern: string; AHandler: TSCHttpRouteHandler);
begin
  Route('PUT', APattern, AHandler);
end;

procedure TSCHttpServer.Delete(const APattern: string; AHandler: TSCHttpRouteHandler);
begin
  Route('DELETE', APattern, AHandler);
end;

function TSCHttpServer.IsExcluded(const APath: string): Boolean;
begin
  for var LPattern in FExcludePaths do
  begin
    if LPattern.EndsWith('*') then
    begin
      if APath.StartsWith(LPattern.Substring(0, LPattern.Length - 1)) then
        Exit(True);
    end
    else
    if APath = LPattern then
      Exit(True);
  end;
  Result := False;
end;

procedure TSCHttpServer.DispatchHTTP(AReqId: Integer; const AMethod, APath,
  APathParams, AQuery, AHeaders, ABody: string; ABodyLen: Integer;
  AContext: TSCRouteContext);
begin
  var LReq: TSCHttpRequest;
  LReq.ReqId := AReqId;
  LReq.Method := AMethod;
  LReq.Path := APath;
  LReq.Query := AQuery;
  LReq.Headers := AHeaders;
  LReq.Body := ABody;
  LReq.BodyLen := ABodyLen;
  LReq.Params := ParseParams(APathParams);
  LReq.Items := TSCStringMap.Create;
  LReq.Claims := nil;
  LReq.UserId := '';

  var LRes: TSCHttpResponse;
  LRes.FReqId := AReqId;
  LRes.FHeadersSent := False;
  LRes.FCustomHeaders := '';

  try
    try
      // Auth (route-specific or global)
      var LAuth: ISCAuth := AContext.Auth;
      if (LAuth = nil) and Assigned(FGlobalAuth) and not IsExcluded(APath) then
        LAuth := FGlobalAuth;

      if Assigned(LAuth) then
      begin
        var LResult := LAuth.Authenticate(LReq);
        if not LResult.Authenticated then
        begin
          LRes.Json(401, ErrorJson(LResult.ErrorMessage));
          Exit;
        end;
        LReq.UserId := LResult.UserId;
        LReq.Claims := LResult.Claims;
      end;

      // Middleware chain
      if FMiddlewares.Count > 0 then
      begin
        var LIndex := 0;
        var LNext: TSCNextProc;
        LNext := procedure
        begin
          Inc(LIndex);
          if LIndex < FMiddlewares.Count then
            FMiddlewares[LIndex](LReq, LRes, LNext)
          else
            AContext.Handler(LReq, LRes);
        end;
        FMiddlewares[0](LReq, LRes, LNext);
      end
      else
        AContext.Handler(LReq, LRes);
    except
      on E: Exception do
      begin
        if Assigned(FOnError) then
          FOnError(LReq, LRes, E)
        else
        if not LRes.FHeadersSent then
          LRes.Json(500, ErrorJson('Internal Server Error'));
      end;
    end;
  finally
    LReq.Items.Free;
    LReq.Params.Free;
  end;
end;

procedure TSCHttpServer.Route(const AMethod, APattern: string;
  AHandler: TSCHttpRouteHandler; AAuth: ISCAuth);
begin
  var LCtx := TSCRouteContext.Create(Self, AHandler, AAuth);
  FContexts.Add(LCtx);
  SCHS_Route(FHandle, PWideChar(AMethod), PWideChar(APattern),
    @StdcallHTTPCallback, Pointer(LCtx));
end;

procedure TSCHttpServer.RouteSSE(const APattern: string;
  AOnConnect: TSCSSEConnectHandler; AOnDisconnect: TSCSSEDisconnectHandler);
begin
  var LCtx := TSCSSERouteContext.Create(AOnConnect, AOnDisconnect);
  FContexts.Add(LCtx);
  SCHS_RouteSSE(FHandle, PWideChar(APattern),
    @StdcallSSEConnectCallback, @StdcallSSEDisconnectCallback, Pointer(LCtx));
end;

procedure TSCHttpServer.RouteWS(const APattern: string; AHandler: TSCWSHandler);
begin
  var LCtx := TSCWSRouteContext.Create(AHandler);
  FContexts.Add(LCtx);
  SCHS_RouteWS(FHandle, PWideChar(APattern),
    @StdcallWSCallback, Pointer(LCtx));
end;

procedure TSCHttpServer.Group(const APrefix: string; AAuth: ISCAuth;
  ASetup: TSCGroupSetup);
begin
  var LGroup := TSCRouteGroup.Create(Self, APrefix, AAuth);
  try
    ASetup(LGroup);
  finally
    LGroup.Free;
  end;
end;

procedure TSCHttpServer.UseMiddleware(AMiddleware: TSCMiddleware);
begin
  FMiddlewares.Add(AMiddleware);
end;

procedure TSCHttpServer.OwnObject(AObj: TObject);
begin
  if AObj <> nil then
    FContexts.Add(AObj);
end;

procedure TSCHttpServer.UseAuth(AAuth: ISCAuth);
begin
  FGlobalAuth := AAuth;
end;

procedure TSCHttpServer.ExcludePath(const APattern: string);
begin
  FExcludePaths.Add(APattern);
end;

function TSCHttpServer.Start: Boolean;
begin
  Result := SCHS_Start(FHandle) = 1;
end;

procedure TSCHttpServer.Stop;
begin
  SCHS_Stop(FHandle);
end;

function TSCHttpServer.StopGraceful(ATimeoutMs: Integer): Boolean;
begin
  Result := SCHS_StopGraceful(FHandle, ATimeoutMs) = 1;
end;

function TSCHttpServer.IsRunning: Boolean;
begin
  Result := SCHS_IsRunning(FHandle) = 1;
end;

function TSCHttpServer.GetLastError: string;
begin
  var LErr := SCHS_GetLastError(FHandle);
  if LErr <> nil then
    Result := string(LErr)
  else
    Result := '';
end;

{$ENDREGION}

initialization
  { 주의: sc_httpserver.dll 의 콜백(StdcallHTTPCallback·StdcallSSE*·StdcallWSCallback)은
    <b>civetweb 이 만든 연결 워커 스레드</b>에서 온다 — sc_httpserver.cpp 가
    mg_set_request_handler 로 핸들러를 걸고, civetweb 이 제 스레드 풀에서 부른다.
    그 스레드는 BeginThread/TThread 를 거치지 않으므로 RTL 이 IsMultiThread 를 세워 주지
    않는다 — 그런데 콜백 본문은 PWideChar 인자 일곱 개를 전부 <b>델파이 문자열로 만들고</b>
    (string(AMethod)…), 그 뒤 라우팅·미들웨어가 딕셔너리·객체를 더 만든다.
    IsMultiThread 가 False 면 FastMM 이 잠금을 통째로 건너뛰므로, 메인 스레드와 이 워커들이
    같은 블록을 동시에 받아 힙이 깨진다. 증상은 원인에서 멀리 떨어져 나온다
    (SysGetMem 안의 AV · CheckSynchronize 의 EInvalidPointer · VMT 가 0 인 갓 만든 객체).
    이 유닛이 링크됐다는 것은 그 콜백을 쓸 수 있다는 뜻이므로 여기서 세운다
    (Net.Http.Fluent·SCUia.Events·System.ThreadPoolExt 이 같은 까닭으로 같은 일을 한다). }
  System.IsMultiThread := True;

end.
