unit IdeHelp;

{ help: the help panel (F1 on a word, the platform's documents), About, Create Bug Report - moved out of TIdeShell }

interface

uses
  SCDock.Manager, SCMarkdownViewer, SysUtils, Classes, IOUtils, Winapi.ShellAPI, Math, System.UITypes, SCTabStyleRenderer, Process, Winapi.Windows, Messages, Vcl.Forms, Vcl.Controls,
  SCBase, SCJson, SCTreeView, SCMemo, SCListBox, SCPageControl, SCDock.Types, SCDock.Layout,
  SCDock.Panel, SCDock.Host, SCDock.Splitter, SCPanel, SCComboBox, SCEdit, SCRadioGroup, SCButtons, SCSpinEdit, SCLabels, SCCheckControls, SCRangeControls, SCHintWindow, RegExpr, Masks, IdeToolPalette, IdeDesignArea, IdeWelcomePage, IdeSplash, IdeFormPositioner, Insight.Lexer, Insight.Outline, Insight.Format, Insight.Metrics, SCTabSet, SCInspector, SCInspector.Editors, SCInspector.Types, SCInspector.Rtti, SCLang, SCTheme, SCBar, SCTerminal, UI.Dialogs, TextEditor.SCCodeEditor, TextEditor.SCFindDialog, TextEditor.SCSharedEditors, TextEditor.SCStickyScroll, TextEditor.Types, TextEditor.Utils, TextEditor.KeyCommands, SCDirect2D,
  IdeStrings, IdeMenus, UI.Commands, SCActionTargets, SCInputDialog, UI.Styles, UI.Graphics, UI.Forms, UI.StdCtrls, UI.ExtCtrls, UI.Icons, UI.Grids, UI.FormFile, UI.Designer, UI.Timers, SCStatusBar, SCBar.Popup, SCPopupControl,
  Win32.System.Memory, Win32.System.Threading, IdeDelphiSettings, Insight.Syntax, Insight.Inspections, Insight.Docs, Insight.Diagram, SCMermaid, SCImageBox, LumiPe, UI.CommandServer, UI.IdeServices, UI.Clipboard, Net.Json, SCHttp.Client, TypInfo, Win32.UI.Shell, Win32.Storage.FileSystem, Win32.UI.WindowsAndMessaging, Win32.Graphics.Gdi, TextEditor.CodeFolding.Ranges,
  { SC's own screen text in the current language: the packages' resourcestring
    registrations (a package build links them; a static program names them) }
  SCResStrings.Core, SCResStrings.System, SCResStrings.Graphics, SCResStrings.Controls,
  SCResStrings.Controls.Widgets, SCResStrings.Controls.Grid, SCResStrings.Inspector,
  IdeTypes, IdeOptions, IdeCommands, IdeDebugger, IdeTests, IdeGit, IdeDesktops, IdeMessages;

type
  TIdeHelp = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.Forms.TForm;
    { Help (F1): the name under the caret - its declaration and the comment over it; the viewer (a web view)
      made in its panel the first time it is needed }
    HelpHost: TSCPanel;
    HelpView: TMarkdownViewer;
    constructor Create(AShell: Vcl.Forms.TForm);
    { Help > Help (F1): the name under the caret in the help panel - its declaration, its comment, where it is;
      else the platform's documents to choose from (docs\*.md); False when there was nothing to show }
    function ShowHelp: Boolean;
    { Help > About (Delphi's): the splash's picture with the version, then what this IDE is made of - its
      program, its build, the packages it loaded - to read or copy }
    procedure AboutDialog;
    { Help > Create Bug Report: the About text, Windows' version and the newest of the error windows' log
      (%LOCALAPPDATA%\Lumi\lumiStudio\errors.log, UI.Forms) as bugreport.txt beside it, opened in the editor;
      the file's name }
    function CreateBugReport: string;
    function BugReportText: string;
    function AboutText: string;
  end;

implementation

uses
  IdeShell;

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeHelpShell = class helper for TIdeHelp
    function Shell: TIdeShell; inline;
  end;

function TIdeHelpShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeHelp.Create(AShell: Vcl.Forms.TForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

function TIdeHelp.AboutText: string;
begin
  var Built := FormatDateTime('yyyy-mm-dd hh:nn', TFile.GetLastWriteTime(ParamStr(0)));
  var Lines: TArray<string> := [ProductName + ' ' + IdeVersion + ' (' + ProductCodename + ')', Format(SRes(@SSplashBuild), [Built]),
    ParamStr(0), '', SRes(@SAboutLoadedPackages)];
  { the packages beside the IDE that it has loaded (the rtl, ui and the design packages), then the installed ones }
  var Loaded := TStringList.Create;
  try
    Loaded.Sorted := True;
    { the packages are beside the IDE or on the PATH (a test run's IDE uses bin's): each name loaded, once }
    Loaded.Duplicates := dupIgnore;
    var Folders: TArray<string> := [ExtractFilePath(ParamStr(0))];
    for var Folder in GetEnvironmentVariable('PATH').Split([';']) do
      if (Trim(Folder) <> '') and DirectoryExists(Trim(Folder)) then
        Folders := Folders + [Trim(Folder)];
    for var Folder in Folders do
      for var FileName in TDirectory.GetFiles(Folder, '*.fpl') do
        if GetModuleHandle(PChar(ExtractFileName(FileName))) <> 0 then
          Loaded.Add('  ' + ExtractFileName(FileName));
    for var Name in Loaded do
      Lines := Lines + [Name];
  finally
    Loaded.Free;
  end;
  for var Installed in Shell.InstalledPackages do
    if Installed.Handle <> 0 then
      Lines := Lines + ['  ' + Installed.FileName];
  Result := string.Join(sLineBreak, Lines);
end;

function TIdeHelp.BugReportText: string;
type
  TVersionInfo = record
    Size, Major, Minor, Build, Platform_: Cardinal;
    ServicePack: array[0..127] of WideChar;
    Rest: array[0..7] of Byte;
  end;
  TRtlGetVersion = function(var AInfo: TVersionInfo): Integer; stdcall;
begin
  { Windows' own version (RtlGetVersion: GetVersionEx answers what the manifest claims) }
  var Windows_ := '';
  var GetVersion := TRtlGetVersion(GetProcAddress(GetModuleHandle('ntdll.dll'), 'RtlGetVersion'));
  if Assigned(GetVersion) then
  begin
    var Info := Default(TVersionInfo);
    Info.Size := SizeOf(Info);
    if GetVersion(Info) = 0 then
      Windows_ := Format('Windows %d.%d.%d', [Info.Major, Info.Minor, Info.Build]);
  end;
  Result := AboutText + sLineBreak + sLineBreak + Windows_ + sLineBreak;
  { the error log's newest part: it keeps the last 200 KB, a report the last 20 }
  var ErrorLog := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\errors.log';
  if FileExists(ErrorLog) then
  begin
    var Logged := TFile.ReadAllText(ErrorLog, TEncoding.UTF8);
    if Length(Logged) > 20000 then
    begin
      Logged := Copy(Logged, Length(Logged) - 20000 + 1, MaxInt);
      var Entry := Pos('---- ', Logged);
      if Entry > 0 then
        Logged := Copy(Logged, Entry, MaxInt);
    end;
    Result := Result + sLineBreak + '---- errors.log' + sLineBreak + Logged;
  end;
end;

function TIdeHelp.CreateBugReport: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\lumiStudio\bugreport.txt';
  ForceDirectories(ExtractFilePath(Result));
  TFile.WriteAllText(Result, BugReportText, TEncoding.UTF8);
  { a tab that shows it already: read again }
  var Editor := Shell.OpenFile(Result);
  if Assigned(Editor) then
    Editor.LoadFromFile(Result);
end;

procedure TIdeHelp.AboutDialog;
begin
  var Dialog := Shell.ModalDialog(PlainCaption(SRes(@SCmdHelpAbout)), 576, 600);
  try
    { the client: the splash's 560 x 320 picture over the information }
    Dialog.ClientWidth := 560;
    var Picture := TIdeSplash.Create(Dialog);
    Picture.Parent := Dialog;
    Picture.Align := alTop;
    Picture.Height := 320;
    Picture.Title := ProductName;
    Picture.Codename := ProductCodename;
    Picture.Detail := IdeVersion + '  ' + Format(SRes(@SSplashBuild),
      [FormatDateTime('yyyy-mm-dd', FileDateToDateTime(FileAge(ParamStr(0))))]);
    var Info := TMemo.Create(Dialog);
    Info.Parent := Dialog;
    Info.Align := alClient;
    Info.ReadOnly := True;
    Info.Text := AboutText;
    { Copy at the left (the information as text, for a report), OK at the right }
    var Bar := TSCPanel.Create(Dialog);
    Bar.Parent := Dialog;
    Bar.Align := alBottom;
    Bar.Height := 44;
    var CopyButton := TSCButton.Create(Dialog);
    CopyButton.Parent := Bar;
    CopyButton.Caption := SRes(@SAboutCopy);
    CopyButton.SetBounds(12, 8, 96, 28);
    CopyButton.OnClick := ToolButtonHandler(procedure
      begin
        UI.Clipboard.Clipboard.AsText := AboutText;
      end);
    var Ok := TSCButton.Create(Dialog);
    Ok.Parent := Bar;
    Ok.Caption := SRes(@SDialogOk);
    Ok.ModalResult := mrOk;
    Ok.Default := True;
    Ok.Cancel := True;
    Ok.SetBounds(Dialog.ClientWidth - 96, 8, 84, 28);
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

function TIdeHelp.ShowHelp: Boolean;
begin
  Result := False;
  var Editor := Shell.ActiveEditor;
  if Assigned(Editor) then
  begin
    var Tip := Shell.CodeInsight.DeclarationTip(Editor, Editor.TextPosition);
    if Tip <> '' then
    begin
      { the tip's first line is the declaration, its last where it is; the comment between }
      var Parts := Tip.Split([sLineBreak]);
      var Markdown := '```pascal' + sLineBreak + Parts[0] + sLineBreak + '```' + sLineBreak + sLineBreak;
      for var Index := 1 to High(Parts) - 1 do
        Markdown := Markdown + Parts[Index] + sLineBreak;
      Markdown := Markdown + sLineBreak + '*' + Parts[High(Parts)] + '*' + sLineBreak;
      Shell.ShowBottomPanel('help');
      if HelpView = nil then
      begin
        HelpView := TMarkdownViewer.Create(HelpHost);
        HelpView.Parent := HelpHost;
        HelpView.Align := alClient;
      end;
      HelpView.Markdown := Markdown;
      Exit(True);
    end;
  end;
  { the platform's documents: from the IDE's folder up }
  var Root := ExtractFilePath(ParamStr(0));
  while (Length(Root) > 3) and not DirectoryExists(Root + 'docs') do
    Root := ExtractFilePath(ExcludeTrailingPathDelimiter(Root));
  if not DirectoryExists(Root + 'docs') then
    Exit;
  var Documents := TDirectory.GetFiles(Root + 'docs', '*.md');
  var Names: TArray<string> := nil;
  for var Document in Documents do
    Names := Names + [ExtractFileName(Document)];
  var Chosen := Shell.ChooseFrom(PlainCaption(SRes(@SCmdHelpContents)), Names);
  if (Chosen >= 0) and (Chosen <= High(Documents)) then
  begin
    Shell.OpenFile(Documents[Chosen]);
    Result := True;
  end;
end;

end.
