/// <summary>
///   문서 편집기용 눈금자. <see cref="TSCRuler"/> 에 <b>용지·여백·들여쓰기·탭</b> 개념을
///   얹어, 워드프로세서식 눈금자를 만듭니다. 여백과 들여쓰기 마커는 끌어서 조절할 수 있고
///   바뀐 값은 이벤트로 알립니다.
/// </summary>
/// <remarks>
///   좌표 단위는 <see cref="TSCRuler.Units"/> 를 그대로 따른다 — 문서 편집기라면
///   <c>ruMm</c> 로 두고 용지·여백을 밀리미터로 지정하는 것이 자연스럽다.
///
///   <para>눈금 <b>0 은 좌측(위쪽) 여백 끝</b>이다. 여백 구간은 0 왼쪽에 놓이며
///   <see cref="TSCRuler.LabelsAbsolute"/> 를 켜 두면 부호 없이 표시된다 — 이 클래스는
///   두 값을 자동으로 맞추므로 따로 만질 필요가 없다.</para>
///
///   <para>주의: 문서 <b>내용</b>은 알지 못한다 — 표 셀 경계나 현재 문단의 스타일 같은 것은
///   편집기가 <see cref="FirstIndent"/> 등에 값을 넣어 주는 방식으로 반영한다.
///   컨트롤이 특정 편집기 모델에 묶이지 않게 하기 위한 경계다.</para>
/// </remarks>
unit SCDocumentRuler;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  SCProperty,
  SCTheme,
  SCRuler;
{$ENDREGION}

type
  /// <summary>
  ///   용지 여백 그룹(왼쪽/오른쪽/위/아래). 값의 단위는 눈금자의 <c>Units</c> 를 따릅니다.
  /// </summary>
  TSCRulerMargins = class(TSCProperty)
  strict private
    FBottom: Double;
    FLeft: Double;
    FRight: Double;
    FTop: Double;
    procedure SetBottom(const AValue: Double);
    procedure SetLeft(const AValue: Double);
    procedure SetRight(const AValue: Double);
    procedure SetSide(var AField: Double; const AValue: Double);
    procedure SetTop(const AValue: Double);
    function  IsBottomStored: Boolean;
    function  IsLeftStored: Boolean;
    function  IsRightStored: Boolean;
    function  IsTopStored: Boolean;
  public
    constructor Create(AOwner: TPersistent = nil); reintroduce;
    procedure Assign(ASource: TPersistent); override;
  published
    /// <summary>왼쪽 여백(단위값, 기본 25).</summary>
    property Left: Double read FLeft write SetLeft stored IsLeftStored;
    /// <summary>오른쪽 여백(단위값, 기본 20).</summary>
    property Right: Double read FRight write SetRight stored IsRightStored;
    /// <summary>위 여백(단위값, 기본 25).</summary>
    property Top: Double read FTop write SetTop stored IsTopStored;
    /// <summary>아래 여백(단위값, 기본 20).</summary>
    property Bottom: Double read FBottom write SetBottom stored IsBottomStored;
  end;

  /// <summary>
  ///   지금 끌고 있는 마커. 드래그 중이 아니면 <c>drsNone</c>.
  /// </summary>
  TSCDocumentRulerSlider = (
    drsNone,
    drsMarginLow,
    drsMarginHigh,
    drsFirstIndent,
    drsLeftIndent,
    drsRightIndent
  );

  /// <summary>여백이 드래그로 바뀔 때 발생합니다.</summary>
  /// <param name="ASender">눈금자.</param>
  /// <param name="ALow">시작쪽 여백(가로=왼쪽, 세로=위) 새 값(단위값).</param>
  /// <param name="AHigh">끝쪽 여백(가로=오른쪽, 세로=아래) 새 값(단위값).</param>
  TSCRulerMarginEvent = procedure(ASender: TObject; const ALow, AHigh: Double) of object;

  /// <summary>들여쓰기가 드래그로 바뀔 때 발생합니다.</summary>
  /// <param name="ASender">눈금자.</param>
  /// <param name="AFirst">첫 줄 들여쓰기 새 값(단위값).</param>
  /// <param name="ALeft">왼쪽 들여쓰기 새 값(단위값).</param>
  /// <param name="ARight">오른쪽 들여쓰기 새 값(단위값).</param>
  TSCRulerIndentEvent = procedure(ASender: TObject; const AFirst, ALeft, ARight: Double) of object;

  /// <summary>
  ///   용지·여백·들여쓰기·탭을 표시하고 끌어서 조절할 수 있는 문서 편집기용 눈금자.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDocumentRuler = class(TSCRuler)
  private
    FAllowDrag: Boolean;
    FCenterPaper: Boolean;
    FFirstIndent: Double;
    FLeftIndent: Double;
    FMargins: TSCRulerMargins;
    FPaperHeight: Double;
    FPaperWidth: Double;
    FRightIndent: Double;
    FShowIndents: Boolean;
    FShowPaper: Boolean;
    FShowTabs: Boolean;
    FSlider: TSCDocumentRulerSlider;
    FDragAnchor: Integer;
    { 끌기를 시작할 때 그 손잡이의 값(단위) — 끈 거리를 여기에 더해 매번 새로 정한다. }
    FDragStart: Double;
    FTabWidth: Double;

    FOnIndentChange: TSCRulerIndentEvent;
    FOnMarginChange: TSCRulerMarginEvent;

    function  GetIndentRect(ASlider: TSCDocumentRulerSlider): TRect;
    function  HitSlider(AX, AY: Integer): TSCDocumentRulerSlider;
    procedure MarginsChanged(ASender: TObject);
    procedure SetCenterPaper(const AValue: Boolean);
    procedure SetIndent(var AField: Double; const AValue: Double);
    procedure SetFirstIndent(const AValue: Double);
    procedure SetLeftIndent(const AValue: Double);
    procedure SetMargins(const AValue: TSCRulerMargins);
    procedure SetPaperHeight(const AValue: Double);
    procedure SetPaperWidth(const AValue: Double);
    procedure SetRightIndent(const AValue: Double);
    procedure SetShowIndents(const AValue: Boolean);
    procedure SetShowPaper(const AValue: Boolean);
    procedure SetShowTabs(const AValue: Boolean);
    procedure SetTabWidth(const AValue: Double);
    function  IsPaperHeightStored: Boolean;
    function  IsPaperWidthStored: Boolean;
    function  IsTabWidthStored: Boolean;
  protected
    procedure DrawOverlay; override;
    procedure DrawUnderlay; override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;

    /// <summary>여백이 드래그로 바뀌었을 때 <see cref="OnMarginChange"/> 를 발생시킵니다.</summary>
    procedure DoMarginChange; virtual;
    /// <summary>들여쓰기가 드래그로 바뀌었을 때 <see cref="OnIndentChange"/> 를 발생시킵니다.</summary>
    procedure DoIndentChange; virtual;
    { 손잡이의 지금 값(단위). }
    function  SliderValue(ASlider: TSCDocumentRulerSlider): Double;
    { 끌어서 정한 들여쓰기 값을 넣고, 바뀌었으면 다시 그리고 알린다. }
    procedure ApplyIndentDrag(var AField: Double; AValue: Double);
    /// <summary>주축 방향 용지 길이(단위값) — 가로면 <c>PaperWidth</c>, 세로면 <c>PaperHeight</c>.</summary>
    function  PaperExtent: Double;
    /// <summary>시작쪽 여백(단위값) — 가로면 <c>Margins.Left</c>, 세로면 <c>Margins.Top</c>.</summary>
    function  MarginLow: Double;
    /// <summary>끝쪽 여백(단위값) — 가로면 <c>Margins.Right</c>, 세로면 <c>Margins.Bottom</c>.</summary>
    function  MarginHigh: Double;
    /// <summary>용지 왼쪽(위) 끝의 논리 픽셀 위치. <see cref="CenterPaper"/> 면 뷰 중앙에 놓습니다.</summary>
    function  PaperOrigin: Double;
    /// <summary>눈금 원점(= 시작쪽 여백 끝)을 다시 계산해 베이스에 반영합니다.</summary>
    procedure SyncZeroPosition;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>단위값을 논리 픽셀로 환산합니다.</summary>
    /// <param name="AValue">현재 <c>Units</c> 기준 값.</param>
    /// <returns>논리 픽셀 값.</returns>
    function  UnitsToLogical(const AValue: Double): Double;
    /// <summary>논리 픽셀을 단위값으로 환산합니다.</summary>
    /// <param name="ALogical">논리 픽셀 값.</param>
    /// <returns>현재 <c>Units</c> 기준 값.</returns>
    function  LogicalToUnits(const ALogical: Double): Double;

    /// <summary>지금 끌고 있는 마커(드래그 중이 아니면 <c>drsNone</c>).</summary>
    property Slider: TSCDocumentRulerSlider read FSlider;
  published
    /// <summary>여백·들여쓰기 마커를 끌어서 조절할 수 있는지. 기본 True.</summary>
    property AllowDrag: Boolean read FAllowDrag write FAllowDrag default True;
    /// <summary>
    ///   용지를 눈금자 <b>가운데</b>에 놓을지. 기본 True — 편집기가 페이지를 가운데 두는
    ///   흔한 배치와 맞춘다. False 면 용지가 콘텐츠 원점(0)에서 시작한다.
    /// </summary>
    property CenterPaper: Boolean read FCenterPaper write SetCenterPaper default True;
    /// <summary>첫 줄 들여쓰기(단위값). 왼쪽 들여쓰기에 <b>더해지는</b> 상대값입니다.</summary>
    property FirstIndent: Double read FFirstIndent write SetFirstIndent;
    /// <summary>왼쪽 들여쓰기(단위값). 좌측 여백 끝을 0 으로 잽니다.</summary>
    property LeftIndent: Double read FLeftIndent write SetLeftIndent;
    /// <summary>용지 여백(단위값).</summary>
    property Margins: TSCRulerMargins read FMargins write SetMargins;
    /// <summary>용지 높이(단위값, 기본 297 = A4). 세로 눈금자에서 쓰입니다.</summary>
    property PaperHeight: Double read FPaperHeight write SetPaperHeight stored IsPaperHeightStored;
    /// <summary>용지 너비(단위값, 기본 210 = A4). 가로 눈금자에서 쓰입니다.</summary>
    property PaperWidth: Double read FPaperWidth write SetPaperWidth stored IsPaperWidthStored;
    /// <summary>오른쪽 들여쓰기(단위값). 우측 여백 끝을 0 으로 잽니다.</summary>
    property RightIndent: Double read FRightIndent write SetRightIndent;
    /// <summary>들여쓰기 마커를 표시할지. 기본 True(가로 눈금자에서만 의미가 있습니다).</summary>
    property ShowIndents: Boolean read FShowIndents write SetShowIndents default True;
    /// <summary>용지와 여백 영역을 표시할지. 기본 True.</summary>
    property ShowPaper: Boolean read FShowPaper write SetShowPaper default True;
    /// <summary>탭 정지 눈금을 표시할지. 기본 False.</summary>
    property ShowTabs: Boolean read FShowTabs write SetShowTabs default False;
    /// <summary>탭 정지 간격(단위값, 기본 10). <see cref="ShowTabs"/> 가 True 일 때 쓰입니다.</summary>
    property TabWidth: Double read FTabWidth write SetTabWidth stored IsTabWidthStored;
    /// <summary>문서 눈금자는 mm 가 기본이다.</summary>
    property Units default ruMm;
    /// <summary>여백 구간도 부호 없이 읽는 것이 기본이다.</summary>
    property LabelsAbsolute default True;
    /// <summary>용지·여백에서 매번 다시 계산하는 값이라(<c>SyncZeroPosition</c>) <c>.dfm</c> 에 쓰지 않는다.</summary>
    property ZeroPosition stored False;

    /// <summary>들여쓰기 마커를 끌어 값이 바뀌면 발생합니다.</summary>
    property OnIndentChange: TSCRulerIndentEvent read FOnIndentChange write FOnIndentChange;
    /// <summary>여백 경계를 끌어 값이 바뀌면 발생합니다.</summary>
    property OnMarginChange: TSCRulerMarginEvent read FOnMarginChange write FOnMarginChange;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Winapi.Windows,
  SCDirect2D;
{$ENDREGION}

{ 96DPI 기준 논리 상수 }
const
  CMarkerHalf = 5;      // 들여쓰기 삼각형 반폭
  CMarkerBody = 5;      // 왼쪽 들여쓰기 사각 몸통 높이
  CMarginGrip = 3;      // 여백 경계 히트 허용(좌우 각각)
  CTabTickLen = 3;      // 탭 눈금 길이
  CPaperBandInset = 5;  // 용지 띠의 위/아래 여유

{$REGION 'TSCRulerMargins'}

constructor TSCRulerMargins.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner);

  { A4 기본값(mm). 단위를 바꿔 쓰면 앱이 함께 갱신한다. }
  FLeft := 25;
  FRight := 20;
  FTop := 25;
  FBottom := 20;
end;

procedure TSCRulerMargins.Assign(ASource: TPersistent);
begin
  if ASource is TSCRulerMargins then
  begin
    var LSrc := TSCRulerMargins(ASource);
    FBottom := LSrc.FBottom;
    FLeft := LSrc.FLeft;
    FRight := LSrc.FRight;
    FTop := LSrc.FTop;
    Change(pcRepaint);

    Exit;
  end;

  inherited;
end;

procedure TSCRulerMargins.SetSide(var AField: Double; const AValue: Double);
begin
  { 음수 여백은 용지 밖을 가리켜 렌더가 뒤집힌다 — 0 으로 접는다. }
  var LValue := AValue;
  if LValue < 0 then
  begin
    LValue := 0;
  end;

  if not SameValue(AField, LValue) then
  begin
    AField := LValue;
    Change(pcRepaint);
  end;
end;

procedure TSCRulerMargins.SetBottom(const AValue: Double);
begin
  SetSide(FBottom, AValue);
end;

function TSCRulerMargins.IsBottomStored: Boolean;
begin
  Result := not SameValue(FBottom, 20);
end;

function TSCRulerMargins.IsLeftStored: Boolean;
begin
  Result := not SameValue(FLeft, 25);
end;

function TSCRulerMargins.IsRightStored: Boolean;
begin
  Result := not SameValue(FRight, 20);
end;

function TSCRulerMargins.IsTopStored: Boolean;
begin
  Result := not SameValue(FTop, 25);
end;

procedure TSCRulerMargins.SetLeft(const AValue: Double);
begin
  SetSide(FLeft, AValue);
end;

procedure TSCRulerMargins.SetRight(const AValue: Double);
begin
  SetSide(FRight, AValue);
end;

procedure TSCRulerMargins.SetTop(const AValue: Double);
begin
  SetSide(FTop, AValue);
end;

{$ENDREGION}

{$REGION 'TSCDocumentRuler'}

constructor TSCDocumentRuler.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FMargins := TSCRulerMargins.Create(Self);
  FMargins.OnChanged := MarginsChanged;

  FAllowDrag := True;
  FCenterPaper := True;
  FPaperWidth := 210;    // A4
  FPaperHeight := 297;
  FShowIndents := True;
  FShowPaper := True;
  FShowTabs := False;
  FTabWidth := 10;

  { 문서 눈금자의 기본 눈금 체계 — mm 단위에 1cm 간격, 2칸마다 숫자.
    여백 구간(0 왼쪽)도 부호 없이 읽히도록 절대값 레이블을 켠다. }
  Units := ruMm;
  Tick.SetBaseline(10, 0, 2);
  LabelsAbsolute := True;

  SyncZeroPosition;
end;

destructor TSCDocumentRuler.Destroy;
begin
  FreeAndNil(FMargins);

  inherited;
end;

function TSCDocumentRuler.UnitsToLogical(const AValue: Double): Double;
begin
  Result := AValue * Units.ToPixels;
end;

function TSCDocumentRuler.LogicalToUnits(const ALogical: Double): Double;
begin
  var LPx := Units.ToPixels;
  if LPx <= 0 then
  begin
    Exit(0);
  end;

  Result := ALogical / LPx;
end;

function TSCDocumentRuler.PaperExtent: Double;
begin
  if Orientation = roHorizontal then
  begin
    Exit(FPaperWidth);
  end;

  Result := FPaperHeight;
end;

function TSCDocumentRuler.MarginLow: Double;
begin
  if Orientation = roHorizontal then
  begin
    Exit(FMargins.Left);
  end;

  Result := FMargins.Top;
end;

function TSCDocumentRuler.MarginHigh: Double;
begin
  if Orientation = roHorizontal then
  begin
    Exit(FMargins.Right);
  end;

  Result := FMargins.Bottom;
end;

function TSCDocumentRuler.PaperOrigin: Double;
begin
  if not FCenterPaper then
  begin
    Exit(0);
  end;

  { 눈금자에 보이는 영역(코너 제외)의 논리 폭 한가운데에 용지를 놓는다. }
  var LExtent: Integer;
  if Orientation = roHorizontal then
  begin
    LExtent := Width;
  end
  else
  begin
    LExtent := Height;
  end;

  var LViewLogical := (LExtent - Offset) / EffectiveScale;
  Result := Max(0, (LViewLogical - UnitsToLogical(PaperExtent)) / 2);
end;

procedure TSCDocumentRuler.SyncZeroPosition;
begin
  { 눈금 0 = 시작쪽 여백 끝. 용지 위치가 바뀌면 함께 움직인다. }
  ZeroPosition := PaperOrigin + UnitsToLogical(MarginLow);
end;

procedure TSCDocumentRuler.DrawUnderlay;
begin
  { 배치가 크기·배율·여백에 모두 달려 있어, 그리기 직전에 원점을 다시 맞춘다. 주의: 용지를 그리지 않을 때도 맞춘다 —
    눈금 숫자의 0 은 이것을 따르고 들여쓰기 마커는 매번 새로 계산하므로, 빠지면 크기·배율을 바꾼 뒤 둘이 어긋났다. }
  SyncZeroPosition;

  if not FShowPaper then
  begin
    Exit;
  end;

  var LPPI := GetRulerPPI;
  var LHorizontal := Orientation = roHorizontal;
  var LThickness: Integer;
  if LHorizontal then
  begin
    LThickness := Height;
  end
  else
  begin
    LThickness := Width;
  end;

  var LPaperStart := LogicalToScreen(PaperOrigin);
  var LPaperEnd := LogicalToScreen(PaperOrigin + UnitsToLogical(PaperExtent));
  var LTextStart := LogicalToScreen(PaperOrigin + UnitsToLogical(MarginLow));
  var LTextEnd := LogicalToScreen(PaperOrigin + UnitsToLogical(PaperExtent - MarginHigh));

  { 용지 띠는 눈금 영역 안쪽에 얇게 — 눈금·레이블을 가리지 않을 만큼만 차지한다. }
  var LInset := MulDiv(CPaperBandInset, LPPI, 96);
  var LBandLow := LInset;
  var LBandHigh := LThickness - 1 - LInset;
  if LBandHigh <= LBandLow then
  begin
    Exit;
  end;

  var LPaperColor := Theme('surface');
  var LMarginColor := Theme('bg.subtle');
  var LBorderColor := Theme('border');

  { ① 용지 전체(여백 포함) — 밝게 }
  if LPaperEnd > LPaperStart then
  begin
    if LHorizontal then
    begin
      D2D.FillRect(Rect(LPaperStart, LBandLow, LPaperEnd, LBandHigh), LPaperColor, 1.0);
      D2D.DrawRect(Rect(LPaperStart, LBandLow, LPaperEnd, LBandHigh), LBorderColor, 1.0);
    end
    else
    begin
      D2D.FillRect(Rect(LBandLow, LPaperStart, LBandHigh, LPaperEnd), LPaperColor, 1.0);
      D2D.DrawRect(Rect(LBandLow, LPaperStart, LBandHigh, LPaperEnd), LBorderColor, 1.0);
    end;
  end;

  { ② 여백 구간 — 어둡게 덮어 본문 영역이 도드라지게 한다.
    (본문을 칠하지 않고 여백을 칠하는 쪽이 용지 색을 그대로 살린다) }
  if LHorizontal then
  begin
    if LTextStart > LPaperStart then
    begin
      D2D.FillRect(Rect(LPaperStart, LBandLow, LTextStart, LBandHigh), LMarginColor, 1.0);
    end;

    if LPaperEnd > LTextEnd then
    begin
      D2D.FillRect(Rect(LTextEnd, LBandLow, LPaperEnd, LBandHigh), LMarginColor, 1.0);
    end;
  end
  else
  begin
    if LTextStart > LPaperStart then
    begin
      D2D.FillRect(Rect(LBandLow, LPaperStart, LBandHigh, LTextStart), LMarginColor, 1.0);
    end;

    if LPaperEnd > LTextEnd then
    begin
      D2D.FillRect(Rect(LBandLow, LTextEnd, LBandHigh, LPaperEnd), LMarginColor, 1.0);
    end;
  end;

  { ③ 탭 정지 눈금 — 본문 영역 안쪽에만 }
  if FShowTabs and (FTabWidth > 0) then
  begin
    var LTabLen := MulDiv(CTabTickLen, LPPI, 96);
    var LTabLog := UnitsToLogical(FTabWidth);
    var LBase := PaperOrigin + UnitsToLogical(MarginLow);
    var LLimit := PaperOrigin + UnitsToLogical(PaperExtent - MarginHigh);

    var LPos := LBase + LTabLog;
    { 탭 간격이 화면에서 2px 미만이면 촘촘해 의미가 없다 — 통째로 건너뛴다. }
    if LTabLog * EffectiveScale >= 2 then
    begin
      while LPos < LLimit do
      begin
        var LScreen := LogicalToScreen(LPos);
        if LHorizontal then
        begin
          D2D.DrawVLine(LScreen, LBandHigh - LTabLen, LBandHigh, LBorderColor, 1.0);
        end
        else
        begin
          D2D.DrawHLine(LBandHigh - LTabLen, LBandHigh, LScreen, LBorderColor, 1.0);
        end;

        LPos := LPos + LTabLog;
      end;
    end;
  end;
end;

function TSCDocumentRuler.GetIndentRect(ASlider: TSCDocumentRulerSlider): TRect;
begin
  Result := TRect.Empty;

  if Orientation <> roHorizontal then
  begin
    Exit;
  end;

  var LPPI := GetRulerPPI;
  var LHalf := MulDiv(CMarkerHalf, LPPI, 96);
  var LBody := MulDiv(CMarkerBody, LPPI, 96);
  var LZero := PaperOrigin + UnitsToLogical(MarginLow);
  var LTextEnd := PaperOrigin + UnitsToLogical(PaperExtent - MarginHigh);

  var LX: Integer;
  case ASlider of
    drsFirstIndent:
      begin
        LX := LogicalToScreen(LZero + UnitsToLogical(FLeftIndent + FFirstIndent));

        Exit(Rect(LX - LHalf, 0, LX + LHalf, LHalf * 2));
      end;

    drsLeftIndent:
      begin
        LX := LogicalToScreen(LZero + UnitsToLogical(FLeftIndent));

        Exit(Rect(LX - LHalf, Height - LHalf * 2 - LBody, LX + LHalf, Height - 1));
      end;

    drsRightIndent:
      begin
        LX := LogicalToScreen(LTextEnd - UnitsToLogical(FRightIndent));

        Exit(Rect(LX - LHalf, Height - LHalf * 2, LX + LHalf, Height - 1));
      end;
  end;
end;

procedure TSCDocumentRuler.DrawOverlay;
begin
  if not FShowIndents or (Orientation <> roHorizontal) then
  begin
    Exit;
  end;

  var LAccent := Theme('accent');
  var LBorder := Theme('border');
  var LPPI := GetRulerPPI;
  var LHalf := MulDiv(CMarkerHalf, LPPI, 96);

  { 삼각형은 공용 글리프(DrawArrow)로 그린다 — 컨트롤이 도형을 직접 그리지 않는다는
    UI 규칙(R3) 때문이기도 하고, 모양·DPI 처리가 다른 컨트롤과 어긋나지 않게 하려는 것이다. }

  { 첫 줄 들여쓰기 — 아래를 향하는 삼각형(위쪽 변에 매달린다) }
  var LRect := GetIndentRect(drsFirstIndent);
  if not LRect.IsEmpty then
  begin
    D2D.DrawArrow((LRect.Left + LRect.Right) div 2, (LRect.Top + LRect.Bottom) div 2,
      adDown, LAccent, LHalf);
  end;

  { 왼쪽 들여쓰기 — 위를 향하는 삼각형 + 사각 몸통(끌기 쉬운 손잡이) }
  LRect := GetIndentRect(drsLeftIndent);
  if not LRect.IsEmpty then
  begin
    var LBodyTop := LRect.Top + LHalf * 2;
    D2D.DrawArrow((LRect.Left + LRect.Right) div 2, LRect.Top + LHalf,
      adUp, LAccent, LHalf);
    D2D.FillRect(Rect(LRect.Left, LBodyTop, LRect.Right, LRect.Bottom), LAccent, 1.0);
    D2D.DrawRect(Rect(LRect.Left, LBodyTop, LRect.Right, LRect.Bottom), LBorder, 1.0);
  end;

  { 오른쪽 들여쓰기 — 위를 향하는 삼각형 }
  LRect := GetIndentRect(drsRightIndent);
  if not LRect.IsEmpty then
  begin
    D2D.DrawArrow((LRect.Left + LRect.Right) div 2, (LRect.Top + LRect.Bottom) div 2,
      adUp, LAccent, LHalf);
  end;
end;

function TSCDocumentRuler.HitSlider(AX, AY: Integer): TSCDocumentRulerSlider;
begin
  Result := drsNone;

  if not FAllowDrag then
  begin
    Exit;
  end;

  { 들여쓰기 마커가 여백 경계보다 먼저다 — 마커는 경계 위에 겹쳐 그려지므로
    경계를 먼저 잡으면 마커를 영영 끌 수 없다. }
  if FShowIndents and (Orientation = roHorizontal) then
  begin
    for var LSlider := drsFirstIndent to drsRightIndent do
    begin
      if GetIndentRect(LSlider).Contains(Point(AX, AY)) then
      begin
        Exit(LSlider);
      end;
    end;
  end;

  if not FShowPaper then
  begin
    Exit;
  end;

  var LGrip := MulDiv(CMarginGrip, GetRulerPPI, 96);
  var LMain: Integer;
  if Orientation = roHorizontal then
  begin
    LMain := AX;
  end
  else
  begin
    LMain := AY;
  end;

  if Abs(LMain - LogicalToScreen(PaperOrigin + UnitsToLogical(MarginLow))) <= LGrip then
  begin
    Exit(drsMarginLow);
  end;

  if Abs(LMain - LogicalToScreen(PaperOrigin + UnitsToLogical(PaperExtent - MarginHigh))) <= LGrip then
  begin
    Exit(drsMarginHigh);
  end;
end;

procedure TSCDocumentRuler.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  FSlider := HitSlider(AX, AY);
  if FSlider = drsNone then
  begin
    Exit;
  end;

  if Orientation = roHorizontal then
  begin
    FDragAnchor := AX;
  end
  else
  begin
    FDragAnchor := AY;
  end;

  FDragStart := SliderValue(FSlider);
end;

function TSCDocumentRuler.SliderValue(ASlider: TSCDocumentRulerSlider): Double;
begin
  case ASlider of
    drsMarginLow:
      Result := MarginLow;
    drsMarginHigh:
      Result := MarginHigh;
    drsFirstIndent:
      Result := FFirstIndent;
    drsLeftIndent:
      Result := FLeftIndent;
    drsRightIndent:
      Result := FRightIndent;
  else
    Result := 0;
  end;
end;

procedure TSCDocumentRuler.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  { 주의: 왼쪽 단추가 떼어져 있으면 끌기를 내린다 — 이 컨트롤은 TGraphicControl 이라 캡처를 잃었을 때 내려 주는 길
    (CancelPointerTracking)이 없다. Alt+Tab·변경 이벤트가 띄운 모달로 MouseUp 을 놓치면, 단추 없이 움직여도 여백이
    커서를 따라 바뀌고 이벤트가 연달아 났다. }
  if (FSlider <> drsNone) and not (ssLeft in AShift) then
  begin
    FSlider := drsNone;
  end;

  if FSlider = drsNone then
  begin
    { 끌 수 있는 자리 위에서는 커서로 알린다. }
    if HitSlider(AX, AY) = drsNone then
    begin
      Cursor := crDefault;
    end
    else
    if Orientation = roHorizontal then
    begin
      Cursor := crSizeWE;
    end
    else
    begin
      Cursor := crSizeNS;
    end;

    Exit;
  end;

  var LMain: Integer;
  if Orientation = roHorizontal then
  begin
    LMain := AX;
  end
  else
  begin
    LMain := AY;
  end;

  { 끈 거리를 시작 값에 더해 매번 새로 정한다(화면 → 논리 → 단위). 주의: 증분을 쌓지 않는다 — 한계에 막힌 뒤에도 기준점이
    움직이면 손잡이가 커서에서 떨어진 채 따라왔다. }
  var LDelta := LogicalToUnits((LMain - FDragAnchor) / EffectiveScale);
  var LContent := PaperExtent - MarginLow - MarginHigh;

  { 주의: 한계 — 여백은 0 부터 상대 여백을 뺀 용지까지, 들여쓰기는 본문 폭이 음수가 되지 않을 만큼만. 막지 않으면 왼쪽 여백을
    오른쪽 여백 너머로 끌어 본문 폭이 음수인 값이 이벤트로 나가고 띠가 뒤집혀 그려졌다. }
  case FSlider of
    drsMarginLow:
      begin
        var LValue := EnsureRange(FDragStart + LDelta, 0, Max(0, PaperExtent - MarginHigh));
        if SameValue(LValue, MarginLow) then
        begin
          Exit;
        end;

        if Orientation = roHorizontal then
        begin
          FMargins.Left := LValue;
        end
        else
        begin
          FMargins.Top := LValue;
        end;

        DoMarginChange;
      end;

    drsMarginHigh:
      begin
        { 끝쪽 여백은 반대 방향 — 오른쪽으로 끌면 여백이 줄어든다. }
        var LValue := EnsureRange(FDragStart - LDelta, 0, Max(0, PaperExtent - MarginLow));
        if SameValue(LValue, MarginHigh) then
        begin
          Exit;
        end;

        if Orientation = roHorizontal then
        begin
          FMargins.Right := LValue;
        end
        else
        begin
          FMargins.Bottom := LValue;
        end;

        DoMarginChange;
      end;

    drsFirstIndent:
      begin
        // 첫 줄은 왼쪽 들여쓰기에 대한 상대값이다 — 첫 줄 자리가 [왼쪽 여백 끝, 오른쪽 들여쓰기] 안에 있게 한다.
        var LValue := EnsureRange(FDragStart + LDelta, -MarginLow - FLeftIndent,
          Max(-MarginLow - FLeftIndent, LContent - FRightIndent - FLeftIndent));
        ApplyIndentDrag(FFirstIndent, LValue);
      end;

    drsLeftIndent:
      begin
        { 왼쪽 들여쓰기를 옮기면 첫 줄 들여쓰기는 상대값이라 함께 따라간다 —
          사용자가 보기에 두 마커의 간격이 유지된다. }
        var LValue := EnsureRange(FDragStart + LDelta, -MarginLow, Max(-MarginLow, LContent - FRightIndent));
        ApplyIndentDrag(FLeftIndent, LValue);
      end;

    drsRightIndent:
      begin
        var LValue := EnsureRange(FDragStart - LDelta, -MarginHigh, Max(-MarginHigh, LContent - FLeftIndent));
        ApplyIndentDrag(FRightIndent, LValue);
      end;
  end;
end;

procedure TSCDocumentRuler.ApplyIndentDrag(var AField: Double; AValue: Double);
begin
  // 값이 그대로면(한계에 막힘) 이벤트를 내지 않는다.
  if SameValue(AField, AValue) then
  begin
    Exit;
  end;

  AField := AValue;
  Invalidate;
  DoIndentChange;
end;

procedure TSCDocumentRuler.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  FSlider := drsNone;
end;

procedure TSCDocumentRuler.DoMarginChange;
begin
  SyncZeroPosition;
  Invalidate;

  if Assigned(FOnMarginChange) then
  begin
    FOnMarginChange(Self, MarginLow, MarginHigh);
  end;
end;

procedure TSCDocumentRuler.DoIndentChange;
begin
  if Assigned(FOnIndentChange) then
  begin
    FOnIndentChange(Self, FFirstIndent, FLeftIndent, FRightIndent);
  end;
end;

procedure TSCDocumentRuler.MarginsChanged(ASender: TObject);
begin
  SyncZeroPosition;
  Invalidate;
end;

procedure TSCDocumentRuler.SetMargins(const AValue: TSCRulerMargins);
begin
  FMargins.Assign(AValue);
end;

procedure TSCDocumentRuler.SetCenterPaper(const AValue: Boolean);
begin
  if FCenterPaper <> AValue then
  begin
    FCenterPaper := AValue;
    SyncZeroPosition;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetIndent(var AField: Double; const AValue: Double);
begin
  if not SameValue(AField, AValue) then
  begin
    AField := AValue;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetFirstIndent(const AValue: Double);
begin
  SetIndent(FFirstIndent, AValue);
end;

procedure TSCDocumentRuler.SetLeftIndent(const AValue: Double);
begin
  SetIndent(FLeftIndent, AValue);
end;

procedure TSCDocumentRuler.SetRightIndent(const AValue: Double);
begin
  SetIndent(FRightIndent, AValue);
end;

procedure TSCDocumentRuler.SetPaperHeight(const AValue: Double);
begin
  if not SameValue(FPaperHeight, AValue) then
  begin
    FPaperHeight := Max(0, AValue);
    SyncZeroPosition;
    Invalidate;
  end;
end;

function TSCDocumentRuler.IsPaperHeightStored: Boolean;
begin
  Result := not SameValue(FPaperHeight, 297);
end;

function TSCDocumentRuler.IsPaperWidthStored: Boolean;
begin
  Result := not SameValue(FPaperWidth, 210);
end;

function TSCDocumentRuler.IsTabWidthStored: Boolean;
begin
  Result := not SameValue(FTabWidth, 10);
end;

procedure TSCDocumentRuler.SetPaperWidth(const AValue: Double);
begin
  if not SameValue(FPaperWidth, AValue) then
  begin
    FPaperWidth := Max(0, AValue);
    SyncZeroPosition;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetShowIndents(const AValue: Boolean);
begin
  if FShowIndents <> AValue then
  begin
    FShowIndents := AValue;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetShowPaper(const AValue: Boolean);
begin
  if FShowPaper <> AValue then
  begin
    FShowPaper := AValue;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetShowTabs(const AValue: Boolean);
begin
  if FShowTabs <> AValue then
  begin
    FShowTabs := AValue;
    Invalidate;
  end;
end;

procedure TSCDocumentRuler.SetTabWidth(const AValue: Double);
begin
  if not SameValue(FTabWidth, AValue) then
  begin
    FTabWidth := Max(0, AValue);
    Invalidate;
  end;
end;

{$ENDREGION}

end.
