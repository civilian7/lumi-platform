/// <summary>
///   스피너 컨트롤. 부모 폼 중앙에 투명 배경으로 회전 아크를 표시합니다.
/// </summary>
unit SCSpinner;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Math,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Winapi.Messages,
  Winapi.Windows,
  Winapi.D2D1,
  SCBase,
  SCCanvas,
  SCDirect2D,
  SCTheme,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

type
  /// <summary>스피너 모양. 모두 동일한 회전 위상(FAngle)으로 애니메이션된다.</summary>
  TSpinnerKind = (
    sskArc,
    sskRing,
    sskDots,
    sskBars,
    sskPulse,
    sskArcGrow,
    sskDotsBounce,
    sskDotsFade,
    sskBounce,
    sskClock,
    sskWifi,
    sskRipple
  );

  /// <summary>TSpinnerKind 를 소문자 문자열로 변환한다(데모/진단용).</summary>
  TSpinnerKindHelper = record helper for TSpinnerKind
    /// <summary>사람이 읽을 표시 문자열로 바꿉니다.</summary>
    function ToString: string;
  end;

  /// <summary>
  ///   D2D 스피너. 부모 폼 중앙에 투명 배경으로 표시되며, <see cref="Kind"/> 로 여러 모양을
  ///   지원한다(회전 아크·트랙 링·페이드 점·스포크 막대·확산 펄스).
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSpinner = class(TSCCustomControl, ISCAccessible)
  private
    const TIMER_ID = 1;
    const FRAME_INTERVAL = 16;
    const ARC_SWEEP = 270;
    const DEFAULT_CYCLE_MS = 1400;
    function  IsOpacityStored: Boolean;
    function  IsStrokeWidthStored: Boolean;
  private
    FAngle: Single;
    FCycleMs: Integer;
    FKind: TSpinnerKind;
    FColor: TColor;         // clNone = Theme('accent')
    FOpacity: Single;       // 0.0~1.0
    FStrokeWidth: Single;
    procedure SetStrokeWidth(AValue: Single);

    procedure DrawArcGrow(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
    procedure DrawArcSegment(ACX, ACY, AR, AStartDeg, ASweepDeg: Single; AColor: TColor; AAlpha: Single);
    procedure DrawBars(ACX, ACY, AR: Single; AColor: TColor);
    procedure DrawBounce(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
    procedure DrawClock(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
    procedure DrawDots(ACX, ACY, AR: Single; AColor: TColor);
    procedure DrawDotsRow(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single; ABounce: Boolean);
    procedure DrawPulse(ACX, ACY, AR: Single; AColor: TColor);
    procedure DrawRipple(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
    procedure DrawWifi(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
    procedure SetKind(const AValue: TSpinnerKind);
    procedure SetOpacity(const AValue: Single);
    procedure SetSpinnerColor(const AValue: TColor);
    /// <summary>Visible 상태에 맞춰 프레임 타이머를 켜고 끈다.</summary>
    procedure UpdateFrameTimer;
    procedure CMVisibleChanged(var AMsg: TMessage); message CM_VISIBLECHANGED;
    procedure WMNCHitTest(var AMsg: TWMNCHitTest); message WM_NCHITTEST;
    procedure WMTimer(var AMsg: TWMTimer); message WM_TIMER;
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;

    // ISCAccessible — 미확정(indeterminate) 진행 표시 스피너를 UIA ProgressBar 로 노출(값/패턴 없음).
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
    /// <summary>마우스는 아래 컨트롤로(WM_NCHITTEST 의 HTTRANSPARENT 와 같은 뜻, 창 없는 바닥에서도).</summary>
    function HitTestVisible: Boolean; override;
    constructor Create(AOwner: TComponent); override;

    /// <summary>
    ///   부모 폼 중앙에 스피너를 표시합니다.
    /// </summary>
    /// <param name="AParent">
    ///   스피너를 표시할 부모 컨트롤
    /// </param>
    /// <param name="ASize">
    ///   스피너 크기 (기본 40)
    /// </param>
    class function Show(AParent: TWinControl; ASize: Integer = 40): TSpinner;
  published
    /// <summary>애니메이션 한 주기(360도 회전)에 걸리는 시간(밀리초). 기본 1400.</summary>
    /// <remarks>
    ///   값이 작을수록 빨라진다. 너무 빠르면 조급해 보이고 너무 느리면 멈춘 것처럼 보인다 —
    ///   1000~1800 사이가 무난하다. 0 이하를 넣으면 1 로 취급한다(정지시키려면 Visible 을 끈다).
    /// </remarks>
    property CycleMs: Integer read FCycleMs write FCycleMs default DEFAULT_CYCLE_MS;
    /// <summary>스피너 모양. 기본 sskArc(회전 아크). 변경 시 다시 그린다.</summary>
    property Kind: TSpinnerKind read FKind write SetKind default sskArc;
    /// <summary>
    ///   스피너 색. <c>clNone</c>(기본)이면 <c>Theme('accent')</c> 를 쓴다.
    /// </summary>
    property Color: TColor read FColor write SetSpinnerColor default clNone;
    /// <summary>
    ///   전체 불투명도(0.0=투명 ~ 1.0=불투명, 기본 1.0). 범위를 벗어나면 클램프한다.
    ///   주의: 링/트랙처럼 이미 알파를 쓰는 부분에는 <b>곱해서</b> 적용되므로 상대 농도가 유지된다.
    /// </summary>
    property Opacity: Single read FOpacity write SetOpacity stored IsOpacityStored;
    /// <summary>회전 링의 선 굵기(px).</summary>
    property StrokeWidth: Single read FStrokeWidth write SetStrokeWidth stored IsStrokeWidthStored;
    /// <summary>돌 일이 있을 때만 보이므로 숨김이 기본이다.</summary>
    property Visible default False;
  end;

implementation

uses
  SCStyle;

{$REGION 'TSpinnerKindHelper'}
function TSpinnerKindHelper.ToString: string;
begin
  case Self of
    sskArc:
      Result := 'arc';
    sskRing:
      Result := 'ring';
    sskDots:
      Result := 'dots';
    sskBars:
      Result := 'bars';
    sskPulse:
      Result := 'pulse';
    sskArcGrow:
      Result := 'arcgrow';
    sskDotsBounce:
      Result := 'dotsbounce';
    sskDotsFade:
      Result := 'dotsfade';
    sskBounce:
      Result := 'bounce';
    sskClock:
      Result := 'clock';
    sskWifi:
      Result := 'wifi';
    sskRipple:
      Result := 'ripple';
  else
    Result := 'arc';
  end;
end;
{$ENDREGION}

{$REGION 'TSpinner'}
function TSpinner.IsStrokeWidthStored: Boolean;
begin
  Result := Abs(FStrokeWidth - 3) > 1E-6;
end;

function TSpinner.IsOpacityStored: Boolean;
begin
  Result := Abs(FOpacity - 1) > 1E-6;
end;

procedure TSpinner.SetStrokeWidth(AValue: Single);
begin
  if FStrokeWidth <> AValue then
  begin
    FStrokeWidth := AValue;
    Invalidate;   { 값만 바꾸고 끝내지 않는다 — 코드로 바꿔도 화면이 그대로이던 자리 }
  end;
end;

constructor TSpinner.Create(AOwner: TComponent);
begin
  inherited;
  FAngle := 0;
  FCycleMs := DEFAULT_CYCLE_MS;
  FKind := sskArc;
  FStrokeWidth := 3;
  FColor := clNone;
  FOpacity := 1.0;
  Width := 40;
  Height := 40;
  Visible := False;
end;

procedure TSpinner.SetOpacity(const AValue: Single);
begin
  var LNew := AValue;
  if LNew < 0 then
  begin
    LNew := 0;
  end
  else
  if LNew > 1 then
  begin
    LNew := 1;
  end;

  if not SameValue(FOpacity, LNew) then
  begin
    FOpacity := LNew;
    Invalidate;
  end;
end;

procedure TSpinner.SetSpinnerColor(const AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Invalidate;
  end;
end;

procedure TSpinner.SetKind(const AValue: TSpinnerKind);
begin
  if FKind <> AValue then
  begin
    FKind := AValue;
    Invalidate;
  end;
end;

procedure TSpinner.CMVisibleChanged(var AMsg: TMessage);
begin
  inherited;

  { 주의: 숨은 스피너까지 계속 돌면 안 된다 — 보이지도 않는 것이 매 프레임 Invalidate 해
    부모 영역을 무효화한다(폼에 여러 개 올려 두면 그만큼 배가된다). }
  UpdateFrameTimer;
end;

procedure TSpinner.CreateWnd;
begin
  inherited;
  UpdateFrameTimer;
end;

procedure TSpinner.DestroyWnd;
begin
  KillTimer(Handle, TIMER_ID);
  inherited;
end;

class function TSpinner.Show(AParent: TWinControl; ASize: Integer): TSpinner;
begin
  Result := TSpinner.Create(AParent);
  Result.Parent := AParent;
  Result.Width := ASize;
  Result.Height := ASize;
  Result.Left := (AParent.ClientWidth - ASize) div 2;
  Result.Top := (AParent.ClientHeight - ASize) div 2;
  Result.Visible := True;   // CM_VISIBLECHANGED 가 프레임 타이머를 켠다
  Result.BringToFront;
end;

procedure TSpinner.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  { 상태 산정 — 스피너는 단순 박스(비활성/일반) }
  var LState := ssNormal;
  if not Enabled then
  begin
    LState := ssDisabled;
  end;

  var LStyle := ResolvedStyle(LState);

  { 배경 — 부모 배경색을 그대로 깔아 시각적으로 투명하게 보이도록 한다.
    불투명 GDI DC 에서는 $00000000(투명 검정)이 검은 사각형으로 렌더되므로 진짜 투명은 안 된다.
    주의: 부모가 단색이라는 가정이 깔려 있다 — 그라디언트·이미지 배경 위에서는 이음매가 보인다.
    스타일 background 지정 시 그 색으로 교체(미지정 시 기존 동작 = 회귀 0). }
  var LDefBg := Theme('bg');
  if Parent <> nil then
  begin
    LDefBg := Parent.Brush.Color;
  end;

  var LBgCol: TColor;
  if SCResolveColor(LStyle.Bg, LDefBg, LBgCol) then
  begin
    D2D.Clear(LBgCol);
  end;

  var LCX := Width / 2;
  var LCY := Height / 2;
  var LR := (Min(Width, Height) - FStrokeWidth) / 2 - 1;
  if LR < 1 then
  begin
    LR := 1;
  end;

  { 색·투명도 — 프로퍼티 우선, 미지정이면 테마 accent(B 축 프로퍼티 노출). }
  var LAccent := FColor;
  if LAccent = clNone then
  begin
    LAccent := Theme('accent');
  end;

  var LAlpha := FOpacity;

  case FKind of
    sskArc:
      begin
        DrawArcSegment(LCX, LCY, LR, FAngle, ARC_SWEEP, LAccent, LAlpha);
      end;

    sskRing:
      begin
        // 정지 트랙(흐린 전체 링) 위로 짧은 아크가 돈다
        DrawArcSegment(LCX, LCY, LR, 0, 359.9, LAccent, 0.20 * LAlpha);
        DrawArcSegment(LCX, LCY, LR, FAngle, 100, LAccent, LAlpha);
      end;

    sskDots:
      begin
        DrawDots(LCX, LCY, LR, LAccent);
      end;

    sskBars:
      begin
        DrawBars(LCX, LCY, LR, LAccent);
      end;

    sskPulse:
      begin
        DrawPulse(LCX, LCY, LR, LAccent);
      end;

    sskArcGrow:
      begin
        DrawArcGrow(LCX, LCY, LR, LAccent, LAlpha);
      end;

    sskDotsBounce:
      begin
        DrawDotsRow(LCX, LCY, LR, LAccent, LAlpha, True);
      end;

    sskDotsFade:
      begin
        DrawDotsRow(LCX, LCY, LR, LAccent, LAlpha, False);
      end;

    sskBounce:
      begin
        DrawBounce(LCX, LCY, LR, LAccent, LAlpha);
      end;

    sskClock:
      begin
        DrawClock(LCX, LCY, LR, LAccent, LAlpha);
      end;

    sskWifi:
      begin
        DrawWifi(LCX, LCY, LR, LAccent, LAlpha);
      end;

    sskRipple:
      begin
        DrawRipple(LCX, LCY, LR, LAccent, LAlpha);
      end;
  end;
end;

/// <summary>호의 길이가 늘었다 줄었다 하면서 도는 스피너(머티리얼 계열). 회전과 길이 변화의
///   주기가 달라 같은 그림이 반복되지 않는다.</summary>
procedure TSpinner.DrawArcGrow(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
const
  MIN_SWEEP = 25;
  MAX_SWEEP = 290;
begin
  { 0..1 을 부드럽게 왕복 — 회전(FAngle)의 1.5 배 주기로 길이가 숨쉰다. }
  var LGrow := (1 - Cos(DegToRad(FAngle * 1.5))) / 2;
  var LSweep := MIN_SWEEP + (MAX_SWEEP - MIN_SWEEP) * LGrow;

  { 시작점도 함께 당겨 준다 — 안 그러면 꼬리는 붙박이고 머리만 늘어나 어색하다. }
  var LStart := FAngle * 2 - LSweep / 2;

  DrawArcSegment(ACX, ACY, AR, LStart, LSweep, AColor, AAlpha);
end;

/// <summary>중심(ACX,ACY)·반지름 AR 의 원 위에 AStartDeg 부터 ASweepDeg 만큼의 호를 그린다.
///   FStrokeWidth 두께, AColor·AAlpha 로 스트로크한다. sskArc/sskRing 이 공유한다.</summary>
procedure TSpinner.DrawArcSegment(ACX, ACY, AR, AStartDeg, ASweepDeg: Single; AColor: TColor; AAlpha: Single);
begin
  { 주의: 원호 생성은 TD2DCanvas.DrawArc 가 단일 출처다 — 여기 있던 path geometry 사본은
    진행바 링이 같은 코드를 또 쓰게 되면서 캔버스로 올렸다. }
  D2D.DrawArc(ACX, ACY, AR, AStartDeg, ASweepDeg, AColor, AAlpha, FStrokeWidth);
end;

/// <summary>공 하나가 위아래로 튀는 스피너. 바닥에 닿을 때 살짝 눌린다(스쿼시).</summary>
procedure TSpinner.DrawBounce(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
begin
  var LBallR := Max(1.5, AR * 0.28);
  var LTravel := AR - LBallR;
  if LTravel < 1 then
  begin
    LTravel := 1;
  end;

  { |sin| 은 바닥에서 꺾이고 꼭대기에서 완만해진다 — 중력에 튀는 느낌이 그대로 나온다. }
  var LPhase := DegToRad(FAngle * 2);
  var LUp := Abs(Sin(LPhase));

  var LCY2 := ACY + LTravel - 2 * LTravel * LUp;

  { 바닥 근처에서만 눌린다 — 가로로 퍼지고 세로로 납작해진다. }
  var LSquash := 1.0;
  if LUp < 0.15 then
  begin
    LSquash := 1.0 - (0.15 - LUp) * 1.6;
  end;

  var LRX := LBallR / LSquash;
  var LRY := LBallR * LSquash;
  D2D.FillEllipse(Rect(Round(ACX - LRX), Round(LCY2 - LRY), Round(ACX + LRX), Round(LCY2 + LRY)),
    AColor, AAlpha);
end;

/// <summary>시계 스피너. 테두리 원 위에서 분침이 빠르게, 시침이 그 1/12 속도로 돈다.</summary>
procedure TSpinner.DrawClock(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);

  procedure LHand(ADeg, ALenRatio, AWidth: Single);
  begin
    var LStroke := SCDashStroke([]);   // 실선 + 둥근 캡
    LStroke.StartCap := csRound;
    LStroke.EndCap := csRound;

    { 12 시 방향이 0 도가 되도록 90 도 빼 준다 — 삼각함수의 0 도는 3 시 방향이다. }
    var LRad := DegToRad(ADeg - 90);
    var LLen := AR * ALenRatio;
    D2D.DrawLineEx(Round(ACX), Round(ACY),
      Round(ACX + LLen * Cos(LRad)), Round(ACY + LLen * Sin(LRad)),
      AColor, LStroke, AAlpha, AWidth);
  end;

begin
  D2D.DrawEllipse(Rect(Round(ACX - AR), Round(ACY - AR), Round(ACX + AR), Round(ACY + AR)),
    AColor, AAlpha, FStrokeWidth);

  LHand(FAngle * 3, 0.62, FStrokeWidth);          // 분침
  LHand(FAngle * 3 / 12, 0.40, FStrokeWidth * 1.3);   // 시침 — 12 배 느리고 짧고 굵다
end;

/// <summary>원 둘레에 균등 배치한 점들을 그린다. 회전 위상(FAngle)에서 멀어질수록(뒤로 갈수록)
///   투명해져 '혜성 꼬리'처럼 도는 점 스피너.</summary>
procedure TSpinner.DrawDots(ACX, ACY, AR: Single; AColor: TColor);
const
  DOT_COUNT = 8;
begin
  var LDotR := Max(1.0, FStrokeWidth * 1.1);
  var LOrbit := AR - LDotR;
  if LOrbit < 1 then
  begin
    LOrbit := 1;
  end;

  for var I := 0 to DOT_COUNT - 1 do
  begin
    var LDeg := I * (360.0 / DOT_COUNT);
    var LRad := DegToRad(LDeg);
    var LPX := ACX + LOrbit * Cos(LRad);
    var LPY := ACY + LOrbit * Sin(LRad);

    // 회전 head 로부터 얼마나 지났는지(0=head, 1=한 바퀴 뒤) → 뒤로 갈수록 투명
    var LT := Frac(((FAngle - LDeg) / 360.0) + 1.0);
    var LAlpha := 0.20 + 0.80 * (1.0 - LT);
    D2D.FillCircle(Round(LPX), Round(LPY), Round(LDotR), AColor, LAlpha);
  end;
end;

/// <summary>가로로 늘어선 점 3 개를 순차 애니메이션한다 — 흔히 쓰는 "…" 로딩 표시.</summary>
/// <param name="ABounce">True 면 점이 위아래로 튀고, False 면 제자리에서 밝기만 오르내린다.</param>
procedure TSpinner.DrawDotsRow(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single; ABounce: Boolean);
const
  DOT_COUNT = 3;
  PHASE_GAP = 0.7;   // 점 사이 위상차(라디안) — 물결처럼 차례로 움직인다
begin
  var LDotR := Max(1.5, AR * 0.20);
  var LGap := LDotR * 3;

  { 3 개를 가운데 정렬 — 바깥 두 점이 중심에서 LGap 만큼 좌우로 벌어진다. }
  var LStartX := ACX - LGap;

  for var I := 0 to DOT_COUNT - 1 do
  begin
    var LPhase := DegToRad(FAngle * 2) - I * PHASE_GAP;
    var LWave := (1 + Sin(LPhase)) / 2;   // 0..1

    var LX := LStartX + I * LGap;
    var LY := ACY;
    var LDotAlpha := AAlpha;

    if ABounce then
    begin
      LY := ACY - (AR - LDotR) * 0.55 * LWave;
    end
    else
    begin
      LDotAlpha := AAlpha * (0.25 + 0.75 * LWave);
    end;

    D2D.FillCircle(Round(LX), Round(LY), Round(LDotR), AColor, LDotAlpha);
  end;
end;

/// <summary>원 둘레에 방사형 스포크(막대)를 그린다. 점 스피너와 같은 페이드 규칙으로 도는
///   막대 스피너(둥근 캡).</summary>
procedure TSpinner.DrawBars(ACX, ACY, AR: Single; AColor: TColor);
const
  BAR_COUNT = 12;
begin
  var LStroke := SCDashStroke([]);   // 실선 + 둥근 캡
  LStroke.StartCap := csRound;
  LStroke.EndCap := csRound;

  var LInner := AR * 0.55;
  for var I := 0 to BAR_COUNT - 1 do
  begin
    var LDeg := I * (360.0 / BAR_COUNT);
    var LRad := DegToRad(LDeg);
    var LX1 := ACX + LInner * Cos(LRad);
    var LY1 := ACY + LInner * Sin(LRad);
    var LX2 := ACX + AR * Cos(LRad);
    var LY2 := ACY + AR * Sin(LRad);

    var LT := Frac(((FAngle - LDeg) / 360.0) + 1.0);
    var LAlpha := 0.15 + 0.85 * (1.0 - LT);
    D2D.DrawLineEx(Round(LX1), Round(LY1), Round(LX2), Round(LY2), AColor, LStroke, LAlpha, FStrokeWidth);
  end;
end;

/// <summary>확산 펄스 스피너. 두 개의 링이 위상 반 바퀴 차이로 중심에서 바깥으로 커지며
///   투명해진다(끊김 없이 이어지는 물결).</summary>
procedure TSpinner.DrawPulse(ACX, ACY, AR: Single; AColor: TColor);

  procedure LRing(APhase: Single);
  begin
    var LP := Frac(APhase);
    var LRingR := AR * LP;
    if LRingR < 1 then
    begin
      Exit;
    end;

    var LAlpha := 1.0 - LP;   // 커질수록 사라짐
    var LRect := Rect(Round(ACX - LRingR), Round(ACY - LRingR), Round(ACX + LRingR), Round(ACY + LRingR));
    D2D.DrawEllipse(LRect, AColor, LAlpha, FStrokeWidth);
  end;

begin
  var LBase := FAngle / 360.0;
  LRing(LBase);
  LRing(LBase + 0.5);
end;

/// <summary>중심에서 채워진 원이 퍼져 나가며 옅어지는 스피너(물결). 두 겹이 반 주기 차이로
///   이어져 끊기지 않는다. <see cref="DrawPulse"/> 가 테두리 링인 것과 달리 여기는 <b>채운</b> 원이다.</summary>
procedure TSpinner.DrawRipple(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);

  procedure LWave(APhase: Single);
  begin
    var LP := Frac(APhase);
    var LWaveR := AR * LP;
    if LWaveR < 1 then
    begin
      Exit;
    end;

    D2D.FillCircle(Round(ACX), Round(ACY), Round(LWaveR), AColor, AAlpha * (1.0 - LP));
  end;

begin
  var LBase := FAngle / 360.0;
  LWave(LBase);
  LWave(LBase + 0.5);
end;

/// <summary>와이파이 신호 스피너. 아래 점에서 시작해 호가 바깥으로 차례차례 켜진다.</summary>
procedure TSpinner.DrawWifi(ACX, ACY, AR: Single; AColor: TColor; AAlpha: Single);
const
  ARC_COUNT = 3;
  STEP_COUNT = ARC_COUNT + 1;   // 점 + 호 3 개
begin
  { 아래쪽을 기준점으로 잡는다 — 위로 퍼지는 부채꼴이라 원 중심보다 아래에서 그려야 균형이 맞다. }
  var LBaseY := ACY + AR * 0.55;
  var LDotR := Max(1.5, AR * 0.13);

  { 한 주기를 STEP_COUNT 칸으로 나눠 순서대로 켠다. }
  var LCycle := Frac(FAngle / 360.0) * STEP_COUNT;

  for var I := 0 to STEP_COUNT - 1 do
  begin
    { 자기 차례에 가장 밝고 멀어질수록 어둡다. 마지막에서 처음으로 돌아가는 이음매를
      부드럽게 하려고 거리를 원형으로 잰다. }
    var LDist := Abs(LCycle - I);
    if LDist > STEP_COUNT / 2 then
    begin
      LDist := STEP_COUNT - LDist;
    end;

    var LStepAlpha := AAlpha * (0.15 + 0.85 * Max(0.0, 1.0 - LDist));

    if I = 0 then
    begin
      D2D.FillCircle(Round(ACX), Round(LBaseY), Round(LDotR), AColor, LStepAlpha);
    end
    else
    begin
      { 위쪽으로 벌어진 부채꼴 — 225 도에서 시작해 90 도만큼(=위쪽 반원의 절반) 쓸어 올린다. }
      var LArcR := AR * (0.32 + 0.30 * (I - 1));
      D2D.DrawArc(ACX, LBaseY, LArcR, 225, 90, AColor, LStepAlpha, FStrokeWidth);
    end;
  end;
end;

procedure TSpinner.UpdateFrameTimer;
begin
  if not HandleAllocated then
  begin
    Exit;   // 핸들이 생기면 CreateWnd 가 다시 부른다
  end;

  if Visible then
  begin
    SetTimer(Handle, TIMER_ID, FRAME_INTERVAL, nil);
  end
  else
  begin
    KillTimer(Handle, TIMER_ID);
  end;
end;

function TSpinner.HitTestVisible: Boolean;
begin
  Result := False;
end;

procedure TSpinner.WMNCHitTest(var AMsg: TWMNCHitTest);
begin
  { 마우스는 그대로 통과시킨다 — 스피너는 진행 표시일 뿐 조작 대상이 아니라서
    아래 컨트롤이 계속 마우스를 받아야 한다.
    주의: WS_EX_TRANSPARENT 를 쓰지 않는다 — 그 스타일은 <b>그리기</b>까지
      뒤로 미뤄 스피너가 무효화될 때마다 부모와 아래 형제가 통째로 다시 그려진다
      (16ms 마다 반복돼 심하게 깜빡인다). 히트테스트만 필요하므로 여기서 따로 준다. }
  AMsg.Result := HTTRANSPARENT;
end;

procedure TSpinner.WMTimer(var AMsg: TWMTimer);
begin
  if AMsg.TimerID = TIMER_ID then
  begin
    { 한 주기(CycleMs) 동안 360 도를 돌도록 프레임당 각도를 구한다 — 속도를 프레임 수가
      아니라 시간으로 두면, 종류마다 다른 배수를 써도 체감 속도가 함께 움직인다. }
    FAngle := FAngle + 360.0 * FRAME_INTERVAL / Max(1, FCycleMs);
    while FAngle >= 360.0 do
    begin
      FAngle := FAngle - 360.0;
    end;

    Invalidate;
  end;
end;

function TSpinner.UIARole: TSCUIARole;
begin
  // 미확정 진행 표시 → ProgressBar(값 없음, indeterminate).
  Result := urProgressBar;
end;

function TSpinner.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSpinner.UIAValue: string;
begin
  Result := '';
end;

function TSpinner.UIAPatterns: TSCUIAPatterns;
begin
  // 미확정 스피너 — RangeValue 등 값 패턴 없음.
  Result := [];
end;

function TSpinner.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSpinner.UIAInvoke;
begin
  // Invoke 패턴 미지원 — 무동작.
end;

function TSpinner.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSpinner.UIAToggle;
begin
  // Toggle 패턴 미지원 — 무동작.
end;

function TSpinner.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSpinner.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원 — 무동작.
end;

function TSpinner.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSpinner.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSpinner.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSpinner.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 확장/축소 개념 없음(no-op).
end;

function TSpinner.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSpinner.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSpinner.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSpinner.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSpinner.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSpinner.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSpinner.UIAExpandSelf(const AExpand: Boolean);
begin
  // ExpandCollapse 패턴 미지원 — 무동작.
end;

{$ENDREGION}

end.
