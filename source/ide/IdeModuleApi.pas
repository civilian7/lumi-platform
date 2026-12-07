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
  System.SysUtils, System.Classes, Vcl.WinForms, Vcl.TextEditor.CodeEditor;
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
  end;

implementation

{$REGION 'uses'}
uses
  System.Math, Vcl.WinControls, Vcl.Commands, Vcl.Events, System.JsonDataObjects, Vcl.TextEditor.Types, Vcl.TextEditor.Utils, Vcl.PageControl,
  IdeTypes, IdeShell;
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
end;

end.
