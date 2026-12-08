unit IdeXmlDoc;

{ XML documentation in the code editor (user 2026-12-07: generate and edit XML doc comments):
  - "///" typed alone on the line over a declaration: the comment's frame there - the summary, a parameter
    each, the result for a function - the caret in the summary;
  - Edit > XML Documentation Comment (Ctrl+Alt+D, the editor's menu): the same for the declaration at the caret
    (an existing comment gets the parameters it lacks; a method's body documents its declaration in the class).
  - in the comment: Tab / Shift+Tab go from field to field, Enter goes on with "///", "<" lists the tags (the one
    taken is finished: its closing tag) and name=" the parameters.
  The comment is written in the editor itself (no view of fields: user 2026-12-09 - two places to edit one comment).
  The comment's text is Insight.XmlDoc's: the tags' inner XML as written. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.WinForms,
  Vcl.TextEditor.CodeEditor,
  Vcl.TextEditor.Types,
  Insight.Outline,
  Insight.XmlDoc;
{$ENDREGION}

type
  TIdeXmlDoc = class
  private
    FOutline: TOutline;
    FOutlineText: string;
    function OutlineOf(AEditor: TCodeEditor): TOutline;
    function EditorLines(AEditor: TCodeEditor): TArray<string>;
  public
    ShellForm: TWinForm;
    constructor Create(AShell: TWinForm);
    destructor Destroy; override;
    { the declaration line ALine (from 0) belongs to: the one on it, the one under its /// lines or attributes, or
      the routine whose body it is in - a method's body gives the method's declaration in its class; nil none }
    function DeclarationAt(AOutline: TOutline; ALine: Integer): TOutlineNode;
    { a declaration's parameter names and whether it has a result }
    procedure DeclarationParts(ANode: TOutlineNode; out ANames: TArray<string>; out AHasResult: Boolean);
    { "///" alone on the caret's line over a declaration with no comment: the frame there; True when it did }
    function ExpandTripleSlash(AEditor: TCodeEditor): Boolean;
    { the comment over the declaration at the caret made (or given the parameters it lacks), the caret in its
      summary; False when the caret is at no declaration }
    function DocumentAtCaret(AEditor: TCodeEditor): Boolean;
    { a key on a /// line: Tab / Shift+Tab to the next / previous field (a tag's text, before its closing tag),
      Enter a new /// line with the same blanks after the slashes; True when it took the key }
    function DocKey(AEditor: TCodeEditor; AKey: Word; AShift: TShiftState): Boolean;
    { the completion in a /// comment: after "<" or "</" the tags, after name=" the parameters of the declaration
      under it; AFound: the caret is at such a place (the list is these alone) }
    function DocCompletions(AEditor: TCodeEditor; out AFound: Boolean): TArray<string>;
    { a tag taken from DocCompletions finished - its attribute or closing tag, the caret where the text goes - and a
      parameter's name closed with its quote; True when the caret was at such a place }
    function DocCompletionTaken(AEditor: TCodeEditor; const AKeyword: string): Boolean;
    { the comment over ANode written as ADoc (its lines replaced, or new ones over it), undoable }
    procedure WriteDoc(AEditor: TCodeEditor; ANode: TOutlineNode; const ADoc: TXmlDoc);
    { the comment over ANode (an empty one when it has none) }
    function ReadDoc(AEditor: TCodeEditor; ANode: TOutlineNode): TXmlDoc;
  end;

{ AText's line, the indentation it begins with }
function IndentOf(const ALine: string): string;

implementation

{$REGION 'uses'}
uses
  System.UITypes,
  Vcl.TextEditor.Utils,
  System.Lang,
  IdeShell,
  IdeStrings;
{$ENDREGION}

const
  DocKinds = [okClass, okRecord, okInterface, okEnum, okTypeAlias, okRoutineType, okField, okMethod, okProperty,
    okEnumValue, okRoutine, okVar, okConst, okResourceString];

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeXmlDocShell = class helper for TIdeXmlDoc
    function Shell: TIdeShell; inline;
  end;

function TIdeXmlDocShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

function IndentOf(const ALine: string): string;
begin
  Result := Copy(ALine, 1, Length(ALine) - Length(TrimLeft(ALine)));
end;

{ the caret at APosition with nothing selected: TextBetween leaves the text it put selected - the next key typed
  would replace all of it }
procedure PlaceCaret(AEditor: TCodeEditor; const APosition: TTextEditorTextPosition);
begin
  AEditor.SetTextPositionAndSelection(APosition, APosition, APosition);
end;

{ a line of a /// comment (not "////") }
function IsDocCommentLine(const ALine: string): Boolean;
begin
  var Code := TrimLeft(ALine);
  Result := Code.StartsWith('///') and not Code.StartsWith('////');
end;

const
  DocTagNames: array[0..17] of string = ('summary', 'param', 'typeparam', 'returns', 'remarks', 'value', 'exception',
    'example', 'see', 'seealso', 'paramref', 'typeparamref', 'c', 'code', 'para', 'list', 'item', 'inheritdoc');

{ the caret's line before the caret, after its slashes: False when it is no /// line or the caret is not after them }
function DocTextBeforeCaret(AEditor: TCodeEditor; out ABefore: string): Boolean;
begin
  ABefore := '';
  var Caret := AEditor.TextPosition;
  Result := (Caret.Line >= 0) and (Caret.Line < AEditor.Lines.Count) and IsDocCommentLine(AEditor.Lines[Caret.Line]);
  if not Result then
  begin
    Exit;
  end;

  var LineText := AEditor.Lines[Caret.Line];
  var Slashes := Length(LineText) - Length(TrimLeft(LineText)) + 3;
  Result := Caret.Char > Slashes;
  if Result then
  begin
    ABefore := Copy(LineText, Slashes + 1, Caret.Char - Slashes - 1);
  end;
end;

{ AText without the word it ends with (the one being typed) }
function WithoutLastWord(const AText: string): string;
begin
  var At := Length(AText);
  while (At > 0) and CharInSet(AText[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
  begin
    Dec(At);
  end;

  Result := Copy(AText, 1, At);
end;

{ APosition before ABefore in the text }
function IsBefore(const APosition, ABefore: TTextEditorTextPosition): Boolean;
begin
  Result := (APosition.Line < ABefore.Line) or (APosition.Line = ABefore.Line) and (APosition.Char < ABefore.Char);
end;

{ the fields of the /// lines AFirst..ALast (from 0): where each tag's text ends - before its closing tag, or at the end
  of the line over a closing tag alone on its line }
function FieldStops(AEditor: TCodeEditor; AFirst, ALast: Integer): TArray<TTextEditorTextPosition>;
const
  FieldTags: array[0..6] of string = ('summary', 'param', 'typeparam', 'returns', 'value', 'remarks', 'exception');
begin
  Result := nil;
  for var Line := AFirst to ALast do
  begin
    var Text := AEditor.Lines[Line];
    var At := Text.IndexOf('</');
    while At >= 0 do
    begin
      var Close := Text.IndexOf('>', At);
      var TagName := if Close > At then Text.Substring(At + 2, Close - At - 2).Trim else '';
      var IsField := False;
      for var FieldTag in FieldTags do
      begin
        if SameText(TagName, FieldTag) then
        begin
          IsField := True;
        end;
      end;

      if IsField then
      begin
        if Text.Substring(0, At).Trim = '///' then
        begin
          if Line > AFirst then
          begin
            Result := Result + [GetPosition(Length(AEditor.Lines[Line - 1]) + 1, Line - 1)];
          end;
        end
        else
        begin
          Result := Result + [GetPosition(At + 1, Line)];
        end;
      end;

      At := Text.IndexOf('</', At + 2);
    end;
  end;
end;

{$REGION 'TIdeXmlDoc'}
constructor TIdeXmlDoc.Create(AShell: TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

destructor TIdeXmlDoc.Destroy;
begin
  FOutline.Free;
  inherited Destroy;
end;

function TIdeXmlDoc.EditorLines(AEditor: TCodeEditor): TArray<string>;
begin
  Result := AEditor.Text.Replace(#13#10, #10).Split([#10]);
end;

function TIdeXmlDoc.OutlineOf(AEditor: TCodeEditor): TOutline;
begin
  { parsed again only when the text changed }
  var Text := AEditor.Text;
  if (FOutline = nil) or (Text <> FOutlineText) then
  begin
    FOutline.Free;
    FOutline := ParseOutline(Text);
    FOutlineText := Text;
  end;

  Result := FOutline;
end;

function TIdeXmlDoc.DeclarationAt(AOutline: TOutline; ALine: Integer): TOutlineNode;
var
  OnLine: TOutlineNode;
  Body: TOutlineNode;
  Target: Integer;

  procedure Visit(ANode: TOutlineNode);
  begin
    for var Index := 0 to ANode.Count - 1 do
    begin
      var Child := ANode[Index];
      if Child.Kind in DocKinds then
      begin
        { the deepest on the line: a member over its class }
        if Child.Line = Target then
        begin
          OnLine := Child;
        end;

        if (Child.Kind = okRoutine) and Child.InImplementation and (Child.Line <= Target) and (Target <= Child.EndLine) then
        begin
          Body := Child;
        end;
      end;

      Visit(Child);
    end;
  end;

  function Find(ALine1: Integer): TOutlineNode;
  begin
    OnLine := nil;
    Body := nil;
    Target := ALine1;
    Visit(AOutline.Root);
    Result := OnLine;
  end;

begin
  Result := nil;
  if AOutline = nil then
  begin
    Exit;
  end;

  Result := Find(ALine + 1);

  { on its /// lines or attributes: the declaration under them }
  if Result = nil then
  begin
    var Lines := FOutlineText.Replace(#13#10, #10).Split([#10]);
    if AOutline <> FOutline then
    begin
      Lines := nil;
    end;

    var Below := ALine;
    while (Below < Length(Lines)) and (TrimLeft(Lines[Below]).StartsWith('///') or
      (Trim(Lines[Below]).StartsWith('[') and Trim(Lines[Below]).EndsWith(']'))) do
    begin
      Inc(Below);
    end;

    if Below > ALine then
    begin
      Result := Find(Below + 1);
    end;
  end;

  { in a routine's body }
  if Result = nil then
  begin
    Find(ALine + 1);
    Result := Body;
  end;

  { a method's body (TClass.Method): its declaration in the class; a routine of the interface: its declaration there }
  if Assigned(Result) and (Result.Kind = okRoutine) and Result.InImplementation then
  begin
    var Dot := Result.Name.LastIndexOf('.');
    if Dot > 0 then
    begin
      var TypeName := Result.Name.Substring(0, Dot);
      var MethodName := Result.Name.Substring(Dot + 1);
      if TypeName.Contains('.') then
      begin
        TypeName := TypeName.Substring(TypeName.LastIndexOf('.') + 1);
      end;

      if TypeName.Contains('<') then
      begin
        TypeName := TypeName.Substring(0, TypeName.IndexOf('<'));
      end;

      var TypeNode := AOutline.FindType(TypeName);
      if Assigned(TypeNode) then
      begin
        var Declared: TOutlineNode := nil;
        for var Index := 0 to TypeNode.Count - 1 do
        begin
          var Member := TypeNode[Index];
          if (Member.Kind = okMethod) and SameText(Member.Name, MethodName) then
          begin
            { overloads: the one with the same parameters }
            if (Declared = nil) or SameText(Member.Detail.Replace(' ', ''), Result.Detail.Replace(' ', '')) then
            begin
              Declared := Member;
            end;
          end;
        end;

        if Assigned(Declared) then
        begin
          Result := Declared;
        end;
      end;
    end
    else
    begin
      for var Index := 0 to AOutline.Root.Count - 1 do
      begin
        var Node := AOutline.Root[Index];
        if (Node.Kind = okRoutine) and not Node.InImplementation and SameText(Node.Name, Result.Name) then
        begin
          Result := Node;
          Break;
        end;
      end;
    end;
  end;
end;

procedure TIdeXmlDoc.DeclarationParts(ANode: TOutlineNode; out ANames: TArray<string>; out AHasResult: Boolean);
begin
  ANames := nil;
  AHasResult := False;
  if not (ANode.Kind in [okMethod, okRoutine, okRoutineType]) then
  begin
    Exit;
  end;

  var Signature := Trim(ANode.Detail);
  { a routine type: "reference to function(...): T", "procedure(...) of object" }
  if LowerCase(Signature).StartsWith('reference to ') then
  begin
    Signature := Trim(Copy(Signature, Length('reference to ') + 1, MaxInt));
  end;

  for var Word in ['procedure', 'function'] do
  begin
    if LowerCase(Signature).StartsWith(Word) then
    begin
      Signature := Trim(Copy(Signature, Length(Word) + 1, MaxInt));
    end;
  end;

  SignatureParts(Signature, ANames, AHasResult);
end;

function TIdeXmlDoc.ReadDoc(AEditor: TCodeEditor; ANode: TOutlineNode): TXmlDoc;
begin
  Result := Default(TXmlDoc);
  var Lines := EditorLines(AEditor);
  var First, Count: Integer;
  if FindXmlDocBlock(Lines, ANode.Line - 1, First, Count) then
  begin
    Result := ParseXmlDoc(Copy(Lines, First, Count));
  end;
end;

procedure TIdeXmlDoc.WriteDoc(AEditor: TCodeEditor; ANode: TOutlineNode; const ADoc: TXmlDoc);
begin
  var Lines := EditorLines(AEditor);
  var DeclLine := ANode.Line - 1;
  if (DeclLine < 0) or (DeclLine >= Length(Lines)) then
  begin
    Exit;
  end;

  var Names: TArray<string>;
  var HasResult: Boolean;
  DeclarationParts(ANode, Names, HasResult);
  var NewLines := FormatXmlDoc(ADoc, IndentOf(Lines[DeclLine]), HasResult);

  var First, Count: Integer;
  var Existing := FindXmlDocBlock(Lines, DeclLine, First, Count);
  if Existing and (string.Join(#10, Copy(Lines, First, Count)) = string.Join(#10, NewLines)) then
  begin
    Exit;
  end;

  { the caret where it was (below the comment: as many lines further as the comment grew) }
  var Caret := AEditor.TextPosition;
  var Grown := Length(NewLines) - Count;
  if Existing then
  begin
    var Last := First + Count - 1;
    AEditor.TextPosition := GetPosition(1, First);
    AEditor.TextBetween[GetPosition(1, First), GetPosition(Length(Lines[Last]) + 1, Last)] :=
      string.Join(sLineBreak, NewLines);
  end
  else
  begin
    InsertLines(AEditor, First, NewLines);
  end;

  if Caret.Line >= First + Count then
  begin
    Caret.Line := Caret.Line + Grown;
  end;

  PlaceCaret(AEditor, Caret);
  AEditor.Modified := True;
  Shell.EditorChanged(AEditor);
end;

function TIdeXmlDoc.ExpandTripleSlash(AEditor: TCodeEditor): Boolean;
begin
  Result := False;
  var Caret := AEditor.TextPosition;
  var Lines := EditorLines(AEditor);
  if (Caret.Line < 0) or (Caret.Line + 1 >= Length(Lines)) then
  begin
    Exit;
  end;

  var Line := Lines[Caret.Line];
  if (Trim(Line) <> '///') or (Caret.Char <= Length(TrimRight(Line))) then
  begin
    Exit;
  end;

  { a comment already: /// over or under this line }
  if ((Caret.Line > 0) and TrimLeft(Lines[Caret.Line - 1]).StartsWith('///')) or
    TrimLeft(Lines[Caret.Line + 1]).StartsWith('///') then
  begin
    Exit;
  end;

  { the declaration under it (attributes between passed over) }
  var Below := Caret.Line + 1;
  while (Below < Length(Lines)) and Trim(Lines[Below]).StartsWith('[') and Trim(Lines[Below]).EndsWith(']') do
  begin
    Inc(Below);
  end;

  var Outline := OutlineOf(AEditor);
  var Node := DeclarationAt(Outline, Below);
  if (Node = nil) or (Node.Line <> Below + 1) then
  begin
    Exit;
  end;

  var Names: TArray<string>;
  var HasResult: Boolean;
  DeclarationParts(Node, Names, HasResult);
  var Doc := FitXmlDoc(Default(TXmlDoc), Names);
  var NewLines := FormatXmlDoc(Doc, IndentOf(Lines[Below]), HasResult);

  { the /// line becomes the frame: one change (one undo) }
  AEditor.TextPosition := GetPosition(1, Caret.Line);
  AEditor.TextBetween[GetPosition(1, Caret.Line), GetPosition(Length(Line) + 1, Caret.Line)] :=
    string.Join(sLineBreak, NewLines);
  { the caret at the summary's text: the frame's second line }
  PlaceCaret(AEditor, GetPosition(Length(NewLines[1]) + 1, Caret.Line + 1));

  Result := True;
end;

function TIdeXmlDoc.DocumentAtCaret(AEditor: TCodeEditor): Boolean;
begin
  Result := False;
  if AEditor = nil then
  begin
    Exit;
  end;

  var Node := DeclarationAt(OutlineOf(AEditor), AEditor.TextPosition.Line);
  if Node = nil then
  begin
    Exit;
  end;

  var Names: TArray<string>;
  var HasResult: Boolean;
  DeclarationParts(Node, Names, HasResult);
  var Doc := FitXmlDoc(ReadDoc(AEditor, Node), Names);
  { the declaration's line after the comment is written: Node is the outline's, which the next OutlineOf frees
    (the text changed) - read before, never after (user 2026-12-07: edit.xmlDoc, Access violation) }
  var Before := Length(EditorLines(AEditor));
  var DeclLine := Node.Line;
  WriteDoc(AEditor, Node, Doc);
  Node := nil;

  { the caret in the summary: the comment's second line, after its text }
  var Lines := EditorLines(AEditor);
  DeclLine := DeclLine + Length(Lines) - Before;

  var First, Count: Integer;
  if FindXmlDocBlock(Lines, DeclLine - 1, First, Count) and (Count > 1) then
  begin
    var SummaryLine := First + 1;
    var Last := SummaryLine;
    while (Last + 1 < First + Count) and not Lines[Last + 1].Contains('</summary>') do
    begin
      Inc(Last);
    end;

    PlaceCaret(AEditor, GetPosition(Length(Lines[Last]) + 1, Last));
  end;

  Result := True;
end;

function TIdeXmlDoc.DocCompletions(AEditor: TCodeEditor; out AFound: Boolean): TArray<string>;
begin
  Result := nil;
  AFound := False;
  var Before: string;
  if (AEditor = nil) or not DocTextBeforeCaret(AEditor, Before) then
  begin
    Exit;
  end;

  var Lead := WithoutLastWord(Before);
  if Lead.EndsWith('<') or Lead.EndsWith('</') then
  begin
    AFound := True;
    for var TagName in DocTagNames do
    begin
      Result := Result + [TagName];
    end;

    Exit;
  end;

  if Lead.EndsWith('name="') then
  begin
    AFound := True;
    var Below := AEditor.TextPosition.Line;
    while (Below < AEditor.Lines.Count) and IsDocCommentLine(AEditor.Lines[Below]) do
    begin
      Inc(Below);
    end;

    var Node := DeclarationAt(OutlineOf(AEditor), Below);
    if Assigned(Node) then
    begin
      var HasResult: Boolean;
      DeclarationParts(Node, Result, HasResult);
    end;
  end;
end;

function TIdeXmlDoc.DocCompletionTaken(AEditor: TCodeEditor; const AKeyword: string): Boolean;
begin
  var Before: string;
  Result := (AEditor <> nil) and DocTextBeforeCaret(AEditor, Before) and Before.EndsWith(AKeyword);
  if not Result then
  begin
    Exit;
  end;

  var Lead := Copy(Before, 1, Length(Before) - Length(AKeyword));
  var Caret := AEditor.TextPosition;
  var After := Copy(AEditor.Lines[Caret.Line], Caret.Char, MaxInt);

  { what goes after the word and where the caret goes in it (from 0) }
  var Tail := '';
  var CaretIn := 0;
  if Lead.EndsWith('name="') then
  begin
    { a parameter's name: after its closing quote }
    if After.StartsWith('"') then
    begin
      PlaceCaret(AEditor, GetPosition(Caret.Char + 1, Caret.Line));
      Exit;
    end;

    Tail := '"';
    CaretIn := 1;
  end
  else if Lead.EndsWith('</') then
  begin
    if After.StartsWith('>') then
    begin
      Exit;
    end;

    Tail := '>';
    CaretIn := 1;
  end
  else if Lead.EndsWith('<') then
  begin
    var Lower := LowerCase(AKeyword);
    if (Lower = 'see') or (Lower = 'seealso') then
      Tail := ' cref=""/>'
    else if (Lower = 'paramref') or (Lower = 'typeparamref') then
      Tail := ' name=""/>'
    else if (Lower = 'param') or (Lower = 'typeparam') then
      Tail := ' name=""></' + AKeyword + '>'
    else if Lower = 'exception' then
      Tail := ' cref=""></' + AKeyword + '>'
    else if Lower = 'inheritdoc' then
      Tail := '/>'
    else
      Tail := '></' + AKeyword + '>';

    { in the attribute's quotes, or the tag's text }
    CaretIn := if Tail.Contains('""') then Tail.IndexOf('""') + 1 else if Tail = '/>' then 2 else 1;
  end
  else
  begin
    Result := False;
    Exit;
  end;

  PlaceCaret(AEditor, Caret);
  AEditor.SelectedText := Tail;
  PlaceCaret(AEditor, GetPosition(Caret.Char + CaretIn, Caret.Line));
end;

function TIdeXmlDoc.DocKey(AEditor: TCodeEditor; AKey: Word; AShift: TShiftState): Boolean;
begin
  Result := False;
  if (AEditor = nil) or AEditor.ReadOnly or AEditor.CompletionProposal.Visible or AEditor.SelectionAvailable then
  begin
    Exit;
  end;

  var Caret := AEditor.TextPosition;
  if (Caret.Line < 0) or (Caret.Line >= AEditor.Lines.Count) or not IsDocCommentLine(AEditor.Lines[Caret.Line]) then
  begin
    Exit;
  end;

  var LineText := AEditor.Lines[Caret.Line];
  { the column (from 1) of the third slash }
  var Slashes := Length(LineText) - Length(TrimLeft(LineText)) + 3;

  if (AKey = vkReturn) and (AShift = []) then
  begin
    { in the indentation or the slashes: the editor's own Enter }
    if Caret.Char <= Slashes then
    begin
      Exit;
    end;

    var Blanks := 0;
    while (Slashes + Blanks < Length(LineText)) and (LineText[Slashes + Blanks + 1] = ' ') do
    begin
      Inc(Blanks);
    end;

    if Blanks = 0 then
    begin
      Blanks := 1;
    end;

    { the caret after the new line's blanks, nothing selected (SelectedText leaves what it put selected) }
    AEditor.SelectedText := sLineBreak + Copy(LineText, 1, Slashes) + StringOfChar(' ', Blanks);
    PlaceCaret(AEditor, GetPosition(Slashes + Blanks + 1, Caret.Line + 1));
    Result := True;
    Exit;
  end;

  if (AKey <> vkTab) or not ((AShift = []) or (AShift = [ssShift])) then
  begin
    Exit;
  end;

  var First := Caret.Line;
  while (First > 0) and IsDocCommentLine(AEditor.Lines[First - 1]) do
  begin
    Dec(First);
  end;

  var Last := Caret.Line;
  while (Last + 1 < AEditor.Lines.Count) and IsDocCommentLine(AEditor.Lines[Last + 1]) do
  begin
    Inc(Last);
  end;

  var Stops := FieldStops(AEditor, First, Last);
  if Stops = nil then
  begin
    Exit;
  end;

  { the next field after the caret (the first one after the last), or the one before it (the last before the first) }
  var Target := if AShift = [] then Stops[0] else Stops[High(Stops)];
  if AShift = [] then
  begin
    for var Index := High(Stops) downto 0 do
    begin
      if IsBefore(Caret, Stops[Index]) then
      begin
        Target := Stops[Index];
      end;
    end;
  end
  else
  begin
    for var Index := 0 to High(Stops) do
    begin
      if IsBefore(Stops[Index], Caret) then
      begin
        Target := Stops[Index];
      end;
    end;
  end;

  PlaceCaret(AEditor, Target);
  Result := True;
end;

{$ENDREGION}

end.
