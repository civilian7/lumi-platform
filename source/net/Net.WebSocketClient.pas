{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.WebSocketClient;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Math,
  System.StrUtils,

  Net.SocketAPI,
  Net.Socket.Base,
  Net.HttpClient,
  Net.HttpUtils,
  Net.WebSocketParser,

  System.SyncObjsExt,
  System.Utils;

type
  {$REGION 'Documentation'}
  /// <summary>
  ///   데이터 전송 콜백
  /// </summary>
  {$ENDREGION}
  TWsClientCallback = reference to procedure(const ASuccess: Boolean);

  {$REGION 'Documentation'}
  /// <summary>
  ///   블록 데이터를 제공하는 익명 함수
  /// </summary>
  {$ENDREGION}
  TWsClientChunkDataFunc = reference to function(const AData: PPointer; const ACount: PNativeInt): Boolean;

  {$REGION 'Documentation'}
  /// <summary>
  ///   메시지 데이터 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsClientOnMessage = TWsOnMessage;

  TWsClientOnOpenRequest = reference to procedure(const ARequest: IHttpClientRequest);

  TWsClientOnOpenResponse = reference to procedure(const AResponse: IHttpClientResponse);

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 연결됨 이벤트
  /// </summary>
  {$ENDREGION}
  TWsClientOnOpen = reference to procedure;
  {$REGION 'Documentation'}

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 닫힘 이벤트
  /// </summary>
  {$ENDREGION}
  TWsClientOnClose = TWsClientOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   "Ping" 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsClientOnPing = TWsClientOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   "Pong" 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsClientOnPong = TWsClientOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 상태
  /// </summary>
  {$ENDREGION}
  TWsStatus = (
    {$REGION 'Documentation'}
    /// <summary>
    ///   알 수 없음
    /// </summary>
    {$ENDREGION}
    wsUnknown,

    {$REGION 'Documentation'}
    /// <summary>
    ///   연결 중
    /// </summary>
    {$ENDREGION}
    wsConnecting,

    {$REGION 'Documentation'}
    /// <summary>
    ///   연결됨
    /// </summary>
    {$ENDREGION}
    wsConnected,

    {$REGION 'Documentation'}
    /// <summary>
    ///   연결 끊김
    /// </summary>
    {$ENDREGION}
    wsDisconnected,

    {$REGION 'Documentation'}
    /// <summary>
    ///   닫힘
    /// </summary>
    {$ENDREGION}
    wsShutdown);

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 연결
  /// </summary>
  {$ENDREGION}
  IWebSocketClientConnection = interface(IHttpClientConnection)
  ['{E8C6864A-640C-47CE-B974-60CC81F75484}']
    /// <summary>송신 큐에 대기 중인 바이트 수</summary>
    function PendingSendBytes: Int64;
    /// <summary>정상 종료(상태 코드 1000)</summary>
    procedure WsClose; overload;
    /// <summary>상태 코드/사유를 지정하여 CLOSE 프레임 전송</summary>
    /// <remarks>
    ///   주의: 종료는 한 번만 시작된다. 이미 시작된 뒤의 호출은 무시된다.
    /// </remarks>
    procedure WsClose(const ACode: Word; const AReason: string = ''); overload;
    /// <summary>Ping 프레임 전송</summary>
    procedure WsPing;

    /// <summary>메모리 데이터를 복사해 바이너리로 전송</summary>
    procedure WsSend(const AData; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열의 지정 범위 전송</summary>
    procedure WsSend(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열 전송</summary>
    procedure WsSend(const AData: TBytes; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>문자열 전송(UTF-8 로 인코딩하여 텍스트 프레임으로 전송)</summary>
    procedure WsSend(const AData: string; const ACallback: TWsClientCallback = nil); overload;

    /// <summary>분할 데이터 전송(청크 함수가 더 줄 데이터가 없을 때까지 프레임을 나눠 전송)</summary>
    procedure WsSend(const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림의 지정 범위 전송</summary>
    procedure WsSend(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림 전체 전송</summary>
    procedure WsSend(const AData: TStream; const ACallback: TWsClientCallback = nil); overload;
  end;

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 객체
  /// </summary>
  {$ENDREGION}
  IWebSocket = interface
  ['{951728E5-5F85-44E1-847F-59C9D30EBBBA}']
    /// <summary>WebSocket 상태 조회</summary>
    function GetStatus: TWsStatus;
    /// <summary>서버 주소 조회</summary>
    function GetUrl: string;
    /// <summary>(사용 중단) 마스킹 키 조회</summary>
    function GetMaskingKey: Cardinal;
    /// <summary>수신한 CLOSE 의 상태 코드 조회</summary>
    function GetCloseCode: Word;
    /// <summary>수신한 CLOSE 의 사유 조회</summary>
    function GetCloseReason: string;
    /// <summary>최대 메시지 크기 조회</summary>
    function GetMaxMessageSize: NativeInt;
    /// <summary>서버가 선택한 서브프로토콜 조회</summary>
    function GetSubProtocol: string;
    /// <summary>요청 서브프로토콜 목록 조회</summary>
    function GetSubProtocols: TArray<string>;
    /// <summary>permessage-deflate 협상 결과 조회</summary>
    function GetPerMessageDeflate: Boolean;

    /// <summary>(사용 중단) 마스킹 키 저장</summary>
    procedure SetMaskingKey(const AValue: Cardinal);
    /// <summary>최대 메시지 크기 설정</summary>
    procedure SetMaxMessageSize(const AValue: NativeInt);
    /// <summary>분할 메시지 시한(ms) 조회</summary>
    function GetFragmentTimeoutMs: Cardinal;
    /// <summary>분할 메시지 시한(ms) 설정. Open 전에 설정한다</summary>
    procedure SetFragmentTimeoutMs(const AValue: Cardinal);
    /// <summary>요청 서브프로토콜 목록 설정. Open 전에 설정한다</summary>
    procedure SetSubProtocols(const AValue: TArray<string>);
    /// <summary>permessage-deflate 사용 요청 설정. Open 전에 설정한다</summary>
    procedure SetPerMessageDeflate(const AValue: Boolean);

    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 열기
    /// </summary>
    {$ENDREGION}
    function Open: IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 닫기(상태 코드 1000)
    /// </summary>
    {$ENDREGION}
    function Close: IWebSocket; overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   상태 코드/사유를 지정하여 WebSocket 닫기
    /// </summary>
    {$ENDREGION}
    function Close(const ACode: Word; const AReason: string = ''): IWebSocket; overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   Ping 명령 전송
    /// </summary>
    {$ENDREGION}
    procedure Ping;

    {$REGION 'Documentation'}
    /// <remarks>
    ///   송신 동시성: 모든 Send 는 연결별 송신 큐로 메시지 단위 직렬화된다.
    ///   여러 스레드에서 동시에 Send 해도 안전하며, 호출 순서대로 전송되고
    ///   분할(스트림/청크) 메시지 사이로 다른 메시지가 끼어들지 않는다 (RFC 6455 §5.4).
    /// </remarks>
    {$ENDREGION}

    {$REGION 'Documentation'}
    /// <summary>
    ///   타입 없는 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   바이트 배열 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   바이트 배열 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: TBytes; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   문자열 데이터 전송(자동으로 UTF-8로 인코딩됨)
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: string; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   분할 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   스트림 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsClientCallback = nil); overload;

    {$REGION 'Documentation'}
    /// <summary>
    ///   스트림 데이터 전송
    /// </summary>
    {$ENDREGION}
    procedure Send(const AData: TStream; const ACallback: TWsClientCallback = nil); overload;

    /// <summary>WebSocket 업그레이드 요청 이벤트 등록</summary>
    function OnOpenRequest(const ACallback: TWsClientOnOpenRequest): IWebSocket;

    /// <summary>WebSocket 업그레이드 응답 이벤트 등록</summary>
    function OnOpenResponse(const ACallback: TWsClientOnOpenResponse): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 열림 이벤트 등록
    /// </summary>
    {$ENDREGION}
    function OnOpen(const ACallback: TWsClientOnOpen): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   메시지 수신 이벤트 등록
    /// </summary>
    {$ENDREGION}
    function OnMessage(const ACallback: TWsOnMessage): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 닫힘 이벤트 등록
    /// </summary>
    {$ENDREGION}
    function OnClose(const ACallback: TWsClientOnClose): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   Ping 명령 수신 이벤트 등록
    /// </summary>
    {$ENDREGION}
    function OnPing(const ACallback: TWsClientOnPing): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   Pong 명령 수신 이벤트 등록
    /// </summary>
    {$ENDREGION}
    function OnPong(const ACallback: TWsClientOnPong): IWebSocket;

    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 상태
    /// </summary>
    {$ENDREGION}
    property Status: TWsStatus read GetStatus;

    {$REGION 'Documentation'}
    /// <summary>
    ///   서버 주소
    /// </summary>
    {$ENDREGION}
    property Url: string read GetUrl;

    {$REGION 'Documentation'}
    /// <summary>
    ///   (사용 중단) 고정 마스킹 키. 값을 저장만 하고 <b>송신에는 쓰지 않는다</b>.
    /// </summary>
    /// <remarks>
    ///   주의: RFC 6455 §5.3 — 클라이언트는 <b>프레임마다 예측 불가능한 새 키</b>로 마스킹해야 한다.
    ///   고정 키는 마스킹이 막으려는 중간 프록시 캐시 오염 공격을 되살리므로, 클라이언트는 이 값과
    ///   무관하게 매 프레임 CSPRNG 키를 쓴다. 기존 코드가 컴파일되도록 프로퍼티만 남겨 두었다.
    /// </remarks>
    {$ENDREGION}
    property MaskingKey: Cardinal read GetMaskingKey write SetMaskingKey;

    {$REGION 'Documentation'}
    /// <summary>
    ///   피어로부터 수신한 CLOSE 의 상태 코드. 빈 CLOSE 면 1005, CLOSE 를 받지 못하고 끊겼으면 1006
    /// </summary>
    /// <remarks>
    ///   우리가 먼저 닫으면(Close) 피어의 CLOSE 를 기다렸다가 그 코드를 싣는다. 몇 초 안에 답이
    ///   없으면 연결을 끊고 1006 이 된다. 연결이 열려 있는 동안은 0 이다.
    /// </remarks>
    {$ENDREGION}
    property CloseCode: Word read GetCloseCode;

    {$REGION 'Documentation'}
    /// <summary>
    ///   피어로부터 수신한 CLOSE 의 사유 텍스트
    /// </summary>
    {$ENDREGION}
    property CloseReason: string read GetCloseReason;

    /// <summary>단일 프레임/재조립 메시지 최대 허용 크기 (기본 16MB)</summary>
    property MaxMessageSize: NativeInt read GetMaxMessageSize write SetMaxMessageSize;

    /// <summary>
    ///   서버가 보내는 분할 메시지 하나를 첫 조각부터 FIN 조각까지 받는 상한(ms). 넘기면 1008(정책 위반)로 닫는다.
    ///   0 이면 끈다(기본 — 고른 서버와만 이야기하므로). Open 전에 설정한다.
    /// </summary>
    property FragmentTimeoutMs: Cardinal read GetFragmentTimeoutMs write SetFragmentTimeoutMs;

    /// <summary>요청할 서브프로토콜 목록(선호 순서). Open 전에 설정한다</summary>
    property SubProtocols: TArray<string> read GetSubProtocols write SetSubProtocols;

    /// <summary>서버가 선택한 서브프로토콜(핸드셰이크 후, 없으면 빈 문자열)</summary>
    property SubProtocol: string read GetSubProtocol;

    /// <summary>
    ///   permessage-deflate(RFC 7692) 압축 사용. Open 전에 True 로 설정하면 협상을 제안하며,
    ///   읽기는 협상 성공 여부를 돌려준다. 주의: 런타임 검증이 필요한 실험적 기능
    /// </summary>
    property PerMessageDeflate: Boolean read GetPerMessageDeflate write SetPerMessageDeflate;
  end;

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 관리자
  /// </summary>
  /// <remarks>
  ///   WebSocket 객체는 이것을 통해 생성해야 한다
  /// </remarks>
  {$ENDREGION}
  IWebSocketMgr = interface(IHttpClient)
  ['{3BAFCEDA-4A23-4CB1-9347-FBC4E9EF9214}']
    {$REGION 'Documentation'}
    /// <summary>
    ///   WebSocket 객체 생성
    /// </summary>
    {$ENDREGION}
    function CreateWebSocket(const AUrl: string): IWebSocket;
  end;

  TWebSocket = class;
  TWebSocketMgr = class;

  /// <summary>WebSocket 클라이언트 연결. HTTP 업그레이드 이후 프레임을 송수신한다</summary>
  TWebSocketClientConnection = class(THttpClientConnection, IWebSocketClientConnection)
  private
    FIsWebSocket: Boolean;
    FWebSocket: TWebSocket;

    FWsParser: TWebSocketParser;
    FWsCloseInitiated: Integer;  // WsClose/_RespondClose 호출 시점(중복 방지)
    FWsSendClose: Integer;       // 실제 CLOSE 프레임 송신 시점(_WsSend A6 게이트)
    FWsCloseSent: Integer;       // CLOSE 프레임 송신 완료
    FWsRecvClose: Integer;       // 피어의 CLOSE 프레임 수신
    FPendingSendBytes: Int64;   // 송신 대기 바이트 수

    // 연결별 송신 직렬화 큐(자기완결, 락 내부 캡슐화).
    // 동시 송신 순서 보장 + 분할 메시지 인터리브(RFC §5.4) 방지 + deflate 컨텍스트 직렬화 (#1/#3/B)
    FSendQueue: TWsSendQueue;

    // 아래 둘(답할 PONG·닫기 대기 타이머)을 지키는 잠금
    FCtlLock: ILockable;
    // 아직 보내지 않은 PONG 의 본문(받은 순서). 송신 큐의 PONG 잡 하나가 맨 앞 것 하나를 보낸다.
    FPongs: TArray<TBytes>;
    FCloseWait: IWsCloseWait;
    // 분할 메시지 시한 타이머. 첫 조각을 받으면 걸리고 FIN 조각을 받거나 끊기면 풀린다.
    FFragmentGuard: TWsFragmentGuard;

    procedure _WebSocketRecv(var ABuf: Pointer; var ALen: Integer);
    // 분할 메시지 시한이 지났다(타이머 스레드) — 1008 로 닫는다.
    procedure _OnFragmentTimeout(AConnection: IConnection);

    function _CaptureWebSocket: TWebSocket;

    // 수신 프레임이 규약을 어겼다 — 사유 코드로 CLOSE 를 보내고 닫는다(RFC 6455 §7.1.7).
    procedure _FailConnection(const ACode: Word);
    // 닫기를 시작한 때부터 WS_CLOSE_WAIT_MS 뒤 연결을 끊는다. 송신 큐가 막혀 CLOSE 가 못 나가도 끊긴다.
    procedure _StartCloseWait;
    procedure _CancelCloseWait;

    procedure _RespondPong(const AData: TBytes);
    // 밀린 PONG 의 맨 앞 본문을 덜어 낸다(없으면 nil).
    procedure _TakePong(out AData: TBytes);
    procedure _RespondClose;
    procedure _EnqueueCloseFrame(const ACode: Word; const AReason: string);
    procedure _CloseFrameSent(const ASuccess: Boolean);

    {$region '내부 전송 메서드'}
    procedure _WsSend(AOpCode: Byte; AFin: Boolean; AData: Pointer; ACount: NativeInt;
      ACallback: TWsClientCallback = nil; ARsv1: Boolean = False); overload;

    procedure _WsSend(AOpCode: Byte; AFin: Boolean; const AData: TBytes; AOffset, ACount: NativeInt;
      ACallback: TWsClientCallback = nil; ARsv1: Boolean = False); overload;

    procedure _WsSend(AOpCode: Byte; AFin: Boolean; const AData: TBytes;
      ACallback: TWsClientCallback = nil); overload;

    // 실행기(잡 안에서만 호출). 큐가 단일 실행 보장하므로 락 불필요.
    procedure _WsSendWhole(AOpCode: Byte; const AData: TBytes; ACallback: TWsClientCallback = nil);
    procedure _DoSendChunk(const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback);
    {$endregion}
  protected
    procedure ParseRecvData(var ABuf: Pointer; var ALen: Integer); override;
    function IsProtocolSwitched: Boolean; override;
  public
    constructor Create(const AOwner: TSocketBase; const AClientSocket: TSocket; const AConnectType: TConnectType; const AConnectCb: TConnectionCallback); override;
    destructor Destroy; override;

    /// <summary>송신 큐에 대기 중인 바이트 수</summary>
    function  PendingSendBytes: Int64;
    /// <summary>정상 종료(상태 코드 1000)</summary>
    procedure WsClose; overload;
    /// <summary>상태 코드/사유를 지정하여 CLOSE 프레임 전송</summary>
    /// <remarks>
    ///   주의: 종료는 한 번만 시작된다. 이미 시작된 뒤의 호출은 무시된다.
    /// </remarks>
    procedure WsClose(const ACode: Word; const AReason: string = ''); overload;
    /// <summary>Ping 프레임 전송</summary>
    procedure WsPing;

    /// <summary>포인터가 가리키는 데이터를 복사해 바이너리로 전송</summary>
    procedure WsSend(const AData: Pointer; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>메모리 데이터를 복사해 바이너리로 전송</summary>
    procedure WsSend(const AData; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열의 지정 범위 전송</summary>
    procedure WsSend(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열 전송</summary>
    procedure WsSend(const AData: TBytes; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>문자열 전송(UTF-8 로 인코딩하여 텍스트 프레임으로 전송)</summary>
    procedure WsSend(const AData: string; const ACallback: TWsClientCallback = nil); overload;

    /// <summary>분할 데이터 전송(청크 함수가 더 줄 데이터가 없을 때까지 프레임을 나눠 전송)</summary>
    procedure WsSend(const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림의 지정 범위 전송</summary>
    procedure WsSend(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림 전체 전송</summary>
    procedure WsSend(const AData: TStream; const ACallback: TWsClientCallback = nil); overload;
  end;

  /// <summary>WebSocket 연결을 만드는 클라이언트 소켓</summary>
  TWebSocketClient = class(THttpClientSocket)
  protected
    function CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket; const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection; override;
    procedure LogicDisconnected(const AConnection: IConnection); override;
  end;

  {
    WebSocket 연결 수립 과정

    1. 먼저 네트워크 연결을 수립한다

    2. 그다음 클라이언트가 서버로 연결을 WebSocket으로 업그레이드하는 요청을 보낸다. 형식은 다음과 같다:

    GET /websocket-endpoint HTTP/1.1
    Host: example.com
    Upgrade: websocket
    Connection: Upgrade
    Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==
    Sec-WebSocket-Version: 13

    /websocket-endpoint 는 실제 경로로 대체한다
    Sec-WebSocket-Key 는 무작위 base64 문자열이다

    3. 서버는 클라이언트의 업그레이드 요청을 받은 후, 확인 데이터 패킷으로 응답한다

    HTTP/1.1 101 Switching Protocols
    Upgrade: websocket
    Connection: Upgrade
    Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=

    클라이언트는 응답을 받은 후 Sec-WebSocket-Accept 를 검증해야 한다
    Sec-WebSocket-Accept 는 base64(sha1(Sec-WebSocket-Key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')) 와 같아야 한다

    검증이 통과하면 websocket 연결 수립이 완료된다
  }
  /// <summary>WebSocket 객체 구현</summary>
  TWebSocket = class(TInterfacedObject, IWebSocket)
  private
    FUrl: string;
    FMgr: TWebSocketMgr;
    FConnection: TWebSocketClientConnection;
    FStatus: TWsStatus;
    FMaskingKey: Cardinal;
    FCloseCode: Word;
    FCloseReason: string;
    FMaxMessageSize: NativeInt;
    FFragmentTimeoutMs: Cardinal;
    FSubProtocols: TArray<string>;
    FSubProtocol: string;
    FRequestPmd: Boolean;       // permessage-deflate 제안 여부
    FLock: ILockable;

    // 이벤트 핸들러는 등록 시에만 새 배열로 교체하고 디스패치는 배열 참조만 스냅샷한다 (B5)
    FOnOpenRequestEvents: TArray<TWsClientOnOpenRequest>;
    FOnOpenResponseEvents: TArray<TWsClientOnOpenResponse>;
    FOnOpenEvents: TArray<TWsClientOnOpen>;
    FOnMessageEvents: TArray<TWsClientOnMessage>;
    FOnCloseEvents: TArray<TWsClientOnClose>;
    FOnPingEvents: TArray<TWsClientOnPing>;
    FOnPongEvents: TArray<TWsClientOnPong>;
  protected
    procedure _Lock; inline;
    procedure _Unlock; inline;

    function _CaptureConnection: IWebSocketClientConnection;

    procedure _OnOpenRequest(const ARequest: IHttpClientRequest);
    procedure _OnOpenResponse(const AResponse: IHttpClientResponse);
    procedure _OnOpen;
    procedure _OnMessage(const AMessageType: TWsMessageType; const AMessageData: TBytes);
    procedure _OnClose;
    // 서버의 permessage-deflate 응답을 읽는다. 받아들일 수 없는 응답이면 False.
    function _AcceptDeflate(const AHeader: string; out AEnabled: Boolean; out ABits: Integer;
      out ANoContext: Boolean): Boolean;
    // 서버가 고른 서브프로토콜이 우리가 제안한 것인지(비어 있으면 True). RFC 6455 §4.1: 아니면 연결 실패.
    function _IsOfferedSubProtocol(const AChosen: string): Boolean;

    procedure _OnPing;
    procedure _OnPong;
  protected
    function GetStatus: TWsStatus;
    function GetUrl: string;
    function GetMaskingKey: Cardinal;
    function GetCloseCode: Word;
    function GetCloseReason: string;
    function GetMaxMessageSize: NativeInt;
    function GetSubProtocol: string;
    function GetSubProtocols: TArray<string>;
    function GetPerMessageDeflate: Boolean;

    procedure SetMaskingKey(const AValue: Cardinal);
    procedure SetMaxMessageSize(const AValue: NativeInt);
    procedure SetSubProtocols(const AValue: TArray<string>);
    procedure SetPerMessageDeflate(const AValue: Boolean);
    function GetFragmentTimeoutMs: Cardinal;
    procedure SetFragmentTimeoutMs(const AValue: Cardinal);
  public
    constructor Create(const AMgr: TWebSocketMgr; const AUrl: string); overload; virtual;
    constructor Create(const AUrl: string); overload;
    destructor Destroy; override;

    /// <summary>WebSocket 열기</summary>
    function Open: IWebSocket;
    /// <summary>WebSocket 닫기(상태 코드 1000)</summary>
    function Close: IWebSocket; overload;
    /// <summary>상태 코드/사유를 지정하여 WebSocket 닫기</summary>
    function Close(const ACode: Word; const AReason: string = ''): IWebSocket; overload;

    /// <summary>Ping 명령 전송</summary>
    procedure Ping;

    /// <summary>포인터가 가리키는 데이터를 복사해 바이너리로 전송</summary>
    procedure Send(const AData: Pointer; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>메모리 데이터를 복사해 바이너리로 전송</summary>
    procedure Send(const AData; const ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열의 지정 범위 전송</summary>
    procedure Send(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>바이트 배열 데이터 전송</summary>
    procedure Send(const AData: TBytes; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>문자열 데이터 전송(자동으로 UTF-8로 인코딩됨)</summary>
    procedure Send(const AData: string; const ACallback: TWsClientCallback = nil); overload;

    /// <summary>분할 데이터 전송</summary>
    procedure Send(const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림의 지정 범위 전송</summary>
    procedure Send(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsClientCallback = nil); overload;
    /// <summary>스트림 데이터 전송</summary>
    procedure Send(const AData: TStream; const ACallback: TWsClientCallback = nil); overload;

    /// <summary>WebSocket 업그레이드 요청 이벤트 등록</summary>
    function OnOpenRequest(const ACallback: TWsClientOnOpenRequest): IWebSocket;
    /// <summary>WebSocket 업그레이드 응답 이벤트 등록</summary>
    function OnOpenResponse(const ACallback: TWsClientOnOpenResponse): IWebSocket;
    /// <summary>WebSocket 열림 이벤트 등록</summary>
    function OnOpen(const ACallback: TWsClientOnOpen): IWebSocket;
    /// <summary>메시지 수신 이벤트 등록</summary>
    function OnMessage(const ACallback: TWsClientOnMessage): IWebSocket;
    /// <summary>WebSocket 닫힘 이벤트 등록</summary>
    function OnClose(const ACallback: TWsClientOnClose): IWebSocket;

    /// <summary>Ping 명령 수신 이벤트 등록</summary>
    function OnPing(const ACallback: TWsClientOnPing): IWebSocket;
    /// <summary>Pong 명령 수신 이벤트 등록</summary>
    function OnPong(const ACallback: TWsClientOnPong): IWebSocket;

    /// <summary>WebSocket 상태</summary>
    property Status: TWsStatus read GetStatus;
    /// <summary>서버 주소</summary>
    property Url: string read GetUrl;
    /// <summary>(사용 중단) 고정 마스킹 키. 값을 저장만 하고 송신에는 쓰지 않는다</summary>
    property MaskingKey: Cardinal read GetMaskingKey write SetMaskingKey;
  end;

  /// <summary>WebSocket 관리자 구현</summary>
  TWebSocketMgr = class(THttpClient, IWebSocketMgr)
  private
    FIoThreads: Integer;
    FWsCli, FWssCli: IHttpClientSocket;
    FWsCliArr: TArray<IHttpClientSocket>;

    class var FDefault: IWebSocketMgr;
    class function GetDefault: IWebSocketMgr; static;
  protected
    function CreateHttpCli(const AProtocol: string): IHttpClientSocket; override;
  public
    constructor Create(const AIoThreads: Integer = 2); reintroduce;
    destructor Destroy; override;

    /// <summary>모든 요청을 취소하고 WebSocket 연결을 닫는다</summary>
    procedure CancelAll; override;
    /// <summary>WebSocket 객체 생성(연결하지 않는다. Open 으로 연결한다)</summary>
    function CreateWebSocket(const AUrl: string): IWebSocket;

    class property &Default: IWebSocketMgr read GetDefault;
  end;

implementation

{ TWebSocketClientConnection }

constructor TWebSocketClientConnection.Create(
  const AOwner: TSocketBase; const AClientSocket: TSocket;
  const AConnectType: TConnectType; const AConnectCb: TConnectionCallback);
begin
  inherited Create(AOwner, AClientSocket, AConnectType, AConnectCb);

  FSendQueue := TWsSendQueue.Create;
  FCtlLock := TSafeObject.Create;
  FFragmentGuard := TWsFragmentGuard.Create;

  FWsParser := TWebSocketParser.Create(
    procedure(const AOpCode: Byte; const AData: TBytes)
    var
      LWebSocket: IWebSocket;
      LWebSocketObj: TWebSocket;
      LCode: Word;
      LReason: string;
    begin
      // 인터페이스 참조로 캡처하여 teardown 과의 경쟁 상태에서 수명을 고정한다 (S-18)
      LWebSocketObj := _CaptureWebSocket;
      if (LWebSocketObj = nil) then Exit;
      LWebSocket := LWebSocketObj;

      case AOpCode of
        WS_OP_CLOSE:
          begin
            // 닫기 프레임: 수신 본문의 코드/사유 적법성 검증(범위/UTF-8) (A1/#4).
            // 위반이면 1002(프로토콜 오류)로 보관한다
            if not TWebSocketParser.ValidateClosePayload(AData, LCode, LReason) then
            begin
              LCode := WS_CLOSE_PROTOCOL_ERROR;
              LReason := '';
            end;

            LWebSocketObj._Lock;
            try
              LWebSocketObj.FCloseCode := LCode;
              LWebSocketObj.FCloseReason := LReason;
            finally
              LWebSocketObj._Unlock;
            end;

            // 닫기 프레임을 수신했을 때, 이미 닫기 프레임을 보냈다면 바로 연결을 닫는다
            // 그렇지 않으면 닫기 프레임을 보내고, 전송이 완료된 후 연결을 닫는다
            _RespondClose;
          end;

        WS_OP_PING:
          begin
            LWebSocketObj._OnPing();

            // ping 프레임을 수신한 후 즉시 pong 프레임을 회신한다
            // pong 프레임은 ping 프레임이 보낸 데이터를 그대로 반환해야 한다
            _RespondPong(AData);
          end;

        WS_OP_PONG:
          begin
            LWebSocketObj._OnPong();
          end;
      end;
    end,

    procedure(const AType: TWsMessageType; const AData: TBytes)
    var
      LWebSocket: IWebSocket;
      LWebSocketObj: TWebSocket;
    begin
      // 인터페이스 참조로 캡처하여 수명을 고정한다 (S-18)
      LWebSocketObj := _CaptureWebSocket;
      if (LWebSocketObj = nil) then Exit;
      LWebSocket := LWebSocketObj;

      // RFC 6455 §1.4: 닫기 프레임을 받은 뒤 들어오는 데이터는 버린다.
      // 우리가 닫기를 보낸 뒤 피어의 닫기 전까지 오는 데이터는 피어가 보낸 것이므로 전달한다
      if (FWsRecvClose <> 0) then Exit;

      LWebSocketObj._OnMessage(AType, AData);
    end,

    procedure
    begin
      _Log('websocket_client recved invalid data, %s', [Self.DebugInfo]);
      _FailConnection(FWsParser.FailCode);
    end,

    {AIsServerSide=}False);
end;

destructor TWebSocketClientConnection.Destroy;
begin
  if (FWebSocket <> nil) then
  begin
    FWebSocket.FStatus := wsShutdown;
    FWebSocket.FConnection := nil;
    FWebSocket := nil;
  end;

  FFragmentGuard.Cancel;
  FreeAndNil(FFragmentGuard);
  FreeAndNil(FWsParser);
  FreeAndNil(FSendQueue);

  inherited;
end;

function TWebSocketClientConnection.IsProtocolSwitched: Boolean;
begin
  Result := FIsWebSocket;
end;

procedure TWebSocketClientConnection.ParseRecvData(var ABuf: Pointer;
  var ALen: Integer);
var
  LPrevLen: Integer;
begin
  while (ALen > 0) do
  begin
    if not FIsWebSocket then
    begin
      LPrevLen := ALen;
      inherited ParseRecvData(ABuf, ALen);

      // HTTP 파서가 한 바이트도 소비하지 못하고 업그레이드도 되지 않으면 무한루프를 방지한다
      if (ALen > 0) and not FIsWebSocket and (ALen = LPrevLen) then
        Break;
    end;

    if (ALen > 0) and FIsWebSocket then
      _WebSocketRecv(ABuf, ALen);
  end;
end;

procedure TWebSocketClientConnection.WsClose;
begin
  WsClose(WS_CLOSE_NORMAL, '');
end;

procedure TWebSocketClientConnection._EnqueueCloseFrame(const ACode: Word; const AReason: string);
begin
  // CLOSE 도 송신 큐 경유 -> 앞선 데이터 flush 후 전송. close 잡 실행 시 게이트 세팅.
  FSendQueue.Enqueue(
    procedure
    begin
      AtomicExchange(FWsSendClose, 1);
      _WsSend(WS_OP_CLOSE, True, TWebSocketParser.MakeClosePayload(ACode, AReason),
        procedure(const ASuccess: Boolean)
        begin
          FSendQueue.Complete;
          _CloseFrameSent(ASuccess);
        end);
    end);
end;

procedure TWebSocketClientConnection._CloseFrameSent(const ASuccess: Boolean);
begin
  AtomicExchange(FWsCloseSent, 1);

  // RFC 6455 §7.1.1: 닫기를 주고받았으면 클라이언트도 TCP 를 끊어도 된다.
  // 보내지 못했으면 기다릴 것이 없다
  if (not ASuccess) or (AtomicCmpExchange(FWsRecvClose, 0, 0) <> 0) then
  begin
    Disconnect;
    Exit;
  end;

  // RFC 6455 §5.5.1: 우리가 먼저 닫기를 보냈으면 피어의 닫기를 기다린다(그사이에도 계속 읽는다).
  // 상한은 닫기를 시작할 때 건 타이머(_StartCloseWait)가 맡는다.
end;

procedure TWebSocketClientConnection._StartCloseWait;
begin
  FCtlLock.Enter;
  try
    if (FCloseWait = nil) then
    begin
      FCloseWait := TWsCloseWait.Start(Self, WS_CLOSE_WAIT_MS);
    end;
  finally
    FCtlLock.Leave;
  end;
end;

procedure TWebSocketClientConnection._CancelCloseWait;
var
  LWait: IWsCloseWait;
begin
  FCtlLock.Enter;
  try
    LWait := FCloseWait;
    FCloseWait := nil;
  finally
    FCtlLock.Leave;
  end;

  if (LWait <> nil) then
  begin
    LWait.Cancel;
  end;
end;

procedure TWebSocketClientConnection._FailConnection(const ACode: Word);
var
  LCode: Word;
begin
  // 이미 닫는 중이면 더 보낼 것 없이 끊는다.
  if (AtomicExchange(FWsCloseInitiated, 1) = 1) then
  begin
    Close;
    Exit;
  end;

  LCode := ACode;
  if (LCode = 0) then
  begin
    LCode := WS_CLOSE_PROTOCOL_ERROR;
  end;
  // 실패한 연결의 데이터는 더 받지 않는다 — 상대의 CLOSE 를 기다리지 않는다.
  AtomicExchange(FWsRecvClose, 1);
  _StartCloseWait;
  _EnqueueCloseFrame(LCode, '');
end;

procedure TWebSocketClientConnection.WsClose(const ACode: Word; const AReason: string);
begin
  if (AtomicExchange(FWsCloseInitiated, 1) = 1) then Exit;
  // 주의: 타이머는 CLOSE 를 큐에 넣을 때 건다. 보낸 뒤에 걸면 송신 큐가 막혀 CLOSE 가 나가지 못할 때 영영 걸리지 않는다.
  _StartCloseWait;
  _EnqueueCloseFrame(ACode, AReason);
end;

function TWebSocketClientConnection.PendingSendBytes: Int64;
begin
  Result := AtomicCmpExchange(FPendingSendBytes, 0, 0);
end;

procedure TWebSocketClientConnection.WsPing;
begin
  // 주의: 제어 프레임도 송신 큐로 보낸다. 큐를 건너뛰면 하트비트·수신 스레드가 데이터 프레임을
  //   보내는 스레드와 겹쳐, 큰 프레임이 TLS 레코드(16KB)로 나뉘어 나가는 사이에 끼어든다.
  FSendQueue.Enqueue(
    procedure
    begin
      _WsSend(WS_OP_PING, True, nil, 0,
        procedure(const ASuccess: Boolean)
        begin
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection._DoSendChunk(
  const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback);
var
  LOpCode: Byte;
  LSender: TWsClientCallback;
  LFinished: Boolean;
begin
  LOpCode := WS_OP_BINARY;
  LFinished := False;

  // 주의: LSender 는 자기 자신을 붙잡는 고리다(같은 프레임이 연결·원본·ACallback 도 붙잡는다). 끝나는
  //   모든 길 — 성공·실패·원본이나 송신의 예외 — 에서 finally 로 끊는다. 하나라도 빠지면 연결과
  //   ACallback 이 붙잡은 것(송신 큐 완료 포함)이 영영 남는다.
  //   주의: 송신이 콜백을 이미 부른 뒤 예외를 내면 안쪽 호출이 먼저 끝낸다 — LFinished 로 한 번만 끝낸다.
  LSender :=
    procedure(const ASuccess: Boolean)
    var
      LData: Pointer;
      LCount: NativeInt;
      LOk: Boolean;
      LError: TObject;
    begin
      LOk := ASuccess;
      LError := nil;
      if LOk then
      begin
        try
          LData := nil;
          LCount := 0;
          if Assigned(AData)
            and AData(@LData, @LCount)
            and (LData <> nil)
            and (LCount > 0) then
          begin
            _WsSend(LOpCode, False, LData, LCount, LSender);
            LOpCode := WS_OP_CONTINUATION;
            Exit;
          end;
        except
          // 원본이나 송신이 예외를 냈다 — 실패로 마무리한 뒤 같은 예외를 올린다
          LOk := False;
          LError := AcquireExceptionObject;
        end;
      end;

      if LFinished then
      begin
        if (LError <> nil) then
        begin
          raise LError;
        end;
        Exit;
      end;
      LFinished := True;

      try
        try
          if not LOk then
          begin
            try
              if Assigned(ACallback) then
              begin
                ACallback(False);
              end;
            finally
              Close;
            end;
          end
          else
          begin
            _WsSend(LOpCode, True, nil, 0, ACallback);   // 종료 프레임(CONTINUATION, FIN=1)
          end;
        finally
          LSender := nil;
        end;
      except
        // 마무리가 예외를 냈다 — 앞선 예외 대신 이것을 올린다
        LError.Free;
        raise;
      end;

      if (LError <> nil) then
      begin
        raise LError;
      end;
    end;

  LSender(True);
end;

procedure TWebSocketClientConnection.WsSend(const AData: Pointer;
  const ACount: NativeInt; const ACallback: TWsClientCallback);
var
  LBytes: TBytes;
begin
  SetLength(LBytes, ACount);
  if (ACount > 0) and (AData <> nil) then
    Move(AData^, LBytes[0], ACount);

  FSendQueue.Enqueue(
    procedure
    begin
      _WsSendWhole(WS_OP_BINARY, LBytes,
        procedure(const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData;
  const ACount: NativeInt; const ACallback: TWsClientCallback);
var
  LBytes: TBytes;
begin
  SetLength(LBytes, ACount);
  if (ACount > 0) then
    Move(AData, LBytes[0], ACount);

  FSendQueue.Enqueue(
    procedure
    begin
      _WsSendWhole(WS_OP_BINARY, LBytes,
        procedure(const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData: TBytes;
  const AOffset, ACount: NativeInt; const ACallback: TWsClientCallback);
var
  LBytes: TBytes;
begin
  LBytes := Copy(AData, AOffset, ACount);

  FSendQueue.Enqueue(
    procedure
    begin
      _WsSendWhole(WS_OP_BINARY, LBytes,
        procedure(const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData: TBytes;
  const ACallback: TWsClientCallback);
begin
  WsSend(AData, 0, Length(AData), ACallback);
end;

procedure TWebSocketClientConnection.WsSend(
  const AData: TWsClientChunkDataFunc; const ACallback: TWsClientCallback);
begin
  FSendQueue.Enqueue(
    procedure
    begin
      _DoSendChunk(AData,
        procedure(const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData: string;
  const ACallback: TWsClientCallback);
var
  LBytes: TBytes;
begin
  LBytes := TEncoding.UTF8.GetBytes(AData);

  FSendQueue.Enqueue(
    procedure
    begin
      _WsSendWhole(WS_OP_TEXT, LBytes,
        procedure(const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData: TStream;
  const AOffset, ACount: Int64; const ACallback: TWsClientCallback);
var
  LOffset, LCount: Int64;
  LBytes: TBytes;
begin
  LOffset := AOffset;
  LCount := ACount;
  THttpUtils.AdjustOffsetCount(AData.Size, LOffset, LCount);

  if (AData is TCustomMemoryStream) then
  begin
    SetLength(LBytes, LCount);
    if (LCount > 0) then
      Move((PByte(TCustomMemoryStream(AData).Memory) + LOffset)^, LBytes[0], LCount);

    FSendQueue.Enqueue(
      procedure
      begin
        _WsSendWhole(WS_OP_BINARY, LBytes,
          procedure(const ASuccess: Boolean)
          begin
            if Assigned(ACallback) then ACallback(ASuccess);
            FSendQueue.Complete;
          end);
      end);
    Exit;
  end;

  FSendQueue.Enqueue(
    procedure
    var
      LBody: TStream;
      LBuffer: TBytes;
      LRemaining: Int64;
    begin
      LBody := AData;
      LBody.Position := LOffset;
      LRemaining := LCount;
      SetLength(LBuffer, SND_BUF_SIZE);

      _DoSendChunk(
        function(const AData: PPointer; const ACount: PNativeInt): Boolean
        begin
          if (LRemaining <= 0) then Exit(False);
          AData^ := @LBuffer[0];
          ACount^ := LBody.Read(LBuffer[0], Min(LRemaining, SND_BUF_SIZE));
          Result := (ACount^ > 0);
          if Result then
            Dec(LRemaining, ACount^);
        end,
        procedure(const ASuccess: Boolean)
        begin
          LBuffer := nil;
          if Assigned(ACallback) then ACallback(ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketClientConnection.WsSend(const AData: TStream;
  const ACallback: TWsClientCallback);
begin
  WsSend(AData, 0, 0, ACallback);
end;

procedure TWebSocketClientConnection._RespondClose;
var
  LCode: Word;
  LWebSocket: IWebSocket;
  LWebSocketObj: TWebSocket;
begin
  AtomicExchange(FWsRecvClose, 1);

  // 이미 우리도 CLOSE 를 개시했다면, 그 프레임이 나갔으면 핸드셰이크 완료 -> 바로 끊는다.
  // 아직 큐에 있으면 송신 완료(_CloseFrameSent)가 끊는다
  if (AtomicExchange(FWsCloseInitiated, 1) = 1) then
  begin
    if (AtomicCmpExchange(FWsCloseSent, 0, 0) <> 0) then
    begin
      Disconnect;
    end;
    Exit;
  end;

  // 피어가 보낸 상태 코드를 되돌려준다. 전송 금지/미지정이면 1000 으로 대체
  LCode := WS_CLOSE_NORMAL;
  LWebSocketObj := _CaptureWebSocket;
  LWebSocket := LWebSocketObj;
  if (LWebSocketObj <> nil) then
  begin
    LCode := LWebSocketObj.FCloseCode;
    if (LCode = 0) or (LCode = WS_CLOSE_NO_STATUS) or (LCode = WS_CLOSE_ABNORMAL) then
      LCode := WS_CLOSE_NORMAL;
  end;

  _StartCloseWait;
  _EnqueueCloseFrame(LCode, '');
end;

procedure TWebSocketClientConnection._RespondPong(const AData: TBytes);
var
  LEnqueue: Boolean;
begin
  // 주의: 밀린 PONG 은 WS_MAX_PENDING_PONGS 개까지만 둔다. 읽지 않으면서 PING 만 보내는 상대가 큐를 끝없이
  //   키우기 때문이다. 넘치면 RFC 6455 §5.5.3 대로 마지막 자리를 가장 최근 PING 의 본문으로 바꾼다.
  // 이미 밀린 양이 상한을 넘었으면 답하지 않고 정책대로 처리한다.
  var LMax := MaxPendingBytes;
  if (LMax > 0) and (PendingSendBytes > LMax) then
  begin
    if (SendOverflowPolicy = opClose) then
    begin
      Close;
    end;
    Exit;
  end;

  FCtlLock.Enter;
  try
    LEnqueue := Length(FPongs) < WS_MAX_PENDING_PONGS;
    if LEnqueue then
    begin
      FPongs := FPongs + [AData];
    end
    else
    begin
      FPongs[High(FPongs)] := AData;
    end;
  finally
    FCtlLock.Leave;
  end;

  if not LEnqueue then
  begin
    Exit;
  end;

  // 주의: 제어 프레임도 송신 큐로 보낸다. 큐를 건너뛰면 하트비트·수신 스레드가 데이터 프레임을
  //   보내는 스레드와 겹쳐, 큰 프레임이 TLS 레코드(16KB)로 나뉘어 나가는 사이에 끼어든다.
  // 주의: 잡 하나가 FPongs 의 맨 앞 하나를 맡는다 — 버려지는 잡(취소)도 하나를 덜어 개수를 맞춘다.
  FSendQueue.Enqueue(
    procedure
    var
      LData: TBytes;
    begin
      _TakePong(LData);
      _WsSend(WS_OP_PONG, True, LData,
        procedure(const ASuccess: Boolean)
        begin
          FSendQueue.Complete;
        end);
    end,
    procedure
    var
      LIgnored: TBytes;
    begin
      _TakePong(LIgnored);
    end);
end;

procedure TWebSocketClientConnection._TakePong(out AData: TBytes);
begin
  FCtlLock.Enter;
  try
    AData := nil;
    if (Length(FPongs) > 0) then
    begin
      AData := FPongs[0];
      Delete(FPongs, 0, 1);
    end;
  finally
    FCtlLock.Leave;
  end;
end;

function TWebSocketClientConnection._CaptureWebSocket: TWebSocket;
begin
  // FWebSocket(원시 포인터)을 원자적으로 읽어 반환한다.
  // 호출 측은 결과를 인터페이스 변수에 대입하여 _AddRef 로 수명을 고정해야 한다 (S-18)
  Result := TWebSocket(AtomicCmpExchange(Pointer(FWebSocket), nil, nil));
end;

procedure TWebSocketClientConnection._WebSocketRecv(var ABuf: Pointer;
  var ALen: Integer);
begin
  FWsParser.Decode(ABuf, ALen);
  FFragmentGuard.Update(Self, FWsParser, _OnFragmentTimeout);
end;

procedure TWebSocketClientConnection._OnFragmentTimeout(AConnection: IConnection);
begin
  _FailConnection(WS_CLOSE_POLICY);
end;

procedure TWebSocketClientConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  AData: Pointer; ACount: NativeInt; ACallback: TWsClientCallback; ARsv1: Boolean);
var
  LWsFrameData: TBytes;
  LWebSocket: IWebSocket;
  LWebSocketObj: TWebSocket;
  LMaskKey: Cardinal;
  LLen: NativeInt;
begin
  // 원시 포인터를 원자적으로 캡처한 뒤 인터페이스 변수에 대입해 teardown 과의 경쟁에서 수명을 고정한다 (S-18)
  LWebSocketObj := _CaptureWebSocket;
  LWebSocket := LWebSocketObj;

  if IsClosed or (LWebSocketObj = nil) then
  begin
    if Assigned(ACallback) then
      ACallback(False);
    Exit;
  end;

  // CLOSE 핸드셰이크 개시 후에는 CLOSE 프레임 외의 송신을 차단한다
  if (AOpCode <> WS_OP_CLOSE) and (FWsSendClose <> 0) then
  begin
    if Assigned(ACallback) then
      ACallback(False);
    Exit;
  end;

  // RFC 6455 §5.1/§5.3: 클라이언트는 모든 프레임을 프레임마다 새 난수 키로 마스킹한다.
  // 주의: MaskingKey 프로퍼티는 보지 않는다 — 고정 키는 마스킹이 막으려는 캐시 오염 공격을 되살린다.
  LMaskKey := TWebSocketParser.NewMaskingKey;

  // 데이터와 헤더를 함께 묶어서 전송한다
  // 분리해서 전송하면 멀티스레드 환경에서 서로 다른 여러 스레드의 데이터가 교차될 수 있어
  // 데이터와 헤더가 뒤섞이는 문제가 발생하기 때문이다
  LWsFrameData := TWebSocketParser.MakeFrameData(
    AOpCode,
    AFin,
    LMaskKey,
    AData,
    ACount,
    ARsv1);

  // 송신 대기 바이트 누적, 전송 콜백에서 차감
  LLen := Length(LWsFrameData);
  AtomicIncrement(FPendingSendBytes, LLen);

  SendBytes(LWsFrameData,
    procedure(const AConnection: IConnection; const ASuccess: Boolean)
    begin
      AtomicDecrement(FPendingSendBytes, LLen);
      if Assigned(ACallback) then
        ACallback(ASuccess);
    end);
end;

procedure TWebSocketClientConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  const AData: TBytes; AOffset, ACount: NativeInt; ACallback: TWsClientCallback; ARsv1: Boolean);
var
  LData: TBytes;
  P: PByte;
  LOffset, LCount: NativeInt;
begin
  LData := AData;

  if (LData <> nil) and (ACount > 0) then
  begin
    LOffset := AOffset;
    LCount := ACount;
    THttpUtils.AdjustOffsetCount(Length(LData), LOffset, LCount);

    P := PByte(@LData[0]) + LOffset;
  end else
  begin
    P := nil;
    LCount := 0;
  end;

  _WsSend(AOpCode, AFin, P, LCount,
    procedure(const ASuccess: Boolean)
    begin
      LData := nil;
      if Assigned(ACallback) then
        ACallback(ASuccess);
    end,
    ARsv1);
end;

procedure TWebSocketClientConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  const AData: TBytes; ACallback: TWsClientCallback);
begin
  _WsSend(AOpCode, AFin, AData, 0, Length(AData), ACallback);
end;

procedure TWebSocketClientConnection._WsSendWhole(AOpCode: Byte;
  const AData: TBytes; ACallback: TWsClientCallback);
var
  LData: TBytes;
begin
  // 실행기: 송신 큐가 단일 실행을 보장하므로 별도 락 불필요(컨텍스트 순서도 자동 보장) (#1/#3/B)
  if not FWsParser.PerMessageDeflate then
  begin
    _WsSend(AOpCode, True, AData, 0, Length(AData), ACallback, False);
    Exit;
  end;

  // 닫힌 연결에서 압축하면 컨텍스트만 전진시켜 다음 프레임이 어긋나므로 건너뛴다
  if IsClosed or (FWsSendClose <> 0) then
  begin
    if Assigned(ACallback) then
      ACallback(False);
    Exit;
  end;

  LData := FWsParser.CompressMessage(AData);
  _WsSend(AOpCode, True, LData, 0, Length(LData), ACallback, True);
end;

{ TWebSocketClient }

function TWebSocketClient.CreateConnection(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectCb: TConnectionCallback): IConnection;
begin
  Result := TWebSocketClientConnection.Create(AOwner, AClientSocket, AConnectType, AConnectCb);
end;

procedure TWebSocketClient.LogicDisconnected(
  const AConnection: IConnection);
var
  LConnectionObj: TWebSocketClientConnection;
begin
  LConnectionObj := AConnection as TWebSocketClientConnection;
  // 닫기 대기 타이머가 붙잡은 참조를 놓는다(연결이 타이머를 기다리지 않고 해제되도록).
  LConnectionObj._CancelCloseWait;
  LConnectionObj.FFragmentGuard.Cancel;
  if (LConnectionObj.FWebSocket <> nil) then
    LConnectionObj.FWebSocket._OnClose;

  inherited LogicDisconnected(AConnection);
end;

{ TWebSocket }

function TWebSocket.Close: IWebSocket;
begin
  Result := Close(WS_CLOSE_NORMAL, '');
end;

function TWebSocket.Close(const ACode: Word; const AReason: string): IWebSocket;
var
  LConnection: IWebSocketClientConnection;
begin
  Result := Self;

  // 연결을 인터페이스 참조로 캡처하여 teardown 과의 경쟁에서 수명을 고정한다 (S-18)
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsClose(ACode, AReason);
end;

constructor TWebSocket.Create(const AMgr: TWebSocketMgr;
  const AUrl: string);
begin
  FMgr := AMgr;
  FUrl := AUrl;
  FMaxMessageSize := WS_MAX_MESSAGE_SIZE;

  FLock := TSafeObject.Create;
end;

constructor TWebSocket.Create(const AUrl: string);
begin
  Create(TWebSocketMgr.Default as TWebSocketMgr, AUrl);
end;

destructor TWebSocket.Destroy;
begin
  FStatus := wsShutdown;

  if (FLock <> nil) then
  begin
    _Lock;
    try
      if (FConnection <> nil) then
      begin
        FConnection.FWebSocket := nil;
        FConnection.Close;
        FConnection := nil;
      end;

      FOnOpenRequestEvents := nil;
      FOnOpenResponseEvents := nil;
      FOnOpenEvents := nil;
      FOnMessageEvents := nil;
      FOnCloseEvents := nil;
      FOnPingEvents := nil;
      FOnPongEvents := nil;
    finally
      _Unlock;
    end;
  end;

  inherited;
end;

function TWebSocket.GetCloseCode: Word;
begin
  _Lock;
  try
    Result := FCloseCode;
  finally
    _Unlock;
  end;
end;

function TWebSocket.GetCloseReason: string;
begin
  _Lock;
  try
    Result := FCloseReason;
  finally
    _Unlock;
  end;
end;

function TWebSocket.GetMaskingKey: Cardinal;
begin
  Result := FMaskingKey;
end;

function TWebSocket.GetMaxMessageSize: NativeInt;
begin
  Result := FMaxMessageSize;
end;

function TWebSocket.GetSubProtocol: string;
begin
  _Lock;
  try
    Result := FSubProtocol;
  finally
    _Unlock;
  end;
end;

function TWebSocket.GetSubProtocols: TArray<string>;
begin
  Result := FSubProtocols;
end;

function TWebSocket.GetPerMessageDeflate: Boolean;
begin
  // 읽기는 실제 협상 성공 여부를 돌려준다
  _Lock;
  try
    Result := (FConnection <> nil) and FConnection.FWsParser.PerMessageDeflate;
  finally
    _Unlock;
  end;
end;

procedure TWebSocket.SetPerMessageDeflate(const AValue: Boolean);
begin
  FRequestPmd := AValue;
end;

procedure TWebSocket.SetMaxMessageSize(const AValue: NativeInt);
begin
  FMaxMessageSize := AValue;
end;

function TWebSocket.GetFragmentTimeoutMs: Cardinal;
begin
  Result := FFragmentTimeoutMs;
end;

procedure TWebSocket.SetFragmentTimeoutMs(const AValue: Cardinal);
begin
  FFragmentTimeoutMs := AValue;
end;

procedure TWebSocket.SetSubProtocols(const AValue: TArray<string>);
begin
  FSubProtocols := AValue;
end;

function TWebSocket.GetStatus: TWsStatus;
begin
  _Lock;
  try
    Result := FStatus;

    if (FStatus = wsConnected) and (FConnection = nil) then
      Result := wsDisconnected;
  finally
    _Unlock;
  end;
end;

function TWebSocket.GetUrl: string;
begin
  Result := FUrl;
end;

function TWebSocket.OnClose(const ACallback: TWsClientOnClose): IWebSocket;
begin
  _Lock;
  try
    FOnCloseEvents := FOnCloseEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnMessage(
  const ACallback: TWsClientOnMessage): IWebSocket;
begin
  _Lock;
  try
    FOnMessageEvents := FOnMessageEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnOpenRequest(const ACallback: TWsClientOnOpenRequest): IWebSocket;
begin
  _Lock;
  try
    FOnOpenRequestEvents := FOnOpenRequestEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnOpenResponse(const ACallback: TWsClientOnOpenResponse): IWebSocket;
begin
  _Lock;
  try
    FOnOpenResponseEvents := FOnOpenResponseEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnOpen(const ACallback: TWsClientOnOpen): IWebSocket;
begin
  _Lock;
  try
    FOnOpenEvents := FOnOpenEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnPing(const ACallback: TWsClientOnPing): IWebSocket;
begin
  _Lock;
  try
    FOnPingEvents := FOnPingEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket.OnPong(const ACallback: TWsClientOnPong): IWebSocket;
begin
  _Lock;
  try
    FOnPongEvents := FOnPongEvents + [ACallback];
  finally
    _Unlock;
  end;

  Result := Self;
end;

function TWebSocket._IsOfferedSubProtocol(const AChosen: string): Boolean;
begin
  if (Trim(AChosen) = '') then
  begin
    Exit(True);
  end;

  for var LOffered in FSubProtocols do
  begin
    if SameText(Trim(LOffered), Trim(AChosen)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TWebSocket.Open: IWebSocket;
var
  LWebSocket: IWebSocket;
  LSecWebSocketKey, LSecWebSocketAccept: string;
  LPmd, LPmdNoContext: Boolean;
  LPmdBits: Integer;
begin
  LWebSocket := Self;
  Result := LWebSocket;

  _Lock;
  try
    if (FStatus in [wsConnecting, wsConnected]) then Exit;
    FStatus := wsConnecting;
    // 다시 열 때 지난 연결의 닫힘 결과를 남기지 않는다
    FCloseCode := 0;
    FCloseReason := '';
  finally
    _Unlock;
  end;

  LSecWebSocketKey := TWebSocketParser.NewSecWebSocketKey;
  LSecWebSocketAccept := TWebSocketParser.MakeSecWebSocketAccept(LSecWebSocketKey);

  // WebSocket 핸드셰이크 요청을 보낸다
  FMgr.DoRequest('GET', FUrl, nil,
    nil, 0, nil,
    procedure(const ARequest: IHttpClientRequest)
    begin
      {
        GET /websocket-endpoint HTTP/1.1
        Host: example.com
        Upgrade: websocket
        Connection: Upgrade
        Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==
        Sec-WebSocket-Version: 13
      }
      ARequest.Header[HEADER_UPGRADE] := WEBSOCKET;
      ARequest.Header[HEADER_CONNECTION] := HEADER_UPGRADE;
      ARequest.Header[HEADER_SEC_WEBSOCKET_KEY] := LSecWebSocketKey;
      ARequest.Header[HEADER_SEC_WEBSOCKET_VERSION] := WEBSOCKET_VERSION;

      // 요청할 서브프로토콜 목록을 콤마로 연결해 전송한다
      if (Length(FSubProtocols) > 0) then
        ARequest.Header[HEADER_SEC_WEBSOCKET_PROTOCOL] := string.Join(', ', FSubProtocols);

      // permessage-deflate 압축을 제안한다. client_max_window_bits 는 서버가 송신 윈도를 줄여도 된다는 표시다.
      if FRequestPmd then
        ARequest.Header[HEADER_SEC_WEBSOCKET_EXTENSIONS] := 'permessage-deflate; client_max_window_bits';

      _OnOpenRequest(ARequest);
    end,
    procedure(const AResponse: IHttpClientResponse)
    begin
      {
        HTTP/1.1 101 Switching Protocols
        Upgrade: websocket
        Connection: Upgrade
        Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=
      }
      try
        _OnOpenResponse(AResponse);
        // 연결 실패
        if (AResponse = nil) then
        begin
          _OnClose;
          Exit;
        end;

        // RFC 6455 §4.1: 101 이 아니면 업그레이드되지 않은 것이다. 검증에 실패한 연결은 HTTP 연결로
        // 다시 쓰이지 않게 닫는다(업그레이드 헤더를 보낸 연결이라 상태를 믿을 수 없다).
        if (AResponse.StatusCode <> 101)
          or (LSecWebSocketAccept <> AResponse.Header[HEADER_SEC_WEBSOCKET_ACCEPT])
          or not _IsOfferedSubProtocol(AResponse.Header[HEADER_SEC_WEBSOCKET_PROTOCOL]) then
        begin
          if (AResponse.Connection <> nil) then
          begin
            AResponse.Connection.Close;
          end;
          _OnClose;
          Exit;
        end;

        // RFC 7692 §5: 받아들일 수 없는 확장 응답이면 연결을 실패시킨다.
        if not _AcceptDeflate(AResponse.Header[HEADER_SEC_WEBSOCKET_EXTENSIONS], LPmd, LPmdBits, LPmdNoContext) then
        begin
          AResponse.Connection.Close;
          _OnClose;
          Exit;
        end;

        // 핸드셰이크 성공
        FConnection := AResponse.Connection as TWebSocketClientConnection;
        FConnection.FWebSocket := Self;
        FConnection.FIsWebSocket := True;

        // 서버가 선택한 서브프로토콜 저장 + 연결 한도 적용 (A2/A8)
        FSubProtocol := AResponse.Header[HEADER_SEC_WEBSOCKET_PROTOCOL];
        FConnection.FWsParser.MaxMessageSize := FMaxMessageSize;
        FConnection.FWsParser.FragmentTimeoutMs := FFragmentTimeoutMs;

        // 서버가 permessage-deflate 를 수락했으면 응답 매개변수대로 압축을 활성화한다
        if LPmd then
          FConnection.FWsParser.EnablePerMessageDeflate(LPmdBits, LPmdNoContext);

        _OnOpen;
      finally
        LWebSocket := nil;
      end;
    end);
end;

procedure TWebSocket.Ping;
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsPing;
end;

procedure TWebSocket.Send(const AData: Pointer; const ACount: NativeInt;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  // 인터페이스로 캡처해 수명을 고정한 뒤, Pointer 오버로드는 구상 클래스로 호출한다 (S-18)
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    (LConnection as TWebSocketClientConnection).WsSend(AData, ACount, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData; const ACount: NativeInt;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, ACount, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: TBytes; const AOffset,
  ACount: NativeInt; const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, AOffset, ACount, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: TBytes;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: string;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: TWsClientChunkDataFunc;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: TStream; const AOffset,
  ACount: Int64; const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, AOffset, ACount, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.Send(const AData: TStream;
  const ACallback: TWsClientCallback);
var
  LConnection: IWebSocketClientConnection;
begin
  LConnection := _CaptureConnection;
  if (LConnection <> nil) then
    LConnection.WsSend(AData, ACallback)
  else if Assigned(ACallback) then
    ACallback(False);
end;

procedure TWebSocket.SetMaskingKey(const AValue: Cardinal);
begin
  FMaskingKey := AValue;
end;

function TWebSocket._CaptureConnection: IWebSocketClientConnection;
begin
  // 락 안에서 FConnection 을 인터페이스 참조로 캡처한다.
  // 인터페이스 대입 시 _AddRef 가 호출되어 락 해제 후에도 수명이 보장된다 (S-18)
  _Lock;
  try
    if (FStatus = wsConnected) and (FConnection <> nil) then
      Result := FConnection
    else
      Result := nil;
  finally
    _Unlock;
  end;
end;

procedure TWebSocket._Lock;
begin
  FLock.Enter;
end;

function TWebSocket._AcceptDeflate(const AHeader: string; out AEnabled: Boolean; out ABits: Integer;
  out ANoContext: Boolean): Boolean;
const
  DEFAULT_BITS = 13;
begin
  AEnabled := False;
  ABits := DEFAULT_BITS;
  ANoContext := False;
  if not ContainsText(AHeader, 'permessage-deflate') then
  begin
    Exit(True);
  end;

  var LItems := TWebSocketParser.ParseDeflateOffers(AHeader, False);
  if not FRequestPmd or TWebSocketParser.HasInvalidDeflateItem(AHeader) or (Length(LItems) <> 1) then
  begin
    Exit(False);
  end;

  // 주의: zlib 의 raw deflate 는 윈도 8 을 만들지 못한다 — 서버가 8 을 요구하면 연결할 수 없다.
  if (LItems[0].ClientMaxWindowBits = 8) then
  begin
    Exit(False);
  end;
  if (LItems[0].ClientMaxWindowBits > 0) then
  begin
    ABits := Min(ABits, LItems[0].ClientMaxWindowBits);
  end;
  ANoContext := LItems[0].ClientNoContextTakeover;
  AEnabled := True;
  Result := True;
end;

procedure TWebSocket._OnClose;
var
  LOnCloseEvents: TArray<TWsClientOnClose>;
  LOnCloseEvent: TWsClientOnClose;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    FStatus := wsDisconnected;
    LOnCloseEvents := FOnCloseEvents;

    // RFC 6455 §7.1.5: 닫기 프레임을 받지 못하고 끊겼으면 상태 코드는 1006(비정상 종료)이다
    if (FCloseCode = 0) then
    begin
      FCloseCode := WS_CLOSE_ABNORMAL;
      FCloseReason := '';
    end;

    if (FConnection <> nil) then
    begin
      FConnection.FWebSocket := nil;
      FConnection := nil;
    end;
  finally
    _Unlock;
  end;

  for LOnCloseEvent in LOnCloseEvents do
    if Assigned(LOnCloseEvent) then
      LOnCloseEvent();
end;

procedure TWebSocket._OnMessage(const AMessageType: TWsMessageType;
  const AMessageData: TBytes);
var
  LOnMessageEvents: TArray<TWsOnMessage>;
  LOnMessageEvent: TWsOnMessage;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    LOnMessageEvents := FOnMessageEvents;
  finally
    _Unlock;
  end;

  for LOnMessageEvent in LOnMessageEvents do
    if Assigned(LOnMessageEvent) then
      LOnMessageEvent(AMessageType, AMessageData);
end;

procedure TWebSocket._OnOpenRequest(const ARequest: IHttpClientRequest);
var
  LOnOpenRequestEvents: TArray<TWsClientOnOpenRequest>;
  LOnOpenRequestEvent: TWsClientOnOpenRequest;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    LOnOpenRequestEvents := FOnOpenRequestEvents;
  finally
    _Unlock;
  end;

  for LOnOpenRequestEvent in LOnOpenRequestEvents do
    if Assigned(LOnOpenRequestEvent) then
      LOnOpenRequestEvent(ARequest);
end;

procedure TWebSocket._OnOpenResponse(const AResponse: IHttpClientResponse);
var
  LOnOpenResponseEvents: TArray<TWsClientOnOpenResponse>;
  LOnOpenResponseEvent: TWsClientOnOpenResponse;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    LOnOpenResponseEvents := FOnOpenResponseEvents;
  finally
    _Unlock;
  end;

  for LOnOpenResponseEvent in LOnOpenResponseEvents do
    if Assigned(LOnOpenResponseEvent) then
      LOnOpenResponseEvent(AResponse);
end;

procedure TWebSocket._OnOpen;
var
  LOnOpenEvents: TArray<TWsClientOnOpen>;
  LOnOpenEvent: TWsClientOnOpen;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    FStatus := wsConnected;
    LOnOpenEvents := FOnOpenEvents;
  finally
    _Unlock;
  end;

  for LOnOpenEvent in LOnOpenEvents do
    if Assigned(LOnOpenEvent) then
      LOnOpenEvent();
end;

procedure TWebSocket._OnPing;
var
  LOnPingEvents: TArray<TWsClientOnPing>;
  LOnPingEvent: TWsClientOnClose;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    LOnPingEvents := FOnPingEvents;
  finally
    _Unlock;
  end;

  for LOnPingEvent in LOnPingEvents do
    if Assigned(LOnPingEvent) then
      LOnPingEvent();
end;

procedure TWebSocket._OnPong;
var
  LOnPongEvents: TArray<TWsClientOnPing>;
  LOnPongEvent: TWsClientOnClose;
begin
  if (GetStatus = wsShutdown) then Exit;

  _Lock;
  try
    LOnPongEvents := FOnPongEvents;
  finally
    _Unlock;
  end;

  for LOnPongEvent in LOnPongEvents do
    if Assigned(LOnPongEvent) then
      LOnPongEvent();
end;

procedure TWebSocket._Unlock;
begin
  FLock.Leave;
end;

{ TWebSocketMgr }

procedure TWebSocketMgr.CancelAll;
var
  LWsCli: IHttpClientSocket;
begin
  inherited CancelAll;

  for LWsCli in FWsCliArr do
    LWsCli.CloseAll;
end;

constructor TWebSocketMgr.Create(const AIoThreads: Integer);
begin
  FIoThreads := AIoThreads;
  FWsCliArr := [];

  inherited Create(AIoThreads, ctNone);
end;

function TWebSocketMgr.CreateHttpCli(
  const AProtocol: string): IHttpClientSocket;
begin
  if SameText(AProtocol, WS) then
  begin
    if (FWsCli = nil) then
    begin
      FWsCli := TWebSocketClient.Create(Self, FIoThreads, -1, False, False, ctNone);
      FWsCliArr := FWsCliArr + [FWsCli];
    end;

    Result := FWsCli;
  end else
  if SameText(AProtocol, WSS) then
  begin
    if (FWssCli = nil) then
    begin
      FWssCli := TWebSocketClient.Create(Self, FIoThreads, -1, True, False, ctNone);
      FWsCliArr := FWsCliArr + [FWssCli];
    end;

    Result := FWssCli;
  end else
    Result := inherited CreateHttpCli(AProtocol);
end;

function TWebSocketMgr.CreateWebSocket(
  const AUrl: string): IWebSocket;
var
  LWebSocket: TWebSocket;
begin
  LWebSocket := TWebSocket.Create(Self, AUrl);

  Result := LWebSocket;
end;

destructor TWebSocketMgr.Destroy;
begin
  if (FWsCli <> nil) then
    FWsCli.StopLoop;

  if (FWssCli <> nil) then
    FWssCli.StopLoop;

  inherited;
end;

class function TWebSocketMgr.GetDefault: IWebSocketMgr;
var
  LDefault: IWebSocketMgr;
begin
  if (FDefault = nil) then
  begin
    LDefault := TWebSocketMgr.Create;
    if AtomicCmpExchange(Pointer(FDefault), Pointer(LDefault), nil) <> nil then
      LDefault := nil
    else
      FDefault._AddRef;
  end;
  Result := FDefault;
end;

end.
