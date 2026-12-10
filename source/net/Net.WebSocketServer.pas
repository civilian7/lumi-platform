{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.WebSocketServer;

interface

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,

  Net.SocketAPI,
  Net.Socket.Base,
  Net.SslSocket.Base,
  Net.Acl,
  Net.Server,
  Net.HttpServer.Base,
  Net.HttpUtils,
  Net.WebSocketParser,

  System.SyncObjsExt,
  System.TimerQueue,
  System.Utils;

type
  IWebSocketConnection = interface;

  {$REGION 'Documentation'}
  /// <summary>
  ///   데이터 전송 콜백
  /// </summary>
  {$ENDREGION}
  TWsServerCallback = reference to procedure(const AWsConnection: IWebSocketConnection; const ASuccess: Boolean);

  {$REGION 'Documentation'}
  /// <summary>
  ///   블록 데이터를 제공하는 익명 함수
  /// </summary>
  {$ENDREGION}
  TWsServerChunkDataFunc = reference to function(const AData: PPointer; const ACount: PNativeInt): Boolean;

  {$REGION 'Documentation'}
  /// <summary>
  ///   메시지 데이터 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsServerOnMessage = reference to procedure(const AConnection: IWebSocketConnection;
    const ARequestType: TWsMessageType; const ARequestData: TBytes);

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 연결됨 이벤트
  /// </summary>
  {$ENDREGION}
  TWsServerOnOpen = reference to procedure(const AConnection: IWebSocketConnection);

  {$REGION 'Documentation'}
  /// <summary>
  ///   WebSocket 닫힘 이벤트
  /// </summary>
  {$ENDREGION}
  TWsServerOnClose = TWsServerOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   "Ping" 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsServerOnPing = TWsServerOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   "Pong" 수신 이벤트
  /// </summary>
  {$ENDREGION}
  TWsServerOnPong = TWsServerOnOpen;

  {$REGION 'Documentation'}
  /// <summary>
  ///   업그레이드 요청을 받아들일지 101 을 보내기 전에 정한다.
  /// </summary>
  /// <param name="ARequest">업그레이드 요청(헤더·쿠키·경로).</param>
  /// <param name="AAccept">False 로 두면 업그레이드하지 않고 AStatusCode 로 응답한다. 들어올 때 True.</param>
  /// <param name="AStatusCode">거절할 때 보낼 상태 코드. 들어올 때 403.</param>
  {$ENDREGION}
  TWsServerOnHandshake = reference to procedure(const ARequest: IHttpRequest;
    var AAccept: Boolean; var AStatusCode: Integer);

  /// <summary>
  ///   WebSocket 연결 인터페이스
  /// </summary>
  IWebSocketConnection = interface(IHttpConnection)
  ['{15AAA55B-1671-43A1-A9CF-D3EF08D377A6}']
    /// <summary>
    ///   WebSocket 여부
    /// </summary>
    function IsWebSocket: Boolean;

    /// <summary>
    ///   닫기 핸드셰이크 전송(상태 코드 1000, 사유 없음)
    /// </summary>
    procedure WsClose; overload;

    /// <summary>
    ///   상태 코드/사유를 지정하여 닫기 핸드셰이크 전송
    /// </summary>
    /// <param name="ACode">RFC 6455 닫기 상태 코드(예: WS_CLOSE_NORMAL)</param>
    /// <param name="AReason">선택적 사유 텍스트(UTF-8)</param>
    procedure WsClose(const ACode: Word; const AReason: string = ''); overload;

    /// <summary>
    ///   피어로부터 수신한 CLOSE 의 상태 코드(없으면 1005)
    /// </summary>
    function CloseCode: Word;

    /// <summary>
    ///   피어로부터 수신한 CLOSE 의 사유 텍스트
    /// </summary>
    function CloseReason: string;

    /// <summary>
    ///   핸드셰이크에서 선택된 서브프로토콜(없으면 빈 문자열)
    /// </summary>
    function SubProtocol: string;

    /// <summary>
    ///   핸드셰이크 시점의 요청 경로(업그레이드된 URL path). HTTP Request 가 해제된
    ///   닫힘(OnClose) 이후에도 유효하다. WS 엔드포인트 경로 매칭에 사용.
    /// </summary>
    function Path: string;

    /// <summary>
    ///   아직 소켓으로 빠져나가지 않은 송신 대기 바이트 수(브라우저의 bufferedAmount 에 해당)
    /// </summary>
    function PendingSendBytes: Int64;

    /// <summary>
    ///   Ping 패킷 전송
    /// </summary>
    procedure WsPing;

    {$REGION 'Documentation'}
    /// <remarks>
    ///   송신 동시성: 모든 WsSend 는 연결별 송신 큐로 메시지 단위 직렬화된다.
    ///   따라서 한 연결에 대해 여러 스레드에서 동시에 WsSend 를 호출해도 안전하며,
    ///   호출 순서대로 전송되고, 분할(스트림/청크) 메시지 사이로 다른 메시지가 끼어들지 않는다.
    ///   (RFC 6455 §5.4 프레임 인터리브 방지)
    /// </remarks>
    {$ENDREGION}

    /// <summary>
    ///   타입 없는 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   타입 없는 데이터
    /// </param>
    /// <param name="ACount">
    ///   데이터 크기
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    procedure WsSend(const AData; const ACount: NativeInt; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   바이트 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   바이트 데이터
    /// </param>
    /// <param name="AOffset">
    ///   오프셋
    /// </param>
    /// <param name="ACount">
    ///   데이터 크기
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    procedure WsSend(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   바이트 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   바이트 데이터
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    procedure WsSend(const AData: TBytes; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   문자열 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   문자열 데이터
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    procedure WsSend(const AData: string; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   조각화된 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   조각화된 데이터 소스
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    /// <remarks>
    ///   콜백 함수 설명:
    ///   <list type="bullet">
    ///     <item>
    ///       첫 번째 매개변수: 전송할 데이터 포인터
    ///     </item>
    ///     <item>
    ///       두 번째 매개변수: 전송할 데이터 길이
    ///     </item>
    ///     <item>
    ///       반환값: 데이터 유효 여부
    ///     </item>
    ///     <item>
    ///       전송할 데이터 포인터가 nil이거나 길이가 0 이하이거나 반환값이 false이면, 더 이상 전송할 데이터가 없음을 의미한다
    ///     </item>
    ///   </list>
    /// </remarks>
    procedure WsSend(const AData: TWsServerChunkDataFunc; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   스트림 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   스트림 데이터
    /// </param>
    /// <param name="AOffset">
    ///   오프셋
    /// </param>
    /// <param name="ACount">
    ///   데이터 크기
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    /// <remarks>
    ///   전송 과정 동안 스트림 객체의 유효성을 보장해야 한다. 스트림 객체를 해제하려면 콜백 함수 안에서 수행할 수 있다
    /// </remarks>
    procedure WsSend(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>
    ///   스트림 데이터 전송
    /// </summary>
    /// <param name="AData">
    ///   스트림 데이터
    /// </param>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    /// <remarks>
    ///   전송 과정 동안 스트림 객체의 유효성을 보장해야 한다. 스트림 객체를 해제하려면 콜백 함수 안에서 수행할 수 있다
    /// </remarks>
    procedure WsSend(const AData: TStream; const ACallback: TWsServerCallback = nil); overload;
  end;

  /// <summary>
  ///   크로스 플랫폼 WebSocket 서버
  /// </summary>
  /// <remarks>
  ///   라우팅/세션 없는 린 코어(IHttpServerCore)를 상속한다. 비-핸드셰이크
  ///   HTTP 요청은 OnRequest 이벤트로 처리하며, 라우팅이 필요하면 THttpServer
  ///   기반으로 별도 구성한다.
  /// </remarks>
  IWebSocketServer = interface(IHttpServerCore)
  ['{FF008E22-9938-4DC4-9421-083DA9EFFCDC}']
    // 소켓/SSL 서버 표면(IHttpServerCore 는 소켓-프리 유지를 위해 IServer 를 상속하지 않으므로,
    //   풀 서버 인터페이스에서 데모/사용자 코드 호환을 위해 다시 노출한다. 구상 TWebSocketServer 가
    //   TServer/TSslSocket 에서 상속받아 충족한다)
    /// <summary>SSL(TLS) 사용 여부</summary>
    function  GetSsl: Boolean;
    /// <summary>메모리 버퍼로 인증서를 설정한다</summary>
    procedure SetCertificate(const ACertBuf: Pointer; const ACertBufSize: Integer); overload;
    /// <summary>문자열로 인증서를 설정한다</summary>
    procedure SetCertificate(const ACertStr: string); overload;
    /// <summary>인증서 파일 경로로 인증서를 설정한다</summary>
    procedure SetCertificateFile(const ACertFile: string);
    /// <summary>메모리 버퍼로 개인 키를 설정한다</summary>
    procedure SetPrivateKey(const APKeyBuf: Pointer; const APKeyBufSize: Integer); overload;
    /// <summary>문자열로 개인 키를 설정한다</summary>
    procedure SetPrivateKey(const APKeyStr: string); overload;
    /// <summary>개인 키 파일 경로로 개인 키를 설정한다</summary>
    procedure SetPrivateKeyFile(const APKeyFile: string);
    /// <summary>리스닝 주소</summary>
    function  GetAddr: string;
    /// <summary>리스닝 주소를 설정한다. 이미 리스닝 중이면 다음 Start 부터 적용된다</summary>
    procedure SetAddr(const Value: string);
    /// <summary>리스닝 포트. 0 으로 시작하면 Start 후 실제 할당된 포트를 돌려준다</summary>
    function  GetPort: Word;
    /// <summary>리스닝 포트를 설정한다. 다음 Start 부터 적용된다</summary>
    procedure SetPort(const Value: Word);
    /// <summary>리스닝 활성 여부</summary>
    function  GetActive: Boolean;
    /// <summary>True 면 Start, False 면 Stop 을 호출한다</summary>
    procedure SetActive(const Value: Boolean);
    /// <summary>하트비트 옵션(Enabled, Interval, Timeout)을 반환한다</summary>
    function  GetHeartbeat: THeartbeatOptions;
    /// <summary>접속 허용 목록(ACL)을 반환한다</summary>
    function  GetAcl: TIpAcl;
    /// <summary>연결 시간 초과 이벤트를 반환한다</summary>
    function  GetOnConnectionTimeout: TConnTimeoutEvent;
    /// <summary>연결 시간 초과 이벤트를 설정한다</summary>
    procedure SetOnConnectionTimeout(const AValue: TConnTimeoutEvent);
    /// <summary>연결 거부 이벤트를 반환한다</summary>
    function  GetOnConnectionRejected: TConnRejectedEvent;
    /// <summary>ACL 에 의해 연결이 거부될 때 호출되는 이벤트를 설정한다</summary>
    procedure SetOnConnectionRejected(const AValue: TConnRejectedEvent);
    /// <summary>주소와 포트만 설정하고 자신을 반환한다. 리스닝은 시작하지 않으므로 Start 를 호출해야 한다</summary>
    function  Listen(const AAddr: string; const APort: Word): IServer; overload;
    /// <summary>리스닝을 시작한다. 이미 시작된 상태면 기존 리스너를 콜백에 알리기만 한다</summary>
    procedure Start(const ACallback: TListenCallback = nil);
    /// <summary>모든 연결을 닫고 리스닝과 이벤트 루프를 중지한다</summary>
    procedure Stop;

    /// <summary>SSL(TLS) 사용 여부</summary>
    property Ssl: Boolean read GetSsl;
    /// <summary>리스닝 주소</summary>
    property Addr: string read GetAddr write SetAddr;
    /// <summary>리스닝 포트</summary>
    property Port: Word read GetPort write SetPort;
    /// <summary>리스닝 활성 여부. 설정하면 Start 또는 Stop 을 호출한다</summary>
    property Active: Boolean read GetActive write SetActive;
    /// <summary>하트비트 옵션</summary>
    property Heartbeat: THeartbeatOptions read GetHeartbeat;
    /// <summary>접속 허용 목록. 사용 설정 시 수락된 연결의 주소를 검사하고, 허용되지 않으면 조용히 닫는다</summary>
    property Acl: TIpAcl read GetAcl;
    /// <summary>연결 시간 초과 이벤트</summary>
    property OnConnectionTimeout: TConnTimeoutEvent read GetOnConnectionTimeout write SetOnConnectionTimeout;
    /// <summary>ACL 에 의해 연결이 거부될 때 호출되는 이벤트</summary>
    property OnConnectionRejected: TConnRejectedEvent read GetOnConnectionRejected write SetOnConnectionRejected;

    /// <summary>(사용 중단) 마스킹 키 값을 반환한다</summary>
    function GetMaskingKey: Cardinal;
    /// <summary>최대 메시지 크기를 반환한다</summary>
    function GetMaxMessageSize: NativeInt;
    /// <summary>지원 서브프로토콜 목록을 반환한다</summary>
    function GetSubProtocols: TArray<string>;
    /// <summary>permessage-deflate 협상 허용 여부를 반환한다</summary>
    function GetPerMessageDeflate: Boolean;

    /// <summary>(사용 중단) 마스킹 키 값을 저장한다. 송신에는 쓰이지 않는다</summary>
    procedure SetMaskingKey(const AValue: Cardinal);
    /// <summary>최대 메시지 크기를 설정한다. 다음 핸드셰이크부터 연결에 적용된다</summary>
    procedure SetMaxMessageSize(const AValue: NativeInt);
    /// <summary>분할 메시지 시한(ms)을 반환한다</summary>
    function GetFragmentTimeoutMs: Cardinal;
    /// <summary>분할 메시지 시한(ms)을 설정한다. 다음 핸드셰이크부터 연결에 적용된다</summary>
    procedure SetFragmentTimeoutMs(const AValue: Cardinal);
    /// <summary>지원 서브프로토콜 목록을 설정한다</summary>
    procedure SetSubProtocols(const AValue: TArray<string>);
    /// <summary>permessage-deflate 협상 허용 여부를 설정한다</summary>
    procedure SetPerMessageDeflate(const AValue: Boolean);
    /// <summary>업그레이드를 허용할 Origin 목록을 반환한다</summary>
    function GetAllowedOrigins: TArray<string>;
    /// <summary>업그레이드를 허용할 Origin 목록을 설정한다</summary>
    procedure SetAllowedOrigins(const AValue: TArray<string>);
    // 하트비트(Heartbeat) 설정은 구상 서버(TWebSocketServer→TServer)에서 제공

    /// <summary>
    ///   업그레이드 요청을 101 을 보내기 전에 검사한다. 하나라도 거절하면 업그레이드하지 않는다.
    /// </summary>
    /// <remarks>
    ///   인증(쿠키·토큰)·경로별 허용은 여기서 한다. OnOpen 은 이미 101 을 보낸 뒤라 거절할 수 없다.
    /// </remarks>
    function OnHandshake(const ACallback: TWsServerOnHandshake): IWebSocketServer;

    /// <summary>
    ///   WebSocket 연결이 수립될 때 트리거된다
    /// </summary>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    function OnOpen(const ACallback: TWsServerOnOpen): IWebSocketServer;

    /// <summary>
    ///   WebSocket 메시지를 수신했을 때 트리거된다
    /// </summary>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    function OnMessage(const ACallback: TWsServerOnMessage): IWebSocketServer;

    /// <summary>
    ///   WebSocket 연결이 닫힐 때 트리거된다
    /// </summary>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    function OnClose(const ACallback: TWsServerOnClose): IWebSocketServer;

    /// <summary>
    ///   Ping 패킷을 수신했을 때 트리거된다
    /// </summary>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    function OnPing(const ACallback: TWsServerOnPing): IWebSocketServer;

    /// <summary>
    ///   Pong 패킷을 수신했을 때 트리거된다
    /// </summary>
    /// <param name="ACallback">
    ///   콜백 함수
    /// </param>
    function OnPong(const ACallback: TWsServerOnPong): IWebSocketServer;

    {$REGION 'Documentation'}
    /// <summary>
    ///   (사용 중단) 마스킹 키. 값을 저장만 하고 <b>송신에는 쓰지 않는다</b>.
    /// </summary>
    /// <remarks>
    ///   주의: RFC 6455 §5.1 — 서버가 보내는 프레임은 <b>절대 마스킹하지 않는다</b>. 마스킹된 서버
    ///   프레임을 받은 클라이언트는 연결을 끊어야 하므로(브라우저가 실제로 끊는다), 이
    ///   값으로 마스킹하면 상호운용이 깨진다. 기존 코드가 컴파일되도록 프로퍼티만 남겨 두었다.
    /// </remarks>
    {$ENDREGION}
    property MaskingKey: Cardinal read GetMaskingKey write SetMaskingKey;

    /// <summary>
    ///   단일 프레임/재조립 메시지 최대 허용 크기 (기본 16MB). 핸드셰이크 시 연결에 적용된다
    /// </summary>
    property MaxMessageSize: NativeInt read GetMaxMessageSize write SetMaxMessageSize;
    /// <summary>
    ///   분할 메시지 하나를 첫 조각부터 FIN 조각까지 받는 상한(ms). 넘기면 1008(정책 위반)로 닫는다.
    ///   0 이면 끈다. 기본 60000. 핸드셰이크 시 연결에 적용된다.
    /// </summary>
    /// <remarks>주의: 조각을 보내다 멈춘 상대는 하트비트로 잡히지 않는다 — PONG 은 조각 사이에도 오기 때문이다.
    ///   큰 메시지를 느린 회선으로 조각내 보내는 상대가 있으면 늘린다.</remarks>
    property FragmentTimeoutMs: Cardinal read GetFragmentTimeoutMs write SetFragmentTimeoutMs;

    /// <summary>
    ///   서버가 지원하는 서브프로토콜 목록(선호 순서). 클라이언트 요청과 매칭되면 응답에 echo 된다
    /// </summary>
    property SubProtocols: TArray<string> read GetSubProtocols write SetSubProtocols;
    // 하트비트는 베이스 Heartbeat 프로퍼티(Enabled/Interval/Timeout) 사용

    /// <summary>
    ///   permessage-deflate(RFC 7692) 압축 협상 허용 여부 (기본 False).
    ///   주의: 런타임 검증이 필요한 실험적 기능. 클라이언트가 요청하고 이 값이 True 일 때만 협상된다
    /// </summary>
    property PerMessageDeflate: Boolean read GetPerMessageDeflate write SetPerMessageDeflate;

    /// <summary>
    ///   업그레이드를 허용할 Origin 값들(예: 'https://app.example.com'). 대소문자를 가리지 않고 통째로 비교한다.
    ///   Origin 헤더가 없는 요청(브라우저가 아닌 클라이언트)은 이 목록과 관계없이 받는다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>비어 있으면 모든 Origin 을 받는다</b>(기존 동작). 브라우저는 다른 사이트의 페이지에서도
    ///   쿠키를 실어 WebSocket 을 연다(CSWSH, Cross-Site WebSocket Hijacking) — 쿠키·세션으로 인증하는
    ///   서버는 반드시 자기 Origin 을 넣거나 OnHandshake 에서 검사한다. 목록에 없으면 403 으로 거절한다.
    /// </remarks>
    property AllowedOrigins: TArray<string> read GetAllowedOrigins write SetAllowedOrigins;
  end;

  /// <summary>서버가 수락한 WebSocket 연결. 업그레이드 이후의 프레임 파싱, 송신 큐, 닫힘 처리를 담당한다</summary>
  TWebSocketConnection = class(THttpConnection, IWebSocketConnection)
  private type
    TWsFrameParseState = (wsHeader, wsBody, wsDone);
  private
    FIsWebSocket: Boolean;
    FWsParser: TWebSocketParser;
    FWsCloseInitiated: Integer;  // WsClose/_RespondClose 호출 시점(중복 방지). 큐에 close 잡 적재
    FWsSendClose: Integer;       // 실제 CLOSE 프레임 송신 시점(_WsSend A6 게이트). 이후 데이터 차단
    FWsCloseCode: Word;
    FWsCloseReason: string;
    FSubProtocol: string;
    FPath: string;              // 핸드셰이크 요청 경로(닫힘 후에도 유효, 엔드포인트 매칭용)
    FPendingSendBytes: Int64;   // 아직 소켓으로 빠져나가지 않은 송신 바이트 수
    FQueuedSendBytes: Int64;    // 송신 큐에서 차례를 기다리는 메시지 바이트 수(보내기 시작하면 위쪽으로 넘어간다)
    // 하트비트 상태(FHeartbeatAwaiting/FHeartbeatTick)는 베이스 TConnectionBase 로 이동

    // 연결별 송신 직렬화 큐(자기완결, 락은 내부 캡슐화). 모든 WsSend 를 메시지 단위 잡으로
    // 직렬화하여 동시 송신 순서 보장 + 분할 메시지 인터리브(RFC §5.4) 방지 +
    // deflate 컨텍스트 직렬화를 달성한다 (#1/#3/B).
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

    {$region '내부 전송 메서드'}
    procedure _WsSend(AOpCode: Byte; AFin: Boolean; AData: Pointer; ACount: NativeInt;
      ACallback: TWsServerCallback = nil; ARsv1: Boolean = False); overload;

    procedure _WsSend(AOpCode: Byte; AFin: Boolean; const AData: TBytes; AOffset, ACount: NativeInt;
      ACallback: TWsServerCallback = nil; ARsv1: Boolean = False); overload;

    procedure _WsSend(AOpCode: Byte; AFin: Boolean; const AData: TBytes;
      ACallback: TWsServerCallback = nil); overload;

    // 단일 메시지 실행기(잡 안에서만 호출). permessage-deflate 협상 시 압축 후 RSV1 설정.
    // 큐가 단일 실행을 보장하므로 락 불필요.
    procedure _WsSendWhole(AOpCode: Byte; const AData: TBytes; ACallback: TWsServerCallback = nil);
    /// <summary>메시지 하나를 송신 큐에 넣는다. 밀린 양이 <c>MaxPendingBytes</c> 를 넘으면 넣지 않고 정책대로 처리한다.</summary>
    procedure _EnqueueWhole(AOpCode: Byte; const ABytes: TBytes; const ACallback: TWsServerCallback);
    // 분할 메시지 실행기(잡 안에서만 호출)
    procedure _DoSendChunk(const AData: TWsServerChunkDataFunc; const ACallback: TWsServerCallback);
    {$endregion}

    procedure _RespondPong(const AData: TBytes);
    // 밀린 PONG 의 맨 앞 본문을 덜어 낸다(없으면 nil).
    procedure _TakePong(out AData: TBytes);
    procedure _RespondClose;
    // CLOSE 프레임을 송신 큐에 적재(앞선 데이터 flush 후 전송). WsClose/_RespondClose 공용
    procedure _EnqueueCloseFrame(const ACode: Word; const AReason: string);
    // 수신 프레임이 규약을 어겼다 — 사유 코드로 CLOSE 를 보내고 닫는다(RFC 6455 §7.1.7).
    procedure _FailConnection(const ACode: Word);
    // 닫기를 시작한 때부터 WS_CLOSE_WAIT_MS 뒤 연결을 끊는다. 송신 큐가 막혀 CLOSE 가 못 나가도 끊긴다.
    procedure _StartCloseWait;
    procedure _CancelCloseWait;
  protected
    procedure ParseRecvData(var ABuf: Pointer; var ALen: Integer); override;
    function IdleSweepable: Boolean; override;
    procedure ReleaseRequest; override;

    // WS 업그레이드 후 보류해 둔 HTTP Request/Response 의 상호 순환 참조를 끊는다.
    // 이 순환(Conn.FRequest <-> Request.FConnection)이 남아 있으면 연결이 refcount 0 에
    // 도달하지 못해 소멸자가 호출되지 않는다(누수). 세션 종료(disconnect) 시점에 호출한다.
    procedure ReleaseHttpCycle;
  public
    constructor Create(const AOwner: TSocketBase; const AClientSocket: TSocket;
      const AConnectType: TConnectType; const AConnectCb: TConnectionCallback); override;
    destructor Destroy; override;

    /// <summary>핸드셰이크가 완료되어 WebSocket 으로 전환되었는지 여부</summary>
    function IsWebSocket: Boolean;
    /// <summary>피어로부터 수신한 CLOSE 의 상태 코드(없으면 1005)</summary>
    function CloseCode: Word;
    /// <summary>피어로부터 수신한 CLOSE 의 사유 텍스트</summary>
    function CloseReason: string;
    /// <summary>핸드셰이크에서 선택된 서브프로토콜(없으면 빈 문자열)</summary>
    function SubProtocol: string;
    /// <summary>핸드셰이크 시점의 요청 경로. 연결이 닫힌 뒤에도 유효하다</summary>
    function Path: string;
    /// <summary>소켓으로 빠져나가지 않은 송신 대기 바이트 수</summary>
    function PendingSendBytes: Int64;
    /// <summary>정상 종료(상태 코드 1000, 사유 없음)로 닫기 핸드셰이크를 보낸다</summary>
    procedure WsClose; overload;
    /// <summary>지정한 상태 코드와 사유로 닫기 핸드셰이크를 보낸다. 두 번째 호출부터는 무시된다</summary>
    procedure WsClose(const ACode: Word; const AReason: string = ''); overload;
    /// <summary>Ping 프레임을 보낸다</summary>
    procedure WsPing;

    /// <summary>포인터 데이터를 전송한다</summary>
    procedure WsSend(const AData: Pointer; const ACount: NativeInt; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>타입 없는 데이터를 전송한다</summary>
    procedure WsSend(const AData; const ACount: NativeInt; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>바이트 배열의 일부를 전송한다</summary>
    procedure WsSend(const AData: TBytes; const AOffset, ACount: NativeInt; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>바이트 배열을 전송한다</summary>
    procedure WsSend(const AData: TBytes; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>문자열을 전송한다</summary>
    procedure WsSend(const AData: string; const ACallback: TWsServerCallback = nil); overload;

    /// <summary>조각화된 데이터를 전송한다. 데이터 함수가 nil 포인터, 0 이하 길이 또는 false 를 반환하면 끝난 것으로 본다</summary>
    procedure WsSend(const AData: TWsServerChunkDataFunc; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>스트림의 일부를 전송한다. 주의: 전송이 끝나기 전에 스트림을 해제하면 안 된다. 해제는 콜백 안에서 한다</summary>
    procedure WsSend(const AData: TStream; const AOffset, ACount: Int64; const ACallback: TWsServerCallback = nil); overload;
    /// <summary>스트림 데이터를 전송한다. 주의: 전송이 끝나기 전에 스트림을 해제하면 안 된다. 해제는 콜백 안에서 한다</summary>
    procedure WsSend(const AData: TStream; const ACallback: TWsServerCallback = nil); overload;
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
  /// <summary>크로스 플랫폼 WebSocket 서버 구현. THttpServerBase 위에 핸드셰이크와 이벤트 디스패치를 얹는다</summary>
  TWebSocketServer = class(THttpServerBase, IWebSocketServer)
  private
    FMaskingKey: Cardinal;
    FMaxMessageSize: NativeInt;
    FFragmentTimeoutMs: Cardinal;
    FSubProtocols: TArray<string>;
    FPerMessageDeflate: Boolean;
    FAllowedOrigins: TArray<string>;

    // 이벤트 핸들러는 등록 시에만 새 배열로 교체(copy-on-write)하고,
    // 디스패치에서는 배열 참조만 O(1) 로 스냅샷하여 메시지마다의 ToArray 할당을 없앤다 (B5)
    FEventsLock: ILockable;
    FOnOpenEvents: TArray<TWsServerOnOpen>;
    FOnMessageEvents: TArray<TWsServerOnMessage>;
    FOnCloseEvents: TArray<TWsServerOnClose>;
    FOnPingEvents: TArray<TWsServerOnPing>;
    FOnPongEvents: TArray<TWsServerOnPong>;
    FOnHandshakeEvents: TArray<TWsServerOnHandshake>;

    procedure _WebSocketHandshake(const AConnection: IWebSocketConnection;
      const ACallback: TWsServerCallback);
    // 클라이언트 제안 가운데 받을 수 있는 첫 permessage-deflate 항목을 골라 압축을 켠다.
    class procedure _NegotiateDeflate(const AParser: TWebSocketParser; const AOffer: string); static;

    procedure _OnOpen(const AConnection: IWebSocketConnection);
    procedure _OnMessage(const AConnection: IWebSocketConnection;
      const ARequestType: TWsMessageType; const ARequestData: TBytes);
    procedure _OnClose(const AConnection: IWebSocketConnection);

    procedure _OnPing(const AConnection: IWebSocketConnection);
    procedure _OnPong(const AConnection: IWebSocketConnection);
    // OnHandshake 를 차례로 부른다. 하나라도 거절하면 False 와 그 상태 코드.
    function _OnHandshake(const ARequest: IHttpRequest; out AStatusCode: Integer): Boolean;
    // Origin 헤더가 AllowedOrigins 에 드는지(목록이 비었거나 헤더가 없으면 True).
    function _IsOriginAllowed(const AOrigin: string): Boolean;
    // 쉼표로 나뉜 헤더 값에 낱말 AToken 이 있는지(대소문자 무시).
    class function _HasToken(const AHeaderValue, AToken: string): Boolean; static;
  protected
    function GetMaskingKey: Cardinal;
    function GetMaxMessageSize: NativeInt;
    function GetSubProtocols: TArray<string>;
    function GetPerMessageDeflate: Boolean;

    procedure SetMaskingKey(const AValue: Cardinal);
    procedure SetMaxMessageSize(const AValue: NativeInt);
    procedure SetSubProtocols(const AValue: TArray<string>);
    procedure SetPerMessageDeflate(const AValue: Boolean);
    function GetFragmentTimeoutMs: Cardinal;
    procedure SetFragmentTimeoutMs(const AValue: Cardinal);
    function GetAllowedOrigins: TArray<string>;
    procedure SetAllowedOrigins(const AValue: TArray<string>);

    // 요청 헤더의 Sec-WebSocket-Protocol 과 서버 지원 목록을 매칭해 선택한다
    function _SelectSubProtocol(const ARequested: string): string;
  protected
    function CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket;
      const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection; override;
    procedure LogicDisconnected(const AConnection: IConnection); override;

    procedure DoOnRequest(const AConnection: IHttpConnection); override;
    // 베이스 하트비트 훅: WebSocket 연결에 ping 프레임 송신
    function DoHeartbeatPing(const AConnection: IConnection): Boolean; override;
  public
    constructor Create(const AIoThreads: Integer; const ASsl: Boolean); override;
    destructor Destroy; override;

    /// <summary>WebSocket 연결 수립 이벤트 핸들러를 등록한다. 여러 번 등록하면 모두 호출된다</summary>
    function OnOpen(const ACallback: TWsServerOnOpen): IWebSocketServer;
    /// <summary>WebSocket 메시지 수신 이벤트 핸들러를 등록한다. 여러 번 등록하면 모두 호출된다</summary>
    function OnMessage(const ACallback: TWsServerOnMessage): IWebSocketServer;
    /// <summary>WebSocket 연결 닫힘 이벤트 핸들러를 등록한다. 여러 번 등록하면 모두 호출된다</summary>
    function OnClose(const ACallback: TWsServerOnClose): IWebSocketServer;

    /// <summary>Ping 수신 이벤트 핸들러를 등록한다. 여러 번 등록하면 모두 호출된다</summary>
    function OnPing(const ACallback: TWsServerOnPing): IWebSocketServer;
    /// <summary>Pong 수신 이벤트 핸들러를 등록한다. 여러 번 등록하면 모두 호출된다</summary>
    function OnPong(const ACallback: TWsServerOnPong): IWebSocketServer;
    /// <summary>업그레이드 요청 검사 핸들러를 등록한다. 101 을 보내기 전에 불리며 거절할 수 있다</summary>
    function OnHandshake(const ACallback: TWsServerOnHandshake): IWebSocketServer;

    /// <summary>(사용 중단) 마스킹 키. 송신에는 쓰이지 않는다</summary>
    property MaskingKey: Cardinal read GetMaskingKey write SetMaskingKey;
    /// <summary>단일 프레임/재조립 메시지 최대 허용 크기(기본 16MB). 핸드셰이크 시 연결에 적용된다</summary>
    property MaxMessageSize: NativeInt read GetMaxMessageSize write SetMaxMessageSize;
    /// <summary>분할 메시지 하나를 받는 상한(ms). 0 이면 끈다. 기본 60000</summary>
    property FragmentTimeoutMs: Cardinal read GetFragmentTimeoutMs write SetFragmentTimeoutMs;
    /// <summary>서버가 지원하는 서브프로토콜 목록(선호 순서)</summary>
    property SubProtocols: TArray<string> read GetSubProtocols write SetSubProtocols;
    /// <summary>permessage-deflate(RFC 7692) 압축 협상 허용 여부(기본 False). 실험적 기능이다</summary>
    property PerMessageDeflate: Boolean read GetPerMessageDeflate write SetPerMessageDeflate;
    /// <summary>업그레이드를 허용할 Origin 목록. 주의: 비어 있으면 모든 Origin 을 받는다(CSWSH 주의 — 인터페이스 설명 참조)</summary>
    property AllowedOrigins: TArray<string> read GetAllowedOrigins write SetAllowedOrigins;
  end;

implementation

{ TWebSocketConnection }

constructor TWebSocketConnection.Create(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectCb: TConnectionCallback);
begin
  inherited Create(AOwner, AClientSocket, AConnectType, AConnectCb);

  FSendQueue := TWsSendQueue.Create;
  FCtlLock := TSafeObject.Create;
  FFragmentGuard := TWsFragmentGuard.Create;

  FWsParser := TWebSocketParser.Create(
    procedure(const AOpCode: Byte; const AData: TBytes)
    var
      LWsServer: TWebSocketServer;
      LConnection: IWebSocketConnection;
    begin
      LConnection := Self;
      LWsServer := Owner as TWebSocketServer;

      case AOpCode of
        WS_OP_CLOSE:
          begin
            // 닫기 프레임: 수신 본문의 코드/사유 적법성 검증(범위/UTF-8) (A1/#4).
            // 위반이면 프로토콜 오류로 보고 1002 로 닫는다
            if TWebSocketParser.ValidateClosePayload(AData, FWsCloseCode, FWsCloseReason) then
              _RespondClose
            else
            begin
              FWsCloseCode := WS_CLOSE_PROTOCOL_ERROR;
              FWsCloseReason := '';
              _RespondClose;
            end;
          end;

        WS_OP_PING:
          begin
            LWsServer._OnPing(LConnection);

            // ping 프레임을 수신한 후 즉시 pong 프레임을 회신한다
            // pong 프레임은 ping 프레임이 보낸 데이터를 그대로 반환해야 한다
            _RespondPong(AData);
          end;

        WS_OP_PONG:
          begin
            // pong 수신 -> heartbeat 대기 해제(베이스 상태)
            MarkHeartbeatPong;
            LWsServer._OnPong(LConnection);
          end;
      end;
    end,

    procedure(const AType: TWsMessageType; const AData: TBytes)
    var
      LWsServer: TWebSocketServer;
      LConnection: IWebSocketConnection;
    begin
      LConnection := Self;
      LWsServer := Owner as TWebSocketServer;
      LConnection.IncRequestCount;   // WS 데이터 메시지 수신 = 요청 1건(control 은 별도 분기라 제외)
      LWsServer._OnMessage(LConnection, AType, AData);
    end,

    procedure
    begin
      _FailConnection(FWsParser.FailCode);
    end,

    {AIsServerSide=}True);
end;

destructor TWebSocketConnection.Destroy;
begin
  FFragmentGuard.Cancel;
  FreeAndNil(FFragmentGuard);
  FreeAndNil(FWsParser);
  FreeAndNil(FSendQueue);
  inherited ReleaseRequest;
  inherited;
end;

function TWebSocketConnection.IdleSweepable: Boolean;
begin
  // WebSocket 으로 올라간 연결의 유휴는 하트비트(Ping/Pong)가 맡는다.
  Result := (not FIsWebSocket) and inherited IdleSweepable;
end;

function TWebSocketConnection.IsWebSocket: Boolean;
begin
  Result := FIsWebSocket;
end;

procedure TWebSocketConnection.ParseRecvData(var ABuf: Pointer;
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

procedure TWebSocketConnection.ReleaseRequest;
begin
  if not FIsWebSocket then
    inherited ReleaseRequest;
end;

procedure TWebSocketConnection.ReleaseHttpCycle;
begin
  // 베이스 구현을 직접 호출해 FRequest/FResponse 를 nil 로 만들어 상호 순환을 끊는다.
  // (WS 의 ReleaseRequest 오버라이드는 의도적으로 no-op 이므로 inherited 로 우회한다)
  inherited ReleaseRequest;
  ReleaseResponse;
end;

procedure TWebSocketConnection._DoSendChunk(const AData: TWsServerChunkDataFunc;
  const ACallback: TWsServerCallback);
var
  LOpCode: Byte;
  LSender: TWsServerCallback;
  LFinished: Boolean;
begin
  IncResponseCount;   // WS 데이터 메시지 송신(chunk/stream) 1건

  LOpCode := WS_OP_BINARY;
  LFinished := False;

  // 주의: LSender 는 자기 자신을 붙잡는 고리다(같은 프레임이 연결·원본·ACallback 도 붙잡는다). 끝나는
  //   모든 길 — 성공·실패·원본이나 송신의 예외 — 에서 finally 로 끊는다. 하나라도 빠지면 연결과
  //   ACallback 이 붙잡은 것(송신 큐 완료 포함)이 영영 남는다.
  //   주의: 송신이 콜백을 이미 부른 뒤 예외를 내면 안쪽 호출이 먼저 끝낸다 — LFinished 로 한 번만 끝낸다.
  LSender :=
    procedure(const AConnection: IWebSocketConnection; const ASuccess: Boolean)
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
            // 첫 프레임(BINARY, FIN=0) / 중간 프레임(CONTINUATION, FIN=0)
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
                ACallback(Self, False);
              end;
            finally
              Close;
            end;
          end
          else
          begin
            // 종료 프레임(CONTINUATION, FIN=1, 본문 없음)
            _WsSend(LOpCode, True, nil, 0, ACallback);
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

  LSender(Self, True);
end;

procedure TWebSocketConnection.WsSend(const AData: Pointer;
  const ACount: NativeInt; const ACallback: TWsServerCallback);
var
  LBytes: TBytes;
begin
  // 큐 지연 실행 동안 호출자 메모리가 바뀔 수 있으므로 즉시 복사해 소유권을 확보한다
  SetLength(LBytes, ACount);
  if (ACount > 0) and (AData <> nil) then
    Move(AData^, LBytes[0], ACount);

  _EnqueueWhole(WS_OP_BINARY, LBytes, ACallback);
end;

procedure TWebSocketConnection.WsSend(const AData; const ACount: NativeInt;
  const ACallback: TWsServerCallback);
var
  LBytes: TBytes;
begin
  SetLength(LBytes, ACount);
  if (ACount > 0) then
    Move(AData, LBytes[0], ACount);

  _EnqueueWhole(WS_OP_BINARY, LBytes, ACallback);
end;

procedure TWebSocketConnection.WsSend(const AData: TBytes;
  const AOffset, ACount: NativeInt; const ACallback: TWsServerCallback);
var
  LBytes: TBytes;
begin
  LBytes := Copy(AData, AOffset, ACount);   // 슬라이스 복사(소유권 확보)

  _EnqueueWhole(WS_OP_BINARY, LBytes, ACallback);
end;

procedure TWebSocketConnection.WsSend(const AData: TBytes;
  const ACallback: TWsServerCallback);
begin
  WsSend(AData, 0, Length(AData), ACallback);
end;

procedure TWebSocketConnection.WsSend(const AData: string;
  const ACallback: TWsServerCallback);
var
  LBytes: TBytes;
begin
  LBytes := TEncoding.UTF8.GetBytes(AData);

  _EnqueueWhole(WS_OP_TEXT, LBytes, ACallback);
end;

procedure TWebSocketConnection.WsSend(
  const AData: TWsServerChunkDataFunc;
  const ACallback: TWsServerCallback);
begin
  FSendQueue.Enqueue(
    procedure
    begin
      _DoSendChunk(AData,
        procedure(const AConn: IWebSocketConnection; const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(AConn, ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketConnection.WsSend(const AData: TStream;
  const AOffset, ACount: Int64; const ACallback: TWsServerCallback);
var
  LOffset, LCount: Int64;
  LBytes: TBytes;
begin
  LOffset := AOffset;
  LCount := ACount;
  THttpUtils.AdjustOffsetCount(AData.Size, LOffset, LCount);

  if (AData is TCustomMemoryStream) then
  begin
    // 메모리 스트림: 슬라이스를 복사해 whole-message 잡으로 (소유권 확보)
    SetLength(LBytes, LCount);
    if (LCount > 0) then
      Move(Pointer(IntPtr(TCustomMemoryStream(AData).Memory) + LOffset)^, LBytes[0], LCount);

    _EnqueueWhole(WS_OP_BINARY, LBytes, ACallback);
    Exit;
  end;

  // 비메모리 스트림: 청크 리더로 분할 송신(전체가 하나의 잡 = 인터리브 없음)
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
        procedure(const AConn: IWebSocketConnection; const ASuccess: Boolean)
        begin
          LBuffer := nil;
          if Assigned(ACallback) then ACallback(AConn, ASuccess);
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketConnection.WsSend(const AData: TStream;
  const ACallback: TWsServerCallback);
begin
  WsSend(AData, 0, 0, ACallback);
end;

function TWebSocketConnection.CloseCode: Word;
begin
  Result := FWsCloseCode;
end;

function TWebSocketConnection.CloseReason: string;
begin
  Result := FWsCloseReason;
end;

function TWebSocketConnection.SubProtocol: string;
begin
  Result := FSubProtocol;
end;

function TWebSocketConnection.Path: string;
begin
  Result := FPath;
end;

function TWebSocketConnection.PendingSendBytes: Int64;
begin
  Result := AtomicCmpExchange(FPendingSendBytes, 0, 0) + AtomicCmpExchange(FQueuedSendBytes, 0, 0);
end;

procedure TWebSocketConnection._EnqueueWhole(AOpCode: Byte; const ABytes: TBytes;
  const ACallback: TWsServerCallback);
begin
  var LLen: Int64 := Length(ABytes);

  { 주의: WebSocket 송신은 기반 연결의 PostBytes 를 거치지 않는다(메시지 단위 직렬화·압축 때문에 큐가 따로다).
    그래서 밀린 양의 상한도 여기서 직접 건다 — 걸지 않으면 받지 않는 상대 하나에게 보낸 메시지가
    큐에 끝없이 쌓여 서버 메모리를 먹는다. 큐에서 기다리는 것까지 세어야 한다: 보내는 중인 것만 세면
    늘 한 메시지 분량이라 상한에 닿지 않는다.
    크기를 미리 알 수 없는 스트림·청크 송신은 이 상한을 받지 않는다. }
  var LMax := MaxPendingBytes;
  if (LMax > 0) and (PendingSendBytes + LLen > LMax) then
  begin
    if Assigned(ACallback) then
      ACallback(Self, False);

    if SendOverflowPolicy = opClose then
      Close;

    Exit;
  end;

  AtomicIncrement(FQueuedSendBytes, LLen);

  FSendQueue.Enqueue(
    procedure
    begin
      // 차례가 왔다 — 여기부터는 프레임 단위 계수(FPendingSendBytes)가 센다.
      // 주의: 큐 계수는 _WsSendWhole 이 프레임 계수를 올린 <b>뒤에</b> 내린다. 먼저 내리면 프레임을 만드는
      //   동안 이 메시지가 어느 쪽에도 잡히지 않아, 다른 스레드의 송신이 상한을 한 메시지만큼 넘겨 들어온다.
      _WsSendWhole(AOpCode, ABytes,
        procedure(const AConn: IWebSocketConnection; const ASuccess: Boolean)
        begin
          if Assigned(ACallback) then ACallback(AConn, ASuccess);
          FSendQueue.Complete;
        end);
      AtomicDecrement(FQueuedSendBytes, LLen);
    end);
end;

procedure TWebSocketConnection.WsClose;
begin
  WsClose(WS_CLOSE_NORMAL, '');
end;

procedure TWebSocketConnection._EnqueueCloseFrame(const ACode: Word; const AReason: string);
begin
  // CLOSE 도 송신 큐를 통해 보낸다 -> 앞서 큐에 쌓인 데이터가 모두 flush 된 뒤 CLOSE 전송.
  // close 잡 실행 시점에 FWsSendClose 게이트를 세워, 이후(큐상 뒤) 데이터 잡은 차단된다.
  FSendQueue.Enqueue(
    procedure
    begin
      AtomicExchange(FWsSendClose, 1);
      _WsSend(WS_OP_CLOSE, True, TWebSocketParser.MakeClosePayload(ACode, AReason),
        procedure(const AConnection: IWebSocketConnection; const ASuccess: Boolean)
        begin
          FSendQueue.Complete;
          // CLOSE 전송 완료 후 피어 응답을 기다리지 않고 끊는다(좀비 방지)
          AConnection.Disconnect;
        end);
    end);
end;

procedure TWebSocketConnection.WsClose(const ACode: Word; const AReason: string);
begin
  if (AtomicExchange(FWsCloseInitiated, 1) = 1) then Exit;
  _StartCloseWait;
  _EnqueueCloseFrame(ACode, AReason);
end;

procedure TWebSocketConnection._FailConnection(const ACode: Word);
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
  _StartCloseWait;
  _EnqueueCloseFrame(LCode, '');
end;

procedure TWebSocketConnection._StartCloseWait;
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

procedure TWebSocketConnection._CancelCloseWait;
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

procedure TWebSocketConnection.WsPing;
begin
  // 주의: 제어 프레임도 송신 큐로 보낸다. 큐를 건너뛰면 하트비트·수신 스레드가 데이터 프레임을
  //   보내는 스레드와 겹쳐, 큰 프레임이 TLS 레코드(16KB)로 나뉘어 나가는 사이에 끼어든다.
  FSendQueue.Enqueue(
    procedure
    begin
      _WsSend(WS_OP_PING, True, nil, 0,
        procedure(const AConn: IWebSocketConnection; const ASuccess: Boolean)
        begin
          FSendQueue.Complete;
        end);
    end);
end;

procedure TWebSocketConnection._WebSocketRecv(var ABuf: Pointer;
  var ALen: Integer);
begin
  FWsParser.Decode(ABuf, ALen);
  FFragmentGuard.Update(Self, FWsParser, _OnFragmentTimeout);
end;

procedure TWebSocketConnection._OnFragmentTimeout(AConnection: IConnection);
begin
  _FailConnection(WS_CLOSE_POLICY);
end;

procedure TWebSocketConnection._RespondClose;
var
  LCode: Word;
begin
  // 이미 우리도 CLOSE 를 개시했다면 핸드셰이크 완료 -> 바로 끊는다
  if (AtomicExchange(FWsCloseInitiated, 1) = 1) then
  begin
    Disconnect;
    Exit;
  end;

  // 피어가 보낸 상태 코드를 되돌려준다.
  // 전송 금지(1005/1006)이거나 미지정(0)이면 정상 종료(1000)로 대체한다
  LCode := FWsCloseCode;
  if (LCode = 0) or (LCode = WS_CLOSE_NO_STATUS) or (LCode = WS_CLOSE_ABNORMAL) then
    LCode := WS_CLOSE_NORMAL;

  _StartCloseWait;
  _EnqueueCloseFrame(LCode, '');
end;

procedure TWebSocketConnection._RespondPong(const AData: TBytes);
var
  LEnqueue: Boolean;
begin
  // 주의: 밀린 PONG 은 WS_MAX_PENDING_PONGS 개까지만 둔다. 읽지 않으면서 PING 만 보내는 상대가 큐를 끝없이
  //   키우기 때문이다. 넘치면 RFC 6455 §5.5.3 대로 마지막 자리를 가장 최근 PING 의 본문으로 바꾼다.
  // 이미 밀린 양이 상한을 넘었으면 답하지 않고 정책대로 처리한다(데이터 송신과 같은 규칙).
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
        procedure(const AConn: IWebSocketConnection; const ASuccess: Boolean)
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

procedure TWebSocketConnection._TakePong(out AData: TBytes);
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

procedure TWebSocketConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  AData: Pointer; ACount: NativeInt;
  ACallback: TWsServerCallback; ARsv1: Boolean);
var
  LWsFrameData: TBytes;
  LLen: NativeInt;
begin
  // CLOSE 핸드셰이크 개시 후에는 CLOSE 프레임 외의 송신을 차단한다
  if (AOpCode <> WS_OP_CLOSE) and (FWsSendClose <> 0) then
  begin
    if Assigned(ACallback) then
      ACallback(Self, False);
    Exit;
  end;

  // 데이터와 헤더를 함께 묶어서 전송한다
  // 분리해서 전송하면 멀티스레드 환경에서 서로 다른 여러 스레드의 데이터가 교차될 수 있어
  // 데이터와 헤더가 뒤섞이는 문제가 발생하기 때문이다
  // RFC 6455 §5.1 — 서버 프레임은 마스킹하지 않는다(키 0). MaskingKey 프로퍼티는 보지 않는다.
  LWsFrameData := TWebSocketParser.MakeFrameData(
    AOpCode,
    AFin,
    0,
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
        ACallback(AConnection as IWebSocketConnection, ASuccess);
    end);
end;

procedure TWebSocketConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  const AData: TBytes; AOffset, ACount: NativeInt;
  ACallback: TWsServerCallback; ARsv1: Boolean);
var
  LData: TBytes;
  P: PByte;
  LOffset, LCount: NativeInt;
begin
  LData := AData;

  if (AData <> nil) and (ACount > 0) then
  begin
    LOffset := AOffset;
    LCount := ACount;
    THttpUtils.AdjustOffsetCount(Length(AData), LOffset, LCount);

    P := PByte(@AData[0]) + LOffset;
  end else
  begin
    P := nil;
    LCount := 0;
  end;

  _WsSend(AOpCode, AFin, P, LCount,
    procedure(const AConnection: IWebSocketConnection; const ASuccess: Boolean)
    begin
      LData := nil;
      if Assigned(ACallback) then
        ACallback(AConnection as IWebSocketConnection, ASuccess);
    end,
    ARsv1);
end;

procedure TWebSocketConnection._WsSend(AOpCode: Byte; AFin: Boolean;
  const AData: TBytes; ACallback: TWsServerCallback);
begin
  _WsSend(AOpCode, AFin, AData, 0, Length(AData), ACallback);
end;

procedure TWebSocketConnection._WsSendWhole(AOpCode: Byte;
  const AData: TBytes; ACallback: TWsServerCallback);
var
  LData: TBytes;
begin
  IncResponseCount;   // WS 데이터 메시지 송신(whole) 1건. ping/pong 등 control 은 _WsSend 직접이라 제외

  // 실행기: 송신 큐가 단일 실행을 보장하므로(한 번에 한 잡) 별도 락이 필요 없다.
  // 큐 직렬화 덕분에 deflate 컨텍스트 변형도 자동으로 순서 보장된다 (#1/#3/B).
  if not FWsParser.PerMessageDeflate then
  begin
    _WsSend(AOpCode, True, AData, 0, Length(AData), ACallback, False);
    Exit;
  end;

  // 닫힌 연결에서 압축하면 컨텍스트만 전진시켜 다음 프레임이 어긋나므로 건너뛴다
  if IsClosed or (FWsSendClose <> 0) then
  begin
    if Assigned(ACallback) then
      ACallback(Self, False);
    Exit;
  end;

  LData := FWsParser.CompressMessage(AData);
  _WsSend(AOpCode, True, LData, 0, Length(LData), ACallback, True);
end;

{ TWebSocketServer }

constructor TWebSocketServer.Create(const AIoThreads: Integer; const ASsl: Boolean);
begin
  inherited Create(AIoThreads, ASsl);

  FMaxMessageSize := WS_MAX_MESSAGE_SIZE;
  FFragmentTimeoutMs := WS_SERVER_FRAGMENT_TIMEOUT_MS;
  FEventsLock := TSafeObject.Create;
end;

destructor TWebSocketServer.Destroy;
begin
  inherited;   // 하트비트 타이머 정리는 베이스 TServer.Destroy 에서 수행
end;

// 베이스 하트비트 훅: WebSocket 연결에만 ping 프레임 송신(베이스가 pong 대기/타임아웃 관리)
function TWebSocketServer.DoHeartbeatPing(const AConnection: IConnection): Boolean;
var
  LWs: IWebSocketConnection;
begin
  Result := False;
  if Supports(AConnection, IWebSocketConnection, LWs) and LWs.IsWebSocket then
  begin
    LWs.WsPing;
    Result := True;
  end;
end;

procedure TWebSocketServer.LogicDisconnected(
  const AConnection: IConnection);
var
  LConnection: IWebSocketConnection;
begin
  LConnection := AConnection as IWebSocketConnection;
  if LConnection.IsWebSocket then
  begin
    // 닫기 대기 타이머가 붙잡은 참조를 놓는다(연결이 타이머를 기다리지 않고 해제되도록).
    (AConnection as TWebSocketConnection)._CancelCloseWait;
    (AConnection as TWebSocketConnection).FFragmentGuard.Cancel;

    _OnClose(LConnection);

    // 세션 종료: 업그레이드 후 보류해 둔 HTTP Request/Response 순환 참조를 끊어
    // 연결 객체가 해제(refcount 0)될 수 있게 한다 (누수 수정)
    (AConnection as TWebSocketConnection).ReleaseHttpCycle;
  end
  else
    inherited;
end;

function TWebSocketServer.OnClose(const ACallback: TWsServerOnClose): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnCloseEvents := FOnCloseEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

function TWebSocketServer.OnMessage(const ACallback: TWsServerOnMessage): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnMessageEvents := FOnMessageEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

function TWebSocketServer.OnOpen(const ACallback: TWsServerOnOpen): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnOpenEvents := FOnOpenEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

function TWebSocketServer.OnPing(
  const ACallback: TWsServerOnPing): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnPingEvents := FOnPingEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

function TWebSocketServer.OnPong(
  const ACallback: TWsServerOnPong): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnPongEvents := FOnPongEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

procedure TWebSocketServer.SetMaskingKey(const AValue: Cardinal);
begin
  FMaskingKey := AValue;
end;

procedure TWebSocketServer._OnClose(
  const AConnection: IWebSocketConnection);
var
  LOnCloseEvents: TArray<TWsServerOnClose>;
  LOnCloseEvent: TWsServerOnClose;
begin
  FEventsLock.Enter;
  try
    LOnCloseEvents := FOnCloseEvents;
  finally
    FEventsLock.Leave;
  end;

  for LOnCloseEvent in LOnCloseEvents do
    if Assigned(LOnCloseEvent) then
      LOnCloseEvent(AConnection);
end;

procedure TWebSocketServer._OnMessage(
  const AConnection: IWebSocketConnection; const ARequestType: TWsMessageType;
  const ARequestData: TBytes);
var
  LOnMessageEvents: TArray<TWsServerOnMessage>;
  LOnMessageEvent: TWsServerOnMessage;
begin
  FEventsLock.Enter;
  try
    LOnMessageEvents := FOnMessageEvents;
  finally
    FEventsLock.Leave;
  end;

  for LOnMessageEvent in LOnMessageEvents do
    if Assigned(LOnMessageEvent) then
      LOnMessageEvent(AConnection, ARequestType, ARequestData);
end;

procedure TWebSocketServer._OnOpen(
  const AConnection: IWebSocketConnection);
var
  LOnOpenEvents: TArray<TWsServerOnOpen>;
  LOnOpenEvent: TWsServerOnOpen;
begin
  FEventsLock.Enter;
  try
    LOnOpenEvents := FOnOpenEvents;
  finally
    FEventsLock.Leave;
  end;

  for LOnOpenEvent in LOnOpenEvents do
    if Assigned(LOnOpenEvent) then
      LOnOpenEvent(AConnection);
end;

procedure TWebSocketServer._OnPing(
  const AConnection: IWebSocketConnection);
var
  LOnPingEvents: TArray<TWsServerOnPing>;
  LOnPingEvent: TWsServerOnPing;
begin
  FEventsLock.Enter;
  try
    LOnPingEvents := FOnPingEvents;
  finally
    FEventsLock.Leave;
  end;

  for LOnPingEvent in LOnPingEvents do
    if Assigned(LOnPingEvent) then
      LOnPingEvent(AConnection);
end;

procedure TWebSocketServer._OnPong(
  const AConnection: IWebSocketConnection);
var
  LOnPongEvents: TArray<TWsServerOnPong>;
  LOnPongEvent: TWsServerOnPong;
begin
  FEventsLock.Enter;
  try
    LOnPongEvents := FOnPongEvents;
  finally
    FEventsLock.Leave;
  end;

  for LOnPongEvent in LOnPongEvents do
    if Assigned(LOnPongEvent) then
      LOnPongEvent(AConnection);
end;

class procedure TWebSocketServer._NegotiateDeflate(const AParser: TWebSocketParser; const AOffer: string);
const
  DEFAULT_BITS = 13;
begin
  for var LOffer in TWebSocketParser.ParseDeflateOffers(AOffer, True) do
  begin
    // 주의: zlib 의 raw deflate 는 윈도 8 을 만들지 못한다 — 8 로 제한한 제안은 다음 항목으로 넘긴다.
    if (LOffer.ServerMaxWindowBits = 8) then
    begin
      Continue;
    end;

    var LBits := DEFAULT_BITS;
    var LResponse := 'permessage-deflate';
    if LOffer.ServerNoContextTakeover then
    begin
      LResponse := LResponse + '; server_no_context_takeover';
    end;
    if LOffer.ClientNoContextTakeover then
    begin
      LResponse := LResponse + '; client_no_context_takeover';
    end;
    if (LOffer.ServerMaxWindowBits > 0) then
    begin
      LBits := Min(LBits, LOffer.ServerMaxWindowBits);
      LResponse := LResponse + '; server_max_window_bits=' + IntToStr(LOffer.ServerMaxWindowBits);
    end;

    AParser.EnablePerMessageDeflate(LBits, LOffer.ServerNoContextTakeover);
    AParser.PerMessageDeflateResponse := LResponse;
    Exit;
  end;
end;

procedure TWebSocketServer._WebSocketHandshake(
  const AConnection: IWebSocketConnection;
  const ACallback: TWsServerCallback);
begin
  {
    HTTP/1.1 101 Switching Protocols
    Upgrade: websocket
    Connection: Upgrade
    Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=
  }
  AConnection.Response.Header[HEADER_UPGRADE] := WEBSOCKET;
  AConnection.Response.Header[HEADER_CONNECTION] := HEADER_UPGRADE;
  AConnection.Response.Header[HEADER_SEC_WEBSOCKET_ACCEPT] :=
    TWebSocketParser.MakeSecWebSocketAccept(AConnection.Request.Header[HEADER_SEC_WEBSOCKET_KEY]);

  // 선택된 서브프로토콜이 있으면 응답에 echo 한다
  if (AConnection.SubProtocol <> '') then
    AConnection.Response.Header[HEADER_SEC_WEBSOCKET_PROTOCOL] := AConnection.SubProtocol;

  // permessage-deflate 협상이 성립되면 수락한 매개변수와 함께 응답 확장 헤더를 추가한다
  if (AConnection as TWebSocketConnection).FWsParser.PerMessageDeflate then
    AConnection.Response.Header[HEADER_SEC_WEBSOCKET_EXTENSIONS] :=
      (AConnection as TWebSocketConnection).FWsParser.PerMessageDeflateResponse;

  AConnection.Response.SendStatus(101, '',
    procedure(const AConnection: IConnection; const ASuccess: Boolean)
    begin
      ACallback(AConnection as IWebSocketConnection, ASuccess);
    end);
end;

function TWebSocketServer.CreateConnection(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectCb: TConnectionCallback): IConnection;
begin
  Result := TWebSocketConnection.Create(AOwner, AClientSocket, AConnectType, AConnectCb);
end;

procedure TWebSocketServer.DoOnRequest(
  const AConnection: IHttpConnection);
var
  LConnection: IWebSocketConnection;
  LConnectionObj: TWebSocketConnection;
begin
  LConnection := AConnection as IWebSocketConnection;
  LConnectionObj := LConnection as TWebSocketConnection;

  if LConnectionObj.FIsWebSocket then Exit;

  {
    GET /websocket-endpoint HTTP/1.1
    Host: example.com
    Upgrade: websocket
    Connection: Upgrade
    Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==
    Sec-WebSocket-Version: 13
  }
  // 업그레이드 요청이 아니면 일반 HTTP 요청이다.
  if not (_HasToken(AConnection.Request.Header[HEADER_UPGRADE], WEBSOCKET)
    and _HasToken(AConnection.Request.Header[HEADER_CONNECTION], HEADER_UPGRADE)) then
  begin
    inherited;
    Exit;
  end;

  // RFC 6455 §4.1: 업그레이드는 GET 으로만 한다. 다른 메서드는 일반 HTTP 요청으로 둔다.
  if not SameText(AConnection.Request.Method, 'GET') then
  begin
    inherited;
    Exit;
  end;

  // RFC 6455 §4.2.1: 키가 없으면 Sec-WebSocket-Accept 를 만들 수 없다 — 잘못된 요청이다.
  if (Trim(AConnection.Request.Header[HEADER_SEC_WEBSOCKET_KEY]) = '') then
  begin
    AConnection.Response.SendStatus(400);
    Exit;
  end;

  // RFC 6455 §4.2.2: 버전이 13 이 아니면 426 과 함께 지원하는 버전을 알린다. 부분 일치("130")는 받지 않는다.
  if (Trim(AConnection.Request.Header[HEADER_SEC_WEBSOCKET_VERSION]) <> WEBSOCKET_VERSION) then
  begin
    AConnection.Response.Header[HEADER_SEC_WEBSOCKET_VERSION] := WEBSOCKET_VERSION;
    AConnection.Response.SendStatus(426);
    Exit;
  end;

  // 다른 사이트의 페이지가 연 연결을 막는다(CSWSH). 목록이 비었으면 검사하지 않는다.
  if not _IsOriginAllowed(AConnection.Request.Header['Origin']) then
  begin
    AConnection.Response.SendStatus(403);
    Exit;
  end;

  // 세션·미들웨어는 업그레이드 요청에도 돈다(인증 미들웨어가 101 전에 거절할 수 있게).
  // 린 코어에서는 둘 다 비어 있고, 파생 서버가 채운다.
  var LStatus: Integer;
  try
    DoApplySession(AConnection.Request, AConnection.Response);
    if DoRunMiddlewares(AConnection.Request, AConnection.Response) or AConnection.Response.Sent then
    begin
      Exit;
    end;

    if not _OnHandshake(AConnection.Request, LStatus) then
    begin
      if not AConnection.Response.Sent then
      begin
        AConnection.Response.SendStatus(LStatus);
      end;
      Exit;
    end;
  except
    // 검사기가 예외를 내면 업그레이드하지 않는다(받아들이는 쪽으로 넘어지지 않는다).
    if not AConnection.Response.Sent then
    begin
      AConnection.Response.SendStatus(500);
    end;
    Exit;
  end;

  LConnectionObj.FIsWebSocket := True;

  // 핸드셰이크 경로를 보존(HTTP Request 는 닫힘 시 해제되므로 엔드포인트 매칭용으로 캡처)
  LConnectionObj.FPath := AConnection.Request.Path;

  // 연결별 한도/서브프로토콜을 핸드셰이크 시점에 적용한다 (A2/A8)
  LConnectionObj.FWsParser.MaxMessageSize := FMaxMessageSize;
  LConnectionObj.FWsParser.FragmentTimeoutMs := FFragmentTimeoutMs;
  LConnectionObj.FSubProtocol :=
    _SelectSubProtocol(AConnection.Request.Header[HEADER_SEC_WEBSOCKET_PROTOCOL]);

  // permessage-deflate 협상: 서버가 활성화했고 클라이언트가 요청했을 때만
  if FPerMessageDeflate then
    _NegotiateDeflate(LConnectionObj.FWsParser, AConnection.Request.Header[HEADER_SEC_WEBSOCKET_EXTENSIONS]);

  _WebSocketHandshake(LConnection,
    procedure(const AConnection: IWebSocketConnection; const ASuccess: Boolean)
    begin
      if ASuccess then
        _OnOpen(AConnection);
    end);
end;

class function TWebSocketServer._HasToken(const AHeaderValue, AToken: string): Boolean;
begin
  for var LItem in AHeaderValue.Split([',']) do
  begin
    if SameText(Trim(LItem), AToken) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TWebSocketServer._IsOriginAllowed(const AOrigin: string): Boolean;
var
  LAllowed: TArray<string>;
begin
  FEventsLock.Enter;
  try
    LAllowed := FAllowedOrigins;
  finally
    FEventsLock.Leave;
  end;

  if (Length(LAllowed) = 0) or (Trim(AOrigin) = '') then
  begin
    Exit(True);
  end;

  for var LItem in LAllowed do
  begin
    if SameText(Trim(LItem), Trim(AOrigin)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TWebSocketServer._OnHandshake(const ARequest: IHttpRequest; out AStatusCode: Integer): Boolean;
var
  LEvents: TArray<TWsServerOnHandshake>;
begin
  FEventsLock.Enter;
  try
    LEvents := FOnHandshakeEvents;
  finally
    FEventsLock.Leave;
  end;

  AStatusCode := 403;
  for var LEvent in LEvents do
  begin
    if not Assigned(LEvent) then
    begin
      Continue;
    end;

    var LAccept := True;
    var LStatus := 403;
    LEvent(ARequest, LAccept, LStatus);
    if not LAccept then
    begin
      if (LStatus >= 400) and (LStatus <= 599) then
      begin
        AStatusCode := LStatus;
      end;
      Exit(False);
    end;
  end;
  Result := True;
end;

function TWebSocketServer.OnHandshake(const ACallback: TWsServerOnHandshake): IWebSocketServer;
begin
  FEventsLock.Enter;
  try
    FOnHandshakeEvents := FOnHandshakeEvents + [ACallback];
  finally
    FEventsLock.Leave;
  end;

  Result := Self;
end;

function TWebSocketServer.GetAllowedOrigins: TArray<string>;
begin
  FEventsLock.Enter;
  try
    Result := FAllowedOrigins;
  finally
    FEventsLock.Leave;
  end;
end;

procedure TWebSocketServer.SetAllowedOrigins(const AValue: TArray<string>);
begin
  FEventsLock.Enter;
  try
    FAllowedOrigins := Copy(AValue);
  finally
    FEventsLock.Leave;
  end;
end;

function TWebSocketServer.GetMaskingKey: Cardinal;
begin
  Result := FMaskingKey;
end;

function TWebSocketServer.GetMaxMessageSize: NativeInt;
begin
  Result := FMaxMessageSize;
end;

function TWebSocketServer.GetPerMessageDeflate: Boolean;
begin
  Result := FPerMessageDeflate;
end;

procedure TWebSocketServer.SetPerMessageDeflate(const AValue: Boolean);
begin
  FPerMessageDeflate := AValue;
end;

function TWebSocketServer.GetSubProtocols: TArray<string>;
begin
  Result := FSubProtocols;
end;

procedure TWebSocketServer.SetMaxMessageSize(const AValue: NativeInt);
begin
  FMaxMessageSize := AValue;
end;

function TWebSocketServer.GetFragmentTimeoutMs: Cardinal;
begin
  Result := FFragmentTimeoutMs;
end;

procedure TWebSocketServer.SetFragmentTimeoutMs(const AValue: Cardinal);
begin
  FFragmentTimeoutMs := AValue;
end;

procedure TWebSocketServer.SetSubProtocols(const AValue: TArray<string>);
begin
  FSubProtocols := AValue;
end;

function TWebSocketServer._SelectSubProtocol(const ARequested: string): string;
var
  LRequested: TArray<string>;
  LReq: string;
  LSupported: string;
begin
  Result := '';
  if (ARequested = '') or (Length(FSubProtocols) = 0) then Exit;

  // 클라이언트가 보낸 콤마 구분 목록을 선호 순서대로 순회하며 서버 지원 목록과 매칭한다
  LRequested := ARequested.Split([',']);
  for LReq in LRequested do
  begin
    for LSupported in FSubProtocols do
      if SameText(Trim(LReq), LSupported) then
        Exit(LSupported);
  end;
end;

end.
