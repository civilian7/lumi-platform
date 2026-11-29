/// <summary>
///   파일 시스템 변경 감시. ReadDirectoryChangesW + overlapped I/O 기반.
///   200ms 디바운스로 빈번한 알림을 통합합니다.
/// </summary>
unit SCFileWatcher;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  SCAsync;
{$ENDREGION}

type
  TSCFileWatcherEvent = procedure(Sender: TObject) of object;

  /// <summary>
  ///   지정 디렉토리의 파일/폴더 변경을 비동기 감시합니다.
  /// </summary>
  TSCFileWatcher = class
  private
    FCancelToken: ISCCancellationToken;
    FDirectory: string;
    FTerminateEvent: THandle;
    FThread: TThread;

    FOnChanged: TSCFileWatcherEvent;
  public
    constructor Create(const ADirectory: string);
    destructor Destroy; override;

    /// <summary>지정한 디렉토리와 하위 디렉토리의 파일 및 폴더 변경을 비동기로 감시합니다.</summary>
    /// <remarks>주의: 디렉토리가 없으면 예외 없이 반환하며 감시를 시작하지 않습니다.</remarks>
    procedure Start;
    /// <summary>대기 중인 변경 알림을 무효화하고 감시 스레드가 종료될 때까지 기다립니다.</summary>
    procedure Stop;

    /// <summary>감시할 디렉토리의 경로입니다.</summary>
    /// <remarks>주의: 감시 중에 경로를 바꿔도 Stop 후 Start를 호출해야 새 경로가 적용됩니다.</remarks>
    property Directory: string read FDirectory write FDirectory;

    /// <summary>파일이나 폴더의 변경을 메인 스레드에서 알리는 이벤트입니다.</summary>
    /// <remarks>주의: 감시 중에 핸들러를 바꿔도 Stop 후 Start를 호출해야 새 핸들러가 적용됩니다.</remarks>
    property OnChanged: TSCFileWatcherEvent read FOnChanged write FOnChanged;
  end;

implementation

{$REGION 'uses'}
uses
  SCUtils;
{$ENDREGION}

const
  DEBOUNCE_MS = 200;
  MAX_DEFER_MS = 1000;

type
  TSCFileWatcherThread = class(TThread)
  private
    FCancelToken: ISCCancellationToken;
    FDirectory: string;
    FOwner: TSCFileWatcher;
    FTerminateEvent: THandle;

    FOnChanged: TSCFileWatcherEvent;

    procedure PostChanged;
  protected
    procedure Execute; override;
  end;

{$REGION 'TSCFileWatcherThread'}

procedure TSCFileWatcherThread.PostChanged;
begin
  var LOwner := FOwner;
  var LHandler := FOnChanged;
  { Stop 직전 변경이 감지되면 Post 된 람다가 큐에 남아 있다가
    owner 가 해제된 뒤 실행될 수 있다. 토큰을 값으로 캡처해
    실행 시점에 취소 여부를 확인한다. }
  var LToken := FCancelToken;
  TSCAsync.Post(
    procedure
    begin
      if (LToken <> nil) and LToken.IsCancelled then
        Exit;

      if Assigned(LHandler) then
        LHandler(LOwner);
    end);
end;

procedure TSCFileWatcherThread.Execute;
var
  LDirHandle: THandle;
  LOverlapped: TOverlapped;
  LBuffer: array[0..4095] of Byte;
  LBytesReturned: DWORD;
  LWaitHandles: array[0..1] of THandle;
  LWaitResult: DWORD;
  LLastDispatch: UInt64;
  LLastChange: UInt64;
  LTrailing: Boolean;
  LReadPending: Boolean;
begin
  LDirHandle := CreateFileW(
    PWideChar(FDirectory),
    FILE_LIST_DIRECTORY,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil,
    OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OVERLAPPED,
    0);

  if LDirHandle = INVALID_HANDLE_VALUE then
  begin
    ODS('[FileWatcher] CreateFile failed: %d', [GetLastError]);
    Exit;
  end;

  try
    FillChar(LOverlapped, SizeOf(LOverlapped), 0);
    LOverlapped.hEvent := CreateEvent(nil, True, False, nil);
    if LOverlapped.hEvent = 0 then
      Exit;

    try
      LWaitHandles[0] := FTerminateEvent;
      LWaitHandles[1] := LOverlapped.hEvent;
      LLastDispatch := 0;
      LLastChange := 0;
      LTrailing := False;
      LReadPending := False;

      while not Terminated do
      begin
        { 주의: 걸어 둔 읽기가 끝나기 전에 다시 걸지 않는다 — 뒤쪽 통지를 기다리다
          시간이 다 된 경우에는 앞의 읽기가 아직 살아 있다. }
        if not LReadPending then
        begin
          FillChar(LBuffer, SizeOf(LBuffer), 0);
          ResetEvent(LOverlapped.hEvent);

          if not ReadDirectoryChangesW(
            LDirHandle,
            @LBuffer[0],
            SizeOf(LBuffer),
            True, { 서브디렉토리 포함 }
            FILE_NOTIFY_CHANGE_FILE_NAME or
            FILE_NOTIFY_CHANGE_DIR_NAME or
            FILE_NOTIFY_CHANGE_LAST_WRITE or
            FILE_NOTIFY_CHANGE_SIZE,
            @LBytesReturned,
            @LOverlapped,
            nil) then
          begin
            if GetLastError <> ERROR_IO_PENDING then
            begin
              ODS('[FileWatcher] ReadDirectoryChangesW failed: %d', [GetLastError]);
              Break;
            end;
          end;

          LReadPending := True;
        end;

        { 삼킨 변경이 있으면 마지막 변경에서 DEBOUNCE_MS 만큼 조용해질 때까지만 기다린다. }
        var LTimeout: DWORD := INFINITE;
        if LTrailing then
        begin
          var LElapsed := GetTickCount64 - LLastChange;
          if LElapsed >= DEBOUNCE_MS then
            LTimeout := 0
          else
            LTimeout := DWORD(DEBOUNCE_MS - LElapsed);
        end;

        LWaitResult := WaitForMultipleObjects(2, @LWaitHandles[0], False, LTimeout);

        case LWaitResult of
        WAIT_OBJECT_0:     { 종료 이벤트 }
          Break;
        WAIT_OBJECT_0 + 1: { 파일 변경 감지 }
          begin
            LReadPending := False;
            if not GetOverlappedResult(LDirHandle, LOverlapped, LBytesReturned, False) then
              Continue;

            { 주의: 앞쪽만 통과시키면 「임시 파일 쓰기 → 본문 쓰기 → 이름 바꾸기」의 첫 변경에서만
              알려, 받는 쪽이 반쯤 쓰인 파일을 읽고 끝난 상태는 듣지 못한다. 창 안의 변경은
              삼키되 표시해 두었다가 조용해지면 한 번 더 알린다. 변경이 끊이지 않아도
              MAX_DEFER_MS 를 넘기지는 않는다. }
            var LNow := GetTickCount64;
            LLastChange := LNow;
            if ((LNow - LLastDispatch) >= DEBOUNCE_MS) or
               (LTrailing and ((LNow - LLastDispatch) >= MAX_DEFER_MS)) then
            begin
              LLastDispatch := LNow;
              LTrailing := False;
              PostChanged;
            end
            else
              LTrailing := True;
          end;
        WAIT_TIMEOUT:      { 삼킨 변경 뒤로 조용해졌다 — 마지막 상태를 알린다 }
          begin
            LLastDispatch := GetTickCount64;
            LTrailing := False;
            PostChanged;
          end;
        else
          Break; { 에러 }
        end;
      end;
    finally
      { 대기 중인 I/O 취소. CancelIo 만으로는 커널이 LBuffer/LOverlapped 에
        쓰기를 끝냈다는 보장이 없으므로, GetOverlappedResult(wait=True) 로
        실제 완료(또는 취소)될 때까지 대기한 뒤에야 스택 버퍼가 스코프를
        벗어나도록 한다. (해당 핸들을 닫기 전에 수행해야 함) }
      CancelIo(LDirHandle);
      GetOverlappedResult(LDirHandle, LOverlapped, LBytesReturned, True);

      CloseHandle(LOverlapped.hEvent);
    end;
  finally
    CloseHandle(LDirHandle);
  end;
end;

{$ENDREGION}

{$REGION 'TSCFileWatcher'}

constructor TSCFileWatcher.Create(const ADirectory: string);
begin
  inherited Create;

  FDirectory := ADirectory;
  FTerminateEvent := CreateEvent(nil, True, False, nil);
end;

destructor TSCFileWatcher.Destroy;
begin
  Stop;
  if FTerminateEvent <> 0 then
    CloseHandle(FTerminateEvent);

  inherited;
end;

procedure TSCFileWatcher.Start;
begin
  if FThread <> nil then
    Exit;

  if not TDirectory.Exists(FDirectory) then
    Exit;

  ResetEvent(FTerminateEvent);

  { Start 마다 새 토큰 — 워커가 Post 한 콜백이 owner 해제 후 실행되는 것을 차단 }
  FCancelToken := TSCAsync.NewCancellationToken;

  var LThread := TSCFileWatcherThread.Create(True);
  LThread.FreeOnTerminate := False;
  LThread.FCancelToken := FCancelToken;
  LThread.FDirectory := FDirectory;
  LThread.FOnChanged := FOnChanged;
  LThread.FOwner := Self;
  LThread.FTerminateEvent := FTerminateEvent;
  FThread := LThread;
  LThread.Start;
end;

procedure TSCFileWatcher.Stop;
begin
  if FThread = nil then
    Exit;

  { 큐에 남아 있을 수 있는 Post 콜백을 무효화한 뒤 스레드 종료 대기 }
  if FCancelToken <> nil then
    FCancelToken.Cancel;

  SetEvent(FTerminateEvent);
  FThread.WaitFor;
  FreeAndNil(FThread);
  FCancelToken := nil;
end;

{$ENDREGION}

end.
