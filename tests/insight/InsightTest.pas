program InsightTest;

{ The code insight's lexer and outline parser on samples in the platform dialect: each check prints
  "ok   <name>" or "FAIL <name>: <detail>"; the exit code is the number of failures. }

uses
  SysUtils, Classes, System.IOUtils, Insight.Lexer, Insight.Outline;

var
  Failures: Integer = 0;

procedure Check(const AName: string; ACondition: Boolean; const ADetail: string = '');
begin
  if ACondition then
    WriteLn('ok   ', AName)
  else
  begin
    WriteLn('FAIL ', AName, ': ', ADetail);
    Inc(Failures);
  end;
end;

const
  SampleUnit =
    'unit Sample.Customers;' + sLineBreak +
    '' + sLineBreak +
    '{ a sample: (* nested *) comment }' + sLineBreak +
    'interface' + sLineBreak +
    '' + sLineBreak +
    'uses' + sLineBreak +
    '  SysUtils, Classes, {$IFDEF X} Extra, {$ENDIF} Data.Window;' + sLineBreak +
    '' + sLineBreak +
    'type' + sLineBreak +
    '  TKind = (kNone, kPerson, kCompany = 5);' + sLineBreak +
    '  TCallback = reference to procedure(const AName: string);' + sLineBreak +
    '  TIds = TArray<Integer>;' + sLineBreak +
    '' + sLineBreak +
    '  [Table(''customers'')]' + sLineBreak +
    '  TCustomer = class(TPersistent)' + sLineBreak +
    '  strict private' + sLineBreak +
    '    FName: string;' + sLineBreak +
    '    FAge, FScore: Integer;' + sLineBreak +
    '  private' + sLineBreak +
    '    type' + sLineBreak +
    '      TNote = record' + sLineBreak +
    '        Text: string;' + sLineBreak +
    '      end;' + sLineBreak +
    '    function GetLabel: string;' + sLineBreak +
    '  public' + sLineBreak +
    '    constructor Create(const AName: string; AAge: Integer = 0);' + sLineBreak +
    '    destructor Destroy; override;' + sLineBreak +
    '    class function Make: TCustomer; static;' + sLineBreak +
    '    procedure Save(AStream: TStream); virtual; abstract;' + sLineBreak +
    '    property Name: string read FName write FName;' + sLineBreak +
    '    property Labels[AIndex: Integer]: string read GetLabel; default;' + sLineBreak +
    '  published' + sLineBreak +
    '    property Age: Integer read FAge write FAge default 0;' + sLineBreak +
    '  end;' + sLineBreak +
    '' + sLineBreak +
    '  TPoint3 = packed record' + sLineBreak +
    '    X, Y, Z: Single;' + sLineBreak +
    '    case Integer of' + sLineBreak +
    '      0: (Raw: array[0..2] of Single);' + sLineBreak +
    '  end;' + sLineBreak +
    '' + sLineBreak +
    '  IStore = interface' + sLineBreak +
    '    [''{0B0A2E63-0000-4000-8000-000000000001}'']' + sLineBreak +
    '    function Count: Integer;' + sLineBreak +
    '  end;' + sLineBreak +
    '' + sLineBreak +
    '  TList<T> = class' + sLineBreak +
    '    procedure Add(const AItem: T);' + sLineBreak +
    '  end;' + sLineBreak +
    '' + sLineBreak +
    'const' + sLineBreak +
    '  MaxAge = 150;' + sLineBreak +
    '  Names: array[0..1] of string = (''a'', ''b'');' + sLineBreak +
    '' + sLineBreak +
    'resourcestring' + sLineBreak +
    '  SHello = ''안녕 '''' 하세요'';' + sLineBreak +
    '' + sLineBreak +
    'var' + sLineBreak +
    '  Default: TCustomer;' + sLineBreak +
    '' + sLineBreak +
    'function Greeting(const AName: string): string;' + sLineBreak +
    '' + sLineBreak +
    'implementation' + sLineBreak +
    '' + sLineBreak +
    'uses' + sLineBreak +
    '  Math;' + sLineBreak +
    '' + sLineBreak +
    'constructor TCustomer.Create(const AName: string; AAge: Integer);' + sLineBreak +
    'begin' + sLineBreak +
    '  inherited Create;' + sLineBreak +
    '  FName := AName;' + sLineBreak +
    '  case AAge of' + sLineBreak +
    '    0: FAge := 1;' + sLineBreak +
    '  else' + sLineBreak +
    '    FAge := AAge;' + sLineBreak +
    '  end;' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'destructor TCustomer.Destroy;' + sLineBreak +
    'begin' + sLineBreak +
    '  try' + sLineBreak +
    '    var Text := $''hello {FName}'';' + sLineBreak +
    '    var Block := ''''''' + sLineBreak +
    '      multi end; begin' + sLineBreak +
    '      ''''''; ' + sLineBreak +
    '  finally' + sLineBreak +
    '    inherited Destroy;' + sLineBreak +
    '  end;' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'class function TCustomer.Make: TCustomer;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := TCustomer.Create(''x'');' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'function TCustomer.GetLabel: string;' + sLineBreak +
    '' + sLineBreak +
    '  procedure Nested;' + sLineBreak +
    '  begin' + sLineBreak +
    '  end;' + sLineBreak +
    '' + sLineBreak +
    'var' + sLineBreak +
    '  Local: Integer;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := IntToStr(Local);' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'function Greeting(const AName: string): string;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := ''Hello '' + AName;' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'procedure TList<T>.Add(const AItem: T);' + sLineBreak +
    'begin' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'initialization' + sLineBreak +
    '  Default := nil;' + sLineBreak +
    'end.';

function KindsOf(ANode: TOutlineNode): string;
begin
  Result := '';
  for var Index := 0 to ANode.Count - 1 do
    Result := Result + ANode[Index].Name + ' ';
  Result := Trim(Result);
end;

{ --scan <folder>: every .pas under it parsed - the time, the files, the types; a file whose classes, records and
  interfaces counted plainly ("= class", "= record", "= interface" heads) differ from the outline's is named }
procedure Scan(const AFolder: string);
begin
  var Files := 0;
  var TypeCount := 0;
  var Differ := 0;
  var Started := Now;
  var Lines := 0;
  for var FileName in TDirectory.GetFiles(AFolder, '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Text := TFile.ReadAllText(FileName, TEncoding.UTF8);
    Inc(Lines, Text.CountChar(#10));
    var Outline := ParseOutline(Text);
    try
      Inc(Files);
      var Structures := 0;
      for var Node in Outline.Types do
        if Node.Kind in [okClass, okRecord, okInterface] then
          Inc(Structures);
      Inc(TypeCount, Length(Outline.Types));
      { the plain count: lines "Name = class(" / "= class" / "= record" / "= packed record" / "= interface" with a body }
      var Plain := 0;
      for var Line in Text.Split([#10]) do
      begin
        var Code := LowerCase(Trim(Line));
        if (Pos('//', Code) = 1) or (Pos('{', Code) = 1) then
          Continue;
        var At := Pos('= ', Code);
        if At = 0 then
          Continue;
        var Rest := Trim(Copy(Code, At + 2, MaxInt));
        if (Rest = 'class') or Rest.StartsWith('class(') and Rest.EndsWith(')') or (Rest = 'record') or (Rest = 'packed record') or
          (Rest = 'interface') or Rest.StartsWith('interface(') and Rest.EndsWith(')') or Rest.StartsWith('class abstract') or
          Rest.StartsWith('class sealed') then
          Inc(Plain);
      end;
      if Plain <> Structures then
      begin
        Inc(Differ);
        if Differ <= 12 then
          WriteLn('  differs: ', ExtractFileName(FileName), ' plain=', Plain, ' outline=', Structures);
      end;
    finally
      Outline.Free;
    end;
  end;
  WriteLn(Format('scan: %d files, %d lines, %d types, %d differ, %.0f ms', [Files, Lines, TypeCount, Differ, (Now - Started) * MSecsPerDay]));
end;

begin
  { --types <file>: the outline's types with their lines }
  if (ParamCount = 2) and (ParamStr(1) = '--types') then
  begin
    var One := ParseOutline(TFile.ReadAllText(ParamStr(2), TEncoding.UTF8));
    try
      for var Node in One.Types do
        WriteLn(Node.Line, ': ', Node.Name, ' ', Ord(Node.Kind), ' ', Node.Detail);
    finally
      One.Free;
    end;
    Exit;
  end;
  if (ParamCount = 2) and (ParamStr(1) = '--scan') then
  begin
    Scan(ParamStr(2));
    Exit;
  end;
  { the lexer }
  var Tokens := Tokenize('x := $''a {b} c'' + #13#10''d'' + 1.5e-3 + $FF + %101 + &17 + 1..2; // c' + sLineBreak +
    '{$IFDEF A} (* c *) &begin');
  var Kinds := '';
  for var Token in Tokens do
    Kinds := Kinds + Ord(Token.Kind).ToString;
  Check('lexer: kinds', Kinds = '032323131313131313405', Kinds);
  Check('lexer: interpolated string', Tokens[2].Text = '$''a {b} c''', Tokens[2].Text);
  Check('lexer: char codes joined', Tokens[4].Text = '#13#10''d''', Tokens[4].Text);
  Check('lexer: a range is not a fraction', (Tokens[14].Text = '1') and (Tokens[15].Text = '..'), Tokens[14].Text + Tokens[15].Text);
  Check('lexer: &keyword, places', (Tokens[High(Tokens) - 1].Text = 'begin') and (Tokens[High(Tokens) - 1].Line = 2) and
    (Tokens[0].Column = 1) and (Tokens[1].Column = 3), Format('%s %d', [Tokens[High(Tokens) - 1].Text, Tokens[High(Tokens) - 1].Line]));

  { the outline }
  var Outline := ParseOutline(SampleUnit);
  try
    Check('unit name', (Outline.UnitName = 'Sample.Customers') and (Outline.UnitKind = 'unit'), Outline.UnitName);
    Check('uses', string.Join(',', Outline.UsedUnits) = 'SysUtils,Classes,Extra,Data.Window,Math', string.Join(',', Outline.UsedUnits));
    var Kind := Outline.FindType('TKind');
    Check('enum', Assigned(Kind) and (Kind.Kind = okEnum) and (KindsOf(Kind) = 'kNone kPerson kCompany'),
      if Assigned(Kind) then KindsOf(Kind) else 'missing');
    var Callback := Outline.FindType('TCallback');
    Check('routine type', Assigned(Callback) and (Callback.Kind = okRoutineType), '');
    var Ids := Outline.FindType('TIds');
    Check('alias', Assigned(Ids) and (Ids.Kind = okTypeAlias) and (Ids.Detail = 'TArray<Integer>'), if Assigned(Ids) then Ids.Detail else '');
    var Customer := Outline.FindType('TCustomer');
    Check('class', Assigned(Customer) and (Customer.Kind = okClass) and (Customer.Detail = 'class(TPersistent)') and
      (Customer.Line = 15), if Assigned(Customer) then Customer.Detail + ' ' + Customer.Line.ToString else 'missing');
    if Assigned(Customer) then
    begin
      Check('class members', KindsOf(Customer) = 'FName FAge FScore TNote GetLabel Create Destroy Make Save Name Labels Age',
        KindsOf(Customer));
      var Age := Customer.Find('FAge', okField);
      Check('field, visibility', Assigned(Age) and (Age.Detail = 'Integer') and (Age.Visibility = vStrictPrivate), '');
      var Create := Customer.Find('Create', okMethod);
      Check('method signature', Assigned(Create) and (Create.Detail = '(const AName: string; AAge: Integer = 0)') and
        (Create.Visibility = vPublic), if Assigned(Create) then Create.Detail else '');
      var Make := Customer.Find('Make', okMethod);
      Check('class method', Assigned(Make) and Make.IsClassMember and (Make.Detail = ': TCustomer'), if Assigned(Make) then Make.Detail else '');
      var NameProperty := Customer.Find('Name', okProperty);
      var AgeProperty := Customer.Find('Age', okProperty);
      Check('properties', Assigned(NameProperty) and (NameProperty.Detail = 'string') and Assigned(AgeProperty) and
        (AgeProperty.Visibility = vPublished) and (AgeProperty.Detail = 'Integer'),
        if Assigned(NameProperty) then NameProperty.Detail else '');
      Check('class end', Customer.EndLine = 34, Customer.EndLine.ToString);
    end;
    var Note := Outline.FindType('TNote');
    Check('nested type', Assigned(Note) and (Note.Kind = okRecord) and (KindsOf(Note) = 'Text'), '');
    var Point := Outline.FindType('TPoint3');
    Check('packed record with a variant', Assigned(Point) and (KindsOf(Point) = 'X Y Z Raw'), if Assigned(Point) then KindsOf(Point) else '');
    var Store := Outline.FindType('IStore');
    Check('interface', Assigned(Store) and (Store.Kind = okInterface) and (KindsOf(Store) = 'Count'), '');
    var List := Outline.FindType('TList<T>');
    Check('generic class', Assigned(List) and (KindsOf(List) = 'Add'), '');
    var Declarations := '';
    var Routines := '';
    for var Index := 0 to Outline.Root.Count - 1 do
    begin
      var Node := Outline.Root[Index];
      if Node.Kind in [okConst, okVar, okResourceString] then
        Declarations := Declarations + Node.Name + ' ';
      if Node.Kind = okRoutine then
        Routines := Routines + Node.Name + (if Node.InImplementation then '* ' else ' ');
    end;
    Check('const, resourcestring, var', Trim(Declarations) = 'MaxAge Names SHello Default', Declarations);
    Check('routines and bodies', Trim(Routines) = 'Greeting TCustomer.Create* TCustomer.Destroy* TCustomer.Make* TCustomer.GetLabel* Greeting* TList<T>.Add*',
      Routines);
  finally
    Outline.Free;
  end;

  { a half-typed unit still has an outline }
  var Broken := ParseOutline('unit B; interface type TA = class procedure X( ; property ; TB = record F: Integer; end;' +
    ' implementation procedure Y; begin if then end;');
  try
    var BrokenRoutines := '';
    for var Index := 0 to Broken.Root.Count - 1 do
      if Broken.Root[Index].Kind = okRoutine then
        BrokenRoutines := BrokenRoutines + Broken.Root[Index].Name;
    var Dump := '';
    for var Index := 0 to Broken.Root.Count - 1 do
      Dump := Dump + Ord(Broken.Root[Index].Kind).ToString + ':' + Broken.Root[Index].Name + '[' + KindsOf(Broken.Root[Index]) + '] ';
    Check('broken text', Assigned(Broken.FindType('TA')) and (BrokenRoutines = 'Y'), Dump);
  finally
    Broken.Free;
  end;

  { the cache: the same text is parsed once }
  var Cache := TOutlineCache.Create;
  try
    Cache.Outline('a.pas', SampleUnit);
    Cache.Outline('A.PAS', SampleUnit);
    Cache.Outline('a.pas', SampleUnit + ' ');
    Check('cache', Cache.Parses = 2, Cache.Parses.ToString);
  finally
    Cache.Free;
  end;

  { speed: a big text }
  var Big := TStringBuilder.Create;
  try
    for var Copy := 1 to 50 do
      Big.Append(SampleUnit.Replace('unit Sample.Customers;', '').Replace('end.', ''));
    var Started := Now;
    var Large := ParseOutline('unit Big;' + Big.ToString + 'end.');
    var Elapsed := (Now - Started) * MSecsPerDay;
    try
      Check(Format('speed: %d lines in %.0f ms', [Big.ToString.CountChar(#10), Elapsed]), Elapsed < 2000, '');
    finally
      Large.Free;
    end;
  finally
    Big.Free;
  end;
  ExitCode := Failures;
end.
