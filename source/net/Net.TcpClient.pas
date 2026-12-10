{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       범용 TCP 클라이언트(TTcpClient)                                    }
{       - 평문/TLS, 비동기 콜백 + 동기 API, 자동 재연결                          }
{       - Line/Packet 파생을 위한 상속 기반(ParseRecvData/DeliverData)          }
{                                                                              }
{******************************************************************************}
unit Net.TcpClient;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  System.SyncObjs,

  Net.Winsock2,
  Net.SocketAPI,
  Net.Socket.Base,
  Net.SslSocket.Base,
  Net.SslSocket,

  System.SyncObjsExt;
{$ENDREGION}

type
  TTcpClient = class;

  {$REGION 'Documentation'}
  /// <summary>연결 결과 콜백(성공 여부)</summary>
  {$ENDREGION}
  TTcpConnectCallback = reference to procedure(const ASuccess: Boolean);

  /// <summary>전송 결과 콜백(성공 여부)</summary>
  TTcpSendCallback = reference to procedure(const ASuccess: Boolean);

  /// <summary>수신 데이터(프레임) 콜백</summary>
  TTcpDataProc = reference to procedure(const AData: TBytes);

  /// <summary>알림 콜백(연결/종료 등)</summary>
  TTcpNotifyProc = reference to procedure;

  /// <summary>재연결 시도 콜백(인자=시도 회차, 1부터)</summary>
  TTcpReconnectProc = reference to procedure(const AAttempt: Integer);

  {$REGION 'Documentation'}
  /// <summary>
  ///   TCP 연결 객체. 수신 버퍼 + 동기 대기 이벤트를 소유하며, 수신 프레이밍 훅을 제공한다.
  ///   Line/Packet 클라이언트는 ParseRecvData 를 오버라이드하여 프레임 단위로 DeliverData 한다.
  /// </summary>
  {$ENDREGION}
  TTcpConnection = class(TSslConnection)
  private
    FRecvLock: ILockable;
    FRecvBuf: TBytes;
    FRecvEvent: TEvent;
    FClosed: Boolean;
  protected
    {$REGION 'Documentation'}
    /// <summary>
    ///   수신 프레이밍 훅. 기본 구현은 raw 바이트를 그대로 DeliverData 로 올린다(전량 소비).
    ///   파생 클래스는 누적/분해하여 완성 프레임마다 DeliverData 를 호출한다.
    /// </summary>
    {$ENDREGION}
    procedure ParseRecvData(const ABuf: Pointer; const ALen: Integer); virtual;

    {$REGION 'Documentation'}
    /// <summary>
    ///   프레임 1개 전달(통일 경로). 클라이언트에 OnReceived 핸들러가 있으면 즉시 콜백,
    ///   없으면 동기 수신 버퍼에 적재 후 대기 이벤트를 시그널한다.
    /// </summary>
    {$ENDREGION}
    procedure DeliverData(const AData: TBytes);
  public
    constructor Create(const AOwner: TSocketBase; const AClientSocket: TSocket; const AConnectType: TConnectType; const AConnectedCb: TConnectionCallback); override;
    destructor Destroy; override;

    /// <summary>연결 종료 신호. LogicDisconnected 에서 호출하여 동기 대기자를 깨운다.</summary>
    procedure MarkClosed;

    /// <summary>도착분(최소 1바이트) 동기 수신. timeout(ms, 0=무한) 시 nil.</summary>
    function ReceiveSync(const ATimeoutMs: Integer): TBytes; overload;
    /// <summary>정확히 ACount 바이트 동기 수신. timeout 시 nil(받은 부분은 버퍼 보존).</summary>
    function ReceiveSync(const ACount: Integer; const ATimeoutMs: Integer): TBytes; overload;
    /// <summary>연결이 종료되었는지(LogicDisconnected/MarkClosed 후 True). nil 반환의 EOF/타임아웃 구분에 사용.</summary>
    property IsClosed: Boolean read FClosed;
  end;

  {$REGION 'Documentation'}
  /// <summary>범용 TCP 클라이언트(단일 연결)</summary>
  {$ENDREGION}
  ITcpClient = interface
  ['{B2D7B1E0-5C44-4E8A-9A1F-7C3E2D6A9F01}']
    /// <summary>연결 상태 조회. 활성 연결의 ConnectStatus 가 csConnected 인지 본다.</summary>
    function  GetConnected: Boolean;
    /// <summary>연결 대상 호스트 조회(마지막 Connect 인자).</summary>
    function  GetHost: string;
    /// <summary>연결 대상 포트 조회(마지막 Connect 인자).</summary>
    function  GetPort: Word;
    /// <summary>TLS 사용 여부 조회.</summary>
    function  GetSsl: Boolean;
    /// <summary>인증서 검증 설정 조회.</summary>
    function  GetVerifyCert: Boolean;
    /// <summary>인증서 검증 설정(기본 True). 값은 보관하고 TLS 소켓에도 전달한다. 평문 소켓에서는 영향이 없다.</summary>
    procedure SetVerifyCert(const AValue: Boolean);
    /// <summary>추가로 믿는 CA(PEM) 조회.</summary>
    function  GetTrustedCaPem: string;
    /// <summary>추가로 믿는 CA(PEM) 설정. TLS 소켓의 신뢰 저장소에 더한다. 평문 소켓에서는 영향이 없다.</summary>
    procedure SetTrustedCaPem(const AValue: string);
    /// <summary>마지막 UpgradeToTLS 가 False 를 돌려준 사유(영문). 성공하면 빈 문자열.</summary>
    function  GetLastTlsError: string;
    /// <summary>자동 재연결 설정 조회.</summary>
    function  GetAutoReconnect: Boolean;
    /// <summary>자동 재연결 설정. 사용자가 Disconnect 한 뒤에는 재연결하지 않는다.</summary>
    procedure SetAutoReconnect(const AValue: Boolean);
    /// <summary>최대 재연결 시도 횟수 조회.</summary>
    function  GetMaxReconnectAttempts: Integer;
    /// <summary>최대 재연결 시도 횟수 설정. 0 이면 무제한.</summary>
    procedure SetMaxReconnectAttempts(const AValue: Integer);
    /// <summary>재연결 간격 조회(밀리초).</summary>
    function  GetReconnectIntervalMs: Integer;
    /// <summary>재연결 간격(밀리초) 설정.</summary>
    procedure SetReconnectIntervalMs(const AValue: Integer);
    /// <summary>현재 연결 성공 콜백.</summary>
    function  GetOnConnected: TTcpNotifyProc;
    /// <summary>연결 성공 콜백을 지정한다.</summary>
    procedure SetOnConnected(const AValue: TTcpNotifyProc);
    /// <summary>현재 수신 프레임 콜백.</summary>
    function  GetOnReceived: TTcpDataProc;
    /// <summary>수신 프레임 콜백을 지정한다. 지정하면 수신 데이터는 콜백으로 전달되고 ReceiveSync 버퍼에 쌓이지 않는다.</summary>
    procedure SetOnReceived(const AValue: TTcpDataProc);
    /// <summary>현재 연결 종료 콜백.</summary>
    function  GetOnDisconnected: TTcpNotifyProc;
    /// <summary>연결 종료 콜백을 지정한다.</summary>
    procedure SetOnDisconnected(const AValue: TTcpNotifyProc);
    /// <summary>현재 재연결 시도 콜백.</summary>
    function  GetOnReconnecting: TTcpReconnectProc;
    /// <summary>재연결 시도 콜백을 지정한다. 인자는 시도 회차(1부터).</summary>
    procedure SetOnReconnecting(const AValue: TTcpReconnectProc);
    /// <summary>현재 재연결 최종 실패 콜백.</summary>
    function  GetOnReconnectFailed: TTcpNotifyProc;
    /// <summary>재연결 최종 실패 콜백을 지정한다.</summary>
    procedure SetOnReconnectFailed(const AValue: TTcpNotifyProc);

    /// <summary>비동기 연결을 시작한다. 이미 연결되어 있으면 ACallback 에 False 를 주고 끝낸다. 결과는 ACallback 으로 전달하며 nil 이어도 된다.</summary>
    procedure Connect(const AHost: string; const APort: Word; const ACallback: TTcpConnectCallback = nil);
    /// <summary>동기 연결. ATimeoutMs 안에 연결되면 True. ATimeoutMs 가 0 이하이면 결과가 나올 때까지 무한정 기다린다.</summary>
    function  ConnectSync(const AHost: string; const APort: Word; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>호출한 쪽이 직접 연결을 닫는다. 이 경우 자동 재연결은 시작되지 않는다.</summary>
    procedure Disconnect;
    /// <summary>현재 연결 객체. 끊긴 뒤에는 다음 Connect 전까지 마지막 연결(IsClosed=True)을 돌려준다 —
    ///   버퍼에 남은 수신 데이터를 끝까지 드레인할 수 있게. 연결한 적이 없으면 nil.</summary>
    function CurrentConnection: IConnection;
    /// <summary>송신 방향만 반(half) 종료(FIN). 수신은 열어둠 → 보낸 데이터를 확실히 flush 후
    ///   상대가 닫을 때 자연 종료. 업로드 후 데이터 절단 없이 EOF 를 알릴 때 사용(SD_BOTH 대체).
    ///   TLS 연결이면 FIN 앞에 close_notify 를 보낸다 — 없으면 상대는 잘린 스트림으로 본다(vsftpd 「426」).</summary>
    procedure ShutdownSend;
    /// <summary>
    ///   평문 연결을 TLS 로 전환하고 핸드셰이크가 끝날 때까지 기다린다(STARTTLS). ATimeoutMs 가 0 이하이면 무한정 기다린다.
    ///   핸드셰이크가 끝났으면 True — 상대가 그 직후 데이터를 보내고 닫았어도 True 이고, 그 데이터는 ReceiveSync 로 받는다.
    ///   실패하면 False 이고 사유는 LastTlsError 에 있다.
    /// </summary>
    /// <remarks>
    ///   TLS 를 미뤄 둔 클라이언트(파생 클래스가 SetDeferTls(True))에서만 쓴다. 평문으로 만든 클라이언트·이미 TLS 인 연결·연결 없음은
    ///   핸드셰이크를 시작하지 않고 False.
    ///   주의: 시한을 넘기면 연결을 닫는다 — 반쯤 맺은 핸드셰이크 위에서는 평문도 TLS 도 이어 쓸 수 없다.
    /// </remarks>
    function  UpgradeToTLS(const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>데이터를 비동기로 보낸다. 연결이 없으면 ACallback 에 False 를 준다. ACallback 은 nil 이어도 된다.</summary>
    procedure Send(const AData: TBytes; const ACallback: TTcpSendCallback = nil); overload;
    /// <summary>ACount 바이트를 복사해 비동기로 보낸다. 복사는 호출 중에 끝나므로 호출자는 버퍼를 바로 해제해도 된다. ACount 가 0 이하이면 보내지 않고 ACallback 에 True 를 준다.</summary>
    procedure Send(const AData: Pointer; const ACount: NativeInt; const ACallback: TTcpSendCallback = nil); overload;
    /// <summary>문자열을 UTF-8 로 인코딩해 비동기로 보낸다.</summary>
    procedure Send(const AData: string; const ACallback: TTcpSendCallback = nil); overload;
    /// <summary>전송이 끝날 때까지 기다린다. ATimeoutMs 안에 성공 콜백이 오면 True. ATimeoutMs 가 0 이하이면 무한정 기다린다.</summary>
    function  SendSync(const AData: TBytes; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>
    ///   도착분(최소 1바이트)을 동기로 받는다. timeout(ms, 0=무한) 시 nil. 연결이 없어도 nil.
    ///   주의: OnReceived 가 설정되어 있으면 데이터가 콜백으로 전달되어 여기서는 받을 수 없다.
    /// </summary>
    function  ReceiveSync(const ATimeoutMs: Integer): TBytes; overload;
    /// <summary>
    ///   ACount 바이트를 모을 때까지 동기로 받는다. timeout(ms, 0=무한) 시 nil 이며 받은 부분은 버퍼에 남는다. 연결이 없으면 nil.
    ///   주의: OnReceived 가 설정되어 있으면 데이터가 콜백으로 전달되어 여기서는 받을 수 없다.
    /// </summary>
    function  ReceiveSync(const ACount: Integer; const ATimeoutMs: Integer): TBytes; overload;

    /// <summary>연결 상태(읽기 전용).</summary>
    property Connected: Boolean read GetConnected;
    /// <summary>연결 대상 호스트(읽기 전용).</summary>
    property Host: string read GetHost;
    /// <summary>연결 대상 포트(읽기 전용).</summary>
    property Port: Word read GetPort;
    /// <summary>TLS 사용 여부(읽기 전용).</summary>
    property Ssl: Boolean read GetSsl;
    /// <summary>
    ///   서버 인증서를 시스템 신뢰 저장소(와 TrustedCaPem)로 검증하고 호스트 이름·IP 를 맞춰 본다. 기본 True.
    ///   사설 CA 는 TrustedCaPem 으로 믿게 하고, 검증을 끄려면 False 를 명시한다. 연결하기 전에 정한다.
    /// </summary>
    property VerifyCert: Boolean read GetVerifyCert write SetVerifyCert;
    /// <summary>
    ///   서버 인증서를 검증할 때 시스템 신뢰 저장소에 더해 믿을 CA(PEM, 여럿 이어 붙여도 된다).
    ///   사설 CA·시험용 CA 를 이 클라이언트 안에서만 믿게 한다 — 시스템 저장소는 건드리지 않는다. VerifyCert 가 True 일 때만 쓰인다.
    /// </summary>
    /// <remarks>주의: 신뢰는 더하기만 한다. 값을 바꾸거나 비워도 이미 더한 CA 는 이 클라이언트가 끝날 때까지 남는다.</remarks>
    property TrustedCaPem: string read GetTrustedCaPem write SetTrustedCaPem;
    /// <summary>마지막 UpgradeToTLS 가 False 를 돌려준 사유(영문). 성공하면 빈 문자열.</summary>
    property LastTlsError: string read GetLastTlsError;
    /// <summary>자동 재연결 설정.</summary>
    property AutoReconnect: Boolean read GetAutoReconnect write SetAutoReconnect;
    /// <summary>최대 재연결 시도 횟수. 0 이면 무제한.</summary>
    property MaxReconnectAttempts: Integer read GetMaxReconnectAttempts write SetMaxReconnectAttempts;
    /// <summary>재연결 간격(밀리초).</summary>
    property ReconnectIntervalMs: Integer read GetReconnectIntervalMs write SetReconnectIntervalMs;
    /// <summary>연결 성공 콜백.</summary>
    property OnConnected: TTcpNotifyProc read GetOnConnected write SetOnConnected;
    /// <summary>수신 프레임 콜백. 지정하면 수신 데이터는 콜백으로 전달되고 ReceiveSync 버퍼에 쌓이지 않는다.</summary>
    property OnReceived: TTcpDataProc read GetOnReceived write SetOnReceived;
    /// <summary>연결 종료 콜백.</summary>
    property OnDisconnected: TTcpNotifyProc read GetOnDisconnected write SetOnDisconnected;
    /// <summary>재연결 시도 콜백. 인자는 시도 회차(1부터).</summary>
    property OnReconnecting: TTcpReconnectProc read GetOnReconnecting write SetOnReconnecting;
    /// <summary>재연결 횟수를 모두 소진했을 때 호출되는 콜백.</summary>
    property OnReconnectFailed: TTcpNotifyProc read GetOnReconnectFailed write SetOnReconnectFailed;
  end;

  /// <summary>TCP 클라이언트. 단일 연결을 관리하며 평문과 TLS, 비동기 콜백과 동기 API, 자동 재연결을 제공한다.</summary>
  TTcpClient = class(TSslSocket, ITcpClient)
  private
    FConnLock: ILockable;
    FConnection: IConnection;   // 현재 활성 연결(참조 카운팅으로 수명 유지)
    // 끊긴 마지막 연결. 다음 Connect 전까지 쥐고 있어 그 버퍼에 남은 수신을 ReceiveSync 로 꺼낼 수 있다(FConnLock 보호)
    FLastConnection: IConnection;
    FDestroying: Boolean;
    FHost: string;
    FPort: Word;
    FVerifyCert: Boolean;
    FTrustedCaPem: string;
    FLastTlsError: string;
    FDeferTls: Boolean;

    FWaitForDisconnect: Boolean;      // 의도적 종료(Disconnect/해제) 플래그
    FAutoReconnect: Boolean;
    FMaxReconnectAttempts: Integer;   // 0=무제한
    FReconnectIntervalMs: Integer;
    FReconnectAttempt: Integer;       // 현재까지 시도 횟수
    FReconnecting: Boolean;           // 재연결 진행 중 가드

    FOnConnected: TTcpNotifyProc;
    FOnReceived: TTcpDataProc;
    FOnDisconnected: TTcpNotifyProc;
    FOnReconnecting: TTcpReconnectProc;
    FOnReconnectFailed: TTcpNotifyProc;

    function _CurrentConn: IConnection;
    function _DrainConn: IConnection;   // 현재 연결, 없으면 끊긴 마지막 연결
    function _TlsFail(const AReason: string): Boolean;
    procedure _RawConnect(const ACallback: TConnectionCallback);  // inherited Connect 우회 호출
    procedure _ReconnectCb(const AConnection: IConnection; const ASuccess: Boolean);
    procedure _ScheduleReconnect;
  protected
    procedure SetDeferTls(const AValue: Boolean);
    function  CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket; const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection; override;
    procedure LogicConnected(const AConnection: IConnection); override;
    procedure LogicDisconnected(const AConnection: IConnection); override;
    procedure LogicReceived(const AConnection: IConnection; const ABuf: Pointer; const ALen: Integer); override;

    // 연결 객체(DeliverData)에서 사용
    function HasReceiveHandler: Boolean;
    procedure DispatchReceived(const AData: TBytes);

    /// <summary>현재 활성 연결 반환(파생 클래스용). 없으면 nil.</summary>
    function CurrentConn: IConnection;

    // ITcpClient getters/setters
    function  GetConnected: Boolean;
    function  GetHost: string;
    function  GetPort: Word;
    function  GetSsl: Boolean;
    function  GetVerifyCert: Boolean;
    procedure SetVerifyCert(const AValue: Boolean);
    function  GetTrustedCaPem: string;
    procedure SetTrustedCaPem(const AValue: string);
    function  GetLastTlsError: string;
    function  GetAutoReconnect: Boolean;
    procedure SetAutoReconnect(const AValue: Boolean);
    function  GetMaxReconnectAttempts: Integer;
    procedure SetMaxReconnectAttempts(const AValue: Integer);
    function  GetReconnectIntervalMs: Integer;
    procedure SetReconnectIntervalMs(const AValue: Integer);
    function  GetOnConnected: TTcpNotifyProc;
    procedure SetOnConnected(const AValue: TTcpNotifyProc);
    function  GetOnReceived: TTcpDataProc;
    procedure SetOnReceived(const AValue: TTcpDataProc);
    function  GetOnDisconnected: TTcpNotifyProc;
    procedure SetOnDisconnected(const AValue: TTcpNotifyProc);
    function  GetOnReconnecting: TTcpReconnectProc;
    procedure SetOnReconnecting(const AValue: TTcpReconnectProc);
    function  GetOnReconnectFailed: TTcpNotifyProc;
    procedure SetOnReconnectFailed(const AValue: TTcpNotifyProc);
  public
    constructor Create(const ASsl: Boolean = False; const AIoThreads: Integer = 1); reintroduce;
    destructor Destroy; override;
    /// <summary>해제 표시를 먼저 세운 뒤 IO 루프를 멈춘다. 그 사이의 끊김이 재연결을 걸지 않게 한다.</summary>
    procedure BeforeDestruction; override;

    /// <summary>비동기 연결을 시작한다. 이미 연결되어 있으면 ACallback 에 False 를 주고 끝낸다. 결과는 ACallback 으로 전달하며 nil 이어도 된다.</summary>
    procedure Connect(const AHost: string; const APort: Word; const ACallback: TTcpConnectCallback = nil); reintroduce;
    /// <summary>동기 연결. ATimeoutMs 안에 연결되면 True. ATimeoutMs 가 0 이하이면 결과가 나올 때까지 무한정 기다린다.</summary>
    function  ConnectSync(const AHost: string; const APort: Word; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>호출한 쪽이 직접 연결을 닫는다. 이 경우 자동 재연결은 시작되지 않는다.</summary>
    procedure Disconnect;
    /// <summary>현재 연결 객체. 끊긴 뒤에는 다음 Connect 전까지 마지막 연결(IsClosed=True)을 돌려준다 —
    ///   버퍼에 남은 수신 데이터를 끝까지 드레인할 수 있게. 연결한 적이 없으면 nil.</summary>
    function  CurrentConnection: IConnection;
    /// <summary>송신 방향만 FIN 으로 닫는다. 수신은 열어 두어 보낸 데이터를 flush 하고 상대가 닫을 때까지 기다릴 수 있다. 연결이 없으면 아무 일도 하지 않는다.
    ///   TLS 연결이면 FIN 앞에 close_notify 를 보낸다 — 없으면 상대는 잘린 스트림으로 본다(vsftpd 「426」).</summary>
    procedure ShutdownSend;
    /// <summary>
    ///   평문 연결을 TLS 로 전환하고 핸드셰이크가 끝날 때까지 기다린다(STARTTLS). ATimeoutMs 가 0 이하이면 무한정 기다린다.
    ///   핸드셰이크가 끝났으면 True — 상대가 그 직후 데이터를 보내고 닫았어도 True 이고, 그 데이터는 ReceiveSync 로 받는다.
    ///   실패하면 False 이고 사유는 LastTlsError 에 있다.
    /// </summary>
    /// <remarks>
    ///   TLS 를 미뤄 둔 클라이언트(파생 클래스가 SetDeferTls(True))에서만 쓴다. 평문으로 만든 클라이언트·이미 TLS 인 연결·연결 없음은
    ///   핸드셰이크를 시작하지 않고 False.
    ///   주의: 시한을 넘기면 연결을 닫는다 — 반쯤 맺은 핸드셰이크 위에서는 평문도 TLS 도 이어 쓸 수 없다.
    /// </remarks>
    function  UpgradeToTLS(const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>데이터를 비동기로 보낸다. 연결이 없으면 ACallback 에 False 를 준다. ACallback 은 nil 이어도 된다.</summary>
    procedure Send(const AData: TBytes; const ACallback: TTcpSendCallback = nil); reintroduce; overload;
    /// <summary>ACount 바이트를 복사해 비동기로 보낸다. 복사는 호출 중에 끝나므로 호출자는 버퍼를 바로 해제해도 된다. ACount 가 0 이하이면 보내지 않고 ACallback 에 True 를 준다.</summary>
    procedure Send(const AData: Pointer; const ACount: NativeInt; const ACallback: TTcpSendCallback = nil); reintroduce; overload;
    /// <summary>문자열을 UTF-8 로 인코딩해 비동기로 보낸다.</summary>
    procedure Send(const AData: string; const ACallback: TTcpSendCallback = nil); reintroduce; overload;
    /// <summary>전송이 끝날 때까지 기다린다. ATimeoutMs 안에 성공 콜백이 오면 True. ATimeoutMs 가 0 이하이면 무한정 기다린다.</summary>
    function  SendSync(const AData: TBytes; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>
    ///   도착분(최소 1바이트)을 동기로 받는다. timeout(ms, 0=무한) 시 nil. 연결한 적이 없으면 nil.
    ///   끊긴 뒤에도 다음 Connect 전까지는 버퍼에 남은 것을 돌려주고, 다 비면 nil.
    ///   주의: OnReceived 가 설정되어 있으면 데이터가 콜백으로 전달되어 여기서는 받을 수 없다.
    /// </summary>
    function  ReceiveSync(const ATimeoutMs: Integer): TBytes; overload;
    /// <summary>
    ///   ACount 바이트를 모을 때까지 동기로 받는다. timeout(ms, 0=무한) 시 nil 이며 받은 부분은 버퍼에 남는다. 연결한 적이 없으면 nil.
    ///   끊긴 뒤에도 다음 Connect 전까지는 버퍼에 남은 것에서 꺼낸다.
    ///   주의: OnReceived 가 설정되어 있으면 데이터가 콜백으로 전달되어 여기서는 받을 수 없다.
    /// </summary>
    function  ReceiveSync(const ACount: Integer; const ATimeoutMs: Integer): TBytes; overload;

    /// <summary>연결 상태(읽기 전용).</summary>
    property Connected: Boolean read GetConnected;
    /// <summary>연결 대상 호스트(읽기 전용).</summary>
    property Host: string read GetHost;
    /// <summary>연결 대상 포트(읽기 전용).</summary>
    property Port: Word read GetPort;
    /// <summary>TLS 사용 여부(읽기 전용).</summary>
    property Ssl: Boolean read GetSsl;
    /// <summary>
    ///   서버 인증서를 시스템 신뢰 저장소(와 TrustedCaPem)로 검증하고 호스트 이름·IP 를 맞춰 본다. 기본 True.
    ///   사설 CA 는 TrustedCaPem 으로 믿게 하고, 검증을 끄려면 False 를 명시한다. 연결하기 전에 정한다.
    /// </summary>
    property VerifyCert: Boolean read GetVerifyCert write SetVerifyCert;
    /// <summary>서버 인증서 검증에 더해 믿을 CA(PEM). VerifyCert 가 True 일 때만 쓰인다.</summary>
    property TrustedCaPem: string read GetTrustedCaPem write SetTrustedCaPem;
    /// <summary>마지막 UpgradeToTLS 가 False 를 돌려준 사유(영문). 성공하면 빈 문자열.</summary>
    property LastTlsError: string read GetLastTlsError;
    /// <summary>자동 재연결 설정.</summary>
    property AutoReconnect: Boolean read GetAutoReconnect write SetAutoReconnect;
    /// <summary>최대 재연결 시도 횟수. 0 이면 무제한.</summary>
    property MaxReconnectAttempts: Integer read GetMaxReconnectAttempts write SetMaxReconnectAttempts;
    /// <summary>재연결 간격(밀리초).</summary>
    property ReconnectIntervalMs: Integer read GetReconnectIntervalMs write SetReconnectIntervalMs;
    /// <summary>연결 성공 콜백.</summary>
    property OnConnected: TTcpNotifyProc read GetOnConnected write SetOnConnected;
    /// <summary>수신 프레임 콜백. 지정하면 수신 데이터는 콜백으로 전달되고 ReceiveSync 버퍼에 쌓이지 않는다.</summary>
    property OnReceived: TTcpDataProc read GetOnReceived write SetOnReceived;
    /// <summary>연결 종료 콜백.</summary>
    property OnDisconnected: TTcpNotifyProc read GetOnDisconnected write SetOnDisconnected;
    /// <summary>재연결 시도 콜백. 인자는 시도 회차(1부터).</summary>
    property OnReconnecting: TTcpReconnectProc read GetOnReconnecting write SetOnReconnecting;
    /// <summary>재연결 횟수를 모두 소진했을 때 호출되는 콜백.</summary>
    property OnReconnectFailed: TTcpNotifyProc read GetOnReconnectFailed write SetOnReconnectFailed;
  end;

implementation

const
  // 동기 모드 수신 버퍼 상한 — 사용자가 ReceiveSync 를 호출하지 않으면 무한히 자라는 것을 방지.
  RECV_BUF_HARD_CAP = 64 * 1024 * 1024;   // 64MB

type
  // 동기 호출용 ref-counted 신호. 호출자와 콜백 클로저가 함께 보유하여,
  // timeout 후 호출자가 빠져나가도 늦게 도착한 콜백이 유효한 객체에 Signal 하도록 보장한다.
  ISyncSignal = interface
    ['{C7A2F4D1-6B83-4F0E-9D2A-1E5B7C3A8F44}']
    procedure Signal(const ASuccess: Boolean);
    procedure WaitDone(const ATimeoutMs: Integer);
    function Success: Boolean;
  end;

  TSyncSignal = class(TInterfacedObject, ISyncSignal)
  private
    FEvent: TEvent;
    FSuccess: Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Signal(const ASuccess: Boolean);
    procedure WaitDone(const ATimeoutMs: Integer);
    function  Success: Boolean;
  end;

constructor TSyncSignal.Create;
begin
  inherited Create;

  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TSyncSignal.Destroy;
begin
  FreeAndNil(FEvent);
  inherited Destroy;
end;

procedure TSyncSignal.Signal(const ASuccess: Boolean);
begin
  FSuccess := ASuccess;
  FEvent.SetEvent;
end;

procedure TSyncSignal.WaitDone(const ATimeoutMs: Integer);
begin
  if (ATimeoutMs <= 0) then
    FEvent.WaitFor(INFINITE)
  else
    FEvent.WaitFor(Cardinal(ATimeoutMs));
end;

function TSyncSignal.Success: Boolean;
begin
  Result := FSuccess;
end;

{$REGION 'TTcpConnection'}

constructor TTcpConnection.Create(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectedCb: TConnectionCallback);
begin
  inherited Create(AOwner, AClientSocket, AConnectType, AConnectedCb);

  FRecvLock := TSafeObject.Create;
  // 수동 리셋 이벤트: "버퍼 비어있지 않거나 종료됨" 일 때만 시그널 상태가 되도록 lock 안에서 관리
  FRecvEvent := TEvent.Create(nil, True, False, '');
end;

destructor TTcpConnection.Destroy;
begin
  FreeAndNil(FRecvEvent);

  inherited Destroy;
end;

procedure TTcpConnection.ParseRecvData(const ABuf: Pointer; const ALen: Integer);
var
  LData: TBytes;
begin
  if (ALen <= 0) then
    Exit;

  SetLength(LData, ALen);
  Move(ABuf^, LData[0], ALen);

  DeliverData(LData);
end;

procedure TTcpConnection.DeliverData(const AData: TBytes);
var
  LClient: TTcpClient;
begin
  if (AData = nil) or (Length(AData) = 0) then
    Exit;

  LClient := Owner as TTcpClient;

  // 비동기 핸들러가 있으면 즉시 콜백(버퍼 우회), 없으면 동기 버퍼에 적재
  if LClient.HasReceiveHandler then
    LClient.DispatchReceived(AData)
  else
  begin
    FRecvLock.Enter;
    try
      // 동기 모드에서 사용자가 ReceiveSync 를 호출하지 않으면 FRecvBuf 가 무한 자란다.
      // 64MB 를 넘으면 연결을 끊어 메모리 폭탄을 차단(슬로 컨슈머/잊혀진 클라이언트 보호).
      var LPrev := Length(FRecvBuf);
      if (Int64(LPrev) + Length(AData) > RECV_BUF_HARD_CAP) then
      begin
        FClosed := True;
        FRecvEvent.SetEvent;
        try
          (Owner as TTcpClient).Disconnect;
        except
        end;
        Exit;
      end;
      SetLength(FRecvBuf, LPrev + Length(AData));
      Move(AData[0], FRecvBuf[LPrev], Length(AData));
      FRecvEvent.SetEvent;
    finally
      FRecvLock.Leave;
    end;
  end;
end;

procedure TTcpConnection.MarkClosed;
begin
  FRecvLock.Enter;
  try
    FClosed := True;
    FRecvEvent.SetEvent;   // 종료는 영구 시그널(대기자 모두 깨움)
  finally
    FRecvLock.Leave;
  end;
end;

function TTcpConnection.ReceiveSync(const ATimeoutMs: Integer): TBytes;
var
  LDeadline, LNow: UInt64;
  LRemain: Cardinal;
begin
  // 조건-대기 루프: 데이터가 있으면 반환, 없고 종료면 nil, 없고 미종료면 대기.
  // nil 은 "연결 종료(버퍼 비움) 또는 진짜 타임아웃"에만 반환한다.
  // (빈 깨움으로 잠시 빈 버퍼에서 nil 을 EOF 로 오인하던 데이터 절단 버그 수정)
  if (ATimeoutMs > 0) then
    LDeadline := TThread.GetTickCount64 + Cardinal(ATimeoutMs)
  else
    LDeadline := 0;

  while True do
  begin
    FRecvLock.Enter;
    try
      if (Length(FRecvBuf) > 0) then
      begin
        Result := FRecvBuf;
        FRecvBuf := nil;
        if (not FClosed) then
          FRecvEvent.ResetEvent;
        Exit;
      end;

      if FClosed then Exit(nil);   // 종료 + 버퍼 비움 = 진짜 EOF

      // 데이터 없음 → 다음 도착을 기다리기 위해 리셋(적재/종료도 lock 안에서 SetEvent)
      FRecvEvent.ResetEvent;
    finally
      FRecvLock.Leave;
    end;

    if (ATimeoutMs <= 0) then
      LRemain := INFINITE
    else
    begin
      LNow := TThread.GetTickCount64;
      if (LNow >= LDeadline) then Exit(nil);   // 진짜 타임아웃
      LRemain := Cardinal(LDeadline - LNow);
    end;

    if (FRecvEvent.WaitFor(LRemain) = wrTimeout) then
      Exit(nil);
    // 시그널됨 → 루프 재진입하여 버퍼/종료 재확인(빈 깨움이면 다시 대기)
  end;
end;

function TTcpConnection.ReceiveSync(const ACount: Integer; const ATimeoutMs: Integer): TBytes;
var
  LStart, LElapsed: UInt64;
  LWait: Cardinal;
begin
  Result := nil;
  if (ACount <= 0) then
    Exit;

  LStart := TThread.GetTickCount64;

  while True do
  begin
    FRecvLock.Enter;
    try
      if (Length(FRecvBuf) >= ACount) then
      begin
        Result := Copy(FRecvBuf, 0, ACount);
        FRecvBuf := Copy(FRecvBuf, ACount, MaxInt);  // 나머지 보존
        if (Length(FRecvBuf) = 0) and (not FClosed) then
          FRecvEvent.ResetEvent;
        Exit;
      end;

      if FClosed then Exit(nil);   // 부분 바이트는 FRecvBuf 에 그대로 보존

      // 아직 부족 -> 다음 도착 대기를 위해 리셋(적재는 lock 안에서 SetEvent)
      FRecvEvent.ResetEvent;
    finally
      FRecvLock.Leave;
    end;

    if (ATimeoutMs <= 0) then
      LWait := INFINITE
    else
    begin
      LElapsed := TThread.GetTickCount64 - LStart;
      if (LElapsed >= UInt64(ATimeoutMs)) then Exit(nil);
      LWait := Cardinal(UInt64(ATimeoutMs) - LElapsed);
    end;

    FRecvEvent.WaitFor(LWait);
  end;
end;

{$ENDREGION}

{$REGION 'TTcpClient'}

constructor TTcpClient.Create(const ASsl: Boolean; const AIoThreads: Integer);
begin
  inherited Create(AIoThreads, ASsl);   // 베이스 생성자가 StartLoop 자동 호출

  FConnLock := TSafeObject.Create;
  FReconnectIntervalMs := 1000;
  FMaxReconnectAttempts := 0;

  // 주의: 기본으로 서버 인증서(체인과 호스트 이름·IP)를 검증한다 — 끄면 경로 중간의 누구든 서버 행세를 한다.
  //   사설 CA 는 TrustedCaPem 으로 더하고, 끄려면 VerifyCert := False 를 명시한다. 평문 소켓에는 영향이 없다.
  SetVerifyCert(True);
end;

procedure TTcpClient.BeforeDestruction;
begin
  // 주의: 베이스의 BeforeDestruction 이 StopLoop → CloseAll 로 연결을 닫고, 그 끊김이
  //   LogicDisconnected → _ScheduleReconnect 로 간다. Destroy 에서 표시를 세우면 이미 늦어,
  //   해제 중인 객체(RefCount 0)를 붙잡은 재연결 스레드가 떠서 나중에 해제된 메모리를 만진다.
  FConnLock.Enter;
  try
    FDestroying := True;
    FWaitForDisconnect := True;
  finally
    FConnLock.Leave;
  end;

  inherited BeforeDestruction;
end;

destructor TTcpClient.Destroy;
begin
  // 더 이상 재연결하지 않도록 표시 후 현재 연결 종료
  FConnLock.Enter;
  try
    FDestroying := True;
  finally
    FConnLock.Leave;
  end;

  FWaitForDisconnect := True;
  Disconnect;

  // 주의: 연결은 소켓보다 먼저 놓는다 — 소켓이 풀린 뒤 연결의 소멸자가 돌면 안 된다
  FConnLock.Enter;
  try
    FLastConnection := nil;
  finally
    FConnLock.Leave;
  end;

  inherited Destroy;
end;

function TTcpClient.CreateConnection(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectCb: TConnectionCallback): IConnection;
begin
  Result := TTcpConnection.Create(AOwner, AClientSocket, AConnectType, AConnectCb);
  if FDeferTls then
    (Result as TTcpConnection).SetSslDeferred;
end;

procedure TTcpClient.SetDeferTls(const AValue: Boolean);
begin
  FDeferTls := AValue;
end;

function TTcpClient._TlsFail(const AReason: string): Boolean;
begin
  FLastTlsError := AReason;
  Result := False;
end;

function TTcpClient.UpgradeToTLS(const ATimeoutMs: Integer): Boolean;
var
  LConn: IConnection;
  LObj: TTcpConnection;
  LTimedOut: Boolean;
begin
  FLastTlsError := '';

  // 평문으로 만든 소켓에는 TLS 컨텍스트가 없다 — 승격을 시작하면 없는 SSL 객체를 읽는다
  if not Ssl then
    Exit(_TlsFail('TLS is not enabled: create the client with ASsl = True and defer TLS (SetDeferTls) to use STARTTLS.'));

  LConn := _CurrentConn;
  if (LConn = nil) or (LConn.ConnectStatus <> csConnected) then
    Exit(_TlsFail('Not connected.'));

  LObj := LConn as TTcpConnection;
  if LObj.SslActive then
    Exit(_TlsFail('TLS is already active on this connection.'));

  UpgradeConnTLS(LConn);
  // 확인과 시작 사이에 끊겼으면 끊김 처리가 승격 표시를 못 봤을 수 있다
  if (LConn.ConnectStatus = csClosed) then
    LObj.AbortTlsUpgrade;

  Result := LObj.WaitTlsUpgrade(ATimeoutMs, LTimedOut);
  if Result then
    Exit;

  if LTimedOut then
  begin
    LConn.Close;
    Exit(_TlsFail(Format('TLS handshake did not finish within %d ms.', [ATimeoutMs])));
  end;

  Result := _TlsFail('TLS handshake failed or the connection was closed.');
end;

function TTcpClient._CurrentConn: IConnection;
begin
  FConnLock.Enter;
  try
    Result := FConnection;
  finally
    FConnLock.Leave;
  end;
end;

function TTcpClient._DrainConn: IConnection;
begin
  FConnLock.Enter;
  try
    Result := FConnection;
    if (Result = nil) then
      Result := FLastConnection;
  finally
    FConnLock.Leave;
  end;
end;

procedure TTcpClient._RawConnect(const ACallback: TConnectionCallback);
begin
  // 익명 메서드 안에서 inherited 호출 불가하므로 별도 메서드로 우회
  inherited Connect(FHost, FPort, ACallback);
end;

procedure TTcpClient.LogicConnected(const AConnection: IConnection);
begin
  FConnLock.Enter;
  try
    FConnection := AConnection;
    FLastConnection := nil;
    FReconnectAttempt := 0;
    FReconnecting := False;
  finally
    FConnLock.Leave;
  end;

  if Assigned(FOnConnected) then
    FOnConnected();
end;

procedure TTcpClient.LogicDisconnected(const AConnection: IConnection);
var
  LWasCurrent: Boolean;
begin
  (AConnection as TTcpConnection).MarkClosed;

  FConnLock.Enter;
  try
    LWasCurrent := (FConnection = AConnection);
    if LWasCurrent then
    begin
      FConnection := nil;
      if not FDestroying then
        FLastConnection := AConnection;
    end;
  finally
    FConnLock.Leave;
  end;

  if LWasCurrent then
  begin
    if Assigned(FOnDisconnected) then
      FOnDisconnected();

    _ScheduleReconnect;
  end;
end;

procedure TTcpClient.LogicReceived(const AConnection: IConnection; const ABuf: Pointer; const ALen: Integer);
begin
  (AConnection as TTcpConnection).ParseRecvData(ABuf, ALen);
end;

function TTcpClient.HasReceiveHandler: Boolean;
begin
  Result := Assigned(FOnReceived);
end;

function TTcpClient.CurrentConnection: IConnection;
begin
  Result := _DrainConn;
end;

procedure TTcpClient.DispatchReceived(const AData: TBytes);
begin
  if Assigned(FOnReceived) then
    FOnReceived(AData);
end;

function TTcpClient.CurrentConn: IConnection;
begin
  Result := _CurrentConn;
end;

procedure TTcpClient._ReconnectCb(const AConnection: IConnection; const ASuccess: Boolean);
begin
  // 성공이면 LogicConnected 가 카운터 리셋 + OnConnected 처리
  if ASuccess then Exit;

  FConnLock.Enter;
  try
    FReconnecting := False;
  finally
    FConnLock.Leave;
  end;

  _ScheduleReconnect;   // 다음 회차(횟수 체크는 내부에서)
end;

procedure TTcpClient._ScheduleReconnect;
var
  LAttempt: Integer;
  LFireFailed, LDoSchedule: Boolean;
  LSelfIntf: ITcpClient;   // 지연 스레드 동안 인스턴스 수명 유지(클로저 캡처)
begin
  LFireFailed := False;
  LDoSchedule := False;
  LAttempt := 0;

  FConnLock.Enter;
  try
    if FDestroying or FWaitForDisconnect or (not FAutoReconnect) then
      Exit;

    if (FMaxReconnectAttempts > 0) and (FReconnectAttempt >= FMaxReconnectAttempts) then
      LFireFailed := True
    else
    if (not FReconnecting) then
    begin
      FReconnecting := True;
      Inc(FReconnectAttempt);
      LAttempt := FReconnectAttempt;
      LDoSchedule := True;
    end;
  finally
    FConnLock.Leave;
  end;

  // 콜백은 락 밖에서 발화
  if LFireFailed then
  begin
    if Assigned(FOnReconnectFailed) then
      FOnReconnectFailed();

    Exit;
  end;

  if not LDoSchedule then
    Exit;

  if Assigned(FOnReconnecting) then
    FOnReconnecting(LAttempt);

  LSelfIntf := Self;

  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(FReconnectIntervalMs);

      // 대기 중 사용자가 끊었거나 이미 연결되었으면 중단
      if FWaitForDisconnect or GetConnected then
      begin
        FConnLock.Enter;
        try
          FReconnecting := False;
        finally
          FConnLock.Leave;
        end;

        LSelfIntf := nil;
        Exit;
      end;

      _RawConnect(_ReconnectCb);

      LSelfIntf := nil;
    end).Start;
end;

procedure TTcpClient.Connect(const AHost: string; const APort: Word; const ACallback: TTcpConnectCallback);
var
  LCallback: TTcpConnectCallback;
begin
  if GetConnected then
  begin
    if Assigned(ACallback) then
      ACallback(False);

    Exit;
  end;

  FConnLock.Enter;
  try
    FHost := AHost;
    FPort := APort;
    FLastConnection := nil;
    FWaitForDisconnect := False;
    FReconnectAttempt := 0;
    FReconnecting := False;
  finally
    FConnLock.Leave;
  end;

  LCallback := ACallback;

  _RawConnect(
    procedure(const AConnection: IConnection; const ASuccess: Boolean)
    begin
      // 성공 시 LogicConnected 가 이미 FConnection/OnConnected 처리(SSL 은 핸드셰이크 후)
      if Assigned(LCallback) then
        LCallback(ASuccess);
    end);
end;

function TTcpClient.ConnectSync(const AHost: string; const APort: Word; const ATimeoutMs: Integer): Boolean;
var
  LSig: ISyncSignal;
begin
  LSig := TSyncSignal.Create;

  Connect(AHost, APort,
    procedure(const ASuccess: Boolean)
    begin
      LSig.Signal(ASuccess);   // LSig 캡처 -> 콜백이 객체 수명 유지
    end);

  LSig.WaitDone(ATimeoutMs);

  Result := LSig.Success and GetConnected;
end;

procedure TTcpClient.Disconnect;
var
  LConn: IConnection;
begin
  FConnLock.Enter;
  try
    FWaitForDisconnect := True;
    LConn := FConnection;
  finally
    FConnLock.Leave;
  end;

  if (LConn <> nil) then
    LConn.Close;
end;

procedure TTcpClient.ShutdownSend;
var
  LConn: IConnection;
begin
  LConn := _CurrentConn;
  // 송신 방향만 종료(FIN). 수신은 열어둬 보낸 데이터를 flush 하고 상대 종료를 기다릴 수 있게 함.
  // (SD_BOTH 는 로컬 수신을 즉시 0으로 만들어 flush 전 closesocket 경쟁 → 업로드 데이터 절단)
  if (LConn = nil) or (LConn.Socket = INVALID_SOCKET) then
    Exit;

  // TLS 면 close_notify 를 먼저 보내고, 그것이 나간 뒤에 FIN 을 보낸다
  (LConn as TTcpConnection).SendCloseNotify(
    procedure(const AConnection: IConnection; const ASuccess: Boolean)
    begin
      (AConnection as TConnectionBase).ShutdownSend;
    end);
end;

procedure TTcpClient.Send(const AData: TBytes; const ACallback: TTcpSendCallback);
var
  LConn: IConnection;
  LCallback: TTcpSendCallback;
begin
  LConn := _CurrentConn;
  if (LConn = nil) then
  begin
    if Assigned(ACallback) then
      ACallback(False);

    Exit;
  end;

  LCallback := ACallback;
  LConn.SendBytes(AData,
    procedure(const AConnection: IConnection; const ASuccess: Boolean)
    begin
      if Assigned(LCallback) then
        LCallback(ASuccess);
    end);
end;

procedure TTcpClient.Send(const AData: Pointer; const ACount: NativeInt; const ACallback: TTcpSendCallback);
var
  LBytes: TBytes;
begin
  if (ACount <= 0) then
  begin
    if Assigned(ACallback) then
      ACallback(True);

    Exit;
  end;

  SetLength(LBytes, ACount);
  if (ACount > 0) then
    Move(AData^, LBytes[0], ACount);

  Send(LBytes, ACallback);
end;

procedure TTcpClient.Send(const AData: string; const ACallback: TTcpSendCallback);
begin
  Send(TEncoding.UTF8.GetBytes(AData), ACallback);
end;

function TTcpClient.SendSync(const AData: TBytes; const ATimeoutMs: Integer): Boolean;
var
  LSig: ISyncSignal;
begin
  LSig := TSyncSignal.Create;

  Send(AData,
    procedure(const ASuccess: Boolean)
    begin
      LSig.Signal(ASuccess);
    end);

  LSig.WaitDone(ATimeoutMs);

  Result := LSig.Success;
end;

function TTcpClient.ReceiveSync(const ATimeoutMs: Integer): TBytes;
var
  LConn: IConnection;
begin
  LConn := _DrainConn;
  if (LConn = nil) then Exit(nil);

  Result := (LConn as TTcpConnection).ReceiveSync(ATimeoutMs);
end;

function TTcpClient.ReceiveSync(const ACount: Integer; const ATimeoutMs: Integer): TBytes;
var
  LConn: IConnection;
begin
  LConn := _DrainConn;
  if (LConn = nil) then
    Exit(nil);

  Result := (LConn as TTcpConnection).ReceiveSync(ACount, ATimeoutMs);
end;

function TTcpClient.GetConnected: Boolean;
var
  LConn: IConnection;
begin
  LConn := _CurrentConn;
  Result := (LConn <> nil) and (LConn.ConnectStatus = csConnected);
end;

function TTcpClient.GetHost: string;
begin
  Result := FHost;
end;

function TTcpClient.GetPort: Word;
begin
  Result := FPort;
end;

function TTcpClient.GetSsl: Boolean;
begin
  // 주의: 여기서 Ssl 이라고 쓰면 이 클래스가 다시 선언한 Ssl 프로퍼티(= 이 함수)라 끝없이 돈다
  Result := inherited GetSsl;
end;

function TTcpClient.GetVerifyCert: Boolean;
begin
  Result := FVerifyCert;
end;

procedure TTcpClient.SetVerifyCert(const AValue: Boolean);
begin
  FVerifyCert := AValue;
  inherited SetVerifyCert(AValue);   // TOpenSslSocket.SetVerifyCert (Ssl 아니면 no-op)
end;

function TTcpClient.GetTrustedCaPem: string;
begin
  Result := FTrustedCaPem;
end;

procedure TTcpClient.SetTrustedCaPem(const AValue: string);
begin
  FTrustedCaPem := AValue;
  AddTrustedCa(AValue);   // Ssl 아니거나 빈 값이면 아무 일도 하지 않는다
end;

function TTcpClient.GetLastTlsError: string;
begin
  Result := FLastTlsError;
end;

function TTcpClient.GetAutoReconnect: Boolean;
begin
  Result := FAutoReconnect;
end;

procedure TTcpClient.SetAutoReconnect(const AValue: Boolean);
begin
  FAutoReconnect := AValue;
end;

function TTcpClient.GetMaxReconnectAttempts: Integer;
begin
  Result := FMaxReconnectAttempts;
end;

procedure TTcpClient.SetMaxReconnectAttempts(const AValue: Integer);
begin
  FMaxReconnectAttempts := AValue;
end;

function TTcpClient.GetReconnectIntervalMs: Integer;
begin
  Result := FReconnectIntervalMs;
end;

procedure TTcpClient.SetReconnectIntervalMs(const AValue: Integer);
begin
  FReconnectIntervalMs := AValue;
end;

function TTcpClient.GetOnConnected: TTcpNotifyProc;
begin
  Result := FOnConnected;
end;

procedure TTcpClient.SetOnConnected(const AValue: TTcpNotifyProc);
begin
  FOnConnected := AValue;
end;

function TTcpClient.GetOnReceived: TTcpDataProc;
begin
  Result := FOnReceived;
end;

procedure TTcpClient.SetOnReceived(const AValue: TTcpDataProc);
begin
  FOnReceived := AValue;
end;

function TTcpClient.GetOnDisconnected: TTcpNotifyProc;
begin
  Result := FOnDisconnected;
end;

procedure TTcpClient.SetOnDisconnected(const AValue: TTcpNotifyProc);
begin
  FOnDisconnected := AValue;
end;

function TTcpClient.GetOnReconnecting: TTcpReconnectProc;
begin
  Result := FOnReconnecting;
end;

procedure TTcpClient.SetOnReconnecting(const AValue: TTcpReconnectProc);
begin
  FOnReconnecting := AValue;
end;

function TTcpClient.GetOnReconnectFailed: TTcpNotifyProc;
begin
  Result := FOnReconnectFailed;
end;

procedure TTcpClient.SetOnReconnectFailed(const AValue: TTcpNotifyProc);
begin
  FOnReconnectFailed := AValue;
end;

{$ENDREGION}

end.
