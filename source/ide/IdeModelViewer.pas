unit IdeModelViewer;

{ View > Model View: a tab of the IDE's editor area holding the project's model viewer (IdeModelView) under a bar - the
  active unit's classes or the whole project's, the units and what they use, every class's members or the
  classes alone, the diagram fitted to the window. The tab shows the unit that was in front before it: the viewer
  looks again whenever it is brought to the front. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.WinForms, Vcl.WinControls, Vcl.PageControl, Vcl.Panel, Vcl.Buttons,
  Insight.Diagram, IdeModelView;
{$ENDREGION}

type
  TIdeModelViewer = class
  private
    FScopeButton: TButton;
    function NewButton(ABar: TWinControl; const ACaption: string; AWidth: Integer; AClick: TNotifyEvent;
      var ALeft: Integer): TButton;
    procedure ScopeClick(ASender: TObject);
    procedure ClassesClick(ASender: TObject);
    procedure UnitsClick(ASender: TObject);
    procedure ExpandClick(ASender: TObject);
    procedure CollapseClick(ASender: TObject);
    procedure FitClick(ASender: TObject);
    procedure Navigate(ASender: TObject; const AFileName: string; ALine: Integer);
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    Tab: TPageTabSheet;
    View: TModelView;
    { the units and what each uses, else the classes }
    Units: Boolean;
    { the whole project's classes, else the unit's }
    WholeProject: Boolean;
    { a class's members shown at most (-1 all, 0 none) }
    MemberLimit: Integer;
    { the unit the classes are of: the last one in front before this tab }
    UnitFile: string;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    { the tab shown (made the first time) and drawn again }
    procedure Show;
    { the model made again from the files and the editors' text }
    procedure Refresh;
    { a tab that is going to the front: when it is a unit or a form it is the one the classes are of }
    procedure RememberUnit(APage: TPageTabSheet);
    { what is drawn, as the diagram's model }
    function BuildModel: TDiagramModel;
    function Owns(APage: TPageTabSheet): Boolean;
    procedure Closed;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, Vcl.Base.Forms, System.Lang, Insight.Outline, IdeShell, IdeStrings, IdeMenus, IdeTypes;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeModelViewerShell = class helper for TIdeModelViewer
    function Shell: TIdeShell; inline;
  end;

function TIdeModelViewerShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeModelViewer.Create(AShell: Vcl.WinForms.TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
  MemberLimit := DiagramMembers;
end;

function TIdeModelViewer.Owns(APage: TPageTabSheet): Boolean;
begin
  Result := (Tab <> nil) and (APage = Tab);
end;

procedure TIdeModelViewer.Closed;
begin
  Tab := nil;
  View := nil;
  FScopeButton := nil;
end;

function TIdeModelViewer.NewButton(ABar: TWinControl; const ACaption: string; AWidth: Integer; AClick: TNotifyEvent;
  var ALeft: Integer): TButton;
begin
  Result := TButton.Create(ABar);
  Result.Parent := ABar;
  Result.Caption := ACaption;
  Result.SetBounds(ALeft, 4, AWidth, 26);
  Result.OnClick := AClick;
  Inc(ALeft, AWidth + 4);
end;

procedure TIdeModelViewer.ScopeClick(ASender: TObject);
begin
  WholeProject := not WholeProject;
  Units := False;
  FScopeButton.Caption := if WholeProject then SRes(@SDiagramWholeProject) else SRes(@SDiagramThisUnit);
  Refresh;
end;

procedure TIdeModelViewer.ClassesClick(ASender: TObject);
begin
  Units := False;
  Refresh;
end;

procedure TIdeModelViewer.UnitsClick(ASender: TObject);
begin
  Units := True;
  Refresh;
end;

procedure TIdeModelViewer.ExpandClick(ASender: TObject);
begin
  MemberLimit := -1;
  Refresh;
end;

procedure TIdeModelViewer.CollapseClick(ASender: TObject);
begin
  MemberLimit := 0;
  Refresh;
end;

procedure TIdeModelViewer.FitClick(ASender: TObject);
begin
  if Assigned(View) then
    View.FitToWindow;
end;

procedure TIdeModelViewer.Navigate(ASender: TObject; const AFileName: string; ALine: Integer);
begin
  var Place: TCodePlace;
  Place.FileName := AFileName;
  Place.Line := ALine;
  Place.Column := 1;
  Shell.GoToPlace(Place);
end;

procedure TIdeModelViewer.Show;
begin
  RememberUnit(Shell.Tabs.ActivePage);
  if Tab = nil then
  begin
    Tab := Shell.Tabs.AddTab(SRes(@SCmdViewModelView).Replace('&', ''));
    var Bar := Vcl.Panel.TPanel.Create(Tab);
    Bar.Parent := Tab;
    Bar.Align := alTop;
    Bar.Height := 34;
    var Left := 4;
    NewButton(Bar, SRes(@SDiagramClasses), 90, ClassesClick, Left);
    NewButton(Bar, SRes(@SDiagramUnits), 90, UnitsClick, Left);
    FScopeButton := NewButton(Bar, SRes(@SDiagramThisUnit), 130, ScopeClick, Left);
    NewButton(Bar, SRes(@SDiagramExpandAll), 110, ExpandClick, Left);
    NewButton(Bar, SRes(@SDiagramCollapseAll), 110, CollapseClick, Left);
    NewButton(Bar, SRes(@SDiagramFit), 90, FitClick, Left);
    View := TModelView.Create(Tab);
    View.Parent := Tab;
    View.Align := alClient;
    View.OnNavigate := Navigate;
  end;
  Shell.Tabs.ActivePage := Tab;
  Shell.FormDesigner.PlaceDesigns;
  Shell.UpdateChrome;
  Refresh;
end;

procedure TIdeModelViewer.RememberUnit(APage: TPageTabSheet);
begin
  if (APage = nil) or Owns(APage) then
    Exit;
  var Path := APage.Hint;
  if Path = '' then
    Exit;
  var Extension := LowerCase(ExtractFileExt(Path));
  if (Extension = '.pas') or (Extension = '.fpr') or (Extension = '.dpr') then
    UnitFile := Path
  else if FileExists(ChangeFileExt(Path, '.pas')) then
    { a form: its unit }
    UnitFile := ChangeFileExt(Path, '.pas');
end;

function TIdeModelViewer.BuildModel: TDiagramModel;
begin
  Result := Default(TDiagramModel);
  if Shell.FFolder = '' then
    Exit;
  var Files := Shell.SearchFiles('*.pas;*.fpr;*.dpr', Shell.FFolder);
  var Outlines: TArray<TOutline> := nil;
  for var FileName in Files do
    Outlines := Outlines + [Shell.CodeInsight.Outlines.Outline(FileName, Shell.UnitText(FileName))];
  if Units then
  begin
    var Names: TArray<string> := nil;
    for var FileName in Files do
      Names := Names + [ChangeFileExt(ExtractFileName(FileName), '')];
    var UsesList: TArray<TArray<string>> := nil;
    for var Outline in Outlines do
    begin
      var Own: TArray<string> := nil;
      for var Used in Outline.UsedUnits do
        for var Name in Names do
          if SameText(Name, Used) then
            Own := Own + [Name];
      UsesList := UsesList + [Own];
    end;
    Exit(UnitGraphModel(Names, Files, UsesList));
  end;
  if (not WholeProject) and (UnitFile <> '') then
    Exit(UnitDiagramModel(Shell.CodeInsight.Outlines.Outline(UnitFile, Shell.UnitText(UnitFile)), UnitFile, Outlines,
      Files, MemberLimit));
  Result := ClassDiagramModel(Outlines, Files, MemberLimit);
end;

procedure TIdeModelViewer.Refresh;
begin
  if Assigned(View) then
  begin
    View.SetModel(BuildModel);
    View.FitToWindow;
  end;
end;

end.
