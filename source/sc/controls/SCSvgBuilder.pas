unit SCSvgBuilder;

{******************************************************************************
  TSvgBuilder — SVG 파일 생성기
  코드로 SVG 요소를 추가하고 문자열/파일로 출력.

  Add* 계열은 빌더 자신을 반환하므로 메서드 체이닝(Fluent Interface)이 가능하다.

  사용 예:
    var LSvg := TSvgBuilder.Create(800, 600);
    try
      LSvg
        .AddRect(10, 10, 200, 100, '#FF0000')
        .AddCircle(300, 300, 50, '#00FF00')
        .AddPath(TSvgPath.New.MoveTo(4, 4).LineTo(20, 20).Close, '#0000FF')
        .AddText(100, 50, 'Hello', 24);
      LSvg.SaveToFile('output.svg');
    finally
      LSvg.Free;
    end;
******************************************************************************}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>선 끝을 평평하게, 둥글게 또는 사각형으로 마감하는 방식.</summary>
  TSvgLineCap = (lcButt, lcRound, lcSquare);
  /// <summary>선분이 만나는 모서리를 뾰족하게, 둥글게 또는 비스듬히 깎아 잇는 방식.</summary>
  TSvgLineJoin = (ljMiter, ljRound, ljBevel);
  /// <summary>텍스트의 시작, 가운데 또는 끝을 지정한 X 좌표에 맞추는 방식.</summary>
  TSvgTextAnchor = (taStart, taMiddle, taEnd);
  /// <summary>텍스트를 보통 굵기 또는 굵게 표시하는 설정.</summary>
  TSvgFontWeight = (fwNormal, fwBold);
  /// <summary>텍스트를 일반체 또는 이탤릭체로 표시하는 설정.</summary>
  TSvgFontStyle = (fsNormal, fsItalic);
  /// <summary>경로의 내부를 교차 방향의 합 또는 교차 횟수의 홀짝으로 판정하는 규칙.</summary>
  TSvgFillRule = (frNonZero, frEvenOdd);
  /// <summary>텍스트의 수직 기준선. <c>sbTextBeforeEdge</c> 는 지정 Y 를 글자 <b>상단</b>으로
  ///   삼는다 — D2D <c>DrawText</c> 가 Y 를 top 으로 해석하므로, 같은 좌표로 그린 래스터/벡터
  ///   출력을 맞추려면 이 값이 필요하다(SVG 기본값은 베이스라인 기준이라 한 줄만큼 어긋난다).</summary>
  TSvgBaseline = (
    sbAuto,
    sbTextBeforeEdge,
    sbCentral,
    sbTextAfterEdge
  );

/// <summary>SVG 숫자를 로케일 독립('.' 소수점)·가변정밀도로 문자열화합니다.</summary>
function SvgNum(AValue: Single): string;

/// <summary>transform="translate(tx ty)" 값을 만듭니다.</summary>
function SvgTranslate(ATX, ATY: Single): string;
/// <summary>transform="rotate(deg)" 값을 만듭니다.</summary>
function SvgRotate(ADegrees: Single): string; overload;
/// <summary>transform="rotate(deg cx cy)" — 지정 중심 기준 회전.</summary>
function SvgRotate(ADegrees, ACX, ACY: Single): string; overload;
/// <summary>transform="scale(s)" 값을 만듭니다.</summary>
function SvgScale(AScale: Single): string; overload;
/// <summary>transform="scale(sx sy)" 값을 만듭니다.</summary>
function SvgScale(ASX, ASY: Single): string; overload;
/// <summary>transform="matrix(a b c d e f)" 값을 만듭니다.</summary>
function SvgMatrix(AA, AB, AC, AD, AE, AF: Single): string;

type
  /// <summary>
  ///   SVG 스트로크/채움 스타일
  /// </summary>
  TSvgStyle = record
    Fill: string;
    FillOpacity: Single;
    FillRule: TSvgFillRule;
    Stroke: string;
    StrokeOpacity: Single;
    StrokeWidth: Single;
    StrokeDashArray: string;   // 예: '4 2' (빈 문자열이면 실선)
    LineCap: TSvgLineCap;
    LineJoin: TSvgLineJoin;
    Opacity: Single;
    /// <summary>채움과 외곽선이 없고 불투명도는 1인 스타일을 반환한다.</summary>
    class function Default: TSvgStyle; static;
    /// <summary>채움, 외곽선, 불투명도 설정을 SVG 속성 문자열로 변환한다.</summary>
    /// <remarks>주의: 외곽선 색이 비어 있으면 외곽선 속성을 모두 생략하고, 너비가 0 이하이면 SVG 기본 너비가 적용될 수 있다.</remarks>
    function ToAttr: string;
  end;

  /// <summary>
  ///   SVG 그래디언트 정지점
  /// </summary>
  TSvgGradientStop = record
    Offset: Single;
    Color: string;
    Opacity: Single;
    constructor Create(AOffset: Single; const AColor: string; AOpacity: Single = 1.0);
  end;

  /// <summary>
  ///   Fluent SVG path(d 속성) 빌더. 절대/상대 명령을 체이닝해 경로를 조립합니다.
  ///   예: TSvgPath.New.MoveTo(4, 4).LineTo(20, 4).LineTo(12, 20).Close.ToString
  /// </summary>
  TSvgPath = record
  private
    FData: string;
    procedure AppendCmd(const ACmd: string);
  public
    /// <summary>빈 path 를 만듭니다.</summary>
    class function New: TSvgPath; static;
    /// <summary>절대 이동 (M x y).</summary>
    function MoveTo(AX, AY: Single): TSvgPath;
    /// <summary>상대 이동 (m dx dy).</summary>
    function MoveBy(ADX, ADY: Single): TSvgPath;
    /// <summary>절대 직선 (L x y).</summary>
    function LineTo(AX, AY: Single): TSvgPath;
    /// <summary>상대 직선 (l dx dy).</summary>
    function LineBy(ADX, ADY: Single): TSvgPath;
    /// <summary>수평선 (H x).</summary>
    function HLineTo(AX: Single): TSvgPath;
    /// <summary>수직선 (V y).</summary>
    function VLineTo(AY: Single): TSvgPath;
    /// <summary>3차 베지어 (C x1 y1 x2 y2 x y).</summary>
    function CurveTo(AX1, AY1, AX2, AY2, AX, AY: Single): TSvgPath;
    /// <summary>부드러운 3차 베지어 (S x2 y2 x y).</summary>
    function SmoothCurveTo(AX2, AY2, AX, AY: Single): TSvgPath;
    /// <summary>2차 베지어 (Q x1 y1 x y).</summary>
    function QuadTo(AX1, AY1, AX, AY: Single): TSvgPath;
    /// <summary>호 (A rx ry xRot largeArc sweep x y).</summary>
    function ArcTo(ARX, ARY, AXRotDeg: Single; ALargeArc, ASweep: Boolean; AX, AY: Single): TSvgPath;
    /// <summary>경로 닫기 (Z).</summary>
    function Close: TSvgPath;
    /// <summary>완성된 d 속성 문자열을 반환합니다.</summary>
    function ToString: string;
  end;

  /// <summary>
  ///   SVG 문서 빌더
  /// </summary>
  TSvgBuilder = class
  private
    FDefs: TStringBuilder;
    FElements: TStringBuilder;
    FGradientCount: Integer;
    FHeight: Single;
    FViewBox: string;
    FWidth: Single;

    function EscapeXml(const AText: string): string;
    function FloatStr(AValue: Single): string;
    function PointsToStr(const APoints: array of Single): string;
  public
    constructor Create(AWidth, AHeight: Single); overload;
    constructor Create(AWidth, AHeight: Single; const AViewBox: string); overload;
    destructor Destroy; override;

    { 기본 도형 }

    /// <summary>
    ///   원 추가
    /// </summary>
    function AddCircle(ACX, ACY, AR: Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>중심과 반지름으로 원을 추가하고 채움색과 외곽선을 지정한다.</summary>
    function AddCircle(ACX, ACY, AR: Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   타원 추가
    /// </summary>
    function AddEllipse(ACX, ACY, ARX, ARY: Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>중심과 가로·세로 반지름으로 타원을 추가하고 채움색과 외곽선을 지정한다.</summary>
    function AddEllipse(ACX, ACY, ARX, ARY: Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   이미지 참조 추가 (Base64 또는 URL)
    /// </summary>
    /// <param name="AHref">
    ///   이미지 URL 또는 data:image/png;base64,... 형태
    /// </param>
    function AddImage(AX, AY, AWidth, AHeight: Single; const AHref: string): TSvgBuilder;

    /// <summary>
    ///   선분 추가
    /// </summary>
    function AddLine(AX1, AY1, AX2, AY2: Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>두 점을 잇는 선분을 지정한 외곽선 색과 너비로 추가한다.</summary>
    function AddLine(AX1, AY1, AX2, AY2: Single; const AStroke: string;
      AStrokeWidth: Single = 1): TSvgBuilder; overload;

    /// <summary>
    ///   SVG path 데이터 추가
    /// </summary>
    function AddPath(const AData: string; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>SVG 경로 명령 문자열을 <c>d</c> 속성에 넣고 채움색과 외곽선을 지정한다.</summary>
    /// <remarks>주의: <c>AData</c>를 XML 이스케이프 없이 삽입하므로 따옴표 등이 포함되면 SVG가 깨질 수 있다.</remarks>
    function AddPath(const AData: string; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>Fluent 빌더로 만든 경로를 추가합니다.</summary>
    function AddPath(const APath: TSvgPath; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>경로 빌더가 만든 명령을 <c>d</c> 속성에 넣고 채움색과 외곽선을 지정한다.</summary>
    function AddPath(const APath: TSvgPath; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   다각형 추가 (자동 닫힘)
    /// </summary>
    function AddPolygon(const APoints: array of Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>X·Y 좌표 쌍을 잇고 마지막 점을 첫 점에 연결하는 다각형을 지정한 채움색과 외곽선으로 추가한다.</summary>
    /// <remarks>주의: 좌표 값이 홀수 개이면 마지막 값은 무시한다.</remarks>
    function AddPolygon(const APoints: array of Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   폴리라인 추가 (열린 도형)
    /// </summary>
    function AddPolyline(const APoints: array of Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>X·Y 좌표 쌍을 순서대로 잇는 열린 꺾은선을 지정한 채움색과 외곽선으로 추가한다.</summary>
    /// <remarks>주의: 좌표 값이 홀수 개이면 마지막 값은 무시한다.</remarks>
    function AddPolyline(const APoints: array of Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   원시 SVG XML 직접 추가
    /// </summary>
    function AddRaw(const ASvgXml: string): TSvgBuilder;

    /// <summary>
    ///   사각형 추가
    /// </summary>
    function AddRect(AX, AY, AWidth, AHeight: Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>왼쪽 위 좌표와 너비·높이로 사각형을 추가하고 채움색과 외곽선을 지정한다.</summary>
    function AddRect(AX, AY, AWidth, AHeight: Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   둥근 모서리 사각형 추가
    /// </summary>
    function AddRoundRect(AX, AY, AWidth, AHeight, ARX, ARY: Single; const AStyle: TSvgStyle): TSvgBuilder; overload;
    /// <summary>사각형에 가로·세로 모서리 반지름을 적용하고 채움색과 외곽선을 지정해 추가한다.</summary>
    function AddRoundRect(AX, AY, AWidth, AHeight, ARX, ARY: Single; const AFill: string = 'none'; const AStroke: string = ''; AStrokeWidth: Single = 0): TSvgBuilder; overload;

    /// <summary>
    ///   텍스트 추가
    /// </summary>
    /// <param name="ABaseline">Y 좌표의 해석 기준. 기본값 <c>sbAuto</c> 는 SVG 기본(베이스라인).</param>
    /// <param name="ATransform">transform 속성 값. 회전 텍스트는 <c>SvgRotate(deg, cx, cy)</c> 로 만든다.</param>
    function AddText(AX, AY: Single; const AText: string; AFontSize: Single;
      const AStyle: TSvgStyle; const AFontFamily: string = 'sans-serif';
      AAnchor: TSvgTextAnchor = taStart; AWeight: TSvgFontWeight = fwNormal;
      AFontStyle: TSvgFontStyle = fsNormal; ABaseline: TSvgBaseline = sbAuto;
      const ATransform: string = ''): TSvgBuilder; overload;
    /// <summary>지정한 기준선 좌표에 텍스트를 추가하고 크기, 채움색, 글꼴, 가로 정렬을 지정한다.</summary>
    function AddText(AX, AY: Single; const AText: string;
      AFontSize: Single = 16; const AFill: string = '#000000';
      const AFontFamily: string = 'sans-serif';
      AAnchor: TSvgTextAnchor = taStart): TSvgBuilder; overload;

    { 그래디언트 }

    /// <summary>
    ///   선형 그래디언트 정의 추가. 반환된 ID를 fill에 url(#id)로 사용
    /// </summary>
    function AddLinearGradient(AX1, AY1, AX2, AY2: Single; const AStops: array of TSvgGradientStop): string;

    /// <summary>
    ///   방사형 그래디언트 정의 추가
    /// </summary>
    function AddRadialGradient(ACX, ACY, AR: Single; const AStops: array of TSvgGradientStop): string;

    { 그룹 }

    /// <summary>
    ///   그룹 시작 (transform 등 속성 지정 가능)
    /// </summary>
    function BeginGroup(const ATransform: string = ''; const AId: string = ''; AOpacity: Single = 1.0): TSvgBuilder;
    /// <summary>
    ///   그룹 종료
    /// </summary>
    function EndGroup: TSvgBuilder;

    { defs 직접 추가 }

    /// <summary>
    ///   defs 섹션에 원시 XML 추가
    /// </summary>
    function AddDef(const ADefXml: string): TSvgBuilder;

    { 출력 }

    /// <summary>
    ///   파일로 저장 (UTF-8)
    /// </summary>
    procedure SaveToFile(const APath: string);
    /// <summary>
    ///   스트림으로 저장
    /// </summary>
    procedure SaveToStream(AStream: TStream);
    /// <summary>
    ///   SVG 문자열 반환
    /// </summary>
    function ToString: string; override;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils;
{$ENDREGION}

const
  LINE_CAP_NAMES: array[TSvgLineCap] of string = ('butt', 'round', 'square');
  LINE_JOIN_NAMES: array[TSvgLineJoin] of string = ('miter', 'round', 'bevel');
  TEXT_ANCHOR_NAMES: array[TSvgTextAnchor] of string = ('start', 'middle', 'end');

var
  { SVG 숫자 출력은 로케일 무관 '.' 소수점이어야 한다 — 콤마 로케일에서 "1,5" 같은 malformed SVG 방지. }
  GSvgFmt: TFormatSettings;

{ 유닛 헬퍼 }

function SvgNum(AValue: Single): string;
begin
  Result := FormatFloat('0.####', AValue, GSvgFmt);
end;

function SvgTranslate(ATX, ATY: Single): string;
begin
  Result := Format('translate(%s %s)', [SvgNum(ATX), SvgNum(ATY)]);
end;

function SvgRotate(ADegrees: Single): string;
begin
  Result := Format('rotate(%s)', [SvgNum(ADegrees)]);
end;

function SvgRotate(ADegrees, ACX, ACY: Single): string;
begin
  Result := Format('rotate(%s %s %s)', [SvgNum(ADegrees), SvgNum(ACX), SvgNum(ACY)]);
end;

function SvgScale(AScale: Single): string;
begin
  Result := Format('scale(%s)', [SvgNum(AScale)]);
end;

function SvgScale(ASX, ASY: Single): string;
begin
  Result := Format('scale(%s %s)', [SvgNum(ASX), SvgNum(ASY)]);
end;

function SvgMatrix(AA, AB, AC, AD, AE, AF: Single): string;
begin
  Result := Format('matrix(%s %s %s %s %s %s)',
    [SvgNum(AA), SvgNum(AB), SvgNum(AC), SvgNum(AD), SvgNum(AE), SvgNum(AF)]);
end;

{$REGION 'TSvgPath'}
class function TSvgPath.New: TSvgPath;
begin
  Result.FData := '';
end;

procedure TSvgPath.AppendCmd(const ACmd: string);
begin
  if FData <> '' then
  begin
    FData := FData + ' ';
  end;

  FData := FData + ACmd;
end;

function TSvgPath.MoveTo(AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('M %s %s', [SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.MoveBy(ADX, ADY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('m %s %s', [SvgNum(ADX), SvgNum(ADY)]));
end;

function TSvgPath.LineTo(AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('L %s %s', [SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.LineBy(ADX, ADY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('l %s %s', [SvgNum(ADX), SvgNum(ADY)]));
end;

function TSvgPath.HLineTo(AX: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('H %s', [SvgNum(AX)]));
end;

function TSvgPath.VLineTo(AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('V %s', [SvgNum(AY)]));
end;

function TSvgPath.CurveTo(AX1, AY1, AX2, AY2, AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('C %s %s %s %s %s %s',
    [SvgNum(AX1), SvgNum(AY1), SvgNum(AX2), SvgNum(AY2), SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.SmoothCurveTo(AX2, AY2, AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('S %s %s %s %s', [SvgNum(AX2), SvgNum(AY2), SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.QuadTo(AX1, AY1, AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('Q %s %s %s %s', [SvgNum(AX1), SvgNum(AY1), SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.ArcTo(ARX, ARY, AXRotDeg: Single; ALargeArc, ASweep: Boolean; AX, AY: Single): TSvgPath;
begin
  Result := Self;
  Result.AppendCmd(Format('A %s %s %s %d %d %s %s',
    [SvgNum(ARX), SvgNum(ARY), SvgNum(AXRotDeg), Ord(ALargeArc), Ord(ASweep), SvgNum(AX), SvgNum(AY)]));
end;

function TSvgPath.Close: TSvgPath;
begin
  Result := Self;
  Result.AppendCmd('Z');
end;

function TSvgPath.ToString: string;
begin
  Result := FData;
end;
{$ENDREGION}

{$REGION 'TSvgStyle'}
class function TSvgStyle.Default: TSvgStyle;
begin
  Result.Fill := 'none';
  Result.FillOpacity := 1.0;
  Result.FillRule := frNonZero;
  Result.Stroke := '';
  Result.StrokeOpacity := 1.0;
  Result.StrokeWidth := 0;
  Result.StrokeDashArray := '';
  Result.LineCap := lcButt;
  Result.LineJoin := ljMiter;
  Result.Opacity := 1.0;
end;

function TSvgStyle.ToAttr: string;
begin
  var LSb := TStringBuilder.Create;
  try
    if Fill <> '' then
      LSb.AppendFormat(' fill="%s"', [Fill]);
    if (FillOpacity < 1.0) and (FillOpacity >= 0) then
      LSb.Append(Format(' fill-opacity="%.2f"', [FillOpacity], GSvgFmt));
    if FillRule = frEvenOdd then
      LSb.Append(' fill-rule="evenodd"');
    if Stroke <> '' then
    begin
      LSb.AppendFormat(' stroke="%s"', [Stroke]);
      if StrokeWidth > 0 then
        LSb.Append(Format(' stroke-width="%.4g"', [StrokeWidth], GSvgFmt));
      if StrokeOpacity < 1.0 then
        LSb.Append(Format(' stroke-opacity="%.2f"', [StrokeOpacity], GSvgFmt));
      if StrokeDashArray <> '' then
        LSb.AppendFormat(' stroke-dasharray="%s"', [StrokeDashArray]);
      if LineCap <> lcButt then
        LSb.AppendFormat(' stroke-linecap="%s"', [LINE_CAP_NAMES[LineCap]]);
      if LineJoin <> ljMiter then
        LSb.AppendFormat(' stroke-linejoin="%s"', [LINE_JOIN_NAMES[LineJoin]]);
    end;

    if (Opacity < 1.0) and (Opacity >= 0) then
      LSb.Append(Format(' opacity="%.2f"', [Opacity], GSvgFmt));
    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;

{ TSvgGradientStop }

{$ENDREGION}

{$REGION 'TSvgGradientStop'}
constructor TSvgGradientStop.Create(AOffset: Single; const AColor: string; AOpacity: Single);
begin
  Offset := AOffset;
  Color := AColor;
  Opacity := AOpacity;
end;

{ TSvgBuilder }

{$ENDREGION}

{$REGION 'TSvgBuilder'}
constructor TSvgBuilder.Create(AWidth, AHeight: Single);
begin
  inherited Create;
  FWidth := AWidth;
  FHeight := AHeight;
  FDefs := TStringBuilder.Create;
  FElements := TStringBuilder.Create;
end;

constructor TSvgBuilder.Create(AWidth, AHeight: Single; const AViewBox: string);
begin
  Create(AWidth, AHeight);
  FViewBox := AViewBox;
end;

destructor TSvgBuilder.Destroy;
begin
  FDefs.Free;
  FElements.Free;
  inherited;
end;

function TSvgBuilder.EscapeXml(const AText: string): string;
begin
  { 주의: XML 1.0 에 쓸 수 없는 제어 문자(탭·줄바꿈 말고 #0~#31)는 뺀다 — 라벨·셀 값에 하나만 섞여도 브라우저·편집기가
    문서 전체를 파싱 오류로 거부했다. 엔티티(&#11;)로도 쓸 수 없는 문자들이다. }
  Result := AText;
  for var I := Length(Result) downto 1 do
  begin
    if (Result[I] < #32) and not CharInSet(Result[I], [#9, #10, #13]) then
    begin
      Delete(Result, I, 1);
    end;
  end;

  Result := Result.Replace('&', '&amp;');
  Result := Result.Replace('<', '&lt;');
  Result := Result.Replace('>', '&gt;');
  Result := Result.Replace('"', '&quot;');
  Result := Result.Replace('''', '&apos;');
end;

function TSvgBuilder.FloatStr(AValue: Single): string;
begin
  Result := FormatFloat('0.####', AValue, GSvgFmt);
end;

{ 기본 도형 }

function TSvgBuilder.AddCircle(ACX, ACY, AR: Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <circle cx="%s" cy="%s" r="%s"%s/>'#10,
    [FloatStr(ACX), FloatStr(ACY), FloatStr(AR), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddCircle(ACX, ACY, AR: Single; const AFill, AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddCircle(ACX, ACY, AR, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddEllipse(ACX, ACY, ARX, ARY: Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <ellipse cx="%s" cy="%s" rx="%s" ry="%s"%s/>'#10,
    [FloatStr(ACX), FloatStr(ACY), FloatStr(ARX), FloatStr(ARY), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddEllipse(ACX, ACY, ARX, ARY: Single; const AFill, AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddEllipse(ACX, ACY, ARX, ARY, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddImage(AX, AY, AWidth, AHeight: Single; const AHref: string): TSvgBuilder;
begin
  FElements.AppendFormat('  <image x="%s" y="%s" width="%s" height="%s" href="%s"/>'#10,
    [FloatStr(AX), FloatStr(AY), FloatStr(AWidth), FloatStr(AHeight), EscapeXml(AHref)]);
  Result := Self;
end;

function TSvgBuilder.AddLine(AX1, AY1, AX2, AY2: Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <line x1="%s" y1="%s" x2="%s" y2="%s"%s/>'#10,
    [FloatStr(AX1), FloatStr(AY1), FloatStr(AX2), FloatStr(AY2), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddLine(AX1, AY1, AX2, AY2: Single; const AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  LStyle.Stroke := AStroke;
  LStyle.StrokeWidth := AStrokeWidth;
  AddLine(AX1, AY1, AX2, AY2, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddPath(const AData: string; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <path d="%s"%s/>'#10, [AData, AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddPath(const AData, AFill, AStroke: string; AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddPath(AData, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddPath(const APath: TSvgPath; const AStyle: TSvgStyle): TSvgBuilder;
begin
  AddPath(APath.ToString, AStyle);
  Result := Self;
end;

function TSvgBuilder.AddPath(const APath: TSvgPath; const AFill, AStroke: string; AStrokeWidth: Single): TSvgBuilder;
begin
  AddPath(APath.ToString, AFill, AStroke, AStrokeWidth);
  Result := Self;
end;

function TSvgBuilder.PointsToStr(const APoints: array of Single): string;
var
  LSb: TStringBuilder;
begin
  LSb := TStringBuilder.Create;
  try
    var I := 0;
    while I < Length(APoints) - 1 do
    begin
      if I > 0 then
      begin
        LSb.Append(' ');
      end;

      LSb.AppendFormat('%s,%s', [FloatStr(APoints[I]), FloatStr(APoints[I + 1])]);
      Inc(I, 2);
    end;
    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;

function TSvgBuilder.AddPolygon(const APoints: array of Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <polygon points="%s"%s/>'#10, [PointsToStr(APoints), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddPolygon(const APoints: array of Single; const AFill, AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddPolygon(APoints, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddPolyline(const APoints: array of Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <polyline points="%s"%s/>'#10, [PointsToStr(APoints), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddPolyline(const APoints: array of Single; const AFill, AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddPolyline(APoints, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddRaw(const ASvgXml: string): TSvgBuilder;
begin
  FElements.AppendLine(ASvgXml);
  Result := Self;
end;

function TSvgBuilder.AddRect(AX, AY, AWidth, AHeight: Single; const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <rect x="%s" y="%s" width="%s" height="%s"%s/>'#10,
    [FloatStr(AX), FloatStr(AY), FloatStr(AWidth), FloatStr(AHeight), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddRect(AX, AY, AWidth, AHeight: Single; const AFill, AStroke: string;
  AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddRect(AX, AY, AWidth, AHeight, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddRoundRect(AX, AY, AWidth, AHeight, ARX, ARY: Single;
  const AStyle: TSvgStyle): TSvgBuilder;
begin
  FElements.AppendFormat('  <rect x="%s" y="%s" width="%s" height="%s" rx="%s" ry="%s"%s/>'#10,
    [FloatStr(AX), FloatStr(AY), FloatStr(AWidth), FloatStr(AHeight),
     FloatStr(ARX), FloatStr(ARY), AStyle.ToAttr]);
  Result := Self;
end;

function TSvgBuilder.AddRoundRect(AX, AY, AWidth, AHeight, ARX, ARY: Single;
  const AFill, AStroke: string; AStrokeWidth: Single): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  if AFill <> '' then
  begin
    LStyle.Fill := AFill;
  end;

  if AStroke <> '' then
  begin
    LStyle.Stroke := AStroke;
    LStyle.StrokeWidth := AStrokeWidth;
  end;
  AddRoundRect(AX, AY, AWidth, AHeight, ARX, ARY, LStyle);
  Result := Self;
end;

function TSvgBuilder.AddText(AX, AY: Single; const AText: string; AFontSize: Single;
  const AStyle: TSvgStyle; const AFontFamily: string; AAnchor: TSvgTextAnchor;
  AWeight: TSvgFontWeight; AFontStyle: TSvgFontStyle; ABaseline: TSvgBaseline;
  const ATransform: string): TSvgBuilder;
const
  BASELINE_NAMES: array[TSvgBaseline] of string =
    ('', 'text-before-edge', 'central', 'text-after-edge');
begin
  var LAttr := AStyle.ToAttr;
  LAttr := LAttr + Format(' font-size="%.4g"', [AFontSize], GSvgFmt);
  if AFontFamily <> '' then
    LAttr := LAttr + Format(' font-family="%s"', [EscapeXml(AFontFamily)]);
  if AAnchor <> taStart then
    LAttr := LAttr + Format(' text-anchor="%s"', [TEXT_ANCHOR_NAMES[AAnchor]]);
  if AWeight = fwBold then
    LAttr := LAttr + ' font-weight="bold"';
  if AFontStyle = fsItalic then
    LAttr := LAttr + ' font-style="italic"';
  if ABaseline <> sbAuto then
    LAttr := LAttr + Format(' dominant-baseline="%s"', [BASELINE_NAMES[ABaseline]]);
  if ATransform <> '' then
    LAttr := LAttr + Format(' transform="%s"', [ATransform]);

  FElements.AppendFormat('  <text x="%s" y="%s"%s>%s</text>'#10,
    [FloatStr(AX), FloatStr(AY), LAttr, EscapeXml(AText)]);
  Result := Self;
end;

function TSvgBuilder.AddText(AX, AY: Single; const AText: string;
  AFontSize: Single; const AFill, AFontFamily: string; AAnchor: TSvgTextAnchor): TSvgBuilder;
begin
  var LStyle := TSvgStyle.Default;
  LStyle.Fill := AFill;
  AddText(AX, AY, AText, AFontSize, LStyle, AFontFamily, AAnchor);
  Result := Self;
end;

{ 그래디언트 }

function TSvgBuilder.AddLinearGradient(AX1, AY1, AX2, AY2: Single;
  const AStops: array of TSvgGradientStop): string;
begin
  Inc(FGradientCount);
  Result := Format('grad%d', [FGradientCount]);

  FDefs.AppendFormat('    <linearGradient id="%s" x1="%s" y1="%s" x2="%s" y2="%s">'#10,
    [Result, FloatStr(AX1), FloatStr(AY1), FloatStr(AX2), FloatStr(AY2)]);
  for var LStop in AStops do
  begin
    FDefs.Append(Format('      <stop offset="%.2f" stop-color="%s"', [LStop.Offset, LStop.Color], GSvgFmt));
    if LStop.Opacity < 1.0 then
      FDefs.Append(Format(' stop-opacity="%.2f"', [LStop.Opacity], GSvgFmt));
    FDefs.Append('/>'#10);
  end;
  FDefs.AppendLine('    </linearGradient>');

  Result := Format('url(#%s)', [Result]);
end;

function TSvgBuilder.AddRadialGradient(ACX, ACY, AR: Single;
  const AStops: array of TSvgGradientStop): string;
begin
  Inc(FGradientCount);
  Result := Format('grad%d', [FGradientCount]);

  FDefs.AppendFormat('    <radialGradient id="%s" cx="%s" cy="%s" r="%s">'#10,
    [Result, FloatStr(ACX), FloatStr(ACY), FloatStr(AR)]);
  for var LStop in AStops do
  begin
    FDefs.Append(Format('      <stop offset="%.2f" stop-color="%s"', [LStop.Offset, LStop.Color], GSvgFmt));
    if LStop.Opacity < 1.0 then
      FDefs.Append(Format(' stop-opacity="%.2f"', [LStop.Opacity], GSvgFmt));
    FDefs.Append('/>'#10);
  end;
  FDefs.AppendLine('    </radialGradient>');

  Result := Format('url(#%s)', [Result]);
end;

{ 그룹 }

function TSvgBuilder.BeginGroup(const ATransform, AId: string; AOpacity: Single): TSvgBuilder;
begin
  var LAttr := '';
  if AId <> '' then
    LAttr := LAttr + Format(' id="%s"', [EscapeXml(AId)]);
  if ATransform <> '' then
    LAttr := LAttr + Format(' transform="%s"', [ATransform]);
  if AOpacity < 1.0 then
    LAttr := LAttr + Format(' opacity="%.2f"', [AOpacity], GSvgFmt);
  FElements.AppendFormat('  <g%s>'#10, [LAttr]);
  Result := Self;
end;

function TSvgBuilder.EndGroup: TSvgBuilder;
begin
  FElements.AppendLine('  </g>');
  Result := Self;
end;

function TSvgBuilder.AddDef(const ADefXml: string): TSvgBuilder;
begin
  FDefs.AppendLine('    ' + ADefXml);
  Result := Self;
end;

{ 출력 }

function TSvgBuilder.ToString: string;
begin
  var LSb := TStringBuilder.Create;
  try
    LSb.Append('<?xml version="1.0" encoding="UTF-8"?>'#10);
    { xlink 는 SVG 1.1 소비자(옛 Inkscape·librsvg·Batik·Qt SVG)가 <use>·<image> 의 참조를 읽는 이름공간이다. }
    LSb.AppendFormat('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%s" height="%s"',
      [FloatStr(FWidth), FloatStr(FHeight)]);
    if FViewBox <> '' then
      LSb.AppendFormat(' viewBox="%s"', [FViewBox]);
    LSb.Append('>'#10);

    if FDefs.Length > 0 then
    begin
      LSb.AppendLine('  <defs>');
      LSb.Append(FDefs.ToString);
      LSb.AppendLine('  </defs>');
    end;

    LSb.Append(FElements.ToString);
    LSb.Append('</svg>'#10);
    Result := LSb.ToString;
  finally
    LSb.Free;
  end;
end;

procedure TSvgBuilder.SaveToStream(AStream: TStream);
begin
  var LBytes := TEncoding.UTF8.GetBytes(ToString);
  AStream.WriteBuffer(LBytes[0], Length(LBytes));
end;

procedure TSvgBuilder.SaveToFile(const APath: string);
begin
  TFile.WriteAllText(APath, ToString, TEncoding.UTF8);
end;

{$ENDREGION}

initialization
  GSvgFmt := TFormatSettings.Invariant;   // '.' 소수점 고정 — SVG 숫자 로케일 독립

end.
