unit Vcl.UiThread;

{ UI work from any thread, tied to its owner's life (a form, a frame: TForm.RunOnUi and the rest hand over to an
  owner's TUiCalls). The rule a caller keeps is one line: a value wanted back from the UI - RunOnUiAndWait, else
  RunOnUi; long work - RunInBackground.

  - RunOnUi: on the main thread at once; from another thread queued, not waited for (TThread.Queue). Dropped when
    the owner is gone by then; an exception is logged (nobody waits for it).
  - RunOnUiAndWait: on the main thread, the caller waiting (TThread.Synchronize); the owner gone: ADefault, AFunc not
    run. An exception comes back to the waiting thread. It still deadlocks when the main thread waits for the
    caller (a thread joined from the UI): only a value is a reason to wait.
  - RunInBackground: AWork on a background thread with the owner's cancellation; ADone or AError then on the main
    thread, not when the owner is gone. The owner, freed, cancels its work and waits for it to end (answering
    RunOnUiAndWait meanwhile, with its default), so AWork may use the owner itself until it returns.

  The owner calls Shutdown first in its destructor. Threads of the caller's own (not started by RunInBackground)
  must not use the owner after it is freed: they get no such wait. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, System.Async;
{$ENDREGION}

const
  { how long a freed owner waits for its background work to end after cancelling it }
  UiWorkStopWait = 10000;

type
  TUiCalls = class
  strict private
    FAlive: IAliveToken;
    FCancel: ICancellationToken;
    FRunning: Integer;
    FOwnerName: string;
  public
    constructor Create(const AOwnerName: string);
    destructor Destroy; override;

    { the owner is going: later calls dropped, its background work cancelled and waited for }
    procedure Shutdown;
    function Alive: Boolean;

    procedure RunOnUi(const AProc: TProc);
    function RunOnUiAndWait<T>(const AFunc: TFunc<T>; const ADefault: T): T;
    procedure RunInBackground(const AWork: TProc<ICancellationToken>; const ADone: TProc;
      const AError: TProc<Exception>);
  end;

{ the calling thread is the main (UI) thread }
function OnUiThread: Boolean;

implementation

function OnUiThread: Boolean;
begin
  Result := TThread.Current.ThreadID = MainThreadID;
end;

constructor TUiCalls.Create(const AOwnerName: string);
begin
  inherited Create;
  FAlive := TAsync.NewAliveToken;
  FCancel := TAsync.NewCancellationToken;
  FOwnerName := AOwnerName;
end;

destructor TUiCalls.Destroy;
begin
  Shutdown;
  inherited Destroy;
end;

function TUiCalls.Alive: Boolean;
begin
  Result := FAlive.Alive;
end;

procedure TUiCalls.Shutdown;
begin
  if not FAlive.Alive and (FRunning = 0) then
    Exit;

  FAlive.Alive := False;
  FCancel.Cancel;

  { the background work may still use the owner: it ends first. Its RunOnUiAndWait calls are answered meanwhile
    (dead: the default at once), else the two would wait for each other }
  var Started := GetTickCount64;
  while (InterlockedCompareExchange(FRunning, 0, 0) > 0) and (GetTickCount64 - Started < UiWorkStopWait) do
    if OnUiThread then
      CheckSynchronize(10)
    else
      Sleep(10);

  if InterlockedCompareExchange(FRunning, 0, 0) > 0 then
    TAsync.LogError(Exception.CreateFmt('%s: its background work did not stop in %d ms', [FOwnerName, UiWorkStopWait]),
      'TUiCalls.Shutdown');
end;

procedure TUiCalls.RunOnUi(const AProc: TProc);
begin
  if not Assigned(AProc) or not FAlive.Alive then
    Exit;

  if OnUiThread then
    AProc()
  else
    TAsync.PostAlive(FAlive, AProc);
end;

function TUiCalls.RunOnUiAndWait<T>(const AFunc: TFunc<T>; const ADefault: T): T;
var
  Token: IAliveToken;
  Func: TFunc<T>;
  Answer: T;
begin
  Answer := ADefault;
  if Assigned(AFunc) and FAlive.Alive then
    if OnUiThread then
      Answer := AFunc()
    else
    begin
      Token := FAlive;
      Func := AFunc;
      TThread.Synchronize(nil,
        procedure
        begin
          if Token.Alive then
            Answer := Func();
        end);
    end;
  Result := Answer;
end;

procedure TUiCalls.RunInBackground(const AWork: TProc<ICancellationToken>; const ADone: TProc;
  const AError: TProc<Exception>);
var
  Token: IAliveToken;
  Cancel: ICancellationToken;
  Work: TProc<ICancellationToken>;
  Done: TProc;
  Error: TProc<Exception>;
  Calls: TUiCalls;
begin
  if not Assigned(AWork) or not FAlive.Alive then
    Exit;

  Token := FAlive;
  Cancel := FCancel;
  Work := AWork;
  Done := ADone;
  Error := AError;
  Calls := Self;
  InterlockedIncrement(FRunning);
  TAsync.Run(
    procedure
    begin
      { the last use of Calls: the owner frees it only after this }
      try
        Work(Cancel);
      finally
        InterlockedDecrement(Calls.FRunning);
      end;
    end,
    procedure
    begin
      if Token.Alive and Assigned(Done) then
        Done();
    end,
    procedure(E: Exception)
    begin
      if not Token.Alive then
        Exit;
      if Assigned(Error) then
        Error(E)
      else
        TAsync.LogError(E, 'RunInBackground');
    end);
end;

end.
