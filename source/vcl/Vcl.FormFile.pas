unit Vcl.FormFile;

(* Declarative form files (.form): UTF-8 text in the platform's own syntax
  (docs\design\form-file-modernization.md), one property per line, blocks in
  braces:

    format 1

    form CustomerForm: TCustomerForm {
      Caption = "고객 관리"
      Bounds = (0, 0, 800, 600)
      Grid: TGrid {
        Align = alClient
        DataSource = Customers
      }
      SaveButton: TButton {
        Caption = "저장"
        OnClick = SaveClick
      }
    }

  Values: "text" (escapes \" \\ \n \t \u{AC00}; """ blocks span lines),
  numbers, true / false, names (an enumeration value, a component, an event
  handler - the property's type says which), [a, b] sets, (x, y) bundles
  (Bounds, ClientSize), { Name = value } nested objects, [ { .. } { .. } ]
  collections, Margins.Left = 4 paths. // and /* */ are comments.

  The same parser serves two purposes:
  - load: applied to a form instance through RTTI when the form is created;
  - check: validated against class RTTI at build time, without creating
    anything. Every problem the loader would hit at run time - unknown class,
    property, enum value, event handler or component reference - is reported
    as a diagnostic with file, line, column and a stable code, so the build
    fails instead of the running application. *)

interface

uses
  SysUtils, Classes, TypInfo, Vcl.Styles;

type
  TFormDiagnostic = record
    FileName: string;
    Line, Col: Integer;
    Code: string;
    Message: string;
    { LUMI1012 for a component without a field: the field a tool adds to
      FixClass (lumi build --fix) - its name, type and the type's unit }
    FixClass, FixField, FixType, FixUnit: string;
    function ToText: string;
    function ToJson: string;
  end;
  TFormDiagnostics = array of TFormDiagnostic;

  EFormFileError = class(Exception);

{ The form classes of a program or a package: the unit lumi build makes from the project's form files calls it
  (Delphi's RegisterClasses). Each is found by its name (FindClass, a frame a form file places) and --formcheck
  checks it. A form's text is its unit's $R *.form: the resource named as its class, in its class's module. }
procedure RegisterForms(const AClasses: array of TPersistentClass);
{ A form's text given here, not by a resource (tests, a form made in code); AFileName is what diagnostics name }
procedure RegisterFormText(AClass: TClass; const AText, AFileName: string);
{ --formcheck <out.json>: check every registered form, write the diagnostics
  as a JSON array, set ExitCode (0 = clean). Returns True when it handled
  the command line, and the program should then stop. }
function HandleFormCheck: Boolean;
{ What --formcheck does: every registered form checked, the diagnostics written to AReportFile as a JSON array and
  the schema beside it (formschema.json); True when there are none. A host that loaded a package (lumidesign
  packagecheck) checks the package's forms with it. }
function WriteFormCheck(const AReportFile: string): Boolean;
{ Apply the registered definition of AForm's class, if there is one. }
procedure LoadRegisteredForm(AForm: TComponent);
{ Check every registered definition against RTTI. }
function CheckRegisteredForms: TFormDiagnostics;
{ Check one definition text against RTTI (used by tests and tools). }
function CheckFormText(ARootClass: TClass; const AText, AFileName: string): TFormDiagnostics;
{ Where a form file's file("...") values are read: below FormFileBaseDir (the
  program's folder when empty), in the form file's own folder; a form file
  named with a full path looks beside itself. }
var
  FormFileBaseDir: string;
function ResolveFormFile(const AFormFileName, APath: string): string;

{ The syntax of a form file only, no class needed (converted files, editors). }
function CheckFormSyntax(const AText, AFileName: string): TFormDiagnostics;
{ The schema of the form files as JSON: every registered form (class, file,
  base) and every class a form file can name or reach, with its published
  properties (kind, enumeration and set members, the class of an object).
  --formcheck writes it beside its report as formschema.json, for editors
  (completion) and tools. }
function FormSchemaJson: string;
{ Register component classes usable in form files. }
{ ACategory: the palette page they go on (Delphi's RegisterComponents('Standard', ...)); '' none }
procedure RegisterFormClasses(const AClasses: array of TPersistentClass; const ACategory: string = '');
{ The classes RegisterFormClasses registered, in that order (a component palette). }
function RegisteredFormClasses: TArray<TPersistentClass>;
{ the palette page a class was registered on ('' none) }
function FormClassCategory(AClass: TClass): string;
{ a component's palette icon: SVG text (24-unit, currentColor), as Delphi's .dcr bitmaps but vector -
  the design packages register them (dcl*.fpk, the icons in source\vcl\icons) }
procedure RegisterFormClassIcon(AClass: TClass; const ASvg: string);
{ a file $embedstr gave (its bytes, one character each) as text: UTF-8, without a BOM }
function DecodeEmbedded(const AEmbedded: string): string;
{ its SVG ('' none) }
function FormClassIcon(AClass: TClass): string;
{ what a component is for, in a sentence (Delphi's registration has no place for it): the palette's tooltip, the
  design host's listing (lumidesign palette), the IDE's API. A resourcestring, so it follows the language (its
  key Unit.Name in data\lang\<code>.lang). A design package registers it in Register and takes it back in its
  finalization (the string lives in the package) }
procedure RegisterComponentDescription(AClass: TClass; ADescription: PResStringRec);
procedure UnregisterComponentDescription(AClass: TClass);
{ in the current language ('' none) }
function ComponentDescription(AClass: TClass): string;
{ AForm as a form file in the platform's syntax, written the one way: only the
  values that differ from the form its base forms make (a new instance with
  the ancestors' form files applied), Bounds as one bundle, no coordinates an
  Align decides, TabOrder only where it differs from the declaration order,
  properties in declaration order and events last. The same state gives the
  same text. AOriginal: the text the form was loaded from - its comments are
  kept, before (or at the end of) the line of the same component or
  property; a comment whose line is gone goes to the end of the form. }
function SaveFormFile(AForm: TComponent; const AOriginal: string = ''): string;
{ Apply a form file text to AForm (its base forms' files first): what a
  designer reloads after editing. Raises EFormFileError on diagnostics. }
procedure LoadFormText(AForm: TComponent; const AText, AFileName: string);
type
  { A form opened by a design host that does not have its class (an IDE
    has TForm, not the application's TCustomerForm): the file is applied to
    ARoot, an instance of a class the host has, after its base forms' files
    (ABaseTexts, the farthest first). The class name, the extends and the
    event handlers' names are kept and written back by Save - the same text
    the application's own class would save. No class check and no field
    check (the build does those). }
  TDesignedForm = class
  private
    FRoot: TComponent;
    FFormClassName, FBaseClassName, FOriginal, FFileName: string;
    FBaseTexts: TArray<string>;
    FEvents, FBaseEvents: TStringList;
    FInheritedNames: TArray<string>;
    FDiagnostics: TFormDiagnostics;
  public
    constructor Create(ARoot: TComponent; const AText, AFileName: string; const ABaseTexts: array of string);
    destructor Destroy; override;
    { the form file now: only what differs from the base forms, deterministic,
      the original's comments kept }
    function Save: string;
    property Root: TComponent read FRoot;
    property FormClassName: string read FFormClassName;
    property BaseClassName: string read FBaseClassName;
    { Component.Event=Handler, as the files say }
    property Events: TStringList read FEvents;
    { the same, as the base forms alone say (an inherited form's handlers that are its ancestors') }
    property BaseEvents: TStringList read FBaseEvents;
    { the components the base forms make }
    property InheritedNames: TArray<string> read FInheritedNames;
    property Diagnostics: TFormDiagnostics read FDiagnostics;
  end;

{ For a designer: the components a new AFormClass has before its own form
  file (its base forms' and its constructor's) - kept, not deleted; and the
  components of AForm that have no published field of that name (the unit
  needs one: LUMI1012). }
function BaseFormComponentNames(AFormClass: TClass): TStringArray;
function ComponentsWithoutField(AForm: TComponent): TStringArray;

implementation

uses
  Vcl.Base.Graphics, Win32.System.Memory, Win32.System.LibraryLoader, System.Lang;

const
  { the form file format this parser reads (the file's first line: format 1) }
  FormFormatVersion = '1';

{ an event's owner in the design's table: a component's name (Button1.OnClick), a collection item's path
  (Popup1.Items[0].OnClick - SC's menu items); '' none }
function DesignEventPath(AInstance: TObject): string;
begin
  Result := '';
  if AInstance is TComponent then
    Result := TComponent(AInstance).Name
  else if AInstance is TCollectionItem then
    Result := TCollectionItem(AInstance).GetNamePath;
end;

type
  TValueKind =(vkString, vkNumber, vkIdent, vkSet, vkTuple, vkObject, vkCollection, vkFile);

  TPropNode = class
    Name: string;
    Kind: TValueKind;
    Value: string;
    Line, Col: Integer;
    { vkSet, vkTuple, vkCollection: the element values (TPropNode) }
    Items: TList;
    { vkObject: its properties (TPropNode) }
    Props: TList;
    constructor Create;
    destructor Destroy; override;
  end;

  TObjNode = class
    Name, TypeName: string;
    { the root's "extends" type }
    BaseTypeName: string;
    (* "inherited Name { .. }": a component of the base form *)
    IsInherited: Boolean;
    Line, Col: Integer;
    Props: TList;
    Children: TList;
    constructor Create;
    destructor Destroy; override;
  end;

  TFormDef = class
    FormClass: TClass;
    Text, FileName: string;
  end;

  { reaches TComponent.SetParentComponent (protected) }
  TComponentAccess = class(TComponent);

  TFixup = record
    Instance: TObject;
    Prop: PPropInfo;
    Target: string;
    Line, Col: Integer;
  end;

var
  GDefs: TList;
  { the classes RegisterForms registered, in that order }
  GForms: TList;

threadvar
  { while a prototype is made: LoadRegisteredForm applies nothing (the
    writer applies the base forms itself) }
  GMakingPrototype: Boolean;
  { a design load or save in progress (TDesignedForm): events go to GDesignEvents }
  GDesign: TDesignedForm;
  GDesignEvents: TStringList;

function JsonEscape(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9: Result := Result + '\t';
    else
      if C < ' ' then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
end;

function TFormDiagnostic.ToText: string;
begin
  Result := Format('%s(%d,%d) Error: %s %s', [FileName, Line, Col, Code, Message]);
end;

function TFormDiagnostic.ToJson: string;
begin
  Result := Format('{"file":"%s","line":%d,"column":%d,"severity":"error","code":"%s","message":"%s"',
    [JsonEscape(FileName), Line, Col, Code, JsonEscape(Message)]);
  if FixField <> '' then
    Result := Result + Format(',"fix":{"addField":"%s","type":"%s","unit":"%s","class":"%s"}',
      [JsonEscape(FixField), JsonEscape(FixType), JsonEscape(FixUnit), JsonEscape(FixClass)]);
  Result := Result + '}';
end;

constructor TPropNode.Create;
begin
  Items := TList.Create;
  Props := TList.Create;
end;

destructor TPropNode.Destroy;
begin
  for var Index := 0 to Items.Count - 1 do
    TPropNode(Items[Index]).Free;
  for var Index := 0 to Props.Count - 1 do
    TPropNode(Props[Index]).Free;
  Items.Free;
  Props.Free;
  inherited Destroy;
end;

constructor TObjNode.Create;
begin
  Props := TList.Create;
  Children := TList.Create;
end;

destructor TObjNode.Destroy;
begin
  for var Index := 0 to Props.Count - 1 do
    TPropNode(Props[Index]).Free;
  for var Index := 0 to Children.Count - 1 do
    TObjNode(Children[Index]).Free;
  Props.Free;
  Children.Free;
  inherited Destroy;
end;

{ ---- parser ---- }

type
  TTokenKind = (tkEnd, tkName, tkNumber, tkText, tkSymbol);

  TToken = record
    Kind: TTokenKind;
    Text: string;
    Line, Col: Integer;
  end;

  TParser = class
    FileName: string;
    Diags: TFormDiagnostics;
    Source: string;
    Position, Line, Col: Integer;
    Token: TToken;
    procedure Error(ALine, ACol: Integer; const ACode, AMsg: string);
    procedure Advance;
    procedure SkipBlank;
    procedure ReadText;
    procedure Next;
    function IsSymbol(const ASymbol: string): Boolean;
    function IsName(const AName: string): Boolean;
    function Expect(const ASymbol: string): Boolean;
    function ParseValue: TPropNode;
    function ParseObjectValue: TPropNode;
    procedure ParseBlock(ANode: TObjNode);
    function Parse(const AText: string): TObjNode;
  end;

procedure TParser.Error(ALine, ACol: Integer; const ACode, AMsg: string);
begin
  var Count := Length(Diags);
  SetLength(Diags, Count + 1);
  Diags[Count].FileName := FileName;
  Diags[Count].Line := ALine;
  Diags[Count].Col := ACol;
  Diags[Count].Code := ACode;
  Diags[Count].Message := AMsg;
end;

procedure TParser.Advance;
begin
  if (Position <= Length(Source)) and (Source[Position] = #10) then
  begin
    Inc(Line);
    Col := 1;
  end
  else
    Inc(Col);
  Inc(Position);
end;

procedure TParser.SkipBlank;
begin
  while Position <= Length(Source) do
  begin
    var Ch := Source[Position];
    if CharInSet(Ch, [' ', #9, #10, #13, #$FEFF]) then
      Advance
    else if (Ch = '/') and (Position < Length(Source)) and (Source[Position + 1] = '/') then
    begin
      while (Position <= Length(Source)) and (Source[Position] <> #10) do
        Advance;
    end
    else if (Ch = '/') and (Position < Length(Source)) and (Source[Position + 1] = '*') then
    begin
      var StartLine := Line;
      var StartCol := Col;
      Advance;
      Advance;
      while (Position < Length(Source)) and not ((Source[Position] = '*') and (Source[Position + 1] = '/')) do
        Advance;
      if Position >= Length(Source) then
      begin
        Error(StartLine, StartCol, 'LUMI1008', 'comment "/*" has no closing "*/"');
        Position := Length(Source) + 1;
      end
      else
      begin
        Advance;
        Advance;
      end;
    end
    else
      Break;
  end;
end;

{ "text" with escapes, or a """ block: its lines lose the indentation of
  the closing """ }
procedure TParser.ReadText;
begin
  var StartLine := Line;
  var StartCol := Col;
  if Copy(Source, Position, 3) = '"""' then
  begin
    Advance; Advance; Advance;
    var Body := '';
    while (Position <= Length(Source)) and (Copy(Source, Position, 3) <> '"""') do
    begin
      Body := Body + Source[Position];
      Advance;
    end;
    if Position > Length(Source) then
    begin
      Error(StartLine, StartCol, 'LUMI1008', 'text block """ has no closing """');
      Token.Text := Body;
      Exit;
    end;
    Advance; Advance; Advance;
    var BlockLines := Body.Replace(#13, '').Split([#10]);
    { the first line break belongs to the opening """, the last line holds the
      closing one's indentation }
    var Indent := '';
    if Length(BlockLines) > 0 then
    begin
      Indent := BlockLines[High(BlockLines)];
      if Trim(Indent) = '' then
        SetLength(BlockLines, Length(BlockLines) - 1)
      else
        Indent := '';
    end;
    if (Length(BlockLines) > 0) and (Trim(BlockLines[0]) = '') then
      Delete(BlockLines, 0, 1);
    var Joined := '';
    for var Index := 0 to High(BlockLines) do
    begin
      var BlockLine := BlockLines[Index];
      if BlockLine.StartsWith(Indent) then
        BlockLine := Copy(BlockLine, Length(Indent) + 1, MaxInt);
      Joined := Joined + (if Index > 0 then sLineBreak else '') + BlockLine;
    end;
    Token.Text := Joined;
    Exit;
  end;
  Advance;
  var Text := '';
  while (Position <= Length(Source)) and not CharInSet(Source[Position], ['"', #10]) do
  begin
    if (Source[Position] = '\') and (Position < Length(Source)) then
    begin
      var EscapeCol := Col;
      Advance;
      case Source[Position] of
        '"', '\': Text := Text + Source[Position];
        'n': Text := Text + #10;
        't': Text := Text + #9;
        'u':
          begin
            (* \u{AC00} *)
            if (Position < Length(Source)) and (Source[Position + 1] = '{') then
            begin
              Advance;
              var Hex := '';
              while (Position < Length(Source)) and (Source[Position + 1] <> '}') do
              begin
                Advance;
                Hex := Hex + Source[Position];
              end;
              Advance;
              var CodePoint: Integer;
              if TryStrToInt('$' + Hex, CodePoint) and (CodePoint >= 0) and (CodePoint <= $10FFFF) then
                Text := Text + UnicodeString(UCS4String([UCS4Char(CodePoint), 0]))
              else
                Error(Line, EscapeCol, 'LUMI1008', 'invalid character code \u{' + Hex + '}');
            end
            else
              Error(Line, EscapeCol, 'LUMI1008', 'expected \u{hex}');
          end;
      else
        Error(Line, EscapeCol, 'LUMI1008', 'unknown escape \' + Source[Position]);
      end;
      Advance;
      Continue;
    end;
    Text := Text + Source[Position];
    Advance;
  end;
  if (Position > Length(Source)) or (Source[Position] <> '"') then
    Error(StartLine, StartCol, 'LUMI1008', 'unterminated text')
  else
    Advance;
  Token.Text := Text;
end;

procedure TParser.Next;
begin
  SkipBlank;
  Token.Line := Line;
  Token.Col := Col;
  Token.Text := '';
  if Position > Length(Source) then
  begin
    Token.Kind := tkEnd;
    Exit;
  end;
  var Ch := Source[Position];
  if CharInSet(Ch, ['A'..'Z', 'a'..'z', '_']) or (Ord(Ch) > 127) then
  begin
    Token.Kind := tkName;
    { a path or a qualified type: Margins.Left, Vcl.Grid.TGrid }
    while (Position <= Length(Source)) and (CharInSet(Source[Position], ['A'..'Z', 'a'..'z', '0'..'9', '_']) or
      (Ord(Source[Position]) > 127) or ((Source[Position] = '.') and (Position < Length(Source)) and
      CharInSet(Source[Position + 1], ['A'..'Z', 'a'..'z', '_']))) do
    begin
      Token.Text := Token.Text + Source[Position];
      Advance;
    end;
  end
  else if CharInSet(Ch, ['0'..'9', '$']) or ((Ch = '-') and (Position < Length(Source)) and
    CharInSet(Source[Position + 1], ['0'..'9', '$'])) then
  begin
    Token.Kind := tkNumber;
    Token.Text := Ch;
    Advance;
    while (Position <= Length(Source)) and CharInSet(Source[Position], ['0'..'9', '.', 'A'..'F', 'a'..'f', 'x']) do
    begin
      Token.Text := Token.Text + Source[Position];
      Advance;
    end;
  end
  else if Ch = '"' then
  begin
    Token.Kind := tkText;
    ReadText;
  end
  else if CharInSet(Ch, ['{', '}', '[', ']', '(', ')', ':', '=', ',', ';']) then
  begin
    Token.Kind := tkSymbol;
    Token.Text := Ch;
    Advance;
  end
  else
  begin
    Error(Line, Col, 'LUMI1008', 'unexpected character "' + Ch + '"');
    Advance;
    Next;
  end;
end;

function TParser.IsSymbol(const ASymbol: string): Boolean;
begin
  Result := (Token.Kind = tkSymbol) and (Token.Text = ASymbol);
end;

function TParser.IsName(const AName: string): Boolean;
begin
  Result := (Token.Kind = tkName) and (Token.Text = AName);
end;

function TParser.Expect(const ASymbol: string): Boolean;
begin
  Result := IsSymbol(ASymbol);
  if Result then
    Next
  else
    Error(Token.Line, Token.Col, 'LUMI1008', Format('expected "%s"%s', [ASymbol,
      if Token.Kind = tkEnd then ' before the end of the file' else ', found "' + Token.Text + '"']));
end;

(* the { Name = value ... } object value *)
function TParser.ParseObjectValue: TPropNode;
begin
  Result := TPropNode.Create;
  Result.Kind := vkObject;
  Result.Line := Token.Line;
  Result.Col := Token.Col;
  Next;
  while not IsSymbol('}') and (Token.Kind <> tkEnd) do
  begin
    if Token.Kind <> tkName then
    begin
      Error(Token.Line, Token.Col, 'LUMI1008', 'expected "Property = value", found "' + Token.Text + '"');
      Next;
      Continue;
    end;
    var Name := Token.Text;
    var NameLine := Token.Line;
    var NameCol := Token.Col;
    Next;
    if not Expect('=') then
      Continue;
    var Value := ParseValue;
    Value.Name := Name;
    Value.Line := NameLine;
    Value.Col := NameCol;
    Result.Props.Add(Value);
    if IsSymbol(';') or IsSymbol(',') then
      Next;
  end;
  Expect('}');
end;

function TParser.ParseValue: TPropNode;
begin
  Result := TPropNode.Create;
  Result.Line := Token.Line;
  Result.Col := Token.Col;
  case Token.Kind of
    tkText:
      begin
        Result.Kind := vkString;
        Result.Value := Token.Text;
        Next;
      end;
    tkNumber:
      begin
        Result.Kind := vkNumber;
        Result.Value := Token.Text;
        Next;
      end;
    tkName:
      if Token.Text = 'file' then
      begin
        { file("images/logo.png") }
        Result.Kind := vkFile;
        Next;
        if Expect('(') then
        begin
          if Token.Kind = tkText then
          begin
            Result.Value := Token.Text;
            Next;
          end
          else
            Error(Token.Line, Token.Col, 'LUMI1008', 'file(...) takes a quoted path');
          Expect(')');
        end;
      end
      else
      begin
        Result.Kind := vkIdent;
        Result.Value := Token.Text;
        Next;
      end;
    tkSymbol:
      if Token.Text = '[' then
      begin
        (* a set [a, b], or a collection [ { .. } { .. } ] *)
        Result.Kind := vkSet;
        Next;
        while not IsSymbol(']') and (Token.Kind <> tkEnd) do
        begin
          if IsSymbol('{') then
          begin
            Result.Kind := vkCollection;
            Result.Items.Add(ParseObjectValue);
          end
          else
            Result.Items.Add(ParseValue);
          if IsSymbol(',') then
            Next;
        end;
        Expect(']');
      end
      else if Token.Text = '(' then
      begin
        Result.Kind := vkTuple;
        Next;
        while not IsSymbol(')') and (Token.Kind <> tkEnd) do
        begin
          Result.Items.Add(ParseValue);
          if IsSymbol(',') then
            Next
          else
            Break;
        end;
        Expect(')');
      end
      else if Token.Text = '{' then
      begin
        Result.Free;
        Result := ParseObjectValue;
      end
      else
      begin
        Error(Token.Line, Token.Col, 'LUMI1008', 'expected a value, found "' + Token.Text + '"');
        Result.Kind := vkIdent;
        Next;
      end;
  else
    Error(Token.Line, Token.Col, 'LUMI1008', 'expected a value before the end of the file');
    Result.Kind := vkIdent;
  end;
end;

(* a block: Property = value, Name: Type { .. }, inherited Name { .. } *)
procedure TParser.ParseBlock(ANode: TObjNode);
begin
  var OpenLine := Token.Line;
  var OpenCol := Token.Col;
  if not Expect('{') then
    Exit;
  while not IsSymbol('}') do
  begin
    if Token.Kind = tkEnd then
    begin
      Error(OpenLine, OpenCol, 'LUMI1008', Format('"%s" has no closing "}"', [ANode.Name]));
      Exit;
    end;
    if Token.Kind <> tkName then
    begin
      Error(Token.Line, Token.Col, 'LUMI1008', 'expected "Property = value", "Name: Type {" or "inherited Name {", found "' +
        Token.Text + '"');
      Next;
      Continue;
    end;
    var NameLine := Token.Line;
    var NameCol := Token.Col;
    if IsName('inherited') then
    begin
      Next;
      var Child := TObjNode.Create;
      Child.IsInherited := True;
      Child.Name := Token.Text;
      Child.Line := NameLine;
      Child.Col := NameCol;
      ANode.Children.Add(Child);
      if Token.Kind <> tkName then
        Error(Token.Line, Token.Col, 'LUMI1008', 'expected the name of an inherited component')
      else
        Next;
      ParseBlock(Child);
      Continue;
    end;
    var Name := Token.Text;
    Next;
    if IsSymbol(':') then
    begin
      Next;
      var Child := TObjNode.Create;
      Child.Name := Name;
      Child.Line := NameLine;
      Child.Col := NameCol;
      ANode.Children.Add(Child);
      if Token.Kind = tkName then
      begin
        Child.TypeName := Token.Text;
        Next;
      end
      else
        Error(Token.Line, Token.Col, 'LUMI1008', 'expected a component type after "' + Name + ':"');
      ParseBlock(Child);
    end
    else if IsSymbol('=') then
    begin
      Next;
      var Prop := ParseValue;
      Prop.Name := Name;
      Prop.Line := NameLine;
      Prop.Col := NameCol;
      ANode.Props.Add(Prop);
    end
    else
    begin
      Error(Token.Line, Token.Col, 'LUMI1008', Format('expected "=" or ":" after "%s"', [Name]));
      if Token.Kind <> tkEnd then
        Next;
    end;
  end;
  Next;
end;

{ the file: format 1, then form Name: Type [extends Base] and its block }
function TParser.Parse(const AText: string): TObjNode;
begin
  Result := nil;
  Source := AText;
  Position := 1;
  Line := 1;
  Col := 1;
  Next;
  if not IsName('format') then
  begin
    Error(Token.Line, Token.Col, 'LUMI1011', 'a form file starts with "format ' + FormFormatVersion + '"');
    Exit;
  end;
  Next;
  if (Token.Kind <> tkNumber) or (Token.Text <> FormFormatVersion) then
  begin
    Error(Token.Line, Token.Col, 'LUMI1011', Format('form file format "%s" is not supported (this build reads %s)',
      [Token.Text, FormFormatVersion]));
    Exit;
  end;
  Next;
  if not IsName('form') then
  begin
    Error(Token.Line, Token.Col, 'LUMI1008', 'expected "form Name: Type {"');
    Exit;
  end;
  Result := TObjNode.Create;
  Result.Line := Token.Line;
  Result.Col := Token.Col;
  Next;
  if Token.Kind = tkName then
  begin
    Result.Name := Token.Text;
    Next;
  end
  else
    Error(Token.Line, Token.Col, 'LUMI1008', 'expected the form''s name after "form"');
  if Expect(':') then
  begin
    if Token.Kind = tkName then
    begin
      Result.TypeName := Token.Text;
      Next;
    end
    else
      Error(Token.Line, Token.Col, 'LUMI1008', 'expected the form''s type');
  end;
  if IsName('extends') then
  begin
    Next;
    if Token.Kind = tkName then
    begin
      Result.BaseTypeName := Token.Text;
      Next;
    end
    else
      Error(Token.Line, Token.Col, 'LUMI1008', 'expected the base form''s type after "extends"');
  end;
  ParseBlock(Result);
  if Token.Kind <> tkEnd then
    Error(Token.Line, Token.Col, 'LUMI1008', 'unexpected text after the form''s closing "}"');
end;

{ ---- checking and applying ---- }

type
  TWalker = class
    Parser: TParser;
    Apply: Boolean;
    Root: TComponent;
    RootClass: TClass;
    Names: TStringList;
    { the base forms' components: name=type, for inherited blocks }
    BaseComponents: TStringList;
    Fixups: array of TFixup;
    { the components made from the file, in order: csLoading while their properties are read, Loaded at the end
      (as Delphi's reader: a data set's Active waits for its field definitions, a timer's Enabled for its interval) }
    Created: array of TComponent;
    procedure Error(ALine, ACol: Integer; const ACode, AMsg: string);
    procedure CollectNames(ANode: TObjNode);
    { the new components of ANode's tree: name=type }
    procedure AddComponents(ANode: TObjNode; AList: TStringList);
    { an error at the component's own line (the root's when not found) }
    procedure ErrorAt(ARootNode: TObjNode; const AName, ACode, AMsg: string);
    procedure WalkProp(AClass: TClass; AInstance: TObject; AProp: TPropNode; const AName: string);
    procedure WalkProps(AClass: TClass; AInstance: TObject; AProps: TList);
    procedure WalkChildren(AParentInstance: TComponent; ANode: TObjNode);
    procedure ResolveFixups;
  end;

procedure TWalker.Error(ALine, ACol: Integer; const ACode, AMsg: string);
begin
  Parser.Error(ALine, ACol, ACode, AMsg);
end;

procedure TWalker.CollectNames(ANode: TObjNode);
begin
  for var Index := 0 to ANode.Children.Count - 1 do
  begin
    var Child := TObjNode(ANode.Children[Index]);
    { an inherited block names a base form's component, not a new one }
    if not Child.IsInherited then
      if Names.IndexOf(Child.Name) >= 0 then
        Error(Child.Line, Child.Col, 'LUMI1007', 'duplicate component name "' + Child.Name + '"')
      else
        Names.Add(Child.Name);
    CollectNames(Child);
  end;
end;

procedure TWalker.AddComponents(ANode: TObjNode; AList: TStringList);
begin
  for var Index := 0 to ANode.Children.Count - 1 do
  begin
    var Child := TObjNode(ANode.Children[Index]);
    if not Child.IsInherited then
      AList.Values[Child.Name] := Child.TypeName;
    AddComponents(Child, AList);
  end;
end;

procedure TWalker.ErrorAt(ARootNode: TObjNode; const AName, ACode, AMsg: string);

  function Find(ANode: TObjNode): TObjNode;
  begin
    for var Index := 0 to ANode.Children.Count - 1 do
    begin
      var Child := TObjNode(ANode.Children[Index]);
      if SameText(Child.Name, AName) and not Child.IsInherited then
        Exit(Child);
      Result := Find(Child);
      if Assigned(Result) then
        Exit;
    end;
    Result := nil;
  end;

begin
  var Found := Find(ARootNode);
  if Assigned(Found) then
    Error(Found.Line, Found.Col, ACode, AMsg)
  else
    Error(ARootNode.Line, ARootNode.Col, ACode, AMsg);
end;

function KindName(AKind: TTypeKind): string;
begin
  Result := string(GetEnumName(TypeInfo(TTypeKind), Ord(AKind)));
end;

const
  ValueKindNames: array[TValueKind] of string = ('text', 'number', 'name', 'set', 'bundle', 'object', 'collection',
    'file');

{ the published properties a bundle value (x, y, ...) sets, in order }
function BundleProps(AClass: TClass; const AName: string): TArray<string>;
begin
  if SameText(AName, 'Bounds') then
    Result := ['Left', 'Top', 'Width', 'Height']
  else if SameText(AName, 'ClientSize') then
  begin
    if GetPropInfo(AClass, 'ClientWidth') <> nil then
      Result := ['ClientWidth', 'ClientHeight']
    else
      Result := ['Width', 'Height'];
  end
  else
    Result := nil;
end;

procedure TWalker.WalkProps(AClass: TClass; AInstance: TObject; AProps: TList);
begin
  for var Index := 0 to AProps.Count - 1 do
  begin
    var Prop := TPropNode(AProps[Index]);
    WalkProp(AClass, AInstance, Prop, Prop.Name);
  end;
end;

procedure TWalker.WalkProp(AClass: TClass; AInstance: TObject; AProp: TPropNode; const AName: string);
begin
  var Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  var Owner := AClass.ClassName;

  { Margins.Left = 4: the property of the object property }
  var Dot := Pos('.', AName);
  if Dot > 0 then
  begin
    var Head := Copy(AName, 1, Dot - 1);
    var HeadInfo := GetPropInfo(AClass, Head);
    if HeadInfo = nil then
    begin
      Error(AProp.Line, AProp.Col, 'LUMI1002', Format('%s has no published property "%s"', [Owner, Head]));
      Exit;
    end;
    if HeadInfo^.PropType^.Kind <> tkClass then
    begin
      Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s is not an object: "%s" cannot be set',
        [Owner, Head, AName]));
      Exit;
    end;
    var SubInstance: TObject := nil;
    if Apply and Assigned(AInstance) then
      SubInstance := GetObjectProp(AInstance, HeadInfo);
    WalkProp(GetTypeData(HeadInfo^.PropType)^.ClassType, SubInstance, AProp, Copy(AName, Dot + 1, MaxInt));
    Exit;
  end;

  { a non-visual component's place on the design surface: DesignPosition = (x, y) (Delphi's DesignInfo) }
  if SameText(AName, 'DesignPosition') and AClass.InheritsFrom(TComponent) and (GetPropInfo(AClass, 'Left') = nil) then
  begin
    if (AProp.Kind <> vkTuple) or (AProp.Items.Count <> 2) then
    begin
      Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects (x, y)', [Owner, AName]));
      Exit;
    end;
    var PlaceX := StrToIntDef(TPropNode(AProp.Items[0]).Value, 0);
    var PlaceY := StrToIntDef(TPropNode(AProp.Items[1]).Value, 0);
    if Apply and Assigned(AInstance) then
      TComponent(AInstance).DesignInfo := LongInt((PlaceY shl 16) or (PlaceX and $FFFF));
    Exit;
  end;

  { Bounds = (x, y, w, h), ClientSize = (w, h) }
  var Bundle := BundleProps(AClass, AName);
  if Assigned(Bundle) then
  begin
    if (AProp.Kind <> vkTuple) or (AProp.Items.Count <> Length(Bundle)) then
    begin
      Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects (%s)', [Owner, AName,
        string.Join(', ', Bundle)]));
      Exit;
    end;
    for var Index := 0 to High(Bundle) do
      WalkProp(AClass, AInstance, TPropNode(AProp.Items[Index]), Bundle[Index]);
    Exit;
  end;

  var Info := GetPropInfo(AClass, AName);
  if Info = nil then
  begin
    Error(AProp.Line, AProp.Col, 'LUMI1002', Format('%s has no published property "%s"', [Owner, AName]));
    Exit;
  end;
  if AProp.Kind = vkFile then
  begin
    { file("..."): a text, a string list or a picture from a file beside the form }
    var FilePath := ResolveFormFile(Parser.FileName, AProp.Value);
    var TargetClass: TClass := nil;
    if Info^.PropType^.Kind = tkClass then
      TargetClass := GetTypeData(Info^.PropType)^.ClassType;
    var IsText := Info^.PropType^.Kind in [tkSString, tkLString, tkAString, tkUString, tkWString];
    if not IsText and not (Assigned(TargetClass) and (TargetClass.InheritsFrom(TStrings) or TargetClass.InheritsFrom(TPicture))) then
      Error(AProp.Line, AProp.Col, 'LUMI1013', Format('%s.%s: file(...) fills a text, a string list or a picture, not a %s',
        [Owner, AName, KindName(Info^.PropType^.Kind)]))
    else if not FileExists(FilePath) then
      Error(AProp.Line, AProp.Col, 'LUMI1013', Format('%s.%s: no file "%s" (looked for %s)', [Owner, AName, AProp.Value, FilePath]))
    else if Apply and Assigned(AInstance) then
    begin
      var Stream := TFileStream.Create(FilePath, fmOpenRead or fmShareDenyWrite);
      var Bytes: TBytes;
      try
        SetLength(Bytes, Stream.Size);
        if Length(Bytes) > 0 then
          Stream.ReadBuffer(Bytes[0], Length(Bytes));
      finally
        Stream.Free;
      end;
      if TargetClass = nil then
      begin
        var Text := TEncoding.UTF8.GetString(Bytes);
        if Text.StartsWith(#$FEFF) then
          Text := Text.Substring(1);
        SetUnicodeStrProp(AInstance, Info, Text);
      end
      else if TargetClass.InheritsFrom(TPicture) then
        TPicture(GetObjectProp(AInstance, Info)).LoadFromBytes(Bytes, AProp.Value)
      else
        TStrings(GetObjectProp(AInstance, Info)).LoadFromFile(FilePath, TEncoding.UTF8);
    end;
    Exit;
  end;
  var TypeData := Info^.PropType;
  case TypeData^.Kind of
    tkInteger, tkInt64, tkQWord, tkChar, tkWChar:
      begin
        var IntValue: Int64;
        if (AProp.Kind <> vkNumber) or not TryStrToInt64(AProp.Value, IntValue) then
          Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects an integer, got %s %s',
            [Owner, AName, ValueKindNames[AProp.Kind], AProp.Value]))
        else if Apply and Assigned(AInstance) then
          SetInt64Prop(AInstance, Info, IntValue);
      end;
    tkFloat:
      begin
        var FloatValue: Double;
        if (AProp.Kind <> vkNumber) or not TryStrToFloat(AProp.Value, FloatValue, Settings) then
          Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects a number, got %s %s',
            [Owner, AName, ValueKindNames[AProp.Kind], AProp.Value]))
        else if Apply and Assigned(AInstance) then
          SetFloatProp(AInstance, Info, FloatValue);
      end;
    tkBool:
      if (AProp.Kind <> vkIdent) or ((AProp.Value <> 'true') and (AProp.Value <> 'false')) then
        Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects true or false, got %s',
          [Owner, AName, AProp.Value]))
      else if Apply and Assigned(AInstance) then
        SetOrdProp(AInstance, Info, Ord(AProp.Value = 'true'));
    tkEnumeration:
      begin
        var EnumValue := -1;
        if AProp.Kind = vkIdent then
          EnumValue := GetEnumValue(TypeData, AProp.Value);
        if EnumValue < 0 then
        begin
          var Count := GetEnumNameCount(TypeData);
          Error(AProp.Line, AProp.Col, 'LUMI1004', Format('%s.%s: "%s" is not a value of %s (%s .. %s)',
            [Owner, AName, AProp.Value, string(TypeData^.Name), GetEnumName(TypeData, 0),
             GetEnumName(TypeData, Count - 1)]));
        end
        else if Apply and Assigned(AInstance) then
          SetOrdProp(AInstance, Info, EnumValue);
      end;
    tkSet:
      begin
        var ElementType := GetTypeData(TypeData)^.CompType;
        var Mask: Int64 := 0;
        var Valid := AProp.Kind = vkSet;
        if not Valid then
          Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects a set [..], got %s %s',
            [Owner, AName, ValueKindNames[AProp.Kind], AProp.Value]))
        else
          for var Index := 0 to AProp.Items.Count - 1 do
          begin
            var Element := TPropNode(AProp.Items[Index]);
            var Ordinal := if Element.Kind = vkIdent then GetEnumValue(ElementType, Element.Value) else -1;
            if Ordinal < 0 then
            begin
              Error(Element.Line, Element.Col, 'LUMI1004', Format('%s.%s: "%s" is not a value of %s',
                [Owner, AName, Element.Value, string(ElementType^.Name)]));
              Valid := False;
            end
            else
              Mask := Mask or (Int64(1) shl Ordinal);
          end;
        if Valid and Apply and Assigned(AInstance) then
          SetOrdProp(AInstance, Info, Mask);
      end;
    tkSString, tkLString, tkAString, tkUString, tkWString:
      if AProp.Kind <> vkString then
        Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects a quoted text, got %s %s',
          [Owner, AName, ValueKindNames[AProp.Kind], AProp.Value]))
      else if Apply and Assigned(AInstance) then
        SetUnicodeStrProp(AInstance, Info, AProp.Value);
    tkMethod:
      if Assigned(GDesign) then
      begin
        { design: the handler's name is kept, nothing runs }
        if AProp.Kind <> vkIdent then
          Error(AProp.Line, AProp.Col, 'LUMI1005', Format('%s.%s: a handler is a method name', [Owner, AName]))
        else if Assigned(GDesignEvents) and (DesignEventPath(AInstance) <> '') then
          GDesignEvents.Values[DesignEventPath(AInstance) + '.' + AName] := AProp.Value;
      end
      else
      begin
        var Code: Pointer := nil;
        if AProp.Kind = vkIdent then
          Code := RootClass.MethodAddress(ShortString(AProp.Value));
        if Code = nil then
          Error(AProp.Line, AProp.Col, 'LUMI1005', Format('%s.%s: %s has no published method "%s"',
            [Owner, AName, RootClass.ClassName, AProp.Value]))
        else if Apply and Assigned(AInstance) then
        begin
          var Method: TMethod;
          Method.Code := Code;
          Method.Data := Root;
          SetMethodProp(AInstance, Info, Method);
        end;
      end;
    tkClass:
      begin
        var PropClass := GetTypeData(TypeData)^.ClassType;
        case AProp.Kind of
          vkIdent:
            if Names.IndexOf(AProp.Value) < 0 then
              Error(AProp.Line, AProp.Col, 'LUMI1006', Format('%s.%s: no component named "%s" in this form',
                [Owner, AName, AProp.Value]))
            else if Apply and Assigned(AInstance) then
            begin
              var Count := Length(Fixups);
              SetLength(Fixups, Count + 1);
              Fixups[Count].Instance := AInstance;
              Fixups[Count].Prop := Info;
              Fixups[Count].Target := AProp.Value;
              Fixups[Count].Line := AProp.Line;
              Fixups[Count].Col := AProp.Col;
            end;
          vkObject:
            begin
              var SubInstance: TObject := nil;
              if Apply and Assigned(AInstance) then
                SubInstance := GetObjectProp(AInstance, Info);
              WalkProps(PropClass, SubInstance, AProp.Props);
            end;
          vkString:
            { a string list from text: one item per line }
            if not PropClass.InheritsFrom(TStrings) then
              Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects a component name or { .. }, got %s',
                [Owner, AName, ValueKindNames[AProp.Kind]]))
            else if Apply and Assigned(AInstance) then
              TStrings(GetObjectProp(AInstance, Info)).Text := AProp.Value;
          vkCollection:
            if not PropClass.InheritsFrom(TCollection) then
              Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s is not a collection', [Owner, AName]))
            else if Apply and Assigned(AInstance) then
            begin
              var Collection := TCollection(GetObjectProp(AInstance, Info));
              Collection.Clear;
              for var Index := 0 to AProp.Items.Count - 1 do
              begin
                var Item := Collection.Add;
                WalkProps(Item.ClassType, Item, TPropNode(AProp.Items[Index]).Props);
              end;
            end;
        else
          Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s expects a component name or { .. }, got %s',
            [Owner, AName, ValueKindNames[AProp.Kind]]));
        end;
      end;
  else
    Error(AProp.Line, AProp.Col, 'LUMI1003', Format('%s.%s: properties of kind %s cannot be set in a form file',
      [Owner, AName, KindName(TypeData^.Kind)]));
  end;
end;

procedure TWalker.WalkChildren(AParentInstance: TComponent; ANode: TObjNode);
begin
  for var Index := 0 to ANode.Children.Count - 1 do
  begin
    var Child := TObjNode(ANode.Children[Index]);
    if Child.IsInherited then
    begin
      { a component of a base form: its properties changed, children added }
      var BaseIndex := BaseComponents.IndexOfName(Child.Name);
      if BaseIndex < 0 then
      begin
        Error(Child.Line, Child.Col, 'LUMI1014', Format('the base form has no component "%s"', [Child.Name]));
        Continue;
      end;
      var BaseClass := GetClass(BaseComponents.ValueFromIndex[BaseIndex]);
      if BaseClass = nil then
      begin
        Error(Child.Line, Child.Col, 'LUMI1001', Format('unknown component class "%s"',
          [BaseComponents.ValueFromIndex[BaseIndex]]));
        Continue;
      end;
      var BaseComponent: TComponent := nil;
      if Apply then
        BaseComponent := Root.FindComponent(Child.Name);
      WalkProps(BaseClass, BaseComponent, Child.Props);
      WalkChildren(BaseComponent, Child);
      Continue;
    end;
    var ChildClass := GetClass(Child.TypeName);
    if (ChildClass = nil) or not ChildClass.InheritsFrom(TComponent) then
    begin
      Error(Child.Line, Child.Col, 'LUMI1001', Format('unknown component class "%s"', [Child.TypeName]));
      Continue;
    end;
    var Component: TComponent := nil;
    if Apply then
    begin
      Component := TComponentClass(ChildClass).Create(Root);
      Component.Name := Child.Name;
      var Field: ^TComponent := Root.FieldAddress(ShortString(Child.Name));
      if Assigned(Field) then
        Field^ := Component;
      { the parent before csLoading: what Delphi's ReadState does (an action joins its list, which its
        SetParentComponent skips while loading) }
      if Assigned(AParentInstance) then
        TComponentAccess(Component).SetParentComponent(AParentInstance);
      TComponentAccess(Component).Loading;
      Created := Created + [Component];
    end;
    WalkProps(ChildClass, Component, Child.Props);
    WalkChildren(Component, Child);
  end;
end;

procedure TWalker.ResolveFixups;
begin
  for var Index := 0 to High(Fixups) do
  begin
    var Target := Root.FindComponent(Fixups[Index].Target);
    if Target = nil then
      Error(Fixups[Index].Line, Fixups[Index].Col, 'LUMI1006', 'no component named "' + Fixups[Index].Target + '"')
    else
      SetObjectProp(Fixups[Index].Instance, Fixups[Index].Prop, Target);
  end;
end;

{ a resource of AModule as text (UTF-8, no BOM); '' when there is none }
function ResourceText(AModule: HMODULE; const AName: string; AType: PWideChar): string;
begin
  Result := '';
  var Info := FindResourceW(AModule, PWideChar(UnicodeString(AName)), AType);
  if Info = 0 then
    Exit;
  var Data := LockResource(LoadResource(AModule, Info));
  if Data = nil then
    Exit;
  var Bytes: RawByteString;
  SetLength(Bytes, SizeofResource(AModule, Info));
  if Length(Bytes) > 0 then
    Move(Data^, Bytes[1], Length(Bytes));
  SetCodePage(Bytes, CP_UTF8, False);
  Result := UTF8Decode(Bytes);
  if (Result <> '') and (Result[1] = #$FEFF) then
    Delete(Result, 1, 1);
end;

{ AClass's form: one given before (RegisterFormText, a resource read before), else the resource its unit's
  $R *.form linked into its module - named as the class (Delphi's .dfm), its file's name beside it (FORMFILE) }
function FindFormDef(AClass: TClass): TFormDef;
begin
  for var Index := 0 to GDefs.Count - 1 do
    if TFormDef(GDefs[Index]).FormClass = AClass then
      Exit(TFormDef(GDefs[Index]));
  Result := nil;
  if (AClass = nil) or not AClass.InheritsFrom(TComponent) then
    Exit;
  var Module := FindResourceHInstance(FindClassHInstance(AClass));
  if Module = 0 then
    Exit;
  var ResourceName := UpperCase(string(AClass.ClassName));
  var Text := ResourceText(Module, ResourceName, PWideChar(10) { RT_RCDATA });
  if Text = '' then
    Exit;
  Result := TFormDef.Create;
  Result.FormClass := AClass;
  Result.Text := Text;
  Result.FileName := Trim(ResourceText(Module, ResourceName, 'FORMFILE'));
  if Result.FileName = '' then
    Result.FileName := Copy(string(AClass.ClassName), 2, MaxInt) + '.form';
  GDefs.Add(Result);
end;

{ the forms RegisterForms named: read now (a check goes through GDefs) }
procedure LoadRegisteredFormDefs;
begin
  if Assigned(GForms) then
    for var Index := 0 to GForms.Count - 1 do
      FindFormDef(TClass(GForms[Index]));
end;

{ the components the form files of AClass and its ancestors declare: name=type }
procedure AddFormComponents(AClass: TClass; AList: TStringList);

  procedure AddNode(ANode: TObjNode);
  begin
    for var Index := 0 to ANode.Children.Count - 1 do
    begin
      var Child := TObjNode(ANode.Children[Index]);
      if not Child.IsInherited then
        AList.Values[Child.Name] := Child.TypeName;
      AddNode(Child);
    end;
  end;

begin
  var Def := FindFormDef(AClass);
  if Def = nil then
    Exit;
  var Parser := TParser.Create;
  try
    var Node := Parser.Parse(Def.Text);
    try
      if Assigned(Node) then
      begin
        if Node.BaseTypeName <> '' then
          AddFormComponents(AClass.ClassParent, AList);
        AddNode(Node);
      end;
    finally
      Node.Free;
    end;
  finally
    Parser.Free;
  end;
end;

{ the published component fields of AClass and its ancestors: name=class }
procedure AddPublishedFields(AClass: TClass; AList: TStringList);
begin
  var Current := AClass;
  while Assigned(Current) and (Current <> TComponent) do
  begin
    var Table := PVmtFieldTable(PVmt(Current)^.vFieldTable);
    if Assigned(Table) and Assigned(Table^.ClassTab) then
      for var Index := 0 to Table^.Count - 1 do
      begin
        var Entry := Table^.Field[Index];
        var FieldClass := TClass(Pointer(Table^.ClassTab^.ClassRef[Entry^.TypeIndex - 1])^);
        if AList.IndexOfName(string(Entry^.Name)) < 0 then
          AList.Values[string(Entry^.Name)] := FieldClass.ClassName;
      end;
    Current := Current.ClassParent;
  end;
end;

{ ARootClass: the class whose form file AText is (checked against its form
  line); ARoot: the instance it is applied to (a descendant when a derived
  form loads its bases), nil to check only }
function Walk(ARootClass: TClass; ARoot: TComponent; const AText, AFileName: string): TFormDiagnostics;
begin
  var Parser := TParser.Create;
  var Walker := TWalker.Create;
  Walker.Names := TStringList.Create;
  Walker.Names.CaseSensitive := False;
  Walker.BaseComponents := TStringList.Create;
  Walker.BaseComponents.CaseSensitive := False;
  try
    Parser.FileName := AFileName;
    var Node := Parser.Parse(AText);
    try
      if Assigned(Node) then
      begin
        if not Assigned(GDesign) and not SameText(Node.TypeName, string(ARootClass.ClassName)) then
          Parser.Error(Node.Line, Node.Col, 'LUMI1009', Format('the file describes %s but is registered for %s',
            [Node.TypeName, ARootClass.ClassName]));
        Walker.Parser := Parser;
        { extends: the class's own parent, whose form file is there }
        if Assigned(GDesign) and Assigned(ARoot) then
        begin
          { design: the base forms' files are applied already - their components are in ARoot }
          for var Index := 0 to ARoot.ComponentCount - 1 do
            if ARoot.Components[Index].Name <> '' then
            begin
              Walker.BaseComponents.Values[ARoot.Components[Index].Name] := ARoot.Components[Index].ClassName;
              Walker.Names.Add(ARoot.Components[Index].Name);
            end;
        end
        else if Node.BaseTypeName <> '' then
        begin
          var ParentClass := ARootClass.ClassParent;
          if not SameText(string(ParentClass.ClassName), Node.BaseTypeName) then
            Parser.Error(Node.Line, Node.Col, 'LUMI1014', Format('%s extends %s, but its class derives from %s',
              [Node.TypeName, Node.BaseTypeName, ParentClass.ClassName]))
          else if FindFormDef(ParentClass) = nil then
            Parser.Error(Node.Line, Node.Col, 'LUMI1014', Format('%s has no form file to extend', [Node.BaseTypeName]))
          else
          begin
            AddFormComponents(ParentClass, Walker.BaseComponents);
            for var Index := 0 to Walker.BaseComponents.Count - 1 do
              Walker.Names.Add(Walker.BaseComponents.Names[Index]);
          end;
        end;
        Walker.Apply := Assigned(ARoot);
        Walker.Root := ARoot;
        { the form's name, as Delphi's loader sets it }
        if Assigned(ARoot) and ((ARoot.ClassType = ARootClass) or Assigned(GDesign)) and (Node.Name <> '') then
          ARoot.Name := Node.Name;
        { handlers are looked up on the instance's class: a base form's handlers
          are its methods too }
        Walker.RootClass := if Assigned(ARoot) then ARoot.ClassType else ARootClass;
        Walker.CollectNames(Node);
        if Length(Parser.Diags) = 0 then
        begin
          try
            Walker.WalkProps(ARootClass, ARoot, Node.Props);
            Walker.WalkChildren(ARoot, Node);
            if Walker.Apply and (Length(Parser.Diags) = 0) then
              Walker.ResolveFixups;
          finally
            { references resolved: now each component finishes (Delphi's order, the file's) }
            for var Made in Walker.Created do
              TComponentAccess(Made).Loaded;
          end;
        end;
        { one name in two places: the form file's components and the class's
          published fields agree (the last form of the chain only: a base form
          is checked with its own class) }
        if not Assigned(GDesign) and (not Assigned(ARoot) or (ARoot.ClassType = ARootClass)) then
        begin
          var Fields := TStringList.Create;
          var Components := TStringList.Create;
          try
            Fields.CaseSensitive := False;
            Components.CaseSensitive := False;
            AddPublishedFields(ARootClass, Fields);
            Components.AddStrings(Walker.BaseComponents);
            Walker.AddComponents(Node, Components);
            for var Index := 0 to Components.Count - 1 do
            begin
              var Name := Components.Names[Index];
              var FieldIndex := Fields.IndexOfName(Name);
              var ComponentClass := GetClass(Components.ValueFromIndex[Index]);
              if ComponentClass = nil then
                { an unknown class is LUMI1001 already }
              else if FieldIndex < 0 then
              begin
                Walker.ErrorAt(Node, Name, 'LUMI1012', Format('%s has no published field "%s: %s" for the form''s component',
                  [ARootClass.ClassName, Name, Components.ValueFromIndex[Index]]));
                { the fix: that field in the form class }
                var Last := High(Parser.Diags);
                Parser.Diags[Last].FixClass := ARootClass.ClassName;
                Parser.Diags[Last].FixField := Name;
                Parser.Diags[Last].FixType := ComponentClass.ClassName;
                Parser.Diags[Last].FixUnit := ComponentClass.UnitName;
              end
              else if Assigned(ComponentClass) and Assigned(GetClass(Fields.ValueFromIndex[FieldIndex])) and
                not ComponentClass.InheritsFrom(GetClass(Fields.ValueFromIndex[FieldIndex])) then
                Walker.ErrorAt(Node, Name, 'LUMI1012', Format('the field %s.%s is a %s; the form makes a %s',
                  [ARootClass.ClassName, Name, Fields.ValueFromIndex[FieldIndex], Components.ValueFromIndex[Index]]));
            end;
            for var Index := 0 to Fields.Count - 1 do
              if Components.IndexOfName(Fields.Names[Index]) < 0 then
                Parser.Error(Node.Line, Node.Col, 'LUMI1012', Format('the field %s.%s has no component in the form file (it would stay nil)',
                  [ARootClass.ClassName, Fields.Names[Index]]));
          finally
            Components.Free;
            Fields.Free;
          end;
        end;
      end;
    finally
      Node.Free;
    end;
    Result := Parser.Diags;
  finally
    Walker.BaseComponents.Free;
    Walker.Names.Free;
    Walker.Free;
    Parser.Free;
  end;
end;

function DecodeEmbedded(const AEmbedded: string): string;
var
  B: RawByteString;
  I: Integer;
begin
  SetLength(B, Length(AEmbedded));
  for I := 1 to Length(AEmbedded) do
    B[I] := AnsiChar(Ord(AEmbedded[I]) and $FF);
  SetCodePage(B, CP_UTF8, False);
  Result := UTF8Decode(B);
  if (Result <> '') and (Result[1] = #$FEFF) then
    Delete(Result, 1, 1);
end;

procedure RegisterForms(const AClasses: array of TPersistentClass);
begin
  if GForms = nil then
    GForms := TList.Create;
  for var FormClass in AClasses do
  begin
    if GForms.IndexOf(FormClass) < 0 then
      GForms.Add(FormClass);
    if GetClass(FormClass.ClassName) = nil then
      RegisterClass(FormClass);
  end;
end;

procedure RegisterFormText(AClass: TClass; const AText, AFileName: string);
begin
  var Def := TFormDef.Create;
  Def.FormClass := AClass;
  Def.Text := AText;
  if (Def.Text <> '') and (Def.Text[1] = #$FEFF) then
    Delete(Def.Text, 1, 1);
  Def.FileName := AFileName;
  GDefs.Add(Def);
  { a frame's class is named by the form files it is placed on: found by its name }
  if AClass.InheritsFrom(TPersistent) and (GetClass(AClass.ClassName) = nil) then
    RegisterClass(TPersistentClass(AClass));
end;

{ a form and its bases: the base form files first, the class's own last }
procedure LoadRegisteredForm(AForm: TComponent);
begin
  if GMakingPrototype then
    Exit;
  var Chain: TArray<TFormDef> := nil;
  var FormClass := AForm.ClassType;
  while Assigned(FormClass) do
  begin
    var Def := FindFormDef(FormClass);
    if Assigned(Def) then
      Chain := [Def] + Chain;
    FormClass := FormClass.ClassParent;
  end;
  for var Def in Chain do
  begin
    var Diags := Walk(Def.FormClass, AForm, Def.Text, Def.FileName);
    if Length(Diags) > 0 then
    begin
      var Message := '';
      for var Diag in Diags do
        Message := Message + Diag.ToText + LineEnding;
      raise EFormFileError.Create(Message);
    end;
  end;
end;

{ ---- writing (the designer's save) ---- }

{ the base forms' files applied to AForm, its own class's left out }
procedure ApplyBaseForms(AForm: TComponent);
begin
  var Chain: TArray<TFormDef> := nil;
  var FormClass := AForm.ClassType.ClassParent;
  while Assigned(FormClass) do
  begin
    var Def := FindFormDef(FormClass);
    if Assigned(Def) then
      Chain := [Def] + Chain;
    FormClass := FormClass.ClassParent;
  end;
  for var Def in Chain do
  begin
    var Diags := Walk(Def.FormClass, AForm, Def.Text, Def.FileName);
    if Length(Diags) > 0 then
      raise EFormFileError.Create(Diags[0].ToText);
  end;
end;

procedure LoadFormText(AForm: TComponent; const AText, AFileName: string);
begin
  ApplyBaseForms(AForm);
  var Diags := Walk(AForm.ClassType, AForm, AText, AFileName);
  if Length(Diags) > 0 then
  begin
    var Message := '';
    for var Diag in Diags do
      Message := Message + Diag.ToText + LineEnding;
    raise EFormFileError.Create(Message);
  end;
end;

{ "text" with the syntax's escapes (one line) }
function QuoteText(const AText: string): string;
begin
  Result := '"';
  for var Ch in AText do
    case Ch of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: ;
    else
      if Ch < ' ' then
        Result := Result + '\u{' + IntToHex(Ord(Ch), 4) + '}'
      else
        Result := Result + Ch;
    end;
  Result := Result + '"';
end;

type
  TFormWriter = class
    Output: TStringList;
    Root: TComponent;
    function Pad(AIndent: Integer): string;
    function TextLiteral(const AText: string; AIndent: Integer): string;
    function ScalarText(AInstance: TObject; AInfo: PPropInfo; AIndent: Integer): string;
    function SameValue(AInstance, APrototype: TObject; AInfo: PPropInfo): Boolean;
    procedure WriteValueLines(const AName, AValue: string; AIndent: Integer);
    function ObjectLines(AInstance, APrototype: TObject; AIndent: Integer): TArray<string>;
    function CollectionText(ACollection: TCollection; AIndent: Integer): TArray<string>;
    procedure WriteProps(AInstance, APrototype: TObject; AIndent: Integer; AExpectedTabOrder: Integer);
    procedure WriteChildren(AParent: TComponent; APrototypeRoot: TComponent; AIndent: Integer);
  end;

{ a text as the syntax writes it: "..." on one line, a """ block when it has several }
function TFormWriter.TextLiteral(const AText: string; AIndent: Integer): string;
begin
  if Pos(#10, AText) = 0 then
    Exit(QuoteText(AText));
  { the block's lines indented one level past the property }
  Result := '"""';
  for var BlockLine in AText.Replace(#13, '').Split([#10]) do
    Result := Result + #10 + Pad(AIndent + 1) + BlockLine;
  Result := Result + #10 + Pad(AIndent + 1) + '"""';
end;

function TFormWriter.Pad(AIndent: Integer): string;
begin
  Result := StringOfChar(' ', AIndent * 2);
end;

{ the value of a scalar property as the syntax writes it ('' when it cannot be written) }
function TFormWriter.ScalarText(AInstance: TObject; AInfo: PPropInfo; AIndent: Integer): string;
begin
  var Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  var TypeData := AInfo^.PropType;
  case TypeData^.Kind of
    tkInteger, tkChar, tkWChar:
      Result := IntToStr(GetOrdProp(AInstance, AInfo));
    tkInt64, tkQWord:
      Result := IntToStr(GetInt64Prop(AInstance, AInfo));
    tkFloat:
      Result := FloatToStr(GetFloatProp(AInstance, AInfo), Settings);
    tkBool:
      Result := if GetOrdProp(AInstance, AInfo) <> 0 then 'true' else 'false';
    tkEnumeration:
      Result := GetEnumName(TypeData, GetOrdProp(AInstance, AInfo));
    tkSet:
      begin
        var ElementType := GetTypeData(TypeData)^.CompType;
        var Mask := GetOrdProp(AInstance, AInfo);
        var Names := '';
        for var Ordinal := GetTypeData(ElementType)^.MinValue to GetTypeData(ElementType)^.MaxValue do
          if (Ordinal < 64) and (Mask and (Int64(1) shl Ordinal) <> 0) then
            Names := Names + (if Names = '' then '' else ', ') + GetEnumName(ElementType, Ordinal);
        Result := '[' + Names + ']';
      end;
    tkSString, tkLString, tkAString, tkUString, tkWString:
      Result := TextLiteral(GetUnicodeStrProp(AInstance, AInfo), AIndent);
    tkMethod:
      begin
        var Method := GetMethodProp(AInstance, AInfo);
        Result := if Assigned(Method.Code) and Assigned(Root) then string(Root.MethodName(Method.Code)) else '';
      end;
    tkClass:
      begin
        var Value := GetObjectProp(AInstance, AInfo);
        Result := if (Value is TComponent) and (TComponent(Value).Owner = Root) and (TComponent(Value).Name <> '') then
          TComponent(Value).Name else '';
      end;
  else
    Result := '';
  end;
end;

function TFormWriter.SameValue(AInstance, APrototype: TObject; AInfo: PPropInfo): Boolean;
begin
  if not Assigned(APrototype) then
    Exit(False);
  var PrototypeInfo := GetPropInfo(APrototype, string(AInfo^.Name));
  if PrototypeInfo = nil then
    Exit(False);
  { a reference compares by name: the prototype's component is another object }
  if AInfo^.PropType^.Kind = tkClass then
  begin
    var Value := GetObjectProp(AInstance, AInfo);
    var PrototypeValue := GetObjectProp(APrototype, PrototypeInfo);
    if (Value is TComponent) or (PrototypeValue is TComponent) then
      Exit(((Value = nil) and (PrototypeValue = nil)) or ((Value is TComponent) and (PrototypeValue is TComponent) and
        SameText(TComponent(Value).Name, TComponent(PrototypeValue).Name)));
  end;
  if AInfo^.PropType^.Kind = tkMethod then
  begin
    var Method := GetMethodProp(AInstance, AInfo);
    var PrototypeMethod := GetMethodProp(APrototype, PrototypeInfo);
    Exit(Method.Code = PrototypeMethod.Code);
  end;
  Result := ScalarText(AInstance, AInfo, 0) = ScalarText(APrototype, PrototypeInfo, 0);
end;

procedure TFormWriter.WriteValueLines(const AName, AValue: string; AIndent: Integer);
begin
  var ValueLines := AValue.Split([#10]);
  Output.Add(Pad(AIndent) + AName + ' = ' + ValueLines[0]);
  for var Index := 1 to High(ValueLines) do
    Output.Add(ValueLines[Index]);
end;

{ the properties of a nested object that differ from the prototype's, as lines }
function TFormWriter.ObjectLines(AInstance, APrototype: TObject; AIndent: Integer): TArray<string>;
begin
  var Saved := Output;
  Output := TStringList.Create;
  try
    WriteProps(AInstance, APrototype, AIndent, -1);
    Result := Output.ToStringArray;
  finally
    Output.Free;
    Output := Saved;
  end;
end;

{ a collection, every item with the values that differ from a new item's }
function TFormWriter.CollectionText(ACollection: TCollection; AIndent: Integer): TArray<string>;
begin
  Result := nil;
  for var Index := 0 to ACollection.Count - 1 do
  begin
    var Item := ACollection.Items[Index];
    var Fresh := TCollectionItemClass(Item.ClassType).Create(nil);
    try
      Result := Result + [Pad(AIndent) + '{'] + ObjectLines(Item, Fresh, AIndent + 1) + [Pad(AIndent) + '}'];
    finally
      Fresh.Free;
    end;
  end;
end;

procedure TFormWriter.WriteProps(AInstance, APrototype: TObject; AIndent: Integer; AExpectedTabOrder: Integer);
begin
  var List: PPropList := nil;
  { declaration order (FPC sorts by name unless told not to); tkAny: FPC's
    tkProperties leaves the events out }
  var Count := GetPropList(AInstance.ClassInfo, tkAny, nil, False);
  if Count = 0 then
    Exit;
  GetMem(List, Count * SizeOf(PPropInfo));
  try
    GetPropList(AInstance.ClassInfo, tkAny, List, False);
    { the coordinates an Align decides are not written; the others as one Bounds }
    var AlignInfo := GetPropInfo(AInstance, 'Align');
    var AlignName := if Assigned(AlignInfo) and (AlignInfo^.PropType^.Kind = tkEnumeration) then
      GetEnumName(AlignInfo^.PropType, GetOrdProp(AInstance, AlignInfo)) else '';
    var Layout: TArray<string> := nil;
    if SameText(AlignName, 'alClient') then
      Layout := ['Left', 'Top', 'Width', 'Height']
    else if SameText(AlignName, 'alTop') or SameText(AlignName, 'alBottom') then
      Layout := ['Left', 'Top', 'Width']
    else if SameText(AlignName, 'alLeft') or SameText(AlignName, 'alRight') then
      Layout := ['Left', 'Top', 'Height'];
    var BoundsNames: TArray<string> := ['Left', 'Top', 'Width', 'Height'];
    { the form itself: its Left and Top are where its window is (state, not design) }
    if AInstance = Root then
      Layout := Layout + ['Left', 'Top'];
    var HasBounds := (Layout = nil) and Assigned(GetPropInfo(AInstance, 'Left')) and
      Assigned(GetPropInfo(AInstance, 'Top')) and Assigned(GetPropInfo(AInstance, 'Width')) and
      Assigned(GetPropInfo(AInstance, 'Height'));
    var Events := TStringList.Create;
    try
      for var Index := 0 to Count - 1 do
      begin
        var Info := List^[Index];
        var Name := string(Info^.Name);
        { a component's name is its header (Button1: TButton); a collection item's (a field definition's) is a value }
        if SameText(Name, 'Name') and (AInstance is TComponent) then
          Continue;
        var InLayout := False;
        for var LayoutName in Layout do
          if SameText(Name, LayoutName) then
            InLayout := True;
        if InLayout then
          Continue;
        if HasBounds and (SameText(Name, 'Top') or SameText(Name, 'Width') or SameText(Name, 'Height')) then
          Continue;
        if HasBounds and SameText(Name, 'Left') then
        begin
          var Differs := False;
          for var BoundsName in BoundsNames do
            if not SameValue(AInstance, APrototype, GetPropInfo(AInstance, BoundsName)) then
              Differs := True;
          if Differs then
            { integer or floating (a platform control's units are Single) }
            Output.Add(Format('%sBounds = (%s, %s, %s, %s)', [Pad(AIndent),
              ScalarText(AInstance, GetPropInfo(AInstance, 'Left'), 0), ScalarText(AInstance, GetPropInfo(AInstance, 'Top'), 0),
              ScalarText(AInstance, GetPropInfo(AInstance, 'Width'), 0), ScalarText(AInstance, GetPropInfo(AInstance, 'Height'), 0)]));
          Continue;
        end;
        if SameText(Name, 'TabOrder') and (AExpectedTabOrder >= 0) and (Info^.PropType^.Kind in [tkInteger, tkInt64]) and
          (GetOrdProp(AInstance, Info) = AExpectedTabOrder) then
          Continue;
        { the property's stored specifier, as Delphi's writer asks it (SC's Font: not written while it is the
          default one) }
        if not IsStoredProp(AInstance, Info) then
          Continue;
        case Info^.PropType^.Kind of
          tkClass:
            begin
              var Value := GetObjectProp(AInstance, Info);
              var PrototypeValue: TObject := nil;
              if Assigned(APrototype) and Assigned(GetPropInfo(APrototype, Name)) then
                PrototypeValue := GetObjectProp(APrototype, Name);
              if Value is TComponent then
              begin
                if not SameValue(AInstance, APrototype, Info) then
                  Output.Add(Pad(AIndent) + Name + ' = ' + ScalarText(AInstance, Info, AIndent));
              end
              else if Value is TPicture then
              begin
                { a picture is the file it came from }
                var Theirs := if PrototypeValue is TPicture then TPicture(PrototypeValue).SourceName else '';
                if (TPicture(Value).SourceName <> '') and (TPicture(Value).SourceName <> Theirs) then
                  Output.Add(Pad(AIndent) + Name + ' = file(' + QuoteText(TPicture(Value).SourceName) + ')');
              end
              else if Value is TStrings then
              begin
                { a string list is its lines, as a text }
                var Mine := TStrings(Value).Text;
                var Theirs := if PrototypeValue is TStrings then TStrings(PrototypeValue).Text else '';
                if Mine <> Theirs then
                  WriteValueLines(Name, TextLiteral(Mine.TrimRight([#13, #10]), AIndent), AIndent);
              end
              else if Value is TCollection then
              begin
                var Mine := CollectionText(TCollection(Value), AIndent + 1);
                var Theirs: TArray<string> := nil;
                if PrototypeValue is TCollection then
                  Theirs := CollectionText(TCollection(PrototypeValue), AIndent + 1);
                if string.Join(#10, Mine) <> string.Join(#10, Theirs) then
                begin
                  Output.Add(Pad(AIndent) + Name + ' = [');
                  Output.AddStrings(Mine);
                  Output.Add(Pad(AIndent) + ']');
                end;
              end
              else if Value is TPersistent then
              begin
                var Inner := ObjectLines(Value, PrototypeValue, AIndent + 1);
                if Length(Inner) > 0 then
                begin
                  Output.Add(Pad(AIndent) + Name + ' = {');
                  Output.AddStrings(Inner);
                  Output.Add(Pad(AIndent) + '}');
                end;
              end
              else if (Value = nil) and Assigned(PrototypeValue) and (PrototypeValue is TComponent) then
                { a reference cleared: no syntax for nil yet - left as the prototype's }
                ;
            end;
          tkMethod:
            if Assigned(GDesign) then
            begin
              { design: the handlers are names in a table }
              if DesignEventPath(AInstance) <> '' then
              begin
                var Key := DesignEventPath(AInstance) + '.' + Name;
                var Mine := GDesign.FEvents.Values[Key];
                if (Mine <> '') and (Mine <> GDesign.FBaseEvents.Values[Key]) then
                  Events.Add(Pad(AIndent) + Name + ' = ' + Mine);
              end;
            end
            else if not SameValue(AInstance, APrototype, Info) and (ScalarText(AInstance, Info, AIndent) <> '') then
              Events.Add(Pad(AIndent) + Name + ' = ' + ScalarText(AInstance, Info, AIndent));
        else
          if Assigned(Info^.SetProc) and not SameValue(AInstance, APrototype, Info) then
          begin
            var Text := ScalarText(AInstance, Info, AIndent);
            if Text <> '' then
              WriteValueLines(Name, Text, AIndent);
          end;
        end;
      end;
      Output.AddStrings(Events);
    finally
      Events.Free;
    end;
  finally
    FreeMem(List);
  end;
end;

{ the components whose parent is AParent (the root: no parent, or the root),
  in the order the root owns them; a component the base forms made is an
  "inherited" block, written only when it changed or holds new ones }
procedure TFormWriter.WriteChildren(AParent: TComponent; APrototypeRoot: TComponent; AIndent: Integer);
begin
  var TabIndex := 0;
  for var Index := 0 to Root.ComponentCount - 1 do
  begin
    var Component := Root.Components[Index];
    var Parent := Component.GetParentComponent;
    if (Parent <> AParent) and not ((AParent = Root) and (Parent = nil)) then
      Continue;
    var Expected := -1;
    if Assigned(GetPropInfo(Component, 'TabOrder')) then
    begin
      Expected := TabIndex;
      Inc(TabIndex);
    end;
    var Prototype: TComponent := nil;
    if Assigned(APrototypeRoot) and (Component.Name <> '') then
      Prototype := APrototypeRoot.FindComponent(Component.Name);
    if Assigned(Prototype) then
    begin
      var Mark := Output.Count;
      Output.Add(Pad(AIndent) + 'inherited ' + Component.Name + ' {');
      var Before := Output.Count;
      WriteProps(Component, Prototype, AIndent + 1, Expected);
      WriteChildren(Component, APrototypeRoot, AIndent + 1);
      if Output.Count = Before then
        { unchanged: no block }
        while Output.Count > Mark do
          Output.Delete(Output.Count - 1)
      else
        Output.Add(Pad(AIndent) + '}');
      Continue;
    end;
    Output.Add(Pad(AIndent) + Component.Name + ': ' + Component.ClassName + ' {');
    var Fresh := TComponentClass(Component.ClassType).Create(nil);
    try
      WriteProps(Component, Fresh, AIndent + 1, Expected);
    finally
      Fresh.Free;
    end;
    { a non-visual component: where the designer shows it }
    if (GetPropInfo(Component, 'Left') = nil) and (Component.DesignInfo <> 0) then
      Output.Add(Format('%sDesignPosition = (%d, %d)', [Pad(AIndent + 1), Component.DesignInfo and $FFFF,
        (Component.DesignInfo shr 16) and $FFFF]));
    WriteChildren(Component, APrototypeRoot, AIndent + 1);
    Output.Add(Pad(AIndent) + '}');
  end;
end;

{ ---- comments kept on save ----
  Every line of a form file gets a key: the path of the blocks it is in and
  the component or property it starts ("Root/First/Items/#2/Caption"). The
  comments of the original text are attached to the key of the line after
  them (or of their own line, at its end) and put back where the written
  text has the same key. }

type
  TKeyedLine = record
    Key: string;          // '' for a closing brace, a blank line or a comment
    Comment: string;      // a comment line ('' otherwise)
    Trailing: string;     // a comment at the line's end
  end;

{ where a // or /* comment starts outside "...", 0 when there is none }
function CommentStart(const ALine: string): Integer;
begin
  var InText := False;
  var Index := 1;
  while Index <= Length(ALine) do
  begin
    var Ch := ALine[Index];
    if InText then
    begin
      if Ch = '\' then
        Inc(Index)
      else if Ch = '"' then
        InText := False;
    end
    else if Ch = '"' then
      InText := True
    else if (Ch = '/') and (Index < Length(ALine)) and (ALine[Index + 1] in ['/', '*']) then
      Exit(Index);
    Inc(Index);
  end;
  Result := 0;
end;

function KeyLines(const ALines: TArray<string>): TArray<TKeyedLine>;
begin
  SetLength(Result, Length(ALines));
  var Stack := TStringList.Create;
  var ItemCounts := TStringList.Create;   // per open list: items so far
  try
    var InBlock := False;      // inside a """ text
    var InComment := False;    // inside a /* */ over lines
    for var Index := 0 to High(ALines) do
    begin
      Result[Index] := Default(TKeyedLine);
      var Line := Trim(ALines[Index]);
      if InBlock then
      begin
        if Line.EndsWith('"""') then
          InBlock := False;
        Continue;
      end;
      if InComment then
      begin
        Result[Index].Comment := Line;
        if Pos('*/', Line) > 0 then
          InComment := False;
        Continue;
      end;
      if Line.StartsWith('//') or Line.StartsWith('/*') then
      begin
        Result[Index].Comment := Line;
        InComment := Line.StartsWith('/*') and (Pos('*/', Line) = 0);
        Continue;
      end;
      var At := CommentStart(Line);
      if At > 0 then
      begin
        Result[Index].Trailing := Trim(Copy(Line, At, MaxInt));
        Line := Trim(Copy(Line, 1, At - 1));
      end;
      if (Line = '') or Line.StartsWith('format ') then
        Continue;
      if (Line[1] = '}') or (Line[1] = ']') then
      begin
        if Stack.Count > 0 then
          Stack.Delete(Stack.Count - 1);
        Continue;
      end;
      var Path := string.Join('/', Stack.ToStringArray);
      var Name := '';
      var Opens := Line.EndsWith('{') or Line.EndsWith('[');
      if Line = '{' then
      begin
        { an item of a list: its place in it }
        var Count := StrToIntDef(ItemCounts.Values[Path], 0) + 1;
        ItemCounts.Values[Path] := IntToStr(Count);
        Name := '#' + IntToStr(Count);
      end
      else if Line.StartsWith('form ') then
        Name := Trim(Copy(Line, 6, Pos(':', Line) - 6))
      else if Line.StartsWith('inherited ') then
        Name := Trim(Copy(Line, 11, Length(Line) - 11).TrimRight(['{', ' ']))
      else
      begin
        var Equals := Pos('=', Line);
        var Colon := Pos(':', Line);
        if (Equals > 0) and ((Colon = 0) or (Equals < Colon)) then
          Name := Trim(Copy(Line, 1, Equals - 1))
        else if Colon > 0 then
          Name := Trim(Copy(Line, 1, Colon - 1));
        { a """ text: its lines are not keyed }
        if (Equals > 0) and (Trim(Copy(Line, Equals + 1, MaxInt)) = '"""') then
          InBlock := True;
      end;
      Result[Index].Key := Path + '/' + Name;
      if Opens then
        Stack.Add(Name);
    end;
  finally
    ItemCounts.Free;
    Stack.Free;
  end;
end;

function KeepComments(const AOriginal, AWritten: string): string;
begin
  var Original := AOriginal.Replace(#13, '').Split([#10]);
  var Written := AWritten.Replace(#13, '').Split([#10]);
  var OriginalKeys := KeyLines(Original);
  var WrittenKeys := KeyLines(Written);
  { the comments before each key, and at its end }
  var Before := TStringList.Create;
  var After := TStringList.Create;
  var Orphans := TStringList.Create;
  var Output := TStringList.Create;
  try
    var Pending := TStringList.Create;
    try
      for var Index := 0 to High(OriginalKeys) do
      begin
        if OriginalKeys[Index].Comment <> '' then
          Pending.Add(OriginalKeys[Index].Comment)
        else if OriginalKeys[Index].Key <> '' then
        begin
          if Pending.Count > 0 then
            Before.Values[OriginalKeys[Index].Key] := Pending.Text;
          Pending.Clear;
          if OriginalKeys[Index].Trailing <> '' then
            After.Values[OriginalKeys[Index].Key] := OriginalKeys[Index].Trailing;
        end;
      end;
      Orphans.AddStrings(Pending);
    finally
      Pending.Free;
    end;
    { keys the written text no longer has: their comments are orphans }
    var WrittenSet := TStringList.Create;
    try
      WrittenSet.Sorted := True;
      for var Keyed in WrittenKeys do
        if Keyed.Key <> '' then
          WrittenSet.Add(Keyed.Key);
      for var Index := 0 to Before.Count - 1 do
        if WrittenSet.IndexOf(Before.Names[Index]) < 0 then
          Orphans.Text := Orphans.Text + Before.ValueFromIndex[Index];
      for var Index := 0 to After.Count - 1 do
        if WrittenSet.IndexOf(After.Names[Index]) < 0 then
          Orphans.Add(After.ValueFromIndex[Index]);
    finally
      WrittenSet.Free;
    end;
    { the last closing brace of the form: where orphans go }
    var LastBrace := High(Written);
    while (LastBrace > 0) and (Trim(Written[LastBrace]) <> '}') do
      Dec(LastBrace);
    for var Index := 0 to High(Written) do
    begin
      var Line := Written[Index];
      var Indent := Copy(Line, 1, Length(Line) - Length(TrimLeft(Line)));
      if (Index = LastBrace) and (Orphans.Count > 0) then
        for var Orphan in Orphans do
          Output.Add(Indent + '  ' + Orphan);
      var Key := WrittenKeys[Index].Key;
      if Key <> '' then
      begin
        var BeforeIndex := Before.IndexOfName(Key);
        if BeforeIndex >= 0 then
          for var Comment in Before.ValueFromIndex[BeforeIndex].TrimRight([#13, #10]).Split([#10]) do
            Output.Add(Indent + Comment.TrimRight([#13]));
        var AfterIndex := After.IndexOfName(Key);
        if AfterIndex >= 0 then
          Line := Line + ' ' + After.ValueFromIndex[AfterIndex];
      end;
      Output.Add(Line);
    end;
    { Text ends every line; the written text's own last line break is kept by its empty last item }
    Result := string.Join(#10, Output.ToStringArray);
  finally
    Output.Free;
    Orphans.Free;
    After.Free;
    Before.Free;
  end;
end;

{ ---- TDesignedForm ---- }

constructor TDesignedForm.Create(ARoot: TComponent; const AText, AFileName: string; const ABaseTexts: array of string);
begin
  inherited Create;
  FRoot := ARoot;
  FOriginal := AText;
  FFileName := AFileName;
  FBaseTexts := nil;
  for var BaseText in ABaseTexts do
    FBaseTexts := FBaseTexts + [BaseText];
  FEvents := TStringList.Create;
  FBaseEvents := TStringList.Create;
  { the class and the base it names }
  var Parser := TParser.Create;
  try
    Parser.FileName := AFileName;
    var Node := Parser.Parse(AText);
    try
      if Assigned(Node) then
      begin
        FFormClassName := Node.TypeName;
        FBaseClassName := Node.BaseTypeName;
      end;
    finally
      Node.Free;
    end;
    FDiagnostics := Parser.Diags;
  finally
    Parser.Free;
  end;
  if Length(FDiagnostics) > 0 then
    Exit;
  GDesign := Self;
  try
    { the base forms first: what they make is inherited }
    GDesignEvents := FBaseEvents;
    for var BaseText in FBaseTexts do
      FDiagnostics := FDiagnostics + Walk(ARoot.ClassType, ARoot, BaseText, AFileName);
    FInheritedNames := nil;
    for var Index := 0 to ARoot.ComponentCount - 1 do
      if ARoot.Components[Index].Name <> '' then
        FInheritedNames := FInheritedNames + [ARoot.Components[Index].Name];
    FEvents.Assign(FBaseEvents);
    GDesignEvents := FEvents;
    FDiagnostics := FDiagnostics + Walk(ARoot.ClassType, ARoot, AText, AFileName);
  finally
    GDesign := nil;
    GDesignEvents := nil;
  end;
end;

destructor TDesignedForm.Destroy;
begin
  FBaseEvents.Free;
  FEvents.Free;
  inherited Destroy;
end;

function TDesignedForm.Save: string;
begin
  GDesign := Self;
  try
    Result := SaveFormFile(FRoot, FOriginal);
  finally
    GDesign := nil;
    GDesignEvents := nil;
  end;
end;

function BaseFormComponentNames(AFormClass: TClass): TStringArray;begin
  Result := nil;
  GMakingPrototype := True;
  var Prototype: TComponent;
  try
    Prototype := TComponentClass(AFormClass).Create(nil);
  finally
    GMakingPrototype := False;
  end;
  try
    ApplyBaseForms(Prototype);
    for var Index := 0 to Prototype.ComponentCount - 1 do
      if Prototype.Components[Index].Name <> '' then
        Result := Result + [Prototype.Components[Index].Name];
  finally
    Prototype.Free;
  end;
end;

function ComponentsWithoutField(AForm: TComponent): TStringArray;
begin
  Result := nil;
  var Fields := TStringList.Create;
  try
    Fields.CaseSensitive := False;
    AddPublishedFields(AForm.ClassType, Fields);
    for var Index := 0 to AForm.ComponentCount - 1 do
    begin
      var Name := AForm.Components[Index].Name;
      if (Name <> '') and (Fields.IndexOfName(Name) < 0) then
        Result := Result + [Name];
    end;
  finally
    Fields.Free;
  end;
end;

function SaveFormFile(AForm: TComponent; const AOriginal: string): string;
begin
  { the prototype: a new instance with only the base forms' files }
  GMakingPrototype := True;
  var Prototype: TComponent;
  try
    Prototype := TComponentClass(AForm.ClassType).Create(nil);
  finally
    GMakingPrototype := False;
  end;
  var Writer := TFormWriter.Create;
  Writer.Output := TStringList.Create;
  try
    if Assigned(GDesign) then
    begin
      { design: the base forms are texts the host gave; their handlers are known already }
      GDesignEvents := nil;
      for var BaseText in GDesign.FBaseTexts do
        Walk(Prototype.ClassType, Prototype, BaseText, GDesign.FFileName);
    end
    else
      ApplyBaseForms(Prototype);
    Writer.Root := AForm;
    Writer.Output.Add('format ' + FormFormatVersion);
    Writer.Output.Add('');
    var Header := 'form ' + AForm.Name + ': ' + AForm.ClassName;
    if Assigned(GDesign) then
    begin
      Header := 'form ' + AForm.Name + ': ' + GDesign.FFormClassName;
      if GDesign.FBaseClassName <> '' then
        Header := Header + ' extends ' + GDesign.FBaseClassName;
    end
    else if Assigned(AForm.ClassType.ClassParent) and Assigned(FindFormDef(AForm.ClassType.ClassParent)) then
      Header := Header + ' extends ' + AForm.ClassType.ClassParent.ClassName;
    Writer.Output.Add(Header + ' {');
    Writer.WriteProps(AForm, Prototype, 1, -1);
    Writer.WriteChildren(AForm, Prototype, 1);
    Writer.Output.Add('}');
    Writer.Output.LineBreak := #10;
    Result := Writer.Output.Text;
    if AOriginal <> '' then
      Result := KeepComments(AOriginal, Result);
  finally
    Writer.Output.Free;
    Writer.Free;
    Prototype.Free;
  end;
end;
function ResolveFormFile(const AFormFileName, APath: string): string;
begin
  var Base := ExtractFilePath(AFormFileName);
  if not ((Length(Base) > 1) and ((Base[2] = ':') or Base.StartsWith('\\'))) then
    Base := IncludeTrailingPathDelimiter(if FormFileBaseDir <> '' then FormFileBaseDir else ExtractFilePath(ParamStr(0))) + Base;
  Result := ExpandFileName(IncludeTrailingPathDelimiter(Base) + APath.Replace('/', PathDelim));
end;

function CheckFormSyntax(const AText, AFileName: string): TFormDiagnostics;
begin
  var Parser := TParser.Create;
  try
    Parser.FileName := AFileName;
    Parser.Parse(AText).Free;
    Result := Parser.Diags;
  finally
    Parser.Free;
  end;
end;

function CheckFormText(ARootClass: TClass; const AText, AFileName: string): TFormDiagnostics;
begin
  Result := Walk(ARootClass, nil, AText, AFileName);
end;

{ ---- style sheets (Vcl.Styles), checked with the forms ---- }

{ A type selector names a control class: a registered class or form class,
  or one of their ancestors (Button, Form, Control). }
function StyleTypeKnown(const AName: string): Boolean;
var
  I: Integer;
  C: TClass;
begin
  if (GetClass('T' + AName) <> nil) or SameText(AName, 'Control') or SameText(AName, 'WinControl') or
    SameText(AName, 'Form') then
    Exit(True);
  for I := 0 to GDefs.Count - 1 do
  begin
    C := TFormDef(GDefs[I]).FormClass;
    while Assigned(C) do
    begin
      if SameText(string(C.ClassName), 'T' + AName) then
        Exit(True);
      C := C.ClassParent;
    end;
  end;
  Result := False;
end;

procedure AddComponentNames(ANode: TObjNode; var ANames: TStringArray);
begin
  for var Index := 0 to ANode.Children.Count - 1 do
  begin
    var Child := TObjNode(ANode.Children[Index]);
    SetLength(ANames, Length(ANames) + 1);
    ANames[High(ANames)] := Child.Name;
    AddComponentNames(Child, ANames);
  end;
end;

{ The component names a form file declares (the #name selectors of its sheet). }
function StyleFormNames(AFormClass: TClass): TStringArray;
begin
  Result := nil;
  for var Index := 0 to GDefs.Count - 1 do
    if AFormClass.InheritsFrom(TFormDef(GDefs[Index]).FormClass) then
    begin
      var Parser := TParser.Create;
      try
        var Node := Parser.Parse(TFormDef(GDefs[Index]).Text);
        try
          if Assigned(Node) then
            AddComponentNames(Node, Result);
        finally
          Node.Free;
        end;
      finally
        Parser.Free;
      end;
    end;
end;

function CheckRegisteredForms: TFormDiagnostics;
var
  I, J, N: Integer;
  D: TFormDef;
  Part: TFormDiagnostics;
  Styles: TStyleDiagnostics;
begin
  Result := nil;
  LoadRegisteredFormDefs;
  for I := 0 to GDefs.Count - 1 do
  begin
    D := TFormDef(GDefs[I]);
    Part := CheckFormText(D.FormClass, D.Text, D.FileName);
    N := Length(Result);
    SetLength(Result, N + Length(Part));
    for J := 0 to High(Part) do
      Result[N + J] := Part[J];
  end;
  Styles := CheckStyles(StyleTypeKnown, StyleFormNames);
  N := Length(Result);
  SetLength(Result, N + Length(Styles));
  for J := 0 to High(Styles) do
  begin
    Result[N + J].FileName := Styles[J].FileName;
    Result[N + J].Line := Styles[J].Line;
    Result[N + J].Col := Styles[J].Col;
    Result[N + J].Code := Styles[J].Code;
    Result[N + J].Message := Styles[J].Message;
  end;
end;

function WriteFormCheck(const AReportFile: string): Boolean;
begin
  var Diags := CheckRegisteredForms;
  var Output := TStringList.Create;
  try
    Output.Add('[');
    for var Index := 0 to High(Diags) do
      Output.Add('  ' + Diags[Index].ToJson + (if Index < High(Diags) then ',' else ''));
    Output.Add(']');
    Output.WriteBOM := False;
    Output.SaveToFile(AReportFile, TEncoding.UTF8);
    { the schema beside the report: what an editor completes form files with }
    Output.Text := FormSchemaJson;
    Output.SaveToFile(ExtractFilePath(ExpandFileName(AReportFile)) + 'formschema.json', TEncoding.UTF8);
  finally
    Output.Free;
  end;
  Result := Length(Diags) = 0;
end;

function HandleFormCheck: Boolean;
begin
  Result := False;
  for var Index := 1 to ParamCount do
    if ParamStr(Index) = '--formcheck' then
    begin
      Result := True;
      ExitCode := if WriteFormCheck(ParamStr(ParamCount)) then 0 else 1;
      Exit;
    end;
end;

var
  GFormClasses: TList;

var
  GFormClassCategories: TStringList;
  GFormClassIconTexts: TArray<string>;

procedure RegisterFormClasses(const AClasses: array of TPersistentClass; const ACategory: string);
var
  C: TPersistentClass;
begin
  if GFormClasses = nil then
    GFormClasses := TList.Create;
  if GFormClassCategories = nil then
    GFormClassCategories := TStringList.Create;
  for C in AClasses do
  begin
    if GetClass(string(C.ClassName)) = nil then
      RegisterClass(C);
    if GFormClasses.IndexOf(C) < 0 then
      GFormClasses.Add(C);
    if ACategory <> '' then
      GFormClassCategories.Values[string(C.ClassName)] := ACategory;
  end;
end;

procedure RegisterFormClassIcon(AClass: TClass; const ASvg: string);
begin
  { name #0 text (an SVG holds '=' and line breaks: not a Values pair); the last one wins }
  GFormClassIconTexts := GFormClassIconTexts + [string(AClass.ClassName) + #0 + ASvg];
end;

var
  { class name -> its description's resourcestring (Objects) }
  GComponentDescriptions: TStringList;

procedure RegisterComponentDescription(AClass: TClass; ADescription: PResStringRec);
begin
  if (AClass = nil) or (ADescription = nil) then
    Exit;
  if GComponentDescriptions = nil then
  begin
    GComponentDescriptions := TStringList.Create;
    GComponentDescriptions.CaseSensitive := False;
  end;
  var Index := GComponentDescriptions.IndexOf(AClass.ClassName);
  if Index < 0 then
    GComponentDescriptions.AddObject(AClass.ClassName, TObject(ADescription))
  else
    GComponentDescriptions.Objects[Index] := TObject(ADescription);
end;

procedure UnregisterComponentDescription(AClass: TClass);
begin
  if (AClass = nil) or (GComponentDescriptions = nil) then
    Exit;
  var Index := GComponentDescriptions.IndexOf(AClass.ClassName);
  if Index >= 0 then
    GComponentDescriptions.Delete(Index);
end;

function ComponentDescription(AClass: TClass): string;
begin
  Result := '';
  if (AClass = nil) or (GComponentDescriptions = nil) then
    Exit;
  var Index := GComponentDescriptions.IndexOf(AClass.ClassName);
  if Index >= 0 then
    Result := SRes(PResStringRec(GComponentDescriptions.Objects[Index]));
end;

function FormClassIcon(AClass: TClass): string;
begin
  Result := '';
  if AClass = nil then
    Exit;
  var Key := string(AClass.ClassName) + #0;
  for var Index := High(GFormClassIconTexts) downto 0 do
    if GFormClassIconTexts[Index].StartsWith(Key) then
      Exit(Copy(GFormClassIconTexts[Index], Length(Key) + 1, MaxInt));
end;

function FormClassCategory(AClass: TClass): string;
begin
  Result := if Assigned(GFormClassCategories) and Assigned(AClass) then
    GFormClassCategories.Values[string(AClass.ClassName)] else '';
end;

function RegisteredFormClasses: TArray<TPersistentClass>;
begin
  Result := nil;
  if Assigned(GFormClasses) then
    for var Index := 0 to GFormClasses.Count - 1 do
      Result := Result + [TPersistentClass(GFormClasses[Index])];
end;

{ the classes a form file can name or reach, by name }
procedure AddSchemaClass(AClass: TClass; AClasses: TStringList);
begin
  if (AClass = nil) or not AClass.InheritsFrom(TPersistent) or (AClasses.IndexOf(AClass.ClassName) >= 0) then
    Exit;
  AClasses.AddObject(AClass.ClassName, TObject(AClass));
  { the component fields of a form class }
  var Current := AClass;
  while Assigned(Current) and (Current <> TComponent) do
  begin
    var Table := PVmtFieldTable(PVmt(Current)^.vFieldTable);
    if Assigned(Table) and Assigned(Table^.ClassTab) then
      for var Index := 0 to Table^.ClassTab^.Count - 1 do
        AddSchemaClass(TClass(Pointer(Table^.ClassTab^.ClassRef[Index])^), AClasses);
    Current := Current.ClassParent;
  end;
  { the classes of its object properties }
  var Count := GetPropList(AClass.ClassInfo, tkAny, nil, False);
  if Count = 0 then
    Exit;
  var List: PPropList;
  GetMem(List, Count * SizeOf(PPropInfo));
  try
    GetPropList(AClass.ClassInfo, tkAny, List, False);
    for var Index := 0 to Count - 1 do
      if List^[Index]^.PropType^.Kind = tkClass then
        AddSchemaClass(GetTypeData(List^[Index]^.PropType)^.ClassType, AClasses);
  finally
    FreeMem(List);
  end;
end;

function MemberNames(ATypeInfo: PTypeInfo): string;
begin
  Result := '';
  var Data := GetTypeData(ATypeInfo);
  for var Ordinal := Data^.MinValue to Data^.MaxValue do
    Result := Result + (if Result = '' then '' else ',') + '"' + JsonEscape(GetEnumName(ATypeInfo, Ordinal)) + '"';
end;

function PropSchemaJson(AInfo: PPropInfo): string;
begin
  var TypeInfo := AInfo^.PropType;
  var Kind := '';
  var Extra := '';
  case TypeInfo^.Kind of
    tkInteger, tkInt64, tkQWord, tkChar, tkWChar: Kind := 'integer';
    tkFloat: Kind := 'number';
    tkBool: Kind := 'boolean';
    tkSString, tkLString, tkAString, tkUString, tkWString: Kind := 'text';
    tkEnumeration:
      begin
        Kind := 'enum';
        Extra := ',"values":[' + MemberNames(TypeInfo) + ']';
      end;
    tkSet:
      begin
        Kind := 'set';
        Extra := ',"values":[' + MemberNames(GetTypeData(TypeInfo)^.CompType) + ']';
      end;
    tkMethod: Kind := 'event';
    tkClass:
      begin
        var PropClass := GetTypeData(TypeInfo)^.ClassType;
        if PropClass.InheritsFrom(TComponent) then
          Kind := 'reference'
        else if PropClass.InheritsFrom(TCollection) then
          Kind := 'collection'
        else if PropClass.InheritsFrom(TStrings) then
          Kind := 'lines'
        else if PropClass.InheritsFrom(TPicture) then
          Kind := 'picture'
        else
          Kind := 'object';
        Extra := ',"class":"' + JsonEscape(PropClass.ClassName) + '"';
      end;
  else
    Kind := 'other';
  end;
  Result := '{"name":"' + JsonEscape(string(AInfo^.Name)) + '","kind":"' + Kind + '"' + Extra + '}';
end;

function FormSchemaJson: string;
begin
  var Classes := TStringList.Create;
  var Output := TStringList.Create;
  try
    Classes.Sorted := True;
    Classes.CaseSensitive := False;
    if Assigned(GFormClasses) then
      for var Index := 0 to GFormClasses.Count - 1 do
        AddSchemaClass(TClass(GFormClasses[Index]), Classes);
    LoadRegisteredFormDefs;
    Output.Add('{"format":1,"forms":[');
    if Assigned(GDefs) then
      for var Index := 0 to GDefs.Count - 1 do
      begin
        var Def := TFormDef(GDefs[Index]);
        AddSchemaClass(Def.FormClass, Classes);
        var BaseName := if Assigned(Def.FormClass.ClassParent) then Def.FormClass.ClassParent.ClassName else '';
        { its component fields (name: class), the base forms' too: what an inherited block is }
        var Fields := TStringList.Create;
        var FieldsJson := '';
        try
          AddPublishedFields(Def.FormClass, Fields);
          for var FieldIndex := 0 to Fields.Count - 1 do
            FieldsJson := FieldsJson + (if FieldsJson = '' then '' else ',') + '"' + JsonEscape(Fields.Names[FieldIndex]) +
              '":"' + JsonEscape(Fields.ValueFromIndex[FieldIndex]) + '"';
        finally
          Fields.Free;
        end;
        Output.Add(Format('  {"class":"%s","file":"%s","base":"%s","fields":{%s}}%s', [JsonEscape(Def.FormClass.ClassName),
          JsonEscape(Def.FileName), JsonEscape(BaseName), FieldsJson, if Index < GDefs.Count - 1 then ',' else '']));
      end;
    Output.Add('],"classes":{');
    for var Index := 0 to Classes.Count - 1 do
    begin
      var SchemaClass := TClass(Classes.Objects[Index]);
      var Props := '';
      var Count := GetPropList(SchemaClass.ClassInfo, tkAny, nil, False);
      if Count > 0 then
      begin
        var List: PPropList;
        GetMem(List, Count * SizeOf(PPropInfo));
        try
          GetPropList(SchemaClass.ClassInfo, tkAny, List, False);
          for var PropIndex := 0 to Count - 1 do
            Props := Props + (if Props = '' then '' else ',') + PropSchemaJson(List^[PropIndex]);
        finally
          FreeMem(List);
        end;
      end;
      var ParentName := if Assigned(SchemaClass.ClassParent) then SchemaClass.ClassParent.ClassName else '';
      Output.Add(Format('  "%s":{"parent":"%s","component":%s,"props":[%s]}%s', [JsonEscape(SchemaClass.ClassName),
        JsonEscape(ParentName), if SchemaClass.InheritsFrom(TComponent) then 'true' else 'false', Props,
        if Index < Classes.Count - 1 then ',' else '']));
    end;
    Output.Add('}}');
    Output.LineBreak := #10;
    Result := Output.Text;
  finally
    Output.Free;
    Classes.Free;
  end;
end;

var
  I: Integer;

{ a package going (UnloadPackage): its classes off the palette's list and its form definitions dropped - they
  point into its image (an IDE's Install Packages removes one this way) }
function InModule(APointer: Pointer; AModule: HMODULE): Boolean;
var
  Info: MEMORY_BASIC_INFORMATION;
begin
  if VirtualQuery(APointer, @Info, SizeOf(Info)) <> SizeOf(Info) then
    Exit(True);
  Result := (HMODULE(Info.AllocationBase) = AModule) or (Info.State <> MEM_COMMIT);
end;

procedure FormFileModuleUnload(AModule: HMODULE);
begin
  if Assigned(GFormClasses) then
    for var Index := GFormClasses.Count - 1 downto 0 do
      if InModule(GFormClasses[Index], AModule) then
        GFormClasses.Delete(Index);
  if Assigned(GForms) then
    for var Index := GForms.Count - 1 downto 0 do
      if InModule(GForms[Index], AModule) then
        GForms.Delete(Index);
  for var Index := GDefs.Count - 1 downto 0 do
    if InModule(TFormDef(GDefs[Index]).FormClass, AModule) then
    begin
      TFormDef(GDefs[Index]).Free;
      GDefs.Delete(Index);
    end;
end;

initialization
  GDefs := TList.Create;
  AddModuleUnloadProc(FormFileModuleUnload);

finalization
  RemoveModuleUnloadProc(FormFileModuleUnload);
  for I := 0 to GDefs.Count - 1 do
    TFormDef(GDefs[I]).Free;
  GDefs.Free;
  GForms.Free;
  GFormClassCategories.Free;
  GComponentDescriptions.Free;

end.
