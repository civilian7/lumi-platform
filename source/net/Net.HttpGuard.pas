{******************************************************************************}
{                                                                              }
{       HTTP/소켓 서버 운영 보호기 — per-IP 연결 제한, graceful shutdown        }
{                                                                              }
{******************************************************************************}
unit Net.HttpGuard;

(*
  운영 환경에서 흔히 필요한 보호 장치를 묶은 보조 클래스.

  THttpGuard:
    - per-IP 동시 연결 제한 (slowloris/DoS 1차 방어)
    - 연결 이벤트(OnConnected/OnDisconnected) 자동 hook 으로 카운팅
    - 임계 초과 시 즉시 Disconnect

  사용:
    var Guard := THttpGuard.Create;
    Guard.MaxConnectionsPerIp := 50;
    Guard.AttachTo(MyServer);
    ...
    MyServer.Start(...);

  주의: AttachTo 는 기존 OnConnected/OnDisconnected 이벤트를 chain(보관 + 다음 호출).
  여러 Guard 를 동시에 attach 해도 안전.
*)

interface

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,

  Net.Socket.Base;
{$ENDREGION}

type
  /// <summary>per-IP 연결 카운터 + 임계 초과 시 자동 차단.</summary>
  THttpGuard = class
  strict private
    FLock: TCriticalSection;
    FIpCount: TDictionary<string, Integer>;
    FMaxPerIp: Integer;
    FAttached: Boolean;
    FPrevOnConnected: TSocketConnectEvent;
    FPrevOnDisconnected: TSocketConnectEvent;
    FBlocked: Int64;             // 누적 차단 수
    FShuttingDown: Integer;      // 0/1 — Graceful shutdown 모드 플래그
    procedure HookOnConnected(const Sender: TObject; const AConnection: IConnection);
    procedure HookOnDisconnected(const Sender: TObject; const AConnection: IConnection);
  public
    constructor Create;
    destructor  Destroy; override;

    /// <summary>서버에 부착(기존 이벤트 핸들러는 chain).</summary>
    procedure AttachTo(const AServer: TSocketBase);
    /// <summary>부착 해제(기존 핸들러 복원).</summary>
    procedure Detach(const AServer: TSocketBase);

    /// <summary>현재 IP의 동시 연결 수.</summary>
    function  CountForIp(const AIp: string): Integer;
    /// <summary>총 IP 종류 수(현재 연결된 고유 IP).</summary>
    function  IpCount: Integer;
    /// <summary>누적 차단 수.</summary>
    function  BlockedCount: Int64;

    /// <summary>IP당 동시 연결 상한. 0 또는 음수면 무제한.</summary>
    property MaxConnectionsPerIp: Integer read FMaxPerIp write FMaxPerIp;

    /// <summary>
    ///   Graceful shutdown 모드 진입. 이후 신규 연결은 즉시 차단(Disconnect)되어
    ///   서버가 새 트래픽을 받지 않게 된다. 활성 연결은 자연 종료를 기다린다.
    ///   GracefulShutdown 헬퍼와 함께 사용.
    /// </summary>
    procedure BeginShutdown;
    /// <summary>Graceful shutdown 모드 해제(취소 시).</summary>
    procedure CancelShutdown;
    /// <summary>Shutdown 모드 여부.</summary>
    function  ShuttingDown: Boolean;
  end;

/// <summary>
///   Graceful shutdown 헬퍼.
///   1) Guard.BeginShutdown 로 신규 연결 차단
///   2) Server.ConnectionsCount = 0 이 될 때까지 폴링(deadline 까지)
///   3) AThenStop=True 면 server.Stop 호출
///   반환: True=정상 drain, False=timeout(잔여 연결 강제 stop)
/// </summary>
function GracefulShutdown(const AServer: TSocketBase; const AGuard: THttpGuard;
  const ATimeoutMs: Integer = 30000; const AThenStop: Boolean = True): Boolean;

implementation

const
  /// <summary>이 연결을 per-IP 카운터에 실제로 <b>더했는지</b> 표시하는 연결 값 이름.</summary>
  /// <remarks>주의: 차단된 연결과 허용된 연결을 종료 시점에 구별하는 유일한 근거다.</remarks>
  GUARD_COUNTED = 'sc.guard.counted';

{ THttpGuard }

constructor THttpGuard.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FIpCount := TDictionary<string, Integer>.Create;
  FMaxPerIp := 100;   // 합리적 기본값
end;

destructor THttpGuard.Destroy;
begin
  FreeAndNil(FIpCount);
  FreeAndNil(FLock);
  inherited;
end;

procedure THttpGuard.AttachTo(const AServer: TSocketBase);
begin
  if (AServer = nil) then
    raise Exception.Create('THttpGuard.AttachTo: server is nil');
  if FAttached then
    raise Exception.Create('THttpGuard already attached');

  FPrevOnConnected := AServer.OnConnected;
  FPrevOnDisconnected := AServer.OnDisconnected;
  AServer.OnConnected := HookOnConnected;
  AServer.OnDisconnected := HookOnDisconnected;
  FAttached := True;
end;

procedure THttpGuard.Detach(const AServer: TSocketBase);
begin
  if not FAttached then Exit;
  if (AServer <> nil) then
  begin
    AServer.OnConnected := FPrevOnConnected;
    AServer.OnDisconnected := FPrevOnDisconnected;
  end;
  FAttached := False;
end;

procedure THttpGuard.HookOnConnected(const Sender: TObject;
  const AConnection: IConnection);
var
  LIp: string;
  LCur, LMax: Integer;
  LBlock: Boolean;
begin
  // Graceful shutdown 중이면 신규 연결 즉시 차단(통계: 차단 카운트에 합산).
  if (AtomicCmpExchange(FShuttingDown, 0, 0) <> 0) then
  begin
    FLock.Enter;
    try Inc(FBlocked); finally FLock.Leave; end;
    try AConnection.Disconnect; except end;
    Exit;
  end;

  LBlock := False;
  if (AConnection <> nil) then
  begin
    LIp := AConnection.PeerAddr;
    LMax := FMaxPerIp;
    if (LIp <> '') and (LMax > 0) then
    begin
      FLock.Enter;
      try
        if not FIpCount.TryGetValue(LIp, LCur) then LCur := 0;
        if (LCur >= LMax) then
        begin
          LBlock := True;
          Inc(FBlocked);
        end
        else
        begin
          FIpCount.AddOrSetValue(LIp, LCur + 1);

          // 주의: <b>센 연결에만 표식을 남긴다.</b> 이것이 없으면 <c>HookOnDisconnected</c> 가
          //   <b>차단된 연결</b>까지 감소시켜, 올린 적 없는 카운터를 내린다 — 그러면 상한이
          //   위로 샌다.
          //   주의: 표식이 없으면 상한 3 에 동시 연결 8개를 걸 때 <b>5개가 응답</b>받는다.
          //     1·2·3 허용 → 4 차단 <b>그리고 감소</b> → 5 허용 → 6 차단·감소 → 7 허용 …
          //     즉 차단할 때마다 자리가 하나씩 다시 열려 상한이 사실상 무의미해진다.
          //   주의: 연결이 사라질 때 <c>Values</c> 도 함께 사라지므로 따로 지울 것이 없다.
          AConnection.Values[GUARD_COUNTED] := '1';
        end;
      finally
        FLock.Leave;
      end;
    end;
  end;

  if LBlock then
  begin
    // 임계 초과: 즉시 차단. 기존 OnConnected 는 호출하지 않음.
    try
      AConnection.Disconnect;
    except
    end;
    Exit;
  end;

  if Assigned(FPrevOnConnected) then
    FPrevOnConnected(Sender, AConnection);
end;

procedure THttpGuard.BeginShutdown;
begin
  AtomicExchange(FShuttingDown, 1);
end;

procedure THttpGuard.CancelShutdown;
begin
  AtomicExchange(FShuttingDown, 0);
end;

function THttpGuard.ShuttingDown: Boolean;
begin
  Result := AtomicCmpExchange(FShuttingDown, 0, 0) <> 0;
end;

procedure THttpGuard.HookOnDisconnected(const Sender: TObject;
  const AConnection: IConnection);
var
  LIp: string;
  LCur: Integer;
begin
  // 주의: <b>우리가 센 연결만 되돌린다.</b> 차단된 연결(카운터를 올린 적 없다)까지 내리면
  //   상한이 위로 샌다 — <c>HookOnConnected</c> 의 표식 주석 참조.
  // 주의: 표식 확인과 지우기·감소를 <b>한 잠금 안에서</b> 한다 — 끊김 통지가 두 번 오더라도 한 번만
  //   내린다. 표식을 밖에서 보면 두 통지가 모두 「센 연결」로 보고 카운터를 두 번 내려 상한이 샌다.
  if (AConnection <> nil) then
  begin
    LIp := AConnection.PeerAddr;
    FLock.Enter;
    try
      if AConnection.HasValue(GUARD_COUNTED) then
      begin
        AConnection.RemoveValue(GUARD_COUNTED);
        if (LIp <> '') and FIpCount.TryGetValue(LIp, LCur) then
        begin
          if (LCur <= 1) then
            FIpCount.Remove(LIp)
          else
            FIpCount.AddOrSetValue(LIp, LCur - 1);
        end;
      end;
    finally
      FLock.Leave;
    end;
  end;

  if Assigned(FPrevOnDisconnected) then
    FPrevOnDisconnected(Sender, AConnection);
end;

function THttpGuard.CountForIp(const AIp: string): Integer;
begin
  FLock.Enter;
  try
    if not FIpCount.TryGetValue(AIp, Result) then Result := 0;
  finally
    FLock.Leave;
  end;
end;

function THttpGuard.IpCount: Integer;
begin
  FLock.Enter;
  try
    Result := FIpCount.Count;
  finally
    FLock.Leave;
  end;
end;

function THttpGuard.BlockedCount: Int64;
begin
  FLock.Enter;
  try
    Result := FBlocked;
  finally
    FLock.Leave;
  end;
end;

function GracefulShutdown(const AServer: TSocketBase; const AGuard: THttpGuard;
  const ATimeoutMs: Integer; const AThenStop: Boolean): Boolean;
var
  LDeadline: UInt64;
  LRemaining: Int64;
begin
  if (AServer = nil) or (AGuard = nil) then
    raise Exception.Create('GracefulShutdown: server/guard nil');

  AGuard.BeginShutdown;
  LDeadline := GetTickCount64 + UInt64(ATimeoutMs);

  while True do
  begin
    if (AServer.ConnectionsCount <= 0) then Exit(True);
    LRemaining := Int64(LDeadline) - Int64(GetTickCount64);
    if (LRemaining <= 0) then Break;
    // 짧은 폴링(50ms) — 정상 drain 시 빠르게 반환, 부하 없게.
    Sleep(50);
  end;

  Result := AServer.ConnectionsCount <= 0;
  if AThenStop then
  begin
    // 잔여 강제 종료(인터페이스 메서드로 접근).
    var LSock: ISocket;
    if Supports(AServer, ISocket, LSock) then
      LSock.DisconnectAll;
  end;
end;

end.
