/// <summary>
///   스레드안전 컬렉션 — TConcurrentQueue&lt;T&gt;(비차단 FIFO),
///     TBlockingQueue&lt;T&gt;(생산자-소비자, bounded/unbounded, Complete 로 채널 역할),
///     TConcurrentDictionary&lt;K,V&gt;(단일 락 사전). 모두 락 기반(TRTLCriticalSection + TConditionVariableCS).
/// </summary>
unit System.Concurrent;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  System.SyncObjsExt, { TConditionVariableCS }
  Winapi.Windows;
{$ENDREGION}

resourcestring
  SBlockingQueueEnqueueAfterComplete = 'TBlockingQueue: Complete 후 Enqueue 불가';
  SBlockingQueueDequeueAfterCompleteEmpty = 'TBlockingQueue: Complete+빈 상태 Dequeue 불가';

type
  /// <summary>완료된 차단 큐에 추가하거나 완료된 빈 차단 큐에서 제거할 때 발생하는 예외.</summary>
  EConcurrentError = class(Exception);

  /// <summary>
  ///   비차단 스레드안전 FIFO 큐.
  /// </summary>
  TConcurrentQueue<T> = class
  strict private
    FQueue: TQueue<T>;
    FLock: TRTLCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>비차단 큐에 쌓인 모든 항목 제거.</summary>
    procedure Clear;
    /// <summary>비차단 큐에 현재 쌓인 항목 수 반환.</summary>
    function  Count: Integer;
    /// <summary>
    ///   항목 추가(비차단).
    /// </summary>
    procedure Enqueue(const AItem: T);
    /// <summary>비차단 큐에 항목이 없으면 true.</summary>
    function  IsEmpty: Boolean;
    /// <summary>
    ///   현재 내용 스냅샷(FIFO 순).
    /// </summary>
    function  ToArray: TArray<T>;
    /// <summary>
    ///   가장 오래된 항목 제거+반환. 비면 false(블록 안 함).
    /// </summary>
    function  TryDequeue(out AItem: T): Boolean;
    /// <summary>
    ///   가장 오래된 항목 조회(제거 안 함). 비면 false.
    /// </summary>
    function  TryPeek(out AItem: T): Boolean;
  end;

  /// <summary>
  ///   생산자-소비자 차단 큐(채널 역할). bounded(가득 시 Enqueue 블록=백프레셔) 또는
  ///     unbounded(capacity=0). Complete 로 완료 표시 후 남은 항목 드레인 가능.
  /// </summary>
  /// <remarks>
  ///   해제 전 반드시 Complete 호출 + 모든 생산자/소비자 스레드 종료(조인)를 보장할 것.
  ///     WaitFor 에 블로킹된 스레드가 있는 상태로 Free 하면 조건변수 해제가 UB(AV 위험).
  /// </remarks>
  TBlockingQueue<T> = class
  strict private
    FCapacity: Integer;
    FCompleted: Boolean;
    FLock: TRTLCriticalSection;
    FNotEmpty: TConditionVariableCS;
    FNotFull: TConditionVariableCS;
    FQueue: TQueue<T>;
  public
    constructor Create(ACapacity: Integer = 0);
    destructor Destroy; override;

    /// <summary>
    ///   완료 표시 — 더 이상 Enqueue 불가, 대기자 전원 깨움. 남은 항목은 드레인 가능.
    /// </summary>
    procedure Complete;
    /// <summary>차단 큐에서 아직 꺼내지 않은 항목 수 반환.</summary>
    function  Count: Integer;
    /// <summary>
    ///   가장 오래된 항목 제거+반환. 항목이 생길 때까지 블록. Complete+빈 이면 EConcurrentError.
    /// </summary>
    function  Dequeue: T;
    /// <summary>
    ///   항목 추가. bounded+가득이면 공간이 생길 때까지 블록. Complete 후면 EConcurrentError.
    /// </summary>
    procedure Enqueue(const AItem: T);
    /// <summary>Complete 호출 여부 반환. 완료 후에도 남은 항목은 꺼낼 수 있음.</summary>
    function  IsCompleted: Boolean;
    /// <summary>
    ///   타임아웃/비차단 제거. 0=즉시. 타임아웃 또는 (Complete+빈) 이면 false.
    ///     false 가 "채널 종료"인지 "일시적 빈 상태"인지 구분하려면 IsCompleted 를 추가 확인할 것.
    /// </summary>
    function  TryDequeue(out AItem: T; ATimeoutMs: Cardinal = 0): Boolean;
    /// <summary>
    ///   타임아웃/비차단 추가. 0=즉시. 타임아웃 또는 Complete 면 false.
    /// </summary>
    function  TryEnqueue(const AItem: T; ATimeoutMs: Cardinal = 0): Boolean;

    /// <summary>생성 시 지정한 용량. 양수면 최대 항목 수, 0 이하면 무제한.</summary>
    property Capacity: Integer read FCapacity;
  end;

  /// <summary>
  ///   스레드안전 사전(단일 락). 모든 접근이 락 보호됨.
  /// </summary>
  TConcurrentDictionary<K, V> = class
  strict private
    FDict: TDictionary<K, V>;
    FLock: TRTLCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>
    ///   upsert(있으면 갱신, 없으면 추가).
    /// </summary>
    procedure AddOrSetValue(const AKey: K; const AValue: V);
    /// <summary>사전의 모든 키-값 쌍 제거.</summary>
    procedure Clear;
    /// <summary>사전에 지정한 키가 있으면 true.</summary>
    function  ContainsKey(const AKey: K): Boolean;
    /// <summary>
    ///   없으면 factory 로 생성·삽입 후 반환(원자, 락 보유 중 호출). 있으면 기존 값.
    /// </summary>
    function  Count: Integer;
    /// <summary>키가 있으면 기존 값 반환. 없으면 락을 보유한 상태에서 팩터리에 키를 전달해 값을 생성·추가한 뒤 반환.</summary>
    function  GetOrAdd(const AKey: K; const AValueFactory: TFunc<K, V>): V;
    /// <summary>현재 사전의 키 스냅샷을 배열로 반환.</summary>
    function  Keys: TArray<K>;
    /// <summary>현재 사전의 키-값 쌍 스냅샷을 배열로 반환.</summary>
    function  ToArray: TArray<TPair<K, V>>;
    /// <summary>키가 없으면 키-값 쌍 추가 후 true. 이미 있으면 기존 값 유지 후 false.</summary>
    function  TryAdd(const AKey: K; const AValue: V): Boolean;
    /// <summary>키가 있으면 AValue에 값을 담고 true. 없으면 false.</summary>
    function  TryGetValue(const AKey: K; out AValue: V): Boolean;
    /// <summary>
    ///   제거+이전 값 반환. 없으면 false.
    /// </summary>
    function  TryRemove(const AKey: K; out AValue: V): Boolean;
    /// <summary>
    ///   현재 내용 스냅샷.
    /// </summary>
    function  Values: TArray<V>;
  end;

implementation

{$REGION 'uses'}
uses
  System.Lang;
{$ENDREGION}

{$REGION 'TConcurrentQueue<T>'}

constructor TConcurrentQueue<T>.Create;
begin
  inherited Create;

  FQueue := TQueue<T>.Create;
  InitializeCriticalSection(FLock);
end;

destructor TConcurrentQueue<T>.Destroy;
begin
  FQueue.Free;
  DeleteCriticalSection(FLock);

  inherited;
end;

procedure TConcurrentQueue<T>.Enqueue(const AItem: T);
begin
  EnterCriticalSection(FLock);
  try
    FQueue.Enqueue(AItem);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentQueue<T>.TryDequeue(out AItem: T): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.Count > 0;
    if Result then
      AItem := FQueue.Dequeue;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentQueue<T>.TryPeek(out AItem: T): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.Count > 0;
    if Result then
      AItem := FQueue.Peek;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentQueue<T>.Count: Integer;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.Count;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentQueue<T>.IsEmpty: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.Count = 0;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TConcurrentQueue<T>.Clear;
begin
  EnterCriticalSection(FLock);
  try
    FQueue.Clear;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentQueue<T>.ToArray: TArray<T>;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.ToArray;
  finally
    LeaveCriticalSection(FLock);
  end;
end;
{$ENDREGION}

{$REGION 'TBlockingQueue<T>'}
constructor TBlockingQueue<T>.Create(ACapacity: Integer);
begin
  inherited Create;

  FCapacity := ACapacity;
  FQueue := TQueue<T>.Create;
  InitializeCriticalSection(FLock);
  FNotEmpty := TConditionVariableCS.Create;
  FNotFull := TConditionVariableCS.Create;
  FCompleted := False;
end;

destructor TBlockingQueue<T>.Destroy;
begin
  // 계약: 호출 전 Complete + 모든 블로킹 스레드 종료를 보장해야 함(아래 클래스 주석 참조).
  FNotFull.Free;
  FNotEmpty.Free;
  FQueue.Free;
  DeleteCriticalSection(FLock);
  inherited;
end;

procedure TBlockingQueue<T>.Enqueue(const AItem: T);
begin
  EnterCriticalSection(FLock);
  try
    while (FCapacity > 0) and (FQueue.Count >= FCapacity) and (not FCompleted) do
      FNotFull.WaitFor(FLock, INFINITE);
    // 깨어난 뒤 재검사: 대기 중 동시 Complete 가 발생했을 수 있음.
    if FCompleted then
      raise EConcurrentError.Create(SRes(@SBlockingQueueEnqueueAfterComplete));

    FQueue.Enqueue(AItem);
    FNotEmpty.Release;   // 항목 1개 → 소비자 1명만 깨움(thundering-herd 회피)
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TBlockingQueue<T>.Dequeue: T;
begin
  EnterCriticalSection(FLock);
  try
    while (FQueue.Count = 0) and (not FCompleted) do
      FNotEmpty.WaitFor(FLock, INFINITE);

    if FQueue.Count = 0 then
      raise EConcurrentError.Create(SRes(@SBlockingQueueDequeueAfterCompleteEmpty));

    Result := FQueue.Dequeue;
    FNotFull.Release;    // 슬롯 1개 → 생산자 1명만 깨움
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TBlockingQueue<T>.TryEnqueue(const AItem: T; ATimeoutMs: Cardinal): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    if ATimeoutMs = 0 then
    begin
      if FCompleted or ((FCapacity > 0) and (FQueue.Count >= FCapacity)) then
        Exit(False);
    end
    else
    begin
      var LDeadline := GetTickCount64 + ATimeoutMs;
      while (FCapacity > 0) and (FQueue.Count >= FCapacity) and (not FCompleted) do
      begin
        var LNow := GetTickCount64;
        if LNow >= LDeadline then
          Exit(False);
        FNotFull.WaitFor(FLock, Cardinal(LDeadline - LNow));
      end;

      if FCompleted then
        Exit(False);
    end;

    FQueue.Enqueue(AItem);
    FNotEmpty.Release;
    Result := True;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TBlockingQueue<T>.TryDequeue(out AItem: T; ATimeoutMs: Cardinal): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    if ATimeoutMs = 0 then
    begin
      if FQueue.Count = 0 then
        Exit(False);
    end
    else
    begin
      var LDeadline := GetTickCount64 + ATimeoutMs;
      while (FQueue.Count = 0) and (not FCompleted) do
      begin
        var LNow := GetTickCount64;
        if LNow >= LDeadline then
          Exit(False);
        FNotEmpty.WaitFor(FLock, Cardinal(LDeadline - LNow));
      end;

      if FQueue.Count = 0 then
        Exit(False);
    end;

    AItem := FQueue.Dequeue;
    FNotFull.Release;
    Result := True;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TBlockingQueue<T>.Complete;
begin
  EnterCriticalSection(FLock);
  try
    FCompleted := True;
    FNotEmpty.ReleaseAll;
    FNotFull.ReleaseAll;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TBlockingQueue<T>.IsCompleted: Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FCompleted;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TBlockingQueue<T>.Count: Integer;
begin
  EnterCriticalSection(FLock);
  try
    Result := FQueue.Count;
  finally
    LeaveCriticalSection(FLock);
  end;
end;
{$ENDREGION}

{$REGION 'TConcurrentDictionary<K,V>'}
constructor TConcurrentDictionary<K, V>.Create;
begin
  inherited Create;

  FDict := TDictionary<K, V>.Create;
  InitializeCriticalSection(FLock);
end;

destructor TConcurrentDictionary<K, V>.Destroy;
begin
  FDict.Free;
  DeleteCriticalSection(FLock);

  inherited;
end;

function TConcurrentDictionary<K, V>.TryGetValue(const AKey: K; out AValue: V): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.TryGetValue(AKey, AValue);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.TryAdd(const AKey: K; const AValue: V): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := not FDict.ContainsKey(AKey);
    if Result then
      FDict.Add(AKey, AValue);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TConcurrentDictionary<K, V>.AddOrSetValue(const AKey: K; const AValue: V);
begin
  EnterCriticalSection(FLock);
  try
    FDict.AddOrSetValue(AKey, AValue);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.TryRemove(const AKey: K; out AValue: V): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.TryGetValue(AKey, AValue);
    if Result then
      FDict.Remove(AKey);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.GetOrAdd(const AKey: K; const AValueFactory: TFunc<K, V>): V;
begin
  EnterCriticalSection(FLock);
  try
    if not FDict.TryGetValue(AKey, Result) then
    begin
      Result := AValueFactory(AKey);
      FDict.Add(AKey, Result);
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.ContainsKey(const AKey: K): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.ContainsKey(AKey);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.Count: Integer;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.Count;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TConcurrentDictionary<K, V>.Clear;
begin
  EnterCriticalSection(FLock);
  try
    FDict.Clear;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.ToArray: TArray<TPair<K, V>>;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.ToArray;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.Keys: TArray<K>;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.Keys.ToArray;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TConcurrentDictionary<K, V>.Values: TArray<V>;
begin
  EnterCriticalSection(FLock);
  try
    Result := FDict.Values.ToArray;
  finally
    LeaveCriticalSection(FLock);
  end;
end;
{$ENDREGION}


{ the messages in the current language (an rtl unit: registered here, not by a package's Consts unit) }
var
  ConcurrentResStrings: array[0..1] of TResStringItem;

initialization
  ConcurrentResStrings[0].Res := @SBlockingQueueEnqueueAfterComplete; ConcurrentResStrings[0].Name := 'SBlockingQueueEnqueueAfterComplete';
  ConcurrentResStrings[1].Res := @SBlockingQueueDequeueAfterCompleteEmpty; ConcurrentResStrings[1].Name := 'SBlockingQueueDequeueAfterCompleteEmpty';
  SCRegisterResStrings('System.Concurrent', ConcurrentResStrings);
  IsMultiThread := True;   // 동시성 프리미티브 — Delphi MM 락 보장(BeginThread 외 스레드 대비)

finalization
  SCUnregisterResStrings(ConcurrentResStrings);

end.
