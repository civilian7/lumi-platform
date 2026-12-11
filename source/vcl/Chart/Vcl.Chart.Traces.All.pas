unit Vcl.Chart.Traces.All;

// Chart 내장 트레이스 렌더러 일괄 링크(등록) 유닛.
//
// 각 Vcl.Chart.Traces.* 유닛은 자신의 initialization 에서 TChartTraceRegistry 에 렌더러를 자가
// 등록한다. 따라서 소비자가 해당 유닛을 링크(uses)하지 않으면 렌더러가 등록되지 않고,
// 렌더 시 TChartTraceRegistry.Find 가 nil 을 반환해 트레이스(선/막대/파이 등)가 전혀 그려지지
// 않는다(축·격자·제목만 표시됨).
//
// 소비 애플리케이션은 개별 트레이스 유닛을 일일이 나열하는 대신 이 유닛 하나만 uses 하면
// 전체 표준 트레이스가 링크·등록된다.
//
// 주의: ScatterGL/LinesGL/GraphGL 은 이름과 달리 OpenGL 이 아니라 CPU 픽셀버퍼(Vcl.Chart.Render.PixelBuffer)로 그린다.

interface

{$REGION 'uses'}
uses
  Vcl.Chart.Traces.Scatter,
  Vcl.Chart.Traces.Bar,
  Vcl.Chart.Traces.Area,
  Vcl.Chart.Traces.Pie,
  Vcl.Chart.Traces.Polar,
  Vcl.Chart.Traces.PolarBar,
  Vcl.Chart.Traces.Radar,
  Vcl.Chart.Traces.Scatter3D,
  Vcl.Chart.Traces.Surface3D,
  Vcl.Chart.Traces.Mesh3D,
  Vcl.Chart.Traces.Cone3D,
  Vcl.Chart.Traces.ErrorBar,
  Vcl.Chart.Traces.Arrow,
  Vcl.Chart.Traces.Ternary,
  Vcl.Chart.Traces.Icicle,
  Vcl.Chart.Traces.Image,
  Vcl.Chart.Traces.Calendar,
  Vcl.Chart.Traces.Splom,
  Vcl.Chart.Traces.Darvas,
  Vcl.Chart.Traces.ParCats,
  Vcl.Chart.Traces.ScatterGL,
  Vcl.Chart.Traces.LinesGL,
  Vcl.Chart.Traces.GraphGL,
  Vcl.Chart.Traces.ParCoords,
  Vcl.Chart.Traces.ThemeRiver,
  Vcl.Chart.Traces.Table,
  Vcl.Chart.Traces.Carpet,
  Vcl.Chart.Traces.Treemap,
  Vcl.Chart.Traces.Sunburst,
  Vcl.Chart.Traces.Graph,
  Vcl.Chart.Traces.Tree,
  Vcl.Chart.Traces.Indicator,
  Vcl.Chart.Traces.Polygon,
  Vcl.Chart.Traces.Waterfall,
  Vcl.Chart.Traces.Heatmap,
  Vcl.Chart.Traces.Contour,
  Vcl.Chart.Traces.Box,
  Vcl.Chart.Traces.Violin,
  Vcl.Chart.Traces.Beeswarm,
  Vcl.Chart.Traces.EffectScatter,
  Vcl.Chart.Traces.Funnel,
  Vcl.Chart.Traces.Sankey,
  Vcl.Chart.Traces.Candlestick,
  Vcl.Chart.Traces.OHLC,
  Vcl.Chart.Traces.EquiVolume,
  Vcl.Chart.Traces.Kagi,
  Vcl.Chart.Traces.Renko,
  Vcl.Chart.Traces.PointFigure,
  Vcl.Chart.Traces.GeoSvg,
  Vcl.Chart.Traces.Map,
  Vcl.Chart.Traces.Smith,
  Vcl.Chart.Traces.BarRange,
  Vcl.Chart.Traces.AreaRange,
  Vcl.Chart.Traces.Dumbbell,
  Vcl.Chart.Traces.Lollipop,
  Vcl.Chart.Traces.Equalizer,
  Vcl.Chart.Traces.Wing,
  Vcl.Chart.Traces.Bump,
  Vcl.Chart.Traces.Gauge,
  Vcl.Chart.Traces.Wordcloud,
  Vcl.Chart.Traces.Gantt;
{$ENDREGION}

implementation

end.
