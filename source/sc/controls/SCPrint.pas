/// <summary>
///   라이브러리 공용 인쇄 인프라. 컨트롤이 <see cref="ISCPrintable"/> 하나만 구현하면
///   <b>인쇄·미리보기</b>를 함께 얻습니다.
/// </summary>
/// <remarks>
///   주의: 렌더 대상은 <c>TSCCanvasBase</c>(백엔드 중립)다 — 컨트롤은 종이에 그리는지 화면에
///   그리는지 몰라도 된다. 지금 프린터 백엔드는 <c>TSCD2DBitmapCanvas</c>(D2D 오프스크린)를
///   프린터 DC 로 blit 하는 방식이고, 나중에 <c>ID2D1PrintControl</c>(벡터 XPS)로 바꿔도
///   컨트롤 코드는 손대지 않는다.
///
///   <para>주의: 좌표는 <b>96DPI 논리 단위</b>로 통일한다. 캔버스를 프린터 해상도로 만들되
///   DPI 를 함께 넘기므로, 컨트롤은 화면에 그릴 때와 <b>같은 좌표계</b>로 그리면 된다 —
///   인쇄용으로 좌표를 다시 계산할 필요가 없다. 이것이 화면과 종이가 어긋나지 않는 근거다.</para>
///
///   <para>그리드처럼 이미 인쇄가 있는 컨트롤은 이 계약으로 <b>옮겨오면</b> 되고,
///   메모·차트·HTML 뷰처럼 인쇄가 없던 컨트롤은 <c>PrintPage</c> 만 쓰면 생긴다.</para>
/// </remarks>
unit SCPrint;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,   { HDC — RenderPageToDC 시그니처에 쓰이므로 interface 절에 둔다 }
  System.UITypes,   { TColor — 워터마크 색 }
  SCCanvas;
{$ENDREGION}

const
  /// <summary>인쇄 권한을 얻지 못했을 때 지면에 박히는 <b>고정</b> 문구.</summary>
  /// <remarks>
  ///   주의: <b>번역 사전(<c>SLang</c>)을 태우지 않는다.</b> <c>.lang</c> 에 빈 값을 넣으면
  ///   메시지가 소멸하는 함정이 있어(이 저장소 실측), 번역 파일 한 줄로 도장을 지울 수
  ///   있게 된다 — 그러면 '고정' 이 아니다. 문구를 바꿔야 하면 이 상수를 고친다.
  /// </remarks>
  SC_PRINT_UNAUTHORIZED_MARK = '미인증 출력';

  /// <summary>A4 용지 너비(mm).</summary>
  /// <remarks>
  ///   주의: <b>이것이 기본 용지다 — 「가정」이 아니라 <u>이름 있는 기본값</u>이다.</b>
  ///   픽셀 상수(2480×3508)를 구현부에 박으면 그 숫자가 A4 라는 것도 <b>왜 그 값인지도</b>
  ///   밖에서 알 수 없다. 문서가 제 용지를 아는 경우
  ///   (<see cref="ISCPrintPaper"/>)에는 그쪽이 이긴다.
  /// </remarks>
  SC_PAPER_A4_WIDTH_MM = 210.0;
  /// <summary>A4 용지 높이(mm).</summary>
  SC_PAPER_A4_HEIGHT_MM = 297.0;

type
  /// <summary>인쇄 권한 판정 결과.</summary>
  TSCPrintGrant = record
    /// <summary>인쇄해도 되는가.</summary>
    Granted: Boolean;
    /// <summary>거부 사유(로그용). 허용일 때는 뜻이 없다.</summary>
    Reason: string;

    /// <summary>허용.</summary>
    /// <returns><c>Granted = True</c> 인 결과.</returns>
    class function Allow: TSCPrintGrant; static;
    /// <summary>거부.</summary>
    /// <param name="AReason">거부 사유 — 로그에 남는다.</param>
    /// <returns><c>Granted = False</c> 인 결과.</returns>
    class function Deny(const AReason: string): TSCPrintGrant; static;
  end;

  /// <summary>출력 직전에 <b>인쇄 권한</b>을 받아 오는 곳.</summary>
  /// <remarks>
  ///   주의: <b>권한 검사는 옵트인이다</b>. 앱이 구현체를 등록하거나
  ///   <see cref="TSCPrintJob.RequireAuthorization"/> 를 켠 경우에만 검사한다 — 아무것도
  ///   지정하지 않은 앱의 종이에는 도장이 찍히지 않는다. 등록하지 않은 것을 거부로 치면
  ///   권한 서버와 상관없는 앱(편집기 따위)의 모든 인쇄에 「미인증 출력」이 박힌다.
  ///   주의: <b>검사를 켠 뒤로는 거부가 기본이다(fail-closed).</b> 권한을 못 얻은 출력에는 고정 문구
  ///   (<see cref="SC_PRINT_UNAUTHORIZED_MARK"/>)가 박힌다 — <b>인쇄 자체를 막지는 않는다.</b>
  ///   막아 버리면 급할 때 아무것도 못 하고, 표시해 두면 그 종이가 어떤 경로로 나왔는지
  ///   나중에도 남는다.
  ///   주의: <b>라이선스·권한 서버 설정을 이 유닛이 알지 않는다.</b> 그 조건이 갖춰졌을 때만
  ///   앱이 구현체를 <b>등록</b>하고, 아니면 등록하지 않는다. 컴포넌트에
  ///   <c>LicenseValid</c> 같은 플래그를 두면 <b>그 플래그를 켜는 것만으로 우회</b>된다.
  ///   주의: <b>싸게 만들거나 스스로 캐시하라.</b> 잡 실행기가 프로세스 단위로 한 번만 묻지만
  ///   (<see cref="TSCPrintJob.ResetAuthorization"/> 로 다시 묻는다), 구현체가 원격 서버를
  ///   부른다면 실패·지연을 스스로 다뤄야 한다 — 여기서 예외를 던지면 <b>거부로 처리</b>된다.
  /// </remarks>
  ISCPrintAuthority = interface
    ['{3F5A9C21-7E64-4B08-A1D3-6C90E2B75418}']
    /// <summary>이 출력을 해도 되는지 판정한다.</summary>
    /// <param name="ATitle">문서 제목 — 감사 기록용.</param>
    /// <returns>허용 여부와 거부 사유.</returns>
    function AcquirePrintGrant(const ATitle: string): TSCPrintGrant;
  end;

  /// <summary>지면 위에 비스듬히 찍는 도장 문구('초안'·'대외비'·'사본' 따위).</summary>
  /// <remarks>
  ///   주의: <b>그리는 코드는 여기 하나뿐이다.</b> 인쇄 파이프라인
  ///   (<see cref="TSCPrintJob.RenderPageToDC"/>)이 페이지를 그린 뒤 자동으로 부르고,
  ///   자기 경로로 굽는 내보내기도 <see cref="Draw"/> 를 그대로 부르면 된다.
  ///   파이프라인 안쪽에만 두면 <b>인쇄에는 찍히고 내보내기에는 안 찍히는</b> 비대칭이
  ///   생긴다 — 같은 모양의 결함이 실제로 있었다(노드 크기가 지면 경로에만 없었다).
  ///   주의: <b>문서가 아니라 출력에 붙는다.</b> 워터마크는 "이 종이가 어떤 성격인가"를 말하는
  ///   것이라 저장되는 내용이 아니다. 문서에 남겨야 할 표시라면 문서 객체로 넣는다.
  /// </remarks>
  TSCPrintWatermark = record
    /// <summary>찍을 문구. 빈 문자열이면 아무것도 그리지 않는다.</summary>
    Text: string;
    /// <summary>글자색. 기본 회색.</summary>
    Color: TColor;
    /// <summary>불투명도(0~1). 기본 0.12 — 본문을 읽는 데 방해되면 안 된다.</summary>
    Opacity: Single;
    /// <summary>기울기(도). 기본 -45(왼쪽 아래에서 오른쪽 위로).</summary>
    Angle: Single;
    /// <summary>글꼴 가족. 비우면 <c>맑은 고딕</c>.</summary>
    FontFamily: string;
    /// <summary>글자 크기(pt). <c>0</c> 이면 지면 대각선의 3/4 을 채우도록 자동으로 정한다.</summary>
    FontSize: Single;
    /// <summary>굵게. 기본 <c>True</c>.</summary>
    Bold: Boolean;

    /// <summary>기본값(회색 · 12% · -45도 · 자동 크기 · 굵게)에 문구만 얹은 워터마크.</summary>
    /// <param name="AText">찍을 문구.</param>
    /// <returns>바로 쓸 수 있는 워터마크.</returns>
    class function Make(const AText: string): TSCPrintWatermark; static;
    /// <summary>찍을 것이 없는가(문구가 비었거나 완전히 투명한가).</summary>
    /// <returns>그릴 필요가 없으면 <c>True</c>.</returns>
    function  IsEmpty: Boolean;
    /// <summary>지면 한가운데에 문구를 비스듬히 찍는다.</summary>
    /// <param name="ACanvas">그릴 캔버스. 이미 <c>BeginDraw</c> 된 상태여야 한다.</param>
    /// <param name="ARect">지면 사각(논리 좌표). 이 사각의 한가운데에 놓인다.</param>
    /// <remarks>
    ///   주의: <c>DrawText</c> 의 회전은 <b>(AX, AY) 를 고정점</b>으로 삼고 <c>AY</c> 는
    ///   <b>상단</b> 기준이다 — 글자 덩어리의 <b>가운데</b>가 지면 한가운데에 오게 하려면
    ///   고정점을 회전한 만큼 되돌려 잡아야 한다. 그냥 가운데를 넘기면 기울인 글자가
    ///   아래로 처진다.
    /// </remarks>
    procedure Draw(ACanvas: TSCCanvasBase; const ARect: TRectF);
  end;

  /// <summary>한 페이지를 그리는 데 필요한 정보. 좌표는 96DPI 논리 단위다.</summary>
  TSCPrintPageInfo = record
    /// <summary>1부터 시작하는 페이지 번호.</summary>
    PageIndex: Integer;
    /// <summary>전체 페이지 수. <c>PreparePrint</c> 가 돌려준 값이 채워진다.</summary>
    PageCount: Integer;
    /// <summary>종이 전체 영역(논리 단위). 왼쪽 위가 (0,0).</summary>
    PageRect: TRectF;
    /// <summary>여백을 뺀 인쇄 영역(논리 단위). 대부분의 컨트롤은 이 안에만 그리면 된다.</summary>
    ContentRect: TRectF;
    /// <summary>대상 장치 해상도(dpi). 물리 크기를 계산할 때만 쓴다 — 좌표 변환에는 쓰지 않는다.</summary>
    PPI: Integer;
    /// <summary>문서 제목. 머리글에 쓸지는 컨트롤이 정한다.</summary>
    Title: string;
    /// <summary>실제 종이의 폭(mm). 0 이면 모른다 — 그때는 <c>PageRect</c> 가 종이다.</summary>
    /// <remarks>
    ///   주의: 프린터에서 온 지면의 <c>PageRect</c> 는 종이가 아니라 <b>인쇄 가능 영역</b>이다(하드웨어 여백만큼 작다).
    ///   용지 이름·실제 크기를 알려면 이 값을 본다.
    /// </remarks>
    PaperWidthMM: Single;
    /// <summary>실제 종이의 높이(mm). 0 이면 모른다.</summary>
    PaperHeightMM: Single;
    /// <summary>이 지면에 찍을 도장 문구. 잡 설정에서 그대로 실려 온다.</summary>
    /// <remarks>
    ///   주의: <b>옵션이 아니라 지면 정보에 싣는다</b> — 페이지를 그리는
    ///   <c>RenderPageToDC</c> 는 잡 설정을 받지 않는다. 지면 정보는 미리보기·인쇄가
    ///   모두 들고 다니므로 여기에 실으면 두 경로가 저절로 같아진다.
    /// </remarks>
    Watermark: TSCPrintWatermark;
  end;

  /// <summary>
  ///   인쇄할 수 있는 것 — 컨트롤이 구현한다.
  /// </summary>
  ISCPrintable = interface
    ['{6C1E3A94-5D72-4F18-9E30-7A5B2C8D4110}']
    /// <summary>
    ///   주어진 지면에 맞춰 배치를 계산하고 <b>총 페이지 수</b>를 돌려준다.
    /// </summary>
    /// <param name="APage">지면 정보(<c>PageIndex</c>·<c>PageCount</c> 는 아직 의미 없음).</param>
    /// <returns>총 페이지 수. 0 이면 인쇄할 것이 없다.</returns>
    /// <remarks>
    ///   페이지마다 다시 계산하지 않도록 결과를 컨트롤이 들고 있어도 된다 —
    ///   <c>PrintPage</c> 는 항상 이 호출 뒤에 온다.
    /// </remarks>
    function  PreparePrint(const APage: TSCPrintPageInfo): Integer;

    /// <summary>한 페이지를 캔버스에 그린다.</summary>
    /// <param name="ACanvas">그릴 캔버스. 이미 <c>BeginDraw</c> 된 상태다.</param>
    /// <param name="APage">그릴 페이지 정보.</param>
    procedure PrintPage(ACanvas: TSCCanvasBase; const APage: TSCPrintPageInfo);
  end;

  /// <summary>
  ///   <b>제 용지를 아는</b> 문서가 함께 구현하는 선택 계약.
  /// </summary>
  /// <remarks>
  ///   주의: <see cref="ISCPrintable"/> 만으로는 지면 크기를 부르는 쪽이 정한다 — 그리드·
  ///   목록처럼 <b>아무 종이에나 흘러도 되는</b> 것에는 그게 맞다. 그런데 서식 문서는
  ///   반대다: 용지가 <b>문서의 속성</b>이고 mm 단위로 설계된다. 그것을 부르는 쪽이
  ///   정하게 두면 「A4 로 만든 양식을 A4 로 굽는」 것조차 우연이 된다.
  ///   주의: <b>구현은 선택이다.</b> 구현하지 않으면 A4 가 쓰인다.
  ///   주의: <b>프린터 인쇄에는 쓰이지 않는다</b> — 종이는 프린터에 든 것이 정한다.
  ///   이 계약은 지면을 <b>우리가 짓는</b> 경로(PDF·이미지 내보내기)의 것이다.
  /// </remarks>
  ISCPrintPaper = interface
    ['{2F5A7C31-9B44-4D6E-8A10-6C3D5E9F2B77}']
    /// <summary>이 문서가 원하는 용지 크기(mm).</summary>
    /// <param name="AWidthMM">용지 너비(mm).</param>
    /// <param name="AHeightMM">용지 높이(mm).</param>
    /// <returns>정해진 용지가 있으면 <c>True</c>. <c>False</c> 면 부르는 쪽이 정한다.</returns>
    function GetPaperSizeMM(out AWidthMM, AHeightMM: Single): Boolean;
  end;

  /// <summary>인쇄 여백·제목 등 잡 설정.</summary>
  TSCPrintOptions = record
    /// <summary>사방 여백(mm). 기본 12.7mm(0.5인치).</summary>
    MarginMM: Single;
    /// <summary>문서 제목. 페이지 정보로 전달된다.</summary>
    Title: string;
    /// <summary>이번 출력의 <b>상태</b>를 나타내는 도장('초안'·'사본'·'무효').</summary>
    /// <remarks>
    ///   주의: <b>정책 도장은 여기 두지 않는다.</b> 이 값은 부르는 쪽이 매번 채워 넣는 것이라
    ///   인쇄·미리보기·내보내기 중 <b>한 군데만 빠뜨리면 거기서 도장이 사라진다</b> —
    ///   끌 수 있는 '대외비' 는 보호 장치가 아니다. 기관·프로그램이 강제하는 문구는
    ///   <see cref="TSCPrintJob.PolicyWatermark"/> 에 세운다.
    ///   주의: 둘 다 있으면 <b>정책이 이긴다</b> — 한 지면에 도장 둘을 겹치면 둘 다 못 읽는다.
    /// </remarks>
    Watermark: TSCPrintWatermark;
    /// <summary>인쇄 전에 어느 프린터로 보낼지 물을지. 기본 <c>True</c>.</summary>
    /// <remarks>
    ///   주의: <b>기본이 켜짐이다.</b> 끄면 <b>기본 프린터</b>로 곧장 나간다 — 기본이
    ///   'Microsoft Print to PDF' 인 컴퓨터에서는 '인쇄' 가 조용히 PDF 저장 대화상자로
    ///   바뀐다. 인쇄는 되돌릴 수 없는 바깥 동작이라 무엇으로 나가는지 확인할
    ///   기회가 기본이어야 한다. 배치 출력처럼 물으면 안 되는 자리에서만 끈다.
    ///   주의: <b>물어보는 자리는 <c>Print</c> 한 곳뿐이다.</b> 진입점마다(셸 메뉴·미리보기
    ///   단추·그리드 인쇄) 각자 묻게 두면 한 곳만 고쳐져 <b>어떤 길로 갔느냐에 따라</b> 묻기도
    ///   하고 안 묻기도 한다 — 실제로 셸 메뉴만 묻고 미리보기 단추는 묻지 않았다.
    /// </remarks>
    ConfirmPrinter: Boolean;
    /// <summary>인쇄할 첫 쪽(1부터). 0 이면 처음부터.</summary>
    FromPage: Integer;
    /// <summary>인쇄할 마지막 쪽. 0 이면 끝까지.</summary>
    ToPage: Integer;
    /// <summary>매수. 1 이상.</summary>
    Copies: Integer;
    /// <summary>한 부씩(1·2·3, 1·2·3) 인쇄할지. False 면 쪽마다 매수만큼(1·1, 2·2, 3·3).</summary>
    Collate: Boolean;
    /// <summary>기본값을 채운 옵션.</summary>
    class function Default: TSCPrintOptions; static;
  end;

  /// <summary>
  ///   인쇄 백엔드 — 문서를 통째로 인쇄하고 <b>실제로 출력한 페이지 수</b>를 돌려준다.
  /// </summary>
  /// <remarks>0 을 돌려주면 "아무것도 출력하지 않았다"는 뜻이며, 그때만 다음 백엔드로
  ///   넘어간다. 한 장이라도 나갔으면 되돌릴 수 없으므로 재시도하지 않는다.</remarks>
  TSCPrintBackend = function(const ADoc: ISCPrintable;
    const AOptions: TSCPrintOptions): Integer;

  /// <summary>
  ///   인쇄 잡 실행기 — 프린터로 보내거나, 한 페이지를 비트맵으로 뽑는다.
  /// </summary>
  TSCPrintJob = class
  strict private
    class function BuildPageInfo(APxW, APxH, APPI: Integer;
      const AOptions: TSCPrintOptions): TSCPrintPageInfo; static;
    class var FAuthority: ISCPrintAuthority;
    /// 주의: 프로세스 단위 캐시 — 미리보기는 배율이 바뀔 때마다 지면 정보를 다시 만든다.
    /// 캐시하지 않으면 확대할 때마다 권한 서버를 부르게 된다.
    class var FGrantChecked: Boolean;
    class var FGrantResult: Boolean;
    class var FPolicyWatermark: TSCPrintWatermark;
    class var FRequireAuthorization: Boolean;
    class var FVectorBackend: TSCPrintBackend;

    class function GetPolicyWatermark: TSCPrintWatermark; static;
    class procedure SetPolicyWatermark(const AValue: TSCPrintWatermark); static;
  public
    /// <summary>인쇄 권한을 받아 올 구현체를 등록합니다.</summary>
    /// <param name="AAuthority">구현체. <c>nil</c> 이면 등록을 해제합니다(검사가 켜져 있으면 = 거부).</param>
    /// <remarks>
    ///   주의: <b>라이선스가 유효하고 권한 서버를 쓰기로 설정된 경우에만</b> 앱이 부른다.
    ///   등록하지 않으면 <see cref="IsPrintAuthorized"/> 가 늘 <c>False</c> 다.
    ///   주의: 구현체를 넘기면 <see cref="RequireAuthorization"/> 도 켜진다 — 등록이 곧 옵트인이다.
    ///   <c>nil</c> 로 해제해도 <b>끄지는 않는다</b>: 해제는 「권한을 잃었다」이지 「검사를
    ///   그만둔다」가 아니다.
    ///   주의: 등록하면 캐시가 지워진다 — 다음 출력에서 새로 묻는다.
    /// </remarks>
    class procedure RegisterAuthority(const AAuthority: ISCPrintAuthority);

    /// <summary>이번 프로세스에서 인쇄 권한을 얻었는가(한 번 묻고 기억한다).</summary>
    /// <param name="ATitle">문서 제목 — 구현체에 그대로 넘긴다.</param>
    /// <returns>허용이면 <c>True</c>. 구현체가 없으면 언제나 <c>False</c>.</returns>
    /// <remarks>
    ///   주의: 구현체가 예외를 던지면 <b>거부</b>로 본다 — 권한 서버가 죽었을 때 조용히
    ///   통과시키면 그것이 곧 우회 수단이 된다.
    /// </remarks>
    class function  IsPrintAuthorized(const ATitle: string): Boolean;

    /// <summary>기억해 둔 권한 판정을 지웁니다 — 다음 출력에서 다시 묻습니다.</summary>
    /// <remarks>로그인·라이선스 갱신처럼 판정이 달라질 만한 일이 생기면 부른다.</remarks>
    class procedure ResetAuthorization;

    /// <summary>
    ///   기관·프로그램이 <b>강제하는</b> 도장 문구('대외비'·기관명 따위). 프로세스 전체에
    ///   적용되며, 인쇄·미리보기·내보내기 어느 경로에서도 빠지지 않는다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>잡 설정이 아니라 여기 둔다.</b> 옵션으로 두면 부르는 쪽이 매번 채워야 하고,
    ///   진입점 하나만 빠뜨려도 그 길로는 도장 없이 나간다 — 실제로 같은 모양의 결함이
    ///   둘 있었다(노드 크기가 지면 경로에만 없었고, 프린터 확인이 미리보기에만 없었다).
    ///   주의: <b><see cref="TSCPrintOptions.Watermark"/> 를 이긴다.</b> 한 지면에 도장을 둘
    ///   겹치면 둘 다 못 읽는다. 사용자가 고른 '초안' 이 밀려나면 그 사실을 로그로 남긴다.
    ///   주의: <b>내보내기도 이것을 물어야 한다</b> — 인쇄만 막고 PNG 내보내기가 뚫려 있으면
    ///   정책으로서 뜻이 없다. 자기 경로로 굽는 쪽은
    ///   <see cref="EffectiveWatermark"/> 로 지금 찍어야 할 도장을 받는다.
    ///   주의: 같은 프로세스 안의 코드는 이 값을 지울 수 있다 — 컴포넌트가 보장하는 것은
    ///   "기본 경로가 옳게 동작한다" 까지다. 진짜 강제는 이 값을 <b>어디서 읽어 세우는가</b>
    ///   (레지스트리·서명된 정책 파일)의 문제다.
    /// </remarks>
    class property PolicyWatermark: TSCPrintWatermark read GetPolicyWatermark
      write SetPolicyWatermark;

    /// <summary>인쇄 권한을 검사해, 얻지 못한 출력에 「미인증 출력」을 찍을지. 기본 <c>False</c>.</summary>
    /// <remarks>
    ///   주의: <b>옵트인이다.</b> 켜지 않으면 권한을 묻지 않고 도장도 찍지 않는다.
    ///   <see cref="RegisterAuthority"/> 에 구현체를 넘기면 저절로 켜진다. 구현체 없이 켜면
    ///   모든 출력이 미인증이다 — 「권한 서버를 쓰는 제품인데 아직 연결 전」을 표시할 때 쓴다.
    /// </remarks>
    class property RequireAuthorization: Boolean read FRequireAuthorization write FRequireAuthorization;

    /// <summary>이 잡에 실제로 찍힐 도장을 돌려준다(정책이 있으면 정책).</summary>
    /// <param name="AOptions">잡 설정.</param>
    /// <returns>찍을 도장. 찍을 것이 없으면 <c>IsEmpty</c> 가 True 인 값.</returns>
    /// <remarks>
    ///   주의: 자기 경로로 굽는 내보내기가 부른다 — 인쇄 파이프라인은 이미 이 규칙을 따른다.
    /// </remarks>
    class function EffectiveWatermark(const AOptions: TSCPrintOptions): TSCPrintWatermark; static;

    /// <summary>
    ///   벡터 인쇄 백엔드를 등록합니다. 등록되면 <see cref="Print"/> 가 이것을 먼저 시도합니다.
    /// </summary>
    /// <param name="ABackend">백엔드 함수. nil 이면 등록을 해제합니다.</param>
    /// <remarks>
    ///   주의: <c>SCPrintD2D</c> 가 자기 <c>initialization</c> 에서 등록한다 — 이 유닛이
    ///   <c>SCPrintD2D</c> 를 <c>uses</c> 하면 순환이 되므로 방향을 뒤집은 것이다.
    ///   등록하지 않으면 래스터 경로만 쓴다.
    /// </remarks>
    class procedure RegisterVectorBackend(ABackend: TSCPrintBackend);

    /// <summary>
    ///   현재 기본 프린터의 지면으로 <see cref="TSCPrintPageInfo"/> 를 만든다.
    /// </summary>
    /// <param name="AOptions">여백·제목.</param>
    /// <returns>페이지 정보(<c>PageIndex</c>=1, <c>PageCount</c>=0).</returns>
    /// <remarks>프린터가 없으면 A4 300dpi 를 가정한다 — 미리보기만 보려는 경우를 막지 않는다.</remarks>
    class function  PageInfoFromPrinter(const AOptions: TSCPrintOptions): TSCPrintPageInfo;

    /// <summary>주어진 <b>장치 컨텍스트</b>의 지면으로 인쇄 정보를 만듭니다.</summary>
    /// <param name="ADC">프린터 DC. 0 이면 가정 지면(A4 상당)을 씁니다.</param>
    /// <param name="AOptions">여백·제목·워터마크 설정.</param>
    /// <returns>그리는 쪽에 넘길 지면 정보.</returns>
    /// <remarks>
    ///   주의: <see cref="PageInfoFromPrinter"/> 는 <b>현재 선택된</b> 프린터를 읽는다.
    ///   PDF 로 굽는 것처럼 자기 DC 를 직접 만들어 쓰는 경로는 그 DC 의 해상도·크기를
    ///   따라야 하므로 이쪽을 쓴다.
    /// </remarks>
    class function  PageInfoFromDC(ADC: HDC; const AOptions: TSCPrintOptions): TSCPrintPageInfo;

    /// <summary><b>알고 있는 용지 크기(mm)</b>로 지면 정보를 만듭니다.</summary>
    /// <param name="AWidthMM">용지 너비(mm). 0 이하면 A4.</param>
    /// <param name="AHeightMM">용지 높이(mm). 0 이하면 A4.</param>
    /// <param name="AOptions">여백·제목·워터마크 설정.</param>
    /// <param name="APPI">환산에 쓸 해상도. 0(기본)이면 기본 인쇄 해상도를 씁니다.</param>
    /// <returns>그리는 쪽에 넘길 지면 정보.</returns>
    /// <remarks>
    ///   주의: PDF·이미지처럼 <b>지면을 우리가 짓는</b> 경로용이다. 프린터로 보낼 때는
    ///   종이를 프린터가 정하므로 <see cref="PageInfoFromPrinter"/> 를 쓴다.
    ///   주의: 크기가 0 이하이면 A4 로 되돌린다 — 잘못된 값으로 0×0 지면을 만드는 것보다 낫다.
    /// </remarks>
    class function  PageInfoFromPaperMM(AWidthMM, AHeightMM: Single;
      const AOptions: TSCPrintOptions; APPI: Integer = 0): TSCPrintPageInfo;

    /// <summary>장치 픽셀·해상도로 지면 정보를 직접 만듭니다.</summary>
    /// <param name="APxW">지면 너비(장치 픽셀).</param>
    /// <param name="APxH">지면 높이(장치 픽셀).</param>
    /// <param name="APPI">그 픽셀의 해상도(dpi).</param>
    /// <param name="AOptions">여백·제목·워터마크 설정.</param>
    /// <returns>그리는 쪽에 넘길 지면 정보.</returns>
    /// <remarks>주의: 크기·해상도가 0 이하이면 A4 기본값으로 되돌린다.</remarks>
    class function  PageInfoFromPixels(APxW, APxH, APPI: Integer;
      const AOptions: TSCPrintOptions): TSCPrintPageInfo;

    /// <summary>문서에 맞는 지면 정보를 만듭니다 — <b>문서가 제 용지를 알면 그것을 씁니다</b>.</summary>
    /// <param name="ADoc">그릴 문서.</param>
    /// <param name="AOptions">여백·제목·워터마크 설정.</param>
    /// <returns>지면 정보. 문서가 용지를 모르면 A4.</returns>
    /// <remarks>
    ///   주의: <b>지면을 우리가 짓는 경로는 전부 이것을 부른다</b>(지금은 PDF 내보내기).
    ///   진입점마다 각자 지면을 지으면 <b>같은 문서가 길에 따라 다른 크기로</b> 나온다.
    ///   주의: 문서는 <see cref="ISCPrintPaper"/> 를 함께 구현해 용지를 알린다. 구현하지
    ///   않으면 A4 다.
    /// </remarks>
    class function  PageInfoForDoc(const ADoc: ISCPrintable;
      const AOptions: TSCPrintOptions): TSCPrintPageInfo;

    /// <summary>
    ///   한 페이지를 D2D 오프스크린에 그려 GDI DC 로 blit 한다(인쇄·미리보기 공용).
    /// </summary>
    /// <param name="ADoc">그릴 문서.</param>
    /// <param name="APage">페이지 정보.</param>
    /// <param name="ADC">대상 GDI DC(프린터 DC 또는 화면/비트맵 DC).</param>
    /// <returns>그려서 blit 했으면 True.</returns>
    class function  RenderPageToDC(const ADoc: ISCPrintable; const APage: TSCPrintPageInfo;
      ADC: HDC): Boolean; overload;

    /// <summary>
    ///   한 페이지를 <b>지정한 해상도</b>로 그려 GDI DC 로 blit 한다.
    /// </summary>
    /// <param name="ADoc">그릴 문서.</param>
    /// <param name="APage">페이지 정보.</param>
    /// <param name="ADC">대상 GDI DC.</param>
    /// <param name="ARenderPPI">렌더 해상도(DPI). <c>APage.PPI</c> 와 달라도 된다.</param>
    /// <returns>그려서 blit 했으면 True.</returns>
    /// <remarks>
    ///   주의: <b>배치는 해상도에 좌우되지 않는다</b> — 페이지네이션과 그리기는 전부
    ///   <c>PageRect</c>/<c>ContentRect</c> 의 96DPI 논리 단위로 하고, 해상도는 캔버스
    ///   확대에만 쓰인다. 그래서 미리보기를 <b>화면 해상도</b>로 그려도 종이와 배치가 같다.
    ///
    ///   미리보기가 이것을 쓰는 이유: 프린터 해상도(600dpi)로 구워 화면 크기로 줄이면
    ///   6:1 축소가 되는데, D2D 의 비트맵 보간은 <c>LINEAR</c>(2×2 탭)라 가는 획이
    ///   샘플링에서 빠져 <b>글자가 거칠어진다</b>. 화면 크기로 그리면 DirectWrite 가
    ///   그 크기에서 안티에일리어싱하므로 화면 렌더와 같은 선명도가 나온다.
    /// </remarks>
    class function  RenderPageToDC(const ADoc: ISCPrintable; const APage: TSCPrintPageInfo;
      ADC: HDC; ARenderPPI: Single): Boolean; overload;
    /// <summary>
    ///   실제로 낼 쪽 번호의 차례 — 범위·매수·한 부씩을 반영한다. 두 인쇄 경로(래스터·벡터)가 같이 쓴다.
    /// </summary>
    /// <param name="ACount">문서의 쪽 수.</param>
    /// <param name="AOptions">범위·매수·한 부씩.</param>
    /// <returns>1 부터 센 쪽 번호의 차례.</returns>
    /// <summary>
    ///   프린터의 물리 용지 정보로 지면을 고친다 — 용지 크기(mm)를 싣고, 여백을 종이 가장자리부터 다시 잡는다.
    /// </summary>
    /// <param name="AInfo">인쇄 가능 영역으로 만든 지면.</param>
    /// <param name="APhysW">종이 폭(장치 px, PHYSICALWIDTH). 0 이면 고치지 않는다.</param>
    /// <param name="APhysH">종이 높이(PHYSICALHEIGHT).</param>
    /// <param name="AOffX">인쇄 가능 영역의 왼쪽 오프셋(PHYSICALOFFSETX).</param>
    /// <param name="AOffY">위쪽 오프셋(PHYSICALOFFSETY).</param>
    /// <param name="APPIX">가로 해상도(LOGPIXELSX).</param>
    /// <param name="APPIY">세로 해상도(LOGPIXELSY).</param>
    /// <param name="AMarginMM">종이 가장자리부터의 여백(mm).</param>
    class procedure ApplyPhysicalPaper(var AInfo: TSCPrintPageInfo; APhysW, APhysH, AOffX, AOffY,
      APPIX, APPIY: Integer; AMarginMM: Single); static;
    class function  PageSequence(ACount: Integer; const AOptions: TSCPrintOptions): TArray<Integer>; static;

    /// <summary>문서를 기본 프린터로 인쇄한다.</summary>
    /// <param name="ADoc">인쇄할 문서.</param>
    /// <param name="AOptions">여백·제목.</param>
    /// <returns>인쇄한 페이지 수. 0 이면 인쇄할 것이 없었다.</returns>
    /// <exception cref="Exception">인쇄 실패는 삼키지 않고 호출자에게 전파한다.</exception>
    /// <remarks>
    ///   벡터 백엔드(<see cref="RegisterVectorBackend"/>)가 등록돼 있으면 먼저 시도하고,
    ///   그것이 <b>한 장도 못 냈을 때만</b> 래스터 경로로 내려온다.
    /// </remarks>
    class function  Print(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions): Integer;

    /// <summary>래스터 경로로만 인쇄한다(벡터 백엔드를 건너뛴다).</summary>
    /// <param name="ADoc">인쇄할 문서.</param>
    /// <param name="AOptions">여백·제목.</param>
    /// <returns>인쇄한 페이지 수.</returns>
    /// <remarks>두 경로의 출력을 비교할 때 쓴다.</remarks>
    class function  PrintRaster(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions): Integer;
  end;

resourcestring
  SPrintPageRenderFailedBeginDrawRejected = '인쇄 페이지 렌더 실패 — BeginDraw 거부';
  SPrintNoPermissionProviderUnverified = '인쇄 권한 구현체가 없어 미인증으로 출력합니다';
  SPrintPermissionDeniedFormat = '인쇄 권한 거부: %s';
  SPrintPermissionQueryFailedFormat = '인쇄 권한 조회 실패 — 미인증으로 처리합니다 (%s: %s)';
  SPrintPolicyWatermarkSetFormat = '정책 워터마크 설정: %s';
  SPrintPolicyWatermarkOverridesJobFormat = '정책 워터마크(%s)가 잡 워터마크(%s)를 대신합니다';

implementation

{$REGION 'uses'}
uses
  System.Math,
  Vcl.Printers,
  SCD2DBitmap,
  SCLog,
  SCPrintDialog,    { SCPrintConfirmPrinter — 인쇄 직전에 어느 프린터로 보낼지 묻는다 }
  SCLang;
{$ENDREGION}

const
  { 워터마크 자동 크기를 잴 때 쓰는 기준 글자 크기 — 이 크기로 한 번 재고 비례로 키운다. }
  CWatermarkRefSize = 100;

  { 기본 인쇄 해상도 — 프린터를 모를 때 지면을 이 해상도의 픽셀로 셈한다. }
  CFallbackPPI = 300;
  CLogicalPPI = 96;

  { 주의: 기본 지면은 <b>A4</b> 다 — 픽셀 수를 박지 않고 공개 상수에서 계산한다.
    (210mm / 25.4 × 300 = 2480.3, 297mm / 25.4 × 300 = 3507.9) }
  CFallbackPageWpx = Round(SC_PAPER_A4_WIDTH_MM / 25.4 * CFallbackPPI);
  CFallbackPageHpx = Round(SC_PAPER_A4_HEIGHT_MM / 25.4 * CFallbackPPI);

{$REGION 'TSCPrintOptions'}

{$REGION 'TSCPrintWatermark'}

class function TSCPrintWatermark.Make(const AText: string): TSCPrintWatermark;
begin
  Result := Default(TSCPrintWatermark);
  Result.Text := AText;
  Result.Color := TColors.Gray;
  Result.Opacity := 0.12;
  Result.Angle := -45;
  Result.FontFamily := '';
  Result.FontSize := 0;
  Result.Bold := True;
end;

function TSCPrintWatermark.IsEmpty: Boolean;
begin
  Result := (Trim(Text) = '') or (Opacity <= 0);
end;

procedure TSCPrintWatermark.Draw(ACanvas: TSCCanvasBase; const ARect: TRectF);
begin
  if not Assigned(ACanvas) or IsEmpty or ARect.IsEmpty then
  begin
    Exit;
  end;

  var LFamily := FontFamily;
  if LFamily = '' then
  begin
    LFamily := '맑은 고딕';
  end;

  var LSize := FontSize;
  if LSize <= 0 then
  begin
    { 주의: 기준 크기로 한 번 재서 비례로 키운다 — 지면 크기·문구 길이가 제각각이라 숫자를
      박을 수 없다. 대각선의 3/4 을 채우면 A4 세로·가로 어느 쪽에서도 여백이 남는다. }
    ACanvas.SetFont(LFamily, CWatermarkRefSize, Bold);
    var LRefW := ACanvas.MeasureText(Text).cx;
    if LRefW <= 0 then
    begin
      Exit;
    end;

    var LDiag := Sqrt(Sqr(ARect.Width) + Sqr(ARect.Height));
    LSize := CWatermarkRefSize * (LDiag * 0.75) / LRefW;
  end;

  LSize := Min(Max(LSize, 6), 400);
  ACanvas.SetFont(LFamily, LSize, Bold);

  var LExtent := ACanvas.MeasureText(Text);

  { 회전 고정점을 되잡는다 — 글자 덩어리의 가운데는 고정점에서 (0, 높이/2) 아래에 있고,
    각 θ 로 돌면 그 점이 (-h/2·sinθ, h/2·cosθ) 로 간다. 그만큼 빼면 가운데가 지면
    한가운데에 놓인다. }
  var LRad := DegToRad(Angle);
  var LHalfH := LExtent.cy * 0.5;
  var LCenter := ARect.CenterPoint;

  ACanvas.DrawText(Text, LCenter.X + LHalfH * Sin(LRad), LCenter.Y - LHalfH * Cos(LRad),
    SCToArgb(Color, Min(Max(Opacity, 0), 1)), staCenter, Angle);
end;

{$ENDREGION}

class function TSCPrintOptions.Default: TSCPrintOptions;
begin
  Result.MarginMM := 12.7;   { 0.5 inch }
  Result.ConfirmPrinter := True;
  { 주의: <c>Default(TSCPrintWatermark)</c> 로 적을 수 없다 — 이 메서드 이름이 <c>Default</c> 라
    컴파일러가 내장 함수 대신 <b>자기 자신</b>으로 해석한다(E2034). 빈 문구로 만든다. }
  Result.Watermark := TSCPrintWatermark.Make('');
  Result.Title := '';
  Result.FromPage := 0;
  Result.ToPage := 0;
  Result.Copies := 1;
  Result.Collate := True;
end;

{$ENDREGION}

{$REGION 'TSCPrintJob'}

class function TSCPrintJob.PageInfoFromDC(ADC: HDC;
  const AOptions: TSCPrintOptions): TSCPrintPageInfo;
begin
  var LPxW := CFallbackPageWpx;
  var LPxH := CFallbackPageHpx;
  var LPPI := CFallbackPPI;

  if ADC <> 0 then
  begin
    LPxW := Winapi.Windows.GetDeviceCaps(ADC, HORZRES);
    LPxH := Winapi.Windows.GetDeviceCaps(ADC, VERTRES);
    LPPI := Winapi.Windows.GetDeviceCaps(ADC, LOGPIXELSY);

    { 주의: 가로·세로 해상도가 다른 프린터가 있다 — 한 해상도(세로)로 환산하므로 가로 픽셀을 세로 해상도로 맞춘다. }
    var LPPIX := Winapi.Windows.GetDeviceCaps(ADC, LOGPIXELSX);
    if (LPPIX > 0) and (LPPI > 0) and (LPPIX <> LPPI) then
    begin
      LPxW := Round(LPxW * LPPI / LPPIX);
    end;
  end;

  Result := BuildPageInfo(LPxW, LPxH, LPPI, AOptions);

  if ADC <> 0 then
  begin
    ApplyPhysicalPaper(Result,
      Winapi.Windows.GetDeviceCaps(ADC, PHYSICALWIDTH), Winapi.Windows.GetDeviceCaps(ADC, PHYSICALHEIGHT),
      Winapi.Windows.GetDeviceCaps(ADC, PHYSICALOFFSETX), Winapi.Windows.GetDeviceCaps(ADC, PHYSICALOFFSETY),
      Winapi.Windows.GetDeviceCaps(ADC, LOGPIXELSX), LPPI, AOptions.MarginMM);
  end;
end;

class procedure TSCPrintJob.ApplyPhysicalPaper(var AInfo: TSCPrintPageInfo; APhysW, APhysH, AOffX, AOffY,
  APPIX, APPIY: Integer; AMarginMM: Single);
begin
  { 화면·메타파일처럼 종이가 없는 장치는 0 을 돌려준다 — 그때는 지면 = 종이다. }
  if (APhysW <= 0) or (APhysH <= 0) or (APPIX <= 0) or (APPIY <= 0) then
  begin
    Exit;
  end;

  AInfo.PaperWidthMM := APhysW / APPIX * 25.4;
  AInfo.PaperHeightMM := APhysH / APPIY * 25.4;

  { 주의: 여백은 <b>종이 가장자리</b>부터 잰다 — 그리는 원점은 인쇄 가능 영역의 모서리라, 지면 기준으로 여백을 빼면 실제
    종이 여백이 하드웨어 여백(대개 4mm 남짓)만큼 더 커졌다. 하드웨어 여백보다 작은 여백은 인쇄 가능 영역의 끝까지다. }
  var LMargin := Max(0, AMarginMM) / 25.4 * CLogicalPPI;
  var LOffX := AOffX * CLogicalPPI / APPIX;
  var LOffY := AOffY * CLogicalPPI / APPIY;
  var LPaperW := APhysW * CLogicalPPI / APPIX;
  var LPaperH := APhysH * CLogicalPPI / APPIY;
  LMargin := Min(LMargin, Min(LPaperW, LPaperH) / 3);

  var LPage := AInfo.PageRect;
  AInfo.ContentRect := RectF(
    Max(LPage.Left, LMargin - LOffX),
    Max(LPage.Top, LMargin - LOffY),
    Min(LPage.Right, LPaperW - LMargin - LOffX),
    Min(LPage.Bottom, LPaperH - LMargin - LOffY));
end;

class function TSCPrintJob.PageInfoFromPixels(APxW, APxH, APPI: Integer;
  const AOptions: TSCPrintOptions): TSCPrintPageInfo;
begin
  { BuildPageInfo 가 0 이하를 A4·기본 해상도로 되돌린다 — 판정을 한 곳에만 둔다. }
  Result := BuildPageInfo(APxW, APxH, APPI, AOptions);
end;

class function TSCPrintJob.PageInfoFromPaperMM(AWidthMM, AHeightMM: Single;
  const AOptions: TSCPrintOptions; APPI: Integer): TSCPrintPageInfo;
begin
  var LPPI := APPI;
  if LPPI <= 0 then
  begin
    LPPI := CFallbackPPI;
  end;

  var LW := AWidthMM;
  var LH := AHeightMM;
  if (LW <= 0) or (LH <= 0) then
  begin
    LW := SC_PAPER_A4_WIDTH_MM;
    LH := SC_PAPER_A4_HEIGHT_MM;
  end;

  Result := BuildPageInfo(Round(LW / 25.4 * LPPI), Round(LH / 25.4 * LPPI), LPPI, AOptions);
end;

class function TSCPrintJob.PageInfoForDoc(const ADoc: ISCPrintable;
  const AOptions: TSCPrintOptions): TSCPrintPageInfo;
var
  LPaper: ISCPrintPaper;
  LWidthMM: Single;
  LHeightMM: Single;
begin
  { 문서가 제 용지를 알면 그것이 이긴다. 모르면 A4. }
  if Assigned(ADoc) and Supports(ADoc, ISCPrintPaper, LPaper)
    and LPaper.GetPaperSizeMM(LWidthMM, LHeightMM) then
  begin
    Result := PageInfoFromPaperMM(LWidthMM, LHeightMM, AOptions);

    Exit;
  end;

  Result := PageInfoFromPaperMM(SC_PAPER_A4_WIDTH_MM, SC_PAPER_A4_HEIGHT_MM, AOptions);
end;

class function TSCPrintJob.PageInfoFromPrinter(const AOptions: TSCPrintOptions): TSCPrintPageInfo;
begin
  var LPxW := CFallbackPageWpx;
  var LPxH := CFallbackPageHpx;
  var LPPI := CFallbackPPI;

  try
    if Vcl.Printers.Printer.Printers.Count > 0 then
    begin
      LPxW := Vcl.Printers.Printer.PageWidth;
      LPxH := Vcl.Printers.Printer.PageHeight;
      LPPI := Winapi.Windows.GetDeviceCaps(Vcl.Printers.Printer.Handle, LOGPIXELSY);
    end;
  except
    { 프린터 조회 실패가 미리보기를 막을 이유는 없다 — 가정 지면으로 계속한다. }
  end;

  Result := BuildPageInfo(LPxW, LPxH, LPPI, AOptions);
end;

{ 장치 픽셀·해상도에서 지면 정보를 만든다 — 프린터에서 읽든 DC 에서 읽든 <b>여기</b>서
  같은 규칙으로 계산한다(여백 환산·1/3 제한·워터마크 정책). }
class function TSCPrintJob.BuildPageInfo(APxW, APxH, APPI: Integer;
  const AOptions: TSCPrintOptions): TSCPrintPageInfo;
begin
  Result := Default(TSCPrintPageInfo);

  var LPxW := APxW;
  var LPxH := APxH;
  var LPPI := APPI;

  if (LPxW <= 0) or (LPxH <= 0) then
  begin
    LPxW := CFallbackPageWpx;
    LPxH := CFallbackPageHpx;
  end;

  if LPPI <= 0 then
  begin
    LPPI := CFallbackPPI;
  end;

  { 주의: 장치 픽셀을 96DPI 논리 단위로 환산해 넘긴다 — 컨트롤은 화면에 그릴 때와 같은
    좌표계로 그리면 되고, 확대는 캔버스(TSCD2DBitmapCanvas 의 Dpi)가 맡는다. }
  var LLogW := LPxW * CLogicalPPI / LPPI;
  var LLogH := LPxH * CLogicalPPI / LPPI;

  { 여백(mm) → 논리 단위. 1 inch = 25.4mm = 96 논리 px. }
  var LMargin := Max(0, AOptions.MarginMM) / 25.4 * CLogicalPPI;

  { 여백이 지면을 삼키면 아무것도 그릴 수 없다 — 지면의 1/3 로 제한한다. }
  LMargin := Min(LMargin, Min(LLogW, LLogH) / 3);

  Result.PageIndex := 1;
  Result.PageCount := 0;
  Result.PPI := LPPI;
  Result.Title := AOptions.Title;
  { 주의: 지면 정보에 실어 보낸다 — 그리는 쪽(RenderPageToDC)은 잡 설정을 받지 않는다.
    정책이 세워져 있으면 그것이 이긴다(EffectiveWatermark). }
  Result.Watermark := EffectiveWatermark(AOptions);
  Result.PageRect := RectF(0, 0, LLogW, LLogH);
  Result.ContentRect := RectF(LMargin, LMargin, LLogW - LMargin, LLogH - LMargin);
end;

class function TSCPrintJob.RenderPageToDC(const ADoc: ISCPrintable;
  const APage: TSCPrintPageInfo; ADC: HDC): Boolean;
begin
  Result := RenderPageToDC(ADoc, APage, ADC, APage.PPI);
end;

class function TSCPrintJob.RenderPageToDC(const ADoc: ISCPrintable;
  const APage: TSCPrintPageInfo; ADC: HDC; ARenderPPI: Single): Boolean;
begin
  Result := False;

  if not Assigned(ADoc) or (ADC = 0) or (ARenderPPI <= 0) then
  begin
    Exit;
  end;

  var LScale := ARenderPPI / CLogicalPPI;
  var LPxW := Max(1, Round(APage.PageRect.Width * LScale));
  var LPxH := Max(1, Round(APage.PageRect.Height * LScale));

  { 주의: 캔버스는 장치 픽셀 크기로 만들되 Dpi 를 함께 준다 — 그러면 그리기는 논리 좌표
    그대로이고 D2D 가 알아서 확대해 렌더한다(텍스트도 벡터 품질로 커진다). }
  var LCanvas := TSCD2DBitmapCanvas.Create(LPxW, LPxH, ARenderPPI);
  try
    if not LCanvas.BeginDraw then
    begin
      TSCLog.Instance.Warn(SRes(@SPrintPageRenderFailedBeginDrawRejected), 'PRINT');

      Exit;
    end;

    try
      { 종이는 흰색에서 시작한다. 투명으로 두면 프린터 DC 에 blit 할 때 배경이 검게 나온다. }
      LCanvas.Clear(TSCColor.FromARGB($FF, $FF, $FF, $FF));
      ADoc.PrintPage(LCanvas, APage);

      { 주의: 문서를 그린 <b>뒤</b>에 얹는다 — 먼저 그리면 본문에 덮여 보이지 않는다.
        여백을 뺀 안쪽이 아니라 <b>지면 전체</b> 한가운데에 놓는다. }
      APage.Watermark.Draw(LCanvas, APage.PageRect);
    finally
      LCanvas.EndDraw;
    end;

    LCanvas.BlitToDC(ADC);
    Result := True;
  finally
    LCanvas.Free;
  end;
end;

{$REGION 'TSCPrintGrant'}

class function TSCPrintGrant.Allow: TSCPrintGrant;
begin
  Result.Granted := True;
  Result.Reason := '';
end;

class function TSCPrintGrant.Deny(const AReason: string): TSCPrintGrant;
begin
  Result.Granted := False;
  Result.Reason := AReason;
end;

{$ENDREGION}

class procedure TSCPrintJob.RegisterAuthority(const AAuthority: ISCPrintAuthority);
begin
  FAuthority := AAuthority;

  if Assigned(AAuthority) then
  begin
    FRequireAuthorization := True;
  end;

  ResetAuthorization;
end;

class procedure TSCPrintJob.ResetAuthorization;
begin
  FGrantChecked := False;
  FGrantResult := False;
end;

class function TSCPrintJob.IsPrintAuthorized(const ATitle: string): Boolean;
begin
  if FGrantChecked then
  begin
    Result := FGrantResult;

    Exit;
  end;

  FGrantChecked := True;
  FGrantResult := False;

  { 주의: 구현체가 없으면 거부다. 라이선스가 유효하고 권한 서버를 쓰기로 설정된 앱만
    등록하므로, 그 밖의 모든 경우가 여기로 떨어진다. }
  if not Assigned(FAuthority) then
  begin
    TSCLog.Instance.Info(SRes(@SPrintNoPermissionProviderUnverified), 'PRINT');
    Result := False;

    Exit;
  end;

  try
    var LGrant := FAuthority.AcquirePrintGrant(ATitle);
    FGrantResult := LGrant.Granted;

    if not FGrantResult then
    begin
      TSCLog.Instance.Warn(SRes(@SPrintPermissionDeniedFormat, [LGrant.Reason]), 'PRINT');
    end;
  except
    on E: Exception do
    begin
      { 주의: 권한 서버가 죽었을 때 통과시키지 않는다 — 그것이 곧 우회 수단이 된다.
        예외는 삼키되(인쇄 자체는 계속된다) 반드시 남긴다. }
      FGrantResult := False;
      TSCLog.Instance.Error(SRes(@SPrintPermissionQueryFailedFormat, [E.ClassName, E.Message]), 'PRINT');
    end;
  end;

  Result := FGrantResult;
end;

class function TSCPrintJob.GetPolicyWatermark: TSCPrintWatermark;
begin
  Result := FPolicyWatermark;
end;

class procedure TSCPrintJob.SetPolicyWatermark(const AValue: TSCPrintWatermark);
begin
  FPolicyWatermark := AValue;

  if not FPolicyWatermark.IsEmpty then
  begin
    TSCLog.Instance.Info(SRes(@SPrintPolicyWatermarkSetFormat, [FPolicyWatermark.Text]), 'PRINT');
  end;
end;

class function TSCPrintJob.EffectiveWatermark(const AOptions: TSCPrintOptions): TSCPrintWatermark;
begin
  { 주의: 순서는 <b>미인증 > 정책 > 상태</b>다. 권한 없이 나가는 종이는 다른 무엇보다 먼저
    표시돼야 하므로, 기관 정책이 세워져 있어도 이것이 이긴다.
    주의: 검사는 옵트인이다(RequireAuthorization) — 켜지 않은 앱에는 묻지도 찍지도 않는다. }
  if FRequireAuthorization and not IsPrintAuthorized(AOptions.Title) then
  begin
    Result := TSCPrintWatermark.Make(SC_PRINT_UNAUTHORIZED_MARK);
    { 기관 도장보다 눈에 띄어야 한다 — 못 보고 넘기면 표시한 뜻이 없다. }
    Result.Opacity := 0.18;

    Exit;
  end;

  if FPolicyWatermark.IsEmpty then
  begin
    Result := AOptions.Watermark;

    Exit;
  end;

  { 주의: 정책이 이긴다 — 겹쳐 찍으면 둘 다 못 읽는다. 사용자가 고른 도장이 밀려난 것은
    조용히 넘기지 않는다(왜 '초안' 이 안 찍혔는지 추적할 수 있어야 한다). }
  if not AOptions.Watermark.IsEmpty then
  begin
    TSCLog.Instance.Warn(SRes(@SPrintPolicyWatermarkOverridesJobFormat, [FPolicyWatermark.Text, AOptions.Watermark.Text]), 'PRINT');
  end;

  Result := FPolicyWatermark;
end;

class procedure TSCPrintJob.RegisterVectorBackend(ABackend: TSCPrintBackend);
begin
  FVectorBackend := ABackend;
end;

class function TSCPrintJob.PageSequence(ACount: Integer; const AOptions: TSCPrintOptions): TArray<Integer>;
begin
  Result := nil;

  var LFrom := Max(1, AOptions.FromPage);
  var LTo := ACount;
  if (AOptions.ToPage > 0) and (AOptions.ToPage < LTo) then
  begin
    LTo := AOptions.ToPage;
  end;

  if LFrom > LTo then
  begin
    Exit;
  end;

  var LCopies := Max(1, AOptions.Copies);
  if AOptions.Collate then
  begin
    for var C := 1 to LCopies do
    begin
      for var P := LFrom to LTo do
      begin
        Result := Result + [P];
      end;
    end;
  end
  else
  begin
    for var P := LFrom to LTo do
    begin
      for var C := 1 to LCopies do
      begin
        Result := Result + [P];
      end;
    end;
  end;
end;

class function TSCPrintJob.Print(const ADoc: ISCPrintable; const AOptions: TSCPrintOptions): Integer;
begin
  Result := 0;
  var LOptions := AOptions;

  { 주의: 그리기보다 <b>먼저</b> 묻는다 — 취소할 사람에게 인쇄를 시키지 않는다. 훅이 프린터를 바꿀 수 있으므로 지면
    정보(PageInfoFromPrinter)는 그 뒤에 다시 읽는다. 대화상자의 「끝」 칸을 채우려고 지금 프린터로 쪽 수만 미리 센다.
    주의: 대화상자에서 고른 범위·매수·한 부씩을 옵션으로 옮긴다 — 옮기지 않으면 「2~3쪽, 5부」 를 골라도 전체가 1부 나갔다. }
  if LOptions.ConfirmPrinter then
  begin
    var LMaxPage := 0;
    if Assigned(ADoc) then
    begin
      LMaxPage := Max(0, ADoc.PreparePrint(PageInfoFromPrinter(LOptions)));
    end;

    var LChoice: TSCPrintResult;
    if not SCPrintConfirmPrinter(LMaxPage, LChoice) then
    begin
      Exit;
    end;

    LOptions.Copies := Max(1, LChoice.Copies);
    LOptions.Collate := LChoice.Collate;
    if LChoice.Range = prPageRange then
    begin
      LOptions.FromPage := LChoice.PageFrom;
      LOptions.ToPage := LChoice.PageTo;
    end;
  end;

  if Assigned(FVectorBackend) then
  begin
    { 주의: 한 장이라도 나갔으면 되돌릴 수 없다 — 0(아무것도 못 냄)일 때만 래스터로 내려간다.
      백엔드가 예외를 던지면 그대로 전파한다(조용히 두 번 인쇄하는 것보다 낫다). }
    Result := FVectorBackend(ADoc, LOptions);
    if Result > 0 then
    begin
      Exit;
    end;
  end;

  Result := PrintRaster(ADoc, LOptions);
end;

class function TSCPrintJob.PrintRaster(const ADoc: ISCPrintable;
  const AOptions: TSCPrintOptions): Integer;
begin
  Result := 0;

  if not Assigned(ADoc) then
  begin
    Exit;
  end;

  var LPage := PageInfoFromPrinter(AOptions);
  var LCount := ADoc.PreparePrint(LPage);
  if LCount <= 0 then
  begin
    Exit;
  end;

  LPage.PageCount := LCount;

  var LSequence := PageSequence(LCount, AOptions);
  if Length(LSequence) = 0 then
  begin
    Exit;
  end;

  Vcl.Printers.Printer.BeginDoc;
  try
    for var I := 0 to High(LSequence) do
    begin
      if I > 0 then
      begin
        Vcl.Printers.Printer.NewPage;
      end;

      LPage.PageIndex := LSequence[I];
      RenderPageToDC(ADoc, LPage, Vcl.Printers.Printer.Canvas.Handle);
    end;

    Vcl.Printers.Printer.EndDoc;
    Result := Length(LSequence);
  except
    { 인쇄 실패 — 작업을 중단하고 그대로 전파한다(예외를 삼키지 않는다). }
    Vcl.Printers.Printer.Abort;
    raise;
  end;
end;

{$ENDREGION}

end.
