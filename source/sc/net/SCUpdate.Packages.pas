/// <summary>
///   업무 화면 패키지 관리자 — 화면을 열 때 그 BPL 을 워커에서 최신으로 맞추고, 메인 스레드에서 싣고, 실린 판을 재시작 없이 바꾼다.
/// </summary>
/// <remarks>
///   <para><c>ISCPackageServices</c>(FBAppShell.Api)를 구현한다. 엔진(<c>TSCUpdateEngine</c>)이
///   blob·버전 폴더·<c>current.json</c> 을 맡고, 이 유닛은 그 위에서 정책·순서·되돌리기를 맡는다.</para>
///   <para>열기(<c>EnsureCurrent</c>): 워커가 매니페스트를 묻고(ETag·최소 간격) → 서명 검증 → 그 구성요소의 blob 을 받아 버전 폴더에
///   깐다. 끝나면 메인 스레드에서 싣기 전 검사 → 전환 → 싣기 → 화면 코드가 레지스트리에 올랐는지 확인한다. 실패하면 되돌리고 그
///   판을 격리한다.</para>
///   <para>정책: 설치본이 있고 시간 예산(<c>BudgetMs</c>, 기본 1.5초)을 넘기면 설치본으로 열고, 새 판이 오면 <c>ISCPackageUpdatePrompt</c>
///   로 알린다. 설치본이 없거나 <c>mandatory</c>·<c>minVersion</c> 미달이면 새 판이 올 때까지 기다린다. 서버에 닿지 않으면 설치본으로 연다.</para>
///   <para>실린 패키지 교체(<c>ReplaceLive</c>): 열린 인스턴스가 있으면 <c>slrNeedsClose</c> 로 돌려주고 호스트가 묻는다. 없으면 그것을
///   requires 하는 실린 패키지를 깊은 것부터 내리고, 내리기 계약(<c>ISCPackageUnloadHook</c>)을 밟고, 새 판을 싣고, 내린 것을
///   다시 싣는다.</para>
///   <para>호스트가 꽂는 것: <c>InstanceCounter</c>(모든 호스트의 열린 화면 수), <c>Loader</c>(기본은 <c>LoadPackage</c>),
///   <c>UnloadHook</c>(확장 기여 회수·잔여물 검사), <c>Prompt</c>(닫고 업데이트 묻기·정보 막대).</para>
///   <para>주의: 공개 메서드는 메인 스레드 전용이다. 워커는 엔진의 받기만 하고, 완료는 <c>TThread.Queue</c> 로 메인 스레드에 넘긴다 —
///   콘솔·시험에서는 <c>CheckSynchronize</c> 를 돌려야 완료가 온다.</para>
///   <para>주의: 델파이는 같은 유닛을 품은 패키지를 둘 실을 수 없다 — 실린 패키지는 반드시 내린 뒤 새 판 폴더에서 싣는다.
///   <c>biz-lib</c>·<c>core</c> 는 실행 중에 바꾸지 않고 다음 시작으로 미룬다(생성자가 <c>ApplyPending</c> 을 부른다).</para>
/// </remarks>
unit SCUpdate.Packages;

interface

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  SCShell.Api.Contrib,
  SCShell.Api.Screens,
  SCShell.Api.Packages,
  SCUpdate.Manifest,
  SCUpdate.Engine;
{$ENDREGION}

type
  /// <summary>
  ///   폴더 공급자 — <c>&lt;폴더&gt;\manifest.json</c>(서명 봉투)과 <c>&lt;폴더&gt;\blobs\&lt;sha256&gt;</c>(망분리 반입·파일 공유·시험).
  /// </summary>
  TSCFolderUpdateProvider = class(TInterfacedObject, ISCUpdateProvider)
  strict private
    FDir: string;
  public
    constructor Create(const ADir: string);
    /// <summary>봉투 파일 경로.</summary>
    class function ManifestFile(const ADir: string): string; static;
    /// <summary>blob 폴더 경로.</summary>
    class function BlobDir(const ADir: string): string; static;
    /// <summary>공급자 이름(<c>folder:</c> + 경로).</summary>
    function  Name: string;
    /// <summary>봉투를 읽는다. ETag 는 봉투 바이트의 SHA-256 이다. 폴더나 봉투가 없으면 False(오프라인).</summary>
    function  FetchManifest(const AETag: string; out ANewETag, AManifest: string): Boolean;
    /// <summary><c>blobs\&lt;sha256&gt;</c> 를 복사한다.</summary>
    function  FetchBlob(const ASha256, ADestFile: string): Boolean;
  end;

  /// <summary>HTTP 공급자 — 배포 서버(sc-deploy)의 <c>/v1/manifest</c>·<c>/v1/blobs</c>.</summary>
  TSCHttpUpdateProvider = class(TInterfacedObject, ISCUpdateProvider)
  strict private
    FBaseUrl: string;
    FChannel: string;
    FSite: string;
    FBlobs: ISCBlobSource;
  public
    constructor Create(const ABaseUrl, AChannel, ASite: string);
    /// <summary>공급자 이름(<c>http:</c> + 주소).</summary>
    function  Name: string;
    /// <summary><c>TSCDeployClient.FetchManifest</c>. 304 면 True 와 빈 봉투.</summary>
    function  FetchManifest(const AETag: string; out ANewETag, AManifest: string): Boolean;
    /// <summary><c>TSCHttpBlobSource.Fetch</c>.</summary>
    function  FetchBlob(const ASha256, ADestFile: string): Boolean;
  end;

  /// <summary>
  ///   패키지의 열린 인스턴스 수 — <b>모든 호스트(떠 있는 창 포함)</b>의 화면과, 그 패키지 코드를 쥔 점유를 센다.
  /// </summary>
  /// <remarks>워크스페이스가 구현한다. 그 전에는 <c>SCUpdate.Packages.Forms</c> 의 <c>TSCFormManager</c> 판을 쓴다.</remarks>
  ISCPackageInstanceCounter = interface
    ['{4C8D61A7-0E52-4B0B-9C1D-7A3F2E9B6D11}']
    /// <summary>그 패키지의 열린 인스턴스 수.</summary>
    function  InstanceCount(const APackageId: string): Integer;
  end;

  /// <summary>패키지를 싣고 내리는 쪽. 기본은 <c>TSCRawPackageLoader</c>(<c>LoadPackage</c>·<c>UnloadPackage</c>).</summary>
  ISCPackageLoader = interface
    ['{9F0B3E52-61C4-4A7D-8E25-0B6C1D4A9F37}']
    /// <summary>실려 있는가.</summary>
    function  IsLoaded(const APackageId: string): Boolean;
    /// <summary>실린 모듈. 없으면 0.</summary>
    function  ModuleOf(const APackageId: string): HMODULE;
    /// <summary>그 파일에서 싣는다. 실패면 False(<c>AError</c>).</summary>
    function  Load(const APackageId, AFileName: string; out AError: string): Boolean;
    /// <summary>내린다. 쓰는 중이라 내리지 못하면 False(<c>AError</c>). 실려 있지 않으면 True.</summary>
    function  Unload(const APackageId: string; out AError: string): Boolean;
  end;

  /// <summary>
  ///   내리기 계약의 호스트 몫 — 관리자는 <c>BeforeUnload</c> → 주소 범위 재기 → <c>Unload</c> →
  ///   <c>ScanResidue</c> 순서로 부른다.
  /// </summary>
  ISCPackageUnloadHook = interface
    ['{2B7E4F19-8C3A-4D60-A15E-6F0D2C9B8E43}']
    /// <summary>내리기 직전 — 그 모듈의 확장 <c>Finalize</c>·기여 회수·알림 해제·대기 작업 버림.</summary>
    procedure BeforeUnload(const APackageId: string; AModule: HMODULE);
    /// <summary>
    ///   내린 뒤 — 모든 호스트 창을 뿌리로 <c>SCScanBplResidue</c> 를 돌려 찾은 것을 돌려준다. 하나라도 있으면 관리자는
    ///   그 실행에서 그 패키지를 더 바꾸지 않는다.
    /// </summary>
    function  ScanResidue(const APackageId: string; ABase, ASize: NativeUInt): TArray<string>;
  end;

  /// <summary>사용자 판단이 필요한 교체를 호스트에 알린다 — 메인 스레드에서 불린다.</summary>
  ISCPackageUpdatePrompt = interface
    ['{6E1A9C34-5B2D-4F78-9A0C-3D8E7B1F2A65}']
    /// <summary>
    ///   새 판이 깔렸지만 열린 인스턴스가 있다. 호스트는 [닫고 업데이트] → 닫은 뒤 <c>ReplaceLive</c> /
    ///   [지금 버전으로] → 아무것도 하지 않음 / [나중에] → <c>DeferToRestart</c> 를 고르게 한다.
    /// </summary>
    procedure UpdateNeedsClose(const APackageId, ANewVersion: string; AInstances: Integer);
    /// <summary>
    ///   시간 예산을 넘겨 설치본으로 연 화면의 새 판이 도착했다 — 그 탭에 정보 막대(「다시 열기」)를 띄운다.
    ///   다시 열기는 탭을 닫고 <c>ReplaceLive</c> 를 부른 뒤 같은 자리에 연다.
    /// </summary>
    procedure UpdateArrived(const AScreenCode, APackageId, ANewVersion: string);
  end;

  /// <summary>기본 싣개 — <c>LoadPackage</c>·<c>UnloadPackage</c> 를 바로 부르고 핸들을 기억한다.</summary>
  TSCRawPackageLoader = class(TInterfacedObject, ISCPackageLoader)
  strict private
    FModules: TDictionary<string, HMODULE>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>이 싣개로 실었는가.</summary>
    function  IsLoaded(const APackageId: string): Boolean;
    /// <summary>실린 모듈 핸들.</summary>
    function  ModuleOf(const APackageId: string): HMODULE;
    /// <summary><c>LoadPackage</c>.</summary>
    function  Load(const APackageId, AFileName: string; out AError: string): Boolean;
    /// <summary><c>UnloadPackage</c>.</summary>
    function  Unload(const APackageId: string; out AError: string): Boolean;
  end;

  /// <summary>실린 패키지 교체 결과.</summary>
  TSCLiveResult = (
    /// <summary>바꿀 새 판이 없다.</summary>
    slrNotNeeded,
    /// <summary>내리고 새 판을 실었다.</summary>
    slrReplaced,
    /// <summary>열린 인스턴스가 있다 — 호스트가 묻는다.</summary>
    slrNeedsClose,
    /// <summary>다음 시작으로 미뤘다(<c>biz-lib</c>·<c>core</c>·바쁜 의존 패키지·잔여물).</summary>
    slrPending,
    /// <summary>싣기 전 검사에서 막혔다 — 옛 판이 그대로 실려 있고 새 판은 격리했다.</summary>
    slrRejected,
    /// <summary>새 판을 싣다 실패해 옛 판으로 되돌리고 새 판을 격리했다.</summary>
    slrRolledBack
  );

  /// <summary><c>ReplaceLive</c> 의 보고.</summary>
  TSCLiveReport = record
    /// <summary>결과.</summary>
    Result: TSCLiveResult;
    /// <summary>패키지 ID.</summary>
    PackageId: string;
    /// <summary>바꾸기 전 판.</summary>
    FromVersion: string;
    /// <summary>바꾸려던 판.</summary>
    ToVersion: string;
    /// <summary>열린 인스턴스 수(<c>slrNeedsClose</c>).</summary>
    Instances: Integer;
    /// <summary>실패·보류 사유.</summary>
    Message: string;
    /// <summary>내린 차례(의존 패키지가 먼저).</summary>
    Unloaded: TArray<string>;
    /// <summary>잔여물 검사가 찾은 것.</summary>
    Residue: TArray<string>;
  end;

  /// <summary>작업이 끝난 모양.</summary>
  TSCPackageOutcome = (
    /// <summary>아직 진행 중.</summary>
    spoRunning,
    /// <summary>최신 판으로 열 수 있다.</summary>
    spoLatest,
    /// <summary>설치본으로 열었다(예산 초과·오프라인·새 판 거부).</summary>
    spoInstalled,
    /// <summary>열 수 없다.</summary>
    spoFailed,
    /// <summary>취소했다.</summary>
    spoCancelled
  );

  TSCPackageManager = class;

  /// <summary><c>EnsureCurrent</c>·<c>Prefetch</c> 가 돌려주는 작업.</summary>
  TSCPackageOperation = class(TInterfacedObject, ISCPackageOperation)
  private
    FCode: string;
    FPackageId: string;
    FPolicy: TSCUpdatePolicy;
    FDone: ISCPackageReady;
    FPrefetch: Boolean;
    FProgress: Integer;
    FCancelled: Integer;
    FFinished: Boolean;
    FReported: Boolean;
    FOutcome: TSCPackageOutcome;
    FMessage: string;
    FVersion: string;
    FOffline: Boolean;
    FStaged: Boolean;
    FTarget: TSCUpdateComponent;
    FHasTarget: Boolean;
    FError: string;
    FWorkerDone: TEvent;
    FLive: TSCLiveReport;
    procedure Report(ASucceeded: Boolean; AOutcome: TSCPackageOutcome; const AMessage: string);
  public
    constructor Create(const ACode: string; APolicy: TSCUpdatePolicy; const ADone: ISCPackageReady);
    destructor Destroy; override;
    /// <summary>패키지 ID(카탈로그로 찾기 전이면 빈다).</summary>
    function  PackageId: string;
    /// <summary>받기 진행률(0~100). 모르면 -1.</summary>
    function  Progress: Integer;
    /// <summary>받기·싣기·교체까지 모두 끝났는가.</summary>
    function  Finished: Boolean;
    /// <summary>취소한다. 이미 받은 blob 은 남는다.</summary>
    procedure Cancel;
    /// <summary>취소했는가.</summary>
    function  Cancelled: Boolean;
    /// <summary>화면 코드.</summary>
    property Code: string read FCode;
    /// <summary>끝난 모양.</summary>
    property Outcome: TSCPackageOutcome read FOutcome;
    /// <summary>실패·안내 문구.</summary>
    property Message: string read FMessage;
    /// <summary>열 때 쓴 판.</summary>
    property Version: string read FVersion;
    /// <summary>서버에 닿지 못했다.</summary>
    property Offline: Boolean read FOffline;
    /// <summary><c>ISCPackageReady</c> 를 이미 불렀다(예산 초과로 설치본을 먼저 열었으면 받기는 아직일 수 있다).</summary>
    property Reported: Boolean read FReported;
    /// <summary>완료 때 실린 패키지를 바꿨으면 그 보고.</summary>
    property Live: TSCLiveReport read FLive;
  end;

  /// <summary>
  ///   <c>ISCPackageServices</c> 구현 — 받기는 워커, 싣기·교체는 메인 스레드. 화면 카탈로그(<c>Catalog</c>)도 함께 낸다.
  /// </summary>
  TSCPackageManager = class(TInterfacedObject, ISCPackageServices)
  strict private type
    TLink = class(TInterfacedObject)
    public
      Manager: TSCPackageManager;
    end;
  strict private
    FEngine: TSCUpdateEngine;
    FProvider: ISCUpdateProvider;
    FKeys: TDictionary<string, TBytes>;
    FLink: IInterface;
    FLinkObj: TLink;
    FLock: TObject;
    FManifest: TSCUpdateManifest;
    FETag: string;
    FLastCheck: UInt64;
    FCatalog: ISCScreenCatalog;
    FNotifiers: TSCNotifierList<ISCPackageNotifier>;
    FOps: TList<ISCPackageOperation>;
    FPackageLocks: TObjectDictionary<string, TObject>;
    FLoadedVersions: TDictionary<string, string>;
    FFailed: TDictionary<string, string>;
    FNoLive: TDictionary<string, string>;
    FActive: Integer;
    FIdle: TEvent;
    FLoader: ISCPackageLoader;
    FCounter: ISCPackageInstanceCounter;
    FUnloadHook: ISCPackageUnloadHook;
    FPrompt: ISCPackageUpdatePrompt;
    FRegistry: ISCScreenRegistry;
    FHostApiVersion: Integer;
    FCoreVersion: string;
    FBudgetMs: Integer;
    FCheckIntervalSec: Integer;
    FStartupApplied: TArray<string>;
    FLastError: string;
    procedure LoadCachedManifest;
    procedure SetManifest(const AJson, AEnvelope, AETag: string);
    function  RefreshManifest(AForce: Boolean; out AOffline: Boolean; out AError: string): Boolean;
    function  ManifestFresh: Boolean;
    function  TryComponent(const AId: string; out AComponent: TSCUpdateComponent): Boolean;
    function  ComponentOfCode(const ACode: string; out AComponent: TSCUpdateComponent): Boolean;
    function  PackageLock(const AId: string): TObject;
    function  MustWait(const AComponent: TSCUpdateComponent): Boolean;
    function  BplFile(const AId, AVersion: string): string;
    function  PreLoadCheck(const AId, AVersion: string; out AError: string): Boolean;
    function  LoadAndVerify(const AId: string; out AError: string): Boolean;
    function  EnsureLoaded(const AId: string; out AError: string): Boolean;
    function  UnloadOne(const AId: string; var AReport: TSCLiveReport; out AError: string): Boolean;
    function  LoadedDependents(const AId: string): TArray<string>;
    function  TargetVersion(const AId: string): string;
    function  Instances(const AId: string): Integer;
    procedure Worker(const AOp: TSCPackageOperation);
    procedure StartWorker(const AOp: TSCPackageOperation);
    procedure StartBudget(const AOp: TSCPackageOperation);
    procedure BudgetExpired(const AOp: TSCPackageOperation);
    procedure Complete(const AOp: TSCPackageOperation);
    procedure CompleteInstalled(const AOp: TSCPackageOperation; const AReason: string);
    procedure NotifyFailed(const AId, AMessage: string);
  public
    /// <summary>
    ///   관리자를 만든다. 시작 때 한 번 — 대기 중인 판을 전환하고(<c>StartupApplied</c>), 받아 둔 서명 매니페스트로 카탈로그를 채운다.
    /// </summary>
    /// <param name="ARoot">설치 뿌리(versions·blobs·current.json).</param>
    /// <param name="AProvider">매니페스트·blob 공급자.</param>
    /// <param name="ATrustedKeys">고정 키(키 ID → Ed25519 공개키). 서명이 맞지 않는 매니페스트는 쓰지 않는다.</param>
    constructor Create(const ARoot: string; const AProvider: ISCUpdateProvider; const ATrustedKeys: TDictionary<string, TBytes>);
    destructor Destroy; override;

    /// <summary>
    ///   화면 코드를 내놓는 패키지를 정책대로 맞추고 싣는다. <c>ADone</c> 은 메인 스레드에서 한 번 불린다 — 예산을 넘겨 설치본으로
    ///   열었으면 그때, 아니면 받기·싣기가 끝났을 때.
    /// </summary>
    function  EnsureCurrent(const AScreenCode: string; APolicy: TSCUpdatePolicy;
      const ADone: ISCPackageReady): ISCPackageOperation;
    /// <summary>
    ///   화면들의 패키지를 뒤에서 받아 둔다(싣지 않는다). 실리지 않은 것은 전환까지 하고, 실린 것은 다음 열기에 바꾼다.
    /// </summary>
    function  Prefetch(const AScreenCodes: array of string): TArray<ISCPackageOperation>;
    /// <summary>패키지 상태.</summary>
    function  State(const APackageId: string): TSCPackageState;
    /// <summary>
    ///   패키지가 내놓는 화면 코드 — 매니페스트에 적힌 차례. 매니페스트에 없는 패키지면 빈 배열.
    /// </summary>
    function  ScreensOf(const APackageId: string): TArray<string>;
    /// <summary>설치된(전환된) 판. 없으면 빈 문자열.</summary>
    function  InstalledVersion(const APackageId: string): string;
    /// <summary>실려 있는 판(이 관리자가 실은 것). 없으면 빈 문자열.</summary>
    function  LoadedVersion(const APackageId: string): string;
    /// <summary>지금 공급자.</summary>
    function  Provider: ISCUpdateProvider;
    /// <summary>알림을 구독하고 번호를 돌려준다.</summary>
    function  AddNotifier(const ANotifier: ISCPackageNotifier): Integer;
    /// <summary>그 번호의 구독을 푼다.</summary>
    procedure RemoveNotifier(AIndex: Integer);

    /// <summary>
    ///   깔린 새 판으로 실린 패키지를 바꾼다(메인 스레드). 열린 인스턴스가 있으면 바꾸지 않고 <c>slrNeedsClose</c>.
    ///   호스트는 인스턴스를 닫은 뒤 다시 부른다.
    /// </summary>
    function  ReplaceLive(const APackageId: string): TSCLiveReport;
    /// <summary>깔린 새 판을 다음 시작에 바꾸도록 미룬다([나중에]).</summary>
    procedure DeferToRestart(const APackageId: string);
    /// <summary>
    ///   설치된 판의 BPL 경로 — 네트워크를 쓰지 않는다. <c>TSCFormManager.OnResolvePath</c> 에 꽂는다. 없으면 빈 문자열.
    /// </summary>
    function  ResolveInstalled(const APackageId: string): string;
    /// <summary>서버에 매니페스트를 지금 묻는다(최소 간격 무시). 서버에 닿았으면 True.</summary>
    function  CheckNow(out AError: string): Boolean;
    /// <summary>실린 판 폴더는 남기고 엔진 청소(<c>TSCUpdateEngine.Cleanup</c>)를 돌린다.</summary>
    function  Cleanup: Integer;
    /// <summary>
    ///   화면 카탈로그(코드 → 패키지 ID, 서명 매니페스트 기준). <c>TSCScreenRegistry.Instance.SetCatalog</c> 에 건다.
    /// </summary>
    function  Catalog: ISCScreenCatalog;

    /// <summary>업데이트 엔진.</summary>
    property Engine: TSCUpdateEngine read FEngine;
    /// <summary>싣개. 기본 <c>TSCRawPackageLoader</c>.</summary>
    property Loader: ISCPackageLoader read FLoader write FLoader;
    /// <summary>열린 인스턴스 수를 세는 쪽. nil 이면 실린 것은 모두 0개로 본다.</summary>
    property InstanceCounter: ISCPackageInstanceCounter read FCounter write FCounter;
    /// <summary>내리기 계약의 호스트 몫. nil 이면 바로 내린다.</summary>
    property UnloadHook: ISCPackageUnloadHook read FUnloadHook write FUnloadHook;
    /// <summary>사용자에게 묻는 쪽. nil 이면 묻지 않고 그대로 둔다.</summary>
    property Prompt: ISCPackageUpdatePrompt read FPrompt write FPrompt;
    /// <summary>화면 등록을 확인할 레지스트리. 기본 <c>TSCScreenRegistry.Instance</c>.</summary>
    property Registry: ISCScreenRegistry read FRegistry write FRegistry;
    /// <summary>호스트 API 판 — 매니페스트 <c>api</c> 가 이보다 크면 싣지 않는다. 기본 <c>SC_SHELL_API_VERSION</c>.</summary>
    property HostApiVersion: Integer read FHostApiVersion write FHostApiVersion;
    /// <summary>실행 중인 코어 판 — <c>requiresCore</c> 와 견준다. 비면 엔진의 <c>core</c> 판, 그것도 비면 검사하지 않는다.</summary>
    property CoreVersion: string read FCoreVersion write FCoreVersion;
    /// <summary>설치본으로 먼저 열기까지 기다리는 시간(ms). 기본 1500.</summary>
    property BudgetMs: Integer read FBudgetMs write FBudgetMs;
    /// <summary>매니페스트 재확인 최소 간격(초). 기본 30.</summary>
    property CheckIntervalSec: Integer read FCheckIntervalSec write FCheckIntervalSec;
    /// <summary>시작할 때 전환한 대기 판의 구성요소.</summary>
    property StartupApplied: TArray<string> read FStartupApplied;
    /// <summary>마지막 매니페스트 확인에서 난 문제(로그용).</summary>
    property LastError: string read FLastError;
  end;

/// <summary>PE 파일의 기계 종류가 이 프로세스와 같은가(Win64 ↔ x64, Win32 ↔ x86).</summary>
function SCPackageBitnessMatches(const AFileName: string; out AError: string): Boolean;

resourcestring
  SUpdatePackagesUnknownScreen = '화면 %s 를 내놓는 패키지를 모른다';
  SUpdatePackagesNotInstalled = '%s 가 설치되어 있지 않고 받지도 못했다: %s';
  SUpdatePackagesNeedsUpdate = '%s 는 새 판(%s)으로 바꾼 뒤에만 열 수 있다: %s';
  SUpdatePackagesCancelled = '취소했다';
  SUpdatePackagesNoBpl = '%s %s: BPL 파일이 없다';
  SUpdatePackagesBitness = '%s: 이 프로세스와 비트가 다른 실행 파일이다';
  SUpdatePackagesNotPe = '%s: 실행 파일 형식이 아니다';
  SUpdatePackagesRequires = '%s %s: 요구하는 구성요소 %s 가 설치되어 있지 않다';
  SUpdatePackagesCore = '%s %s: 코어 %s 용인데 지금 코어는 %s 다';
  SUpdatePackagesBuild = '%s %s: 지금 실린 라이브러리와 다른 빌드로 지었다(%s) — 이 라이브러리로 다시 지어 게시해야 한다';
  SUpdatePackagesApi = '%s %s: 셸 API %d 를 요구하는데 호스트는 %d 다';
  SUpdatePackagesUnsigned = '%s %s: 서명 매니페스트로 받은 판이 아니다';
  SUpdatePackagesNotRegistered = '%s %s: 실었지만 화면 %s 가 등록되지 않았다';
  SUpdatePackagesLoadFailed = '%s %s: 싣기 실패 — %s';
  SUpdatePackagesUnloadFailed = '%s: 내리지 못했다 — %s';
  SUpdatePackagesResidue = '%s: 내린 뒤 잔여물이 남았다 — 이 실행에서는 더 바꾸지 않는다';
  SUpdatePackagesSignature = '매니페스트 서명 검증 실패: %s';
  SUpdatePackagesOffline = '서버에 닿지 못해 설치본으로 연다';
  SUpdatePackagesBusyDependent = '%s 를 쓰는 %s 가 열려 있어 다음 시작에 바꾼다';
  SUpdatePackagesStartupOnly = '%s 는 %s 라 다음 시작에 바꾼다';
  SUpdatePackagesQuarantined = '%s %s 는 격리한 판이다';
  SUpdatePackagesInUse = '%s 는 열린 화면이 %d 개 있다';

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.Hash,
  Winapi.PsAPI,
  SCShell.Api,
  SCUpdate.Http,
  SCBinaryStamp,
  SCLang;
{$ENDREGION}

const
  ENVELOPE_FILE = 'manifest.envelope.json';
  ETAG_FILE = 'manifest.etag';

function SCPackageBitnessMatches(const AFileName: string; out AError: string): Boolean;
const
  {$IFDEF WIN64}
  EXPECTED_MACHINE = $8664;
  {$ELSE}
  EXPECTED_MACHINE = $014C;
  {$ENDIF}
var
  LBuf: TBytes;
begin
  AError := '';
  try
    var LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(LBuf, 4096);
      SetLength(LBuf, LStream.Read(LBuf[0], Length(LBuf)));
    finally
      LStream.Free;
    end;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Exit(False);
    end;
  end;
  if (Length(LBuf) < $40) or (LBuf[0] <> Ord('M')) or (LBuf[1] <> Ord('Z')) then
  begin
    AError := Format(SRes(@SUpdatePackagesNotPe), [ExtractFileName(AFileName)]);
    Exit(False);
  end;
  var LPe := PInteger(@LBuf[$3C])^;
  if (LPe < 0) or (LPe + 6 > Length(LBuf)) or (LBuf[LPe] <> Ord('P')) or (LBuf[LPe + 1] <> Ord('E')) or
     (LBuf[LPe + 2] <> 0) or (LBuf[LPe + 3] <> 0) then
  begin
    AError := Format(SRes(@SUpdatePackagesNotPe), [ExtractFileName(AFileName)]);
    Exit(False);
  end;
  Result := PWord(@LBuf[LPe + 4])^ = EXPECTED_MACHINE;
  if not Result then
    AError := Format(SRes(@SUpdatePackagesBitness), [ExtractFileName(AFileName)]);
end;

{$REGION 'providers'}

constructor TSCFolderUpdateProvider.Create(const ADir: string);
begin
  inherited Create;
  FDir := ADir;
end;

class function TSCFolderUpdateProvider.ManifestFile(const ADir: string): string;
begin
  Result := TPath.Combine(ADir, 'manifest.json');
end;

class function TSCFolderUpdateProvider.BlobDir(const ADir: string): string;
begin
  Result := TPath.Combine(ADir, 'blobs');
end;

function TSCFolderUpdateProvider.Name: string;
begin
  Result := 'folder:' + FDir;
end;

function TSCFolderUpdateProvider.FetchManifest(const AETag: string; out ANewETag, AManifest: string): Boolean;
begin
  ANewETag := '';
  AManifest := '';
  var LFile := ManifestFile(FDir);
  if not TFile.Exists(LFile) then
    Exit(False);
  var LBytes := TFile.ReadAllBytes(LFile);
  { 메모장 등이 붙이는 BOM 은 봉투가 아니다 — 떼고 읽는다. }
  var LSkip := 0;
  if (Length(LBytes) >= 3) and (LBytes[0] = $EF) and (LBytes[1] = $BB) and (LBytes[2] = $BF) then
    LSkip := 3;
  var LText := TEncoding.UTF8.GetString(LBytes, LSkip, Length(LBytes) - LSkip);
  ANewETag := '"' + THashSHA2.GetHashString(LText, THashSHA2.TSHA2Version.SHA256).ToLower + '"';
  if ANewETag <> AETag then
    AManifest := LText;
  Result := True;
end;

function TSCFolderUpdateProvider.FetchBlob(const ASha256, ADestFile: string): Boolean;
begin
  var LSrc := TPath.Combine(BlobDir(FDir), ASha256.ToLower);
  Result := TFile.Exists(LSrc);
  if Result then
    TFile.Copy(LSrc, ADestFile, True);
end;

constructor TSCHttpUpdateProvider.Create(const ABaseUrl, AChannel, ASite: string);
begin
  inherited Create;
  FBaseUrl := ABaseUrl;
  FChannel := AChannel;
  FSite := ASite;
  FBlobs := TSCHttpBlobSource.Create(ABaseUrl);
end;

function TSCHttpUpdateProvider.Name: string;
begin
  Result := 'http:' + FBaseUrl;
end;

function TSCHttpUpdateProvider.FetchManifest(const AETag: string; out ANewETag, AManifest: string): Boolean;
var
  LErr: string;
begin
  ANewETag := AETag;
  AManifest := '';
  case TSCDeployClient.FetchManifest(FBaseUrl, FChannel, FSite, ANewETag, AManifest, LErr) of
    mfChanged, mfNotModified:
      Result := True;
  else
    Result := False;
  end;
end;

function TSCHttpUpdateProvider.FetchBlob(const ASha256, ADestFile: string): Boolean;
var
  LErr: string;
begin
  Result := FBlobs.Fetch(ASha256, ADestFile, LErr);
end;

type
  { 엔진의 blob 공급원 자리에 공급자를 꽂는다. }
  TProviderBlobSource = class(TInterfacedObject, ISCBlobSource)
  strict private
    FProvider: ISCUpdateProvider;
  public
    constructor Create(const AProvider: ISCUpdateProvider);
    function Fetch(const ASha256: string; const ADestFile: string; out AError: string): Boolean;
  end;

  { 서명 매니페스트를 기준으로 한 화면 카탈로그 — 메인 스레드에서 읽고, 워커가 매니페스트를 바꾸면 통째로 바꾼다. }
  TManifestCatalog = class(TInterfacedObject, ISCScreenCatalog)
  strict private
    FLock: TObject;
    FMap: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Update(const AManifest: TSCUpdateManifest);
    function  PackageOf(const ACode: string; out APackageId: string): Boolean;
  end;

constructor TProviderBlobSource.Create(const AProvider: ISCUpdateProvider);
begin
  inherited Create;
  FProvider := AProvider;
end;

function TProviderBlobSource.Fetch(const ASha256, ADestFile: string; out AError: string): Boolean;
begin
  AError := '';
  try
    Result := FProvider.FetchBlob(ASha256, ADestFile);
  except
    on E: Exception do
    begin
      AError := E.Message;
      Exit(False);
    end;
  end;
  if not Result then
    AError := FProvider.Name + ': ' + ASha256;
end;

constructor TManifestCatalog.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FMap := TDictionary<string, string>.Create;
end;

destructor TManifestCatalog.Destroy;
begin
  FMap.Free;
  FLock.Free;
  inherited;
end;

procedure TManifestCatalog.Update(const AManifest: TSCUpdateManifest);
begin
  TMonitor.Enter(FLock);
  try
    FMap.Clear;
    if AManifest = nil then
      Exit;
    for var C in AManifest.Components do
      for var S in C.Screens do
        FMap.AddOrSetValue(S.Code, C.Id);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TManifestCatalog.PackageOf(const ACode: string; out APackageId: string): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FMap.TryGetValue(SCUpdateNormCode(ACode), APackageId);
  finally
    TMonitor.Exit(FLock);
  end;
end;

{$ENDREGION}

{$REGION 'TSCRawPackageLoader'}

constructor TSCRawPackageLoader.Create;
begin
  inherited Create;
  FModules := TDictionary<string, HMODULE>.Create;
end;

destructor TSCRawPackageLoader.Destroy;
begin
  FModules.Free;
  inherited;
end;

function TSCRawPackageLoader.IsLoaded(const APackageId: string): Boolean;
begin
  Result := FModules.ContainsKey(APackageId.ToLower);
end;

function TSCRawPackageLoader.ModuleOf(const APackageId: string): HMODULE;
begin
  if not FModules.TryGetValue(APackageId.ToLower, Result) then
    Result := 0;
end;

function TSCRawPackageLoader.Load(const APackageId, AFileName: string; out AError: string): Boolean;
begin
  AError := '';
  if IsLoaded(APackageId) then
    Exit(True);
  try
    FModules.Add(APackageId.ToLower, LoadPackage(AFileName));
    Result := True;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

function TSCRawPackageLoader.Unload(const APackageId: string; out AError: string): Boolean;
var
  LModule: HMODULE;
begin
  AError := '';
  if not FModules.TryGetValue(APackageId.ToLower, LModule) then
    Exit(True);
  FModules.Remove(APackageId.ToLower);
  try
    UnloadPackage(LModule);
    Result := True;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCPackageOperation'}

constructor TSCPackageOperation.Create(const ACode: string; APolicy: TSCUpdatePolicy; const ADone: ISCPackageReady);
begin
  inherited Create;
  FCode := SCUpdateNormCode(ACode);
  FPolicy := APolicy;
  FDone := ADone;
  FProgress := -1;
  FWorkerDone := TEvent.Create(nil, True, False, '');
end;

destructor TSCPackageOperation.Destroy;
begin
  FWorkerDone.Free;
  inherited;
end;

function TSCPackageOperation.PackageId: string;
begin
  Result := FPackageId;
end;

function TSCPackageOperation.Progress: Integer;
begin
  Result := TInterlocked.CompareExchange(FProgress, 0, 0);
end;

function TSCPackageOperation.Finished: Boolean;
begin
  Result := FFinished;
end;

procedure TSCPackageOperation.Cancel;
begin
  TInterlocked.Exchange(FCancelled, 1);
end;

function TSCPackageOperation.Cancelled: Boolean;
begin
  Result := TInterlocked.CompareExchange(FCancelled, 0, 0) <> 0;
end;

procedure TSCPackageOperation.Report(ASucceeded: Boolean; AOutcome: TSCPackageOutcome; const AMessage: string);
begin
  if FReported then
    Exit;
  FReported := True;
  FOutcome := AOutcome;
  FMessage := AMessage;
  if FDone <> nil then
  begin
    var LDone := FDone;
    FDone := nil;
    LDone.PackageReady(Self, ASucceeded, AMessage);
  end;
end;

{$ENDREGION}

{$REGION 'TSCPackageManager'}

constructor TSCPackageManager.Create(const ARoot: string; const AProvider: ISCUpdateProvider;
  const ATrustedKeys: TDictionary<string, TBytes>);
begin
  inherited Create;
  FProvider := AProvider;
  FKeys := TDictionary<string, TBytes>.Create;
  if ATrustedKeys <> nil then
    for var P in ATrustedKeys do
      FKeys.Add(P.Key, P.Value);
  FEngine := TSCUpdateEngine.Create(ARoot, TProviderBlobSource.Create(AProvider));
  FLinkObj := TLink.Create;
  FLinkObj.Manager := Self;
  FLink := FLinkObj;
  FLock := TObject.Create;
  FCatalog := TManifestCatalog.Create;
  FNotifiers := TSCNotifierList<ISCPackageNotifier>.Create;
  FOps := TList<ISCPackageOperation>.Create;
  FPackageLocks := TObjectDictionary<string, TObject>.Create([doOwnsValues]);
  FLoadedVersions := TDictionary<string, string>.Create;
  FFailed := TDictionary<string, string>.Create;
  FNoLive := TDictionary<string, string>.Create;
  FIdle := TEvent.Create(nil, True, True, '');
  FLoader := TSCRawPackageLoader.Create;
  FRegistry := TSCScreenRegistry.Instance;
  FHostApiVersion := SC_SHELL_API_VERSION;
  FBudgetMs := 1500;
  FCheckIntervalSec := 30;
  FStartupApplied := FEngine.ApplyPending;
  LoadCachedManifest;
end;

destructor TSCPackageManager.Destroy;
begin
  { 워커가 엔진을 쓰는 동안 풀지 않는다 — 취소를 걸고 끝날 때까지 기다린다. 큐에 남은 완료는 링크가 끊겨 아무것도 하지 않는다. }
  if FOps <> nil then
    for var LOp in FOps do
      LOp.Cancel;
  if FIdle <> nil then
    FIdle.WaitFor(30000);
  if FLinkObj <> nil then
    FLinkObj.Manager := nil;
  FLink := nil;
  if FNotifiers <> nil then
    FNotifiers.DestroyAll;
  FIdle.Free;
  FNoLive.Free;
  FFailed.Free;
  FLoadedVersions.Free;
  FPackageLocks.Free;
  FOps.Free;
  FNotifiers.Free;
  FManifest.Free;
  FEngine.Free;
  FKeys.Free;
  FLock.Free;
  inherited;
end;

function TSCPackageManager.Catalog: ISCScreenCatalog;
begin
  Result := FCatalog;
end;

function TSCPackageManager.Provider: ISCUpdateProvider;
begin
  Result := FProvider;
end;

function TSCPackageManager.AddNotifier(const ANotifier: ISCPackageNotifier): Integer;
begin
  Result := FNotifiers.Add(ANotifier);
end;

procedure TSCPackageManager.RemoveNotifier(AIndex: Integer);
begin
  FNotifiers.Remove(AIndex);
end;

procedure TSCPackageManager.NotifyFailed(const AId, AMessage: string);
begin
  FFailed.AddOrSetValue(AId.ToLower, AMessage);
  FNotifiers.Notify(
    procedure(const N: ISCPackageNotifier)
    begin
      N.PackageFailed(AId, AMessage);
    end);
end;

procedure TSCPackageManager.SetManifest(const AJson, AEnvelope, AETag: string);
begin
  var M := TSCUpdateManifest.Parse(AJson);
  TMonitor.Enter(FLock);
  try
    FManifest.Free;
    FManifest := M;
    FETag := AETag;
    TManifestCatalog(FCatalog as TObject).Update(M);
    { 받아 둔 봉투는 오프라인 시작용 사본이다 — 쓰지 못해도 이번 확인은 그대로 쓴다. }
    if AEnvelope <> '' then
    try
      TFile.WriteAllText(TPath.Combine(FEngine.Root, ENVELOPE_FILE), AEnvelope, TEncoding.UTF8);
      TFile.WriteAllText(TPath.Combine(FEngine.Root, ETAG_FILE), AETag, TEncoding.UTF8);
    except
      on E: EInOutError do
        FLastError := E.Message;
      on E: EOSError do
        FLastError := E.Message;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TSCPackageManager.LoadCachedManifest;
var
  LJson, LErr: string;
begin
  { 받아 둔 봉투도 다시 검증한다 — 디스크의 파일은 믿지 않는다. 그래야 오프라인 시작에도 카탈로그가 있다. }
  var LFile := TPath.Combine(FEngine.Root, ENVELOPE_FILE);
  if not TFile.Exists(LFile) then
    Exit;
  var LEnv := TFile.ReadAllText(LFile, TEncoding.UTF8);
  if not TSCManifestSigner.Verify(LEnv, FKeys, LJson, LErr) then
    Exit;
  var LTag := '';
  if TFile.Exists(TPath.Combine(FEngine.Root, ETAG_FILE)) then
    LTag := TFile.ReadAllText(TPath.Combine(FEngine.Root, ETAG_FILE), TEncoding.UTF8).Trim;
  try
    SetManifest(LJson, '', LTag);
  except
    on EUpdateManifestError do;
  end;
end;

function TSCPackageManager.RefreshManifest(AForce: Boolean; out AOffline: Boolean; out AError: string): Boolean;
var
  LTag, LEnv, LJson: string;
begin
  { 워커에서 불린다. 간격 안이면 받아 둔 것을 쓴다. 서버가 바뀌지 않았다고 하면(304) 그대로. }
  AOffline := False;
  AError := '';
  TMonitor.Enter(FLock);
  try
    var LNow := TThread.GetTickCount64;
    if not AForce and (FLastCheck <> 0) and (LNow - FLastCheck < UInt64(FCheckIntervalSec) * 1000) and
       (FManifest <> nil) then
      Exit(True);
    FLastCheck := LNow;
    LTag := FETag;
    if FManifest = nil then
      LTag := '';
  finally
    TMonitor.Exit(FLock);
  end;

  var LNewTag: string;
  try
    Result := FProvider.FetchManifest(LTag, LNewTag, LEnv);
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
  if not Result then
  begin
    AOffline := True;
    Exit;
  end;
  if LEnv = '' then
    Exit(True);
  if not TSCManifestSigner.Verify(LEnv, FKeys, LJson, AError) then
  begin
    AError := Format(SRes(@SUpdatePackagesSignature), [AError]);
    Exit(False);
  end;
  try
    SetManifest(LJson, LEnv, LNewTag);
  except
    on E: EUpdateManifestError do
    begin
      AError := E.Message;
      Exit(False);
    end;
  end;
  Result := True;
end;

function TSCPackageManager.ManifestFresh: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := (FManifest <> nil) and (FLastCheck <> 0) and
      (TThread.GetTickCount64 - FLastCheck < UInt64(FCheckIntervalSec) * 1000);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCPackageManager.CheckNow(out AError: string): Boolean;
var
  LOffline: Boolean;
begin
  Result := RefreshManifest(True, LOffline, AError) and not LOffline;
  FLastError := AError;
end;

function TSCPackageManager.TryComponent(const AId: string; out AComponent: TSCUpdateComponent): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := (FManifest <> nil) and FManifest.TryFind(AId, AComponent);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCPackageManager.ComponentOfCode(const ACode: string; out AComponent: TSCUpdateComponent): Boolean;
var
  LId: string;
begin
  Result := FCatalog.PackageOf(ACode, LId) and TryComponent(LId, AComponent);
end;

function TSCPackageManager.PackageLock(const AId: string): TObject;
begin
  TMonitor.Enter(FLock);
  try
    if not FPackageLocks.TryGetValue(AId.ToLower, Result) then
    begin
      Result := TObject.Create;
      FPackageLocks.Add(AId.ToLower, Result);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCPackageManager.InstalledVersion(const APackageId: string): string;
begin
  Result := FEngine.CurrentVersion(APackageId);
end;

function TSCPackageManager.LoadedVersion(const APackageId: string): string;
begin
  if not FLoader.IsLoaded(APackageId) then
    Exit('');
  if not FLoadedVersions.TryGetValue(APackageId.ToLower, Result) then
    Result := FEngine.CurrentVersion(APackageId);
end;

function TSCPackageManager.MustWait(const AComponent: TSCUpdateComponent): Boolean;
begin
  var LInstalled := FEngine.CurrentVersion(AComponent.Id);
  if LInstalled = '' then
    Exit(True);
  if FEngine.IsQuarantined(AComponent.Id, AComponent.Version) then
    Exit(False);
  if AComponent.Mandatory and not SameText(LInstalled, AComponent.Version) then
    Exit(True);
  Result := (AComponent.MinVersion <> '') and (SCCompareVersions(LInstalled, AComponent.MinVersion) < 0);
end;

function TSCPackageManager.ScreensOf(const APackageId: string): TArray<string>;
var
  LComponent: TSCUpdateComponent;
begin
  Result := nil;
  if not TryComponent(APackageId, LComponent) then
  begin
    Exit;
  end;

  for var LScreen in LComponent.Screens do
  begin
    Result := Result + [LScreen.Code];
  end;
end;

function TSCPackageManager.State(const APackageId: string): TSCPackageState;
var
  C: TSCUpdateComponent;
begin
  var LKnown := TryComponent(APackageId, C);
  for var LOp in FOps do
    if SameText(LOp.PackageId, APackageId) and not LOp.Finished then
      Exit(spsUpdating);
  if LKnown and FEngine.IsQuarantined(APackageId, C.Version) then
    Exit(spsQuarantined);
  if FEngine.PendingVersion(APackageId) <> '' then
    Exit(spsPending);
  if FFailed.ContainsKey(APackageId.ToLower) then
    Exit(spsFailed);
  if FLoader.IsLoaded(APackageId) then
    Exit(spsLoaded);
  if FEngine.CurrentVersion(APackageId) <> '' then
    Exit(spsInstalled);
  if LKnown then
    Result := spsNotInstalled
  else
    Result := spsUnknown;
end;

function TSCPackageManager.ResolveInstalled(const APackageId: string): string;
begin
  Result := BplFile(APackageId, FEngine.CurrentVersion(APackageId));
  if (Result <> '') and not TFile.Exists(Result) then
    Result := '';
end;

function TSCPackageManager.BplFile(const AId, AVersion: string): string;
var
  C: TSCUpdateComponent;
begin
  if AVersion = '' then
    Exit('');
  var LDir := FEngine.VersionDir(AId, AVersion);
  Result := TPath.Combine(LDir, AId + '.bpl');
  if TFile.Exists(Result) then
    Exit;
  { 이름이 구성요소 ID 와 다른 BPL 이면 매니페스트 항목의 첫 .bpl 을 쓴다. }
  if FEngine.TryGetStaged(AId, AVersion, C) then
    for var F in C.Files do
      if SameText(ExtractFileExt(F.Path), '.bpl') then
        Exit(TPath.Combine(LDir, F.Path.Replace('/', PathDelim)));
end;

function TSCPackageManager.Instances(const AId: string): Integer;
begin
  if (FCounter = nil) or not FLoader.IsLoaded(AId) then
    Exit(0);
  Result := FCounter.InstanceCount(AId);
end;

function TSCPackageManager.PreLoadCheck(const AId, AVersion: string; out AError: string): Boolean;
var
  C: TSCUpdateComponent;
begin
  AError := '';
  var LFile := BplFile(AId, AVersion);
  if (LFile = '') or not TFile.Exists(LFile) then
  begin
    AError := Format(SRes(@SUpdatePackagesNoBpl), [AId, AVersion]);
    Exit(False);
  end;
  if not SCPackageBitnessMatches(LFile, AError) then
    Exit(False);
  { 서명 매니페스트로 깐 판만 항목 파일이 있다 — 손으로 넣은 폴더는 싣지 않는다(개발자 우회 제외). }
  if not FEngine.TryGetStaged(AId, AVersion, C) then
  begin
    if SCUpdateDeveloperMode then
      Exit(True);
    AError := Format(SRes(@SUpdatePackagesUnsigned), [AId, AVersion]);
    Exit(False);
  end;
  if (C.Api > 0) and (C.Api > FHostApiVersion) then
  begin
    AError := Format(SRes(@SUpdatePackagesApi), [AId, AVersion, C.Api, FHostApiVersion]);
    Exit(False);
  end;
  var LCore := FCoreVersion;
  if LCore = '' then
    LCore := FEngine.CurrentVersion(SC_KIND_CORE);
  if (C.RequiresCore <> '') and (LCore <> '') and not SameText(C.RequiresCore, LCore) then
  begin
    AError := Format(SRes(@SUpdatePackagesCore), [AId, AVersion, C.RequiresCore, LCore]);
    Exit(False);
  end;
  { 주의: 다른 라이브러리 빌드로 지은 BPL 은 싣지 않는다 — 클래스 배치가 엇갈려 실행 중에 AV 가 난다(SCBinaryStamp).
    빌드가 interfaceHash 에 라이브러리 BPL 지문을 적어 둔다. 적지 않은 옛 판은 보지 않는다. }
  var LMismatch: string;
  if not SCBinaryStampCheck(C.InterfaceHash, LMismatch) then
  begin
    AError := Format(SRes(@SUpdatePackagesBuild), [AId, AVersion, LMismatch]);
    Exit(False);
  end;
  for var R in C.Requires do
    if not FLoader.IsLoaded(R) and (FEngine.CurrentVersion(R) = '') then
    begin
      AError := Format(SRes(@SUpdatePackagesRequires), [AId, AVersion, R]);
      Exit(False);
    end;
  Result := True;
end;

function TSCPackageManager.LoadAndVerify(const AId: string; out AError: string): Boolean;
var
  C, RC: TSCUpdateComponent;
begin
  var LVer := FEngine.CurrentVersion(AId);
  var LHasMeta := FEngine.TryGetStaged(AId, LVer, C);
  { 함께 받아 두기만 한 요구 구성요소는 처음 설치이므로 여기서 전환한다. }
  if LHasMeta then
    for var R in C.Requires do
      if (FEngine.CurrentVersion(R) = '') and TryComponent(R, RC) and FEngine.IsStaged(R, RC.Version) then
        FEngine.ApplyLive(R, RC.Version);
  if not PreLoadCheck(AId, LVer, AError) then
    Exit(False);
  { 요구하는 구성요소를 먼저 싣는다 — 의존 BPL 은 실린 모듈 이름으로 묶이므로 차례가 곧 위상 순서다. }
  if LHasMeta then
    for var R in C.Requires do
      if not FLoader.IsLoaded(R) and not EnsureLoaded(R, AError) then
        Exit(False);

  var LErr: string;
  if not FLoader.Load(AId, BplFile(AId, LVer), LErr) then
  begin
    AError := Format(SRes(@SUpdatePackagesLoadFailed), [AId, LVer, LErr]);
    Exit(False);
  end;
  FLoadedVersions.AddOrSetValue(AId.ToLower, LVer);

  if LHasMeta and (FRegistry <> nil) then
  begin
    var LModule := FLoader.ModuleOf(AId);
    for var S in C.Screens do
    begin
      if S.Web <> '' then
        Continue;
      var LSrc := FRegistry.Resolve(S.Code);
      if (LSrc.Kind <> sskNative) or ((LModule <> 0) and (LSrc.Module <> 0) and (LSrc.Module <> LModule)) then
      begin
        AError := Format(SRes(@SUpdatePackagesNotRegistered), [AId, LVer, S.Code]);
        FLoader.Unload(AId, LErr);
        FLoadedVersions.Remove(AId.ToLower);
        Exit(False);
      end;
    end;
  end;
  FFailed.Remove(AId.ToLower);
  FNotifiers.Notify(
    procedure(const N: ISCPackageNotifier)
    begin
      N.PackageLoaded(AId);
    end);
  Result := True;
end;

function TSCPackageManager.EnsureLoaded(const AId: string; out AError: string): Boolean;
begin
  AError := '';
  if FLoader.IsLoaded(AId) then
    Exit(True);
  Result := LoadAndVerify(AId, AError);
  if Result then
    Exit;
  { 지금 판이 실리지 않으면 되돌려 앞 판을 싣고, 실패한 판은 격리한다. }
  var LBad := FEngine.CurrentVersion(AId);
  if FEngine.Rollback(AId) then
  begin
    FEngine.Quarantine(AId, LBad);
    var LErr2: string;
    if LoadAndVerify(AId, LErr2) then
    begin
      NotifyFailed(AId, AError);
      Exit(True);
    end;
  end;
  NotifyFailed(AId, AError);
end;

function TSCPackageManager.LoadedDependents(const AId: string): TArray<string>;
var
  C: TSCUpdateComponent;
  LOrder: TList<string>;
  LSeen: TList<string>;

  procedure Visit(const AParent: string);
  begin
    for var LPair in FLoadedVersions do
    begin
      var LDep := LPair.Key;
      if not FLoader.IsLoaded(LDep) or LSeen.Contains(LDep) or SameText(LDep, AId) then
        Continue;
      if not FEngine.TryGetStaged(LDep, LPair.Value, C) then
        Continue;
      for var R in C.Requires do
        if SameText(R, AParent) then
        begin
          LSeen.Add(LDep);
          Visit(LDep);   // 더 깊은 의존이 먼저 — 내리는 차례
          if not LOrder.Contains(LDep) then
            LOrder.Add(LDep);
          Break;
        end;
    end;
  end;

begin
  LOrder := TList<string>.Create;
  LSeen := TList<string>.Create;
  try
    Visit(AId);
    Result := LOrder.ToArray;
  finally
    LSeen.Free;
    LOrder.Free;
  end;
end;

function TSCPackageManager.TargetVersion(const AId: string): string;
var
  C: TSCUpdateComponent;
begin
  Result := '';
  var LCur := FEngine.CurrentVersion(AId);
  var LLoaded := LoadedVersion(AId);
  if LLoaded = '' then
    LLoaded := LCur;
  if TryComponent(AId, C) and FEngine.IsStaged(AId, C.Version) and not SameText(C.Version, LLoaded) and
     not FEngine.IsQuarantined(AId, C.Version) then
    Exit(C.Version);
  var LPend := FEngine.PendingVersion(AId);
  if (LPend <> '') and FEngine.IsStaged(AId, LPend) and not SameText(LPend, LLoaded) then
    Exit(LPend);
  { 전환은 됐는데 실린 판이 옛것이면 그 전환된 판이 목표다. }
  if (LCur <> '') and not SameText(LCur, LLoaded) then
    Result := LCur;
end;

function TSCPackageManager.UnloadOne(const AId: string; var AReport: TSCLiveReport; out AError: string): Boolean;
var
  LBase, LSize: NativeUInt;
  LInfo: TModuleInfo;
begin
  AError := '';
  var LModule := FLoader.ModuleOf(AId);
  if FUnloadHook <> nil then
    FUnloadHook.BeforeUnload(AId, LModule);
  LBase := 0;
  LSize := 0;
  if (LModule <> 0) and GetModuleInformation(GetCurrentProcess, LModule, @LInfo, SizeOf(LInfo)) then
  begin
    LBase := NativeUInt(LInfo.lpBaseOfDll);
    LSize := LInfo.SizeOfImage;
  end;
  var LErr: string;
  if not FLoader.Unload(AId, LErr) then
  begin
    AError := Format(SRes(@SUpdatePackagesUnloadFailed), [AId, LErr]);
    Exit(False);
  end;
  FLoadedVersions.Remove(AId.ToLower);
  AReport.Unloaded := AReport.Unloaded + [AId];
  FNotifiers.Notify(
    procedure(const N: ISCPackageNotifier)
    begin
      N.PackageUnloaded(AId);
    end);
  if (FUnloadHook <> nil) and (LSize > 0) then
  begin
    var LFound := FUnloadHook.ScanResidue(AId, LBase, LSize);
    if Length(LFound) > 0 then
    begin
      AReport.Residue := AReport.Residue + LFound;
      FNoLive.AddOrSetValue(AId.ToLower, LFound[0]);
    end;
  end;
  Result := True;
end;

function TSCPackageManager.ReplaceLive(const APackageId: string): TSCLiveReport;
var
  C: TSCUpdateComponent;
  LErr: string;
  LTarget: string;
begin
  Result := Default(TSCLiveReport);
  Result.PackageId := APackageId;
  Result.FromVersion := LoadedVersion(APackageId);
  if Result.FromVersion = '' then
    Result.FromVersion := FEngine.CurrentVersion(APackageId);
  LTarget := TargetVersion(APackageId);
  Result.ToVersion := LTarget;
  if LTarget = '' then
    Exit;   // slrNotNeeded

  { 실려 있지 않으면 전환만 한다 — 다음 열기가 새 판을 싣는다. }
  if not FLoader.IsLoaded(APackageId) then
  begin
    if FEngine.TryGetStaged(APackageId, LTarget, C) and not C.IsLiveReplaceable and
       (FEngine.CurrentVersion(APackageId) <> '') then
    begin
      FEngine.MarkPending(APackageId, LTarget);
      Result.Result := slrPending;
      Result.Message := Format(SRes(@SUpdatePackagesStartupOnly), [APackageId, C.Kind]);
      Exit;
    end;
    FEngine.ApplyLive(APackageId, LTarget);
    Result.Result := slrReplaced;
    Exit;
  end;

  if FEngine.TryGetStaged(APackageId, LTarget, C) and not C.IsLiveReplaceable then
  begin
    FEngine.MarkPending(APackageId, LTarget);
    Result.Result := slrPending;
    Result.Message := Format(SRes(@SUpdatePackagesStartupOnly), [APackageId, C.Kind]);
    Exit;
  end;
  if FNoLive.ContainsKey(APackageId.ToLower) then
  begin
    FEngine.MarkPending(APackageId, LTarget);
    Result.Result := slrPending;
    Result.Message := Format(SRes(@SUpdatePackagesResidue), [APackageId]);
    Exit;
  end;

  Result.Instances := Instances(APackageId);
  if Result.Instances > 0 then
  begin
    Result.Result := slrNeedsClose;
    Result.Message := Format(SRes(@SUpdatePackagesInUse), [APackageId, Result.Instances]);
    Exit;
  end;

  var LDeps := LoadedDependents(APackageId);
  for var D in LDeps do
    if Instances(D) > 0 then
    begin
      FEngine.MarkPending(APackageId, LTarget);
      Result.Result := slrPending;
      Result.Message := Format(SRes(@SUpdatePackagesBusyDependent), [APackageId, D]);
      Exit;
    end;

  if not PreLoadCheck(APackageId, LTarget, LErr) then
  begin
    FEngine.Quarantine(APackageId, LTarget);
    Result.Result := slrRejected;
    Result.Message := LErr;
    NotifyFailed(APackageId, LErr);
    Exit;
  end;

  FNotifiers.Notify(
    procedure(const N: ISCPackageNotifier)
    begin
      N.BeforeUpdate(APackageId);
    end);

  { 의존 패키지(깊은 것부터) → 자신 순서로 내린다. }
  var LReloads: TArray<string> := nil;
  for var D in LDeps do
  begin
    if not UnloadOne(D, Result, LErr) then
    begin
      Result.Result := slrPending;
      Result.Message := LErr;
      FEngine.MarkPending(APackageId, LTarget);
      for var I := High(LReloads) downto 0 do
        EnsureLoaded(LReloads[I], LErr);
      Exit;
    end;
    LReloads := LReloads + [D];
  end;
  if not UnloadOne(APackageId, Result, LErr) then
  begin
    Result.Result := slrPending;
    Result.Message := LErr;
    FEngine.MarkPending(APackageId, LTarget);
    for var I := High(LReloads) downto 0 do
      EnsureLoaded(LReloads[I], LErr);
    Exit;
  end;

  if Length(Result.Residue) > 0 then
  begin
    { 잔여물이 남았다 — 이 실행에서는 바꾸지 않고 다음 시작으로 미룬다. }
    FEngine.MarkPending(APackageId, LTarget);
    EnsureLoaded(APackageId, LErr);
    for var I := High(LReloads) downto 0 do
      EnsureLoaded(LReloads[I], LErr);
    Result.Result := slrPending;
    Result.Message := Format(SRes(@SUpdatePackagesResidue), [APackageId]);
    Exit;
  end;

  FEngine.ApplyLive(APackageId, LTarget);
  if LoadAndVerify(APackageId, LErr) then
  begin
    Result.Result := slrReplaced;
    FFailed.Remove(APackageId.ToLower);
    FNotifiers.Notify(
      procedure(const N: ISCPackageNotifier)
      begin
        N.AfterUpdate(APackageId, LTarget);
      end);
  end
  else
  begin
    Result.Result := slrRolledBack;
    Result.Message := LErr;
    FEngine.Rollback(APackageId);
    FEngine.Quarantine(APackageId, LTarget);
    var LErr2: string;
    LoadAndVerify(APackageId, LErr2);
    NotifyFailed(APackageId, LErr);
  end;
  { 내렸던 의존 패키지를 얕은 것부터 다시 싣는다. }
  for var I := High(LReloads) downto 0 do
    EnsureLoaded(LReloads[I], LErr);
end;

procedure TSCPackageManager.DeferToRestart(const APackageId: string);
begin
  var LTarget := TargetVersion(APackageId);
  if LTarget <> '' then
    FEngine.MarkPending(APackageId, LTarget);
end;

function TSCPackageManager.Cleanup: Integer;
begin
  var LDirs: TArray<string> := nil;
  for var LPair in FLoadedVersions do
    if FLoader.IsLoaded(LPair.Key) then
      LDirs := LDirs + [FEngine.VersionDir(LPair.Key, LPair.Value)];
  Result := FEngine.Cleanup(LDirs);
end;

procedure TSCPackageManager.Worker(const AOp: TSCPackageOperation);
var
  LErr: string;
  LOffline: Boolean;
  C: TSCUpdateComponent;
  LOp: TSCPackageOperation;
begin
  { 워커 스레드. 엔진의 받기만 하고 싣기·전환은 하지 않는다. }
  RefreshManifest(False, LOffline, LErr);
  AOp.FOffline := LOffline;
  if LErr <> '' then
    AOp.FError := LErr;
  if not ComponentOfCode(AOp.FCode, C) then
  begin
    var LId := AOp.FPackageId;
    if (LId = '') or not TryComponent(LId, C) then
      Exit;
  end;
  { 주의: 예산 감시가 메인 스레드에서 FPackageId 를 읽는다 — 이미 정해졌으면 다시 쓰지 않는다. }
  if AOp.FPackageId = '' then
    AOp.FPackageId := C.Id;
  AOp.FTarget := C;
  AOp.FHasTarget := True;
  if AOp.Cancelled then
    Exit;
  if SameText(FEngine.CurrentVersion(C.Id), C.Version) and FEngine.IsStaged(C.Id, C.Version) then
    Exit;
  if FEngine.IsQuarantined(C.Id, C.Version) then
  begin
    AOp.FError := Format(SRes(@SUpdatePackagesQuarantined), [C.Id, C.Version]);
    Exit;
  end;
  if (C.Api > 0) and (C.Api > FHostApiVersion) then
  begin
    AOp.FError := Format(SRes(@SUpdatePackagesApi), [C.Id, C.Version, C.Api, FHostApiVersion]);
    Exit;
  end;

  var LPlan: TSCUpdatePlan;
  var LStep: TSCUpdateStep;
  LStep.Component := C;
  LStep.FromVersion := FEngine.CurrentVersion(C.Id);
  LStep.MissingBlobs := 0;
  LPlan.Steps := [LStep];
  { 요구하는 구성요소가 아직 없으면 함께 받는다. }
  for var R in C.Requires do
  begin
    var RC: TSCUpdateComponent;
    if (FEngine.CurrentVersion(R) = '') and TryComponent(R, RC) and not FEngine.IsQuarantined(R, RC.Version) then
    begin
      LStep.Component := RC;
      LStep.FromVersion := '';
      LPlan.Steps := LPlan.Steps + [LStep];
    end;
  end;

  var LLock := PackageLock(C.Id);
  TMonitor.Enter(LLock);
  try
    LOp := AOp;
    AOp.FStaged := FEngine.Stage(LPlan, LErr,
      function: Boolean
      begin
        Result := LOp.Cancelled;
      end,
      procedure(ADone, ATotal: Integer)
      begin
        if ATotal > 0 then
          TInterlocked.Exchange(LOp.FProgress, ADone * 100 div ATotal);
      end);
    if not AOp.FStaged then
      AOp.FError := LErr;
  finally
    TMonitor.Exit(LLock);
  end;
end;

procedure TSCPackageManager.StartWorker(const AOp: TSCPackageOperation);
var
  LLink: IInterface;
  LOpRef: ISCPackageOperation;
begin
  LLink := FLink;
  LOpRef := AOp;
  TInterlocked.Increment(FActive);
  FIdle.ResetEvent;
  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        try
          var LMgr := TLink(LLink as TObject).Manager;
          if LMgr <> nil then
            LMgr.Worker(LOpRef as TSCPackageOperation);
        except
          on E: Exception do
            (LOpRef as TSCPackageOperation).FError := E.Message;
        end;
      finally
        (LOpRef as TSCPackageOperation).FWorkerDone.SetEvent;
        TThread.Queue(nil,
          procedure
          begin
            var LMgr := TLink(LLink as TObject).Manager;
            if LMgr <> nil then
              LMgr.Complete(LOpRef as TSCPackageOperation);
          end);
        var LMgr := TLink(LLink as TObject).Manager;
        if (LMgr <> nil) and (TInterlocked.Decrement(LMgr.FActive) = 0) then
          LMgr.FIdle.SetEvent;
      end;
    end).Start;
end;

procedure TSCPackageManager.StartBudget(const AOp: TSCPackageOperation);
var
  LLink: IInterface;
  LOpRef: ISCPackageOperation;
  LBudget: Integer;
begin
  LLink := FLink;
  LOpRef := AOp;
  LBudget := FBudgetMs;
  TThread.CreateAnonymousThread(
    procedure
    begin
      if (LOpRef as TSCPackageOperation).FWorkerDone.WaitFor(Cardinal(LBudget)) = wrSignaled then
        Exit;
      TThread.Queue(nil,
        procedure
        begin
          var LMgr := TLink(LLink as TObject).Manager;
          if LMgr <> nil then
            LMgr.BudgetExpired(LOpRef as TSCPackageOperation);
        end);
    end).Start;
end;

procedure TSCPackageManager.BudgetExpired(const AOp: TSCPackageOperation);
var
  C: TSCUpdateComponent;
  LErr: string;
begin
  if AOp.FReported or AOp.FFinished or AOp.Cancelled then
    Exit;
  var LId := AOp.FPackageId;
  if (LId = '') and ComponentOfCode(AOp.FCode, C) then
    LId := C.Id;
  if (LId = '') or (FEngine.CurrentVersion(LId) = '') then
    Exit;
  if TryComponent(LId, C) and MustWait(C) then
    Exit;
  if EnsureLoaded(LId, LErr) then
  begin
    AOp.FPackageId := LId;
    AOp.FVersion := LoadedVersion(LId);
    AOp.Report(True, spoInstalled, '');
  end;
end;

procedure TSCPackageManager.CompleteInstalled(const AOp: TSCPackageOperation; const AReason: string);
var
  LErr: string;
begin
  var LId := AOp.FPackageId;
  if (LId <> '') and (FEngine.CurrentVersion(LId) <> '') and EnsureLoaded(LId, LErr) then
  begin
    AOp.FVersion := LoadedVersion(LId);
    AOp.Report(True, spoInstalled, AReason);
    if AOp.FOutcome = spoRunning then
      AOp.FOutcome := spoInstalled;
    Exit;
  end;
  if LErr = '' then
    LErr := AReason;
  if LId = '' then
    AOp.Report(False, spoFailed, Format(SRes(@SUpdatePackagesUnknownScreen), [AOp.FCode]))
  else
    AOp.Report(False, spoFailed, Format(SRes(@SUpdatePackagesNotInstalled), [LId, LErr]));
end;

procedure TSCPackageManager.Complete(const AOp: TSCPackageOperation);
var
  LErr: string;
begin
  try
    if AOp.Cancelled then
    begin
      AOp.Report(False, spoCancelled, SRes(@SUpdatePackagesCancelled));
      Exit;
    end;
    if AOp.FError <> '' then
      FLastError := AOp.FError;

    if AOp.FPrefetch then
    begin
      if AOp.FStaged and AOp.FHasTarget then
        AOp.FLive := ReplaceLive(AOp.FPackageId);
      AOp.Report(AOp.FStaged or (AOp.FError = ''), spoLatest, AOp.FError);
      Exit;
    end;

    if not AOp.FHasTarget then
    begin
      { 매니페스트가 모르는 화면 — 설치본이 있으면(카탈로그 밖 이전 설치) 그것으로, 아니면 실패. }
      CompleteInstalled(AOp, AOp.FError);
      Exit;
    end;

    var C := AOp.FTarget;
    var LNewer := (AOp.FStaged and not SameText(FEngine.CurrentVersion(C.Id), C.Version)) or
      (FLoader.IsLoaded(C.Id) and not SameText(LoadedVersion(C.Id), C.Version) and FEngine.IsStaged(C.Id, C.Version));
    if LNewer and not FEngine.IsQuarantined(C.Id, C.Version) then
    begin
      if not FLoader.IsLoaded(C.Id) then
      begin
        if C.IsLiveReplaceable or (FEngine.CurrentVersion(C.Id) = '') then
        begin
          FEngine.ApplyLive(C.Id, C.Version);
          if EnsureLoaded(C.Id, LErr) then
          begin
            AOp.FVersion := LoadedVersion(C.Id);
            if SameText(AOp.FVersion, C.Version) then
              AOp.Report(True, spoLatest, '')
            else
              AOp.Report(not MustWait(C), spoInstalled, LErr);
          end
          else
            AOp.Report(False, spoFailed, LErr);
          Exit;
        end;
        FEngine.MarkPending(C.Id, C.Version);
        CompleteInstalled(AOp, Format(SRes(@SUpdatePackagesStartupOnly), [C.Id, C.Kind]));
        Exit;
      end;

      AOp.FLive := ReplaceLive(C.Id);
      case AOp.FLive.Result of
        slrReplaced:
          begin
            AOp.FVersion := LoadedVersion(C.Id);
            if AOp.FReported then
              AOp.FOutcome := spoLatest
            else
              AOp.Report(True, spoLatest, '');
          end;
        slrNeedsClose:
          begin
            if FPrompt <> nil then
            begin
              if AOp.FReported then
                FPrompt.UpdateArrived(AOp.FCode, C.Id, C.Version)
              else
                FPrompt.UpdateNeedsClose(C.Id, C.Version, AOp.FLive.Instances);
            end;
            AOp.FVersion := LoadedVersion(C.Id);
            if MustWait(C) then
              AOp.Report(False, spoFailed, Format(SRes(@SUpdatePackagesNeedsUpdate), [C.Id, C.Version, AOp.FLive.Message]))
            else
              AOp.Report(True, spoInstalled, AOp.FLive.Message);
          end;
      else
        AOp.FVersion := LoadedVersion(C.Id);
        if (AOp.FVersion <> '') and not MustWait(C) then
          AOp.Report(True, spoInstalled, AOp.FLive.Message)
        else
          AOp.Report(False, spoFailed, AOp.FLive.Message);
      end;
      Exit;
    end;

    { 새 판이 없다(최신·오프라인·받기 실패·격리). }
    if MustWait(C) and not SameText(FEngine.CurrentVersion(C.Id), C.Version) then
    begin
      var LWhy := AOp.FError;
      if AOp.FOffline and (LWhy = '') then
        LWhy := SRes(@SUpdatePackagesOffline);
      AOp.Report(False, spoFailed, Format(SRes(@SUpdatePackagesNeedsUpdate), [C.Id, C.Version, LWhy]));
      Exit;
    end;
    if SameText(FEngine.CurrentVersion(C.Id), C.Version) and (AOp.FError = '') and not AOp.FOffline then
    begin
      if EnsureLoaded(C.Id, LErr) then
      begin
        AOp.FVersion := LoadedVersion(C.Id);
        if SameText(AOp.FVersion, C.Version) then
          AOp.Report(True, spoLatest, '')
        else
          AOp.Report(True, spoInstalled, LErr);
      end
      else
        AOp.Report(False, spoFailed, LErr);
      Exit;
    end;
    if AOp.FOffline then
      CompleteInstalled(AOp, SRes(@SUpdatePackagesOffline))
    else
      CompleteInstalled(AOp, AOp.FError);
  finally
    AOp.FFinished := True;
    FOps.Remove(AOp);
  end;
end;

function TSCPackageManager.EnsureCurrent(const AScreenCode: string; APolicy: TSCUpdatePolicy;
  const ADone: ISCPackageReady): ISCPackageOperation;
var
  C: TSCUpdateComponent;
  LLink: IInterface;
  LRef: ISCPackageOperation;
  LFresh: Boolean;
begin
  var LOp := TSCPackageOperation.Create(AScreenCode, APolicy, ADone);
  Result := LOp;
  if ComponentOfCode(LOp.FCode, C) then
  begin
    LOp.FPackageId := C.Id;
    LOp.FTarget := C;
    LOp.FHasTarget := True;
  end;
  FOps.Add(Result);

  { 이미 최신으로 실려 있고 확인 간격 안이면 워커 없이 끝낸다. }
  LFresh := LOp.FHasTarget and SameText(LoadedVersion(C.Id), C.Version) and ManifestFresh;
  if LFresh or (APolicy = supInstalledOnly) or SCUpdateDeveloperMode then
  begin
    { 큐로 넘겨 완료 알림이 늘 호출 뒤에 오게 한다. }
    LLink := FLink;
    LRef := LOp;
    LOp.FWorkerDone.SetEvent;
    TThread.ForceQueue(nil,
      procedure
      begin
        var LMgr := TLink(LLink as TObject).Manager;
        if LMgr = nil then
          Exit;
        var LO := LRef as TSCPackageOperation;
        try
          if LFresh then
            LMgr.Complete(LO)
          else
            LMgr.CompleteInstalled(LO, '');
        finally
          LO.FFinished := True;
          LMgr.FOps.Remove(LO);
        end;
      end);
    Exit;
  end;

  StartWorker(LOp);
  if (APolicy = supBudget) and LOp.FHasTarget and (FEngine.CurrentVersion(LOp.FPackageId) <> '') and not MustWait(C) then
    StartBudget(LOp);
end;

function TSCPackageManager.Prefetch(const AScreenCodes: array of string): TArray<ISCPackageOperation>;
var
  C: TSCUpdateComponent;
begin
  Result := nil;
  var LSeen := TList<string>.Create;
  try
    for var LCode in AScreenCodes do
    begin
      var LOp := TSCPackageOperation.Create(LCode, supWaitLatest, nil);
      LOp.FPrefetch := True;
      if ComponentOfCode(LOp.FCode, C) then
      begin
        if LSeen.Contains(C.Id.ToLower) then
        begin
          LOp.Free;
          Continue;
        end;
        LSeen.Add(C.Id.ToLower);
        LOp.FPackageId := C.Id;
      end;
      Result := Result + [ISCPackageOperation(LOp)];
      FOps.Add(LOp);
      StartWorker(LOp);
    end;
  finally
    LSeen.Free;
  end;
end;

{$ENDREGION}

end.
