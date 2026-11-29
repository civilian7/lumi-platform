/// <summary>윈도우 없는 스크롤 헬퍼. 콘텐츠형 SC 컨트롤이 1:1 보유하여 스크롤 상태·계산·입력·
///   오버레이 렌더를 위임한다. 오버레이 표시 정책: (포커스 보유) 또는 (스크롤바 트랙 영역 호버) 이면서
///   오버플로 일 때 표시(AutoHide=False 면 오버플로만으로 항상 표시).</summary>
unit SCScrollController;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.Generics.Collections,
  System.Types,
  System.Math,
  Winapi.Windows,
  Vcl.Controls,
  SCDirect2D,
  SCScrollBarRenderer,
  SCTheme;
{$ENDREGION}

type
  /// <summary>
  ///   버튼을 누르고 있는 동안 일정 간격으로 콜백을 호출하는 <b>자동 반복 타이머</b>.
  ///   스크롤바 화살표처럼 "누르고 있으면 계속"이 필요한 곳에서 공용으로 쓴다.
  /// </summary>
  /// <remarks>
  ///   TTimer 대신 소유 컨트롤 핸들에 건 Win32 타이머를 쓴다 — 이 객체는 VCL 컴포넌트가
  ///   아니라 소유자가 없어 TTimer 를 안전하게 해제할 지점이 애매하기 때문이다.
  ///
  ///   주의: <c>SetTimer</c> 의 <b>반환값을 타이머 ID 로 쓰면 안 된다</b>. hWnd 가 non-NULL 이면
  ///   반환값은 "성공을 뜻하는 0 아닌 정수"일 뿐이고 실제 ID 는 넘긴 nIDEvent 다.
  ///   반환값을 저장했더니 콜백의 ID 비교가 영원히 불일치해 반복이 한 번도 돌지 않았고,
  ///   KillTimer 도 엉뚱한 ID 라 타이머가 죽지 않았다.
  /// </remarks>
  TSCScrollRepeater = class
  private
    FOwner: TWinControl;
    FTimerId: UINT_PTR;
    FWnd: HWND;

    FOnRepeat: TNotifyEvent;
  public
    /// <summary>소유 컨트롤(타이머를 걸 창)을 지정해 생성합니다.</summary>
    /// <param name="AOwner">타이머를 걸 대상 컨트롤. 핸들이 있어야 시작할 수 있습니다.</param>
    constructor Create(AOwner: TWinControl);
    destructor Destroy; override;

    /// <summary>
    ///   반복을 시작합니다. 첫 발화는 <c>REPEAT_DELAY</c> 뒤, 이후는
    ///   <c>REPEAT_INTERVAL</c> 간격입니다. 이미 돌고 있으면 다시 시작합니다.
    /// </summary>
    /// <returns>타이머를 걸었으면 True. 핸들이 없거나 실패하면 False.</returns>
    function  Start: Boolean;
    /// <summary>반복을 멈춥니다. 돌고 있지 않으면 아무 일도 하지 않습니다.</summary>
    procedure Stop;
    /// <summary>현재 반복 중인지.</summary>
    function  Active: Boolean;

    /// <summary>반복 시점마다 호출됩니다.</summary>
    property OnRepeat: TNotifyEvent read FOnRepeat write FOnRepeat;
  end;

  /// <summary>스크롤을 <b>무엇이 일으켰는지</b>. 이벤트 수신자가 원인별로 다르게 반응할 수 있게 한다.</summary>
  TSCScrollCause = (
    /// <summary>코드에서 오프셋을 직접 바꿈(ScrollTo* 포함).</summary>
    sccProgram,
    /// <summary>마우스 휠.</summary>
    sccWheel,
    /// <summary>화살표 버튼(1스텝 또는 자동반복).</summary>
    sccArrow,
    /// <summary>트랙 빈 곳 클릭(페이지 이동).</summary>
    sccTrackPage,
    /// <summary>썸 드래그.</summary>
    sccThumbDrag
  );

  /// <summary>스크롤 이벤트가 전달하는 상태 묶음.</summary>
  TSCScrollInfo = record
    /// <summary>세로 축이면 True.</summary>
    Vertical: Boolean;
    /// <summary>원인.</summary>
    Cause: TSCScrollCause;
    /// <summary>변경 후 오프셋.</summary>
    Offset: Integer;
    /// <summary>가능한 최대 오프셋(= ContentSize - ViewSize, 최소 0).</summary>
    MaxOffset: Integer;
    /// <summary>콘텐츠 전체 길이.</summary>
    ContentSize: Integer;
    /// <summary>보이는 길이.</summary>
    ViewSize: Integer;
  end;

  /// <summary>스크롤 발생 알림. 원인·위치를 함께 받는다.</summary>
  TSCScrollInfoEvent = procedure(ASender: TObject; const AInfo: TSCScrollInfo) of object;

  /// <summary>
  ///   스크롤 위치에 대한 <b>힌트 텍스트</b>를 묻는다. 빈 문자열을 남기면 힌트를 띄우지 않는다.
  /// </summary>
  /// <param name="ASender">이벤트를 노출한 컨트롤.</param>
  /// <param name="AInfo">현재 스크롤 상태.</param>
  /// <param name="AText">표시할 텍스트(입력값은 빈 문자열).</param>
  TSCScrollHintEvent = procedure(ASender: TObject; const AInfo: TSCScrollInfo;
    var AText: string) of object;
  /// <summary>스크롤바 표시 옵션</summary>
  TSCScrollBarVisible = (
    sbvNone,
    sbvVertical,
    sbvHorizontal,
    sbvBoth
  );

  /// <summary>스크롤바 렌더 메트릭 — 실제 정의는 <see cref="SCScrollBarRenderer"/> 로 이동했다.
  ///   기존 참조(TextEditor 등 외부 컨트롤 포함)가 깨지지 않도록 별칭으로 남긴다.
  ///   새 코드는 <c>SCScrollBarRenderer.TSCScrollBarMetrics</c> 를 직접 쓰는 편이 낫다.</summary>
  TSCScrollBarMetrics = SCScrollBarRenderer.TSCScrollBarMetrics;

  /// <summary>윈도우 없는 스크롤 컨트롤러. owner 로부터 뷰포트 크기를 주입받고, 마우스/휠/페인트를
  ///   위임받아 처리한다. 자체 핸들이 없으며 owner.Invalidate/MouseCapture 만 사용한다.</summary>
  TSCScrollController = class
  strict private
    /// 모양·기하는 전부 TSCScrollBarRenderer(단일 출처)가 담당한다 — 여기서 상수를 복사하지 않는다.
    /// 휠/화살표 스텝은 모양이 아니라 동작이므로 컨트롤러 고유값으로 유지(96DPI 논리값).
    const WHEEL_STEP = 40;
  strict private
    FPPI: Integer;
    FOwner: TControl;
    FAutoHide: Boolean;
    FBarBounds: TRect;
    FContentHeight: Integer;
    FContentWidth: Integer;
    FHAreaHover: Boolean;
    FHDragOffStart: Integer;
    FHDragStart: Integer;
    FHDragging: Boolean;
    FHHover: Boolean;
    FHasFocus: Boolean;
    FHovered: Boolean;
    FOffsetX: Integer;
    FOffsetY: Integer;

    { 아직 한 칸을 못 채운 휠 델타. 주의: 고해상도 휠(정밀 터치패드 등)은 120 보다 작은
      값을 잘게 보내므로, 버리지 않고 모아 두었다가 채워지면 움직인다. }
    FWheelRemX: Integer;
    FWheelRemY: Integer;
    FVAreaHover: Boolean;
    FViewHeight: Integer;
    FViewLeft: Integer;
    FViewTop: Integer;
    FViewWidth: Integer;
    FVDragOffStart: Integer;
    FVDragStart: Integer;
    FVDragging: Boolean;
    FVHover: Boolean;
    FVisible: TSCScrollBarVisible;

    FOnScroll: TNotifyEvent;
    FOnScrollInfo: TSCScrollInfoEvent;
    FOnMarkDraw: TSCScrollMarkDrawEvent;
    FMarkSender: TObject;
    FVMarks: TSCScrollMarks;
    FHMarks: TSCScrollMarks;
    FCause: TSCScrollCause;
    FCauseVertical: Boolean;

    procedure ClampOffsets;
    procedure DoScroll;
    function  GetHScrollBarRect: TRect;
    function  GetHThumbRect: TRect;
    function  GetVScrollBarRect: TRect;
    function  GetVThumbRect: TRect;
    /// <summary>수직/수평 스크롤바의 현재 상태 스냅샷을 만든다(렌더러에 넘길 값).</summary>
    function  VState: TSCScrollBarState;
    function  HState: TSCScrollBarState;
    procedure SetHasFocus(AValue: Boolean);
    procedure SetCause(ACause: TSCScrollCause; AVertical: Boolean);
    procedure SetOffsetX(AValue: Integer);
    procedure SetOffsetY(AValue: Integer);
  private
    { 화살표 자동 반복 — 누르고 있는 동안 계속 스크롤한다(Windows 동작).
      TTimer 대신 소유 컨트롤 핸들에 건 Win32 타이머를 쓴다. 컨트롤러는 VCL 컴포넌트가
      아니라 소유자가 없어 TTimer 를 안전하게 해제할 지점이 애매하기 때문이다.
      주의: strict private 가 아니라 private 여야 한다 — 유닛 레벨 타이머 콜백(전역 함수)이
        이 멤버들을 읽는다(strict 는 같은 유닛에서도 막는다). }
    FRepeatPart: TSCScrollBarPart;   // 반복 중인 화살표(sbpNone=반복 없음)
    FRepeatVertical: Boolean;        // 눌린 화살표가 세로바의 것인지(축 판정)
    FRepeater: TSCScrollRepeater;

    procedure ArrowStep(APart: TSCScrollBarPart);
    procedure RepeatStep(ASender: TObject);
    procedure StartRepeat(APart: TSCScrollBarPart; AVertical: Boolean);
    procedure StopRepeat;
  public
    constructor Create(AOwner: TControl);
    destructor Destroy; override;

    /// <summary>뷰포트 밖으로 넘친 부분을 포함한 콘텐츠 전체 높이(픽셀)를 반환한다.</summary>
    function  ContentHeight: Integer;
    /// <summary>뷰포트 밖으로 넘친 부분을 포함한 콘텐츠 전체 폭(픽셀)을 반환한다.</summary>
    function  ContentWidth: Integer;
    /// <summary>현재 PPI 기준으로 스케일된 스크롤바 폭(픽셀). owner 가 레이아웃 여백 예약에 사용한다.</summary>
    function  EffectiveScrollBarWidth: Integer;
    /// <summary>가로 스크롤바가 허용되고 콘텐츠 폭이 뷰포트 폭보다 크면 True.</summary>
    function  HasH: Boolean;
    /// <summary>세로 스크롤바가 허용되고 콘텐츠 높이가 뷰포트 높이보다 크면 True.</summary>
    function  HasV: Boolean;
    /// <summary>가로 또는 세로 스크롤바의 썸을 드래그 중이면 True.</summary>
    function  IsDragging: Boolean;
    /// <summary>호스트 클라이언트 좌표가 어느 한 스크롤바의 입력 영역에 들어오는지 판정한다.</summary>
    function  IsScrollBarHit(AX, AY: Integer): Boolean;
    /// <summary>콘텐츠 폭에서 뷰포트 폭을 뺀 값(최소 0)을 반환한다.</summary>
    function  MaxOffsetX: Integer;
    /// <summary>콘텐츠 높이에서 뷰포트 높이를 뺀 값(최소 0)을 반환한다.</summary>
    function  MaxOffsetY: Integer;
    /// <summary>스크롤바에서 왼쪽 버튼을 누르면 썸 드래그를 시작하거나 화살표·트랙 동작을 처리한다.</summary>
    /// <returns>왼쪽 버튼 입력을 스크롤바에서 처리했으면 True.</returns>
    function  MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer): Boolean;
    /// <summary>호스트에 마우스가 들어오면 호버 상태를 켜고 다시 그리도록 요청한다.</summary>
    procedure MouseEnter;
    /// <summary>호스트에서 마우스가 나가면 호스트와 스크롤바의 호버 상태를 지우고 다시 그리도록 요청한다.</summary>
    procedure MouseLeave;
    /// <summary>마우스 위치에 맞춰 드래그 중인 썸을 옮기거나 스크롤바와 썸의 호버 상태를 갱신한다.</summary>
    /// <returns>썸 드래그 중이면 True. 호버만 갱신할 때는 False.</returns>
    function  MouseMove(AShift: TShiftState; AX, AY: Integer): Boolean;
    /// <summary>버튼을 떼면 썸 드래그와 화살표 자동 반복을 끝낸다.</summary>
    /// <returns>썸 드래그 또는 화살표 반복 상태였으면 True.</returns>
    function  MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer): Boolean;
    /// <summary>휠 델타를 한 칸씩 모아 세로로 스크롤한다. Shift 를 누르면 가로로 스크롤한다.</summary>
    /// <returns>선택된 축에 스크롤바가 있으면 True. 델타가 한 칸을 채우기 전에도 입력을 소비한다.</returns>
    function  MouseWheel(AShift: TShiftState; AWheelDelta: Integer): Boolean;
    /// <summary>자동 숨김 조건에 따라 스크롤바를 그린다. 호버 또는 드래그 중인 바는 확장해 그린다.</summary>
    procedure Paint(AD2D: TSCD2DCanvas);
    /// <summary>현재 오프셋에 축별 이동량을 더해 범위 안으로 제한하고, 위치가 바뀌면 한 번 알린다.</summary>
    procedure ScrollBy(ADX, ADY: Integer);
    /// <summary>세로 바를 오른쪽에, 가로 바를 아래쪽에 배치할 기준 영역을 지정한다.</summary>
    /// <remarks>주의: <c>SetViewport</c> 와 <c>SetViewportSize</c> 가 이 영역을 덮어쓰므로 뷰포트를 설정한 뒤 호출한다.</remarks>
    procedure SetBarBounds(const ARect: TRect);
    /// <summary>콘텐츠 전체 크기를 지정하고 스크롤 알림 없이 오프셋을 새 범위 안으로 제한한다.</summary>
    procedure SetContentSize(AWidth, AHeight: Integer);
    /// <summary>뷰포트의 위치와 크기를 지정하고, 스크롤바 배치 영역도 같은 사각형으로 맞춘다.</summary>
    /// <remarks>오프셋은 스크롤 알림 없이 새 범위 안으로 제한한다.</remarks>
    procedure SetViewport(const ARect: TRect);
    /// <summary>원점이 (0, 0) 인 뷰포트를 지정한다. 스크롤바 배치 영역과 오프셋도 <c>SetViewport</c> 와 같은 방식으로 갱신한다.</summary>
    procedure SetViewportSize(AWidth, AHeight: Integer);
    /// <summary>현재 뷰포트 영역을 호스트 클라이언트 좌표로 반환한다.</summary>
    function  ViewportRect: TRect;

    /// <summary>True(기본)면 (포커스 보유) 또는 (스크롤바 트랙 영역 호버) 일 때만 스크롤바를
    /// 그린다(auto-hide 오버레이). False 면 내용이 넘칠 때 항상 표시(에디터/메모처럼 상시
    /// 스크롤바가 필요한 경우).</summary>
    property AutoHide: Boolean read FAutoHide write FAutoHide;
    /// <summary>owner 컨트롤이 포커스를 보유하고 있는지. True 면 AutoHide 여도 스크롤바를
    /// 표시한다(포커스 보유 || 스크롤바 영역 호버). owner(TSCScrollControl)가 DoEnter/DoExit 에서
    /// 갱신한다.</summary>
    property HasFocus: Boolean read FHasFocus write SetHasFocus;
    /// <summary>마우스가 호스트 컨트롤에 들어온 상태인지. <c>MouseEnter</c> 와 <c>MouseLeave</c> 에서 갱신한다.</summary>
    property Hovered: Boolean read FHovered;
    /// <summary>콘텐츠 왼쪽에서부터의 가로 스크롤 거리(픽셀). 대입값은 0 과 최대 가로 오프셋 사이로 제한한다.</summary>
    property OffsetX: Integer read FOffsetX write SetOffsetX;
    /// <summary>콘텐츠 위쪽에서부터의 세로 스크롤 거리(픽셀). 대입값은 0 과 최대 세로 오프셋 사이로 제한한다.</summary>
    property OffsetY: Integer read FOffsetY write SetOffsetY;
    /// <summary>현재 DPI(픽셀/인치). owner 가 paint/layout 진입 시 CurrentPPI 로 설정한다. 기본 96.</summary>
    property PPI: Integer read FPPI write FPPI;
    /// <summary>스크롤바를 허용할 축을 지정한다. 해당 축의 콘텐츠가 뷰포트를 넘칠 때 바가 표시 대상이 된다.</summary>
    property ScrollBarVisible: TSCScrollBarVisible read FVisible write FVisible;

    /// <summary>스크롤 이동으로 오프셋이 바뀌면 호스트 컨트롤을 Sender 로 넘겨 호출한다.</summary>
    property OnScroll: TNotifyEvent read FOnScroll write FOnScroll;
    /// <summary>스크롤 발생 알림(원인·위치 포함). <c>OnScroll</c> 직후에 호출된다.</summary>
    property OnScrollInfo: TSCScrollInfoEvent read FOnScrollInfo write FOnScrollInfo;
    /// <summary>스크롤바 커스텀 드로잉 콜백. 렌더러에 그대로 전달된다.</summary>
    property OnMarkDraw: TSCScrollMarkDrawEvent read FOnMarkDraw write FOnMarkDraw;
    /// <summary>커스텀 드로잉·정보 이벤트의 Sender 로 넘길 객체(보통 호스트 컨트롤).</summary>
    property MarkSender: TObject read FMarkSender write FMarkSender;
    /// <summary>세로 스크롤바에 표시할 위치 마커.</summary>
    property VMarks: TSCScrollMarks read FVMarks write FVMarks;
    /// <summary>가로 스크롤바에 표시할 위치 마커.</summary>
    property HMarks: TSCScrollMarks read FHMarks write FHMarks;
    /// <summary>현재 스크롤 상태 묶음을 만든다.</summary>
    /// <param name="AVertical">세로 축이면 True.</param>
    function  ScrollInfo(AVertical: Boolean): TSCScrollInfo;
    /// <summary>렌더러에 넘기는 것과 동일한 스크롤바 상태. 호스트가 좌표 계산에 쓴다.</summary>
    /// <param name="AVertical">세로 축이면 True.</param>
    function  BarState(AVertical: Boolean): TSCScrollBarState;
      /// <summary>스크롤바 <b>트랙</b>(썸도 화살표도 아닌 빈 자리)을 눌렀을 때.</summary>
    /// <param name="AVertical">세로 스크롤바면 True.</param>
    /// <param name="APos">누른 지점(세로면 Y, 가로면 X). 컨트롤 좌표.</param>
    /// <param name="APage">True 면 한 화면 이동(옛 동작), False 면 그 자리로 점프.</param>
    /// <remarks>
    ///   주의: <b>기본은 점프</b>다 — 누른 곳이 썸의 <b>가운데</b>가 되게 옮긴다. 긴 목록에서
    ///   한 화면씩 여러 번 누르는 대신 대략의 위치를 한 번에 짚을 수 있다.
    ///   <para>한 화면씩 넘기던 옛 동작은 <c>Shift</c> 를 누른 채 클릭하면 나온다
    ///   (<c>PageUp</c>·<c>PageDown</c> 키도 그대로다).</para>
    /// </remarks>
    procedure TrackClick(AVertical: Boolean; APos: Integer; APage: Boolean);
    /// <summary>현재 썸 영역(호스트 클라이언트 좌표).</summary>
    /// <param name="AVertical">세로 축이면 True.</param>
    function  ThumbRect(AVertical: Boolean): TRect;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils;   // FreeAndNil
{$ENDREGION}

type
  // TControl.MouseCapture 는 protected — cracker 로 접근
  TControlCracker = class(TControl);

const
  /// 화살표를 누르고 있을 때 첫 반복까지의 지연(ms) — Windows 키보드 반복 관례와 동일.
  REPEAT_DELAY = 400;
  /// 이후 반복 간격(ms).
  REPEAT_INTERVAL = 50;
  /// <summary>
  ///   화살표 반복 타이머의 ID. <b>직접 정한 상수를 쓴다</b> — 소유 컨트롤 핸들 안에서만
  ///   유일하면 되고, KillTimer 에도 이 값을 그대로 넘긴다.
  /// </summary>
  /// <remarks>
  ///   주의: <c>SetTimer</c> 의 반환값을 ID 로 쓰면 안 된다. hWnd 가 non-NULL 이면 반환값은
  ///   "성공했다는 0 아닌 정수"일 뿐 타이머 ID 가 아니며, 실제 ID 는 <b>넘긴 nIDEvent</b> 다.
  ///   반환값을 저장했더니 콜백의 ID 비교가 영원히 불일치해 반복이 한 번도 돌지 않았고,
  ///   KillTimer 도 엉뚱한 ID 라 타이머가 죽지 않았다.
  /// </remarks>
  { 주의: 주인 컨트롤의 창에 거는 타이머라 그 컨트롤이 쓰는 ID 와 겹치면 안 된다. 1 은 메모의 캐럿 타이머다 —
    겹치면 화살표를 누르는 순간 캐럿 타이머가 덮이고, 손을 떼면 죽는다(캐럿이 멈춘다). }
  REPEAT_TIMER_ID = $53435201;

{$REGION 'TSCScrollRepeater'}
{ Win32 타이머 콜백은 전역 함수라 인스턴스를 알 수 없다. 살아 있는 repeater 목록을
  전역으로 두고 (HWND, TimerId) 로 대상을 찾는다. 동시에 반복되는 것은 보통 1개
  (마우스 버튼 1개)지만 여러 폼이 떠 있을 수 있어 리스트로 관리한다. }
var
  GRepeaters: TList<TObject> = nil;

procedure ScrollRepeatProc(AWnd: HWND; AMsg: UINT; AId: UINT_PTR; ATick: DWORD); stdcall;
begin
  if GRepeaters = nil then
  begin
    Exit;
  end;

  for var LObj in GRepeaters do
  begin
    var LRep := TSCScrollRepeater(LObj);
    { 타이머 ID 는 모두 같은 상수를 쓰므로 <b>창 핸들</b>로 대상을 가린다. }
    if (LRep.FTimerId = AId) and (LRep.FWnd = AWnd) then
    begin
      { 첫 발화 후에는 짧은 간격으로 바꾼다(지연 → 연속). }
      Winapi.Windows.SetTimer(AWnd, AId, REPEAT_INTERVAL, @ScrollRepeatProc);

      if Assigned(LRep.FOnRepeat) then
      begin
        LRep.FOnRepeat(LRep.FOwner);
      end;

      Exit;
    end;
  end;
end;

constructor TSCScrollRepeater.Create(AOwner: TWinControl);
begin
  inherited Create;
  FOwner := AOwner;
end;

destructor TSCScrollRepeater.Destroy;
begin
  { 타이머가 살아 있으면 해제된 인스턴스를 콜백이 참조한다 — 반드시 정리. }
  Stop;

  inherited;
end;

function TSCScrollRepeater.Active: Boolean;
begin
  Result := FTimerId <> 0;
end;

function TSCScrollRepeater.Start: Boolean;
begin
  Stop;

  Result := False;
  if not Assigned(FOwner) or not FOwner.HandleAllocated then
  begin
    Exit;
  end;

  if GRepeaters = nil then
  begin
    GRepeaters := TList<TObject>.Create;
  end;

  if GRepeaters.IndexOf(Self) < 0 then
  begin
    GRepeaters.Add(Self);
  end;

  FTimerId := REPEAT_TIMER_ID;
  FWnd := FOwner.Handle;

  if Winapi.Windows.SetTimer(FWnd, REPEAT_TIMER_ID, REPEAT_DELAY, @ScrollRepeatProc) = 0 then
  begin
    Stop;
    Exit;
  end;

  Result := True;
end;

procedure TSCScrollRepeater.Stop;
begin
  if (FTimerId <> 0) and (FWnd <> 0) then
  begin
    Winapi.Windows.KillTimer(FWnd, FTimerId);
  end;

  FWnd := 0;
  FTimerId := 0;

  if Assigned(GRepeaters) then
  begin
    GRepeaters.Remove(Self);
  end;
end;
{$ENDREGION}

{$REGION 'TSCScrollController'}
constructor TSCScrollController.Create(AOwner: TControl);
begin
  inherited Create;
  FOwner := AOwner;
  FPPI := 96;
  FVisible := sbvVertical;
  FAutoHide := True;   // 기본: hover 중에만 표시(오버레이). 메모 등은 False 로 상시 표시.
  FRepeatPart := sbpNone;
  FCause := sccProgram;
  FCauseVertical := True;
end;

destructor TSCScrollController.Destroy;
begin
  { 반복 타이머가 살아 있으면 해제된 인스턴스를 콜백이 참조한다 — 반드시 정리. }
  StopRepeat;
  FreeAndNil(FRepeater);

  inherited;
end;

procedure TSCScrollController.ArrowStep(APart: TSCScrollBarPart);
begin
  var LStep := MulDiv(WHEEL_STEP, FPPI, 96);

  { 주의: 어느 축을 움직일지는 FRepeatVertical(=눌린 화살표가 세로바의 것인지)로 판단한다.
    HasV 로 가르면 세로·가로 스크롤바가 <b>둘 다 있는</b> 컨트롤에서는
    HasV 가 항상 True 라 가로 화살표를 눌러도 세로로 스크롤된다. }
  SetCause(sccArrow, FRepeatVertical);

  case APart of
    sbpArrowLess:
      begin
        if FRepeatVertical then
        begin
          SetOffsetY(FOffsetY - LStep);
        end
        else
        begin
          SetOffsetX(FOffsetX - LStep);
        end;
      end;

    sbpArrowMore:
      begin
        if FRepeatVertical then
        begin
          SetOffsetY(FOffsetY + LStep);
        end
        else
        begin
          SetOffsetX(FOffsetX + LStep);
        end;
      end;
  end;
end;

{ 반복 타이머가 발화할 때마다 호출된다. }
procedure TSCScrollController.RepeatStep(ASender: TObject);
begin
  ArrowStep(FRepeatPart);
end;

procedure TSCScrollController.StartRepeat(APart: TSCScrollBarPart; AVertical: Boolean);
begin
  StopRepeat;

  FRepeatVertical := AVertical;

  if not (APart in [sbpArrowLess, sbpArrowMore]) then
  begin
    Exit;
  end;

  if (FOwner = nil) or not (FOwner is TWinControl) then
  begin
    Exit;
  end;

  { 누른 채 컨트롤 밖으로 나가도 MouseUp 을 받으려면 캡처가 필요하다. 캡처가 없으면
    바깥에서 버튼을 떼는 순간 StopRepeat 이 호출되지 않아 반복이 계속 돈다.
    (VCL 은 WM_LBUTTONUP 에서 MouseCapture 를 자동 해제하므로 해제 코드는 불필요) }
  TControlCracker(FOwner).MouseCapture := True;

  FRepeatPart := APart;

  if not Assigned(FRepeater) then
  begin
    FRepeater := TSCScrollRepeater.Create(TWinControl(FOwner));
    FRepeater.OnRepeat := RepeatStep;
  end;

  { 타이머를 못 걸어도 누른 순간의 1스텝은 이미 처리됐다 — 반복만 포기한다. }
  FRepeater.Start;
end;

procedure TSCScrollController.StopRepeat;
begin
  if Assigned(FRepeater) then
  begin
    FRepeater.Stop;
  end;

  FRepeatPart := sbpNone;
end;

procedure TSCScrollController.ClampOffsets;
begin
  if FOffsetY > MaxOffsetY then
  begin
    FOffsetY := MaxOffsetY;
  end;

  if FOffsetY < 0 then
  begin
    FOffsetY := 0;
  end;

  if FOffsetX > MaxOffsetX then
  begin
    FOffsetX := MaxOffsetX;
  end;

  if FOffsetX < 0 then
  begin
    FOffsetX := 0;
  end;
end;

function TSCScrollController.ContentHeight: Integer;
begin
  Result := FContentHeight;
end;

function TSCScrollController.ContentWidth: Integer;
begin
  Result := FContentWidth;
end;

function TSCScrollController.EffectiveScrollBarWidth: Integer;
begin
  // 자리 차지 폭(얇은 띠)이다. 확장되면 렌더러가 안쪽으로 넓혀 내용 위에 겹쳐 그리므로
  // 이 값을 예약하는 owner 에서 호버 시 리플로우가 생기지 않는다.
  Result := TSCScrollBarRenderer.BarThickness(FPPI);
end;

function TSCScrollController.VState: TSCScrollBarState;
begin
  Result := Default(TSCScrollBarState);
  Result.Orientation := sboVertical;
  Result.Bounds      := GetVScrollBarRect;
  Result.ContentSize := FContentHeight;
  Result.ViewSize    := FViewHeight;
  Result.Offset      := FOffsetY;
  Result.PPI         := FPPI;
  Result.Expanded    := FVAreaHover or FVDragging;
  Result.ThumbHot    := FVHover;
  Result.Dragging    := FVDragging;
  Result.HotArrow    := sbpNone;
  Result.ShowArrows  := True;
  Result.Marks       := FVMarks;
end;

function TSCScrollController.HState: TSCScrollBarState;
begin
  Result := Default(TSCScrollBarState);
  Result.Orientation := sboHorizontal;
  Result.Bounds      := GetHScrollBarRect;
  Result.ContentSize := FContentWidth;
  Result.ViewSize    := FViewWidth;
  Result.Offset      := FOffsetX;
  Result.PPI         := FPPI;
  Result.Expanded    := FHAreaHover or FHDragging;
  Result.ThumbHot    := FHHover;
  Result.Dragging    := FHDragging;
  Result.HotArrow    := sbpNone;
  Result.ShowArrows  := True;
end;

function TSCScrollController.BarState(AVertical: Boolean): TSCScrollBarState;
begin
  if AVertical then
  begin
    Result := VState;
  end
  else
  begin
    Result := HState;
  end;
end;

procedure TSCScrollController.TrackClick(AVertical: Boolean; APos: Integer;
  APage: Boolean);
begin
  SetCause(sccTrackPage, AVertical);

  if APage then
  begin
    { 옛 동작 — 한 화면씩. Shift 를 누른 채 누른 경우다. }
    if AVertical then
    begin
      if APos < TSCScrollBarRenderer.ThumbRect(VState).Top then
      begin
        SetOffsetY(FOffsetY - FViewHeight);
      end
      else
      begin
        SetOffsetY(FOffsetY + FViewHeight);
      end;
    end
    else
    begin
      if APos < TSCScrollBarRenderer.ThumbRect(HState).Left then
      begin
        SetOffsetX(FOffsetX - FViewWidth);
      end
      else
      begin
        SetOffsetX(FOffsetX + FViewWidth);
      end;
    end;

    Exit;
  end;

  { 주의: 기하는 렌더러에게 묻는다 — 화살표가 있고 없고에 따라 트랙이 짧아지므로 여기서 다시
    계산하면 누른 자리와 그림이 어긋난다(MouseDown 의 HitTest 와 같은 이유). }
  var LState := VState;
  if not AVertical then
  begin
    LState := HState;
  end;

  var LTrack := TSCScrollBarRenderer.TrackRect(LState);
  var LThumb := TSCScrollBarRenderer.ThumbRect(LState);

  { 누른 곳이 썸의 <b>가운데</b>가 되게 한다 — 썸의 끝을 맞추면 누른 자리보다 한쪽으로
    치우쳐 보인다. 움직일 수 있는 폭은 트랙에서 썸 길이를 뺀 만큼뿐이다. }
  var LPos: Integer;
  var LSpan: Integer;
  var LMax: Integer;

  if AVertical then
  begin
    LPos := APos - LTrack.Top - LThumb.Height div 2;
    LSpan := LTrack.Height - LThumb.Height;
    LMax := MaxOffsetY;
  end
  else
  begin
    LPos := APos - LTrack.Left - LThumb.Width div 2;
    LSpan := LTrack.Width - LThumb.Width;
    LMax := MaxOffsetX;
  end;

  { 썸이 트랙을 꽉 채우면 옮길 자리가 없다 — 0 으로 나누지 않는다. }
  if LSpan <= 0 then
  begin
    Exit;
  end;

  var LOffset := Round(LPos / LSpan * LMax);

  if AVertical then
  begin
    SetOffsetY(LOffset);
  end
  else
  begin
    SetOffsetX(LOffset);
  end;
end;

function TSCScrollController.ThumbRect(AVertical: Boolean): TRect;
begin
  Result := TSCScrollBarRenderer.ThumbRect(BarState(AVertical));
end;

function TSCScrollController.ScrollInfo(AVertical: Boolean): TSCScrollInfo;
begin
  Result.Vertical := AVertical;
  Result.Cause := FCause;

  if AVertical then
  begin
    Result.Offset := FOffsetY;
    Result.MaxOffset := MaxOffsetY;
    Result.ContentSize := FContentHeight;
    Result.ViewSize := FViewHeight;
  end
  else
  begin
    Result.Offset := FOffsetX;
    Result.MaxOffset := MaxOffsetX;
    Result.ContentSize := FContentWidth;
    Result.ViewSize := FViewWidth;
  end;
end;

procedure TSCScrollController.DoScroll;
begin
  if Assigned(FOwner) then
  begin
    FOwner.Invalidate;
  end;

  if Assigned(FOnScroll) then
  begin
    FOnScroll(FOwner);
  end;

  if Assigned(FOnScrollInfo) then
  begin
    var LSender := FMarkSender;
    if LSender = nil then
    begin
      LSender := FOwner;
    end;

    FOnScrollInfo(LSender, ScrollInfo(FCauseVertical));
  end;

  { 원인은 <b>1회성</b>이다. 보고한 뒤 기본값으로 되돌려, 원인을 지정하지 않은 다음 변경이
    직전 원인(휠·드래그 등)을 잘못 물려받지 않게 한다. }
  FCause := sccProgram;
end;

function TSCScrollController.GetHScrollBarRect: TRect;
begin
  var LSBWidth := EffectiveScrollBarWidth;
  Result := Rect(FBarBounds.Left, FBarBounds.Bottom - LSBWidth,
    FBarBounds.Right, FBarBounds.Bottom);
  if HasV then
  begin
    Dec(Result.Right, LSBWidth);
  end;
end;

function TSCScrollController.GetHThumbRect: TRect;
begin
  Result := Rect(0, 0, 0, 0);
  if not HasH then
  begin
    Exit;
  end;

  // 기하는 TSCScrollBarRenderer 가 단일 출처 — 여기서 다시 계산하지 않는다.
  Result := TSCScrollBarRenderer.ThumbRect(HState);
end;

function TSCScrollController.GetVScrollBarRect: TRect;
begin
  // 바는 FBarBounds(컨트롤 안쪽 가장자리) 우측에 배치하고, 트랙 높이는 그 영역 전체.
  // FBarBounds 기본값은 뷰포트와 동일(SetViewport) → 기존 컨트롤 동작 불변.
  var LSBWidth := EffectiveScrollBarWidth;
  Result := Rect(FBarBounds.Right - LSBWidth, FBarBounds.Top,
    FBarBounds.Right, FBarBounds.Bottom);
  if HasH then
  begin
    Dec(Result.Bottom, LSBWidth);
  end;
end;

function TSCScrollController.GetVThumbRect: TRect;
begin
  Result := Rect(0, 0, 0, 0);
  if not HasV then
  begin
    Exit;
  end;

  // 기하는 TSCScrollBarRenderer 가 단일 출처 — 여기서 다시 계산하지 않는다.
  Result := TSCScrollBarRenderer.ThumbRect(VState);
end;

function TSCScrollController.HasH: Boolean;
begin
  Result := (FVisible in [sbvHorizontal, sbvBoth]) and (FContentWidth > FViewWidth);
end;

function TSCScrollController.HasV: Boolean;
begin
  Result := (FVisible in [sbvVertical, sbvBoth]) and (FContentHeight > FViewHeight);
end;

function TSCScrollController.IsDragging: Boolean;
begin
  Result := FVDragging or FHDragging;
end;

function TSCScrollController.IsScrollBarHit(AX, AY: Integer): Boolean;
begin
  Result := (HasV and TSCScrollBarRenderer.ActiveBounds(VState).Contains(Point(AX, AY))) or
    (HasH and TSCScrollBarRenderer.ActiveBounds(HState).Contains(Point(AX, AY)));
end;

function TSCScrollController.MaxOffsetX: Integer;
begin
  Result := FContentWidth - FViewWidth;
  if Result < 0 then
  begin
    Result := 0;
  end;
end;

function TSCScrollController.MaxOffsetY: Integer;
begin
  Result := FContentHeight - FViewHeight;
  if Result < 0 then
  begin
    Result := 0;
  end;
end;

function TSCScrollController.MouseDown(AButton: TMouseButton; AShift: TShiftState;
  AX, AY: Integer): Boolean;
begin
  Result := False;
  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if HasV and TSCScrollBarRenderer.ActiveBounds(VState).Contains(Point(AX, AY)) then
  begin
    { 구성 요소 판정은 렌더러와 동일한 기하를 쓴다 — 화살표가 생기면 트랙이 짧아지므로
      여기서 별도로 계산하면 클릭 지점과 그림이 어긋난다. }
    case TSCScrollBarRenderer.HitTest(VState, AX, AY) of
      sbpThumb:
        begin
          FVDragging := True;
          // 썸 안쪽 어디를 잡았는지(grab offset)를 고정 보관 — 이동 중 재계산하면 어긋난다.
          FVDragStart := AY - TSCScrollBarRenderer.ThumbRect(VState).Top;
          FVDragOffStart := FOffsetY;
          if Assigned(FOwner) then
          begin
            TControlCracker(FOwner).MouseCapture := True;
          end;
        end;

      sbpArrowLess:
        begin
          // 즉시 1스텝 + 누르고 있으면 자동 반복(Windows 동작)
          FRepeatVertical := True;
          ArrowStep(sbpArrowLess);
          StartRepeat(sbpArrowLess, True);
        end;

      sbpArrowMore:
        begin
          FRepeatVertical := True;
          ArrowStep(sbpArrowMore);
          StartRepeat(sbpArrowMore, True);
        end;

      sbpTrackBefore:
        begin
          TrackClick(True, AY, ssShift in AShift);
        end;
    else
      begin
        TrackClick(True, AY, ssShift in AShift);
      end;
    end;

    Result := True;
    Exit;
  end;

  if HasH and TSCScrollBarRenderer.ActiveBounds(HState).Contains(Point(AX, AY)) then
  begin
    case TSCScrollBarRenderer.HitTest(HState, AX, AY) of
      sbpThumb:
        begin
          FHDragging := True;
          // 썸 안쪽 grab offset 고정(위 수직과 동일 이유)
          FHDragStart := AX - TSCScrollBarRenderer.ThumbRect(HState).Left;
          FHDragOffStart := FOffsetX;
          if Assigned(FOwner) then
          begin
            TControlCracker(FOwner).MouseCapture := True;
          end;
        end;

      sbpArrowLess:
        begin
          FRepeatVertical := False;
          ArrowStep(sbpArrowLess);
          StartRepeat(sbpArrowLess, False);
        end;

      sbpArrowMore:
        begin
          FRepeatVertical := False;
          ArrowStep(sbpArrowMore);
          StartRepeat(sbpArrowMore, False);
        end;

      sbpTrackBefore:
        begin
          TrackClick(False, AX, ssShift in AShift);
        end;
    else
      begin
        TrackClick(False, AX, ssShift in AShift);
      end;
    end;

    Result := True;
    Exit;
  end;
end;

procedure TSCScrollController.MouseEnter;
begin
  if not FHovered then
  begin
    FHovered := True;
    if Assigned(FOwner) then
    begin
      FOwner.Invalidate;
    end;
  end;
end;

procedure TSCScrollController.MouseLeave;
begin
  if FHovered or FVHover or FHHover or FVAreaHover or FHAreaHover then
  begin
    FHovered := False;
    FVHover := False;
    FHHover := False;
    FVAreaHover := False;
    FHAreaHover := False;
    if Assigned(FOwner) then
    begin
      FOwner.Invalidate;
    end;
  end;
end;

function TSCScrollController.MouseMove(AShift: TShiftState; AX, AY: Integer): Boolean;
begin
  Result := False;

  { 드래그 환산도 렌더러 기하를 쓴다 — 확장 시 화살표가 트랙을 줄이므로 자체 계산하면
    커서와 썸이 어긋난다. 드래그 시작 시점의 썸 안쪽 물림(grab offset)을 유지한다. }
  if FVDragging then
  begin
    // FVDragStart 는 MouseDown 에서 고정한 썸 안쪽 grab offset 이다.
    SetCause(sccThumbDrag, True);
    SetOffsetY(TSCScrollBarRenderer.OffsetFromThumbPos(VState, AY - FVDragStart));

    Result := True;
    Exit;
  end;

  if FHDragging then
  begin
    SetCause(sccThumbDrag, False);
    SetOffsetX(TSCScrollBarRenderer.OffsetFromThumbPos(HState, AX - FHDragStart));

    Result := True;
    Exit;
  end;

  var LNewV := HasV and PtInRect(GetVThumbRect, Point(AX, AY));
  var LNewH := HasH and PtInRect(GetHThumbRect, Point(AX, AY));
  // 트랙(스크롤바) 영역 호버 — thumb 호버(FVHover/FHHover, active 진하게용)와 별개로,
  // "포커스 없어도 스크롤바 영역에 마우스가 있으면 표시"를 판정하기 위한 상태.
  // 주의: 확장된 동안은 넓어진 띠로 판정한다 — 얇은 띠로 재면 넓어진 부분으로 옮기는 순간 다시
  //   접혀 화살표·굵은 썸을 누를 수 없다.
  var LNewVArea := HasV and TSCScrollBarRenderer.ActiveBounds(VState).Contains(Point(AX, AY));
  var LNewHArea := HasH and TSCScrollBarRenderer.ActiveBounds(HState).Contains(Point(AX, AY));
  if (LNewV <> FVHover) or (LNewH <> FHHover) or (LNewVArea <> FVAreaHover) or (LNewHArea <> FHAreaHover) then
  begin
    FVHover := LNewV;
    FHHover := LNewH;
    FVAreaHover := LNewVArea;
    FHAreaHover := LNewHArea;
    if Assigned(FOwner) then
    begin
      FOwner.Invalidate;
    end;
  end;
end;

function TSCScrollController.MouseUp(AButton: TMouseButton; AShift: TShiftState;
  AX, AY: Integer): Boolean;
begin
  { 버튼을 떼면 화살표 자동 반복을 멈춘다. 반복 중이었다면 이 MouseUp 은 처리된 것으로 본다. }
  var LWasRepeating := FRepeatPart <> sbpNone;
  StopRepeat;

  Result := FVDragging or FHDragging or LWasRepeating;
  if (FVDragging or FHDragging) and Assigned(FOwner) then
  begin
    TControlCracker(FOwner).MouseCapture := False;
  end;

  FVDragging := False;
  FHDragging := False;
end;

{ 주의: <b>고해상도 휠은 120 보다 <u>작은</u> 델타를 보낸다.</b> 정밀 터치패드와 요즘
  마우스가 그렇다 — 한 칸(<c>WHEEL_DELTA</c>=120)을 여러 조각으로 잘게 나눠 보낸다.
  <c>-(AWheelDelta div 120) * LStep</c> 식은 그런 델타에서 <b>언제나 0</b> 이라
  <b>한 칸도 안 움직인다</b>(델타 40 을 여섯 번 보내도 화면이 그대로 — 「어떤 마우스로는
  되고 어떤 마우스로는 안 되는」 증상이 된다).
  주의: <b>버리지 않고 모은다.</b> 남은 조각을 들고 있다가 한 칸이 차면 그만큼 움직인다 —
    작은 델타도 결국 스크롤되고, 큰 델타(120)는 그대로 한 칸이다.
  주의: <b>방향이 바뀌면 모아 둔 것을 버린다</b> — 위로 굴리다 아래로 꺾을 때 남은 조각이
    반대로 더해지면 첫 칸이 굼떠진다. }
function TSCScrollController.MouseWheel(AShift: TShiftState; AWheelDelta: Integer): Boolean;
begin
  var LStep := MulDiv(WHEEL_STEP, FPPI, 96);

  if ssShift in AShift then
  begin
    if HasH then
    begin
      if (FWheelRemX <> 0) and ((FWheelRemX > 0) <> (AWheelDelta > 0)) then
      begin
        FWheelRemX := 0;
      end;

      Inc(FWheelRemX, AWheelDelta);
      var LNotch := FWheelRemX div WHEEL_DELTA;
      Dec(FWheelRemX, LNotch * WHEEL_DELTA);

      if LNotch <> 0 then
      begin
        SetCause(sccWheel, False);
        SetOffsetX(FOffsetX - LNotch * LStep);
      end;

      Result := True;
      Exit;
    end;
  end
  else
  begin
    if HasV then
    begin
      if (FWheelRemY <> 0) and ((FWheelRemY > 0) <> (AWheelDelta > 0)) then
      begin
        FWheelRemY := 0;
      end;

      Inc(FWheelRemY, AWheelDelta);
      var LNotch := FWheelRemY div WHEEL_DELTA;
      Dec(FWheelRemY, LNotch * WHEEL_DELTA);

      if LNotch <> 0 then
      begin
        SetCause(sccWheel, True);
        SetOffsetY(FOffsetY - LNotch * LStep);
      end;

      Result := True;
      Exit;
    end;
  end;

  Result := False;
end;

procedure TSCScrollController.Paint(AD2D: TSCD2DCanvas);
begin
  { Windows 11 표준 2단계 — 모든 SC 컨트롤이 이 규칙 하나를 공유한다(SCGrid 포함).
      0) 숨김  : 마우스가 컨트롤 밖 + 포커스 없음
      1) 얇은 바: 컨트롤 위 호버 또는 포커스  → 썸만 가늘게(트랙·화살표 없음)
      2) 굵은 바: 스크롤바 띠 위 호버/드래그  → 트랙 + 굵은 썸 + 화살표
    AutoHide=False 면 0단계를 건너뛰어 내용이 넘치는 한 항상 표시한다(에디터/메모). }
  if FAutoHide and not (FHovered or FHasFocus or FVDragging or FHDragging) then
  begin
    Exit;
  end;

  if HasV then
  begin
    TSCScrollBarRenderer.Paint(AD2D, VState, FMarkSender, FOnMarkDraw);
  end;

  if HasH then
  begin
    TSCScrollBarRenderer.Paint(AD2D, HState, FMarkSender, FOnMarkDraw);
  end;
end;

procedure TSCScrollController.ScrollBy(ADX, ADY: Integer);
begin
  var LOldX := FOffsetX;
  var LOldY := FOffsetY;
  FOffsetX := FOffsetX + ADX;
  FOffsetY := FOffsetY + ADY;
  ClampOffsets;
  if (FOffsetX <> LOldX) or (FOffsetY <> LOldY) then
  begin
    DoScroll;
  end;
end;

procedure TSCScrollController.SetContentSize(AWidth, AHeight: Integer);
begin
  FContentWidth := AWidth;
  FContentHeight := AHeight;
  ClampOffsets;
end;

procedure TSCScrollController.SetHasFocus(AValue: Boolean);
begin
  if AValue <> FHasFocus then
  begin
    FHasFocus := AValue;
    if Assigned(FOwner) then
    begin
      FOwner.Invalidate;
    end;
  end;
end;

{ 다음 DoScroll 이 보고할 원인을 기록한다. 오프셋을 바꾸기 <b>직전</b>에 호출한다.
  기본값은 sccProgram 이므로, 원인을 지정하지 않은 경로(외부 코드의 OffsetX/Y 대입 등)는
  자동으로 "코드에 의한 스크롤"로 보고된다. }
procedure TSCScrollController.SetCause(ACause: TSCScrollCause; AVertical: Boolean);
begin
  FCause := ACause;
  FCauseVertical := AVertical;
end;

procedure TSCScrollController.SetOffsetX(AValue: Integer);
begin
  { 원인이 지정되지 않은(=코드에 의한) 변경이면 축은 여기서 확정한다. }
  if FCause = sccProgram then
  begin
    FCauseVertical := False;
  end;

  if AValue > MaxOffsetX then
  begin
    AValue := MaxOffsetX;
  end;

  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if AValue <> FOffsetX then
  begin
    FOffsetX := AValue;
    DoScroll;
  end;
end;

procedure TSCScrollController.SetOffsetY(AValue: Integer);
begin
  if FCause = sccProgram then
  begin
    FCauseVertical := True;
  end;

  if AValue > MaxOffsetY then
  begin
    AValue := MaxOffsetY;
  end;

  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if AValue <> FOffsetY then
  begin
    FOffsetY := AValue;
    DoScroll;
  end;
end;

procedure TSCScrollController.SetViewport(const ARect: TRect);
begin
  FViewLeft := ARect.Left;
  FViewTop := ARect.Top;
  FViewWidth := ARect.Width;
  FViewHeight := ARect.Height;
  FBarBounds := ARect;   // 기본: 바 영역 = 뷰포트(SetBarBounds 로 별도 지정 가능)
  ClampOffsets;
end;

procedure TSCScrollController.SetBarBounds(const ARect: TRect);
begin
  // 스크롤바를 그릴 영역(컨트롤 안쪽 가장자리). 텍스트 패딩과 무관하게 가장자리에 붙이려는
  // 컨트롤(예: 메모)이 뷰포트와 다른 영역을 지정한다. SetViewport 이후에 호출해야 한다.
  FBarBounds := ARect;
end;

procedure TSCScrollController.SetViewportSize(AWidth, AHeight: Integer);
begin
  SetViewport(Rect(0, 0, AWidth, AHeight));
end;

function TSCScrollController.ViewportRect: TRect;
begin
  Result := Rect(FViewLeft, FViewTop, FViewLeft + FViewWidth, FViewTop + FViewHeight);
end;
{$ENDREGION}

initialization

finalization
  { repeater 목록 해제. 여기 남아 있는 항목이 있다면 타이머를 켠 채 해제된 것이므로
    (정상 경로에서는 Destroy 가 Stop 으로 비운다) 리스트만 지운다. }
  GRepeaters.Free;
  GRepeaters := nil;

end.
