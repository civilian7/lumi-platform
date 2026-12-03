unit IdeMessages;

{ the Messages window: the build's and the checks' diagnostics, Additional Message Info (the compiler's explanations), event comments - moved out of TIdeShell }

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
  IdeTypes, IdeOptions, IdeCommands, IdeDebugger, IdeTests, IdeGit, IdeDesktops;

type
  TIdeMessages = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.Forms.TForm;
    Errors: TListBox;
    { its rows' diagnostics }
    ErrorRows: TArray<TDiagnostic>;
    { View > Additional Message Info (Delphi's Message Hints): each build message with the compiler's explanation of
      its number (the toolchain's msg\errore.msg), read once }
    MessageInfoTree: TTreeView;
    MessageExplanations: TStringList;
    constructor Create(AShell: Vcl.Forms.TForm);
    procedure ErrorDblClick(ASender: TObject; AIndex: Integer);
    { the Error List: the build's diagnostics, then the quick ones }
    procedure RefillErrors;
    { Delphi's Messages > Clear All Messages: the build's messages, the search results, the message information,
      the output }
    procedure ClearAllMessages;
    { the Event Log's Add Comment (d7studio's): the user's line among the events }
    procedure AddEventComment(const AText: string);
    { Additional Message Info as text: each message, its explanation indented; AOnlySelected: the chosen message's }
    function MessageInfoText(AOnlySelected: Boolean): string;
    procedure RefreshMessageInfo;
    { a compiler message number's explanation ('' none) }
    function MessageExplanation(const ANumber: string): string;
    { the error list's title with its counts (errors, warnings) when there are any }
    function ErrorsTitle: string;
  end;

implementation

uses
  IdeShell;

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeMessagesShell = class helper for TIdeMessages
    function Shell: TIdeShell; inline;
  end;

function TIdeMessagesShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeMessages.Create(AShell: Vcl.Forms.TForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

function TIdeMessages.ErrorsTitle: string;
begin
  Result := SRes(@SPanelErrors);
  var ErrorCount := 0;
  var WarningCount := 0;
  for var Diagnostic in Shell.FDiagnostics do
    if SameText(Diagnostic.Severity, 'error') then
      Inc(ErrorCount)
    else
      Inc(WarningCount);
  if ErrorCount + WarningCount > 0 then
    Result := Result + Format(SRes(@SPanelErrorCounts), [ErrorCount, WarningCount]);
end;

procedure TIdeMessages.ClearAllMessages;
begin
  Errors.Items.Clear;
  Shell.SearchResults.Items.Clear;
  Shell.Output.Clear;
  if Assigned(MessageInfoTree) then
  begin
    MessageInfoTree.RootNodes.Clear;
    MessageInfoTree.Invalidate;
  end;
end;

procedure TIdeMessages.AddEventComment(const AText: string);
begin
  if Trim(AText) = '' then
    Exit;
  Shell.Debugging.EventLog.Items.Add(FormatDateTime('hh:nn:ss.zzz', Now) + '  // ' + Trim(AText));
  Shell.Debugging.EventLog.SelectedIndex := Shell.Debugging.EventLog.Items.Count - 1;
end;

function TIdeMessages.MessageInfoText(AOnlySelected: Boolean): string;
begin
  var Lines: TArray<string> := nil;
  if Assigned(MessageInfoTree) then
    for var Index := 0 to MessageInfoTree.RootNodes.Count - 1 do
    begin
      var Node := TTreeNode(MessageInfoTree.RootNodes[Index]);
      if AOnlySelected and (MessageInfoTree.SelectedNode <> Node) and
        ((MessageInfoTree.SelectedNode = nil) or (MessageInfoTree.SelectedNode.Parent <> Node)) then
        Continue;
      Lines := Lines + [Node.Text];
      for var Child := 0 to Node.Children.Count - 1 do
        Lines := Lines + ['    ' + TTreeNode(Node.Children[Child]).Text];
    end;
  Result := string.Join(sLineBreak, Lines);
end;

function TIdeMessages.MessageExplanation(const ANumber: string): string;
begin
  if MessageExplanations = nil then
  begin
    { the toolchain's English messages: "name=05027_N_text" then its explanation's "% " lines; the TeX-like marks
      (a backslash, a word, the text in braces) as their text }
    MessageExplanations := TStringList.Create;
    var Toolchain := GetEnvironmentVariable('LUMI_TOOLCHAIN');
    if Toolchain = '' then
      Toolchain := 'E:\ide\MoonCompiler\toolchain';
    var MessageFile := TPath.Combine(Toolchain, 'msg\errore.msg');
    if FileExists(MessageFile) then
    begin
      { an explanation kept when the next message (or anything else) starts }
      var Number := '';
      var Explained: TArray<string> := nil;
      var Lines := TFile.ReadAllLines(MessageFile, TEncoding.UTF8);
      var Marks := TRegExpr.Create('\\\w+\{([^}]*)\}');
      try
        for var Index := 0 to Length(Lines) do
        begin
          var Line := if Index < Length(Lines) then Lines[Index] else '';
          if Line.StartsWith('%') and (Number <> '') then
          begin
            var Said := Marks.Replace(Trim(Copy(Line, 2, MaxInt)), '$1', True);
            if (Said <> '') and not Said.StartsWith('\') then
              Explained := Explained + [Said];
            Continue;
          end;
          if (Number <> '') and (Length(Explained) > 0) then
            MessageExplanations.Values[Number] := string.Join(#10, Explained);
          Number := '';
          Explained := nil;
          if (Pos('=', Line) > 0) and not Line.StartsWith('#') then
          begin
            var Digits := Copy(Line, Pos('=', Line) + 1, 5);
            if (Length(Digits) = 5) and (StrToIntDef(Digits, -1) >= 0) then
              Number := IntToStr(StrToInt(Digits));
          end;
        end;
      finally
        Marks.Free;
      end;
    end;
  end;
  Result := MessageExplanations.Values[IntToStr(StrToIntDef(ANumber, -1))].Replace(#10, sLineBreak);
end;

procedure TIdeMessages.RefreshMessageInfo;
begin
  if MessageInfoTree = nil then
    Exit;
  MessageInfoTree.RootNodes.Clear;
  var Numbers := TRegExpr.Create('\((\d{4,5})\)');
  try
    for var Diagnostic in Shell.FDiagnostics do
      if Numbers.Exec(Diagnostic.Message) then
      begin
        var Explained := MessageExplanation(Numbers.&Match[1]);
        if Explained = '' then
          Continue;
        var Node := TTreeNode(MessageInfoTree.RootNodes.Add);
        Node.Text := Format('%s(%d) %s: %s', [ExtractFileName(Diagnostic.FileName), Diagnostic.Line, Diagnostic.Severity,
          Diagnostic.Message]);
        for var Line in Explained.Split([sLineBreak]) do
          Node.AddChild(Line);
        Node.Expanded := True;
      end;
  finally
    Numbers.Free;
  end;
  MessageInfoTree.Invalidate;
end;

procedure TIdeMessages.RefillErrors;
begin
  { the build's, then the open files' quick ones (Error Insight, inspections) on lines the build has not marked }
  ErrorRows := Shell.FDiagnostics;
  for var Quick in Shell.QuickDiagnostics do
  begin
    var Marked := False;
    for var Diagnostic in Shell.FDiagnostics do
      if (Diagnostic.Line = Quick.Line) and SameText(ExpandFileName(Diagnostic.FileName), ExpandFileName(Quick.FileName)) then
        Marked := True;
    if not Marked then
      ErrorRows := ErrorRows + [Quick];
  end;
  Errors.Items.BeginUpdate;
  try
    Errors.Items.Clear;
    for var Diagnostic in ErrorRows do
      Errors.Items.Add(Format('%s(%d,%d) %s: %s', [ExtractFileName(Diagnostic.FileName), Diagnostic.Line, Diagnostic.Column,
        Diagnostic.Severity, Diagnostic.Message]));
  finally
    Errors.Items.EndUpdate;
  end;
  RefreshMessageInfo;
end;

procedure TIdeMessages.ErrorDblClick(ASender: TObject; AIndex: Integer);
begin
  Shell.GoToDiagnostic(AIndex);
end;

end.
