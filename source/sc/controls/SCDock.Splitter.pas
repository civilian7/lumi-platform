unit SCDock.Splitter;

{
  SC 도킹 컴포넌트 — 도크 존 사이 분할 손잡이.

  [왜 TSCSplitter 를 쓰지 않는가]
  `TSCSplitter` 의 드래그는 **Align 기반**이다 — `Align in [alLeft, alRight]` 로 드래그 축을
  정하고 `LinkedControl.Width/Height` 를 직접 바꾼다. 즉 VCL 정렬로 배치되는 레이아웃 전용이다.
  반면 도크 매니저는 **레이아웃 트리(SCDock.Layout)를 단일 권위**로 삼아 모든 존을 절대 좌표로
  배치한다(그래야 T1 에서 단위테스트한 배분·히트테스트 계산이 화면과 어긋나지 않는다).
  둘을 섞으면 트리와 VCL 정렬이라는 두 권위가 생겨 동기화 버그가 난다.

  그래서 이 컨트롤은 스스로 크기를 바꾸지 않고 **드래그 변위(px)만 매니저에 통지**한다.
  매니저가 그 변위를 트리의 크기 지정에 반영하고 재배치한다. 축은 Align 이 아니라
  <see cref="Orientation"/> 로 명시한다.

  표준 VCL 이 아닌 SC* 계열 컨트롤이라는 점은 그대로다(TSCCustomControl 파생, D2D 렌더·테마 토큰).

  설계: LumiReport/docs/design/25-sc-docking-component.md §3
}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Forms,
  SCBase,
  SCDirect2D,
  SCTheme,
  SCResizeGrip,
  SCDock.Types;
{$ENDREGION}

type
  TSCDockSplitter = class;

  /// <summary>드래그 변위 통지. ADelta 는 분할 축 방향의 픽셀 변위(누적 아님, 이전 통지 이후 증분).</summary>
  TSCDockSplitDragEvent = procedure(ASender: TSCDockSplitter; ADelta: Integer) of object;

  /// <summary>스플리터 드래그 중 재배치 방식.</summary>
  TSCDockResizeStyle = (
    /// <summary>드래그하는 동안 즉시 재배치한다(기존 동작). 반응은 즉각적이지만
    ///   패널이 많으면 매 픽셀마다 전체 레이아웃이 다시 그려져 깜빡인다.</summary>
    drsLive,
    /// <summary>드래그 중에는 위치 표시 바만 움직이고, 버튼을 뗄 때 <b>한 번만</b> 재배치한다.</summary>
    drsDeferred
  );

  /// <summary>
  ///   도크 존 사이의 분할 손잡이. 스스로 리사이즈하지 않고 드래그 변위만 통지한다.
  /// </summary>
  TSCDockSplitter = class(TSCCustomControl)
  strict private
    class var FDefaultResizeStyle: TSCDockResizeStyle;
  private
    FDragging: Boolean;
    FEdgeHit: TSCEdgeHit;
    FEdgeHot: Boolean;
    FEdgeLine: TSCEdgeLine;
    FHover: Boolean;
    FLastPos: Integer;
    FOrientation: TSCDockOrientation;
    FPendingDelta: Integer;
    FResizeStyle: TSCDockResizeStyle;
    FOnSplitDrag: TSCDockSplitDragEvent;
    procedure SetOrientation(AValue: TSCDockOrientation);
    /// <summary>잡을 수 있는 동안(호버·끌기) 경계 자리에 회색 선을 띄우고, 아니면 거둔다.</summary>
    procedure UpdateEdgeLine;
    /// <summary>끌기를 시작한다 — 몸통을 눌렀을 때와 넓힌 범위(<c>TSCEdgeHit</c>)를 눌렀을 때 공통.</summary>
    procedure StartDrag;
    class function  GetDefaultResizeStyle: TSCDockResizeStyle; static;
    class procedure SetDefaultResizeStyle(AValue: TSCDockResizeStyle); static;
    /// <summary>현재 축의 마우스 스크린 좌표.</summary>
    function  AxisPos: Integer;
  protected
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure CMMouseEnter(var AMessage: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    /// <summary>끄는 중 캡처를 빼앗기면(다른 창이 잡음·판이 감춰짐) 끌기를 접고 위치 표시 바를 거둔다.</summary>
    procedure CancelPointerTracking; override;
    /// <summary>감춰지면 호버 강조를 푼다 — 감춰진 채로는 마우스 이탈 통지가 오지 않는다.</summary>
    procedure CMVisibleChanged(var AMessage: TMessage); message CM_VISIBLECHANGED;
    /// <summary>드래그 변위 통지.</summary>
    procedure DoSplitDrag(ADelta: Integer); virtual;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>분할 축. doHorizontal = 좌우 이웃을 나누는 세로 손잡이(가로 드래그).</summary>
    property Orientation: TSCDockOrientation read FOrientation write SetOrientation;

    /// <summary>
    ///   드래그 중 재배치 방식. 기본값은 <see cref="DefaultResizeStyle"/> 를 따른다.
    /// </summary>
    property ResizeStyle: TSCDockResizeStyle read FResizeStyle write FResizeStyle;

    /// <summary>
    ///   새로 만들어지는 스플리터의 기본 재배치 방식. 매니저가 자동 생성하는 스플리터까지
    ///   한 번에 바꾸려면 이 값을 쓴다. 기본 <c>drsLive</c>(기존 동작 유지).
    /// </summary>
    class property DefaultResizeStyle: TSCDockResizeStyle
      read GetDefaultResizeStyle write SetDefaultResizeStyle;

    /// <summary>드래그 중 축 방향 변위를 통지한다(증분 px).</summary>
    property OnSplitDrag: TSCDockSplitDragEvent read FOnSplitDrag write FOnSplitDrag;
  end;

const
  /// <summary>
  ///   분할 손잡이의 <b>보이는</b> 두께(96DPI 논리값) — 선 하나다. 잡는 범위는
  ///   <see cref="SC_DOCK_SPLITTER_HIT"/> 가 양옆으로 넓힌다.
  /// </summary>
  /// <remarks>
  ///   주의: 바탕색 띠 가운데 1px 선(예: 5px)으로 두면 판 사이가 비어 <b>넓어 보인다</b>.
  /// </remarks>
  SC_DOCK_SPLITTER_SIZE = 1;
  /// <summary>보이는 선 밖으로 더 잡히는 폭(양쪽 각각, 96DPI 논리값).</summary>
  SC_DOCK_SPLITTER_HIT = 3;

implementation

{$REGION 'uses'}
uses
  SCStyle;
{$ENDREGION}

{$REGION 'TSCDockSplitter'}

constructor TSCDockSplitter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csCaptureMouse, csOpaque];
  FOrientation := doHorizontal;
  FResizeStyle := FDefaultResizeStyle;
  Cursor := crSizeWE;
  Width := SC_DOCK_SPLITTER_SIZE;
  Height := SC_DOCK_SPLITTER_SIZE;

  // 선 하나짜리라 몸통만으로는 잡기 어렵다 — 이웃 위 양옆까지 마우스 훅으로 넓힌다(TSCSplitter 와 같다).
  FEdgeHit := TSCEdgeHit.Create(Self,
    function: Boolean
    begin
      Result := FOrientation = doHorizontal;
    end,
    function: Integer
    begin
      Result := Sc(SC_DOCK_SPLITTER_HIT);
    end,
    function: Boolean
    begin
      Result := FDragging;
    end,
    procedure(APt: TPoint)
    begin
      StartDrag;
    end,
    procedure(AHot: Boolean)
    begin
      FEdgeHot := AHot;
      UpdateEdgeLine;
    end);
end;

destructor TSCDockSplitter.Destroy;
begin
  // 주의: 훅이 파괴 중인 스플리터를 부르지 않게 먼저 내린다.
  FreeAndNil(FEdgeHit);
  inherited;
end;

procedure TSCDockSplitter.SetOrientation(AValue: TSCDockOrientation);
begin
  if FOrientation = AValue then
  begin
    Exit;
  end;

  FOrientation := AValue;
  // 축에 맞는 리사이즈 커서 — 가로 분할(좌우 이웃)은 좌우 화살표.
  if FOrientation = doHorizontal then
  begin
    Cursor := crSizeWE;
  end
  else
  begin
    Cursor := crSizeNS;
  end;

  Invalidate;
end;

function TSCDockSplitter.AxisPos: Integer;
begin
  // 스크린 좌표를 쓴다 — 드래그 중 이 컨트롤 자신이 재배치되어도 기준이 흔들리지 않는다.
  if FOrientation = doHorizontal then
  begin
    Result := Mouse.CursorPos.X;
  end
  else
  begin
    Result := Mouse.CursorPos.Y;
  end;
end;

class function TSCDockSplitter.GetDefaultResizeStyle: TSCDockResizeStyle;
begin
  Result := FDefaultResizeStyle;
end;

class procedure TSCDockSplitter.SetDefaultResizeStyle(AValue: TSCDockResizeStyle);
begin
  FDefaultResizeStyle := AValue;
end;

procedure TSCDockSplitter.UpdateEdgeLine;
begin
  // 주의: 지연 모드의 「놓일 자리」도 이 선 하나가 맡는다 — 강조색 바를 따로 띄우면 선이 둘 선다.
  if Visible and Assigned(Parent) and (FDragging or FHover or FEdgeHot) then
  begin
    if not Assigned(FEdgeLine) then
    begin
      FEdgeLine := TSCEdgeLine.Create(Self);
    end;

    FEdgeLine.ShowOver(Self, FOrientation = doHorizontal, FPendingDelta);
  end
  else
  if Assigned(FEdgeLine) then
  begin
    FEdgeLine.Visible := False;
  end;
end;

procedure TSCDockSplitter.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  // 겹쳐 띄운 선은 부모가 먼저 해제하며 거둘 수 있다.
  if (AOperation = opRemove) and (AComponent = FEdgeLine) then
  begin
    FEdgeLine := nil;
  end;
end;

procedure TSCDockSplitter.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if AButton <> mbLeft then
  begin
    Exit;
  end;

  StartDrag;
end;

procedure TSCDockSplitter.StartDrag;
begin
  FDragging := True;
  FLastPos := AxisPos;
  FPendingDelta := 0;

  // 넓힌 범위에서 눌렀으면 마우스는 이웃 위에 있다 — 캡처를 잡아야 이동·뗌이 이리로 온다.
  MouseCapture := True;

  UpdateEdgeLine;
end;

procedure TSCDockSplitter.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if not FDragging then
  begin
    Exit;
  end;

  var LPos := AxisPos;
  var LDelta := LPos - FLastPos;
  if LDelta = 0 then
  begin
    Exit;
  end;

  // 증분만 통지하고 기준을 갱신한다 — 매니저가 재배치해도 누적 오차가 생기지 않는다.
  FLastPos := LPos;

  if FResizeStyle = drsDeferred then
  begin
    { 지연 모드 — 재배치는 미루고 표시 바만 옮긴다. 변위는 놓았을 때 한 번에 통지한다. }
    Inc(FPendingDelta, LDelta);
    UpdateEdgeLine;

    Exit;
  end;

  DoSplitDrag(LDelta);

  // 매니저가 이 선을 새 자리로 옮긴 뒤다 — 회색 선도 따라간다.
  UpdateEdgeLine;
end;

procedure TSCDockSplitter.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if AButton = mbLeft then
  begin
    FDragging := False;

    if FResizeStyle = drsDeferred then
    begin
      { 드래그 내내 미뤄 둔 변위를 여기서 한 번만 통지한다 — 재배치도 한 번뿐이라 깜빡이지 않는다. }
      if FPendingDelta <> 0 then
      begin
        var LDelta := FPendingDelta;
        FPendingDelta := 0;
        DoSplitDrag(LDelta);
      end;
    end;

    UpdateEdgeLine;
  end;
end;

procedure TSCDockSplitter.CancelPointerTracking;
begin
  inherited;

  { 주의: MouseUp 이 오지 않는 경로다 — 그대로 두면 지연 모드의 위치 표시 선이 화면에 남는다
    (감추기/보이기를 되풀이하면 세로선 잔상). 미뤄 둔 변위는 버린다.
    주의: 캡처를 잃은 것은 기반(WMCaptureChanged)이 가려 이리로 보낸다 — 자기 WM_CAPTURECHANGED 를 따로 보면 VCL 이
    캡처를 옮길 때 오는 LParam = 0 통지에도 끌기를 내려, 1px 선 자체를 누르면 끌기가 시작하자마자 꺼졌다. }
  if not FDragging then
  begin
    Exit;
  end;

  FDragging := False;
  FPendingDelta := 0;
  UpdateEdgeLine;
end;

procedure TSCDockSplitter.CMVisibleChanged(var AMessage: TMessage);
begin
  inherited;

  // 호버 선이 감췄다 다시 보일 때까지 남지 않게 한다(CancelPointerTracking 과 같은 신고).
  if not Visible and FHover then
  begin
    FHover := False;
    ChangeVisualState(ssNormal);
  end;

  // 끄는 중 감춰지면 마우스가 이리로 오지 않으므로 여기서 끌기를 접는다.
  if not Visible and FDragging then
  begin
    CancelPointerTracking;
  end;

  UpdateEdgeLine;
end;

procedure TSCDockSplitter.CMMouseEnter(var AMessage: TMessage);
begin
  inherited;
  FHover := True;
  ChangeVisualState(ssHover);
  UpdateEdgeLine;
end;

procedure TSCDockSplitter.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  FHover := False;
  ChangeVisualState(ssNormal);
  UpdateEdgeLine;
end;

procedure TSCDockSplitter.DoSplitDrag(ADelta: Integer);
begin
  if Assigned(FOnSplitDrag) then
  begin
    FOnSplitDrag(Self, ADelta);
  end;
end;

procedure TSCDockSplitter.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  // 주의: 몸통은 호버·끌기에도 그대로다(강조색으로 물들이지 않는다) — 잡을 수 있다는 표시는 겹쳐 띄우는
  //   회색 2px 선(UpdateEdgeLine)이 맡는다.
  var LColor: TColor;
  SCResolveColor(ResolvedStyle(ssNormal).BorderColor, Theme('border'), LColor);

  // 몸통이 곧 선이다 — 통째로 칠한다(가운데 선을 긋는 방식은 두께가 1px 이면 반 픽셀씩 번진다).
  D2D.Clear(LColor);
end;

{$ENDREGION}

end.
