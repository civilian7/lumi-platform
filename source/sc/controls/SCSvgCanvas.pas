/// <summary>
///   <c>TSCCanvasBase</c> 의 SVG 백엔드 — 벡터 내보내기 전용. 모든 드로잉 호출을 SVG 마크업으로
///   누적했다가 <c>AsSvg</c>/<c>SaveToFile</c> 로 문서를 얻는다. 렌더타깃이 없으므로 화면에는
///   그리지 않는다.
/// </summary>
unit SCSvgCanvas;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.ZLib,
  System.NetEncoding,
  SCCanvas,
  SCSvgBuilder,
  SCDirect2D;
{$ENDREGION}

type
  /// <summary>
  ///   SVG 마크업을 누적하는 <c>TSCCanvasBase</c> 구현. 같은 렌더링 코드로 화면(D2D)과
  ///   벡터 파일을 모두 낼 수 있게 한다.
  ///
  ///   <para><b>마크업은 직접 만들지 않고 <see cref="TSCSvgBuilder"/> 에 위임한다</b> —
  ///   숫자 서식(로케일 독립 소수점)·XML 이스케이프·<c>&lt;defs&gt;</c> 조립 규칙이 두 벌로
  ///   갈리지 않게 하기 위해서다.</para>
  ///
  ///   <para><b>텍스트 측정은 DirectWrite</b>(<c>TSCD2DCanvas.MeasureText</c>)로 한다. GDI 근사
  ///   대신 래스터 백엔드와 <b>같은 엔진</b>을 쓰므로 화면과 SVG 의 글자 폭이 어긋나지 않는다
  ///   — 라벨 정렬·겹침 회피가 두 출력에서 같은 결과를 낸다. 측정에는 렌더타깃이 필요 없어
  ///   DC 바인딩 없이 동작한다.</para>
  /// </summary>
  TSCSvgCanvas = class(TSCCanvasBase)
  private
    FBuilder: TSCSvgBuilder;
    { 등록한 그림 — data URI 문자열로 들고 있다가 <image> 에 그대로 넣는다. }
    FImages: TStringList;
    FClipDepth: Integer;
    FClipCounter: Integer;
    FFontBold: Boolean;
    FFontFamily: string;
    FFontItalic: Boolean;
    FFontSize: Single;
    FHeight: Integer;
    { 텍스트 측정 전용 D2D 캔버스 — 렌더타깃 없이 DirectWrite 레이아웃만 쓴다(클래스 주석 참조). }
    FMeasurer: TSCD2DCanvas;
    FPath: TStringBuilder;
    FWidth: Integer;

    { 현재 경로를 d 속성 문자열로. 비어 있으면 빈 문자열(호출부가 그리기를 건너뛴다). }
    function  PathData: string;
    { ARGB → SVG 색/불투명도를 담은 스타일. 채움용/스트로크용을 구분해서 만든다. }
    function  FillStyle(const AColor: TSCColor): TSCSvgStyle;
    function  StrokeStyle(const AColor: TSCColor; AWidth: Single;
      const ADashArray: string = ''): TSCSvgStyle;
    function  ColorText(const AColor: TSCColor): string;
    { 2색 선형 그라디언트를 defs 에 등록하고 'url(#id)' 를 돌려준다. }
    function  GradientRef(const AColor1, AColor2: TSCColor; const ABounds: TRectF;
      AVertical: Boolean): string;
    { PathArc 한 조각을 d 버퍼에 덧붙인다. }
    procedure AppendArc(ACx, ACy, AR, AStart, ASweep: Single);
    { pt 단위 글꼴 크기를 px em 높이로 — D2D 백엔드와 동일한 96/72 환산. }
    function  FontPx: Single;
  public
    /// <summary>고정 크기 SVG 표면을 만든다. 좌표 단위는 호출자가 정의한다(보통 96DPI 논리 px).</summary>
    /// <param name="AWidth">문서 폭(viewBox 기준).</param>
    /// <param name="AHeight">문서 높이(viewBox 기준).</param>
    constructor Create(AWidth, AHeight: Integer);
    destructor Destroy; override;

    /// <summary>누적 버퍼를 비우고 새 문서를 시작한다. SVG 에는 실패할 리소스가 없어 항상 True.</summary>
    function  BeginDraw: Boolean; override;
    /// <summary>짝이 맞지 않은 <c>PushClip</c> 그룹을 문서 끝에서 모두 닫는다.</summary>
    procedure EndDraw; override;
    /// <summary>문서 크기의 사각형을 지정 색으로 덧그린다.</summary>
    /// <remarks>주의: 이미 누적된 도형은 버퍼에 남는다.</remarks>
    procedure Clear(const AColor: TSCColor); override;

    /// <summary>지정한 사각형 내부를 색과 알파를 적용해 채운다.</summary>
    procedure FillRect(const ARect: TRectF; const AColor: TSCColor); override;
    /// <summary>사각형의 테두리만 지정한 색과 굵기로 그린다.</summary>
    procedure StrokeRect(const ARect: TRectF; const AColor: TSCColor; AWidth: Single); override;
    /// <summary>두 좌표를 지정한 색과 굵기의 선분으로 잇는다.</summary>
    procedure DrawLine(AX1, AY1, AX2, AY2: Single; const AColor: TSCColor; AWidth: Single); override;
    /// <summary>중심과 반지름으로 정한 원의 내부를 지정 색으로 채운다.</summary>
    procedure FillCircle(ACX, ACY, AR: Single; const AColor: TSCColor); override;
    /// <summary>사각형을 두 색의 선형 그라디언트로 채우고, 사각형의 경계 좌표에서 그라디언트 축을 정한다.</summary>
    /// <param name="AVertical">True 면 위에서 아래로, False 면 왼쪽에서 오른쪽으로 축을 잡는다.</param>
    procedure FillRectGradient(const ARect: TRectF; const AColor1, AColor2: TSCColor; AVertical: Boolean = True); override;
    /// <summary>현재 경로를 두 색의 선형 그라디언트로 채운다. 그라디언트 축의 좌표는 <c>ABounds</c> 에서 구한다.</summary>
    procedure FillPathGradient(const AColor1, AColor2: TSCColor; const ABounds: TRectF; AVertical: Boolean = True); override;
    /// <summary>누적한 경로 명령을 비워 새 경로를 시작한다.</summary>
    procedure BeginPath; override;
    /// <summary>선을 긋지 않고 지정 좌표에서 새 서브패스를 시작한다.</summary>
    procedure MoveTo(AX, AY: Single); override;
    /// <summary>현재 경로의 끝점에서 지정 좌표까지 직선 구간을 추가한다.</summary>
    procedure LineTo(AX, AY: Single); override;
    /// <summary>현재 경로의 끝점에서 지정 좌표까지 두 제어점으로 정한 3차 베지어 곡선을 추가한다.</summary>
    procedure BezierTo(ACX1, ACY1, ACX2, ACY2, AX, AY: Single); override;
    /// <summary>라디안으로 지정한 원호를 경로에 추가한다. 진행 중인 경로에서는 원호 시작점까지 직선으로 잇는다.</summary>
    /// <remarks>한 바퀴에 가깝거나 그 이상인 회전각은 같은 방향의 반원 두 개로 표현한다.</remarks>
    procedure PathArc(ACx, ACy, AR: Single; AStartRad, ASweepRad: Single); override;
    /// <summary>현재 서브패스의 끝점과 시작점을 이어 닫는다.</summary>
    procedure ClosePath; override;
    /// <summary>현재 경로가 비어 있지 않으면 지정 색으로 내부를 채운다. 경로는 버퍼에 남는다.</summary>
    procedure FillPath(const AColor: TSCColor); override;
    /// <summary>현재 경로의 선만 지정한 색과 굵기의 실선으로 그린다.</summary>
    procedure StrokePath(const AColor: TSCColor; AWidth: Single); override;
    /// <summary>현재 경로의 선을 두 색의 선형 그라디언트로 그린다. 그라디언트 축의 좌표는 <c>ABounds</c> 에서 구한다.</summary>
    procedure StrokePathGradient(const AColor1, AColor2: TSCColor; const ABounds: TRectF; AVertical: Boolean; AWidth: Single); override;
    /// <summary>현재 경로에 고정 길이의 점선 또는 파선을 그린다.</summary>
    /// <param name="ADotted">True 면 1·3, False 면 6·4의 선·간격을 SVG 사용자 단위로 적용한다.</param>
    procedure StrokePathDashed(const AColor: TSCColor; AWidth: Single; ADotted: Boolean); override;
    /// <summary>이후 텍스트 출력과 측정에 쓸 글꼴 이름, 크기(pt), 굵게·기울임 설정을 저장한다.</summary>
    procedure SetFont(const AFamily: string; ASize: Single; ABold: Boolean = False; AItalic: Boolean = False); override;

    { 주의: <b>반드시 재정의한다.</b> 기반 구현은 '' / 0 을 돌려준다 — 그러면 상주 글꼴
      (<c>Font.Name</c>·<c>PushState</c>/<c>PopState</c>)이 이 백엔드에서 조용히 사라진다.
      크기만 바꾸려고 <c>Font.Size := x</c> 를 쓰면 세터가 <c>SetFont(GetName, x, …)</c> 로 도는데
      <c>GetName</c> 이 '' 이라 <b>글꼴 이름이 날아간다</b>(SCPdfVectorCanvas 의 같은 자리 참조). }
    /// <summary>텍스트 출력과 측정에 지정한 글꼴 패밀리 이름을 반환한다.</summary>
    function  FontFamily: string; override;
    /// <summary>현재 글꼴 크기를 pt 단위로 반환한다.</summary>
    function  FontSize: Single; override;
    /// <summary>현재 텍스트에 굵은 글꼴을 쓰도록 설정했으면 True 를 반환한다.</summary>
    function  FontBold: Boolean; override;
    /// <summary>현재 텍스트에 기울임꼴을 쓰도록 설정했으면 True 를 반환한다.</summary>
    function  FontItalic: Boolean; override;

    /// <summary>현재 글꼴 설정으로 텍스트의 폭과 높이를 DirectWrite 에서 측정해 반환한다.</summary>
    function  MeasureText(const AText: string): TSizeF; override;
    /// <summary>현재 글꼴로 텍스트를 그린다. <c>AX</c> 는 가로 정렬 기준, <c>AY</c> 는 텍스트 상단이다.</summary>
    /// <param name="AAngle">정렬 기준점 <c>(AX, AY)</c> 을 중심으로 시계 방향으로 회전할 각도(도 단위).</param>
    procedure DrawText(const AText: string; AX, AY: Single; const AColor: TSCColor; AAlign: TSCTextAlign = staLeft; AAngle: Single = 0); override;
    /// <summary>이후 그리기를 지정 사각형으로 제한하는 SVG 그룹을 연다.</summary>
    procedure PushClip(const ARect: TRectF); override;
    /// <summary>이후 그리기를 현재 경로로 제한하는 SVG 그룹을 연다.</summary>
    /// <remarks>경로가 비어 있으면 자르지 않는 그룹을 연다. 이 경우에도 <c>PopClip</c> 으로 닫는다.</remarks>
    procedure PushClipPath; override;
    /// <summary>열린 그룹이 있으면 가장 안쪽 SVG 그룹을 닫는다.</summary>
    procedure PopClip; override;
    /// <summary>현재 경로에 선 굵기의 배수로 지정한 대시 패턴을 적용한다. 패턴이 비어 있으면 실선으로 그린다.</summary>
    /// <remarks>주의: 대시 오프셋, 선 끝과 이음새 모양, 마이터 한계는 적용하지 않는다.</remarks>
    procedure StrokePathEx(const AColor: TSCColor; AWidth: Single;
      const AStroke: TSCStrokeStyle); override;
    /// <summary>이후 그리기에 지정한 아핀 변환을 적용하는 SVG 그룹을 연다.</summary>
    /// <remarks>주의: 클립과 변환은 같은 그룹 스택을 쓰므로 연 순서의 역순으로 닫는다.</remarks>
    procedure PushTransform(const AMatrix: TSCMatrix); overload; override;
    /// <summary><c>PopClip</c> 과 같이 가장 안쪽 SVG 그룹을 닫아 그 그룹의 적용 범위를 끝낸다.</summary>
    procedure PopTransform; override;

    /// <summary>픽셀 그리드를 셀당 <c>&lt;rect&gt;</c> 로 그린다. <c>ASmooth</c> 는 무시된다 —
    ///   SVG 에는 대응하는 최근접/보간 확대 개념이 없다.</summary>
    function  CreateImage(AWidth, AHeight: Integer; APixels: PByte; AStride: Integer;
      AFormat: TSCCanvasPixelFormat): TSCCanvasImage; override;
    /// <summary>등록된 PNG 를 지정 사각형의 폭과 높이에 맞춰 삽입한다. 범위를 벗어난 핸들은 건너뛴다.</summary>
    /// <param name="ASmooth">False 면 SVG 의 <c>image-rendering</c> 을 <c>pixelated</c> 로, True 면 <c>auto</c> 로 지정한다.</param>
    procedure DrawImage(AImage: TSCCanvasImage; const ARect: TRectF;
      AOpacity: Single = 1.0; ASmooth: Boolean = True); override;
    /// <summary>대상 사각형을 격자로 나누고 행 우선으로 받은 각 픽셀을 사각형으로 그린다.</summary>
    /// <remarks><c>ASmooth</c> 는 적용하지 않는다. 격자 크기가 양수가 아니거나 색 배열이 셀 수보다 짧으면 그리지 않는다.</remarks>
    procedure DrawPixels(const ARect: TRectF; const ARgba: TArray<TSCColor>; AGridW, AGridH: Integer; ASmooth: Boolean); override;

    /// <summary>누적된 마크업을 하나의 <c>&lt;svg&gt;</c> 문서 문자열로 조립해 반환한다.</summary>
    function  AsSvg: string;
    /// <summary><c>AsSvg</c> 결과를 UTF-8 로 저장한다. 임시 파일에 쓴 뒤 교체하는 원자적 저장이라
    ///   쓰기 도중 실패해도 기존 파일이 잘린 채 남지 않는다.</summary>
    /// <param name="APath">저장할 파일 경로.</param>
    procedure SaveToFile(const APath: string);

    /// <summary>문서 높이(생성 시 지정).</summary>
    property Height: Integer read FHeight;
    /// <summary>문서 폭(생성 시 지정).</summary>
    property Width: Integer read FWidth;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCAtomicFile;
{$ENDREGION}

{$REGION 'TSCSvgCanvas'}

constructor TSCSvgCanvas.Create(AWidth, AHeight: Integer);
begin
  inherited Create;

  FWidth := AWidth;
  FHeight := AHeight;
  FPath := TStringBuilder.Create;
  FImages := TStringList.Create;
  FBuilder := TSCSvgBuilder.Create(AWidth, AHeight, Format('0 0 %d %d', [AWidth, AHeight]));
  FMeasurer := TSCD2DCanvas.Create;
  FFontFamily := 'Segoe UI';
  FFontSize := 9;
end;

destructor TSCSvgCanvas.Destroy;
begin
  FreeAndNil(FMeasurer);
  FreeAndNil(FBuilder);
  FreeAndNil(FImages);
  FreeAndNil(FPath);

  inherited;
end;

procedure TSCSvgCanvas.AppendArc(ACx, ACy, AR, AStart, ASweep: Single);
begin
  var LSx := ACx + AR * Cos(AStart);
  var LSy := ACy + AR * Sin(AStart);
  var LEx := ACx + AR * Cos(AStart + ASweep);
  var LEy := ACy + AR * Sin(AStart + ASweep);

  { 경로가 비어 있으면 새 서브패스를 시작하고(M), 진행 중이면 시작점까지 직선으로 잇는다(L) —
    D2D 백엔드의 pckArc 처리와 같은 규약이다. }
  if FPath.Length = 0 then
  begin
    FPath.Append('M ').Append(SvgNum(LSx)).Append(' ').Append(SvgNum(LSy)).Append(' ');
  end
  else
  begin
    FPath.Append('L ').Append(SvgNum(LSx)).Append(' ').Append(SvgNum(LSy)).Append(' ');
  end;

  var LLargeArc := 0;
  if Abs(ASweep) > Pi then
  begin
    LLargeArc := 1;
  end;

  var LSweepFlag := 0;
  if ASweep > 0 then
  begin
    LSweepFlag := 1;
  end;

  FPath
    .Append('A ')
    .Append(SvgNum(AR))
    .Append(' ')
    .Append(SvgNum(AR))
    .Append(' 0 ')
    .Append(LLargeArc)
    .Append(' ')
    .Append(LSweepFlag)
    .Append(' ')
    .Append(SvgNum(LEx))
    .Append(' ')
    .Append(SvgNum(LEy))
    .Append(' ');
end;

function TSCSvgCanvas.AsSvg: string;
begin
  Result := FBuilder.ToString;
end;

function TSCSvgCanvas.BeginDraw: Boolean;
begin
  { 빌더에는 비우기 연산이 없으므로 새로 만든다 — 프레임마다 문서 하나. }
  FreeAndNil(FBuilder);
  FBuilder := TSCSvgBuilder.Create(FWidth, FHeight, Format('0 0 %d %d', [FWidth, FHeight]));
  FPath.Clear;

  // 새 문서에는 그림 정의가 아직 없다 — 처음 그릴 때 다시 싣는다(DrawImage 참조).
  for var I := 0 to FImages.Count - 1 do
  begin
    FImages.Objects[I] := nil;
  end;
  FClipDepth := 0;
  FClipCounter := 0;
  Result := True;
end;

procedure TSCSvgCanvas.BeginPath;
begin
  FPath.Clear;
end;

procedure TSCSvgCanvas.BezierTo(ACX1, ACY1, ACX2, ACY2, AX, AY: Single);
begin
  FPath
    .Append('C ')
    .Append(SvgNum(ACX1))
    .Append(' ')
    .Append(SvgNum(ACY1))
    .Append(' ')
    .Append(SvgNum(ACX2))
    .Append(' ')
    .Append(SvgNum(ACY2))
    .Append(' ')
    .Append(SvgNum(AX))
    .Append(' ')
    .Append(SvgNum(AY))
    .Append(' ');
end;

procedure TSCSvgCanvas.Clear(const AColor: TSCColor);
begin
  FillRect(RectF(0, 0, FWidth, FHeight), AColor);
end;

procedure TSCSvgCanvas.ClosePath;
begin
  FPath.Append('Z ');
end;

function TSCSvgCanvas.ColorText(const AColor: TSCColor): string;
begin
  Result := Format('rgb(%d,%d,%d)', [AColor.R, AColor.G, AColor.B]);
end;

procedure TSCSvgCanvas.DrawLine(AX1, AY1, AX2, AY2: Single; const AColor: TSCColor; AWidth: Single);
begin
  FBuilder.AddLine(AX1, AY1, AX2, AY2, StrokeStyle(AColor, AWidth));
end;

{ ---- PNG 로 굽기 ----

  주의: <b>SVG 에 그림을 넣으려면 바이트가 필요하다.</b> 셀마다 사각형을 내는 방식
  (<c>DrawPixels</c>)은 열지도에는 맞지만 사진에 쓰면 도형이 수백만 개가 된다.
  그래서 <c>&lt;image&gt;</c> 와 data URI 를 쓴다.

  주의: <b>인코더를 끌어오지 않고 직접 쓴다.</b> <c>Vcl.Imaging</c> 을 물면 controls 패키지에
  vclimg 의존이 붙는데, PNG 는 <c>System.ZLib</c> 만 있으면 여기서 60줄이면 된다.
  BMP 가 더 짧지만 알파를 제대로 담지 못한다. }

function SvgCrc32(const AData: TBytes; AStart, ALen: Integer): Cardinal;
begin
  Result := $FFFFFFFF;

  for var I := AStart to AStart + ALen - 1 do
  begin
    Result := Result xor AData[I];

    for var B := 0 to 7 do
    begin
      if (Result and 1) <> 0 then
      begin
        Result := (Result shr 1) xor $EDB88320;
      end
      else
      begin
        Result := Result shr 1;
      end;
    end;
  end;

  Result := Result xor $FFFFFFFF;
end;

procedure SvgPutBE32(AStream: TStream; AValue: Cardinal);
begin
  var LB: array[0 .. 3] of Byte;
  LB[0] := Byte(AValue shr 24);
  LB[1] := Byte(AValue shr 16);
  LB[2] := Byte(AValue shr 8);
  LB[3] := Byte(AValue);
  AStream.WriteBuffer(LB[0], 4);
end;

{ 청크 하나 — 길이 · 종류 · 내용 · CRC(종류+내용). }
procedure SvgPngChunk(AStream: TStream; const AKind: AnsiString; const ABody: TBytes);
begin
  SvgPutBE32(AStream, Length(ABody));

  var LAll: TBytes;
  SetLength(LAll, 4 + Length(ABody));
  Move(AKind[1], LAll[0], 4);
  if Length(ABody) > 0 then
  begin
    Move(ABody[0], LAll[4], Length(ABody));
  end;

  AStream.WriteBuffer(LAll[0], Length(LAll));
  SvgPutBE32(AStream, SvgCrc32(LAll, 0, Length(LAll)));
end;

{ RGBA32(곱하지 않은 알파) 화소를 PNG 바이트로. }
function SvgPngEncode(AWidth, AHeight: Integer; const ARgba: TBytes): TBytes;
const
  CSIG: array[0 .. 7] of Byte = (137, 80, 78, 71, 13, 10, 26, 10);
begin
  var LOut := TMemoryStream.Create;
  try
    LOut.WriteBuffer(CSIG[0], 8);

    var LHdr: TBytes;
    SetLength(LHdr, 13);
    LHdr[0] := Byte(AWidth shr 24);  LHdr[1] := Byte(AWidth shr 16);
    LHdr[2] := Byte(AWidth shr 8);   LHdr[3] := Byte(AWidth);
    LHdr[4] := Byte(AHeight shr 24); LHdr[5] := Byte(AHeight shr 16);
    LHdr[6] := Byte(AHeight shr 8);  LHdr[7] := Byte(AHeight);
    LHdr[8] := 8;    { 채널당 8비트 }
    LHdr[9] := 6;    { 색 유형 6 = RGBA }
    LHdr[10] := 0;   { 압축 = deflate }
    LHdr[11] := 0;   { 필터 방식 }
    LHdr[12] := 0;   { 인터레이스 없음 }
    SvgPngChunk(LOut, 'IHDR', LHdr);

    { 주의: 행마다 <b>필터 바이트</b>가 앞에 붙는다 — 0(없음)을 쓴다. 빠뜨리면 그림이
      비스듬히 밀린 것처럼 나온다. }
    var LRaw: TBytes;
    SetLength(LRaw, AHeight * (1 + AWidth * 4));
    for var Y := 0 to AHeight - 1 do
    begin
      var LDst := Y * (1 + AWidth * 4);
      LRaw[LDst] := 0;
      Move(ARgba[Y * AWidth * 4], LRaw[LDst + 1], AWidth * 4);
    end;

    var LZip: TBytes;
    ZCompress(LRaw, LZip);
    SvgPngChunk(LOut, 'IDAT', LZip);
    SvgPngChunk(LOut, 'IEND', nil);

    SetLength(Result, LOut.Size);
    LOut.Position := 0;
    LOut.ReadBuffer(Result[0], Length(Result));
  finally
    LOut.Free;
  end;
end;
function TSCSvgCanvas.CreateImage(AWidth, AHeight: Integer; APixels: PByte;
  AStride: Integer; AFormat: TSCCanvasPixelFormat): TSCCanvasImage;
begin
  Result := 0;

  if (AWidth <= 0) or (AHeight <= 0) or (APixels = nil) then
  begin
    Exit;
  end;

  { 어떤 형식으로 받든 RGBA32(곱하지 않은 알파)로 맞춘다 — PNG 가 그 순서다. }
  var LRgba: TBytes;
  SetLength(LRgba, AWidth * AHeight * 4);

  for var Y := 0 to AHeight - 1 do
  begin
    var LSrc := APixels;
    Inc(LSrc, NativeInt(AStride) * Y);

    var LDst := Y * AWidth * 4;

    for var X := 0 to AWidth - 1 do
    begin
      var LR: Byte := 0;
      var LG: Byte := 0;
      var LB: Byte := 0;
      var LA: Byte := 255;

      case AFormat of
        scpfBgra32, scpfPBgra32:
          begin
            LB := LSrc^; Inc(LSrc);
            LG := LSrc^; Inc(LSrc);
            LR := LSrc^; Inc(LSrc);
            LA := LSrc^; Inc(LSrc);
          end;
        scpfRgba32:
          begin
            LR := LSrc^; Inc(LSrc);
            LG := LSrc^; Inc(LSrc);
            LB := LSrc^; Inc(LSrc);
            LA := LSrc^; Inc(LSrc);
          end;
        scpfBgr24:
          begin
            LB := LSrc^; Inc(LSrc);
            LG := LSrc^; Inc(LSrc);
            LR := LSrc^; Inc(LSrc);
          end;
        scpfRgb24:
          begin
            LR := LSrc^; Inc(LSrc);
            LG := LSrc^; Inc(LSrc);
            LB := LSrc^; Inc(LSrc);
          end;
        scpfGray8:
          begin
            LR := LSrc^;
            LG := LR;
            LB := LR;
            Inc(LSrc);
          end;
        { 넷째 바이트는 알파가 아니라 버리는 칸이다 — 읽지 않고 불투명으로 둔다. }
        scpfBgrx32:
          begin
            LB := LSrc^; Inc(LSrc);
            LG := LSrc^; Inc(LSrc);
            LR := LSrc^; Inc(LSrc);
            Inc(LSrc);
          end;
      end;

      { 주의: PNG 는 <b>곱하지 않은</b> 알파다 — 곱해져 온 것은 되돌린다. }
      if (AFormat = scpfPBgra32) and (LA <> 0) and (LA <> 255) then
      begin
        LR := Byte(Min(255, LR * 255 div LA));
        LG := Byte(Min(255, LG * 255 div LA));
        LB := Byte(Min(255, LB * 255 div LA));
      end;

      LRgba[LDst] := LR;
      LRgba[LDst + 1] := LG;
      LRgba[LDst + 2] := LB;
      LRgba[LDst + 3] := LA;
      Inc(LDst, 4);
    end;
  end;

  var LPng := SvgPngEncode(AWidth, AHeight, LRgba);

  FImages.Add('data:image/png;base64,' +
    TNetEncoding.Base64.EncodeBytesToString(LPng));

  { 손잡이는 1부터 — 0 이 「없음」이다. }
  Result := FImages.Count;
end;

procedure TSCSvgCanvas.DrawImage(AImage: TSCCanvasImage; const ARect: TRectF;
  AOpacity: Single; ASmooth: Boolean);
begin
  if (AImage <= 0) or (AImage > FImages.Count) then
  begin
    Exit;
  end;

  { 주의: <c>preserveAspectRatio="none"</c> — 사각형에 맞추라는 계약이다. 빼면 뷰어가
    비율을 지키느라 <b>여백을 넣거나 잘라</b> 다른 백엔드와 그림이 달라진다. }
  var LRender := 'auto';
  if not ASmooth then
  begin
    LRender := 'pixelated';
  end;

  var LOpacity := '';
  if AOpacity < 0.999 then
  begin
    LOpacity := Format(' opacity="%.3f"', [AOpacity], TFormatSettings.Invariant);
  end;

  { 주의: 그림 데이터는 처음 그릴 때 한 번만 싣고(1x1 단위 <image>), 그 뒤로는 <use> 로 늘려 놓는다 — 그릴 때마다
    base64 를 다시 실으면 한 번 등록해 여러 번 그리는 타일 채우기에서 200KB 그림 50장이 13MB SVG 가 됐다.
    참조는 SVG 2(href)와 1.1(xlink:href)을 함께 적는다 — 1.1 소비자는 href 만 있으면 그림을 조용히 뺀다. }
  var LId := 'scimg' + IntToStr(AImage);
  if FImages.Objects[AImage - 1] = nil then
  begin
    FBuilder.AddRaw(Format(
      '<defs><image id="%s" width="1" height="1" preserveAspectRatio="none" href="%s" xlink:href="%s"/></defs>',
      [LId, FImages[AImage - 1], FImages[AImage - 1]], TFormatSettings.Invariant));
    // 이 문서에 실었다는 표시 — BeginDraw 가 새 문서를 열 때 지운다.
    FImages.Objects[AImage - 1] := TObject(1);
  end;

  FBuilder.AddRaw(Format(
    '<use transform="matrix(%.3f 0 0 %.3f %.3f %.3f)" image-rendering="%s"%s href="#%s" xlink:href="#%s"/>',
    [ARect.Width, ARect.Height, ARect.Left, ARect.Top, LRender, LOpacity, LId, LId], TFormatSettings.Invariant));
end;

procedure TSCSvgCanvas.DrawPixels(const ARect: TRectF; const ARgba: TArray<TSCColor>; AGridW, AGridH: Integer; ASmooth: Boolean);
begin
  if (AGridW <= 0) or (AGridH <= 0) or (Length(ARgba) < AGridW * AGridH) then
  begin
    Exit;
  end;

  { 셀당 <rect> — 정확도 우선. 큰 그리드는 <image> + base64 PNG 로 줄일 수 있지만,
    그러려면 SVG 백엔드가 인코더를 끌어와야 해서 지금은 취하지 않는다. }
  var LCellW := ARect.Width / AGridW;
  var LCellH := ARect.Height / AGridH;
  for var LRow := 0 to AGridH - 1 do
  begin
    for var LCol := 0 to AGridW - 1 do
    begin
      var LColor := ARgba[LRow * AGridW + LCol];
      FBuilder.AddRect(ARect.Left + LCol * LCellW, ARect.Top + LRow * LCellH, LCellW, LCellH, FillStyle(LColor));
    end;
  end;
end;

procedure TSCSvgCanvas.DrawText(const AText: string; AX, AY: Single; const AColor: TSCColor; AAlign: TSCTextAlign; AAngle: Single);
const
  ANCHORS: array[TSCTextAlign] of TSCSvgTextAnchor = (taStart, taMiddle, taEnd);
begin
  var LWeight := fwNormal;
  if FFontBold then
  begin
    LWeight := fwBold;
  end;

  var LStyle := fsNormal;
  if FFontItalic then
  begin
    LStyle := fsItalic;
  end;

  var LTransform := '';
  if AAngle <> 0 then
  begin
    { D2D 백엔드와 같이 (AX, AY) 를 고정점으로 회전한다 — SVG rotate 도 시계방향 도(degree). }
    LTransform := SvgRotate(AAngle, AX, AY);
  end;

  { 주의: sbTextBeforeEdge — 베이스 규약은 AY 가 상단(top)이다. SVG 기본은 베이스라인이라
    이 지정이 없으면 모든 텍스트가 한 줄만큼 위로 올라간다. }
  FBuilder.AddText(AX, AY, AText, FontPx, FillStyle(AColor), FFontFamily, ANCHORS[AAlign], LWeight, LStyle, sbTextBeforeEdge, LTransform);
end;

procedure TSCSvgCanvas.EndDraw;
begin
  { D2D 의 클립 스택 방어와 같은 취지 — 짝이 안 맞는 PushClip 을 문서 끝에서 강제로 닫는다.
    닫지 않으면 <g> 가 열린 채 남아 문서 자체가 깨진다. }
  while FClipDepth > 0 do
  begin
    FBuilder.EndGroup;
    Dec(FClipDepth);
  end;
end;

procedure TSCSvgCanvas.FillCircle(ACX, ACY, AR: Single; const AColor: TSCColor);
begin
  FBuilder.AddCircle(ACX, ACY, AR, FillStyle(AColor));
end;

procedure TSCSvgCanvas.FillPath(const AColor: TSCColor);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  FBuilder.AddPath(LData, FillStyle(AColor));
end;

procedure TSCSvgCanvas.FillPathGradient(const AColor1, AColor2: TSCColor; const ABounds: TRectF; AVertical: Boolean);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  var LStyle := TSCSvgStyle.Default;
  LStyle.Fill := GradientRef(AColor1, AColor2, ABounds, AVertical);
  FBuilder.AddPath(LData, LStyle);
end;

procedure TSCSvgCanvas.FillRect(const ARect: TRectF; const AColor: TSCColor);
begin
  FBuilder.AddRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, FillStyle(AColor));
end;

procedure TSCSvgCanvas.FillRectGradient(const ARect: TRectF; const AColor1, AColor2: TSCColor; AVertical: Boolean);
begin
  var LStyle := TSCSvgStyle.Default;
  LStyle.Fill := GradientRef(AColor1, AColor2, ARect, AVertical);
  FBuilder.AddRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height, LStyle);
end;

function TSCSvgCanvas.FillStyle(const AColor: TSCColor): TSCSvgStyle;
begin
  Result := TSCSvgStyle.Default;
  Result.Fill := ColorText(AColor);
  Result.FillOpacity := AColor.AlphaF;
  Result.Stroke := '';
end;

function TSCSvgCanvas.FontPx: Single;
begin
  { pt → px em 높이. D2D 백엔드가 IDWriteTextFormat 에 넘기는 환산과 같아야 글자 크기가 맞는다. }
  Result := FFontSize * 96 / 72;
end;

function TSCSvgCanvas.GradientRef(const AColor1, AColor2: TSCColor; const ABounds: TRectF; AVertical: Boolean): string;
begin
  var LX1 := ABounds.Left;
  var LY1 := ABounds.Top;
  var LX2 := ABounds.Left;
  var LY2 := ABounds.Bottom;
  if not AVertical then
  begin
    LX2 := ABounds.Right;
    LY2 := ABounds.Top;
  end;

  { AddLinearGradient 는 id 가 아니라 이미 'url(#id)' 형태의 참조를 돌려준다 — 여기서 다시
    감싸면 url(#url(#id)) 가 되어 뷰어가 그라디언트를 못 찾고 도형이 검게 칠해진다. }
  Result := FBuilder
    .AddLinearGradient(LX1, LY1, LX2, LY2, [
      TSCSvgGradientStop.Create(0, ColorText(AColor1), AColor1.AlphaF),
      TSCSvgGradientStop.Create(1, ColorText(AColor2), AColor2.AlphaF)]
    );
end;

procedure TSCSvgCanvas.LineTo(AX, AY: Single);
begin
  FPath.Append('L ').Append(SvgNum(AX)).Append(' ').Append(SvgNum(AY)).Append(' ');
end;

function TSCSvgCanvas.MeasureText(const AText: string): TSizeF;
begin
  { 래스터 백엔드와 같은 DirectWrite 엔진 — 렌더타깃 없이 레이아웃만 만든다(클래스 주석 참조). }
  FMeasurer.SetFont(FFontFamily, FFontSize, FFontBold, FFontItalic);
  Result := FMeasurer.MeasureText(AText);
end;

procedure TSCSvgCanvas.MoveTo(AX, AY: Single);
begin
  FPath.Append('M ').Append(SvgNum(AX)).Append(' ').Append(SvgNum(AY)).Append(' ');
end;

procedure TSCSvgCanvas.PathArc(ACx, ACy, AR: Single; AStartRad, ASweepRad: Single);
begin
  { 완전한 원(|sweep|≥2π)은 SVG 호 1개로 표현할 수 없다(시작점=끝점이라 축퇴) — 반원 2개로 나눈다. }
  if Abs(ASweepRad) >= 2 * Pi - 1E-4 then
  begin
    var LHalf := Pi;
    if ASweepRad < 0 then
    begin
      LHalf := -Pi;
    end;

    AppendArc(ACx, ACy, AR, AStartRad, LHalf);
    AppendArc(ACx, ACy, AR, AStartRad + LHalf, LHalf);
    Exit;
  end;

  AppendArc(ACx, ACy, AR, AStartRad, ASweepRad);
end;

function TSCSvgCanvas.PathData: string;
begin
  Result := FPath.ToString;
end;

procedure TSCSvgCanvas.PopClip;
begin
  if FClipDepth <= 0 then
  begin
    Exit;
  end;

  FBuilder.EndGroup;
  Dec(FClipDepth);
end;

procedure TSCSvgCanvas.PushClip(const ARect: TRectF);
begin
  var LId := Format('clip%d', [FClipCounter]);
  Inc(FClipCounter);

  FBuilder.AddDef(Format('<clipPath id="%s"><rect x="%s" y="%s" width="%s" height="%s"/></clipPath>',
    [LId, SvgNum(ARect.Left), SvgNum(ARect.Top), SvgNum(ARect.Width), SvgNum(ARect.Height)]));

  { BeginGroup 은 transform/id/opacity 만 다루므로 clip-path 속성은 직접 넣는다. }
  FBuilder.AddRaw(Format('  <g clip-path="url(#%s)">', [LId]));
  Inc(FClipDepth);
end;

procedure TSCSvgCanvas.PushClipPath;
begin
  var LData := PathData;

  { 주의: 경로가 비어도 그룹은 연다 — 뒤따르는 PopClip 이 남의 그룹을 닫으면 그 뒤로
    클립이 통째로 한 칸씩 밀린다. 짝 맞추기는 성공 여부와 무관하다.
    clip-path 를 안 붙인 <g> 는 아무것도 자르지 않으므로 그림은 그대로다. }
  if LData = '' then
  begin
    FBuilder.AddRaw('  <g>');
    Inc(FClipDepth);
    Exit;
  end;

  var LId := Format('clip%d', [FClipCounter]);
  Inc(FClipCounter);

  FBuilder.AddDef(Format('<clipPath id="%s"><path d="%s"/></clipPath>', [LId, LData]));

  { BeginGroup 은 transform/id/opacity 만 다루므로 clip-path 속성은 직접 넣는다. }
  FBuilder.AddRaw(Format('  <g clip-path="url(#%s)">', [LId]));
  Inc(FClipDepth);
end;

{ 주의: SVG 는 Y 가 아래로 가는 화면 좌표계라 PDF 와 달리 <b>켤레(뒤집기)가 필요 없다</b> —
  matrix(a,b,c,d,e,f) 의 성분 순서도 TSCMatrix 와 그대로 같다.
  주의: 클립과 같은 <g> 스택을 쓴다(계약: 연 순서의 역순으로 닫을 것). }
procedure TSCSvgCanvas.PushTransform(const AMatrix: TSCMatrix);
begin
  FBuilder.AddRaw(Format('  <g transform="matrix(%s,%s,%s,%s,%s,%s)">',
    [SvgNum(AMatrix.M11), SvgNum(AMatrix.M12), SvgNum(AMatrix.M21),
     SvgNum(AMatrix.M22), SvgNum(AMatrix.DX), SvgNum(AMatrix.DY)]));
  Inc(FClipDepth);
end;

procedure TSCSvgCanvas.PopTransform;
begin
  PopClip;
end;

procedure TSCSvgCanvas.SaveToFile(const APath: string);
begin
  TSCAtomicFile.WriteAllText(APath, AsSvg, True);
end;

procedure TSCSvgCanvas.SetFont(const AFamily: string; ASize: Single; ABold: Boolean; AItalic: Boolean);
begin
  FFontFamily := AFamily;
  FFontSize := ASize;
  FFontBold := ABold;
  FFontItalic := AItalic;
end;

function TSCSvgCanvas.FontFamily: string;
begin
  Result := FFontFamily;
end;

function TSCSvgCanvas.FontSize: Single;
begin
  Result := FFontSize;
end;

function TSCSvgCanvas.FontBold: Boolean;
begin
  Result := FFontBold;
end;

function TSCSvgCanvas.FontItalic: Boolean;
begin
  Result := FFontItalic;
end;

procedure TSCSvgCanvas.StrokePath(const AColor: TSCColor; AWidth: Single);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  FBuilder.AddPath(LData, StrokeStyle(AColor, AWidth));
end;

procedure TSCSvgCanvas.StrokePathDashed(const AColor: TSCColor; AWidth: Single; ADotted: Boolean);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  var LDashes := '6 4';
  if ADotted then
  begin
    LDashes := '1 3';
  end;

  FBuilder.AddPath(LData, StrokeStyle(AColor, AWidth, LDashes));
end;

procedure TSCSvgCanvas.StrokePathEx(const AColor: TSCColor; AWidth: Single;
  const AStroke: TSCStrokeStyle);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  if Length(AStroke.DashPattern) = 0 then
  begin
    FBuilder.AddPath(LData, StrokeStyle(AColor, AWidth));
    Exit;
  end;

  { 주의: DashPattern 은 <b>선 굵기의 배수</b>이고 stroke-dasharray 는 <b>사용자 단위</b>다 —
    굵기를 곱하지 않으면 굵은 선에서 대시가 촘촘해져 실선처럼 보인다. }
  var LDashes := '';
  for var I := 0 to High(AStroke.DashPattern) do
  begin
    if LDashes <> '' then
    begin
      LDashes := LDashes + ' ';
    end;

    LDashes := LDashes + SvgNum(AStroke.DashPattern[I] * AWidth);
  end;

  FBuilder.AddPath(LData, StrokeStyle(AColor, AWidth, LDashes));
end;

procedure TSCSvgCanvas.StrokePathGradient(const AColor1, AColor2: TSCColor; const ABounds: TRectF; AVertical: Boolean; AWidth: Single);
begin
  var LData := PathData;
  if LData = '' then
  begin
    Exit;
  end;

  var LStyle := TSCSvgStyle.Default;
  LStyle.Fill := 'none';
  LStyle.Stroke := GradientRef(AColor1, AColor2, ABounds, AVertical);
  LStyle.StrokeWidth := AWidth;
  FBuilder.AddPath(LData, LStyle);
end;

procedure TSCSvgCanvas.StrokeRect(const ARect: TRectF; const AColor: TSCColor; AWidth: Single);
begin
  FBuilder.AddRect(ARect.Left, ARect.Top, ARect.Width, ARect.Height,
    StrokeStyle(AColor, AWidth));
end;

function TSCSvgCanvas.StrokeStyle(const AColor: TSCColor; AWidth: Single; const ADashArray: string): TSCSvgStyle;
begin
  Result := TSCSvgStyle.Default;
  Result.Fill := 'none';
  Result.Stroke := ColorText(AColor);
  Result.StrokeOpacity := AColor.AlphaF;
  Result.StrokeWidth := AWidth;
  Result.StrokeDashArray := ADashArray;
end;
{$ENDREGION}

end.
