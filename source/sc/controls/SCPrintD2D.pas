/// <summary>
///   <b>벡터</b> D2D 인쇄 백엔드 — <c>ID2D1PrintControl</c> 로 페이지를 XPS 고정 페이지로
///   변환해 스풀러에 넘깁니다. 래스터 blit 경로(<c>TSCPrintJob.Print</c>)를 대체합니다.
/// </summary>
/// <remarks>
///   주의: 비트맵을 프린터 DC 로 밀어 넣는 경로와 근본적으로 다르다. 여기서는 그리기 명령이
///   <c>ID2D1CommandList</c> 에 <b>명령 그대로</b> 담겨 XPS 로 번역되므로, 글자는 글자로
///   선은 선으로 인쇄된다 — 해상도에 매이지 않고 파일 크기도 작다. A4 300dpi 한 장을
///   32bpp 비트맵으로 보내면 약 35MB 인데, 그리드 한 페이지의 명령 목록은 수십 KB 다.
///
///   <para>주의: <b>좌표는 DIP(96DPI 논리 단위)</b>다 — <c>ISCPrintable</c> 계약과 정확히 같다.
///   <c>AddPage</c> 에 넘기는 페이지 크기도 DIP 이므로 변환이 필요 없다.</para>
///
///   <para>주의: <b>래스터 폴백이 남아 있는 까닭은 OS 버전이 아니다.</b> 최하 지원이
///   Windows 10 이라 <c>IPrintDocumentPackageTargetFactory</c>(Windows 8+)는 언제나 있다 —
///   그럼에도 <see cref="TSCD2DPrinter.IsAvailable"/> 이 False 가 될 수 있는 것은
///   <b>D2D 장치를 못 만드는 실행 환경</b> 때문이다(세션 0 서비스, WDDM 없는 원격 세션,
///   드라이버 고장). 그때만 호출측이 래스터 경로로 되돌아간다.
///   주의: 코드에는 <b>OS 버전 검사가 없다</b> — 있었던 적도 없다. 실제로 되는지를 물을 뿐이다.</para>
/// </remarks>
unit SCPrintD2D;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Winapi.ActiveX,
  Winapi.D2D1,
  Winapi.Wincodec,
  SCD2DMissing,
  SCPrint;
{$ENDREGION}

type
  /// <summary>
  ///   프린터 이름으로 XPS 패키지 타깃을 만드는 팩토리. 최하 지원(Windows 10)에 언제나 있다.
  /// </summary>
  /// <remarks>Windows SDK <c>DocumentTarget.h</c> 의 선언을 그대로 옮긴 것이다.</remarks>
  IPrintDocumentPackageTargetFactory = interface(IUnknown)
  ['{d2959bf7-b31b-4a3d-9600-712eb1335ba4}']
    /// <summary>인쇄 잡 하나에 대한 패키지 타깃을 만든다.</summary>
    /// <param name="printerName">프린터 이름.</param>
    /// <param name="jobName">스풀러에 표시될 잡 이름.</param>
    /// <param name="jobOutputStream">파일로 뽑을 때의 출력 스트림. 프린터로 보낼 땐 nil.</param>
    /// <param name="jobPrintTicketStream">인쇄 티켓. 기본 설정을 쓰려면 nil.</param>
    /// <param name="docPackageTarget">만들어진 타깃.</param>
    function CreateDocumentPackageTargetForPrintJob(printerName: PWideChar;
      jobName: PWideChar; const jobOutputStream: IStream;
      const jobPrintTicketStream: IStream;
      out docPackageTarget: IPrintDocumentPackageTarget): HResult; stdcall;
  end;

  /// <summary>
  ///   <c>ID2D1Factory</c> 의 D2D 1.1 확장 — <c>ID2D1Device</c> 생성만 필요해 첫 메서드까지만
  ///   선언한다.
  /// </summary>
  /// <remarks>
  ///   주의: 뒤 메서드를 생략해도 안전한 이유는 <c>CreateDevice</c> 가 vtable 의 <b>첫 확장 슬롯</b>
  ///   이기 때문이다. 뒤에 오는 메서드를 부르려면 그 앞의 것을 모두 선언해야 한다.
  /// </remarks>
  ID2D1Factory1 = interface(ID2D1Factory)
  ['{bb12d362-daee-4b9a-aa1d-14ba401cfa1f}']
    /// <summary>DXGI 디바이스로부터 D2D 디바이스를 만든다.</summary>
    function CreateDevice(const dxgiDevice: IUnknown;
      out d2dDevice: ID2D1Device): HResult; stdcall;
  end;

  /// <summary>
  ///   <c>ID2D1PrintControl</c> 기반 인쇄 실행기.
  /// </summary>
  TSCD2DPrinter = class
  public
    /// <summary>
    ///   이 환경에서 벡터 D2D 인쇄를 쓸 수 있는지 확인합니다.
    /// </summary>
    /// <returns>D3D11 디바이스·D2D 1.1 팩토리·패키지 타깃 팩토리가 모두 준비되면 True.</returns>
    /// <remarks>
    ///   결과를 캐시하지 않는다 — 초기화 실패는 드라이버 상태에 따라 달라질 수 있고,
    ///   확인 비용(디바이스 1회 생성)이 인쇄 자체에 비하면 무시할 만하다.
    /// </remarks>
    class function IsAvailable: Boolean;

    /// <summary>
    ///   문서를 벡터 D2D 경로로 인쇄합니다.
    /// </summary>
    /// <param name="ADoc">인쇄할 문서.</param>
    /// <param name="AOptions">여백·제목.</param>
    /// <param name="APrinterName">프린터 이름. 빈 문자열이면 현재 기본 프린터.</param>
    /// <returns>인쇄한 페이지 수. 0 이면 인쇄하지 않았다(이 경로를 쓸 수 없거나 내용이 없음).</returns>
    /// <exception cref="Exception">인쇄 중 실패는 삼키지 않고 호출자에게 전파합니다.</exception>
    class function Print(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions;
      const APrinterName: string = ''): Integer;

    /// <summary>
    ///   문서를 <b>XPS 파일</b>로 내보냅니다(프린터 없이도 결과를 확인할 수 있습니다).
    /// </summary>
    /// <param name="ADoc">인쇄할 문서.</param>
    /// <param name="AOptions">여백·제목.</param>
    /// <param name="AFileName">저장할 .xps 경로.</param>
    /// <returns>기록한 페이지 수.</returns>
    class function ExportToXps(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions;
      const AFileName: string): Integer;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Winapi.DXGI,
  Winapi.D3DCommon,
  Vcl.Printers,
  SCCanvas,
  SCDirect2D,
  SCLog,
  SCWic,
  SCDllLoader;
{$ENDREGION}

// 주의: <b>Winapi.D3D11 을 uses 하지 않는다</b> — 대신 여기서 쓰는 것만 직접 선언한다.
//
// 그 유닛의 C++ 헤더가 RAD Studio 12.3 에서 <b>단독으로도 깨져 있다</b>(오류 20건).
// Embarcadero 가 자기네 SDK 헤더 D3D11.h 3행에 `#define D3D11_NO_HELPERS` 를 박아 놓고도
// Winapi.D3D11.hpp 는 그 헬퍼 타입(CD3D11_DEFAULT)을 계속 참조하고, D3D11CreateDevice 를
// SDK 와 다른 타입으로 다시 선언하며, 매크로인 MAKE_HRESULT 를 함수로 선언한다.
// 우리 쪽에서 include 순서나 매크로로 우회할 수 없다.
//
// 그런데 이 유닛이 그 하나 때문에 <b>FBControls 패키지 전체의 C++ 헤더를 못 쓰게</b> 만들었다 —
// 패키지 헤더는 링크되는 유닛을 전부 모으므로 implementation uses 여도 빠지지 않는다.
//
// 여기서 필요한 것은 디바이스 인터페이스 둘과 생성 함수 하나뿐이고, 두 인터페이스는
// <b>메서드를 하나도 부르지 않는다</b>(QueryInterface 로 IDXGIDevice 를 얻는 데만 쓴다).
// 그래서 본문 없는 인터페이스로 충분하다. GUID·시그니처는 RTL 의 Winapi.D3D11.pas 원문과 같다.
//
// 주의: 선언을 <b>implementation 절</b>에 둔다 — interface 절에 두면 그대로 .hpp 로 나가
//   같은 문제를 우리 손으로 다시 만든다.
type
  ID3D11Device = interface(IUnknown)
    ['{DB6F6DDB-AC77-4E88-8253-819DF9BBF140}']
  end;

  ID3D11DeviceContext = interface(IUnknown)
    ['{C0BFA96C-E089-44FB-8EAF-26F8796190DA}']
  end;

const
  D3D11_SDK_VERSION = 7;
  D3D11_CREATE_DEVICE_BGRA_SUPPORT = $20;

function D3D11CreateDevice(pAdapter: IDXGIAdapter; DriverType: D3D_DRIVER_TYPE;
  Software: HMODULE; Flags: UINT; const pFeatureLevels: PD3D_FEATURE_LEVEL;
  FeatureLevels: UINT; SDKVersion: UINT; out ppDevice: ID3D11Device;
  out pFeatureLevel: D3D_FEATURE_LEVEL;
  out ppImmediateContext: ID3D11DeviceContext): HRESULT; stdcall;
{ 주의: delayed 는 플랫폼 전용 지시어라 컴파일러가 W1002 를 낸다 — 이 유닛은 Windows
  DLL 래퍼이므로 <b>의도한 것</b>이고 고칠 것이 없다. DLL 이 없어도 앱이 뜨게 하려고
  일부러 지연 로드를 쓴다.
  주의: 유닛 전체가 아니라 <b>이 선언 구간만</b> 끈다 — 여기서 나는 다른 플랫폼 경고까지
  덮으면 그것을 놓친다. 끄지 않으면 이 한 가지가 저장소 전체 경고의 대부분이 되어
  나머지를 가린다. }
{$WARN SYMBOL_PLATFORM OFF}
  external 'd3d11.dll' delayed;
{$WARN SYMBOL_PLATFORM ON}

const
  { Windows SDK DocumentTarget.h — PrintDocumentPackageTargetFactory 코클래스. }
  CLSID_PrintDocumentPackageTargetFactory: TGUID = '{348ef17d-6c81-4982-92b4-ee188a43867a}';

  { 지원하지 않는 D2D 명령을 래스터로 떨어뜨릴 때의 해상도. 150 이 D2D 기본값이고,
    벡터로 번역되지 않는 것(그림자 이펙트 등)에만 적용된다. }
  CRasterDPI = 300.0;

  CLogicalPPI = 96;

  { Windows SDK d2d1_1.h — D2D1_COLOR_SPACE 는 SCD2DMissing 에 값이 없어 여기서 정의한다. }
  D2D1_COLOR_SPACE_SRGB = D2D1_COLOR_SPACE(1);

{ 파일 기반 IStream — XPS 파일 내보내기용. }
function SHCreateStreamOnFileW(pszFile: PWideChar; grfMode: DWORD;
  out ppstm: IStream): HRESULT; stdcall; external 'shlwapi.dll' name 'SHCreateStreamOnFileW';

{ 인쇄용 WIC 팩토리 — ID2D1PrintControl 이 폰트·이미지 인코딩에 쓴다. 프로세스 공용
  팩토리(TSCWic)를 쓴다 — 따로 들고 있으면 종료 순서 함정(SCWic 의 ReleaseFactoryAtExit)을
  제각각 다시 밟는다. }
function PrintWicFactory: IWICImagingFactory;
begin
  Result := TSCWic.Factory;
  if Result = nil then
  begin
    { S_FALSE(이미 초기화)·RPC_E_CHANGED_MODE(다른 모델) 모두 진행 가능 — 결과를 보지 않는다.
      주의: TSCWic 은 실패를 기억하므로 초기화 뒤 한 번 풀고 다시 묻는다. }
    CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
    TSCWic.Release;
    Result := TSCWic.Factory;
  end;
end;

type
  /// <summary>
  ///   <c>ID2D1DeviceContext</c> 를 표면으로 삼는 캔버스. 명령을 커맨드 리스트에 담기 위한
  ///   것이라 표면을 <b>스스로 만들지 않고</b> 바깥에서 받은 것을 붙이기만 한다.
  /// </summary>
  TSCD2DPrintCanvas = class(TSCD2DCanvas)
  private
    FContext: ID2D1DeviceContext;
  protected
    /// <summary>바깥에서 받은 디바이스 컨텍스트를 그대로 연결한다.</summary>
    procedure CreateTargetResources; override;
  public
    /// <summary>인쇄용 캔버스를 만든다.</summary>
    /// <param name="AContext">그리기를 받을 디바이스 컨텍스트.</param>
    constructor Create(const AContext: ID2D1DeviceContext); reintroduce;

    /// <summary>표면이 이미 준비돼 있으므로 곧바로 프레임을 연다.</summary>
    function  BeginDraw: Boolean; override;
  end;

{$REGION 'TSCD2DPrintCanvas'}

constructor TSCD2DPrintCanvas.Create(const AContext: ID2D1DeviceContext);
begin
  inherited Create;

  FContext := AContext;
end;

procedure TSCD2DPrintCanvas.CreateTargetResources;
begin
  if FContext <> nil then
  begin
    AttachTarget(FContext);
  end;
end;

function TSCD2DPrintCanvas.BeginDraw: Boolean;
begin
  if CurrentTarget = nil then
  begin
    RecreateRenderTarget;
  end;

  Bound := CurrentTarget <> nil;
  Result := inherited BeginDraw;
end;

{$ENDREGION}

{$REGION 'D2D 디바이스 준비'}

{ D3D11 → DXGI → D2D 디바이스 사슬. 하드웨어가 없거나 BGRA 를 못 하면 WARP(소프트웨어)로
  한 번 더 시도한다 — 원격 데스크톱·가상 머신에서 흔한 경우다. 실패하면 nil. }
function CreateD2DPrintDevice: ID2D1Device;

  function TryCreate(ADriver: D3D_DRIVER_TYPE): ID3D11Device;
  begin
    Result := nil;

    var LLevel: D3D_FEATURE_LEVEL;
    var LImmediate: ID3D11DeviceContext;
    var LDevice: ID3D11Device;

    { 주의: BGRA_SUPPORT 가 없으면 D2D 가 이 디바이스를 거부한다 — D2D 는 BGRA 표면만 쓴다. }
    if Succeeded(D3D11CreateDevice(nil, ADriver, 0, D3D11_CREATE_DEVICE_BGRA_SUPPORT,
      nil, 0, D3D11_SDK_VERSION, LDevice, LLevel, LImmediate)) then
    begin
      Result := LDevice;
    end;
  end;

begin
  Result := nil;

  var LD3D := TryCreate(D3D_DRIVER_TYPE_HARDWARE);
  if LD3D = nil then
  begin
    LD3D := TryCreate(D3D_DRIVER_TYPE_WARP);
  end;

  if LD3D = nil then
  begin
    TSCLog.Instance.Warn('D3D11 디바이스 생성 실패 — 벡터 인쇄를 쓸 수 없다', 'PRINT');

    Exit;
  end;

  var LDxgi: IDXGIDevice;
  if not Supports(LD3D, IDXGIDevice, LDxgi) then
  begin
    TSCLog.Instance.Warn('IDXGIDevice 질의 실패 — 벡터 인쇄를 쓸 수 없다', 'PRINT');

    Exit;
  end;

  { 화면 캔버스가 쓰는 팩토리와 같은 것을 쓴다 — D2D 1.1 이면 QI 로 확장이 나온다. }
  var LFactory1: ID2D1Factory1;
  if not Supports(TSCD2DCanvas.D2DFactory, ID2D1Factory1, LFactory1) then
  begin
    TSCLog.Instance.Warn('ID2D1Factory1 질의 실패 — D2D 1.1 미지원 환경', 'PRINT');

    Exit;
  end;

  if not Succeeded(LFactory1.CreateDevice(LDxgi, Result)) then
  begin
    TSCLog.Instance.Warn('ID2D1Device 생성 실패 — 벡터 인쇄를 쓸 수 없다', 'PRINT');
    Result := nil;
  end;
end;

{ 인쇄 대상(패키지 타깃)을 만든다. AFileName 이 비어 있으면 프린터로, 아니면 XPS 파일로. }
function CreatePackageTarget(const APrinterName, AJobName, AFileName: string;
  out ATarget: IPrintDocumentPackageTarget): Boolean;
begin
  Result := False;
  ATarget := nil;

  var LFactory: IPrintDocumentPackageTargetFactory;
  if not Succeeded(CoCreateInstance(CLSID_PrintDocumentPackageTargetFactory, nil,
    CLSCTX_INPROC_SERVER, IPrintDocumentPackageTargetFactory, LFactory)) then
  begin
    { 주의: <b>OS 버전 탓으로 단정하지 않는다.</b> 최하 지원이 Windows 10 이라 이 COM 클래스는
      <u>언제나 등록돼 있다</u> — 여기까지 왔다면 까닭은 다른 데 있다(세션 0 서비스,
      WDDM 없는 원격 세션, 스풀러 정지 등). 메시지에 OS 버전을 적으면 읽는 사람을
      엉뚱한 곳으로 보낸다. }
    TSCLog.Instance.Warn('IPrintDocumentPackageTargetFactory 를 만들지 못했습니다 — 벡터(XPS) 인쇄를 건너뜁니다.', 'PRINT');

    Exit;
  end;

  var LOutStream: IStream := nil;
  if AFileName <> '' then
  begin
    if not Succeeded(SHCreateStreamOnFileW(PWideChar(AFileName),
      STGM_CREATE or STGM_WRITE or STGM_SHARE_EXCLUSIVE, LOutStream)) then
    begin
      TSCLog.Instance.Error(Format('XPS 출력 파일을 열 수 없다: %s', [AFileName]), 'PRINT');

      Exit;
    end;
  end;

  Result := Succeeded(LFactory.CreateDocumentPackageTargetForPrintJob(
    PWideChar(APrinterName), PWideChar(AJobName), LOutStream, nil, ATarget))
    and (ATarget <> nil);

  if not Result then
  begin
    TSCLog.Instance.Error(Format('인쇄 패키지 타깃 생성 실패 (프린터: %s)', [APrinterName]), 'PRINT');
  end;
end;

{$ENDREGION}

{$REGION 'TSCD2DPrinter'}

class function TSCD2DPrinter.IsAvailable: Boolean;
begin
  Result := False;

  if CreateD2DPrintDevice = nil then
  begin
    Exit;
  end;

  var LFactory: IPrintDocumentPackageTargetFactory;
  Result := Succeeded(CoCreateInstance(CLSID_PrintDocumentPackageTargetFactory, nil,
    CLSCTX_INPROC_SERVER, IPrintDocumentPackageTargetFactory, LFactory));
end;

{ Print/ExportToXps 공통 본체 — 타깃을 어떻게 만드느냐만 다르다. }
function RunPrintJob(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions;
  const APrinterName, AFileName: string): Integer;
begin
  Result := 0;

  if not Assigned(ADoc) then
  begin
    Exit;
  end;

  var LDevice := CreateD2DPrintDevice;
  if LDevice = nil then
  begin
    Exit;
  end;

  var LJobName := AOptions.Title;
  if LJobName = '' then
  begin
    LJobName := 'Document';
  end;

  var LTarget: IPrintDocumentPackageTarget;
  if not CreatePackageTarget(APrinterName, LJobName, AFileName, LTarget) then
  begin
    Exit;
  end;

  var LProps: D2D1_PRINT_CONTROL_PROPERTIES;
  LProps.fontSubset := D2D1_PRINT_FONT_SUBSET_MODE_DEFAULT;
  LProps.rasterDPI := CRasterDPI;
  LProps.colorSpace := D2D1_COLOR_SPACE_SRGB;

  var LPrintControl: ID2D1PrintControl;
  if not Succeeded(LDevice.CreatePrintControl(PrintWicFactory, LTarget,
    @LProps, LPrintControl)) then
  begin
    TSCLog.Instance.Error('ID2D1PrintControl 생성 실패', 'PRINT');

    Exit;
  end;

  var LContext: ID2D1DeviceContext;
  if not Succeeded(LDevice.CreateDeviceContext(D2D1_DEVICE_CONTEXT_OPTIONS_NONE, LContext)) then
  begin
    TSCLog.Instance.Error('인쇄용 ID2D1DeviceContext 생성 실패', 'PRINT');

    Exit;
  end;

  { 주의: DPI 를 96 으로 고정한다 — 그러면 그리기 좌표가 그대로 DIP 이고, AddPage 에 넘기는
    페이지 크기와 단위가 일치한다. ISCPrintable 이 96DPI 논리 단위를 쓰기로 한 것이
    여기서 그대로 맞아떨어진다. }
  LContext.SetDpi(CLogicalPPI, CLogicalPPI);

  var LPage := TSCPrintJob.PageInfoFromPrinter(AOptions);
  var LCount := ADoc.PreparePrint(LPage);
  if LCount <= 0 then
  begin
    LPrintControl.Close;

    Exit;
  end;

  LPage.PageCount := LCount;

  // 범위·매수·한 부씩을 반영한 쪽 차례 — 래스터 경로와 같은 규칙(TSCPrintJob.PageSequence).
  var LSequence := TSCPrintJob.PageSequence(LCount, AOptions);

  var LCanvas := TSCD2DPrintCanvas.Create(LContext);
  try
    for var LSeq := 0 to High(LSequence) do
    begin
      var I := LSequence[LSeq];
      var LCommands: ID2D1CommandList;
      if not Succeeded(LContext.CreateCommandList(LCommands)) then
      begin
        TSCLog.Instance.Error(Format('%d 페이지 커맨드 리스트 생성 실패', [I]), 'PRINT');

        Break;
      end;

      LContext.SetTarget(LCommands);

      if LCanvas.BeginDraw then
      begin
        try
          { 종이는 흰색에서 시작한다 — 배경을 칠하지 않으면 뷰어마다 다르게 보인다. }
          LCanvas.Clear(TSCColor.FromARGB($FF, $FF, $FF, $FF));

          LPage.PageIndex := I;
          ADoc.PrintPage(LCanvas, LPage);

          { 주의: 래스터 경로(SCPrint)와 같이 문서 <b>뒤</b>에 워터마크를 얹는다 — 빠뜨리면 미리보기에 보이는 「미인증」·정책
            도장이 종이에는 찍히지 않아 출력 통제가 벡터 경로로 새어 나갔다. }
          LPage.Watermark.Draw(LCanvas, LPage.PageRect);
        finally
          LCanvas.EndDraw;
        end;
      end;

      { 주의: 타깃을 먼저 떼야 커맨드 리스트를 닫을 수 있다 — 컨텍스트가 붙잡고 있는 동안
        Close 는 실패한다. }
      LContext.SetTarget(nil);
      LCommands.Close;

      var LSize: D2D_SIZE_F;
      LSize.width := LPage.PageRect.Width;
      LSize.height := LPage.PageRect.Height;

      if not Succeeded(LPrintControl.AddPage(LCommands, LSize, nil)) then
      begin
        TSCLog.Instance.Error(Format('%d 페이지 추가 실패', [I]), 'PRINT');

        Break;
      end;

      Inc(Result);
    end;
  finally
    LCanvas.Free;
  end;

  if not Succeeded(LPrintControl.Close) then
  begin
    TSCLog.Instance.Error('인쇄 패키지 마무리(Close) 실패 — 출력이 불완전할 수 있다', 'PRINT');
  end;
end;

class function TSCD2DPrinter.Print(const ADoc: ISCPrintable;
  const AOptions: TSCPrintOptions; const APrinterName: string): Integer;
begin
  var LName := APrinterName;
  if LName = '' then
  begin
    try
      if Vcl.Printers.Printer.Printers.Count > 0 then
      begin
        LName := Vcl.Printers.Printer.Printers[Vcl.Printers.Printer.PrinterIndex];
      end;
    except
      { 프린터 목록 조회 실패 — 이름 없이 진행하면 아래에서 타깃 생성이 실패하고
        호출측이 래스터 경로로 되돌아갈 수 있다. }
    end;
  end;

  if LName = '' then
  begin
    TSCLog.Instance.Warn('기본 프린터를 찾을 수 없다 — 벡터 인쇄를 건너뛴다', 'PRINT');

    Exit(0);
  end;

  Result := RunPrintJob(ADoc, AOptions, LName, '');
end;

class function TSCD2DPrinter.ExportToXps(const ADoc: ISCPrintable;
  const AOptions: TSCPrintOptions; const AFileName: string): Integer;
begin
  { 파일로 뽑을 때도 프린터 이름은 필요하다 — 드라이버가 인쇄 티켓의 기본값을 준다.
    이름을 못 얻으면 빈 문자열로 두고 타깃 생성에 맡긴다. }
  var LName := '';
  try
    if Vcl.Printers.Printer.Printers.Count > 0 then
    begin
      LName := Vcl.Printers.Printer.Printers[Vcl.Printers.Printer.PrinterIndex];
    end;
  except
    { 위와 같은 이유로 무시한다. }
  end;

  Result := RunPrintJob(ADoc, AOptions, LName, AFileName);
end;

{$ENDREGION}

{ TSCPrintJob 에 등록할 백엔드 진입점 — 시그니처를 맞추기 위한 얇은 껍데기다. }
function VectorPrintBackend(const ADoc: ISCPrintable;
  const AOptions: TSCPrintOptions): Integer;
begin
  Result := TSCD2DPrinter.Print(ADoc, AOptions);
end;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(SCDllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);
  { 주의: 방향을 뒤집어 등록한다 — SCPrint 가 이 유닛을 uses 하면 순환이 된다.
    이 유닛이 링크되기만 하면 라이브러리 전체의 인쇄가 벡터 우선이 된다. }
  TSCPrintJob.RegisterVectorBackend(VectorPrintBackend);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);
  TSCPrintJob.RegisterVectorBackend(nil);

end.
