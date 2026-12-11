unit GalleryForm;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.JsonDataObjects,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.TreeView,
  Vcl.Splitter,
  Vcl.StatusBar,
  Vcl.Chart,
  Vcl.Chart.Core.Figure,
  Vcl.Chart.Core.Json,
  GalleryIcons;
{$ENDREGION}

type
  TGalleryForm = class(TForm)
  private
    FSamples: TTreeView;
    FSplitter: TSplitter;
    FChart: TChart;
    FStatus: TStatusBar;
    FFolder: string;
    FFiles: TList<string>;
    procedure FillTree;
    function AddSample(AParent: TTreeNode; const ATitle, AFile: string): TTreeNode;
    procedure SampleSelected(ANode: TTreeNode);
    procedure ShowSample(ANode: TTreeNode);
    function SamplesFolder: string;
    procedure SetupResolvers;
    procedure RenderAll(const AFolder: string);
  protected
    procedure CreateControls; override;
  public
    destructor Destroy; override;
  end;

var
  Gallery: TGalleryForm;

implementation

const
  OTHER_CATEGORY = '기타';

{ the controls, after the constructor (TCustomForm calls it from AfterConstruction) }
procedure TGalleryForm.CreateControls;
begin
  Caption := 'Chart Gallery';
  Width := ScaleValue(1280);
  Height := ScaleValue(800);
  FFiles := TList<string>.Create;

{ the status bar first: aligned before the tree, it runs under the whole form }
  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.Align := alBottom;
  FStatus.Panels.Add('sample').AutoWidth := True;
  FStatus.Panels.Add('traces').Width := 110;
  FStatus.Panels.Add('file').AutoSizeToText := True;
  FStatus.Panels.Add('count').Width := 110;

  FSamples := TTreeView.Create(Self);
  FSamples.Parent := Self;
  FSamples.Align := alLeft;
  FSamples.Width := ScaleValue(300);
  FSamples.OnNodeSelected := SampleSelected;

  FSplitter := TSplitter.Create(Self);
  FSplitter.Parent := Self;
  FSplitter.Align := alLeft;
  FSplitter.Left := FSamples.Width + 1;

  FChart := TChart.Create(Self);
  FChart.Parent := Self;
  FChart.Align := alClient;

  FFolder := SamplesFolder;
  if FFolder = '' then
  begin
    Caption := 'Chart Gallery - no samples folder (give it as the first argument)';
    Exit;
  end;

  SetupResolvers;
  FillTree;

  { --render=<folder>: every sample to <folder>\<file>.png, then quit (the gallery's check) }
  for var I := 1 to ParamCount do
    if ParamStr(I).StartsWith('--render=') then
    begin
      RenderAll(ParamStr(I).Substring(Length('--render=')));
      Halt(0);
    end;
end;

procedure TGalleryForm.RenderAll(const AFolder: string);
begin
  ForceDirectories(AFolder);
  FChart.SetBounds(0, 0, 900, 600);
  for var FileName in TDirectory.GetFiles(FFolder, '*.json') do
  begin
    var Name := TPath.GetFileNameWithoutExtension(FileName);
    if Name.StartsWith('_') then
      Continue;

    try
      { the figure as parsed, even an empty one (FigureJson keeps the previous figure for one with no traces) }
      FChart.Figure := TChartJson.FromJson(TFile.ReadAllText(FileName, TEncoding.UTF8));
      FChart.SaveToPng(TPath.Combine(AFolder, Name + '.png'));
    except
      on E: Exception do
        TFile.WriteAllText(TPath.Combine(AFolder, Name + '.error.txt'), E.ClassName + ': ' + E.Message);
    end;
  end;
end;

destructor TGalleryForm.Destroy;
begin
  FFiles.Free;
  inherited;
end;

{ a sample node: its Tag is the index of its file in FFiles }
function TGalleryForm.AddSample(AParent: TTreeNode; const ATitle, AFile: string): TTreeNode;
begin
  Result := AParent.AddChild(ATitle);
  Result.Tag := FFiles.Add(AFile);
  Result.IconName := SampleIcon(AFile, AParent.IconName);
end;

{ the categories of catalog.json (beside the samples folder), each with its samples; the samples no category lists
  go under OTHER_CATEGORY }
procedure TGalleryForm.FillTree;
begin
  var Listed := TDictionary<string, Boolean>.Create;
  try
    var CatalogFile := TPath.Combine(TPath.GetDirectoryName(FFolder), 'catalog.json');
    if TFile.Exists(CatalogFile) then
    begin
      var Catalog := TJsonBaseObject.Parse(TFile.ReadAllText(CatalogFile, TEncoding.UTF8)) as TJsonObject;
      try
        var Categories := Catalog.A['categories'];
        for var CategoryIndex := 0 to Categories.Count - 1 do
        begin
          var Category := Categories.O[CategoryIndex];
          var Samples := Category.A['samples'];

          { "line  (40/40)": the name, then how many of them are drawn - the count goes to the badge }
          var CategoryName := Category.S['name'];
          var CountAt := CategoryName.IndexOf('(');
          if CountAt > 0 then
            CategoryName := CategoryName.Substring(0, CountAt).Trim;

          var CategoryNode := FSamples.RootNodes.Add(CategoryName);
          CategoryNode.Badge := IntToStr(Samples.Count);
          CategoryNode.IconName := CategoryIcon(CategoryName);
          for var SampleIndex := 0 to Samples.Count - 1 do
          begin
            var Sample := Samples.O[SampleIndex];
            var FileName := TPath.GetFileName(Sample.S['file']);
            AddSample(CategoryNode, Sample.S['title'], FileName);
            Listed.AddOrSetValue(FileName.ToLower, True);
          end;
        end;
      finally
        Catalog.Free;
      end;
    end;

    var Files := TDirectory.GetFiles(FFolder, '*.json');
    TArray.Sort<string>(Files);
    var OtherNode: TTreeNode := nil;
    var SampleCount := 0;
    for var FileName in Files do
    begin
      var Name := TPath.GetFileNameWithoutExtension(FileName);
      if Name.StartsWith('_') then
        Continue;

      Inc(SampleCount);
      if Listed.ContainsKey(Name.ToLower) then
        Continue;

      if OtherNode = nil then
      begin
        OtherNode := FSamples.RootNodes.Add(OTHER_CATEGORY);
        OtherNode.IconName := CategoryIcon('misc');
      end;
      AddSample(OtherNode, Name, Name);
    end;

    if OtherNode <> nil then
      OtherNode.Badge := IntToStr(OtherNode.Children.Count);
    FStatus.Panels.Find('count').Text := Format('표본 %d개', [SampleCount]);
  finally
    Listed.Free;
  end;

  if FSamples.RootNodes.Count > 0 then
  begin
    { the categories folded, all in sight; the first one's first chart drawn }
    var First := FSamples.RootNodes[0];
    if First.Children.Count > 0 then
      ShowSample(First.Children[0]);
  end;
end;

{ the maps a sample names: <name>.svg (geo-svg) and <name>.geojson in the data folder beside the program, else
  beside its sources (samples\chartgallery\data) }
procedure TGalleryForm.SetupResolvers;
begin
  var DataFolder := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'data');
  if not TDirectory.Exists(DataFolder) then
    DataFolder := TPath.Combine(TPath.GetDirectoryName(TPath.GetDirectoryName(ParamStr(0))), 'data');

  GCPGeoJsonResolver := function(const AMapName: string): string
  begin
    Result := '';
    var MapFile := TPath.Combine(DataFolder, AMapName.ToLower + '.geojson');
    if TFile.Exists(MapFile) then
      Result := TFile.ReadAllText(MapFile, TEncoding.UTF8);
  end;

  GCPSvgResolver := function(const AName: string): string
  begin
    Result := '';
    var SvgFile := TPath.Combine(DataFolder, AName.ToLower + '.svg');
    if TFile.Exists(SvgFile) then
      Result := TFile.ReadAllText(SvgFile, TEncoding.UTF8);
  end;
end;

{ the first argument, else the echarts folder found upward from the exe (beside out: samples\chartgallery\echarts) }
function TGalleryForm.SamplesFolder: string;
begin
  if (ParamCount > 0) and TDirectory.Exists(ParamStr(1)) then
    Exit(ParamStr(1));

  var Folder := TPath.GetDirectoryName(ParamStr(0));
  while Folder <> '' do
  begin
    var Candidate := TPath.Combine(Folder, 'echarts');
    if TDirectory.Exists(Candidate) then
      Exit(Candidate);

    var Parent := TPath.GetDirectoryName(Folder);
    if Parent = Folder then
      Break;
    Folder := Parent;
  end;

  Result := '';
end;

procedure TGalleryForm.SampleSelected(ANode: TTreeNode);
begin
  ShowSample(ANode);
end;

{ a category node only opens; a sample node draws its file }
procedure TGalleryForm.ShowSample(ANode: TTreeNode);
begin
  if (ANode = nil) or (ANode.Children.Count > 0) or (ANode.Parent = nil) then
    Exit;

  var FileName := FFiles[ANode.Tag];
  var Path := TPath.Combine(FFolder, FileName);
  if not Path.EndsWith('.json', True) then
    Path := Path + '.json';
  if not TFile.Exists(Path) then
    Exit;

  FChart.FigureJson.Text := TFile.ReadAllText(Path, TEncoding.UTF8);
  Caption := 'Chart Gallery - ' + ANode.Parent.Text + ' / ' + ANode.Text;

  { breathing room: a figure that sets no margin of its own (ECharts' chart.margin) gets one, so the title, the
    legend and the axis labels do not touch the control's edges }
  var Figure := FChart.Figure;
  if Figure <> nil then
  begin
    var Margin := Figure.Layout.OuterMargin;
    if (Margin.Left = 0) and (Margin.Top = 0) and (Margin.Right = 0) and (Margin.Bottom = 0) then
    begin
      Margin.Left := 20;
      Margin.Top := 16;
      Margin.Right := 28;
      Margin.Bottom := 14;
      Figure.Layout.OuterMargin := Margin;
      FChart.Invalidate;
    end;
  end;

  FStatus.Panels.Find('sample').Text := ANode.Parent.Text + ' / ' + ANode.Text;
  FStatus.Panels.Find('traces').Text := Format('트레이스 %d개', [if Figure <> nil then Figure.Data.Count else 0]);
  FStatus.Panels.Find('file').Text := TPath.GetFileName(Path);
end;

end.
