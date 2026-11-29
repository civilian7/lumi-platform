/// <summary>
///   창 없이 렌더하는 D2D 캔버스 — WIC 비트맵을 표면으로 삼는다. PNG 내보내기·골든 이미지
///   비교·썸네일 생성처럼 화면 DC 가 없는 경로에서 쓴다.
/// </summary>
unit SCD2DBitmap;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Winapi.Windows,
  Winapi.ActiveX,
  Winapi.D2D1,
  Winapi.Wincodec,
  SCDirect2D;
{$ENDREGION}

resourcestring
  SBitmapCanvasSizeInvalid = '비트맵 캔버스 크기가 잘못됐습니다 (%d×%d)';
  SWicFactoryCreateFailed = 'WIC 팩토리 생성 실패 — 비트맵 캔버스를 만들 수 없습니다';
  SWicBitmapCreateFailed = 'WIC 비트맵 생성 실패 (%d×%d)';
  SPngSaveFailedNoWicBitmap = 'PNG 저장 실패 — WIC 비트맵이 없습니다';
  SPngStreamCreateFailed = 'PNG 스트림 생성 실패: %s';
  SPngEncoderCreateFailed = 'PNG 인코더 생성 실패';
  SPngFrameCreateFailed = 'PNG 프레임 생성 실패';
  SPngWriteFailed = 'PNG 쓰기 실패: %s';
  SPngSaveFailedReplaceStep = 'PNG 저장 실패(교체 단계): %s';
  SPngEncodeFailed = 'PNG 인코딩 실패 (%d×%d)';
  SPngStreamNil = 'PNG 인코딩 실패 — 대상 스트림이 nil 입니다';
  SD2DBitmapCreateWicRenderTargetFailed = 'WIC 렌더타깃 생성 실패 — 이후 그리기는 무시된다';

type
  /// <summary>비트맵 캔버스 생성·저장 실패.</summary>
  ESCD2DBitmapError = class(Exception);

  /// <summary>
  ///   WIC 비트맵 렌더타깃 위의 <c>TSCD2DCanvas</c>. <b>그리기 API 는 하나도 재정의하지 않는다</b> —
  ///   부모의 90여 개 메서드가 모두 <c>FTarget</c> 만 보므로, 표면을 바꾸는 것만으로 전부
  ///   그대로 동작한다(<c>CreateTargetResources</c> 재정의가 전부).
  ///
  ///   <para>사용: <c>BeginDraw</c> → 그리기 → <c>EndDraw</c> → <c>SaveToPng</c>/<c>SnapshotPixel</c>.
  ///   DC 바인딩이 필요 없다.</para>
  ///
  ///   <para>주의: <b>메인(VCL) 스레드 전용</b> — WIC/COM 초기화와 D2D 팩토리가 스레드 단위가 아니라,
  ///   워커 스레드에서 만들거나 렌더하면 COM 미초기화·팩토리 레이스가 난다. 워커 렌더가
  ///   필요하면 스레드별 CoInitialize + 별도 팩토리 설계가 선행돼야 한다.</para>
  /// </summary>
  TSCD2DBitmapCanvas = class(TSCD2DCanvas)
  strict private
    class var GComInitialized: Boolean;
    class function WicFactory: IWICImagingFactory;
  private
    FBitmapHeight: Integer;
    FBitmapWidth: Integer;
    FDpi: Single;
    FWicBitmap: IWICBitmap;
  private
    /// <summary>
    ///   PNG 인코딩 공통부 — <c>SaveToPng</c>(파일)·<c>SaveToPngStream</c>·<c>ToPngBytes</c> 가
    ///   모두 이 경로를 쓴다. 두 벌로 나뉘면 한쪽만 고쳐져 "파일과 메모리 결과가 다르다"가 된다.
    /// </summary>
    /// <param name="AStream">인코딩 결과를 받을 COM 스트림.</param>
    /// <exception cref="ESCD2DBitmapError">인코더·프레임 생성이나 쓰기에 실패한 경우.</exception>
    procedure EncodePngTo(const AStream: IStream);
  protected
    /// <summary>DC 렌더타깃 대신 WIC 비트맵 렌더타깃을 만들어 연결한다.</summary>
    procedure CreateTargetResources; override;
  public
    /// <summary>고정 크기 오프스크린 표면을 만든다.</summary>
    /// <param name="AWidth">표면 폭(디바이스 픽셀). 1 미만이면 예외.</param>
    /// <param name="AHeight">표면 높이(디바이스 픽셀). 1 미만이면 예외.</param>
    /// <param name="ADpi">렌더타깃 DPI(기본 96). 96 보다 크면 그리기 좌표가 DIP(96 기준 논리)로
    ///   해석되어 전체가 <c>ADpi/96</c> 배로 확대 렌더된다 — 파이프라인은 논리 좌표 그대로 두고
    ///   타깃만 키우는 High-DPI 방식이라 텍스트도 선명하다.</param>
    /// <exception cref="ESCD2DBitmapError">크기가 잘못됐거나 WIC 비트맵을 만들지 못한 경우.</exception>
    constructor Create(AWidth, AHeight: Integer; ADpi: Single = 96); reintroduce;

    /// <summary>표면이 이미 바인딩된 상태이므로 곧바로 프레임을 연다(DC 바인딩 불필요).</summary>
    function  BeginDraw: Boolean; override;

    /// <summary><c>EndDraw</c> 이후 호출 — (AX, AY) 픽셀의 ARGB 색. 범위를 벗어나면 투명(0).</summary>
    /// <param name="AX">픽셀 X(0-based).</param>
    /// <param name="AY">픽셀 Y(0-based).</param>
    /// <returns>해당 픽셀의 <c>$AARRGGBB</c> 색.</returns>
    function  SnapshotPixel(AX, AY: Integer): Cardinal;
    /// <summary><c>EndDraw</c> 이후 호출 — 현재 표면을 PNG 파일로 저장한다.
    ///   임시 파일에 인코딩한 뒤 교체하는 원자적 저장이라, 도중에 실패해도 기존 파일이
    ///   잘린 채 남지 않는다.</summary>
    /// <param name="APath">저장할 PNG 경로.</param>
    /// <exception cref="ESCD2DBitmapError">인코더 생성·쓰기·교체 중 실패한 경우.</exception>
    procedure SaveToPng(const APath: string);
    /// <summary>
    ///   <c>EndDraw</c> 이후 호출 — 현재 표면을 PNG 으로 인코딩해 스트림에 씁니다.
    ///   파일을 거치지 않는 경로(HTTP 응답·base64 직렬화·메모리 캐시)용입니다.
    /// </summary>
    /// <param name="AStream">결과를 받을 스트림. 현재 위치부터 씁니다.</param>
    /// <exception cref="ESCD2DBitmapError">스트림이 nil 이거나 인코딩에 실패한 경우.</exception>
    procedure SaveToPngStream(AStream: TStream);
    /// <summary>
    ///   <c>EndDraw</c> 이후 호출 — 현재 표면을 PNG 바이트로 인코딩해 돌려줍니다.
    ///   <b>알파 채널이 보존</b>됩니다(32bpp BGRA) — GDI <c>TBitmap</c> 을 경유하면
    ///   <c>pf24bit</c> 로 내려 투명이 사라집니다.
    /// </summary>
    /// <returns>PNG 파일 바이트열.</returns>
    /// <exception cref="ESCD2DBitmapError">인코딩에 실패한 경우.</exception>
    function  ToPngBytes: TBytes;
    /// <summary><c>EndDraw</c> 이후 호출 — 현재 표면 픽셀을 GDI DC 의 (0,0) 으로 blit 한다.</summary>
    /// <param name="ADC">대상 DC. 0 이면 아무 것도 하지 않는다.</param>
    procedure BlitToDC(ADC: HDC); overload;
    /// <summary>지정 위치(AX,AY)에 블릿합니다 — 여러 페이지를 한 DC 에 배치할 때
    /// SetViewportOrgEx 우회 없이 쓴다.</summary>
    procedure BlitToDC(ADC: HDC; AX, AY: Integer); overload;
    /// <summary>
    ///   <c>EndDraw</c> 이후 호출 — 표면 픽셀을 호출자가 준 메모리로 그대로 복사한다.
    /// </summary>
    /// <param name="ADest">받을 메모리. <c>AStride * BitmapHeight</c> 바이트 이상이어야 한다.</param>
    /// <param name="AStride">대상의 한 행 바이트 수. <c>BitmapWidth * 4</c> 이상.</param>
    /// <returns>복사했으면 <c>True</c>.</returns>
    /// <remarks>
    ///   <para>주의: <b>32bpp premultiplied BGRA</b>(<c>GUID_WICPixelFormat32bppPBGRA</c>) 그대로다 —
    ///   <c>UpdateLayeredWindow</c> 의 <c>AC_SRC_ALPHA</c> 가 요구하는 바로 그 형식이라
    ///   중간 변환 없이 DIB 에 바로 받을 수 있다(<c>TSCGhostWindow</c> 가 그렇게 쓴다).</para>
    ///
    ///   <para>주의: <see cref="BlitToDC"/> 와 달리 <b>알파를 버리지 않는다</b>. GDI DC 로 blit 하면
    ///   알파가 무시되므로, 반투명이 필요한 경로는 이쪽으로 받아 직접 다뤄야 한다.</para>
    /// </remarks>
    function  CopyPixelsTo(ADest: PByte; AStride: Integer): Boolean;

    /// <summary>렌더타깃 DPI(생성 시 지정, 기본 96). 논리(DIP)→픽셀 배율 = <c>Dpi/96</c>.</summary>
    property Dpi: Single read FDpi;
    /// <summary>표면 높이(디바이스 픽셀).</summary>
    property BitmapHeight: Integer read FBitmapHeight;
    /// <summary>표면 폭(디바이스 픽셀).</summary>
    property BitmapWidth: Integer read FBitmapWidth;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  Winapi.DxgiFormat,
  SCLang,
  SCLog,
  SCWic;
{$ENDREGION}

{ 파일 기반 IStream 생성 (PNG 내보내기용). WIC 의 InitializeFromFilename 은 파일이 없을 때
  생성하지 못하는 경우가 있어 이쪽을 쓴다. }
function SHCreateStreamOnFileEx(pszFile: PWideChar; grfMode: DWORD; dwAttributes: DWORD;
  fCreate: BOOL; pstmTemplate: IStream; out ppstm: IStream): HRESULT; stdcall;
  external 'shlwapi.dll' name 'SHCreateStreamOnFileEx';

{$REGION 'TSCD2DBitmapCanvas'}
constructor TSCD2DBitmapCanvas.Create(AWidth, AHeight: Integer; ADpi: Single);
begin
  if (AWidth < 1) or (AHeight < 1) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SBitmapCanvasSizeInvalid, [AWidth, AHeight]));
  end;

  inherited Create;

  FBitmapWidth := AWidth;
  FBitmapHeight := AHeight;
  FDpi := ADpi;
  if FDpi <= 0 then
  begin
    FDpi := 96;
  end;

  var LWic := WicFactory;
  if LWic = nil then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SWicFactoryCreateFailed));
  end;

  if not Succeeded(LWic.CreateBitmap(AWidth, AHeight, @GUID_WICPixelFormat32bppPBGRA,
    WICBitmapCacheOnLoad, FWicBitmap)) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SWicBitmapCreateFailed, [AWidth, AHeight]));
  end;

  { 부모 생성자도 CreateTargetResources 를 부르지만, 그때는 FWicBitmap 이 아직 nil 이라
    우리 재정의가 그냥 빠져나간다. 비트맵이 준비된 지금 다시 만든다. }
  RecreateRenderTarget;
end;

class function TSCD2DBitmapCanvas.WicFactory: IWICImagingFactory;
begin
  if not GComInitialized then
  begin
    { S_FALSE(이미 초기화)·RPC_E_CHANGED_MODE(다른 모델) 모두 진행 가능 — 결과를 보지 않는다. }
    CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
    GComInitialized := True;
  end;

  // 팩토리는 프로세스에 하나(TSCWic)만 둔다. 주의: TSCWic 은 실패를 기억하므로, COM 이 초기화되기
  // 전에 누가 먼저 물어 실패가 굳었을 수 있다 — 방금 초기화했으니 한 번 풀고 다시 묻는다.
  Result := TSCWic.Factory;
  if Result = nil then
  begin
    TSCWic.Release;
    Result := TSCWic.Factory;
  end;
end;

procedure TSCD2DBitmapCanvas.CreateTargetResources;
begin
  if FWicBitmap = nil then
  begin
    Exit;
  end;

  var LProps := D2D1RenderTargetProperties(D2D1_RENDER_TARGET_TYPE_DEFAULT,
    D2D1PixelFormat(DXGI_FORMAT_B8G8R8A8_UNORM, D2D1_ALPHA_MODE_PREMULTIPLIED),
    FDpi, FDpi, D2D1_RENDER_TARGET_USAGE_NONE, D2D1_FEATURE_LEVEL_DEFAULT);

  var LTarget: ID2D1RenderTarget := nil;
  if not Succeeded(D2DFactory.CreateWicBitmapRenderTarget(FWicBitmap, LProps, LTarget)) then
  begin
    TSCLog.Instance.Error(SRes(@SD2DBitmapCreateWicRenderTargetFailed), 'D2D');
    Exit;
  end;

  AttachTarget(LTarget);
end;

function TSCD2DBitmapCanvas.BeginDraw: Boolean;
begin
  { DC 캔버스와 달리 표면을 스스로 소유하므로 BindDC 단계가 없다 — 타깃을 지연 생성하고
    바인딩 표시를 직접 세운 뒤 부모의 프레임 시작 로직을 그대로 탄다. }
  if CurrentTarget = nil then
  begin
    RecreateRenderTarget;
  end;

  Bound := CurrentTarget <> nil;
  Result := inherited BeginDraw;
end;

function TSCD2DBitmapCanvas.SnapshotPixel(AX, AY: Integer): Cardinal;
begin
  Result := 0;
  if (FWicBitmap = nil) or (AX < 0) or (AY < 0)
    or (AX >= FBitmapWidth) or (AY >= FBitmapHeight) then
  begin
    Exit;
  end;

  var LRect: WICRect;
  LRect.X := AX;
  LRect.Y := AY;
  LRect.Width := 1;
  LRect.Height := 1;

  var LPixel: Cardinal := 0;
  if Succeeded(FWicBitmap.CopyPixels(@LRect, SizeOf(Cardinal), SizeOf(Cardinal), @LPixel)) then
  begin
    { 32bppPBGRA DWORD = AARRGGBB (little-endian) — TSCColor 와 같은 표현이다. }
    Result := LPixel;
  end;
end;

function TSCD2DBitmapCanvas.CopyPixelsTo(ADest: PByte; AStride: Integer): Boolean;
begin
  Result := False;
  if (FWicBitmap = nil) or (ADest = nil) or (AStride < FBitmapWidth * 4) then
  begin
    Exit;
  end;

  var LRect: WICRect;
  LRect.X := 0;
  LRect.Y := 0;
  LRect.Width := FBitmapWidth;
  LRect.Height := FBitmapHeight;

  Result := Succeeded(FWicBitmap.CopyPixels(@LRect, AStride,
    AStride * FBitmapHeight, ADest));
end;

procedure TSCD2DBitmapCanvas.BlitToDC(ADC: HDC);
begin
  BlitToDC(ADC, 0, 0);
end;

procedure TSCD2DBitmapCanvas.BlitToDC(ADC: HDC; AX, AY: Integer);
begin
  if (FWicBitmap = nil) or (ADC = 0) then
  begin
    Exit;
  end;

  var LStride := FBitmapWidth * 4;
  var LBuf: TBytes;
  SetLength(LBuf, LStride * FBitmapHeight);

  var LRect: WICRect;
  LRect.X := 0;
  LRect.Y := 0;
  LRect.Width := FBitmapWidth;
  LRect.Height := FBitmapHeight;
  if not Succeeded(FWicBitmap.CopyPixels(@LRect, LStride, Length(LBuf), @LBuf[0])) then
  begin
    Exit;
  end;

  { 32bppPBGRA → 32bpp BI_RGB(BGRA 바이트순) top-down DIB. GDI DC 는 알파를 무시하므로
    불투명 표면이면 그대로 blit 해도 색이 맞는다. }
  var LBmi: TBitmapInfo;
  FillChar(LBmi, SizeOf(LBmi), 0);
  LBmi.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
  LBmi.bmiHeader.biWidth := FBitmapWidth;
  LBmi.bmiHeader.biHeight := -FBitmapHeight;   // 음수 = top-down
  LBmi.bmiHeader.biPlanes := 1;
  LBmi.bmiHeader.biBitCount := 32;
  LBmi.bmiHeader.biCompression := BI_RGB;

  SetDIBitsToDevice(ADC, AX, AY, FBitmapWidth, FBitmapHeight, 0, 0, 0, FBitmapHeight,
    @LBuf[0], LBmi, DIB_RGB_COLORS);
end;

procedure TSCD2DBitmapCanvas.EncodePngTo(const AStream: IStream);
begin
  var LWic := WicFactory;
  if (LWic = nil) or (FWicBitmap = nil) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngSaveFailedNoWicBitmap));
  end;

  var LEncoder: IWICBitmapEncoder := nil;
  if not Succeeded(LWic.CreateEncoder(GUID_ContainerFormatPng, GUID_NULL, LEncoder))
    or not Succeeded(LEncoder.Initialize(AStream, WICBitmapEncoderNoCache)) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngEncoderCreateFailed));
  end;

  var LFrame: IWICBitmapFrameEncode := nil;
  var LProps: IPropertyBag2 := nil;
  if not Succeeded(LEncoder.CreateNewFrame(LFrame, LProps))
    or not Succeeded(LFrame.Initialize(LProps)) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngFrameCreateFailed));
  end;

  LFrame.SetSize(FBitmapWidth, FBitmapHeight);
  var LFormat := GUID_WICPixelFormat32bppBGRA;
  LFrame.SetPixelFormat(LFormat);

  if not Succeeded(LFrame.WriteSource(FWicBitmap, nil))
    or not Succeeded(LFrame.Commit)
    or not Succeeded(LEncoder.Commit) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngEncodeFailed, [FBitmapWidth, FBitmapHeight]));
  end;
end;

procedure TSCD2DBitmapCanvas.SaveToPngStream(AStream: TStream);
begin
  if AStream = nil then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngStreamNil));
  end;

  { soReference — 어댑터가 스트림 수명을 갖지 않는다(호출자 소유). }
  EncodePngTo(TStreamAdapter.Create(AStream, soReference));
end;

function TSCD2DBitmapCanvas.ToPngBytes: TBytes;
begin
  var LStream := TMemoryStream.Create;
  try
    SaveToPngStream(LStream);

    SetLength(Result, LStream.Size);
    if LStream.Size > 0 then
    begin
      Move(LStream.Memory^, Result[0], LStream.Size);
    end;
  finally
    LStream.Free;
  end;
end;

procedure TSCD2DBitmapCanvas.SaveToPng(const APath: string);
const
  STGM_READWRITE = $00000002;
  STGM_CREATE = $00001000;
  STGM_SHARE_EXCLUSIVE = $00000010;
begin
  { 원자적 저장 — 임시 파일에 인코딩한 뒤 원본을 교체한다. 대상 경로를 직접 열면
    인코딩 도중 실패 시 기존 PNG 가 잘린 채 남는다. }
  var LTempPath := APath + '.tmp';
  var LStream: IStream := nil;
  if not Succeeded(SHCreateStreamOnFileEx(PWideChar(LTempPath),
    STGM_READWRITE or STGM_CREATE or STGM_SHARE_EXCLUSIVE, FILE_ATTRIBUTE_NORMAL,
    True, nil, LStream)) then
  begin
    raise ESCD2DBitmapError.Create(SRes(@SPngStreamCreateFailed, [LTempPath]));
  end;

  try
    EncodePngTo(LStream);
  except
    LStream := nil;                 // 핸들을 놓은 뒤 임시 파일 정리
    TFile.Delete(LTempPath);
    raise;
  end;

  { 인코딩 성공 후에만 교체 — 스트림을 먼저 놓아 파일 핸들을 푼다. }
  LStream := nil;

  if not MoveFileEx(PWideChar(LTempPath), PWideChar(APath), MOVEFILE_REPLACE_EXISTING) then
  begin
    TFile.Delete(LTempPath);
    raise ESCD2DBitmapError.Create(SRes(@SPngSaveFailedReplaceStep, [APath]));
  end;
end;
{$ENDREGION}

end.
