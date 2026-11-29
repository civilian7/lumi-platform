/// <summary>
///   눈금자(Ruler) 컨트롤. 가로/세로 방향으로 눈금·숫자 레이블·현재 위치 마커·
///   가이드라인을 D2D 로 렌더링합니다. 디자이너(SCReport)의 룰러를 공통 SC 컨트롤로
///   승격한 것으로, 워크스페이스의 줌(<see cref="Scale"/>)·스크롤(<see cref="Offset"/>/
///   <see cref="Origin"/>)에 연동해 좌표를 표시합니다.
/// </summary>
unit SCRuler;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  SCProperty,     { TSCProperty — Tick 그룹 프로퍼티 }
  SCBase,
  SCTheme,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

{ 96DPI 기준 눈금 기본 길이 — published 프로퍼티의 default 절이 참조하므로 interface 에 둔다.
  주의: const 블록은 type 절 <b>앞</b>에 놓는다. type 중간에 넣으면 forward 선언이 깨진다. }
const
  CTickMinor = 3;    // 보조 눈금 길이
  CTickMid   = 6;    // 중간 눈금 길이
  CTickMajor = 10;   // 주 눈금 길이(레이블 동반)

type
  /// <summary>
  ///   눈금자 방향.
  /// </summary>
  TSCRulerOrientation = (
    roHorizontal,
    roVertical
  );

  /// <summary>
  ///   눈금 단위.
  /// </summary>
  /// <remarks>
  ///   주의: 새 단위는 반드시 <b>끝에</b> 추가한다 — <c>Units</c> 는 published 라 DFM 에
  ///   서수로 저장되고, 중간에 끼우면 기존 폼이 다른 단위로 열린다.
  /// </remarks>
  TSCRulerUnits = (
    ruPixel,
    ruCm,
    ruInch,
    /// <summary>밀리미터. 문서 편집기(용지·여백)에서 쓰는 단위다.</summary>
    ruMm
  );

  /// <summary>
  ///   <see cref="TSCRulerUnits"/> 를 표시 문자열로 변환합니다.
  /// </summary>
  TSCRulerUnitsHelper = record helper for TSCRulerUnits
    /// <summary>단위 약어('px'/'cm'/'in'/'mm')를 반환합니다.</summary>
    function ToString: string;
    /// <summary>이 단위 1 이 몇 논리 픽셀(96DPI, Scale 미적용)인지 반환합니다.</summary>
    function ToPixels: Double;
    /// <summary>보조 눈금 1칸의 기본 단위값(px=1, cm/inch=0.1, mm=1).</summary>
    function DefaultMinorStep: Double;
    /// <summary>기본 중간 눈금 주기(보조 눈금 개수). px=50, 그 외 5.</summary>
    function DefaultMidEvery: Integer;
    /// <summary>기본 주 눈금 주기(보조 눈금 개수). px=100, 그 외 10.</summary>
    function DefaultMajorEvery: Integer;
  end;

  /// <summary>
  ///   마커 이동 이벤트. 포인터가 눈금자 위에서 움직일 때 발생하며, 위치는
  ///   논리 픽셀(96DPI 기준, <see cref="Scale"/> 미적용) 좌표로 전달됩니다.
  /// </summary>
  TSCRulerMarkerEvent = procedure(Sender: TObject; APosition: Double) of object;

  /// <summary>
  ///   가이드 추가/삭제 이벤트. 위치는 논리 픽셀 좌표입니다.
  /// </summary>
  TSCRulerGuideEvent = procedure(Sender: TObject; APosition: Double) of object;

  /// <summary>
  ///   눈금자의 눈금 속성(색·주/중간/보조 길이)을 묶는 그룹 프로퍼티.
  /// </summary>
  /// <remarks>
  ///   길이는 전부 <b>96DPI 논리 px</b> 다 — 렌더가 그릴 때 현재 DPI 로 스케일한다.
  ///   음수는 0 으로 클램프하며(눈금 숨김), 상한은 두지 않는다(두께보다 길면 렌더가 자른다).
  /// </remarks>
  TSCRulerTick = class(TSCProperty)
  strict private
    FColor: TColor;
    FMajorEvery: Integer;
    FMajorLen: Integer;
    FMidEvery: Integer;
    FMidLen: Integer;
    FMinorLen: Integer;
    FMinorStep: Double;
    procedure SetColor(const AValue: TColor);
    procedure SetEvery(var AField: Integer; AValue: Integer);
    procedure SetLen(var AField: Integer; AValue: Integer);
    procedure SetMajorEvery(const AValue: Integer);
    procedure SetMajorLen(const AValue: Integer);
    procedure SetMidEvery(const AValue: Integer);
    procedure SetMidLen(const AValue: Integer);
    procedure SetMinorLen(const AValue: Integer);
    procedure SetMinorStep(const AValue: Double);
    function  IsMajorEveryStored: Boolean;
    function  IsMidEveryStored: Boolean;
    function  IsMinorStepStored: Boolean;
  private
    { 주인이 세운 기본 눈금 체계 — 이 값 그대로면 .dfm 에 쓰지 않는다(SetBaseline). }
    FBaseMajorEvery: Integer;
    FBaseMidEvery: Integer;
    FBaseMinorStep: Double;
  public
    constructor Create(AOwner: TPersistent = nil); reintroduce;
    /// <summary>
    ///   주인 컨트롤의 기본 눈금 체계를 세운다 — 값을 대입하고, 그 값을 <c>.dfm</c> 저장 판정의 기준으로 삼는다.
    /// </summary>
    /// <param name="AMinorStep">보조 눈금 간격(단위값). 0 이면 단위별 기본.</param>
    /// <param name="AMidEvery">중간 눈금 주기.</param>
    /// <param name="AMajorEvery">주 눈금 주기.</param>
    procedure SetBaseline(const AMinorStep: Double; AMidEvery, AMajorEvery: Integer);
    procedure Assign(ASource: TPersistent); override;
    { 주의: ChangeScale 을 두지 않는다 — 길이는 96DPI 논리값으로 보관하고 렌더가
      MulDiv(값, PPI, 96) 로 그린다. 여기서 또 스케일하면 이중 적용된다. }
  published
    /// <summary>눈금 선 색. <c>clNone</c>(기본)이면 <c>Theme('text.secondary')</c>.</summary>
    property Color: TColor read FColor write SetColor default clNone;
    /// <summary>
    ///   주 눈금(숫자 레이블 동반) 길이(96DPI 논리 px, 기본 10).
    /// </summary>
    property MajorLen: Integer read FMajorLen write SetMajorLen default CTickMajor;
    /// <summary>중간 눈금 길이(96DPI 논리 px, 기본 6).</summary>
    property MidLen: Integer read FMidLen write SetMidLen default CTickMid;
    /// <summary>보조(서브) 눈금 길이(96DPI 논리 px, 기본 3).</summary>
    property MinorLen: Integer read FMinorLen write SetMinorLen default CTickMinor;

    /// <summary>
    ///   보조 눈금 하나의 간격을 <b>현재 단위값</b>으로 지정합니다. 0(기본)이면 단위별
    ///   기본값(px=1, cm/inch=0.1, mm=1)을 씁니다.
    /// </summary>
    /// <remarks>
    ///   눈금 촘촘함을 단위와 <b>따로</b> 정하기 위한 것이다. 예를 들어 문서 편집기의
    ///   mm 눈금자는 1mm 마다 그으면 너무 빽빽해서 <c>MinorStep=10</c>(1cm 간격)으로 둔다.
    /// </remarks>
    property MinorStep: Double read FMinorStep write SetMinorStep stored IsMinorStepStored;
    /// <summary>
    ///   중간 눈금 주기(보조 눈금 <b>개수</b>). 0(기본)이면 단위별 기본값(px=50, 그 외 5).
    ///   1 이하로 두면 중간 눈금을 그리지 않습니다.
    /// </summary>
    property MidEvery: Integer read FMidEvery write SetMidEvery stored IsMidEveryStored nodefault;
    /// <summary>
    ///   주 눈금(숫자 레이블 동반) 주기(보조 눈금 <b>개수</b>). 0(기본)이면 단위별
    ///   기본값(px=100, 그 외 10).
    /// </summary>
    /// <remarks>
    ///   <c>MinorStep</c> 과 함께 쓰면 눈금 체계를 그대로 옮길 수 있다 — 예를 들어
    ///   <c>Units=ruMm; MinorStep=10; MidEvery=0; MajorEvery=2</c> 는 1cm 마다 눈금을 긋고
    ///   2칸(=2cm)마다 숫자를 붙이는 문서 편집기식 눈금이 된다.
    /// </remarks>
    property MajorEvery: Integer read FMajorEvery write SetMajorEvery stored IsMajorEveryStored nodefault;
  end;

  /// <summary>
  ///   테마 적용 눈금자. 눈금(주/보조)·숫자 레이블·현재 위치 마커·가이드라인을 그립니다.
  ///   좌표계는 <b>논리 픽셀</b>(96DPI 기준)이며, 화면 배치는
  ///   <c>화면좌표 = Offset - Origin + 논리좌표 * Scale</c> 규칙을 따릅니다.
  ///
  ///   HWND 가 없는 그래픽 컨트롤이라 UIA 에는 부모 SC 컨트롤의 <b>프래그먼트</b>로 노출된다
  ///   (<c>TSCUIAProvider.AppendGraphicChildren</c>) — 부모가 SC 컨트롤일 때만 나타난다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCRuler = class(TSCGraphicControl, ISCAccessible)
  private
    FGuides: TStringList;
    FMarkerPosition: Double;
    FTrackControl: TControl;
    FTrackOldProc: TWndMethod;
    FOffset: Integer;
    FOrigin: Integer;
    FOrientation: TSCRulerOrientation;
    FScale: Double;
    FShowGuides: Boolean;
    FShowMarker: Boolean;
    FTick: TSCRulerTick;
    FUnits: TSCRulerUnits;
    FLabelsAbsolute: Boolean;
    FZeroPosition: Double;

    FOnGuideAdded: TSCRulerGuideEvent;
    FOnGuideRemoved: TSCRulerGuideEvent;
    FOnMarkerMove: TSCRulerMarkerEvent;

    procedure SetMarkerPosition(const AValue: Double);
    procedure SetTrackControl(AValue: TControl);
    /// <summary>
    ///   <see cref="TrackControl"/> 의 메시지를 가로채는 훅. 원래 처리기로 <b>반드시</b>
    ///   넘긴다 — 그래야 대상의 OnMouseMove 등 앱 이벤트가 그대로 살아 있다.
    /// </summary>
    procedure TrackControlProc(var AMessage: TMessage);
    procedure SetOffset(const AValue: Integer);
    procedure SetOrigin(const AValue: Integer);
    procedure SetTick(const AValue: TSCRulerTick);
    procedure TickChanged(ASender: TObject);
    procedure SetOrientation(const AValue: TSCRulerOrientation);
    procedure SetScale(const AValue: Double);
    procedure SetShowGuides(const AValue: Boolean);
    procedure SetShowMarker(const AValue: Boolean);
    procedure SetUnits(const AValue: TSCRulerUnits);
    procedure SetLabelsAbsolute(const AValue: Boolean);
    procedure SetZeroPosition(const AValue: Double);
    function  IsFontStored: Boolean;
    function  IsMarkerPositionStored: Boolean;
    function  IsScaleStored: Boolean;
    function  IsZeroPositionStored: Boolean;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
  protected
    /// <summary>현재 DPI. 부모의 CurrentPPI 를 쓰고, 없으면 자신의 CurrentPPI.</summary>
    function  GetRulerPPI: Integer;
    /// <summary>화면 좌표(주축)에서 논리 픽셀 위치를 역산합니다.</summary>
    function  ScreenToLogical(AScreen: Integer): Double;
    /// <summary>논리 픽셀 위치를 화면 좌표(주축)로 변환합니다. <see cref="ScreenToLogical"/> 의 역.</summary>
    /// <param name="ALogical">논리 픽셀 위치.</param>
    /// <returns>주축 화면 좌표.</returns>
    function  LogicalToScreen(const ALogical: Double): Integer;
    /// <summary>유효 배율 — <see cref="Scale"/> 가 0 이하면 1.0.</summary>
    function  EffectiveScale: Double;

    /// <summary>
    ///   눈금을 그리기 <b>전에</b> 호출되는 확장 훅(배경 위, 눈금 아래).
    /// </summary>
    /// <remarks>
    ///   용지·여백처럼 눈금에 <b>가려져야</b> 하는 것을 파생이 여기서 그린다.
    ///   <c>D2D</c> 는 이미 <c>BeginD2DPaint</c> 된 상태다 — 직접 Begin/End 하지 않는다.
    /// </remarks>
    procedure DrawUnderlay; virtual;
    /// <summary>
    ///   눈금·가이드·마커를 그린 <b>뒤에</b> 호출되는 확장 훅(맨 위).
    /// </summary>
    /// <remarks>들여쓰기 마커처럼 눈금 위에 떠야 하는 것을 파생이 여기서 그린다.</remarks>
    procedure DrawOverlay; virtual;
    procedure DblClick; override;
    procedure DoPaint; override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;

    // ISCAccessible — UIA 에는 눈금자에 해당하는 표준 역할이 없어 urCustom 으로 노출하고,
    // 읽을 값은 현재 마커 위치를 단위 문자열로 준다(PositionToText). 패턴은 없다 —
    // 그래픽 자식은 Id 위임 경로가 없어 패턴을 광고하면 죽은 패턴이 된다.
    /// <summary>UIA 역할 — 표준 역할이 없어 urCustom.</summary>
    function  UIARole: TSCUIARole;
    /// <summary>UIA Name — Hint(없으면 컴포넌트 Name).</summary>
    function  UIAName: string;
    /// <summary>UIA Value — 현재 마커 위치의 단위 표시 문자열(예: '2.50 cm').</summary>
    function  UIAValue: string;
    function  UIAPatterns: TSCUIAPatterns;
    function  UIAEnabled: Boolean;
    procedure UIAInvoke;
    function  UIAToggleState: TSCUIAToggle;
    procedure UIAToggle;
    function  UIAReadOnly: Boolean;
    procedure UIASetValue(const AValue: string);
    function  UIAElements: TSCUIAElements;
    procedure UIAElementInvoke(const AId: Integer);
    procedure UIAElementSelect(const AId: Integer);
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>지정 논리 픽셀 위치에 가이드를 추가합니다. <see cref="OnGuideAdded"/> 발생.</summary>
    /// <param name="APosition">가이드 위치(논리 픽셀).</param>
    procedure AddGuide(const APosition: Double);
    /// <summary>모든 가이드를 제거합니다.</summary>
    procedure ClearGuides;
    /// <summary>
    ///   외부 좌표로 마커를 갱신합니다. <see cref="TrackControl"/> 로 자동 추적이 안 되는
    ///   배치(부모가 다른 경우 등)에서 앱이 직접 부릅니다.
    /// </summary>
    /// <param name="APoint">눈금자 <b>클라이언트 좌표</b> 기준 위치.</param>
    procedure TrackPoint(const APoint: TPoint);
    /// <summary>지정 위치 근처의 가이드를 제거합니다. 제거 시 <see cref="OnGuideRemoved"/> 발생.</summary>
    /// <param name="APosition">기준 위치(논리 픽셀).</param>
    /// <returns>가이드를 제거했으면 True.</returns>
    function  RemoveGuideNear(const APosition: Double): Boolean;
    /// <summary>논리 픽셀 위치를 현재 단위 표시 문자열로 변환합니다(예: '2.50 cm').</summary>
    /// <param name="APosition">변환할 위치(논리 픽셀).</param>
    /// <returns>단위 접미어를 포함한 표시 문자열.</returns>
    function  PositionToText(const APosition: Double): string;

    /// <summary>
    ///   가이드라인 위치 목록(논리 픽셀 문자열). 워크스페이스가 직접 채우거나 읽어
    ///   가이드선을 그리는 데 사용합니다. 목록을 바꾼 뒤에는 <see cref="Invalidate"/> 하십시오.
    /// </summary>
    property Guides: TStringList read FGuides;
  published
    /// <summary>눈금자 방향. 변경 시 교차축 크기(가로=Height, 세로=Width)를 기본 두께로 맞춥니다.</summary>
    property Orientation: TSCRulerOrientation read FOrientation write SetOrientation default roHorizontal;
    /// <summary>눈금의 색과 주/중간/보조 길이 그룹.</summary>
    property Tick: TSCRulerTick read FTick write SetTick;
    /// <summary>눈금 단위(픽셀/cm/inch/mm).</summary>
    property Units: TSCRulerUnits read FUnits write SetUnits default ruCm;
    /// <summary>
    ///   눈금 <b>0 이 놓이는</b> 논리 픽셀 위치. 기본 0(콘텐츠 원점과 일치).
    /// </summary>
    /// <remarks>
    ///   문서 편집기 눈금자는 용지 왼쪽이 아니라 <b>좌측 여백 끝</b>이 0 이고 여백 구간은
    ///   0 왼쪽(음수 인덱스)에 놓인다 — 그 배치를 만들 때 쓴다.
    ///   <see cref="LabelsAbsolute"/> 와 함께 쓰면 왼쪽 구간도 양수로 표시된다.
    /// </remarks>
    property ZeroPosition: Double read FZeroPosition write SetZeroPosition stored IsZeroPositionStored;
    /// <summary>
    ///   <see cref="ZeroPosition"/> 왼쪽(음수) 구간의 레이블을 <b>절대값</b>으로 표시할지.
    ///   기본 False(음수 그대로).
    /// </summary>
    /// <remarks>
    ///   문서 편집기 눈금자는 여백 구간을 "-25" 가 아니라 "25" 로 보여준다 — 여백 폭을
    ///   읽는 자리라 부호가 의미 없기 때문이다.
    /// </remarks>
    property LabelsAbsolute: Boolean read FLabelsAbsolute write SetLabelsAbsolute default False;
    /// <summary>줌 배율. 논리 픽셀 1단위가 차지하는 화면 픽셀 수(1.0 = 100%).</summary>
    property Scale: Double read FScale write SetScale stored IsScaleStored;
    /// <summary>콘텐츠 원점의 화면 픽셀 오프셋. 보통 두 눈금자가 만나는 코너 폭을 반영합니다.</summary>
    property Offset: Integer read FOffset write SetOffset default 0;
    /// <summary>스크롤 원점(화면 픽셀). 워크스페이스 스크롤 위치에 연동합니다.</summary>
    property Origin: Integer read FOrigin write SetOrigin default 0;
    /// <summary>현재 위치 마커의 논리 픽셀 좌표. <see cref="ShowMarker"/> 가 True 일 때 표시됩니다.</summary>
    property MarkerPosition: Double read FMarkerPosition write SetMarkerPosition stored IsMarkerPositionStored;
    /// <summary>현재 위치 마커 표시 여부.</summary>
    property ShowMarker: Boolean read FShowMarker write SetShowMarker default True;
    /// <summary>가이드라인 표시 여부. True 면 더블클릭으로 가이드 추가, 우클릭으로 제거합니다.</summary>
    property ShowGuides: Boolean read FShowGuides write SetShowGuides default False;
    /// <summary>눈금 숫자 글꼴. 생성자가 세우는 작은 글꼴(Segoe UI 7pt) 그대로면 <c>.dfm</c> 에 쓰지 않는다.</summary>
    property Font stored IsFontStored;
    /// <summary>
    ///   마우스를 따라갈 <b>대상 컨트롤</b>(편집기·디자이너 캔버스 등).
    ///   지정하면 그 컨트롤 위에서 마우스가 움직일 때 눈금자 마커가 함께 움직입니다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>눈금자 자신</b> 위의 움직임만 보면 정작 보고 싶은 내용 영역의 커서 위치가
    ///   마커에 나타나지 않는다.
    ///
    ///   대상의 <c>WindowProc</c> 를 이어 받아 마우스 이동만 엿본다 — 원래 처리기로 그대로
    ///   넘기므로 대상의 <c>OnMouseMove</c> 는 앱이 계속 쓸 수 있다.
    ///
    ///   좌표는 <b>같은 부모</b>를 전제로 맞춘다(눈금자와 대상이 형제인 흔한 배치).
    ///   부모가 다르면 <see cref="TrackPoint"/> 로 직접 넘긴다.
    /// </remarks>
    property TrackControl: TControl read FTrackControl write SetTrackControl;

    /// <summary>가이드가 추가될 때 발생합니다.</summary>
    property OnGuideAdded: TSCRulerGuideEvent read FOnGuideAdded write FOnGuideAdded;
    /// <summary>가이드가 제거될 때 발생합니다.</summary>
    property OnGuideRemoved: TSCRulerGuideEvent read FOnGuideRemoved write FOnGuideRemoved;
    /// <summary>포인터가 눈금자 위에서 움직일 때 발생합니다(위치=논리 픽셀).</summary>
    property OnMarkerMove: TSCRulerMarkerEvent read FOnMarkerMove write FOnMarkerMove;
  end;

  /// <summary>
  ///   수평·수직 눈금자가 만나는 <b>모서리를 메우는</b> 작은 사각 컨트롤.
  /// </summary>
  /// <remarks>
  ///   편집기·디자이너처럼 위와 왼쪽에 눈금자를 두면 좌상단이 비는데, 그 자리를 그냥 두면
  ///   두 눈금자의 배경·테두리가 어긋나 보인다.
  ///   눈금자와 <b>같은 배경·테두리 토큰</b>을 쓰므로 별도로 색을 맞출 필요가 없다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCRulerCorner = class(TSCGraphicControl, ISCAccessible)
  private
    { ISCAccessible — 눈금자 꼭지점 — 장식이라 이름만 알린다.
      HWND 가 없어 자기 창으로는 노출될 수 없다. 부모 컨트롤의 프로바이더가
      AppendGraphicChildren 에서 이 인터페이스를 찾아 프래그먼트로 낸다. }
    function  UIARole: TSCUIARole;
    function  UIAName: string;
    function  UIAValue: string;
    function  UIAPatterns: TSCUIAPatterns;
    function  UIAEnabled: Boolean;
    procedure UIAInvoke;
    function  UIAToggleState: TSCUIAToggle;
    procedure UIAToggle;
    function  UIAReadOnly: Boolean;
    procedure UIASetValue(const AValue: string);
    function  UIAElements: TSCUIAElements;
    procedure UIAElementInvoke(const AId: Integer);
    procedure UIAElementSelect(const AId: Integer);
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);
  private
    FBorderColor: TColor;
    FColor: TColor;
    FShowBorder: Boolean;

    procedure SetBorderColor(AValue: TColor);
    procedure SetColor(AValue: TColor);
    procedure SetShowBorder(AValue: Boolean);
  protected
    procedure DoPaint; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    /// <summary>배경색. <c>clNone</c>(기본)이면 눈금자와 같은 테마 배경.</summary>
    property Color: TColor read FColor write SetColor default clNone;
    /// <summary>테두리 색. <c>clNone</c>(기본)이면 테마.</summary>
    property BorderColor: TColor read FBorderColor write SetBorderColor default clNone;
    /// <summary>오른쪽·아래 테두리를 그릴지. 기본 True — 눈금자 테두리와 이어진다.</summary>
    property ShowBorder: Boolean read FShowBorder write SetShowBorder default True;

    property Align;
    property Anchors;
    property Height;
    property Visible;
    property Width;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Vcl.Forms,
  System.Math,
  SCDirect2D;
{$ENDREGION}

{ 96DPI 기준 논리 상수 }
const
  CDefaultThickness = 22;   // 눈금자 교차축 두께
  { CTickMinor/Mid/Major 는 published 프로퍼티의 default 절이 참조하므로 interface 로 올렸다. }
  CDefaultLength = 240;     // 주축 기본 길이

  { 단위별 논리 픽셀 환산(Scale 1.0 기준) }
  CInchPx = 96.0;                     // 1 inch = 96 논리 px
  CCmPx = 96.0 / 2.54;                // 1 cm ≈ 37.7953 논리 px
  CMmPx = 96.0 / 25.4;                // 1 mm ≈ 3.7795 논리 px
  CGuideTolerancePx = 5.0;            // 가이드 제거 히트 허용(논리 px)

{$REGION 'TSCRulerUnitsHelper'}

function TSCRulerUnitsHelper.ToString: string;
begin
  case Self of
    ruPixel:
      Result := 'px';
    ruCm:
      Result := 'cm';
    ruInch:
      Result := 'in';
    ruMm:
      Result := 'mm';
  else
    Result := '';
  end;
end;

function TSCRulerUnitsHelper.ToPixels: Double;
begin
  case Self of
    ruInch:
      Result := CInchPx;
    ruCm:
      Result := CCmPx;
    ruMm:
      Result := CMmPx;
  else
    { ruPixel }
    Result := 1.0;
  end;
end;

function TSCRulerUnitsHelper.DefaultMinorStep: Double;
begin
  case Self of
    ruCm, ruInch:
      Result := 0.1;   // 1/10 단위(1mm·1/10인치)마다 보조 눈금
  else
    { ruPixel·ruMm — 단위 1 이 이미 충분히 작다 }
    Result := 1.0;
  end;
end;

function TSCRulerUnitsHelper.DefaultMidEvery: Integer;
begin
  if Self = ruPixel then
  begin
    Exit(50);
  end;

  Result := 5;
end;

function TSCRulerUnitsHelper.DefaultMajorEvery: Integer;
begin
  if Self = ruPixel then
  begin
    Exit(100);
  end;

  Result := 10;
end;

{$ENDREGION}

{$REGION 'TSCRulerTick'}

constructor TSCRulerTick.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner);

  FColor := clNone;
  FMajorLen := CTickMajor;
  FMidLen := CTickMid;
  FMinorLen := CTickMinor;
end;

procedure TSCRulerTick.Assign(ASource: TPersistent);
begin
  if ASource is TSCRulerTick then
  begin
    var LSrc := TSCRulerTick(ASource);
    FColor := LSrc.FColor;
    FMajorEvery := LSrc.FMajorEvery;
    FMajorLen := LSrc.FMajorLen;
    FMidEvery := LSrc.FMidEvery;
    FMidLen := LSrc.FMidLen;
    FMinorLen := LSrc.FMinorLen;
    FMinorStep := LSrc.FMinorStep;
    Change(pcRepaint);

    Exit;
  end;

  inherited;
end;

procedure TSCRulerTick.SetColor(const AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Change(pcRepaint);
  end;
end;

procedure TSCRulerTick.SetEvery(var AField: Integer; AValue: Integer);
begin
  { 주기 공통 세터 — 음수는 0(=단위 기본값 사용)으로 접는다. }
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if AField <> AValue then
  begin
    AField := AValue;
    Change(pcRepaint);
  end;
end;

procedure TSCRulerTick.SetMajorEvery(const AValue: Integer);
begin
  SetEvery(FMajorEvery, AValue);
end;

procedure TSCRulerTick.SetMidEvery(const AValue: Integer);
begin
  SetEvery(FMidEvery, AValue);
end;

procedure TSCRulerTick.SetBaseline(const AMinorStep: Double; AMidEvery, AMajorEvery: Integer);
begin
  FBaseMinorStep := AMinorStep;
  FBaseMidEvery := AMidEvery;
  FBaseMajorEvery := AMajorEvery;
  MinorStep := AMinorStep;
  MidEvery := AMidEvery;
  MajorEvery := AMajorEvery;
end;

function TSCRulerTick.IsMajorEveryStored: Boolean;
begin
  Result := FMajorEvery <> FBaseMajorEvery;
end;

function TSCRulerTick.IsMidEveryStored: Boolean;
begin
  Result := FMidEvery <> FBaseMidEvery;
end;

function TSCRulerTick.IsMinorStepStored: Boolean;
begin
  Result := not SameValue(FMinorStep, FBaseMinorStep);
end;

procedure TSCRulerTick.SetMinorStep(const AValue: Double);
begin
  { 음수는 0(=단위 기본값)으로. 0 보다 크지만 지나치게 작으면 눈금이 무한히 촘촘해져
    렌더 루프가 길어지므로 렌더 쪽에서 픽셀 간격으로 한 번 더 거른다. }
  var LValue := AValue;
  if LValue < 0 then
  begin
    LValue := 0;
  end;

  if FMinorStep <> LValue then
  begin
    FMinorStep := LValue;
    Change(pcRepaint);
  end;
end;

procedure TSCRulerTick.SetLen(var AField: Integer; AValue: Integer);
begin
  { 눈금 길이 공통 세터 — 0 미만은 0 으로(눈금 숨김), 상한은 두지 않는다
    (두께보다 길면 렌더가 알아서 잘린다). }
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if AField <> AValue then
  begin
    AField := AValue;
    Change(pcRepaint);
  end;
end;

procedure TSCRulerTick.SetMajorLen(const AValue: Integer);
begin
  SetLen(FMajorLen, AValue);
end;

procedure TSCRulerTick.SetMidLen(const AValue: Integer);
begin
  SetLen(FMidLen, AValue);
end;

procedure TSCRulerTick.SetMinorLen(const AValue: Integer);
begin
  SetLen(FMinorLen, AValue);
end;

{$ENDREGION}

{$REGION 'TSCRuler'}

constructor TSCRuler.Create(AOwner: TComponent);
begin
  inherited;

  FGuides := TStringList.Create;
  FScale := 1.0;
  FUnits := ruCm;
  FOrientation := roHorizontal;
  FShowMarker := True;
  FShowGuides := False;
  FMarkerPosition := -1;

  { 눈금 기본값은 기존 상수와 같게 둔다(회귀 0). }
  FTick := TSCRulerTick.Create(Self);
  FTick.OnChanged := TickChanged;

  { 작은 눈금 글꼴 — 상속 Font 를 룰러용으로 조정 }
  Font.Name := 'Segoe UI';
  Font.Size := 7;

  { 기본 크기 — 가로 방향 기준. 주의: 둘 다 <b>96DPI 논리값</b>이다. 배율은 컨트롤이 부모에
    붙을 때 <c>TControl.ChangeScale</c> 이 입힌다 — 여기서 미리 올리면 두 번 곱해진다
    (Width 는 안 올리고 Height 만 올려 한 축만 어긋나 있었다). }
  Width := CDefaultLength;
  Height := CDefaultThickness;
end;

destructor TSCRuler.Destroy;
begin
  { 주의: 훅을 먼저 걷어낸다 — 남겨 두면 대상이 해제된 우리 메서드를 계속 부른다. }
  SetTrackControl(nil);

  FreeAndNil(FGuides);
  FreeAndNil(FTick);

  inherited;
end;

procedure TSCRuler.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  { 대상이 먼저 사라지면 훅을 되돌릴 대상도 없다 — 참조만 끊는다. }
  if (AOperation = opRemove) and (AComponent = FTrackControl) then
  begin
    FTrackControl := nil;
    FTrackOldProc := nil;
  end;
end;

procedure TSCRuler.AddGuide(const APosition: Double);
begin
  FGuides.Add(FloatToStr(APosition));
  Invalidate;
  if Assigned(FOnGuideAdded) then
  begin
    FOnGuideAdded(Self, APosition);
  end;
end;

procedure TSCRuler.ClearGuides;
begin
  if FGuides.Count = 0 then
  begin
    Exit;
  end;

  FGuides.Clear;
  Invalidate;
end;

procedure TSCRuler.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  { 포인터가 벗어나면 마커를 숨긴다(음수 = 비표시). }
  if FMarkerPosition >= 0 then
  begin
    FMarkerPosition := -1;
    Invalidate;
  end;
end;

procedure TSCRuler.DblClick;
begin
  inherited;
  { 가이드 모드에서 더블클릭 → 현재 마커 위치에 가이드 추가 }
  if FShowGuides and (FMarkerPosition >= 0) then
  begin
    AddGuide(FMarkerPosition);
  end;
end;

procedure TSCRuler.DoPaint;
begin
  if not BeginD2DPaint then
  begin
    Exit;
  end;

  var LPPI := GetRulerPPI;
  var LBg := Theme('bg');
  { 눈금 색 — TickColor 가 지정돼 있으면 그것이 우선(clNone=테마). }
  var LTickColor := FTick.Color;
  if LTickColor = clNone then
  begin
    LTickColor := Theme('text.secondary');
  end;
  var LLabelColor := Theme('text.secondary');
  var LBorderColor := Theme('border');
  var LAccent := Theme('accent');

  D2D.Clear(LBg);

  { 주축(길이) / 교차축(두께) 매핑 }
  var LHorizontal := FOrientation = roHorizontal;
  var LLength: Integer;
  var LThickness: Integer;
  if LHorizontal then
  begin
    LLength := Width;
    LThickness := Height;
  end
  else
  begin
    LLength := Height;
    LThickness := Width;
  end;

  { 눈금 길이 — 96DPI 논리값을 현재 DPI 로 스케일 }
  { 눈금 길이는 프로퍼티(96DPI 논리값)를 현재 DPI 로 스케일한다 — 상수(CTickMinor/Mid/Major)는
    기본값일 뿐이고 밖에서 조절할 수 있다. }
  var LTickMinor := MulDiv(FTick.MinorLen, LPPI, 96);
  var LTickMid := MulDiv(FTick.MidLen, LPPI, 96);
  var LTickMajor := MulDiv(FTick.MajorLen, LPPI, 96);

  { 안쪽 경계선(콘텐츠에 접한 변) }
  if LHorizontal then
  begin
    D2D.DrawHLine(0, LLength, LThickness - 1, LBorderColor, 1.0);
  end
  else
  begin
    D2D.DrawVLine(LThickness - 1, 0, LLength, LBorderColor, 1.0);
  end;

  var LScale := EffectiveScale;

  { 용지·여백처럼 눈금에 가려져야 하는 것 — 파생이 채운다. }
  DrawUnderlay;

  { 눈금 체계 — 단위 기본값을 Tick 프로퍼티가 덮어쓴다.
    LMinorVal = 보조눈금 1칸이 나타내는 단위값, LMinorLog = 그 논리 픽셀 길이. }
  var LMinorVal := FTick.MinorStep;
  if LMinorVal <= 0 then
  begin
    LMinorVal := FUnits.DefaultMinorStep;
  end;

  var LMinorLog := LMinorVal * FUnits.ToPixels;

  var LW5 := FTick.MidEvery;
  if LW5 = 0 then
  begin
    LW5 := FUnits.DefaultMidEvery;
  end;

  var LW10 := FTick.MajorEvery;
  if LW10 = 0 then
  begin
    LW10 := FUnits.DefaultMajorEvery;
  end;

  { 주 눈금 주기가 없으면 레이블을 그릴 자리가 사라진다 — 최소 1 로 올린다.
    중간 눈금은 1 이하면 "중간 없음"이 유효한 설정이라 그대로 둔다(mod 조건이 어긋나
    항상 거짓이 되도록 음수로 접지 않고 아래에서 따로 거른다). }
  if LW10 < 1 then
  begin
    LW10 := 1;
  end;

  var LDx := LMinorLog * LScale;   // 보조눈금 1칸의 화면 픽셀
  if LDx <= 0 then
  begin
    D2D.EndDraw;
    Exit;
  end;

  { 눈금 인덱스 0 의 화면 좌표 — ZeroPosition 만큼 옮긴 자리가 원점이다.
    ZeroPosition 이 0 이 아니면 그 왼쪽(음수 인덱스)에도 눈금이 필요하다. }
  var LOfs := FOffset - FOrigin + Round(FZeroPosition * LScale);

  { 레이블 최대 폭 추정 — 겹침 방지 간격 계산용 }
  var LMaxIdx := Trunc((LLength - LOfs) / LDx);
  if LMaxIdx < 0 then
  begin
    LMaxIdx := 0;
  end;

  var LMaxLabelVal := Round(LMaxIdx * LMinorVal);

  D2D.SetFont(Font.Name, Font.Size);
  var LMaxW := D2D.TextWidth(IntToStr(LMaxLabelVal));
  var LTextH := D2D.TextHeight('0');

  { 시작 인덱스 — 코너(Offset) 이전은 건너뛴다.
    주의: Floor 로 내린다: 원점 왼쪽이면 인덱스가 음수인데 Trunc 는 0 쪽으로 깎아
    첫 눈금 한 칸을 빠뜨린다. }
  var LStartIdx := Floor((FOffset - LOfs) / LDx);

  var LIdx := LStartIdx;
  while True do
  begin
    var LScreen := LOfs + Round(LIdx * LDx);
    if LScreen > LLength then
    begin
      Break;
    end;

    if LScreen >= FOffset then
    begin
      { 눈금 레벨 산정 }
      var LTickLen := 0;
      if LIdx = 0 then
      begin
        LTickLen := 0;
      end
      else
      if LIdx mod LW10 = 0 then
      begin
        LTickLen := LTickMajor;
      end
      else
      if (LW5 > 1) and (LIdx mod LW5 = 0) then
      begin
        { 주의: LW5 가 1 이하면 "중간 눈금 없음" 설정이다 — mod 1 은 늘 0 이라
          그대로 두면 모든 눈금이 중간 눈금이 되어 눈금자가 새까매진다. }
        LTickLen := LTickMid;
      end
      else
      if FUnits <> ruPixel then
      begin
        LTickLen := LTickMinor;
      end;

      { 밀도 억제 — 너무 촘촘하면 보조/중간 눈금 생략 }
      // 밀도 문턱도 화면 px 라 배율을 따른다 — 안 그러면 고배율에서 같은 간격이 더 촘촘히 그려진다.
      if (LTickLen = LTickMinor) and (LDx * LW10 < MulDiv(41, LPPI, 96)) then
      begin
        LTickLen := 0;
      end;

      if (LTickLen = LTickMid) and (LDx * LW10 < MulDiv(21, LPPI, 96)) then
      begin
        LTickLen := 0;
      end;

      { 주 눈금 → 레이블(겹침 방지 간격 적용) }
      var LIsMajor := (LIdx <> 0) and (LIdx mod LW10 = 0);
      var LDrawLabel := False;
      if LIsMajor then
      begin
        var LStride := LW10;
        if LMaxW > LDx * LW10 * 1.5 then
        begin
          LStride := LW10 * 4;
        end
        else
        if LMaxW > LDx * LW10 * 0.7 then
        begin
          LStride := LW10 * 2;
        end;

        LDrawLabel := LIdx mod LStride = 0;
        LTickLen := LTickMajor;
      end;

      { 눈금선(안쪽 변에서 자란다) }
      if LTickLen > 0 then
      begin
        if LHorizontal then
        begin
          D2D.DrawVLine(LScreen, LThickness - LTickLen, LThickness - 1, LTickColor, 1.0);
        end
        else
        begin
          D2D.DrawHLine(LThickness - LTickLen, LThickness - 1, LScreen, LTickColor, 1.0);
        end;
      end;

      { 레이블 — 바깥쪽 변 근처에 배치 }
      if LDrawLabel then
      begin
        { 레이블 = 눈금 인덱스 × 보조눈금 1칸의 단위값. 단위·MinorStep 이 무엇이든
          같은 식으로 나온다(px:100×1=100, cm:10×0.1=1, mm:10×1=10).
          MinorStep 이 소수라 정수로 떨어지지 않으면 소수 한 자리까지 보여준다 —
          반올림해 버리면 이웃 레이블이 같은 숫자로 겹친다. }
        var LVal := LIdx * LMinorVal;
        if FLabelsAbsolute then
        begin
          LVal := Abs(LVal);
        end;

        var LText: string;
        if SameValue(LVal, Round(LVal)) then
        begin
          LText := IntToStr(Round(LVal));
        end
        else
        begin
          LText := FormatFloat('0.#', LVal);
        end;

        var LTextW := D2D.TextWidth(LText);
        if LHorizontal then
        begin
          D2D.DrawText(LText, LScreen - LTextW div 2, 1, LLabelColor, 1.0);
        end
        else
        begin
          D2D.DrawText(LText, Max(1, (LThickness - LTickMajor - LTextW) div 2), LScreen - LTextH div 2, LLabelColor, 1.0);
        end;
      end;
    end;

    Inc(LIdx);
  end;

  { 가이드라인 }
  if FShowGuides then
  begin
    for var I := 0 to FGuides.Count - 1 do
    begin
      var LGuidePos: Double;
      if not TryStrToFloat(FGuides[I], LGuidePos) then
      begin
        Continue;
      end;

      { 마커와 같은 기준 — 가이드 위치도 ScreenToLogical 로 만들어지고
        RemoveGuideNear 가 같은 값으로 비교한다(위 마커 주석 참조). }
      var LScreen := LogicalToScreen(LGuidePos);
      if (LScreen < FOffset) or (LScreen > LLength) then
      begin
        Continue;
      end;

      { 안쪽 변에 삼각형 핸들 }
      var LHandle := MulDiv(4, LPPI, 96);
      if LHorizontal then
      begin
        D2D.DrawVLine(LScreen, 0, LThickness, LAccent, 0.55);
        D2D.FillTriangle(
          Point(LScreen - LHandle, LThickness - 1),
          Point(LScreen + LHandle, LThickness - 1),
          Point(LScreen, LThickness - 1 - LHandle * 2),
          LAccent, 1.0);
      end
      else
      begin
        D2D.DrawHLine(0, LThickness, LScreen, LAccent, 0.55);
        D2D.FillTriangle(
          Point(LThickness - 1, LScreen - LHandle),
          Point(LThickness - 1, LScreen + LHandle),
          Point(LThickness - 1 - LHandle * 2, LScreen),
          LAccent, 1.0);
      end;
    end;
  end;

  { 현재 위치 마커.
    주의: LOfs(눈금 원점)가 아니라 LogicalToScreen 으로 되돌린다 — 마커 값은 마우스 좌표를
    ScreenToLogical 로 바꾼 것이고, 그 기준은 눈금 0 이 아니라 눈금자 시작점이다.
    ZeroPosition 을 쓰는 눈금자(TSCDocumentRuler 는 왼쪽 여백을 0 으로 잡는다)에서
    LOfs 로 그리면 마커가 딱 ZeroPosition 만큼 어긋나 커서를 따라오지 않는다. }
  if FShowMarker and (FMarkerPosition >= 0) then
  begin
    var LScreen := LogicalToScreen(FMarkerPosition);
    if (LScreen >= FOffset) and (LScreen <= LLength) then
    begin
      if LHorizontal then
      begin
        D2D.DrawVLine(LScreen, 0, LThickness, LAccent, 1.0);
      end
      else
      begin
        D2D.DrawHLine(0, LThickness, LScreen, LAccent, 1.0);
      end;
    end;
  end;

  { 들여쓰기 마커처럼 맨 위에 떠야 하는 것 — 파생이 채운다. }
  DrawOverlay;

  D2D.EndDraw;
end;

procedure TSCRuler.DrawUnderlay;
begin
  { 베이스는 비워 둔다 — TSCDocumentRuler 가 용지·여백을 그린다. }
end;

procedure TSCRuler.DrawOverlay;
begin
  { 베이스는 비워 둔다 — TSCDocumentRuler 가 들여쓰기 마커를 그린다. }
end;

function TSCRuler.EffectiveScale: Double;
begin
  Result := FScale;
  if Result <= 0 then
  begin
    Result := 1.0;
  end;
end;

function TSCRuler.LogicalToScreen(const ALogical: Double): Integer;
begin
  Result := FOffset - FOrigin + Round(ALogical * EffectiveScale);
end;

function TSCRuler.GetRulerPPI: Integer;
begin
  if (Parent <> nil) and (Parent is TWinControl) then
  begin
    Result := TWinControl(Parent).CurrentPPI;
  end
  else
  begin
    // 주의: Screen.PixelsPerInch 는 주 모니터 값이라 다른 배율 모니터에서 틀린다.
    Result := CurrentPPI;
  end;
end;

procedure TSCRuler.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  { 가이드 모드 + 우클릭 → 근처 가이드 제거 }
  if FShowGuides and (AButton = mbRight) then
  begin
    var LMain: Integer;
    if FOrientation = roHorizontal then
    begin
      LMain := AX;
    end
    else
    begin
      LMain := AY;
    end;

    RemoveGuideNear(ScreenToLogical(LMain));
  end;
end;

procedure TSCRuler.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  var LMain: Integer;
  if FOrientation = roHorizontal then
  begin
    LMain := AX;
  end
  else
  begin
    LMain := AY;
  end;

  var LPos := ScreenToLogical(LMain);
  if FShowMarker then
  begin
    FMarkerPosition := LPos;
    Invalidate;
  end;

  if Assigned(FOnMarkerMove) then
  begin
    FOnMarkerMove(Self, LPos);
  end;
end;

procedure TSCRuler.TrackPoint(const APoint: TPoint);
begin
  var LMain: Integer;
  if FOrientation = roHorizontal then
  begin
    LMain := APoint.X;
  end
  else
  begin
    LMain := APoint.Y;
  end;

  var LPos := ScreenToLogical(LMain);
  if FShowMarker then
  begin
    FMarkerPosition := LPos;
    Invalidate;
  end;

  if Assigned(FOnMarkerMove) then
  begin
    FOnMarkerMove(Self, LPos);
  end;
end;

procedure TSCRuler.TrackControlProc(var AMessage: TMessage);
begin
  { 주의: 원래 처리기를 먼저 부른다 — 대상의 정상 동작(그리기·이벤트)이 우선이고,
    우리는 그 뒤에 위치만 엿본다. }
  if Assigned(FTrackOldProc) then
  begin
    FTrackOldProc(AMessage);
  end;

  if (FTrackControl = nil) or not FShowMarker then
  begin
    Exit;
  end;

  case AMessage.Msg of
    WM_MOUSEMOVE:
      begin
        { 대상 클라이언트 좌표 → 눈금자 클라이언트 좌표.
          같은 부모를 전제로 두 컨트롤의 원점 차이만 더한다. }
        { LParam 하위/상위 워드가 곧 클라이언트 x/y 다(부호 있는 16비트). }
        var LPt := Point(
          SmallInt(AMessage.LParamLo) + (FTrackControl.Left - Left),
          SmallInt(AMessage.LParamHi) + (FTrackControl.Top - Top));
        TrackPoint(LPt);
      end;

    CM_MOUSELEAVE:
      begin
        { 대상에서 커서가 나가면 마커를 지운다 — 남아 있으면 없는 위치를 가리킨다. }
        Invalidate;
      end;
  end;
end;

procedure TSCRuler.SetTrackControl(AValue: TControl);
begin
  if FTrackControl = AValue then
  begin
    Exit;
  end;

  { 이전 대상의 훅을 원상복구한다 — 안 하면 해제된 우리 메서드를 계속 부른다. }
  if (FTrackControl <> nil) and Assigned(FTrackOldProc) then
  begin
    FTrackControl.WindowProc := FTrackOldProc;
    FTrackControl.RemoveFreeNotification(Self);
  end;

  FTrackOldProc := nil;
  FTrackControl := AValue;

  if FTrackControl <> nil then
  begin
    FTrackControl.FreeNotification(Self);
    FTrackOldProc := FTrackControl.WindowProc;
    FTrackControl.WindowProc := TrackControlProc;
  end;
end;

function TSCRuler.PositionToText(const APosition: Double): string;
begin
  if FUnits = ruPixel then
  begin
    Exit(Format('%.0f px', [APosition]));
  end;

  { mm 는 소수 둘째 자리까지 갈 만큼 잘지 않다 — 한 자리로 충분하다. }
  if FUnits = ruMm then
  begin
    Exit(Format('%.1f mm', [APosition / CMmPx]));
  end;

  Result := Format('%.2f %s', [APosition / FUnits.ToPixels, FUnits.ToString]);
end;

function TSCRuler.RemoveGuideNear(const APosition: Double): Boolean;
begin
  Result := False;
  for var I := FGuides.Count - 1 downto 0 do
  begin
    var LGuidePos: Double;
    if not TryStrToFloat(FGuides[I], LGuidePos) then
    begin
      Continue;
    end;

    if Abs(LGuidePos - APosition) <= CGuideTolerancePx then
    begin
      FGuides.Delete(I);
      Invalidate;
      if Assigned(FOnGuideRemoved) then
      begin
        FOnGuideRemoved(Self, LGuidePos);
      end;

      Exit(True);
    end;
  end;
end;

function TSCRuler.ScreenToLogical(AScreen: Integer): Double;
begin
  { LogicalToScreen 의 정확한 역 — 배율 폴백까지 EffectiveScale 한 곳에서 온다. }
  Result := (AScreen - (FOffset - FOrigin)) / EffectiveScale;
end;

procedure TSCRuler.SetMarkerPosition(const AValue: Double);
begin
  if FMarkerPosition <> AValue then
  begin
    FMarkerPosition := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetOffset(const AValue: Integer);
begin
  if FOffset <> AValue then
  begin
    FOffset := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetOrigin(const AValue: Integer);
begin
  if FOrigin <> AValue then
  begin
    FOrigin := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetTick(const AValue: TSCRulerTick);
begin
  FTick.Assign(AValue);
end;

procedure TSCRuler.TickChanged(ASender: TObject);
begin
  Invalidate;
end;

procedure TSCRuler.SetOrientation(const AValue: TSCRulerOrientation);
begin
  if FOrientation = AValue then
  begin
    Exit;
  end;

  FOrientation := AValue;
  { 교차축 크기를 기본 두께로 맞춘다(주축은 사용자/Align 이 결정). }
  var LThickness := MulDiv(CDefaultThickness, GetRulerPPI, 96);
  if FOrientation = roHorizontal then
  begin
    Height := LThickness;
  end
  else
  begin
    Width := LThickness;
  end;

  Invalidate;
end;

function TSCRuler.IsFontStored: Boolean;
begin
  Result := not (SameText(Font.Name, 'Segoe UI') and (Font.Size = 7) and (Font.Style = [])
    and (Font.Color = clWindowText) and (Font.Charset = DEFAULT_CHARSET) and (Font.Pitch = TFontPitch.fpDefault));
end;

function TSCRuler.IsMarkerPositionStored: Boolean;
begin
  Result := not SameValue(FMarkerPosition, -1);
end;

function TSCRuler.IsScaleStored: Boolean;
begin
  Result := not SameValue(FScale, 1.0);
end;

function TSCRuler.IsZeroPositionStored: Boolean;
begin
  Result := FZeroPosition <> 0;
end;

procedure TSCRuler.SetScale(const AValue: Double);
begin
  if FScale <> AValue then
  begin
    FScale := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetShowGuides(const AValue: Boolean);
begin
  if FShowGuides <> AValue then
  begin
    FShowGuides := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetShowMarker(const AValue: Boolean);
begin
  if FShowMarker <> AValue then
  begin
    FShowMarker := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetUnits(const AValue: TSCRulerUnits);
begin
  if FUnits <> AValue then
  begin
    FUnits := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetZeroPosition(const AValue: Double);
begin
  if not SameValue(FZeroPosition, AValue) then
  begin
    FZeroPosition := AValue;
    Invalidate;
  end;
end;

procedure TSCRuler.SetLabelsAbsolute(const AValue: Boolean);
begin
  if FLabelsAbsolute <> AValue then
  begin
    FLabelsAbsolute := AValue;
    Invalidate;
  end;
end;

function TSCRuler.UIARole: TSCUIARole;
begin
  Result := urCustom;
end;

function TSCRuler.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCRuler.UIAValue: string;
begin
  if not FShowMarker then
  begin
    Result := '';
    Exit;
  end;

  Result := PositionToText(FMarkerPosition);
end;

function TSCRuler.UIAPatterns: TSCUIAPatterns;
begin
  // 패턴 없음 — 그래픽 자식은 Id 위임 경로가 없다.
  Result := [];
end;

function TSCRuler.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCRuler.UIAInvoke;
begin
  // Invoke 패턴 미지원 — 무동작.
end;

function TSCRuler.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCRuler.UIAToggle;
begin
  // Toggle 패턴 미지원 — 무동작.
end;

function TSCRuler.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCRuler.UIASetValue(const AValue: string);
begin
  // 읽기 전용 — 무동작.
end;

function TSCRuler.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCRuler.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음.
end;

procedure TSCRuler.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음.
end;

procedure TSCRuler.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 내부 요소 없음.
end;

function TSCRuler.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCRuler.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님.
end;

procedure TSCRuler.UIAElementToggle(const AId: Integer);
begin
  // 내부 요소 없음.
end;

function TSCRuler.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCRuler.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCRuler.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCRuler.UIAExpandSelf(const AExpand: Boolean);
begin
  // ExpandCollapse 패턴 미지원 — 무동작.
end;

{$ENDREGION}

{$REGION 'TSCRulerCorner'}

constructor TSCRulerCorner.Create(AOwner: TComponent);
begin
  inherited;

  FBorderColor := clNone;
  FColor := clNone;
  FShowBorder := True;

  { 기본 크기는 눈금자 두께와 같은 값으로 둔다 — 대개 그대로 쓰게 된다. }
  Width := CDefaultThickness;
  Height := CDefaultThickness;
end;

procedure TSCRulerCorner.DoPaint;
begin
  { 주의: D2D 렌더타깃은 BeginD2DPaint 가 첫 호출에서 지연 생성한다 — 이 호출이 빠지면
    FD2DCanvas(D2D 프로퍼티)가 nil 인 채로 D2D.FillRect 등을 불러 AV 가 난다.
    다른 모든 SC 컨트롤(TSCRuler.DoPaint 포함)과 동일하게 Paint 진입 즉시 호출한다. }
  if not BeginD2DPaint then
  begin
    Exit;
  end;

  var LBg := FColor;
  if LBg = clNone then
  begin
    LBg := Theme('bg');
  end;

  D2D.FillRect(ClientRect, LBg);

  if not FShowBorder then
  begin
    D2D.EndDraw;
    Exit;
  end;

  var LBorder := FBorderColor;
  if LBorder = clNone then
  begin
    LBorder := Theme('border');
  end;

  { 오른쪽·아래만 — 눈금자가 붙는 두 변이다. 네 변을 다 그리면 이어지는 자리에 겹선이 생긴다. }
  D2D.DrawVLine(ClientWidth - 1, 0, ClientHeight, LBorder);
  D2D.DrawHLine(0, ClientWidth, ClientHeight - 1, LBorder);

  D2D.EndDraw;
end;

procedure TSCRulerCorner.SetBorderColor(AValue: TColor);
begin
  if FBorderColor <> AValue then
  begin
    FBorderColor := AValue;
    Invalidate;
  end;
end;

procedure TSCRulerCorner.SetColor(AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Invalidate;
  end;
end;

procedure TSCRulerCorner.SetShowBorder(AValue: Boolean);
begin
  if FShowBorder <> AValue then
  begin
    FShowBorder := AValue;
    Invalidate;
  end;
end;

{$ENDREGION}


function TSCRulerCorner.UIARole: TSCUIARole;
begin
  Result := urPane;
end;

function TSCRulerCorner.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCRulerCorner.UIAValue: string;
begin
  // 값 없음 — 장식 영역이다.
  Result := '';
end;

function TSCRulerCorner.UIAPatterns: TSCUIAPatterns;
begin
  { 그래픽 자식 프래그먼트는 위임 경로가 없어 프로바이더가 패턴을 광고하지 않는다
    (AppendGraphicChildren 참조) — 여기서 무엇을 돌려주든 조회되지 않는다. }
  Result := [];
end;

function TSCRulerCorner.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCRulerCorner.UIAInvoke;
begin
  // Invoke 패턴 미광고 — 무동작.
end;

function TSCRulerCorner.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCRulerCorner.UIAToggle;
begin
  // Toggle 패턴 미지원 — 무동작.
end;

function TSCRulerCorner.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCRulerCorner.UIASetValue(const AValue: string);
begin
  // 읽기 전용 — 무동작.
end;

function TSCRulerCorner.UIAElements: TSCUIAElements;
begin
  // 그래픽 자식은 자기 하위 요소를 낼 수 없다(프래그먼트 한 겹).
  Result := nil;
end;

procedure TSCRulerCorner.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCRulerCorner.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCRulerCorner.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 확장/축소 개념 없음(no-op).
end;

function TSCRulerCorner.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCRulerCorner.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCRulerCorner.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 요소 없음(no-op).
end;

function TSCRulerCorner.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCRulerCorner.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 미지원(no-op).
end;

function TSCRulerCorner.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCRulerCorner.UIAExpandSelf(const AExpand: Boolean);
begin
  // 확장/축소 개념 없음(no-op).
end;

end.
