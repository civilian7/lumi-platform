/// <summary>
///   lumihttp.dll OO 래퍼. fluent 빌더 + 동기/비동기/스트림/WebSocket + 다운로드(진행률).
/// </summary>
/// <remarks>
///   <c>[[Net.Http.Api]]</c> 의 opaque stdcall API 를 델파이 친화적 인터페이스로 감쌈.
///   <list type="bullet">
///     <item><c>IHttpClient</c> — 인스턴스별 옵션 + 단축 verb + 빌더 진입</item>
///     <item><c>IHttpClientRequest</c> — fluent 빌더 + Send/SendAsync</item>
///     <item><c>IHttpClientResponse</c> — 상태코드/본문(str/bytes)/헤더/SaveToFile</item>
///     <item><c>IHttpStreamHandle</c> — SSE 스트리밍 핸들(Cancel)</item>
///     <item><c>IHttpWebSocket</c> — WebSocket 연결</item>
///     <item><c>THttpHeaders</c> — 대소문자 무시 헤더 컨테이너</item>
///   </list>
///   <para>인스턴스 격리: lumihttp.dll 의 글로벌 옵션(UserAgent/Proxy/Timeout/Cookie/Options)을
///   매 요청 직전 클라이언트별 값으로 재적용. 동일 프로세스에서 서로 다른 옵션의 클라이언트
///   동시 사용 가능(직렬화는 글로벌 lock 으로 보장).</para>
///   <para>비동기 콜백/스트림 콜백/WebSocket 콜백은 메인 VCL 스레드로 <c>TThread.Queue</c> 마샬링.</para>
///   <para>주의: <b>이 유닛은 로드되는 순간 <c>System.IsMultiThread</c> 를 켠다.</b> lumihttp.dll 의
///   콜백은 <b>그 DLL 이 만든 워커 스레드</b>에서 오는데, 그 스레드는 <c>BeginThread</c> 를
///   거치지 않아 RTL 이 그 플래그를 세워 주지 않는다. 그런데 콜백 본문은 문자열·<c>TBytes</c>·
///   익명 메서드 캡처 레코드를 <b>델파이 힙에서</b> 할당하므로, 플래그가 꺼져 있으면 FastMM 이
///   잠금을 통째로 건너뛰어 메인 스레드와 같은 블록을 동시에 내어 준다 — 힙이 깨진다.
///   증상은 원인에서 멀리 떨어진 곳에 나온다(<c>SysGetMem</c> 안의 AV · <c>CheckSynchronize</c> 가
///   내는 <c>EInvalidPointer</c> · VMT 가 0 인 갓 만든 객체). 이 유닛을 쓰는 쪽이 따로 할 일은 없다.</para>
///   <para>이름: 서버측 <c>Net.HttpServer.IHttpRequest</c> 와의 충돌 회피를 위해 클라이언트는 <c>Client</c> 접두.</para>
/// </remarks>
unit Net.Http.Fluent;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JsonDataObjects,
  Net.Http.Api;
{$ENDREGION}

resourcestring
  SWhenAllCallbackNil = 'WhenAll: 콜백 nil';
  SWhenAllRequestNil = 'WhenAll: 요청[%d] nil';
  SWhenAllNamedCallbackNil = 'WhenAllNamed: 콜백 nil';
  SWhenAllNamedRequestNil = 'WhenAllNamed: 요청 "%s" nil';
  SUrlEmpty = '%s: URL 이 비어 있음';
  SSendAsyncCallbackNil = 'SendAsync: 콜백 nil';
  SSendStreamCallbackNil = 'SendStream: 콜백 nil';
  SConnectWebSocketUrlEmpty = 'ConnectWebSocket: URL 비어 있음';
  SConnectWebSocketCallbackNil = 'ConnectWebSocket: 콜백 nil';
  SHttpClientDownloadRenameFailed = '다운로드 rename 실패: %s (%s: %s)';

type
  /// <summary>SCHttp 호출 실패를 알리는 예외.</summary>
  EHttpError = class(Exception);

  /// <summary>
  ///   HTTP 메서드.
  /// </summary>
  THttpMethod = (
    hmGet,
    hmPost,
    hmPut,
    hmPatch,
    hmDelete,
    hmHead
  );

  /// <summary>HTTP 메서드를 문자열(GET, POST 등)로 바꾼다.</summary>
  THttpMethodHelper = record helper for THttpMethod
  public
    /// <summary>HTTP 메서드 이름(GET, POST, PUT, PATCH, DELETE, HEAD)을 돌려준다.</summary>
    function  ToString: string;
  end;

  /// <summary>
  ///   다운로드 진행률 콜백. AReceived/ATotal 바이트.
  /// </summary>
  THttpProgress = reference to procedure(AReceived, ATotal: Int64);

  /// <summary>
  ///   SSE 스트림 라인 콜백. ADone=True 시 종료(에러 가능).
  /// </summary>
  THttpStreamProc = reference to procedure(const AChunk: string; ADone: Boolean; const AError: string);

  /// <summary>
  ///   WebSocket 메시지 종류.
  /// </summary>
  /// <remarks>
  ///   주의: <c>wsmOpen</c>·<c>wsmError</c> 는 <c>ConnectWebSocketEx</c> 에서만 온다.
  ///   구형 <c>ConnectWebSocket</c> 의 콜백은 세 가지만 받는다 —
  ///   오류는 여전히 <c>wsmClose</c> + <c>AError</c> 로 <b>한 번</b> 알린다.
  ///   주의: 값을 <b>뒤에</b> 붙였다 — 앞에 끼우면 저장된 서수를 쓰는 코드가 조용히 어긋난다.
  /// </remarks>
  THttpWSMsgType = (
    wsmText,
    wsmBinary,
    wsmClose,
    wsmOpen,
    wsmError
  );

  /// <summary>
  ///   WebSocket 메시지 콜백.
  /// </summary>
  /// <remarks>
  ///   주의: <c>wsmBinary</c> 의 <c>ABytes</c> 는 <b>받은 바이트 그대로</b>다.
  ///   이진 페이로드를 UTF-8 로 디코드하면 0x80~0xFF 가 U+FFFD 로 무너진다
  ///   (낡은 lumihttp.dll 은 그렇게 올려 보낸다).
  /// </remarks>
  THttpWSProc = reference to procedure(AMsgType: THttpWSMsgType; const AText: string; const ABytes: TBytes; const AError: string);

  /// <summary>
  ///   WebSocket 이벤트 한 건. <c>ConnectWebSocketEx</c> 의 콜백 인자.
  /// </summary>
  THttpWSEvent = record
    /// <summary>이벤트 종류.</summary>
    MsgType: THttpWSMsgType;
    /// <summary><c>wsmText</c> 의 본문.</summary>
    Text: string;
    /// <summary><c>wsmBinary</c> 의 원본 바이트.</summary>
    Bytes: TBytes;
    /// <summary><c>wsmError</c> 의 메시지.</summary>
    Error: string;
    /// <summary><c>wsmClose</c> 의 RFC 6455 코드(1005=상태 없음, 1006=비정상), <c>wsmError</c> 의 HTTP 상태.</summary>
    /// <remarks>
    ///   주의: <b>1001 과 1006 은 다른 사건이다.</b> <c>SCHTTP_Cleanup</c>(유닛 finalization 과
    ///   프로세스 종료 경로)이 끊은 연결은 <b>1001</b>(going away)로 온다 — DLL 이 닫기 전에
    ///   1001 프레임을 보내므로 상대도 우리가 내려간 것을 안다. <b>1006</b> 은 닫기 프레임을
    ///   주고받지 못한 비정상 종료, 즉 <b>네트워크·상대가 죽은</b> 경우다.
    ///   이 구별이 없으면 앱이 종료 중에 「연결이 끊어졌습니다」를 띄우거나 재연결을 시도한다.
    /// </remarks>
    Code: Integer;
    /// <summary><c>wsmClose</c> 의 사유.</summary>
    Reason: string;
    /// <summary><c>wsmOpen</c> 에서 협상된 서브프로토콜(없으면 빈 문자열).</summary>
    Protocol: string;
  end;

  /// <summary>
  ///   WebSocket 이벤트 콜백(확장판). 연결 하나당 <c>wsmClose</c> 가 정확히 한 번, 맨 마지막에 온다.
  /// </summary>
  THttpWSProcEx = reference to procedure(const AEvent: THttpWSEvent);

  /// <summary>
  ///   HTTP 헤더 컨테이너. 이름 대소문자 무시, 입력 순서 보존.
  /// </summary>
  THttpHeaders = class
  strict private
    FDict: TDictionary<string, string>;
    FOrigName: TDictionary<string, string>;
    FOrder: TStringList;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>모든 헤더를 지운다.</summary>
    procedure Clear;
    /// <summary>같은 이름의 헤더가 있으면 값을 바꾸고, 없으면 추가한다.</summary>
    procedure SetValue(const AName, AValue: string);
    /// <summary>같은 이름의 헤더가 있으면 ', ' 로 이어 붙이고, 없으면 추가한다.</summary>
    procedure Add(const AName, AValue: string);
    /// <summary>이름의 값을 돌려준다. 없으면 ADefault.</summary>
    function  GetValue(const AName: string; const ADefault: string = ''): string;
    /// <summary>이름의 헤더가 있는지 본다.</summary>
    function  Contains(const AName: string): Boolean;
    /// <summary>헤더 개수.</summary>
    function  Count: Integer;
    /// <summary>추가된 순서대로 헤더 이름 목록을 돌려준다.</summary>
    function  Names: TArray<string>;
    /// <summary>
    ///   'Name: Value'#13#10... DLL 인자 포맷.
    /// </summary>
    function  ToDllString: string;
    /// <summary>'Name: Value' 줄들을 읽어 기존 헤더를 모두 바꾼다. 빈 문자열이면 비운다.</summary>
    procedure ParseFrom(const ARaw: string);
  end;

  /// <summary>
  ///   HTTP 응답.
  /// </summary>
  IHttpClientResponse = interface
    ['{B7C20D31-1F6B-4E8A-8A52-9D2C1E7F8A11}']
    /// <summary>본문을 문자열로 돌려준다.</summary>
    function GetBody: string;
    /// <summary>본문을 원시 바이트로 돌려준다.</summary>
    function GetBodyBytes: TBytes;
    /// <summary>응답 헤더 값. 없으면 빈 문자열.</summary>
    function GetHeader(const AName: string): string;
    /// <summary>응답 헤더 전체.</summary>
    function GetHeaders: THttpHeaders;
    /// <summary>상태 코드가 2xx 이면 True.</summary>
    function GetIsSuccess: Boolean;
    /// <summary>HTTP 상태 코드.</summary>
    function GetStatusCode: Integer;
    /// <summary>
    ///   본문 바이트를 파일로 저장.
    /// </summary>
    procedure SaveToFile(const AFileName: string);
    /// <summary>
    ///   본문 바이트를 스트림에 기록(스트림 위치 그대로).
    /// </summary>
    procedure SaveToStream(AStream: TStream);

    /// <summary>
    ///   본문을 JSON value 로 파싱. 결과는 호출자가 <c>Free</c>.
    ///     파싱 실패 시 nil. 호출자가 <c>is TJsonObject</c>/<c>TJsonArray</c> 로 분기.
    /// </summary>
    function AsJson: TJsonBaseObject;
    /// <summary>
    ///   본문을 JSON object 로 파싱. object 아니면 nil. caller frees.
    /// </summary>
    function AsJsonObject: TJsonObject;
    /// <summary>
    ///   본문을 JSON array 로 파싱. array 아니면 nil. caller frees.
    /// </summary>
    function AsJsonArray: TJsonArray;

    /// <summary>상태 코드가 2xx 이면 True.</summary>
    property IsSuccess: Boolean read GetIsSuccess;
    /// <summary>HTTP 상태 코드.</summary>
    property StatusCode: Integer read GetStatusCode;
    /// <summary>
    ///   본문(UTF-16 디코딩된 문자열).
    /// </summary>
    property Body: string read GetBody;
    /// <summary>
    ///   본문을 UTF-8 바이트로(디스크 저장/바이너리 처리용).
    /// </summary>
    property BodyBytes: TBytes read GetBodyBytes;
    /// <summary>응답 헤더.</summary>
    property Headers: THttpHeaders read GetHeaders;
  end;

  /// <summary>
  ///   SSE 스트림 핸들. <c>Cancel</c> 로 도중 종료.
  /// </summary>
  IHttpStreamHandle = interface
    ['{E1F32A53-5C8E-4B1D-9F84-3E1F4F1ECBDA}']
    /// <summary>스트림을 도중에 끊는다. 이미 끝났으면 아무 일도 하지 않는다.</summary>
    procedure Cancel;
    /// <summary>스트림이 끝났는지 돌려준다.</summary>
    function  GetIsDone: Boolean;
    /// <summary>이 스트림의 요청 번호.</summary>
    function  GetRequestId: Integer;

    /// <summary>스트림이 끝났으면 True.</summary>
    property IsDone: Boolean read GetIsDone;
    /// <summary>이 스트림의 요청 번호.</summary>
    property RequestId: Integer read GetRequestId;
  end;

  /// <summary>
  ///   WebSocket 연결.
  /// </summary>
  IHttpWebSocket = interface
    ['{F2A41B64-6D9F-4C2E-AF95-4F2E5F2DBCEB}']
    /// <summary>연결 번호.</summary>
    function GetConnectionId: Integer;
    /// <summary>연결이 살아 있으면 True.</summary>
    function GetIsConnected: Boolean;
    /// <summary>협상된 서브프로토콜. 없으면 빈 문자열.</summary>
    function GetProtocol: string;
    /// <summary>
    ///   텍스트 메시지 전송. 실패 시 False.
    /// </summary>
    function Send(const AText: string): Boolean;
    /// <summary>
    ///   바이너리 메시지 전송. 실패 시 False.
    /// </summary>
    function SendBinary(const ABytes: TBytes): Boolean;
    /// <summary>
    ///   닫기 코드 1000, 사유 없이 종료. <c>CloseWith(0, '')</c> 과 같다.
    /// </summary>
    /// <remarks>
    ///   부르지 않고 앱이 내려가도 연결은 정리된다 — <c>SCHTTP_Cleanup</c> 이 살아 있는
    ///   소켓을 끊는다. 다만 그때의 닫기 코드는 1000 이 아니라 <b>1001</b>(going away)이고,
    ///   <b>1006 이 아니다</b>(1006 은 네트워크가 죽은 것이다).
    /// </remarks>
    procedure Close;
    /// <summary>
    ///   닫기 코드·사유를 실어 종료합니다.
    /// </summary>
    /// <param name="ACode">
    ///   0이면 1000. 허용: 1000, 1001~1003, 1007~1011, 3000~4999.
    ///   주의: 1005 는 <b>상태 없는</b> 닫기 프레임을 뜻합니다(브라우저의 인자 없는 <c>close()</c> 와 같은 모양).
    ///   이때 사유는 실리지 않습니다. 그 밖(1004/1006/1012~2999)은 DLL 이 1000 으로 내립니다.
    /// </param>
    /// <param name="AReason">사유. UTF-8 123바이트를 넘으면 글자 경계에서 잘립니다.</param>
    procedure CloseWith(ACode: Integer; const AReason: string);

    /// <summary>연결 번호.</summary>
    property ConnectionId: Integer read GetConnectionId;
    /// <summary>연결이 살아 있으면 True.</summary>
    property IsConnected: Boolean read GetIsConnected;
    /// <summary>협상된 서브프로토콜. 열리기 전이거나 협상되지 않았으면 빈 문자열.</summary>
    property Protocol: string read GetProtocol;
  end;

  /// <summary>
  ///   HTTP 요청(fluent 빌더).
  /// </summary>
  IHttpClientRequest = interface
    ['{C9D31F42-3A7C-4F9B-AE63-1E8C2F8D9B22}']
    /// <summary>HTTP 메서드를 정한다.</summary>
    function Method(AValue: THttpMethod): IHttpClientRequest;
    /// <summary>요청 URL을 정한다.</summary>
    function Url(const AValue: string): IHttpClientRequest;
    /// <summary>헤더 하나를 설정한다. 같은 이름이 있으면 값을 바꾼다.</summary>
    function Header(const AName, AValue: string): IHttpClientRequest;
    /// <summary>
    ///   'Name: Value'#13#10... 형식의 raw 헤더 문자열을 일괄 적용(기존 헤더를 교체). 빈 문자열은 무시.
    /// </summary>
    function Headers(const ARaw: string): IHttpClientRequest;
    /// <summary>Content-Type 헤더를 정한다.</summary>
    function ContentType(const AValue: string): IHttpClientRequest;
    /// <summary>Accept 헤더를 정한다.</summary>
    function Accept(const AValue: string): IHttpClientRequest;
    /// <summary>Authorization 헤더에 Bearer 토큰을 설정한다.</summary>
    function Bearer(const AToken: string): IHttpClientRequest;
    /// <summary>Basic 인증 헤더를 설정한다.</summary>
    function BasicAuth(const AUser, APass: string): IHttpClientRequest;
    /// <summary>문자열 본문을 정한다.</summary>
    function Body(const AValue: string): IHttpClientRequest;
    /// <summary>
    ///   바이너리 본문(스트림 전체를 메모리에 적재 후 전송).
    /// </summary>
    function BodyStream(AStream: TStream): IHttpClientRequest;
    /// <summary>
    ///   바이너리 본문(TBytes).
    /// </summary>
    function BodyBytes(const ABytes: TBytes): IHttpClientRequest;
    /// <summary>JSON 문자열을 본문으로 정한다. Content-Type 이 없으면 application/json 으로 맞춘다.</summary>
    function Json(const AValue: string): IHttpClientRequest;
    /// <summary>
    ///   TJsonObject 를 직렬화하여 body 로 설정. Content-Type=application/json 자동.
    ///     객체 소유권은 호출자(반환 후 Free 가능).
    /// </summary>
    function JsonObject(const AObj: TJsonObject): IHttpClientRequest;
    /// <summary>
    ///   TJsonArray 를 직렬화하여 body 로 설정.
    /// </summary>
    function JsonArray(const AArr: TJsonArray): IHttpClientRequest;
    /// <summary>이 요청만 인증서 검증을 끈다.</summary>
    function IgnoreSsl: IHttpClientRequest;
    /// <summary>이 요청만 리디렉션을 따라가지 않는다.</summary>
    function NoRedirect: IHttpClientRequest;

    /// <summary>동기 전송하고 응답을 돌려준다.</summary>
    function Send: IHttpClientResponse;
    /// <summary>
    ///   동기 전송이지만 <c>GDllLock</c> 을 kickoff(SendAsync)에서만 짧게 잡는다.
    ///     실제 전송은 DLL 워커 스레드가 fresh 연결로 수행하므로 긴 요청(LLM 등)이
    ///     다른 HTTP 를 직렬화하지 않는다. 참조카운트 대기 컨텍스트로 콜백 수명을 보장한다.
    ///     <b>메인(VCL) 스레드에서 호출 금지</b> — 콜백이 메인 큐로 마샬링되므로 메인에서
    ///     블록하면 큐가 펌프되지 않아 교착한다(워커 스레드에서만 호출).
    /// </summary>
    function SendConcurrent: IHttpClientResponse;
    /// <summary>비동기 전송. 응답은 ACallback 으로 받는다.</summary>
    procedure SendAsync(const ACallback: TProc<IHttpClientResponse>);
    /// <summary>
    ///   SSE 스트리밍 시작. 라인이 올 때마다 ACallback 호출. 핸들로 Cancel 가능.
    /// </summary>
    function SendStream(const ACallback: THttpStreamProc): IHttpStreamHandle;

    /// <summary>
    ///   현재까지 빌드된 헤더를 <c>'Name: Value'#13#10...</c> 포맷으로 반환.
    ///     Download/Multipart 등 raw API 에 전달용. 인증 callback 적용 후 호출.
    /// </summary>
    function GetHeadersString: string;
    /// <summary>
    ///   현재 URL.
    /// </summary>
    function GetUrl: string;
  end;

  /// <summary>
  ///   HTTP 클라이언트. 인스턴스별 옵션 + 단축 verb + 빌더 진입.
  /// </summary>
  IHttpClient = interface
    ['{D4E52A53-4B8D-4A0C-BF74-2F9D3E9EAC33}']
    /// <summary>이 클라이언트의 옵션을 물려받은 새 요청 빌더를 만든다.</summary>
    function NewRequest: IHttpClientRequest;

    /// <summary>
    ///   GET 응답 body 를 AStream 에 직접 write — wrapper 측 buffer copy 0.
    ///     큰 raw 다운로드 / 미디어 등에서 메모리 효율 최대.
    ///     응답 압축은 자동 처리 안 됨(streaming inflate 미구현).
    /// </summary>
    function GetTo(const AUrl: string; AStream: TStream): Integer; overload;

    /// <summary>
    ///   GetTo + 진행률 콜백. AProgress 는 청크 수신마다 수신 스레드(호출 스레드)에서 동기 호출.
    ///     total 은 알 수 없으면(HEAD 실패 등) -1.
    /// </summary>
    function GetTo(const AUrl: string; AStream: TStream; const AProgress: THttpProgress): Integer; overload;

    /// <summary>GET 요청을 보내고 응답을 돌려준다.</summary>
    function Get(const AUrl: string): IHttpClientResponse;
    /// <summary>POST 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function Post(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>PUT 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function Put(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>PATCH 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function Patch(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>DELETE 요청을 보내고 응답을 돌려준다.</summary>
    function Delete(const AUrl: string): IHttpClientResponse;
    /// <summary>HEAD 요청을 보낸다. 본문 없이 응답 헤더만 필요할 때 쓴다.</summary>
    function Head(const AUrl: string): IHttpClientResponse;

    /// <summary>
    ///   동기 파일 다운로드(진행률 없음). 성공 시 True.
    ///     AHeaders: <c>'Name: Value'#13#10</c> 포맷(인증 헤더 등 raw). 빈 문자열 가능.
    /// </summary>
    function Download(const AUrl, ADestPath: string; const AHeaders: string = ''): Boolean; overload;
    /// <summary>
    ///   동기 파일 다운로드(진행률 없음). <see cref="Download"/> 와 같되 <b>HTTP 상태 코드</b>를 돌려준다.
    /// </summary>
    /// <returns>HTTP 상태 코드. 0 이하는 연결 자체가 실패한 것이다.</returns>
    /// <remarks>주의: 2xx 가 아니어도 파일이 생길 수 있다(오류 본문) — 부른 쪽이 지운다.</remarks>
    function DownloadStatus(const AUrl, ADestPath: string; const AHeaders: string = ''): Integer;
    /// <summary>
    ///   동기 파일 다운로드 + 진행률 콜백. AProgress 는 청크 수신마다 호출 스레드에서 동기 호출.
    ///     완료까지 블록. 성공 시 True.
    /// </summary>
    function Download(const AUrl, ADestPath: string; const AProgress: THttpProgress): Boolean; overload;
    /// <summary>
    ///   비동기 파일 다운로드 + 진행률 콜백. 완료 콜백은 메인 스레드.
    /// </summary>
    procedure Download(const AUrl, ADestPath: string; const AProgress: THttpProgress; const AComplete: TProc<Boolean>; const AHeaders: string = ''); overload;

    /// <summary>
    ///   Range 이어받기 다운로드. <c>&lt;ADestPath&gt;.part</c>(임시)와
    ///     <c>&lt;ADestPath&gt;.part.meta</c>(ETag/Last-Modified/전체크기, JSON) 사이드카를 사용한다.
    /// </summary>
    /// <param name="AUrl">다운로드 URL. 재개 판단 시 사이드카 meta 의 url 과 정확히 일치해야 한다.</param>
    /// <param name="ADestPath">최종 목적지 경로. 완료 시 <c>.part</c> 가 이 경로로 rename 된다.</param>
    /// <param name="AProgress">진행률 콜백(선택). 청크 수신마다 호출 스레드에서 동기 호출.</param>
    /// <returns>
    ///   완료(200/206/416) 시 True. 실패/취소 시 False — 이 경우 <c>.part</c>/<c>.meta</c> 는
    ///   다음 호출에서 이어받기 위해 삭제하지 않고 남겨둔다.
    /// </returns>
    /// <remarks>
    ///   기존 <c>.part</c> 가 있고 사이드카 meta 의 url 이 일치하면 <c>Range: bytes=&lt;size&gt;-</c> +
    ///   <c>If-Range</c> 헤더로 이어받기를 시도한다. 서버가 206 으로 응답하면 append, 200 으로
    ///   응답하면(Range 무시 또는 원격 리소스 변경) 오염된 <c>.part</c> 를 폐기하고 전체를 처음부터
    ///   재다운로드한다(재귀 1회). meta 가 없거나 손상/불일치이면 처음부터 새로 받는다.
    /// </remarks>
    function DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress = nil): Boolean; overload;

    /// <summary>
    ///   취소할 수 있는 이어받기 다운로드. <c>ACancel^ &lt;&gt; 0</c> 이 되면 다음 청크에서 멈춘다.
    /// </summary>
    /// <param name="AUrl">다운로드 URL.</param>
    /// <param name="ADestPath">최종 목적지 경로.</param>
    /// <param name="AProgress">진행률 콜백(선택).</param>
    /// <param name="ACancel">취소 플래그 포인터. <c>nil</c> 이면 취소하지 않는다.</param>
    /// <returns>완료면 True. 취소·실패면 False이며 <c>.part</c>/<c>.meta</c> 를 남겨 다음에 이어받는다.</returns>
    /// <remarks>
    ///   주의: 취소는 <b>진행률 콜백으로 알릴 수 없다</b> — 그 콜백에는 반환값이 없다. 그래서
    ///   플래그를 따로 받아 청크 콜백에서 검사하고, DLL 에는 non-zero 반환으로 중단을 알린다.
    ///   주의: 취소와 실패를 <b>반환값으로 구분하지 않는다</b>. 구분이 필요하면 호출자가 자기
    ///   플래그를 다시 보면 된다 — 어차피 취소를 건 쪽이 그 플래그의 주인이다.
    /// </remarks>
    function DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress;
      ACancel: PInteger): Boolean; overload;

    /// <summary>
    ///   WebSocket 연결. 콜백은 메인 스레드.
    /// </summary>
    /// <remarks>
    ///   주의: 이 콜백은 <c>wsmText</c>·<c>wsmBinary</c>·<c>wsmClose</c> 세 가지만 받는다.
    ///   핸드셰이크 완료(<c>wsmOpen</c>)·닫기 코드·서브프로토콜이 필요하면
    ///   <c>ConnectWebSocketEx</c> 를 쓴다.
    /// </remarks>
    function ConnectWebSocket(const AUrl: string; const AOnMessage: THttpWSProc): IHttpWebSocket;

    /// <summary>
    ///   WebSocket 연결(확장판). 콜백은 메인 스레드.
    /// </summary>
    /// <param name="AUrl">ws:// 또는 wss:// URL.</param>
    /// <param name="AOnEvent">이벤트 콜백. 연결마다 <c>wsmClose</c> 가 정확히 한 번, 맨 마지막에 온다.</param>
    /// <param name="AProtocols">쉼표로 이은 서브프로토콜 제안 목록(선택).</param>
    /// <exception cref="EHttpError">URL 이 비었거나 콜백이 nil 인 경우.</exception>
    function ConnectWebSocketEx(const AUrl: string; const AOnEvent: THttpWSProcEx;
      const AProtocols: string = ''): IHttpWebSocket;

    /// <summary>User-Agent 를 정한다.</summary>
    procedure SetUserAgent(const AValue: string);
    /// <summary>
    ///   연결/전송/수신 타임아웃(밀리초). 0=변경 안 함.
    /// </summary>
    procedure SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
    /// <summary>이 클라이언트의 프록시 주소를 정한다. 앱 기본 프록시를 따르지 않게 된다.</summary>
    procedure SetProxy(const AUrl: string);
    /// <summary>이 클라이언트의 프록시 계정을 정한다. 앱 기본 프록시를 따르지 않게 된다.</summary>
    procedure SetProxyAuth(const AUser, APass: string);
    /// <summary>쿠키 저장을 켜거나 끈다.</summary>
    procedure EnableCookies(AEnable: Boolean = True);
    /// <summary>인증서 검증을 끄거나 켠다.</summary>
    procedure SetIgnoreSsl(AValue: Boolean);
    /// <summary>리디렉션을 따라가지 않을지 정한다.</summary>
    procedure SetNoRedirect(AValue: Boolean);
  end;

  /// <summary>앱 전체 기본 프록시를 어떻게 정할지.</summary>
  THttpProxyMode = (
    /// <summary>Windows 의 프록시 설정을 따른다(자동 구성 스크립트 PAC/WPAD 포함). 기본값.</summary>
    hpmSystem,
    /// <summary>프록시를 쓰지 않는다 — 시스템에 설정이 있어도.</summary>
    hpmDirect,
    /// <summary>지정한 주소의 프록시를 쓴다.</summary>
    hpmManual);

  /// <summary>앱 전체 기본 프록시. <see cref="SCHttpSetDefaultProxy"/> 로 정한다.</summary>
  /// <remarks>
  ///   주의: 계정을 비워 두면 프록시가 인증을 요구할 때(407) <b>로그인한 Windows 계정</b>으로 답한다
  ///   (Negotiate/NTLM). 사내 프록시의 대부분이 그것이라 보통은 비워 둔다.
  /// </remarks>
  THttpProxySettings = record
    Mode: THttpProxyMode;
    /// <summary>hpmManual 의 주소 — <c>host:port</c> 또는 <c>http://host:port</c>.</summary>
    Address: string;
    /// <summary>hpmManual 에서 프록시를 거치지 않을 주소, <c>;</c> 로 구분(<c>&lt;local&gt;;*.corp.example</c>).</summary>
    Bypass: string;
    /// <summary>프록시 계정. 비면 Windows 계정.</summary>
    User: string;
    Password: string;
  end;

  /// <summary>
  ///   인스턴스별 옵션 스냅샷(매 요청 직전 글로벌 DLL 상태에 재적용).
  /// </summary>
  THttpClientOptions = record
    UserAgent: string;
    /// <summary>True 면 이 클라이언트가 SetProxy/SetProxyAuth 로 직접 정했다 — 앱 기본 프록시를 따르지 않는다.</summary>
    ProxyExplicit: Boolean;
    Proxy: string;
    ProxyBypass: string;
    ProxyUser: string;
    ProxyPass: string;
    ConnectMs: Integer;
    SendMs: Integer;
    RecvMs: Integer;
    Cookies: Boolean;
    OptionFlags: Integer;
  end;

  /// <summary>
  ///   HTTP 클라이언트 구현.
  /// </summary>
  THttpClient = class(TInterfacedObject, IHttpClient)
  strict private
    FOpts: THttpClientOptions;
  private
    function HeadContentLength(const AUrl: string): Int64;
    function Opts: THttpClientOptions;
    // 반환 True = 유효한 재개 메타(url 일치). 그 외 False(손상/불일치 → 전체 재다운로드).
    function ReadMeta(const AMetaPath, AUrl: string; out AEtag, ALastMod: string; out ATotal: Int64): Boolean;
    function StreamToTarget(const AUrl, AExtraHeaders: string; ATarget: TStream;
      ABaseOffset, AKnownTotal: Int64; const AProgress: THttpProgress; ACancel: PInteger;
      out ARespHeaders: string): Integer;
    procedure WriteMeta(const AMetaPath, AUrl, AEtag, ALastMod: string; ATotal: Int64);
  public
    constructor Create;
    /// <summary>새 클라이언트 인스턴스를 만들어 인터페이스로 돌려준다.</summary>
    class function New: IHttpClient; static;

    /// <summary>이 클라이언트의 옵션을 물려받은 새 요청 빌더를 만든다.</summary>
    function  NewRequest: IHttpClientRequest;
    /// <summary>AUrl 응답 본문을 AStream 에 바로 기록한다.</summary>
    function  GetTo(const AUrl: string; AStream: TStream): Integer; overload;
    /// <summary>진행률 콜백을 받으며 AUrl 응답 본문을 AStream 에 기록한다.</summary>
    function  GetTo(const AUrl: string; AStream: TStream; const AProgress: THttpProgress): Integer; overload;
    /// <summary>GET 요청을 보내고 응답을 돌려준다.</summary>
    function  Get(const AUrl: string): IHttpClientResponse;
    /// <summary>POST 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function  Post(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>PUT 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function  Put(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>PATCH 요청(본문 ABody)을 보내고 응답을 돌려준다.</summary>
    function  Patch(const AUrl, ABody: string): IHttpClientResponse;
    /// <summary>DELETE 요청을 보내고 응답을 돌려준다.</summary>
    function  Delete(const AUrl: string): IHttpClientResponse;
    /// <summary>HEAD 요청을 보낸다. 본문 없이 응답 헤더만 필요할 때 쓴다.</summary>
    function  Head(const AUrl: string): IHttpClientResponse;
    /// <summary>동기 파일 다운로드. 성공 시 True.</summary>
    function  Download(const AUrl, ADestPath: string; const AHeaders: string = ''): Boolean; overload;
    function  DownloadStatus(const AUrl, ADestPath: string; const AHeaders: string = ''): Integer;
    /// <summary>진행률 콜백을 받는 동기 파일 다운로드. 성공 시 True.</summary>
    function  Download(const AUrl, ADestPath: string; const AProgress: THttpProgress): Boolean; overload;
    /// <summary>비동기 파일 다운로드. 완료 콜백 AComplete 은 메인 스레드에서 성공 여부를 받는다.</summary>
    procedure Download(const AUrl, ADestPath: string; const AProgress: THttpProgress; const AComplete: TProc<Boolean>; const AHeaders: string = ''); overload;
    /// <summary>Range 로 이어받는 파일 다운로드. 사이드카 meta 가 맞으면 .part 에서 재개한다.</summary>
    function  DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress = nil): Boolean; overload;
    /// <summary>ACancel^ 이 0 이 아니면 다음 청크에서 멈추는 이어받기 다운로드.</summary>
    function  DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress;
      ACancel: PInteger): Boolean; overload;
    /// <summary>WebSocket 에 연결한다. 콜백은 메인 스레드에서 받는다.</summary>
    function  ConnectWebSocket(const AUrl: string; const AOnMessage: THttpWSProc): IHttpWebSocket;
    /// <summary>확장 콜백으로 WebSocket 에 연결한다.</summary>
    function  ConnectWebSocketEx(const AUrl: string; const AOnEvent: THttpWSProcEx;
      const AProtocols: string = ''): IHttpWebSocket;
    /// <summary>User-Agent 를 정한다.</summary>
    procedure SetUserAgent(const AValue: string);
    /// <summary>연결·전송·수신 타임아웃(밀리초)을 정한다. 0 은 바꾸지 않는다.</summary>
    procedure SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
    /// <summary>이 클라이언트의 프록시 주소를 정한다. 앱 기본 프록시를 따르지 않게 된다.</summary>
    procedure SetProxy(const AUrl: string);
    /// <summary>이 클라이언트의 프록시 계정을 정한다. 앱 기본 프록시를 따르지 않게 된다.</summary>
    procedure SetProxyAuth(const AUser, APass: string);
    /// <summary>쿠키 저장을 켜거나 끈다.</summary>
    procedure EnableCookies(AEnable: Boolean = True);
    /// <summary>인증서 검증을 끄거나 켠다.</summary>
    procedure SetIgnoreSsl(AValue: Boolean);
    /// <summary>리디렉션을 따라가지 않을지 정한다.</summary>
    procedure SetNoRedirect(AValue: Boolean);
  end;

/// <summary>앱 전체 기본 프록시를 정한다. 설정 창이 값을 바꿀 때·앱이 시작할 때 부른다.</summary>
/// <param name="ASettings">새 기본값.</param>
/// <remarks>
///   주의: <b>이미 만들어진 클라이언트에도 곧바로 적용된다</b> — 클라이언트는 요청할 때마다 이 값을 읽는다.
///   AI 공급자처럼 오래 사는 클라이언트가 재시작 없이 따라온다.
///   <para>주의: <c>SetProxy</c>/<c>SetProxyAuth</c> 를 직접 부른 클라이언트는 이 값을 따르지 않는다.</para>
/// </remarks>
procedure SCHttpSetDefaultProxy(const ASettings: THttpProxySettings);

/// <summary>현재 앱 전체 기본 프록시.</summary>
function SCHttpDefaultProxy: THttpProxySettings;

/// <summary>git·curl 처럼 환경 변수의 프록시: HTTPS_PROXY, HTTP_PROXY, ALL_PROXY(소문자도) 중 처음 것.</summary>
/// <remarks>
///   <c>http://user:password@host:port</c> 의 계정은 User·Password 로, NO_PROXY(<c>,</c> 구분, <c>.corp.example</c>·
///   <c>*</c>)는 Bypass 로 옮긴다. 이 컴퓨터(localhost·127.0.0.1·::1)는 늘 직접. 변수가 없으면 False.
/// </remarks>
function SCHttpEnvironmentProxy(out ASettings: THttpProxySettings): Boolean;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.Math,
  System.Base64,
  System.JsonMapper,
  System.Log;
{$ENDREGION}

var
  GDllLock: TCriticalSection;
  GLastApplied: THttpClientOptions;
  GHasLastApplied: Boolean;
  { 앱 전체 기본 프록시. 주의: 잠금 순서는 GDllLock → GProxyLock 하나뿐이다(SCHttpSetDefaultProxy 는 GProxyLock 만 쥔다). }
  GProxyLock: TCriticalSection;
  GDefaultProxy: THttpProxySettings;

procedure SCHttpSetDefaultProxy(const ASettings: THttpProxySettings);
begin
  GProxyLock.Enter;
  try
    GDefaultProxy := ASettings;
  finally
    GProxyLock.Leave;
  end;
end;

function SCHttpDefaultProxy: THttpProxySettings;
begin
  GProxyLock.Enter;
  try
    Result := GDefaultProxy;
  finally
    GProxyLock.Leave;
  end;
end;

function SCHttpEnvironmentProxy(out ASettings: THttpProxySettings): Boolean;

  function EnvironmentValue(const AName: string): string;
  begin
    Result := Trim(GetEnvironmentVariable(AName));
    if Result = '' then
      Result := Trim(GetEnvironmentVariable(LowerCase(AName)));
  end;

  function UrlDecoded(const AText: string): string;
  begin
    Result := '';
    var Index := 1;
    while Index <= Length(AText) do
    begin
      if (AText[Index] = '%') and (Index + 2 <= Length(AText)) then
      begin
        Result := Result + Char(StrToIntDef('$' + Copy(AText, Index + 1, 2), Ord('?')));
        Inc(Index, 3);
      end
      else
      begin
        Result := Result + AText[Index];
        Inc(Index);
      end;
    end;
  end;

begin
  ASettings := Default(THttpProxySettings);
  ASettings.Mode := hpmSystem;
  var Address := '';
  for var Name in ['HTTPS_PROXY', 'HTTP_PROXY', 'ALL_PROXY'] do
  begin
    Address := EnvironmentValue(Name);
    if Address <> '' then
      Break;
  end;
  if Address = '' then
    Exit(False);

  { scheme://user:password@host:port/ - the address WinHTTP takes is host:port, the account apart }
  var Scheme := Pos('://', Address);
  if Scheme > 0 then
    Address := Copy(Address, Scheme + 3, MaxInt);
  var Slash := Pos('/', Address);
  if Slash > 0 then
    Address := Copy(Address, 1, Slash - 1);
  var At := LastDelimiter('@', Address);
  if At > 0 then
  begin
    var Account := Copy(Address, 1, At - 1);
    Address := Copy(Address, At + 1, MaxInt);
    var Colon := Pos(':', Account);
    if Colon > 0 then
    begin
      ASettings.User := UrlDecoded(Copy(Account, 1, Colon - 1));
      ASettings.Password := UrlDecoded(Copy(Account, Colon + 1, MaxInt));
    end
    else
      ASettings.User := UrlDecoded(Account);
  end;
  if Address = '' then
    Exit(False);

  ASettings.Mode := hpmManual;
  ASettings.Address := Address;
  { NO_PROXY: a, .b, *.c, * - WinHTTP's bypass list is ;-separated with * wildcards }
  var Bypass := 'localhost;127.0.0.1;[::1];<local>';
  for var Entry in EnvironmentValue('NO_PROXY').Split([',', ';', ' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Host := Trim(Entry);
    if Host = '*' then
    begin
      ASettings.Mode := hpmDirect;
      ASettings.Address := '';
      Break;
    end;
    if Host.StartsWith('.') then
      Bypass := Bypass + ';*' + Host + ';' + Copy(Host, 2, MaxInt)
    else
      Bypass := Bypass + ';' + Host;
  end;
  ASettings.Bypass := Bypass;
  Result := True;
end;

/// <summary>직접 정하지 않은 클라이언트의 프록시 칸을 앱 기본값으로 채운다.</summary>
/// <remarks>DLL 의 약속: <c>''</c> = 시스템 설정, <c>'direct'</c> = 프록시 없이, 그 밖 = 그 주소.</remarks>
procedure ApplyDefaultProxy(var AOpts: THttpClientOptions);
begin
  if AOpts.ProxyExplicit then
  begin
    Exit;
  end;

  var LDefault := SCHttpDefaultProxy;

  case LDefault.Mode of
  hpmDirect:
    AOpts.Proxy := 'direct';
  hpmManual:
    AOpts.Proxy := Trim(LDefault.Address);
  else
    AOpts.Proxy := '';
  end;

  AOpts.ProxyBypass := '';
  if LDefault.Mode = hpmManual then
  begin
    AOpts.ProxyBypass := Trim(LDefault.Bypass);
  end;

  AOpts.ProxyUser := LDefault.User;
  AOpts.ProxyPass := LDefault.Password;
end;

function NormName(const AName: string): string; inline;
begin
  Result := LowerCase(AName);
end;

{ THttpMethodHelper }

function THttpMethodHelper.ToString: string;
begin
  case Self of
  hmGet:
    Result := 'GET';
  hmPost:
    Result := 'POST';
  hmPut:
    Result := 'PUT';
  hmPatch:
    Result := 'PATCH';
  hmDelete:
    Result := 'DELETE';
  hmHead:
    Result := 'HEAD';
  end;
end;

/// <summary>
///   현재 글로벌 DLL 상태를 본 옵션으로 강제 동기화.
///     직전 동일 옵션이면 set 함수 호출 생략(불필요한 syscall 회피).
/// </summary>
const
  { lumihttp.dll 의 타임아웃 기본값(lumihttp.cpp: g_connectTimeout/g_sendTimeout/g_receiveTimeout).
    DLL 타임아웃은 전역이라, 옵션값 0(미지정)일 때 SetTimeout 을 생략하면 직전 클라이언트의 값이
    남아 per-instance 격리가 깨진다. 0 을 이 기본값으로 매핑해 항상 적용한다.
    (주의: SCHTTP_SetTimeout(_, 0) 은 WinHTTP 에서 '무한 대기'이므로 0 을 그대로 넘기면 안 된다.) }
  DEFAULT_CONNECT_MS = 10000;
  DEFAULT_SEND_MS    = 30000;
  DEFAULT_RECV_MS    = 60000;

procedure SyncDllOptions(const AOpts: THttpClientOptions);
begin
  if not GHasLastApplied or (GLastApplied.UserAgent <> AOpts.UserAgent) then
    SCHTTP_SetUserAgent(PWideChar(AOpts.UserAgent));

  if not GHasLastApplied or (GLastApplied.Proxy <> AOpts.Proxy) then
    SCHTTP_SetProxy(PWideChar(AOpts.Proxy));

  if not GHasLastApplied or (GLastApplied.ProxyBypass <> AOpts.ProxyBypass) then
  begin
    SCHTTP_SetProxyBypass(PWideChar(AOpts.ProxyBypass));
  end;

  if not GHasLastApplied or (GLastApplied.ProxyUser <> AOpts.ProxyUser) or (GLastApplied.ProxyPass <> AOpts.ProxyPass) then
    SCHTTP_SetProxyAuth(PWideChar(AOpts.ProxyUser), PWideChar(AOpts.ProxyPass));

  { 옵션값 0(미지정)은 DLL 기본값으로 매핑 — 항상 적용해 이전 클라이언트 값 잔존을 막는다. }
  var LConnect := AOpts.ConnectMs;
  if LConnect <= 0 then
    LConnect := DEFAULT_CONNECT_MS;

  var LSend := AOpts.SendMs;
  if LSend <= 0 then
    LSend := DEFAULT_SEND_MS;

  var LRecv := AOpts.RecvMs;
  if LRecv <= 0 then
    LRecv := DEFAULT_RECV_MS;

  if not GHasLastApplied or (GLastApplied.ConnectMs <> LConnect) then
    SCHTTP_SetTimeout(0, LConnect);

  if not GHasLastApplied or (GLastApplied.SendMs <> LSend) then
    SCHTTP_SetTimeout(1, LSend);

  if not GHasLastApplied or (GLastApplied.RecvMs <> LRecv) then
    SCHTTP_SetTimeout(2, LRecv);

  if not GHasLastApplied or (GLastApplied.Cookies <> AOpts.Cookies) then
    SCHTTP_EnableCookies(Ord(AOpts.Cookies));

  if not GHasLastApplied or (GLastApplied.OptionFlags <> AOpts.OptionFlags) then
    SCHTTP_SetOptions(AOpts.OptionFlags);

  { GLastApplied 에는 실제 적용한 effective 타임아웃을 저장 — 다음 호출의 비교가 정확해진다
    (원시 0 을 저장하면 다음 0-옵션 클라이언트가 재적용을 건너뛰어 격리가 다시 깨진다). }
  GLastApplied := AOpts;
  GLastApplied.ConnectMs := LConnect;
  GLastApplied.SendMs := LSend;
  GLastApplied.RecvMs := LRecv;
  GHasLastApplied := True;
end;

/// <summary>
///   요청 직전 진입: lock + 본 클라이언트 옵션 적용 + per-call flags OR.
///     호출자는 try/finally 에서 ExitDllScope 호출.
/// </summary>
procedure EnterDllScope(const AOpts: THttpClientOptions; APerCallFlags: Integer);
begin
  GDllLock.Enter;
  var LFinal := AOpts;
  LFinal.OptionFlags := AOpts.OptionFlags or APerCallFlags;
  ApplyDefaultProxy(LFinal);
  SyncDllOptions(LFinal);
end;

procedure ExitDllScope;
begin
  GDllLock.Leave;
end;

{$REGION 'THttpHeaders'}

constructor THttpHeaders.Create;
begin
  inherited Create;

  FDict := TDictionary<string, string>.Create;
  FOrigName := TDictionary<string, string>.Create;
  FOrder := TStringList.Create;
end;

destructor THttpHeaders.Destroy;
begin
  FOrder.Free;
  FOrigName.Free;
  FDict.Free;

  inherited;
end;

procedure THttpHeaders.Clear;
begin
  FDict.Clear;
  FOrigName.Clear;
  FOrder.Clear;
end;

procedure THttpHeaders.SetValue(const AName, AValue: string);
begin
  var LKey := NormName(AName);
  if not FDict.ContainsKey(LKey) then
  begin
    FOrder.Add(LKey);
    FOrigName.AddOrSetValue(LKey, AName);
  end;

  FDict.AddOrSetValue(LKey, AValue);
end;

procedure THttpHeaders.Add(const AName, AValue: string);
begin
  var LKey := NormName(AName);
  var LExist: string;
  if FDict.TryGetValue(LKey, LExist) then
    FDict.AddOrSetValue(LKey, LExist + ', ' + AValue)
  else
  begin
    FOrder.Add(LKey);
    FOrigName.AddOrSetValue(LKey, AName);
    FDict.AddOrSetValue(LKey, AValue);
  end;
end;

function THttpHeaders.GetValue(const AName, ADefault: string): string;
begin
  if not FDict.TryGetValue(NormName(AName), Result) then
    Result := ADefault;
end;

function THttpHeaders.Contains(const AName: string): Boolean;
begin
  Result := FDict.ContainsKey(NormName(AName));
end;

function THttpHeaders.Count: Integer;
begin
  Result := FOrder.Count;
end;

function THttpHeaders.Names: TArray<string>;
begin
  SetLength(Result, FOrder.Count);
  for var I := 0 to FOrder.Count - 1 do
    Result[I] := FOrigName[FOrder[I]];
end;

function THttpHeaders.ToDllString: string;
begin
  if FOrder.Count = 0 then
    Exit('');

  var LSb := TStringBuilder.Create;
  try
    for var I := 0 to FOrder.Count - 1 do
    begin
      var LKey := FOrder[I];
      LSb.Append(FOrigName[LKey]);
      LSb.Append(': ');
      LSb.Append(FDict[LKey]);
      LSb.Append(#13#10);
    end;
    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;

procedure THttpHeaders.ParseFrom(const ARaw: string);
begin
  Clear;
  if ARaw = '' then
    Exit;

  for var LLine in ARaw.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
  begin
    var LPos := Pos(':', LLine);
    if LPos <= 0 then
      Continue;

    var LName := Trim(Copy(LLine, 1, LPos - 1));
    if LName = '' then
      Continue;

    var LValue := Trim(Copy(LLine, LPos + 1, MaxInt));
    if Contains(LName) then
      Add(LName, LValue)
    else
      SetValue(LName, LValue);
  end;
end;
{$ENDREGION}

{$REGION 'THttpClientResponse'}
type
  /// <summary>
  ///   응답 객체. 헤더는 lazy 파싱(접근 시점에 dictionary 생성).
  /// </summary>
  THttpClientResponse = class(TInterfacedObject, IHttpClientResponse)
  strict private
    FStatusCode: Integer;
    FBody: string;
    FRawHeaders: string;
    FHeaders: THttpHeaders;        // lazy
    FBytes: TBytes;
    FFromBytes: Boolean;             // True: FBytes 가 source-of-truth, FBody 는 lazy
    FBodyCached: Boolean;
    function GetBody: string;
    function GetBodyBytes: TBytes;
    function GetHeader(const AName: string): string;
    function GetHeaders: THttpHeaders;
    function GetIsSuccess: Boolean;
    function GetStatusCode: Integer;
  public
    /// <summary>
    ///   text-mode: body 가 string 으로 들어옴 (기존 RequestSync).
    /// </summary>
    constructor CreateFromString(AStatusCode: Integer; const ABody, ARawHeaders: string);
    /// <summary>
    ///   bytes-mode: body 가 raw bytes (RequestSyncBinary). 변환 0.
    /// </summary>
    constructor CreateFromBytes(AStatusCode: Integer; const ABytes: TBytes; const ARawHeaders: string);
    destructor Destroy; override;

    procedure SaveToFile(const AFileName: string);
    procedure SaveToStream(AStream: TStream);
    function AsJson: TJsonBaseObject;
    function AsJsonObject: TJsonObject;
    function AsJsonArray: TJsonArray;
  end;

  /// <summary>
  ///   응답 body 를 T 타입으로 역직렬화 (<c>System.JsonMapper</c> 사용).
  ///     인터페이스 generic 제약 우회를 위한 utility class.
  ///     사용: <c>var LUser := THttpResponse.MapTo&lt;TUser&gt;(LResp);</c>
  ///     클래스 인스턴스는 호출자가 Free.
  /// </summary>
  THttpResponse = class
    class function MapTo<T>(const AResp: IHttpClientResponse): T; static;
  end;

  /// <summary>
  ///   요청 body 에 T(레코드/클래스) 를 JSON 직렬화하여 설정.
  ///     <c>System.JsonMapper</c> 사용. Content-Type=application/json 자동.
  ///     체이닝: <c>THttpRequest.Json&lt;TOrder&gt;(R.Method(hmPost).Url(u), LOrder).Send;</c>
  /// </summary>
  THttpRequest = class
    class function Json<T>(const AReq: IHttpClientRequest; const AValue: T): IHttpClientRequest; static;
  end;

  /// <summary>
  ///   이름이 부여된 요청 — batch named 호출에 사용.
  /// </summary>
  TNamedRequest = record
    Name: string;
    Request: IHttpClientRequest;
    class function Of_(const AName: string; const AReq: IHttpClientRequest): TNamedRequest; static;
  end;

  /// <summary>
  ///   요청 batch — 한 화면에서 여러 API 동시 호출 + 모두 완료 시 콜백.
  ///     콜백은 메인 VCL 스레드에서 실행 (UI 갱신 안전).
  ///     각 요청이 독립적으로 실행되므로 RTT 가 큰 호출 N개의 총 시간 ≈ max(RTT) (sequential 시 sum).
  /// </summary>
  THttpBatch = class
    /// <summary>
    ///   인덱스 기반 — 결과 배열 순서 = 요청 배열 순서.
    /// </summary>
    class procedure WhenAll(const ARequests: TArray<IHttpClientRequest>; const ACallback: TProc<TArray<IHttpClientResponse>>); static;
    /// <summary>
    ///   이름 기반 — 결과 dict 로 접근.
    ///     <c>dict</c>는 콜백 종료 시 자동 free (호출자 free 불요).
    /// </summary>
    class procedure WhenAllNamed(const ARequests: TArray<TNamedRequest>; const ACallback: TProc<TDictionary<string, IHttpClientResponse>>); static;
  end;

constructor THttpClientResponse.CreateFromString(AStatusCode: Integer; const ABody, ARawHeaders: string);
begin
  inherited Create;

  FStatusCode := AStatusCode;
  FBody := ABody;
  FBodyCached := True;
  FRawHeaders := ARawHeaders;
end;

constructor THttpClientResponse.CreateFromBytes(AStatusCode: Integer; const ABytes: TBytes; const ARawHeaders: string);
begin
  inherited Create;

  FStatusCode := AStatusCode;
  FBytes := ABytes;
  FFromBytes := True;
  FRawHeaders := ARawHeaders;
end;

destructor THttpClientResponse.Destroy;
begin
  FHeaders.Free;

  inherited;
end;

function THttpClientResponse.GetBody: string;
begin
  if not FBodyCached then
  begin
    if Length(FBytes) > 0 then
      FBody := TEncoding.UTF8.GetString(FBytes);

    FBodyCached := True;
  end;

  Result := FBody;
end;

function THttpClientResponse.GetBodyBytes: TBytes;
begin
  if (not FFromBytes) and (Length(FBytes) = 0) and (FBody <> '') then
    FBytes := TEncoding.UTF8.GetBytes(FBody);

  Result := FBytes;
end;

function THttpClientResponse.GetHeader(const AName: string): string;
begin
  Result := GetHeaders.GetValue(AName);
end;

function THttpClientResponse.GetHeaders: THttpHeaders;
begin
  if FHeaders = nil then
  begin
    FHeaders := THttpHeaders.Create;
    if FRawHeaders <> '' then
      FHeaders.ParseFrom(FRawHeaders);
  end;

  Result := FHeaders;
end;

function THttpClientResponse.GetIsSuccess: Boolean;
begin
  Result := (FStatusCode >= 200) and (FStatusCode < 300);
end;

function THttpClientResponse.GetStatusCode: Integer;
begin
  Result := FStatusCode;
end;

procedure THttpClientResponse.SaveToFile(const AFileName: string);
begin
  TFile.WriteAllBytes(AFileName, GetBodyBytes);
end;

procedure THttpClientResponse.SaveToStream(AStream: TStream);
begin
  var LBytes := GetBodyBytes;
  if Length(LBytes) > 0 then
    AStream.WriteBuffer(LBytes[0], Length(LBytes));
end;

function THttpClientResponse.AsJson: TJsonBaseObject;
begin
  Result := nil;
  try
    // UTF-8 bytes 우선 (변환 회피), 없으면 string body.
    var LBytes := GetBodyBytes;
    if Length(LBytes) > 0 then
      Result := TJsonBaseObject.Parse(LBytes)
    else
    if FBody <> '' then
      Result := TJsonBaseObject.Parse(FBody);
  except
    on E: Exception do
    begin
      // 잘못된 JSON 은 nil 로 반환(파싱 실패 시 nil 계약 보존).
      FreeAndNil(Result);
      Result := nil;
    end;
  end;
end;

function THttpClientResponse.AsJsonObject: TJsonObject;
begin
  var LValue := AsJson;
  if LValue is TJsonObject then
    Result := TJsonObject(LValue)
  else
  begin
    LValue.Free;
    Result := nil;
  end;
end;

function THttpClientResponse.AsJsonArray: TJsonArray;
begin
  var LValue := AsJson;
  if LValue is TJsonArray then
    Result := TJsonArray(LValue)
  else
  begin
    LValue.Free;
    Result := nil;
  end;
end;

class function THttpResponse.MapTo<T>(const AResp: IHttpClientResponse): T;
begin
  Result := System.JsonMapper.TJsonMapper.FromJson<T>(AResp.Body);
end;

class function THttpRequest.Json<T>(const AReq: IHttpClientRequest; const AValue: T): IHttpClientRequest;
begin
  if AReq = nil then
    raise EHttpError.Create('THttpRequest.Json: nil request');

  Result := AReq.Json(System.JsonMapper.TJsonMapper.ToJsonString<T>(AValue));
end;

{$REGION 'TNamedRequest / THttpBatch'}

class function TNamedRequest.Of_(const AName: string; const AReq: IHttpClientRequest): TNamedRequest;
begin
  Result.Name := AName;
  Result.Request := AReq;
end;

{ ── Batch state — anonymous method 클로저가 capture (interface ref-counted)
  마지막 응답 도착 시 콜백 실행 후 자연 해제. ── }
type
  IBatchIdxState = interface
    ['{D8E1F2A3-4B5C-4D6E-9F70-1A2B3C4D5E61}']
    procedure SetResult(AIdx: Integer; const AResp: IHttpClientResponse);
  end;

  TBatchIdxState = class(TInterfacedObject, IBatchIdxState)
  strict private
    FCount: Integer;
    FDone: Integer;
    FLock: TCriticalSection;
    FResults: TArray<IHttpClientResponse>;

    FCallback: TProc<TArray<IHttpClientResponse>>;
  public
    constructor Create(ACount: Integer; const ACallback: TProc<TArray<IHttpClientResponse>>);
    destructor Destroy; override;

    procedure SetResult(AIdx: Integer; const AResp: IHttpClientResponse);
  end;

  IBatchNamedState = interface
    ['{E9F2A3B4-5C6D-4E7F-A081-2B3C4D5E6F72}']
    procedure SetResult(const AName: string; const AResp: IHttpClientResponse);
  end;

  TBatchNamedState = class(TInterfacedObject, IBatchNamedState)
  strict private
    FCount: Integer;
    FDone: Integer;
    FLock: TCriticalSection;
    FResults: TDictionary<string, IHttpClientResponse>;

    FCallback: TProc<TDictionary<string, IHttpClientResponse>>;
  public
    constructor Create(ACount: Integer; const ACallback: TProc<TDictionary<string, IHttpClientResponse>>);
    destructor Destroy; override;

    procedure SetResult(const AName: string; const AResp: IHttpClientResponse);
  end;

constructor TBatchIdxState.Create(ACount: Integer; const ACallback: TProc<TArray<IHttpClientResponse>>);
begin
  inherited Create;

  FLock := TCriticalSection.Create;
  FCount := ACount;
  FCallback := ACallback;
  SetLength(FResults, ACount);
end;

destructor TBatchIdxState.Destroy;
begin
  FLock.Free;

  inherited;
end;

procedure TBatchIdxState.SetResult(AIdx: Integer; const AResp: IHttpClientResponse);
var
  LDone: Boolean;
begin

  FLock.Enter;
  try
    FResults[AIdx] := AResp;
    Inc(FDone);
    LDone := FDone >= FCount;
  finally
    FLock.Leave;
  end;

  if LDone and Assigned(FCallback) then
    FCallback(FResults);
end;

constructor TBatchNamedState.Create(ACount: Integer; const ACallback: TProc<TDictionary<string, IHttpClientResponse>>);
begin
  inherited Create;

  FLock := TCriticalSection.Create;
  FCount := ACount;
  FCallback := ACallback;
  FResults := TDictionary<string, IHttpClientResponse>.Create;
end;

destructor TBatchNamedState.Destroy;
begin
  FResults.Free;
  FLock.Free;

  inherited;
end;

procedure TBatchNamedState.SetResult(const AName: string; const AResp: IHttpClientResponse);
begin
  var LDone: Boolean;

  FLock.Enter;
  try
    FResults.AddOrSetValue(AName, AResp);
    Inc(FDone);
    LDone := FDone >= FCount;
  finally
    FLock.Leave;
  end;

  if LDone and Assigned(FCallback) then
    FCallback(FResults);
end;

class procedure THttpBatch.WhenAll(const ARequests: TArray<IHttpClientRequest>; const ACallback: TProc<TArray<IHttpClientResponse>>);
var
  LState: IBatchIdxState;
begin
  if not Assigned(ACallback) then
    raise EHttpError.Create(SWhenAllCallbackNil);

  if Length(ARequests) = 0 then
  begin
    ACallback([]);
    Exit;
  end;

  { 전송 시작 전에 nil 요청을 먼저 검사한다 — 루프 중간에 raise 하면 앞 요청들은 이미 전송됐는데
    카운트가 안 맞아 완료 콜백이 영영 발화하지 않는다(대기 상태 누수). }
  for var I := 0 to High(ARequests) do
    if ARequests[I] = nil then
      raise EHttpError.Create(Format(SWhenAllRequestNil, [I]));

  LState := TBatchIdxState.Create(Length(ARequests), ACallback);
  for var I := 0 to High(ARequests) do
  begin
    var LIdx := I;  // for var 캡처용 local
    var LReq := ARequests[I];
    LReq.SendAsync(
      procedure(AResp: IHttpClientResponse)
      begin
        LState.SetResult(LIdx, AResp);
      end);
  end;
end;

class procedure THttpBatch.WhenAllNamed(const ARequests: TArray<TNamedRequest>; const ACallback: TProc<TDictionary<string, IHttpClientResponse>>);
var
  LState: IBatchNamedState;
begin
  if not Assigned(ACallback) then
    raise EHttpError.Create(SWhenAllNamedCallbackNil);

  if Length(ARequests) = 0 then
  begin
    var LEmpty := TDictionary<string, IHttpClientResponse>.Create;
    try
      ACallback(LEmpty);
    finally
      LEmpty.Free;
    end;

    Exit;
  end;

  LState := TBatchNamedState.Create(Length(ARequests), ACallback);
  for var I := 0 to High(ARequests) do
  begin
    var LName := ARequests[I].Name;
    var LReq := ARequests[I].Request;
    if LReq = nil then
      raise EHttpError.Create(Format(SWhenAllNamedRequestNil, [LName]));

    LReq.SendAsync(
      procedure(AResp: IHttpClientResponse)
      begin
        LState.SetResult(LName, AResp);
      end);
  end;
end;

{$ENDREGION}

{$REGION 'THttpClientRequest'}
type
  THttpClientRequest = class(TInterfacedObject, IHttpClientRequest)
  strict private
    FBody: string;
    FBodyBytes: TBytes;
    FHasBinaryBody: Boolean;
    FHeaders: THttpHeaders;
    FMethod: THttpMethod;
    FOwner: THttpClient;
    FOwnerRef: IHttpClient;   // 소유 클라이언트를 참조카운트로 pin — 요청이 클라이언트보다 오래 살아도 FOwner.Opts UAF 방지
    FPerCallFlags: Integer;
    FUrl: string;

    function BuildHeaders: string;
    procedure RequireUrl(const AOp: string);
  public
    constructor Create(AOwner: THttpClient);
    destructor Destroy; override;

    function  Accept(const AValue: string): IHttpClientRequest;
    function  BasicAuth(const AUser, APass: string): IHttpClientRequest;
    function  Bearer(const AToken: string): IHttpClientRequest;
    function  Body(const AValue: string): IHttpClientRequest;
    function  BodyBytes(const ABytes: TBytes): IHttpClientRequest;
    function  BodyStream(AStream: TStream): IHttpClientRequest;
    function  ContentType(const AValue: string): IHttpClientRequest;
    function  GetHeadersString: string;
    function  GetUrl: string;
    function  Method(AValue: THttpMethod): IHttpClientRequest;
    function  Header(const AName, AValue: string): IHttpClientRequest;
    function  Headers(const ARaw: string): IHttpClientRequest;
    function  IgnoreSsl: IHttpClientRequest;
    function  Json(const AValue: string): IHttpClientRequest;
    function  JsonArray(const AArr: TJsonArray): IHttpClientRequest;
    function  JsonObject(const AObj: TJsonObject): IHttpClientRequest;
    function  NoRedirect: IHttpClientRequest;
    function  Url(const AValue: string): IHttpClientRequest;
    function  Send: IHttpClientResponse;
    procedure SendAsync(const ACallback: TProc<IHttpClientResponse>);
    function  SendConcurrent: IHttpClientResponse;
    function  SendStream(const ACallback: THttpStreamProc): IHttpStreamHandle;
  end;

constructor THttpClientRequest.Create(AOwner: THttpClient);
begin
  inherited Create;

  FOwner := AOwner;
  FOwnerRef := AOwner;   // 참조카운트 pin — deferred/저장된 요청이 클라이언트 해제 후 Send 해도 FOwner 유효
  FMethod := hmGet;
  FHeaders := THttpHeaders.Create;
end;

destructor THttpClientRequest.Destroy;
begin
  FHeaders.Free;

  inherited;
end;

procedure THttpClientRequest.RequireUrl(const AOp: string);
begin
  if FUrl = '' then
    raise EHttpError.Create(Format(SUrlEmpty, [AOp]));
end;

function THttpClientRequest.BuildHeaders: string;
begin
  Result := FHeaders.ToDllString;
end;

function THttpClientRequest.Method(AValue: THttpMethod): IHttpClientRequest;
begin
  FMethod := AValue;
  Result := Self;
end;

function THttpClientRequest.Url(const AValue: string): IHttpClientRequest;
begin
  FUrl := AValue;
  Result := Self;
end;

function THttpClientRequest.Header(const AName, AValue: string): IHttpClientRequest;
begin
  FHeaders.SetValue(AName, AValue);
  Result := Self;
end;

function THttpClientRequest.Headers(const ARaw: string): IHttpClientRequest;
begin
  if (ARaw <> '') then
  begin
    FHeaders.ParseFrom(ARaw);
  end;

  Result := Self;
end;

function THttpClientRequest.ContentType(const AValue: string): IHttpClientRequest;
begin
  Result := Header('Content-Type', AValue);
end;

function THttpClientRequest.Accept(const AValue: string): IHttpClientRequest;
begin
  Result := Header('Accept', AValue);
end;

function THttpClientRequest.Bearer(const AToken: string): IHttpClientRequest;
begin
  Result := Header('Authorization', 'Bearer ' + AToken);
end;

function THttpClientRequest.BasicAuth(const AUser, APass: string): IHttpClientRequest;
begin
  var LRaw := TEncoding.UTF8.GetBytes(AUser + ':' + APass);
  Result := Header('Authorization', 'Basic ' + TBase64.Encode(LRaw));
end;

function THttpClientRequest.Body(const AValue: string): IHttpClientRequest;
begin
  FBody := AValue;
  FHasBinaryBody := False;
  Result := Self;
end;

function THttpClientRequest.BodyBytes(const ABytes: TBytes): IHttpClientRequest;
begin
  FBodyBytes := ABytes;
  FHasBinaryBody := True;
  Result := Self;
end;

function THttpClientRequest.BodyStream(AStream: TStream): IHttpClientRequest;
begin
  if AStream = nil then
    raise EHttpError.Create('BodyStream: nil stream');

  var LSize := AStream.Size - AStream.Position;
  SetLength(FBodyBytes, LSize);
  if LSize > 0 then
    AStream.ReadBuffer(FBodyBytes[0], LSize);

  FHasBinaryBody := True;
  Result := Self;
end;

function THttpClientRequest.Json(const AValue: string): IHttpClientRequest;
begin
  FBody := AValue;
  FHasBinaryBody := False;
  if not FHeaders.Contains('Content-Type') then
    FHeaders.SetValue('Content-Type', 'application/json; charset=utf-8');

  Result := Self;
end;

function THttpClientRequest.JsonObject(const AObj: TJsonObject): IHttpClientRequest;
begin
  if AObj = nil then
    raise EHttpError.Create('JsonObject: nil');

  Result := Json(AObj.ToJSON);
end;

function THttpClientRequest.JsonArray(const AArr: TJsonArray): IHttpClientRequest;
begin
  if AArr = nil then
    raise EHttpError.Create('JsonArray: nil');

  Result := Json(AArr.ToJSON);
end;

function THttpClientRequest.GetHeadersString: string;
begin
  Result := FHeaders.ToDllString;
end;

function THttpClientRequest.GetUrl: string;
begin
  Result := FUrl;
end;

function THttpClientRequest.IgnoreSsl: IHttpClientRequest;
begin
  FPerCallFlags := FPerCallFlags or SCHTTP_OPT_IGNORE_SSL;
  Result := Self;
end;

function THttpClientRequest.NoRedirect: IHttpClientRequest;
begin
  FPerCallFlags := FPerCallFlags or SCHTTP_OPT_NO_REDIRECT;
  Result := Self;
end;

function THttpClientRequest.Send: IHttpClientResponse;
begin
  RequireUrl('Send');

  var LOutBody: PWideChar := nil;
  var LOutHeaders: PWideChar := nil;
  var LOutBodyLen: Integer := 0;
  var LMethodS := FMethod.ToString;
  var LUrlS := FUrl;
  var LHdrS := BuildHeaders;
  var LBodyS := FBody;
  var LBin := FBodyBytes;
  var LStatus: Integer;

  EnterDllScope(FOwner.Opts, FPerCallFlags);
  try
    if FHasBinaryBody then
      LStatus := SCHTTP_RequestBinaryBodySync(
        PWideChar(LMethodS), PWideChar(LUrlS), PWideChar(LHdrS),
        Pointer(LBin), Length(LBin),
        @LOutBody, @LOutBodyLen, @LOutHeaders)
    else
      LStatus := SCHTTP_RequestSync(
        PWideChar(LMethodS), PWideChar(LUrlS), PWideChar(LHdrS),
        PWideChar(LBodyS), @LOutBody, @LOutBodyLen, @LOutHeaders);
  finally
    ExitDllScope;
  end;

  var LBody: string := '';
  var LHeaders: string := '';
  try
    if LOutBody <> nil then
      SetString(LBody, LOutBody, LOutBodyLen);

    if LOutHeaders <> nil then
      LHeaders := string(LOutHeaders);
  finally
    if LOutBody <> nil then
      SCHTTP_Free(LOutBody);

    if LOutHeaders <> nil then
      SCHTTP_Free(LOutHeaders);
  end;

  Result := THttpClientResponse.CreateFromString(LStatus, LBody, LHeaders);
end;

{ ── SendConcurrent: SendAsync + 참조카운트 대기 컨텍스트 ──
  참조카운트 인터페이스로 이벤트/응답을 잡아, 백스톱 타임아웃으로 이 메서드가 먼저
  반환해도 늦은 콜백이 아직 살아있는 이벤트를 안전하게 건드린다(free-while-pending 경합 제거).
  콜백이 ctx 를 캡처(ref+1) → 콜백 발화 전까지 ctx 수명 보장. }
type
  ISyncWaitCtx = interface
    ['{7B2E4C61-9A3D-4F82-B5E1-0C7D6A2F14E8}']
    procedure Complete(const AResp: IHttpClientResponse);
    function  WaitResult(ATimeoutMs: Cardinal): IHttpClientResponse;
  end;

  TSyncWaitCtx = class(TInterfacedObject, ISyncWaitCtx)
  strict private
    FEvent: TEvent;
    FResponse: IHttpClientResponse;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Complete(const AResp: IHttpClientResponse);
    function  WaitResult(ATimeoutMs: Cardinal): IHttpClientResponse;
  end;

constructor TSyncWaitCtx.Create;
begin
  inherited Create;

  // manual-reset, non-signaled
  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TSyncWaitCtx.Destroy;
begin
  FEvent.Free;

  inherited;
end;

procedure TSyncWaitCtx.Complete(const AResp: IHttpClientResponse);
begin
  // 콜백 스레드에서 호출 — 필드 대입(인터페이스 ref+1) + 이벤트 시그널만(스레드 안전).
  // 메인 마샬링 금지: 호출자(워커)가 WaitResult 로 블록 중일 수 있어 마샬링 시 교착 위험.
  FResponse := AResp;
  FEvent.SetEvent;
end;

function TSyncWaitCtx.WaitResult(ATimeoutMs: Cardinal): IHttpClientResponse;
begin
  // FResponse 는 시그널 이후에만 읽는다(SetEvent→WaitFor happens-before 로 안전).
  if FEvent.WaitFor(ATimeoutMs) = wrSignaled then
    Result := FResponse
  else
    Result := nil;
end;

function THttpClientRequest.SendConcurrent: IHttpClientResponse;
var
  LCtx: ISyncWaitCtx;   // 클로저가 캡처 → 반드시 var 블록 지역변수(인라인 캡처 금지)
begin
  RequireUrl('SendConcurrent');

  LCtx := TSyncWaitCtx.Create;

  { 백스톱 타임아웃 — DLL 자체 타임아웃(connect/send/recv)이 먼저 콜백을 발화하므로 실제로는
    도달하지 않는 넉넉한 상한. recv 옵션 0(미지정)은 DLL 기본값으로 매핑 후 전체 합 + 여유. }
  var LRecv := FOwner.Opts.RecvMs;
  if LRecv <= 0 then
    LRecv := DEFAULT_RECV_MS;

  var LTimeoutMs := Cardinal(DEFAULT_CONNECT_MS + DEFAULT_SEND_MS + LRecv + 15000);

  { 콜백이 LCtx 를 참조카운트로 붙잡는다 — 이 메서드가 백스톱으로 먼저 반환해도 콜백이
    발화할 때까지 ctx(및 FEvent)가 살아있음이 보장된다. }
  SendAsync(
    procedure(AResp: IHttpClientResponse)
    begin
      LCtx.Complete(AResp);
    end);

  Result := LCtx.WaitResult(LTimeoutMs);
  if Result = nil then
  begin
    // 병리적 백스톱 타임아웃 — 수동 해제 없음. 늦은 콜백의 클로저 ref 가 사라질 때
    // 참조카운트 ctx 가 해제되며, 그 콜백은 살아있는 이벤트를 안전하게 건드린다.
    Result := THttpClientResponse.CreateFromString(0, 'SendConcurrent timeout', '');
  end;
end;

{ ── 비동기 콜백 인프라 ── }
type
  TAsyncCtx = class
    Callback: TProc<IHttpClientResponse>;
  end;

  TStreamCtx = class
    Callback: THttpStreamProc;
    Handle: Pointer;  // THttpStreamHandle 약참조 (handle.FDone 갱신용)
    Serial: Int64;    // 고유 식별자 — 해제 후 주소 재사용(ABA) 시 늦은 클로저의 오작동 차단
  end;

  TDownloadCtx = class
    Progress: THttpProgress;
    Complete: TProc<Boolean>;
  end;

  TWSCtx = class
    CallbackEx: THttpWSProcEx;
    WS: Pointer;  // THttpWebSocket 약참조 (상태 갱신용)
    Serial: Int64;    // 고유 식별자 — 해제 후 주소 재사용(ABA) 시 늦은 close 클로저의 오작동 차단
  end;
  TWSCtxList = TList<TWSCtx>;

  THttpStreamHandle = class(TInterfacedObject, IHttpStreamHandle)
  strict private
    FDone: Boolean;
    FReqId: Integer;
    FCtx: Pointer;  // TStreamCtx 약참조 — Destroy 에서 중립화하여 늦은 콜백의 Done 기록 차단

    function  GetIsDone: Boolean;
    function  GetRequestId: Integer;
  public
    constructor Create(AReqId: Integer);
    destructor Destroy; override;

    procedure Cancel;
    procedure SetCtx(ACtx: Pointer);
    procedure SetRequestId(AValue: Integer);

    property Done: Boolean read FDone write FDone;
  end;

  THttpWebSocket = class(TInterfacedObject, IHttpWebSocket)
  strict private
    FConnected: Boolean;
    FConnId: Integer;
    FCtx: Pointer;  // TWSCtx 약참조 (Destroy 에서 중립화하여 늦은 콜백 차단)
    FProtocol: string;

    function  GetConnectionId: Integer;
    function  GetIsConnected: Boolean;
    function  GetProtocol: string;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Close;
    procedure CloseWith(ACode: Integer; const AReason: string);
    function  Send(const AText: string): Boolean;
    function  SendBinary(const ABytes: TBytes): Boolean;
    procedure SetConnectionId(AValue: Integer);
    procedure SetCtx(ACtx: Pointer);

    property Connected: Boolean read FConnected write FConnected;
    property Protocol: string read FProtocol write FProtocol;
  end;

var
  GStreamLock: TCriticalSection;
  GStreamCtxs: TList<TStreamCtx>;
  GWSLock: TCriticalSection;
  GWSCtxs: TWSCtxList;
  GCtxSerial: Int64;   // Stream/WS ctx 고유 serial 발급기(ABA 방어, TInterlocked 로 증가)

procedure RegisterStreamCtx(ACtx: TStreamCtx);
begin
  if (GStreamLock = nil) then
  begin
    Exit;
  end;

  GStreamLock.Enter;
  try
    GStreamCtxs.Add(ACtx);
  finally
    GStreamLock.Leave;
  end;
end;

// 레지스트리에서 ACtx 를 제거했으면 True(=호출자가 Free 책임). 이미 없거나 종료 후면 False.
function UnregisterStreamCtx(ACtx: TStreamCtx): Boolean;
begin
  Result := False;
  if (GStreamLock = nil) then
  begin
    Exit;
  end;

  GStreamLock.Enter;
  try
    Result := GStreamCtxs.Remove(ACtx) >= 0;
  finally
    GStreamLock.Leave;
  end;
end;

procedure DisposeOrphanStreamCtxs;
var
  LOrphans: TArray<TStreamCtx>;
begin
  if (GStreamLock = nil) then
  begin
    Exit;
  end;

  GStreamLock.Enter;
  try
    LOrphans := GStreamCtxs.ToArray;
    GStreamCtxs.Clear;
  finally
    GStreamLock.Leave;
  end;

  for var I := 0 to High(LOrphans) do
  begin
    try
      LOrphans[I].Free;
    except
      // 종료 중 이중 해제 방어
    end;
  end;
end;

procedure RegisterWSCtx(ACtx: TWSCtx);
begin
  if (GWSLock = nil) then
  begin
    Exit;
  end;

  GWSLock.Enter;
  try
    GWSCtxs.Add(ACtx);
  finally
    GWSLock.Leave;
  end;
end;

// 레지스트리에서 ACtx 를 제거했으면 True(=호출자가 Free 책임). 이미 없거나 종료 후면 False.
function UnregisterWSCtx(ACtx: TWSCtx): Boolean;
begin
  Result := False;
  if (GWSLock = nil) then
  begin
    Exit;
  end;

  GWSLock.Enter;
  try
    Result := GWSCtxs.Remove(ACtx) >= 0;
  finally
    GWSLock.Leave;
  end;
end;

procedure DisposeOrphanWSCtxs;
var
  LOrphans: TArray<TWSCtx>;
begin
  if (GWSLock = nil) then
  begin
    Exit;
  end;

  GWSLock.Enter;
  try
    LOrphans := GWSCtxs.ToArray;
    GWSCtxs.Clear;
  finally
    GWSLock.Leave;
  end;

  for var I := 0 to High(LOrphans) do
  begin
    try
      LOrphans[I].Free;
    except
      // 종료 중 이중 해제 방어
    end;
  end;
end;

procedure AsyncResponseCb(AStatusCode: Integer; ABody: PWideChar; ABodyLen: Integer; AHeaders: PWideChar; AError: PWideChar; AUserData: Pointer); stdcall;
var
  LCtx: TAsyncCtx;
  LBody: string;
  LHeaders: string;
  LStatus: Integer;
  LCb: TProc<IHttpClientResponse>;
begin
  LCtx := TAsyncCtx(AUserData);
  if LCtx = nil then
    Exit;

  LCb := LCtx.Callback;

  if (AError <> nil) and (AError^ <> #0) then
  begin
    LStatus := 0;
    LBody := string(AError);
  end
  else
  begin
    LStatus := AStatusCode;
    if (ABody <> nil) and (ABodyLen > 0) then
      SetString(LBody, ABody, ABodyLen)
    else
      LBody := '';
  end;

  if AHeaders <> nil then
    LHeaders := string(AHeaders)
  else
    LHeaders := '';

  TThread.Queue(TThread(nil),
    procedure
    begin
      try
        var R: IHttpClientResponse := THttpClientResponse.CreateFromString(LStatus, LBody, LHeaders);
        if Assigned(LCb) then
          LCb(R);
      finally
        LCtx.Free;
      end;
    end);
end;

procedure THttpClientRequest.SendAsync(const ACallback: TProc<IHttpClientResponse>);
begin
  RequireUrl('SendAsync');
  if not Assigned(ACallback) then
    raise EHttpError.Create(SSendAsyncCallbackNil);

  var LCtx := TAsyncCtx.Create;
  LCtx.Callback := ACallback;

  var LReqId: Integer;
  EnterDllScope(FOwner.Opts, FPerCallFlags);
  try
    LReqId := SCHTTP_Request(
      PWideChar(FMethod.ToString), PWideChar(FUrl),
      PWideChar(BuildHeaders), PWideChar(FBody),
      @AsyncResponseCb, LCtx);
  finally
    ExitDllScope;
  end;

  if (LReqId <= 0) then
  begin
    // 시작 실패 — DLL 이 AsyncResponseCb 를 호출하지 않으므로 ctx 누수 방지를 위해
    // 직접 해제하고 오류 응답을 합성해 호출자에게 통지한다.
    var LCb := LCtx.Callback;
    LCtx.Free;
    TThread.Queue(nil,
      procedure
      begin
        if Assigned(LCb) then
          LCb(THttpClientResponse.CreateFromString(0, 'Failed to start HTTP request', ''));
      end);
  end;
end;

procedure StreamCb(AChunk: PWideChar; ADone: Integer; AError: PWideChar; AUserData: Pointer); stdcall;
var
  LCtx: TStreamCtx;
  LChunk: string;
  LError: string;
  LDone: Boolean;
  LCb: THttpStreamProc;
  LSerial: Int64;
begin
  LCtx := TStreamCtx(AUserData);
  if LCtx = nil then
    Exit;

  // 종료(finalization) 경합 방어: DLL 워커 스레드가 늦게 호출할 때 LCtx 가 이미
  // DisposeOrphanStreamCtxs 로 해제됐을 수 있다. 등록 여부 확인 + 필드 읽기를 같은
  // 락 안에서 수행해 제거/해제와 상호배제한다(락이 read-fields 와 free 를 직렬화).
  var LLock := GStreamLock;
  if LLock = nil then
    Exit;

  LLock.Enter;
  try
    if (GStreamCtxs = nil) or (GStreamCtxs.IndexOf(LCtx) < 0) then
      Exit;
    LCb := LCtx.Callback;
    LSerial := LCtx.Serial;   // queue 시점 serial 캡처(ABA 방어)
  finally
    LLock.Leave;
  end;

  if AChunk <> nil then
    LChunk := string(AChunk)
  else
    LChunk := '';

  if AError <> nil then
    LError := string(AError)
  else
    LError := '';

  LDone := ADone <> 0;

  TThread.Queue(TThread(nil),
    procedure
    begin
      try
        if Assigned(LCb) then
          LCb(LChunk, LDone, LError);
      finally
        if LDone then
        begin
          // Done 기록을 락 안에서 재확인·재-읽기 한다. 핸들은 값 캡처하지 않는다 — 이 지연 실행
          // 시점에 호출자가 인터페이스를 놓아 이미 해제됐을 수 있기 때문. 핸들 Destroy 가 락 안에서
          // LCtx.Handle 을 nil 로 중립화하므로, 여기서 nil 이면 건너뛴다(freed 핸들 기록 UAF 방지).
          var LLk := GStreamLock;
          if LLk <> nil then
          begin
            LLk.Enter;
            try
              // IndexOf + Serial 일치 — 주소 재사용(ABA)된 다른 ctx 를 잘못 건드리지 않게.
              if (GStreamCtxs <> nil) and (GStreamCtxs.IndexOf(LCtx) >= 0) and (LCtx.Serial = LSerial) then
              begin
                var LH := THttpStreamHandle(LCtx.Handle);
                if LH <> nil then
                begin
                  LH.Done := True;
                  LH.SetCtx(nil);   // 곧 이 ctx 를 Free 하므로 핸들→ctx back-ref 를 끊는다(주소 재사용 ABA 방지)
                end;
              end;
            finally
              LLk.Leave;
            end;
          end;

          // 회수도 serial 일치한 쪽만(ABA/이중해제 방지).
          var LOwns := False;
          var LLk3 := GStreamLock;
          if LLk3 <> nil then
          begin
            LLk3.Enter;
            LOwns := (GStreamCtxs <> nil) and (GStreamCtxs.IndexOf(LCtx) >= 0) and (LCtx.Serial = LSerial);
            if LOwns then
              GStreamCtxs.Remove(LCtx);
            LLk3.Leave;
          end;

          if LOwns then
            LCtx.Free;
        end;
      end;
    end
  );
end;

function THttpClientRequest.SendStream(const ACallback: THttpStreamProc): IHttpStreamHandle;
begin
  RequireUrl('SendStream');
  if not Assigned(ACallback) then
    raise EHttpError.Create(SSendStreamCallbackNil);

  var LHandle := THttpStreamHandle.Create(0);
  var LCtx := TStreamCtx.Create;
  LCtx.Callback := ACallback;
  LCtx.Handle := LHandle;
  LCtx.Serial := TInterlocked.Increment(GCtxSerial);   // ABA 방어 serial
  RegisterStreamCtx(LCtx);
  LHandle.SetCtx(LCtx);   // 핸들→ctx back-ref: 핸들 Destroy 가 ctx.Handle 을 중립화할 수 있도록

  var LReqId: Integer;
  EnterDllScope(FOwner.Opts, FPerCallFlags);
  try
    LReqId := SCHTTP_RequestStream(
      PWideChar(FMethod.ToString), PWideChar(FUrl),
      PWideChar(BuildHeaders), PWideChar(FBody),
      @StreamCb, LCtx);
  finally
    ExitDllScope;
  end;

  LHandle.SetRequestId(LReqId);

  if (LReqId <= 0) then
  begin
    // 시작 실패 — DLL 이 StreamCb 를 호출하지 않으므로 종료 콜백을 합성해 호출자에게 통지.
    // single-free 보장(콜백/finalization 과 경합해도 제거 성공한 쪽만 Free).
    // 잔존 위험(범위 밖): DLL 이 계약 위반으로 reqId<=0 인데 StreamCb 를 호출하면 DLL 스레드의
    // LCtx 즉시 접근은 막지 못함. 완전 차단하려면 실패경로 Free 를 finalization 으로 미뤄야 함.
    if UnregisterStreamCtx(LCtx) then
    begin
      LCtx.Free;
    end;

    LHandle.SetCtx(nil);   // ctx 를 방금 Free 했으므로 핸들→ctx back-ref 를 끊는다(Destroy 의 stale 접근 방지)
    LHandle.Done := True;
    TThread.Queue(nil,
      procedure
      begin
        ACallback('', True, 'Failed to start HTTP request');
      end
    );
  end;

  Result := LHandle;
end;

{$ENDREGION}

{$REGION 'THttpStreamHandle'}

constructor THttpStreamHandle.Create(AReqId: Integer);
begin
  inherited Create;

  FReqId := AReqId;
end;

destructor THttpStreamHandle.Destroy;
begin
  // ctx 의 핸들 약참조를 끊는다 — 스트림이 아직 진행 중일 때 호출자가 인터페이스를 놓아 이 핸들이
  // 해제되면, 늦은 StreamCb 큐 클로저가 이미 해제된 핸들에 Done 을 기록하는 UAF 가 발생한다.
  // 락 안에서 중립화하여 클로저의 락-안 재확인과 직렬화한다.
  // (ctx 자체는 스트림 완료(Done) 시 콜백 경로가 해제하므로 여기서 제거·해제하지 않는다)
  if (FCtx <> nil) and (GStreamLock <> nil) then
  begin
    GStreamLock.Enter;
    try
      if (GStreamCtxs <> nil) and (GStreamCtxs.IndexOf(TStreamCtx(FCtx)) >= 0) then
      begin
        TStreamCtx(FCtx).Handle := nil;
      end;
    finally
      GStreamLock.Leave;
    end;
  end;

  inherited;
end;

procedure THttpStreamHandle.SetCtx(ACtx: Pointer);
begin
  FCtx := ACtx;
end;

function THttpStreamHandle.GetIsDone: Boolean;
begin
  Result := FDone;
end;

function THttpStreamHandle.GetRequestId: Integer;
begin
  Result := FReqId;
end;

procedure THttpStreamHandle.Cancel;
begin
  if (not FDone) and (FReqId > 0) then
    SCHTTP_Cancel(FReqId);
end;

procedure THttpStreamHandle.SetRequestId(AValue: Integer);
begin
  FReqId := AValue;
end;

{$ENDREGION}

{$REGION 'THttpWebSocket'}

constructor THttpWebSocket.Create;
begin
  inherited Create;
end;

destructor THttpWebSocket.Destroy;
begin
  // DLL 측 연결을 먼저 닫아 추가 콜백 유입을 막는다(Close 로 이미 닫혔으면 생략).
  if FConnected and (FConnId > 0) then
    SCHTTP_WSClose(FConnId);

  // ctx 중립화: 레지스트리에서 제거하고 WS 약참조를 끊는다. 락 안에서 수행해
  // WSCbEx(멤버십 확인) 및 이미 큐된 콜백 클로저의 늦은 deref 와 직렬화한다.
  if (FCtx <> nil) and (GWSLock <> nil) then
  begin
    GWSLock.Enter;
    try
      var LCtx := TWSCtx(FCtx);
      // 먼저 레지스트리에서 제거 시도. 이미 콜백 경로가 제거·해제했다면 LCtx 는
      // 해제됐을 수 있으므로 절대 역참조하지 않는다(제거 성공 시에만 살아있음이 보장).
      if (GWSCtxs <> nil) and (GWSCtxs.Remove(LCtx) >= 0) then
      begin
        LCtx.WS := nil;  // 이후 콜백의 LWS 가 nil → Connected 갱신 no-op
        LCtx.Free;
      end;
      FCtx := nil;
    finally
      GWSLock.Leave;
    end;
  end;

  inherited;
end;

procedure THttpWebSocket.SetConnectionId(AValue: Integer);
begin
  FConnId := AValue;
  FConnected := AValue > 0;
end;

procedure THttpWebSocket.SetCtx(ACtx: Pointer);
begin
  FCtx := ACtx;
end;

function THttpWebSocket.GetConnectionId: Integer;
begin
  Result := FConnId;
end;

function THttpWebSocket.GetIsConnected: Boolean;
begin
  Result := FConnected;
end;

function THttpWebSocket.GetProtocol: string;
begin
  Result := FProtocol;
end;

function THttpWebSocket.Send(const AText: string): Boolean;
begin
  Result := FConnected and (SCHTTP_WSSend(FConnId, PWideChar(AText)) = 1);
end;

function THttpWebSocket.SendBinary(const ABytes: TBytes): Boolean;
begin
  Result := FConnected and (Length(ABytes) > 0) and
    (SCHTTP_WSSendBinary(FConnId, Pointer(ABytes), Length(ABytes)) = 1);
end;

procedure THttpWebSocket.Close;
begin
  CloseWith(0, '');
end;

procedure THttpWebSocket.CloseWith(ACode: Integer; const AReason: string);
begin
  if not FConnected then
  begin
    Exit;
  end;

  // 주의: FConnected 를 여기서 내린다 — 이후 Send 가 실패하도록. 실제 close 이벤트는
  //   상대의 닫기 프레임을 받은 뒤 DLL 이 코드·사유와 함께 올려 준다.
  FConnected := False;
  if AReason = '' then
    SCHTTP_WSCloseEx(FConnId, ACode, nil)
  else
    SCHTTP_WSCloseEx(FConnId, ACode, PWideChar(AReason));
end;

{$ENDREGION}

{$REGION 'THttpClient'}

constructor THttpClient.Create;
begin
  inherited Create;

  FOpts.Cookies := False;
end;

class function THttpClient.New: IHttpClient;
begin
  Result := THttpClient.Create;
end;

function THttpClient.Opts: THttpClientOptions;
begin
  Result := FOpts;
end;

function THttpClient.NewRequest: IHttpClientRequest;
begin
  Result := THttpClientRequest.Create(Self);
end;

{ stdcall chunk 콜백 — TStream 에 직접 write. userData = TStream pointer. }
function StreamChunkCb(AData: Pointer; ALen: Integer; AUserData: Pointer): Integer; stdcall;
begin
  Result := 0;  // 계속
  try
    if (ALen > 0) and (AData <> nil) and (AUserData <> nil) then
      TStream(AUserData).WriteBuffer(AData^, ALen);
  except
    // 스트림 쓰기 실패(디스크풀·EWriteError 등). Delphi 예외가 lumihttp.dll C 스택을 관통하면 UB 이므로
    // 경계에서 삼키고, non-zero 반환으로 DLL 에 전송 중단을 알린다.
    Result := 1;
  end;
end;

function THttpClient.GetTo(const AUrl: string; AStream: TStream): Integer;
begin
  if AStream = nil then
    raise EHttpError.Create('GetTo: nil stream');

  var LOutHeaders: PWideChar := nil;
  EnterDllScope(FOpts, 0);
  try
    Result := SCHTTP_RequestSyncStream(
      'GET', PWideChar(AUrl),
      nil, nil, 0,
      @StreamChunkCb, AStream,
      @LOutHeaders);
  finally
    ExitDllScope;
  end;

  if LOutHeaders <> nil then
    SCHTTP_Free(LOutHeaders);
end;

type
  { 진행률 포함 스트리밍 다운로드 chunk 콜백용 컨텍스트. Target 은 비소유(호출자가 수명 관리). }
  TStreamDownloadCtx = class
  public
    Target: TStream;
    BaseOffset: Int64;
    Total: Int64;
    Received: Int64;
    Progress: THttpProgress;
    // 취소 플래그(선택). ^ <> 0 이면 다음 청크에서 전송을 중단한다.
    // 주의: 진행률 콜백으로는 중단을 알릴 수 없다(반환값이 없다) — 그래서 별도 플래그다.
    Cancel: PInteger;
    // 주의: 전역 DLL 잠금(GDllLock)을 아직 쥐고 있는가 — 첫 청크에서 놓는다(StreamToTarget 주석).
    ScopeHeld: Boolean;
  end;

{ 진행률 포함 stdcall chunk 콜백 — TStreamDownloadCtx 에 write + 진행률 통지. }
function DownloadStreamChunkCb(AData: Pointer; ALen: Integer; AUserData: Pointer): Integer; stdcall;
begin
  Result := 0;  // 계속
  try
    var LCtx := TStreamDownloadCtx(AUserData);

    // 주의: 첫 청크가 왔다 = DLL 이 옵션을 이미 스냅샷했다 — 전역 잠금을 여기서 놓는다(StreamToTarget 주석).
    //   이 콜백은 SCHTTP_RequestSyncStream 의 읽기 루프에서 <b>부른 스레드 그대로</b> 불리므로 같은
    //   스레드가 들어간 임계 구역을 푸는 것이다.
    if Assigned(LCtx) and LCtx.ScopeHeld then
    begin
      LCtx.ScopeHeld := False;
      ExitDllScope;
    end;

    // 주의: 취소는 여기서만 걸 수 있다 — non-zero 를 돌려주면 DLL 이 전송을 멈춘다.
    //   받은 것은 그대로 두므로 .part 가 남아 다음에 이어받을 수 있다.
    if Assigned(LCtx) and (LCtx.Cancel <> nil) and (LCtx.Cancel^ <> 0) then
    begin
      Exit(1);
    end;

    if (ALen > 0) and (AData <> nil) and Assigned(LCtx) then
    begin
      LCtx.Target.WriteBuffer(AData^, ALen);
      LCtx.Received := LCtx.Received + ALen;
      if Assigned(LCtx.Progress) then
      begin
        LCtx.Progress(LCtx.BaseOffset + LCtx.Received, LCtx.Total);
      end;
    end;
  except
    // stdcall 경계: Delphi 예외가 C 스택을 관통하면 UB 이므로 경계에서 삼키고
    // non-zero 반환으로 DLL 에 전송 중단을 알린다.
    Result := 1;
  end;
end;

function THttpClient.HeadContentLength(const AUrl: string): Int64;
begin
  Result := -1;
  try
    var LResp := Head(AUrl);
    if Assigned(LResp) then
    begin
      Result := StrToInt64Def(LResp.GetHeader('Content-Length'), -1);
    end;
  except
    // HEAD 실패 시 total 미상(-1)으로 진행 — 다운로드 자체는 막지 않는다
    Result := -1;
  end;
end;

function THttpClient.StreamToTarget(const AUrl, AExtraHeaders: string; ATarget: TStream;
  ABaseOffset, AKnownTotal: Int64; const AProgress: THttpProgress; ACancel: PInteger;
  out ARespHeaders: string): Integer;
begin
  ARespHeaders := '';

  var LTotal := AKnownTotal;
  if (LTotal <= 0) and Assigned(AProgress) then
  begin
    LTotal := HeadContentLength(AUrl);
  end;

  var LHeaders := 'Accept-Encoding: identity'#13#10;
  if AExtraHeaders <> '' then
  begin
    LHeaders := LHeaders + AExtraHeaders;
  end;

  var LCtx := TStreamDownloadCtx.Create;
  try
    LCtx.Target := ATarget;
    LCtx.BaseOffset := ABaseOffset;
    LCtx.Total := LTotal;
    LCtx.Received := 0;
    LCtx.Progress := AProgress;
    LCtx.Cancel := ACancel;

    var LOutHeaders: PWideChar := nil;

    { 주의: <b>전역 잠금은 전송 내내 쥐지 않는다</b>. 잠금이 지키는 것은 「이 클라이언트의
      옵션을 DLL 전역에 얹고 → DLL 이 그것을 스냅샷하기」까지다 — <c>SCHTTP_RequestSyncStream</c> 은 들어가자마자
      제 뮤텍스 아래에서 옵션을 스냅샷하고(lumihttp.cpp F2) 그 뒤로는 전역을 읽지 않는다. 그런데 이 함수는 큰
      내려받기(플러그인 40MB)에 쓰여, 끝날 때까지 잠금을 쥐면 그동안 <b>다른 모든 HTTP</b>(「URL 에서 열기」 등)가
      몇 분씩 멈춘다. 첫 청크가 오면(= 스냅샷이 끝났다) 콜백이 잠금을 놓는다. 청크가 하나도 오지 않은
      실패·빈 응답은 여기 finally 가 놓는다. }
    EnterDllScope(FOpts, 0);
    LCtx.ScopeHeld := True;
    try
      Result := SCHTTP_RequestSyncStream(
        'GET', PWideChar(AUrl),
        PWideChar(LHeaders), nil, 0,
        @DownloadStreamChunkCb, LCtx,
        @LOutHeaders);
    finally
      if LCtx.ScopeHeld then
      begin
        LCtx.ScopeHeld := False;
        ExitDllScope;
      end;
    end;

    if LOutHeaders <> nil then
    begin
      ARespHeaders := string(LOutHeaders);
      SCHTTP_Free(LOutHeaders);
    end;
  finally
    LCtx.Free;
  end;
end;

function THttpClient.GetTo(const AUrl: string; AStream: TStream; const AProgress: THttpProgress): Integer;
begin
  if not Assigned(AStream) then
  begin
    raise EHttpError.Create('GetTo: nil stream');
  end;

  var LHdrs: string;
  Result := StreamToTarget(AUrl, '', AStream, 0, -1, AProgress, nil, LHdrs);
end;

{ 단축 verb fast-path — THttpClientRequest / THttpHeaders 객체 할당 없이
  DLL 을 직접 호출. 핫패스(예: GET 반복) 에서 오버헤드 최소화. }
function SendSyncFast(const AOpts: THttpClientOptions; const AMethod, AUrl, ABody: string): IHttpClientResponse;
begin
  // body 를 UTF-8 로 변환 (string ABody 는 보통 JSON/text)
  var LBodyBytes: TBytes;
  if ABody <> '' then
    LBodyBytes := TEncoding.UTF8.GetBytes(ABody);

  var LOutBody: Pointer := nil;
  var LOutHeaders: PWideChar := nil;
  var LOutBodyLen: Integer := 0;
  var LStatus: Integer;

  EnterDllScope(AOpts, 0);
  try
    LStatus := SCHTTP_RequestSyncBinary(
      PWideChar(AMethod), PWideChar(AUrl),
      nil,  // 헤더 없음 — 단축 verb 는 헤더 미지원
      PByte(LBodyBytes), Length(LBodyBytes),
      @LOutBody, @LOutBodyLen, @LOutHeaders);
  finally
    ExitDllScope;
  end;

  var LBytes: TBytes;
  var LHeadersRet: string := '';
  try
    if (LOutBody <> nil) and (LOutBodyLen > 0) then
    begin
      SetLength(LBytes, LOutBodyLen);
      Move(LOutBody^, LBytes[0], LOutBodyLen);
    end;

    if LOutHeaders <> nil then
      LHeadersRet := string(LOutHeaders);
  finally
    if LOutBody <> nil then
      SCHTTP_Free(LOutBody);

    if LOutHeaders <> nil then
      SCHTTP_Free(LOutHeaders);
  end;

  Result := THttpClientResponse.CreateFromBytes(LStatus, LBytes, LHeadersRet);
end;

function THttpClient.Get(const AUrl: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'GET', AUrl, '');
end;

function THttpClient.Post(const AUrl, ABody: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'POST', AUrl, ABody);
end;

function THttpClient.Put(const AUrl, ABody: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'PUT', AUrl, ABody);
end;

function THttpClient.Patch(const AUrl, ABody: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'PATCH', AUrl, ABody);
end;

function THttpClient.Delete(const AUrl: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'DELETE', AUrl, '');
end;

function THttpClient.Head(const AUrl: string): IHttpClientResponse;
begin
  Result := SendSyncFast(FOpts, 'HEAD', AUrl, '');
end;

function THttpClient.Download(const AUrl, ADestPath: string; const AHeaders: string): Boolean;
begin
  var LStatus := DownloadStatus(AUrl, ADestPath, AHeaders);
  Result := (LStatus >= 200) and (LStatus < 300);
end;

function THttpClient.DownloadStatus(const AUrl, ADestPath: string; const AHeaders: string): Integer;
begin
  var LHdrPtr: PWideChar := nil;
  if AHeaders <> '' then
    LHdrPtr := PWideChar(AHeaders);

  EnterDllScope(FOpts, 0);
  try
    Result := SCHTTP_DownloadSync(PWideChar(AUrl), LHdrPtr, PWideChar(ADestPath));
  finally
    ExitDllScope;
  end;
end;

function THttpClient.Download(const AUrl, ADestPath: string; const AProgress: THttpProgress): Boolean;
begin
  var LFs := TFileStream.Create(ADestPath, fmCreate);
  try
    var LHdrs: string;
    var LStatus := StreamToTarget(AUrl, '', LFs, 0, -1, AProgress, nil, LHdrs);
    Result := (LStatus >= 200) and (LStatus < 300);
  finally
    LFs.Free;
  end;
end;

procedure DownloadProgressCb(AReceived, ATotal: Int64; AUserData: Pointer); stdcall;
var
  LCtx: TDownloadCtx;
  LCb: THttpProgress;
  LRecv: Int64;
  LTot: Int64;
begin
  LCtx := TDownloadCtx(AUserData);
  if (LCtx = nil) or not Assigned(LCtx.Progress) then
    Exit;

  LCb := LCtx.Progress;
  LRecv := AReceived;
  LTot := ATotal;
  TThread.Queue(TThread(nil),
    procedure
    begin
      LCb(LRecv, LTot);
    end);
end;

procedure DownloadCompleteCb(AStatusCode: Integer; AFilePath: PWideChar; AError: PWideChar; AUserData: Pointer); stdcall;
var
  LCtx: TDownloadCtx;
  LCb: TProc<Boolean>;
  LOk: Boolean;
begin
  LCtx := TDownloadCtx(AUserData);
  if LCtx = nil then
    Exit;

  LCb := LCtx.Complete;
  LOk := ((AStatusCode >= 200)
      and (AStatusCode < 300))
      and ((AError = nil) or (AError^ = #0));

  TThread.Queue(TThread(nil),
    procedure
    begin
      try
        if Assigned(LCb) then
          LCb(LOk);
      finally
        LCtx.Free;
      end;
    end);
end;

procedure THttpClient.Download(const AUrl, ADestPath: string;
  const AProgress: THttpProgress; const AComplete: TProc<Boolean>;
  const AHeaders: string);
begin
  var LCtx := TDownloadCtx.Create;
  LCtx.Progress := AProgress;
  LCtx.Complete := AComplete;

  var LHdrPtr: PWideChar := nil;
  if AHeaders <> '' then
    LHdrPtr := PWideChar(AHeaders);

  var LReqId: Integer;
  EnterDllScope(FOpts, 0);
  try
    LReqId := SCHTTP_Download(PWideChar(AUrl), LHdrPtr, PWideChar(ADestPath), @DownloadCompleteCb, @DownloadProgressCb, LCtx);
  finally
    ExitDllScope;
  end;

  if (LReqId <= 0) then
  begin
    // 시작 실패 — DLL 이 DownloadCompleteCb 를 호출하지 않으므로 ctx 누수 방지를 위해
    // 직접 해제하고 완료 콜백(실패)을 합성해 호출자에게 통지한다.
    var LCb := LCtx.Complete;
    LCtx.Free;
    TThread.Queue(nil,
      procedure
      begin
        if Assigned(LCb) then
          LCb(False);
      end
    );
  end;
end;

{ "bytes 200-1023/2048" 형식의 Content-Range 값에서 전체 크기(2048)를 추출. 실패 시 -1. }
function ParseContentRangeTotal(const AContentRange: string): Int64;
begin
  Result := -1;
  var LPos := Pos('/', AContentRange);
  if LPos > 0 then
  begin
    Result := StrToInt64Def(Trim(Copy(AContentRange, LPos + 1, MaxInt)), -1);
  end;
end;

procedure THttpClient.WriteMeta(const AMetaPath, AUrl, AEtag, ALastMod: string; ATotal: Int64);
begin
  var LObj := TJsonObject.Create;
  try
    LObj.S['url'] := AUrl;
    LObj.S['etag'] := AEtag;
    LObj.S['lastModified'] := ALastMod;
    LObj.L['totalSize'] := ATotal;
    TFile.WriteAllText(AMetaPath, LObj.ToJSON);
  finally
    LObj.Free;
  end;
end;

function THttpClient.ReadMeta(const AMetaPath, AUrl: string; out AEtag, ALastMod: string; out ATotal: Int64): Boolean;
begin
  Result := False;
  AEtag := '';
  ALastMod := '';
  ATotal := -1;
  if not TFile.Exists(AMetaPath) then
  begin
    Exit;
  end;

  try
    var LObj := TJsonObject.Parse(TFile.ReadAllText(AMetaPath)) as TJsonObject;
    try
      if SameText(LObj.S['url'], AUrl) then
      begin
        AEtag := LObj.S['etag'];
        ALastMod := LObj.S['lastModified'];
        ATotal := LObj.L['totalSize'];
        Result := True;
      end;
    finally
      LObj.Free;
    end;
  except
    // 손상된 메타(파싱 실패 등) → 재개 포기, 전체 재다운로드로 폴백
    Result := False;
  end;
end;

function THttpClient.DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress): Boolean;
begin
  Result := DownloadResumable(AUrl, ADestPath, AProgress, nil);
end;

function THttpClient.DownloadResumable(const AUrl, ADestPath: string; const AProgress: THttpProgress;
  ACancel: PInteger): Boolean;
begin
  Result := False;
  var LPartPath := ADestPath + '.part';
  var LMetaPath := LPartPath + '.meta';

  var LEtag := '';
  var LLastMod := '';
  var LMetaTotal: Int64 := -1;
  var LPartSize: Int64;

  var LCanResume := TFile.Exists(LPartPath)
    and ReadMeta(LMetaPath, AUrl, LEtag, LLastMod, LMetaTotal);
  if LCanResume then
  begin
    LPartSize := TFile.GetSize(LPartPath);
  end
  else
  begin
    // 재개 불가(part 없음 또는 메타 불일치/손상) → 처음부터
    if TFile.Exists(LPartPath) then
    begin
      TFile.Delete(LPartPath);
    end;

    if TFile.Exists(LMetaPath) then
    begin
      TFile.Delete(LMetaPath);
    end;

    LPartSize := 0;
  end;

  var LExtra := '';
  if LCanResume and (LPartSize > 0) then
  begin
    LExtra := Format('Range: bytes=%d-'#13#10, [LPartSize]);
    if LEtag <> '' then
    begin
      LExtra := LExtra + Format('If-Range: %s'#13#10, [LEtag]);
    end
    else
    if LLastMod <> '' then
    begin
      LExtra := LExtra + Format('If-Range: %s'#13#10, [LLastMod]);
    end;
  end;

  // part 파일 열기: 재개면 끝에 append, 아니면 새로 생성
  var LMode: Word;
  if LCanResume and (LPartSize > 0) then
  begin
    LMode := fmOpenReadWrite or fmShareDenyWrite;
  end
  else
  begin
    LMode := fmCreate;
  end;

  var LFs := TFileStream.Create(LPartPath, LMode);
  try
    var LStatus: Integer;
    var LRespHeaders: string;
    var LBase: Int64 := 0;

    if LCanResume and (LPartSize > 0) then
    begin
      LFs.Seek(Int64(0), soEnd);
      LBase := LPartSize;
    end;

    LStatus := StreamToTarget(AUrl, LExtra, LFs, LBase,
      IfThen(LMetaTotal > 0, LMetaTotal, -1), AProgress, ACancel, LRespHeaders);

    var LTotal: Int64 := -1;   // 응답에서 파생된 전체크기 — 메타 기록 + 완결성 검증(Fix B) 공용
    var LHdr := THttpHeaders.Create;
    try
      LHdr.ParseFrom(LRespHeaders);

      if LStatus = 200 then
      begin
        // 서버가 Range 를 무시했거나 If-Range 불일치(원격 리소스 변경) → 200 은 전체를 처음부터 보냄.
        // 재개(LBase > 0)였다면 이미 append 된 part 가 오염됐으므로 폐기 후 전체 재다운로드(재귀 1회).
        if LBase > 0 then
        begin
          LFs.Free;
          LFs := nil;   // finally 이중 해제 방지
          TFile.Delete(LPartPath);
          if TFile.Exists(LMetaPath) then
          begin
            TFile.Delete(LMetaPath);
          end;

          Result := DownloadResumable(AUrl, ADestPath, AProgress, ACancel);
          Exit;
        end;
      end;

      // 오류 응답(200/206 외)은 body 가 부분파일에 append 됐을 수 있으므로 요청 전 크기로 되돌린다.
      // 416(완결된 part 를 재개 시도) 이나 4xx/5xx(재개 도중 오류) 응답의 body 가 스트림 콜백을
      // 통해 이미 파일에 그대로 쓰였을 수 있기 때문 — 위 200-재시작 분기는 이미 Exit 했으므로
      // 여기 도달하는 200 은 "정상 200"(재개 아님)뿐이며, 200/206 은 그대로 유지한다.
      if (LStatus <> 200) and (LStatus <> 206) then
      begin
        LFs.Size := LBase;
      end;

      if (LStatus = 200) or (LStatus = 206) then
      begin
        // 메타 기록/갱신: ETag/Last-Modified/전체크기
        if LStatus = 206 then
        begin
          LTotal := ParseContentRangeTotal(LHdr.GetValue('Content-Range'));
        end;

        if LTotal <= 0 then
        begin
          LTotal := StrToInt64Def(LHdr.GetValue('Content-Length'), LMetaTotal);
        end;

        WriteMeta(LMetaPath, AUrl, LHdr.GetValue('ETag'), LHdr.GetValue('Last-Modified'), LTotal);
      end;
    finally
      LHdr.Free;
    end;

    var LComplete := (LStatus = 200) or (LStatus = 206) or (LStatus = 416);

    // 잘린 스트림이 2xx/416 으로 와도 잘린(또는 오류 body 로 부풀려진) 파일을 성공 처리하지 않도록
    // rename 전에 크기를 검증한다(defense-in-depth). LExpected 는 방금 메타에 기록한 LTotal 을
    // 우선하고, 없으면(예: 416 은 LTotal 갱신 없음) 기존 메타의 LMetaTotal 로 폴백한다.
    // 전체 크기를 알 수 없으면(<=0) 검증을 건너뛰고 상태코드만으로 판단(best-effort).
    var LExpected := LTotal;
    if LExpected <= 0 then
    begin
      LExpected := LMetaTotal;
    end;

    if LComplete and (LExpected > 0) and (LFs.Size <> LExpected) then
    begin
      LComplete := False;   // 미완결 → part+meta 보존, rename 안 함, Result=False
    end;

    LFs.Free;   // rename 전 핸들 해제(아래 finally 중복 해제 방지 위해 nil 처리)
    LFs := nil;

    if LComplete then
    begin
      if TFile.Exists(ADestPath) then
      begin
        TFile.Delete(ADestPath);
      end;

      try
        TFile.Move(LPartPath, ADestPath);
        if TFile.Exists(LMetaPath) then
        begin
          TFile.Delete(LMetaPath);
        end;

        Result := True;
      except
        on E: Exception do
        begin
          // rename 실패 — 사이드카(.part/.meta)는 삭제하지 않고 보존해 다음 호출에서 재시도 가능하게 둔다.
          TLog.Instance.Error(Format(SHttpClientDownloadRenameFailed, [ADestPath, E.ClassName, E.Message]), 'HTTP');
          Result := False;
        end;
      end;
    end;
  finally
    if Assigned(LFs) then
    begin
      LFs.Free;
    end;
  end;
end;

procedure WSCbEx(AEvt: Integer; AData: Pointer; ADataLen: Integer; ACode: Integer;
  AText: PWideChar; AUserData: Pointer); stdcall;
var
  LCtx: TWSCtx;
  LCb: THttpWSProcEx;
  LEvent: THttpWSEvent;
  LSerial: Int64;
  LText: string;
begin
  LCtx := TWSCtx(AUserData);
  if LCtx = nil then
    Exit;

  // 종료(finalization)/조기 해제 경합 방어: DLL 워커 스레드가 늦게 호출할 때 LCtx 가 이미
  // 해제됐거나 THttpWebSocket.Destroy 가 중립화했을 수 있다. 등록 여부 확인 + 필드 읽기를
  // 같은 락 안에서 수행해 제거/해제와 상호배제한다(락이 read-fields 와 free 를 직렬화).
  var LLock := GWSLock;
  if LLock = nil then
    Exit;

  LLock.Enter;
  try
    if (GWSCtxs = nil) or (GWSCtxs.IndexOf(LCtx) < 0) then
      Exit;

    LCb := LCtx.CallbackEx;
    LSerial := LCtx.Serial;   // queue 시점 serial 캡처(ABA 방어) — 지연 실행 시 주소 재사용분과 구별
  finally
    LLock.Leave;
  end;

  LText := '';
  if AText <> nil then
    LText := string(AText);

  LEvent := Default(THttpWSEvent);
  LEvent.Code := ACode;

  case AEvt of
    SCHTTP_WSEVT_OPEN:
      begin
        LEvent.MsgType := wsmOpen;
        LEvent.Protocol := LText;
      end;
    SCHTTP_WSEVT_TEXT:
      begin
        LEvent.MsgType := wsmText;
        if (AData <> nil) and (ADataLen > 0) then
          SetString(LEvent.Text, PWideChar(AData), ADataLen);
      end;
    SCHTTP_WSEVT_BINARY:
      begin
        // 주의: DLL 이 <받은 바이트 그대로> 올려 준다 — 길이는 바이트 수다.
        LEvent.MsgType := wsmBinary;
        SetLength(LEvent.Bytes, ADataLen);
        if (ADataLen > 0) and (AData <> nil) then
          Move(AData^, LEvent.Bytes[0], ADataLen);
      end;
    SCHTTP_WSEVT_ERROR:
      begin
        LEvent.MsgType := wsmError;
        LEvent.Error := LText;
      end;
  else
    LEvent.MsgType := wsmClose;
    LEvent.Reason := LText;
  end;

  TThread.Queue(TThread(nil),
    procedure
    begin
      if LEvent.MsgType = wsmOpen then
      begin
        // 협상된 서브프로토콜을 래퍼에 기록. Destroy 와의 경합은 close 경로와 같은 방식으로 막는다.
        var LLkO := GWSLock;
        if LLkO <> nil then
        begin
          LLkO.Enter;
          try
            if (GWSCtxs <> nil) and (GWSCtxs.IndexOf(LCtx) >= 0) and (LCtx.Serial = LSerial) then
            begin
              var LWO := THttpWebSocket(LCtx.WS);
              if LWO <> nil then
              begin
                LWO.Protocol := LEvent.Protocol;
              end;
            end;
          finally
            LLkO.Leave;
          end;
        end;
      end;

      if LEvent.MsgType = wsmClose then
      begin
        // Connected 기록을 락 안에서 재확인·재-읽기 한다. WS 는 값 캡처하지 않는다 — 지연 실행 시점에
        // 호출자가 인터페이스를 놓아(재연결 시 옛 인스턴스) 이미 해제됐을 수 있기 때문. Destroy 가 락
        // 안에서 LCtx.WS 를 nil 로 중립화하므로, 여기서 nil 이면 건너뛴다(freed WS 기록 UAF 방지).
        var LLk := GWSLock;
        if LLk <> nil then
        begin
          LLk.Enter;
          try
            // IndexOf + Serial 일치 검사 — 주소가 재사용된(ABA) 다른 ctx 를 잘못 건드리지 않게.
            if (GWSCtxs <> nil) and (GWSCtxs.IndexOf(LCtx) >= 0) and (LCtx.Serial = LSerial) then
            begin
              var LW := THttpWebSocket(LCtx.WS);
              if LW <> nil then
              begin
                LW.Connected := False;
              end;
            end;
          finally
            LLk.Leave;
          end;
        end;
      end;

      if Assigned(LCb) then
        LCb(LEvent);

      if LEvent.MsgType = wsmClose then
      begin
        // close 시 ctx 회수 — 제거 성공 + serial 일치한 쪽만 Free(Destroy 경합·주소 재사용 ABA 방지).
        var LLk2 := GWSLock;
        if LLk2 <> nil then
        begin
          LLk2.Enter;
          var LOwns := (GWSCtxs <> nil) and (GWSCtxs.IndexOf(LCtx) >= 0) and (LCtx.Serial = LSerial);
          if LOwns then
            GWSCtxs.Remove(LCtx);
          LLk2.Leave;

          if LOwns then
            LCtx.Free;
        end;
      end;
    end);
end;

function THttpClient.ConnectWebSocket(const AUrl: string; const AOnMessage: THttpWSProc): IHttpWebSocket;
var
  { 주의: 클로저가 캡처하므로 인라인 변수로 둘 수 없다(E2008/E2250). }
  LErrored: Boolean;
begin
  if not Assigned(AOnMessage) then
    raise EHttpError.Create(SConnectWebSocketCallbackNil);

  LErrored := False;

  // 옛 계약으로 되내린다 — open 은 버리고, 오류는 wsmClose + AError 로 <한 번만> 알린다.
  // 이 매핑이 없으면 옛 소비자가 끊김 통지를 두 번 받아 재연결을 두 번 건다.
  Result := ConnectWebSocketEx(AUrl,
    procedure(const AEvent: THttpWSEvent)
    begin
      case AEvent.MsgType of
        wsmText:
          AOnMessage(wsmText, AEvent.Text, nil, '');
        wsmBinary:
          AOnMessage(wsmBinary, '', AEvent.Bytes, '');
        wsmError:
          begin
            LErrored := True;
            AOnMessage(wsmClose, '', nil, AEvent.Error);
          end;
        wsmClose:
          if not LErrored then
            AOnMessage(wsmClose, '', nil, '');
      end;
    end);
end;

function THttpClient.ConnectWebSocketEx(const AUrl: string; const AOnEvent: THttpWSProcEx;
  const AProtocols: string): IHttpWebSocket;
var
  { 아래 실패 통지 클로저가 캡처 — var 블록에 둔다. }
  LFailEvent: THttpWSEvent;
begin
  if AUrl = '' then
    raise EHttpError.Create(SConnectWebSocketUrlEmpty);

  if not Assigned(AOnEvent) then
    raise EHttpError.Create(SConnectWebSocketCallbackNil);

  var LWS := THttpWebSocket.Create;
  var LCtx := TWSCtx.Create;
  LCtx.CallbackEx := AOnEvent;
  LCtx.WS := LWS;
  LCtx.Serial := TInterlocked.Increment(GCtxSerial);   // ABA 방어 serial
  LWS.SetCtx(LCtx);
  RegisterWSCtx(LCtx);

  var LId: Integer;
  EnterDllScope(FOpts, 0);
  try
    if AProtocols = '' then
      LId := SCHTTP_WSConnectEx(PWideChar(AUrl), nil, nil, @WSCbEx, LCtx)
    else
      LId := SCHTTP_WSConnectEx(PWideChar(AUrl), nil, PWideChar(AProtocols), @WSCbEx, LCtx);
  finally
    ExitDllScope;
  end;

  LWS.SetConnectionId(LId);

  if (LId <= 0) then
  begin
    // 연결 실패 — DLL 이 WSCbEx 를 호출하지 않으므로 ctx 를 회수해 누수 방지.
    // single-free 보장(콜백/finalization 과 경합해도 제거 성공한 쪽만 Free).
    if UnregisterWSCtx(LCtx) then
    begin
      LWS.SetCtx(nil);
      LCtx.Free;
    end;

    LFailEvent := Default(THttpWSEvent);
    LFailEvent.MsgType := wsmError;
    LFailEvent.Error := 'Failed to connect WebSocket';

    { 주의: <b>Queue 가 아니라 ForceQueue 다.</b> 메인 스레드에서 Queue 를 부르면 큐에 넣지
      않고 <b>그 자리에서</b> 실행한다 — 이 함수가 돌아가기도 전에 실패 통지가 나가고,
      호출자가 핸들러를 붙일 때는 이미 지나간 뒤라 통지가 영원히 오지 않는다.
      (JS 계층이 이 결함을 제 쪽에서 우회하고 있었다.) }
    TThread.ForceQueue(nil,
      procedure
      begin
        AOnEvent(LFailEvent);

        var LClose := Default(THttpWSEvent);
        LClose.MsgType := wsmClose;
        LClose.Code := 1006;   // 닫기 프레임을 주고받지 못한 비정상 종료
        AOnEvent(LClose);
      end);
  end;

  Result := LWS;
end;

procedure THttpClient.SetUserAgent(const AValue: string);
begin
  FOpts.UserAgent := AValue;
end;

procedure THttpClient.SetTimeouts(AConnectMs, ASendMs, ARecvMs: Integer);
begin
  if AConnectMs > 0 then
    FOpts.ConnectMs := AConnectMs;

  if ASendMs > 0 then
    FOpts.SendMs := ASendMs;

  if ARecvMs > 0 then
    FOpts.RecvMs := ARecvMs;
end;

procedure THttpClient.SetProxy(const AUrl: string);
begin
  FOpts.ProxyExplicit := True;
  FOpts.Proxy := AUrl;
end;

procedure THttpClient.SetProxyAuth(const AUser, APass: string);
begin
  FOpts.ProxyExplicit := True;
  FOpts.ProxyUser := AUser;
  FOpts.ProxyPass := APass;
end;

procedure THttpClient.EnableCookies(AEnable: Boolean);
begin
  FOpts.Cookies := AEnable;
end;

procedure THttpClient.SetIgnoreSsl(AValue: Boolean);
begin
  if AValue then
    FOpts.OptionFlags := FOpts.OptionFlags or SCHTTP_OPT_IGNORE_SSL
  else
    FOpts.OptionFlags := FOpts.OptionFlags and not SCHTTP_OPT_IGNORE_SSL;
end;

procedure THttpClient.SetNoRedirect(AValue: Boolean);
begin
  if AValue then
    FOpts.OptionFlags := FOpts.OptionFlags or SCHTTP_OPT_NO_REDIRECT
  else
    FOpts.OptionFlags := FOpts.OptionFlags and not SCHTTP_OPT_NO_REDIRECT;
end;

{$ENDREGION}

initialization
  { 주의: lumihttp.dll 의 콜백(WSCbEx·StreamCb·비동기·다운로드)은 <b>그 DLL 이 만든 워커
    스레드</b>에서 온다. 그 스레드는 BeginThread/TThread 를 거치지 않으므로 RTL 이
    IsMultiThread 를 세워 주지 않는다 — 그런데 콜백 본문은 문자열·TBytes·익명 메서드
    캡처 레코드·TExternalThread(TThread.Queue 가 만든다)를 <b>델파이 힙에서</b> 할당한다.
    IsMultiThread 가 False 면 FastMM 이 잠금을 통째로 건너뛰므로, 메인 스레드와 이 워커가
    같은 블록을 동시에 받아 힙이 깨진다.
    증상이 원인에서 멀리 떨어져 나타나 찾기 어렵다(20회 중 5회):
    SysGetMem 안에서 nil 자유목록을 따라가는 AV · CheckSynchronize 의 FreeMem 이 내는
    EInvalidPointer · VMT 가 0 인 갓 만든 객체(TMethodImplementation.Create 에서
    「nil-0x20 읽기」) — 어느 것도 실제 가해자를 가리키지 않는다.
    이 유닛이 링크됐다는 것은 그 콜백을 쓸 수 있다는 뜻이므로 여기서 세운다
    (SCUia.Events·System.ThreadPoolExt 이 같은 까닭으로 같은 일을 한다). }
  System.IsMultiThread := True;

  GDllLock := TCriticalSection.Create;
  GProxyLock := TCriticalSection.Create;
  GStreamLock := TCriticalSection.Create;
  GStreamCtxs := TList<TStreamCtx>.Create;
  GWSLock := TCriticalSection.Create;
  GWSCtxs := TWSCtxList.Create;

finalization
  // 미회수(orphan) 스트림/WS 컨텍스트 해제(각자 락 안에서 리스트 비움)
  DisposeOrphanStreamCtxs;
  DisposeOrphanWSCtxs;

  { 리스트는 락 안에서 nil 로 교체 후 해제 — DLL 워커 콜백(StreamCb/WSCbEx)이 락 안에서 G*Ctxs 를
    재-읽고 nil 검사하므로 안전. 락 객체(G*Lock/GDllLock)는 의도적으로 leak 한다: detached DLL
    워커가 `GStreamLock=nil?` 검사와 `.Enter` 사이에 있을 수 있어, CS 를 해제하면 삭제된 CS 진입
    UB 가 된다(프로세스 종료 시 OS 가 회수 — System.CrashReport 와 동일 원칙). }
  if GStreamLock <> nil then
  begin
    GStreamLock.Enter;
    var LStreams := GStreamCtxs;
    GStreamCtxs := nil;
    GStreamLock.Leave;
    LStreams.Free;
  end;

  if GWSLock <> nil then
  begin
    GWSLock.Enter;
    var LWs := GWSCtxs;
    GWSCtxs := nil;
    GWSLock.Leave;
    LWs.Free;
  end;

end.
