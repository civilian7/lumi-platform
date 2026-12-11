/// <summary>beeswarm 트레이스 — 박스당 원시값(Z[i])을 값 위치에 점으로, 겹침 회피 가로 지터.
/// X[i]=중심 위치. 'beeswarm' 자가 등록.</summary>
unit Vcl.Chart.Traces.Beeswarm;

interface

{$REGION 'uses'}
uses
  Vcl.Chart.Core.Trace,
  Vcl.Chart.Render.Pipeline,
  Vcl.Canvas;
{$ENDREGION}

type
  /// <summary>'beeswarm' 트레이스 렌더러. 박스마다 원시값을 점으로 찍는다.</summary>
  TChartBeeswarmRenderer = class(TInterfacedObject, IChartTraceRenderer)
  public
    /// <summary>값 순서대로 점을 찍되, 픽셀상 가까운 직전 점과 겹치면 가로로 민다.</summary>
    procedure Render(const ATrace: TChartTrace; const ACtx: TChartRenderContext;
      const ACanvas: TCanvasBase);
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Stats,
  Vcl.Chart.Core.Color;
{$ENDREGION}

{$REGION 'TChartBeeswarmRenderer'}
procedure TChartBeeswarmRenderer.Render(const ATrace: TChartTrace; const ACtx: TChartRenderContext;
  const ACanvas: TCanvasBase);
begin
  var LCount := Min(Length(ATrace.X), Length(ATrace.Z));
  if LCount = 0 then
  begin
    Exit;
  end;

  var LRadius: Single := 3;
  var LDiam := LRadius * 2 + 1;

  for var I := 0 to LCount - 1 do
  begin
    var LSorted := CPSorted(ATrace.Z[I]);
    var LCx := ACtx.XScale.Map(ATrace.X[I]);
    var LColor := CPColorwayAt(I);

    // 정렬된 값을 따라가며 직전 점들과 픽셀상 가까우면 가로로 한 칸씩 밀어 배치
    var LPrevY: Single := -1e9;
    var LSide := 0;   // 0 중앙, ±1, ±2 ... 교대
    for var K := 0 to High(LSorted) do
    begin
      var LY := ACtx.YScale.Map(LSorted[K]);
      if Abs(LY - LPrevY) < LDiam then
      begin
        // 같은 높이 군집 — 좌우 교대 오프셋
        if LSide <= 0 then
        begin
          LSide := -LSide + 1;
        end
        else
        begin
          LSide := -LSide;
        end;
      end
      else
      begin
        LSide := 0;
      end;

      ACanvas.FillCircle(LCx + LSide * LDiam, LY, LRadius, LColor);
      LPrevY := LY;
    end;
  end;
end;
{$ENDREGION}

initialization
  TChartTraceRegistry.RegisterRenderer('beeswarm', TChartBeeswarmRenderer.Create, [cptBandDomain]);

end.
