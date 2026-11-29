/// <summary>
///   SVG 를 Delphi TGraphic 으로 노출한다. TPicture.RegisterFileFormat 로 'svg' 를 등록하므로
///   표준 VCL TImage/TDBImage 등 TPicture/TGraphic 기반 컨트롤에서 SVG 를 로드·표시할 수 있다.
///   렌더는 ThorVG(RenderSvgToBuffer) — 표시 크기에 맞춰 벡터 래스터화하므로 확대해도 선명하다.
/// </summary>
/// <remarks>
///   사용 예: Image1.Picture.LoadFromFile('icon.svg');  // 이후 TImage 가 그대로 표시
///   유닛을 uses 에 포함하기만 하면 initialization 에서 자동 등록된다.
/// </remarks>
unit SCSvgGraphic;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Windows,
  Vcl.Graphics;
{$ENDREGION}

type
  /// <summary>SVG XML 을 담아 표시 크기에 맞춰 벡터 렌더하는 TGraphic 구현.</summary>
  TSCSvgGraphic = class(TGraphic)
  strict private
    FSvg: AnsiString;    // SVG XML (UTF-8)
    FWidth: Integer;
    FHeight: Integer;
    FCacheBmp: TBitmap;  // 직전 렌더 결과 캐시(같은 크기 재요청 시 재렌더 생략)
    FCacheW: Integer;    // 캐시된 렌더 폭(px)
    FCacheH: Integer;    // 캐시된 렌더 높이(px)

    procedure InvalidateCache;
    procedure ParseSize;
  protected
    procedure Draw(ACanvas: TCanvas; const ARect: TRect); override;
    function  GetEmpty: Boolean; override;
    function  GetWidth: Integer; override;
    function  GetHeight: Integer; override;
    procedure SetWidth(AValue: Integer); override;
    procedure SetHeight(AValue: Integer); override;
  public
    destructor Destroy; override;

    procedure Assign(ASource: TPersistent); override;
    /// <summary>스트림의 현재 위치부터 끝까지 SVG XML 을 읽고, UTF-8 BOM 을 제거한 뒤 폭과 높이를 다시 계산한다.</summary>
    procedure LoadFromStream(AStream: TStream); override;
    /// <summary>담긴 SVG XML 바이트를 스트림의 현재 위치에 기록한다.</summary>
    procedure SaveToStream(AStream: TStream); override;
    /// <summary>클립보드 입력을 무시하고 현재 SVG 를 유지한다.</summary>
    procedure LoadFromClipboardFormat(AFormat: Word; AData: THandle; APalette: HPALETTE); override;
    /// <summary>클립보드 저장은 지원하지 않으며, 포맷 값은 그대로 두고 데이터와 팔레트 핸들을 0 으로 설정한다.</summary>
    procedure SaveToClipboardFormat(var AFormat: Word; var AData: THandle; var APalette: HPALETTE); override;

    /// <summary>담긴 SVG XML(UTF-8).</summary>
    property SvgText: AnsiString read FSvg;
  end;

implementation

{$REGION 'uses'}
uses
  SCThorVG;
{$ENDREGION}

{ 문자열에서 정수 부분을 파싱(공백/부호/소수 허용, 첫 숫자군만). }
function ExtractNum(const AText: string; var APos: Integer): Integer;
begin
  var LLen := Length(AText);
  while (APos <= LLen) and not CharInSet(AText[APos], ['0'..'9', '-', '.']) do
  begin
    Inc(APos);
  end;

  var LStart := APos;
  while (APos <= LLen) and CharInSet(AText[APos], ['0'..'9', '-', '.']) do
  begin
    Inc(APos);
  end;

  Result := Trunc(StrToFloatDef(Copy(AText, LStart, APos - LStart), 0, TFormatSettings.Invariant));
end;

{ 태그 문자열 안에서 실제 속성으로 쓰인 AName 의 위치를 찾는다(없으면 0).
  단어 경계 검사: 앞 문자가 공백/따옴표류여야 하고('stroke-width' 등 오매치 방지),
  이름 뒤(공백 허용)에 '=' 가 와야 한다(style="width:..." 값 내부 오매치 방지). }
function FindAttr(const ATag, AName: string): Integer;
begin
  Result := 0;
  var LLen := Length(ATag);
  var LFrom := 1;
  repeat
    var LPos := Pos(AName, ATag, LFrom);
    if LPos <= 0 then
    begin
      Exit;
    end;

    // 이름 끝 다음부터 공백을 건너뛰고 '=' 인지 확인
    var LAfter := LPos + Length(AName);
    while (LAfter <= LLen) and CharInSet(ATag[LAfter], [' ', #9, #10, #13]) do
    begin
      Inc(LAfter);
    end;

    if (LPos > 1) and CharInSet(ATag[LPos - 1], [' ', #9, #10, #13, '"', '''']) and
       (LAfter <= LLen) and (ATag[LAfter] = '=') then
    begin
      Exit(LPos);
    end;

    LFrom := LPos + 1;
  until False;
end;

{ 길이 속성(width·height)의 값(px). 없거나 백분율이면 0. }
function AttrLength(const ATag, AName: string): Integer;
begin
  Result := 0;
  var LAt := FindAttr(ATag, AName);
  if LAt <= 0 then
  begin
    Exit;
  end;

  var LP: Integer := LAt + Length(AName);
  var LValue := ExtractNum(ATag, LP);
  if (LP <= Length(ATag)) and (ATag[LP] = '%') then
  begin
    Exit;
  end;

  Result := LValue;
end;

destructor TSCSvgGraphic.Destroy;
begin
  FreeAndNil(FCacheBmp);
  inherited;
end;

procedure TSCSvgGraphic.InvalidateCache;
begin
  FreeAndNil(FCacheBmp);
  FCacheW := 0;
  FCacheH := 0;
end;

procedure TSCSvgGraphic.ParseSize;
begin
  FWidth := 0;
  FHeight := 0;
  var LSvg := string(FSvg);

  { <svg 루트 태그 구간(첫 '<svg' ~ 그 뒤 첫 '>')만 잘라 속성을 찾는다
    — 주석/스타일/자식 요소의 stroke-width 등 오매치 방지 }
  var LTag := '';
  var LOpen := Pos('<svg', LSvg);
  if LOpen > 0 then
  begin
    var LClose := Pos('>', LSvg, LOpen);
    if LClose > LOpen then
    begin
      LTag := Copy(LSvg, LOpen, LClose - LOpen + 1);
    end;
  end;

  if LTag = '' then
  begin
    LTag := LSvg;   // 루트 태그를 못 찾으면 기존처럼 전체에서 검색(방어적 폴백)
  end;

  { 주의: 고유 크기는 width·height 다 — viewBox 는 좌표계일 뿐이다. viewBox 를 먼저 쓰면 Material Symbols 처럼
    width="24" viewBox="0 -960 960 960" 인 아이콘이 960 x 960 이 되어 AutoSize 인 TImage 가 40배로 커졌다.
    백분율(width="100%")은 크기가 아니므로 건너뛰고, 없는 쪽만 viewBox 로 채운다. }
  FWidth := AttrLength(LTag, 'width');
  FHeight := AttrLength(LTag, 'height');

  var LVb := FindAttr(LTag, 'viewBox');
  if (LVb > 0) and ((FWidth <= 0) or (FHeight <= 0)) then
  begin
    var LP := LVb;
    ExtractNum(LTag, LP);   // minx
    ExtractNum(LTag, LP);   // miny
    var LVbW := ExtractNum(LTag, LP);
    var LVbH := ExtractNum(LTag, LP);

    // 한쪽만 있으면 viewBox 의 비율로 다른 쪽을 정한다(브라우저와 같다).
    if (FWidth > 0) and (LVbW > 0) then
    begin
      FHeight := Round(FWidth * LVbH / LVbW);
    end
    else
    if (FHeight > 0) and (LVbH > 0) then
    begin
      FWidth := Round(FHeight * LVbW / LVbH);
    end
    else
    begin
      FWidth := LVbW;
      FHeight := LVbH;
    end;
  end;

  { 최종 기본값 }
  if FWidth <= 0 then
  begin
    FWidth := 24;
  end;

  if FHeight <= 0 then
  begin
    FHeight := 24;
  end;
end;

procedure TSCSvgGraphic.Draw(ACanvas: TCanvas; const ARect: TRect);
const
  MAX_RENDER_DIM = 4096;   // 렌더 버퍼 각 변 상한(px) — 무제한 요청 시 메모리 폭주 방지(8000×8000=256MB 급)
begin
  if FSvg = '' then
  begin
    Exit;
  end;

  var LW := ARect.Width;
  var LH := ARect.Height;
  if (LW <= 0) or (LH <= 0) then
  begin
    Exit;
  end;

  { 렌더 치수를 상한으로 클램프(종횡비 유지) — 초과분은 렌더 후 StretchDraw 로 확대 }
  var LRenderW := LW;
  var LRenderH := LH;
  if LRenderW > MAX_RENDER_DIM then
  begin
    LRenderH := MulDiv(LRenderH, MAX_RENDER_DIM, LRenderW);
    LRenderW := MAX_RENDER_DIM;
  end;

  if LRenderH > MAX_RENDER_DIM then
  begin
    LRenderW := MulDiv(LRenderW, MAX_RENDER_DIM, LRenderH);
    LRenderH := MAX_RENDER_DIM;
  end;

  if LRenderW < 1 then
  begin
    LRenderW := 1;
  end;

  if LRenderH < 1 then
  begin
    LRenderH := 1;
  end;

  { 같은 크기 재요청이면 캐시 재사용 — 매 Paint 풀 벡터 렌더 회피. SVG 변경 시 InvalidateCache 로 무효화 }
  if not Assigned(FCacheBmp) or (FCacheW <> LRenderW) or (FCacheH <> LRenderH) then
  begin
    var LBuf: TArray<Cardinal>;
    if not RenderSvgToBuffer(FSvg, LRenderW, LRenderH, LBuf) then
    begin
      Exit;
    end;

    if not Assigned(FCacheBmp) then
    begin
      FCacheBmp := TBitmap.Create;
    end;

    FCacheBmp.PixelFormat := pf32bit;
    FCacheBmp.SetSize(LRenderW, LRenderH);
    FCacheBmp.AlphaFormat := afPremultiplied;   // 버퍼는 BGRA premultiplied(D2D 동일) → 알파 블렌딩
    for var Y := 0 to LRenderH - 1 do
    begin
      Move(LBuf[Y * LRenderW], PCardinal(FCacheBmp.ScanLine[Y])^, LRenderW * SizeOf(Cardinal));
    end;

    FCacheW := LRenderW;
    FCacheH := LRenderH;
  end;

  if (LRenderW = LW) and (LRenderH = LH) then
  begin
    ACanvas.Draw(ARect.Left, ARect.Top, FCacheBmp);
  end
  else
  begin
    ACanvas.StretchDraw(ARect, FCacheBmp);   // 클램프된 버퍼를 요청 크기로 확대
  end;
end;

function TSCSvgGraphic.GetEmpty: Boolean;
begin
  Result := FSvg = '';
end;

function TSCSvgGraphic.GetWidth: Integer;
begin
  Result := FWidth;
end;

function TSCSvgGraphic.GetHeight: Integer;
begin
  Result := FHeight;
end;

procedure TSCSvgGraphic.SetWidth(AValue: Integer);
begin
  if AValue > 0 then
  begin
    FWidth := AValue;
  end;
end;

procedure TSCSvgGraphic.SetHeight(AValue: Integer);
begin
  if AValue > 0 then
  begin
    FHeight := AValue;
  end;
end;

procedure TSCSvgGraphic.Assign(ASource: TPersistent);
begin
  if ASource is TSCSvgGraphic then
  begin
    FSvg := TSCSvgGraphic(ASource).FSvg;
    FWidth := TSCSvgGraphic(ASource).FWidth;
    FHeight := TSCSvgGraphic(ASource).FHeight;
    InvalidateCache;   // SVG 데이터가 바뀌었으므로 렌더 캐시 무효화
    Changed(Self);
  end
  else
  begin
    inherited Assign(ASource);
  end;
end;

procedure TSCSvgGraphic.LoadFromStream(AStream: TStream);
begin
  var LSize := AStream.Size - AStream.Position;
  SetLength(FSvg, LSize);
  if LSize > 0 then
  begin
    AStream.ReadBuffer(FSvg[1], LSize);
  end;

  { UTF-8 BOM 제거 }
  if (LSize >= 3) and (Byte(FSvg[1]) = $EF) and (Byte(FSvg[2]) = $BB) and (Byte(FSvg[3]) = $BF) then
  begin
    Delete(FSvg, 1, 3);
  end;

  ParseSize;
  InvalidateCache;   // SVG 데이터가 바뀌었으므로 렌더 캐시 무효화
  Changed(Self);
end;

procedure TSCSvgGraphic.SaveToStream(AStream: TStream);
begin
  if FSvg <> '' then
  begin
    AStream.WriteBuffer(FSvg[1], Length(FSvg));
  end;
end;

procedure TSCSvgGraphic.LoadFromClipboardFormat(AFormat: Word; AData: THandle; APalette: HPALETTE);
begin
  // SVG 는 표준 클립보드 포맷이 없어 미지원(무시).
end;

procedure TSCSvgGraphic.SaveToClipboardFormat(var AFormat: Word; var AData: THandle; var APalette: HPALETTE);
begin
  // 미지원.
  AData := 0;
  APalette := 0;
end;

initialization
  TPicture.RegisterFileFormat('svg', 'SVG 이미지', TSCSvgGraphic);

finalization
  TPicture.UnregisterGraphicClass(TSCSvgGraphic);

end.
