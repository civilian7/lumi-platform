program lumiStudio;

{ lumiStudio (codename seoul): the IDE of the platform, laid out as Delphi's. A GUI program: a
  console one hands its console to the terminal's shell.
  Self-check: lumiStudio <bitmap>.bmp runs its checks unattended, writes them to <bitmap>.txt and
  paints its window into the bitmap (tests\sc\run_pilots.ps1). }
{$APPTYPE GUI}

{ Port pilot P9: the IDE shell put together from the parts the earlier
  pilots checked one by one. A dock host holds the project tree (the files of
  a folder), the editor tabs (a TSCCodeEditor per opened file), the object
  inspector (the active editor), the output log and the error list.
  Double-clicking a file opens it in a tab (or brings its tab back); Ctrl+S
  saves the active tab; F9 builds the folder with the platform's lumi tool
  and lists its diagnostics; double-clicking one opens the file at its line.

  PilotDemo9 [folder]      shows the shell on the folder (default: current)
  PilotDemo9 <file.bmp>    makes a project in a temporary folder and goes
                           through open, type, save, a failing build, the
                           jump to the error, the fix and a clean build,
                           checking each step; paints the shell into the
                           bitmap and quits (exit code 1 if a step fails)

  LUMI names lumi.exe (default: E:\ide\platform\bin\lumi.exe). }

{ the icon (MAINICON): build-studio.ps1 makes lumiStudio.res from lumiStudio.rc }
{$R lumiStudio.res}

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
  IdeShell,
  IdeSelfTest;

{$I PilotTrace.inc}

var
  Shell: TIdeShell;

begin
  { the programs the IDE runs and debugs use the packages and native libraries of its own folder (bin):
    nothing is copied beside a program while it is developed }
  SetEnvironmentVariableW('PATH',
    PWideChar(UnicodeString(ExtractFilePath(ParamStr(0)) + ';' + GetEnvironmentVariable('PATH'))));
  InstallPilotTrace;
  Application.Initialize;
  Shell := TIdeShell.CreateNew(Application);
  { closing the IDE ends the program (CreateNew does not make it the main form) }
  UI.Forms.Application.SetMainForm(Shell);
  { the language: PILOT_LANG, else the system's UI language }
  var Language := GetEnvironmentVariable('PILOT_LANG');
  ChangeLanguage(if Language <> '' then Language else SystemLanguageCode);
  { the IDE's own style sheet (data\ide.css): its look - flat, one way for every part }
  var IdeSheet := ExtractFilePath(ParamStr(0)) + 'data\ide.css';
  if FileExists(IdeSheet) then
    SetAppStyleText(TFile.ReadAllText(IdeSheet, TEncoding.UTF8), IdeSheet);
  { Delphi's splash: up while the IDE builds itself and opens the project (not in a test run) }
  var Splash: TIdeSplash := nil;
  var SplashWindow: Vcl.Forms.TForm := nil;
  if not ((ParamCount >= 1) and SameText(ExtractFileExt(ParamStr(1)), '.bmp')) then
  begin
    SplashWindow := Vcl.Forms.TForm.CreateNew(nil);
    SplashWindow.BorderStyle := bsNone;
    SplashWindow.FormStyle := fsStayOnTop;
    SplashWindow.Position := poScreenCenter;
    SplashWindow.SetBounds(0, 0, 560, 320);
    Splash := TIdeSplash.Create(SplashWindow);
    Splash.Parent := SplashWindow;
    Splash.Align := alClient;
    Splash.Title := ProductName;
    Splash.Codename := ProductCodename;
    Splash.Detail := Format(SRes(@SSplashBuild), [FormatDateTime('yyyy-mm-dd', FileDateToDateTime(FileAge(ParamStr(0))))]);
    SplashWindow.Show;
    SplashStep(Splash, SRes(@SSplashStarting));
  end;
  Shell.Build;
  { the IDE's component editors (Delphi's design packages register theirs) }
  RegisterComponentEditor(UI.StdCtrls.TImage, TImageEditor);
  if (ParamCount >= 1) and SameText(ExtractFileExt(ParamStr(1)), '.bmp') then
  begin
    RunSelfTest(Shell);
    Exit;
  end;
  SplashStep(Splash, SRes(@SSplashOptions));
  Shell.Show;
  Shell.LoadOptions;
  Shell.LoadExternalTools;
  Shell.BuildMenu;
  Shell.Desktops.DefaultDesktop := Shell.Desktops.DesktopText;
  { the startup desktop chosen (View > Desktops), else the last session's }
  if (Shell.Options.StartupDesktop = '') or not Shell.Desktops.LoadDesktop(Shell.Options.StartupDesktop) then
    Shell.Desktops.LoadDesktop('Last');
  { a folder named on the command line; else the last session (Delphi reopens its last project) }
  SplashStep(Splash, Format(SRes(@SSplashProject), [if ParamCount >= 1 then ExtractFileName(ExcludeTrailingPathDelimiter(ParamStr(1)))
    else '']));
  if ParamCount >= 1 then
    Shell.OpenFolder(ParamStr(1))
  else if not Shell.RestoreSession then
    Shell.OpenFolder(GetCurrentDir);
  { the edits a crash left (Autorecover): offered back }
  Shell.OfferRecovery;
  { Delphi opens with its Welcome Page in front (unless Tools > Options > IDE Environment says not) }
  if Shell.Options.WelcomeAtStart then
    Shell.ShowWelcome;
  { other programs reach the IDE: a named pipe and local HTTP, found through
    %LOCALAPPDATA%\Lumi\ide\<pid>.json (lumi ide call ...) }
  SplashStep(Splash, SRes(@SSplashPlugins));
  Shell.LoadPlugins;
  StartCommandPipe(CommandPipeName('lumi-ide'));
  StartCommandHttp(0);
  RegisterCommandInstance('ide');
  { the IDE is ready: the splash goes (the user: its look has been checked, it closes by itself now) and the
    IDE's window gets the activation it held }
  if Assigned(SplashWindow) then
  begin
    SplashWindow.Hide;
    SetForegroundWindow(Shell.Handle);
  end;
  Application.Run;
  SplashWindow.Free;
  { Error Insight's copy of the project goes with the IDE (by hand: TDirectory.Delete leaves hidden and
    read-only files, and the folders piled up in the temporary folder) }
  if DirectoryExists(Shell.InsightShadow) then
    RemoveTree(Shell.InsightShadow);
  { a normal close: nothing to recover (an unattended run's leaves the user's kept edits) }
  if not Application.Unattended then
    Shell.RemoveRecovery;
  { the folder and the open files, the docks' layout, for the next start }
  Shell.SaveSession;
  Shell.Desktops.SaveDesktop('Last');
  Shell.KeepPaletteUsage;
  StopCommandServers;
end.
