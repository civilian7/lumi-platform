/// <summary>토글 스위치 컨트롤 (on/off). 트랙 + 슬라이딩 썸으로 표현하는
///   체크박스 대체 컨트롤. 클릭 시 상태가 토글된다.</summary>
/// <remarks>
///   모양은 <c>TrackShape</c>·<c>ThumbShape</c> 두 축과 아이콘(<c>ThumbGlyphOn</c> 등)으로
///   조합한다. 기본값은 <b>캡슐 트랙 + 흰 원형 썸</b>이다.
/// </remarks>
unit SCSwitch;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  System.SysUtils,
  System.Classes,
  Winapi.Messages,
  Vcl.ActnList,   { TCustomAction — ActionChange 재정의 }
  Vcl.Controls,
  SCColor,
  SCAnimEngine,   { TSCAnimHandle — 썸이 미끄러지는 트랙을 붙잡아 둔다 }
  SCBase,
  SCDirect2D,
  SCStyle,        { TSCStyleState — ResolveColors 인자 }
  SCTheme,
  SCUIAProvider;
{$ENDREGION}

type
  /// <summary>트랙(썸이 미끄러지는 홈) 모양.</summary>
  TSCSwitchTrackShape = (
    /// <summary>양 끝이 둥근 캡슐(기본).</summary>
    stsPill,
    /// <summary>모서리를 <see cref="TSCSwitch.CornerRadius"/> 만큼 깎은 사각.</summary>
    stsRoundRect,
    /// <summary>각진 사각.</summary>
    stsSquare,
    /// <summary>
    ///   가는 막대 — 썸이 트랙보다 커서 <b>걸쳐</b> 있습니다.
    /// </summary>
    /// <remarks>
    ///   주의: 이 모양에서는 썸이 트랙 밖으로 나오므로 여백(<c>ThumbMargin</c>)을 쓰지 않고
    ///   양 끝까지 간다. 컨트롤 높이는 트랙이 아니라 <b>썸</b>에 맞춰 잡아야 잘리지 않는다.
    /// </remarks>
    stsSlim
  );

  /// <summary>썸(손잡이) 모양.</summary>
  TSCSwitchThumbShape = (
    /// <summary>원(기본).</summary>
    sthCircle,
    /// <summary>모서리를 깎은 사각.</summary>
    sthRoundRect,
    /// <summary>각진 사각.</summary>
    sthSquare,
    /// <summary>가운데가 뚫린 도넛. 구멍으로 트랙 색이 비칩니다.</summary>
    sthRing
  );

  /// <summary>on/off 토글 스위치. <see cref="Checked"/> 로 상태를 읽고/쓴다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCSwitch = class(TSCCustomControl, ISCAccessible)
  strict private
    FAnim: TSCAnimHandle;
    FAnimateMs: Integer;
    FAnimated: Boolean;
    FBorderColor: TColor;
    FBorderWidth: Integer;
    FChecked: Boolean;
    FCornerRadius: Integer;
    FGlyphColor: TColor;

    /// <summary>마우스가 위에 있는지. 호버 표시에만 쓴다.</summary>
    FHovering: Boolean;
    FThumbColor: TColor;
    FThumbGlyphOff: string;
    FThumbGlyphOn: string;
    FThumbMargin: Integer;
    FThumbShape: TSCSwitchThumbShape;
    FThumbSize: Integer;
    { 화면에 그릴 썸 위치(0=꺼짐, 1=켜짐). Checked 와 따로 두어 값이 튀지 않고 흘러간다 —
      주의: Checked 자체는 즉시 바뀌므로 읽는 쪽(UIA·앱 코드)은 영향이 없다. }
    FThumbPos: Single;
    FTrackColorOff: TColor;
    FTrackColorOn: TColor;
    FTrackGlyphOff: string;
    FTrackGlyphOn: string;
    FTrackHeight: Integer;
    FTrackShape: TSCSwitchTrackShape;

    FOnChange: TNotifyEvent;

    procedure CMMouseEnter(var AMsg: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    /// <summary>썸·트랙·아이콘 색을 프로퍼티 → 스타일 → 테마 순으로 정한다.</summary>
    procedure ResolveColors(AState: TSCStyleState; out ATrack, AThumb, AGlyph: TColor);
    /// <summary>모양에 맞는 모서리 반지름(device px). 캡슐은 높이의 절반.</summary>
    function  ShapeRadius(AShape: TSCSwitchTrackShape; AHeight: Integer): Integer;
    /// <summary>썸을 현재 <see cref="FThumbPos"/> 자리에 그린다.</summary>
    procedure DrawThumb(ACX, ACY, ASize: Integer; AThumb, ATrack: TColor);
    /// <summary>이름이 있으면 그 SVG 아이콘을 (ACX, ACY) 중심에 그린다.</summary>
    procedure DrawGlyph(const AName: string; ACX, ACY, ASize: Integer; AColor: TColor);
    /// <summary>Checked 가 가리키는 자리로 썸을 보낸다(애니메이션 또는 즉시).</summary>
    procedure StartThumbAnim;
    procedure CMEnabledChanged(var AMsg: TMessage); message CM_ENABLEDCHANGED;
    /// <summary>실제로 쓸 트랙 높이(device px). TrackHeight=0 이면 썸에서 유도.</summary>
    function  EffectiveTrackHeight: Integer;
    procedure SetBorderColor(AValue: TColor);
    procedure SetBorderWidth(AValue: Integer);
    procedure SetChecked(const AValue: Boolean);
    procedure SetCornerRadius(AValue: Integer);
    procedure SetGlyphColor(AValue: TColor);
    procedure SetThumbColor(AValue: TColor);
    procedure SetThumbGlyphOff(const AValue: string);
    procedure SetThumbGlyphOn(const AValue: string);
    procedure SetThumbMargin(AValue: Integer);
    procedure SetThumbShape(AValue: TSCSwitchThumbShape);
    procedure SetThumbSize(AValue: Integer);
    procedure SetTrackColorOff(AValue: TColor);
    procedure SetTrackColorOn(AValue: TColor);
    procedure SetTrackGlyphOff(const AValue: string);
    procedure SetTrackGlyphOn(const AValue: string);
    procedure SetTrackHeight(AValue: Integer);
    procedure SetTrackShape(AValue: TSCSwitchTrackShape);
  protected
    /// <summary>
    ///   액션의 값을 이 컨트롤의 표시에 옮깁니다.
    /// </summary>
    /// <param name="Sender">변경된 액션.</param>
    /// <param name="CheckDefaults">기본값일 때만 덮어쓸지.</param>
    /// <remarks>
    ///   주의: <c>TControl.ActionChange</c> 는 <c>Self.Caption</c> 에 쓰는데 이 컨트롤은
    ///   자체 필드로 그린다 — 재정의하지 않으면 캡션이 따라오지 않는다.
    /// </remarks>
    procedure ActionChange(Sender: TObject; CheckDefaults: Boolean); override;
    procedure Click; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;

    // ISCAccessible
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
  published
    /// <summary>연결할 표준 액션. 눌리면 실행되고 표시가 액션을 따라갑니다.</summary>
    property Action;
    /// <summary>스위치의 on/off 상태. 변경 시 <see cref="OnChange"/> 가 발생한다.</summary>
    property Checked: Boolean read FChecked write SetChecked default False;

    /// <summary>
    ///   썸(노브) 지름(96DPI 논리 px, 기본 14). 트랙 높이·기본 폭이 여기서 유도된다.
    /// </summary>
    property ThumbSize: Integer read FThumbSize write SetThumbSize default 14;
    /// <summary>
    ///   썸과 트랙 가장자리 사이 여백(96DPI 논리 px, 기본 2).
    /// </summary>
    property ThumbMargin: Integer read FThumbMargin write SetThumbMargin default 2;
    /// <summary>
    ///   트랙 높이(96DPI 논리 px). <b>0(기본)이면 <c>ThumbSize + ThumbMargin*2</c></b>.
    /// </summary>
    /// <remarks>
    ///   주의: <c>stsSlim</c> 에서 0 이면 썸 지름의 1/3 로 잡는다 — 그 모양의 요점이 <b>가는</b>
    ///   막대라, 다른 모양과 같은 높이를 쓰면 슬림이 아니게 된다.
    /// </remarks>
    property TrackHeight: Integer read FTrackHeight write SetTrackHeight default 0;

    { ---- 모양 ---- }

    /// <summary>트랙 모양.</summary>
    property TrackShape: TSCSwitchTrackShape read FTrackShape write SetTrackShape default stsPill;
    /// <summary>썸 모양.</summary>
    property ThumbShape: TSCSwitchThumbShape read FThumbShape write SetThumbShape default sthCircle;
    /// <summary>
    ///   <c>stsRoundRect</c>·<c>sthRoundRect</c> 의 모서리 반지름(96DPI 논리 px). 기본 4.
    /// </summary>
    property CornerRadius: Integer read FCornerRadius write SetCornerRadius default 4;

    { ---- 아이콘 ---- }

    /// <summary>
    ///   켜졌을 때 <b>썸 위</b>에 그릴 아이콘 이름(<c>SvgIcons</c> 레지스트리). 비면 없음.
    /// </summary>
    /// <remarks>
    ///   주의: <b>없는 이름은 조용히 빈 자리가 된다</b> — 오류도 경고도 나지 않는다.
    ///   <c>SvgIcons.Names</c> 로 있는 이름을 확인하고 쓴다.
    /// </remarks>
    property ThumbGlyphOn: string read FThumbGlyphOn write SetThumbGlyphOn;
    /// <summary>꺼졌을 때 썸 위에 그릴 아이콘 이름. 비면 없음.</summary>
    property ThumbGlyphOff: string read FThumbGlyphOff write SetThumbGlyphOff;
    /// <summary>
    ///   켜졌을 때 <b>트랙의 썸 반대편</b>에 그릴 아이콘 이름. 비면 없음.
    /// </summary>
    /// <remarks>
    ///   썸이 가리지 않는 쪽에 놓이므로 <b>지금 상태가 무엇인지</b>를 글자 없이 알린다.
    /// </remarks>
    property TrackGlyphOn: string read FTrackGlyphOn write SetTrackGlyphOn;
    /// <summary>꺼졌을 때 트랙의 썸 반대편에 그릴 아이콘 이름. 비면 없음.</summary>
    property TrackGlyphOff: string read FTrackGlyphOff write SetTrackGlyphOff;

    { ---- 색 ---- }

    /// <summary>켜졌을 때 트랙 색. <c>clNone</c>(기본)이면 테마의 강조색.</summary>
    property TrackColorOn: TColor read FTrackColorOn write SetTrackColorOn default clNone;
    /// <summary>꺼졌을 때 트랙 색. <c>clNone</c>(기본)이면 테마를 따릅니다.</summary>
    property TrackColorOff: TColor read FTrackColorOff write SetTrackColorOff default clNone;
    /// <summary>썸 색. <c>clNone</c>(기본)이면 테마를 따릅니다.</summary>
    property ThumbColor: TColor read FThumbColor write SetThumbColor default clNone;
    /// <summary>
    ///   아이콘 색. <c>clNone</c>(기본)이면 <b>놓인 바닥에 따라</b> 자동으로 정합니다.
    /// </summary>
    /// <remarks>
    ///   주의: 썸 위 아이콘은 트랙 색으로, 트랙 안 아이콘은 썸 색으로 그린다 — 그래야 켬·끔
    ///   어느 쪽에서도 바탕과 대비가 남는다. 한 색으로 고정하면 한쪽에서 사라진다.
    /// </remarks>
    property GlyphColor: TColor read FGlyphColor write SetGlyphColor default clNone;
    /// <summary>트랙 테두리 색. <c>clNone</c>(기본)이면 테두리를 그리지 않습니다.</summary>
    property BorderColor: TColor read FBorderColor write SetBorderColor default clNone;
    /// <summary>트랙 테두리 두께(96DPI 논리 px). 기본 1.</summary>
    property BorderWidth: Integer read FBorderWidth write SetBorderWidth default 1;

    { ---- 애니메이션 ---- }

    /// <summary>썸이 <b>미끄러지게</b> 할지. 기본 True.</summary>
    /// <remarks>
    ///   주의: <see cref="Checked"/> 자체는 즉시 바뀐다 — 화면에 그리는 자리만 따라간다.
    ///   그래서 읽는 쪽(UIA·앱 코드·<see cref="OnChange"/>)은 이 설정과 무관하다.
    ///   디자이너에서는 늘 즉시 이동한다.
    /// </remarks>
    property Animated: Boolean read FAnimated write FAnimated default True;
    /// <summary>썸이 반대편까지 가는 데 걸리는 시간(ms). 기본 140.</summary>
    property AnimateMs: Integer read FAnimateMs write FAnimateMs default 140;

    /// <summary>켜짐·꺼짐이 바뀔 때 발생합니다. 코드로 바꾼 경우에도 옵니다.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;

    /// <summary>주의: <b>기본이 True 다</b> —이 컨트롤은 <b>바탕 위에 얹히는 것</b>이지
    ///   바탕이 아니다. 조상의 기본값(False)을 그대로 두면 부모가 <c>Theme('bg')</c> 가 아닌
    ///   토큰으로 칠할 때마다 <b>이 컨트롤 자리에만 색이 다른 네모</b>가 남는다.</summary>
    property Transparent default True;
    /// <summary>누를 수 있는 컨트롤이라 손 모양이 기본이다.</summary>
    property Cursor default crHandPoint;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.Math,
  SCAnimTypes,      { ekOutCubic · SCLerpSingle/SCLerpColor — 썸 이동과 트랙 색 전환 }
  SCSvg,            { SvgIcons — 썸·트랙 아이콘을 이름으로 그린다 }
  SCUIAutomation;   { UIA_*PropertyId · ExpandCollapseState_* }
{$ENDREGION}

const
  { 96DPI 기준 논리 상수 — 사용 시점에 MulDiv(x, CurrentPPI, 96) 로 스케일 }
  CKnobD      = 14;  { 노브 지름 기본값(ThumbSize 초기값) }
  CKnobMargin = 2;   { 노브와 트랙 가장자리 사이 여백 기본값(ThumbMargin 초기값) }

{ TSCSwitch }

constructor TSCSwitch.Create(AOwner: TComponent);
begin
  inherited;

  { 주의: 기본이 투명 — 선언부 Transparent 의 설명 참조. 필드는 조상의 private 이라 세터로 준다. }
  Transparent := True;

  ControlStyle := ControlStyle + [csOpaque, csClickEvents];
  TabStop := True;

  FThumbSize   := CKnobD;
  FThumbMargin := CKnobMargin;
  FTrackHeight := 0;   { 0 = 썸에서 유도 }

  { 모양·색 기본값 — 캡슐 트랙 + 흰 원형 썸, 색은 테마 폴백. }
  FTrackShape := stsPill;
  FThumbShape := sthCircle;
  FCornerRadius := 4;
  FTrackColorOn := clNone;
  FTrackColorOff := clNone;
  FThumbColor := clNone;
  FGlyphColor := clNone;
  FBorderColor := clNone;
  FBorderWidth := 1;

  FAnimated := True;
  FAnimateMs := 140;

  { Width/Height 는 96DPI 기준 논리 크기 — VCL PerMonitorV2 가 ChangeScale 로 자동 스케일.
    주의: 기본 크기는 <b>썸 지름의 2배 + 좌우 여백</b> 규칙으로 잡는다.
    그래야 썸이 정확히 자기 지름만큼 이동하고, ThumbSize 를 키우면 폭도 같이 따라오며,
    여백이 한쪽에 몰리지 않는다. }
  Width  := FThumbSize * 2 + FThumbMargin * 2;
  Height := FThumbSize + FThumbMargin * 2;
  Cursor := crHandPoint;
end;

procedure TSCSwitch.CMMouseEnter(var AMsg: TMessage);
begin
  inherited;

  { 주의: 기반 클래스는 호버를 추적하지 않는다 — CM_MOUSEENTER 핸들러가 없어서, 파생이
    직접 잡지 않으면 <b>누를 수 있는 컨트롤인데 마우스를 올려도 아무 반응이 없다</b>. }
  if not FHovering then
  begin
    FHovering := True;
    Invalidate;
  end;
end;

procedure TSCSwitch.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;

  if FHovering then
  begin
    FHovering := False;
    Invalidate;
  end;
end;

procedure TSCSwitch.CMEnabledChanged(var AMsg: TMessage);
begin
  inherited;

  Invalidate;
end;

procedure TSCSwitch.Click;
begin
  if Enabled then
  begin
    SetChecked(not FChecked);
  end;

  inherited;
end;

procedure TSCSwitch.DoEnter;
begin
  inherited;

  Invalidate;
end;

procedure TSCSwitch.DoExit;
begin
  inherited;

  Invalidate;
end;

procedure TSCSwitch.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  inherited;

  if Enabled and ((AKey = VK_SPACE) or (AKey = VK_RETURN)) then
  begin
    SetChecked(not FChecked);
    AKey := 0;
  end;
end;

procedure TSCSwitch.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 상태 산정 — 비활성 > 체크 > 포커스 > 일반. }
  var LState := ssNormal;
  if not Enabled then
  begin
    LState := ssDisabled;
  end
  else
  if FChecked then
  begin
    LState := ssChecked;
  end
  else
  if Focused then
  begin
    LState := ssFocus;
  end;

  var LStyle := ResolvedStyle(LState);

  { 배경 — 컨트롤 전체 box(미지정 시 Theme('bg') 폴백). }
  var LBgCol: TColor;
  if SCResolveColor(LStyle.Bg, BackgroundColor(Theme('bg')), LBgCol) then
  begin
    D2D.Clear(LBgCol);
  end;

  var LTrackH := EffectiveTrackHeight;
  var LThumbD := MulDiv(FThumbSize, CurrentPPI, 96);
  var LThumbR := LThumbD div 2;
  var LMargin := MulDiv(FThumbMargin, CurrentPPI, 96);

  var LCY := Height div 2;
  var LTrack := Rect(0, LCY - LTrackH div 2, Width, LCY - LTrackH div 2 + LTrackH);
  var LRadius := ShapeRadius(FTrackShape, LTrackH);

  var LTrackColor: TColor;
  var LThumbColor: TColor;
  var LGlyphColor: TColor;
  ResolveColors(LState, LTrackColor, LThumbColor, LGlyphColor);

  { 트랙. }
  if LRadius > 0 then
  begin
    D2D.FillRoundRect(LTrack, LRadius, LTrackColor);
  end
  else
  begin
    D2D.FillRect(LTrack, LTrackColor);
  end;

  if (FBorderColor <> clNone) and (FBorderWidth > 0) then
  begin
    var LBW: Single := MulDiv(FBorderWidth, CurrentPPI, 96);
    if LRadius > 0 then
    begin
      D2D.DrawRoundRectOutline(LTrack, LRadius, FBorderColor, 1.0, LBW);
    end
    else
    begin
      D2D.DrawRect(LTrack, FBorderColor, 1.0, LBW);
    end;
  end;

  { 썸이 오가는 자리 — 주의: 슬림은 썸이 트랙 밖으로 나오므로 여백을 쓰지 않고 끝까지 간다. }
  var LInset := LThumbR + LMargin;
  if FTrackShape = stsSlim then
  begin
    LInset := LThumbR;
  end;

  var LCX := LInset + Round((Width - 2 * LInset) * FThumbPos);

  { 트랙 아이콘 — 썸의 <b>반대편</b>에 놓아 썸이 가리지 않게 한다. }
  var LTrackGlyph := FTrackGlyphOff;
  if FChecked then
  begin
    LTrackGlyph := FTrackGlyphOn;
  end;

  DrawGlyph(LTrackGlyph, Width - LCX, LCY, System.Math.Max(6, (LTrackH * 55) div 100), LGlyphColor);

  DrawThumb(LCX, LCY, LThumbD, LThumbColor, LTrackColor);

  { 썸 아이콘 — 트랙 색으로 그려야 흰 썸 위에서 읽힌다(GlyphColor 미지정 시). }
  var LThumbGlyph := FThumbGlyphOff;
  if FChecked then
  begin
    LThumbGlyph := FThumbGlyphOn;
  end;

  var LThumbGlyphColor := FGlyphColor;
  if LThumbGlyphColor = clNone then
  begin
    LThumbGlyphColor := LTrackColor;
  end;

  DrawGlyph(LThumbGlyph, LCX, LCY, System.Math.Max(6, (LThumbD * 55) div 100), LThumbGlyphColor);

  { 포커스 링: 별도 큰 pill 이 아니라 트랙에 '밀착' 외곽선(가운데 여백 방지).
    OFF(회색 트랙)엔 accent, ON(강조 트랙)엔 흰색으로 그려 양쪽 다 식별. }
  if Focused then
  begin
    var LFocusDefault := Theme('accent');
    if FChecked then
    begin
      LFocusDefault := Theme('text.inverse');
    end;

    var LFocusStyle := ResolvedPartStyle('focus', LState);
    var LFocusCol: TColor;
    SCResolveColor(LFocusStyle.BorderColor, LFocusDefault, LFocusCol);

    { 주의: 슬림은 트랙이 가늘어 그 위에 링을 그리면 보이지 않는다 — 썸을 두른다. }
    if FTrackShape = stsSlim then
    begin
      D2D.DrawEllipse(Rect(LCX - LThumbR, LCY - LThumbR, LCX + LThumbR, LCY + LThumbR),
        LFocusCol, 0.9, 1.5);
    end
    else
    begin
      D2D.DrawRoundRectOutline(LTrack, LRadius, LFocusCol, 0.9, 1.5);
    end;
  end;
end;

procedure TSCSwitch.ResolveColors(AState: TSCStyleState; out ATrack, AThumb, AGlyph: TColor);
begin
  { 트랙: OFF=border.strong(또렷한 회색), ON=accent, 비활성=border.
    주의: 프로퍼티로 지정한 색이 있으면 그쪽이 이긴다(프로퍼티 > 시트 > 테마). }
  var LOff := FTrackColorOff;
  if LOff = clNone then
  begin
    LOff := Theme('border.strong');
  end;

  var LOn := FTrackColorOn;
  if LOn = clNone then
  begin
    LOn := Theme('accent');
  end;

  if not Enabled then
  begin
    LOff := Theme('border');
    LOn := LOff;
  end;

  { 주의: 썸이 흐르는 동안 트랙 색도 함께 건너간다 — 색만 즉시 바뀌면 썸이 도착하기도 전에
    상태가 바뀐 것처럼 보여 애니메이션이 어색해진다. }
  ATrack := SCLerpColor(LOff, LOn, FThumbPos);

  { 호버 — 트랙을 조금 들어 올린다. 회색 트랙(꺼짐)과 강조색 트랙(켜짐) 어디서나
    같은 방향으로 밝아져야 하므로 흰색 쪽으로 섞는다. }
  if FHovering and Enabled then
  begin
    ATrack := SCBlendColor(ATrack, clWhite, 0.14);
  end;

  { 트랙 pill 은 본체 배경과 다른 두 번째 배경이라 전용 파트(::box)로 분리한다
    (본체에 bg 규칙을 걸면 트랙까지 같은 색으로 덮이는 함정을 피한다). }
  var LTrackStyle := ResolvedPartStyle('box', AState);
  SCResolveColor(LTrackStyle.Bg, ATrack, ATrack);

  { 썸: 항상 흰빛(표준 스위치 thumb). 비활성만 흐리게.
    작은 원형 마커라는 점에서 배지·마커 점을 가리키는 기존 ::chip 부분을 재사용. }
  var LThumbDefault := FThumbColor;
  if LThumbDefault = clNone then
  begin
    LThumbDefault := Theme('text.inverse');
    if not Enabled then
    begin
      LThumbDefault := Theme('text.secondary');
    end;
  end;

  var LThumbStyle := ResolvedPartStyle('chip', AState);
  SCResolveColor(LThumbStyle.Bg, LThumbDefault, AThumb);

  { 트랙 안 아이콘은 <b>썸 색</b>으로 — 트랙 위에 놓이므로 그래야 대비가 남는다. }
  AGlyph := FGlyphColor;
  if AGlyph = clNone then
  begin
    AGlyph := AThumb;
  end;
end;

function TSCSwitch.ShapeRadius(AShape: TSCSwitchTrackShape; AHeight: Integer): Integer;
begin
  case AShape of
    stsRoundRect:
      begin
        Result := MulDiv(FCornerRadius, CurrentPPI, 96);
      end;
    stsSquare:
      begin
        Result := 0;
      end;
  else
    { stsPill · stsSlim — 양 끝이 둥근 막대 }
    Result := AHeight div 2;
  end;
end;

procedure TSCSwitch.DrawThumb(ACX, ACY, ASize: Integer; AThumb, ATrack: TColor);
begin
  var LR := ASize div 2;
  var LBox := Rect(ACX - LR, ACY - LR, ACX - LR + ASize, ACY - LR + ASize);

  case FThumbShape of
    sthRoundRect:
      begin
        D2D.FillRoundRect(LBox, MulDiv(FCornerRadius, CurrentPPI, 96), AThumb);
      end;
    sthSquare:
      begin
        D2D.FillRect(LBox, AThumb);
      end;
    sthRing:
      begin
        { 도넛 — 구멍은 트랙 색으로 메워 트랙이 비치는 것처럼 보이게 한다.
          주의: 진짜로 뚫으려면 경로 클립이 필요한데, 트랙 위에만 놓이므로 같은 그림이 된다. }
        D2D.FillCircle(ACX, ACY, LR, AThumb);
        D2D.FillCircle(ACX, ACY, System.Math.Max(1, (LR * 45) div 100), ATrack);
      end;
  else
    { sthCircle }
    D2D.FillCircle(ACX, ACY, LR, AThumb);
  end;

  { 주의: 슬림에서는 흰 썸이 밝은 바탕 위에 그대로 놓여 윤곽이 사라진다 — 트랙 색으로 두른다.
    다른 모양은 썸이 트랙 안에 있어 트랙 자체가 윤곽 노릇을 하므로 필요 없다. }
  if FTrackShape = stsSlim then
  begin
    if FThumbShape in [sthCircle, sthRing] then
    begin
      D2D.DrawEllipse(LBox, ATrack, 1.0, 1.5);
    end
    else
    begin
      D2D.DrawRoundRectOutline(LBox, ShapeRadius(stsRoundRect, ASize), ATrack, 1.0, 1.5);
    end;
  end;
end;

procedure TSCSwitch.DrawGlyph(const AName: string; ACX, ACY, ASize: Integer; AColor: TColor);
begin
  if (AName = '') or (ASize <= 0) then
  begin
    Exit;
  end;

  SvgIcons.Draw(AName, D2D, ACX - ASize div 2, ACY - ASize div 2, ASize, AColor);
end;

procedure TSCSwitch.StartThumbAnim;
var
  LSelf: TSCSwitch;
  LFrom: Single;
  LTo: Single;
begin
  LTo := 0;
  if FChecked then
  begin
    LTo := 1;
  end;

  { 디자이너에서는 늘 즉시 이동한다 — 폼을 여는 동안 썸이 흘러가면 방해만 된다. }
  if not FAnimated or (csDesigning in ComponentState) or not HandleAllocated then
  begin
    TSCAnimEngine.Cancel(FAnim);
    FThumbPos := LTo;
    Invalidate;

    Exit;
  end;

  LFrom := FThumbPos;
  TSCAnimEngine.Cancel(FAnim);

  { 주의: 캡처하는 변수는 var 블록에 둔다 — 인라인 변수를 익명 메서드가 캡처하면 컴파일 에러다. }
  LSelf := Self;
  FAnim := TSCAnimEngine.Start(Self, FAnimateMs, ekOutCubic,
    procedure(AProgress: Single)
    begin
      LSelf.FThumbPos := SCLerpSingle(LFrom, LTo, AProgress);
    end);
end;


function TSCSwitch.EffectiveTrackHeight: Integer;
begin
  if FTrackHeight > 0 then
  begin
    Result := MulDiv(FTrackHeight, CurrentPPI, 96);
    Exit;
  end;

  { 주의: 슬림은 <b>가는</b> 막대라는 것이 요점이라 다른 모양과 같은 높이를 쓰면 안 된다. }
  if FTrackShape = stsSlim then
  begin
    Result := System.Math.Max(2, MulDiv(FThumbSize, CurrentPPI, 96) div 3);
    Exit;
  end;

  Result := MulDiv(FThumbSize + FThumbMargin * 2, CurrentPPI, 96);
end;

procedure TSCSwitch.SetBorderColor(AValue: TColor);
begin
  if FBorderColor <> AValue then
  begin
    FBorderColor := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetGlyphColor(AValue: TColor);
begin
  if FGlyphColor <> AValue then
  begin
    FGlyphColor := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbColor(AValue: TColor);
begin
  if FThumbColor <> AValue then
  begin
    FThumbColor := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackColorOff(AValue: TColor);
begin
  if FTrackColorOff <> AValue then
  begin
    FTrackColorOff := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackColorOn(AValue: TColor);
begin
  if FTrackColorOn <> AValue then
  begin
    FTrackColorOn := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbGlyphOff(const AValue: string);
begin
  if FThumbGlyphOff <> AValue then
  begin
    FThumbGlyphOff := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbGlyphOn(const AValue: string);
begin
  if FThumbGlyphOn <> AValue then
  begin
    FThumbGlyphOn := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackGlyphOff(const AValue: string);
begin
  if FTrackGlyphOff <> AValue then
  begin
    FTrackGlyphOff := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackGlyphOn(const AValue: string);
begin
  if FTrackGlyphOn <> AValue then
  begin
    FTrackGlyphOn := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetBorderWidth(AValue: Integer);
begin
  AValue := System.Math.Max(0, AValue);
  if FBorderWidth <> AValue then
  begin
    FBorderWidth := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetCornerRadius(AValue: Integer);
begin
  AValue := System.Math.Max(0, AValue);
  if FCornerRadius <> AValue then
  begin
    FCornerRadius := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbShape(AValue: TSCSwitchThumbShape);
begin
  if FThumbShape <> AValue then
  begin
    FThumbShape := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackShape(AValue: TSCSwitchTrackShape);
begin
  if FTrackShape <> AValue then
  begin
    FTrackShape := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbMargin(AValue: Integer);
begin
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if FThumbMargin <> AValue then
  begin
    FThumbMargin := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetThumbSize(AValue: Integer);
begin
  if AValue < 4 then
  begin
    AValue := 4;   { 이보다 작으면 원이 사라진다 }
  end;

  if FThumbSize <> AValue then
  begin
    FThumbSize := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.SetTrackHeight(AValue: Integer);
begin
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if FTrackHeight <> AValue then
  begin
    FTrackHeight := AValue;
    Invalidate;
  end;
end;

procedure TSCSwitch.ActionChange(Sender: TObject; CheckDefaults: Boolean);
begin
  inherited;

  if Sender is TCustomAction then
  begin
    { 스위치는 글자를 그리지 않는다 — 액션에서 가져올 것은 체크 상태다. }
    Checked := TCustomAction(Sender).Checked;
  end;
end;

procedure TSCSwitch.SetChecked(const AValue: Boolean);
begin
  if AValue = FChecked then
  begin
    Exit;
  end;

  var LUIAOld := Ord(UIAToggleState);
  FChecked := AValue;
  StartThumbAnim;
  { 주의: 스위치는 켜고 꺼도 포커스가 움직이지 않는다 — 보내지 않으면 조용하다. }
  NotifyUIAProperty(UIA_ToggleToggleStatePropertyId, LUIAOld, Ord(UIAToggleState));

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

function TSCSwitch.UIARole: TSCUIARole;
begin
  Result := urCheckBox;
end;

function TSCSwitch.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCSwitch.UIAValue: string;
begin
  Result := '';
end;

function TSCSwitch.UIAPatterns: TSCUIAPatterns;
begin
  Result := [upToggle];
end;

function TSCSwitch.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCSwitch.UIAInvoke;
begin
  // 스위치는 Invoke 패턴 미지원 — 무동작.
end;

function TSCSwitch.UIAToggleState: TSCUIAToggle;
begin
  if FChecked then
  begin
    Result := utOn;
  end
  else
  begin
    Result := utOff;
  end;
end;

procedure TSCSwitch.UIAToggle;
begin
  Click;
end;

function TSCSwitch.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCSwitch.UIASetValue(const AValue: string);
begin
  // 스위치는 Value 패턴 미지원 — 무동작.
end;

function TSCSwitch.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCSwitch.UIAElementInvoke(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSwitch.UIAElementSelect(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSwitch.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 단일요소 — 확장/축소 개념 없음(no-op).
end;

function TSCSwitch.UIASelected: Boolean;
begin
  // 선택 항목형 컨트롤 아님(토글은 Toggle 패턴으로 노출).
  Result := False;
end;

procedure TSCSwitch.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCSwitch.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCSwitch.UIARange: TSCUIARange;
begin
  // 스위치는 RangeValue 패턴 미지원(Toggle 패턴만 사용) — 기본값(전부 0) 반환.
  Result := Default(TSCUIARange);
end;

procedure TSCSwitch.UIARangeSetValue(const AValue: Double);
begin
  // 스위치는 RangeValue 패턴 미지원 — 무동작.
end;

function TSCSwitch.UIAExpanded: Boolean;
begin
  // ExpandCollapse 패턴 미지원(no-op).
  Result := False;
end;

procedure TSCSwitch.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

end.
