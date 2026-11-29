/// <summary>
///   윈도우 작업 스케줄러(Task Scheduler 2.0) — 작업을 등록·조회·실행·삭제한다.
/// </summary>
/// <remarks>
///   주의: <b>후기 바인딩(<c>Schedule.Service</c> + IDispatch)을 쓴다 — 일부러다.</b>
///   <para>Task Scheduler 2.0 은 인터페이스가 스무 개 가까이 되고 RTL 에 임포트가 없어
///   직접 선언해야 하는데, <b>vtable 순서를 하나만 틀려도 컴파일은 통과하고 런타임에
///   엉뚱한 메모리를 읽는다.</b> 작업 등록·조회는 드물게 일어나는 연산이라 후기 바인딩의
///   속도 손해가 의미가 없고, MS 가 문서화한 <b>스크립팅 개체 모델이 바로 이것</b>이라
///   계약도 안정적이다.</para>
///   <para>주의: <c>Variant</c> 는 <b>이 유닛 안에 가둔다</b> — 바깥으로는 레코드와 열거형만
///   나간다. 그래야 호출부가 컴파일 시점에 검사받는다.</para>
///
///   주의: <b>여기서는 COM 이 유일한 길이다.</b> <see cref="SCSysInfo"/> 에서 WMI 를 뺀 것은
///   SMBIOS 라는 <b>같은 값을 주는 더 싼 경로</b>가 있었기 때문이지 COM 을 피한 것이
///   아니다. 작업 스케줄러에는 비-COM API 가 없고, 대안인 <c>schtasks.exe</c> 는
///   ①출력이 로케일에 따라 바뀌어 파싱이 깨지고 ②연산마다 프로세스를 띄우며
///   ③<c>/TR</c> 값의 따옴표 이스케이프가 <c>CommandLineToArgvW</c> 와 얽혀
///   공백 있는 경로에서 조용히 끊긴다.
///
///   주의: <b>권한</b>: 다른 사용자로 도는 작업이나 <c>trlHighest</c> 등록은 관리자 권한이
///   필요하다. 권한이 모자라면 예외 대신 False 와 <see cref="TSCTaskScheduler.LastError"/>
///   로 알린다.
/// </remarks>
unit SCTaskScheduler;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>작업이 지금 어떤 상태인가.</summary>
  TSCTaskState = (
    ttsUnknown,
    ttsDisabled,
    ttsQueued,
    ttsReady,
    ttsRunning
  );

  /// <summary>언제 돌 것인가.</summary>
  TSCTaskTriggerKind = (
    ttkOnce,
    ttkDaily,
    ttkWeekly,
    ttkMonthly,
    ttkAtLogon,
    ttkAtStartup,
    ttkOnIdle,
    ttkOnRegistration
  );

  /// <summary>어떤 권한으로 돌 것인가.</summary>
  TSCTaskRunLevel = (
    /// <summary>보통 권한. 승격이 필요 없는 작업은 이쪽이다.</summary>
    trlLimited,
    /// <summary>가능한 가장 높은 권한. 주의: 등록에 관리자 권한이 필요하다.</summary>
    trlHighest
  );

  /// <summary>로그온 방식 — 「로그인해 있어야 도는가」를 가른다.</summary>
  TSCTaskLogonKind = (
    /// <summary>대화형 로그온 상태에서만 돈다. 비밀번호가 필요 없다.</summary>
    tlkInteractive,
    /// <summary>
    ///   로그인해 있지 않아도 돈다(S4U). 비밀번호 없이 되지만
    ///   주의: 네트워크 자원에 닿지 못한다.
    /// </summary>
    tlkS4U,
    /// <summary>비밀번호를 저장해 로그인 없이 돈다. 네트워크도 된다.</summary>
    tlkPassword,
    /// <summary>서비스 계정(SYSTEM·LOCAL SERVICE·NETWORK SERVICE).</summary>
    tlkServiceAccount
  );

  /// <summary>이미 돌고 있을 때 또 트리거되면.</summary>
  TSCTaskInstancePolicy = (
    tipParallel,
    tipQueue,
    /// <summary>돌고 있으면 새 인스턴스를 시작하지 않는다(기본).</summary>
    tipIgnoreNew,
    tipStopExisting
  );

  /// <summary>작업 상태를 한국어로 표시하는 헬퍼.</summary>
  TSCTaskStateHelper = record helper for TSCTaskState
    /// <summary>작업 상태에 해당하는 한국어 문구를 돌려준다. 그 밖의 값은 「알 수 없음」으로 표시한다.</summary>
    function ToString: string;
  end;

  /// <summary>요일(주간 트리거용).</summary>
  TSCWeekDay = (
    twdSunday,
    twdMonday,
    twdTuesday,
    twdWednesday,
    twdThursday,
    twdFriday,
    twdSaturday
  );

  /// <summary>주간 트리거가 도는 요일의 집합.</summary>
  TSCWeekDays = set of TSCWeekDay;

  /// <summary>등록된 작업 하나의 요약.</summary>
  TSCTaskInfo = record
    /// <summary>폴더를 포함한 전체 이름(예: <c>\MyApp\Nightly</c>).</summary>
    Path: string;
    Name: string;
    Folder: string;
    Enabled: Boolean;
    State: TSCTaskState;
    /// <summary>마지막으로 돈 시각. <b>한 번도 돈 적이 없으면 0</b>.</summary>
    /// <remarks>
    ///   주의: 스케줄러는 「없음」을 <c>1899-12-30</c> 으로 준다 — 여기서는 <b>0 으로 바꿔</b>
    ///   놓았다. 그대로 <c>FormatDateTime</c> 하면 1899년이 화면에 뜨므로
    ///   <b>0 인지 먼저 보고</b> 「없음」으로 그린다.
    /// </remarks>
    LastRunTime: TDateTime;
    /// <summary>다음에 돌 시각. 예정이 없으면 <b>0</b>(<see cref="LastRunTime"/> 참조).</summary>
    NextRunTime: TDateTime;
    /// <summary>마지막 실행의 종료 코드. 0 이 성공. <c>$00041301</c> 은 「지금 돌고 있음」.</summary>
    LastTaskResult: Cardinal;
    NumberOfMissedRuns: Cardinal;
    Author: string;
    Description: string;
  end;

  /// <summary>언제 돌지의 정의.</summary>
  TSCTaskTrigger = record
    Kind: TSCTaskTriggerKind;
    /// <summary>시작 시각. <c>ttkOnce</c>·<c>ttkDaily</c>·<c>ttkWeekly</c>·<c>ttkMonthly</c> 에 쓴다.</summary>
    StartAt: TDateTime;
    /// <summary><c>ttkDaily</c>: 며칠마다. 0 이면 1 로 본다.</summary>
    DaysInterval: Word;
    /// <summary><c>ttkWeekly</c>: 몇 주마다. 0 이면 1 로 본다.</summary>
    WeeksInterval: Word;
    /// <summary><c>ttkWeekly</c>: 어느 요일에.</summary>
    WeekDays: TSCWeekDays;
    /// <summary><c>ttkMonthly</c>: 며칟날(1~31). 비면 1일.</summary>
    MonthDays: TArray<Word>;
    /// <summary>0 이 아니면 이 간격(분)으로 되풀이한다.</summary>
    RepeatEveryMinutes: Cardinal;
    /// <summary>되풀이를 몇 분 동안 유지할지. 0 이면 하루.</summary>
    RepeatDurationMinutes: Cardinal;
    /// <summary><c>ttkAtLogon</c>: 특정 사용자만. 비면 모든 사용자.</summary>
    UserId: string;
    /// <summary>트리거 뒤 얼마나 늦춰 시작할지(분).</summary>
    DelayMinutes: Cardinal;

    /// <summary>매일 지정 시각에 도는 트리거를 만듭니다.</summary>
    class function Daily(const AAt: TDateTime; const AEveryDays: Word = 1): TSCTaskTrigger; static;
    /// <summary>지정 요일마다 도는 트리거를 만듭니다.</summary>
    class function Weekly(const AAt: TDateTime; const ADays: TSCWeekDays;
      const AEveryWeeks: Word = 1): TSCTaskTrigger; static;
    /// <summary>한 번만 도는 트리거를 만듭니다.</summary>
    class function Once(const AAt: TDateTime): TSCTaskTrigger; static;
    /// <summary>로그온할 때 도는 트리거를 만듭니다.</summary>
    class function AtLogon(const AUserId: string = ''): TSCTaskTrigger; static;
    /// <summary>부팅할 때 도는 트리거를 만듭니다. 주의: SYSTEM 계정이 필요합니다.</summary>
    class function AtStartup: TSCTaskTrigger; static;
  end;

  /// <summary>무엇을 실행할지.</summary>
  TSCTaskAction = record
    /// <summary>실행 파일 경로.</summary>
    Path: string;
    Arguments: string;
    WorkingDirectory: string;

    /// <summary>실행 동작 하나를 만듭니다.</summary>
    class function Exec(const APath: string; const AArgs: string = '';
      const AWorkDir: string = ''): TSCTaskAction; static;
  end;

  /// <summary>등록할 작업의 전체 정의.</summary>
  TSCTaskDefinition = record
    /// <summary>폴더 없는 이름이면 루트(<c>\</c>)에 등록됩니다.</summary>
    Name: string;
    Folder: string;
    Description: string;
    Author: string;
    Triggers: TArray<TSCTaskTrigger>;
    Actions: TArray<TSCTaskAction>;
    RunLevel: TSCTaskRunLevel;
    LogonKind: TSCTaskLogonKind;
    /// <summary>어느 계정으로 돌릴지. 비면 등록하는 사용자.</summary>
    UserId: string;
    /// <summary><c>tlkPassword</c> 일 때만 쓰입니다. 주의: 어디에도 로그로 남기지 않습니다.</summary>
    Password: string;
    Enabled: Boolean;
    /// <summary>요청할 때 손으로 실행할 수 있는지. 기본 True.</summary>
    AllowDemandStart: Boolean;
    /// <summary>예정 시각을 놓쳤으면 가능한 때 바로 돌지. 기본 True.</summary>
    StartWhenAvailable: Boolean;
    /// <summary>배터리로 돌 때도 시작할지. 기본 True(끄면 노트북에서 조용히 안 돈다).</summary>
    RunOnBattery: Boolean;
    /// <summary>돌다가 이 시간을 넘기면 멈춘다(분). 0 이면 제한 없음.</summary>
    TimeLimitMinutes: Cardinal;
    InstancePolicy: TSCTaskInstancePolicy;
    /// <summary>숨김 작업으로 둘지(작업 스케줄러 UI 에서 기본으로 안 보인다).</summary>
    Hidden: Boolean;

    /// <summary>기본값이 채워진 정의를 만듭니다.</summary>
    /// <remarks>
    ///   주의: 기본값을 <b>여기서</b> 준다 — 호출부가 잊어도 안전한 쪽으로 시작하게.
    ///   특히 <c>RunOnBattery</c> 는 기본이 False 이면 노트북에서 <b>조용히 안 도는</b>
    ///   작업이 된다.
    /// </remarks>
    class function Create(const AName: string): TSCTaskDefinition; static;
  end;

  /// <summary>
  ///   윈도우 작업 스케줄러에 붙어 작업을 다룹니다.
  /// </summary>
  /// <remarks>
  ///   주의: <b>어느 메서드도 예외를 내지 않는다</b> — 실패하면 False 를 주고 사유는
  ///   <see cref="LastError"/> 에 남는다. COM 오류는 호출부가 다루기 나쁜 형태라 여기서 접는다.
  ///   <para>주의: COM 초기화는 이 클래스가 알아서 한다. 이미 초기화된 스레드면 그대로 쓰고,
  ///   자기가 초기화했을 때만 해제한다.</para>
  ///   <para>주의: 스레드 안전하지 않다. 인스턴스를 스레드마다 따로 만든다.</para>
  /// </remarks>
  TSCTaskScheduler = class
  strict private
    FService: Variant;
    FConnected: Boolean;
    FComInitialized: Boolean;
    FLastError: string;
    function  EnsureConnected: Boolean;
    function  GetFolder(const APath: string; const ACreate: Boolean; out AFolder: Variant): Boolean;
    procedure Fail(const AContext: string; const AError: Exception);
    function  SplitPath(const AFull: string; out AFolder: string; out AName: string): Boolean;
  public
    constructor Create;
    destructor  Destroy; override;

    /// <summary>스케줄러에 붙습니다. 다른 메서드가 알아서 부르므로 보통 직접 부를 일이 없습니다.</summary>
    function  Connect: Boolean;

    /// <summary>그 폴더의 작업을 나열합니다.</summary>
    /// <param name="AFolder">폴더 경로. 기본은 루트.</param>
    /// <param name="ARecursive">하위 폴더까지 훑을지.</param>
    /// <param name="AIncludeHidden">숨김 작업도 넣을지.</param>
    function  ListTasks(const AFolder: string = '\'; const ARecursive: Boolean = False;
      const AIncludeHidden: Boolean = True): TArray<TSCTaskInfo>;

    /// <summary>하위 폴더 이름을 나열합니다.</summary>
    function  ListFolders(const AFolder: string = '\'): TArray<string>;

    /// <summary>작업 하나의 정보를 읽습니다.</summary>
    /// <param name="AFullName">폴더를 포함한 이름(예: <c>\MyApp\Nightly</c>).</param>
    function  GetTask(const AFullName: string; out AInfo: TSCTaskInfo): Boolean;

    /// <summary>그 이름의 작업이 있는지 봅니다.</summary>
    function  Exists(const AFullName: string): Boolean;

    /// <summary>작업을 등록합니다. 같은 이름이 있으면 <b>덮어씁니다</b>.</summary>
    function  Register(const ADef: TSCTaskDefinition): Boolean;

    /// <summary>작업 XML 을 그대로 등록합니다. 내보낸 정의를 옮길 때 씁니다.</summary>
    function  RegisterXml(const AFullName: string; const AXml: string;
      const ALogonKind: TSCTaskLogonKind = tlkInteractive;
      const AUserId: string = ''; const APassword: string = ''): Boolean;

    /// <summary>작업 정의를 XML 로 내보냅니다.</summary>
    function  GetXml(const AFullName: string; out AXml: string): Boolean;

    /// <summary>작업을 지웁니다. 없어도 True 로 봅니다.</summary>
    function  Delete(const AFullName: string): Boolean;

    /// <summary>지금 바로 실행합니다.</summary>
    /// <remarks>주의: <c>AllowDemandStart</c> 가 꺼져 있으면 실패합니다.</remarks>
    function  Run(const AFullName: string; const AArguments: string = ''): Boolean;

    /// <summary>돌고 있는 인스턴스를 모두 멈춥니다.</summary>
    function  Stop(const AFullName: string): Boolean;

    /// <summary>사용/사용 안 함을 바꿉니다.</summary>
    function  SetEnabled(const AFullName: string; const AEnabled: Boolean): Boolean;

    /// <summary>폴더를 만듭니다(이미 있으면 True).</summary>
    function  CreateFolder(const AFolder: string): Boolean;

    /// <summary>빈 폴더를 지웁니다.</summary>
    function  DeleteFolder(const AFolder: string): Boolean;

    /// <summary>마지막 실패 사유. 성공했으면 빈 문자열.</summary>
    property LastError: string read FLastError;

    /// <summary>스케줄러에 붙어 있는지.</summary>
    property Connected: Boolean read FConnected;
  end;

implementation

{$REGION 'uses'}
uses
  System.Variants,
  System.DateUtils,
  System.Win.ComObj,
  Winapi.Windows,
  Winapi.ActiveX;
{$ENDREGION}

const
  // TASK_TRIGGER_TYPE2
  TASK_TRIGGER_EVENT_ = 0;
  TASK_TRIGGER_TIME_ = 1;
  TASK_TRIGGER_DAILY_ = 2;
  TASK_TRIGGER_WEEKLY_ = 3;
  TASK_TRIGGER_MONTHLY_ = 4;
  TASK_TRIGGER_IDLE_ = 6;
  TASK_TRIGGER_REGISTRATION_ = 7;
  TASK_TRIGGER_BOOT_ = 8;
  TASK_TRIGGER_LOGON_ = 9;

  // TASK_ACTION_TYPE
  TASK_ACTION_EXEC_ = 0;

  // TASK_CREATION
  TASK_CREATE_OR_UPDATE_ = 6;

  // TASK_LOGON_TYPE
  TASK_LOGON_NONE_ = 0;
  TASK_LOGON_PASSWORD_ = 1;
  TASK_LOGON_S4U_ = 2;
  TASK_LOGON_INTERACTIVE_TOKEN_ = 3;
  TASK_LOGON_SERVICE_ACCOUNT_ = 5;

  // TASK_RUNLEVEL
  TASK_RUNLEVEL_LUA_ = 0;
  TASK_RUNLEVEL_HIGHEST_ = 1;

  // TASK_INSTANCES_POLICY
  TASK_INSTANCES_PARALLEL_ = 0;
  TASK_INSTANCES_QUEUE_ = 1;
  TASK_INSTANCES_IGNORE_NEW_ = 2;
  TASK_INSTANCES_STOP_EXISTING_ = 3;

  // TASK_ENUM
  TASK_ENUM_HIDDEN_ = 1;

  // 작업 스케줄러가 「값 없음」에 쓰는 날짜.
  TASK_NULL_DATE = '1899-12-30T00:00:00';

{ ---------- 도우미 ---------- }

// 작업 스케줄러가 요구하는 ISO8601 지역시각 문자열.
function ToTaskTime(const AValue: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', AValue);
end;

// PT#M / PT#H 형태의 기간 문자열. 0 이면 빈 문자열(= 설정하지 않음).
function ToDuration(const AMinutes: Cardinal): string;
begin
  Result := '';
  if AMinutes = 0 then
  begin
    Exit;
  end;

  if (AMinutes mod (24 * 60)) = 0 then
  begin
    Exit(Format('P%dD', [AMinutes div (24 * 60)]));
  end;

  if (AMinutes mod 60) = 0 then
  begin
    Exit(Format('PT%dH', [AMinutes div 60]));
  end;

  Result := Format('PT%dM', [AMinutes]);
end;

function VarToDateSafe(const AValue: Variant): TDateTime;
begin
  Result := 0;
  if VarIsNull(AValue) or VarIsEmpty(AValue) then
  begin
    Exit;
  end;

  try
    Result := VarToDateTime(AValue);
    // 주의: 스케줄러는 「없음」을 1899-12-30 으로 준다 — 그대로 두면 1899년이 화면에 뜬다.
    if Result < EncodeDate(1900, 1, 1) then
    begin
      Result := 0;
    end;
  except
    Result := 0;
  end;
end;

function WeekDaysToMask(const ADays: TSCWeekDays): Word;
begin
  Result := 0;
  for var LDay := Low(TSCWeekDay) to High(TSCWeekDay) do
  begin
    if LDay in ADays then
    begin
      Result := Result or (1 shl Ord(LDay));
    end;
  end;
end;

function MonthDaysToMask(const ADays: TArray<Word>): Cardinal;
begin
  Result := 0;
  for var LDay in ADays do
  begin
    if (LDay >= 1) and (LDay <= 31) then
    begin
      Result := Result or (Cardinal(1) shl (LDay - 1));
    end;
  end;

  if Result = 0 then
  begin
    Result := 1;   // 아무것도 안 주면 1일
  end;
end;

{$REGION 'enum helper'}
function TSCTaskStateHelper.ToString: string;
begin
  case Self of
    ttsDisabled: Result := '사용 안 함';
    ttsQueued: Result := '대기 중';
    ttsReady: Result := '준비';
    ttsRunning: Result := '실행 중';
  else
    Result := '알 수 없음';
  end;
end;
{$ENDREGION}

{$REGION 'TSCTaskTrigger'}
class function TSCTaskTrigger.Once(const AAt: TDateTime): TSCTaskTrigger;
begin
  Result := Default(TSCTaskTrigger);
  Result.Kind := ttkOnce;
  Result.StartAt := AAt;
end;

class function TSCTaskTrigger.Daily(const AAt: TDateTime; const AEveryDays: Word): TSCTaskTrigger;
begin
  Result := Default(TSCTaskTrigger);
  Result.Kind := ttkDaily;
  Result.StartAt := AAt;
  Result.DaysInterval := AEveryDays;
end;

class function TSCTaskTrigger.Weekly(const AAt: TDateTime; const ADays: TSCWeekDays;
  const AEveryWeeks: Word): TSCTaskTrigger;
begin
  Result := Default(TSCTaskTrigger);
  Result.Kind := ttkWeekly;
  Result.StartAt := AAt;
  Result.WeekDays := ADays;
  Result.WeeksInterval := AEveryWeeks;
end;

class function TSCTaskTrigger.AtLogon(const AUserId: string): TSCTaskTrigger;
begin
  Result := Default(TSCTaskTrigger);
  Result.Kind := ttkAtLogon;
  Result.UserId := AUserId;
end;

class function TSCTaskTrigger.AtStartup: TSCTaskTrigger;
begin
  Result := Default(TSCTaskTrigger);
  Result.Kind := ttkAtStartup;
end;
{$ENDREGION}

{$REGION 'TSCTaskAction'}
class function TSCTaskAction.Exec(const APath, AArgs, AWorkDir: string): TSCTaskAction;
begin
  Result := Default(TSCTaskAction);
  Result.Path := APath;
  Result.Arguments := AArgs;
  Result.WorkingDirectory := AWorkDir;
end;
{$ENDREGION}

{$REGION 'TSCTaskDefinition'}
class function TSCTaskDefinition.Create(const AName: string): TSCTaskDefinition;
begin
  Result := Default(TSCTaskDefinition);
  Result.Name := AName;
  Result.Folder := '\';
  Result.RunLevel := trlLimited;
  Result.LogonKind := tlkInteractive;
  Result.Enabled := True;
  Result.AllowDemandStart := True;
  Result.StartWhenAvailable := True;
  Result.RunOnBattery := True;
  Result.InstancePolicy := tipIgnoreNew;
end;
{$ENDREGION}

{$REGION 'TSCTaskScheduler'}
constructor TSCTaskScheduler.Create;
begin
  inherited Create;

  // 주의: 이미 초기화된 스레드면 그대로 쓴다. RPC_E_CHANGED_MODE 는 「다른 모드로 이미
  //   초기화됨」이라 실패가 아니다 — 그 경우 우리가 해제하면 안 되므로 표시해 둔다.
  var LHr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  FComInitialized := (LHr = S_OK) or (LHr = S_FALSE);
end;

destructor TSCTaskScheduler.Destroy;
begin
  FService := Unassigned;

  if FComInitialized then
  begin
    CoUninitialize;
  end;

  inherited Destroy;
end;

procedure TSCTaskScheduler.Fail(const AContext: string; const AError: Exception);
begin
  FLastError := Format('%s 실패: %s: %s', [AContext, AError.ClassName, AError.Message]);
end;

function TSCTaskScheduler.Connect: Boolean;
begin
  FLastError := '';
  if FConnected then
  begin
    Exit(True);
  end;

  try
    FService := CreateOleObject('Schedule.Service');
    // 인자 넷을 비우면 「이 컴퓨터에 현재 사용자로」다.
    FService.Connect;
    FConnected := True;
    Result := True;
  except
    on E: Exception do
    begin
      Fail('작업 스케줄러 연결', E);
      FService := Unassigned;
      FConnected := False;
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.EnsureConnected: Boolean;
begin
  Result := FConnected or Connect;
end;

function TSCTaskScheduler.GetFolder(const APath: string; const ACreate: Boolean;
  out AFolder: Variant): Boolean;
begin
  AFolder := Unassigned;
  if not EnsureConnected then
  begin
    Exit(False);
  end;

  var LPath := APath;
  if LPath = '' then
  begin
    LPath := '\';
  end;

  try
    AFolder := FService.GetFolder(LPath);
    Exit(True);
  except
    // 없으면 만들어 본다(요청했을 때만).
    on E: Exception do
    begin
      if not ACreate then
      begin
        Fail(Format('폴더 %s 열기', [LPath]), E);
        Exit(False);
      end;
    end;
  end;

  try
    var LRoot := FService.GetFolder(WideString('\'));
    AFolder := LRoot.CreateFolder(LPath, EmptyParam);
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('폴더 %s 만들기', [LPath]), E);
      Result := False;
    end;
  end;
end;

// '\A\B\Name' -> 폴더 '\A\B', 이름 'Name'
function TSCTaskScheduler.SplitPath(const AFull: string; out AFolder, AName: string): Boolean;
begin
  AFolder := '\';
  AName := AFull;
  Result := False;

  var LFull := AFull.Trim;
  if LFull = '' then
  begin
    FLastError := '작업 이름이 비어 있습니다.';
    Exit;
  end;

  if not LFull.StartsWith('\') then
  begin
    LFull := '\' + LFull;
  end;

  var LAt := LFull.LastIndexOf('\');
  AName := LFull.Substring(LAt + 1);
  if AName = '' then
  begin
    FLastError := '작업 이름이 비어 있습니다.';
    Exit;
  end;

  if LAt <= 0 then
  begin
    AFolder := '\';
  end
  else
  begin
    AFolder := LFull.Substring(0, LAt);
  end;

  Result := True;
end;

function TSCTaskScheduler.ListFolders(const AFolder: string): TArray<string>;
var
  LFolder: Variant;
begin
  Result := nil;
  FLastError := '';
  if not GetFolder(AFolder, False, LFolder) then
  begin
    Exit;
  end;

  try
    var LSubs := LFolder.GetFolders(0);
    for var I := 1 to Integer(LSubs.Count) do
    begin
      Result := Result + [string(LSubs.Item[I].Path)];
    end;
  except
    on E: Exception do
      Fail('폴더 나열', E);
  end;
end;

function TSCTaskScheduler.ListTasks(const AFolder: string; const ARecursive: Boolean;
  const AIncludeHidden: Boolean): TArray<TSCTaskInfo>;
var
  LFolder: Variant;
begin
  Result := nil;
  FLastError := '';
  if not GetFolder(AFolder, False, LFolder) then
  begin
    Exit;
  end;

  var LFlags := 0;
  if AIncludeHidden then
  begin
    LFlags := TASK_ENUM_HIDDEN_;
  end;

  try
    var LTasks := LFolder.GetTasks(LFlags);
    for var I := 1 to Integer(LTasks.Count) do
    begin
      var LTask := LTasks.Item[I];
      var LItem := Default(TSCTaskInfo);
      LItem.Path := string(LTask.Path);
      LItem.Name := string(LTask.Name);
      LItem.Folder := string(LFolder.Path);
      LItem.Enabled := Boolean(LTask.Enabled);
      LItem.LastRunTime := VarToDateSafe(LTask.LastRunTime);
      LItem.NextRunTime := VarToDateSafe(LTask.NextRunTime);
      LItem.LastTaskResult := Cardinal(LTask.LastTaskResult);
      LItem.NumberOfMissedRuns := Cardinal(LTask.NumberOfMissedRuns);

      case Integer(LTask.State) of
        1: LItem.State := ttsDisabled;
        2: LItem.State := ttsQueued;
        3: LItem.State := ttsReady;
        4: LItem.State := ttsRunning;
      else
        LItem.State := ttsUnknown;
      end;

      // 정의를 못 읽는 작업이 있다(권한). 그래도 나머지는 살린다.
      try
        var LDef := LTask.Definition;
        LItem.Author := string(LDef.RegistrationInfo.Author);
        LItem.Description := string(LDef.RegistrationInfo.Description);
      except
        // 설명이 없는 것은 결함이 아니다 — 이름·상태는 이미 채웠다.
      end;

      Result := Result + [LItem];
    end;
  except
    on E: Exception do
    begin
      Fail('작업 나열', E);
      Exit;
    end;
  end;

  if not ARecursive then
  begin
    Exit;
  end;

  for var LSub in ListFolders(AFolder) do
  begin
    Result := Result + ListTasks(LSub, True, AIncludeHidden);
  end;
end;

function TSCTaskScheduler.GetTask(const AFullName: string; out AInfo: TSCTaskInfo): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  AInfo := Default(TSCTaskInfo);
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    var LTask := LFolder.GetTask(LName);
    AInfo.Path := string(LTask.Path);
    AInfo.Name := string(LTask.Name);
    AInfo.Folder := LFolderPath;
    AInfo.Enabled := Boolean(LTask.Enabled);
    AInfo.LastRunTime := VarToDateSafe(LTask.LastRunTime);
    AInfo.NextRunTime := VarToDateSafe(LTask.NextRunTime);
    AInfo.LastTaskResult := Cardinal(LTask.LastTaskResult);
    AInfo.NumberOfMissedRuns := Cardinal(LTask.NumberOfMissedRuns);

    case Integer(LTask.State) of
      1: AInfo.State := ttsDisabled;
      2: AInfo.State := ttsQueued;
      3: AInfo.State := ttsReady;
      4: AInfo.State := ttsRunning;
    else
      AInfo.State := ttsUnknown;
    end;

    try
      var LDef := LTask.Definition;
      AInfo.Author := string(LDef.RegistrationInfo.Author);
      AInfo.Description := string(LDef.RegistrationInfo.Description);
    except
      // 위와 같다.
    end;

    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s 읽기', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.Exists(const AFullName: string): Boolean;
var
  LInfo: TSCTaskInfo;
begin
  Result := GetTask(AFullName, LInfo);
  if Result then
  begin
    FLastError := '';
  end;
end;

function TSCTaskScheduler.GetXml(const AFullName: string; out AXml: string): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  AXml := '';
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    AXml := string(LFolder.GetTask(LName).Xml);
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s XML 내보내기', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.Register(const ADef: TSCTaskDefinition): Boolean;
var
  LFolder: Variant;
begin
  FLastError := '';

  if Length(ADef.Actions) = 0 then
  begin
    FLastError := '실행할 동작이 없습니다 — Actions 를 하나 이상 주세요.';
    Exit(False);
  end;

  if not EnsureConnected then
  begin
    Exit(False);
  end;

  var LFolderPath := ADef.Folder;
  if LFolderPath = '' then
  begin
    LFolderPath := '\';
  end;

  if not GetFolder(LFolderPath, True, LFolder) then
  begin
    Exit(False);
  end;

  try
    var LTask := FService.NewTask(0);

    LTask.RegistrationInfo.Description := ADef.Description;
    if ADef.Author <> '' then
    begin
      LTask.RegistrationInfo.Author := ADef.Author;
    end;

    // 설정
    LTask.Settings.Enabled := ADef.Enabled;
    LTask.Settings.Hidden := ADef.Hidden;
    LTask.Settings.AllowDemandStart := ADef.AllowDemandStart;
    LTask.Settings.StartWhenAvailable := ADef.StartWhenAvailable;
    LTask.Settings.DisallowStartIfOnBatteries := not ADef.RunOnBattery;
    LTask.Settings.StopIfGoingOnBatteries := not ADef.RunOnBattery;

    case ADef.InstancePolicy of
      tipParallel: LTask.Settings.MultipleInstances := TASK_INSTANCES_PARALLEL_;
      tipQueue: LTask.Settings.MultipleInstances := TASK_INSTANCES_QUEUE_;
      tipStopExisting: LTask.Settings.MultipleInstances := TASK_INSTANCES_STOP_EXISTING_;
    else
      LTask.Settings.MultipleInstances := TASK_INSTANCES_IGNORE_NEW_;
    end;

    // 주의: 빈 문자열이 아니라 'PT0S' 가 「제한 없음」이다. 안 주면 기본 72시간이 걸린다.
    if ADef.TimeLimitMinutes = 0 then
    begin
      LTask.Settings.ExecutionTimeLimit := 'PT0S';
    end
    else
    begin
      LTask.Settings.ExecutionTimeLimit := ToDuration(ADef.TimeLimitMinutes);
    end;

    // 주체
    if ADef.RunLevel = trlHighest then
    begin
      LTask.Principal.RunLevel := TASK_RUNLEVEL_HIGHEST_;
    end
    else
    begin
      LTask.Principal.RunLevel := TASK_RUNLEVEL_LUA_;
    end;

    if ADef.UserId <> '' then
    begin
      LTask.Principal.UserId := ADef.UserId;
    end;

    // 트리거
    for var LTrig in ADef.Triggers do
    begin
      var LKindCode := TASK_TRIGGER_TIME_;
      case LTrig.Kind of
        ttkDaily: LKindCode := TASK_TRIGGER_DAILY_;
        ttkWeekly: LKindCode := TASK_TRIGGER_WEEKLY_;
        ttkMonthly: LKindCode := TASK_TRIGGER_MONTHLY_;
        ttkAtLogon: LKindCode := TASK_TRIGGER_LOGON_;
        ttkAtStartup: LKindCode := TASK_TRIGGER_BOOT_;
        ttkOnIdle: LKindCode := TASK_TRIGGER_IDLE_;
        ttkOnRegistration: LKindCode := TASK_TRIGGER_REGISTRATION_;
      end;

      var LT := LTask.Triggers.Create(LKindCode);

      if LTrig.Kind in [ttkOnce, ttkDaily, ttkWeekly, ttkMonthly] then
      begin
        LT.StartBoundary := ToTaskTime(LTrig.StartAt);
      end;

      case LTrig.Kind of
        ttkDaily:
          begin
            var LEvery := LTrig.DaysInterval;
            if LEvery = 0 then
            begin
              LEvery := 1;
            end;

            LT.DaysInterval := LEvery;
          end;

        ttkWeekly:
          begin
            var LEvery := LTrig.WeeksInterval;
            if LEvery = 0 then
            begin
              LEvery := 1;
            end;

            LT.WeeksInterval := LEvery;
            LT.DaysOfWeek := WeekDaysToMask(LTrig.WeekDays);
          end;

        ttkMonthly:
          begin
            LT.DaysOfMonth := MonthDaysToMask(LTrig.MonthDays);
            LT.MonthsOfYear := $0FFF;   // 열두 달 전부
          end;

        ttkAtLogon:
          if LTrig.UserId <> '' then
          begin
            LT.UserId := LTrig.UserId;
          end;
      end;

      if LTrig.DelayMinutes > 0 then
      begin
        // Boot/Logon/Registration 만 Delay 를 갖는다 — 없는 것에 쓰면 예외가 난다.
        if LTrig.Kind in [ttkAtLogon, ttkAtStartup, ttkOnRegistration] then
        begin
          LT.Delay := ToDuration(LTrig.DelayMinutes);
        end;
      end;

      if LTrig.RepeatEveryMinutes > 0 then
      begin
        LT.Repetition.Interval := ToDuration(LTrig.RepeatEveryMinutes);
        if LTrig.RepeatDurationMinutes > 0 then
        begin
          LT.Repetition.Duration := ToDuration(LTrig.RepeatDurationMinutes);
        end;
      end;
    end;

    // 동작
    for var LAct in ADef.Actions do
    begin
      var LA := LTask.Actions.Create(TASK_ACTION_EXEC_);
      LA.Path := LAct.Path;
      if LAct.Arguments <> '' then
      begin
        LA.Arguments := LAct.Arguments;
      end;

      if LAct.WorkingDirectory <> '' then
      begin
        LA.WorkingDirectory := LAct.WorkingDirectory;
      end;
    end;

    var LLogon := TASK_LOGON_INTERACTIVE_TOKEN_;
    case ADef.LogonKind of
      tlkS4U: LLogon := TASK_LOGON_S4U_;
      tlkPassword: LLogon := TASK_LOGON_PASSWORD_;
      tlkServiceAccount: LLogon := TASK_LOGON_SERVICE_ACCOUNT_;
    end;

    LTask.Principal.LogonType := LLogon;

    var LUser: OleVariant := '';
    var LPwd: OleVariant := '';
    if ADef.UserId <> '' then
    begin
      LUser := ADef.UserId;
    end;

    if ADef.LogonKind = tlkPassword then
    begin
      LPwd := ADef.Password;
    end;

    LFolder.RegisterTaskDefinition(ADef.Name, LTask, TASK_CREATE_OR_UPDATE_,
      LUser, LPwd, LLogon, '');
    Result := True;
  except
    on E: Exception do
    begin
      // 주의: 비밀번호는 절대 메시지에 싣지 않는다 — Fail 은 예외 메시지만 쓴다.
      Fail(Format('작업 %s 등록', [ADef.Name]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.RegisterXml(const AFullName, AXml: string;
  const ALogonKind: TSCTaskLogonKind; const AUserId, APassword: string): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, True, LFolder) then
  begin
    Exit(False);
  end;

  var LLogon := TASK_LOGON_INTERACTIVE_TOKEN_;
  case ALogonKind of
    tlkS4U: LLogon := TASK_LOGON_S4U_;
    tlkPassword: LLogon := TASK_LOGON_PASSWORD_;
    tlkServiceAccount: LLogon := TASK_LOGON_SERVICE_ACCOUNT_;
  end;

  try
    var LUser: OleVariant := '';
    var LPwd: OleVariant := '';
    if AUserId <> '' then
    begin
      LUser := AUserId;
    end;

    if ALogonKind = tlkPassword then
    begin
      LPwd := APassword;
    end;

    LFolder.RegisterTask(LName, AXml, TASK_CREATE_OR_UPDATE_, LUser, LPwd, LLogon, '');
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s XML 등록', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.Delete(const AFullName: string): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    LFolder.DeleteTask(LName, 0);
    Result := True;
  except
    on E: Exception do
    begin
      // 없는 것을 지우는 것은 실패가 아니다.
      if not Exists(AFullName) then
      begin
        FLastError := '';
        Exit(True);
      end;

      Fail(Format('작업 %s 삭제', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.Run(const AFullName, AArguments: string): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    var LTask := LFolder.GetTask(LName);

    // 주의: <b>인자를 변수로 넘기면 안 된다.</b> 델파이 후기 바인딩은 Variant <b>변수</b>를
    //   VT_BYREF 로 싸서 넘기는데, 작업 스케줄러는 그것을 DISP_E_TYPEMISMATCH
    //   (「형식이 일치하지 않습니다」)로 거절한다. 같은 호출이
    //   Run(Null) 리터럴로는 되고 Run(LArgs) 변수로는 실패한다.
    //   그래서 여기서 분기해 <b>값을 직접</b> 넘긴다.
    if AArguments = '' then
    begin
      LTask.Run(Null);
    end
    else
    begin
      LTask.Run(AArguments);
    end;

    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s 실행', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.Stop(const AFullName: string): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    LFolder.GetTask(LName).Stop(0);
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s 중지', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.SetEnabled(const AFullName: string; const AEnabled: Boolean): Boolean;
var
  LFolder: Variant;
  LFolderPath: string;
  LName: string;
begin
  FLastError := '';

  if not SplitPath(AFullName, LFolderPath, LName) then
  begin
    Exit(False);
  end;

  if not GetFolder(LFolderPath, False, LFolder) then
  begin
    Exit(False);
  end;

  try
    LFolder.GetTask(LName).Enabled := AEnabled;
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('작업 %s 사용 여부 변경', [AFullName]), E);
      Result := False;
    end;
  end;
end;

function TSCTaskScheduler.CreateFolder(const AFolder: string): Boolean;
var
  LFolder: Variant;
begin
  FLastError := '';
  Result := GetFolder(AFolder, True, LFolder);
end;

function TSCTaskScheduler.DeleteFolder(const AFolder: string): Boolean;
var
  LRoot: Variant;
begin
  FLastError := '';
  if not GetFolder('\', False, LRoot) then
  begin
    Exit(False);
  end;

  try
    LRoot.DeleteFolder(AFolder, 0);
    Result := True;
  except
    on E: Exception do
    begin
      Fail(Format('폴더 %s 삭제', [AFolder]), E);
      Result := False;
    end;
  end;
end;
{$ENDREGION}

end.
