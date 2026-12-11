unit GalleryIcons;

{ The gallery tree's icons: one small drawing of each kind of chart (24x24, one colour, the theme's), registered in
  the SVG icon registry under 'chart-<kind>'. A category gets its kind's; a sample the kind its file name starts
  with (area-, bar-, pie-, ...), else its category's. }

interface

/// <summary>The icon of a catalog category ("line", "3D Bar", ...); 'chart-misc' for one not known.</summary>
function CategoryIcon(const ACategory: string): string;
/// <summary>The icon of a sample: by its file name's first word, else ACategoryIcon.</summary>
function SampleIcon(const AFileName, ACategoryIcon: string): string;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.Svg;
{$ENDREGION}

type
  TChartIcon = record
    Kind: string;
    Path: string;
    { 0: filled; else the stroke's width }
    Stroke: Single;
  end;

const
  { circles as two arcs: M(cx-r) cy A r r 0 1 0 (cx+r) cy A r r 0 1 0 (cx-r) cy }
  ICONS: array[0..37] of TChartIcon = (
    (Kind: 'line'; Path: 'M3 3V21H21M5 16L10 10L14 13L20 6'; Stroke: 1.8),
    (Kind: 'area'; Path: 'M3 20V14L8 9L13 12L21 5V20Z'; Stroke: 0),
    (Kind: 'bar'; Path: 'M4 11H7.5V20H4ZM10.25 5H13.75V20H10.25ZM16.5 14H20V20H16.5Z'; Stroke: 0),
    (Kind: 'pie'; Path: 'M11 4A9 9 0 1 0 20 13H11ZM13 2V11H22A9 9 0 0 0 13 2Z'; Stroke: 0),
    (Kind: 'scatter';
     Path: 'M4 17A1.8 1.8 0 1 0 7.6 17A1.8 1.8 0 1 0 4 17ZM8.5 11A1.8 1.8 0 1 0 12.1 11A1.8 1.8 0 1 0 8.5 11Z' +
       'M13 15A1.8 1.8 0 1 0 16.6 15A1.8 1.8 0 1 0 13 15ZM15 6A1.8 1.8 0 1 0 18.6 6A1.8 1.8 0 1 0 15 6Z' +
       'M18 11.5A1.8 1.8 0 1 0 21.6 11.5A1.8 1.8 0 1 0 18 11.5Z'; Stroke: 0),
    (Kind: 'map'; Path: 'M3 6L9 4L15 6L21 4V18L15 20L9 18L3 20ZM9 4V18M15 6V20'; Stroke: 1.6),
    (Kind: 'geo'; Path: 'M3 12A9 9 0 1 0 21 12A9 9 0 1 0 3 12ZM3 12H21M12 3Q17 12 12 21Q7 12 12 3'; Stroke: 1.6),
    (Kind: 'candlestick'; Path: 'M5 7H9V16H5ZM7 3V7M7 16V21M15 9H19V15H15ZM17 4V9M17 15V20'; Stroke: 1.6),
    (Kind: 'radar'; Path: 'M12 3L20 8V16L12 21L4 16V8ZM12 7L17 11L15 17L9 16L7 10Z'; Stroke: 1.6),
    (Kind: 'boxplot'; Path: 'M12 3V7M12 17V21M9 3H15M9 21H15M6 7H18V17H6ZM6 12H18'; Stroke: 1.6),
    (Kind: 'heatmap';
     Path: 'M3 3H8V8H3ZM9.5 3H14.5V8H9.5ZM16 3H21V8H16ZM3 9.5H8V14.5H3ZM9.5 9.5H14.5V14.5H9.5Z' +
       'M16 9.5H21V14.5H16ZM3 16H8V21H3ZM9.5 16H14.5V21H9.5ZM16 16H21V21H16Z'; Stroke: 0),
    (Kind: 'graph';
     Path: 'M7.5 6.5L16.5 7.5M6.5 8L9.5 16.5M16.8 9.2L11.5 16.8M19 9.5L19.8 15.5' +
       'M3.5 6A2 2 0 1 0 7.5 6A2 2 0 1 0 3.5 6ZM16.5 8A2 2 0 1 0 20.5 8A2 2 0 1 0 16.5 8Z' +
       'M8 18A2 2 0 1 0 12 18A2 2 0 1 0 8 18ZM18 17.5A2 2 0 1 0 22 17.5A2 2 0 1 0 18 17.5Z'; Stroke: 1.6),
    (Kind: 'lines'; Path: 'M3 18Q10 2 21 9M3 12Q12 5 21 18M3 21Q13 14 21 4'; Stroke: 1.6),
    (Kind: 'tree'; Path: 'M9 3H15V7H9ZM3 15H8V19H3ZM9.5 15H14.5V19H9.5ZM16 15H21V19H16ZM12 7V15M5.5 15V11H18.5V15'; Stroke: 1.6),
    (Kind: 'treemap'; Path: 'M3 3H21V21H3ZM12 3V21M12 12H21M3 14H12M16.5 12V21'; Stroke: 1.6),
    (Kind: 'sunburst';
     Path: 'M3 12A9 9 0 1 0 21 12A9 9 0 1 0 3 12ZM7.5 12A4.5 4.5 0 1 0 16.5 12A4.5 4.5 0 1 0 7.5 12Z' +
       'M12 3V7.5M21 12H16.5M5.6 18.4L8.8 15.2M12 16.5V21'; Stroke: 1.6),
    (Kind: 'parallel'; Path: 'M4 3V21M12 3V21M20 3V21M4 7L12 15L20 9M4 17L12 6L20 16'; Stroke: 1.6),
    (Kind: 'sankey'; Path: 'M3 5C12 5 12 15 21 15M3 12C12 12 12 7 21 7M3 19C12 19 12 20 21 20'; Stroke: 2.4),
    (Kind: 'funnel'; Path: 'M3 4H21L18 9H6ZM7 11H17L15 15H9ZM10 17H14L13 21H11Z'; Stroke: 0),
    (Kind: 'gauge'; Path: 'M4 17A8 8 0 1 1 20 17M12 16L16 9M10.5 16A1.5 1.5 0 1 0 13.5 16A1.5 1.5 0 1 0 10.5 16Z'; Stroke: 1.8),
    (Kind: 'pictorialbar'; Path: 'M3 20L6.5 11L10 20ZM8.5 20L12.5 4L16.5 20ZM15 20L18 13L21 20Z'; Stroke: 0),
    (Kind: 'themeriver'; Path: 'M3 9C8 5 12 13 21 8M3 13C8 10 13 17 21 13M3 17C9 15 13 20 21 17'; Stroke: 1.8),
    (Kind: 'calendar'; Path: 'M4 5H20V20H4ZM4 9H20M8 3V7M16 3V7M7 12.5H9M11 12.5H13M15 12.5H17M7 16H9M11 16H13'; Stroke: 1.6),
    (Kind: 'matrix'; Path: 'M3 3H21V21H3ZM9 3V21M15 3V21M3 9H21M3 15H21'; Stroke: 1.6),
    (Kind: 'chord'; Path: 'M3 12A9 9 0 1 0 21 12A9 9 0 1 0 3 12ZM5 9Q12 12 18 17M8 19.5Q12 12 19.5 8M6 16Q12 12 14 3.5'; Stroke: 1.6),
    (Kind: 'custom'; Path: 'M4 4H10V10H4ZM14 7A3 3 0 1 0 20 7A3 3 0 1 0 14 7ZM4 20L7 14L10 20ZM14 14L20 20M20 14L14 20'; Stroke: 1.6),
    (Kind: 'dataset'; Path: 'M4 4H20V20H4ZM4 9H20M4 14.5H20M10 4V20'; Stroke: 1.6),
    (Kind: 'datazoom'; Path: 'M4 10A6 6 0 1 0 16 10A6 6 0 1 0 4 10ZM14.5 14.5L20 20M7 12L9 9L11 11L13 8'; Stroke: 1.8),
    (Kind: 'graphic'; Path: 'M4 20L8 19L19 8L16 5L5 16ZM14 7L17 10'; Stroke: 1.6),
    (Kind: 'rich'; Path: 'M5 5H19M12 5V19M9 19H15'; Stroke: 2),
    (Kind: 'bar3d'; Path: 'M3 9L9 6L15 9L9 12ZM3 9V18L9 21V12M15 9V18L9 21M15 13L21 10V19L15 22'; Stroke: 1.5),
    (Kind: 'scatter3d';
     Path: 'M12 13V3M12 13L3 18M12 13L21 18M15 6.5A1.2 1.2 0 1 0 17.4 6.5A1.2 1.2 0 1 0 15 6.5Z' +
       'M6 11A1.2 1.2 0 1 0 8.4 11A1.2 1.2 0 1 0 6 11ZM16.5 12A1.2 1.2 0 1 0 18.9 12A1.2 1.2 0 1 0 16.5 12Z'; Stroke: 1.5),
    (Kind: 'surface3d'; Path: 'M3 14L9 9L15 12L21 7M3 19L9 14L15 17L21 12M9 9V14M15 12V17M3 14V19M21 7V12'; Stroke: 1.5),
    (Kind: 'animation'; Path: 'M8 5L19 12L8 19Z'; Stroke: 0),
    (Kind: 'transform'; Path: 'M4 8H18M15 5L18 8L15 11M20 16H6M9 13L6 16L9 19'; Stroke: 1.8),
    (Kind: 'visualmap'; Path: 'M8 3H16V21H8ZM8 9H16M8 15H16M18 6H21M18 18H21'; Stroke: 1.6),
    (Kind: 'gl'; Path: 'M13 2L4 14H11L10 22L20 9H13Z'; Stroke: 0),
    (Kind: 'misc'; Path: 'M3.5 12A2 2 0 1 0 7.5 12A2 2 0 1 0 3.5 12ZM10 12A2 2 0 1 0 14 12A2 2 0 1 0 10 12Z' +
       'M16.5 12A2 2 0 1 0 20.5 12A2 2 0 1 0 16.5 12Z'; Stroke: 0)
  );

  { catalog category (lower case) -> kind, where they are not the same word }
  CATEGORY_KINDS: array[0..6] of array[0..1] of string = (
    ('3d bar', 'bar3d'), ('3d scatter/line', 'scatter3d'), ('3d surface/map', 'surface3d'),
    ('animtion', 'animation'), ('gl 2d 가속', 'gl'), ('pictorialbar', 'pictorialbar'), ('datazoom', 'datazoom'));

function IconName(const AKind: string): string;
begin
  Result := 'chart-' + AKind;
end;

function KnownKind(const AKind: string): Boolean;
begin
  for var Icon in ICONS do
    if Icon.Kind = AKind then
      Exit(True);
  Result := False;
end;

function CategoryIcon(const ACategory: string): string;
begin
  var Kind := ACategory.Trim.ToLower;
  for var Pair in CATEGORY_KINDS do
    if Pair[0] = Kind then
      Kind := Pair[1];

  Result := IconName(if KnownKind(Kind) then Kind else 'misc');
end;

function SampleIcon(const AFileName, ACategoryIcon: string): string;
begin
  var Kind := AFileName.ToLower;
  var Dash := Kind.IndexOf('-');
  if Dash > 0 then
    Kind := Kind.Substring(0, Dash);

  Result := if KnownKind(Kind) then IconName(Kind) else ACategoryIcon;
end;

procedure RegisterIcons;
begin
  for var Icon in ICONS do
    SvgIcons.Add(IconName(Icon.Kind), Icon.Path, 24, 24, Icon.Stroke);
end;

initialization
  RegisterIcons;

end.
