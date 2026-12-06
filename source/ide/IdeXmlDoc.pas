unit IdeXmlDoc;

{ XML documentation in the code editor (user 2026-12-07: generate and edit XML doc comments):
  - "///" typed alone on the line over a declaration: the comment's frame there - the summary, a parameter
    each, the result for a function - the caret in the summary;
  - Edit > XML Documentation (Ctrl+Alt+D): the same for the declaration at the caret (an existing comment gets
    the parameters it lacks), then its view;
  - the XML Documentation view: the parts of the comment over the declaration at the caret as fields - what is
    typed there is written back to the /// lines (a method's body edits its declaration's comment).
  The comment's text is Insight.XmlDoc's: the tags' inner XML as written. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  Vcl.WinForms,
  Vcl.WinControls,
  Vcl.Base.Controls,
  Vcl.Panel,
  Vcl.Labels,
  Vcl.Memo,
  Vcl.Edit,
  Vcl.Timers,
  Vcl.TextEditor.CodeEditor,
  Vcl.TextEditor.Types,
  Insight.Outline,
  Insight.XmlDoc;
{$ENDREGION}

type
  TIdeXmlDoc = class
  private
    FEditor: TCodeEditor;
    { the declaration shown: its line (from 1) and name; 0 none }
    FDeclLine: Integer;
    FDeclName: string;
    FDeclParams: TArray<string>;
    FDeclHasResult: Boolean;
    FLoading: Boolean;
    { laying the fields out (their bounds resize the scroll box: its OnResize must not lay them out again) and the
      width they were laid out for }
    FLayingOut: Boolean;
    FLaidOutWidth: Integer;
    FLaidOutCount: Integer;
    FApplying: Boolean;
    FDirty: Boolean;
    FOutline: TOutline;
    FOutlineText: string;
    FApplyTimer: TTimer;
    FFollowTimer: TTimer;
    FTitle: TLabel;
    FSummaryLabel: TLabel;
    FSummary: TMemo;
    FParamLabels: TArray<TLabel>;
    FParamEdits: TArray<TEdit>;
    FReturnsLabel: TLabel;
    FReturns: TEdit;
    FRemarksLabel: TLabel;
    FRemarks: TMemo;
    function OutlineOf(AEditor: TCodeEditor): TOutline;
    function EditorLines(AEditor: TCodeEditor): TArray<string>;
    procedure FieldChanged(ASender: TObject);
    procedure ApplyTick(ASender: TObject);
    procedure FollowTick(ASender: TObject);
    procedure ViewResized(ASender: TObject);
    procedure LayoutView;
    procedure PlaceFields;
    procedure ShowDeclaration(AEditor: TCodeEditor; ANode: TOutlineNode);
    procedure LoadFields;
    function FieldsDoc: TXmlDoc;
    function ViewHasFocus: Boolean;
    function ViewShown: Boolean;
  public
    ShellForm: TWinForm;
    { the view's content (the shell docks it as 'xmlDoc') }
    View: TPanel;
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
    { the comment over ANode written as ADoc (its lines replaced, or new ones over it), undoable }
    procedure WriteDoc(AEditor: TCodeEditor; ANode: TOutlineNode; const ADoc: TXmlDoc);
    { the comment over ANode (an empty one when it has none) }
    function ReadDoc(AEditor: TCodeEditor; ANode: TOutlineNode): TXmlDoc;
    { the editor's caret moved: the view follows it (after a pause) }
    procedure CaretMoved(AEditor: TCodeEditor);
    { the view shows the declaration at AEditor's caret now }
    procedure Refresh(AEditor: TCodeEditor);
    { the view's summary field has the keyboard }
    procedure FocusSummary;
    { a field of the view on the screen (pixels): 'summary', 'returns', 'remarks' or a parameter's name; an empty
      rectangle when it is not shown }
    function FieldScreenRect(const AField: string): TRect;
  end;

{ AText's line, the indentation it begins with }
function IndentOf(const ALine: string): string;

implementation

{$REGION 'uses'}
uses
  Vcl.TextEditor.Utils,
  Vcl.Lang,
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

{$REGION 'TIdeXmlDoc'}
constructor TIdeXmlDoc.Create(AShell: TWinForm);

  function NewLabel(const ACaption: string; ABold: Boolean = False): TLabel;
  begin
    Result := TLabel.Create(View);
    Result.Parent := View;
    Result.Caption := ACaption;
    if ABold then
    begin
      Result.Font.Style := [TFontStyle.fsBold];
    end;
  end;

  function NewMemo: TMemo;
  begin
    Result := TMemo.Create(View);
    Result.Parent := View;
    Result.WordWrap := True;
    Result.ScrollBars := TScrollStyle.ssVertical;
    Result.OnChange := FieldChanged;
  end;

begin
  inherited Create;
  ShellForm := AShell;

  View := TPanel.Create(AShell);
  View.OnResize := ViewResized;

  FTitle := NewLabel('', True);
  FSummaryLabel := NewLabel(SRes(@SXmlDocSummary));
  FSummary := NewMemo;
  FReturnsLabel := NewLabel(SRes(@SXmlDocReturns));
  FReturns := TEdit.Create(View);
  FReturns.Parent := View;
  FReturns.OnChange := FieldChanged;
  FRemarksLabel := NewLabel(SRes(@SXmlDocRemarks));
  FRemarks := NewMemo;

  { typing in a field is written back after a pause, as one change }
  FApplyTimer := TTimer.Create(AShell);
  FApplyTimer.Enabled := False;
  FApplyTimer.Interval := 400;
  FApplyTimer.OnTimer := ApplyTick;

  FFollowTimer := TTimer.Create(AShell);
  FFollowTimer.Enabled := False;
  FFollowTimer.Interval := 250;
  FFollowTimer.OnTimer := FollowTick;

  ShowDeclaration(nil, nil);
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
  FApplying := True;
  try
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
  finally
    FApplying := False;
  end;

  if FDeclLine = ANode.Line then
  begin
    FDeclLine := FDeclLine + Grown;
  end;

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
  FApplying := True;
  try
    AEditor.TextPosition := GetPosition(1, Caret.Line);
    AEditor.TextBetween[GetPosition(1, Caret.Line), GetPosition(Length(Line) + 1, Caret.Line)] :=
      string.Join(sLineBreak, NewLines);
    { the caret at the summary's text: the frame's second line }
    PlaceCaret(AEditor, GetPosition(Length(NewLines[1]) + 1, Caret.Line + 1));
  finally
    FApplying := False;
  end;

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

  Refresh(AEditor);
  Result := True;
end;

{ ---- the view ---- }

function TIdeXmlDoc.ViewShown: Boolean;
begin
  var Control: TControl := View;
  while Assigned(Control) do
  begin
    if not Control.Visible then
    begin
      Exit(False);
    end;

    Control := Control.Parent;
  end;

  Result := True;
end;

function TIdeXmlDoc.ViewHasFocus: Boolean;
begin
  Result := FSummary.Focused or FReturns.Focused or FRemarks.Focused;
  for var Edit in FParamEdits do
  begin
    Result := Result or Edit.Focused;
  end;
end;

procedure TIdeXmlDoc.FocusSummary;
begin
  if FSummary.Enabled and ViewShown then
  begin
    FSummary.SetFocus;
  end;
end;

function TIdeXmlDoc.FieldScreenRect(const AField: string): TRect;
begin
  Result := TRect.Empty;
  var Field: TControl := nil;
  if SameText(AField, 'summary') then
  begin
    Field := FSummary;
  end
  else if SameText(AField, 'returns') then
  begin
    Field := FReturns;
  end
  else if SameText(AField, 'remarks') then
  begin
    Field := FRemarks;
  end
  else
  begin
    for var Index := 0 to High(FParamEdits) do
    begin
      if SameText(FDeclParams[Index], AField) then
      begin
        Field := FParamEdits[Index];
      end;
    end;
  end;

  if (Field = nil) or not Field.Visible or not ViewShown then
  begin
    Exit;
  end;

  var Scale := Field.WindowControl.Scale;
  var TopLeft := Field.PixelsToScreen(Point(0, 0));
  Result := Rect(TopLeft.X, TopLeft.Y, TopLeft.X + Round(Field.Width * Scale), TopLeft.Y + Round(Field.Height * Scale));
end;

procedure TIdeXmlDoc.CaretMoved(AEditor: TCodeEditor);
begin
  if FApplying or not ViewShown then
  begin
    Exit;
  end;

  FFollowTimer.Enabled := False;
  FFollowTimer.Enabled := True;
end;

procedure TIdeXmlDoc.FollowTick(ASender: TObject);
begin
  FFollowTimer.Enabled := False;
  var Editor := Shell.ActiveEditor;
  if Assigned(Editor) then
  begin
    Refresh(Editor);
  end;
end;

procedure TIdeXmlDoc.Refresh(AEditor: TCodeEditor);
begin
  if FApplying then
  begin
    Exit;
  end;

  var Node: TOutlineNode := nil;
  if Assigned(AEditor) then
  begin
    Node := DeclarationAt(OutlineOf(AEditor), AEditor.TextPosition.Line);
  end;

  var Same := Assigned(Node) and (AEditor = FEditor) and (Node.Line = FDeclLine) and SameText(Node.Name, FDeclName);
  if Same and ViewHasFocus then
  begin
    Exit;
  end;

  { what was typed for the one shown goes in first }
  if FDirty and not Same then
  begin
    ApplyTick(nil);
    if Assigned(AEditor) then
    begin
      Node := DeclarationAt(OutlineOf(AEditor), AEditor.TextPosition.Line);
    end;
  end;

  ShowDeclaration(AEditor, Node);
end;

procedure TIdeXmlDoc.ShowDeclaration(AEditor: TCodeEditor; ANode: TOutlineNode);
begin
  var Names: TArray<string> := nil;
  var HasResult := False;
  if Assigned(ANode) then
  begin
    DeclarationParts(ANode, Names, HasResult);
  end;

  var SameShape := (Length(Names) = Length(FDeclParams)) and (HasResult = FDeclHasResult);
  for var Index := 0 to High(Names) do
  begin
    SameShape := SameShape and (Names[Index] = FDeclParams[Index]);
  end;

  FEditor := AEditor;
  FDeclLine := 0;
  FDeclName := '';
  if Assigned(ANode) then
  begin
    FDeclLine := ANode.Line;
    FDeclName := ANode.Name;
  end;

  FDeclParams := Names;
  FDeclHasResult := HasResult;

  { a field for each parameter: made again only when the parameters differ }
  if not SameShape or (Length(FParamEdits) <> Length(Names)) then
  begin
    for var Index := 0 to High(FParamEdits) do
    begin
      FParamLabels[Index].Free;
      FParamEdits[Index].Free;
    end;

    FParamLabels := nil;
    FParamEdits := nil;
    for var Name in Names do
    begin
      var Caption := TLabel.Create(View);
      Caption.Parent := View;
      Caption.Caption := Name;
      var Edit := TEdit.Create(View);
      Edit.Parent := View;
      Edit.OnChange := FieldChanged;
      FParamLabels := FParamLabels + [Caption];
      FParamEdits := FParamEdits + [Edit];
    end;
  end;

  if Assigned(ANode) then
  begin
    var Head := ANode.Name;
    if Assigned(ANode.Parent) and (ANode.Parent.Kind in [okClass, okRecord, okInterface]) then
    begin
      Head := ANode.Parent.Name + '.' + Head;
    end;

    FTitle.Caption := Head;
  end
  else
  begin
    FTitle.Caption := '';
  end;

  { the captions in the current language (it can change while the view lives) }
  FSummaryLabel.Caption := SRes(@SXmlDocSummary);
  FReturnsLabel.Caption := SRes(@SXmlDocReturns);
  FRemarksLabel.Caption := SRes(@SXmlDocRemarks);
  FReturnsLabel.Visible := HasResult;
  FReturns.Visible := HasResult;
  for var Control in [TControl(FSummary), TControl(FReturns), TControl(FRemarks)] do
  begin
    Control.Enabled := Assigned(ANode);
  end;

  LoadFields;
  LayoutView;
end;

procedure TIdeXmlDoc.LoadFields;

  procedure Put(AControl: TControl; const AText: string);
  begin
    var Text := AText.Replace(#10, sLineBreak);
    if AControl is TMemo then
    begin
      if TMemo(AControl).Text <> Text then
      begin
        TMemo(AControl).Text := Text;
      end;
    end
    else if TEdit(AControl).Text <> AText then
    begin
      TEdit(AControl).Text := AText;
    end;
  end;

begin
  FLoading := True;
  try
    var Doc := Default(TXmlDoc);
    if Assigned(FEditor) and (FDeclLine > 0) then
    begin
      var Node := DeclarationAt(OutlineOf(FEditor), FDeclLine - 1);
      if Assigned(Node) then
      begin
        Doc := ReadDoc(FEditor, Node);
      end;
    end;

    Put(FSummary, Doc.Summary);
    for var Index := 0 to High(FParamEdits) do
    begin
      Put(FParamEdits[Index], Doc.ParamText(FDeclParams[Index]).Replace(#10, ' '));
    end;

    Put(FReturns, Doc.Returns.Replace(#10, ' '));
    Put(FRemarks, Doc.Remarks);
    FDirty := False;
  finally
    FLoading := False;
  end;
end;

function TIdeXmlDoc.FieldsDoc: TXmlDoc;
begin
  { what the fields do not show (the other tags, parameters the declaration no longer has) as it was }
  Result := Default(TXmlDoc);
  if Assigned(FEditor) and (FDeclLine > 0) then
  begin
    var Node := DeclarationAt(OutlineOf(FEditor), FDeclLine - 1);
    if Assigned(Node) then
    begin
      Result := ReadDoc(FEditor, Node);
    end;
  end;

  Result := FitXmlDoc(Result, FDeclParams);
  Result.Summary := FSummary.Text.Replace(#13#10, #10);
  for var Index := 0 to High(FParamEdits) do
  begin
    Result.Params[Index].Text := FParamEdits[Index].Text;
  end;

  if FDeclHasResult then
  begin
    Result.Returns := FReturns.Text;
  end;

  Result.Remarks := FRemarks.Text.Replace(#13#10, #10);
end;

procedure TIdeXmlDoc.FieldChanged(ASender: TObject);
begin
  if FLoading then
  begin
    Exit;
  end;

  FDirty := True;
  FApplyTimer.Enabled := False;
  FApplyTimer.Enabled := True;
end;

procedure TIdeXmlDoc.ApplyTick(ASender: TObject);
begin
  FApplyTimer.Enabled := False;
  if not FDirty then
  begin
    Exit;
  end;

  FDirty := False;
  { the editor it was read from, still the one in front }
  if (FEditor = nil) or (FDeclLine = 0) or (Shell.ActiveEditor <> FEditor) then
  begin
    Exit;
  end;

  var Node := DeclarationAt(OutlineOf(FEditor), FDeclLine - 1);
  if (Node = nil) or not SameText(Node.Name, FDeclName) then
  begin
    Exit;
  end;

  WriteDoc(FEditor, Node, FieldsDoc);
end;

procedure TIdeXmlDoc.ViewResized(ASender: TObject);
begin
  { only a new width moves the fields }
  if (View.ClientWidth <> FLaidOutWidth) or (Length(FParamEdits) <> FLaidOutCount) then
    LayoutView;
end;

procedure TIdeXmlDoc.LayoutView;
begin
  if FLayingOut then
  begin
    Exit;
  end;

  FLayingOut := True;
  try
    PlaceFields;
  finally
    FLayingOut := False;
  end;

  FLaidOutWidth := View.ClientWidth;
  FLaidOutCount := Length(FParamEdits);
end;

procedure TIdeXmlDoc.PlaceFields;
begin
  var Margin := 6;
  var Width := View.ClientWidth - 2 * Margin;
  if Width < 40 then
  begin
    Width := 40;
  end;

  var Top := Margin;

  var Place := procedure(AControl: TControl; AHeight: Integer)
    begin
      if not AControl.Visible then
      begin
        Exit;
      end;

      AControl.SetBounds(Margin, Top, Width, AHeight);
      Top := Top + AHeight + 2;
    end;

  Place(FTitle, 20);
  Top := Top + 4;
  Place(FSummaryLabel, 18);
  Place(FSummary, 72);
  for var Index := 0 to High(FParamEdits) do
  begin
    Place(FParamLabels[Index], 18);
    Place(FParamEdits[Index], 24);
  end;

  Place(FReturnsLabel, 18);
  Place(FReturns, 24);
  Place(FRemarksLabel, 18);
  Place(FRemarks, 56);
end;
{$ENDREGION}

end.
