{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       Copyright (c) 2017 WiNDDRiVER(soulawing@gmail.com)                     }
{                                                                              }
{       Homepage: https://github.com/winddriver/Delphi-Cross-Socket            }
{                                                                              }
{******************************************************************************}
unit Net.Server;

interface

uses
  System.SysUtils,
  System.Classes,

  Net.SocketAPI,
  Net.Socket.Base,
  Net.SslSocket.Base,
  Net.SslSocket,
  Net.Acl,

  System.SyncObjsExt,
  System.TimerQueue;

type
  /// <summary>
  ///   연결 타임아웃 종료 원인.
  ///   <list type="bullet">
  ///     <item>ctrIdle — 최종 수신 후 무응답(끊긴 소켓 ghost). ping 후에도 응답 없음.</item>
  ///     <item>ctrAuth — 인증이 필요한데 제한 시간 내 로그인 미완료.</item>
  ///   </list>
  /// </summary>
  TConnTimeoutReason = (ctrIdle, ctrAuth);

  /// <summary>연결이 타임아웃으로 종료될 때 원인과 함께 통지하는 콜백(종료 직전 호출).</summary>
  TConnTimeoutEvent = reference to procedure(const AConnection: IConnection;
    const AReason: TConnTimeoutReason);

  /// <summary>ACL(블랙/화이트리스트)에 의해 연결이 거부될 때 통지(연결 종료 직전, IO 스레드).</summary>
  TConnRejectedEvent = reference to procedure(const AConnection: IConnection;
    const APeerAddr: string);

  /// <summary>
  ///   하트비트/타임아웃 설정. TPersistent 라 스트리밍/그룹 설정 가능.
  ///   - idle(ghost): Enabled 시 최종 수신 후 Interval ms 조용하면 ping → 추가 Timeout ms 안에
  ///     수신(pong/데이터) 없으면 ctrIdle 로 종료. 실제 ping/pong 은 프로토콜 서버가
  ///     DoHeartbeatPing 오버라이드 + MarkHeartbeatPong 으로 구현.
  ///   - auth: AuthTimeout>0 시 인증(Connection.Authenticated=False)이 CreateTime 후 AuthTimeout ms
  ///     안에 완료되지 않으면 ctrAuth 로 종료. Enabled 와 독립적으로 동작(둘 중 하나만 켜도 됨).
  /// </summary>
  THeartbeatOptions = class(TPersistent)
  private
    FEnabled: Boolean;
    FInterval: Cardinal;
    FTimeout: Cardinal;
    FAuthTimeout: Cardinal;
    FOnChange: TProc;
    procedure SetEnabled(const AValue: Boolean);
    procedure SetInterval(const AValue: Cardinal);
    procedure SetTimeout(const AValue: Cardinal);
    procedure SetAuthTimeout(const AValue: Cardinal);
    procedure Changed;
  public
    constructor Create;
    procedure Assign(ASource: TPersistent); override;
    /// <summary>변경 시 서버가 타이머를 재구성하기 위한 내부 콜백</summary>
    property OnChange: TProc read FOnChange write FOnChange;
  published
    /// <summary>idle ghost 감지(ping) 사용 여부(기본 False)</summary>
    property Enabled: Boolean read FEnabled write SetEnabled default False;
    /// <summary>idle 판정 주기 = 최종 수신 후 ping 까지 대기(ms, 기본 30000)</summary>
    property Interval: Cardinal read FInterval write SetInterval default 30000;
    /// <summary>ping 후 응답(pong/데이터) 미수신 ghost 판정 추가 시간(ms, 기본 10000)</summary>
    property Timeout: Cardinal read FTimeout write SetTimeout default 10000;
    /// <summary>인증 완료 제한 시간(ms). 0=비활성(기본). 초과 시 ctrAuth 로 종료.</summary>
    property AuthTimeout: Cardinal read FAuthTimeout write SetAuthTimeout default 0;
  end;

  /// <summary>수락 서버 인터페이스. TServer 가 구현한다.</summary>
  IServer = interface(ISslSocket)
  ['{DAEB2898-1EC4-4BCF-9BEB-078B582173AB}']
    /// <summary>Addr 속성의 읽기 구현.</summary>
    function GetAddr: string;
    /// <summary>Port 속성의 읽기 구현.</summary>
    function GetPort: Word;
    /// <summary>Active 속성의 읽기 구현. 리스닝 중이면 True.</summary>
    function GetActive: Boolean;

    /// <summary>Addr 속성의 쓰기 구현.</summary>
    procedure SetAddr(const Value: string);
    /// <summary>Port 속성의 쓰기 구현.</summary>
    procedure SetPort(const Value: Word);
    /// <summary>Active 속성의 쓰기 구현. True 면 Start, False 면 Stop 을 호출한다.</summary>
    procedure SetActive(const Value: Boolean);

    /// <summary>Heartbeat 속성의 읽기 구현.</summary>
    function GetHeartbeat: THeartbeatOptions;
    /// <summary>OnConnectionTimeout 속성의 읽기 구현.</summary>
    function GetOnConnectionTimeout: TConnTimeoutEvent;
    /// <summary>OnConnectionTimeout 속성의 쓰기 구현.</summary>
    procedure SetOnConnectionTimeout(const AValue: TConnTimeoutEvent);
    /// <summary>Acl 속성의 읽기 구현.</summary>
    function GetAcl: TIpAcl;
    /// <summary>OnConnectionRejected 속성의 읽기 구현.</summary>
    function GetOnConnectionRejected: TConnRejectedEvent;
    /// <summary>OnConnectionRejected 속성의 쓰기 구현.</summary>
    procedure SetOnConnectionRejected(const AValue: TConnRejectedEvent);

    /// <summary>Addr/Port 를 설정하고 자신을 반환(체이닝용). 예: Server.Listen('0.0.0.0', 8888).Start;</summary>
    function Listen(const AAddr: string; const APort: Word): IServer; overload;
    /// <summary>리스닝을 시작한다. 이미 리스닝 중이면 기존 리스너에 대해 ACallback 만 호출한다.</summary>
    procedure Start(const ACallback: TListenCallback = nil);
    /// <summary>리스닝과 모든 연결을 닫고 IO 루프를 멈춘다.</summary>
    procedure Stop;

    /// <summary>리스닝 주소. Start 전에 설정한다.</summary>
    property Addr: string read GetAddr write SetAddr;
    /// <summary>리스닝 포트. 0 으로 Start 하면 실제 배정된 포트로 갱신된다.</summary>
    property Port: Word read GetPort write SetPort;

    /// <summary>리스닝 중이면 True. 쓰면 Start/Stop 을 호출한다.</summary>
    property Active: Boolean read GetActive write SetActive;
    /// <summary>하트비트 설정(모든 서버 공통). 프로토콜 서버가 ping/pong 을 구현해야 동작.</summary>
    property Heartbeat: THeartbeatOptions read GetHeartbeat;
    /// <summary>연결이 idle/auth 타임아웃으로 종료될 때 원인과 함께 통지(종료 직전).</summary>
    property OnConnectionTimeout: TConnTimeoutEvent read GetOnConnectionTimeout write SetOnConnectionTimeout;

    /// <summary>IP 접근 제어(블랙/화이트리스트). 기본 Enabled=False(전부 허용). 수락 연결에만 적용.</summary>
    property Acl: TIpAcl read GetAcl;
    /// <summary>ACL 로 연결이 거부될 때 통지(종료 직전).</summary>
    property OnConnectionRejected: TConnRejectedEvent read GetOnConnectionRejected write SetOnConnectionRejected;
  end;

  /// <summary>수락 서버. 지정한 주소·포트에서 연결을 받고 ACL·하트비트·idle/auth 타임아웃을 관리한다.</summary>
  TServer = class(TSslSocket, IServer)
  private
    FPort: Word;
    FAddr: string;
    FStarted: Integer;
    FHeartbeat: THeartbeatOptions;
    FHeartbeatTimer: PTimer;
    FHeartbeatLock: ILockable;
    FOnConnectionTimeout: TConnTimeoutEvent;
    FAcl: TIpAcl;
    FOnConnectionRejected: TConnRejectedEvent;

    procedure ReconfigHeartbeat;
    procedure DoHeartbeat;
    procedure DoConnectionTimeout(const AConnection: IConnection; const AReason: TConnTimeoutReason);
    procedure _TimeoutClose(const AConnection: IConnection; const AReason: TConnTimeoutReason);
  protected
    { IServer's: protected, so a descendant in another unit (Net.HttpServer's THttpServer) implements it with them -
      Delphi takes an ancestor's private methods for that, the platform's compiler does not }
    function GetHeartbeat: THeartbeatOptions;
    function GetOnConnectionTimeout: TConnTimeoutEvent;
    procedure SetOnConnectionTimeout(const AValue: TConnTimeoutEvent);
    function GetAcl: TIpAcl;
    function GetOnConnectionRejected: TConnRejectedEvent;
    procedure SetOnConnectionRejected(const AValue: TConnRejectedEvent);
    function GetAddr: string;
    function GetPort: Word;
    function GetActive: Boolean;

    procedure SetAddr(const Value: string);
    procedure SetPort(const Value: Word);
    procedure SetActive(const Value: Boolean);
  protected
    function CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket;
      const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection; override;

    /// <summary>수락 연결 수립 시 ACL 검사 → 거부 IP 는 (TLS 핸드셰이크/콜백 전에) 즉시 종료.</summary>
    procedure TriggerConnected(const AConnection: IConnection); override;

    /// <summary>한 연결에 하트비트 ping 을 송신한다. 프로토콜 서버가 오버라이드(WS=ping프레임,
    ///   Packet=PING cmd). 송신했으면 True(응답 대기 시작). 기본은 False(하트비트 미지원).</summary>
    function DoHeartbeatPing(const AConnection: IConnection): Boolean; virtual;
  public
    constructor Create(const AIoThreads: Integer; const ASsl: Boolean); override;
    destructor Destroy; override;

    /// <summary>Addr/Port 를 설정하고 자신을 반환한다(체이닝용).</summary>
    function Listen(const AAddr: string; const APort: Word): IServer; overload;
    /// <summary>리스닝을 시작한다. 이미 리스닝 중이면 기존 리스너에 대해 ACallback 만 호출한다. 주의: 실패 시 AListen 은 nil 일 수 있다.</summary>
    procedure Start(const ACallback: TListenCallback = nil); virtual;
    /// <summary>리스닝과 모든 연결을 닫고 IO 루프를 멈춘다.</summary>
    procedure Stop; virtual;

    /// <summary>리스닝 주소. Start 전에 설정한다.</summary>
    property Addr: string read GetAddr write SetAddr;
    /// <summary>리스닝 포트. 0 으로 Start 하면 실제 배정된 포트로 갱신된다.</summary>
    property Port: Word read GetPort write SetPort;
    /// <summary>리스닝 중이면 True. 쓰면 Start/Stop 을 호출한다.</summary>
    property Active: Boolean read GetActive write SetActive;
    /// <summary>하트비트 옵션(모든 서버 공통). 프로토콜 서버가 ping/pong 을 구현해야 동작.</summary>
    property Heartbeat: THeartbeatOptions read GetHeartbeat;
    /// <summary>idle/auth 타임아웃으로 연결이 종료될 때 원인과 함께 통지(종료 직전).</summary>
    property OnConnectionTimeout: TConnTimeoutEvent read GetOnConnectionTimeout write SetOnConnectionTimeout;
  end;

implementation

{ THeartbeatOptions }

constructor THeartbeatOptions.Create;
begin
  inherited Create;
  FEnabled := False;
  FInterval := 30000;
  FTimeout := 10000;
  FAuthTimeout := 0;
end;

procedure THeartbeatOptions.Assign(ASource: TPersistent);
begin
  if (ASource is THeartbeatOptions) then
  begin
    FEnabled := THeartbeatOptions(ASource).FEnabled;
    FInterval := THeartbeatOptions(ASource).FInterval;
    FTimeout := THeartbeatOptions(ASource).FTimeout;
    FAuthTimeout := THeartbeatOptions(ASource).FAuthTimeout;
    Changed;
  end
  else
    inherited Assign(ASource);
end;

procedure THeartbeatOptions.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange();
end;

procedure THeartbeatOptions.SetEnabled(const AValue: Boolean);
begin
  if (FEnabled <> AValue) then
  begin
    FEnabled := AValue;
    Changed;
  end;
end;

procedure THeartbeatOptions.SetInterval(const AValue: Cardinal);
begin
  if (FInterval <> AValue) then
  begin
    FInterval := AValue;
    Changed;
  end;
end;

procedure THeartbeatOptions.SetTimeout(const AValue: Cardinal);
begin
  FTimeout := AValue;
end;

procedure THeartbeatOptions.SetAuthTimeout(const AValue: Cardinal);
begin
  if (FAuthTimeout <> AValue) then
  begin
    FAuthTimeout := AValue;
    Changed;   // 타이머 가동 여부/주기에 영향 → 재구성
  end;
end;

{ TServer }

constructor TServer.Create(const AIoThreads: Integer; const ASsl: Boolean);
begin
  inherited Create(AIoThreads, ASsl);
  FHeartbeatLock := TSafeObject.Create;
  FHeartbeat := THeartbeatOptions.Create;
  FHeartbeat.OnChange := ReconfigHeartbeat;
  FAcl := TIpAcl.Create;   // 기본 Enabled=False → 전부 허용(오버헤드 없음)
end;

destructor TServer.Destroy;
begin
  FHeartbeatLock.Enter;
  try
    if (FHeartbeatTimer <> nil) then
    begin
      TTimerQueue.Remove(FHeartbeatTimer);
      FHeartbeatTimer := nil;
    end;
  finally
    FHeartbeatLock.Leave;
  end;
  FreeAndNil(FHeartbeat);
  FreeAndNil(FAcl);
  inherited Destroy;
end;

function TServer.GetAcl: TIpAcl;
begin
  Result := FAcl;
end;

function TServer.GetOnConnectionRejected: TConnRejectedEvent;
begin
  Result := FOnConnectionRejected;
end;

procedure TServer.SetOnConnectionRejected(const AValue: TConnRejectedEvent);
begin
  FOnConnectionRejected := AValue;
end;

procedure TServer.TriggerConnected(const AConnection: IConnection);
begin
  // 수락된(서버) 연결만 ACL 검사. 거부 시 TLS 핸드셰이크/LogicConnected/OnConnected 전에 종료.
  if (FAcl <> nil) and FAcl.Enabled and (AConnection.ConnectType = ctAccept) then
  begin
    AConnection.UpdateAddr;   // PeerAddr 확보
    if not FAcl.IsAllowed(AConnection.PeerAddr) then
    begin
      if Assigned(FOnConnectionRejected) then
        FOnConnectionRejected(AConnection, AConnection.PeerAddr);
      // OnConnected 가 발화되지 않은 상태이므로 OnDisconnected 도 발화되지 않도록 CloseSilently.
      // (Close 를 쓰면 TriggerDisconnected → OnDisconnected 가 사용자 핸들러의
      //  "Connected ↔ Disconnected 짝맞춤" 가정을 깬다)
      (AConnection as TConnectionBase).CloseSilently;
      Exit;
    end;
  end;

  inherited TriggerConnected(AConnection);
end;

function TServer.GetHeartbeat: THeartbeatOptions;
begin
  Result := FHeartbeat;
end;

function TServer.GetOnConnectionTimeout: TConnTimeoutEvent;
begin
  Result := FOnConnectionTimeout;
end;

procedure TServer.SetOnConnectionTimeout(const AValue: TConnTimeoutEvent);
begin
  FOnConnectionTimeout := AValue;
end;

procedure TServer.DoConnectionTimeout(const AConnection: IConnection;
  const AReason: TConnTimeoutReason);
begin
  if Assigned(FOnConnectionTimeout) then
    FOnConnectionTimeout(AConnection, AReason);
end;

function TServer.DoHeartbeatPing(const AConnection: IConnection): Boolean;
begin
  Result := False;   // 기본: 하트비트 미지원(프로토콜 서버가 오버라이드)
end;

procedure TServer.ReconfigHeartbeat;
var
  LIdleOn: Boolean;
  LAuthOn: Boolean;
  LPeriod: Cardinal;
begin
  FHeartbeatLock.Enter;
  try
    if (FHeartbeatTimer <> nil) then
    begin
      TTimerQueue.Remove(FHeartbeatTimer);
      FHeartbeatTimer := nil;
    end;

    LIdleOn := FHeartbeat.Enabled and (FHeartbeat.Interval > 0);
    LAuthOn := (FHeartbeat.AuthTimeout > 0);

    // idle 또는 auth 중 하나라도 켜져 있으면 타이머 가동.
    // 주기는 두 관심 시간 중 작은 값으로 잡아 auth 타임아웃 정밀도를 확보한다.
    if LIdleOn or LAuthOn then
    begin
      if LIdleOn and LAuthOn and (FHeartbeat.AuthTimeout < FHeartbeat.Interval) then
        LPeriod := FHeartbeat.AuthTimeout
      else if LIdleOn then
        LPeriod := FHeartbeat.Interval
      else
        LPeriod := FHeartbeat.AuthTimeout;

      FHeartbeatTimer := TTimerQueue.New(LPeriod,
        procedure
        begin
          DoHeartbeat;
        end,
        LPeriod);
    end;
  finally
    FHeartbeatLock.Leave;
  end;
end;

procedure TServer.DoHeartbeat;
var
  LConns: TArray<IConnection>;
  LConn: IConnection;
  LObj: TConnectionBase;
  LNowTick: Int64;
  LIdleOn: Boolean;
  LInterval: Cardinal;
  LTimeout: Cardinal;
  LAuthTimeout: Cardinal;
  LIdleMs: Int64;
begin
  // 연결마다 Now(시스템 시각 변환)를 부르지 않고 tick 으로 잰다.
  LNowTick := Int64(TThread.GetTickCount64);
  LIdleOn := FHeartbeat.Enabled and (FHeartbeat.Interval > 0);
  LInterval := FHeartbeat.Interval;
  LTimeout := FHeartbeat.Timeout;
  LAuthTimeout := FHeartbeat.AuthTimeout;
  LConns := Connections;

  for LConn in LConns do
  begin
    // 주의: 한 연결의 처리(사용자 OnConnectionTimeout·DoHeartbeatPing)가 예외를 내도 나머지 연결은
    //   그대로 판정한다 — 빠져나가면 그 뒤 연결들은 이번 sweep 에서, 앞 연결이 매번 던지면 영영 판정받지 못한다.
    try
      if (LConn.ConnectStatus <> csConnected) then Continue;
      LObj := LConn as TConnectionBase;

      // 판정 2: 인증 타임아웃 — 미인증 연결이 생성 후 제한 시간 초과(원인이 다르므로 idle 보다 먼저).
      if (LAuthTimeout > 0) and (not LConn.Authenticated) then
      begin
        if (LNowTick - LObj.CreateTick >= LAuthTimeout) then
        begin
          _TimeoutClose(LConn, ctrAuth);
          Continue;
        end;
      end;

      if not LIdleOn then Continue;

      // 판정 1: idle/ghost — 최종 수신 시각 기준.
      LIdleMs := LNowTick - LObj.LastReceivedTick;

      if LObj.HeartbeatAwaiting then
      begin
        // ping 송신 후 응답 대기. 최근 수신(pong/데이터)이 있으면 살아있는 것으로 보고 대기 해제.
        if (LIdleMs < LInterval) then
        begin
          LObj.MarkHeartbeatPong;
        end
        else
        if (LTimeout > 0) and (LIdleMs >= Int64(LInterval) + LTimeout) then
        begin
          // ping 후에도 Timeout 동안 무응답 → ghost
          _TimeoutClose(LConn, ctrIdle);
        end;
      end
      else
      if (LIdleMs >= LInterval) then
      begin
        // 최종 수신 후 Interval 조용 → 살아있는지 ping 으로 확인
        if DoHeartbeatPing(LConn) then
        begin
          LObj.SetHeartbeatSent;
        end;
      end;
    except
      on E: Exception do
      begin
        _Log('Heartbeat sweep: %s: %s', [E.ClassName, E.Message]);
      end;
    end;
  end;
end;

procedure TServer._TimeoutClose(const AConnection: IConnection; const AReason: TConnTimeoutReason);
begin
  // 주의: 우아한 종료(Disconnect)가 아니라 Close 로 닫는다 — Disconnect 는 상태를 csDisconnected 로
  //   두고 상대의 응답을 기다리는데, 시한을 넘긴 상대는 바로 그 응답을 하지 않는 쪽이라 연결이 반쯤
  //   닫힌 채 남는다. sweep 은 csConnected 만 보므로 다시 회수되지도 않는다.
  //   통지가 예외를 내도 닫는 것은 거르지 않는다.
  try
    DoConnectionTimeout(AConnection, AReason);
  finally
    AConnection.Close;
  end;
end;

function TServer.CreateConnection(const AOwner: TSocketBase;
  const AClientSocket: TSocket; const AConnectType: TConnectType;
  const AConnectCb: TConnectionCallback): IConnection;
begin
  Result := TSslConnection.Create(AOwner, AClientSocket, AConnectType, AConnectCb);
end;

function TServer.GetActive: Boolean;
begin
  Result := (AtomicCmpExchange(FStarted, 0, 0) = 1);
end;

function TServer.GetAddr: string;
begin
  Result := FAddr;
end;

function TServer.GetPort: Word;
begin
  Result := FPort;
end;

procedure TServer.SetActive(const Value: Boolean);
begin
  if Value then
    Start
  else
    Stop;
end;

procedure TServer.SetAddr(const Value: string);
begin
  FAddr := Value;
end;

procedure TServer.SetPort(const Value: Word);
begin
  FPort := Value;
end;

function TServer.Listen(const AAddr: string; const APort: Word): IServer;
begin
  FAddr := AAddr;
  FPort := APort;
  Result := Self;
end;

procedure TServer.Start(const ACallback: TListenCallback);
var
  LListenArr: TArray<IListen>;
  LListen: IListen;
begin
  if (AtomicCmpExchange(FStarted, 0, 0) = 1) then
  begin
    if Assigned(ACallback) then
    begin
      LListenArr := Listens;
      for LListen in LListenArr do
        ACallback(LListen, True);
    end;

    Exit;
  end;

  StartLoop;

  Listen(FAddr, FPort,
    procedure(const AListen: IListen; const ASuccess: Boolean)
    begin
      if ASuccess then
        AtomicExchange(FStarted, 1);

      // 임의 포트를 리스닝한 경우
      // 리스닝 성공 후 실제 포트를 가져옴
      // 주의: 실패 콜백의 AListen 은 nil 일 수 있다 — 성공일 때만 읽는다.
      if ASuccess and Assigned(AListen) and (FPort = 0) then
        FPort := AListen.LocalPort;

      if Assigned(ACallback) then
        ACallback(AListen, ASuccess);
    end);
end;

procedure TServer.Stop;
begin
  CloseAll;
  StopLoop;
  AtomicExchange(FStarted, 0);
end;

end.
