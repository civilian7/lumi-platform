/// <summary>
///   창에 직접 그리는 D2D 캔버스 — HWND 렌더타깃을 표면으로 삼는다.
/// </summary>
/// <remarks>
///   <para>주의: <b>왜 따로 두나.</b> 기본 캔버스(<c>TSCD2DCanvas</c>)는 DC 렌더타깃이라 그릴 때마다
///   DC 에 붙였다 떼며 <c>BeginDraw</c> ≈1.5ms + <c>EndDraw</c> ≈1ms 를 고정으로 낸다.
///   HWND 렌더타깃은 그 고정비가 거의 없다 — 작은 컨트롤 100개를 한꺼번에 다시 그리는 데
///   255ms 대 73ms.</para>
///
///   <para>주의: <b>받은 DC 에는 그리지 못한다</b> — 표면이 창 자신이다. VCL <c>PaintTo</c>·
///   <c>WM_PRINTCLIENT</c> 로 컨트롤을 비트맵에 떠 내면 빈 그림이 된다. 이미지가 필요하면
///   <c>TSCD2DBitmapCanvas</c> 로 그린다(<c>TSCStockChart.RenderToBitmap</c> 참조).
///   <c>PrintWindow(PW_RENDERFULLCONTENT)</c> 캡처는 정상이다.</para>
/// </remarks>
unit SCD2DHwnd;

interface

{$REGION 'uses'}
uses
  System.Types,
  Winapi.Windows,
  Winapi.D2D1,
  SCDirect2D;
{$ENDREGION}

type
  /// <summary>
  ///   HWND 렌더타깃 위의 <c>TSCD2DCanvas</c>. 그리기 API 는 하나도 재정의하지 않는다 —
  ///   <c>TSCD2DBitmapCanvas</c> 와 같이 표면(<c>CreateTargetResources</c>)만 바꾼다.
  /// </summary>
  /// <remarks>
  ///   사용: <c>BeginDraw</c>(무인자) → 그리기 → <c>EndDraw</c>. 크기는 <c>BeginDraw</c> 가
  ///   창의 클라이언트 크기에 맞춘다. 주의: 창 핸들이 바뀌면(<c>RecreateWnd</c>) 이 캔버스를 버려야
  ///   한다 — 옛 핸들에 묶여 있다.
  /// </remarks>
  TSCD2DHwndCanvas = class(TSCD2DCanvas)
  private
    FHwndTarget: ID2D1HwndRenderTarget;
    { 표면의 지금 크기 — 주의: COM 의 GetPixelSize 는 구조체 반환이라 Win64 호출 규약이 어긋날 수 있어 직접 들고 있다. }
    FPixelSize: TD2D1SizeU;
    FWnd: HWND;
    /// <summary>창의 클라이언트 크기(디바이스 픽셀). 최소 1×1.</summary>
    function  ClientPixelSize: TD2D1SizeU;
  protected
    /// <summary>DC 렌더타깃 대신 이 창의 HWND 렌더타깃을 만들어 연결한다.</summary>
    procedure CreateTargetResources; override;
  public
    /// <summary>창 하나에 묶인 캔버스를 만듭니다.</summary>
    /// <param name="AWnd">그릴 창. 유효해야 합니다.</param>
    constructor Create(AWnd: HWND); reintroduce;

    /// <summary>프레임을 엽니다 — 표면이 창의 현재 크기와 다르면 먼저 맞춥니다(DC 바인딩 없음).</summary>
    function  BeginDraw: Boolean; overload; override;
    /// <summary>DC 를 받는 판 — 그 DC 가 이 창의 것이면 창 렌더타깃으로 그린다.</summary>
    /// <remarks>
    ///   주의: <c>BeginD2DPaint</c> 를 거치지 않고 <c>D2D.BeginDraw(Canvas.Handle, ClientRect)</c> 를 직접
    ///   부르는 컨트롤(그리드·내비·트리)이 있다 — 그 DC 는 자기 창의 것이므로 그대로 창에 그리면 된다.
    ///   다른 표면(비트맵 DC 등)에는 그릴 수 없어 False 를 돌려준다 — 그런 경로는
    ///   <c>TSCD2DBitmapCanvas</c> 로 그려야 한다.
    /// </remarks>
    function  BeginDraw(ADC: HDC; const ARect: TRect): Boolean; overload; override;

    /// <summary>이 캔버스가 묶인 창.</summary>
    property Wnd: HWND read FWnd;
  end;

resourcestring
  SD2DHwndCreateRenderTargetFailed = 'HWND 렌더타깃 생성 실패 — 이후 그리기는 무시된다';
  SD2DHwndForeignDcIgnored = '창 렌더타깃 캔버스에 다른 표면의 DC 가 왔다 — 그리지 않는다(TSCD2DBitmapCanvas 를 쓸 것)';

implementation

{$REGION 'uses'}
uses
  Winapi.DxgiFormat,
  SCLog,
  SCLang;
{$ENDREGION}

{$REGION 'TSCD2DHwndCanvas'}
constructor TSCD2DHwndCanvas.Create(AWnd: HWND);
begin
  inherited Create;

  FWnd := AWnd;

  { 부모 생성자도 CreateTargetResources 를 부르지만 그때는 FWnd 가 0 이라 그냥 빠져나간다.
    창이 정해진 지금 다시 만든다. }
  RecreateRenderTarget;
end;

function TSCD2DHwndCanvas.ClientPixelSize: TD2D1SizeU;
begin
  var LRect: TRect;
  if (FWnd = 0) or not GetClientRect(FWnd, LRect) then
  begin
    LRect := TRect.Empty;
  end;

  if LRect.Width < 1 then
  begin
    LRect.Width := 1;
  end;

  if LRect.Height < 1 then
  begin
    LRect.Height := 1;
  end;

  Result := D2D1SizeU(LRect.Width, LRect.Height);
end;

procedure TSCD2DHwndCanvas.CreateTargetResources;
begin
  FHwndTarget := nil;
  if (FWnd = 0) or not IsWindow(FWnd) then
  begin
    Exit;
  end;

  { 주의: DPI 96 — 좌표는 DC 캔버스와 같이 디바이스 픽셀이다(배율은 컨트롤이 Sc() 로 이미 입혔다). }
  var LProps := D2D1RenderTargetProperties(D2D1_RENDER_TARGET_TYPE_DEFAULT,
    D2D1PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED), 96, 96);

  var LHwndProps: TD2D1HwndRenderTargetProperties;
  LHwndProps.hwnd := FWnd;
  FPixelSize := ClientPixelSize;
  LHwndProps.pixelSize := FPixelSize;
  { 주의: IMMEDIATELY — 기본값(NONE)은 EndDraw 가 수직 동기를 기다려 12ms 씩 UI 스레드를 멈춘다. }
  LHwndProps.presentOptions := D2D1_PRESENT_OPTIONS_IMMEDIATELY;

  if not Succeeded(D2DFactory.CreateHwndRenderTarget(LProps, LHwndProps, FHwndTarget)) then
  begin
    FHwndTarget := nil;
    TSCLog.Instance.Error(SRes(@SD2DHwndCreateRenderTargetFailed), 'D2D');
    Exit;
  end;

  AttachTarget(FHwndTarget);
end;

function TSCD2DHwndCanvas.BeginDraw: Boolean;
begin
  if CurrentTarget = nil then
  begin
    RecreateRenderTarget;
  end;

  if FHwndTarget <> nil then
  begin
    var LSize := ClientPixelSize;
    if (FPixelSize.width <> LSize.width) or (FPixelSize.height <> LSize.height) then
    begin
      FPixelSize := LSize;

      { 주의: 크기 변경이 실패하면 타깃을 새로 만든다. 실패를 버리면 타깃이 옛 크기로 남아, 창을 키운 만큼이
        그려지지 않거나 늘어나 보인다. }
      if Failed(FHwndTarget.Resize(FPixelSize)) then
      begin
        RecreateRenderTarget;
      end;
    end;
  end;

  Bound := CurrentTarget <> nil;
  Result := inherited BeginDraw;
end;

function TSCD2DHwndCanvas.BeginDraw(ADC: HDC; const ARect: TRect): Boolean;
begin
  if (ADC <> 0) and (WindowFromDC(ADC) <> FWnd) then
  begin
    TSCLog.Instance.Warn(SRes(@SD2DHwndForeignDcIgnored), 'D2D');
    Exit(False);
  end;

  Result := BeginDraw;
end;
{$ENDREGION}

end.
