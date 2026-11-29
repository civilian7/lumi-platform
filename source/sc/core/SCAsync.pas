/// <summary>
///   비동기 실행 단일 진입점. 메인 마샬링·백그라운드(전용/풀)·병렬·취소·진행률을
///     UI 안전(컴포넌트 수명/종료 가드)하게 통합한다. 상세 사용법은 아래 가이드 주석 참조.
/// </summary>
{*******************************************************************************
  SCAsync 사용 가이드  (추후 사용 시 이 주석을 기준으로 삼을 것)
================================================================================

[핵심 원칙]
  - 모든 콜백(OnSuccess/OnError/OnFinally/OnCancel/OnDone/Post/Delay/Progress)은
    *메인 스레드*에서 실행되며 자동으로 ShuttingDown 가드 + 예외 로깅된다.
  - work/body 람다는 *백그라운드*에서 실행된다(메인 아님) → 그 안에서 UI/VCL 접근 금지.
  - TThread.Queue / Synchronize / ForceQueue / CreateAnonymousThread 를 직접 쓰지 말 것.
    반드시 TSCAsync 를 경유한다(일관된 에러처리·종료가드·정책 제어를 위해).

================================================================================
[1] 무엇을 언제 쓰나 (의사결정)
--------------------------------------------------------------------------------
  메인에서 "잠깐 뒤" 실행            → Post(proc) / Delay(ms, proc)
  메인에서 "지금 즉시" 동기 실행     → Sync(proc)            (MCP/서버 등)
  백그라운드 + 완료콜백              → Run(work, done, onError [, exec])
  결과를 받아 UI 갱신(빌더)          → Start<T>(func)....OnSuccess(...).Launch
  백그라운드에서 결과를 동기 취득     → Await<T>(func)        (메인 호출 금지!)
  여러 작업 동시 → 전부/하나 완료    → WhenAll / WhenAny
  컬렉션/정수구간 병렬 처리          → ParallelForEach<T> / ParallelFor
  진행률 보고                        → NewProgress(proc) + ISCProgress.Report
  취소                               → NewCancellationToken / CancelAfter /
                                        NewLinkedToken / token.ThrowIfCancelled

================================================================================
[2] 실행 정책 TSCAsyncExec  (aeDedicated vs aePooled)
--------------------------------------------------------------------------------
  aeDedicated (기본): 작업마다 전용 OS 스레드. 장기/블로킹 작업에 안전.
      → 네트워크/디스크 IO, Sleep/대기, 외부 DLL 호출, 수백 ms+ 작업.
  aePooled: SCThreadPool(Windows TP) 재사용. 짧고 잦은 CPU 작업에 고속(스레드 생성비 절감).
      → 계산/파싱/변환 등 수 ms 내 CPU 작업, 고빈도 호출.
      ⚠️ 풀 스레드에서 블로킹(네트워크/Sleep) 금지 — 풀 고갈로 전체 정체.
  판단 한 줄: "이 작업이 수 ms 안에 CPU 로만 끝나는가?" 예→aePooled, 아니오→aeDedicated.
  (ParallelForEach/ParallelFor 의 워커는 내부적으로 aePooled. CPU 병렬 전제.)

================================================================================
[3] API + 예제
--------------------------------------------------------------------------------
  // 메인 지연 / 1회성 타이머
  TSCAsync.Post(procedure begin FStatus.Caption := '완료'; end);
  TSCAsync.Delay(500, procedure begin FHint.Hide; end);

  // 백그라운드 + 완료 (fire-and-forget)
  TSCAsync.Run(
    procedure begin Client.Connect; end,            // bg
    procedure begin FBtn.Enabled := True; end,       // 메인(완료)
    procedure(E: Exception) begin Toast(E.Message); end);  // 메인(에러)

  // 결과 있는 작업 (UI 빌더) — 권장 패턴
  TSCAsync.Start<TQuote>(function: TQuote begin Result := FetchQuote(ASym); end)
    .Target(Self)                                    // 폼 파괴 시 콜백 스킵
    .Cancelable(FToken)                              // 취소 연결
    .OnSuccess(procedure(const Q: TQuote) begin ShowQuote(Q); end)
    .OnError(procedure(E: Exception) begin ShowError(E); end)
    .OnFinally(procedure begin FLoading := False; end)
    .Pooled                                          // (선택) 짧은 CPU면 풀에서
    .Launch;

  // 백그라운드 파이프라인 (순차 합성) — Await 는 Run 안에서
  TSCAsync.Run(procedure
  begin
    var raw  := TSCAsync.Await<string>(function: string begin Result := Http.Get(url); end);
    var data := Parse(raw);                          // bg 계속
    TSCAsync.Post(procedure begin Render(data); end);// 결과는 메인으로
  end);

  // 병렬 배리어
  TSCAsync.WhenAll([
      procedure begin Step1; end,
      procedure begin Step2; end],
    procedure begin AllDone; end);                   // 메인, 전부 끝나면 1회

  // 다종목 병렬 계산
  TSCAsync.ParallelForEach<string>(Symbols,
    procedure(const ASym: string) begin ComputeIndicators(ASym); end, // bg, 스레드안전해야
    procedure begin Grid.Refresh; end,               // 메인, 완료 시
    8);                                              // 최대 동시성(0=CPU수)

  // 진행률
  var LProg := TSCAsync.NewProgress(procedure(N: Integer) begin Bar.Position := N; end);
  TSCAsync.Run(procedure
  begin
    for var I := 0 to 99 do begin DoChunk(I); LProg.Report(I + 1); end;  // Report→메인
  end);

  // 취소
  FToken := TSCAsync.NewCancellationToken;
  FToken.CancelAfter(5000);                          // 5초 타임아웃
  // ... 워커 루프 안에서:  FToken.ThrowIfCancelled;   또는  if FToken.IsCancelled then Exit;
  // DLL 에 넘길 때:        SomeDllCall(..., FToken.FlagPtr);
  // 두 취소원 결합:        LLinked := TSCAsync.NewLinkedToken(FUserToken, FTimeoutToken);

================================================================================
[4] 함정 (반드시 숙지)
--------------------------------------------------------------------------------
  (1) OnFinally 는 Target Alive 와 무관하게 *무조건* 실행된다(OnSuccess/OnError/
      OnCancel 은 Target 파괴 시 스킵). 폼 필드를 만지는 UI 복원은 OnFinally 가
      아니라 OnSuccess/OnError 에 둘 것 — 안 그러면 파괴된 Self 접근으로 AV.
  (2) Target(comp) 는 *콜백*만 보호한다. work/body 람다 자체는 끝까지 실행된다.
      work 가 외부 소유 객체를 참조하면 그 객체가 work 보다 먼저 Free 되면 댕글링.
      → 객체 수명은 busy 카운터(+소멸자 대기) 와 취소 토큰으로 별도 보장.
      work 가 토큰 인터페이스를 캡처하면 토큰 수명은 work 종료까지 보장된다.
  (3) Await 는 메인 스레드에서 호출 금지 → ESCAsyncError. 반드시 Run/스레드 안에서.
      (Await 의 워커는 항상 aeDedicated 이므로 풀 안에서 호출해도 풀 고갈 없음.)
  (4) aePooled 작업에서 블로킹(네트워크/Sleep/대기) 금지 — 풀 고갈.
  (5) 콜백은 메인에서 실행되므로 콘솔/서비스(메시지 루프 없음)에서는
      CheckSynchronize 를 펌프해야 OnDone/Post/Progress 가 실행된다.
  (6) 클로저가 캡처하는 변수는 *var 블록*으로 선언(인라인 var 캡처 시 컴파일/동작 오류).
  (7) ParallelForEach/ParallelFor 의 body 는 스레드 안전해야 한다(공유 상태는
      TInterlocked/락). body 안에서 UI/VCL 접근 금지(메인 아님).
  (8) Progress.Report 를 초고빈도로 호출하면 메인 큐가 폭주한다 → 호출측에서 throttle.

================================================================================
[5] 금지
--------------------------------------------------------------------------------
  TThread.Queue / TThread.Synchronize / TThread.ForceQueue /
  TThread.CreateAnonymousThread 직접 호출 금지 → 전부 TSCAsync 로 대체.
  (Post=ForceQueue, Sync=Synchronize, Run/Start=CreateAnonymousThread+Queue 대체)
*******************************************************************************}

unit SCAsync;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

resourcestring
  SOperationCancelled = '작업이 취소되었습니다.';
  SAwaitNotAllowedOnMainThread = 'Await 는 메인 스레드에서 호출할 수 없습니다(UI 프리즈).';

type
  /// <summary>
  ///   작업 취소 시 워커가 던지는 예외(ThrowIfCancelled).
  /// </summary>
  ESCOperationCancelled = class(Exception);

  /// <summary>
  ///   비동기 오용(예: Await 를 메인 스레드에서 호출).
  /// </summary>
  ESCAsyncError = class(Exception);

  /// <summary>
  ///   백그라운드 실행 정책.
  ///     aeDedicated = 작업마다 전용 OS 스레드(장기/블로킹 IO 안전, 기본).
  ///     aePooled    = SCThreadPool(Windows TP) 재사용(짧고 잦은 CPU 작업 고속, 블로킹 금지).
  /// </summary>
  TSCAsyncExec = (aeDedicated, aePooled);

  /// <summary>
  ///   소유자가 죽은 뒤에도 큐에 남아 실행되는 콜백으로부터 <b>UAF 를 막는</b> 생존 표식.
  /// </summary>
  /// <remarks>
  ///   주의: <b>메인 큐에 넣은 익명 메서드는 취소할 수 없다.</b> <see cref="TSCAsync.Post"/> 는
  ///   <c>ForceQueue(nil, …)</c> 라 지울 열쇠(<c>FThread</c>·<c>FMethod</c>)가 둘 다 없고,
  ///   <c>TThread.RemoveQueuedEvents(nil)</c> 은 <b>아무것도 지우지 않는다</b> — RTL 판정이
  ///   <c>nil</c> 에서 항상 거짓이라 no-op 이다(1인자 판은 조건이 <c>AThread &lt;&gt; nil</c>,
  ///   메서드 판은 <c>(nil, nil)</c> 로 넘어간다. Delphi 13 실측).
  ///   그래서 "실행되지 않게" 하는 대신 <b>실행돼도 아무것도 만지지 않게</b> 한다.
  ///   <para>주의: 지울 수 있는 경우도 있다 — <c>procedure of object</c> 로 큐잉했다면
  ///   <c>RemoveQueuedEvents(그 메서드)</c> 는 실제로 지운다. 익명 메서드만 못 지운다.</para>
  ///   <para>쓰는 법: 컨트롤이 토큰을 필드로 들고, 콜백은 <c>Self</c> 가 아니라 <b>토큰을</b>
  ///   캡처한다. 소멸자에서 <c>Alive := False</c> 로 내리면, 토큰은 참조 카운트로 여전히
  ///   살아 있으므로 나중에 실행되는 콜백이 <b>안전하게 읽고</b> 그냥 물러난다.
  ///   <see cref="TSCAsync.PostAlive"/> 가 이 확인을 대신 해 준다.</para>
  ///   <para>워커가 읽고 메인이 쓰는 자리라 값은 <c>TInterlocked</c> 로 다룬다.</para>
  /// </remarks>
  ISCAliveToken = interface
    ['{9B3E7D14-58C2-4A6F-B0E5-1D74C9F2A836}']
    /// <summary><c>Alive</c> 의 게터.</summary>
    function  GetAlive: Boolean;
    /// <summary><c>Alive</c> 의 세터.</summary>
    procedure SetAlive(AValue: Boolean);
    /// <summary>소유자가 아직 살아 있는지. 소멸자에서 <c>False</c> 로 내린다.</summary>
    property Alive: Boolean read GetAlive write SetAlive;
  end;

  /// <summary>
  ///   협력형 취소 토큰. UI 에서 Cancel 호출 시 워커는 IsCancelled 체크로 중단,
  ///   완료 콜백은 OnCancel 로 분기. DLL 전달용 FlagPtr(PInteger) 제공.
  /// </summary>
  ISCCancellationToken = interface
    ['{C8A7B6D1-5E4F-4A3B-9D2C-8F7E6B5A4D3C}']
    /// <summary>토큰의 취소 플래그를 1로 설정해 작업에 중단을 요청한다.</summary>
    procedure Cancel;
    /// <summary>
    ///   AMs 밀리초 후 자동 취소(타임아웃). 그 전에 완료해도 무해(플래그만 셋).
    /// </summary>
    procedure CancelAfter(AMs: Cardinal);
    /// <summary>
    ///   DLL 의 ACancelled: PInteger 파라미터로 넘기기 위한 플래그 포인터.
    ///   0 이면 계속, 1 이면 취소. Cancel 호출 시 1 로 바뀜.
    /// </summary>
    function  FlagPtr: PInteger;
    /// <summary>자체 플래그가 설정됐거나 연결된 원본 토큰 중 하나라도 취소됐으면 <c>True</c> 를 반환한다.</summary>
    function  IsCancelled: Boolean;
    /// <summary>
    ///   취소됐으면 ESCOperationCancelled 을 던짐(워커 루프 중단용).
    /// </summary>
    procedure ThrowIfCancelled;
  end;

  /// <summary>
  ///   진행률 보고자. 워커에서 Report 호출 시 값을 메인 스레드로 마샬링.
  /// </summary>
  ISCProgress = interface
    ['{1F2E3D4C-5B6A-4079-8C1D-2E3F4A5B6C7D}']
    /// <summary>등록된 진행률 콜백에 <c>AValue</c> 를 전달하도록 메인 스레드에 큐잉한다.</summary>
    procedure Report(AValue: Integer);
  end;

  /// <summary>
  ///   완료 카운터(내부용). 모든 작업이 Done 하면 OnDone 을 메인에서 1회 호출.
  /// </summary>
  ISCCounter = interface
    ['{6A5B4C3D-2E1F-4980-A7B6-C5D4E3F2A1B0}']
    /// <summary>남은 작업 수가 0이 될 때(전체 완료) 또는 첫 완료 때(하나 완료) 메인 스레드에 콜백을 한 번 큐잉한다.</summary>
    procedure Done;
  end;

  /// <summary>
  ///   타입 있는 결과를 가진 fluent 비동기 작업. TSCAsync.Start&lt;T&gt; 로 생성.
  /// </summary>
  ISCAsyncTask<T> = interface
    ['{8B4F4E2C-4A89-4A7B-9E55-2C5C1F6D7A01}']
    /// <summary>
    ///   취소 토큰 연결. 완료 시점에 토큰이 Cancelled 이면 OnSuccess/OnError 스킵 + OnCancel 호출.
    /// </summary>
    function  Cancelable(const AToken: ISCCancellationToken): ISCAsyncTask<T>;
    /// <summary>
    ///   작업 시작. 호출 후 빌더 참조 해제 시 작업은 계속 진행.
    /// </summary>
    procedure Launch;
    /// <summary>
    ///   취소 시 메인 스레드에서 호출 (UI 정리용).
    /// </summary>
    function  OnCancel(const AProc: TProc): ISCAsyncTask<T>;
    /// <summary>
    ///   메인 스레드에서 예외를 받아 처리. 미지정 시 로그만 남음.
    /// </summary>
    function  OnError(const AProc: TProc<Exception>): ISCAsyncTask<T>;
    /// <summary>
    ///   성공/실패/취소 무관하게 메인 스레드에서 마지막에 실행. UI 복원용.
    /// </summary>
    function  OnFinally(const AProc: TProc): ISCAsyncTask<T>;
    /// <summary>
    ///   메인 스레드에서 결과를 받아 처리.
    /// </summary>
    function  OnSuccess(const AProc: TProc<T>): ISCAsyncTask<T>;
    /// <summary>
    ///   SCThreadPool(풀)에서 실행(짧은 CPU 작업용). 기본은 전용 스레드.
    /// </summary>
    function  Pooled: ISCAsyncTask<T>;
    /// <summary>
    ///   대상 컴포넌트가 파괴되면 OnSuccess/OnError 스킵 (OnFinally 는 실행).
    /// </summary>
    function  Target(AComp: TComponent): ISCAsyncTask<T>;
  end;

  /// <summary>
  ///   ISCAsyncTask&lt;T&gt; 의 내부 구현. 직접 생성하지 말 것 — TSCAsync.Start&lt;T&gt; 사용.
  /// </summary>
  TSCAsyncTask<T> = class(TInterfacedObject, ISCAsyncTask<T>)
  private
    FExec: TSCAsyncExec;
    FFunc: TFunc<T>;
    FResult: T;
    FTarget: TComponent;
    FToken: ISCCancellationToken;

    FOnCancel: TProc;
    FOnError: TProc<Exception>;
    FOnFinally: TProc;
    FOnSuccess: TProc<T>;
  public
    constructor Create(const AFunc: TFunc<T>);

    /// <summary>작업이 끝난 뒤 메인 스레드에서 완료 콜백을 고를 때 확인할 취소 토큰을 연결한다.</summary>
    function  Cancelable(const AToken: ISCCancellationToken): ISCAsyncTask<T>;
    /// <summary>설정된 실행 정책으로 작업을 시작하고 완료 콜백 처리까지 빌더 참조를 유지한다.</summary>
    procedure Launch;
    /// <summary>완료 처리 시 토큰이 취소 상태이면 메인 스레드에서 실행할 콜백을 등록한다.</summary>
    function  OnCancel(const AProc: TProc): ISCAsyncTask<T>;
    /// <summary>취소되지 않은 작업에서 예외가 발생하면 메인 스레드에서 그 예외를 받을 콜백을 등록한다.</summary>
    function  OnError(const AProc: TProc<Exception>): ISCAsyncTask<T>;
    /// <summary>성공·실패·취소 콜백 처리 뒤 메인 스레드에서 실행할 콜백을 등록한다.</summary>
    /// <remarks>주의: 대상 컴포넌트의 상태와 무관하게 실행되므로 이 콜백에서 대상의 필드에 접근하면 파괴 중이거나 파괴된 객체를 참조할 수 있다.</remarks>
    function  OnFinally(const AProc: TProc): ISCAsyncTask<T>;
    /// <summary>취소되지 않은 작업이 성공하면 메인 스레드에서 그 결과를 받을 콜백을 등록한다.</summary>
    function  OnSuccess(const AProc: TProc<T>): ISCAsyncTask<T>;
    /// <summary>작업을 <c>TSCThreadPool</c> 에서 실행하도록 설정한다.</summary>
    function  Pooled: ISCAsyncTask<T>;
    /// <summary>성공·오류·취소 콜백 실행 전에 파괴 중이거나 디자인 중인지 확인할 컴포넌트를 지정한다.</summary>
    function  Target(AComp: TComponent): ISCAsyncTask<T>;
  end;

  /// <summary>
  ///   비동기 유틸리티. 모든 비동기 호출의 단일 진입점.
  /// </summary>
  TSCAsync = class
  strict private
    class var FContextCapture: TFunc<string>;
    class var FContextRestore: TProc<string>;
  private
    /// <summary>
    ///   AProc 를 정책에 따라 백그라운드에서 실행(전용 스레드 또는 풀).
    /// </summary>
    class procedure RunOnBackground(AExec: TSCAsyncExec; const AProc: TProc); static;
    /// <summary>
    ///   완료 카운터 생성(WhenAll/병렬 내부용, 비제네릭).
    /// </summary>
    class function  NewCounter(ACount: Integer; const AOnDone: TProc): ISCCounter; static;
    /// <summary>
    ///   작업 1건을 백그라운드 실행하고 끝나면 카운터 Done(비제네릭).
    /// </summary>
    class procedure SpawnCounted(AExec: TSCAsyncExec; const AWork: TProc; const ACounter: ISCCounter); static;
  public
    /// <summary>
    ///   워커 람다가 캡처한 VCL 컴포넌트가 아직 유효한지 판정.
    ///     - nil이면 False
    ///     - csDestroying 진행 중이면 False
    ///     - TSCGlobal.ShuttingDown이면 False
    ///   람다 안에서 `if not TSCAsync.Alive(LTab) then Exit;` 관례로 사용.
    /// </summary>
    class function Alive(AComp: TComponent): Boolean; static;

    /// <summary>
    ///   TSCAsyncTask 및 내부 비동기 콜백 공통 에러 로거.
    /// </summary>
    class procedure LogError(E: Exception; const AContext: string); static;

    /// <summary>
    ///   새 취소 토큰 생성. UI 측에서 보관하다 Cancel 호출.
    /// </summary>
    class function NewCancellationToken: ISCCancellationToken; static;

    /// <summary>새 생존 토큰을 만든다(<c>Alive = True</c> 상태로).</summary>
    /// <remarks>컨트롤 생성자에서 만들어 필드에 두고, 소멸자에서 <c>Alive := False</c>.</remarks>
    /// <returns>살아 있는 상태의 토큰.</returns>
    class function NewAliveToken: ISCAliveToken; static;

    /// <summary>토큰이 아직 살아 있을 때만 메인 스레드에서 실행한다.</summary>
    /// <remarks>
    ///   주의: <see cref="Post"/> + 생존 확인을 한 자리에 모은 것이다. 확인을 호출부에 맡기면
    ///   <b>빠뜨린 곳만 조용히 죽는다</b> — 그 결함은 종료 시점에만 드러나 재현이 어렵다.
    /// </remarks>
    /// <param name="AToken">소유자의 생존 토큰. <c>nil</c> 이면 확인 없이 실행한다.</param>
    /// <param name="AProc">메인 스레드에서 실행할 코드.</param>
    class procedure PostAlive(const AToken: ISCAliveToken; const AProc: TProc); static;

    /// <summary>
    ///   메인 스레드에서 지연 실행합니다.
    ///   TThread.ForceQueue 대체. ShuttingDown 시 자동 스킵.
    ///   예외 발생 시 출력 패널에 에러 로그 + ODS 출력.
    /// </summary>
    class procedure Post(const AProc: TProc); static;

    /// <summary>
    ///   백그라운드 스레드에서 AWork를 실행하고, 완료 후 메인 스레드에서 ADone을 호출합니다.
    ///   AWork 중 예외 발생 시 AOnError가 있으면 메인 스레드에서 호출, 없으면 출력 패널에 로그.
    ///   TThread.CreateAnonymousThread + TThread.Queue 대체.
    /// </summary>
    class procedure Run(const AWork: TProc; const ADone: TProc = nil; const AOnError: TProc<Exception> = nil; AExec: TSCAsyncExec = aeDedicated); overload; static;

    /// <summary>
    ///   AMs 밀리초 후 메인 스레드에서 AProc 실행(1회성 UI 타이머). ShuttingDown 시 스킵.
    /// </summary>
    class procedure Delay(AMs: Cardinal; const AProc: TProc); static;

    /// <summary>
    ///   백그라운드에서 AFunc 실행하고 결과가 나올 때까지 호출 스레드를 블록(결과 반환).
    ///   메인 스레드에서 호출 금지(UI 프리즈) — ESCOperationCancelled 가 아닌 ESCAsyncError 발생.
    ///   백그라운드 파이프라인/순차합성(MCP 등)에서 사용. 워커 예외는 호출 스레드로 재전파.
    /// </summary>
    class function Await<T>(const AFunc: TFunc<T>): T; static;

    /// <summary>
    ///   여러 작업을 병렬 실행하고 전부 끝나면 메인에서 AOnDone 1회 호출.
    /// </summary>
    class procedure WhenAll(const AWorks: array of TProc; const AOnDone: TProc = nil; AExec: TSCAsyncExec = aePooled); static;
    /// <summary>
    ///   여러 작업 중 하나라도 끝나면 메인에서 AOnAny 1회 호출(나머지는 계속 진행).
    /// </summary>
    class procedure WhenAny(const AWorks: array of TProc; const AOnAny: TProc = nil; AExec: TSCAsyncExec = aePooled); static;

    /// <summary>
    ///   배열 항목을 병렬 처리. 완료 시 메인에서 AOnDone. AMaxConcurrency&lt;=0 이면 CPU 수.
    /// </summary>
    class procedure ParallelForEach<T>(const AItems: TArray<T>; const ABody: TProc<T>; const AOnDone: TProc = nil; AMaxConcurrency: Integer = 0); static;
    /// <summary>
    ///   [ALow..AHigh] 정수 구간 병렬 루프. 완료 시 메인에서 AOnDone.
    /// </summary>
    class procedure ParallelFor(ALow, AHigh: Integer; const ABody: TProc<Integer>; const AOnDone: TProc = nil; AMaxConcurrency: Integer = 0); static;

    /// <summary>
    ///   진행률 보고자 생성. AProc 는 메인 스레드에서 호출됨.
    /// </summary>
    class function NewProgress(const AProc: TProc<Integer>): ISCProgress; static;
    /// <summary>
    ///   두 토큰 중 하나라도 취소되면 취소된 것으로 보이는 링크 토큰.
    /// </summary>
    class function NewLinkedToken(const A, B: ISCCancellationToken): ISCCancellationToken; static;

    /// <summary>
    ///   컨텍스트 자동 상속 — 메인 스레드의 ThreadVar 값을 워커에 전파.
    ///   호출 시 메인에서 ACapture() 호출하여 값 캡처, 워커 진입 시 ARestore(value) 로 복원.
    ///   현재 사용처: SCPluginManifest 의 GThreadCurrentPlugin 자동 상속(플러그인 권한 검사).
    ///   nil 등록 해제 가능. core 가 app 에 의존하지 않도록 콜백 등록 방식.
    /// </summary>
    /// <remarks>반드시 startup 에서 1회만 등록한다. 진행 중인 Run/Await 가 이 핸들러를 읽는 동안
    ///   런타임에 교체하면(비동기화 class-var 인터페이스 스왑) 이론적 UAF 가 있으므로 런타임 교체 금지.</remarks>
    class procedure SetContextHandlers(const ACapture: TFunc<string>; const ARestore: TProc<string>); static;

    /// <summary>타입 있는 비동기 작업을 시작합니다. fluent 체이닝 빌더를 반환.
    /// <code>
    /// TSCAsync.Start&lt;string&gt;(function: string begin Result := DoWork; end)
    ///   .Target(Self)
    ///   .OnSuccess(procedure(const A: string) begin FEdit.Text := A; end)
    ///   .OnError(procedure(E: Exception) begin ShowMessage(E.Message); end)
    ///   .OnFinally(procedure begin FBtn.Enabled := True; end)
    ///   .Launch;
    /// </code>
    /// </summary>
    class function Start<T>(const AFunc: TFunc<T>): ISCAsyncTask<T>; static;

    /// <summary>
    ///   현재 스레드를 블록하고 메인 스레드에서 AProc을 실행합니다.
    ///   TThread.Synchronize 대체. MCP 서버 등에서 사용.
    /// </summary>
    class procedure Sync(const AProc: TProc); static;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SyncObjs,
  SCGlobal,
  SCLang,
  SCLog,
  SCThreadPool,
  SCUtils;
{$ENDREGION}

type
  { 워커가 읽고 메인이 쓰므로 값은 Interlocked 로 다룬다. }
  TSCAliveToken = class(TInterfacedObject, ISCAliveToken)
  strict private
    FAlive: Integer;
    function  GetAlive: Boolean;
    procedure SetAlive(AValue: Boolean);
  public
    constructor Create;
  end;

  TSCCancellationToken = class(TInterfacedObject, ISCCancellationToken)
  strict private
    FFlag: Integer;
  public
    procedure Cancel;
    procedure CancelAfter(AMs: Cardinal);
    function  FlagPtr: PInteger;
    function  IsCancelled: Boolean;
    procedure ThrowIfCancelled;
  end;

  TSCLinkedToken = class(TInterfacedObject, ISCCancellationToken)
  strict private
    FFlag: Integer;
    FA: ISCCancellationToken;
    FB: ISCCancellationToken;
  public
    constructor Create(const A, B: ISCCancellationToken);

    procedure Cancel;
    procedure CancelAfter(AMs: Cardinal);
    function  FlagPtr: PInteger;
    function  IsCancelled: Boolean;
    procedure ThrowIfCancelled;
  end;

  TSCProgress = class(TInterfacedObject, ISCProgress)
  strict private
    FProc: TProc<Integer>;
  public
    constructor Create(const AProc: TProc<Integer>);

    procedure Report(AValue: Integer);
  end;

  TSCCounter = class(TInterfacedObject, ISCCounter)
  strict private
    FRemaining: Integer;
    FFired: Integer;

    FOnDone: TProc;
    FOnce: Boolean;
  public
    constructor Create(ACount: Integer; const AOnDone: TProc; AOnce: Boolean = False);

    procedure Done;
  end;

{$REGION 'TSCCancellationToken'}

{$REGION 'TSCAliveToken'}
constructor TSCAliveToken.Create;
begin
  inherited Create;

  FAlive := 1;
end;

function TSCAliveToken.GetAlive: Boolean;
begin
  Result := TInterlocked.CompareExchange(FAlive, 0, 0) <> 0;
end;

procedure TSCAliveToken.SetAlive(AValue: Boolean);
begin
  if AValue then
  begin
    TInterlocked.Exchange(FAlive, 1);
  end
  else
  begin
    TInterlocked.Exchange(FAlive, 0);
  end;
end;
{$ENDREGION}

procedure TSCCancellationToken.Cancel;
begin
  TInterlocked.Exchange(FFlag, 1);
end;

procedure TSCCancellationToken.CancelAfter(AMs: Cardinal);
var
  LSelf: ISCCancellationToken;
  LMs: Cardinal;
begin
  LSelf := Self; { 대기 동안 토큰 유지 }
  LMs := AMs;
  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(LMs);
      LSelf.Cancel;
    end
  ).Start;
end;

function TSCCancellationToken.FlagPtr: PInteger;
begin
  Result := @FFlag;
end;

function TSCCancellationToken.IsCancelled: Boolean;
begin
  Result := TInterlocked.CompareExchange(FFlag, 0, 0) <> 0;
end;

procedure TSCCancellationToken.ThrowIfCancelled;
begin
  if IsCancelled then
    raise ESCOperationCancelled.Create(SRes(@SOperationCancelled));
end;

{$ENDREGION}

{$REGION 'TSCLinkedToken'}

constructor TSCLinkedToken.Create(const A, B: ISCCancellationToken);
begin
  inherited Create;

  FA := A;
  FB := B;
end;

procedure TSCLinkedToken.Cancel;
begin
  TInterlocked.Exchange(FFlag, 1);
end;

procedure TSCLinkedToken.CancelAfter(AMs: Cardinal);
var
  LSelf: ISCCancellationToken;
  LMs: Cardinal;
begin
  LSelf := Self;
  LMs := AMs;
  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(LMs);
      LSelf.Cancel;
    end
  ).Start;
end;

function TSCLinkedToken.FlagPtr: PInteger;
begin
  Result := @FFlag; { 주의: 소스 토큰은 반영 안 함(자체 플래그만) — DLL 전달은 소스 토큰 사용 }
end;

function TSCLinkedToken.IsCancelled: Boolean;
begin
  Result := (TInterlocked.CompareExchange(FFlag, 0, 0) <> 0)
            or ((FA <> nil) and FA.IsCancelled)
            or ((FB <> nil) and FB.IsCancelled);
end;

procedure TSCLinkedToken.ThrowIfCancelled;
begin
  if IsCancelled then
    raise ESCOperationCancelled.Create(SRes(@SOperationCancelled));
end;

{$ENDREGION}

{$REGION 'TSCProgress'}

constructor TSCProgress.Create(const AProc: TProc<Integer>);
begin
  inherited Create;

  FProc := AProc;
end;

procedure TSCProgress.Report(AValue: Integer);
var
  LV: Integer;
  LP: TProc<Integer>;
begin
  LV := AValue;
  LP := FProc;
  TSCAsync.Post(
    procedure
    begin
      if Assigned(LP) then
        LP(LV);
    end);
end;

{$ENDREGION}

{$REGION 'TSCCounter'}

constructor TSCCounter.Create(ACount: Integer; const AOnDone: TProc; AOnce: Boolean);
begin
  inherited Create;

  FRemaining := ACount;
  FOnDone := AOnDone;
  FOnce := AOnce;
end;

procedure TSCCounter.Done;
var
  LFire: Boolean;
begin
  if FOnce then
    LFire := TInterlocked.CompareExchange(FFired, 1, 0) = 0
  else
    LFire := TInterlocked.Decrement(FRemaining) = 0;

  if LFire and Assigned(FOnDone) then
    TSCAsync.Post(FOnDone);
end;

{$ENDREGION}

{$REGION 'TSCAsyncTask<T>'}

constructor TSCAsyncTask<T>.Create(const AFunc: TFunc<T>);
begin
  inherited Create;

  FFunc := AFunc;
end;

function TSCAsyncTask<T>.Cancelable(const AToken: ISCCancellationToken): ISCAsyncTask<T>;
begin
  FToken := AToken;
  Result := Self;
end;

procedure TSCAsyncTask<T>.Launch;
var
  LSelf: ISCAsyncTask<T>;
begin
  LSelf := Self; { Launch 복귀 이후에도 Run 콜백이 끝날 때까지 객체 유지 }
  TSCAsync.Run(
    procedure
    begin
      FResult := FFunc();
    end,
    procedure
    var
      LCancelled: Boolean;
    begin
      LCancelled := (FToken <> nil) and FToken.IsCancelled;
      try
        if LCancelled then
        begin
          if Assigned(FOnCancel) and ((FTarget = nil) or TSCAsync.Alive(FTarget)) then
          begin
            try
              FOnCancel();
            except
              on E: Exception do
                TSCAsync.LogError(E, 'Task.Cancel');
            end;
          end;
        end
        else
        if Assigned(FOnSuccess) then
        begin
          if (FTarget = nil) or TSCAsync.Alive(FTarget) then
          begin
            try
              FOnSuccess(FResult);
            except
              on ES: Exception do
                TSCAsync.LogError(ES, 'Task.Success');
            end;
          end;
        end;
      finally
        if Assigned(FOnFinally) then
        begin
          try
            FOnFinally();
          except
            on EF: Exception do
              TSCAsync.LogError(EF, 'Task.Finally');
          end;
        end;
        LSelf := nil;
      end;
    end,
    procedure(E: Exception)
    var
      LCancelled: Boolean;
    begin
      LCancelled := (FToken <> nil) and FToken.IsCancelled;
      try
        if LCancelled then
        begin
          if Assigned(FOnCancel) and ((FTarget = nil) or TSCAsync.Alive(FTarget)) then
          begin
            try
              FOnCancel();
            except
              on EC: Exception do
                TSCAsync.LogError(EC, 'Task.Cancel');
            end;
          end;
        end
        else
        if Assigned(FOnError) then
        begin
          if (FTarget = nil) or TSCAsync.Alive(FTarget) then
          begin
            try
              FOnError(E);
            except
              on EE: Exception do
                TSCAsync.LogError(EE, 'Task.Error');
            end;
          end;
        end
        else
          TSCAsync.LogError(E, 'Task');
      finally
        if Assigned(FOnFinally) then
        begin
          try
            FOnFinally();
          except
            on EF: Exception do
              TSCAsync.LogError(EF, 'Task.Finally');
          end;
        end;
        LSelf := nil;
      end;
    end,
    FExec
  );
end;

function TSCAsyncTask<T>.OnCancel(const AProc: TProc): ISCAsyncTask<T>;
begin
  FOnCancel := AProc;
  Result := Self;
end;

function TSCAsyncTask<T>.OnError(const AProc: TProc<Exception>): ISCAsyncTask<T>;
begin
  FOnError := AProc;
  Result := Self;
end;

function TSCAsyncTask<T>.OnFinally(const AProc: TProc): ISCAsyncTask<T>;
begin
  FOnFinally := AProc;
  Result := Self;
end;

function TSCAsyncTask<T>.OnSuccess(const AProc: TProc<T>): ISCAsyncTask<T>;
begin
  FOnSuccess := AProc;
  Result := Self;
end;

function TSCAsyncTask<T>.Pooled: ISCAsyncTask<T>;
begin
  FExec := aePooled;
  Result := Self;
end;

function TSCAsyncTask<T>.Target(AComp: TComponent): ISCAsyncTask<T>;
begin
  FTarget := AComp;
  Result := Self;
end;

{$ENDREGION}

{$REGION 'TSCAsync'}

class function TSCAsync.Alive(AComp: TComponent): Boolean;
begin
  Result := (not TSCGlobal.ShuttingDown)
            and (AComp <> nil)
            and (not (csDestroying in AComp.ComponentState))
            and (not (csDesigning in AComp.ComponentState));
end;

class procedure TSCAsync.LogError(E: Exception; const AContext: string);
begin
  var LMsg := Format('[%s] %s: %s', [AContext, E.ClassName, E.Message]);
  ODS('[ASYNC] %s', [LMsg]);
  try
    TSCLog.Instance.Error(LMsg, 'ASYNC');
  except
    { 로그 실패 시 무시 — ODS는 이미 출력됨 }
  end;
end;

class function TSCAsync.NewCancellationToken: ISCCancellationToken;
begin
  Result := TSCCancellationToken.Create;
end;

class function TSCAsync.NewAliveToken: ISCAliveToken;
begin
  Result := TSCAliveToken.Create;
end;

class procedure TSCAsync.PostAlive(const AToken: ISCAliveToken; const AProc: TProc);
begin
  if not Assigned(AProc) then
  begin
    Exit;
  end;

  { 토큰을 <b>캡처</b>한다 — 참조 카운트로 살아 있으므로 소유자가 죽은 뒤에도 안전하게 읽는다. }
  var LToken := AToken;

  Post(
    procedure
    begin
      if Assigned(LToken) and not LToken.Alive then
      begin
        Exit;
      end;

      AProc();
    end);
end;

class procedure TSCAsync.Post(const AProc: TProc);
var
  LProc: TProc;
begin
  LProc := AProc;
  TThread.ForceQueue(nil,
    procedure
    begin
      if TSCGlobal.ShuttingDown then
        Exit;

      try
        LProc();
      except
        on E: Exception do
          TSCAsync.LogError(E, 'Post');
      end;
    end);
end;

class procedure TSCAsync.RunOnBackground(AExec: TSCAsyncExec; const AProc: TProc);
begin
  if AExec = aePooled then
    TSCThreadPool.QueueWork(AProc)
  else
    TThread.CreateAnonymousThread(AProc).Start;
end;

class function TSCAsync.NewCounter(ACount: Integer; const AOnDone: TProc): ISCCounter;
begin
  Result := TSCCounter.Create(ACount, AOnDone);
end;

class procedure TSCAsync.Run(const AWork: TProc; const ADone: TProc; const AOnError: TProc<Exception>; AExec: TSCAsyncExec);
var
  { 클로저가 캡처하는 변수는 인라인이 아닌 var 블록 선언 필요 }
  LWork, LDone: TProc;
  LOnError: TProc<Exception>;
  LContext: string;
  LCapture: TFunc<string>;
  LRestore: TProc<string>;
begin
  LWork := AWork;
  LDone := ADone;
  LOnError := AOnError;

  { 메인 스레드 컨텍스트 캡처 — Capture/Restore 핸들러가 등록된 경우만.
    SCPluginManifest 가 plugin 컨텍스트 자동 상속용으로 등록한다. }
  LCapture := FContextCapture;
  LRestore := FContextRestore;
  if Assigned(LCapture) then
    LContext := LCapture()
  else
    LContext := '';

  RunOnBackground(AExec,
    procedure
    var
      LError: Exception;
    begin
      LError := nil;
      { 워커 진입 — 컨텍스트 복원. finally 로 종료 시 클리어. }
      if Assigned(LRestore) then
        LRestore(LContext);

      try
        try
          LWork();
        except
          on E: Exception do
            LError := Exception(AcquireExceptionObject);
        end;
      finally
        { 워커 종료 — ThreadVar 컨텍스트 빈 값으로 복원 (스레드 풀 재사용 대비). }
        if Assigned(LRestore) then
          LRestore('');
      end;

      TThread.Queue(nil,
        procedure
        begin
          if TSCGlobal.ShuttingDown then
          begin
            LError.Free;
            Exit;
          end;

          if LError <> nil then
          begin
            try
              if Assigned(LOnError) then
                LOnError(LError)
              else
                TSCAsync.LogError(LError, 'Run');
            finally
              LError.Free;
            end;
          end
          else
          if Assigned(LDone) then
          begin
            try
              LDone();
            except
              on E: Exception do
                TSCAsync.LogError(E, 'Run.Done');
            end;
          end;
        end);
    end);
end;

class procedure TSCAsync.SetContextHandlers(const ACapture: TFunc<string>; const ARestore: TProc<string>);
begin
  FContextCapture := ACapture;
  FContextRestore := ARestore;
end;

class function TSCAsync.Start<T>(const AFunc: TFunc<T>): ISCAsyncTask<T>;
begin
  Result := TSCAsyncTask<T>.Create(AFunc);
end;

class procedure TSCAsync.SpawnCounted(AExec: TSCAsyncExec; const AWork: TProc; const ACounter: ISCCounter);
begin
  RunOnBackground(AExec,
    procedure
    begin
      try
        if Assigned(AWork) then
          AWork();
      except
        on E: Exception do
          TSCAsync.LogError(E, 'WhenAll/Any');
      end;

      ACounter.Done;
    end);
end;

class procedure TSCAsync.Delay(AMs: Cardinal; const AProc: TProc);
var
  LProc: TProc;
  LMs: Cardinal;
begin
  LProc := AProc;
  LMs := AMs;
  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(LMs);
      TSCAsync.Post(LProc); { Post 가 ShuttingDown 가드 }
    end
  ).Start;
end;

class function TSCAsync.Await<T>(const AFunc: TFunc<T>): T;
var
  LEvent: TEvent;
  LResult: T;
  LError: Pointer;
  LFunc: TFunc<T>;
begin
  if TThread.Current.ThreadID = MainThreadID then
    raise ESCAsyncError.Create(SRes(@SAwaitNotAllowedOnMainThread));

  LFunc := AFunc;
  LError := nil;
  LEvent := TEvent.Create(nil, True, False, '');
  try
    RunOnBackground(aeDedicated,
      procedure
      begin
        try
          LResult := LFunc();
        except
          LError := TObject(AcquireExceptionObject);
        end;
        LEvent.SetEvent;
      end);
    LEvent.WaitFor(INFINITE);
  finally
    LEvent.Free;
  end;

  if LError <> nil then
    raise Exception(LError); { 호출 스레드로 재전파 }

  Result := LResult;
end;

class procedure TSCAsync.WhenAll(const AWorks: array of TProc; const AOnDone: TProc; AExec: TSCAsyncExec);
var
  LCounter: ISCCounter;
begin
  if Length(AWorks) = 0 then
  begin
    if Assigned(AOnDone) then
      TSCAsync.Post(AOnDone);

    Exit;
  end;

  LCounter := NewCounter(Length(AWorks), AOnDone);
  for var I := 0 to High(AWorks) do
    SpawnCounted(AExec, AWorks[I], LCounter);
end;

class procedure TSCAsync.WhenAny(const AWorks: array of TProc; const AOnAny: TProc; AExec: TSCAsyncExec);
var
  LCounter: ISCCounter;
begin
  if Length(AWorks) = 0 then
  begin
    if Assigned(AOnAny) then
      TSCAsync.Post(AOnAny);
    Exit;
  end;

  LCounter := TSCCounter.Create(Length(AWorks), AOnAny, True); { Once }
  for var I := 0 to High(AWorks) do
    SpawnCounted(AExec, AWorks[I], LCounter);
end;

class procedure TSCAsync.ParallelForEach<T>(const AItems: TArray<T>; const ABody: TProc<T>; const AOnDone: TProc; AMaxConcurrency: Integer);
var
  LN: Integer;
  LWorkers: Integer;
  LNextIndex: Integer;
  LCounter: ISCCounter;
  LItems: TArray<T>;
  LBody: TProc<T>;
begin
  LN := Length(AItems);
  if LN = 0 then
  begin
    if Assigned(AOnDone) then
      TSCAsync.Post(AOnDone);
    Exit;
  end;

  LWorkers := AMaxConcurrency;
  if LWorkers <= 0 then
    LWorkers := TThread.ProcessorCount;

  if LWorkers > LN then
    LWorkers := LN;

  LItems := AItems;
  LBody := ABody;
  LNextIndex := 0;
  LCounter := NewCounter(LWorkers, AOnDone);

  for var i := 1 to LWorkers do
    RunOnBackground(aePooled,
      procedure
      var
        LI: Integer;
      begin
        try
          repeat
            LI := TInterlocked.Increment(LNextIndex) - 1;
            if LI >= LN then
              Break;

            try
              LBody(LItems[LI]);
            except
              on E: Exception do
                TSCAsync.LogError(E, 'ParallelForEach');
            end;
          until False;
        finally
          LCounter.Done;
        end;
      end);
end;

class procedure TSCAsync.ParallelFor(ALow, AHigh: Integer; const ABody: TProc<Integer>; const AOnDone: TProc; AMaxConcurrency: Integer);
var
  LN: Integer;
  LWorkers: Integer;
  LNext: Integer;
  LHigh: Integer;
  LCounter: ISCCounter;
  LBody: TProc<Integer>;
begin
  if AHigh < ALow then
  begin
    if Assigned(AOnDone) then
      TSCAsync.Post(AOnDone);

    Exit;
  end;

  LN := AHigh - ALow + 1;
  LWorkers := AMaxConcurrency;
  if LWorkers <= 0 then
    LWorkers := TThread.ProcessorCount;

  if LWorkers > LN then
    LWorkers := LN;

  LHigh := AHigh;
  LBody := ABody;
  LNext := ALow;
  LCounter := NewCounter(LWorkers, AOnDone);
  for var i := 1 to LWorkers do
    RunOnBackground(aePooled,
      procedure
      var
        LI: Integer;
      begin
        try
          repeat
            LI := TInterlocked.Increment(LNext) - 1;
            if LI > LHigh then
              Break;

            try
              LBody(LI);
            except
              on E: Exception do
                TSCAsync.LogError(E, 'ParallelFor');
            end;
          until False;
        finally
          LCounter.Done;
        end;
      end
    );
end;

class function TSCAsync.NewProgress(const AProc: TProc<Integer>): ISCProgress;
begin
  Result := TSCProgress.Create(AProc);
end;

class function TSCAsync.NewLinkedToken(const A, B: ISCCancellationToken): ISCCancellationToken;
begin
  Result := TSCLinkedToken.Create(A, B);
end;

class procedure TSCAsync.Sync(const AProc: TProc);
var
  LProc: TProc;
begin
  LProc := AProc;

  if TThread.Current.ThreadID = MainThreadID then
  begin
    try
      LProc();
    except
      on E: Exception do
        TSCAsync.LogError(E, 'Sync');
    end;
  end
  else
    TThread.Synchronize(nil,
      procedure
      begin
        if TSCGlobal.ShuttingDown then
          Exit;

        try
          LProc();
        except
          on E: Exception do
            TSCAsync.LogError(E, 'Sync');
        end;
      end);
end;

{$ENDREGION}

end.
