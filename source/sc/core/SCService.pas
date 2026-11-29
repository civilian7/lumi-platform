/// <summary>
///   Windows 서비스 기반 클래스. 한 exe 를 <c>--service</c> · <c>--background</c> ·
///   <c>--console</c> · GUI 네 모습으로 돌리고, 같은 exe 를 이름을 달리해 여러
///   인스턴스로 등록할 수 있게 한다.
/// </summary>
/// <remarks>
///   주의: <c>Vcl.SvcMgr</c> 를 <b>쓰지 않는다</b> — 그 유닛의 <c>Application</c> 은
///   <c>Vcl.Forms.Application</c> 과 같은 이름이라, GUI 를 겸하는 exe 에서
///   <c>uses</c> 순서에 따라 조용히 다른 것이 잡힌다.
/// </remarks>
unit SCService;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Winapi.Windows,
  Winapi.WinSvc,
  SCService.EventLog,
  SCService.Types;
{$ENDREGION}

type
  TSCService = class;
  /// <summary><c>Run</c> 이 서비스 인스턴스를 만들 때 사용하는 클래스 참조.</summary>
  TSCServiceClass = class of TSCService;

  /// <summary><c>--install</c> 류 명령을 처리할 함수. <c>SCService.Install</c> 이 등록한다.</summary>
  TSCServiceCommandProc = function(AService: TSCService): Integer;

  /// <summary>Windows 서비스·백그라운드·콘솔 모드에서 워커의 시작과 정지를 관리하는 기반 컴포넌트.</summary>
  TSCService = class(TComponent)
  strict private
    class var FCurrent: TSCService;
  private
    FAcceptPause: Boolean;
    FBackgroundStop: THandle;
    FBaseName: string;
    FCheckPoint: DWORD;
    FConsoleAttached: Boolean;
    FConsoleInMode: DWORD;
    FConsoleTamed: Boolean;
    FDataDir: string;
    FDescription: string;
    FDisplayName: string;
    FEventLog: TSCEventLog;
    FInstance: string;
    FLastState: DWORD;
    FMode: TSCServiceMode;
    FServiceName: string;
    FSessionWnd: HWND;
    FStatusHandle: SERVICE_STATUS_HANDLE;
    FStopControl: Integer;
    FStopping: Integer;
    FStopEvent: TEvent;
    FStopTimeoutMs: Cardinal;
    FVendor: string;
    FWorker: TThread;
    FWorkerAbandoned: Integer;
    FWorkerFailed: Integer;

    procedure AdoptServiceName(const AName: string);
    procedure ApplyEnvironment;
    procedure AttachConsoleIfAny;
    procedure CreateSessionWindow;
    function  DetectMode: TSCServiceMode;
    procedure DestroySessionWindow;
    procedure NoteWorkerFailed;
    procedure PumpUntilStop;
    procedure ReportStatus(AState: DWORD; AExitCode: DWORD = NO_ERROR);
    procedure RequestStop(AControl: DWORD);
    procedure RestoreConsoleInput;
    procedure RunBackground;
    procedure RunConsole;
    procedure SignalBackgroundStop;
    procedure SignalStop;
    procedure StartWorker;
    procedure StopWorker;
    procedure TameConsoleInput;
  protected
    procedure DoContinue; virtual;
    procedure DoException(AException: Exception); virtual;
    procedure DoExecute; virtual;
    procedure DoPause; virtual;

    /// <summary>전원 상태가 바뀌었습니다(절전·최대 절전·깨어남 등, <c>PBT_*</c> 코드).</summary>
    /// <param name="AEvent"><c>PBT_*</c> 통지 코드.</param>
    /// <remarks>주의: SCM 스레드에서 불립니다 — <b>빨리 돌아와야</b> 합니다. 오래 걸리면
    ///   SCM 이 이 서비스에 다음 제어를 보내지 못하고 막힙니다.
    ///   주의: 이 통지는 광고 비트가 따로 없습니다 — <c>RegisterServiceCtrlHandlerEx</c> 로
    ///   등록한 서비스는 광고 없이도 이 통지를 받습니다(주의: 사양서 16.2절. 세션 전환과
    ///   비대칭이니 광고를 짐작으로 찾지 마십시오).</remarks>
    procedure DoPowerEvent(AEvent: DWORD); virtual;

    /// <summary>시스템 종료 직전(<c>PRESHUTDOWN</c>)에 불립니다.</summary>
    /// <remarks>주의: 해체(<c>InternalStop</c>)는 <b>부르는 쪽</b>이 이 훅 다음에 합니다 —
    ///   여기서 다시 부르지 마십시오.</remarks>
    procedure DoPreShutdown; virtual;

    /// <summary>세션이 바뀌었습니다(로그온·로그오프·잠금·해제 등, <c>WTS_*</c> 코드).</summary>
    /// <param name="AEvent"><c>WTS_*</c> 통지 코드.</param>
    /// <param name="ASessionId">그 세션의 id.</param>
    /// <remarks>주의: SCM 스레드에서 불립니다 — <b>빨리 돌아와야</b> 합니다(<c>DoPowerEvent</c>
    ///   와 같은 이유). 주의: 이 통지를 받으려면 <c>SERVICE_ACCEPT_SESSIONCHANGE</c> 광고와
    ///   핸들러의 <c>case</c> 가지가 <b>함께</b> 있어야 합니다 — 어느 하나만으로는
    ///   오지 않습니다(사양서 16.2절).</remarks>
    procedure DoSessionChange(AEvent: DWORD; ASessionId: DWORD); virtual;

    /// <summary>시스템 종료(<c>SHUTDOWN</c>)에 불립니다.</summary>
    /// <remarks>주의: <c>DoPreShutdown</c> 과 같은 계약입니다 — 해체는 부르는 쪽이 합니다.
    ///   <c>PRESHUTDOWN</c> 을 광고하는 동안 SCM 은 이 제어를 보내지 않습니다.</remarks>
    procedure DoShutdown; virtual;

    procedure DoStart; virtual;
    procedure DoStop; virtual;

    /// <summary>내부 — 시작 절차. 서비스·콘솔 양쪽이 이것을 지난다.</summary>
    procedure InternalStart;
    /// <summary>내부 — 정지 절차. 두 번 불려도 안전하다.</summary>
    procedure InternalStop;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>모드를 판별해 서비스·콘솔·명령을 처리합니다.</summary>
    /// <param name="AClass">앱의 서비스 클래스.</param>
    /// <returns>처리했으면 True(앱은 즉시 종료). False 면 GUI 로 계속 갑니다.</returns>
    class function  Run(AClass: TSCServiceClass): Boolean; static;
    /// <summary>
    ///   스스로 멈춘다 — 서비스 관리자의 정지·콘솔의 Ctrl+C 와 같은 길(DoStop 을 거쳐 끝난다). 어느 스레드에서 불러도 된다.
    ///   관리 API 의 종료처럼 프로세스 안에서 내리는 경우에 쓴다.
    /// </summary>
    procedure Stop;

    /// <summary>시작·정지가 길어질 때 checkpoint 를 올려 SCM 의 타임아웃을 미룹니다.</summary>
    /// <param name="AHintMs">앞으로 더 걸릴 것으로 보는 시간(밀리초).</param>
    /// <remarks>주의: 이것이 없으면 <c>DoStart</c> 가 30초를 넘길 때 SCM 이 프로세스를 죽인다.</remarks>
    procedure ReportPending(AHintMs: Cardinal);

    /// <summary>정지 신호를 기다립니다.</summary>
    /// <param name="ATimeoutMs">기다릴 시간(밀리초). <c>INFINITE</c> 면 정지까지 잡니다.</param>
    /// <returns>정지 요청이 왔으면 True, 시간이 다 됐으면 False.</returns>
    /// <remarks>주의: 워커는 <c>Sleep</c> 이 아니라 이것으로 잔다 — <c>Sleep</c> 이면 정지에
    ///   그 주기만큼 걸려 SCM 타임아웃에 걸린다.</remarks>
    function  WaitStop(ATimeoutMs: Cardinal): Boolean;

    /// <summary>모드에 맞는 출력 경로로 한 줄 씁니다(콘솔 또는 로그).</summary>
    /// <param name="AText">쓸 한 줄.</param>
    procedure WriteOut(const AText: string);

    /// <summary>지금 돌고 있는 서비스 인스턴스. GUI 모드에서는 nil 입니다.</summary>
    class property Current: TSCService read FCurrent;

    /// <summary>SCM 에 일시 정지를 받는다고 알릴지 여부. 1단계에서는 항상 False 입니다.</summary>
    /// <remarks>주의: <b>쓰기를 두지 않는다</b> — 켜면 <c>SERVICE_ACCEPT_PAUSE_CONTINUE</c> 를
    ///   광고하는데, 1단계의 <c>DoPause</c> 는 비어 있어 워커가 계속 돈다. 관리자가
    ///   일시 정지를 누르면 <c>SERVICE_PAUSED</c> 로 보고하면서 실제로는 멈추지 않은
    ///   서비스가 된다. 3단계에서 실제 구현과 함께 쓰기를 엽니다.</remarks>
    property AcceptPause: Boolean read FAcceptPause;
    /// <summary>인스턴스 접미어를 뺀 서비스 이름. 기본값은 exe 이름입니다.</summary>
    property BaseName: string read FBaseName write FBaseName;
    /// <summary>인스턴스별 데이터 폴더. 로그는 그 아래 <c>logs</c> 로 갑니다.</summary>
    property DataDir: string read FDataDir;
    /// <summary>서비스 관리자에 보일 설명.</summary>
    property Description: string read FDescription write FDescription;
    /// <summary>서비스 관리자에 보일 이름.</summary>
    property DisplayName: string read FDisplayName write FDisplayName;
    /// <summary><c>--instance=</c> 로 받은 인스턴스 이름. 기본 인스턴스는 빈 문자열입니다.</summary>
    property Instance: string read FInstance;
    /// <summary>커맨드라인으로 갈린 실행 모습.</summary>
    property Mode: TSCServiceMode read FMode;
    /// <summary>SCM 에 등록되는 실제 이름(<c>BaseName$Instance</c>).</summary>
    property ServiceName: string read FServiceName;
    /// <summary>정지 절차에 허용할 시간(밀리초).</summary>
    property StopTimeoutMs: Cardinal read FStopTimeoutMs write FStopTimeoutMs;
    /// <summary>데이터 폴더의 벤더 이름. 기본값 <c>FullBit</c>.</summary>
    property Vendor: string read FVendor write FVendor;
  end;

/// <summary>명령 처리기를 등록합니다 — <c>SCService.Install</c> 이 부릅니다.</summary>
/// <param name="AProc">처리기. nil 이면 명령 지원을 끕니다.</param>
procedure SCSetServiceCommandProc(AProc: TSCServiceCommandProc);

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  Winapi.Messages,
  SCLog,
  SCCommandLine;
{$ENDREGION}

type
  TSCServiceWorker = class(TThread)
  private
    FOwner: TSCService;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TSCService);
  end;

  // 주의: Delphi 13 RTL 에 WTSSESSION_NOTIFICATION 이 없다(Winapi.Windows.pas·
  //   Winapi.WinSvc.pas 전수 grep 으로 확인). SERVICE_CONTROL_SESSIONCHANGE
  //   의 lpEventData 가 가리키는 실제 구조체는 cbSize·dwSessionId 두 필드뿐이라
  //   dwSessionId 만 쓰는 최소 선언으로 대신한다.
  PSCWtsSessionNotification = ^TSCWtsSessionNotification;
  TSCWtsSessionNotification = record
    cbSize: DWORD;
    dwSessionId: DWORD;
  end;

const
  // 주의: RTL 의 Winapi.Windows 에 이 값이 없다 — 직접 적는다. 사람이 손으로 --service 를
  //   쳤을 때, 즉 SCM 에 붙지 못했을 때 StartServiceCtrlDispatcher 가 내는 코드다.
  ERROR_FAILED_SERVICE_CONTROLLER_CONNECT = 1063;

  // 시작이 길어질 때 SCM 에 「이만큼 더 걸린다」고 알리는 값(밀리초).
  // 주의: StopTimeoutMs 를 돌려 쓰지 않는다 — 그것은 앱이 정지 시한으로 바꾸는 값이라,
  //   정지를 짧게 잡은 앱이 시작 유예까지 함께 줄여 버리는 숨은 결합이 생긴다.
  SC_START_HINT_MS = 30000;

  // 백그라운드 모드의 메시지 전용 창(HWND_MESSAGE)이 등록하는 창 클래스 이름.
  // 프로세스마다 한 번만 만들고 지운다 — hInstance 가 프로세스별로 다르므로
  // 이름이 같아도 다른 프로세스의 등록과 충돌하지 않는다.
  SC_SESSION_WNDCLASS = 'SCService.SessionWnd';

// 주의: user32.dll 에 실제로 있는 API 이지만 Winapi.Windows.pas 전수 grep 으로
//   선언이 없음을 확인했다 — 직접 선언한다. Vista 이상에서 시스템 종료 UI 에
//   "정리하는 중입니다" 같은 사유를 보여 주고, 그 창을 내리지 않는 한 시스템이
//   이 프로세스를 좀 더 기다려 준다(WM_QUERYENDSESSION 참조).
function ShutdownBlockReasonCreate(hWnd: HWND; pwszReason: PWideChar): BOOL; stdcall;
  external 'user32.dll' name 'ShutdownBlockReasonCreate';
function ShutdownBlockReasonDestroy(hWnd: HWND): BOOL; stdcall;
  external 'user32.dll' name 'ShutdownBlockReasonDestroy';

var
  GCommandProc: TSCServiceCommandProc = nil;

  // 주의: 핸들러가 인스턴스를 만지는 동안 그것을 해제하지 못하게 막는 자물쇠다.
  //   OS·SCM 이 부르는 핸들러는 TSCService.Current 를 읽고 그 포인터를 역참조하는데,
  //   Assigned 검사와 역참조 사이에 메인 스레드가 Run 의 finally 에서 객체를 해제하면
  //   그대로 use-after-free 다. 검사 시점을 앞당기는 것으로는 창이 좁아질 뿐 닫히지
  //   않는다 — 핸들러가 「본문 전체」를 이 안에서 돌고, 소멸자가 Current 를 내릴 때
  //   같은 자물쇠를 잡으면 그때 비로소 닫힌다.
  GHandlerLock: TRTLCriticalSection;

procedure SCSetServiceCommandProc(AProc: TSCServiceCommandProc);
begin
  GCommandProc := AProc;
end;

function ConsoleCtrlHandler(ACtrlType: DWORD): BOOL; stdcall;
begin
  // 주의: Ctrl+C·Ctrl+Break·콘솔 닫힘·로그오프·시스템 종료를 전부 정지로 바꾼다.
  //   True 를 돌려주면 기본 처리(즉시 종료)를 막는다.
  //
  // 주의: 여기서는 「신호만」 준다 — 해체(DoStop·워커 join·Free)는 절대 하지 않는다.
  //   이 함수는 OS 가 끼워 넣은 「별개의 스레드」에서 돈다. 여기서 InternalStop 을
  //   부르면, 같은 이벤트에 깨어난 메인 스레드가 RunConsole 을 빠져나가 Run 의
  //   finally 에서 객체를 해제하는 동안 이 스레드가 그 객체를 계속 만진다 —
  //   이미 해제된 FStopEvent·FWorker 를 건드리고, 워커의 except 가 그 AV 를
  //   조용히 삼켜 「아무 흔적 없이」 끝난다. 해체는 메인 스레드 한 곳에서만 한다.
  Result := True;

  // 주의: 자물쇠 안에서 읽고 안에서 다 쓴다 — 밖으로 들고 나가면 그 포인터가 언제
  //   해제될지 알 수 없다(GHandlerLock 선언부 참조).
  Winapi.Windows.EnterCriticalSection(GHandlerLock);
  try
    var LService := TSCService.Current;

    if Assigned(LService) then
    begin
      LService.SignalStop;
    end;
  finally
    Winapi.Windows.LeaveCriticalSection(GHandlerLock);
  end;
end;

function SessionWndProc(AWnd: HWND; AMsg: UINT; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
begin
  // 주의: 이 창은 별개의 OS 스레드가 아니라 우리 자신의 메시지 펌프(PumpUntilStop) 가
  //   도는 스레드에서만 불린다. 그래도 콘솔·SCM 핸들러와 같은 규칙을 지킨다 — 여기서
  //   InternalStop 을 직접 부르지 않고 신호만 준다. PumpUntilStop 은 DispatchMessage
  //   를 부르는 도중이라, 그 안에서 StopWorker 의 WaitForSingleObject 처럼 오래
  //   걸리는 일을 하면 메시지 처리 자체가 막힌다 — 신호만 주고 물러나야 주 흐름
  //   (RunBackground)이 안전하게 정리한다.
  try
    case AMsg of
      Winapi.Messages.WM_QUERYENDSESSION:
      begin
        try
          TSCLog.Instance.Warn('시스템 종료 요청을 받았습니다 — 정리 후 종료합니다.', 'SVC');
        except
          // 로깅 실패로 종료 응답을 막지 않는다.
        end;

        // 주의: 정리(InternalStop → DoStop → 워커 join)가 StopTimeoutMs(기본 30초)까지
        //   걸릴 수 있다 — Windows 의 기본 응답 대기(수 초)보다 길 수 있어 사유를
        //   걸어 시간을 번다. RTL 에 선언이 없어 이 유닛 위에서 직접 선언했다
        //   (Winapi.Windows 의 것이 아니라 이 유닛 스코프의 함수다).
        ShutdownBlockReasonCreate(AWnd, '서비스를 안전하게 정지하는 중입니다.');

        Winapi.Windows.EnterCriticalSection(GHandlerLock);
        try
          var LService := TSCService.Current;

          if Assigned(LService) then
          begin
            LService.SignalBackgroundStop;
          end;
        finally
          Winapi.Windows.LeaveCriticalSection(GHandlerLock);
        end;

        Exit(1);   // TRUE — 세션 종료를 막지 않는다(RTL 에 BOOL 상수가 없어 그대로 1).
      end;

      Winapi.Messages.WM_ENDSESSION:
      begin
        // 주의: 세션이 실제로 끝나는 참(AWParam<>0)이면 신호를 한 번 더 준다 — 무해하다
        //   (SignalBackgroundStop 은 두 번 불려도 안전하다). QUERYENDSESSION 을 못
        //   받고 곧장 여기로 오는 경로(다른 앱이 한 번 취소했다가 종료가 재개되는
        //   등)를 대비한다.
        if AWParam <> 0 then
        begin
          Winapi.Windows.EnterCriticalSection(GHandlerLock);
          try
            var LService := TSCService.Current;

            if Assigned(LService) then
            begin
              LService.SignalBackgroundStop;
            end;
          finally
            Winapi.Windows.LeaveCriticalSection(GHandlerLock);
          end;
        end;

        Exit(0);
      end;
    end;
  except
    on E: Exception do
    begin
      // 주의: 창 프로시저 밖으로 예외를 내보내지 않는다 — Windows 가 부르는 콜백이다
      //   (ServiceHandlerEx 의 같은 이유와 같은 처방).
      try
        TSCLog.Instance.Error(Format('세션 메시지 처리 중 예외: %s: %s',
          [E.ClassName, E.Message]), 'SVC');
      except
        // 기록마저 실패하면 할 수 있는 것이 없다.
      end;

      Exit(0);
    end;
  end;

  Result := Winapi.Windows.DefWindowProc(AWnd, AMsg, AWParam, ALParam);
end;

function ServiceHandlerEx(ACtrl: DWORD; AEventType: DWORD; AEventData: LPVOID;
  AContext: LPVOID): DWORD; stdcall;
begin
  Result := NO_ERROR;

  // 주의: 콘솔 핸들러와 같은 규칙이다 — 정지 계열은 여기서 해체하지 않고 신호만 준다.
  //   이 함수는 SCM 이 만든 별개의 스레드에서 돈다. 여기서 InternalStop 을 부르면
  //   같은 이벤트에 깨어난 서비스 스레드가 ServiceMainProc 을 빠져나가고,
  //   StartServiceCtrlDispatcher 가 돌아온 Run 의 finally 가 객체를 해제하는 동안
  //   이 스레드는 그 객체를 계속 만진다 — 이미 해제된 FStopEvent·FWorker 를 건드리고
  //   워커의 except 가 그 AV 를 삼켜 아무 흔적 없이 끝난다.
  //
  // 주의: 그리고 신호만 주더라도 인스턴스를 「잡아 두어야」 한다. 워커가 예외로 죽어
  //   NoteWorkerFailed 가 동시에 신호를 주면, 이쪽이 ReportStatus 안에 있는 사이
  //   서비스 스레드가 해체를 마치고 나갈 수 있다. 자물쇠가 그 창을 닫는다.
  Winapi.Windows.EnterCriticalSection(GHandlerLock);
  try
    var LService := TSCService.Current;

    if not Assigned(LService) then
    begin
      Exit;
    end;

    // 주의: 예외를 이 함수 밖으로 내보내지 않는다. 여기는 SCM 이 부르는 stdcall 콜백이라
    //   예외가 새면 우리 것이 아닌 프레임을 되감는다. 무엇보다 DoPause·DoSessionChange·
    //   DoPowerEvent 는 앱이 재정의하는 자리라, 남의 코드가 낸 예외가 SCM 스레드로
    //   올라가는 길이 된다. 삼키되 반드시 기록한다 — 이 함수 위 주석이 경계하는
    //   「아무 흔적 없이 끝난다」를 여기서 되풀이하지 않기 위해서다.
    try
      case ACtrl of
        SERVICE_CONTROL_STOP,
        SERVICE_CONTROL_PRESHUTDOWN,
        SERVICE_CONTROL_SHUTDOWN:
        begin
          LService.RequestStop(ACtrl);
        end;

        SERVICE_CONTROL_PAUSE:
        begin
          LService.DoPause;
          LService.ReportStatus(SERVICE_PAUSED);
        end;

        SERVICE_CONTROL_CONTINUE:
        begin
          LService.DoContinue;
          LService.ReportStatus(SERVICE_RUNNING);
        end;

        SERVICE_CONTROL_INTERROGATE:
        begin
          LService.ReportStatus(LService.FLastState);
        end;

        // 주의: 여기서도 정리하지 않는다 — 위 STOP 계열과 같은 스레드 안이다.
        //   가상 메서드만 부르고 즉시 반환한다. 앱이 그 안에서 오래 걸면 이 스레드가
        //   SCM 이 다음 제어를 보낼 창을 막는다(XML doc 에도 적었다).
        SERVICE_CONTROL_SESSIONCHANGE:
        begin
          var LSessionId: DWORD := 0;

          // 주의: lpEventData 는 SESSIONCHANGE 에서만 의미가 있는 포인터다 — 역참조 전에
          //   반드시 nil 검사한다(다른 제어와 뒤섞여 오는 상황을 짐작만으로 배제하지 않는다).
          if Assigned(AEventData) then
          begin
            LSessionId := PSCWtsSessionNotification(AEventData)^.dwSessionId;
          end;

          LService.DoSessionChange(AEventType, LSessionId);
        end;

        SERVICE_CONTROL_POWEREVENT:
        begin
          LService.DoPowerEvent(AEventType);
        end;
      else
        begin
          Result := ERROR_CALL_NOT_IMPLEMENTED;
        end;
      end;
    except
      on E: Exception do
      begin
        // 주의: 기록 자체도 감싼다 — SCLog 의 구독자 디스패치에는 except 가 없어
        //   구독자가 던지면 그 예외가 여기로 올라온다. 그러면 예외를 막으려던
        //   자리가 예외를 내보내는 자리가 된다.
        try
          TSCLog.Instance.Error(Format('제어 %d 처리 중 예외: %s: %s',
            [ACtrl, E.ClassName, E.Message]), 'SVC');
        except
          // 기록에마저 실패하면 할 수 있는 것이 없다 — 콜백 밖으로는 내보내지 않는다.
        end;
      end;
    end;
  finally
    Winapi.Windows.LeaveCriticalSection(GHandlerLock);
  end;
end;

procedure ServiceMainProc(AArgc: DWORD; AArgv: PLPWSTR); stdcall;
begin
  var LService := TSCService.Current;

  if not Assigned(LService) then
  begin
    Exit;
  end;

  var LAdoptFailed := False;

  // 주의: SCM 이 준 이름이 진실이다. SERVICE_WIN32_OWN_PROCESS 에서는 디스패치
  //   테이블의 이름이 무시되고, 실제로 시작한 서비스 이름이 argv[0] 으로 온다.
  //   커맨드라인의 --instance 를 믿으면 A 인스턴스가 B 의 로그·설정을 덮어쓴다.
  if (AArgc > 0) and (AArgv <> nil) then
  begin
    var LFromScm := string(PWideChar(AArgv^));

    if (LFromScm <> '') and not SameText(LFromScm, LService.ServiceName) then
    begin
      var LOldName := LService.ServiceName;

      // 주의: 이 블록도 감싼다 — AdoptServiceName 은 ApplyEnvironment 를 거쳐 폴더를
      //   만들고 로그 경로를 옮기며, 그 어느 줄도 예외를 던질 수 있다. 여기는
      //   RegisterServiceCtrlHandlerEx 「앞」이라, 예외가 새면 stdcall 경계를 넘어
      //   SCM 프레임으로 들어가고 상태를 단 한 번도 보고하지 못한 채 서비스가
      //   START_PENDING 에 붙박인다 — SCM 타임아웃까지 아무도 이유를 모른다.
      //   그래서 나가지 않고 표식만 세워, 핸들러를 등록한 뒤 「실패로 멈췄다」를
      //   제대로 보고한다.
      // 주의: 이름을 갈아 끼운 「다음에」 로그를 남긴다 — 먼저 적으면 아직 옛 인스턴스의
      //   로그 폴더가 잡혀 있어, 정작 운영자가 열어 볼 새 인스턴스의 로그에는 이
      //   경고가 남지 않는다.
      try
        LService.AdoptServiceName(LFromScm);
        TSCLog.Instance.Warn(Format('서비스 이름이 어긋납니다 — SCM "%s", 커맨드라인 "%s". ' +
          'SCM 을 따릅니다.', [LFromScm, LOldName]), 'SVC');
      except
        on E: Exception do
        begin
          LAdoptFailed := True;

          // 주의: DoException 은 앱이 재정의하는 자리이고 기본 구현도 로그를 만진다 —
          //   그것마저 던지면 처음 문제와 똑같이 stdcall 경계를 넘는다. 표식은
          //   이미 세웠으니 「알리기에 실패하는 것」까지만 감수한다.
          try
            LService.DoException(E);
          except
            on E2: Exception do
            begin
              Winapi.Windows.OutputDebugString(PChar('SCService: ' + E2.Message));
            end;
          end;
        end;
      end;
    end;
  end;

  LService.FStatusHandle := Winapi.WinSvc.RegisterServiceCtrlHandlerEx(
    PChar(LService.ServiceName), @ServiceHandlerEx, nil);

  if LService.FStatusHandle = 0 then
  begin
    TSCLog.Instance.Error(Format('제어 핸들러를 등록하지 못했습니다 (오류 %d).',
      [Winapi.Windows.GetLastError]), 'SVC');

    Exit;
  end;

  // 이름 채택이 실패했으면 시작하지 않는다 — 핸들러를 먼저 등록한 것은 오직 이
  // 실패를 SCM 에 알리기 위해서다.
  if LAdoptFailed then
  begin
    // 주의: 보고를 먼저 한다 — 로그가 던지더라도 SCM 은 이미 답을 받은 뒤여야 한다.
    LService.ReportStatus(SERVICE_STOPPED, ERROR_PROCESS_ABORTED);
    TSCLog.Instance.Error('서비스 이름을 SCM 이 준 것으로 바꾸지 못해 시작을 중단합니다.', 'SVC');

    Exit;
  end;

  // 주의: 이벤트 로그 소스는 서비스 이름이 최종 확정된 「다음」에 연다 — 위의
  //   AdoptServiceName 이 이름을 바꿀 수 있고, 소스 이름은 이벤트 뷰어의 「원본」
  //   열에 그대로 나가므로 옛 이름으로 열면 엉뚱한 소스가 등록된다.
  //   주의: 서비스 모드에서만 만든다 — ServiceMainProc 은 StartServiceCtrlDispatcher 를
  //   통해서만 불리므로(Run 의 smService 갈래), 여기서 만드는 것 자체가 이미
  //   「서비스 모드 전용」이다. 콘솔·GUI 모드에서는 이 프로시저가 아예 돌지 않아
  //   FEventLog 는 nil 로 남는다(DoException 이 그것으로 콘솔·GUI 를 가른다).
  //   주의: 해제도 이 프로시저(= SCM 이 만든 서비스 스레드) 안에서만 한다 — 아래
  //   finally. TSCService.Destroy(메인 스레드, StartServiceCtrlDispatcher 가
  //   돌아온 뒤)까지 들고 가지 않는 것은, 그러면 이 스레드가 이미 끝낸 객체를
  //   메인 스레드가 다시 만지는 모양이 되어 1단계에서 겪은 use-after-free 패턴을
  //   그대로 반복하기 때문이다 — 만든 스레드가 그대로 닫는 것이 가장 좁은 창이다.
  LService.FEventLog := TSCEventLog.Create(LService.ServiceName);
  try
    LService.ReportStatus(SERVICE_START_PENDING);

    try
      LService.InternalStart;
      LService.ReportStatus(SERVICE_RUNNING);

      if Assigned(LService.FEventLog) then
      begin
        LService.FEventLog.Write(sleStart,
          Format('%s 서비스가 시작됐습니다.', [LService.ServiceName]));
      end;
    except
      on E: Exception do
      begin
        // 주의: DoException 이 이미 sleException(ID 4)을 남긴다 — 아래 sleStartFail(ID 3)이
        //   더해져 이벤트 뷰어에 두 줄이 남는 것은 의도다. ID 4 는 예외 자체를,
        //   ID 3 은 「그래서 서비스가 시작되지 못했다」를 말한다. 운영자가 시작
        //   실패만 걸러 보려면 ID 3 이 필요하고, 원인을 보려면 ID 4 가 필요하다.
        LService.DoException(E);

        if Assigned(LService.FEventLog) then
        begin
          LService.FEventLog.Write(sleStartFail,
            Format('서비스 시작에 실패했습니다: %s: %s', [E.ClassName, E.Message]));
        end;

        // 주의: DoStart 는 성공하고 그 뒤(StartWorker 등)에서 터졌을 수 있다 — 그냥 나가면
        //   DoStop 이 영영 불리지 않아 DoStart 가 잡은 것이 프로세스 종료까지 남는다.
        //   InternalStop 은 두 번 불려도 안전하다.
        try
          LService.InternalStop;
        except
          on E2: Exception do
          begin
            LService.DoException(E2);
          end;
        end;

        // 시작에 실패한 것은 정상 정지가 아니다 — SCM 에 그렇게 알린다.
        LService.ReportStatus(SERVICE_STOPPED, ERROR_PROCESS_ABORTED);

        Exit;
      end;
    end;

    // 주의: ServiceMain 이 돌아오면 서비스가 끝난 것으로 간주된다 — 정지까지 여기서 머문다.
    //   워커가 예외로 죽어도 NoteWorkerFailed 가 이 대기를 깨우므로, SCM 이 「실행 중」인
    //   빈 껍데기를 붙잡고 있는 일은 없다.
    LService.WaitStop(INFINITE);
    LService.ReportStatus(SERVICE_STOP_PENDING);

    // 주의: 해체는 이 스레드에서만 한다(위 핸들러 주석 참조).
    var LControl := DWORD(System.SyncObjs.TInterlocked.CompareExchange(LService.FStopControl, 0, 0));

    // 주의: 해체 전체를 감싼다. DoPreShutdown·DoShutdown·DoStop 은 앱이 재정의하는 자리이고
    //   StopWorker 의 LWorker.Free 도 터질 수 있다. 여기서 예외가 새면 stdcall 경계를
    //   넘어 SCM 프레임으로 들어가고, 아래 ReportStatus(STOPPED) 는 실행되지 않는다 —
    //   서비스가 STOP_PENDING 에 붙박인다. PRESHUTDOWN 이었다면 그 타임아웃이 다 갈
    //   때까지 「시스템 종료가 멎는다」.
    try
      case LControl of
        SERVICE_CONTROL_PRESHUTDOWN:
        begin
          LService.DoPreShutdown;
        end;

        // 주의: PRESHUTDOWN 을 광고했으므로 실제로는 이 길로 오지 않는다(SCM 은 둘 중
        //   PRESHUTDOWN 만 보낸다). 그래도 남겨 둔다 — 광고를 끄면 곧 살아나는 길이다.
        SERVICE_CONTROL_SHUTDOWN:
        begin
          LService.DoShutdown;
        end;
      end;

      // 주의: 해체는 어느 갈래로 왔든 「부르는 쪽」이 한다. 훅이 스스로 InternalStop 을
      //   부르면 두 훅의 계약이 갈리고, inherited 없이 재정의한 앱에서 정리가 통째로
      //   사라진다 — 컴파일도 되고 로그도 조용해 아무도 모른다.
      //   InternalStop 은 두 번 불려도 안전하므로 겹쳐도 해가 없다.
      LService.InternalStop;
    except
      on E: Exception do
      begin
        LService.DoException(E);
      end;
    end;

    var LExitCode: DWORD := NO_ERROR;

    if System.SyncObjs.TInterlocked.CompareExchange(LService.FWorkerFailed, 0, 0) <> 0 then
    begin
      TSCLog.Instance.Error('워커가 처리되지 않은 예외로 끝나 서비스를 정지합니다.', 'SVC');
      System.ExitCode := SC_SVC_FAIL;

      // 주의: 정상 정지로 보고하면 SCM 은 이것을 「운영자가 세운 서비스」와 구별하지
      //   못한다 — 복구 동작이 걸려 있어도 돌지 않고 이벤트 로그도 평온해 보인다.
      //   1067 은 SCM 자신이 「예기치 않게 끝남」에 쓰는 코드다.
      LExitCode := ERROR_PROCESS_ABORTED;
    end;

    // 주의: SERVICE_STOPPED 를 보고하기 「전」에 남긴다 — 그 보고 다음부터 SCM 은
    //   이 프로세스를 끝난 것으로 볼 수 있다. 순서가 뒤집히면 정지 사건이
    //   아예 남지 않을 수 있다.
    if Assigned(LService.FEventLog) then
    begin
      LService.FEventLog.Write(sleStop, Format('%s 서비스가 정지합니다.', [LService.ServiceName]));
    end;

    LService.ReportStatus(SERVICE_STOPPED, LExitCode);
  finally
    // 주의: 워커를 버렸으면 이벤트 로그도 일부러 흘린다 — Destroy 가 FStopEvent 에
    //   대해 내린 것과 같은 판단이다. 버려진 워커가 나중에 예외로 죽으면
    //   DoException 이 FEventLog 를 읽는데, 그 Assigned 검사는 검사와 사용 사이에
    //   창이 있어 막지 못한다(TOCTOU). 끝나 가는 프로세스에서 이벤트 소스 핸들
    //   하나를 흘리는 편이 접근 위반보다 훨씬 싸다.
    if System.SyncObjs.TInterlocked.CompareExchange(LService.FWorkerAbandoned, 0, 0) = 0 then
    begin
      FreeAndNil(LService.FEventLog);
    end;
  end;
end;

{$REGION 'TSCServiceWorker'}

constructor TSCServiceWorker.Create(AOwner: TSCService);
begin
  FOwner := AOwner;
  inherited Create(False);
end;

procedure TSCServiceWorker.Execute;
begin
  NameThreadForDebugging('SCService.Worker');
  try
    FOwner.DoExecute;
  except
    on E: Exception do
    begin
      FOwner.DoException(E);

      // 주의: 워커가 예외로 끝났으면 「스스로 정지를 걸어야」 한다 — 그러지 않으면
      //   RunConsole 의 WaitFor(INFINITE) 가 영원히 깨지 않아 일은 죽고 프로세스만
      //   산 채로 남는다(서비스로 돌 때는 SCM 이 계속 「실행 중」으로 본다).
      FOwner.NoteWorkerFailed;
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCService'}

constructor TSCService.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FBaseName := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
  FDisplayName := FBaseName;
  FVendor := 'FullBit';
  FStopTimeoutMs := 30000;
  FStopEvent := TEvent.Create(nil, True, False, '');
end;

destructor TSCService.Destroy;
begin
  // 주의: Current 를 「가장 먼저」 내린다 — 핸들러가 이 객체에 닿는 유일한 통로라,
  //   해체를 시작하기 전에 끊어야 한다. 맨 뒤에 두면 창이 가장 넓다.
  //
  // 주의: 그리고 자물쇠 안에서 내린다. 이것이 use-after-free 를 「좁히는」 것이 아니라
  //   「닫는」 지점이다 — 핸들러는 본문 전체를 같은 자물쇠 안에서 돌므로, 여기를
  //   빠져나온 시점에는 (1) 진행 중이던 핸들러가 이미 끝났고 (2) 이후에 들어오는
  //   핸들러는 nil 을 본다. 둘 다여야 닫힌다.
  Winapi.Windows.EnterCriticalSection(GHandlerLock);
  try
    if FCurrent = Self then
    begin
      FCurrent := nil;
    end;
  finally
    Winapi.Windows.LeaveCriticalSection(GHandlerLock);
  end;

  // 주의: join 하기 전에 신호부터 준다 — 시작만 하고 정지하지 않은 서비스를 해제하면
  //   워커는 WaitStop(INFINITE) 에서 자고 있고 StopWorker 의 WaitFor 가 그대로 멎는다.
  SignalStop;
  StopWorker;

  // 주의: 워커를 버렸으면 이벤트를 일부러 흘린다. 버려진 워커는 십중팔구
  //   WaitStop → FStopEvent.WaitFor 안에 있고, 여기서 해제하면 그 스레드가 해제된
  //   객체를 읽는다 — WaitStop 의 Assigned 검사는 검사와 사용 사이에 창이 있어
  //   막지 못한다(TOCTOU). 어차피 끝나 가는 프로세스에서 커널 핸들 하나를 흘리는
  //   편이 접근 위반보다 훨씬 싸다.
  // 주의: 남는 위험 하나는 이것으로도 닫히지 않는다 — 버려진 워커는 FOwner(이 객체)를
  //   거쳐 FStopEvent 를 읽으므로, 객체 자체가 사라지는 것은 그대로다. 완전히
  //   닫으려면 생존 표식(ISCAliveToken 류)이 필요하고 그것은 이 단계 밖이다.
  if System.SyncObjs.TInterlocked.CompareExchange(FWorkerAbandoned, 0, 0) = 0 then
  begin
    FreeAndNil(FStopEvent);
  end;

  // 출력이 모두 끝난 뒤에 되돌린다 — 부모 콘솔은 우리 것이 아니다.
  RestoreConsoleInput;

  inherited Destroy;
end;

procedure TSCService.AdoptServiceName(const AName: string);
begin
  FServiceName := AName;

  var LPos := Pos('$', AName);

  if LPos > 0 then
  begin
    FBaseName := Copy(AName, 1, LPos - 1);
    FInstance := Copy(AName, LPos + 1);
  end
  else
  begin
    FBaseName := AName;
    FInstance := '';
  end;

  // 데이터 폴더·로그 경로가 새 이름을 따라가야 한다.
  ApplyEnvironment;
end;

procedure TSCService.ApplyEnvironment;
begin
  // 주의: 서비스의 작업 디렉터리는 C:\Windows\System32 다 — 상대 경로가 전부 어긋난다.
  System.SysUtils.SetCurrentDir(ExtractFilePath(ParamStr(0)));

  // 주의: 보이지 않는 창에 프로세스가 붙잡히는 것을 막는다. 서비스에서 오류 대화상자가
  //   뜨면 아무도 닫을 수 없고 서비스는 멈춘 채로 남는다.
  if FMode <> smNone then
  begin
    Winapi.Windows.SetErrorMode(SEM_FAILCRITICALERRORS or SEM_NOGPFAULTERRORBOX);
  end;

  FDataDir := SCServiceDataDir(FVendor, FBaseName, FInstance, FMode);

  // 주의: TDirectory.CreateDirectory 는 실패를 예외로 알린다. 이 함수는 Run 의 모든
  //   모드가 지나는 길목이고 Run 에는 except 가 없다(try..finally 뿐) — 여기서
  //   예외가 새면 --status·--list 처럼 폴더가 필요하지도 않은 명령까지 .dpr 로
  //   빠져나가 종료 코드 없이 예외 대화상자가 뜬다. 서비스 모드라면 그 대화상자를
  //   아무도 닫을 수 없다. 그래서 로그만 남기고 계속 간다.
  var LDataDirOk := True;

  try
    TDirectory.CreateDirectory(FDataDir);
  except
    on E: Exception do
    begin
      LDataDirOk := False;
      TSCLog.Instance.Error(Format('데이터 폴더를 만들지 못했습니다: %s (%s: %s)',
        [FDataDir, E.ClassName, E.Message]), 'SVC');
    end;
  end;

  // 주의: 서비스(LocalSystem)로 돌 때는 %ProgramData% 아래 앱 폴더를 잠근다 — 일반 사용자가 먼저 만들어 둔 폴더·
  //   연결 지점을 그대로 믿으면 그 사용자가 고른 곳에 쓰고 읽는다(SCSecureServiceDataTree).
  if LDataDirOk and (FMode = smService) then
  begin
    var LError: string;
    // 데이터 폴더는 <앱>\instances\<인스턴스> — 두 단계 위가 앱 폴더다.
    if not SCSecureServiceDataTree(ExtractFileDir(ExtractFileDir(FDataDir)), FDataDir, LError) then
    begin
      LDataDirOk := False;
      TSCLog.Instance.Error(LError, 'SVC');
    end;
  end;

  // 주의: 로그를 인스턴스 폴더로 강제한다 — 기본값을 그대로 두면 LocalSystem 에서
  //   …\config\systemprofile\… 로 가 사람이 찾지 못한다.
  // 주의: 폴더를 못 만들었으면 옮기지 않는다 — 못 쓰는 곳을 가리키게 하면 그 뒤의
  //   진단 문장까지 함께 사라진다. 기본 경로에라도 남는 편이 낫다.
  if LDataDirOk and (FMode in [smService, smConsole, smBackground]) then
  begin
    TSCLog.Instance.LogDir := TPath.Combine(FDataDir, 'logs');
  end;
end;

procedure TSCService.AttachConsoleIfAny;
begin
  // 주의: 두 번 불려도 안전해야 한다 — 이미 콘솔에 붙은 채로 AttachConsole 을 부르면
  //   ERROR_ACCESS_DENIED 로 실패하고, 이어지는 AllocConsole 도 「이미 있다」로
  //   실패해 FConsoleAttached 가 True 에서 False 로 내려간다. 붙어 있는데
  //   없다고 판단해, 그 뒤의 출력이 통째로 로그로 새는 조용한 결함이 된다.
  if FConsoleAttached then
  begin
    Exit;
  end;

  // 콘솔을 이미 가진 채 시작했을 수도 있다(승격된 자식이 부모 콘솔을 물려받는 경우).
  if Winapi.Windows.GetConsoleWindow <> 0 then
  begin
    FConsoleAttached := True;

    Exit;
  end;

  // 주의: APPTYPE 은 GUI 다 — 그래서 콘솔이 없다. --console 일 때 부모 콘솔에 붙어야
  //   출력이 보인다. 반대로 APPTYPE 을 CONSOLE 로 빌드하면 SCM 이 띄울 때 콘솔이
  //   없어 WriteLn 이 I/O 오류로 죽는다.
  // 주의: 여기를 { } 주석으로 적지 말 것 — 안에 컴파일러 지시어 모양의 중괄호를 쓰면
  //   그 } 가 주석을 끝내 버려 뒷줄이 통째로 코드로 읽힌다.
  FConsoleAttached := Winapi.Windows.AttachConsole(ATTACH_PARENT_PROCESS);

  if not FConsoleAttached then
  begin
    FConsoleAttached := Winapi.Windows.AllocConsole;
  end;
end;

procedure TSCService.CreateSessionWindow;
begin
  var LClass: Winapi.Windows.TWndClass;
  FillChar(LClass, SizeOf(LClass), 0);
  LClass.lpfnWndProc := @SessionWndProc;
  LClass.hInstance := HInstance;
  LClass.lpszClassName := SC_SESSION_WNDCLASS;

  if Winapi.Windows.RegisterClass(LClass) = 0 then
  begin
    TSCLog.Instance.Warn(Format('세션 메시지 창 클래스를 등록하지 못했습니다 (오류 %d).',
      [Winapi.Windows.GetLastError]), 'SVC');

    Exit;
  end;

  // 주의: 보이지 않는 최상위 창이다(WS_VISIBLE 없음). 콘솔이 없는 백그라운드 모드가
  //   WM_QUERYENDSESSION/WM_ENDSESSION 을 받을 유일한 통로다(SetConsoleCtrlHandler 는 콘솔이 있어야 동작한다).
  // 주의: HWND_MESSAGE(메시지 전용 창)로 만들면 안 된다 — 최상위 창이 아니라 로그오프·종료 알림이 오지 않아,
  //   DoStop 없이 죽어 로그와 상태가 비워지지 않았다.
  FSessionWnd := Winapi.Windows.CreateWindowEx(WS_EX_TOOLWINDOW, SC_SESSION_WNDCLASS, nil, WS_POPUP,
    0, 0, 0, 0, 0, 0, HInstance, nil);

  if FSessionWnd = 0 then
  begin
    TSCLog.Instance.Warn(Format('세션 메시지 창을 만들지 못했습니다 (오류 %d).',
      [Winapi.Windows.GetLastError]), 'SVC');

    Winapi.Windows.UnregisterClass(SC_SESSION_WNDCLASS, HInstance);
  end;
end;

procedure TSCService.DestroySessionWindow;
begin
  if FSessionWnd = 0 then
  begin
    Exit;
  end;

  // 주의: 사유를 걸어 뒀으면 반드시 내린다 — 문서화된 필수 사항은 아니지만, 다음
  //   시스템 종료 UI 에 낡은 문구가 남는 것을 막는 대칭 처리다.
  ShutdownBlockReasonDestroy(FSessionWnd);
  Winapi.Windows.DestroyWindow(FSessionWnd);
  FSessionWnd := 0;
  Winapi.Windows.UnregisterClass(SC_SESSION_WNDCLASS, HInstance);
end;

function TSCService.DetectMode: TSCServiceMode;
begin
  var LCmd := TSCCommandLine.Instance;

  if LCmd.HasFlag('service') then
  begin
    Exit(smService);
  end;

  // 주의: 일회성 명령이 실행 모드보다 <b>앞</b>이다. --console 이 먼저면
  //   `--stop --console` 이 정지 대신 <b>새 콘솔 인스턴스를 띄운다</b> — 「정지시키면서
  //   출력을 보겠다」는 가장 자연스러운 조합이 정반대로 동작한다.
  //   주의: --service 만 이보다 앞이다. 그것은 사용자가 치는 것이 아니라 SCM 이 넘기는 것이라,
  //   무엇과 함께 오든 서비스로 도는 것이 맞다.
  for var LName in TArray<string>.Create('install', 'uninstall', 'start', 'stop',
    'restart', 'status', 'list') do
  begin
    if LCmd.HasFlag(LName) then
    begin
      Exit(smCommand);
    end;
  end;

  if LCmd.HasFlag('background') then
  begin
    Exit(smBackground);
  end;

  if LCmd.HasFlag('console') then
  begin
    Exit(smConsole);
  end;

  Result := smNone;
end;

procedure TSCService.DoContinue;
begin
end;

procedure TSCService.DoException(AException: Exception);
begin
  var LText := Format('처리되지 않은 예외: %s: %s', [AException.ClassName, AException.Message]);

  TSCLog.Instance.Error(LText, 'SVC');

  // 주의: 서비스 모드에서만 연다 — FEventLog 는 ServiceMainProc 이 서비스 이름을
  //   확정한 뒤에만 만들고, 콘솔·GUI 모드에서는 계속 nil 로 남는다. 이 자리가
  //   그 두 모드를 가르는 유일한 문이다(이름 채택 실패 등 FEventLog 생성 전에
  //   이 메서드가 불리는 경로도 있어 Assigned 검사가 필수다).
  if Assigned(FEventLog) then
  begin
    FEventLog.Write(sleException, LText);
  end;
end;

procedure TSCService.DoExecute;
begin
  // 기본은 정지까지 잔다 — 루프를 돌 앱만 재정의한다. 스레드를 늘 만들어 두면
  // 정지 신호 처리가 한 곳으로 모인다.
  WaitStop(INFINITE);
end;

procedure TSCService.DoPause;
begin
end;

procedure TSCService.DoPowerEvent(AEvent: DWORD);
begin
end;

procedure TSCService.DoPreShutdown;
begin
end;

procedure TSCService.DoSessionChange(AEvent: DWORD; ASessionId: DWORD);
begin
end;

procedure TSCService.DoShutdown;
begin
end;

procedure TSCService.DoStart;
begin
end;

procedure TSCService.DoStop;
begin
end;

procedure TSCService.InternalStart;
begin
  // 주의: FStopping 도 함께 되돌린다 — 이벤트만 리셋하고 이 값을 1 로 남겨 두면,
  //   한 번 정지한 뒤로 InternalStop 이 영영 무동작이 되어 같은 프로세스 안에서
  //   다시 시작한 서비스를 두 번 다시 세울 수 없다.
  System.SyncObjs.TInterlocked.Exchange(FStopping, 0);
  System.SyncObjs.TInterlocked.Exchange(FWorkerFailed, 0);
  FStopEvent.ResetEvent;
  DoStart;
  StartWorker;
end;

procedure TSCService.InternalStop;
begin
  // 주의: SCM 은 STOP 을 두 번 보낼 수 있다 — 두 번째는 무시한다.
  if System.SyncObjs.TInterlocked.CompareExchange(FStopping, 1, 0) <> 0 then
  begin
    Exit;
  end;

  FStopEvent.SetEvent;

  { 주의: 정지 대기를 단계마다 새로 알린다 — STOP_PENDING 을 한 번만 알리면 대기 힌트가 FStopTimeoutMs 하나뿐인데,
    DoStop 과 워커 조인이 각각 그만큼 걸릴 수 있어 SCM 이 멀쩡히 멈추는 서비스를 시간 초과(1053)로 봤다. }
  ReportPending(FStopTimeoutMs);

  try
    DoStop;
  except
    on E: Exception do
    begin
      DoException(E);
    end;
  end;

  StopWorker;
end;

procedure TSCService.NoteWorkerFailed;
begin
  System.SyncObjs.TInterlocked.Exchange(FWorkerFailed, 1);
  SignalStop;
end;

procedure TSCService.PumpUntilStop;
begin
  var LHandles: array[0..1] of THandle;
  LHandles[0] := FBackgroundStop;
  LHandles[1] := FStopEvent.Handle;

  while True do
  begin
    // 주의: 워커가 예외로 죽으면 NoteWorkerFailed 가 FStopEvent(LHandles[1])를 세운다 —
    //   FBackgroundStop 하나만 보면 죽은 워커를 붙잡고 영원히 잔다(콘솔 모드가 이미
    //   겪은 것과 같은 결함, 16.2절). QS_ALLINPUT 을 얹어 메시지도 함께 기다린다 —
    //   그러지 않으면 WM_QUERYENDSESSION 이 도착해도 이 스레드가 깨지 않아
    //   메시지 전용 창이 있으나 마나가 된다.
    var LWait := Winapi.Windows.MsgWaitForMultipleObjects(2, LHandles[0], False, INFINITE, QS_ALLINPUT);

    if (LWait = WAIT_OBJECT_0) or (LWait = WAIT_OBJECT_0 + 1) then
    begin
      Break;
    end;

    if LWait = WAIT_OBJECT_0 + 2 then
    begin
      var LMsg: TMsg;

      while Winapi.Windows.PeekMessage(LMsg, 0, 0, 0, PM_REMOVE) do
      begin
        Winapi.Windows.TranslateMessage(LMsg);
        Winapi.Windows.DispatchMessage(LMsg);
      end;

      Continue;
    end;

    // WAIT_FAILED 등 — 계속 도는 것보다 빠져나가는 편이 안전하다.
    Break;
  end;
end;

procedure TSCService.ReportPending(AHintMs: Cardinal);
begin
  // 콘솔 모드에는 SCM 이 없다 — 아무 일도 하지 않는다(호출부가 분기하지 않게).
  if FStatusHandle = 0 then
  begin
    Exit;
  end;

  Inc(FCheckPoint);

  // 정지 중에 불렸으면 STOP_PENDING 으로 보고한다 — 상태를 START_PENDING 으로
  // 되돌리면 SCM 이 「시작 중」으로 오해한다.
  var LState := SERVICE_START_PENDING;

  if FLastState = SERVICE_STOP_PENDING then
  begin
    LState := SERVICE_STOP_PENDING;
  end;

  var LStatus: TServiceStatus;
  FillChar(LStatus, SizeOf(LStatus), 0);
  LStatus.dwServiceType := SERVICE_WIN32_OWN_PROCESS;
  LStatus.dwCurrentState := LState;
  LStatus.dwCheckPoint := FCheckPoint;
  LStatus.dwWaitHint := AHintMs;
  Winapi.WinSvc.SetServiceStatus(FStatusHandle, LStatus);
end;

procedure TSCService.ReportStatus(AState: DWORD; AExitCode: DWORD = NO_ERROR);
begin
  // ReportPending 이 START/STOP 중 어느 쪽으로 보고할지 이 값으로 가린다.
  FLastState := AState;

  // 콘솔 모드에는 SCM 이 없다 — 핸들이 없으면 상태만 기억하고 나간다.
  if FStatusHandle = 0 then
  begin
    Exit;
  end;

  var LStatus: TServiceStatus;
  FillChar(LStatus, SizeOf(LStatus), 0);
  LStatus.dwServiceType := SERVICE_WIN32_OWN_PROCESS;
  LStatus.dwCurrentState := AState;

  // 주의: 0 이 아니면 SCM 은 「실패로 끝났다」로 읽고 복구 동작을 건다 — 운영자가 세운
  //   서비스에까지 붙지 않도록 호출부가 실패 경로에서만 코드를 준다.
  LStatus.dwWin32ExitCode := AExitCode;

  if (AState = SERVICE_START_PENDING) or (AState = SERVICE_STOP_PENDING) then
  begin
    // 주의: 진행 중에는 checkpoint 가 올라가야 한다 — 값이 그대로면 SCM 은 「멎었다」고
    //   보고 대기 시간이 끝나는 즉시 프로세스를 죽인다.
    Inc(FCheckPoint);
    LStatus.dwCheckPoint := FCheckPoint;

    if AState = SERVICE_START_PENDING then
    begin
      LStatus.dwWaitHint := SC_START_HINT_MS;
    end
    else
    begin
      LStatus.dwWaitHint := FStopTimeoutMs;
    end;
  end
  else
  begin
    FCheckPoint := 0;

    // 정지한 서비스는 아무 제어도 받지 않는다 — STOPPED 에는 비워 둔다.
    if AState <> SERVICE_STOPPED then
    begin
      // 주의: 둘 다 광고하지만 실제로 오는 것은 PRESHUTDOWN 하나다 — SCM 은 PRESHUTDOWN
      //   을 받는 서비스에 SHUTDOWN 을 보내지 않는다. 그래도 SHUTDOWN 을 켜 두는 값이
      //   있다: 광고를 끄거나 SCM 이 달리 굴 때 곧바로 살아나는 길이고, InternalStop
      //   은 두 번 불려도 안전해 겹쳐 와도 해가 없다.
      // 주의: SESSIONCHANGE 는 이렇게 광고해야 온다 — POWEREVENT 는 광고 비트가 따로
      //   없다(RegisterServiceCtrlHandlerEx 로 등록하면 저절로 온다). 이 비대칭을
      //   짐작으로 맞추지 말 것 — 여기 SESSIONCHANGE 만 있고 POWEREVENT 가 안 보여도
      //   빠뜨린 것이 아니다(사양서 16.2절).
      LStatus.dwControlsAccepted := SERVICE_ACCEPT_STOP or SERVICE_ACCEPT_PRESHUTDOWN or
        SERVICE_ACCEPT_SHUTDOWN or SERVICE_ACCEPT_SESSIONCHANGE;

      if FAcceptPause then
      begin
        LStatus.dwControlsAccepted := LStatus.dwControlsAccepted or SERVICE_ACCEPT_PAUSE_CONTINUE;
      end;
    end;
  end;

  Winapi.WinSvc.SetServiceStatus(FStatusHandle, LStatus);
end;

procedure TSCService.RequestStop(AControl: DWORD);
begin
  // 어느 제어로 멈추는지 남겨 둔다 — 해체하는 서비스 스레드가 이 값으로
  // DoPreShutdown·DoShutdown 을 가른다.
  System.SyncObjs.TInterlocked.Exchange(FStopControl, Integer(AControl));

  // 핸들러는 30초 안에 돌아와야 한다 — 진행 중임을 먼저 알리고 신호만 준다.
  ReportStatus(SERVICE_STOP_PENDING);
  SignalStop;
end;

procedure TSCService.Stop;
begin
  RequestStop(SERVICE_CONTROL_STOP);
end;

class function TSCService.Run(AClass: TSCServiceClass): Boolean;
begin
  TSCCommandLine.Parse;

  var LService := AClass.Create(nil);
  FCurrent := LService;
  try
    LService.FMode := LService.DetectMode;

    if LService.FMode = smNone then
    begin
      // 주의: GUI 모드에서는 서비스 객체가 할 일이 없다 — 살려 두면 아무도 해제하지
      //   않아 그대로 샌다. finally 가 해제하고 Current 를 비운다.
      Exit(False);
    end;

    // 주의: 인스턴스 이름을 따지기 전에 콘솔을 붙인다. 아래 실패 문장은 그
    //   이유를 사람에게 알리는 것이 유일한 일인데, 콘솔이 아직 없으면 WriteOut 이
    //   로그로 흘리고 — ApplyEnvironment 도 아직 돌지 않아 그 로그마저 인스턴스
    //   폴더가 아닌 기본 폴더로 간다. 정작 읽어야 할 사람에게 닿지 않는다.
    // 주의: smService 는 뺀다 — SCM 이 띄운 서비스에 콘솔을 만들어 줄 이유가 없다.
    if LService.FMode in [smConsole, smCommand] then
    begin
      LService.AttachConsoleIfAny;
    end;

    var LInstance := TSCCommandLine.Instance.GetValue('instance');

    if not SCIsValidInstanceName(LInstance) then
    begin
      LService.WriteOut(Format('인스턴스 이름이 규칙에 맞지 않습니다: "%s" ' +
        '(영숫자·_·- 만, 1~32자)', [LInstance]));
      System.ExitCode := SC_SVC_FAIL;

      Exit(True);
    end;

    LService.FInstance := LInstance;
    LService.FServiceName := SCComposeServiceName(LService.FBaseName, LInstance);
    LService.ApplyEnvironment;

    case LService.FMode of
      smConsole:
      begin
        LService.RunConsole;
      end;

      smBackground:
      begin
        LService.RunBackground;
      end;

      smCommand:
      begin
        // 콘솔은 위에서 이미 붙였다(잘못된 --instance 문장이 콘솔로 나가야 한다).
        if not Assigned(GCommandProc) then
        begin
          LService.WriteOut('이 앱은 서비스 관리 명령을 지원하지 않습니다 ' +
            '(SCService.Install 유닛을 uses 에 넣으십시오).');
          System.ExitCode := SC_SVC_FAIL;
        end
        else
        begin
          System.ExitCode := GCommandProc(LService);
        end;
      end;

      smService:
      begin
        var LTable: array[0..1] of TServiceTableEntry;
        FillChar(LTable, SizeOf(LTable), 0);
        LTable[0].lpServiceName := PChar(LService.FServiceName);
        LTable[0].lpServiceProc := @ServiceMainProc;

        // 주의: 이 호출은 서비스가 끝날 때까지 돌아오지 않는다 — ServiceMainProc 은
        //   SCM 이 만든 다른 스레드에서 돌고, 그것이 끝나야 여기로 온다.
        if not Winapi.WinSvc.StartServiceCtrlDispatcher(LTable[0]) then
        begin
          var LErr := Winapi.Windows.GetLastError;

          if LErr = ERROR_FAILED_SERVICE_CONTROLLER_CONNECT then
          begin
            // 사람이 손으로 --service 를 친 경우다 — 오류 번호 대신 길을 알려 준다.
            LService.AttachConsoleIfAny;
            LService.WriteOut('이 인자는 서비스 제어 관리자가 씁니다. ' +
              '포그라운드로 보려면 --console 을 쓰십시오.');
          end
          else
          begin
            TSCLog.Instance.Error(Format('서비스 디스패처를 시작하지 못했습니다 (오류 %d).',
              [LErr]), 'SVC');
          end;

          System.ExitCode := SC_SVC_FAIL;
        end;
      end;
    end;

    Result := True;
  finally
    LService.Free;   // 소멸자가 FCurrent 를 먼저 내리고 워커를 거둔다
  end;
end;

procedure TSCService.RestoreConsoleInput;
begin
  if not FConsoleTamed then
  begin
    Exit;
  end;

  FConsoleTamed := False;

  // AttachConsole 로 얻은 콘솔은 부모의 것이다 — 빌린 것은 돌려준다.
  var LIn := Winapi.Windows.GetStdHandle(STD_INPUT_HANDLE);

  if (LIn = INVALID_HANDLE_VALUE) or (LIn = 0) then
  begin
    Exit;
  end;

  // 주의: EXTENDED_FLAGS 를 얹어 되돌린다 — 원래 값에 그 비트가 없었다면 QuickEdit 를
  //   되살리는 쓰기가 조용히 무시되어, 복구한 척만 하고 꺼진 채로 남는다.
  Winapi.Windows.SetConsoleMode(LIn, FConsoleInMode or ENABLE_EXTENDED_FLAGS);
end;

procedure TSCService.RunBackground;
begin
  var LName := SCBackgroundStopEventName(FServiceName);

  // 주의: 이미 도는 인스턴스가 있으면 조용히 물러난다 — 두 벌이 같은 폴더에 쓰면
  //   로그와 설정이 뒤섞인다. 자동 시작에 등록해 두고 손으로 또 띄우는 것이
  //   가장 흔한 경로다.
  var LExisting := Winapi.Windows.OpenEvent(SYNCHRONIZE, False, PChar(LName));

  if LExisting <> 0 then
  begin
    Winapi.Windows.CloseHandle(LExisting);
    TSCLog.Instance.Warn(Format('이미 백그라운드로 돌고 있습니다: %s', [FServiceName]), 'SVC');
    System.ExitCode := SC_SVC_ALREADY;

    Exit;
  end;

  FBackgroundStop := Winapi.Windows.CreateEvent(nil, True, False, PChar(LName));
  var LCreateErr := Winapi.Windows.GetLastError;

  if FBackgroundStop = 0 then
  begin
    TSCLog.Instance.Error(Format('정지 신호 이벤트를 만들지 못했습니다 (오류 %d).',
      [LCreateErr]), 'SVC');
    System.ExitCode := SC_SVC_FAIL;

    Exit;
  end;

  // 주의: 위의 OpenEvent 검사는 안전장치가 아니라 빠른 안내일 뿐이다 — 검사와 생성 사이에
  //   창이 있어(TOCTOU) 거의 동시에 뜬 두 프로세스가 둘 다 「없음」으로 판정할 수 있다.
  //   CreateEvent 는 동명 객체가 있어도 그 객체의 핸들을 「성공」으로 돌려주고
  //   ERROR_ALREADY_EXISTS 만 남기므로, 이것을 보지 않으면 두 벌이 같은 이벤트를 쥔 채
  //   함께 산다. 그러면 같은 폴더에 로그·설정이 뒤섞이고, StopBackground 의 정리 완료
  //   판정(핸들이 다 닫혀 커널 객체가 사라지는 것)도 한쪽이 쥐고 있어 거짓 타임아웃이 된다.
  if LCreateErr = ERROR_ALREADY_EXISTS then
  begin
    Winapi.Windows.CloseHandle(FBackgroundStop);
    FBackgroundStop := 0;
    TSCLog.Instance.Warn(Format('이미 백그라운드로 돌고 있습니다: %s', [FServiceName]), 'SVC');
    System.ExitCode := SC_SVC_ALREADY;

    Exit;
  end;

  try
    CreateSessionWindow;

    try
      InternalStart;
      TSCLog.Instance.Info(Format('백그라운드 시작: %s', [FServiceName]), 'SVC');
      PumpUntilStop;
    except
      on E: Exception do
      begin
        DoException(E);
        System.ExitCode := SC_SVC_FAIL;
      end;
    end;

    // 주의: 해체는 여기서만 한다 — 세션 창 프로시저(SessionWndProc)는 신호만 주고
    //   물러난다. 콘솔 모드의 ConsoleCtrlHandler 와 같은 규칙이다.
    InternalStop;

    if System.SyncObjs.TInterlocked.CompareExchange(FWorkerFailed, 0, 0) <> 0 then
    begin
      TSCLog.Instance.Warn('워커가 처리되지 않은 예외로 끝났습니다.', 'SVC');
      System.ExitCode := SC_SVC_FAIL;
    end;

    TSCLog.Instance.Info(Format('백그라운드 정지: %s', [FServiceName]), 'SVC');
    DestroySessionWindow;
  finally
    // 주의: 이 이벤트를 만든 스레드(여기, 메인 스레드)가 닫는다. 닫는 순간 이름 있는
    //   커널 객체가 사라져야 TSCServiceControl.StopBackground 의 폴링이 「정리까지
    //   끝났다」고 판정할 수 있다(SCService.Install.pas 참조).
    Winapi.Windows.CloseHandle(FBackgroundStop);
    FBackgroundStop := 0;
  end;
end;

procedure TSCService.RunConsole;
begin
  AttachConsoleIfAny;

  // 주의: 여기서만 부른다 — --status·--install 은 밀리초를 살다 나가는 명령이라
  //   부모 셸의 입력 모드를 건드릴 이유가 없다. 오래 붙어 앉아 화면에 쓰는 것은
  //   콘솔 모드뿐이고, QuickEdit 멈춤이 문제가 되는 것도 그것뿐이다.
  TameConsoleInput;
  Winapi.Windows.SetConsoleCtrlHandler(@ConsoleCtrlHandler, True);

  WriteOut(Format('%s 시작 (콘솔 모드). Ctrl+C 로 정지합니다.', [FServiceName]));

  try
    InternalStart;
    FStopEvent.WaitFor(INFINITE);
  except
    on E: Exception do
    begin
      DoException(E);
      WriteOut(Format('오류: %s: %s', [E.ClassName, E.Message]));
      System.ExitCode := SC_SVC_FAIL;
    end;
  end;

  // 주의: 해체는 여기서만 한다 — 콘솔 컨트롤 핸들러는 신호만 주고 물러난다.
  //   그래서 DoStop·워커 join·Free 가 전부 메인 스레드 한 줄기로 모인다.
  InternalStop;

  if System.SyncObjs.TInterlocked.CompareExchange(FWorkerFailed, 0, 0) <> 0 then
  begin
    WriteOut('워커가 처리되지 않은 예외로 끝났습니다 — 로그를 보십시오.');
    System.ExitCode := SC_SVC_FAIL;
  end;

  WriteOut(Format('%s 정지.', [FServiceName]));
  Winapi.Windows.SetConsoleCtrlHandler(@ConsoleCtrlHandler, False);
end;

procedure TSCService.SignalBackgroundStop;
begin
  // 신호만 준다 — 해제된 뒤 늦게 불려도(SessionWndProc 재진입 등) 안전하게 물러난다.
  if FBackgroundStop <> 0 then
  begin
    Winapi.Windows.SetEvent(FBackgroundStop);
  end;
end;

procedure TSCService.SignalStop;
begin
  // 정지 신호만 준다 — 해제된 뒤 늦게 불려도 안전하게 물러난다.
  if Assigned(FStopEvent) then
  begin
    FStopEvent.SetEvent;
  end;
end;

procedure TSCService.StartWorker;
begin
  if Assigned(FWorker) then
  begin
    Exit;
  end;

  FWorker := TSCServiceWorker.Create(Self);
end;

procedure TSCService.StopWorker;
begin
  // 주의: 원자적으로 「떼어 낸다」 — 읽고·비우고를 따로 하면 두 스레드가 같은
  //   FWorker 를 집어 같은 객체를 두 번 Free 하거나, 한쪽이 nil 을 보고 join 을
  //   건너뛴 채 FStopEvent 를 해제해 버린다.
  var LWorker := System.SyncObjs.TInterlocked.Exchange<TThread>(FWorker, nil);

  if not Assigned(LWorker) then
  begin
    Exit;
  end;

  // 주의: 무한 대기는 하지 않는다 — 워커가 끝나지 않으면 여기서 멎은 채 SCM 의 정지
  //   타임아웃에 걸려 프로세스가 통째로 죽는다. 시한을 넘기면 조인을 포기한다
  //   (스레드는 프로세스 종료와 함께 사라진다).
  // 1초씩 나눠 기다리며 진행을 알린다 — 체크포인트가 늘지 않으면 SCM 은 대기 힌트가 지나면 멈춘 것으로 본다.
  var LWaited: Cardinal := 0;
  var LResult := WAIT_TIMEOUT;
  while LWaited < FStopTimeoutMs do
  begin
    var LSlice: Cardinal := 1000;
    if FStopTimeoutMs - LWaited < LSlice then
    begin
      LSlice := FStopTimeoutMs - LWaited;
    end;

    LResult := Winapi.Windows.WaitForSingleObject(LWorker.Handle, LSlice);
    if LResult <> WAIT_TIMEOUT then
    begin
      Break;
    end;

    Inc(LWaited, LSlice);
    ReportPending(FStopTimeoutMs - LWaited + 1000);
  end;

  if LResult = WAIT_TIMEOUT then
  begin
    TSCLog.Instance.Warn(Format('워커가 %d ms 안에 끝나지 않았습니다 — 조인을 포기합니다.',
      [FStopTimeoutMs]), 'SVC');
    LWorker.FreeOnTerminate := True;

    // 주의: 버렸다는 사실을 남긴다 — 소멸자가 이 표식을 보고 FStopEvent 를 해제하지
    //   않는다(그 워커가 바로 그 이벤트 안에서 자고 있다). 소멸자 주석 참조.
    System.SyncObjs.TInterlocked.Exchange(FWorkerAbandoned, 1);

    Exit;
  end;

  LWorker.Free;
end;

procedure TSCService.TameConsoleInput;
begin
  // 주의: 두 번 들어오면 이미 손본 값을 「원래 값」으로 저장해 복구가 영영 불가능해진다.
  if FConsoleTamed then
  begin
    Exit;
  end;

  var LIn := Winapi.Windows.GetStdHandle(STD_INPUT_HANDLE);

  if (LIn = INVALID_HANDLE_VALUE) or (LIn = 0) then
  begin
    Exit;
  end;

  var LMode: DWORD := 0;

  // 콘솔이 아닌 핸들(파이프·파일)이면 여기서 조용히 물러난다.
  if not Winapi.Windows.GetConsoleMode(LIn, LMode) then
  begin
    Exit;
  end;

  // 주의: QuickEdit 는 Win10/11 콘솔의 기본값이다 — 창을 한 번 클릭하면 선택 모드로
  //   들어가고, 그 순간 화면 버퍼에 쓰려는 스레드가 아무 키나 누를 때까지 막힌다.
  //   앱은 멎은 것처럼 보이는데 로그에도 아무것도 남지 않는다(쓰기 자체가 막혔다).
  // 주의: ENABLE_EXTENDED_FLAGS 를 같은 호출에 함께 넣지 않으면 QuickEdit 변경이
  //   조용히 무시된다.
  // 주의: ENABLE_PROCESSED_INPUT 은 반드시 남긴다 — Ctrl+C 가 핸들러에 닿는 통로이고,
  //   그것이 곧 정지 수단이다.
  // 주의: 손대는 것은 QuickEdit 하나뿐이다. LINE_INPUT·ECHO_INPUT 까지 끄면 우리 것이
  //   아닌 콘솔(AttachConsole 로 빌려 온 부모의 것)의 타이핑 방식을 바꾸는 셈이고,
  //   그것은 멈춤과 아무 상관이 없다.
  FConsoleInMode := LMode;
  LMode := (LMode and not ENABLE_QUICK_EDIT_MODE) or ENABLE_EXTENDED_FLAGS or
    ENABLE_PROCESSED_INPUT;
  FConsoleTamed := Winapi.Windows.SetConsoleMode(LIn, LMode);
end;

function TSCService.WaitStop(ATimeoutMs: Cardinal): Boolean;
begin
  // 주의: 이벤트가 이미 해제됐으면 「정지됐다」로 답한다 — nil.WaitFor 는 AV 이고,
  //   워커의 except 가 그것을 삼켜 아무 흔적 없이 끝난다.
  if not Assigned(FStopEvent) then
  begin
    Exit(True);
  end;

  Result := FStopEvent.WaitFor(ATimeoutMs) = wrSignaled;
end;

procedure TSCService.WriteOut(const AText: string);
begin
  if FConsoleAttached then
  begin
    var LOut := Winapi.Windows.GetStdHandle(STD_OUTPUT_HANDLE);

    if LOut <> INVALID_HANDLE_VALUE then
    begin
      var LLine := AText + sLineBreak;
      var LWritten: DWORD := 0;

      // 주의: 쓰기 결과를 본다 — 표준 출력이 파일·파이프로 바뀌어 있으면 WriteConsole 은
      //   그냥 실패한다. 결과를 버리면 그 줄이 어디에도 남지 않는다.
      if Winapi.Windows.WriteConsole(LOut, PChar(LLine), Length(LLine), LWritten, nil) then
      begin
        Exit;
      end;

      // 주의: WriteConsole 은 화면 버퍼 전용이다 — 리디렉션된 핸들에서는 설계상 실패한다.
      //   그 자리를 WriteFile 로 받지 않으면 「> out.txt」 로 돌린 순간 종료 코드만
      //   남고 문장은 전부 사라진다. 배치·CI 에서 진단이 불가능해진다.
      //
      // 주의: BOM 은 쓰지 않는다. 같은 핸들이 파일일 수도, 다른 프로그램으로 가는 파이프일
      //   수도 있는데 파이프에서는 BOM 이 곧 데이터가 되어 받는 쪽 파싱을 깨뜨린다.
      //   PowerShell 5.1 의 Get-Content 가 BOM 없는 UTF-8 을 CP949 로 읽어 한글이
      //   깨져 보이는 것은 -Encoding UTF8 로 부르는 쪽에서 정하는 문제로 남긴다.
      var LBytes := TEncoding.UTF8.GetBytes(LLine);
      var LSent := 0;

      // 주의: 한 번의 WriteFile 이 전부를 쓴다는 보장이 없다 — 파이프가 차 있으면 일부만
      //   쓰고 성공을 돌려준다. 결과를 버리면 줄이 조용히 잘린다.
      while LSent < Length(LBytes) do
      begin
        LWritten := 0;

        if not Winapi.Windows.WriteFile(LOut, LBytes[LSent], Length(LBytes) - LSent,
          LWritten, nil) then
        begin
          Break;
        end;

        if LWritten = 0 then
        begin
          Break;
        end;

        Inc(LSent, LWritten);
      end;

      if LSent = Length(LBytes) then
      begin
        Exit;
      end;
    end;
  end;

  TSCLog.Instance.Info(AText, 'SVC');
end;

{$ENDREGION}

initialization
  { 주의: ServiceMainProc 은 <b>SCM 이 만든 서비스 스레드</b>에서, ServiceHandlerEx 는 <b>SCM 이
    만든 또 다른 스레드</b>에서, ConsoleCtrlHandler 는 <b>OS 가 그때 끼워 넣는 스레드</b>에서
    돈다. 셋 다 BeginThread/TThread 를 거치지 않으므로 RTL 이 IsMultiThread 를 세워 주지
    않는다 — 그런데 그 경로는 델파이 힙을 마음껏 만진다: ServiceMainProc 은 SCM 이 준 이름을
    string 으로 받고 AdoptServiceName·TSCEventLog.Create·TSCLog·Format 을 거쳐 DoStart(앱의
    기동 전체)를 그 스레드에서 돌리고, ServiceHandlerEx 는 Format + TSCLog 로 기록하며
    DoPause·DoSessionChange 같은 앱 재정의 자리를 부른다.
    IsMultiThread 가 False 면 FastMM 이 잠금을 통째로 건너뛰므로, 이 두 SCM 스레드가 같은
    블록을 동시에 받아 힙이 깨진다. 증상은 원인에서 멀리 떨어져 나온다(SysGetMem 안의 AV ·
    CheckSynchronize 의 EInvalidPointer · VMT 가 0 인 갓 만든 객체).
    주의: StartWorker 의 TThread 가 결국 이 플래그를 세우지만 <b>그것은 InternalStart 의 맨
    끝</b>이다 — 위에 적은 할당이 전부 그 앞에서 일어나고, 그 사이에 SCM 이 보내는 STOP·
    INTERROGATE 가 다른 스레드로 들어온다. 그래서 유닛이 링크되는 시점에 세운다
    (SCHttp.Client·SCUia.Events·SCThreadPool 이 같은 까닭으로 같은 일을 한다). }
  System.IsMultiThread := True;

  // 주의: 짝이 되는 DeleteCriticalSection 을 finalization 에 두지 않는다 — SCM·OS 가 만든
  //   핸들러 스레드가 그 시점에도 안으로 들어오려 할 수 있다. 없어진 자물쇠를 잡는
  //   것이 정적 저장소 40바이트를 그대로 두는 것보다 훨씬 나쁘다(힙이 아니라 새지도
  //   않는다).
  Winapi.Windows.InitializeCriticalSection(GHandlerLock);

end.
