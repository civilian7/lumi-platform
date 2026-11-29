/// <summary>
///   화소를 <b>담아 두기만</b> 하는 버퍼 — 캐시 전용. BGRA8 · top-down · 연속 메모리.
/// </summary>
/// <remarks>
///   <para>주의: <b>이것은 그리기 표면이 아니다.</b> <c>Canvas</c> 가 없고 앞으로도 두지 않는다.
///   그리기는 <c>TSCD2DCanvas</c> 가 하고, 이 버퍼는 <b>그 결과나 원본을 들고 있는 자리</b>다.
///   원시연산을 하나씩 붙이기 시작하면 30년 묵은 GDI 를 따라가는 싸움이 시작되고,
///   실측상 그 싸움은 <b>진다</b> — 아래 참조.</para>
///
///   <para>주의: <b>왜 이름에 <c>Bitmap</c> 이 없나.</b> <c>TSCBitmap</c> 이라고 부르면 쓰는 사람이
///   <c>Canvas</c>·<c>LoadFromFile</c>·<c>Draw</c> 를 찾게 된다. 없는 것을 찾게 만드는 이름은
///   그 자체가 결함이다. 이것은 <b>버퍼</b>다.</para>
///
///   <para><b>왜 만들었나 — 실측</b> (64×64 500개, 1920×1080 전면):</para>
///   <list type="table">
///     <item><term>GDI 개체</term><description>
///       <c>TBitmap</c> <b>개당 2.00</b>(HBITMAP + Canvas 의 DC) ↔ 이 버퍼 <b>0</b>.
///       주의: 프로세스 GDI 한도가 <b>10,000</b> 이고 넘으면 <b>예외가 아니라 「조용히 안 그려짐」</b>
///       이다. 썸네일·타일 캐시가 수천 장을 들면 그 벽에 닿는다.</description></item>
///     <item><term>생성+채우기</term><description>53.2 ms → <b>4.0 ms</b> (13배)</description></item>
///     <item><term>줄 주소 얻기(1080줄)</term><description>1.127 ms → <b>0.001 ms</b> (1000배).
///       주의: <c>TBitmap.ScanLine</c> 은 프로퍼티 게터라 호출마다 DIB 를 확인한다 — 화소를
///       하나도 안 만졌는데 전면 훑기 시간의 <b>40%</b> 가 여기였다.</description></item>
///     <item><term>전면 채우기</term><description><b>0.43 ms → 0.61 ms — 여기서는 진다.</b>
///       GDI 가 하드웨어 가속을 쓴다. <b>그리기를 옮겨 오면 안 되는 근거</b>가 이것이다.</description></item>
///   </list>
///
///   <para>주의: <c>TSCBitmap32</c>(<c>SCImage.Bitmap32</c>)와 헷갈리지 말 것 — 그쪽은
///   <b><c>sc_image.dll</c> 을 문다</b>. 이 버퍼는 <b>의존이 없다</b>(FBCore = rtl 뿐).</para>
/// </remarks>
unit SCPixelBuffer;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>BGRA8 화소 버퍼. 캐시용 저장소이며 그리기 표면이 아니다.</summary>
  TSCPixelBuffer = class
  strict private
    FBits: TBytes;
    FHeight: Integer;
    FWidth: Integer;
    function  GetBits: PByte; inline;
    function  GetByteCount: Integer; inline;
    function  GetStride: Integer; inline;
  public
    /// <summary>빈 버퍼.</summary>
    constructor Create; overload;

    /// <summary>주어진 크기로 만든다. 내용은 <b>0(투명 검정)</b>이다.</summary>
    constructor Create(AWidth, AHeight: Integer); overload;

    /// <summary>다른 버퍼의 내용을 그대로 가져온다.</summary>
    procedure Assign(ASource: TSCPixelBuffer);

    /// <summary>모든 화소를 한 색으로. 색은 <c>$AARRGGBB</c>.</summary>
    procedure Clear(AColor: Cardinal = 0);

    /// <summary>바깥 화소를 복사해 온다. <b>음수 스트라이드를 받는다.</b></summary>
    /// <param name="APixels">원본 <b>첫 줄</b>의 주소.</param>
    /// <param name="AStride">줄 간격(바이트). <b>아래에서 위로 놓였으면 음수</b>.</param>
    /// <param name="AWidth">가로 화소 수.</param>
    /// <param name="AHeight">세로 줄 수.</param>
    /// <remarks>
    ///   주의: <b>bottom-up 을 아는 자리를 여기 하나로 모은다.</b> VCL <c>TBitmap</c>(<c>pf32bit</c>)
    ///   의 DIB 는 <b>아래에서 위로</b> 놓인다 — 실측: 1920 폭에서 <c>ScanLine[1]-ScanLine[0]
    ///   = -7680</c>. 그것을 모르고 통째로 옮기면 <b>그림이 세로로 뒤집히고, 대칭인 그림에서는
    ///   눈에 보이지도 않는다</b>. 부르는 쪽마다 이 지식을 되풀이하면 언젠가 한 곳이 틀린다.
    ///   <para>이 버퍼는 <b>언제나 top-down</b> 이다. 들어올 때 한 번 바로잡는다.</para>
    /// </remarks>
    procedure CopyFrom(APixels: PByte; AStride, AWidth, AHeight: Integer);

    /// <summary>화소 하나의 주소. <b>범위를 검사하지 않는다.</b></summary>
    function  PixelAddr(AX, AY: Integer): PCardinal; inline;

    /// <summary>한 줄의 첫 주소. <b>범위를 검사하지 않는다.</b></summary>
    /// <remarks>주의: <c>TBitmap.ScanLine</c> 과 달리 <b>포인터 산술 한 줄</b>이다(실측 1000배).</remarks>
    function  ScanLine(AY: Integer): PCardinal; inline;

    /// <summary>크기를 바꾼다. <b>내용은 버린다</b> — 늘리거나 줄여 담지 않는다.</summary>
    procedure SetSize(AWidth, AHeight: Integer);

    /// <summary>비어 있으면 <c>True</c>.</summary>
    function  IsEmpty: Boolean; inline;

    /// <summary>화소 첫 주소. 비었으면 <c>nil</c>.</summary>
    property Bits: PByte read GetBits;
    /// <summary>차지한 바이트 수. <b>캐시 예산을 셀 때 쓴다.</b></summary>
    property ByteCount: Integer read GetByteCount;
    /// <summary>세로 화소 수.</summary>
    property Height: Integer read FHeight;
    /// <summary>줄 간격(바이트). <b>언제나 양수</b>이고 <c>Width * 4</c> 다.</summary>
    property Stride: Integer read GetStride;
    /// <summary>가로 화소 수.</summary>
    property Width: Integer read FWidth;
  end;

implementation

{$REGION 'TSCPixelBuffer'}
constructor TSCPixelBuffer.Create;
begin
  inherited Create;
end;

constructor TSCPixelBuffer.Create(AWidth, AHeight: Integer);
begin
  inherited Create;

  SetSize(AWidth, AHeight);
end;

procedure TSCPixelBuffer.Assign(ASource: TSCPixelBuffer);
begin
  if not Assigned(ASource) or ASource.IsEmpty then
  begin
    SetSize(0, 0);

    Exit;
  end;

  SetSize(ASource.Width, ASource.Height);
  Move(ASource.FBits[0], FBits[0], Length(FBits));
end;

procedure TSCPixelBuffer.Clear(AColor: Cardinal);
begin
  if IsEmpty then
  begin
    Exit;
  end;

  { 0 은 FillChar 로 — 메모리 관리자가 이미 0 으로 준 자리라도 뜻을 분명히 한다. }
  if AColor = 0 then
  begin
    FillChar(FBits[0], Length(FBits), 0);

    Exit;
  end;

  var LP := PCardinal(@FBits[0]);
  for var I := 0 to FWidth * FHeight - 1 do
  begin
    LP^ := AColor;
    Inc(LP);
  end;
end;

procedure TSCPixelBuffer.CopyFrom(APixels: PByte; AStride, AWidth, AHeight: Integer);
begin
  if (APixels = nil) or (AWidth <= 0) or (AHeight <= 0) then
  begin
    SetSize(0, 0);

    Exit;
  end;

  SetSize(AWidth, AHeight);

  { 주의: <c>AStride</c> 가 음수면 원본이 bottom-up 이다. <c>NativeInt</c> 로 더하므로 그대로
    통하고, 결과는 언제나 top-down 이 된다 — 위 remarks 참조. }
  for var Y := 0 to AHeight - 1 do
  begin
    var LRow := APixels;
    Inc(LRow, NativeInt(AStride) * Y);
    Move(LRow^, FBits[Y * AWidth * 4], AWidth * 4);
  end;
end;

function TSCPixelBuffer.GetBits: PByte;
begin
  if Length(FBits) = 0 then
  begin
    Exit(nil);
  end;

  Result := @FBits[0];
end;

function TSCPixelBuffer.GetByteCount: Integer;
begin
  Result := Length(FBits);
end;

function TSCPixelBuffer.GetStride: Integer;
begin
  Result := FWidth * 4;
end;

function TSCPixelBuffer.IsEmpty: Boolean;
begin
  Result := (FWidth <= 0) or (FHeight <= 0);
end;

function TSCPixelBuffer.PixelAddr(AX, AY: Integer): PCardinal;
begin
  Result := PCardinal(@FBits[(AY * FWidth + AX) * 4]);
end;

function TSCPixelBuffer.ScanLine(AY: Integer): PCardinal;
begin
  Result := PCardinal(@FBits[AY * FWidth * 4]);
end;

procedure TSCPixelBuffer.SetSize(AWidth, AHeight: Integer);
begin
  if AWidth < 0 then
  begin
    AWidth := 0;
  end;

  if AHeight < 0 then
  begin
    AHeight := 0;
  end;

  { 주의: 크기는 Int64 로 셈해 넘으면 거절한다 — Integer 로 곱하면 40000x30000 이 감겨 작게 잡히는데 폭·높이는 큰 값을
    들고 있어, 지우기·복사·화소 주소가 힙을 넘어 썼다. }
  if Int64(AWidth) * AHeight * 4 > MaxInt then
  begin
    raise ERangeError.CreateFmt('TSCPixelBuffer: %d x %d is too large', [AWidth, AHeight]);
  end;

  FWidth := AWidth;
  FHeight := AHeight;
  SetLength(FBits, AWidth * AHeight * 4);
end;
{$ENDREGION}

end.
