/// <summary>
///   칩(태그) 컨트롤. 둥근 필 형태의 라벨로, 선택적 아이콘과 닫기(x) 버튼을 가집니다.
/// </summary>
unit SCChip;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  System.SysUtils,
  System.Classes,
  Vcl.ActnList,     { TCustomAction — ActionChange 재정의 }
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  SCBase,
  SCDirect2D,
  SCTheme,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

type
  /// <summary>
  ///   테마 적용 칩/태그. 닫기 버튼 클릭 시 OnClose, 본체 클릭 시 OnClick 을 발생합니다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCChip = class(TSCCustomControl, ISCAccessible)
  private
    FAutoSize: Boolean;
    { UpdateWidth 가 폭을 넣는 중 — 그 SetBounds 가 다시 UpdateWidth 로 돌아오지 않게. }
    FUpdatingWidth: Boolean;
    { 주의: <c>Caption</c> 의 <b>캐시</b>다 — 여기에 직접 쓰지 마라. 값의 주인은
      <c>TControl.Caption</c> 이고 갱신은 <see cref="CMTextChanged"/> 한 곳뿐이다. }
    FCaption: string;
    FChipColor: TColor;
    FClosable: Boolean;
    FHotClose: Boolean;
    FIconName: string;
    FLangKey: string;

    FOnClose: TNotifyEvent;

    function  CloseRect: TRect;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    procedure CMTextChanged(var AMsg: TMessage); message CM_TEXTCHANGED;
    procedure SetAutoSize(AValue: Boolean); reintroduce;
    procedure SetChipColor(AValue: TColor);
    procedure SetClosable(AValue: Boolean);
    procedure SetIconName(const AValue: string);
    procedure UpdateWidth;
  public
    /// <summary>
    ///   디자인 중에는 경계를 바꿀 때도 자동 폭(<see cref="AutoSize"/>)을 적용한다 — 디자이너가 보여 주는
    ///   폭이 <c>.dfm</c> 을 다시 읽었을 때의 폭과 같아야 한다.
    /// </summary>
    /// <remarks>주의: 실행 중에는 하지 않는다 — 코드가 잡은 폭을 다음 글자 변경 때까지 존중한다.</remarks>
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
  protected
    /// <summary>액션의 아이콘(ImageName)을 IconName 으로 옮긴다 — 캡션·활성·힌트·표시는 TControl.ActionChange 가 처리한다.</summary>
    procedure ActionChange(Sender: TObject; CheckDefaults: Boolean); override;
    procedure ApplyLanguage; override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary><c>AddControl&lt;T&gt;</c> 가 넘긴 글자를 <b>자체 캡션</b>에 넣습니다.</summary>
    /// <param name="AValue">표시할 글자.</param>
    /// <returns>항상 True.</returns>
    /// <remarks>
    ///   주의: 조상 <c>TSCCustomControl</c> 은 글자를 받지 않는다고 답한다 — 재정의하지 않으면
    ///   <c>AddControl</c> 이 「글자를 받지 않는다」며 <c>ESCControlError</c> 를 낸다.
    /// </remarks>
    function  SetDisplayText(const AValue: string): Boolean; override;
    // ISCAccessible — UIA 버튼(본체 클릭 시 Invoke → Click/OnClick 발생).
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
    /// <summary>
    ///   True면 캡션/아이콘/닫기 버튼에 맞춰 너비를 자동 조정합니다(기본 True).
    /// </summary>
    property AutoSize: Boolean read FAutoSize write SetAutoSize default True;
    /// <summary>
    ///   칩 텍스트
    /// </summary>
    property Caption;
    /// <summary>
    ///   칩 배경색. clNone이면 테마 accent.subtle 사용.
    /// </summary>
    property ChipColor: TColor read FChipColor write SetChipColor default clNone;
    /// <summary>
    ///   닫기(x) 버튼 표시 여부
    /// </summary>
    property Closable: Boolean read FClosable write SetClosable default False;
    /// <summary>
    ///   왼쪽 SVG 아이콘 이름
    /// </summary>
    property IconName: string read FIconName write SetIconName;
    /// <summary>
    ///   다국어 키. 지정 시 ApplyLanguage에서 Caption을 갱신합니다.
    /// </summary>
    property LangKey: string read FLangKey write FLangKey;

    /// <summary>
    ///   닫기 버튼 클릭 시 발생
    /// </summary>
    property OnClose: TNotifyEvent read FOnClose write FOnClose;

    /// <summary>주의: <b>기본이 True 다</b> — 이 컨트롤은 <b>바탕 위에 얹히는 것</b>이지
    ///   바탕이 아니다. 조상의 기본값(False)을 그대로 두면 부모가 <c>Theme('bg')</c> 가 아닌
    ///   토큰으로 칠할 때마다 <b>이 컨트롤 자리에만 색이 다른 네모</b>가 남는다.</summary>
    property Transparent default True;  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCStyle,
  SCLang,
  SCSvg;
{$ENDREGION}

const
  { 주의: 전부 96DPI 논리값 — 폭 계산(UpdateWidth)·그리기·닫기 히트(CloseRect)가 같은 Sc() 로 올린다. }
  CPadH = 10;
  CIconSize = 14;
  CIconGap = 5;
  CCloseSize = 14;
  CCloseGap = 4;

  { hover 전환용 부분 ID — ChangeHotPart/PartHoverAlpha 참조. }
  CPartClose = 0;
  CPartBody = 1;

{$REGION 'TSCChip'}

constructor TSCChip.Create(AOwner: TComponent);
begin
  inherited;

  { 주의: 기본이 투명 — 선언부 Transparent 의 설명 참조. 필드는 조상의 private 이라 세터로 준다. }
  Transparent := True;

  FAutoSize := True;
  FChipColor := clNone;
  FClosable := False;
  Height := 24;
  Width := 80;
  MinHeight := 18;
  MinWidth := 24;
end;

procedure TSCChip.ActionChange(Sender: TObject; CheckDefaults: Boolean);
begin
  inherited;

  if not (Sender is TCustomAction) then
  begin
    Exit;
  end;

  var LAct := TCustomAction(Sender);
  if (LAct.ImageName <> '') and (not CheckDefaults or (IconName = '')) then
  begin
    IconName := LAct.ImageName;
  end;
end;

procedure TSCChip.ApplyLanguage;
begin
  if FLangKey <> '' then
  begin
    Caption := SLang(FLangKey);
  end;
end;

function TSCChip.CloseRect: TRect;
begin
  if not FClosable then
  begin
    Exit(TRect.Empty);
  end;

  var LY := (Height - Sc(CCloseSize)) div 2;
  Result := Rect(Width - Sc(CPadH) - Sc(CCloseSize), LY, Width - Sc(CPadH), LY + Sc(CCloseSize));
end;

procedure TSCChip.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;

  { 본체 호버도 함께 지운다 — 닫기 버튼 호버만 지우면 본체에서 빠져나갈 때 강조가 남는다. }
  FHotClose := False;
  ChangeHotPart(SCNoPart);
  Invalidate;
end;

procedure TSCChip.SetAutoSize(AValue: Boolean);
begin
  if FAutoSize <> AValue then
  begin
    FAutoSize := AValue;
    UpdateWidth;
  end;
end;

function TSCChip.SetDisplayText(const AValue: string): Boolean;
begin
  Caption := AValue;
  Result := True;
end;

procedure TSCChip.CMTextChanged(var AMsg: TMessage);
begin
  inherited;

  FCaption := Caption;
  UpdateWidth;
  Invalidate;
end;

procedure TSCChip.SetChipColor(AValue: TColor);
begin
  if FChipColor <> AValue then
  begin
    FChipColor := AValue;
    Invalidate;
  end;
end;

procedure TSCChip.SetClosable(AValue: Boolean);
begin
  if FClosable <> AValue then
  begin
    FClosable := AValue;
    UpdateWidth;
    Invalidate;
  end;
end;

procedure TSCChip.SetIconName(const AValue: string);
begin
  if FIconName <> AValue then
  begin
    FIconName := AValue;
    UpdateWidth;
    Invalidate;
  end;
end;

procedure TSCChip.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  inherited;

  if FAutoSize and not FUpdatingWidth and (Align = alNone) and (csDesigning in ComponentState) and
     not (csLoading in ComponentState) then
  begin
    UpdateWidth;
  end;
end;

procedure TSCChip.UpdateWidth;
begin
  if not FAutoSize or FUpdatingWidth then
  begin
    Exit;
  end;

  var LW := Sc(CPadH) * 2 + MeasureTextWidth(FCaption);
  if FIconName <> '' then
    Inc(LW, Sc(CIconSize) + Sc(CIconGap));

  if FClosable then
    Inc(LW, Sc(CCloseSize) + Sc(CCloseGap));

  FUpdatingWidth := True;
  try
    Width := Max(MinWidth, LW);
  finally
    FUpdatingWidth := False;
  end;
end;

procedure TSCChip.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  if (AButton = mbLeft) and FClosable and CloseRect.Contains(Point(AX, AY)) then
  begin
    if Assigned(FOnClose) then
      FOnClose(Self);

    Exit;
  end;

  inherited;
end;

procedure TSCChip.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  var LHot := FClosable and CloseRect.Contains(Point(AX, AY));
  if LHot <> FHotClose then
  begin
    FHotClose := LHot;
    Invalidate;
  end;

  { 본체와 닫기 X 는 <b>하는 일이 다른 두 과녁</b>이라 강조도 갈라야 한다 — 한 덩어리로
    묶으면 지금 손을 떼면 칩이 열리는지 지워지는지 알 수 없다. }
  if LHot then
  begin
    ChangeHotPart(CPartClose);
  end
  else
  begin
    ChangeHotPart(CPartBody);
  end;

  inherited;
end;

procedure TSCChip.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 둥근 모서리 바깥을 부모색으로 먼저 덮는다 — 안 덮으면 네 귀퉁이에 직전 내용이 남는다. }
  D2D.Clear(ParentBgColor);

  { 상태 산정 — 비활성 > 일반 }
  var LState := ssNormal;
  if not Enabled then
  begin
    LState := ssDisabled;
  end;

  var LStyle := ResolvedStyle(LState);

  { backdrop — 둥근 모서리 바깥의 <b>호스트 배경</b>이다. 칩 색과 무관하므로 부모가 칠한 색을 쓴다
    (Transparent 기본 True — 그러지 않으면 칩 둘레에 색이 다른 네모가 남는다). }
  D2D.Clear(BackgroundColor(Theme('bg')));

  var LBg := FChipColor;
  if LBg = clNone then
    LBg := Theme('accent.subtle');

  { 칩 pill box — 스타일 Bg/Radius 지정 시 교체(미지정이면 기존 색/Height div 2) }
  var LRadius := SCPickInt(LStyle.Radius, Height div 2);
  var LChipBg: TColor;
  if SCResolveColor(LStyle.Bg, LBg, LChipBg) then
  begin
    D2D.FillRoundRect(ClientRect, LRadius, LChipBg);
  end;

  { 본체 호버 — 필 위를 아주 옅게 덮는다. 배경색을 갈아 끼우지 않으므로 ChipColor 를
    지정한 칩도 자기 색을 그대로 유지한다. }
  var LBodyAlpha := PartHoverAlpha(CPartBody) * 0.10;
  if LBodyAlpha > 0.001 then
  begin
    D2D.FillRoundRect(ClientRect, LRadius, Theme('text'), LBodyAlpha);
  end;

  var LFg := Theme('text');
  var LTextX := Sc(CPadH);

  { 아이콘 }
  if FIconName <> '' then
  begin
    var LIcon := SvgIcons.Get(FIconName);
    if LIcon <> nil then
    begin
      LIcon.Draw(D2D, LTextX, (Height - Sc(CIconSize)) div 2, Sc(CIconSize), LFg);
      Inc(LTextX, Sc(CIconSize) + Sc(CIconGap));
    end;
  end;

  { 텍스트 — 폰트/색 스타일 적용(미지정 시 기존 유지) }
  var LTextRight := Width - Sc(CPadH);
  if FClosable then
    LTextRight := Width - Sc(CPadH) - Sc(CCloseSize) - Sc(CCloseGap);

  StyleApplyFont(LStyle);

  var LTextDraw: Boolean;
  var LTextCol := StyleTextColor(LStyle, LFg, LTextDraw);
  if LTextDraw then
  begin
    D2D.DrawTextRect(Rect(LTextX, 0, LTextRight, Height), FCaption, taLeftJustify, LTextCol, 1.0, 0);
  end;

  { 닫기 버튼 }
  if FClosable then
  begin
    var LCR := CloseRect;

    { hover 배경은 진행률만큼 차오르고 빠진다. }
    var LHotAlpha := PartHoverAlpha(CPartClose) * 0.15;
    if LHotAlpha > 0.001 then
    begin
      D2D.FillCircle(LCR.CenterPoint.X, LCR.CenterPoint.Y, Sc(CCloseSize) div 2,
        Theme('text').AdjustBrightness(0), LHotAlpha);
    end;

    var LClose := SvgIcons.Get('close');
    if LClose <> nil then
      LClose.Draw(D2D, LCR.Left, LCR.Top, Sc(CCloseSize), LFg);
  end;
end;

function TSCChip.UIARole: TSCUIARole;
begin
  Result := urButton;
end;

function TSCChip.UIAName: string;
begin
  Result := SCUIACaptionName(Caption);
  if Result = '' then
  begin
    Result := Hint;
  end;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCChip.UIAValue: string;
begin
  Result := '';
end;

function TSCChip.UIAPatterns: TSCUIAPatterns;
begin
  Result := [upInvoke];
end;

function TSCChip.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCChip.UIAInvoke;
begin
  // 본체 클릭 시 OnClick 발생 — Click 은 TControl 이 OnClick 을 디스패치.
  Click;
end;

function TSCChip.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCChip.UIAToggle;
begin
  // Toggle 패턴 미지원 — 무동작.
end;

function TSCChip.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCChip.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원 — 무동작.
end;

function TSCChip.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCChip.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCChip.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCChip.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 확장/축소 개념 없음(no-op).
end;

function TSCChip.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCChip.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCChip.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCChip.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCChip.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCChip.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCChip.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

end.
