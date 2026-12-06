unit Insight.Inspections;

{ Code inspections (Tools > Options > Editor: Code inspections): code that compiles but is likely wrong or unclear,
  from the text alone, as it is typed - the editor marks it as a warning (amber), the Error List lists it, not
  counted as an error. In the bodies of routines, the main block and initialization/finalization:

    with          a with statement (what its names qualify is not plain)
    except        an empty except block (the exception is lost)
    finallyExit   Exit in a finally block
    destroy       Destroy called (Free checks nil)
    boolean       a Boolean compared with True or False
    self          a name assigned to itself
    empty         an empty statement after then, do or else
    raiseCast     raise of a typecast (EError(X)) instead of a new exception (.Create)
    format        Format's arguments not those of its format (a literal one)
    result        a function that never sets its Result
    inherited     a destructor Destroy or a Loaded without inherited

  Only what is sure from the text; the compiler stays the judge. Conditional compilation: as one build sees it. }

interface

uses
  SysUtils, Insight.Lexer, Insight.Syntax;

type
  TInspection = record
    Line, Column: Integer;
    { the kind (the list above) and what to say }
    Kind, Message: string;
  end;

function CodeInspections(const AText: string): TArray<TInspection>;

implementation

type
  TInspector = class
  private
    FText: string;
    FTokens: TArray<TToken>;
    FFound: TArray<TInspection>;
    function At(AIndex: Integer): TToken;
    function Word(AIndex: Integer; const AWord: string): Boolean;
    procedure Add(AIndex: Integer; const AKind, AMessage: string);
    function HeaderEnd(AIndex: Integer): Integer;
    function MatchingEnd(AIndex: Integer): Integer;
    function OpensBlock(AIndex: Integer): Boolean;
    function SkipType(AIndex: Integer): Integer;
    function IsTypeStart(AIndex: Integer): Boolean;
    function Routine(AIndex: Integer): Integer;
    procedure Body(AFirst, ALast: Integer);
    procedure CheckFormat(AIndex: Integer);
  public
    constructor Create(const AText: string);
    procedure Run;
    property Found: TArray<TInspection> read FFound;
  end;

constructor TInspector.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FTokens := nil;
  for var Token in ActiveBranches(Tokenize(AText)) do
    if Token.Kind <> tkDirective then
      FTokens := FTokens + [Token];
end;

function TInspector.At(AIndex: Integer): TToken;
begin
  if (AIndex >= 0) and (AIndex < Length(FTokens)) then
    Result := FTokens[AIndex]
  else
  begin
    Result := Default(TToken);
    Result.Kind := tkEnd;
  end;
end;

function TInspector.Word(AIndex: Integer; const AWord: string): Boolean;
begin
  Result := At(AIndex).IsWord(AWord);
end;

procedure TInspector.Add(AIndex: Integer; const AKind, AMessage: string);
begin
  var Item: TInspection;
  Item.Line := At(AIndex).Line;
  Item.Column := At(AIndex).Column;
  Item.Kind := AKind;
  Item.Message := AMessage;
  FFound := FFound + [Item];
end;

{ a type that has an end of its own: class (not "class;", "class of", class methods), record, object, interface (not
  "interface;") }
function TInspector.IsTypeStart(AIndex: Integer): Boolean;
begin
  var Token := At(AIndex);
  if Token.IsWord('record') or Token.IsWord('object') then
    Exit(True);
  if Token.IsWord('class') or Token.IsWord('interface') or Token.IsWord('dispinterface') then
  begin
    var Next := At(AIndex + 1);
    Result := not Next.IsWord(';') and not Next.IsWord('of') and not Next.IsWord('function') and
      not Next.IsWord('procedure') and not Next.IsWord('var') and not Next.IsWord('operator') and not Next.IsWord('property') and
      not Next.IsWord('constructor') and not Next.IsWord('destructor') and not Next.IsWord('threadvar');
    { "class(TBase);" - a class declared in one line, without members }
    if Result and Next.IsWord('(') then
    begin
      var Index := AIndex + 1;
      while (Index < Length(FTokens)) and not At(Index).IsWord(')') do
        Inc(Index);
      Result := not At(Index + 1).IsWord(';');
    end;
    Exit;
  end;
  Result := False;
end;

{ past a type with an end: the token after its end }
function TInspector.SkipType(AIndex: Integer): Integer;
begin
  var Depth := 0;
  var Index := AIndex;
  while Index < Length(FTokens) do
  begin
    if IsTypeStart(Index) then
      Inc(Depth)
    else if Word(Index, 'end') then
    begin
      Dec(Depth);
      if Depth = 0 then
        Exit(Index + 1);
    end;
    Inc(Index);
  end;
  Result := Index;
end;

{ a routine's heading: the token after its ";" and its directives (overload; virtual; ...) }
function TInspector.HeaderEnd(AIndex: Integer): Integer;
begin
  var Index := AIndex;
  var Parens := 0;
  while Index < Length(FTokens) do
  begin
    if Word(Index, '(') or Word(Index, '[') then
      Inc(Parens)
    else if Word(Index, ')') or Word(Index, ']') then
      Dec(Parens)
    else if (Parens = 0) and Word(Index, ';') then
      Break;
    Inc(Index);
  end;
  Inc(Index);
  { the directives, each with its ";" (an external's name too) }
  while (Index < Length(FTokens)) and (At(Index).Kind = tkIdentifier) and
    ('|overload|override|virtual|dynamic|abstract|reintroduce|inline|static|stdcall|cdecl|register|pascal|safecall|' +
     'winapi|assembler|deprecated|platform|experimental|forward|external|message|final|noreturn|unimplemented|')
    .Contains('|' + At(Index).Lower + '|') do
  begin
    while (Index < Length(FTokens)) and not Word(Index, ';') do
      Inc(Index);
    Inc(Index);
  end;
  Result := Index;
end;

{ a word that opens a block its end closes: begin, asm, record; try, case and match as statements - as expressions
  (after :=, (, a comma ...) they have no end (Insight.Syntax's rule) }
function TInspector.OpensBlock(AIndex: Integer): Boolean;
begin
  var Token := At(AIndex);
  var Before := At(AIndex - 1);
  if Before.IsWord('.') then
    Exit(False);
  if Token.IsWord('begin') or Token.IsWord('asm') or Token.IsWord('record') then
    Exit(True);
  if not (Token.IsWord('try') or Token.IsWord('case') or Token.IsWord('match')) then
    Exit(False);
  var InExpression := Before.IsWord(':=') or Before.IsWord('(') or Before.IsWord(',') or Before.IsWord('=') or
    Before.IsWord('exit') or Before.IsWord('not') or Before.IsWord('then') or Before.IsWord('else') or
    Before.IsWord('and') or Before.IsWord('or');
  Result := not InExpression or Before.IsWord('then') or Before.IsWord('else') or
    (Before.IsWord('(') and not Token.IsWord('try') and BracketedCaseHasEnd(FTokens, AIndex));
end;

{ the end of the block that begins at AIndex (begin, try, case, asm, record) }
function TInspector.MatchingEnd(AIndex: Integer): Integer;
begin
  var Depth := 0;
  var Index := AIndex;
  while Index < Length(FTokens) do
  begin
    var Token := At(Index);
    if OpensBlock(Index) then
      Inc(Depth)
    else if Token.IsWord('end') then
    begin
      Dec(Depth);
      if Depth = 0 then
        Exit(Index);
    end;
    Inc(Index);
  end;
  Result := Length(FTokens) - 1;
end;

{ a routine from its procedure/function/constructor/destructor: its nested routines and its body; the token after it }
function TInspector.Routine(AIndex: Integer): Integer;
begin
  var Kind := At(AIndex).Lower;
  if Word(AIndex - 1, 'class') then
    Kind := 'class ' + Kind;
  { its name: the last of Name, TClass.Name, before its parameters or result }
  var Index := AIndex + 1;
  var Name := '';
  while (Index < Length(FTokens)) and ((At(Index).Kind = tkIdentifier) or Word(Index, '.')) do
  begin
    if At(Index).Kind = tkIdentifier then
      Name := At(Index).Text;
    Inc(Index);
  end;
  var External := False;
  var Header := HeaderEnd(AIndex);
  for var Scan := AIndex to Header - 1 do
    if Word(Scan, 'forward') or Word(Scan, 'external') or Word(Scan, 'abstract') then
      External := True;
  if External then
    Exit(Header);
  { its declarations: nested routines, types with an end; then the body }
  Index := Header;
  while Index < Length(FTokens) do
  begin
    var Token := At(Index);
    if Token.IsWord('procedure') or Token.IsWord('function') or Token.IsWord('constructor') or Token.IsWord('destructor') then
    begin
      if Word(Index - 1, '=') or Word(Index - 1, ':') or Word(Index - 1, 'to') then
        Inc(Index)
      else
        Index := Routine(Index);
      Continue;
    end;
    if IsTypeStart(Index) and (Word(Index - 1, '=') or Word(Index - 1, 'packed')) then
    begin
      Index := SkipType(Index);
      Continue;
    end;
    if Token.IsWord('begin') or Token.IsWord('asm') then
    begin
      var Last := MatchingEnd(Index);
      if Token.IsWord('begin') then
      begin
        Body(Index + 1, Last - 1);
        var Sets := False;
        var Inherits := False;
        for var Scan := Index + 1 to Last - 1 do
        begin
          if Word(Scan, 'result') or Word(Scan, 'raise') or (Word(Scan, 'exit') and Word(Scan + 1, '(')) or
            (Word(Scan, Name) and Word(Scan + 1, ':=')) or Word(Scan, 'asm') then
            Sets := True;
          if Word(Scan, 'inherited') then
            Inherits := True;
        end;
        if (Kind = 'function') or (Kind = 'class function') then
        begin
          if not Sets then
            Add(AIndex, 'result', Format('function %s never sets its Result', [Name]));
        end
        else if ((Kind = 'destructor') and SameText(Name, 'Destroy')) or ((Kind = 'procedure') and SameText(Name, 'Loaded')) then
        begin
          if not Inherits then
            Add(AIndex, 'inherited', Format('%s without inherited', [Name]));
        end;
      end;
      Exit(Last + 1);
    end;
    Inc(Index);
  end;
  Result := Index;
end;

{ Format('literal', [A, B]): the format's arguments (%d, %s ... not %%) and the array's elements }
procedure TInspector.CheckFormat(AIndex: Integer);
begin
  if not Word(AIndex + 1, '(') then
    Exit;
  var Index := AIndex + 2;
  var Pattern := '';
  while True do
  begin
    var Token := At(Index);
    if (Token.Kind <> tkString) or not Token.Text.StartsWith('''') or Token.Text.StartsWith('''''''') then
      Exit;
    Pattern := Pattern + Copy(Token.Text, 2, Length(Token.Text) - 2).Replace('''''', '''');
    Inc(Index);
    if Word(Index, '+') then
      Inc(Index)
    else
      Break;
  end;
  if not Word(Index, ',') or not Word(Index + 1, '[') then
    Exit;
  { the elements: commas at the array's own level }
  Index := Index + 2;
  var Depth := 0;
  var Elements := 0;
  var Empty := True;
  while Index < Length(FTokens) do
  begin
    var Token := At(Index);
    if Token.IsWord('(') or Token.IsWord('[') then
      Inc(Depth)
    else if Token.IsWord(')') or Token.IsWord(']') then
    begin
      if Depth = 0 then
        Break;
      Dec(Depth);
    end
    else if (Depth = 0) and Token.IsWord(',') then
      Inc(Elements);
    Empty := False;
    Inc(Index);
  end;
  if not Word(Index, ']') then
    Exit;
  if not Empty then
    Inc(Elements);
  { the format's: an index (%0:s) or a width from the arguments (*) - not counted, not checked }
  var Wanted := 0;
  var Position := 1;
  while Position <= Length(Pattern) do
  begin
    if Pattern[Position] <> '%' then
    begin
      Inc(Position);
      Continue;
    end;
    Inc(Position);
    if (Position <= Length(Pattern)) and (Pattern[Position] = '%') then
    begin
      Inc(Position);
      Continue;
    end;
    var Spec := Position;
    while (Position <= Length(Pattern)) and CharInSet(Pattern[Position], ['0'..'9', '-', '.', ':', '*']) do
      Inc(Position);
    var Flags := Copy(Pattern, Spec, Position - Spec);
    if Flags.Contains(':') or Flags.Contains('*') then
      Exit;
    if (Position <= Length(Pattern)) and CharInSet(UpCase(Pattern[Position]), ['D', 'U', 'E', 'F', 'G', 'N', 'M', 'P', 'S', 'X']) then
      Inc(Wanted)
    else
      Exit;
    Inc(Position);
  end;
  if Wanted <> Elements then
    Add(AIndex, 'format', Format('Format: %d arguments for %d in its format', [Elements, Wanted]));
end;

{ the statements' checks, AFirst..ALast (a block's inside) }
procedure TInspector.Body(AFirst, ALast: Integer);
type
  TOpen = record
    Word: string;
    InFinally: Boolean;
  end;
begin
  var Opens: TArray<TOpen> := nil;
  var Index := AFirst;
  while Index <= ALast do
  begin
    var Token := At(Index);
    if OpensBlock(Index) then
    begin
      var Open: TOpen;
      Open.Word := Token.Lower;
      Open.InFinally := False;
      Opens := Opens + [Open];
    end
    else if Token.IsWord('end') then
    begin
      if Length(Opens) > 0 then
        SetLength(Opens, Length(Opens) - 1);
    end
    else if Token.IsWord('finally') then
    begin
      if (Length(Opens) > 0) and (Opens[High(Opens)].Word = 'try') then
        Opens[High(Opens)].InFinally := True;
    end
    else if Token.IsWord('with') then
      Add(Index, 'with', 'with statement: what its names qualify is not plain')
    else if Token.IsWord('except') and Word(Index + 1, 'end') then
    begin
      { a comment there says why: meant }
      var Between := Copy(FText, Token.Offset + Length(Token.Text) + 1, At(Index + 1).Offset - Token.Offset - Length(Token.Text));
      if not (Between.Contains('{') or Between.Contains('//') or Between.Contains('(*')) then
        Add(Index, 'except', 'empty except block: the exception is lost');
    end
    else if Token.IsWord('exit') and not Word(Index - 1, '.') then
    begin
      for var Open in Opens do
        if Open.InFinally then
        begin
          Add(Index, 'finallyExit', 'Exit in a finally block');
          Break;
        end;
    end
    else if Token.IsWord('.') and Word(Index + 1, 'destroy') and (Word(Index + 2, ';') or Word(Index + 2, 'end')) then
      Add(Index + 1, 'destroy', 'Destroy called: Free it')
    else if (Token.IsWord('=') or Token.IsWord('<>')) and (Word(Index + 1, 'true') or Word(Index + 1, 'false')) then
      Add(Index, 'boolean', Format('a Boolean compared with %s', [At(Index + 1).Text]))
    else if (Token.IsWord('true') or Token.IsWord('false')) and (Word(Index + 1, '=') or Word(Index + 1, '<>')) and
      not Word(Index - 1, ':') then
      Add(Index, 'boolean', Format('a Boolean compared with %s', [Token.Text]))
    else if (Token.IsWord('then') or Token.IsWord('do') or Token.IsWord('else')) and Word(Index + 1, ';') then
      Add(Index + 1, 'empty', Format('empty statement after %s', [Token.Lower]))
    else if Token.IsWord('raise') and (At(Index + 1).Kind = tkIdentifier) and Word(Index + 2, '(') then
    begin
      var Name := At(Index + 1).Text;
      if (Length(Name) > 1) and (Name[1] = 'E') and CharInSet(Name[2], ['A'..'Z']) then
      begin
        var Close := Index + 3;
        var Depth := 0;
        while (Close <= ALast) and not ((Depth = 0) and Word(Close, ')')) do
        begin
          if Word(Close, '(') then
            Inc(Depth)
          else if Word(Close, ')') then
            Dec(Depth);
          Inc(Close);
        end;
        if Word(Close + 1, ';') or Word(Close + 1, 'end') or Word(Close + 1, 'at') then
          Add(Index + 1, 'raiseCast', Format('raise of a typecast: raise %s.Create', [Name]));
      end;
    end
    else if Token.IsWord('format') and not Word(Index - 1, '.') then
      CheckFormat(Index)
    else if (Token.Kind = tkIdentifier) and (Word(Index - 1, ';') or Word(Index - 1, 'begin') or Word(Index - 1, 'then') or
      Word(Index - 1, 'do') or Word(Index - 1, 'else') or Word(Index - 1, 'try') or Word(Index - 1, 'finally') or
      Word(Index - 1, 'repeat') or (Index = AFirst)) then
    begin
      { Name := Name; (a dotted name) }
      var Target := '';
      var Scan := Index;
      while (Scan <= ALast) and ((At(Scan).Kind = tkIdentifier) or Word(Scan, '.')) do
      begin
        Target := Target + At(Scan).Lower;
        Inc(Scan);
      end;
      if Word(Scan, ':=') then
      begin
        var Source := '';
        var From := Scan + 1;
        Scan := From;
        while (Scan <= ALast) and ((At(Scan).Kind = tkIdentifier) or Word(Scan, '.')) do
        begin
          Source := Source + At(Scan).Lower;
          Inc(Scan);
        end;
        if (Source = Target) and (Word(Scan, ';') or Word(Scan, 'end') or Word(Scan, 'else')) then
          Add(Index, 'self', Format('%s assigned to itself', [Copy(At(Index).Text, 1, MaxInt)]));
      end;
    end;
    Inc(Index);
  end;
end;

procedure TInspector.Run;
begin
  { a unit's implementation (its interface has headings alone); a program or library all of it }
  var Index := 0;
  var InImplementation := not Word(0, 'unit');
  while Index < Length(FTokens) do
  begin
    var Token := At(Index);
    if Token.IsWord('implementation') then
      InImplementation := True
    else if IsTypeStart(Index) and (Word(Index - 1, '=') or Word(Index - 1, 'packed')) then
    begin
      Index := SkipType(Index);
      Continue;
    end
    else if InImplementation and (Token.IsWord('procedure') or Token.IsWord('function') or Token.IsWord('constructor') or
      Token.IsWord('destructor')) and not Word(Index - 1, '=') and not Word(Index - 1, ':') and not Word(Index - 1, 'to') then
    begin
      Index := Routine(Index);
      Continue;
    end
    else if Token.IsWord('begin') then
    begin
      { the main block }
      var Last := MatchingEnd(Index);
      Body(Index + 1, Last - 1);
      Index := Last + 1;
      Continue;
    end
    else if Token.IsWord('initialization') or Token.IsWord('finalization') then
    begin
      { up to the next section or the unit's end. }
      var Last := Index + 1;
      while (Last < Length(FTokens)) and not Word(Last, 'finalization') and not (Word(Last, 'end') and Word(Last + 1, '.')) do
        Inc(Last);
      Body(Index + 1, Last - 1);
      Index := Last;
      Continue;
    end;
    Inc(Index);
  end;
end;

function CodeInspections(const AText: string): TArray<TInspection>;
begin
  var Inspector := TInspector.Create(AText);
  try
    Inspector.Run;
    Result := Inspector.Found;
  finally
    Inspector.Free;
  end;
end;

end.
