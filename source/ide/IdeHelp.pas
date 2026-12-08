unit IdeHelp;

{ help: the help panel (F1 on a word, the platform's documents), About, Create Bug Report - moved out of TIdeShell }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Winapi.Windows, Vcl.WinForms, Vcl.WinControls, Vcl.Base.Forms,
  Vcl.MarkdownViewer, Vcl.Panel,
  Vcl.TextEditor.CodeEditor, Vcl.TextEditor.StickyScroll, Vcl.TextEditor.Types, Vcl.TextEditor.Utils, LumiPe,
  { SC's own screen text in the current language: the packages' resourcestring
    registrations (a package build links them; a static program names them) }
  System.Consts.Core;
{$ENDREGION}

type
  TIdeHelp = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    { Help (F1): the name under the caret - its declaration and the comment over it; the viewer (a web view)
      made in its panel the first time it is needed }
    HelpHost: TPanel;
    HelpView: TMarkdownViewer;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    { Help > Help (F1): the name under the caret in the help panel - its declaration, its comment, where it is;
      else the platform's documents to choose from (docs\*.md); False when there was nothing to show }
    function ShowHelp: Boolean;
    { Help > About (Delphi's): the splash's picture with the version, then what this IDE is made of - its
      program, its build, the packages it loaded - to read or copy }
    procedure AboutDialog;
    { Help > Create Bug Report: the About text, Windows' version and the newest of the error windows' log
      (%LOCALAPPDATA%\Lumi\lumiStudio\errors.log, Vcl.Base.Forms) as bugreport.txt beside it, opened in the editor;
      the file's name }
    function CreateBugReport: string;
    function BugReportText: string;
    function AboutText: string;
    { F1 on a word a plugin gave a topic for (help.addTopic): its text in the help panel, or its address opened;
      False when there is none }
    function ShowTopic(const AWord: string): Boolean;
  end;

  { a plugin's help (help.addTopic): a keyword, its text (Markdown) or an address }
  THelpTopic = record
    Keyword, Text, Url: string;
  end;

var
  HelpTopics: TArray<THelpTopic>;
  { the address F1 last opened for a Windows API name (a test run opens none) }
  LastWin32Help: string;
  { lines the plugins add to Help > About (help.addAboutLine) }
  AboutLines: TArray<string>;

{ the topic for a word ('' Keyword: none) }
function HelpTopicFor(const AWord: string): THelpTopic;

{ the Microsoft documentation page of a Windows API name (data\win32-docs.txt, from win32gen: the metadata's
  DocumentationAttribute); none in the table: a search for it on Microsoft Learn }
function Win32HelpUrl(const AName: string): string;

implementation

{$REGION 'uses'}
uses
  System.IOUtils, System.UITypes, Win32.UI.Shell, Vcl.Clipbrd, Vcl.IdeServices, Vcl.Memo, Vcl.Buttons, System.Lang, IdeShell,
  IdeSplash, IdeStrings, IdeMenus;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeHelpShell = class helper for TIdeHelp
    function Shell: TIdeShell; inline;
  end;

function TIdeHelpShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeHelp.Create(AShell: Vcl.WinForms.TWinForm);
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
  { the plugins, and what they add }
  for var Plugin in LoadedIdePlugins do
    Lines := Lines + ['  ' + Plugin.FileName];
  if Length(AboutLines) > 0 then
    Lines := Lines + [''] + AboutLines;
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
    var Bar := TPanel.Create(Dialog);
    Bar.Parent := Dialog;
    Bar.Align := alBottom;
    Bar.Height := 44;
    var CopyButton := TButton.Create(Dialog);
    CopyButton.Parent := Bar;
    CopyButton.Caption := SRes(@SAboutCopy);
    CopyButton.SetBounds(12, 8, 96, 28);
    CopyButton.OnClick := ToolButtonHandler(procedure
      begin
        Vcl.Clipbrd.Clipboard.AsText := AboutText;
      end);
    var Ok := TButton.Create(Dialog);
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

function HelpTopicFor(const AWord: string): THelpTopic;
begin
  Result := Default(THelpTopic);
  for var Topic in HelpTopics do
    if (AWord <> '') and SameText(Topic.Keyword, AWord) then
      Result := Topic;
end;

var
  { data\win32-docs.txt: name=page, sorted (read at the first F1 on such a name) }
  Win32Docs: TStringList;

function Win32HelpUrl(const AName: string): string;
begin
  if Win32Docs = nil then
  begin
    Win32Docs := TStringList.Create;
    Win32Docs.CaseSensitive := False;
    var TableFile := ExtractFilePath(ParamStr(0)) + 'data\win32-docs.txt';
    if FileExists(TableFile) then
      for var Line in TFile.ReadAllLines(TableFile, TEncoding.UTF8) do
      begin
        var Tab := Pos(#9, Line);
        if Tab > 1 then
          Win32Docs.Add(Copy(Line, 1, Tab - 1) + '=' + Copy(Line, Tab + 1, MaxInt));
      end;
    Win32Docs.Sorted := True;
  end;
  var Page := Win32Docs.Values[AName];
  if Page = '' then
    Result := 'https://learn.microsoft.com/search/?terms=' + AName + '&category=Documentation'
  else if Page.StartsWith('https://') then
    Result := Page
  else
    Result := 'https://learn.microsoft.com/windows/win32/' + Page;
end;

function TIdeHelp.ShowTopic(const AWord: string): Boolean;
begin
  var Topic := HelpTopicFor(AWord);
  if Topic.Keyword = '' then
    Exit(False);
  if Topic.Text <> '' then
  begin
    Shell.ShowBottomPanel('help');
    if HelpView = nil then
    begin
      HelpView := TMarkdownViewer.Create(HelpHost);
      HelpView.Parent := HelpHost;
      HelpView.Align := alClient;
    end;
    HelpView.Markdown := Topic.Text;
  end
  else
    ShellExecuteW(0, 'open', PWideChar(UnicodeString(Topic.Url)), nil, nil, SW_SHOWNORMAL);
  Result := True;
end;

function TIdeHelp.ShowHelp: Boolean;
begin
  Result := False;
  var Editor := Shell.ActiveEditor;
  { a plugin's topic for the word first (Delphi's help keywords) }
  if Assigned(Editor) and ShowTopic(Editor.WordAtCursor) then
    Exit(True);
  if Assigned(Editor) then
  begin
    var Tip := Shell.CodeInsight.DeclarationTip(Editor, Editor.TextPosition);
    if Tip <> '' then
    begin
      { the tip's first line is the declaration, its last where it is; the comment between }
      var Parts := Tip.Split([sLineBreak]);
      { a Windows API name (declared in the Win32 or Winapi units): Microsoft's documentation of it }
      var Place := Parts[High(Parts)];
      if (Place.StartsWith('Win32.') or Place.StartsWith('Winapi.')) and IsValidIdent(Editor.WordAtCursor) then
      begin
        LastWin32Help := Win32HelpUrl(Editor.WordAtCursor);
        if not Vcl.Base.Forms.Application.Unattended then
          ShellExecuteW(0, 'open', PWideChar(UnicodeString(LastWin32Help)), nil, nil, SW_SHOWNORMAL);
        Exit(True);
      end;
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
