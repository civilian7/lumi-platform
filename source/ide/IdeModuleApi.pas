unit IdeModuleApi;

{ The open API's first services (ToolsAPI v2, stage 1): modules (the open files: list, save, close), the editor
  (caret, selection, a range's text, insert and replace as one undo step - any open file by its path, the one in
  front when none is given) and messages (a line in the output, a diagnostic in the error list, clear) - commands
  (api\module.json, editor.json, messages.json), the plugins' IModuleServices, IEditorServices and
  IMessageServices on them. And the editor's events: editor.changed and editor.caretMoved, at most one each per
  file in a tenth of a second. Positions are 1-based (line, column), as the editor shows them. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.WinForms, Vcl.Commands, Vcl.TextEditor.KeyCommands, Vcl.TextEditor.CodeEditor;
{$ENDREGION}

type
  TIdeModuleApi = class
  public
    const
      { how long editor events gather before they go (ms) }
      EventDelay = 100;
    var
      { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
      ShellForm: Vcl.WinForms.TWinForm;
      { the files changed and moved in since the last events went, and when the first came }
      ChangedFiles, MovedFiles: TStringList;
      PendingSince: UInt64;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    destructor Destroy; override;
    procedure RegisterCommands;
    { the editor's OnChange / OnCaretChanged (from the shell's handlers): noted for the next events }
    procedure EditorChanged(AEditor: TCodeEditor);
    procedure EditorCaretMoved(AEditor: TCodeEditor);
    { the shell's tick: the gathered events published }
    procedure Tick;
    { the file's editor (opened when it is not; '' the one in front); raises when there is none }
    function EditorOf(const APath: string): TCodeEditor;
    { the editor's file ('' none) }
    function PathOf(AEditor: TCodeEditor): string;
    { the call's editor (path), its range selected or its caret put (startLine.. or line, column) first }
    function EditorAt(ACall: TCommandCall): TCodeEditor;
    { one of the editor's key commands as a command; AOnWord: on the word at the caret when nothing is selected }
    procedure RegisterKeyCommand(const AId: string; ACaption: PResStringRec; ACommand: TTextEditorCommand;
      AOnWord: Boolean);
    { the caret to the next (previous) block of changed lines; the result's found False when there is none }
    procedure GoToChange(ACall: TCommandCall; AForward: Boolean);
    { the error list's next (previous) row chosen and its place shown; the result's found False at an end }
    procedure GoToMessage(ACall: TCommandCall; AForward: Boolean);
    { GExperts' Align Lines: the lines' token (:=, :, = or the one given) in one column, one undo step }
    procedure AlignLines(ACall: TCommandCall);
  end;

implementation

{$REGION 'uses'}
uses
  System.Math, Vcl.WinControls, Vcl.Events, Vcl.Lang, System.JsonDataObjects, Vcl.TextEditor.Types, Vcl.TextEditor.Utils,
  Vcl.TextEditor.Keymaps, Vcl.PageControl,
  IdeTypes, IdeStrings, IdeShell;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeModuleApiShell = class helper for TIdeModuleApi
    function Shell: TIdeShell; inline;
  end;

function TIdeModuleApiShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeModuleApi.Create(AShell: Vcl.WinForms.TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
  ChangedFiles := TStringList.Create;
  ChangedFiles.CaseSensitive := False;
  MovedFiles := TStringList.Create;
  MovedFiles.CaseSensitive := False;
end;

destructor TIdeModuleApi.Destroy;
begin
  ChangedFiles.Free;
  MovedFiles.Free;
  inherited;
end;

function TIdeModuleApi.PathOf(AEditor: TCodeEditor): string;
begin
  Result := '';
  for var Index := 0 to Shell.Tabs.PageCount - 1 do
  begin
    var Page := Shell.Tabs.Pages[Index];
    if (Page.ControlCount > 0) and (Page.Controls[0] = AEditor) then
      Exit(Page.Hint);
  end;
end;

function TIdeModuleApi.EditorOf(const APath: string): TCodeEditor;
begin
  if APath = '' then
    Result := Shell.ActiveEditor
  else
  begin
    Result := Shell.EditorForFile(ExpandFileName(APath));
    if (Result = nil) and FileExists(APath) then
      Result := Shell.OpenFile(ExpandFileName(APath));
  end;
  if Result = nil then
    raise Exception.Create(if APath = '' then 'no editor open' else 'no such file: ' + APath);
end;

procedure TIdeModuleApi.EditorChanged(AEditor: TCodeEditor);
begin
  var Path := PathOf(AEditor);
  if (Path = '') or (ChangedFiles.IndexOf(Path) >= 0) then
    Exit;
  ChangedFiles.Add(Path);
  if PendingSince = 0 then
    PendingSince := GetTickCount64;
end;

procedure TIdeModuleApi.EditorCaretMoved(AEditor: TCodeEditor);
begin
  var Path := PathOf(AEditor);
  if (Path = '') or (MovedFiles.IndexOf(Path) >= 0) then
    Exit;
  MovedFiles.Add(Path);
  if PendingSince = 0 then
    PendingSince := GetTickCount64;
end;

procedure TIdeModuleApi.Tick;
begin
  if (PendingSince = 0) or (GetTickCount64 - PendingSince < EventDelay) then
    Exit;
  PendingSince := 0;

  for var Path in ChangedFiles.ToStringArray do
  begin
    var Editor := Shell.EditorForFile(Path);
    if Assigned(Editor) then
      EmitEvent('editor.changed', ['path', Path, 'modified', Editor.Modified, 'lines', Editor.Lines.Count]);
  end;
  ChangedFiles.Clear;

  for var Path in MovedFiles.ToStringArray do
  begin
    var Editor := Shell.EditorForFile(Path);
    if Assigned(Editor) then
      EmitEvent('editor.caretMoved', ['path', Path, 'line', Editor.TextPosition.Line + 1, 'column',
        Editor.TextPosition.Char]);
  end;
  MovedFiles.Clear;
end;

{ a 1-based (line, column) from the arguments as the editor's position (its line 0-based), kept in the text }
function PositionArg(AEditor: TCodeEditor; ACall: TCommandCall; const ALineName, AColumnName: string): TTextEditorTextPosition;
begin
  var Line := EnsureRange(ACall.ArgInt(ALineName, AEditor.TextPosition.Line + 1), 1, Max(1, AEditor.Lines.Count));
  var LineText := if Line <= AEditor.Lines.Count then AEditor.Lines[Line - 1] else '';
  var Column := EnsureRange(ACall.ArgInt(AColumnName, 1), 1, Length(LineText) + 1);
  Result := GetPosition(Column, Line - 1);
end;

{ the range the arguments name (startLine, startColumn, endLine, endColumn): all four needed }
procedure RangeArgs(AEditor: TCodeEditor; ACall: TCommandCall; out AStart, AEnd: TTextEditorTextPosition);
begin
  if not (ACall.HasArg('startLine') and ACall.HasArg('startColumn') and ACall.HasArg('endLine') and
    ACall.HasArg('endColumn')) then
    raise Exception.Create('needs startLine, startColumn, endLine, endColumn');
  AStart := PositionArg(AEditor, ACall, 'startLine', 'startColumn');
  AEnd := PositionArg(AEditor, ACall, 'endLine', 'endColumn');
end;

function PositionDoc(const APath: string; const APosition: TTextEditorTextPosition): TJsonObject;
begin
  Result := JsonObjectOf(['path', APath, 'line', APosition.Line + 1, 'column', APosition.Char]);
end;

procedure TIdeModuleApi.RegisterCommands;
begin
  var Api := Self;
  var Shell := Self.Shell;

  { modules: the open files }
  RegisterCommand('module.list', function: string begin Result := 'Open files'; end,
    procedure(ACall: TCommandCall)
    begin
      var Modules := TJsonArray.Create;
      var Active := if Assigned(Shell.Tabs.ActivePage) then Shell.Tabs.ActivePage.Hint else '';
      for var Index := 0 to Shell.Tabs.PageCount - 1 do
      begin
        var Page := Shell.Tabs.Pages[Index];
        if Page.Hint = '' then
          Continue;
        var Editor := if (Page.ControlCount > 0) and (Page.Controls[0] is TCodeEditor) then
          TCodeEditor(Page.Controls[0]) else nil;
        Modules.Add(JsonObjectOf(['path', Page.Hint, 'kind', if Assigned(Editor) then 'text' else 'other',
          'modified', Assigned(Editor) and Editor.Modified, 'active', SameText(Page.Hint, Active)]));
      end;
      ACall.ResultDoc := JsonObjectOf(['modules', Modules]);
    end, 'file', '', '', '', Shell);
  RegisterCommand('module.save', function: string begin Result := 'Save a file'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var Before := Shell.Tabs.ActivePage;
      Shell.Tabs.ActivePage := Editor.Parent as TPageTabSheet;
      try
        Shell.SaveActive;
      finally
        if Assigned(Before) and (Before <> Shell.Tabs.ActivePage) then
          Shell.Tabs.ActivePage := Before;
      end;
      ACall.ResultDoc := JsonObjectOf(['path', Api.PathOf(Editor), 'modified', Editor.Modified]);
    end, 'file', '', '', '', Shell);
  RegisterCommand('module.close', function: string begin Result := 'Close a file'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      { no question asked: changes kept unless discard }
      if Editor.Modified then
      begin
        if not SameText(ACall.ArgText('discard', 'false'), 'true') then
          raise Exception.Create('the file has changes: save it first, or pass discard');
        Editor.Modified := False;
      end;
      Shell.Tabs.ActivePage := Editor.Parent as TPageTabSheet;
      ACall.Result := Shell.CloseActive;
    end, 'file', '', '', '', Shell);

  { the editor: caret, selection, ranges }
  RegisterCommand('editor.caret', function: string begin Result := 'Caret position'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      ACall.ResultDoc := PositionDoc(Api.PathOf(Editor), Editor.TextPosition);
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.setCaret', function: string begin Result := 'Move the caret'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      Editor.TextPosition := PositionArg(Editor, ACall, 'line', 'column');
      Api.EditorCaretMoved(Editor);
      ACall.ResultDoc := PositionDoc(Api.PathOf(Editor), Editor.TextPosition);
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.selection', function: string begin Result := 'Selection'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var Start := if Editor.SelectionAvailable then Editor.SelectionStartPosition else Editor.TextPosition;
      var Finish := if Editor.SelectionAvailable then Editor.SelectionEndPosition else Editor.TextPosition;
      ACall.ResultDoc := JsonObjectOf(['path', Api.PathOf(Editor), 'startLine', Start.Line + 1, 'startColumn', Start.Char,
        'endLine', Finish.Line + 1, 'endColumn', Finish.Char, 'text', if Editor.SelectionAvailable then
        Editor.SelectedText else '']);
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.select', function: string begin Result := 'Select a range'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var Start, Finish: TTextEditorTextPosition;
      RangeArgs(Editor, ACall, Start, Finish);
      Editor.SelectionStartPosition := Start;
      Editor.SelectionEndPosition := Finish;
      Editor.TextPosition := Finish;
      Api.EditorCaretMoved(Editor);
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.rangeText', function: string begin Result := 'Text of a range'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var Start, Finish: TTextEditorTextPosition;
      RangeArgs(Editor, ACall, Start, Finish);
      ACall.Result := Editor.TextBetween[Start, Finish];
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.replaceRange', function: string begin Result := 'Replace a range'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var Start, Finish: TTextEditorTextPosition;
      RangeArgs(Editor, ACall, Start, Finish);
      { one undo step (TextBetween's), as typed: not saved, checked after the pause }
      Editor.TextBetween[Start, Finish] := ACall.ArgText('text');
      Editor.Modified := True;
      Shell.EditorChanged(Editor);
      Api.EditorCaretMoved(Editor);
      ACall.ResultDoc := PositionDoc(Api.PathOf(Editor), Editor.TextPosition);
    end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.insertText', function: string begin Result := 'Insert text'; end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorOf(ACall.ArgText('path'));
      var At := if ACall.HasArg('line') then PositionArg(Editor, ACall, 'line', 'column') else Editor.TextPosition;
      Editor.TextBetween[At, At] := ACall.ArgText('text');
      Editor.Modified := True;
      Shell.EditorChanged(Editor);
      Api.EditorCaretMoved(Editor);
      ACall.ResultDoc := PositionDoc(Api.PathOf(Editor), Editor.TextPosition);
    end, 'editor', '', '', '', Shell);

  { messages: the output, the error list }
  RegisterCommand('messages.add', function: string begin Result := 'Add a message'; end,
    procedure(ACall: TCommandCall)
    begin
      var Text := ACall.ArgText('text');
      var FileName := ACall.ArgText('file');
      if FileName = '' then
        Shell.Log(Text)
      else
      begin
        var Diagnostic: TDiagnostic;
        Diagnostic.FileName := ExpandFileName(FileName);
        Diagnostic.Line := ACall.ArgInt('line', 1);
        Diagnostic.Column := ACall.ArgInt('column', 1);
        Diagnostic.Severity := ACall.ArgText('severity', 'Hint');
        Diagnostic.Message := Text;
        Diagnostic.Code := ACall.ArgText('code');
        Shell.FDiagnostics := Shell.FDiagnostics + [Diagnostic];
        Shell.MessageArea.RefillErrors;
      end;
      EmitEvent('messages.added', ['text', Text, 'file', FileName]);
    end, 'view', '', '', '', Shell);
  RegisterCommand('messages.clear', function: string begin Result := 'Clear the messages'; end,
    procedure(ACall: TCommandCall)
    begin
      Shell.MessageArea.ClearAllMessages;
      EmitEvent('messages.cleared', []);
    end, 'view', '', '', '', Shell);
  { Delphi's Alt+F8 / Alt+F7: the error list's next (previous) row, its place in the editor }
  RegisterCommand('messages.next', function: string begin Result := SRes(@SMessagesNext); end,
    procedure(ACall: TCommandCall) begin Api.GoToMessage(ACall, True); end, 'view', 'Alt+F8', '', '', Shell);
  RegisterCommand('messages.previous', function: string begin Result := SRes(@SMessagesPrevious); end,
    procedure(ACall: TCommandCall) begin Api.GoToMessage(ACall, False); end, 'view', 'Alt+F7', '', '', Shell);

  { the editor's key commands, by name too (menus, the key map, IDE Insight, the API): the keymap's captions }
  RegisterKeyCommand('editor.matchingPair', @STextEditorKeymapsCmdGoToMatchingPair, TKeyCommands.GoToMatchingPair, False);
  RegisterKeyCommand('editor.indent', @STextEditorKeymapsCmdBlockIndent, TKeyCommands.BlockIndent, False);
  RegisterKeyCommand('editor.unindent', @STextEditorKeymapsCmdBlockUnindent, TKeyCommands.BlockUnindent, False);
  RegisterKeyCommand('editor.comment.line', @STextEditorKeymapsCmdLineComment, TKeyCommands.LineComment, False);
  RegisterKeyCommand('editor.comment.block', @STextEditorKeymapsCmdBlockComment, TKeyCommands.BlockComment, False);
  RegisterKeyCommand('editor.case.upper', @STextEditorKeymapsCmdUpperCase, TKeyCommands.UpperCase, True);
  RegisterKeyCommand('editor.case.lower', @STextEditorKeymapsCmdLowerCase, TKeyCommands.LowerCase, True);
  RegisterKeyCommand('editor.case.title', @STextEditorKeymapsCmdTitleCase, TKeyCommands.TitleCase, True);
  RegisterKeyCommand('editor.case.sentence', @STextEditorKeymapsCmdSentenceCase, TKeyCommands.SentenceCase, True);
  RegisterKeyCommand('editor.moveLines.up', @STextEditorKeymapsCmdMoveLinesUp, TKeyCommands.MoveLinesUp, False);
  RegisterKeyCommand('editor.moveLines.down', @STextEditorKeymapsCmdMoveLinesDown, TKeyCommands.MoveLinesDown, False);
  RegisterKeyCommand('editor.deleteLine', @STextEditorKeymapsCmdDeleteLine, TKeyCommands.DeleteLine, False);
  RegisterKeyCommand('editor.bookmark.next', @STextEditorKeymapsCmdGoToNextBookmark, TKeyCommands.GoToNextBookmark, False);
  RegisterKeyCommand('editor.bookmark.previous', @STextEditorKeymapsCmdGoToPreviousBookmark,
    TKeyCommands.GoToPreviousBookmark, False);
  RegisterKeyCommand('editor.fold.next', @STextEditorKeymapsCmdFoldingGoToNext, TKeyCommands.FoldingGoToNext, False);
  RegisterKeyCommand('editor.fold.previous', @STextEditorKeymapsCmdFoldingGoToPrevious, TKeyCommands.FoldingGoToPrevious,
    False);

  RegisterCommand('editor.alignLines', function: string begin Result := SRes(@SEditorAlignLines); end,
    procedure(ACall: TCommandCall) begin Api.AlignLines(ACall); end, 'editor', '', '', '', Shell);

  { the changed lines (the margin's marks: changed since opened, saved or not), block by block }
  RegisterCommand('editor.nextChange', function: string begin Result := SRes(@SEditorNextChange); end,
    procedure(ACall: TCommandCall) begin Api.GoToChange(ACall, True); end, 'editor', '', '', '', Shell);
  RegisterCommand('editor.previousChange', function: string begin Result := SRes(@SEditorPreviousChange); end,
    procedure(ACall: TCommandCall) begin Api.GoToChange(ACall, False); end, 'editor', '', '', '', Shell);
end;

procedure TIdeModuleApi.RegisterKeyCommand(const AId: string; ACaption: PResStringRec; ACommand: TTextEditorCommand;
  AOnWord: Boolean);
begin
  var Api := Self;

  RegisterCommand(AId, function: string begin Result := SRes(ACaption); end,
    procedure(ACall: TCommandCall)
    begin
      var Editor := Api.EditorAt(ACall);

      { a case command with nothing selected: the word at the caret }
      if AOnWord and not Editor.SelectionAvailable then
        Editor.WordAtTextPosition(Editor.TextPosition, True);

      Editor.ExecuteCommand(ACommand, #0, nil);
      Api.EditorCaretMoved(Editor);
      ACall.ResultDoc := PositionDoc(Api.PathOf(Editor), Editor.TextPosition);
    end, 'editor', '', '', '', Shell);
end;

function TIdeModuleApi.EditorAt(ACall: TCommandCall): TCodeEditor;
begin
  Result := EditorOf(ACall.ArgText('path'));

  { where it works: a range selected, or the caret put; none - the editor's own caret and selection }
  if ACall.HasArg('startLine') then
  begin
    var Start, Finish: TTextEditorTextPosition;
    RangeArgs(Result, ACall, Start, Finish);
    Result.SelectionStartPosition := Start;
    Result.SelectionEndPosition := Finish;
    Result.TextPosition := Finish;
  end
  else
  if ACall.HasArg('line') then
  begin
    { a place, not a range: what was selected before goes }
    var At := PositionArg(Result, ACall, 'line', 'column');
    Result.SelectionStartPosition := At;
    Result.SelectionEndPosition := At;
    Result.TextPosition := At;
  end;
end;

{ where a line's ATarget is (1-based; 0 none): outside strings and comments; ':' is not ':=', '=' is not part of
  ':=', '<=', '>=' or '<>' }
function TokenAt(const ALine, ATarget: string): Integer;
begin
  Result := 0;
  var Index := 1;

  while Index <= Length(ALine) do
  begin
    var Ch := ALine[Index];

    if Ch = '''' then
    begin
      Inc(Index);
      while (Index <= Length(ALine)) and (ALine[Index] <> '''') do
        Inc(Index);
      Inc(Index);
      Continue;
    end;

    if (Ch = '/') and (Copy(ALine, Index, 2) = '//') then
      Exit;

    if Ch = '{' then
    begin
      while (Index <= Length(ALine)) and (ALine[Index] <> '}') do
        Inc(Index);
      Inc(Index);
      Continue;
    end;

    if Copy(ALine, Index, Length(ATarget)) = ATarget then
    begin
      var Next := Copy(ALine, Index + Length(ATarget), 1);
      var Before := if Index > 1 then ALine[Index - 1] else ' ';
      var Taken := True;
      if ATarget = ':' then
        Taken := Next <> '='
      else
      if ATarget = '=' then
        Taken := not CharInSet(Before, [':', '<', '>']);
      if Taken then
        Exit(Index);
    end;

    Inc(Index);
  end;
end;

procedure TIdeModuleApi.AlignLines(ACall: TCommandCall);
begin
  var Editor := EditorAt(ACall);

  { the selected lines (a selection ending at a line's start does not take that line); none: the caret's line and
    the lines next to it that have the token }
  var First := Editor.TextPosition.Line;
  var Last := First;
  if Editor.SelectionAvailable then
  begin
    var Start := Editor.SelectionStartPosition;
    var Finish := Editor.SelectionEndPosition;
    if (Finish.Line < Start.Line) or ((Finish.Line = Start.Line) and (Finish.Char < Start.Char)) then
    begin
      var Swap := Start;
      Start := Finish;
      Finish := Swap;
    end;
    First := Start.Line;
    Last := Finish.Line;
    if (Last > First) and (Finish.Char <= 1) then
      Dec(Last);
  end;

  { the token: the one asked for, else the first of :=, : and = the first line has }
  var Token := ACall.ArgText('token', '');
  if Token = '' then
    for var Candidate in [':=', ':', '='] do
      if TokenAt(Editor.Lines[First], Candidate) > 0 then
      begin
        Token := Candidate;
        Break;
      end;

  if Token = '' then
  begin
    ACall.ResultDoc := JsonObjectOf(['aligned', 0, 'token', '']);
    Exit;
  end;

  if not Editor.SelectionAvailable then
  begin
    while (First > 0) and (TokenAt(Editor.Lines[First - 1], Token) > 0) do
      Dec(First);
    while (Last < Editor.Lines.Count - 1) and (TokenAt(Editor.Lines[Last + 1], Token) > 0) do
      Inc(Last);
  end;

  { the widest text before the token, then each line's token one space after it }
  var Width := 0;
  for var Line := First to Last do
  begin
    var At := TokenAt(Editor.Lines[Line], Token);
    if At > 0 then
      Width := Max(Width, Length(TrimRight(Copy(Editor.Lines[Line], 1, At - 1))));
  end;

  var Aligned := 0;
  var Lines: TArray<string> := nil;
  for var Line := First to Last do
  begin
    var Text := Editor.Lines[Line];
    var At := TokenAt(Text, Token);
    if At > 0 then
    begin
      var Before := TrimRight(Copy(Text, 1, At - 1));
      var After := TrimLeft(Copy(Text, At + Length(Token), MaxInt));
      var Spaced := if After = '' then '' else ' ' + After;
      var Made := Before.PadRight(Width) + ' ' + Token + Spaced;
      { a colon keeps no space before it (A: Integer), as the formatter writes it }
      if (Token = ':') and (After <> '') then
        Made := Before + ':' + StringOfChar(' ', Width - Length(Before) + 1) + After
      else
      if Token = ':' then
        Made := Before + ':';
      if Made <> Text then
        Inc(Aligned);
      Text := Made;
    end;
    Lines := Lines + [Text];
  end;

  { one undo step, only when something moved }
  if Aligned > 0 then
  begin
    var Start := GetPosition(1, First);
    var Finish := GetPosition(Length(Editor.Lines[Last]) + 1, Last);
    Editor.TextBetween[Start, Finish] := string.Join(sLineBreak, Lines);
    Editor.Modified := True;
    Shell.EditorChanged(Editor);
  end;

  ACall.ResultDoc := JsonObjectOf(['aligned', Aligned, 'token', Token, 'firstLine', First + 1, 'lastLine', Last + 1]);
end;

procedure TIdeModuleApi.GoToMessage(ACall: TCommandCall; AForward: Boolean);
begin
  var Errors := Shell.MessageArea.Errors;
  var Count := Length(Shell.MessageArea.ErrorRows);
  var Index := Errors.SelectedIndex;

  { none chosen yet: the first going forward, the last going back; at an end it stays }
  if Index < 0 then
    Index := if AForward then 0 else Count - 1
  else
    Index := if AForward then Index + 1 else Index - 1;

  var Found := (Index >= 0) and (Index < Count);
  if not Found then
  begin
    ACall.ResultDoc := JsonObjectOf(['found', False, 'count', Count]);
    Exit;
  end;

  Errors.SelectedIndex := Index;
  Shell.GoToDiagnostic(Index);
  var Diagnostic := Shell.MessageArea.ErrorRows[Index];
  ACall.ResultDoc := JsonObjectOf(['found', True, 'count', Count, 'index', Index, 'file', Diagnostic.FileName,
    'line', Diagnostic.Line, 'column', Diagnostic.Column, 'severity', Diagnostic.Severity, 'message',
    Diagnostic.Message]);
end;

procedure TIdeModuleApi.GoToChange(ACall: TCommandCall; AForward: Boolean);
begin
  var Editor := EditorAt(ACall);
  var Lines := Editor.Lines;
  var Step := if AForward then 1 else -1;
  var Line := Editor.TextPosition.Line;

  { out of the block the caret is in, over the unchanged lines, then (going back) to the block's first line }
  while (Line >= 0) and (Line < Lines.Count) and (Lines.LineState[Line] <> lsNone) do
    Inc(Line, Step);

  while (Line >= 0) and (Line < Lines.Count) and (Lines.LineState[Line] = lsNone) do
    Inc(Line, Step);

  var Found := (Line >= 0) and (Line < Lines.Count);
  if Found and not AForward then
    while (Line > 0) and (Lines.LineState[Line - 1] <> lsNone) do
      Dec(Line);

  if Found then
  begin
    Editor.TextPosition := GetPosition(1, Line);
    EditorCaretMoved(Editor);
  end;

  var Doc := PositionDoc(PathOf(Editor), Editor.TextPosition);
  Doc.B['found'] := Found;
  ACall.ResultDoc := Doc;
end;

end.
