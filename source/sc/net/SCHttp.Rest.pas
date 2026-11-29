/// <summary>
///   범용 REST 클라이언트 — base URL + 인증 전략 + 토큰 자동 갱신.
///     <c>SCHttp.Client</c> 위에 얹은 thin layer. 대부분 REST API 호출 패턴 한 단위로 처리.
/// </summary>
/// <remarks>
///   <list type="bullet">
///     <item>Base URL + path 결합, default header, 인증 전략 자동 적용</item>
///     <item>단축 verb sync (Get/Post/...) + async</item>
///     <item>인증 전략(<c>TSCRestAuthProc</c>): Bearer/ApiKey/Basic 정적 + OAuth2 자동갱신 + 사용자 정의 (HMAC 등)</item>
///     <item>JSON 양방향 매핑 (<c>SCJsonMapper</c>) — <c>PostJsonObject</c>/<c>PostJson&lt;T&gt;</c></item>
///   </list>
/// </remarks>
unit SCHttp.Rest;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.DateUtils,
  System.NetEncoding,
  System.Diagnostics,
  Winapi.Windows,
  SCJson,
  SCHttp.Client;
{$ENDREGION}

resourcestring
  STokenFetcherReturnedEmptyToken = 'Token fetcher 가 빈 토큰 반환';
  SOAuth2ClientCredentialsFailed = 'OAuth2 client_credentials 실패 [%d]: %s';
  SOAuth2ResponseNotJsonObject = 'OAuth2 응답이 JSON object 아님: ';
  SOAuth2PasswordFailed = 'OAuth2 password 실패 [%d]: %s';
  SPasswordLoginFailed = 'Password login 실패 [%d]: %s';
  SLoginResponseNotJsonObject = 'Login 응답이 JSON object 아님: ';
  SLoginResponseTokenPathMissing = 'Login 응답에 토큰 경로 "%s" 없음: %s';
  STokenFetcherReturnedEmptyResult = 'Token fetcher 가 빈 결과 반환';
  SSessionLoginFailed = 'Session 로그인 실패 [%d]: %s';
  SLoginResponseHeaderMissing = '로그인 응답에 헤더 "%s" 없음';
  SSessionResponseNotJsonObject = 'Session 응답이 JSON object 아님: ';
  SSessionResponsePathMissing = 'Session 응답에 경로 "%s" 없음: %s';

type
  /// <summary>
  ///   REST 호출 실패 예외. 토큰 획득·로그인 응답 파싱 실패 시 발생한다.
  /// </summary>
  ESCRestError = class(Exception);

  /// <summary>
  ///   매 요청 직전 호출되어 request 에 인증 헤더 등을 추가.
  /// </summary>
  TSCRestAuthProc = reference to procedure(ARequest: ISCHttpClientRequest);

  /// <summary>
  ///   로깅 훅 — 요청 직전/응답 직후 통지 (audit/debug).
  ///     AKind: 'req' 또는 'resp'. AStatus: 응답 시 HTTP code, 요청 시 0.
  /// </summary>
  TSCRestLogProc = reference to procedure(const AKind, AMethod, AUrl: string; AStatus: Integer; AElapsedMs: Double);

  /// <summary>
  ///   Retry 정책 — 응답 status 와 시도 횟수로 재시도 여부/대기시간 결정.
  ///     ARetryAfterSec: 응답의 Retry-After 헤더(없으면 0). 반환 ms (0=재시도 안 함).
  /// </summary>
  TSCRestRetryProc = reference to function(AStatus, AAttempt, ARetryAfterSec: Integer): Integer;

  /// <summary>
  ///   form key-value pair (PostForm 등에 사용).
  /// </summary>
  TSCFormPair = record
    Name: string;
    Value: string;
    /// <summary>
    ///   이름과 값으로 TSCFormPair 를 만든다.
    /// </summary>
    class function Pair(const AName, AValue: string): TSCFormPair; static;
  end;

  /// <summary>
  ///   범용 REST 클라이언트.
  /// </summary>
  ISCRestClient = interface
    ['{A3F1E2B7-9C4D-4E8F-B2A1-5D7E1F3C8A22}']
    /// <summary>
    ///   기본 URL 지정. 이후 요청의 path 가 이 URL 뒤에 결합된다.
    /// </summary>
    procedure SetBaseUrl(const AUrl: string);
    /// <summary>
    ///   인증 전략 지정. 매 요청 직전 AProc 가 헤더를 추가한다. nil 이면 인증 없이 보낸다.
    /// </summary>
    procedure SetAuth(const AProc: TSCRestAuthProc);
    /// <summary>
    ///   모든 요청에 자동 적용될 default header 추가/덮어쓰기.
    /// </summary>
    procedure SetDefaultHeader(const AName, AValue: string);
    /// <summary>
    ///   연결·송신·수신 타임아웃(ms) 지정. 하위 HTTP 클라이언트에 전달된다.
    /// </summary>
    procedure SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
    /// <summary>
    ///   User-Agent 헤더 값 지정. 하위 HTTP 클라이언트에 전달된다.
    /// </summary>
    procedure SetUserAgent(const AValue: string);
    /// <summary>
    ///   로깅 훅 등록 — 모든 요청/응답 통지.
    /// </summary>
    procedure SetLogger(const AProc: TSCRestLogProc);
    /// <summary>
    ///   재시도 정책 등록. 미설정 시 <c>DefaultRetryPolicy</c> 사용
    ///     (429/503 만 backoff 재시도, 최대 3회).
    /// </summary>
    procedure SetRetryPolicy(const AProc: TSCRestRetryProc);
    /// <summary>
    ///   NewRequest 가 사용할 default HTTP 메서드. 기본 GET.
    ///     "모든 호출이 POST" 형 RPC-style API(키움/KIS/일부 금융 등)에서 <c>hmPost</c> 권장.
    /// </summary>
    procedure SetDefaultMethod(AValue: TSCHttpMethod);

    /// <summary>
    ///   base URL + path 결합 + default header + 인증 적용된 빌더 반환.
    ///     호출자가 추가 .Header(), .Body() 등 chain 후 .Send/SendAsync.
    /// </summary>
    function NewRequest(const APath: string): ISCHttpClientRequest;

    { ─ 단축 verb (sync) ─ }
    /// <summary>
    ///   GET 요청. 재시도 정책을 적용한다.
    /// </summary>
    function Get(const APath: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function Post(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PUT 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function Put(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PATCH 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function Patch(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   DELETE 요청 (본문 없음). 재시도 정책을 적용한다.
    /// </summary>
    function Delete(const APath: string): ISCHttpClientResponse;

    { ─ JSON 편의 (sync) ─ }
    /// <summary>
    ///   POST 요청. ABody 를 application/json 으로 보낸다.
    /// </summary>
    function PostJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PUT 요청. ABody 를 application/json 으로 보낸다.
    /// </summary>
    function PutJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청. AObj 를 JSON 으로 직렬화해 보낸다.
    /// </summary>
    function PostJsonObject(const APath: string; const AObj: TJsonObject): ISCHttpClientResponse;

    { ─ form-urlencoded (로그인/legacy API) ─ }
    /// <summary>
    ///   application/x-www-form-urlencoded POST. 값은 URL-encode 자동.
    /// </summary>
    function PostForm(const APath: string; const AFields: TArray<TSCFormPair>): ISCHttpClientResponse;

    { ─ 파일 다운로드 (인증/default header 자동 적용) ─ }
    /// <summary>
    ///   동기 파일 다운로드. base URL + 인증 헤더 자동 적용. 성공 시 True.
    /// </summary>
    function Download(const APath, ADestPath: string): Boolean; overload;
    /// <summary>
    ///   비동기 파일 다운로드 + 진행률 콜백 (메인 VCL 스레드).
    ///     AProgress(받음 bytes, 전체 bytes) — 전체 미상 시 -1.
    ///     AComplete(성공) — 다운로드 완료 후 1회.
    /// </summary>
    procedure Download(const APath, ADestPath: string; const AProgress: TSCHttpProgress; const AComplete: TProc<Boolean>); overload;

    { ─ POST-only RPC API 단축 (default method 무관, 항상 POST) ─ }
    /// <summary>
    ///   POST 요청 단축. method 명시 없이 항상 POST. body 는 raw text.
    /// </summary>
    function Call(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST + JSON 자동 (Content-Type 헤더 포함).
    /// </summary>
    function CallJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST + TJsonObject 직렬화.
    /// </summary>
    function CallJsonObject(const APath: string; const AObj: TJsonObject): ISCHttpClientResponse;
    /// <summary>
    ///   POST + JSON 비동기.
    /// </summary>
    procedure CallJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);

    { ─ 비동기 (메인 스레드 콜백) ─ }
    /// <summary>
    ///   GET 비동기 요청. 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure GetAsync(const APath: string; const ACallback: TProc<ISCHttpClientResponse>);
    /// <summary>
    ///   POST 비동기 요청 (raw text). 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure PostAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
    /// <summary>
    ///   POST 비동기 요청 (application/json). 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure PostJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
  end;

  /// <summary>
  ///   구현체. <c>TSCRestClient.New</c> 로 인터페이스 획득.
  /// </summary>
  TSCRestClient = class(TInterfacedObject, ISCRestClient)
  strict private
    FAuth: TSCRestAuthProc;
    FBaseUrl: string;
    FDefaultMethod: TSCHttpMethod;
    FDefaults: TSCHttpHeaders;
    FHttp: ISCHttpClient;
    FLogger: TSCRestLogProc;
    FRetry: TSCRestRetryProc;

    function SendWithRetry(const ABuilder: TFunc<ISCHttpClientRequest>; const AMethod, AUrl: string): ISCHttpClientResponse;
  public
    constructor Create(const ABaseUrl: string);
    destructor Destroy; override;

    /// <summary>
    ///   새 인스턴스(인터페이스). 클래스 변수 없이 한 줄 사용 가능.
    ///     예: <c>TSCRestClient.New('https://api.example.com').Get('/users');</c>
    /// </summary>
    class function New(const ABaseUrl: string = ''): ISCRestClient; static;

    /// <summary>
    ///   기본 URL 지정. 이후 요청의 path 가 이 URL 뒤에 결합된다.
    /// </summary>
    procedure SetBaseUrl(const AUrl: string);
    /// <summary>
    ///   인증 전략 지정. 매 요청 직전 AProc 가 헤더를 추가한다. nil 이면 인증 없이 보낸다.
    /// </summary>
    procedure SetAuth(const AProc: TSCRestAuthProc);
    /// <summary>
    ///   모든 요청에 자동 적용될 default header 추가/덮어쓰기.
    /// </summary>
    procedure SetDefaultHeader(const AName, AValue: string);
    /// <summary>
    ///   연결·송신·수신 타임아웃(ms) 지정. 하위 HTTP 클라이언트에 전달된다.
    /// </summary>
    procedure SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
    /// <summary>
    ///   User-Agent 헤더 값 지정. 하위 HTTP 클라이언트에 전달된다.
    /// </summary>
    procedure SetUserAgent(const AValue: string);
    /// <summary>
    ///   로깅 훅 등록. 모든 요청 전후에 호출된다.
    /// </summary>
    procedure SetLogger(const AProc: TSCRestLogProc);
    /// <summary>
    ///   재시도 정책 설정. 429/503 등에서 정책이 반환한 대기시간만큼 대기 후 재시도합니다.
    /// </summary>
    /// <remarks>
    ///   재시도 대기는 <b>호출한 스레드에서 Sleep</b> 으로 수행되어 그동안 해당 스레드를 블로킹합니다.
    ///     동기 전송 메서드(<c>Get</c>/<c>Post</c>/<c>Put</c>/<c>Patch</c>/<c>Delete</c> 등)는
    ///     이 정책이 설정된 경우 재시도 동안 호출 스레드를 멈추므로, UI 멈춤을 피하려면
    ///     메인 스레드가 아닌 워커 스레드에서 호출해야 합니다.
    /// </remarks>
    procedure SetRetryPolicy(const AProc: TSCRestRetryProc);
    /// <summary>
    ///   기본 HTTP 메서드 지정. NewRequest 와 그 결과 빌더의 기본값이 된다.
    /// </summary>
    procedure SetDefaultMethod(AValue: TSCHttpMethod);

    /// <summary>
    ///   base URL + path 결합, default header, 인증을 적용한 빌더를 만든다. 메서드는 SetDefaultMethod 값.
    /// </summary>
    function  NewRequest(const APath: string): ISCHttpClientRequest;
    /// <summary>
    ///   GET 요청. 재시도 정책을 적용한다.
    /// </summary>
    function  Get(const APath: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  Post(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PUT 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  Put(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PATCH 요청. ABody 를 raw text 로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  Patch(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   DELETE 요청 (본문 없음). 재시도 정책을 적용한다.
    /// </summary>
    function  Delete(const APath: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청. ABody 를 application/json 으로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  PostJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   PUT 요청. ABody 를 application/json 으로 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  PutJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청. AObj 를 JSON 으로 직렬화해 보낸다. 재시도 정책을 적용한다.
    /// </summary>
    function  PostJsonObject(const APath: string; const AObj: TJsonObject): ISCHttpClientResponse;
    /// <summary>
    ///   application/x-www-form-urlencoded POST. 필드 이름·값은 URL 인코딩된다. 재시도 정책을 적용한다.
    /// </summary>
    function  PostForm(const APath: string; const AFields: TArray<TSCFormPair>): ISCHttpClientResponse;
    /// <summary>
    ///   동기 파일 다운로드. NewRequest 가 만든 URL·헤더를 그대로 넘긴다. 성공 시 True.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    function  Download(const APath, ADestPath: string): Boolean; overload;
    /// <summary>
    ///   비동기 파일 다운로드. 진행률·완료 콜백은 메인 스레드에서 호출된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure Download(const APath, ADestPath: string; const AProgress: TSCHttpProgress; const AComplete: TProc<Boolean>); overload;
    /// <summary>
    ///   POST 요청 (raw text). 메서드는 항상 POST 이며 SetDefaultMethod 와 무관하다. 재시도 정책을 적용한다.
    /// </summary>
    function  Call(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청 (application/json). 메서드는 항상 POST 이다. 재시도 정책을 적용한다.
    /// </summary>
    function  CallJson(const APath, ABody: string): ISCHttpClientResponse;
    /// <summary>
    ///   POST 요청 (TJsonObject 직렬화). 메서드는 항상 POST 이다. 재시도 정책을 적용한다.
    /// </summary>
    function  CallJsonObject(const APath: string; const AObj: TJsonObject): ISCHttpClientResponse;
    /// <summary>
    ///   GET 비동기 요청. 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure GetAsync(const APath: string; const ACallback: TProc<ISCHttpClientResponse>);
    /// <summary>
    ///   POST 비동기 요청 (raw text). 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure PostAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
    /// <summary>
    ///   POST 비동기 요청 (application/json). 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure PostJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
    /// <summary>
    ///   POST 비동기 요청 (application/json, 메서드 항상 POST). 응답은 ACallback 으로 메인 스레드에서 전달된다.
    ///     주의: 재시도 정책은 적용되지 않는다.
    /// </summary>
    procedure CallJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
  end;

/// <summary>
///   기본 retry 정책 — 429/503 만 exponential backoff 재시도 (최대 3회).
///     Retry-After 헤더가 있으면 우선 사용, 없으면 2^attempt 초.
/// </summary>
function DefaultRetryPolicy: TSCRestRetryProc;

{ ============================================================
  인증 전략 헬퍼 — 클로저 반환. ISCRestClient.SetAuth 에 전달.
  OAuth2 등 stateful 전략은 내부 ref-counted 객체로 capture.
  ============================================================ }

/// <summary>
///   정적 Bearer 토큰. <c>Authorization: Bearer &lt;token&gt;</c>
/// </summary>
function RestBearer(const AToken: string): TSCRestAuthProc;

/// <summary>
///   매번 ATokenGetter 를 호출하여 최신 토큰 사용. refresh 책임은 호출자.
/// </summary>
function RestBearerDynamic(const ATokenGetter: TFunc<string>): TSCRestAuthProc;

/// <summary>
///   API Key 를 헤더로. 예: <c>RestApiKey('X-API-Key', 'abc...')</c>
/// </summary>
function RestApiKey(const AHeaderName, AKey: string): TSCRestAuthProc;

/// <summary>
///   HTTP Basic auth.
/// </summary>
function RestBasic(const AUser, APass: string): TSCRestAuthProc;

/// <summary>
///   OAuth2 Client Credentials grant — 토큰 자동 발급/갱신.
///     첫 요청 시 <c>ATokenUrl</c> 에 POST(form) 해서 <c>access_token</c>/<c>expires_in</c> 획득.
///     <c>AExpireSafetyMs</c> 만큼 만료 전 자동 갱신. thread-safe.
/// </summary>
function RestOAuth2ClientCredentials(
  const ATokenUrl, AClientId, AClientSecret: string;
  const AScope: string = '';
  AExpireSafetyMs: Integer = 30000): TSCRestAuthProc;

/// <summary>
///   OAuth2 Password grant — username/password 로 access_token 발급/자동 갱신.
///     POST form: grant_type=password &amp; username &amp; password (+선택 scope/client_id/secret).
///     응답 표준: {access_token, expires_in, ...}.
/// </summary>
function RestOAuth2Password(
  const ATokenUrl, AUsername, APassword: string;
  const AScope: string = '';
  const AClientId: string = '';
  const AClientSecret: string = '';
  AExpireSafetyMs: Integer = 30000): TSCRestAuthProc;

/// <summary>
///   임의 JSON 로그인 — POST loginUrl 에 JSON body 전송, 응답에서 token 추출.
///     비표준 인증 endpoint(회사 내부 SSO, 한국 증권 API 등) 호환.
///     <c>ABodyTemplate</c> 안 <c>{user}</c>/<c>{pass}</c> placeholder 가 치환됨.
///     <c>ATokenPath</c>/<c>AExpiresInPath</c>: 응답 JSON 의 점-구분 경로
///     (예: <c>access_token</c>, <c>data.token</c>, <c>result.access</c>).
///     expires_in 누락 시 1시간 가정.
/// </summary>
/// <param name="ATokenHeader">
///   기본 'Authorization'. KIS 처럼 다른 헤더면 명시.
/// </param>
/// <param name="ATokenPrefix">
///   기본 'Bearer '. 비우면 토큰 그대로.
/// </param>
function RestPasswordJsonLogin(
  const ALoginUrl, AUsername, APassword: string;
  const ABodyTemplate: string = '{"username":"{user}","password":"{pass}"}';
  const ATokenPath: string = 'access_token';
  const AExpiresInPath: string = 'expires_in';
  AExpireSafetyMs: Integer = 30000;
  const ATokenHeader: string = 'Authorization';
  const ATokenPrefix: string = 'Bearer '): TSCRestAuthProc;

/// <summary>
///   완전 사용자 정의 토큰 페치 — caching + 자동 갱신 인프라만 사용.
///     <c>AFetcher</c> 가 (token, validSec) 반환. token caching/expiry/race-safe 는 wrapper.
///     예: KIS, Binance HMAC, 자체 SSO 등 비표준 endpoint.
/// </summary>
function RestTokenAuth(
  const AFetcher: TFunc<TArray<string>>;  // [token, expiresInSecAsStr]
  AExpireSafetyMs: Integer = 30000;
  const AHeaderName: string = 'Authorization';
  const APrefix: string = 'Bearer '): TSCRestAuthProc;

/// <summary>
///   세션 로그인 — 로그인 응답의 <b>헤더</b>에서 세션 ID 추출, 이후 요청에 자동 첨부.
///     많은 legacy 서버: POST /login → 응답 Header <c>X-Session-Id: ...</c> 또는 <c>Set-Cookie</c>.
/// </summary>
/// <param name="ALoginUrl">
///   로그인 endpoint
/// </param>
/// <param name="AUsername">
///   사용자명
/// </param>
/// <param name="APassword">
///   비밀번호
/// </param>
/// <param name="ASessionHeaderIn">
///   응답에서 추출할 헤더명(예: X-Session-Id / X-Auth-Token / Set-Cookie)
/// </param>
/// <param name="ASessionHeaderOut">
///   이후 요청에 첨부할 헤더명(빈 = 응답 헤더명과 동일).
///     Set-Cookie 추출 시 보통 ASessionHeaderOut = 'Cookie'
/// </param>
/// <param name="ABodyTemplate">
///   로그인 body 템플릿 — {user}/{pass} 치환
/// </param>
/// <param name="AValidityMs">
///   세션 유효 추정 시간(ms). 이 시간 지나면 자동 재로그인. 기본 30분
/// </param>
function RestSessionHeader(
  const ALoginUrl, AUsername, APassword: string;
  const ASessionHeaderIn: string = 'X-Session-Id';
  const ASessionHeaderOut: string = '';
  const ABodyTemplate: string = '{"username":"{user}","password":"{pass}"}';
  AValidityMs: Integer = 30 * 60 * 1000): TSCRestAuthProc;

/// <summary>
///   세션 로그인 — 로그인 응답의 <b>JSON body</b>에서 세션 ID 추출 후 헤더로 첨부.
///     예: POST /login → {"sessionId":"abc..."} → 이후 요청에 <c>X-Session-Id: abc...</c>.
/// </summary>
/// <param name="ASessionPath">
///   응답 JSON 의 점-구분 경로 (예: sessionId, data.token, result.session)
/// </param>
/// <param name="ASessionHeaderOut">
///   이후 요청에 첨부할 헤더명
/// </param>
function RestSessionJson(
  const ALoginUrl, AUsername, APassword: string;
  const ASessionPath: string = 'sessionId';
  const ASessionHeaderOut: string = 'X-Session-Id';
  const ABodyTemplate: string = '{"username":"{user}","password":"{pass}"}';
  AValidityMs: Integer = 30 * 60 * 1000;
  const ATokenPrefix: string = ''): TSCRestAuthProc;

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

{ ============================================================
  TSCFormPair
  ============================================================ }

class function TSCFormPair.Pair(const AName, AValue: string): TSCFormPair;
begin
  Result.Name := AName;
  Result.Value := AValue;
end;

{ ============================================================
  Default retry policy — 429/503 만 exponential backoff (최대 3회).
  ============================================================ }
function DefaultRetryPolicy: TSCRestRetryProc;
begin
  Result :=
    function(AStatus, AAttempt, ARetryAfterSec: Integer): Integer
    begin
      if (AStatus <> 429) and (AStatus <> 503) then
        Exit(0);
      if AAttempt >= 3 then
        Exit(0);
      if ARetryAfterSec > 0 then
        Result := ARetryAfterSec * 1000
      else
        Result := (1 shl AAttempt) * 1000;  // 1s, 2s, 4s
    end;
end;

{ ============================================================
  TSCRestClient
  ============================================================ }

constructor TSCRestClient.Create(const ABaseUrl: string);
begin
  inherited Create;
  FHttp := TSCHttpClient.New;
  FBaseUrl := ABaseUrl;
  FDefaults := TSCHttpHeaders.Create;
  FRetry := DefaultRetryPolicy();
  FDefaultMethod := hmGet;
end;

destructor TSCRestClient.Destroy;
begin
  FDefaults.Free;
  inherited;
end;

class function TSCRestClient.New(const ABaseUrl: string): ISCRestClient;
begin
  Result := TSCRestClient.Create(ABaseUrl);
end;

procedure TSCRestClient.SetBaseUrl(const AUrl: string);
begin
  FBaseUrl := AUrl;
end;

procedure TSCRestClient.SetAuth(const AProc: TSCRestAuthProc);
begin
  FAuth := AProc;
end;

procedure TSCRestClient.SetDefaultHeader(const AName, AValue: string);
begin
  FDefaults.SetValue(AName, AValue);
end;

procedure TSCRestClient.SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
begin
  FHttp.SetTimeouts(AConnectMs, ASendMs, ARecvMs);
end;

procedure TSCRestClient.SetUserAgent(const AValue: string);
begin
  FHttp.SetUserAgent(AValue);
end;

procedure TSCRestClient.SetLogger(const AProc: TSCRestLogProc);
begin
  FLogger := AProc;
end;

procedure TSCRestClient.SetRetryPolicy(const AProc: TSCRestRetryProc);
begin
  FRetry := AProc;
end;

procedure TSCRestClient.SetDefaultMethod(AValue: TSCHttpMethod);
begin
  FDefaultMethod := AValue;
end;

// 로그 + retry 적용 sync 전송. 빌더 함수가 매 시도마다 새 ISCHttpClientRequest 반환.
// (인터페이스 ref 가 재사용되면 안 됨 — Send 후 한 번만 사용 가정)
function TSCRestClient.SendWithRetry(const ABuilder: TFunc<ISCHttpClientRequest>; const AMethod, AUrl: string): ISCHttpClientResponse;
begin
  if Assigned(FLogger) then
    FLogger('req', AMethod, AUrl, 0, 0);

  var LAttempt := 0;
  while True do
  begin
    var LSw := TStopwatch.StartNew;
    Result := ABuilder().Send;
    LSw.Stop;

    if Assigned(FLogger) then
      FLogger('resp', AMethod, AUrl, Result.StatusCode, LSw.Elapsed.TotalMilliseconds);

    if not Assigned(FRetry) then
      Exit;

    var LRetryAfter := StrToIntDef(Result.GetHeader('Retry-After'), 0);
    var LWaitMs := FRetry(Result.StatusCode, LAttempt, LRetryAfter);
    if LWaitMs <= 0 then
      Exit;

    Sleep(LWaitMs);
    Inc(LAttempt);
  end;
end;

function TSCRestClient.NewRequest(const APath: string): ISCHttpClientRequest;
begin
  // base + path 결합 — 슬래시 한 번만
  var LUrl: string;
  if APath = '' then
    LUrl := FBaseUrl
  else
  if (FBaseUrl <> '') and (FBaseUrl[Length(FBaseUrl)] = '/') and (APath[1] = '/') then
    LUrl := FBaseUrl + Copy(APath, 2, MaxInt)
  else
  if (FBaseUrl <> '') and (FBaseUrl[Length(FBaseUrl)] <> '/') and (APath[1] <> '/') then
    LUrl := FBaseUrl + '/' + APath
  else
    LUrl := FBaseUrl + APath;

  Result := FHttp.NewRequest.Url(LUrl).Method(FDefaultMethod);

  // default headers
  for var LName in FDefaults.Names do
    Result.Header(LName, FDefaults.GetValue(LName));

  // 인증 (매 요청 직전 — 토큰 자동 갱신/세션 헤더 등 트리거)
  if Assigned(FAuth) then
    FAuth(Result);
end;

function TSCRestClient.Get(const APath: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmGet);
    end,
    'GET', APath);
end;

function TSCRestClient.Post(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).Body(ABody);
    end,
    'POST', APath);
end;

function TSCRestClient.Put(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPut).Body(ABody);
    end,
    'PUT', APath);
end;

function TSCRestClient.Patch(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPatch).Body(ABody);
    end,
    'PATCH', APath);
end;

function TSCRestClient.Delete(const APath: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmDelete);
    end,
    'DELETE', APath);
end;

function TSCRestClient.PostJson(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).Json(ABody);
    end,
    'POST', APath);
end;

function TSCRestClient.PutJson(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPut).Json(ABody);
    end,
    'PUT', APath);
end;

function TSCRestClient.PostJsonObject(const APath: string;
  const AObj: TJsonObject): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).JsonObject(AObj);
    end,
    'POST', APath);
end;

function TSCRestClient.PostForm(const APath: string;
  const AFields: TArray<TSCFormPair>): ISCHttpClientResponse;
begin
  // application/x-www-form-urlencoded — URL-encode 자동
  var LBody := TStringBuilder.Create;
  try
    for var I := 0 to High(AFields) do
    begin
      if I > 0 then
        LBody.Append('&');
      LBody.Append(TNetEncoding.URL.Encode(AFields[I].Name));
      LBody.Append('=');
      LBody.Append(TNetEncoding.URL.Encode(AFields[I].Value));
    end;

    var LBodyStr := LBody.ToString;
    Result := SendWithRetry(
      function: ISCHttpClientRequest
      begin
        Result := NewRequest(APath).Method(hmPost)
          .ContentType('application/x-www-form-urlencoded')
          .Body(LBodyStr);
      end,
      'POST', APath);
  finally
    LBody.Free;
  end;
end;

// 다운로드 — base URL + 인증 헤더 자동 적용. NewRequest 로 빌더 만들면 그것의
// URL/Headers 를 그대로 raw download API 에 전달 (sc_http.dll 의 DownloadSync/Download).
function TSCRestClient.Download(const APath, ADestPath: string): Boolean;
begin
  var LReq := NewRequest(APath);  // url + default headers + auth 적용된 빌더
  Result := FHttp.Download(LReq.GetUrl, ADestPath, LReq.GetHeadersString);
end;

procedure TSCRestClient.Download(const APath, ADestPath: string; const AProgress: TSCHttpProgress; const AComplete: TProc<Boolean>);
begin
  var LReq := NewRequest(APath);
  FHttp.Download(LReq.GetUrl, ADestPath, AProgress, AComplete,
    LReq.GetHeadersString);
end;

function TSCRestClient.Call(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).Body(ABody);
    end,
    'POST', APath);
end;

function TSCRestClient.CallJson(const APath, ABody: string): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).Json(ABody);
    end,
    'POST', APath);
end;

function TSCRestClient.CallJsonObject(const APath: string; const AObj: TJsonObject): ISCHttpClientResponse;
begin
  Result := SendWithRetry(
    function: ISCHttpClientRequest
    begin
      Result := NewRequest(APath).Method(hmPost).JsonObject(AObj);
    end,
    'POST', APath);
end;

procedure TSCRestClient.CallJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
begin
  NewRequest(APath).Method(hmPost).Json(ABody).SendAsync(ACallback);
end;

// PostFile (multipart) 는 ISCHttpClientResponse factory 노출 필요 — 다음 사이클로 보류.

procedure TSCRestClient.GetAsync(const APath: string; const ACallback: TProc<ISCHttpClientResponse>);
begin
  NewRequest(APath).Method(hmGet).SendAsync(ACallback);
end;

procedure TSCRestClient.PostAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
begin
  NewRequest(APath).Method(hmPost).Body(ABody).SendAsync(ACallback);
end;

procedure TSCRestClient.PostJsonAsync(const APath, ABody: string; const ACallback: TProc<ISCHttpClientResponse>);
begin
  NewRequest(APath).Method(hmPost).Json(ABody).SendAsync(ACallback);
end;

{ ============================================================
  인증 전략 헬퍼
  ============================================================ }

function RestBearer(const AToken: string): TSCRestAuthProc;
begin
  Result :=
    procedure(R: ISCHttpClientRequest)
    begin
      R.Header('Authorization', 'Bearer ' + AToken);
    end;
end;

function RestBearerDynamic(const ATokenGetter: TFunc<string>): TSCRestAuthProc;
begin
  Result :=
    procedure(R: ISCHttpClientRequest)
    begin
      R.Header('Authorization', 'Bearer ' + ATokenGetter());
    end;
end;

function RestApiKey(const AHeaderName, AKey: string): TSCRestAuthProc;
begin
  Result :=
    procedure(R: ISCHttpClientRequest)
    begin
      R.Header(AHeaderName, AKey);
    end;
end;

function RestBasic(const AUser, APass: string): TSCRestAuthProc;
begin
  Result :=
    procedure(R: ISCHttpClientRequest)
    begin
      R.BasicAuth(AUser, APass);
    end;
end;

{ ──────────────────────────────────────────────────────────────
  공통 token cache (stateful, thread-safe, auto-refresh).
  Fetcher 만 다른 다양한 인증 전략의 기반.
  ────────────────────────────────────────────────────────────── }
type
  /// <summary>
  ///   토큰 fetch 콜백 — (token, expiresInSec) 반환.
  ///     expiresInSec <= 0 이면 1시간 가정.
  /// </summary>
  TTokenFetchProc = reference to procedure(out AToken: string; out AExpiresInSec: Integer);

  ITokenState = interface
    ['{F5C7B8D9-3E2A-4F1C-9B6A-8E1D5F7C2B33}']
    function GetToken: string;
  end;

  TTokenState = class(TInterfacedObject, ITokenState)
  strict private
    FLock: TCriticalSection;
    FToken: string;
    FExpiresAt: TDateTime;
    FSafetyMs: Integer;
    FFetcher: TTokenFetchProc;

    procedure RefreshLocked;
  public
    constructor Create(const AFetcher: TTokenFetchProc; ASafetyMs: Integer);
    destructor Destroy; override;
    function GetToken: string;
  end;

constructor TTokenState.Create(const AFetcher: TTokenFetchProc; ASafetyMs: Integer);
begin
  inherited Create;

  FLock := TCriticalSection.Create;
  FFetcher := AFetcher;
  FSafetyMs := ASafetyMs;
end;

destructor TTokenState.Destroy;
begin
  FLock.Free;

  inherited;
end;

procedure TTokenState.RefreshLocked;
var
  LToken: string;
  LExpiresIn: Integer;
begin
  LToken := '';
  LExpiresIn := 0;
  FFetcher(LToken, LExpiresIn);
  if LToken = '' then
    raise ESCRestError.Create(SRes(@STokenFetcherReturnedEmptyToken));

  if LExpiresIn <= 0 then
    LExpiresIn := 3600;

  FToken := LToken;
  FExpiresAt := IncSecond(Now, LExpiresIn);
end;

function TTokenState.GetToken: string;
begin
  FLock.Enter;
  try
    if (FToken = '')
       or (Now >= FExpiresAt)
       or (MilliSecondsBetween(Now, FExpiresAt) < FSafetyMs) then
      RefreshLocked;
    Result := FToken;
  finally
    FLock.Leave;
  end;
end;

// 캐시 + 자동 갱신 위에 인증 헤더 추가하는 공통 builder.
function BuildAuthFromState(const AState: ITokenState; const AHeaderName, APrefix: string): TSCRestAuthProc;
begin
  Result :=
    procedure(R: ISCHttpClientRequest)
    begin
      R.Header(AHeaderName, APrefix + AState.GetToken);
    end;
end;

{ ──────────────────────────────────────────────────────────────
  Helper — 응답 JSON 에서 점-구분 경로로 값 추출.
  ────────────────────────────────────────────────────────────── }
function ExtractJsonStr(const ARoot: TJsonObject; const APath: string): string;
begin
  if ARoot.Contains(APath) then
    Result := ARoot.S[APath]
  else
    Result := '';
end;

function ExtractJsonInt(const ARoot: TJsonObject; const APath: string; ADefault: Integer): Integer;
begin
  if not ARoot.Contains(APath) then
  begin
    Exit(ADefault);
  end;

  case ARoot.Types[APath] of
    jdtInt, jdtLong, jdtFloat:
      Result := ARoot.I[APath];
  else
    Result := StrToIntDef(ARoot.S[APath], ADefault);
  end;
end;

{ ──────────────────────────────────────────────────────────────
  Auth helpers — 모두 TTokenState + 다른 fetcher 조합.
  ────────────────────────────────────────────────────────────── }

function RestOAuth2ClientCredentials(
  const ATokenUrl, AClientId, AClientSecret: string;
  const AScope: string;
  AExpireSafetyMs: Integer): TSCRestAuthProc;
var
  LState: ITokenState;
begin
  var LFetcher: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LForm :=
        'grant_type=client_credentials' +
        '&client_id=' + TNetEncoding.URL.Encode(AClientId) +
        '&client_secret=' + TNetEncoding.URL.Encode(AClientSecret);
      if AScope <> '' then
        LForm := LForm + '&scope=' + TNetEncoding.URL.Encode(AScope);

      var LResp := TSCHttpClient.New.NewRequest
        .Method(hmPost).Url(ATokenUrl)
        .ContentType('application/x-www-form-urlencoded')
        .Body(LForm).Send;

      if not LResp.IsSuccess then
        raise ESCRestError.Create(SRes(@SOAuth2ClientCredentialsFailed,
          [LResp.StatusCode, LResp.Body]));

      var LJ := LResp.AsJsonObject;
      if LJ = nil then
        raise ESCRestError.Create(SRes(@SOAuth2ResponseNotJsonObject) + LResp.Body);

      try
        AToken := ExtractJsonStr(LJ, 'access_token');
        AExpiresInSec := ExtractJsonInt(LJ, 'expires_in', 3600);
      finally
        LJ.Free;
      end;
    end;
  LState := TTokenState.Create(LFetcher, AExpireSafetyMs);
  Result := BuildAuthFromState(LState, 'Authorization', 'Bearer ');
end;

function RestOAuth2Password(
  const ATokenUrl, AUsername, APassword: string;
  const AScope, AClientId, AClientSecret: string;
  AExpireSafetyMs: Integer): TSCRestAuthProc;
var
  LState: ITokenState;
begin
  var LFetcher: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LForm :=
        'grant_type=password' +
        '&username=' + TNetEncoding.URL.Encode(AUsername) +
        '&password=' + TNetEncoding.URL.Encode(APassword);
      if AScope <> '' then
        LForm := LForm + '&scope=' + TNetEncoding.URL.Encode(AScope);

      if AClientId <> '' then
        LForm := LForm + '&client_id=' + TNetEncoding.URL.Encode(AClientId);

      if AClientSecret <> '' then
        LForm := LForm + '&client_secret=' + TNetEncoding.URL.Encode(AClientSecret);

      var LResp := TSCHttpClient.New.NewRequest
        .Method(hmPost).Url(ATokenUrl)
        .ContentType('application/x-www-form-urlencoded')
        .Body(LForm).Send;

      if not LResp.IsSuccess then
        raise ESCRestError.Create(SRes(@SOAuth2PasswordFailed,
          [LResp.StatusCode, LResp.Body]));

      var LJ := LResp.AsJsonObject;
      if LJ = nil then
        raise ESCRestError.Create(SRes(@SOAuth2ResponseNotJsonObject) + LResp.Body);

      try
        AToken := ExtractJsonStr(LJ, 'access_token');
        AExpiresInSec := ExtractJsonInt(LJ, 'expires_in', 3600);
      finally
        LJ.Free;
      end;
    end;

  LState := TTokenState.Create(LFetcher, AExpireSafetyMs);
  Result := BuildAuthFromState(LState, 'Authorization', 'Bearer ');
end;

// JSON template 의 {user}/{pass} placeholder 를 URL/JSON 안전하게 치환.
function FillTemplate(const ATemplate, AUser, APass: string): string;
begin
  // JSON-safe escape — 따옴표/역슬래시만 처리 (RFC 7159 기본)
  var LUserEsc := StringReplace(AUser, '\', '\\', [rfReplaceAll]);
  LUserEsc := StringReplace(LUserEsc, '"', '\"', [rfReplaceAll]);
  var LPassEsc := StringReplace(APass, '\', '\\', [rfReplaceAll]);
  LPassEsc := StringReplace(LPassEsc, '"', '\"', [rfReplaceAll]);
  Result := StringReplace(ATemplate, '{user}', LUserEsc, [rfReplaceAll]);
  Result := StringReplace(Result, '{pass}', LPassEsc, [rfReplaceAll]);
end;

function RestPasswordJsonLogin(
  const ALoginUrl, AUsername, APassword: string;
  const ABodyTemplate, ATokenPath, AExpiresInPath: string;
  AExpireSafetyMs: Integer;
  const ATokenHeader, ATokenPrefix: string): TSCRestAuthProc;
var
  LState: ITokenState;
begin
  var LFetcher: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LBody := FillTemplate(ABodyTemplate, AUsername, APassword);
      var LResp := TSCHttpClient.New.NewRequest
        .Method(hmPost).Url(ALoginUrl)
        .Json(LBody).Send;

      if not LResp.IsSuccess then
        raise ESCRestError.Create(SRes(@SPasswordLoginFailed, [LResp.StatusCode, LResp.Body]));

      var LJ := LResp.AsJsonObject;
      if LJ = nil then
        raise ESCRestError.Create(SRes(@SLoginResponseNotJsonObject) + LResp.Body);

      try
        AToken := ExtractJsonStr(LJ, ATokenPath);
        if AToken = '' then
          raise ESCRestError.Create(SRes(@SLoginResponseTokenPathMissing, [ATokenPath, LResp.Body]));
        AExpiresInSec := ExtractJsonInt(LJ, AExpiresInPath, 3600);
      finally
        LJ.Free;
      end;
    end;
  LState := TTokenState.Create(LFetcher, AExpireSafetyMs);
  Result := BuildAuthFromState(LState, ATokenHeader, ATokenPrefix);
end;

function RestTokenAuth(
  const AFetcher: TFunc<TArray<string>>;
  AExpireSafetyMs: Integer;
  const AHeaderName, APrefix: string): TSCRestAuthProc;
var
  LState: ITokenState;
begin
  var LAdapter: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LArr := AFetcher();
      if Length(LArr) < 1 then
        raise ESCRestError.Create(SRes(@STokenFetcherReturnedEmptyResult));

      AToken := LArr[0];
      if Length(LArr) >= 2 then
        AExpiresInSec := StrToIntDef(LArr[1], 0)
      else
        AExpiresInSec := 0;
    end;

  LState := TTokenState.Create(LAdapter, AExpireSafetyMs);
  Result := BuildAuthFromState(LState, AHeaderName, APrefix);
end;

function RestSessionHeader(
  const ALoginUrl, AUsername, APassword: string;
  const ASessionHeaderIn, ASessionHeaderOut: string;
  const ABodyTemplate: string;
  AValidityMs: Integer): TSCRestAuthProc;
var
  LState: ITokenState;
  LOutHeader: string;
begin
  LOutHeader := ASessionHeaderOut;
  if LOutHeader = '' then
    LOutHeader := ASessionHeaderIn;

  var LFetcher: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LBody := FillTemplate(ABodyTemplate, AUsername, APassword);
      var LResp := TSCHttpClient.New.NewRequest
        .Method(hmPost)
        .Url(ALoginUrl)
        .Json(LBody)
        .Send;

      if not LResp.IsSuccess then
        raise ESCRestError.Create(SRes(@SSessionLoginFailed, [LResp.StatusCode, LResp.Body]));

      AToken := LResp.GetHeader(ASessionHeaderIn);
      if AToken = '' then
        raise ESCRestError.Create(SRes(@SLoginResponseHeaderMissing, [ASessionHeaderIn]));

      // 만료 정보 없음 — AValidityMs 캡처하여 expires 적용
      AExpiresInSec := AValidityMs div 1000;
    end;

  LState := TTokenState.Create(LFetcher, 5000);  // 5초 전에 갱신
  // prefix 없음 — 세션 ID 그대로 헤더 값
  Result := BuildAuthFromState(LState, LOutHeader, '');
end;

function RestSessionJson(
  const ALoginUrl, AUsername, APassword: string;
  const ASessionPath, ASessionHeaderOut, ABodyTemplate: string;
  AValidityMs: Integer;
  const ATokenPrefix: string): TSCRestAuthProc;
var
  LState: ITokenState;
begin
  var LFetcher: TTokenFetchProc :=
    procedure(out AToken: string; out AExpiresInSec: Integer)
    begin
      var LBody := FillTemplate(ABodyTemplate, AUsername, APassword);
      var LResp := TSCHttpClient.New.NewRequest
        .Method(hmPost)
        .Url(ALoginUrl)
        .Json(LBody)
        .Send;

      if not LResp.IsSuccess then
        raise ESCRestError.Create(SRes(@SSessionLoginFailed, [LResp.StatusCode, LResp.Body]));

      var LJ := LResp.AsJsonObject;
      if LJ = nil then
        raise ESCRestError.Create(SRes(@SSessionResponseNotJsonObject) + LResp.Body);

      try
        AToken := ExtractJsonStr(LJ, ASessionPath);
        if AToken = '' then
          raise ESCRestError.Create(SRes(@SSessionResponsePathMissing, [ASessionPath, LResp.Body]));
      finally
        LJ.Free;
      end;

      AExpiresInSec := AValidityMs div 1000;
    end;

  LState := TTokenState.Create(LFetcher, 5000);
  Result := BuildAuthFromState(LState, ASessionHeaderOut, ATokenPrefix);
end;

end.
