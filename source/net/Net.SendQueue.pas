{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       연결별 송신 직렬화 큐 — 모든 프로토콜 공용                               }
{                                                                              }
{******************************************************************************}
unit Net.SendQueue;

{
  TSendQueue: 한 연결의 송신을 메시지 단위 잡으로 직렬화한다. 항상 한 잡만 in-flight 이며
  나머지는 FIFO 로 대기 → (1) 동시 송신 순서 보장, (2) 분할 메시지 인터리브 방지(WS RFC 6455 §5.4),
  (3) WSASD 중첩으로 인한 nonpaged 메모리 고갈/스트림 교차 방지.

  사용법: Enqueue(잡). 잡은 자신의 비동기 송신을 시작하고, 완료(성공/실패) 시 반드시 Complete 를
  정확히 한 번 호출해야 한다. 연결 종료 시 Clear 로 대기 잡(=캡처된 버퍼 ref)을 즉시 폐기한다.
  폐기되는 잡의 실패 통지·회계 정리는 Enqueue 에 함께 넘긴 취소 프로시저가 맡는다(Clear 가 락 밖에서 부른다).

  (구 Net.WebSocketParser 의 TWsSendQueue 를 프로토콜 중립으로 일반화한 것)
}

interface

{$REGION 'uses'}
uses
  System.Generics.Collections,

  System.SyncObjsExt;
{$ENDREGION}

type
  /// <summary>송신 큐 잡. 실행되면 자신의 송신을 시작하고, 완료 시 큐의 Complete 를 정확히 한 번 호출해야 한다.</summary>
  TSendJob = reference to procedure;

  /// <summary>연결별 송신 직렬화 큐(자기완결: 락/펌프 상태를 내부에 캡슐화).</summary>
  TSendQueue = class
  strict private
    type
      TItem = record
        Job: TSendJob;
        Cancel: TSendJob;   // Clear 로 실행 없이 버려질 때 부른다(nil 가능)
      end;
  strict private
    FLock: ILockable;
    FQueue: TQueue<TItem>;
    FBusy: Boolean;       // 잡 실행/진행 중
    FPumping: Boolean;    // 펌프 재진입 가드
    FPumpAgain: Boolean;  // 동기 완료 시 다음 잡 루프 신호
    procedure _Pump;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>잡을 큐에 넣는다. 유휴 상태면 즉시 펌프를 시작한다(스레드 안전).</summary>
    /// <param name="AJob">실행할 잡. 완료 시 Complete 를 정확히 한 번 부른다.</param>
    /// <param name="ACancel">실행되지 못하고 Clear 로 버려지면 대신 부를 프로시저(실패 통지·대기 바이트 회계). nil 이면 부르지 않는다.</param>
    procedure Enqueue(const AJob: TSendJob; const ACancel: TSendJob = nil);
    /// <summary>현재 실행 중인 잡이 완료됐음을 알린다. 다음 잡을 진행시킨다.</summary>
    procedure Complete;
    /// <summary>대기 중인 잡을 모두 폐기한다(연결 종료 시 버퍼 ref 즉시 해제). in-flight 잡에는 영향 없음.</summary>
    /// <remarks>버린 잡마다 Enqueue 에 넘긴 취소 프로시저를 락 밖에서 부른다. 취소가 예외를 내도
    ///   나머지를 모두 부른 뒤 첫 예외를 다시 던진다.</remarks>
    procedure Clear;
  end;

implementation

constructor TSendQueue.Create;
begin
  inherited Create;
  FLock := TSafeObject.Create;   // 재진입(TMonitor) 락
  FQueue := TQueue<TItem>.Create;
end;

destructor TSendQueue.Destroy;
begin
  FQueue.Free;
  inherited;
end;

procedure TSendQueue.Enqueue(const AJob, ACancel: TSendJob);
var
  LItem: TItem;
begin
  LItem.Job := AJob;
  LItem.Cancel := ACancel;
  FLock.Enter;
  try
    FQueue.Enqueue(LItem);
    if FBusy then Exit;
    FBusy := True;
  finally
    FLock.Leave;
  end;
  _Pump;
end;

procedure TSendQueue._Pump;
var
  LJob: TSendJob;
  LContinue: Boolean;
  LFailed: Boolean;
  LError: TObject;
begin
  LError := nil;
  // 락 횟수 최소화: 잡당 lock enter/leave = 2회 (진입 + 사후). 기존 4회 → 50% 감소.
  // 진입 가드 + 첫 잡 dequeue 를 한 임계영역에서 처리.
  FLock.Enter;
  try
    if FPumping then Exit;
    if (FQueue.Count = 0) then
    begin
      FBusy := False;
      Exit;
    end;
    FPumping := True;
    LJob := FQueue.Dequeue().Job;
    FPumpAgain := False;
  finally
    FLock.Leave;
  end;

  while True do
  begin
    // 락 밖에서 잡 실행: 완료 시 반드시 Complete 가 한 번 호출됨.
    // 주의: 잡이 예외로 빠지면 Complete 가 오지 않으므로 끝난 것으로 보고 다음 잡으로 넘어간다 —
    //   그러지 않으면 FPumping/FBusy 가 선 채로 남아 이 연결의 송신이 영영 멈춘다. 첫 예외는
    //   펌프를 정리한 뒤 호출자에게 다시 던진다. 예외 전에 비동기 송신을 이미 걸어 둔 잡은
    //   그 뒤에 오는 Complete 가 다음 잡을 한 번 더 진행시킬 수 있다(잡이 지켜야 할 계약 위반).
    LFailed := False;
    try
      LJob();
    except
      LFailed := True;
      if (LError = nil) then
      begin
        LError := AcquireExceptionObject;
      end;
    end;

    // 사후 처리 + 다음 잡 dequeue 를 한 임계영역에서.
    FLock.Enter;
    try
      if LFailed then
      begin
        FPumpAgain := True;
      end;

      if FPumpAgain and (FQueue.Count > 0) then
      begin
        LJob := FQueue.Dequeue().Job;
        FPumpAgain := False;
        LContinue := True;
      end
      else
      begin
        // 주의: 잡이 <b>끝났을 때만</b>(FPumpAgain) 유휴로 돌린다. 잡이 비동기로 진행 중인데
        //   큐가 비었다고 FBusy 를 내리면 다음 Enqueue 가 곧바로 실행돼 여러 단계 잡
        //   (WS 조각 전송) 사이에 끼어든다. 진행 중인 잡의 Complete 가 펌프를 다시 돌린다.
        FPumping := False;
        if FPumpAgain then
        begin
          FPumpAgain := False;
          FBusy := False;
        end;
        LContinue := False;
      end;
    finally
      FLock.Leave;
    end;

    if not LContinue then
    begin
      Break;
    end;
  end;

  if (LError <> nil) then
  begin
    raise LError;
  end;
end;

procedure TSendQueue.Complete;
var
  LAsync: Boolean;
begin
  FLock.Enter;
  try
    if FPumping then
    begin
      FPumpAgain := True;   // 펌프 루프 내 동기 완료
      LAsync := False;
    end
    else
      LAsync := True;       // 펌프 밖(비동기 IO 완료)
  finally
    FLock.Leave;
  end;

  if LAsync then
    _Pump;
end;

procedure TSendQueue.Clear;
var
  LDropped: TArray<TItem>;
  LError: TObject;
begin
  FLock.Enter;
  try
    LDropped := FQueue.ToArray;
    FQueue.Clear;
  finally
    FLock.Leave;
  end;

  // 주의: 취소는 락 밖에서 부른다 — 사용자 콜백이 같은 큐에 Enqueue 해도 교착하지 않게.
  // 주의: 취소 하나가 예외로 빠져도 나머지 취소는 모두 부른다 — 건너뛰면 그 잡들의 실패 통지와
  //   대기 바이트 회계가 영영 오지 않는다. 첫 예외는 모두 부른 뒤 호출자에게 다시 던진다.
  LError := nil;
  for var LItem in LDropped do
  begin
    if Assigned(LItem.Cancel) then
    begin
      try
        LItem.Cancel();
      except
        if (LError = nil) then
        begin
          LError := AcquireExceptionObject;
        end;
      end;
    end;
  end;

  if (LError <> nil) then
  begin
    raise LError;
  end;
end;

end.
