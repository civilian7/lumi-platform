/// <summary>
///   색 선택 대화상자의 부품 — HS 평면(<see cref="TSCHueSatField"/>)과
///   명도 바(<see cref="TSCLuminanceBar"/>), 그리고 색 격자(<see cref="TSCSwatchGrid"/>).
/// </summary>
/// <remarks>
///   Windows 표준 색 대화상자와 <b>같은 모델</b>을 쓴다 — HSL 을 0~239(색상) / 0~240(채도·명도)
///   범위로 다룬다. 숫자 칸에 찍히는 값이 OS 대화상자와 한 자리도 다르지 않아야 눈에 익은
///   사용자가 헷갈리지 않는다.
/// </remarks>
unit SCColorPicker;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.Types,
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  SCBase,
  SCCanvas,
  SCDirect2D,
  SCGlyphs,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

const
  /// <summary>색상(Hue) 최대값 — Windows 색 대화상자와 동일.</summary>
  SC_HLS_HUE_MAX = 239;
  /// <summary>채도·명도 최대값 — Windows 색 대화상자와 동일.</summary>
  SC_HLS_MAX = 240;

type
  /// <summary>Windows 모델의 HLS 값(색상 0~239, 채도·명도 0~240).</summary>
  TSCHLS = record
    Hue: Integer;
    Sat: Integer;
    Lum: Integer;
  end;

/// <summary>RGB 색을 Windows 범위의 HLS 로 바꾼다.</summary>
/// <param name="AColor">변환할 색.</param>
/// <returns>색상 0~239, 채도·명도 0~240.</returns>
function SCColorToHLS(AColor: TColor): TSCHLS;

/// <summary>Windows 범위의 HLS 를 RGB 색으로 바꾼다.</summary>
/// <param name="AHLS">색상 0~239, 채도·명도 0~240.</param>
/// <returns>변환된 색.</returns>
function SCHLSToColor(const AHLS: TSCHLS): TColor;

type
  /// <summary>색상×채도 평면. 가로가 색상, 세로가 채도(위가 진함)다.</summary>
  TSCHueSatField = class(TSCCustomControl, ISCAccessible)
  private
    FHue: Integer;
    FSat: Integer;
    FTracking: Boolean;

    FOnChange: TNotifyEvent;

    procedure SetHue(AValue: Integer);
    procedure SetSat(AValue: Integer);
    /// <summary>마우스 좌표를 색상·채도로 옮긴다(경계 밖은 잘라 맞춘다).</summary>
    procedure PickAt(AX, AY: Integer);
    /// <summary>현재 값의 십자선 위치(클라이언트 좌표).</summary>
    function  MarkerPos: TPoint;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure CancelPointerTracking; override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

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
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>색상·채도를 한 번에 설정한다(변경 알림은 한 번만).</summary>
    /// <param name="AHue">색상 0~239.</param>
    /// <param name="ASat">채도 0~240.</param>
    procedure SetHueSat(AHue, ASat: Integer);

    /// <summary>색상 0~239.</summary>
    property Hue: Integer read FHue write SetHue;
    /// <summary>채도 0~240.</summary>
    property Sat: Integer read FSat write SetSat;
    /// <summary>색상·채도가 바뀔 때.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// <summary>명도 바. 위가 밝고 아래가 어둡다 — Windows 와 같은 방향.</summary>
  TSCLuminanceBar = class(TSCCustomControl, ISCAccessible)
  private
    FHue: Integer;
    FSat: Integer;
    FLum: Integer;
    FTracking: Boolean;

    FOnChange: TNotifyEvent;

    procedure SetHue(AValue: Integer);
    procedure SetLum(AValue: Integer);
    procedure SetSat(AValue: Integer);
    procedure PickAt(AY: Integer);
    /// <summary>그라데이션이 그려지는 영역 — 오른쪽 화살표 자리를 뺀 나머지.</summary>
    function  BarRect: TRect;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure CancelPointerTracking; override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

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
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>색상 0~239 — 그라데이션이 이 색상으로 다시 그려진다.</summary>
    property Hue: Integer read FHue write SetHue;
    /// <summary>채도 0~240.</summary>
    property Sat: Integer read FSat write SetSat;
    /// <summary>명도 0~240.</summary>
    property Lum: Integer read FLum write SetLum;
    /// <summary>명도가 바뀔 때.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// <summary>
  ///   색 격자. 기본 색(8×6)과 사용자 지정 색(8×2) 양쪽에 쓴다.
  /// </summary>
  /// <remarks>
  ///   주의: <see cref="TSCColorPalette"/> 와 달리 <b>격자만</b> 그린다 — 슬라이더·미리보기 줄이
  ///   붙어 있지 않아 대화상자 배치에 그대로 넣을 수 있다.
  /// </remarks>
  TSCSwatchGrid = class(TSCCustomControl, ISCAccessible)
  private
    FCols: Integer;
    FRows: Integer;
    FColors: TArray<TColor>;
    FIndex: Integer;
    FHoverIndex: Integer;

    FOnChange: TNotifyEvent;
    FOnDblClick: TNotifyEvent;

    function  CellRect(AIndex: Integer): TRect;
    function  IndexAt(AX, AY: Integer): Integer;
    procedure SetColors(const AValue: TArray<TColor>);
    procedure SetIndex(AValue: Integer);
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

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
    procedure PadColors;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>격자 크기를 정하고 칸 수에 맞춰 색 배열을 늘린다.</summary>
    /// <param name="ACols">열 수.</param>
    /// <param name="ARows">행 수.</param>
    procedure SetGrid(ACols, ARows: Integer);
    /// <summary>이 격자를 그리는 데 필요한 크기(px, 현재 DPI).</summary>
    function  PreferredSize: TSize;
    /// <summary>선택 칸의 색. 선택이 없으면 clNone.</summary>
    function  SelectedColor: TColor;
    /// <summary>지정 색과 같은 칸이 있으면 그 칸을 고른다. 없으면 선택을 지운다.</summary>
    /// <param name="AColor">찾을 색.</param>
    /// <returns>찾았으면 True.</returns>
    function  SelectColor(AColor: TColor): Boolean;

    /// <summary>칸 색 배열. 길이가 열×행과 달라도 되며, 모자란 칸은 비워 그린다.</summary>
    property Colors: TArray<TColor> read FColors write SetColors;
    /// <summary>선택 칸 인덱스(-1=없음).</summary>
    property ItemIndex: Integer read FIndex write SetIndex;
    /// <summary>선택이 바뀔 때.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    /// <summary>칸을 두 번 눌렀을 때 — 대화상자는 이걸 확인으로 받는다.</summary>
    property OnDblClick: TNotifyEvent read FOnDblClick write FOnDblClick;
  end;

resourcestring
  SColorPickerUIAHueSaturationName = '색상 채도';
  SColorPickerUIAHueSaturationValueFormat = '색상 %d, 채도 %d';
  SColorPickerUIABrightnessName = '명도';

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.SysUtils,
  SCTheme,
  SCLang;
{$ENDREGION}

const
  { 96DPI 기준 논리값 }
  CSwatchW = 26;      // 칸 너비
  CSwatchH = 22;      // 칸 높이
  CSwatchGap = 4;     // 칸 사이 간격
  CMarkerR = 5;       // HS 평면 십자선 반지름
  CArrowW = 9;        // 명도 바 화살표 너비
  CArrowH = 9;        // 명도 바 화살표 높이
  CBarGap = 3;        // 그라데이션과 화살표 사이 간격
  { 주의: <b>선택 테두리가 칸 <u>바깥</u>으로 나간다</b>(<c>InflateRect(…, 2, 2)</c> + 굵기 2).
    격자 크기를 칸 합계로만 잡으면 맨 위·맨 왼쪽·맨 아래·맨 오른쪽 칸의 테두리가 컨트롤
    밖으로 나가 <b>잘린다</b>.
    그래서 가장자리에 이만큼 여백을 두고 칸을 그 안쪽부터 놓는다. }
  CSwatchRing = 3;    // 선택 테두리가 칸 밖으로 나가는 만큼(96DPI 기준)

{$REGION 'HLS 변환'}

function SCColorToHLS(AColor: TColor): TSCHLS;
begin
  var LRGB := ColorToRGB(AColor);
  var LR := GetRValue(LRGB) / 255;
  var LG := GetGValue(LRGB) / 255;
  var LB := GetBValue(LRGB) / 255;

  var LMax := Max(LR, Max(LG, LB));
  var LMin := Min(LR, Min(LG, LB));

  var LL := (LMax + LMin) / 2;
  var LH := 0.0;
  var LS := 0.0;

  if LMax <> LMin then
  begin
    var LD := LMax - LMin;
    if LL > 0.5 then
    begin
      LS := LD / (2 - LMax - LMin);
    end
    else
    begin
      LS := LD / (LMax + LMin);
    end;

    if LMax = LR then
    begin
      LH := (LG - LB) / LD;
      if LG < LB then
      begin
        LH := LH + 6;
      end;
    end
    else
    if LMax = LG then
    begin
      LH := (LB - LR) / LD + 2;
    end
    else
    begin
      LH := (LR - LG) / LD + 4;
    end;

    LH := LH / 6;
  end;

  Result.Hue := Round(LH * SC_HLS_HUE_MAX);
  Result.Sat := Round(LS * SC_HLS_MAX);
  Result.Lum := Round(LL * SC_HLS_MAX);
end;

function SCHLSToColor(const AHLS: TSCHLS): TColor;

  function HueToRGB(AP, AQ, AT: Double): Double;
  begin
    if AT < 0 then
    begin
      AT := AT + 1;
    end;

    if AT > 1 then
    begin
      AT := AT - 1;
    end;

    if AT < 1 / 6 then
    begin
      Exit(AP + (AQ - AP) * 6 * AT);
    end;

    if AT < 1 / 2 then
    begin
      Exit(AQ);
    end;

    if AT < 2 / 3 then
    begin
      Exit(AP + (AQ - AP) * (2 / 3 - AT) * 6);
    end;

    Result := AP;
  end;

begin
  var LH := EnsureRange(AHLS.Hue, 0, SC_HLS_HUE_MAX) / (SC_HLS_HUE_MAX + 1);
  var LS := EnsureRange(AHLS.Sat, 0, SC_HLS_MAX) / SC_HLS_MAX;
  var LL := EnsureRange(AHLS.Lum, 0, SC_HLS_MAX) / SC_HLS_MAX;

  var LR := LL;
  var LG := LL;
  var LB := LL;

  if LS > 0 then
  begin
    var LQ: Double;
    if LL < 0.5 then
    begin
      LQ := LL * (1 + LS);
    end
    else
    begin
      LQ := LL + LS - LL * LS;
    end;

    var LP := 2 * LL - LQ;
    LR := HueToRGB(LP, LQ, LH + 1 / 3);
    LG := HueToRGB(LP, LQ, LH);
    LB := HueToRGB(LP, LQ, LH - 1 / 3);
  end;

  Result := TColor(RGB(Round(LR * 255), Round(LG * 255), Round(LB * 255)));
end;

{$ENDREGION}

{$REGION 'TSCHueSatField'}

constructor TSCHueSatField.Create(AOwner: TComponent);
begin
  inherited;

  FHue := 0;
  FSat := SC_HLS_MAX;
  TabStop := True;
  Width := 176;
  Height := 190;
end;

procedure TSCHueSatField.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_TABSTOP;
end;

function TSCHueSatField.MarkerPos: TPoint;
begin
  Result.X := Round(FHue / SC_HLS_HUE_MAX * (ClientWidth - 1));
  Result.Y := Round((1 - FSat / SC_HLS_MAX) * (ClientHeight - 1));
end;

procedure TSCHueSatField.PickAt(AX, AY: Integer);
begin
  var LW := Max(1, ClientWidth - 1);
  var LH := Max(1, ClientHeight - 1);

  var LHue := Round(EnsureRange(AX, 0, LW) / LW * SC_HLS_HUE_MAX);
  var LSat := Round((1 - EnsureRange(AY, 0, LH) / LH) * SC_HLS_MAX);

  SetHueSat(LHue, LSat);
end;

procedure TSCHueSatField.SetHueSat(AHue, ASat: Integer);
begin
  AHue := EnsureRange(AHue, 0, SC_HLS_HUE_MAX);
  ASat := EnsureRange(ASat, 0, SC_HLS_MAX);

  if (FHue = AHue) and (FSat = ASat) then
  begin
    Exit;
  end;

  FHue := AHue;
  FSat := ASat;
  Invalidate;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TSCHueSatField.SetHue(AValue: Integer);
begin
  SetHueSat(AValue, FSat);
end;

procedure TSCHueSatField.SetSat(AValue: Integer);
begin
  SetHueSat(FHue, AValue);
end;

procedure TSCHueSatField.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;

  { 한 칸은 눈에 보이는 만큼 — 화살표는 색상 3(≈1px), 채도 4. Ctrl 은 10배. }
  var LStepH := 3;
  var LStepS := 4;
  if ssCtrl in Shift then
  begin
    LStepH := LStepH * 10;
    LStepS := LStepS * 10;
  end;

  case Key of
    VK_LEFT:  SetHueSat(FHue - LStepH, FSat);
    VK_RIGHT: SetHueSat(FHue + LStepH, FSat);
    VK_UP:    SetHueSat(FHue, FSat + LStepS);
    VK_DOWN:  SetHueSat(FHue, FSat - LStepS);
    VK_HOME:  SetHueSat(FHue, SC_HLS_MAX);
    VK_END:   SetHueSat(FHue, 0);
  else
    Exit;
  end;

  Key := 0;
end;

procedure TSCHueSatField.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if CanFocus and not Focused then
  begin
    SetFocus;
  end;

  FTracking := True;
  MouseCapture := True;
  PickAt(AX, AY);
end;

procedure TSCHueSatField.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if FTracking then
  begin
    PickAt(AX, AY);
  end;
end;

procedure TSCHueSatField.CancelPointerTracking;
begin
  inherited;

  { 주의: 끌거나 누른 채 캡처를 잃으면(Alt+Tab, 처리기가 띄운 대화상자) 버튼 떼기가 오지 않는다. 그대로 두면 버튼 없이 마우스만 움직여도 색이 커서를 따라 바뀐다 — 상태를 내린다. }
  FTracking := False;
end;

procedure TSCHueSatField.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if FTracking then
  begin
    FTracking := False;
    MouseCapture := False;
  end;
end;

procedure TSCHueSatField.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 세로 한 줄씩 — 그 열의 색상은 고정이고 채도만 변하므로 그라데이션 한 번으로 끝난다.
    가로 픽셀마다 세로 그라데이션을 그리는 편이 세로줄마다 가로로 그리는 것보다
    호출 수가 적다(폭 176 < 높이 190). }
  var LHLS: TSCHLS;
  LHLS.Lum := SC_HLS_MAX div 2;

  for var X := 0 to ClientWidth - 1 do
  begin
    LHLS.Hue := Round(X / Max(1, ClientWidth - 1) * SC_HLS_HUE_MAX);

    LHLS.Sat := SC_HLS_MAX;
    var LTop := SCHLSToColor(LHLS);
    LHLS.Sat := 0;
    var LBottom := SCHLSToColor(LHLS);

    D2D.FillRectGradient(RectF(X, 0, X + 1, ClientHeight),
      TSCColor.FromColor(LTop), TSCColor.FromColor(LBottom), True);
  end;

  { 십자선 — 밝은 데서도 어두운 데서도 보이게 흰 원 + 검은 테두리 }
  var LP := MarkerPos;
  var LR := MulDiv(CMarkerR, FCurrentPPI, 96);

  D2D.DrawEllipse(Rect(LP.X - LR, LP.Y - LR, LP.X + LR, LP.Y + LR), clBlack, 1.0, 3.0);
  D2D.DrawEllipse(Rect(LP.X - LR, LP.Y - LR, LP.X + LR, LP.Y + LR), clWhite, 1.0, 1.5);

  if Focused then
  begin
    D2D.DrawFocusRect(ClientRect, Theme('accent'), 0.9);
  end;
end;

function TSCHueSatField.UIARole: TSCUIARole;
begin
  Result := urSlider;
end;

function TSCHueSatField.UIAName: string;
begin
  Result := SRes(@SColorPickerUIAHueSaturationName);
end;

function TSCHueSatField.UIAValue: string;
begin
  Result := SRes(@SColorPickerUIAHueSaturationValueFormat, [FHue, FSat]);
end;

function TSCHueSatField.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCHueSatField.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCHueSatField.UIAInvoke;
begin
end;

function TSCHueSatField.UIAToggleState: TSCUIAToggle;
begin
  Result := utIndeterminate;
end;

procedure TSCHueSatField.UIAToggle;
begin
end;

function TSCHueSatField.UIAReadOnly: Boolean;
begin
  Result := False;
end;

procedure TSCHueSatField.UIASetValue(const AValue: string);
begin
end;

function TSCHueSatField.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCHueSatField.UIAElementInvoke(const AId: Integer);
begin
end;

procedure TSCHueSatField.UIAElementSelect(const AId: Integer);
begin
end;

procedure TSCHueSatField.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
end;

function TSCHueSatField.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCHueSatField.UIASelectSelf;
begin
end;

procedure TSCHueSatField.UIAElementToggle(const AId: Integer);
begin
end;

function TSCHueSatField.UIARange: TSCUIARange;
begin
  { 2차원이라 하나로는 다 담기지 않는다 — 색상을 값으로 알린다(채도는 UIAValue 에). }
  Result.Value := FHue;
  Result.Min := 0;
  Result.Max := SC_HLS_HUE_MAX;
  Result.SmallChange := 3;
  Result.LargeChange := 30;
  Result.ReadOnly := False;
end;

procedure TSCHueSatField.UIARangeSetValue(const AValue: Double);
begin
  SetHueSat(Round(AValue), FSat);
end;

function TSCHueSatField.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCHueSatField.UIAExpandSelf(const AExpand: Boolean);
begin
end;

{$ENDREGION}

{$REGION 'TSCLuminanceBar'}

constructor TSCLuminanceBar.Create(AOwner: TComponent);
begin
  inherited;

  FHue := 0;
  FSat := SC_HLS_MAX;
  FLum := SC_HLS_MAX div 2;
  TabStop := True;
  Width := 32;
  Height := 190;
end;

procedure TSCLuminanceBar.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_TABSTOP;
end;

function TSCLuminanceBar.BarRect: TRect;
begin
  Result := Rect(0, 0,
    ClientWidth - MulDiv(CArrowW + CBarGap, FCurrentPPI, 96), ClientHeight);
end;

procedure TSCLuminanceBar.PickAt(AY: Integer);
begin
  var LH := Max(1, ClientHeight - 1);
  SetLum(Round((1 - EnsureRange(AY, 0, LH) / LH) * SC_HLS_MAX));
end;

procedure TSCLuminanceBar.SetHue(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, SC_HLS_HUE_MAX);
  if FHue <> AValue then
  begin
    FHue := AValue;
    Invalidate;
  end;
end;

procedure TSCLuminanceBar.SetSat(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, SC_HLS_MAX);
  if FSat <> AValue then
  begin
    FSat := AValue;
    Invalidate;
  end;
end;

procedure TSCLuminanceBar.SetLum(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 0, SC_HLS_MAX);
  if FLum = AValue then
  begin
    Exit;
  end;

  FLum := AValue;
  Invalidate;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TSCLuminanceBar.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;

  var LStep := 4;
  if ssCtrl in Shift then
  begin
    LStep := 40;
  end;

  case Key of
    VK_UP:    SetLum(FLum + LStep);
    VK_DOWN:  SetLum(FLum - LStep);
    VK_PRIOR: SetLum(FLum + LStep * 4);
    VK_NEXT:  SetLum(FLum - LStep * 4);
    VK_HOME:  SetLum(SC_HLS_MAX);
    VK_END:   SetLum(0);
  else
    Exit;
  end;

  Key := 0;
end;

procedure TSCLuminanceBar.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if CanFocus and not Focused then
  begin
    SetFocus;
  end;

  FTracking := True;
  MouseCapture := True;
  PickAt(AY);
end;

procedure TSCLuminanceBar.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if FTracking then
  begin
    PickAt(AY);
  end;
end;

procedure TSCLuminanceBar.CancelPointerTracking;
begin
  inherited;

  { 주의: 끌거나 누른 채 캡처를 잃으면(Alt+Tab, 처리기가 띄운 대화상자) 버튼 떼기가 오지 않는다. 그대로 두면 버튼 없이 마우스만 움직여도 밝기가 커서를 따라 바뀐다 — 상태를 내린다. }
  FTracking := False;
end;

procedure TSCLuminanceBar.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if FTracking then
  begin
    FTracking := False;
    MouseCapture := False;
  end;
end;

procedure TSCLuminanceBar.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  D2D.Clear(Theme('bg'));

  { 그라데이션 — 위 흰색, 가운데 현재 색상, 아래 검정. 두 구간으로 나눠 그린다. }
  var LBar := BarRect;
  var LMid := LBar.Top + LBar.Height div 2;

  var LHLS: TSCHLS;
  LHLS.Hue := FHue;
  LHLS.Sat := FSat;
  LHLS.Lum := SC_HLS_MAX div 2;
  var LPure := SCHLSToColor(LHLS);

  D2D.FillRectGradient(RectF(LBar.Left, LBar.Top, LBar.Right, LMid),
    TSCColor.FromColor(clWhite), TSCColor.FromColor(LPure), True);
  D2D.FillRectGradient(RectF(LBar.Left, LMid, LBar.Right, LBar.Bottom),
    TSCColor.FromColor(LPure), TSCColor.FromColor(clBlack), True);
  D2D.DrawRect(LBar, Theme('border'), 1.0, 1.0);

  { 화살표 — 오른쪽에서 현재 명도를 가리킨다 }
  var LY := LBar.Top + Round((1 - FLum / SC_HLS_MAX) * (LBar.Height - 1));
  var LAW := MulDiv(CArrowW, FCurrentPPI, 96);
  var LAH := MulDiv(CArrowH, FCurrentPPI, 96);
  var LX := LBar.Right + MulDiv(CBarGap, FCurrentPPI, 96);

  { 마커는 공용 렌더러가 그린다 — 값을 가리키는 표시는 컨트롤마다 달라 보이면 안 된다. }
  TSCGlyphs.DrawMarker(D2D,
    Rect(LX, LY - LAH div 2, LX + LAW, LY + LAH div 2), 0, Theme('text'));

  if Focused then
  begin
    D2D.DrawFocusRect(ClientRect, Theme('accent'), 0.9);
  end;
end;

function TSCLuminanceBar.UIARole: TSCUIARole;
begin
  Result := urSlider;
end;

function TSCLuminanceBar.UIAName: string;
begin
  Result := SRes(@SColorPickerUIABrightnessName);
end;

function TSCLuminanceBar.UIAValue: string;
begin
  Result := IntToStr(FLum);
end;

function TSCLuminanceBar.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCLuminanceBar.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCLuminanceBar.UIAInvoke;
begin
end;

function TSCLuminanceBar.UIAToggleState: TSCUIAToggle;
begin
  Result := utIndeterminate;
end;

procedure TSCLuminanceBar.UIAToggle;
begin
end;

function TSCLuminanceBar.UIAReadOnly: Boolean;
begin
  Result := False;
end;

procedure TSCLuminanceBar.UIASetValue(const AValue: string);
begin
end;

function TSCLuminanceBar.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCLuminanceBar.UIAElementInvoke(const AId: Integer);
begin
end;

procedure TSCLuminanceBar.UIAElementSelect(const AId: Integer);
begin
end;

procedure TSCLuminanceBar.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
end;

function TSCLuminanceBar.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCLuminanceBar.UIASelectSelf;
begin
end;

procedure TSCLuminanceBar.UIAElementToggle(const AId: Integer);
begin
end;

function TSCLuminanceBar.UIARange: TSCUIARange;
begin
  Result.Value := FLum;
  Result.Min := 0;
  Result.Max := SC_HLS_MAX;
  Result.SmallChange := 4;
  Result.LargeChange := 16;
  Result.ReadOnly := False;
end;

procedure TSCLuminanceBar.UIARangeSetValue(const AValue: Double);
begin
  SetLum(Round(AValue));
end;

function TSCLuminanceBar.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCLuminanceBar.UIAExpandSelf(const AExpand: Boolean);
begin
end;

{$ENDREGION}

{$REGION 'TSCSwatchGrid'}

constructor TSCSwatchGrid.Create(AOwner: TComponent);
begin
  inherited;

  FCols := 8;
  FRows := 6;
  FIndex := -1;
  FHoverIndex := -1;
  TabStop := True;

  var LSize := PreferredSize;
  Width := LSize.cx;
  Height := LSize.cy;
end;

procedure TSCSwatchGrid.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_TABSTOP;
end;

function TSCSwatchGrid.PreferredSize: TSize;
begin
  var LW := MulDiv(CSwatchW, FCurrentPPI, 96);
  var LH := MulDiv(CSwatchH, FCurrentPPI, 96);
  var LGap := MulDiv(CSwatchGap, FCurrentPPI, 96);
  var LRing := MulDiv(CSwatchRing, FCurrentPPI, 96);

  Result.cx := FCols * LW + (FCols - 1) * LGap + LRing * 2;
  Result.cy := FRows * LH + (FRows - 1) * LGap + LRing * 2;
end;

procedure TSCSwatchGrid.PadColors;
begin
  { 주의: 모자란 칸은 빈 칸(clNone)으로 채운다 — SetLength 의 0 은 clBlack 이라, 색을 10개만 준 격자의 나머지가 검은 견본으로
    그려지고 고를 수도 있었다(SelectColor(clBlack) 이 그 가짜 칸을 골랐다). }
  var LOld := Length(FColors);
  if LOld < FCols * FRows then
  begin
    SetLength(FColors, FCols * FRows);
    for var I := LOld to High(FColors) do
    begin
      FColors[I] := clNone;
    end;
  end;
end;

procedure TSCSwatchGrid.SetGrid(ACols, ARows: Integer);
begin
  FCols := Max(1, ACols);
  FRows := Max(1, ARows);

  PadColors;

  var LSize := PreferredSize;
  SetBounds(Left, Top, LSize.cx, LSize.cy);
  Invalidate;
end;

function TSCSwatchGrid.CellRect(AIndex: Integer): TRect;
begin
  var LW := MulDiv(CSwatchW, FCurrentPPI, 96);
  var LH := MulDiv(CSwatchH, FCurrentPPI, 96);
  var LGap := MulDiv(CSwatchGap, FCurrentPPI, 96);

  { 선택 테두리가 나갈 자리를 가장자리에 남긴다(CSwatchRing 설명 참고).
    주의: 맞히기(<see cref="IndexAt"/>)도 이 함수를 쓰므로 여백을 여기 한 곳에서만 더한다. }
  var LRing := MulDiv(CSwatchRing, FCurrentPPI, 96);

  var LCol := AIndex mod FCols;
  var LRow := AIndex div FCols;

  Result := Rect(
    LRing + LCol * (LW + LGap),
    LRing + LRow * (LH + LGap),
    LRing + LCol * (LW + LGap) + LW,
    LRing + LRow * (LH + LGap) + LH);
end;

function TSCSwatchGrid.IndexAt(AX, AY: Integer): Integer;
begin
  for var I := 0 to FCols * FRows - 1 do
  begin
    if PtInRect(CellRect(I), Point(AX, AY)) then
    begin
      Exit(I);
    end;
  end;

  Result := -1;
end;

procedure TSCSwatchGrid.SetColors(const AValue: TArray<TColor>);
begin
  FColors := AValue;
  PadColors;

  Invalidate;
end;

procedure TSCSwatchGrid.SetIndex(AValue: Integer);
begin
  if AValue < -1 then
  begin
    AValue := -1;
  end;

  if AValue >= FCols * FRows then
  begin
    AValue := FCols * FRows - 1;
  end;

  if FIndex = AValue then
  begin
    Exit;
  end;

  FIndex := AValue;
  Invalidate;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

function TSCSwatchGrid.SelectedColor: TColor;
begin
  if (FIndex >= 0) and (FIndex < Length(FColors)) then
  begin
    Result := FColors[FIndex];
  end
  else
  begin
    Result := clNone;
  end;
end;

function TSCSwatchGrid.SelectColor(AColor: TColor): Boolean;
begin
  for var I := 0 to Length(FColors) - 1 do
  begin
    if ColorToRGB(FColors[I]) = ColorToRGB(AColor) then
    begin
      ItemIndex := I;
      Exit(True);
    end;
  end;

  ItemIndex := -1;
  Result := False;
end;

procedure TSCSwatchGrid.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;

  if FHoverIndex >= 0 then
  begin
    FHoverIndex := -1;
    Invalidate;
  end;
end;

procedure TSCSwatchGrid.DblClick;
begin
  inherited;

  if Assigned(FOnDblClick) then
  begin
    FOnDblClick(Self);
  end;
end;

procedure TSCSwatchGrid.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;

  { 고른 칸이 없으면 첫 칸에서 시작한다 — 0 으로 바꾼 뒤 → 를 더하면 첫 칸을 건너뛴다. }
  var LNew := FIndex;
  if LNew < 0 then
  begin
    if Key in [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN] then
    begin
      Key := 0;
      ItemIndex := 0;

      Exit;
    end;

    LNew := 0;
  end;

  case Key of
    VK_LEFT:  Dec(LNew);
    VK_RIGHT: Inc(LNew);
    VK_UP:    Dec(LNew, FCols);
    VK_DOWN:  Inc(LNew, FCols);
    VK_HOME:  LNew := 0;
    VK_END:   LNew := FCols * FRows - 1;
  else
    Exit;
  end;

  Key := 0;
  ItemIndex := EnsureRange(LNew, 0, FCols * FRows - 1);
end;

procedure TSCSwatchGrid.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if CanFocus and not Focused then
  begin
    SetFocus;
  end;

  var LIndex := IndexAt(AX, AY);
  if LIndex >= 0 then
  begin
    ItemIndex := LIndex;
  end;
end;

procedure TSCSwatchGrid.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  var LIndex := IndexAt(AX, AY);
  if LIndex <> FHoverIndex then
  begin
    FHoverIndex := LIndex;
    Invalidate;
  end;
end;

procedure TSCSwatchGrid.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  D2D.Clear(Theme('bg'));

  for var I := 0 to FCols * FRows - 1 do
  begin
    var LRect := CellRect(I);
    var LColor := clNone;
    if I < Length(FColors) then
    begin
      LColor := FColors[I];
    end;

    if LColor = clNone then
    begin
      { 빈 칸 — 사용자 지정 색이 아직 채워지지 않은 자리 }
      D2D.FillRect(LRect, Theme('control.bg'));
    end
    else
    begin
      D2D.FillRect(LRect, LColor);
    end;

    D2D.DrawRect(LRect, Theme('border'), 1.0, 1.0);

    if I = FIndex then
    begin
      { 선택 — 안팎 두 겹으로 둘러 어떤 색 위에서도 보이게 한다 }
      D2D.DrawRect(LRect, clWhite, 1.0, 1.0);
      var LOuter := LRect;
      InflateRect(LOuter, 2, 2);
      D2D.DrawRect(LOuter, Theme('accent'), 1.0, 2.0);
    end
    else
    if I = FHoverIndex then
    begin
      var LHover := LRect;
      InflateRect(LHover, 1, 1);
      D2D.DrawRect(LHover, Theme('accent'), 0.6, 1.0);
    end;
  end;
end;

function TSCSwatchGrid.UIARole: TSCUIARole;
begin
  Result := urList;
end;

function TSCSwatchGrid.UIAName: string;
begin
  Result := Name;
end;

function TSCSwatchGrid.UIAValue: string;
begin
  var LColor := SelectedColor;
  if LColor = clNone then
  begin
    Exit('');
  end;

  var LRGB := ColorToRGB(LColor);
  Result := Format('#%.2x%.2x%.2x', [GetRValue(LRGB), GetGValue(LRGB), GetBValue(LRGB)]);
end;

function TSCSwatchGrid.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCSwatchGrid.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCSwatchGrid.UIAInvoke;
begin
end;

function TSCSwatchGrid.UIAToggleState: TSCUIAToggle;
begin
  Result := utIndeterminate;
end;

procedure TSCSwatchGrid.UIAToggle;
begin
end;

function TSCSwatchGrid.UIAReadOnly: Boolean;
begin
  Result := False;
end;

procedure TSCSwatchGrid.UIASetValue(const AValue: string);
begin
end;

function TSCSwatchGrid.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCSwatchGrid.UIAElementInvoke(const AId: Integer);
begin
end;

procedure TSCSwatchGrid.UIAElementSelect(const AId: Integer);
begin
end;

procedure TSCSwatchGrid.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
end;

function TSCSwatchGrid.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCSwatchGrid.UIASelectSelf;
begin
end;

procedure TSCSwatchGrid.UIAElementToggle(const AId: Integer);
begin
end;

function TSCSwatchGrid.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCSwatchGrid.UIARangeSetValue(const AValue: Double);
begin
end;

function TSCSwatchGrid.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCSwatchGrid.UIAExpandSelf(const AExpand: Boolean);
begin
end;

{$ENDREGION}

end.
