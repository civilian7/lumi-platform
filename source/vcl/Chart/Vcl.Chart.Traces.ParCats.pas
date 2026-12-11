/// <summary>parallel categories 트레이스 — 차원별 범주값(Z[d], 정수 카테고리 인덱스)을
/// 균등 배치한 수직 축에 범주 박스로, 인접 차원 간 흐름을 리본으로. 'parcats' 자가 등록.</summary>
unit Vcl.Chart.Traces.ParCats;

interface

{$REGION 'uses'}
uses
  Vcl.Chart.Core.Trace,
  Vcl.Chart.Render.Pipeline,
  Vcl.Canvas;
{$ENDREGION}

type
  /// <summary>parallel categories 트레이스 렌더러 구현.</summary>
  TChartParCatsRenderer = class(TInterfacedObject, IChartTraceRenderer)
  public
    /// <summary>차원별 범주 인덱스를 따라 차원 축 사이의 흐름 띠를 그린다.</summary>
    procedure Render(const ATrace: TChartTrace; const ACtx: TChartRenderContext;
      const ACanvas: TCanvasBase);
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.Types,
  System.Generics.Collections,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Color,
  Vcl.Chart.Traces.Common;
{$ENDREGION}

const
  CP_CAT_W = 12;        // 범주 박스 폭(px)
  CP_GAP = 4;           // 같은 축 범주 사이 간격(px)

{$REGION 'TChartParCatsRenderer'}
procedure TChartParCatsRenderer.Render(const ATrace: TChartTrace; const ACtx: TChartRenderContext;
  const ACanvas: TCanvasBase);
begin
  var LDims := Length(ATrace.Z);
  if LDims < 2 then
  begin
    Exit;
  end;

  var LRecords := Length(ATrace.Z[0]);
  if LRecords = 0 then
  begin
    Exit;
  end;

  var LPlot := ACtx.PlotRect;

  // 차원별 카테고리 수 + 각 카테고리 레코드 수. 번호가 NaN·음수·상한 밖인 레코드는 범주가 없다.
  var LCatCount: TArray<Integer> := nil;
  SetLength(LCatCount, LDims);
  for var D := 0 to LDims - 1 do
  begin
    var LMaxCat := 0;
    for var I := 0 to Min(LRecords, Length(ATrace.Z[D])) - 1 do
    begin
      var LC := CPIndexOf(ATrace.Z[D][I]);
      if LC < CP_MAX_INDEX_COUNT then
      begin
        LMaxCat := Max(LMaxCat, LC + 1);
      end;
    end;

    LCatCount[D] := Max(1, LMaxCat);
  end;

  // 차원별 카테고리 박스 위치 (높이 = 레코드 수 비례)
  // CatTop[d][cat], CatH[d][cat], CatX[d]
  var LCatTop: TArray<TArray<Single>> := nil;
  var LCatH: TArray<TArray<Single>> := nil;
  var LCatFill: TArray<TArray<Single>> := nil;   // 리본 누적 오프셋
  var LAxisX: TArray<Single> := nil;
  SetLength(LCatTop, LDims);
  SetLength(LCatH, LDims);
  SetLength(LCatFill, LDims);
  SetLength(LAxisX, LDims);

  for var D := 0 to LDims - 1 do
  begin
    LAxisX[D] := LPlot.Left + LPlot.Width * D / (LDims - 1);
    SetLength(LCatTop[D], LCatCount[D]);
    SetLength(LCatH[D], LCatCount[D]);
    SetLength(LCatFill[D], LCatCount[D]);

    var LCounts: TArray<Integer> := nil;
    SetLength(LCounts, LCatCount[D]);
    for var I := 0 to Min(LRecords, Length(ATrace.Z[D])) - 1 do
    begin
      var LC := CPIndexOf(ATrace.Z[D][I]);
      if (LC >= 0) and (LC < LCatCount[D]) then
      begin
        Inc(LCounts[LC]);
      end;
    end;

    var LAvail := LPlot.Height - CP_GAP * (LCatCount[D] + 1);
    var LPenY := LPlot.Top + CP_GAP;
    for var Cc := 0 to LCatCount[D] - 1 do
    begin
      LCatTop[D][Cc] := LPenY;
      LCatH[D][Cc] := Max(2, LAvail * LCounts[Cc] / LRecords);
      LPenY := LPenY + LCatH[D][Cc] + CP_GAP;
    end;
  end;

  // 인접 차원 간 리본 (레코드별) — 색은 첫 차원 카테고리
  for var D := 0 to LDims - 2 do
  begin
    for var I := 0 to LRecords - 1 do
    begin
      if (I >= Length(ATrace.Z[D])) or (I >= Length(ATrace.Z[D + 1])) then
      begin
        Continue;
      end;

      var LCa := CPIndexOf(ATrace.Z[D][I]);
      var LCb := CPIndexOf(ATrace.Z[D + 1][I]);
      if (LCa < 0) or (LCa >= LCatCount[D]) or (LCb < 0) or (LCb >= LCatCount[D + 1]) then
      begin
        Continue;
      end;

      var LRibbonThick := Single(Max(1, LCatH[D][LCa] / Max(1, LRecords / LCatCount[D]) / 2));
      var LX0 := LAxisX[D] + CP_CAT_W;
      var LX1 := LAxisX[D + 1];
      var LY0 := LCatTop[D][LCa] + LCatFill[D][LCa];
      var LY1 := LCatTop[D + 1][LCb] + LCatFill[D + 1][LCb];
      LCatFill[D][LCa] := LCatFill[D][LCa] + LRibbonThick;
      LCatFill[D + 1][LCb] := LCatFill[D + 1][LCb] + LRibbonThick;

      var LMx := (LX0 + LX1) * 0.5;
      ACanvas.BeginPath;
      ACanvas.MoveTo(LX0, LY0);
      ACanvas.BezierTo(LMx, LY0, LMx, LY1, LX1, LY1);
      ACanvas.LineTo(LX1, LY1 + LRibbonThick);
      ACanvas.BezierTo(LMx, LY1 + LRibbonThick, LMx, LY0 + LRibbonThick, LX0, LY0 + LRibbonThick);
      ACanvas.ClosePath;
      ACanvas.FillPath(SCArgb($50000000 or (CPColorwayAt(LCa).Value and $FFFFFF)));
    end;
  end;

  // 범주 박스 (리본 위에)
  for var D := 0 to LDims - 1 do
  begin
    for var Cc := 0 to LCatCount[D] - 1 do
    begin
      ACanvas.FillRect(TRectF.Create(LAxisX[D], LCatTop[D][Cc], LAxisX[D] + CP_CAT_W,
        LCatTop[D][Cc] + LCatH[D][Cc]), CPColorwayAt(Cc));
    end;
  end;
end;
{$ENDREGION}

initialization
  TChartTraceRegistry.RegisterRenderer('parcats', TChartParCatsRenderer.Create, [cptNonCartesian]);

end.
