/// <summary>
///   런타임 BPL 모듈 로더. .bpl 패키지를 로드하고 이름으로 폼을 생성/표시합니다.
///   생성된 폼이 모두 닫히면 해당 패키지를 안전하게(지연) 언로드합니다.
/// </summary>
/// <remarks>
///   로드 대상 .bpl 의 폼 클래스는 자기 유닛에서 반드시 양쪽 모두 계약을 지켜야 합니다:
///   ① initialization 에서 RegisterClass(TfrmXxx) — 그래야 GetClass 로 찾을 수 있습니다.
///   ② finalization 에서 UnregisterClass(TfrmXxx) — 그래야 패키지 언로드(UnloadPackage) 후
///   해제된 코드 영역을 가리키는 댕글링 클래스 참조가 전역 클래스 레지스트리에 남지 않습니다.
///   ②를 빠뜨려도 본 매니저가 Destroy 시 방어적으로 UnregisterClass 를 호출하지만,
///   모듈 작성자는 두 훅을 항상 짝으로 작성해야 합니다.
///
///   폼은 TSCCustomForm([[SCForm]]) 계열이면 ShowModal 시 Request/Response 파라미터([[SCValue]])를
///   주고받을 수 있습니다.
///
///   본 매니저는 VCL 메인 스레드 전용입니다(워커 스레드에서 호출 금지). 패키지 언로드는
///   항상 메시지 루프로 지연됩니다 — 방금 닫힌 폼(그 패키지의 코드)이 콜스택에 남아있는 상태로
///   즉시 UnloadPackage 하면 실행 중인 코드 영역이 해제되어 크래시하기 때문입니다.
/// </remarks>
unit SCModuleManager;

interface

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  Vcl.Forms,
  SCForm,
  SCValue;
{$ENDREGION}

resourcestring
  SModulePackageNotFound = '모듈 패키지를 찾을 수 없습니다: %s';
  SFormClassNotFound = '폼 클래스를 찾을 수 없습니다: T%s (패키지 %s)';
  SScreenIdNotRegistered = '등록되지 않은 화면 ID: %s';

type
  /// <summary>
  ///   이동 가드. <c>AAllow := False</c> 로 두면 이동을 <b>취소</b>한다.
  /// </summary>
  /// <param name="AFrom">현재 경로(없으면 빈 문자열).</param>
  /// <param name="ATo">이동하려는 경로.</param>
  /// <param name="AAllow">허용 여부. 기본 True.</param>
  TSCRouteGuard = reference to procedure(const AFrom, ATo: string; var AAllow: Boolean);

  /// <summary>화면 폼이 선택적으로 구현하는 계약. 미구현 폼도 TForm 경로로 동작합니다.</summary>
  ISCScreen = interface
    ['{9DEC7D7F-0F09-4806-9715-094F8022C10E}']
    /// <summary>닫기 가능 여부(저장 확인 등)를 판정합니다.</summary>
    /// <returns>닫아도 되면 True, 취소해야 하면 False.</returns>
    function  CanClose: Boolean;
    /// <summary>화면의 표시 제목을 반환합니다.</summary>
    /// <returns>표시할 제목 문자열.</returns>
    function  GetCaption: string;
    /// <summary>화면이 표시된 직후 호출되는 훅입니다.</summary>
    procedure ScreenActivated;
  end;

  /// <summary>논리 화면ID → (패키지, 폼) 매핑 정보.</summary>
  TSCScreenInfo = record
    ScreenId: string;
    PackageName: string;
    FormName: string;
  end;

  /// <summary>
  ///   로드된 단일 BPL 패키지. 자신이 생성한 폼 목록을 추적합니다.
  /// </summary>
  TSCModulePackage = class(TComponent)
  strict private
    FClasses: TList<TPersistentClass>;
    FFileName: string;
    FForms: TList<TForm>;
    FHandle: HMODULE;
    FLastUsed: UInt64;
    FModuleName: string;
    FPinned: Boolean;
    FHolds: Integer;

    FOnEmpty: TProc;
    FOnResidents: TProc<TSCModulePackage, TArray<string>>;
    function  GetCount: Integer;
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor Create(const AModuleName, AFileName: string); reintroduce;
    destructor Destroy; override;

    /// <summary>
    ///   'T' + AFormName 클래스를 찾아 폼을 생성합니다(없으면 nil).
    ///   생성된 폼은 Application 소유이며 패키지가 수명을 추적합니다.
    ///   내부적으로 찾은 폼 클래스를 기록해두었다가, 패키지 언로드 시 방어적으로
    ///   UnregisterClass 합니다(I-1).
    /// </summary>
    function CreateForm(const AFormName: string): TForm;

    /// <summary>현재 살아있는 폼 수.</summary>
    property Count: Integer read GetCount;
    /// <summary>폼이 아닌 점유(<c>TSCFormManager.Hold</c>) 수 — 업무 BPL 이 만든 서비스 객체·콜백 등.</summary>
    property HoldCount: Integer read FHolds;
    /// <summary>폼이나 점유가 하나라도 있다(언로드 대상이 아니다).</summary>
    function InUse: Boolean;
    /// <summary>폼이 아닌 점유 수를 하나 늘려 패키지 언로드를 막고 마지막 사용 시각을 갱신합니다.</summary>
    procedure AddHold;
    /// <summary>점유를 하나 풀고 마지막 사용 시각을 갱신합니다. 폼과 점유가 모두 없으면 OnEmpty 를 호출합니다.</summary>
    /// <remarks>주의: 점유 수가 이미 0 이어도 사용 시각이 갱신되어 유휴 언로드가 늦어질 수 있습니다.</remarks>
    procedure ReleaseHold;
    /// <summary>패키지를 로드할 때 LoadPackage 에 전달한 .bpl 파일 경로.</summary>
    property FileName: string read FFileName;
    /// <summary>로드된 BPL 의 Windows 모듈 핸들.</summary>
    property Handle: HMODULE read FHandle;
    /// <summary>마지막으로 사용(CreateForm 호출)된 시각(GetTickCount64). LRU keep-alive 판단에 쓰입니다.</summary>
    property LastUsed: UInt64 read FLastUsed write FLastUsed;
    /// <summary>매니저가 로드된 패키지를 찾는 데 사용하는 이름(대소문자 무시).</summary>
    property ModuleName: string read FModuleName;
    /// <summary>True 이면 유휴 상태(Count=0)여도 UnloadIdle 이 언로드하지 않습니다.</summary>
    property Pinned: Boolean read FPinned write FPinned;

    /// <summary>
    ///   살아있는 폼 수가 0 이 되는 순간(마지막 폼이 닫힐 때) 호출됩니다.
    ///   매니저가 이 콜백에서 유휴 언로드를 지연 큐잉합니다(모달리스 자동 정리, I-3).
    /// </summary>
    property OnEmpty: TProc read FOnEmpty write FOnEmpty;
    /// <summary>
    ///   언로드 직전에 <b>추적하지 못한 잔류물</b>(업무 코드가 직접 만든 팝업·데이터모듈·프레임 등)을
    ///   해제했으면 그 설명 목록과 함께 호출됩니다(<c>TSCModuleResidents</c>).
    /// </summary>
    property OnResidents: TProc<TSCModulePackage, TArray<string>> read FOnResidents write FOnResidents;
  end;

  /// <summary>패키지 로드/언로드 알림.</summary>
  TSCModuleEvent = reference to procedure(const APackage: TSCModulePackage);

  /// <summary>언로드 직전 잔류물 정리 알림. <c>AFreed</c> 는 해제한 객체의 설명.</summary>
  TSCModuleResidentsEvent = reference to procedure(const APackage: TSCModulePackage;
    const AFreed: TArray<string>);

  /// <summary>
  ///   모듈(폼 패키지) 매니저 싱글톤. 패키지 로드 + 이름으로 폼 Open/ShowModal.
  /// </summary>
  TSCFormManager = class
  strict private
    const
      PACKAGE_EXT = '.bpl';
    class var
      FInstance: TSCFormManager;

    class destructor Destroy;
    class function GetInstance: TSCFormManager; static;
  strict private
    { 주의: 히스토리는 인덱스 기반이다 — 스택이면 뒤로만 갈 수 있어 Forward 가 불가능하다.
      현재 위치를 FHistoryIndex 가 가리키고, 새 이동은 그 뒤를 잘라낸 뒤 덧붙인다
      (브라우저와 같은 동작). }
    FHistory: TList<string>;
    FHistoryIndex: Integer;
    FGuards: TList<TSCRouteGuard>;
    FItems: TObjectDictionary<string, TSCModulePackage>;
    FKeepAlive: Integer;
    FIdleUnloadMs: Cardinal;
    FIdleTimer: TObject;   // Vcl.ExtCtrls.TTimer — 유휴 시간이 다 된 패키지를 다시 보러 온다
    FModulePath: string;
    FScreens: TDictionary<string, TSCScreenInfo>;

    FOnLoad: TSCModuleEvent;
    FOnUnload: TSCModuleEvent;
    FOnResidents: TSCModuleResidentsEvent;
    FOnResolvePath: TFunc<string, string>;
    function  Load(const APackageName: string): TSCModulePackage;
    procedure QueueUnloadIdle;
    procedure IdleTimerTick(Sender: TObject);
    function  ResolveScreen(const AScreenId: string): TSCScreenInfo;
    /// <summary>
    ///   등록된 <b>경로 패턴</b>에서 실제 경로를 찾아 화면 정보와 경로 파라미터를 돌려준다.
    /// </summary>
    /// <param name="ARoute">실제 경로(예: <c>order/1024</c>).</param>
    /// <param name="AInfo">찾은 화면 정보.</param>
    /// <param name="AParams">
    ///   경로에서 뽑은 파라미터(<c>:id</c> → <c>id</c>)를 <b>여기에 채운다</b>. nil 이면 새로 만든다.
    ///   주의: 이미 있는 키는 덮어쓰지 않는다 — 호출자가 넘긴 값이 이기고, 경로 값은 기본값 성격이다.
    /// </param>
    /// <returns>일치하는 패턴이 있으면 True.</returns>
    function  MatchRoute(const ARoute: string; out AInfo: TSCScreenInfo;
      var AParams: ISCValue): Boolean;
    /// <summary>등록된 가드에 이동 허가를 묻는다. 하나라도 거부하면 False.</summary>
    function  CanLeave(const ATo: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>히스토리를 한 칸 <b>앞으로</b> 이동한다. 앞이 없으면 nil.</summary>
    /// <param name="AParams">화면의 Request 로 전달할 파라미터.</param>
    /// <returns>화면의 Response. 이동하지 않았으면 nil.</returns>
    function GoForward(const AParams: ISCValue = nil): ISCValue;
    /// <summary>뒤로 갈 수 있는지.</summary>
    function CanGoBack: Boolean;
    /// <summary>앞으로 갈 수 있는지.</summary>
    function CanGoForward: Boolean;
    /// <summary>현재 위치한 경로. 히스토리가 비어 있으면 빈 문자열.</summary>
    function CurrentRoute: string;

    /// <summary>
    ///   이동 가드를 추가한다. <b>모든 이동 전에</b> 등록 순서대로 호출되며, 하나라도
    ///   <c>AAllow := False</c> 로 두면 이동이 취소된다.
    /// </summary>
    /// <remarks>
    ///   미저장 확인·권한 검사를 화면마다 복붙하지 않기 위한 장치다(설계서 3-3).
    ///   <c>Navigate</c>·<c>GoBack</c>·<c>GoForward</c> 가 모두 이 체인을 지난다.
    ///   <code>
    ///   Router.AddGuard(
    ///     procedure(const AFrom, ATo: string; var AAllow: Boolean)
    ///     begin
    ///       if IsDirty then
    ///         AAllow := Confirm('저장하지 않은 변경이 있습니다. 이동할까요?');
    ///     end);
    ///   </code>
    /// </remarks>
    /// <param name="AGuard">추가할 가드.</param>
    procedure AddGuard(AGuard: TSCRouteGuard);
    /// <summary>등록된 가드를 모두 제거한다.</summary>
    procedure ClearGuards;
    /// <summary>AddGuard 로 단 가드 하나를 뗀다. 같은 익명 함수 참조를 넘긴다.</summary>
    /// <remarks>
    ///   주의: 화면이 닫히며 가드를 그대로 두면, 그 가드가 해제된 폼의 필드를 읽는다 — 화면이 단 가드는 화면이 닫힐 때
    ///   뗀다. 패키지를 내릴 때는 그 패키지 코드로 된 가드를 매니저가 알아서 뗀다.
    /// </remarks>
    /// <param name="AGuard">뗄 가드.</param>
    procedure RemoveGuard(AGuard: TSCRouteGuard);
    /// <summary>이동 가드가 허용하면 히스토리를 한 칸 <b>뒤로</b> 이동해 이전 화면을 모달로 표시한다.</summary>
    /// <param name="AParams">화면의 Request 로 전달할 파라미터.</param>
    /// <returns>화면의 Response. 뒤로 갈 항목이 없거나 가드가 거부하면 nil.</returns>
    function GoBack(const AParams: ISCValue = nil): ISCValue;
    /// <summary>패키지명(대소문자 무시)이 현재 로드되어 있는지 여부.</summary>
    function IsLoaded(const APackageName: string): Boolean;
    /// <summary>
    ///   화면ID 로 이동(모달 표시)한 뒤 Response 를 반환합니다. 히스토리에 기록되어
    ///   GoBack 으로 되돌아올 수 있습니다.
    /// </summary>
    /// <param name="AScreenId">등록된 논리 화면ID.</param>
    /// <param name="AParams">화면의 Request 로 전달할 파라미터.</param>
    /// <returns>화면의 Response 파라미터.</returns>
    /// <exception cref="EClassNotFound">AScreenId 가 등록되어 있지 않은 경우 발생.</exception>
    function Navigate(const AScreenId: string; const AParams: ISCValue = nil): ISCValue;
    /// <summary>
    ///   패키지를 로드(필요 시)하고 폼을 생성해 반환합니다(모달리스). 호출자가 표시/관리.
    /// </summary>
    function Open(const APackageName, AFormName: string): TForm;
    /// <summary>
    ///   RegisterScreen 으로 등록된 논리 화면ID 를 해석해 Open 을 호출합니다. 생성된 폼이
    ///   ISCScreen 을 지원하면 반환하기 전에 ScreenActivated 를 호출합니다.
    /// </summary>
    /// <param name="AScreenId">등록된 논리 화면ID.</param>
    /// <returns>생성된 폼(모달리스). 호출자가 표시/관리.</returns>
    /// <exception cref="EClassNotFound">AScreenId 가 등록되어 있지 않은 경우 발생.</exception>
    function OpenScreen(const AScreenId: string): TForm;
    /// <summary>
    ///   패키지를 로드(필요 시)하고 고정(Pinned)합니다. 고정된 패키지는 폼이 모두 닫혀
    ///   유휴 상태가 되어도 UnloadIdle 이 언로드하지 않습니다.
    /// </summary>
    /// <param name="APackageName">고정할 패키지명(대소문자 무시).</param>
    procedure Pin(const APackageName: string);
    /// <summary>논리 화면ID 를 (패키지, 폼)에 매핑 등록합니다. 이미 등록된 ID 는 덮어씁니다.</summary>
    /// <param name="AScreenId">논리 화면ID(대소문자 무시).</param>
    /// <param name="APackageName">화면 폼이 속한 패키지명.</param>
    /// <param name="AFormName">화면 폼 클래스명('T' 접두어 제외).</param>
    procedure RegisterScreen(const AScreenId, APackageName, AFormName: string);
    /// <summary>
    ///   폼을 생성해 모달로 표시한 뒤 해제합니다. AParams 는 폼의 Request 로 전달됩니다.
    ///   폼이 TSCCustomForm 계열이 아니면 일반 ShowModal 로 동작합니다.
    /// </summary>
    function ShowModal(const APackageName, AFormName: string; const AParams: ISCValue = nil): Integer; overload;
    /// <summary>
    ///   모달 표시 후 폼의 Response 파라미터를 돌려줍니다(M-3). 폼이 TSCCustomForm 계열이 아니면
    ///   AResponse 는 nil 이 됩니다. Response 는 폼을 Free 하기 전에 읽습니다
    ///   (ISCValue 는 인터페이스이므로 폼 해제 후에도 참조가 유효합니다).
    /// </summary>
    function ShowModal(const APackageName, AFormName: string; const AParams: ISCValue; out AResponse: ISCValue): Integer; overload;
    /// <summary>
    ///   RegisterScreen 으로 등록된 논리 화면ID 를 해석해 ShowModal(out AResponse) 을 호출합니다.
    /// </summary>
    /// <param name="AScreenId">등록된 논리 화면ID.</param>
    /// <param name="AParams">폼의 Request 로 전달할 파라미터.</param>
    /// <param name="AResponse">모달 종료 후 폼의 Response 파라미터.</param>
    /// <returns>폼의 ModalResult.</returns>
    /// <exception cref="EClassNotFound">AScreenId 가 등록되어 있지 않은 경우 발생.</exception>
    function ShowModalScreen(const AScreenId: string; const AParams: ISCValue; out AResponse: ISCValue): Integer;
    { 경로(패턴 포함)를 풀어 그 화면을 모달로 띄운다 — 경로 파라미터를 Request 에 합친다. }
    function ShowRoute(const ARoute: string; const AParams: ISCValue; out AResponse: ISCValue): Integer;
    { 이 모듈의 코드로 된 이동 가드를 뗀다(패키지를 내리기 전). }
    procedure DropGuardsOf(AModule: HMODULE);
    /// <summary>패키지가 로드되어 있으면 고정을 해제합니다(미로드면 아무 동작도 하지 않습니다).</summary>
    /// <param name="APackageName">고정 해제할 패키지명(대소문자 무시).</param>
    procedure Unpin(const APackageName: string);
    /// <summary>
    ///   살아있는 폼이 없고(Count=0) 고정되지 않은 패키지 중, 최근 사용(LastUsed) 순으로
    ///   KeepAlive 개를 남기고 나머지를 언로드합니다.
    /// </summary>
    procedure UnloadIdle;

    /// <summary>공용 폼 매니저 싱글톤을 반환합니다. 아직 없으면 생성합니다.</summary>
    class property Instance: TSCFormManager read GetInstance;

    /// <summary>
    ///   UnloadIdle 이 유휴 패키지 중 상주시킬 최대 개수(LRU, 최근 사용 순).
    ///   기본값 0 은 하위 호환 동작(고정되지 않은 유휴 패키지를 모두 언로드)입니다.
    /// </summary>
    property KeepAlive: Integer read FKeepAlive write FKeepAlive;
    /// <summary>
    /// 유휴 시간 정책 — 마지막 폼이 닫히거나 점유가 풀린 뒤 이 시간(ms)이 지나야 언로드한다. 0(기본)이면 바로.
    ///   같은 업무 BPL 을 닫았다 곧 다시 여는 흐름(목록 → 상세 → 목록)에서 로드·언로드 반복을 막는다. 시간이 다 되면 타이머가 다시 본다.
    /// </summary>
    property IdleUnloadMs: Cardinal read FIdleUnloadMs write FIdleUnloadMs;
    /// <summary>
    /// 폼이 아닌 점유 — 업무 BPL 의 코드(서비스 객체·콜백·스레드)를 쓰는 동안 그 패키지를 내리지 않게 한다.
    ///   돌려받은 토큰을 놓으면(nil·범위 밖) 풀린다. 토큰은 패키지 이름만 기억하므로 앱 종료 뒤 놓아도 안전하다.
    /// </summary>
    function  Hold(const APackageName: string): IInterface;
    /// <summary>패키지의 점유 수(로드되지 않았으면 0).</summary>
    function  HoldCount(const APackageName: string): Integer;
    /// <summary>패키지가 만든 살아 있는 폼 수와 점유 수의 합(로드되지 않았으면 0). 실행 중 교체가 「열린 인스턴스」로 센다.</summary>
    function  UseCount(const APackageName: string): Integer;
    /// <summary>로드된 패키지. 없으면 nil.</summary>
    function  Find(const APackageName: string): TSCModulePackage;
    /// <summary>
    ///   <c>AFileName</c> 에서 패키지를 로드해 매니저에 등록한다. 이미 로드돼 있으면 그것을 돌려준다(파일은 보지 않는다).
    ///   업데이트 관리자가 새 판의 버전 폴더에서 실을 때 쓴다.
    /// </summary>
    function  LoadFrom(const APackageName, AFileName: string): TSCModulePackage;
    /// <summary>
    ///   폼·점유가 없으면 그 패키지를 지금 내린다(<c>OnUnload</c> → 가드 떼기 → 잔류물 정리 → UnloadPackage).
    ///   로드돼 있지 않아도 True. 쓰는 중이면 내리지 않고 False.
    /// </summary>
    /// <remarks>주의: 그 패키지의 코드가 콜스택에 없는 자리(메시지 루프에서 큐로 부른 곳)에서만 부른다.</remarks>
    function  UnloadNow(const APackageName: string): Boolean;
    /// <summary>점유 토큰이 놓일 때 부른다(내부용 — 직접 부르지 않는다).</summary>
    procedure ReleaseHold(const AKey: string);
    /// <summary>싱글톤이 있으면 그것, 없으면 nil(만들지 않는다 — 종료 중 점유 토큰이 쓴다).</summary>
    class function InstanceIfAny: TSCFormManager; static;
    /// <summary>.bpl 을 찾을 디렉터리. 기본은 SCGlobal Path['module'] → 없으면 실행 경로.</summary>
    property ModulePath: string read FModulePath write FModulePath;
    /// <summary>패키지를 새로 로드해 매니저에 등록한 직후 호출됩니다.</summary>
    property OnLoad: TSCModuleEvent read FOnLoad write FOnLoad;
    /// <summary>UnloadIdle 이 유휴 패키지를 매니저에서 제거하고 언로드하기 직전에 호출됩니다.</summary>
    property OnUnload: TSCModuleEvent read FOnUnload write FOnUnload;
    /// <summary>
    ///   패키지를 내리기 직전, 그 패키지 클래스의 객체가 남아 있어 강제로 해제했을 때 호출됩니다.
    ///   업무 BPL 이 화면·데이터모듈을 닫지 않았다는 뜻이므로 개발 모드에서는 경고로 띄웁니다.
    /// </summary>
    property OnResidents: TSCModuleResidentsEvent read FOnResidents write FOnResidents;
    /// <summary>
    ///   패키지 이름 → .bpl 전체 경로. 빈 문자열을 돌려주면 <c>ModulePath</c> 규칙을 쓴다. 업데이트 엔진의 버전 폴더에서
    ///   찾고 열기 직전에 새 버전을 받는 해석기(<c>TSCPackageResolver</c>)를 꽂는 자리다.
    /// </summary>
    property OnResolvePath: TFunc<string, string> read FOnResolvePath write FOnResolvePath;
  end;

implementation

{$REGION 'uses'}
uses
  System.Generics.Defaults,
  System.Math,
  Vcl.ExtCtrls,
  SCGlobal,
  SCLang,
  SCModuleResidents;
{$ENDREGION}

{$REGION 'TSCModulePackage'}
constructor TSCModulePackage.Create(const AModuleName, AFileName: string);
begin
  inherited Create(nil);
  FModuleName := AModuleName;
  FFileName := AFileName;
  FForms := TList<TForm>.Create;
  FClasses := TList<TPersistentClass>.Create;
  FHandle := LoadPackage(AFileName);
end;

destructor TSCModulePackage.Destroy;
begin
  { 종료순서 UAF 방지(I-2): 언로드 전에 이 패키지가 만든(아직 살아있는) 폼을 먼저 해제한다.
    그렇지 않으면 앱 종료 시 본 매니저(싱글톤)가 Vcl.Forms 보다 먼저 파이널라이즈되어
    Application 소유 폼을 나중에 해제할 때 이미 언로드된 패키지 코드를 실행하게 되어 AV 가 난다. }
  while FForms.Count > 0 do
  begin
    FForms[0].Free;   { Notification(opRemove) 이 FForms 에서 제거 }
  end;

  { 주의: 업무 코드가 <b>직접</b> 만든 것(팝업·데이터모듈·프레임)은 FForms 에 없다.
    그대로 내리면 Application 이 소유한 채 남았다가 종료 때 언로드된 VMT 를 타고 AV 가 난다.
    내리기 전에 그 모듈 클래스의 객체를 찾아 해제하고 알린다. }
  if FHandle <> 0 then
  begin
    var LFreed := TSCModuleResidents.FreeAll(FHandle);
    if (Length(LFreed) > 0) and Assigned(FOnResidents) then
    begin
      FOnResidents(Self, LFreed);
    end;
  end;

  { 방어적(I-1): 모듈이 finalization 에서 UnregisterClass 를 빠뜨렸어도
    댕글링 클래스 참조가 전역 레지스트리에 남지 않도록 제거한다. }
  for var LCls in FClasses do
  begin
    UnregisterClass(LCls);
  end;

  FreeAndNil(FClasses);
  FreeAndNil(FForms);

  if FHandle <> 0 then
  begin
    UnloadPackage(FHandle);
    FHandle := 0;
  end;

  inherited;
end;

function TSCModulePackage.CreateForm(const AFormName: string): TForm;
begin
  Result := nil;

  var LClass := GetClass('T' + AFormName);
  if (LClass = nil) or not LClass.InheritsFrom(TForm) then
  begin
    Exit;
  end;

  if FClasses.IndexOf(TPersistentClass(LClass)) < 0 then
  begin
    FClasses.Add(TPersistentClass(LClass));
  end;

  Result := TFormClass(LClass).Create(Application);
  FForms.Add(Result);
  Result.FreeNotification(Self);
  FLastUsed := GetTickCount64;   // 사용 시점 갱신(LRU keep-alive 판단용)
end;

function TSCModulePackage.GetCount: Integer;
begin
  Result := FForms.Count;
end;

function TSCModulePackage.InUse: Boolean;
begin
  Result := (FForms.Count > 0) or (FHolds > 0);
end;

procedure TSCModulePackage.AddHold;
begin
  Inc(FHolds);
  FLastUsed := GetTickCount64;
end;

procedure TSCModulePackage.ReleaseHold;
begin
  if FHolds > 0 then
    Dec(FHolds);
  FLastUsed := GetTickCount64;   // 유휴 시간은 마지막 사용이 끝난 때부터
  if not InUse and Assigned(FOnEmpty) then
    FOnEmpty();
end;

procedure TSCModulePackage.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  { 주의: <b>소멸 중에도 들어온다.</b> Destroy 가 FForms 를 비운 뒤 inherited 로 내려가면
    TComponent.Destroy 가 아직 남은 free-notification 을 풀며 이 경로를 다시 탄다 —
    그때 FForms 는 이미 해제돼 있다(증상: 종료할 때 AV). FreeAndNil 과 이 가드는
    <b>둘 다</b> 있어야 한다. FreeAndNil 만으로는 nil 역참조이고, 가드만으로는 필드가
    쓰레기 값이다. }
  if not Assigned(FForms) then
  begin
    Exit;
  end;

  if (AOperation = opRemove) and (AComponent is TForm) then
  begin
    FForms.Remove(TForm(AComponent));

    if FForms.Count = 0 then
      FLastUsed := GetTickCount64;   // 유휴 시간은 마지막 폼이 닫힌 때부터
    if not InUse and Assigned(FOnEmpty) then
    begin
      FOnEmpty();
    end;
  end;
end;
{$ENDREGION}

{$REGION 'TSCFormManager'}
class destructor TSCFormManager.Destroy;
begin
  FreeAndNil(FInstance);
end;

class function TSCFormManager.GetInstance: TSCFormManager;
begin
  if FInstance = nil then
    FInstance := TSCFormManager.Create;

  Result := FInstance;
end;

constructor TSCFormManager.Create;
begin
  inherited Create;
  FHistory := TList<string>.Create;
  FHistoryIndex := -1;
  FGuards := TList<TSCRouteGuard>.Create;
  FItems := TObjectDictionary<string, TSCModulePackage>.Create([doOwnsValues]);
  FScreens := TDictionary<string, TSCScreenInfo>.Create;
  FKeepAlive := 0;   // 기본 0: 유휴·미고정 패키지 전부 언로드(하위 호환)
  FIdleUnloadMs := 0;

  FModulePath := TSCGlobal.Path['module'];
  if FModulePath = '' then
    FModulePath := TSCGlobal.ApplicationPath;
end;

destructor TSCFormManager.Destroy;
begin
  FreeAndNil(FIdleTimer);
  FScreens.Free;
  { 주의: 가드를 패키지보다 먼저 놓는다 — 업무 BPL 이 단 가드(익명 함수)를 놓을 때 그 BPL 의 코드(_Release)를 부르므로,
    패키지를 내린 뒤에 놓으면 종료 때 AV 가 났다. }
  FGuards.Free;
  FItems.Free;
  FHistory.Free;
  inherited;
end;

procedure TSCFormManager.AddGuard(AGuard: TSCRouteGuard);
begin
  if Assigned(AGuard) then
  begin
    FGuards.Add(AGuard);
  end;
end;

procedure TSCFormManager.ClearGuards;
begin
  FGuards.Clear;
end;

procedure TSCFormManager.RemoveGuard(AGuard: TSCRouteGuard);
begin
  FGuards.Remove(AGuard);
end;

procedure TSCFormManager.DropGuardsOf(AModule: HMODULE);
begin
  { 주의: 패키지를 내리기 전에 그 패키지 코드로 된 가드를 뗀다 — 업무 화면이 문서대로 AddGuard 를 달고 닫히면 유휴 언로드가
    곧바로 패키지를 내리는데, 가드는 남아 다음 이동에서 내려간 코드를 불러 AV 가 났다. 익명 함수는 인터페이스라 그 Invoke
    (QueryInterface·_AddRef·_Release 다음 넷째 칸)가 어느 모듈에 있는지로 가린다. }
  if AModule = 0 then
  begin
    Exit;
  end;

  for var I := FGuards.Count - 1 downto 0 do
  begin
    var LGuard := FGuards[I];
    var LIntf := PPointer(@LGuard)^;
    if LIntf = nil then
    begin
      Continue;
    end;

    var LInvoke := PPointerArray(PPointer(LIntf)^)^[3];
    if FindHInstance(LInvoke) = AModule then
    begin
      FGuards.Delete(I);
    end;
  end;
end;

{ 등록된 가드를 모두 물어본다. 하나라도 거부하면 이동하지 않는다. }
function TSCFormManager.CanLeave(const ATo: string): Boolean;
begin
  Result := True;

  var LFrom := CurrentRoute;
  for var LGuard in FGuards do
  begin
    LGuard(LFrom, ATo, Result);
    if not Result then
    begin
      Exit;   // 첫 거부에서 멈춘다 — 뒤 가드가 다시 True 로 되돌리지 못하게
    end;
  end;
end;

function TSCFormManager.CurrentRoute: string;
begin
  if (FHistoryIndex >= 0) and (FHistoryIndex < FHistory.Count) then
  begin
    Result := FHistory[FHistoryIndex];
  end
  else
  begin
    Result := '';
  end;
end;

function TSCFormManager.CanGoBack: Boolean;
begin
  Result := FHistoryIndex > 0;
end;

function TSCFormManager.CanGoForward: Boolean;
begin
  Result := (FHistory.Count > 0) and (FHistoryIndex < FHistory.Count - 1);
end;

function TSCFormManager.GoForward(const AParams: ISCValue): ISCValue;
begin
  Result := nil;

  if not CanGoForward then
  begin
    Exit;
  end;

  // 주의: 앞으로 가기도 가드를 지난다(AddGuard 의 약속) — 빠져 있어 미저장 확인 없이 이동했다.
  if not CanLeave(FHistory[FHistoryIndex + 1]) then
  begin
    Exit;
  end;

  Inc(FHistoryIndex);
  ShowRoute(FHistory[FHistoryIndex], AParams, Result);
end;

function TSCFormManager.GoBack(const AParams: ISCValue): ISCValue;
begin
  Result := nil;

  if CanGoBack and CanLeave(FHistory[FHistoryIndex - 1]) then
  begin
    { 인덱스만 뒤로 옮기고 표시한다 — Navigate 를 부르면 히스토리가 다시 잘려
      Forward 가 불가능해진다. }
    Dec(FHistoryIndex);
    ShowRoute(FHistory[FHistoryIndex], AParams, Result);
  end;
end;

function TSCFormManager.IsLoaded(const APackageName: string): Boolean;
begin
  Result := FItems.ContainsKey(APackageName.ToLower);
end;

function TSCFormManager.Load(const APackageName: string): TSCModulePackage;
begin
  if FItems.TryGetValue(APackageName.ToLower, Result) then
  begin
    Exit;
  end;

  { 로드 전 해석: 업데이트 엔진의 버전 폴더처럼 패키지마다 위치가 다르면 훅이 경로를 정한다(그 자리에서
    「열기 직전 업데이트」도 한다 — TSCPackageResolver). 빈 문자열이면 ModulePath 규칙. }
  var LFileName := '';
  if Assigned(FOnResolvePath) then
    LFileName := FOnResolvePath(APackageName);
  if LFileName = '' then
    LFileName := TPath.Combine(FModulePath, APackageName + PACKAGE_EXT);
  Result := LoadFrom(APackageName, LFileName);
end;

function TSCFormManager.Find(const APackageName: string): TSCModulePackage;
begin
  if not FItems.TryGetValue(APackageName.ToLower, Result) then
    Result := nil;
end;

function TSCFormManager.UseCount(const APackageName: string): Integer;
begin
  var LPkg := Find(APackageName);
  if LPkg = nil then
    Exit(0);
  Result := LPkg.Count + LPkg.HoldCount;
end;

function TSCFormManager.UnloadNow(const APackageName: string): Boolean;
begin
  var LPkg := Find(APackageName);
  if LPkg = nil then
    Exit(True);
  if LPkg.InUse then
    Exit(False);
  if Assigned(FOnUnload) then
    FOnUnload(LPkg);
  DropGuardsOf(LPkg.Handle);
  FItems.Remove(APackageName.ToLower);   { doOwnsValues — 패키지 해제(UnloadPackage) }
  Result := True;
end;

function TSCFormManager.LoadFrom(const APackageName, AFileName: string): TSCModulePackage;
begin
  if FItems.TryGetValue(APackageName.ToLower, Result) then
  begin
    Exit;
  end;
  var LFileName := AFileName;
  if not TFile.Exists(LFileName) then
    raise EFileNotFoundException.Create(SRes(@SModulePackageNotFound, [LFileName]));
  Result := TSCModulePackage.Create(APackageName, LFileName);
  Result.OnEmpty := QueueUnloadIdle;
  Result.OnResidents :=
    procedure(APackage: TSCModulePackage; AFreed: TArray<string>)
    begin
      if Assigned(FOnResidents) then
      begin
        FOnResidents(APackage, AFreed);
      end;
    end;
  FItems.Add(APackageName.ToLower, Result);

  if Assigned(FOnLoad) then
    FOnLoad(Result);
end;

function TSCFormManager.Navigate(const AScreenId: string; const AParams: ISCValue): ISCValue;
begin
  { 경로 패턴을 쓰면 화면의 Request 에 경로 파라미터가 합쳐진다 —
    'order/:id' 로 등록하고 'order/1024' 로 이동하면 Request.S['id'] = '1024'. }
  Result := nil;

  if not CanLeave(AScreenId) then
  begin
    Exit;   // 가드가 거부 — 히스토리도 건드리지 않는다
  end;

  { 새 이동은 앞쪽(Forward) 기록을 잘라내고 덧붙인다 — 브라우저와 같은 동작.
    주의: 띄우기 <b>전에</b> 기록한다 — 모달이 끝난 뒤 기록하면 그 화면 안에서 다시 이동할 때 가드의 AFrom 이 그 이전 화면이
    되고 기록이 [안쪽, 바깥쪽] 순서로 쌓여 뒤로 가기가 엉뚱한 화면으로 갔다. }
  while FHistory.Count > FHistoryIndex + 1 do
  begin
    FHistory.Delete(FHistory.Count - 1);
  end;

  FHistory.Add(AScreenId);
  FHistoryIndex := FHistory.Count - 1;

  try
    ShowRoute(AScreenId, AParams, Result);
  except
    // 띄우지 못했으면(등록 없음 등) 기록을 되돌린다.
    var LAt := FHistory.LastIndexOf(AScreenId);
    if LAt >= 0 then
    begin
      FHistory.Delete(LAt);
    end;

    FHistoryIndex := System.Math.Min(FHistoryIndex, FHistory.Count - 1);
    raise;
  end;
end;

function TSCFormManager.Open(const APackageName, AFormName: string): TForm;
begin
  Result := Load(APackageName).CreateForm(AFormName);
  if Result = nil then
    raise EClassNotFound.Create(SRes(@SFormClassNotFound, [AFormName, APackageName]));
end;

function TSCFormManager.OpenScreen(const AScreenId: string): TForm;
begin
  var LInfo := ResolveScreen(AScreenId);
  Result := Open(LInfo.PackageName, LInfo.FormName);

  var LScreen: ISCScreen;
  if Supports(Result, ISCScreen, LScreen) then
  begin
    LScreen.ScreenActivated;
  end;
end;

procedure TSCFormManager.Pin(const APackageName: string);
begin
  Load(APackageName).Pinned := True;
end;

procedure TSCFormManager.QueueUnloadIdle;
begin
  { 폼 파괴 콜스택에서 즉시 언로드하면 그 폼 코드가 스택에 있어 위험하므로
    메시지 루프로 지연한다(M-1). }
  TThread.ForceQueue(nil,
    procedure
    begin
      if Assigned(FInstance) then
      begin
        FInstance.UnloadIdle;
      end;
    end);
end;

procedure TSCFormManager.RegisterScreen(const AScreenId, APackageName, AFormName: string);
begin
  var LInfo: TSCScreenInfo;
  LInfo.ScreenId := AScreenId;
  LInfo.PackageName := APackageName;
  LInfo.FormName := AFormName;
  FScreens.AddOrSetValue(AScreenId.ToLower, LInfo);
end;

function TSCFormManager.MatchRoute(const ARoute: string; out AInfo: TSCScreenInfo;
  var AParams: ISCValue): Boolean;
begin
  Result := False;

  { ① 정확히 일치하는 등록이 있으면 그것이 이긴다 — 기존 동작(패턴 없는 ScreenId)을
    빠른 경로로 유지하기 위해서다. }
  if FScreens.TryGetValue(ARoute.ToLower, AInfo) then
  begin
    Exit(True);
  end;

  { ② 패턴 매칭 — '/' 로 자른 뒤 세그먼트 수가 같은 것만 비교한다.
    ':' 로 시작하는 세그먼트는 무엇이든 받고 그 값을 파라미터로 뽑는다. }
  var LParts := ARoute.ToLower.Split(['/']);

  for var LPair in FScreens do
  begin
    if LPair.Key.IndexOf(':') < 0 then
    begin
      Continue;   // 패턴이 아닌 등록은 ① 에서 이미 걸러졌다
    end;

    var LPatParts := LPair.Key.Split(['/']);
    if Length(LPatParts) <> Length(LParts) then
    begin
      Continue;
    end;

    { 고정 세그먼트가 모두 맞는지 먼저 확인한다 — 확인 전에 파라미터를 채우면
      뒤에서 불일치가 나왔을 때 호출자의 ISCValue 가 오염된다. }
    var LOk := True;
    for var I := 0 to High(LPatParts) do
    begin
      if (not LPatParts[I].StartsWith(':')) and (LPatParts[I] <> LParts[I]) then
      begin
        LOk := False;
        Break;
      end;
    end;

    if not LOk then
    begin
      Continue;
    end;

    if not Assigned(AParams) then
    begin
      AParams := TSCValue.New;
    end;

    for var I := 0 to High(LPatParts) do
    begin
      if LPatParts[I].StartsWith(':') then
      begin
        var LName := LPatParts[I].Substring(1);
        { 호출자가 이미 넣은 값은 건드리지 않는다. }
        if not AParams.Exists(LName) then
        begin
          AParams.S[LName] := LParts[I];
        end;
      end;
    end;

    AInfo := FScreens[LPair.Key];
    Exit(True);
  end;
end;

function TSCFormManager.ResolveScreen(const AScreenId: string): TSCScreenInfo;
begin
  if not FScreens.TryGetValue(AScreenId.ToLower, Result) then
  begin
    raise EClassNotFound.Create(SRes(@SScreenIdNotRegistered, [AScreenId]));
  end;
end;

function TSCFormManager.ShowModal(const APackageName, AFormName: string;
  const AParams: ISCValue): Integer;
begin
  var LForm := Open(APackageName, AFormName);
  try
    if LForm is TSCCustomForm then
      Result := TSCCustomForm(LForm).ShowModalWithParams(AParams)
    else
      Result := LForm.ShowModal;
  finally
    LForm.Free;
    QueueUnloadIdle;
  end;
end;

function TSCFormManager.ShowModal(const APackageName, AFormName: string; const AParams: ISCValue;
  out AResponse: ISCValue): Integer;
begin
  AResponse := nil;

  var LForm := Open(APackageName, AFormName);
  try
    if LForm is TSCCustomForm then
    begin
      Result := TSCCustomForm(LForm).ShowModalWithParams(AParams);
      { Response 는 폼을 Free 하기 전에 읽는다 — ISCValue 는 인터페이스이므로
        폼 해제 후에도 이 참조는 유효하다(M-3). }
      AResponse := TSCCustomForm(LForm).Response;
    end
    else
    begin
      Result := LForm.ShowModal;
    end;
  finally
    LForm.Free;
    QueueUnloadIdle;
  end;
end;

function TSCFormManager.ShowModalScreen(const AScreenId: string; const AParams: ISCValue;
  out AResponse: ISCValue): Integer;
begin
  var LInfo := ResolveScreen(AScreenId);
  Result := ShowModal(LInfo.PackageName, LInfo.FormName, AParams, AResponse);
end;

function TSCFormManager.ShowRoute(const ARoute: string; const AParams: ISCValue;
  out AResponse: ISCValue): Integer;
begin
  { 주의: 찾은 등록(LInfo)으로 띄운다 — 화면 ID 로 다시 찾으면 정확히 일치하는 키만 보므로 'order/:id' 로 등록한 화면에
    'order/1024' 로 가면 늘 「등록되지 않은 화면」 예외였다. 뒤로·앞으로 가기도 이 길로 경로 파라미터를 되살린다. }
  var LInfo: TSCScreenInfo;
  var LParams := AParams;
  if not MatchRoute(ARoute, LInfo, LParams) then
  begin
    LInfo := ResolveScreen(ARoute);   // 없으면 같은 예외
  end;

  Result := ShowModal(LInfo.PackageName, LInfo.FormName, LParams, AResponse);
end;

type
  { 점유 토큰 — 패키지 객체가 아니라 이름을 쥔다(매니저·패키지가 먼저 사라져도 놓을 때 안전). }
  TSCModuleHold = class(TInterfacedObject)
  strict private
    FName: string;
  public
    constructor Create(const AName: string);
    destructor Destroy; override;
  end;

constructor TSCModuleHold.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

destructor TSCModuleHold.Destroy;
begin
  var LMgr := TSCFormManager.InstanceIfAny;
  if Assigned(LMgr) then
    LMgr.ReleaseHold(FName);
  inherited;
end;

class function TSCFormManager.InstanceIfAny: TSCFormManager;
begin
  Result := FInstance;
end;

function TSCFormManager.Hold(const APackageName: string): IInterface;
begin
  Load(APackageName).AddHold;
  Result := TSCModuleHold.Create(APackageName.ToLower);
end;

procedure TSCFormManager.ReleaseHold(const AKey: string);
var
  LPkg: TSCModulePackage;
begin
  if FItems.TryGetValue(AKey, LPkg) then
    LPkg.ReleaseHold;   // 비면 OnEmpty → QueueUnloadIdle
end;

function TSCFormManager.HoldCount(const APackageName: string): Integer;
var
  LPkg: TSCModulePackage;
begin
  if FItems.TryGetValue(APackageName.ToLower, LPkg) then
    Result := LPkg.HoldCount
  else
    Result := 0;
end;

procedure TSCFormManager.IdleTimerTick(Sender: TObject);
begin
  TTimer(FIdleTimer).Enabled := False;
  UnloadIdle;
end;

procedure TSCFormManager.Unpin(const APackageName: string);
begin
  var LPackage: TSCModulePackage;
  if FItems.TryGetValue(APackageName.ToLower, LPackage) then
  begin
    LPackage.Pinned := False;
  end;
end;

procedure TSCFormManager.UnloadIdle;
begin
  // 언로드 후보: Count=0 & 미고정. 그 중 LastUsed 최신 FKeepAlive 개는 상주(thrash 방지).
  // FKeepAlive=0(기본) 이면 남기는 개수가 0 이므로 후보 전부가 언로드 대상 — 하위 호환.
  var LIdle := TList<TSCModulePackage>.Create;
  try
    var LNow := GetTickCount64;
    var LWait: UInt64 := 0;   // 아직 유휴 시간이 덜 찬 것 중 가장 빨리 차는 남은 시간
    for var LKey in FItems.Keys.ToArray do
    begin
      var LPkg := FItems[LKey];
      if LPkg.InUse or LPkg.Pinned then
        Continue;
      { 유휴 시간 정책 — 덜 찼으면 이번에는 남기고 타이머로 다시 본다. }
      if (FIdleUnloadMs > 0) and (LNow - LPkg.LastUsed < FIdleUnloadMs) then
      begin
        var LLeft := FIdleUnloadMs - (LNow - LPkg.LastUsed);
        if (LWait = 0) or (LLeft < LWait) then
          LWait := LLeft;
        Continue;
      end;
      LIdle.Add(LPkg);
    end;
    if LWait > 0 then
    begin
      if FIdleTimer = nil then
      begin
        FIdleTimer := TTimer.Create(nil);
        TTimer(FIdleTimer).OnTimer := IdleTimerTick;
      end;
      TTimer(FIdleTimer).Enabled := False;
      TTimer(FIdleTimer).Interval := Cardinal(LWait) + 10;
      TTimer(FIdleTimer).Enabled := True;
    end;

    LIdle.Sort(TComparer<TSCModulePackage>.Construct(
      function(const A, B: TSCModulePackage): Integer
      begin
        Result := -CompareValue(A.LastUsed, B.LastUsed);   // 최신 먼저
      end));

    // 앞 FKeepAlive 개는 남기고 나머지 언로드. 음수 KeepAlive 는 0 으로 클램프(LIdle[-1] 범위오류 방지).
    for var I := System.Math.Max(FKeepAlive, 0) to LIdle.Count - 1 do
    begin
      if Assigned(FOnUnload) then
      begin
        FOnUnload(LIdle[I]);
      end;

      DropGuardsOf(LIdle[I].Handle);
      FItems.Remove(LIdle[I].ModuleName.ToLower);   { doOwnsValues — 패키지 해제(UnloadPackage) }
    end;
  finally
    LIdle.Free;
  end;
end;
{$ENDREGION}

end.
