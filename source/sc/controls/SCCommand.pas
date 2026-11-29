/// <summary>
///   통합 명령 시스템. 메뉴, 툴바, 단축키에서 공유합니다.
/// </summary>
unit SCCommand;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Actions,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Messages,   { TWMKey — 전역 단축키 훅 시그니처 }
  Vcl.ActnList,
  Vcl.Controls,      { KeyDataToShiftState }
  Vcl.Forms,
  Vcl.Menus,
  SCAsync,   { ISCCancellationToken · ISCAliveToken · TSCAsync.Run — 오래 걸리는 명령 }
  SCEvents,  { TSCNotifyProc — 호출자를 받는 실행 본문 }
  SCLang,
  SCLink,
  SCValue,   { ISCValue — 파라미터 있는 명령 }
  SCLog;
{$ENDREGION}

type
  TSCCommand = class;
  TSCCommandManager = class;

  /// <summary>명령이 해제되기 직전에 그 명령을 묶어 둔 쪽에 알리는 콜백.</summary>
  /// <remarks>받는 쪽은 들고 있던 명령 참조를 끊는다. 여기서 명령의 다른 멤버를 읽지 않는다.</remarks>
  TSCCommandFreedEvent = procedure(ACommand: TSCCommand) of object;

  /// <summary>
  ///   자기만의 명령 스코프를 갖는 컨테이너(주로 폼). 액션이 Owner 사슬을 거슬러 올라가며
  ///   이 인터페이스를 찾아 <b>폼별 명령</b>을 먼저 해석한다.
  /// </summary>
  /// <remarks>
  ///   주의: 스코프 규칙(설계서 열린 질문 4의 결정): <b>폼별 우선 → 전역 폴백</b>.
  ///   같은 이름이 양쪽에 있으면 폼별이 이긴다 — 화면이 앱 공통 명령을 자기 방식으로
  ///   덮어쓸 수 있어야 하기 때문이다. 폼별에 없으면 전역
  ///   (<see cref="TSCCommandManager.Instance"/>)에서 찾는다.
  ///   <para>이 인터페이스를 여기(SCCommand)에 두는 이유는 순환 참조 방지다 —
  ///   SCForm 이 SCCommand 를 쓰므로 그 반대 방향 참조를 만들 수 없다.</para>
  /// </remarks>
  ISCCommandScope = interface
    ['{7B2A1C64-9E3D-4F58-8A11-5C0D2E7F4B93}']
    /// <summary>이 스코프가 보유한 명령 매니저.</summary>
    function CommandScope: TSCCommandManager;
  end;

  /// <summary>
  ///   명령 상태 갱신 콜백
  /// </summary>
  TSCCommandUpdateProc = reference to procedure(ACmd: TSCCommand);

  /// <summary>
  ///   오래 걸리는 명령의 본문. 워커 스레드에서 돈다.
  /// </summary>
  /// <remarks>
  ///   주의: <b>여기서 UI 를 만지지 말 것</b> — 워커 스레드다. 화면에 알릴 것은
  ///   <paramref name="AProgress"/> 로 보내고, 끝난 뒤의 갱신은
  ///   <see cref="TSCCommand.OnAsyncDone"/> 에서 한다(그쪽은 메인 스레드다).
  ///   <para><paramref name="ACancelled"/> 를 주기적으로 확인해 True 면 곧바로 빠져나온다 —
  ///   확인하지 않으면 '취소' 를 눌러도 끝까지 돈다.</para>
  /// </remarks>
  /// <param name="AProgress">0..100 을 보고할 대상. <c>nil</c> 일 수 있다.</param>
  /// <param name="ACancelled">취소 여부를 묻는 함수.</param>
  TSCCommandAsyncProc = reference to procedure(const AProgress: TProc<Integer>;
    const ACancelled: TFunc<Boolean>);

  /// <summary>
  ///   통합 명령. 메뉴/툴바/단축키에서 공유됩니다.
  /// </summary>
  TSCCommand = class
  private
    FCaption: string;
    FCategory: string;
    FChecked: Boolean;
    FDescription: string;
    FDisabledHint: string;
    FEnabled: Boolean;
    FFreeObservers: TList<TSCCommandFreedEvent>;   { 해제 통지 — 쓸 때 만든다 }
    FGroupIndex: Integer;
    FHint: string;
    FIconName: string;
    FManager: TSCCommandManager;   { 등록된 매니저 — 라디오 그룹 형제를 찾는 데 쓴다 }
    FDefaultShortcut: string;      { Add 가 받은 단축키 — 키맵에 없는 명령을 되돌릴 자리 }
    FHotkeyAllowed: Boolean;       { Add 의 ARegisterHotkey — 나중에 받은 키에도 단축키 액션을 만들지 }
    FName: string;
    FShim: TObject;  { TSCActionShim — 키맵 변경 시 ShortCut 갱신 대상 }
    FShortcut: string;
    FSecondaryShortcuts: string;
    FUseCount: Integer;
    FRunning: Boolean;
    FProgress: Integer;
    FCancelToken: ISCCancellationToken;
    FAlive: ISCAliveToken;   { 해제된 명령을 비동기 콜백이 건드리지 않게 하는 표식 }
    FOnExecuteAsync: TSCCommandAsyncProc;
    FOnAsyncDone: TSCCommandUpdateProc;
    FOnProgress: TSCCommandUpdateProc;
    FLastUsed: TDateTime;
    FTag: NativeInt;
    FVisible: Boolean;

    { 조건자 — 매 갱신마다 다시 평가된다. OnUpdate 와 <b>따로</b> 두는 이유는
      EnabledIf 와 VisibleIf 를 함께 걸었을 때 서로 덮어쓰지 않게 하기 위해서다. }
    FEnabledPredicate: TFunc<Boolean>;
    FVisiblePredicate: TFunc<Boolean>;

    { 실행 중에만 유효한 호출자. 재진입(명령이 다른 명령을 부르는 경우)에 대비해
      Execute 가 진입 시 저장하고 빠져나올 때 되돌린다. }
    FInvoker: TObject;

    FOnExecute: TProc;
    FOnExecuteParam: TProc<ISCValue>;
    FOnExecuteSender: TSCNotifyProc;
    FOnUpdate: TSCCommandUpdateProc;

    procedure SetChecked(AValue: Boolean);
    procedure RunAsync(ASender: TObject);
  public
    constructor Create(const AName: string);
    destructor Destroy; override;

    /// <summary>
    ///   이 명령이 해제될 때 불릴 콜백을 등록한다. 명령 <b>객체</b>를 쥐고 있는 쪽(메뉴 항목 등)이
    ///   묶을 때 부른다.
    /// </summary>
    /// <remarks>
    ///   주의: 명령은 매니저가 소유해 <c>Remove</c> 한 번에 사라진다 — 쥐고 있던 쪽이 그 사실을 모르면
    ///   다음에 그릴 때 해제된 객체를 읽는다. 받는 쪽이 먼저 사라지면
    ///   <see cref="RemoveFreeObserver"/> 로 해지해야 한다. 같은 콜백을 두 번 등록하지 않는다.
    /// </remarks>
    /// <param name="AHandler">해제 직전에 불릴 콜백.</param>
    procedure AddFreeObserver(const AHandler: TSCCommandFreedEvent);
    /// <summary>
    ///   <see cref="AddFreeObserver"/> 로 등록한 콜백을 해지한다. 등록되지 않았으면 아무 일도 하지 않는다.
    /// </summary>
    /// <param name="AHandler">등록할 때 넘긴 콜백.</param>
    procedure RemoveFreeObserver(const AHandler: TSCCommandFreedEvent);

    /// <summary>
    ///   명령을 실행합니다. Enabled일 때만 동작합니다.
    /// </summary>
    procedure Execute; overload;
    /// <summary>
    ///   파라미터를 넘겨 실행합니다(예: 열 레코드 id). Enabled일 때만 동작합니다.
    /// </summary>
    /// <param name="AParam">이름-값 파라미터. nil 이면 무인자 실행과 같다.</param>
    /// <remarks>
    ///   주의: 핸들러는 <b>하나만</b> 돈다 — <see cref="OnExecuteParam"/> → <see cref="OnExecuteSender"/>
    ///   → <see cref="OnExecute"/> 순으로 <b>먼저 지정된 하나</b>만 실행된다. <c>SCEvents</c> 의
    ///   "둘 다 호출" 규칙을 여기서는 따르지 않는다: 알림 이벤트와 달리 명령은
    ///   <b>두 번 실행되면 그 자체가 버그</b>다 (저장이 두 번 일어난다).
    /// </remarks>
    procedure Execute(const AParam: ISCValue); overload;
    /// <summary>
    ///   <b>호출자를 밝히며</b> 실행합니다. 툴바 버튼·메뉴 항목처럼 같은 명령을 거는 곳이
    ///   여럿일 때, 핸들러가 어디서 눌렸는지 구분할 수 있게 합니다. Enabled일 때만 동작합니다.
    /// </summary>
    /// <param name="AParam">이름-값 파라미터. nil 이면 무인자 실행과 같다.</param>
    /// <param name="ASender">
    ///   실행을 일으킨 객체(툴바 아이템·메뉴 아이템 등). 실행하는 동안
    ///   <see cref="Invoker"/> 로 읽을 수 있고, <see cref="OnExecuteSender"/> 에 그대로 전달된다.
    /// </param>
    /// <remarks>
    ///   주의: 인자 없는 <c>Execute</c> 오버로드와 헷갈리지 않도록 파라미터를 함께 받는다 —
    ///   <c>Execute(nil, LItem)</c> 처럼 부른다.
    /// </remarks>
    procedure Execute(const AParam: ISCValue; ASender: TObject); overload;

    /// <summary>
    ///   상태를 다시 계산합니다 — 조건자를 평가한 뒤 <c>OnUpdate</c> 를 부릅니다.
    /// </summary>
    /// <remarks>
    ///   주의: 소비자(툴바·메뉴·액션)는 이것을 직접 부르지 않는다. 유휴 시간에
    ///   <see cref="TSCCommandManager"/> 가 전부 한 번씩 돌려 주므로, 그리는 쪽은
    ///   그냥 <c>Enabled</c>/<c>Visible</c> 을 읽으면 된다(그릴 때마다 조건자를
    ///   평가하면 매 프레임 비용이 된다).
    /// </remarks>
    procedure DoUpdate;

    /// <summary>활성 여부를 매번 계산합니다. nil 이면 고정값(<c>Enabled</c>)을 씁니다.</summary>
    property EnabledPredicate: TFunc<Boolean> read FEnabledPredicate write FEnabledPredicate;
    /// <summary>표시 여부를 매번 계산합니다.</summary>
    property VisiblePredicate: TFunc<Boolean> read FVisiblePredicate write FVisiblePredicate;

    /// <summary>명령 분류(예: '파일', '편집'). 팔레트·단축키 설정 화면이 이것으로 묶습니다.</summary>
    /// <remarks>
    ///   주의: 명령이 수십 개를 넘으면 <b>분류 없이는 찾을 수 없다</b>. 비워 두면 분류 없는
    ///   묶음으로 들어간다.
    ///   <para>이름을 도트 네임스페이스(<c>file.save</c>)로 지었다면 앞머리를 그대로
    ///   쓰는 것이 자연스럽다 — 다만 <b>표시용</b>이므로 번역된 이름을 넣어도 된다.</para>
    /// </remarks>
    property Category: string read FCategory write FCategory;

    /// <summary>지금 실행할 수 <b>없는 이유</b>. 비활성일 때 툴팁·스크린 리더가 이것을 읽습니다.</summary>
    /// <remarks>
    ///   주의: <b>단추가 회색인데 왜인지 모르는 것</b>은 흔한 실패다. 여기에 한 줄을 적어 두면
    ///   그 자리에서 답이 된다 — "먼저 행을 선택하세요", "문서를 저장한 뒤에 할 수 있습니다".
    ///   <para>비어 있으면 종전과 같이 평범한 힌트만 나간다(무회귀).</para>
    ///   <para>조건에 따라 이유가 달라지면 <see cref="OnUpdate"/> 에서 갈아 끼운다 —
    ///   유휴마다 도는 자리가 이미 있으므로 조건자를 하나 더 두지 않는다.</para>
    /// </remarks>
    /// <example>
    ///   <code>
    ///   LCmd.EnabledPredicate := function: Boolean begin Result := Grid.SelectedCount &gt; 0; end;
    ///   LCmd.DisabledHint := '먼저 행을 선택하세요';
    ///   </code>
    /// </example>
    property DisabledHint: string read FDisabledHint write FDisabledHint;

    /// <summary>툴바·메뉴·명령 팔레트에 표시되는 명령 제목.</summary>
    property Caption: string read FCaption write FCaption;
    /// <summary>
    ///   체크(토글) 상태. <see cref="GroupIndex"/> 가 0 이 아니면 <b>라디오</b>로 동작해,
    ///   True 로 바꾸는 순간 같은 그룹의 다른 명령이 모두 꺼집니다.
    /// </summary>
    property Checked: Boolean read FChecked write SetChecked;
    /// <summary>
    ///   라디오 그룹 번호. <b>0(기본)이면 배타가 아닌 단순 토글</b>입니다.
    /// </summary>
    /// <remarks>
    ///   보기 모드(목록/타일/상세)나 정렬 방향처럼 <b>여럿 중 하나만</b> 켜져야 하는 것을
    ///   명령으로 만들 때 쓴다. 배타는 <b>같은 매니저 안에서만</b> 적용된다 — 폼 스코프
    ///   명령이 전역 스코프의 같은 그룹 번호를 끄지 않는다(스코프가 다르면 남남이다).
    /// </remarks>
    property GroupIndex: Integer read FGroupIndex write FGroupIndex;
    /// <summary>
    ///   툴팁 내 구분선 아래 표시되는 상세 설명. 비어있으면 단일 행 툴팁.
    /// </summary>
    property Description: string read FDescription write FDescription;
    /// <summary>명령을 실행할 수 있는지 나타낸다. <see cref="EnabledPredicate"/> 가 있으면 갱신할 때 그 결과로 바뀐다.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>
    ///   툴팁 텍스트. 비어있으면 Caption + Shortcut 조합.
    /// </summary>
    property Hint: string read FHint write FHint;
    /// <summary>연결된 툴바·메뉴에서 표시할 SVG 아이콘을 찾는 데 쓰는 이름.</summary>
    property IconName: string read FIconName write FIconName;
    /// <summary>매니저가 명령을 등록하고 찾을 때 쓰는 고유 키.</summary>
    property Name: string read FName;
    /// <summary>툴팁·메뉴에 표시하고 단축키 조회에 쓰는 주 단축키 문자열.</summary>
    /// <remarks>주의: 이 값만 바꾸면 매니저가 이미 등록한 VCL 액션은 기존 키를 유지한다.</remarks>
    property Shortcut: string read FShortcut write FShortcut;

    /// <summary>보조 단축키 — 세미콜론으로 여럿을 적는다(<c>F2;Ctrl+R</c>).</summary>
    /// <remarks>
    ///   주의: 같은 명령에 두 키를 걸고 싶은 자리가 있다(<c>Ctrl+S</c> 와 <c>F2</c>). 주 단축키는
    ///   <see cref="Shortcut"/> 하나로 두어 <b>화면에 무엇을 적을지</b>가 흔들리지 않게 하고,
    ///   나머지는 여기에 모은다 — 툴팁·메뉴에는 주 단축키만 나온다.
    ///   <para>등록은 <see cref="TSCCommandManager.Add"/> 가 하지 않는다.
    ///   <see cref="TSCCommandManager.RegisterSecondary"/> 를 따로 부른다 — 이미 등록된
    ///   명령에 나중에 얹는 것이 보통이기 때문이다.</para>
    /// </remarks>
    property SecondaryShortcuts: string read FSecondaryShortcuts write FSecondaryShortcuts;

    /// <summary>이 명령이 실행된 횟수(이번 실행 중 누적).</summary>
    /// <remarks>주의: 명령 팔레트가 자주 쓰는 것을 위로 올릴 때 쓴다.</remarks>
    property UseCount: Integer read FUseCount;
    /// <summary>마지막으로 실행된 시각. 한 번도 실행하지 않았으면 0.</summary>
    property LastUsed: TDateTime read FLastUsed;

    /// <summary>오래 걸리는 본문. 지정하면 <see cref="Execute"/> 가 워커 스레드로 돌린다.</summary>
    /// <remarks>
    ///   주의: <b>지정하는 순간 그 명령은 비동기가 된다</b> — <c>Execute</c> 가 곧바로 돌아오고
    ///   본문은 뒤에서 돈다. 동기 핸들러(<see cref="OnExecute"/> 등)보다 <b>앞선다</b>.
    ///   <para>주의: <b>도는 동안 다시 실행되지 않는다</b>(<see cref="Running"/> 이 True 면
    ///   <c>Execute</c> 가 물러난다) — 저장이 두 번 걸리는 것을 막는다.</para>
    /// </remarks>
    property OnExecuteAsync: TSCCommandAsyncProc read FOnExecuteAsync write FOnExecuteAsync;
    /// <summary>비동기 본문이 끝난 뒤 <b>메인 스레드</b>에서 불린다(실패해도 불린다).</summary>
    property OnAsyncDone: TSCCommandUpdateProc read FOnAsyncDone write FOnAsyncDone;
    /// <summary>진행률이 바뀔 때 <b>메인 스레드</b>에서 불린다. <see cref="Progress"/> 를 읽는다.</summary>
    property OnProgress: TSCCommandUpdateProc read FOnProgress write FOnProgress;

    /// <summary>비동기 본문이 지금 도는 중인가.</summary>
    property Running: Boolean read FRunning;
    /// <summary>마지막으로 보고된 진행률(0..100).</summary>
    property Progress: Integer read FProgress;

    /// <summary>도는 중인 비동기 본문에 취소를 요청한다.</summary>
    /// <remarks>
    ///   주의: <b>즉시 멈추지 않는다</b> — 본문이 <c>ACancelled</c> 를 확인하는 자리에서 빠져나온다.
    ///   확인하지 않는 본문은 끝까지 돈다.
    /// </remarks>
    procedure Cancel;
    /// <summary>호출자 코드에서 명령에 붙여 둘 정수 값.</summary>
    property Tag: NativeInt read FTag write FTag;
    /// <summary>
    ///   표시 여부. False 면 이 명령에 묶인 툴바·메뉴 항목이 <b>사라집니다</b>.
    /// </summary>
    /// <remarks>권한이 없는 기능을 흐리게 두지 않고 감출 때 쓴다(TAction.Visible 과 같은 역할).</remarks>
    property Visible: Boolean read FVisible write FVisible;

    /// <summary>
    ///   실행을 일으킨 객체 — <b>실행하는 동안에만</b> 유효하고, 그 밖에서는 nil 입니다.
    /// </summary>
    /// <remarks>
    ///   <see cref="OnExecute"/> 처럼 인자를 받지 않는 기존 핸들러가 호출자를 알아야 할 때
    ///   쓴다(핸들러 시그니처를 바꾸지 않고 출처를 구분하는 길). 호출자를 넘기지 않은
    ///   <c>Execute</c> 로 실행되면 nil 이다.
    /// </remarks>
    property Invoker: TObject read FInvoker;

    /// <summary>비동기·파라미터·호출자 실행 핸들러가 모두 비어 있을 때 호출되는 무인자 실행 본문.</summary>
    property OnExecute: TProc read FOnExecute write FOnExecute;
    /// <summary>
    ///   파라미터를 받는 실행 본문. 지정하면 <see cref="OnExecute"/> 보다 우선한다.
    /// </summary>
    property OnExecuteParam: TProc<ISCValue> read FOnExecuteParam write FOnExecuteParam;
    /// <summary>
    ///   <b>호출자를 받는</b> 실행 본문. <see cref="OnExecuteParam"/> 보다는 뒤,
    ///   <see cref="OnExecute"/> 보다는 앞선다.
    /// </summary>
    /// <remarks>
    ///   같은 명령을 툴바·메뉴·컨텍스트 메뉴에 함께 걸고 출처에 따라 다르게 동작해야 할 때 쓴다.
    ///   <c>ASender</c> 는 <see cref="Execute(ISCValue;TObject)"/> 로 넘긴 객체이며,
    ///   호출자를 밝히지 않은 경로로 실행되면 nil 이다.
    /// </remarks>
    property OnExecuteSender: TSCNotifyProc read FOnExecuteSender write FOnExecuteSender;
    /// <summary>활성·표시 조건자를 평가한 뒤 명령 객체를 넘겨 상태를 갱신하게 하는 콜백.</summary>
    property OnUpdate: TSCCommandUpdateProc read FOnUpdate write FOnUpdate;
  end;

  /// <summary>
  ///   명령 레지스트리. TSCForm이 소유합니다.
  /// </summary>
  TSCCommandManager = class
  strict private
    class var FInstance: TSCCommandManager;
    class var FManagers: TList<TSCCommandManager>;
    class var FPrevIdle: TIdleEvent;
    class var FIdleHooked: Boolean;
    class var FLastUpdate: UInt64;
    class var FPrevShortCut: TShortCutEvent;
    class var FShortCutHooked: Boolean;
    { 주의: <c>TIdleEvent</c> 는 <c>of object</c> 라 <b>클래스 메서드를 대입할 수 없다</b>.
      인스턴스 메서드를 내줄 작은 도우미 하나를 들고 있는다. }
    class var FHook: TObject;

    /// <summary>유휴 훅을 건다(이미 걸려 있으면 무시). 디자인타임에서는 걸지 않는다.</summary>
    class procedure HookIdle; static;
    /// <summary>유휴 훅을 풀고 이전 핸들러를 되돌린다.</summary>
    class procedure UnhookIdle; static;
    /// <summary>
    ///   <c>Application.OnShortCut</c> 훅을 건다 — <b>전역 스코프</b> 명령의 단축키를
    ///   여기서 직접 디스패치한다.
    /// </summary>
    /// <remarks>
    ///   주의: VCL 은 활성 폼이 <b>소유한</b> ActionList 만 훑는다(<c>TCustomForm.IsShortCut</c>).
    ///   폼 스코프 매니저의 ActionList 는 폼이 소유하므로 정상 동작하지만, 전역 스코프의
    ///   ActionList 는 소유자가 없어 <b>어느 폼의 목록에도 들어가지 않는다</b> — 그래서
    ///   전역 명령의 단축키는 지금까지 아예 도달하지 않았다.
    /// </remarks>
    class procedure HookShortCut; static;
    /// <summary>단축키 훅을 풀고 이전 핸들러를 되돌린다.</summary>
    class procedure UnhookShortCut; static;
    class constructor Create;
    class destructor Destroy;
  private
    FActionList: TActionList;
    /// <summary>ActionList·단축키 액션의 소유자. 디자인타임이면 nil(아래 생성자 주석).</summary>
    FListOwner: TComponent;
    FItems: TObjectDictionary<string, TSCCommand>;
    FOwner: TComponent;
    FOnBeforeExecute: TSCCommandUpdateProc;
    FOnAfterExecute: TSCCommandUpdateProc;
    /// <summary>단축키 액션(TSCActionShim)의 소유자 — 폼, 디자인타임이면 ActionList.</summary>
    function ShimOwner: TComponent;
    /// <summary>명령의 단축키 액션을 지금 단축키에 맞춘다 — 없으면(등록 때 키가 없었으면) 만든다.</summary>
    procedure SyncShim(ACommand: TSCCommand);
  public
    constructor Create(AOwner: TComponent);
    destructor Destroy; override;

    /// <summary>
    ///   등록된 명령을 지웁니다. 없으면 아무 일도 하지 않습니다.
    /// </summary>
    procedure Remove(const AName: string);

    /// <summary>
    ///   명령을 등록합니다.
    /// </summary>
    /// <param name="AName">
    ///   고유 이름 (예: 'cmd.undo')
    /// </param>
    /// <param name="AShortcut">
    ///   단축키 문자열 (빈 문자열이면 없음)
    /// </param>
    /// <param name="AIconName">
    ///   SVG 아이콘 이름 (빈 문자열이면 없음)
    /// </param>
    /// <param name="AOnExecute">
    ///   실행 핸들러
    /// </param>
    /// <param name="ARegisterHotkey">
    ///   True이면 ActionList에 핫키 등록 (기본값 True)
    /// </param>
    /// <returns>
    ///   생성된 명령
    /// </returns>
    function Add(const AName, AShortcut, AIconName: string; AOnExecute: TProc; ARegisterHotkey: Boolean = True): TSCCommand;

    /// <summary>
    ///   등록된 명령 이름을 <b>모두</b> 돌려줍니다(등록 순서와 무관, 이름순).
    /// </summary>
    /// <returns>명령 이름 배열. 하나도 없으면 빈 배열.</returns>
    /// <remarks>
    ///   주의: <b>이름을 모르는 쪽</b>을 위한 것이다. <see cref="Get"/> 과 <see cref="Execute"/> 는
    ///   이름을 알아야 쓸 수 있어서, 「이 화면에서 무엇을 할 수 있나」를 물을 방법이 없었다 —
    ///   명령 팔레트·단축키 설정·음성 명령 목록이 전부 그것을 필요로 한다.
    ///   <para>이름순으로 정렬해 돌려준다. 딕셔너리 순서는 <b>실행마다 달라질 수 있어</b>
    ///   화면에 그대로 내면 목록이 흔들린다.</para>
    /// </remarks>
    function Names: TArray<string>;

    /// <summary>같은 단축키를 둘 이상이 물고 있는 자리를 모두 찾습니다.</summary>
    /// <remarks>
    ///   주의: 단축키가 겹치면 <b>조용히 하나만</b> 먹고, 어느 쪽이 이길지는 등록 순서에
    ///   달려 있어 앱에서는 "가끔 안 되는 키" 로 보인다. 기동 직후나 키맵을 바꾼 뒤
    ///   한 번 불러 로그로 남기면 그 자리에서 드러난다.
    /// </remarks>
    /// <returns><c>단축키: 명령A / 명령B</c> 형태의 문자열 배열. 없으면 빈 배열.</returns>
    function Conflicts: TArray<string>;

    /// <summary>보조 단축키를 실제로 등록한다(주 단축키와 같은 방식으로 동작하게).</summary>
    /// <remarks>
    ///   주의: <see cref="TSCCommand.SecondaryShortcuts"/> 에 적어 두는 것만으로는 동작하지
    ///   않는다 — 단축키는 VCL 액션 목록에 실려야 배달되므로 키마다 하나씩 등록해야 한다.
    ///   두 번 불러도 안전하다(이미 등록한 것은 건너뛴다).
    /// </remarks>
    /// <param name="AName">명령 이름.</param>
    /// <returns>새로 등록한 보조 단축키 수.</returns>
    function RegisterSecondary(const AName: string): Integer;

    /// <summary>사용자가 고친 단축키를 저장하고 <b>바로 적용</b>합니다.</summary>
    /// <remarks>
    ///   주의: 설정의 <c>keybindings</c> 섹션에 남으므로 다음 실행에도 살아 있다
    ///   (<see cref="ApplyKeymap"/> 의 <c>custom</c> 경로가 그것을 읽는다).
    ///   <para>빈 문자열을 주면 <b>재정의를 지우고</b> 그 명령의 기본 단축키로 돌아간다 —
    ///   지우는 것과 "단축키 없음" 을 가르려면 <c>'none'</c> 을 준다.</para>
    ///   <para>충돌은 <b>막지 않고 알린다</b>(<see cref="Conflicts"/>) — 무엇을 버릴지는
    ///   설정 화면이 사용자에게 물을 일이다.</para>
    /// </remarks>
    /// <param name="AName">명령 이름.</param>
    /// <param name="AShortcut">새 단축키(예: <c>Ctrl+Shift+S</c>). 빈 문자열이면 재정의 해제.</param>
    /// <returns>그 이름의 명령이 있어 적용했으면 True.</returns>
    function SetUserShortcut(const AName, AShortcut: string): Boolean;
    /// <summary>사용자가 고친 단축키를 <b>모두</b> 지우고 기본 키맵으로 되돌립니다.</summary>
    /// <param name="AKeymapName">되돌릴 기준 키맵. 비우면 <c>default</c>.</param>
    procedure ResetUserShortcuts(const AKeymapName: string = '');
    /// <summary>그 명령의 단축키가 사용자가 고친 것인가.</summary>
    /// <param name="AName">명령 이름.</param>
    /// <returns>설정에 재정의가 남아 있으면 True.</returns>
    function IsUserShortcut(const AName: string): Boolean;

    /// <summary>
    ///   키맵 프리셋을 적용합니다. 명령 이름에 해당하는 단축키를 교체합니다.
    /// </summary>
    /// <param name="AKeymapName">
    ///   키맵 이름 (default, borland, visualstudio, eclipse, vscode)
    /// </param>
    procedure ApplyKeymap(const AKeymapName: string);

    /// <summary>어떤 명령이든 실행되기 <b>직전</b>에 불린다.</summary>
    /// <remarks>
    ///   주의: 로깅·통계·매크로 기록을 한 자리에서 할 수 있다 — 지금까지는 명령마다 손으로
    ///   감싸야 했다. 여기서 예외를 던지지 말 것(실행이 통째로 멈춘다).
    /// </remarks>
    property OnBeforeExecute: TSCCommandUpdateProc read FOnBeforeExecute write FOnBeforeExecute;
    /// <summary>어떤 명령이든 실행이 <b>끝난 뒤</b> 불린다(예외로 빠져나가도 불린다).</summary>
    property OnAfterExecute: TSCCommandUpdateProc read FOnAfterExecute write FOnAfterExecute;

    /// <summary>
    ///   등록된 명령 수
    /// </summary>
    function Count: Integer;

    /// <summary>
    ///   명령을 이름으로 실행합니다.
    /// </summary>
    procedure Execute(const AName: string); overload;
    /// <summary>
    ///   명령을 이름으로 <b>파라미터와 함께</b> 실행합니다. 없는 이름이면 아무 일도 하지 않습니다.
    /// </summary>
    /// <param name="AName">명령 이름.</param>
    /// <param name="AParam">이름-값 파라미터.</param>
    procedure Execute(const AName: string; const AParam: ISCValue); overload;

    /// <summary>
    ///   명령을 이름으로 찾습니다.
    /// </summary>
    function Get(const AName: string): TSCCommand;

    /// <summary>
    ///   <b>전역</b> 명령 스코프. 처음 쓸 때 만들어집니다.
    /// </summary>
    /// <remarks>
    ///   주의: 폼별 매니저와 전역은 완전히 별개다. <c>Create</c> 가 <c>FInstance := Self</c> 로
    ///   덮어쓰면 이것이 <b>가장 마지막에 만든 폼의 매니저</b>가 되어, 먼저 뜬 폼의 툴바가
    ///   나중 폼의 명령 사전을 조회하고, 마지막 SC 폼이 닫히면 남은 툴바가 <b>조용히
    ///   캡션·아이콘·활성 상태를 잃는다</b>.
    /// </remarks>
    class function Instance: TSCCommandManager; static;

    /// <summary>그 매니저가 <b>아직 살아 있는지</b> 확인한다.</summary>
    /// <param name="AManager">확인할 매니저(nil 이면 False).</param>
    /// <returns>살아 있으면 True.</returns>
    /// <remarks>
    ///   주의: <c>TSCCommandManager</c> 는 <c>TComponent</c> 가 아니라 <b><c>FreeNotification</c>
    ///   을 걸 수 없다</b>. 매니저 참조를 들고 있다가 소멸 시점에 쓰려는 쪽은 이 함수로
    ///   먼저 확인한다 — 살아 있는 매니저는 <c>FManagers</c> 에 등록돼 있다.
    /// </remarks>
    class function IsAlive(AManager: TSCCommandManager): Boolean; static;

    /// <summary>
    ///   살아 있는 모든 스코프의 명령 상태를 다시 계산합니다(유휴 훅이 부릅니다).
    /// </summary>
    class procedure UpdateAllScopes; static;

    /// <summary>유휴 훅이 위임하는 진입점(내부용).</summary>
    class procedure NotifyIdle(ASender: TObject; var ADone: Boolean); static;

    /// <summary>단축키 훅이 위임하는 진입점(내부용).</summary>
    class procedure NotifyShortCut(var AMsg: TWMKey; var AHandled: Boolean); static;

    /// <summary>
    ///   이 스코프에서 주어진 단축키에 묶인 명령을 찾습니다. 없으면 nil.
    /// </summary>
    /// <param name="AShortCut">찾을 단축키.</param>
    /// <returns>일치하는 <b>보이고 활성인</b> 명령. 없으면 nil.</returns>
    /// <remarks>
    ///   감춰졌거나(<c>Visible</c>=False) 꺼진(<c>Enabled</c>=False) 명령은 건너뛴다 —
    ///   화면에서 누를 수 없는 것이 키보드로는 되면 안 된다.
    /// </remarks>
    function FindByShortcut(AShortCut: TShortCut): TSCCommand;

    /// <summary>
    ///   유휴 갱신의 최소 간격(ms). 기본 50 — 0 이면 유휴마다 돕니다.
    /// </summary>
    /// <remarks>
    ///   조건자(<c>EnabledIf</c>)가 무거울 수 있어 간격을 둔다. VCL 액션은 유휴마다 도는데,
    ///   여기서는 명령 수가 수백 개가 될 수 있어 같은 방식이 부담이 된다.
    /// </remarks>
    class var UpdateIntervalMs: Cardinal;

    /// <summary>
    ///   모든 명령의 Caption을 현재 언어에서 다시 로드합니다.
    /// </summary>
    procedure RefreshCaptions;

    /// <summary>
    ///   모든 명령의 OnUpdate를 호출합니다.
    /// </summary>
    procedure UpdateAll;

    /// <summary>등록된 명령을 이름으로 찾거나 순회할 수 있는 사전. 사전이 명령 객체를 소유한다.</summary>
    property Items: TObjectDictionary<string, TSCCommand> read FItems;
  end;

  /// <summary>
  ///   <b>이름으로 명령에 묶이는 액션</b>. 폼 디자이너에 놓고 <c>CommandName</c> 만 지정하면
  ///   Caption·Hint·아이콘·단축키·Enabled·Checked 를 명령에서 끌어오고, 실행하면 명령을 실행한다.
  /// </summary>
  /// <remarks>
  ///   주의: 이것이 "명령 하나를 정의하면 툴바·메뉴·단축키·팔레트·액션이 전부 따라온다"의 마지막
  ///   조각이다(설계서 3-4). 지금까지 명령을 액션에 연결하는 <b>공개 경로가 없어</b>
  ///   디자이너 사용자는 같은 기능을 액션에 다시 배선해야 했다.
  ///   <para>해석 순서는 <b>폼별 우선 → 전역 폴백</b>이다(<see cref="ISCCommandScope"/>).</para>
  /// </remarks>
  TSCCommandAction = class(TCustomAction)
  private
    FCommandName: string;
    procedure SetCommandName(const AValue: string);
  protected
    /// <summary>연결된 명령을 해석한다. 없으면 nil.</summary>
    function ResolveCommand: TSCCommand;
    /// <summary>명령의 표시 속성(Caption/Hint/Icon/ShortCut)을 액션에 반영한다.</summary>
    procedure PullFromCommand;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>연결된 명령을 찾아 파라미터 없이 실행을 요청한다.</summary>
    /// <returns>연결된 명령을 찾았으면 True(비활성 명령 포함).</returns>
    function  Execute: Boolean; override;
    /// <summary>연결된 명령의 상태를 다시 계산해 액션에 반영한다. 명령이 없으면 액션을 비활성화한다.</summary>
    /// <returns>항상 True.</returns>
    function  Update: Boolean; override;
  published
    /// <summary>연결할 명령 이름. 비어 있으면 이 액션은 항상 비활성이다.</summary>
    property CommandName: string read FCommandName write SetCommandName;
    property Caption;
    property Enabled;
    property Hint;
    property ImageIndex;
    property ShortCut;
    property Visible;
    property OnHint;
  end;

  /// <summary>
  ///   명령 하나를 <b>체이닝</b>으로 구성하는 빌더. 레코드라 해제할 것이 없다.
  /// </summary>
  /// <remarks>
  ///   기존 <c>Add(name, shortcut, icon, proc)</c> 는 인자 순서를 외워야 하고 Caption·Hint·
  ///   Enabled 조건을 넣으려면 반환값을 받아 따로 대입해야 했다. 빌더는 그것을 한 문장으로 만든다
  ///   (설계서 3-5, 리뷰 6~9 "코드로 작성하는 경우 매우 불편").
  ///   <code>
  ///   SCCmd('file.save')
  ///     .Caption('저장').Icon('save').Shortcut('Ctrl+S')
  ///     .EnabledIf(function: Boolean begin Result := IsDirty; end)
  ///     .OnExecute(procedure begin DoSave; end);
  ///   </code>
  /// </remarks>
  TSCCommandBuilder = record
  private
    FCommand: TSCCommand;
  public
    /// <summary>표시 캡션.</summary>
    function Caption(const AValue: string): TSCCommandBuilder;
    /// <summary>툴팁 본문.</summary>
    function Hint(const AValue: string): TSCCommandBuilder;
    /// <summary>툴팁 구분선 아래 상세 설명.</summary>
    function Description(const AValue: string): TSCCommandBuilder;
    /// <summary>SVG 아이콘 이름.</summary>
    function Icon(const AValue: string): TSCCommandBuilder;
    /// <summary>라디오 그룹 번호를 지정합니다(0 = 배타 아님).</summary>
    /// <param name="AValue">그룹 번호. 같은 번호끼리 하나만 켜진다.</param>
    function Group(AValue: Integer): TSCCommandBuilder;
    /// <summary>명령의 주 단축키 문자열(예: <c>Ctrl+S</c>)을 지정한다.</summary>
    /// <remarks>주의: 이 호출은 매니저의 VCL 액션에 키를 등록하거나 갱신하지 않는다.</remarks>
    function Shortcut(const AValue: string): TSCCommandBuilder;
    /// <summary>고정 활성 여부.</summary>
    function Enabled(AValue: Boolean): TSCCommandBuilder;
    /// <summary>
    ///   활성 여부를 <b>매번 계산</b>한다. <c>OnUpdate</c> 로 연결되므로 액션·툴바가 자동으로 따라온다.
    /// </summary>
    function EnabledIf(APredicate: TFunc<Boolean>): TSCCommandBuilder;
    /// <summary>고정 표시 여부.</summary>
    function Visible(AValue: Boolean): TSCCommandBuilder;
    /// <summary>표시 여부를 <b>매번 계산</b>한다(권한 등).</summary>
    function VisibleIf(APredicate: TFunc<Boolean>): TSCCommandBuilder;
    /// <summary>실행 본문.</summary>
    function OnExecute(AProc: TProc): TSCCommandBuilder; overload;
    /// <summary>파라미터를 받는 실행 본문을 지정합니다(무인자 본문보다 우선).</summary>
    /// <param name="AProc">파라미터를 받는 실행 본문.</param>
    function OnExecute(AProc: TProc<ISCValue>): TSCCommandBuilder; overload;
    /// <summary>
    ///   <b>호출자를 받는</b> 실행 본문을 지정합니다(무인자 본문보다 우선, 파라미터 본문보다는 뒤).
    /// </summary>
    /// <param name="AProc">호출자를 받는 실행 본문. 툴바 아이템·메뉴 아이템 등이 넘어온다.</param>
    function OnExecute(AProc: TSCNotifyProc): TSCCommandBuilder; overload;
    /// <summary>구성한 명령 자체(추가 설정이 필요할 때).</summary>
    function Command: TSCCommand;
  end;

/// <summary>
///   전역 스코프에 명령을 만들거나(없으면) 가져와 빌더를 반환한다.
/// </summary>
/// <param name="AName">명령 이름(도트 네임스페이스 권장: <c>file.save</c>).</param>
/// <returns>체이닝용 빌더.</returns>
function SCCmd(const AName: string): TSCCommandBuilder; overload;

/// <summary>
///   <b>지정한 스코프</b>(보통 폼의 <c>Commands</c>)에 명령을 만들거나 가져와 빌더를 반환한다.
/// </summary>
/// <param name="AManager">대상 명령 매니저. nil 이면 전역을 쓴다.</param>
/// <param name="AName">명령 이름.</param>
/// <returns>체이닝용 빌더.</returns>
function SCCmd(AManager: TSCCommandManager; const AName: string): TSCCommandBuilder; overload;

/// <summary>
///   링크 명령 하나를 <b>SC 명령에 연결</b>한다. 원격·스크립트에서 온 요청이 UI 버튼과
///   <b>같은 명령</b>을 타게 만든다(설계서 3-6).
/// </summary>
/// <remarks>
///   주의: 다리를 <c>SCLink</c>(core) 가 아니라 여기(controls)에 두는 이유는 <b>의존 방향</b> 때문이다.
///   controls → core 는 이미 있지만 그 반대는 만들 수 없다. 그래서 core 의 디스패처에
///   controls 의 명령을 꽂아 주는 함수를 controls 쪽에 둔다.
///   <para>실행 결과는 <c>ALink.Handled</c> 로 알린다 — 명령이 없으면 False 로 남아
///   호출자가 "처리되지 않음"을 구분할 수 있다.</para>
///   <code>
///   SCMapLinkToCommand(Dispatcher, 'Save', 'file.save');
///   </code>
/// </remarks>
/// <param name="ADispatcher">대상 디스패처(보통 폼의 <c>Dispatcher</c>).</param>
/// <param name="ALinkCommand">링크에서 오는 명령 이름.</param>
/// <param name="ACommandName">실행할 SC 명령 이름. 비우면 <c>ALinkCommand</c> 와 같은 이름을 쓴다.</param>
/// <param name="AScope">명령을 찾을 스코프. nil 이면 전역.</param>
procedure SCMapLinkToCommand(ADispatcher: TSCLinkDispatcher;
  const ALinkCommand: string; const ACommandName: string = '';
  AScope: TSCCommandManager = nil);

/// <summary>
///   Owner 사슬을 거슬러 올라가며 명령을 해석한다 — <b>폼별 우선 → 전역 폴백</b>.
/// </summary>
/// <param name="AOwner">해석 시작점(보통 액션 자신).</param>
/// <param name="AName">명령 이름.</param>
/// <returns>찾은 명령. 없으면 nil.</returns>
function SCResolveCommand(AOwner: TComponent; const AName: string): TSCCommand;

resourcestring
  SCommandUnregisteredCommandFormat = '등록되지 않은 명령: %s';
  SCommandAsyncOnDisposedFailedFormat = '이미 해제된 명령의 비동기 실행이 실패했습니다 (%s: %s)';
  SCommandExecuteFailedFormat = '명령 실행 실패 — %s (%s: %s)';
  SCommandAddDuplicateIgnoredFormat = 'Commands.Add 중복 — "%s" 무시';
  SCommandShortcutConflictFormat = '단축키 충돌 — "%s" 가 이미 "%s" 에 걸려 있습니다(새로 등록: "%s")';
  SCommandSecondaryShortcutUnresolvedFormat = '보조 단축키를 해석할 수 없습니다 — "%s" (%s)';

implementation

{$REGION 'uses'}
uses
  SCKeymap,
  SCSettings;
{$ENDREGION}

procedure SCMapLinkToCommand(ADispatcher: TSCLinkDispatcher;
  const ALinkCommand: string; const ACommandName: string;
  AScope: TSCCommandManager);
begin
  if not Assigned(ADispatcher) then
  begin
    Exit;
  end;

  var LName := ACommandName;
  if LName = '' then
  begin
    LName := ALinkCommand;
  end;

  var LScope := AScope;

  ADispatcher.Add(ALinkCommand,
    procedure(const ALink: ISCLink)
    begin
      var LMgr := LScope;
      if not Assigned(LMgr) then
      begin
        LMgr := TSCCommandManager.Instance;
      end;

      var LCmd := LMgr.Get(LName);
      if not Assigned(LCmd) then
      begin
        { 명령이 없으면 Handled 를 건드리지 않는다 — 호출자가 "처리되지 않음"을 구분해야 한다. }
        ALink.ErrorCode := 1;
        ALink.ErrorMessage := SRes(@SCommandUnregisteredCommandFormat, [LName]);
        Exit;
      end;

      LCmd.Execute;
      ALink.Handled := True;
    end);
end;

function SCResolveCommand(AOwner: TComponent; const AName: string): TSCCommand;
begin
  Result := nil;

  if AName = '' then
  begin
    Exit;
  end;

  { ① 폼별 스코프 — Owner 사슬을 거슬러 올라가며 첫 ISCCommandScope 를 찾는다.
    프레임 안의 액션이 프레임→폼 순으로 올라가므로 가장 가까운 스코프가 이긴다. }
  var LNode := AOwner;
  while Assigned(LNode) do
  begin
    var LScope: ISCCommandScope;
    if Supports(LNode, ISCCommandScope, LScope) and Assigned(LScope.CommandScope) then
    begin
      Result := LScope.CommandScope.Get(AName);
      if Assigned(Result) then
      begin
        Exit;
      end;
    end;

    LNode := LNode.Owner;
  end;

  { ② 전역 폴백 }
  Result := TSCCommandManager.Instance.Get(AName);
end;

{$REGION 'TSCCommandBuilder'}

function SCCmd(AManager: TSCCommandManager; const AName: string): TSCCommandBuilder;
begin
  var LMgr := AManager;
  if not Assigned(LMgr) then
  begin
    LMgr := TSCCommandManager.Instance;
  end;

  { 이미 있으면 그것을 이어서 구성한다 — 같은 이름을 두 번 부르는 것이 오류가 아니게 한다
    (Add 는 중복 시 경고를 남기고 기존 것을 돌려준다). }
  Result := Default(TSCCommandBuilder);
  Result.FCommand := LMgr.Get(AName);

  if not Assigned(Result.FCommand) then
  begin
    { 단축키는 Shortcut() 으로 나중에 들어오므로 여기서는 등록하지 않는다. }
    Result.FCommand := LMgr.Add(AName, '', '', nil, False);
  end;
end;

function SCCmd(const AName: string): TSCCommandBuilder;
begin
  Result := SCCmd(nil, AName);   // 전역 스코프
end;

function TSCCommandBuilder.Caption(const AValue: string): TSCCommandBuilder;
begin
  FCommand.Caption := AValue;
  Result := Self;
end;

function TSCCommandBuilder.Hint(const AValue: string): TSCCommandBuilder;
begin
  FCommand.Hint := AValue;
  Result := Self;
end;

function TSCCommandBuilder.Description(const AValue: string): TSCCommandBuilder;
begin
  FCommand.Description := AValue;
  Result := Self;
end;

function TSCCommandBuilder.Icon(const AValue: string): TSCCommandBuilder;
begin
  FCommand.IconName := AValue;
  Result := Self;
end;

function TSCCommandBuilder.Group(AValue: Integer): TSCCommandBuilder;
begin
  FCommand.GroupIndex := AValue;
  Result := Self;
end;

function TSCCommandBuilder.OnExecute(AProc: TProc<ISCValue>): TSCCommandBuilder;
begin
  FCommand.OnExecuteParam := AProc;
  Result := Self;
end;

function TSCCommandBuilder.OnExecute(AProc: TSCNotifyProc): TSCCommandBuilder;
begin
  FCommand.OnExecuteSender := AProc;
  Result := Self;
end;

function TSCCommandBuilder.Shortcut(const AValue: string): TSCCommandBuilder;
begin
  FCommand.Shortcut := AValue;
  Result := Self;
end;

function TSCCommandBuilder.Enabled(AValue: Boolean): TSCCommandBuilder;
begin
  FCommand.Enabled := AValue;
  Result := Self;
end;

function TSCCommandBuilder.EnabledIf(APredicate: TFunc<Boolean>): TSCCommandBuilder;
begin
  { 주의: <c>OnUpdate</c> 를 가로채지 않는다 — 여기서 OnUpdate 를 통째로 덮어쓰면
    EnabledIf 와 VisibleIf 를 함께 걸 때 뒤에 건 쪽만 살아남는다. }
  FCommand.EnabledPredicate := APredicate;

  Result := Self;
end;

function TSCCommandBuilder.Visible(AValue: Boolean): TSCCommandBuilder;
begin
  FCommand.Visible := AValue;
  Result := Self;
end;

function TSCCommandBuilder.VisibleIf(APredicate: TFunc<Boolean>): TSCCommandBuilder;
begin
  FCommand.VisiblePredicate := APredicate;

  Result := Self;
end;

function TSCCommandBuilder.OnExecute(AProc: TProc): TSCCommandBuilder;
begin
  FCommand.OnExecute := AProc;
  Result := Self;
end;

function TSCCommandBuilder.Command: TSCCommand;
begin
  Result := FCommand;
end;

{$ENDREGION}

{$REGION 'TSCCommandAction'}

constructor TSCCommandAction.Create(AOwner: TComponent);
begin
  inherited;

  { 명령이 붙기 전에는 눌러도 아무 일이 없다 — 흐리게 시작한다. }
  Enabled := False;
end;

procedure TSCCommandAction.SetCommandName(const AValue: string);
begin
  if FCommandName = AValue then
  begin
    Exit;
  end;

  FCommandName := AValue;
  PullFromCommand;
end;

function TSCCommandAction.ResolveCommand: TSCCommand;
begin
  Result := SCResolveCommand(Self, FCommandName);
end;

procedure TSCCommandAction.PullFromCommand;
begin
  var LCmd := ResolveCommand;
  if not Assigned(LCmd) then
  begin
    Enabled := False;
    Exit;
  end;

  { 표시 속성은 명령이 소유한다 — 액션에 따로 적지 않아도 되게 하는 것이 목적이다.
    (디자이너에서 사용자가 값을 넣었더라도 명령 쪽이 이긴다 — 단일 출처 유지) }
  Caption := LCmd.Caption;
  Hint := LCmd.Hint;
  Enabled := LCmd.Enabled;
  Checked := LCmd.Checked;

  if (LCmd.Shortcut <> '') and (LCmd.Shortcut <> 'none') then
  begin
    ShortCut := TextToShortCut(LCmd.Shortcut);
  end;
end;

function TSCCommandAction.Execute: Boolean;
begin
  var LCmd := ResolveCommand;
  Result := Assigned(LCmd);

  if Result then
  begin
    LCmd.Execute;   // Enabled 검사는 TSCCommand.Execute 안에서 한다
  end;
end;

function TSCCommandAction.Update: Boolean;
begin
  Result := True;

  var LCmd := ResolveCommand;
  if not Assigned(LCmd) then
  begin
    Enabled := False;
    Exit;
  end;

  { 명령의 조건자·OnUpdate 가 Enabled/Visible/Caption 을 바꿀 수 있으므로 먼저 돌린 뒤 끌어온다. }
  LCmd.DoUpdate;

  PullFromCommand;
end;

{$ENDREGION}

type
  /// <summary>
  ///   TAction 래퍼. TSCCommand의 단축키를 처리합니다.
  /// </summary>
  TSCActionShim = class(TAction)
  private
    FCommand: TSCCommand;
    procedure DoExec(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; AActionList: TActionList; AShortCut: TShortCut; ACommand: TSCCommand); reintroduce;
    destructor Destroy; override;
  end;

type
  /// <summary>Application.OnIdle 에 걸 인스턴스 메서드를 제공하는 도우미.</summary>
  TSCCommandIdleHook = class
    procedure Idle(ASender: TObject; var ADone: Boolean);
    { 주의: TShortCutEvent 도 of object 라 클래스 메서드를 대입할 수 없다 — 같은 도우미를 쓴다. }
    procedure ShortCut(var AMsg: TWMKey; var AHandled: Boolean);
  end;

procedure TSCCommandIdleHook.Idle(ASender: TObject; var ADone: Boolean);
begin
  TSCCommandManager.NotifyIdle(ASender, ADone);
end;

procedure TSCCommandIdleHook.ShortCut(var AMsg: TWMKey; var AHandled: Boolean);
begin
  TSCCommandManager.NotifyShortCut(AMsg, AHandled);
end;

{$REGION 'TSCActionShim'}

constructor TSCActionShim.Create(AOwner: TComponent; AActionList: TActionList; AShortCut: TShortCut; ACommand: TSCCommand);
begin
  inherited Create(AOwner);

  ActionList := AActionList;
  ShortCut := AShortCut;
  FCommand := ACommand;
  OnExecute := DoExec;
end;

procedure TSCActionShim.DoExec(Sender: TObject);
begin
  if FCommand <> nil then
    FCommand.Execute;
end;

destructor TSCActionShim.Destroy;
begin
  { 명령의 back-ref 를 끊는다 — shim 은 FOwner(폼) 소유라 폼 close 시 inherited(DestroyComponents)가
    명령(매니저 FItems 소유)보다 먼저 해제한다. 여기서 FCommand.FShim 을 nil 로 만들지 않으면
    이후 TSCCommand.Destroy 가 이미 해제된 shim 을 역참조(UAF)한다. 반대 순서는 TSCCommand.Destroy 가
    처리하므로, 어느 쪽이 먼저 죽든 안전(순서 무관). }
  if Assigned(FCommand) and (FCommand.FShim = Self) then
    FCommand.FShim := nil;

  inherited;
end;

{$ENDREGION}

{$REGION 'TSCCommand'}

constructor TSCCommand.Create(const AName: string);
begin
  inherited Create;

  { 주의: 해제되면 이 표식이 꺼지고, 아직 돌고 있던 비동기 명령의 콜백은 스스로 물러난다. }
  FAlive := TSCAsync.NewAliveToken;

  FName := AName;
  FEnabled := True;
  FChecked := False;
  FVisible := True;
end;

procedure TSCCommand.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then
  begin
    Exit;
  end;

  FChecked := AValue;

  { GroupIndex 0 은 배타가 아닌 단순 토글 — 형제를 건드리지 않는다.
    끄는 방향(False)도 마찬가지다. 라디오는 "켜면 나머지가 꺼진다"만 강제하고,
    마지막 하나를 끄는 것은 막지 않는다(호출자가 정할 문제다). }
  if (FGroupIndex = 0) or not AValue or not Assigned(FManager) then
  begin
    Exit;
  end;

  for var LPair in FManager.Items do
  begin
    var LSibling := LPair.Value;
    if (LSibling <> Self) and (LSibling.FGroupIndex = FGroupIndex) then
    begin
      { 주의: 필드에 직접 대입한다 — 세터를 타면 서로를 끄며 재귀한다
        (TSCMenuItem.SetChecked 이 같은 이유로 같은 방식을 쓴다). }
      LSibling.FChecked := False;
    end;
  end;
end;

procedure TSCCommand.Cancel;
begin
  if Assigned(FCancelToken) then
  begin
    FCancelToken.Cancel;
  end;
end;

procedure TSCCommand.RunAsync(ASender: TObject);
begin
  FRunning := True;
  FProgress := 0;
  FCancelToken := TSCAsync.NewCancellationToken;

  var LBody := FOnExecuteAsync;
  var LToken := FCancelToken;
  var LSelf := Self;

  { 주의: <b>세 콜백이 모두 이 명령을 만진다</b>(진행률·완료·실패). 본문이 도는 동안
    명령 목록이 비워지면 셋 다 해제된 메모리를 건드린다 — 표식을 함께 캡처해
    들어올 때마다 확인한다. }
  var LAlive := FAlive;

  TSCAsync.Run(
    procedure
    begin
      LBody(
        { 진행률 — 워커에서 부르므로 메인으로 넘겨 알린다. }
        procedure(AValue: Integer)
        begin
          TSCAsync.Post(
            procedure
            begin
              if not LAlive.Alive then
              begin
                Exit;
              end;

              LSelf.FProgress := AValue;
              if Assigned(LSelf.FOnProgress) then
              begin
                LSelf.FOnProgress(LSelf);
              end;
            end);
        end,
        function: Boolean
        begin
          Result := LToken.IsCancelled;
        end);
    end,
    { 끝났을 때 — TSCAsync 가 메인 스레드에서 부른다. }
    procedure
    begin
      if not LAlive.Alive then
      begin
        Exit;
      end;

      LSelf.FRunning := False;
      LSelf.FCancelToken := nil;

      if Assigned(LSelf.FOnAsyncDone) then
      begin
        LSelf.FOnAsyncDone(LSelf);
      end;

      if Assigned(LSelf.FManager) and Assigned(LSelf.FManager.OnAfterExecute) then
      begin
        LSelf.FManager.OnAfterExecute(LSelf);
      end;
    end,
    { 실패해도 도는 중 표시는 반드시 걷는다 — 안 그러면 그 명령이 영영 잠긴다. }
    procedure(AError: Exception)
    begin
      { 주의: 실패 경로에서도 확인한다 — 오류 로그는 남기되 해제된 객체의 이름을 읽지 않는다. }
      if not LAlive.Alive then
      begin
        TSCLog.Instance.Error(SRes(@SCommandAsyncOnDisposedFailedFormat, [AError.ClassName, AError.Message]), 'CMD');
        Exit;
      end;

      LSelf.FRunning := False;
      LSelf.FCancelToken := nil;

      TSCLog.Instance.Error(SRes(@SCommandExecuteFailedFormat, [LSelf.FName, AError.ClassName, AError.Message]), 'CMD');

      if Assigned(LSelf.FOnAsyncDone) then
      begin
        LSelf.FOnAsyncDone(LSelf);
      end;
    end);
end;

procedure TSCCommand.DoUpdate;
begin
  if Assigned(FEnabledPredicate) then
  begin
    FEnabled := FEnabledPredicate();
  end;

  if Assigned(FVisiblePredicate) then
  begin
    FVisible := FVisiblePredicate();
  end;

  { 주의: <b>필드에서 바로 부르지 않는다 — 지역 변수로 받아 참조를 붙든 채 부른다.</b>
    핸들러 <b>안에서</b> 이 프로퍼티가 다시 대입되면(예: <c>TSCCommandItem</c> 의
    <c>Enabled</c> 세터가 <c>Apply</c> 를 불러 콜백을 새로 감싼다) 필드가 가리키던
    익명 메서드의 참조 카운트가 <b>0 이 되어 실행 도중에 해제된다</b>. 지역 변수가
    그 한 참조를 잡아 두면 돌아올 때까지 살아 있다.
    주의: 아래 <c>Execute</c> 도 같은 이유로 같은 모양이다. }
  var LOnUpdate := FOnUpdate;
  if Assigned(LOnUpdate) then
  begin
    LOnUpdate(Self);
  end;
end;

procedure TSCCommand.Execute;
begin
  Execute(nil);
end;

procedure TSCCommand.Execute(const AParam: ISCValue);
begin
  Execute(AParam, nil);
end;

procedure TSCCommand.Execute(const AParam: ISCValue; ASender: TObject);
begin
  if not FEnabled then
  begin
    Exit;
  end;

  { 호출자를 실행하는 동안만 노출한다. 명령 본문이 또 다른 명령을 부를 수 있으므로
    이전 값을 저장해 두고 반드시 되돌린다(예외로 빠져나가도 마찬가지). }
  { 주의: 도는 중이면 다시 시작하지 않는다 — 저장이 두 번 걸리는 것을 막는다. }
  if FRunning then
  begin
    Exit;
  end;

  { 주의: 쓰임새 통계 — 팔레트가 자주 쓰는 것을 위로 올린다. 실행이 실패해도 시도는 있었으므로
    본문보다 앞에서 센다. }
  Inc(FUseCount);
  FLastUsed := Now;

  if Assigned(FManager) and Assigned(FManager.OnBeforeExecute) then
  begin
    FManager.OnBeforeExecute(Self);
  end;

  { 주의: 비동기 본문이 있으면 그것이 이긴다 — 지정한 쪽이 의도한 실행 방식이다. }
  if Assigned(FOnExecuteAsync) then
  begin
    RunAsync(ASender);
    Exit;
  end;

  var LPrevInvoker := FInvoker;
  FInvoker := ASender;
  try
    { 주의: 지역 변수로 받아 부른다 — 본문이 이 명령의 핸들러를 갈아 끼우면 필드 참조만으로는
      <b>실행 도중에 해제</b>된다(<see cref="DoUpdate"/> 의 주석 참조). }

    { 파라미터 핸들러가 우선 — 하나만 돈다(중복 실행 방지). }
    var LOnParam := FOnExecuteParam;
    if Assigned(LOnParam) then
    begin
      LOnParam(AParam);

      Exit;
    end;

    var LOnSender := FOnExecuteSender;
    if Assigned(LOnSender) then
    begin
      LOnSender(ASender);

      Exit;
    end;

    var LOnExecute := FOnExecute;
    if Assigned(LOnExecute) then
    begin
      LOnExecute();
    end;
  finally
    FInvoker := LPrevInvoker;

    { 예외로 빠져나가도 불린다 — 관찰자는 시작과 끝의 짝을 셀 수 있어야 한다. }
    if Assigned(FManager) and Assigned(FManager.OnAfterExecute) then
    begin
      FManager.OnAfterExecute(Self);
    end;
  end;
end;

destructor TSCCommand.Destroy;
begin
  { 주의: 가장 먼저 끈다 — 돌고 있던 비동기 명령이 끝나며 부를 콜백이 이 객체를 만지지
    않게 한다. 취소는 협조적이라(IsCancelled 를 본문이 확인해야 한다) 지금 당장 멈추지
    않는다 — 그래서 "이미 없다"는 표식이 따로 필요하다. }
  if Assigned(FAlive) then
  begin
    FAlive.Alive := False;
  end;

  Cancel;

  // 이 명령을 참조하는 shim 의 링크를 끊고 shim 을 푼다 — 명령이 먼저 해제된 뒤(매니저 Destroy 의 FItems.Free)
  // shim(FOwner 소유라 매니저보다 오래 생존)의 DoExec 가 freed 명령을 Execute 하는 UAF 방지.
  // 주의: 링크만 끊고 두면 Remove 한 명령마다 단축키 액션이 소유자(폼)에 하나씩 쌓인다 — 확장을 싣고 내릴
  //   때마다 자란다. shim 이 먼저 죽었으면 그 소멸자가 FShim 을 비워 두므로 여기서는 산 것만 푼다.
  if FShim is TSCActionShim then
  begin
    var LShim := TSCActionShim(FShim);
    FShim := nil;
    LShim.FCommand := nil;
    LShim.Free;
  end;

  { 묶어 둔 쪽(메뉴 항목 등)에 알린다. 목록을 먼저 떼어 둔다 — 콜백이 해지를 불러도
    순회 중인 목록이 바뀌지 않게. }
  var LObservers := FFreeObservers;
  FFreeObservers := nil;
  if Assigned(LObservers) then
  begin
    try
      for var LHandler in LObservers.ToArray do
      begin
        LHandler(Self);
      end;
    finally
      LObservers.Free;
    end;
  end;

  inherited;
end;

procedure TSCCommand.AddFreeObserver(const AHandler: TSCCommandFreedEvent);
begin
  if not Assigned(AHandler) then
  begin
    Exit;
  end;

  if not Assigned(FFreeObservers) then
  begin
    FFreeObservers := TList<TSCCommandFreedEvent>.Create;
  end;

  FFreeObservers.Add(AHandler);
end;

procedure TSCCommand.RemoveFreeObserver(const AHandler: TSCCommandFreedEvent);
begin
  if Assigned(FFreeObservers) then
  begin
    FFreeObservers.Remove(AHandler);
  end;
end;

{$ENDREGION}

{$REGION 'TSCCommandManager'}

class constructor TSCCommandManager.Create;
begin
  FManagers := TList<TSCCommandManager>.Create;
  UpdateIntervalMs := 50;
end;

class destructor TSCCommandManager.Destroy;
begin
  UnhookIdle;
  { 주의: 단축키 훅도 반드시 푼다 — FHook 을 해제한 뒤에도 Application 이 그 메서드를
    들고 있으면 종료 중 죽은 객체를 부른다. }
  UnhookShortCut;
  FreeAndNil(FHook);
  FreeAndNil(FInstance);
  FreeAndNil(FManagers);
end;

constructor TSCCommandManager.Create(AOwner: TComponent);
begin
  inherited Create;

  FOwner := AOwner;
  { 주의: 이름은 대소문자를 가리지 않는다 — 키맵(TSCKeymap.GetShortcut)이 가리지 않고 찾으므로, 여기서만 가리면
    키맵의 'File.Save' 가 명령 'file.save' 에 조용히 적용되지 않았다. }
  FItems := TObjectDictionary<string, TSCCommand>.Create([doOwnsValues], TIStringComparer.Ordinal);

  { 주의: 소유자가 없으면(전역 스코프) ActionList 도 우리가 해제해야 한다 — 소유자에게
    맡기던 코드를 그대로 두면 전역 매니저에서 누수가 된다. }
  { 주의: 디자인타임(폼 디자이너)에서는 폼이 소유하지 않게 한다. 폼은 <b>소유한 컴포넌트를 전부 DFM 에 쓰므로</b>, 이름 없는
    ActionList 가 「object TActionList end」로 저장되고 IDE 가 uses 에 System.Actions·Vcl.ActnList 를 넣는다
    (SC 폼을 디자이너에서 열기만 해도). 런타임에는 폼이 소유해야 한다(TCustomForm.IsShortCut 이
    폼이 소유한 ActionList 로 단축키를 찾는다). }
  FListOwner := AOwner;
  if Assigned(AOwner) and (csDesigning in AOwner.ComponentState) then
  begin
    FListOwner := nil;
  end;

  FActionList := TActionList.Create(FListOwner);

  FManagers.Add(Self);

  { 디자인타임(IDE 안)에서는 유휴 훅을 걸지 않는다 — IDE 의 유휴 처리에 끼어들 이유가 없다. }
  if not Assigned(AOwner) or not (csDesigning in AOwner.ComponentState) then
  begin
    HookIdle;
    HookShortCut;
  end;
end;

destructor TSCCommandManager.Destroy;
begin
  if Assigned(FManagers) then
  begin
    FManagers.Remove(Self);
  end;

  { 소유자가 없으면(전역 스코프·디자인타임) 우리가 해제한다 — 단축키 액션은 ActionList 가 소유해 함께 풀린다. }
  if not Assigned(FListOwner) then
  begin
    FreeAndNil(FActionList);
  end;

  FItems.Free;

  inherited;
end;

function TSCCommandManager.ShimOwner: TComponent;
begin
  Result := FListOwner;
  if not Assigned(Result) then
  begin
    Result := FActionList;
  end;
end;

procedure TSCCommandManager.Remove(const AName: string);
begin
  FItems.Remove(AName);
end;

class procedure TSCCommandManager.HookIdle;
begin
  if FIdleHooked or not Assigned(Application) then
  begin
    Exit;
  end;

  { 주의: 기존 핸들러를 <b>보관해 두고 이어서 부른다</b> — 그냥 대입하면 앱이 이미 걸어 둔
    유휴 처리를 통째로 삼킨다. }
  if not Assigned(FHook) then
  begin
    FHook := TSCCommandIdleHook.Create;
  end;

  FPrevIdle := Application.OnIdle;
  Application.OnIdle := TSCCommandIdleHook(FHook).Idle;
  FIdleHooked := True;
end;

class procedure TSCCommandManager.UnhookIdle;
begin
  if not FIdleHooked then
  begin
    Exit;
  end;

  { 주의: 먼저 무해하게 만든다 — 아래에서 되돌리지 못하고 사슬에 남더라도, 그때부터는
    이어 부르기만 하는 통과 지점이 된다(NotifyIdle 첫 줄 참조). }
  FIdleHooked := False;

  { 주의: <b>내가 아직 걸려 있을 때만 되돌린다.</b>
    무조건 <c>Application.OnIdle := FPrevIdle</c> 로 되돌리면, 그 사이 누가 위에
    얹혔을 때 <b>그 사람의 훅을 덮어쓴다</b>. 그러면 그 사람이 보관해 둔 「이전 핸들러」가
    바로 <b>우리 것</b>이라, 나중에 그가 풀 때 <b>이미 푼 우리가 되살아난다</b>.
    되살아난 훅은 다음 유휴에 죽은 스코프의 컬렉션을 읽어
    <c>TCollection.GetCount</c> 에서 AV 를 낸다.

    <c>TSCToolBar</c> 의 유휴 훅도 같은 규칙을 지킨다 — 한쪽만 지키면 <b>반대 순서</b>에서
    같은 일이 난다.

    되돌리지 못했으면 <c>FPrevIdle</c> 을 <b>비우지 않는다</b>. 사슬에 남은 채로
    이어 불러야 위에 얹힌 쪽의 유휴 처리가 끊기지 않는다. }
  if Assigned(Application) and Assigned(FHook) then
  begin
    { 주의: <c>TMethod(식)</c> 은 캐스트할 수 없다(E2089) — 메서드 포인터 <b>변수</b>로 받아서 본다. }
    var LCurEvt: TIdleEvent := Application.OnIdle;
    var LOursEvt: TIdleEvent := TSCCommandIdleHook(FHook).Idle;
    if (TMethod(LCurEvt).Code = TMethod(LOursEvt).Code) and
      (TMethod(LCurEvt).Data = TMethod(LOursEvt).Data) then
    begin
      Application.OnIdle := FPrevIdle;
      FPrevIdle := nil;
    end;
  end;
end;

class procedure TSCCommandManager.NotifyIdle(ASender: TObject; var ADone: Boolean);
begin
  { 주의: <b>풀린 뒤에는 아무 일도 하지 않는다.</b> 남이 사슬 위에 얹혀 있어 우리가
    빠져나오지 못한 채 남아 있을 수 있고, 그가 나중에 우리 핸들러를 되돌려 놓을 수도
    있다. 그때 스코프를 훑으면 <b>이미 사라진 것</b>을 읽는다 — 이 한 줄이 그 경로를
    통과 지점으로 만든다(UnhookIdle 의 설명 참조). }
  if not FIdleHooked then
  begin
    if Assigned(FPrevIdle) then
    begin
      FPrevIdle(ASender, ADone);
    end;

    Exit;
  end;

  { 먼저 우리 일을 하고, 원래 핸들러를 이어서 부른다. }
  var LNow := TThread.GetTickCount64;
  if (UpdateIntervalMs = 0) or (LNow - FLastUpdate >= UpdateIntervalMs) then
  begin
    FLastUpdate := LNow;
    UpdateAllScopes;
  end;

  if Assigned(FPrevIdle) then
  begin
    FPrevIdle(ASender, ADone);
  end;
end;

class procedure TSCCommandManager.UpdateAllScopes;
begin
  if not Assigned(FManagers) then
  begin
    Exit;
  end;

  { 주의: 역순으로 돈다 — 갱신 중에 스코프가 사라질 수 있다(폼이 닫히는 순간). }
  for var I := FManagers.Count - 1 downto 0 do
  begin
    if I < FManagers.Count then
    begin
      FManagers[I].UpdateAll;
    end;
  end;
end;

function TSCCommandManager.Add(const AName, AShortcut, AIconName: string; AOnExecute: TProc; ARegisterHotkey: Boolean): TSCCommand;
begin
  { 중복 등록 방어 — 두 번째 호출은 무시하고 첫 번째 명령을 반환.
    TDictionary.Add 에 맡기면 EListError 가 RTL 까지 새어 Runtime error 217 로 종료된다.
    진단 정보를 남기고 계속 진행한다. }
  if FItems.TryGetValue(AName, Result) then
  begin
    TSCLog.Instance.Warn(SRes(@SCommandAddDuplicateIgnoredFormat, [AName]), 'CMD');
    Exit;
  end;

  var LCmd := TSCCommand.Create(AName);
  LCmd.FManager := Self;   { 라디오 그룹 형제를 이 매니저 안에서만 찾는다 }
  LCmd.FCaption := SLang(AName);
  LCmd.FDescription := SLangDef(AName + '.desc', '');
  LCmd.FShortcut := AShortcut;
  LCmd.FDefaultShortcut := AShortcut;
  LCmd.FHotkeyAllowed := ARegisterHotkey;
  LCmd.FIconName := AIconName;
  LCmd.FOnExecute := AOnExecute;

  { 주의: 겹침은 표에 넣기 <b>전에</b> 찾는다 — 넣은 뒤에 찾으면 방금 넣은 자신이 걸려 단축키 있는 명령마다
    자기 자신과 겹친다고 적고, 진짜 겹침은 그 소음에 묻힌다. }
  var LOwner: TSCCommand := nil;
  if ARegisterHotkey and (AShortcut <> '') and (AShortcut <> 'none') then
  begin
    LOwner := FindByShortcut(TextToShortCut(AShortcut));
  end;

  FItems.Add(AName, LCmd);

  { 단축키가 있고 'none'이 아니며 핫키 등록이 허용된 경우 TSCActionShim으로 등록.
    Shim 참조를 LCmd.FShim 에 보관 → ApplyKeymap 이 keymap 전환 시 ShortCut 갱신. }
  if ARegisterHotkey and (AShortcut <> '') and (AShortcut <> 'none') then
  begin
    { 주의: 같은 단축키를 둘이 물면 <b>조용히 하나만</b> 먹는다 — 어느 쪽이 이길지는 등록
      순서에 달려 있어 앱에서는 "가끔 안 되는 키" 로 보인다. 등록 시점에 알린다.
      막지는 않는다 — 키맵을 갈아 끼우는 중에는 잠깐 겹칠 수 있고, 무엇을 버릴지는
      앱이 정할 일이다. }
    if Assigned(LOwner) then
    begin
      TSCLog.Instance.Warn(SRes(@SCommandShortcutConflictFormat, [AShortcut, LOwner.Name, AName]), 'CMD');
    end;

    LCmd.FShim := TSCActionShim.Create(ShimOwner, FActionList, TextToShortCut(AShortcut), LCmd);
  end;

  Result := LCmd;
end;

procedure TSCCommandManager.SyncShim(ACommand: TSCCommand);
begin
  var LKey: TShortCut := 0;
  if (ACommand.Shortcut <> '') and (ACommand.Shortcut <> 'none') then
  begin
    LKey := TextToShortCut(ACommand.Shortcut);
  end;

  if ACommand.FShim is TSCActionShim then
  begin
    TSCActionShim(ACommand.FShim).ShortCut := LKey;
    Exit;
  end;

  { 주의: 등록 때 키가 없던 명령은 단축키 액션이 없다 — 키맵·사용자 설정으로 나중에 받은 키는 메뉴·툴팁에만 보이고
    눌러도 돌지 않았다(폼 단위 매니저. 전역 매니저는 Application.OnShortCut 이 이름으로 찾아 가려져 있었다). }
  if ACommand.FHotkeyAllowed and (LKey <> 0) then
  begin
    ACommand.FShim := TSCActionShim.Create(ShimOwner, FActionList, LKey, ACommand);
  end;
end;

function TSCCommandManager.SetUserShortcut(const AName, AShortcut: string): Boolean;
begin
  Result := False;

  var LCmd: TSCCommand := nil;
  if not FItems.TryGetValue(AName, LCmd) then
  begin
    Exit;
  end;

  var LSettings := SCSettings.TSCSettings.Instance;

  if AShortcut = '' then
  begin
    { 재정의 해제 — 빈 값을 적어 두면 ApplyKeymap 의 custom 경로가 건너뛴다. }
    LSettings.SetStr('keybindings', AName, '');
    LSettings.Save;

    { 기본 키맵의 값으로 되돌린다.
      주의: 키맵에 없는 명령은 등록할 때 받은 키로 돌아간다 — 키맵 없이 Add('file.save', 'Ctrl+S') 로 쓰는 앱에서
      재정의를 풀면 단축키가 아예 사라졌다. }
    var LDefault := LCmd.FDefaultShortcut;
    var LKeymap := Keymaps.Find('default');
    if Assigned(LKeymap) and (LKeymap.GetShortcut(AName) <> '') then
    begin
      LDefault := LKeymap.GetShortcut(AName);
    end;

    LCmd.Shortcut := LDefault;
  end
  else
  begin
    LSettings.SetStr('keybindings', AName, AShortcut);
    LSettings.Save;

    LCmd.Shortcut := AShortcut;
  end;

  { 주의: 등록된 shim 의 키도 함께 갈아야 실제로 동작한다 — ApplyKeymap 이 하는 것과 같다.
    이것을 빠뜨리면 설정 화면에는 새 키가 보이는데 눌러도 옛 키가 먹는다. }
  SyncShim(LCmd);

  Result := True;
end;

procedure TSCCommandManager.ResetUserShortcuts(const AKeymapName: string);
begin
  var LSettings := SCSettings.TSCSettings.Instance;

  for var LPair in FItems do
  begin
    LSettings.SetStr('keybindings', LPair.Key, '');
  end;

  LSettings.Save;

  var LName := AKeymapName;
  if LName = '' then
  begin
    LName := 'default';
  end;

  ApplyKeymap(LName);
end;

function TSCCommandManager.IsUserShortcut(const AName: string): Boolean;
begin
  Result := SCSettings.TSCSettings.Instance.GetStr('keybindings', AName, '') <> '';
end;

function TSCCommandManager.RegisterSecondary(const AName: string): Integer;
begin
  Result := 0;

  var LCmd: TSCCommand := nil;
  if not FItems.TryGetValue(AName, LCmd) or (LCmd.SecondaryShortcuts = '') then
  begin
    Exit;
  end;

  for var LKey in LCmd.SecondaryShortcuts.Split([';']) do
  begin
    var LTrimmed := Trim(LKey);
    if (LTrimmed = '') or SameText(LTrimmed, 'none') then
    begin
      Continue;
    end;

    var LShort := TextToShortCut(LTrimmed);
    if LShort = 0 then
    begin
      { 해석할 수 없는 표기는 조용히 넘기지 않는다 — 오타는 눌러 봐야 드러난다. }
      TSCLog.Instance.Warn(SRes(@SCommandSecondaryShortcutUnresolvedFormat, [LTrimmed, AName]), 'CMD');
      Continue;
    end;

    { 이미 그 키가 이 명령에 걸려 있으면 건너뛴다(두 번 불러도 안전하게). }
    if Assigned(FindByShortcut(LShort)) then
    begin
      Continue;
    end;

    TSCActionShim.Create(ShimOwner, FActionList, LShort, LCmd);
    Inc(Result);
  end;
end;

function TSCCommandManager.Names: TArray<string>;
begin
  Result := FItems.Keys.ToArray;

  { 주의: 딕셔너리 순서는 해시에 달려 실행마다 달라질 수 있다 — 그대로 내면 명령 팔레트나
    음성 명령 목록이 띄울 때마다 흔들린다. }
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

function TSCCommandManager.Conflicts: TArray<string>;
var
  LSeen: TDictionary<string, string>;
begin
  Result := nil;

  LSeen := TDictionary<string, string>.Create;
  try
    for var LPair in FItems do
    begin
      var LKey := LPair.Value.Shortcut;
      if (LKey = '') or SameText(LKey, 'none') then
      begin
        Continue;
      end;

      LKey := UpperCase(LKey);

      var LFirst := '';
      if LSeen.TryGetValue(LKey, LFirst) then
      begin
        Result := Result + [Format('%s: %s / %s', [LPair.Value.Shortcut, LFirst, LPair.Value.Name])];
      end
      else
      begin
        LSeen.Add(LKey, LPair.Value.Name);
      end;
    end;
  finally
    LSeen.Free;
  end;
end;

procedure TSCCommandManager.ApplyKeymap(const AKeymapName: string);
var
  LKeymap: TSCKeymap;
  LCmd: TSCCommand;

  procedure ApplyEntry(const ACommand, AShortcut: string);
  begin
    if FItems.TryGetValue(ACommand, LCmd) then
    begin
      LCmd.Shortcut := AShortcut;

      { 등록된 ActionShim 의 단축키도 동기 갱신 → 새 키가 실제로 동작 }
      SyncShim(LCmd);
    end;
  end;

begin
  { 주의: 먼저 모든 명령을 등록할 때의 키로 되돌린다 — 새 키맵에 없는 명령이 앞 키맵의 키를 그대로 들고 있어, 결과가
    키맵을 바꾼 순서에 따라 달라졌다. }
  for var LPair in FItems do
  begin
    if LPair.Value.Shortcut <> LPair.Value.FDefaultShortcut then
    begin
      ApplyEntry(LPair.Key, LPair.Value.FDefaultShortcut);
    end;
  end;

  if SameText(AKeymapName, 'custom') then
  begin
    { custom: default를 기본으로 적용한 뒤 keybindings 섹션 덮어쓰기 }
    LKeymap := Keymaps.Find('default');
    if LKeymap <> nil then
    begin
      for var I := 0 to LKeymap.Count - 1 do
        ApplyEntry(LKeymap.Entry(I).Command, LKeymap.Entry(I).Shortcut);
    end;

    { keybindings 섹션에서 사용자 정의 덮어쓰기 }
    for var LPair in FItems do
    begin
      var LCustom := SCSettings.TSCSettings.Instance.GetStr('keybindings', LPair.Key, '');
      if LCustom <> '' then
        ApplyEntry(LPair.Key, LCustom);
    end;

    Exit;
  end;

  LKeymap := Keymaps.Find(AKeymapName);
  if LKeymap = nil then
    LKeymap := Keymaps.Find('default');

  if LKeymap = nil then
    Exit;

  for var I := 0 to LKeymap.Count - 1 do
    ApplyEntry(LKeymap.Entry(I).Command, LKeymap.Entry(I).Shortcut);
end;

function TSCCommandManager.Count: Integer;
begin
  Result := FItems.Count;
end;

procedure TSCCommandManager.Execute(const AName: string);
begin
  Execute(AName, nil);
end;

procedure TSCCommandManager.Execute(const AName: string; const AParam: ISCValue);
begin
  var LCmd := Get(AName);
  if LCmd <> nil then
  begin
    LCmd.Execute(AParam);
  end;
end;

function TSCCommandManager.Get(const AName: string): TSCCommand;
begin
  if not FItems.TryGetValue(AName, Result) then
    Result := nil;
end;

class procedure TSCCommandManager.HookShortCut;
begin
  if FShortCutHooked or not Assigned(Application) then
  begin
    Exit;
  end;

  if not Assigned(FHook) then
  begin
    FHook := TSCCommandIdleHook.Create;
  end;

  { 유휴 훅과 같은 이유로 기존 핸들러를 보관해 이어 부른다. }
  FPrevShortCut := Application.OnShortCut;
  Application.OnShortCut := TSCCommandIdleHook(FHook).ShortCut;
  FShortCutHooked := True;
end;

class procedure TSCCommandManager.UnhookShortCut;
begin
  if not FShortCutHooked then
  begin
    Exit;
  end;

  if Assigned(Application) then
  begin
    Application.OnShortCut := FPrevShortCut;
  end;

  FPrevShortCut := nil;
  FShortCutHooked := False;
end;

class procedure TSCCommandManager.NotifyShortCut(var AMsg: TWMKey; var AHandled: Boolean);
begin
  { 앱이 이미 걸어 둔 핸들러가 먼저다 — 그쪽이 처리했으면 손대지 않는다. }
  if Assigned(FPrevShortCut) then
  begin
    FPrevShortCut(AMsg, AHandled);
  end;

  if AHandled or not Assigned(FInstance) then
  begin
    Exit;
  end;

  var LShortCut := Vcl.Menus.ShortCut(AMsg.CharCode, KeyDataToShiftState(AMsg.KeyData));
  if LShortCut = 0 then
  begin
    Exit;
  end;

  { 주의: 폼 스코프가 먼저 이긴다(설계서 6장 4번 결정). 활성 폼이 같은 단축키를 갖고 있으면
    여기서 물러난다 — 그쪽은 폼이 소유한 ActionList 라 VCL 의 정상 경로로 처리된다.
    이 검사를 빼면 전역이 폼의 재정의를 가로채 결정이 뒤집힌다. }
  var LActive := Screen.ActiveCustomForm;
  if Assigned(LActive) then
  begin
    var LScope: ISCCommandScope;
    if Supports(LActive, ISCCommandScope, LScope) and Assigned(LScope.CommandScope) and
      Assigned(LScope.CommandScope.FindByShortcut(LShortCut)) then
    begin
      Exit;
    end;
  end;

  var LCmd := FInstance.FindByShortcut(LShortCut);
  if not Assigned(LCmd) then
  begin
    Exit;
  end;

  LCmd.Execute;
  AHandled := True;
end;

function TSCCommandManager.FindByShortcut(AShortCut: TShortCut): TSCCommand;
begin
  Result := nil;
  if AShortCut = 0 then
  begin
    Exit;
  end;

  for var LPair in FItems do
  begin
    var LCmd := LPair.Value;
    if (LCmd.FShortcut = '') or (LCmd.FShortcut = 'none') then
    begin
      Continue;
    end;

    { 화면에서 누를 수 없는 것은 키보드로도 안 되게 한다. }
    if not LCmd.FVisible or not LCmd.FEnabled then
    begin
      Continue;
    end;

    if TextToShortCut(LCmd.FShortcut) = AShortCut then
    begin
      Exit(LCmd);
    end;
  end;
end;

class function TSCCommandManager.IsAlive(AManager: TSCCommandManager): Boolean;
begin
  Result := Assigned(AManager) and Assigned(FManagers) and (FManagers.IndexOf(AManager) >= 0);
end;

class function TSCCommandManager.Instance: TSCCommandManager;
begin
  if not Assigned(FInstance) then
  begin
    { 소유자 없는 전역 스코프 — class destructor 가 해제한다. }
    FInstance := TSCCommandManager.Create(nil);
  end;

  Result := FInstance;
end;

procedure TSCCommandManager.RefreshCaptions;
begin
  for var LPair in FItems do
  begin
    LPair.Value.FCaption := SLang(LPair.Key);
    LPair.Value.FDescription := SLangDef(LPair.Key + '.desc', '');
  end;
end;

procedure TSCCommandManager.UpdateAll;
begin
  for var LPair in FItems do
  begin
    LPair.Value.DoUpdate;
  end;
end;

{$ENDREGION}

end.
