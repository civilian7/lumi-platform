unit Insight.Diagram;

{ The project as diagrams, in Mermaid's words (View > Model View draws them with the Mermaid engine,
  lumimermaid.dll): its classes, records and interfaces with their members and who inherits from whom
  (classDiagram), and its units with the ones each uses (flowchart). Text first - the IDE draws it, a
  test or a tool reads it. }

interface

uses
  SysUtils, Classes, Insight.Outline;

const
  { a type's members shown at most (a long class is cut, "..." the last line) }
  DiagramMembers = 12;

{ the classes, records and interfaces of these outlines; an ancestor that is not among them is shown too,
  without members (TForm <|-- TMainForm). AMemberLimit: a type's members shown at most (-1 all of them, 0 none: the
  types and their lines only - the model view's Expand All and Collapse All) }
function ClassDiagramSource(const AOutlines: TArray<TOutline>; AMemberLimit: Integer = DiagramMembers): string;
{ the units (their names) and what each uses among them: AUses[i] the names unit i uses }
function UnitGraphSource(const AUnits: TArray<string>; const AUses: TArray<TArray<string>>): string;

implementation

{ a name Mermaid takes: letters, digits, _ (a generic's <T> as ~T~, Mermaid's own way) }
function DiagramName(const AName: string): string;
begin
  Result := '';
  for var Ch in AName do
    if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
      Result := Result + Ch
    else if (Ch = '<') or (Ch = '>') then
      Result := Result + '~'
    else if (Ch = '.') or (Ch = ',') then
      Result := Result + '_';
  if Result = '' then
    Result := '_';
end;

{ text inside a member line: no braces, no quotes (they end the class body) }
function DiagramText(const AText: string): string;
begin
  Result := AText.Replace('{', '(').Replace('}', ')').Replace('"', '''').Replace('<', '~').Replace('>', '~');
end;

function VisibilityMark(AVisibility: TVisibility): string;
begin
  Result := case AVisibility of
    vPrivate, vStrictPrivate: '-';
    vProtected, vStrictProtected: '#';
    vPublic, vPublished: '+'
  else '';
end;

{ a type's ancestors from its head: class(TBase, IOne) -> TBase, IOne }
function Ancestors(const ADetail: string): TArray<string>;
begin
  Result := nil;
  var Open := Pos('(', ADetail);
  var Close := Pos(')', ADetail);
  if (Open = 0) or (Close < Open) then
    Exit;
  for var Part in Copy(ADetail, Open + 1, Close - Open - 1).Split([',']) do
    if Trim(Part) <> '' then
      Result := Result + [Trim(Part)];
end;

function ClassDiagramSource(const AOutlines: TArray<TOutline>; AMemberLimit: Integer): string;
begin
  var Lines := TStringList.Create;
  var Known := TStringList.Create;
  try
    Known.CaseSensitive := False;
    Lines.Add('classDiagram');
    var Types: TArray<TOutlineNode> := nil;
    for var Outline in AOutlines do
      for var Node in Outline.Types do
        if (Node.Kind in [okClass, okRecord, okInterface]) and (Known.IndexOf(Node.Name) < 0) then
        begin
          Types := Types + [Node];
          Known.Add(Node.Name);
        end;
    for var Node in Types do
    begin
      var Name := DiagramName(Node.Name);
      Lines.Add('  class ' + Name + ' {');
      if Node.Kind = okInterface then
        Lines.Add('    <<interface>>')
      else if Node.Kind = okRecord then
        Lines.Add('    <<record>>');
      var Shown := 0;
      for var Index := 0 to Node.Count - 1 do
      begin
        var Member := Node[Index];
        if not (Member.Kind in [okField, okMethod, okProperty]) then
          Continue;
        if Shown = AMemberLimit then
        begin
          if AMemberLimit > 0 then
            Lines.Add('    ...');
          Break;
        end;
        var Text := VisibilityMark(Member.Visibility) + DiagramText(Member.Name);
        if Member.Kind = okMethod then
        begin
          { Name(A: Integer): Boolean -> Name(A: Integer) Boolean }
          var Detail := DiagramText(Member.Detail);
          var Close := Detail.LastIndexOf(')');
          if Detail.StartsWith('(') and (Close > 0) then
            Text := Text + Copy(Detail, 1, Close + 1) + StringReplace(Copy(Detail, Close + 2, MaxInt), ':', ' ', [])
          else
            Text := Text + '()' + StringReplace(Detail, ':', ' ', []);
        end
        else if Member.Detail <> '' then
          Text := Text + ' : ' + DiagramText(Member.Detail);
        Lines.Add('    ' + TrimRight(Text));
        Inc(Shown);
      end;
      { nothing in it (no members shown, no stereotype): the class alone, no empty braces }
      if Lines[Lines.Count - 1] = '  class ' + Name + ' {' then
        Lines[Lines.Count - 1] := '  class ' + Name
      else
        Lines.Add('  }');
    end;
    { who inherits from whom (an interface it implements: a dotted line) }
    for var Node in Types do
    begin
      var First := True;
      for var Ancestor in Ancestors(Node.Detail) do
      begin
        var IsInterface := not First or ((Length(Ancestor) > 1) and (Ancestor[1] = 'I') and CharInSet(Ancestor[2], ['A'..'Z']));
        Lines.Add('  ' + DiagramName(Ancestor) + (if IsInterface then ' <|.. ' else ' <|-- ') + DiagramName(Node.Name));
        First := False;
      end;
    end;
    Result := Lines.Text;
  finally
    Known.Free;
    Lines.Free;
  end;
end;

function UnitGraphSource(const AUnits: TArray<string>; const AUses: TArray<TArray<string>>): string;
begin
  var Lines := TStringList.Create;
  try
    Lines.Add('flowchart LR');
    for var Index := 0 to High(AUnits) do
    begin
      Lines.Add(Format('  %s["%s"]', [DiagramName(AUnits[Index]), AUnits[Index]]));
      if Index <= High(AUses) then
        for var Used in AUses[Index] do
          Lines.Add('  ' + DiagramName(AUnits[Index]) + ' --> ' + DiagramName(Used));
    end;
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

end.
