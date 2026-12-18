unit IdeModelViewer;

{ The IDE's model viewer. Three places show it:
  - View > Model View: a tab of the editor area under a bar - the active unit's classes or the whole project's, the
    units and what they use, every class's members or the classes alone, the diagram fitted to the window;
  - the Model tab of a unit's or form's own Code / Design / Model tabs: that file's classes, over its editor;
  - View > Flowchart: the routine at the caret as a flowchart with the flow of its data, in the model view's tab. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.WinForms, Vcl.WinControls, Vcl.PageControl, Vcl.Panel, Vcl.Buttons,
  Vcl.ComboBox, Insight.Diagram, IdeModelView, IdeFlowView;
{$ENDREGION}

type
  TIdeModelViewer = class
  private
    FScopeButton: TButton;
    FModelBar, FFlowBar: TPanel;
    FFlowCombo: TComboBox;
    FFlowDataButton: TButton;
    FFlowFile: string;
    FFlowMode: Boolean;
    function NewButton(ABar: TWinControl; const ACaption: string; AWidth: Integer; AClick: TNotifyEvent;
      var ALeft: Integer): TButton;
    procedure ScopeClick(ASender: TObject);
    procedure ClassesClick(ASender: TObject);
    procedure UnitsClick(ASender: TObject);
    procedure ExpandClick(ASender: TObject);
    procedure CollapseClick(ASender: TObject);
    procedure FitClick(ASender: TObject);
    procedure FlowFitClick(ASender: TObject);
    procedure FlowDataClick(ASender: TObject);
    procedure FlowVariableChange(ASender: TObject);
    procedure Navigate(ASender: TObject; const AFileName: string; ALine: Integer);
    procedure FlowNavigate(ASender: TObject; ALine: Integer);
    procedure OverlayNavigate(ASender: TObject; const AFileName: string; ALine: Integer);
    procedure OverlayScopeClick(ASender: TObject);
    procedure OverlayExpandClick(ASender: TObject);
    procedure OverlayCollapseClick(ASender: TObject);
    procedure OverlayFitClick(ASender: TObject);
    function OverlayPanelOf(ASender: TObject): TWinControl;
    function OverlayViewOf(APanel: TWinControl): TModelView;
    procedure RefreshOverlay(APanel: TWinControl);
    procedure RefreshOverlays;
    procedure EnsureTab;
    procedure SetFlowMode(AFlow: Boolean);
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    Tab: TPageTabSheet;
    View: TModelView;
    Flow: TFlowView;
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
    { the routine at the caret as a flowchart, in the tab }
    procedure ShowFlow;
    { a tab that is going to the front: when it is a unit or a form it is the one the classes are of }
    procedure RememberUnit(APage: TPageTabSheet);
    { the unit a tab is (a form's: its unit); '' when it is neither }
    function UnitFileOf(APage: TPageTabSheet): string;
    { what is drawn, as the diagram's model }
    function BuildModel: TDiagramModel;
    function BuildModelFor(const AUnitFile: string; AWholeProject, AUnits: Boolean): TDiagramModel;
    { the Model tab of a file's own tabs: its view over the editor }
    function OverlayOf(APage: TPageTabSheet): TWinControl;
    function PageShowing(APage: TPageTabSheet): Boolean;
    function ShowInPage(APage: TPageTabSheet): Boolean;
    procedure HideInPage(APage: TPageTabSheet);
    procedure KeepOnTop(APage: TPageTabSheet);
    function Owns(APage: TPageTabSheet): Boolean;
    procedure Closed;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, Vcl.Base.Forms, System.Lang, Insight.Outline, Insight.Flow, IdeShell, IdeStrings, IdeMenus, IdeTypes,
  Vcl.TextEditor.CodeEditor;
{$ENDREGION}

const
  OverlayName = 'ModelOverlay';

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
  Flow := nil;
  FScopeButton := nil;
  FModelBar := nil;
  FFlowBar := nil;
  FFlowCombo := nil;
  FFlowDataButton := nil;
  FFlowMode := False;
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
  RefreshOverlays;
end;

procedure TIdeModelViewer.ClassesClick(ASender: TObject);
begin
  Units := False;
  SetFlowMode(False);
  Refresh;
end;

procedure TIdeModelViewer.UnitsClick(ASender: TObject);
begin
  Units := True;
  SetFlowMode(False);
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

procedure TIdeModelViewer.FlowFitClick(ASender: TObject);
begin
  if Assigned(Flow) then
    Flow.FitToWindow;
end;

procedure TIdeModelViewer.FlowDataClick(ASender: TObject);
begin
  if Assigned(Flow) then
    Flow.ShowData := not Flow.ShowData;
end;

procedure TIdeModelViewer.FlowVariableChange(ASender: TObject);
begin
  if Assigned(Flow) and Assigned(FFlowCombo) then
    Flow.Variable := if FFlowCombo.ItemIndex <= 0 then '' else FFlowCombo.Items[FFlowCombo.ItemIndex];
end;

procedure TIdeModelViewer.Navigate(ASender: TObject; const AFileName: string; ALine: Integer);
begin
  var Place: TCodePlace;
  Place.FileName := AFileName;
  Place.Line := ALine;
  Place.Column := 1;
  Shell.GoToPlace(Place);
end;

procedure TIdeModelViewer.FlowNavigate(ASender: TObject; ALine: Integer);
begin
  Navigate(ASender, FFlowFile, ALine);
end;

{ a double click on a box of a file's own Model tab: back to its code, at the line }
procedure TIdeModelViewer.OverlayNavigate(ASender: TObject; const AFileName: string; ALine: Integer);
begin
  var Page := TPageTabSheet(OverlayPanelOf(ASender).Parent);
  HideInPage(Page);
  Shell.ArrangeViewTabs;
  Navigate(ASender, AFileName, ALine);
end;

procedure TIdeModelViewer.SetFlowMode(AFlow: Boolean);
begin
  FFlowMode := AFlow;
  if Tab = nil then
    Exit;
  FModelBar.Visible := not AFlow;
  FFlowBar.Visible := AFlow;
  View.Visible := not AFlow;
  Flow.Visible := AFlow;
end;

procedure TIdeModelViewer.EnsureTab;
begin
  if Tab <> nil then
    Exit;
  Tab := Shell.Tabs.AddTab(SRes(@SCmdViewModelView).Replace('&', ''));
  FModelBar := TPanel.Create(Tab);
  FModelBar.Parent := Tab;
  FModelBar.Align := alTop;
  FModelBar.Height := 34;
  var Left := 4;
  NewButton(FModelBar, SRes(@SDiagramClasses), 90, ClassesClick, Left);
  NewButton(FModelBar, SRes(@SDiagramUnits), 90, UnitsClick, Left);
  FScopeButton := NewButton(FModelBar, if WholeProject then SRes(@SDiagramWholeProject) else SRes(@SDiagramThisUnit),
    130, ScopeClick, Left);
  NewButton(FModelBar, SRes(@SDiagramExpandAll), 110, ExpandClick, Left);
  NewButton(FModelBar, SRes(@SDiagramCollapseAll), 110, CollapseClick, Left);
  NewButton(FModelBar, SRes(@SDiagramFit), 90, FitClick, Left);

  FFlowBar := TPanel.Create(Tab);
  FFlowBar.Parent := Tab;
  FFlowBar.Align := alTop;
  FFlowBar.Height := 34;
  FFlowBar.Visible := False;
  Left := 4;
  NewButton(FFlowBar, SRes(@SDiagramClasses), 90, ClassesClick, Left);
  FFlowCombo := TComboBox.Create(FFlowBar);
  FFlowCombo.Parent := FFlowBar;
  FFlowCombo.SetBounds(Left, 4, 180, 26);
  FFlowCombo.OnChange := FlowVariableChange;
  Inc(Left, 184);
  FFlowDataButton := NewButton(FFlowBar, SRes(@SFlowShowData), 110, FlowDataClick, Left);
  NewButton(FFlowBar, SRes(@SDiagramFit), 90, FlowFitClick, Left);

  View := TModelView.Create(Tab);
  View.Parent := Tab;
  View.Align := alClient;
  View.OnNavigate := Navigate;
  Flow := TFlowView.Create(Tab);
  Flow.Parent := Tab;
  Flow.Align := alClient;
  Flow.OnNavigate := FlowNavigate;
  Flow.Visible := False;
end;

procedure TIdeModelViewer.Show;
begin
  RememberUnit(Shell.Tabs.ActivePage);
  EnsureTab;
  SetFlowMode(False);
  Shell.Tabs.ActivePage := Tab;
  Shell.FormDesigner.PlaceDesigns;
  Shell.UpdateChrome;
  Refresh;
end;

procedure TIdeModelViewer.ShowFlow;
begin
  var Editor := Shell.ActiveEditor;
  var Page := Shell.Tabs.ActivePage;
  if (Editor = nil) or (Page = nil) or Owns(Page) then
  begin
    Shell.Log(SRes(@SFlowNoRoutine));
    Exit;
  end;
  var FileName := UnitFileOf(Page);
  var Lines := Editor.Text.Replace(#13#10, #10).Split([#10]);
  var CaretLine := Editor.TextPosition.Line + 1;
  var Outline := ParseOutline(string.Join(#10, Lines));
  var Found := False;
  var RoutineName := '';
  var FirstLine := 0;
  var LastLine := 0;
  try
    { the narrowest routine body round the caret }
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Body := Outline.Root[Index];
      if (Body.Kind = okRoutine) and (Body.Line <= CaretLine) and (CaretLine <= Body.EndLine) and
        (not Found or (Body.EndLine - Body.Line < LastLine - FirstLine)) then
      begin
        Found := True;
        RoutineName := Body.Name;
        FirstLine := Body.Line;
        LastLine := Body.EndLine;
      end;
    end;
  finally
    Outline.Free;
  end;
  if not Found then
  begin
    Shell.Log(SRes(@SFlowNoRoutine));
    Exit;
  end;
  var Chart := ParseFlow(Lines, FirstLine, LastLine, RoutineName);
  if Chart.Failed <> '' then
  begin
    Chart.Free;
    Shell.Log(SRes(@SFlowFailed));
    Exit;
  end;
  EnsureTab;
  FFlowFile := FileName;
  FFlowCombo.Items.Clear;
  FFlowCombo.Items.Add(SRes(@SFlowNone));
  for var Name in Chart.Variables do
    FFlowCombo.Items.Add(Name);
  FFlowCombo.ItemIndex := 0;
  Flow.Variable := '';
  Flow.SetChart(Chart);
  SetFlowMode(True);
  Shell.Tabs.ActivePage := Tab;
  Shell.FormDesigner.PlaceDesigns;
  Shell.UpdateChrome;
end;

function TIdeModelViewer.UnitFileOf(APage: TPageTabSheet): string;
begin
  Result := '';
  if (APage = nil) or Owns(APage) then
    Exit;
  var Path := APage.Hint;
  if Path = '' then
    Exit;
  var Extension := LowerCase(ExtractFileExt(Path));
  if (Extension = '.pas') or (Extension = '.fpr') or (Extension = '.dpr') then
    Result := Path
  else if FileExists(ChangeFileExt(Path, '.pas')) then
    { a form: its unit }
    Result := ChangeFileExt(Path, '.pas');
end;

procedure TIdeModelViewer.RememberUnit(APage: TPageTabSheet);
begin
  var Found := UnitFileOf(APage);
  if Found <> '' then
    UnitFile := Found;
end;

function TIdeModelViewer.BuildModel: TDiagramModel;
begin
  Result := BuildModelFor(UnitFile, WholeProject, Units);
end;

function TIdeModelViewer.BuildModelFor(const AUnitFile: string; AWholeProject, AUnits: Boolean): TDiagramModel;
begin
  Result := Default(TDiagramModel);
  if Shell.FFolder = '' then
    Exit;
  var Files := Shell.SearchFiles('*.pas;*.fpr;*.dpr', Shell.FFolder);
  var Outlines: TArray<TOutline> := nil;
  for var FileName in Files do
    Outlines := Outlines + [Shell.CodeInsight.Outlines.Outline(FileName, Shell.UnitText(FileName))];
  if AUnits then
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
  if (not AWholeProject) and (AUnitFile <> '') then
    Exit(UnitDiagramModel(Shell.CodeInsight.Outlines.Outline(AUnitFile, Shell.UnitText(AUnitFile)), AUnitFile, Outlines,
      Files, MemberLimit));
  Result := ClassDiagramModel(Outlines, Files, MemberLimit);
end;

procedure TIdeModelViewer.Refresh;
begin
  if Assigned(View) and not FFlowMode then
  begin
    View.SetModel(BuildModel);
    View.FitToWindow;
  end;
end;

{ ---- a file's own Model tab: a bar (this unit or the whole application, members, fit) over the view ---- }

function TIdeModelViewer.OverlayOf(APage: TPageTabSheet): TWinControl;
begin
  Result := nil;
  if APage = nil then
    Exit;
  var Found := APage.FindComponent(OverlayName);
  if Found is TWinControl then
    Result := TWinControl(Found);
end;

function TIdeModelViewer.OverlayPanelOf(ASender: TObject): TWinControl;
begin
  Result := nil;
  var Control := TControl(ASender);
  while Assigned(Control) do
  begin
    if Control.Name = OverlayName then
      Exit(TWinControl(Control));
    Control := Control.Parent;
  end;
end;

function TIdeModelViewer.OverlayViewOf(APanel: TWinControl): TModelView;
begin
  Result := nil;
  var Found := APanel.FindComponent('OverlayView');
  if Found is TModelView then
    Result := TModelView(Found);
end;

procedure TIdeModelViewer.RefreshOverlay(APanel: TWinControl);
begin
  var View_ := OverlayViewOf(APanel);
  var Page := TPageTabSheet(APanel.Parent);
  if (View_ = nil) or (Page = nil) then
    Exit;
  var Scope := APanel.FindComponent('OverlayScope');
  if Scope is TButton then
    TButton(Scope).Caption := if WholeProject then SRes(@SDiagramWholeProject) else SRes(@SDiagramThisUnit);
  View_.SetModel(BuildModelFor(UnitFileOf(Page), WholeProject, False));
  View_.FitToWindow;
end;

{ every file's Model tab again (the scope is the viewer's, one for all) }
procedure TIdeModelViewer.RefreshOverlays;
begin
  for var Index := 0 to Shell.Tabs.PageCount - 1 do
  begin
    var Panel := OverlayOf(Shell.Tabs.Pages[Index]);
    if Assigned(Panel) and Panel.Visible then
      RefreshOverlay(Panel);
  end;
end;

procedure TIdeModelViewer.OverlayScopeClick(ASender: TObject);
begin
  WholeProject := not WholeProject;
  Units := False;
  if Assigned(FScopeButton) then
    FScopeButton.Caption := if WholeProject then SRes(@SDiagramWholeProject) else SRes(@SDiagramThisUnit);
  RefreshOverlays;
  Refresh;
end;

procedure TIdeModelViewer.OverlayExpandClick(ASender: TObject);
begin
  MemberLimit := -1;
  RefreshOverlays;
  Refresh;
end;

procedure TIdeModelViewer.OverlayCollapseClick(ASender: TObject);
begin
  MemberLimit := 0;
  RefreshOverlays;
  Refresh;
end;

procedure TIdeModelViewer.OverlayFitClick(ASender: TObject);
begin
  var View_ := OverlayViewOf(OverlayPanelOf(ASender));
  if Assigned(View_) then
    View_.FitToWindow;
end;

function TIdeModelViewer.PageShowing(APage: TPageTabSheet): Boolean;
begin
  var Panel := OverlayOf(APage);
  Result := Assigned(Panel) and Panel.Visible;
end;

function TIdeModelViewer.ShowInPage(APage: TPageTabSheet): Boolean;
begin
  var FileName := UnitFileOf(APage);
  Result := FileName <> '';
  if not Result then
    Exit;
  var Panel := OverlayOf(APage);
  if Panel = nil then
  begin
    Panel := TPanel.Create(APage);
    Panel.Name := OverlayName;
    Panel.Parent := APage;
    Panel.Align := alClient;
    var Bar := TPanel.Create(Panel);
    Bar.Parent := Panel;
    Bar.Align := alTop;
    Bar.Height := 34;
    var Left := 4;
    var Scope := NewButton(Bar, SRes(@SDiagramThisUnit), 130, OverlayScopeClick, Left);
    Scope.Name := 'OverlayScope';
    NewButton(Bar, SRes(@SDiagramExpandAll), 110, OverlayExpandClick, Left);
    NewButton(Bar, SRes(@SDiagramCollapseAll), 110, OverlayCollapseClick, Left);
    NewButton(Bar, SRes(@SDiagramFit), 90, OverlayFitClick, Left);
    var Drawn := TModelView.Create(Panel);
    Drawn.Name := 'OverlayView';
    Drawn.Parent := Panel;
    Drawn.Align := alClient;
    Drawn.OnNavigate := OverlayNavigate;
  end;
  Panel.Visible := True;
  Panel.BringToFront;
  RefreshOverlay(Panel);
end;

procedure TIdeModelViewer.HideInPage(APage: TPageTabSheet);
begin
  var Panel := OverlayOf(APage);
  if Assigned(Panel) then
    Panel.Visible := False;
end;

procedure TIdeModelViewer.KeepOnTop(APage: TPageTabSheet);
begin
  var Panel := OverlayOf(APage);
  if Assigned(Panel) and Panel.Visible then
    Panel.BringToFront;
end;

end.
