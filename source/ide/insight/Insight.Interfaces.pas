unit Insight.Interfaces;

{ Interfaces without writing each member twice: what a class lacks of the interfaces it names (or has with another
  signature), the code that fills it in, the accessor methods an interface's properties name, an interface drawn
  out of a class, and which methods implement which. Text in, text out (no editor): the IDE gives the types the
  other units declare through a TTypeFinder. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Insight.Outline;
{$ENDREGION}

type
  { a type by name - this unit's or another's the caller can see - and the lines of the unit it is in; nil when
    not found }
  TTypeFinder = reference to function(const AName: string; out ALines: TArray<string>): TOutlineNode;

  TInterfaceGapKind = (igMissing, igDifferent);

  TInterfaceGap = record
    Kind: TInterfaceGapKind;
    InterfaceName: string;
    { the interface's method; for igDifferent also the class's method of that name, whose parameters or result
      are not the interface's }
    Member, ClassMember: TOutlineNode;
  end;

  { a member of an interface (its own or an ancestor interface's) and its line, trimmed }
  TInterfaceMember = record
    InterfaceName: string;
    Node: TOutlineNode;
    Code: string;
  end;

{ the names in a type's parentheses: class(TBase, IOne, ITwo) -> TBase, IOne, ITwo (generic arguments dropped) }
function TypeBases(const ADetail: string): TArray<string>;
{ the methods and properties of an interface and of the interfaces it descends from (not IInterface's) }
function InterfaceMembers(AInterface: TOutlineNode; const ALines: TArray<string>; const AFind: TTypeFinder): TArray<TInterfaceMember>;
{ the interfaces a class names and those its ancestors name (each once, not IInterface) }
function ClassInterfaces(AClass: TOutlineNode; const AFind: TTypeFinder): TArray<string>;
{ what the class lacks of its interfaces' methods (its ancestors' methods count), and its methods whose
  signature is not the interface's }
function InterfaceGaps(AClass: TOutlineNode; const AFind: TTypeFinder): TArray<TInterfaceGap>;
{ a routine detail compared as the compiler matches it: the modifiers and types of the parameters and the
  result, without names, defaults and spacing - (const A, B: Integer = 1): string -> "const integer;const integer:string" }
function SignatureKey(const ADetail: string): string;
{ a parameter list without its default values (a body's heading) }
function WithoutDefaults(const ADetail: string): string;
{ 'function' when the detail has a result, else 'procedure' }
function RoutineWord(const ADetail: string): string;
{ a property line's read and write names ('' none), its index parameters ([Index: Integer] -> Index: Integer) and
  its type }
function PropertyParts(const ACode: string; out AReader, AWriter, AIndex, AType: string): Boolean;

{ Shift+Ctrl+C in an interface: the Get/Set methods its properties name and it does not declare, put before its
  first property; the new text, AAdded how many }
function CompleteInterfaceAccessors(const AText: string; AInterfaceLine: Integer; out AAdded: Integer): string;
{ Shift+Ctrl+C in a class: the methods of its interfaces it lacks (declared in its public part, empty bodies after
  its last body), the headings of the ones with another signature made the interface's (declaration and body);
  ACopyProperties: the interfaces' properties it lacks too. The new text, AAdded how many changes }
function ImplementInterfaces(const AText, AClassName: string; const AFind: TTypeFinder; ACopyProperties: Boolean;
  out AAdded: Integer): string;
{ Extract Interface: AInterfaceName with the class's public methods and properties named in AMembers (all of
  them when empty; not constructors, destructors, class methods, overrides), declared before the class with AGuid;
  the class then names it (class(TInterfacedObject, I..) when it came from TObject). The new text, '' when the
  class is not found }
function ExtractInterface(const AText, AClassName, AInterfaceName, AGuid: string; const AMembers: TArray<string>): string;
{ the public members Extract Interface takes by default }
function ExtractableMembers(AClass: TOutlineNode; const ALines: TArray<string>): TArray<string>;

implementation

const
  { the root interfaces: a class gets their methods from TInterfacedObject, not by declaring them }
  RootInterfaces: array[0..3] of string = ('IInterface', 'IUnknown', 'IDispatch', 'IInvokable');

function IsRootInterface(const AName: string): Boolean;
begin
  Result := False;
  for var Root in RootInterfaces do
    if SameText(Root, AName) then
      Exit(True);
end;

function WithoutGenericArguments(const AName: string): string;
begin
  Result := Trim(AName);
  var Open := Pos('<', Result);
  if Open > 0 then
    Result := Trim(Copy(Result, 1, Open - 1));
end;

function TypeBases(const ADetail: string): TArray<string>;
begin
  Result := nil;
  var Open := Pos('(', ADetail);
  if Open = 0 then
    Exit;

  var Depth := 0;
  var Current := '';
  for var Index := Open + 1 to Length(ADetail) do
  begin
    var Character := ADetail[Index];
    if (Character = ')') and (Depth = 0) then
      Break;
    if Character = '<' then
      Inc(Depth)
    else if Character = '>' then
      Dec(Depth);
    if (Character = ',') and (Depth = 0) then
    begin
      Result := Result + [WithoutGenericArguments(Current)];
      Current := '';
    end
    else
      Current := Current + Character;
  end;

  if Trim(Current) <> '' then
    Result := Result + [WithoutGenericArguments(Current)];
end;

function LineOf(const ALines: TArray<string>; ALine: Integer): string;
begin
  if (ALine >= 1) and (ALine <= Length(ALines)) then
    Result := ALines[ALine - 1]
  else
    Result := '';
end;

function InterfaceMembers(AInterface: TOutlineNode; const ALines: TArray<string>; const AFind: TTypeFinder): TArray<TInterfaceMember>;
var
  Seen: TStringList;

  procedure Collect(ANode: TOutlineNode; const ANodeLines: TArray<string>);
  begin
    if (ANode = nil) or (ANode.Kind <> okInterface) or (Seen.IndexOf(ANode.Name) >= 0) then
      Exit;
    Seen.Add(ANode.Name);

    for var Index := 0 to ANode.Count - 1 do
      if ANode[Index].Kind in [okMethod, okProperty] then
      begin
        var Member: TInterfaceMember;
        Member.InterfaceName := ANode.Name;
        Member.Node := ANode[Index];
        Member.Code := Trim(LineOf(ANodeLines, ANode[Index].Line));
        Result := Result + [Member];
      end;

    for var Base in TypeBases(ANode.Detail) do
    begin
      if IsRootInterface(Base) or not Assigned(AFind) then
        Continue;
      var BaseLines: TArray<string>;
      Collect(AFind(Base, BaseLines), BaseLines);
    end;
  end;

begin
  Result := nil;
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    Collect(AInterface, ALines);
  finally
    Seen.Free;
  end;
end;

function ClassInterfaces(AClass: TOutlineNode; const AFind: TTypeFinder): TArray<string>;
var
  Seen: TStringList;

  procedure AddInterface(const AName: string);
  begin
    if IsRootInterface(AName) or (Seen.IndexOf(AName) >= 0) then
      Exit;
    Seen.Add(AName);
    Result := Result + [AName];
  end;

begin
  Result := nil;
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    var Current := AClass;
    for var Depth := 1 to 32 do
    begin
      if Current = nil then
        Break;

      var Bases := TypeBases(Current.Detail);
      var NextName := '';
      for var Index := 0 to High(Bases) do
      begin
        var Lines: TArray<string>;
        var Found := if Assigned(AFind) then AFind(Bases[Index], Lines) else nil;
        if (Found <> nil) and (Found.Kind = okInterface) then
          AddInterface(Found.Name)
        else if (Found = nil) and (Index > 0) and (Length(Bases[Index]) > 1) and (UpCase(Bases[Index][1]) = 'I') then
          { not found (a unit the caller cannot see): an I-name after the first is an interface }
          AddInterface(Bases[Index])
        else if Index = 0 then
          NextName := Bases[Index];
      end;

      if (NextName = '') or not Assigned(AFind) then
        Break;
      var NextLines: TArray<string>;
      Current := AFind(NextName, NextLines);
      if (Current <> nil) and (Current.Kind <> okClass) then
        Current := nil;
    end;
  finally
    Seen.Free;
  end;
end;

{ ---- signatures ---- }

{ the parameter list's text between its parentheses and the result after them }
procedure SplitDetail(const ADetail: string; out AParameters, AResult: string);
begin
  AParameters := '';
  AResult := '';
  var Text := Trim(ADetail);
  if Text.StartsWith('(') then
  begin
    var Depth := 0;
    for var Index := 1 to Length(Text) do
    begin
      if Text[Index] = '(' then
        Inc(Depth)
      else if Text[Index] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          AParameters := Copy(Text, 2, Index - 2);
          Text := Trim(Copy(Text, Index + 1, MaxInt));
          Break;
        end;
      end;
    end;
  end;
  if Text.StartsWith(':') then
    AResult := Trim(Copy(Text, 2, MaxInt)).TrimRight([';', ' ']);
end;

{ the parts of a list separated by ASeparator outside parentheses, brackets and quotes }
function TopLevelParts(const AText: string; ASeparator: Char): TArray<string>;
begin
  Result := nil;
  var Depth := 0;
  var InQuote := False;
  var Current := '';
  for var Character in AText do
  begin
    if Character = '''' then
      InQuote := not InQuote
    else if not InQuote then
      if CharInSet(Character, ['(', '[', '<']) then
        Inc(Depth)
      else if CharInSet(Character, [')', ']', '>']) then
        Dec(Depth);

    if (Character = ASeparator) and (Depth = 0) and not InQuote then
    begin
      Result := Result + [Current];
      Current := '';
    end
    else
      Current := Current + Character;
  end;
  if Trim(Current) <> '' then
    Result := Result + [Current];
end;

function Compact(const AText: string): string;
begin
  Result := LowerCase(AText).Replace(' ', '').Replace(#9, '');
end;

function SignatureKey(const ADetail: string): string;
begin
  var Parameters, ResultType: string;
  SplitDetail(ADetail, Parameters, ResultType);

  var Keys: TArray<string> := nil;
  for var Group in TopLevelParts(Parameters, ';') do
  begin
    var Declaration := Trim(TopLevelParts(Group, '=')[0]);
    var Modifier := '';
    for var Word in ['constref', 'const', 'var', 'out'] do
      if LowerCase(Declaration).StartsWith(Word + ' ') then
      begin
        Modifier := Word;
        Declaration := Trim(Copy(Declaration, Length(Word) + 1, MaxInt));
        Break;
      end;

    var Colon := Pos(':', Declaration);
    var TypeName := if Colon > 0 then Compact(Copy(Declaration, Colon + 1, MaxInt)) else '';
    var Names := if Colon > 0 then Copy(Declaration, 1, Colon - 1) else Declaration;
    for var Name in Names.Split([',']) do
      if Trim(Name) <> '' then
        Keys := Keys + [Trim(Modifier + ' ' + TypeName)];
  end;

  Result := string.Join(';', Keys);
  if ResultType <> '' then
    Result := Result + ':' + Compact(ResultType);
end;

function WithoutDefaults(const ADetail: string): string;
begin
  var Parameters, ResultType: string;
  SplitDetail(ADetail, Parameters, ResultType);
  if Trim(Parameters) = '' then
    Result := ''
  else
  begin
    var Groups: TArray<string> := nil;
    for var Group in TopLevelParts(Parameters, ';') do
      Groups := Groups + [Trim(TopLevelParts(Group, '=')[0])];
    Result := '(' + string.Join('; ', Groups) + ')';
  end;
  if ResultType <> '' then
    Result := Result + ': ' + ResultType;
end;

function RoutineWord(const ADetail: string): string;
begin
  var Parameters, ResultType: string;
  SplitDetail(ADetail, Parameters, ResultType);
  Result := if ResultType <> '' then 'function' else 'procedure';
end;

function PropertyParts(const ACode: string; out AReader, AWriter, AIndex, AType: string): Boolean;
begin
  AReader := '';
  AWriter := '';
  AIndex := '';
  AType := '';
  var Code := Trim(ACode);
  Result := LowerCase(Code).StartsWith('property ');
  if not Result then
    Exit;

  var Open := Pos('[', Code);
  var Colon := Pos(':', Code);
  if (Open > 0) and ((Colon = 0) or (Open < Colon)) and (Pos(']', Code) > Open) then
    AIndex := Trim(Copy(Code, Open + 1, Pos(']', Code) - Open - 1));

  { the type: after the ':' that follows the name (and the index), up to read / write / ; }
  var TypeFrom := if AIndex <> '' then Pos(':', Code, Pos(']', Code)) else Colon;
  if TypeFrom > 0 then
  begin
    var Rest := Copy(Code, TypeFrom + 1, MaxInt);
    var Stop := Length(Rest) + 1;
    for var Word in [' read ', ' write ', ';', ' index ', ' default', ' stored '] do
    begin
      var At := Pos(Word, LowerCase(Rest));
      if (At > 0) and (At < Stop) then
        Stop := At;
    end;
    AType := Trim(Copy(Rest, 1, Stop - 1));
  end;

  var Words := Code.Replace(';', ' ').Split([' '], TStringSplitOptions.ExcludeEmpty);
  for var Index := 0 to High(Words) - 1 do
    if SameText(Words[Index], 'read') then
      AReader := Words[Index + 1]
    else if SameText(Words[Index], 'write') then
      AWriter := Words[Index + 1];
end;

{ ---- gaps ---- }

{ the class's methods and its ancestors' (the project's or the units the finder sees) }
function ClassChainMethods(AClass: TOutlineNode; const AFind: TTypeFinder): TArray<TOutlineNode>;
begin
  Result := nil;
  var Current := AClass;
  for var Depth := 1 to 32 do
  begin
    if (Current = nil) or (Current.Kind <> okClass) then
      Break;
    for var Index := 0 to Current.Count - 1 do
      if Current[Index].Kind = okMethod then
        Result := Result + [Current[Index]];

    var Bases := TypeBases(Current.Detail);
    if (Length(Bases) = 0) or not Assigned(AFind) then
      Break;
    var Lines: TArray<string>;
    Current := AFind(Bases[0], Lines);
  end;
end;

function InterfaceGaps(AClass: TOutlineNode; const AFind: TTypeFinder): TArray<TInterfaceGap>;
begin
  Result := nil;
  if (AClass = nil) or (AClass.Kind <> okClass) then
    Exit;

  var Methods := ClassChainMethods(AClass, AFind);
  for var InterfaceName in ClassInterfaces(AClass, AFind) do
  begin
    var Lines: TArray<string>;
    var Found := if Assigned(AFind) then AFind(InterfaceName, Lines) else nil;
    if Found = nil then
      Continue;

    for var Member in InterfaceMembers(Found, Lines, AFind) do
    begin
      if Member.Node.Kind <> okMethod then
        Continue;

      var Key := SignatureKey(Member.Node.Detail);
      var Matches := False;
      var OwnNamed: TOutlineNode := nil;
      for var Method in Methods do
        if SameText(Method.Name, Member.Node.Name) then
        begin
          if SignatureKey(Method.Detail) = Key then
            Matches := True
          else if (Method.Parent = AClass) and (OwnNamed = nil) then
            OwnNamed := Method;
        end;
      if Matches then
        Continue;

      var Gap: TInterfaceGap;
      Gap.InterfaceName := Member.InterfaceName;
      Gap.Member := Member.Node;
      Gap.ClassMember := OwnNamed;
      { one method of the name and the class's own: the interface changed it - else one more to declare
        (an overload, or the ancestor's is another) }
      var OwnCount := 0;
      for var Method in Methods do
        if SameText(Method.Name, Member.Node.Name) and (Method.Parent = AClass) then
          Inc(OwnCount);
      if Assigned(OwnNamed) and (OwnCount = 1) then
        Gap.Kind := igDifferent
      else
      begin
        Gap.Kind := igMissing;
        Gap.ClassMember := nil;
      end;
      Result := Result + [Gap];
    end;
  end;
end;

{ ---- text changes ---- }

function SplitLines(const AText: string): TArray<string>;
begin
  Result := AText.Replace(#13#10, #10).Split([#10]);
end;

function LineBreakOf(const AText: string): string;
begin
  Result := if AText.Contains(#13#10) then #13#10 else #10;
end;

function IndentOf(const ALine: string): string;
begin
  Result := Copy(ALine, 1, Length(ALine) - Length(TrimLeft(ALine)));
end;

procedure InsertAt(var ALines: TArray<string>; AIndex: Integer; const AInserted: TArray<string>);
begin
  if Length(AInserted) = 0 then
    Exit;
  Insert(AInserted, ALines, AIndex);
end;

function FindTypeIn(AOutline: TOutline; const AName: string; AKind: TOutlineKind): TOutlineNode;
begin
  Result := nil;
  for var Node in AOutline.Types do
    if (Node.Kind = AKind) and SameText(Node.Name, AName) then
      Exit(Node);
end;

function CompleteInterfaceAccessors(const AText: string; AInterfaceLine: Integer; out AAdded: Integer): string;
begin
  AAdded := 0;
  Result := AText;
  var Outline := ParseOutline(AText);
  try
    var Lines := SplitLines(AText);
    var Interface_: TOutlineNode := nil;
    for var Node in Outline.Types do
      if (Node.Kind = okInterface) and (Node.Line <= AInterfaceLine) and (Node.EndLine >= AInterfaceLine) then
        Interface_ := Node;
    if Interface_ = nil then
      Exit;

    var Has := function(const AName: string): Boolean
      begin
        Result := False;
        for var Index := 0 to Interface_.Count - 1 do
          if (Interface_[Index].Kind = okMethod) and SameText(Interface_[Index].Name, AName) then
            Exit(True);
      end;

    var Added: TArray<string> := nil;
    var AddedNames := TStringList.Create;
    try
      AddedNames.CaseSensitive := False;
      var FirstProperty := -1;
      var MemberIndent := '';
      for var Index := 0 to Interface_.Count - 1 do
      begin
        var Member := Interface_[Index];
        if Member.Kind <> okProperty then
          Continue;
        if FirstProperty < 0 then
        begin
          FirstProperty := Member.Line - 1;
          MemberIndent := IndentOf(LineOf(Lines, Member.Line));
        end;

        var Reader, Writer, IndexParameters, PropertyType: string;
        if not PropertyParts(LineOf(Lines, Member.Line), Reader, Writer, IndexParameters, PropertyType) then
          Continue;
        if (Reader <> '') and not Has(Reader) and (AddedNames.IndexOf(Reader) < 0) then
        begin
          var Parameters := if IndexParameters <> '' then '(' + IndexParameters + ')' else '';
          Added := Added + [MemberIndent + 'function ' + Reader + Parameters + ': ' + PropertyType + ';'];
          AddedNames.Add(Reader);
        end;
        if (Writer <> '') and not Has(Writer) and (AddedNames.IndexOf(Writer) < 0) then
        begin
          var Parameters := if IndexParameters <> '' then IndexParameters + '; ' else '';
          Added := Added + [MemberIndent + 'procedure ' + Writer + '(' + Parameters + 'const AValue: ' + PropertyType + ');'];
          AddedNames.Add(Writer);
        end;
      end;

      AAdded := Length(Added);
      if AAdded = 0 then
        Exit;
      InsertAt(Lines, FirstProperty, Added);
      Result := string.Join(LineBreakOf(AText), Lines);
    finally
      AddedNames.Free;
    end;
  finally
    Outline.Free;
  end;
end;

{ the text of a heading line from its name to the ';' that ends the heading, as start and stop columns (1-based,
  the stop on the ';'); False when the heading goes on past the line }
function HeadingSpan(const ALine, AName: string; out AWordStart, ADetailStart, AStop: Integer): Boolean;
begin
  Result := False;
  AWordStart := 0;
  ADetailStart := 0;
  AStop := 0;

  var Lower := LowerCase(ALine);
  var NameAt := 0;
  var SearchFrom := 1;
  repeat
    var Found := Pos(LowerCase(AName), Lower, SearchFrom);
    if Found = 0 then
      Exit;
    var BeforeOk := (Found = 1) or not CharInSet(Lower[Found - 1], ['a'..'z', '0'..'9', '_']);
    var AfterAt := Found + Length(AName);
    var AfterOk := (AfterAt > Length(Lower)) or not CharInSet(Lower[AfterAt], ['a'..'z', '0'..'9', '_']);
    if BeforeOk and AfterOk then
      NameAt := Found;
    SearchFrom := Found + 1;
  until NameAt > 0;

  for var Word in ['procedure', 'function'] do
  begin
    var WordAt := Pos(Word, Lower);
    if (WordAt > 0) and (WordAt < NameAt) then
      AWordStart := WordAt;
  end;
  if AWordStart = 0 then
    Exit;

  ADetailStart := NameAt + Length(AName);
  var Depth := 0;
  for var Index := ADetailStart to Length(ALine) do
  begin
    if ALine[Index] = '(' then
      Inc(Depth)
    else if ALine[Index] = ')' then
      Dec(Depth)
    else if (ALine[Index] = ';') and (Depth = 0) then
    begin
      AStop := Index;
      Exit(True);
    end;
  end;
end;

{ ALine's heading of AName made AWord AName ADetail (what is before the word and after the ';' kept) }
function RewriteHeading(const ALine, AName, AWord, ADetail: string; out ANewLine: string): Boolean;
begin
  var WordStart, DetailStart, Stop: Integer;
  Result := HeadingSpan(ALine, AName, WordStart, DetailStart, Stop);
  if not Result then
    Exit;

  { the old word: function or procedure; between it and the detail the qualified name stays as it was }
  var OldWordLength := if LowerCase(Copy(ALine, WordStart, 8)) = 'function' then 8 else 9;
  var BetweenStart := WordStart + OldWordLength;
  ANewLine := Copy(ALine, 1, WordStart - 1) + AWord + Copy(ALine, BetweenStart, DetailStart - BetweenStart) +
    ADetail + Copy(ALine, Stop, MaxInt);
end;

function ImplementInterfaces(const AText, AClassName: string; const AFind: TTypeFinder; ACopyProperties: Boolean;
  out AAdded: Integer): string;
begin
  AAdded := 0;
  Result := AText;
  var Outline := ParseOutline(AText);
  try
    var Lines := SplitLines(AText);
    var Class_ := FindTypeIn(Outline, AClassName, okClass);
    if Class_ = nil then
      Exit;

    { the finder sees this text's types first (the editor's, not the saved file's) }
    var Find: TTypeFinder := function(const AName: string; out AFoundLines: TArray<string>): TOutlineNode
      begin
        Result := Outline.FindType(AName);
        if Result <> nil then
          AFoundLines := Lines
        else if Assigned(AFind) then
          Result := AFind(AName, AFoundLines);
      end;

    var Gaps := InterfaceGaps(Class_, Find);

    { the headings that are another signature: the declaration's and the body's }
    for var Gap in Gaps do
    begin
      if Gap.Kind <> igDifferent then
        Continue;
      var Rewritten: string;
      if RewriteHeading(Lines[Gap.ClassMember.Line - 1], Gap.Member.Name, RoutineWord(Gap.Member.Detail),
        Gap.Member.Detail, Rewritten) then
      begin
        Lines[Gap.ClassMember.Line - 1] := Rewritten;
        Inc(AAdded);
      end;
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Body := Outline.Root[Index];
        if (Body.Kind = okRoutine) and SameText(Body.Name, AClassName + '.' + Gap.Member.Name) and
          RewriteHeading(Lines[Body.Line - 1], Gap.Member.Name, RoutineWord(Gap.Member.Detail),
          WithoutDefaults(Gap.Member.Detail), Rewritten) then
          Lines[Body.Line - 1] := Rewritten;
      end;
    end;

    { the missing ones: declarations in the public part, bodies after the class's last body }
    var Declarations: TArray<string> := nil;
    var Bodies: TArray<string> := nil;
    var Declared := TStringList.Create;
    try
      Declared.CaseSensitive := False;
      for var Gap in Gaps do
      begin
        if Gap.Kind <> igMissing then
          Continue;
        var Key := Gap.Member.Name + '|' + SignatureKey(Gap.Member.Detail);
        if Declared.IndexOf(Key) >= 0 then
          Continue;
        Declared.Add(Key);
        var Word := RoutineWord(Gap.Member.Detail);
        Declarations := Declarations + [Word + ' ' + Gap.Member.Name + Gap.Member.Detail + ';'];
        Bodies := Bodies + ['', Word + ' ' + AClassName + '.' + Gap.Member.Name + WithoutDefaults(Gap.Member.Detail) + ';',
          'begin', 'end;'];
        Inc(AAdded);
      end;

      if ACopyProperties then
        for var InterfaceName in ClassInterfaces(Class_, Find) do
        begin
          var InterfaceLines: TArray<string>;
          var Found := Find(InterfaceName, InterfaceLines);
          if Found = nil then
            Continue;
          for var Member in InterfaceMembers(Found, InterfaceLines, Find) do
            if (Member.Node.Kind = okProperty) and (Class_.Find(Member.Node.Name, okProperty) = nil) and
              (Declared.IndexOf('property ' + Member.Node.Name) < 0) then
            begin
              Declared.Add('property ' + Member.Node.Name);
              Declarations := Declarations + [Member.Code];
              Inc(AAdded);
            end;
        end;
    finally
      Declared.Free;
    end;

    if Length(Bodies) > 0 then
    begin
      { after the class's last method body, else before initialization / finalization / end. }
      var BodyAt := -1;
      for var Index := 0 to Outline.Root.Count - 1 do
      begin
        var Body := Outline.Root[Index];
        if (Body.Kind = okRoutine) and SameText(Copy(Body.Name, 1, Length(AClassName) + 1), AClassName + '.') then
          BodyAt := Body.EndLine;
      end;
      if BodyAt < 0 then
      begin
        BodyAt := High(Lines);
        for var Index := High(Lines) downto 0 do
        begin
          var Code := LowerCase(Trim(Lines[Index]));
          if (Code = 'end.') or (Code = 'initialization') or (Code = 'finalization') then
            BodyAt := Index;
          if Code = 'initialization' then
            Break;
        end;
        Bodies := Copy(Bodies, 1, MaxInt) + [''];
        Delete(Bodies, 0, 1);
      end;
      InsertAt(Lines, BodyAt, Bodies);
    end;

    if Length(Declarations) > 0 then
    begin
      var ClassIndent := IndentOf(Lines[Class_.Line - 1]);
      { after the class's public section's last member, else a public section before its end }
      var PublicLine := -1;
      for var Index := Class_.Line to Class_.EndLine - 1 do
        if SameText(Trim(Lines[Index]), 'public') then
          PublicLine := Index;
      var SectionIndent := if PublicLine >= 0 then IndentOf(Lines[PublicLine]) else ClassIndent + '  ';
      for var Index := 0 to High(Declarations) do
        Declarations[Index] := SectionIndent + '  ' + Declarations[Index];
      if PublicLine >= 0 then
      begin
        var InsertLine := PublicLine + 1;
        var SectionWords: TArray<string> := ['private', 'protected', 'public', 'published', 'strict', 'end;', 'end'];
        while InsertLine < Class_.EndLine - 1 do
        begin
          var Code := LowerCase(Trim(Lines[InsertLine]));
          var Stop := False;
          for var Word in SectionWords do
            if (Code = Word) or Code.StartsWith('strict ') then
              Stop := True;
          if Stop then
            Break;
          Inc(InsertLine);
        end;
        InsertAt(Lines, InsertLine, Declarations);
      end
      else
        InsertAt(Lines, Class_.EndLine - 1, [SectionIndent + 'public'] + Declarations);
    end;

    if AAdded > 0 then
      Result := string.Join(LineBreakOf(AText), Lines);
  finally
    Outline.Free;
  end;
end;

function ExtractableMembers(AClass: TOutlineNode; const ALines: TArray<string>): TArray<string>;
begin
  Result := nil;
  if AClass = nil then
    Exit;
  for var Index := 0 to AClass.Count - 1 do
  begin
    var Member := AClass[Index];
    if not (Member.Visibility in [vPublic, vPublished]) or not (Member.Kind in [okMethod, okProperty]) or
      Member.IsClassMember then
      Continue;
    var Code := LowerCase(Trim(LineOf(ALines, Member.Line)));
    if Code.StartsWith('constructor ') or Code.StartsWith('destructor ') or Code.StartsWith('class ') or
      Code.Contains(' override;') or Code.Contains(';override;') then
      Continue;
    { an interface's property reads and writes through methods: one over a field stays in the class }
    if Member.Kind = okProperty then
    begin
      var Reader, Writer, IndexParameters, PropertyType: string;
      PropertyParts(Code, Reader, Writer, IndexParameters, PropertyType);
      if ((Reader <> '') and (AClass.Find(Reader, okMethod) = nil)) or
        ((Writer <> '') and (AClass.Find(Writer, okMethod) = nil)) then
        Continue;
    end;
    Result := Result + [Member.Name];
  end;
end;

function ExtractInterface(const AText, AClassName, AInterfaceName, AGuid: string; const AMembers: TArray<string>): string;
begin
  Result := '';
  var Outline := ParseOutline(AText);
  try
    var Lines := SplitLines(AText);
    var Class_ := FindTypeIn(Outline, AClassName, okClass);
    if Class_ = nil then
      Exit;

    var Extractable := ExtractableMembers(Class_, Lines);
    var Chosen := AMembers;
    if Length(Chosen) = 0 then
      Chosen := Extractable;
    var IsChosen := function(const AName: string): Boolean
      begin
        Result := False;
        for var Name in Chosen do
          if SameText(Name, AName) then
            for var Allowed in Extractable do
              if SameText(Allowed, AName) then
                Exit(True);
      end;

    var ClassLine := Lines[Class_.Line - 1];
    var Indent := IndentOf(ClassLine);
    var Declaration: TArray<string> := [Indent + AInterfaceName + ' = interface', Indent + '  [''' + AGuid + ''']'];
    for var Index := 0 to Class_.Count - 1 do
    begin
      var Member := Class_[Index];
      if not (Member.Kind in [okMethod, okProperty]) or not IsChosen(Member.Name) then
        Continue;
      if Member.Kind = okMethod then
        Declaration := Declaration + [Indent + '  ' + RoutineWord(Member.Detail) + ' ' + Member.Name + Member.Detail + ';']
      else
        Declaration := Declaration + [Indent + '  ' + Trim(LineOf(Lines, Member.Line))];
    end;
    Declaration := Declaration + [Indent + 'end;', ''];

    { the class names the interface }
    var Bases := TypeBases(Class_.Detail);
    var Lower := LowerCase(ClassLine);
    var ClassWordAt := Pos('class', Lower, Pos('=', Lower) + 1);
    if ClassWordAt = 0 then
      Exit;
    var AfterWord := ClassWordAt + Length('class');
    if Length(Bases) = 0 then
      Lines[Class_.Line - 1] := Copy(ClassLine, 1, AfterWord - 1) + '(TInterfacedObject, ' + AInterfaceName + ')' +
        Copy(ClassLine, AfterWord, MaxInt)
    else
    begin
      var Close := Pos(')', ClassLine, AfterWord);
      if Close = 0 then
        Exit;
      var NewBases := Bases;
      if SameText(NewBases[0], 'TObject') then
        NewBases[0] := 'TInterfacedObject';
      NewBases := NewBases + [AInterfaceName];
      var Open := Pos('(', ClassLine, AfterWord);
      Lines[Class_.Line - 1] := Copy(ClassLine, 1, Open) + string.Join(', ', NewBases) + Copy(ClassLine, Close, MaxInt);
    end;

    InsertAt(Lines, Class_.Line - 1, Declaration);
    Result := string.Join(LineBreakOf(AText), Lines);
  finally
    Outline.Free;
  end;
end;

end.
