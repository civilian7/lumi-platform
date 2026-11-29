/// <summary>
///   컨테이너 공통 base. TSCCustomContainer(테두리/radius/DPI),
///   TSCContainerSection(섹션 배경), DrawSectionHeader(아이콘+제목+화살표)를 정의합니다.
///   TSCPanel/TSCContentPanel/TSCAccordion 등이 이 base를 상속합니다.
/// </summary>
unit SCContainer;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  SCBase,
  SCDirect2D,
  SCTheme,
  SCSvg,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

{ 가장자리 열거 멤버 재노출 — SCContainer 만 uses 하는 소비처가 [beTop] 을 그대로 쓰도록.
  주의: const 블록은 type 절 <b>앞</b>에 둔다 — type 절 중간에 넣으면 forward 선언이 깨진다. }
const
  beTop    = SCBase.beTop;
  beBottom = SCBase.beBottom;
  beLeft   = SCBase.beLeft;
  beRight  = SCBase.beRight;

type
  /// <summary>
  ///   컨테이너 테두리 가장자리
  /// </summary>
  { 주의: 가장자리 타입은 SCBase(TSCBorderedControl)에 있다 — 컨테이너가 아닌
    컨트롤(툴바 등)도 "상하좌우 중 원하는 곳만"이 필요하기 때문이다.
    SCContainer 만 uses 하는 소비처도 [beTop] 같은 set 리터럴을 쓸 수 있도록
    타입과 열거 멤버를 여기서 재노출한다. }
  TSCBorderEdge = SCBase.TSCBorderEdge;
  TSCBorderEdges = SCBase.TSCBorderEdges;

  /// <summary>
  ///   모든 SC 컨테이너 컨트롤의 공통 base 클래스.
  ///   둥근 모서리·선택적 테두리·DPI 스케일을 표준화합니다.
  /// </summary>
  TSCCustomContainer = class(TSCBorderedControl, ISCAccessible)
  private
    procedure ReadBorderColor(Reader: TReader);
    procedure ReadCornerRadius(Reader: TReader);
    procedure ReadShowBorder(Reader: TReader);
  protected
    /// <summary>
    ///   구 published ShowBorder/BorderColor/CornerRadius 를 base Border 로 이관하는
    ///   판독 전용(read-only) 하위 호환 — 레거시 .dfm 로드 시 EReadError 방지.
    /// </summary>
    procedure DefineProperties(Filer: TFiler); override;
    /// <summary>
    ///   컨테이너 배경 + 테두리를 D2D로 렌더링합니다.
    ///   서브클래스에서 오버라이드하여 추가 장식을 얹을 수 있습니다.
    ///   전체 테두리는 base Border(표시/모양/색/모서리 + 스타일시트·테마 캐스케이드)로,
    ///   개별 가장자리는 BorderEdges 로 그리며, 모든 수치는 CurrentPPI 기준으로 스케일됩니다.
    /// </summary>
    /// <param name="AD2D">렌더링에 사용할 D2D 캔버스</param>
    procedure DrawContainerFrame(AD2D: TSCD2DCanvas); virtual;
    /// <summary>
    ///   컨테이너는 창 영역으로 모서리를 자르지 <b>않는다</b>.
    /// </summary>
    /// <remarks>
    ///   주의: <see cref="DrawContainerFrame"/> 이 <c>Clear(ParentBgColor)</c> 로 부모색을 먼저
    ///   깔고 그 위에 둥근 배경을 칠하므로, 잘라낼 것이 없다. 영역으로 또 자르면 D2D 가
    ///   매끈하게 만든 모서리 픽셀이 <b>1비트 마스크에 깎여</b> 계단이 된다
    ///   (직선 테두리는 1px 로 선명한데 모서리만 거칠어진다).
    /// </remarks>
    function  UseRoundRegion: Boolean; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 컨테이너 공통 기본 구현(urGroup). 캡션 프로퍼티를 가진 서브클래스는
    // UIAName 을(를) override 하여 실제 캡션 소스를 노출한다(예: TSCPanel.Caption).
    function  UIARole: TSCUIARole; virtual;
    function  UIAName: string; virtual;
    function  UIAValue: string; virtual;
    function  UIAPatterns: TSCUIAPatterns; virtual;
    function  UIAEnabled: Boolean; virtual;
    procedure UIAInvoke; virtual;
    function  UIAToggleState: TSCUIAToggle; virtual;
    procedure UIAToggle; virtual;
    function  UIAReadOnly: Boolean; virtual;
    procedure UIASetValue(const AValue: string); virtual;
    function  UIAElements: TSCUIAElements; virtual;
    procedure UIAElementInvoke(const AId: Integer); virtual;
    procedure UIAElementSelect(const AId: Integer); virtual;
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean); virtual;
    function  UIASelected: Boolean; virtual;
    procedure UIASelectSelf; virtual;
    procedure UIAElementToggle(const AId: Integer); virtual;
    function  UIARange: TSCUIARange; virtual;
    procedure UIARangeSetValue(const AValue: Double); virtual;
    function  UIAExpanded: Boolean; virtual;
    procedure UIAExpandSelf(const AExpand: Boolean); virtual;
  public
    constructor Create(AOwner: TComponent); override;

  published
    { BorderEdges 는 TSCBorderedControl 이 published 로 제공한다 —
      여기서 다시 선언하지 않는다. }

    /// <summary>
    ///   자식 컨트롤을 배치할 때 적용할 4방향 여백.
    ///   주의: <b>VCL 이 이미 갖고 있는 것을 노출</b>한 것이다 —
    ///   <c>TWinControl.AdjustClientRect</c> 가 Padding 을 빼주고, SC 컨테이너의
    ///   override 들이 모두 <c>inherited</c> 를 호출한다.
    ///   보더 인셋(<see cref="TSCBorderedControl.Border"/>)과 <b>누적</b>되며,
    ///   DPI 변경 시 VCL 이 자동으로 스케일한다.
    /// </summary>
    property Padding;
  end;

  /// <summary>
  ///   컨테이너 안의 섹션(헤더/본문/푸터 등) 공통 base.
  ///   배경색 해결 + csAcceptsControls를 표준화합니다.
  /// </summary>
  TSCContainerSection = class(TSCCustomControl, ISCAccessible)
  private
    FBgColor: TColor;

    procedure SetBgColor(AValue: TColor);
  protected
    /// <summary>
    ///   BgColor가 clNone일 때 사용할 폴백 배경색. 기본 Theme('bg').
    ///   서브클래스에서 오버라이드하여 부모 색 등으로 바꿀 수 있습니다.
    /// </summary>
    function  FallbackBg: TColor; virtual;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 섹션 공통 기본 구현(urGroup). 캡션을 가진 서브클래스(예: TSCAccordionSection)는
    // UIAName/UIAPatterns/UIAExpanded/UIAExpandSelf 를 override 하여 실제 상태를 노출한다.
    function  UIARole: TSCUIARole; virtual;
    function  UIAName: string; virtual;
    function  UIAValue: string; virtual;
    function  UIAPatterns: TSCUIAPatterns; virtual;
    function  UIAEnabled: Boolean; virtual;
    procedure UIAInvoke; virtual;
    function  UIAToggleState: TSCUIAToggle; virtual;
    procedure UIAToggle; virtual;
    function  UIAReadOnly: Boolean; virtual;
    procedure UIASetValue(const AValue: string); virtual;
    function  UIAElements: TSCUIAElements; virtual;
    procedure UIAElementInvoke(const AId: Integer); virtual;
    procedure UIAElementSelect(const AId: Integer); virtual;
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean); virtual;
    function  UIASelected: Boolean; virtual;
    procedure UIASelectSelf; virtual;
    procedure UIAElementToggle(const AId: Integer); virtual;
    function  UIARange: TSCUIARange; virtual;
    procedure UIARangeSetValue(const AValue: Double); virtual;
    function  UIAExpanded: Boolean; virtual;
    procedure UIAExpandSelf(const AExpand: Boolean); virtual;
  public
    constructor Create(AOwner: TComponent); override;

  published
    /// <summary>
    ///   섹션 배경색. clNone이면 FallbackBg 값을 사용합니다.
    /// </summary>
    property BgColor: TColor read FBgColor write SetBgColor default clNone;
  end;

/// <summary>
///   아이콘(좌측) + 제목 + collapse 화살표(우측)를 D2D로 렌더링합니다.
///   Card/Accordion 헤더 공통 패턴. 모든 수치는 ACurrentPPI 기준으로 스케일됩니다.
/// </summary>
/// <param name="AD2D">렌더링에 사용할 D2D 캔버스</param>
/// <param name="ARect">헤더 사각형 (전체 헤더 행)</param>
/// <param name="ACaption">헤더 제목 텍스트</param>
/// <param name="AIconName">SVG 아이콘 이름. 빈 문자열이면 아이콘 생략</param>
/// <param name="ACollapsed">True면 화살표를 오른쪽(접힌), False면 아래쪽(펼친)으로 그림</param>
/// <param name="ACurrentPPI">현재 모니터 DPI (96=100%)</param>
procedure DrawSectionHeader(AD2D: TSCD2DCanvas; const ARect: TRect; const ACaption, AIconName: string; ACollapsed: Boolean; ACurrentPPI: Integer);

/// <summary>원 안 chevron 펼치기/접기 인디케이터를 그린다. 접힘=chevron-right(&gt;), 펼침=chevron-down(V).</summary>
/// <param name="AD2D">렌더링에 사용할 D2D 캔버스.</param>
/// <param name="ARect">인디케이터 정사각 영역(device px, 현재 PPI).</param>
/// <param name="AExpanded">True=펼침(아래), False=접힘(오른쪽).</param>
/// <param name="AHover">True 면 원 배경을 채운다.</param>
/// <param name="ACurrentPPI">현재 모니터 DPI (96=100%).</param>
/// <param name="AColor">chevron 색. clDefault 면 toggle.fg 테마 색을 사용한다.</param>
procedure DrawExpandToggle(AD2D: TSCD2DCanvas; const ARect: TRect; AExpanded, AHover: Boolean; ACurrentPPI: Integer; AColor: TColor = clDefault);

implementation

{$REGION 'uses'}
uses
  SCGlyphs,   // 펼치기/접기 글리프의 단일 출처
  SCStyle;
{$ENDREGION}

{ 96DPI 기준 논리 상수 }
const
  C_ICON_SIZE   = 16;  // 아이콘 크기 (논리 px, 96DPI 기준)
  C_PAD_H       = 12;  // 좌우 패딩 (논리 px, 96DPI 기준)
  C_ICON_GAP    = 6;   // 아이콘과 텍스트 사이 간격 (논리 px, 96DPI 기준)
  C_TOGGLE_SIZE = 20;  // 펼치기/접기 토글 원 지름 (논리 px, 96DPI 기준)

{$REGION 'TSCCustomContainer'}

constructor TSCCustomContainer.Create(AOwner: TComponent);
begin
  inherited;

  ControlStyle := ControlStyle + [csAcceptsControls];
end;

procedure TSCCustomContainer.DefineProperties(Filer: TFiler);
begin
  inherited DefineProperties(Filer);

  { 구 published ShowBorder/BorderColor/CornerRadius — 레거시 .dfm 판독 전용(저장 안 함) }
  Filer.DefineProperty('ShowBorder', ReadShowBorder, nil, False);
  Filer.DefineProperty('BorderColor', ReadBorderColor, nil, False);
  Filer.DefineProperty('CornerRadius', ReadCornerRadius, nil, False);
end;

procedure TSCCustomContainer.ReadBorderColor(Reader: TReader);
begin
  { TColor 는 dfm 에 색 이름(ident) 또는 정수 둘 다로 저장될 수 있다 }
  if Reader.NextValue = vaIdent then
  begin
    Border.Color := StringToColor(Reader.ReadIdent);
  end
  else
  begin
    Border.Color := TColor(Reader.ReadInteger);
  end;
end;

procedure TSCCustomContainer.ReadCornerRadius(Reader: TReader);
begin
  var LRadius := Reader.ReadInteger;
  Border.CornerRadius := LRadius;
  if LRadius > 0 then
  begin
    Border.Shape := bscRounded;
  end;
end;

procedure TSCCustomContainer.ReadShowBorder(Reader: TReader);
begin
  Border.Visible := Reader.ReadBoolean;
end;

procedure TSCCustomContainer.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  { 서브클래스가 자체 px 필드를 MulDiv(F,M,D)로 재계산한 뒤 inherited 호출.
    여기서는 화면 갱신만 요청. }
  Invalidate;
  inherited;
end;

procedure TSCCustomContainer.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  DrawContainerFrame(D2D);
end;

function TSCCustomContainer.UseRoundRegion: Boolean;
begin
  Result := False;
end;

procedure TSCCustomContainer.DrawContainerFrame(AD2D: TSCD2DCanvas);
begin
  { 스타일 시트 해석 — SCPanel.Paint와 동일한 패턴 }
  var LStyle := ResolvedStyle(ssNormal);

  { 배경 — transparent 스타일이면 채우지 않음(미설정이면 Color 폴백 = 회귀 0) }
  var LBg: TColor;
  if SCResolveColor(LStyle.Bg, Color, LBg) then
  begin
    { 라운드 테두리면 배경도 라운드로 채운다. 사각으로 채우면 반지름 바깥의
      모서리 삼각형까지 배경색이 덮어, 부모색이 다를 때 모서리가 각져 보이고
      둥근 테두리가 지워진 것처럼 된다.
      StyleFillBox 와 동일하게 부모색으로 먼저 지운 뒤 라운드 사각을 채운다. }
    var LRadius := 0;
    if Assigned(Border) and Border.Visible and (Border.Shape = bscRounded) then
    begin
      LRadius := MulDiv(Border.CornerRadius, CurrentPPI, 96);
    end;

    if LRadius > 0 then
    begin
      AD2D.Clear(ParentBgColor);
      AD2D.FillRoundRect(ClientRect, LRadius, LBg);
    end
    else
    begin
      AD2D.Clear(LBg);
    end;
  end;

  { 전체 테두리 — base Border(표시/모양/색/모서리) + 스타일시트·테마 캐스케이드 }
  DrawBorder(ssNormal);

  { 개별 가장자리 선 — 기하는 TSCBorderedControl.DrawBorderEdgeLines 가 담당하고,
    여기서는 컨테이너의 스타일시트 캐스케이드로 해석한 색·두께만 넘긴다. }
  if BorderEdges <> [] then
  begin
    var LFallback := Border.Color;
    if LFallback = clNone then
    begin
      LFallback := Theme('border');
    end;

    var LBorderCol: TColor;
    if SCResolveColor(LStyle.BorderColor, LFallback, LBorderCol) then
    begin
      DrawBorderEdgeLines(LBorderCol,
        SCPickFloat(LStyle.BorderWidth, MulDiv(Border.Width, CurrentPPI, 96)));
    end;
  end;
end;

function TSCCustomContainer.UIARole: TSCUIARole;
begin
  Result := urGroup;
end;

function TSCCustomContainer.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCCustomContainer.UIAValue: string;
begin
  Result := '';
end;

function TSCCustomContainer.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCCustomContainer.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCCustomContainer.UIAInvoke;
begin
  // 그룹 컨테이너는 Invoke 패턴 미지원 — 무동작.
end;

function TSCCustomContainer.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCCustomContainer.UIAToggle;
begin
  // 그룹 컨테이너는 Toggle 패턴 미지원 — 무동작.
end;

function TSCCustomContainer.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCCustomContainer.UIASetValue(const AValue: string);
begin
  // 그룹 컨테이너는 Value 패턴 미지원 — 무동작.
end;

function TSCCustomContainer.UIAElements: TSCUIAElements;
begin
  // 자식은 TWinControl-parented VCL host 로 자동 노출되므로 내부 요소 목록은 비운다.
  Result := nil;
end;

procedure TSCCustomContainer.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCCustomContainer.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCCustomContainer.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 확장/축소 개념 없음(no-op).
end;

function TSCCustomContainer.UIASelected: Boolean;
begin
  // 선택 항목형 컨트롤 아님.
  Result := False;
end;

procedure TSCCustomContainer.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCCustomContainer.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCCustomContainer.UIARange: TSCUIARange;
begin
  // RangeValue 패턴 미지원 — 기본값(전부 0) 반환.
  Result := Default(TSCUIARange);
end;

procedure TSCCustomContainer.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCCustomContainer.UIAExpanded: Boolean;
begin
  // ExpandCollapse 패턴 미지원(no-op).
  Result := False;
end;

procedure TSCCustomContainer.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

{$REGION 'TSCContainerSection'}

constructor TSCContainerSection.Create(AOwner: TComponent);
begin
  inherited;

  ControlStyle := ControlStyle + [csAcceptsControls];
  FBgColor := clNone;
end;

function TSCContainerSection.FallbackBg: TColor;
begin
  Result := Theme('bg');
end;

procedure TSCContainerSection.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 배경색 결정 — BgColor 지정 시 우선, 없으면 FallbackBg }
  var LBg: TColor;
  if FBgColor <> clNone then
    LBg := FBgColor
  else
    LBg := FallbackBg;


  { 스타일 시트 Bg 지정 시 교체(미지정이면 LBg 폴백) }
  var LStyle := ResolvedStyle(ssNormal);
  var LBgOut: TColor;
  if SCResolveColor(LStyle.Bg, LBg, LBgOut) then
  begin
    D2D.Clear(LBgOut);
  end;
end;

procedure TSCContainerSection.SetBgColor(AValue: TColor);
begin
  if FBgColor <> AValue then
  begin
    FBgColor := AValue;
    Invalidate;
  end;
end;

function TSCContainerSection.UIARole: TSCUIARole;
begin
  Result := urGroup;
end;

function TSCContainerSection.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCContainerSection.UIAValue: string;
begin
  Result := '';
end;

function TSCContainerSection.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCContainerSection.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCContainerSection.UIAInvoke;
begin
  // 그룹 섹션은 Invoke 패턴 미지원 — 무동작.
end;

function TSCContainerSection.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCContainerSection.UIAToggle;
begin
  // 그룹 섹션은 Toggle 패턴 미지원 — 무동작.
end;

function TSCContainerSection.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCContainerSection.UIASetValue(const AValue: string);
begin
  // 그룹 섹션은 Value 패턴 미지원 — 무동작.
end;

function TSCContainerSection.UIAElements: TSCUIAElements;
begin
  // 자식은 TWinControl-parented VCL host 로 자동 노출되므로 내부 요소 목록은 비운다.
  Result := nil;
end;

procedure TSCContainerSection.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCContainerSection.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCContainerSection.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 기본 구현은 확장/축소 개념 없음(no-op). TSCAccordionSection 이 override 한다.
end;

function TSCContainerSection.UIASelected: Boolean;
begin
  // 선택 항목형 컨트롤 아님.
  Result := False;
end;

procedure TSCContainerSection.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCContainerSection.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCContainerSection.UIARange: TSCUIARange;
begin
  // RangeValue 패턴 미지원 — 기본값(전부 0) 반환.
  Result := Default(TSCUIARange);
end;

procedure TSCContainerSection.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCContainerSection.UIAExpanded: Boolean;
begin
  // 기본 구현은 ExpandCollapse 패턴 미지원. TSCAccordionSection 이 override 한다.
  Result := False;
end;

procedure TSCContainerSection.UIAExpandSelf(const AExpand: Boolean);
begin
  // 기본 구현은 no-op. TSCAccordionSection 이 override 한다.
end;

{$ENDREGION}

{$REGION 'DrawSectionHeader'}

procedure DrawSectionHeader(AD2D: TSCD2DCanvas; const ARect: TRect;
  const ACaption, AIconName: string; ACollapsed: Boolean; ACurrentPPI: Integer);
begin
  { 96DPI 논리 상수를 현재 PPI로 스케일 }
  var LIconSize   := MulDiv(C_ICON_SIZE, ACurrentPPI, 96);
  var LPadH       := MulDiv(C_PAD_H, ACurrentPPI, 96);
  var LIconGap    := MulDiv(C_ICON_GAP, ACurrentPPI, 96);
  var LToggleSize := MulDiv(C_TOGGLE_SIZE, ACurrentPPI, 96);

  var LRectH := ARect.Height;
  var LTextX := ARect.Left + LPadH;

  { 아이콘 그리기 (지정된 경우) }
  if AIconName <> '' then
  begin
    var LIcon := SvgIcons.Get(AIconName);
    if LIcon <> nil then
    begin
      var LIconY := ARect.Top + (LRectH - LIconSize) div 2;
      LIcon.Draw(AD2D, LTextX, LIconY, LIconSize, Theme('text'));
      Inc(LTextX, LIconSize + LIconGap);
    end;
  end;

  { 제목 텍스트 (굵게) — 토글 공간(CPadH + 토글 지름)을 우측에서 뺀다 }
  if ACaption <> '' then
  begin
    var LToggleReserve := LPadH + LToggleSize;
    var LTitleRect := Rect(
      LTextX,
      ARect.Top,
      ARect.Right - LToggleReserve,
      ARect.Bottom
    );
    AD2D.DrawTextRect(LTitleRect, ACaption, taLeftJustify, Theme('text'));
  end;

  { 펼침/접힘 토글 — 우측 패딩 안쪽, 원형 chevron 공유 헬퍼(DrawExpandToggle)로 통일 }
  var LToggleRect := Rect(
    ARect.Right - LPadH - LToggleSize,
    ARect.Top + (LRectH - LToggleSize) div 2,
    ARect.Right - LPadH,
    ARect.Top + (LRectH - LToggleSize) div 2 + LToggleSize
  );
  DrawExpandToggle(AD2D, LToggleRect, not ACollapsed, False, ACurrentPPI);
end;

{$ENDREGION}

{$REGION 'DrawExpandToggle'}

procedure DrawExpandToggle(AD2D: TSCD2DCanvas; const ARect: TRect;
  AExpanded, AHover: Boolean; ACurrentPPI: Integer; AColor: TColor);
begin
  { 주의: 모양은 SCGlyphs 가 단일 출처다 — 여기서 직접 그리지 않는다.
    이 함수를 쓰는 모든 컨트롤이 TSCGlyphs.DefaultExpandGlyph(전역 정책)를 자동으로 따른다
    (리뷰 19-20: 컴포넌트마다 적용하지 않고 전역 설정으로 한 번에). }
  TSCGlyphs.DrawExpand(AD2D, ARect, AExpanded, AHover, ACurrentPPI, egkDefault, AColor);
end;

{$ENDREGION}

end.
