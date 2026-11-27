unit UI.FormFile;

{ Declarative form files (.form): UTF-8 text, one component per `object`
  block, one property per line.

    object CustomerForm: TCustomerForm
      Caption = '고객 관리'
      Width = 800
      object Grid: TGrid
        Align = alClient
        DataSource = Customers
      end
      object SaveButton: TButton
        Caption = '저장'
        OnClick = SaveClick
      end
    end

  The same parser serves two purposes:
  - load: applied to a form instance through RTTI when the form is created;
  - check: validated against class RTTI at build time, without creating
    anything. Every problem the loader would hit at run time - unknown class,
    property, enum value, event handler or component reference - is reported
    as a diagnostic with file, line, column and a stable code, so the build
    fails instead of the running application. }

interface

uses
  SysUtils, Classes, TypInfo, UI.Styles;

type
  TFormDiagnostic = record
    FileName: string;
    Line, Col: Integer;
    Code: string;
    Message: string;
    function ToText: string;
    function ToJson: string;
  end;
  TFormDiagnostics = array of TFormDiagnostic;

  EFormFileError = class(Exception);

{ Called from a form unit's initialization with the form file embedded by
  the $embedstr directive (two-argument form). $embedstr keeps the file's bytes one
  character per byte; they are decoded from UTF-8 here. }
procedure RegisterFormDef(AClass: TClass; const AEmbedded, AFileName: string);
{ --formcheck <out.json>: check every registered form, write the diagnostics
  as a JSON array, set ExitCode (0 = clean). Returns True when it handled
  the command line, and the program should then stop. }
function HandleFormCheck: Boolean;
{ Apply the registered definition of AForm's class, if there is one. }
procedure LoadRegisteredForm(AForm: TComponent);
{ Check every registered definition against RTTI. }
function CheckRegisteredForms: TFormDiagnostics;
{ Check one definition text against RTTI (used by tests and tools). }
function CheckFormText(ARootClass: TClass; const AText, AFileName: string): TFormDiagnostics;
{ Register component classes usable in form files. }
procedure RegisterFormClasses(const AClasses: array of TPersistentClass);

implementation

type
  TValueKind = (vkString, vkNumber, vkIdent);

  TPropNode = class
    Name: string;
    Kind: TValueKind;
    Value: string;
    Line, Col: Integer;
  end;

  TObjNode = class
    Name, TypeName: string;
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
  Result := Format('{"file":"%s","line":%d,"column":%d,"severity":"error","code":"%s","message":"%s"}',
    [JsonEscape(FileName), Line, Col, Code, JsonEscape(Message)]);
end;

constructor TObjNode.Create;
begin
  Props := TList.Create;
  Children := TList.Create;
end;

destructor TObjNode.Destroy;
var
  I: Integer;
begin
  for I := 0 to Props.Count - 1 do TPropNode(Props[I]).Free;
  for I := 0 to Children.Count - 1 do TObjNode(Children[I]).Free;
  Props.Free;
  Children.Free;
  inherited Destroy;
end;

{ ---- parser ---- }

type
  TParser = class
    Lines: TStringList;
    FileName: string;
    Diags: TFormDiagnostics;
    LineNo: Integer;
    procedure Error(ALine, ACol: Integer; const ACode, AMsg: string);
    function ParseObject(const AHeader: string; ALine, ACol: Integer): TObjNode;
    function Parse(const AText: string): TObjNode;
  end;

procedure TParser.Error(ALine, ACol: Integer; const ACode, AMsg: string);
var
  N: Integer;
begin
  N := Length(Diags);
  SetLength(Diags, N + 1);
  Diags[N].FileName := FileName;
  Diags[N].Line := ALine;
  Diags[N].Col := ACol;
  Diags[N].Code := ACode;
  Diags[N].Message := AMsg;
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_', '.']);
end;

function TParser.ParseObject(const AHeader: string; ALine, ACol: Integer): TObjNode;
var
  P: Integer;
  S, T, Name, Val: string;
  Prop: TPropNode;
  Indent, I: Integer;
begin
  Result := TObjNode.Create;
  Result.Line := ALine;
  Result.Col := ACol;
  { header: object Name: ClassName }
  S := Trim(Copy(AHeader, 7, MaxInt));
  P := Pos(':', S);
  if P = 0 then
    Error(ALine, ACol, 'LUMI1008', 'expected "object Name: ClassName"')
  else
  begin
    Result.Name := Trim(Copy(S, 1, P - 1));
    Result.TypeName := Trim(Copy(S, P + 1, MaxInt));
  end;
  while LineNo < Lines.Count do
  begin
    S := Lines[LineNo];
    Inc(LineNo);
    T := Trim(S);
    Indent := 1;
    while (Indent <= Length(S)) and CharInSet(S[Indent], [' ', #9]) do Inc(Indent);
    if (T = '') or T.StartsWith('//') then
      Continue;
    if SameText(T, 'end') then
      Exit;
    if T.StartsWith('object ') then
    begin
      Result.Children.Add(ParseObject(T, LineNo, Indent));
      Continue;
    end;
    P := Pos('=', T);
    if P = 0 then
    begin
      Error(LineNo, Indent, 'LUMI1008', 'expected "Property = Value", "object" or "end"');
      Continue;
    end;
    Name := Trim(Copy(T, 1, P - 1));
    Val := Trim(Copy(T, P + 1, MaxInt));
    Prop := TPropNode.Create;
    Prop.Name := Name;
    Prop.Line := LineNo;
    Prop.Col := Indent;
    if (Val <> '') and (Val[1] = '''') then
    begin
      { string literal, '' is a quote }
      Prop.Kind := vkString;
      Prop.Value := '';
      I := 2;
      while I <= Length(Val) do
      begin
        if Val[I] = '''' then
        begin
          if (I < Length(Val)) and (Val[I + 1] = '''') then
          begin
            Prop.Value := Prop.Value + '''';
            Inc(I, 2);
            Continue;
          end;
          Break;
        end;
        Prop.Value := Prop.Value + Val[I];
        Inc(I);
      end;
      if I > Length(Val) then
        Error(LineNo, Indent + P + 1, 'LUMI1008', 'unterminated string');
    end
    else if (Val <> '') and CharInSet(Val[1], ['0'..'9', '-', '$']) then
    begin
      Prop.Kind := vkNumber;
      Prop.Value := Val;
    end
    else
    begin
      Prop.Kind := vkIdent;
      Prop.Value := Val;
      for I := 1 to Length(Val) do
        if not IsIdentChar(Val[I]) then
        begin
          Error(LineNo, Indent + P + 1, 'LUMI1008', 'invalid value "' + Val + '"');
          Break;
        end;
    end;
    Result.Props.Add(Prop);
  end;
  Error(ALine, ACol, 'LUMI1008', 'object "' + Result.Name + '" has no matching "end"');
end;

function TParser.Parse(const AText: string): TObjNode;
var
  T: string;
begin
  Result := nil;
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    LineNo := 0;
    while LineNo < Lines.Count do
    begin
      T := Trim(Lines[LineNo]);
      Inc(LineNo);
      if (T = '') or T.StartsWith('//') then
        Continue;
      if not T.StartsWith('object ') then
      begin
        Error(LineNo, 1, 'LUMI1008', 'a form file starts with "object Name: ClassName"');
        Exit;
      end;
      Result := ParseObject(T, LineNo, 1);
      Break;
    end;
  finally
    Lines.Free;
  end;
end;

{ ---- checking and applying ---- }

type
  TWalker = class
    Parser: TParser;
    Apply: Boolean;
    Root: TComponent;
    RootClass: TClass;
    Names: TStringList;
    Fixups: array of TFixup;
    procedure Error(ALine, ACol: Integer; const ACode, AMsg: string);
    procedure CollectNames(ANode: TObjNode);
    procedure WalkProps(AClass: TClass; AInstance: TObject; ANode: TObjNode);
    procedure WalkChildren(AParentInstance: TComponent; ANode: TObjNode);
    procedure ResolveFixups;
  end;

procedure TWalker.Error(ALine, ACol: Integer; const ACode, AMsg: string);
begin
  Parser.Error(ALine, ACol, ACode, AMsg);
end;

procedure TWalker.CollectNames(ANode: TObjNode);
var
  I: Integer;
  C: TObjNode;
begin
  for I := 0 to ANode.Children.Count - 1 do
  begin
    C := TObjNode(ANode.Children[I]);
    if Names.IndexOf(C.Name) >= 0 then
      Error(C.Line, C.Col, 'LUMI1007', 'duplicate component name "' + C.Name + '"')
    else
      Names.Add(C.Name);
    CollectNames(C);
  end;
end;

function KindName(AKind: TTypeKind): string;
begin
  Result := string(GetEnumName(TypeInfo(TTypeKind), Ord(AKind)));
end;

procedure TWalker.WalkProps(AClass: TClass; AInstance: TObject; ANode: TObjNode);
var
  I, N: Integer;
  P: TPropNode;
  PI: PPropInfo;
  TD: PTypeInfo;
  EnumVal: Integer;
  IntVal: Int64;
  FloatVal: Double;
  Code: Pointer;
  M: TMethod;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  for I := 0 to ANode.Props.Count - 1 do
  begin
    P := TPropNode(ANode.Props[I]);
    PI := GetPropInfo(AClass, P.Name);
    if PI = nil then
    begin
      Error(P.Line, P.Col, 'LUMI1002', Format('%s has no published property "%s"', [AClass.ClassName, P.Name]));
      Continue;
    end;
    TD := PI^.PropType;
    case TD^.Kind of
      tkInteger, tkInt64, tkQWord, tkChar, tkWChar:
        if (P.Kind <> vkNumber) or not TryStrToInt64(P.Value, IntVal) then
          Error(P.Line, P.Col, 'LUMI1003', Format('%s.%s expects an integer, got %s', [AClass.ClassName, P.Name, P.Value]))
        else if Apply then
          SetInt64Prop(AInstance, PI, IntVal);
      tkFloat:
        if (P.Kind <> vkNumber) or not TryStrToFloat(P.Value, FloatVal, FS) then
          Error(P.Line, P.Col, 'LUMI1003', Format('%s.%s expects a number, got %s', [AClass.ClassName, P.Name, P.Value]))
        else if Apply then
          SetFloatProp(AInstance, PI, FloatVal);
      tkBool:
        if not (SameText(P.Value, 'True') or SameText(P.Value, 'False')) or (P.Kind <> vkIdent) then
          Error(P.Line, P.Col, 'LUMI1003', Format('%s.%s expects True or False, got %s', [AClass.ClassName, P.Name, P.Value]))
        else if Apply then
          SetOrdProp(AInstance, PI, Ord(SameText(P.Value, 'True')));
      tkEnumeration:
        begin
          EnumVal := -1;
          if P.Kind = vkIdent then
            EnumVal := GetEnumValue(TD, P.Value);
          if EnumVal < 0 then
          begin
            N := GetEnumNameCount(TD);
            Error(P.Line, P.Col, 'LUMI1004', Format('%s.%s: "%s" is not a value of %s (%s .. %s)',
              [AClass.ClassName, P.Name, P.Value, string(TD^.Name), GetEnumName(TD, 0), GetEnumName(TD, N - 1)]));
          end
          else if Apply then
            SetOrdProp(AInstance, PI, EnumVal);
        end;
      tkSString, tkLString, tkAString, tkUString, tkWString:
        if P.Kind <> vkString then
          Error(P.Line, P.Col, 'LUMI1003', Format('%s.%s expects a quoted string, got %s', [AClass.ClassName, P.Name, P.Value]))
        else if Apply then
          SetUnicodeStrProp(AInstance, PI, P.Value);
      tkMethod:
        begin
          Code := nil;
          if P.Kind = vkIdent then
            Code := RootClass.MethodAddress(ShortString(P.Value));
          if Code = nil then
            Error(P.Line, P.Col, 'LUMI1005', Format('%s.%s: %s has no published method "%s"',
              [AClass.ClassName, P.Name, RootClass.ClassName, P.Value]))
          else if Apply then
          begin
            M.Code := Code;
            M.Data := Root;
            SetMethodProp(AInstance, PI, M);
          end;
        end;
      tkClass:
        if (P.Kind <> vkIdent) or (Names.IndexOf(P.Value) < 0) then
          Error(P.Line, P.Col, 'LUMI1006', Format('%s.%s: no component named "%s" in this form',
            [AClass.ClassName, P.Name, P.Value]))
        else if Apply then
        begin
          N := Length(Fixups);
          SetLength(Fixups, N + 1);
          Fixups[N].Instance := AInstance;
          Fixups[N].Prop := PI;
          Fixups[N].Target := P.Value;
          Fixups[N].Line := P.Line;
          Fixups[N].Col := P.Col;
        end;
    else
      Error(P.Line, P.Col, 'LUMI1003', Format('%s.%s: properties of kind %s cannot be set in a form file',
        [AClass.ClassName, P.Name, KindName(TD^.Kind)]));
    end;
  end;
end;

procedure TWalker.WalkChildren(AParentInstance: TComponent; ANode: TObjNode);
var
  I: Integer;
  C: TObjNode;
  Cls: TPersistentClass;
  Comp: TComponent;
  Field: ^TComponent;
begin
  for I := 0 to ANode.Children.Count - 1 do
  begin
    C := TObjNode(ANode.Children[I]);
    Cls := GetClass(C.TypeName);
    if (Cls = nil) or not Cls.InheritsFrom(TComponent) then
    begin
      Error(C.Line, C.Col, 'LUMI1001', Format('unknown component class "%s"', [C.TypeName]));
      Continue;
    end;
    Comp := nil;
    if Apply then
    begin
      Comp := TComponentClass(Cls).Create(Root);
      Comp.Name := C.Name;
      Field := Root.FieldAddress(ShortString(C.Name));
      if Assigned(Field) then
        Field^ := Comp;
      if Assigned(AParentInstance) then
        TComponentAccess(Comp).SetParentComponent(AParentInstance);
    end;
    WalkProps(Cls, Comp, C);
    WalkChildren(Comp, C);
  end;
end;

procedure TWalker.ResolveFixups;
var
  I: Integer;
  Target: TComponent;
begin
  for I := 0 to High(Fixups) do
  begin
    Target := Root.FindComponent(Fixups[I].Target);
    if Target = nil then
      Error(Fixups[I].Line, Fixups[I].Col, 'LUMI1006', 'no component named "' + Fixups[I].Target + '"')
    else
      SetObjectProp(Fixups[I].Instance, Fixups[I].Prop, Target);
  end;
end;

function Walk(ARootClass: TClass; ARoot: TComponent; const AText, AFileName: string): TFormDiagnostics;
var
  Parser: TParser;
  W: TWalker;
  Node: TObjNode;
begin
  Parser := TParser.Create;
  W := TWalker.Create;
  W.Names := TStringList.Create;
  W.Names.CaseSensitive := False;
  try
    Parser.FileName := AFileName;
    Node := Parser.Parse(AText);
    try
      if Assigned(Node) then
      begin
        if not SameText(Node.TypeName, string(ARootClass.ClassName)) then
          Parser.Error(Node.Line, Node.Col, 'LUMI1009', Format('the file describes %s but is registered for %s',
            [Node.TypeName, ARootClass.ClassName]));
        W.Parser := Parser;
        W.Apply := Assigned(ARoot);
        W.Root := ARoot;
        W.RootClass := ARootClass;
        W.CollectNames(Node);
        if Length(Parser.Diags) = 0 then
        begin
          W.WalkProps(ARootClass, ARoot, Node);
          W.WalkChildren(ARoot, Node);
          if W.Apply and (Length(Parser.Diags) = 0) then
            W.ResolveFixups;
        end;
      end;
    finally
      Node.Free;
    end;
    Result := Parser.Diags;
  finally
    W.Names.Free;
    W.Free;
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

procedure RegisterFormDef(AClass: TClass; const AEmbedded, AFileName: string);
var
  D: TFormDef;
begin
  D := TFormDef.Create;
  D.FormClass := AClass;
  D.Text := DecodeEmbedded(AEmbedded);
  D.FileName := AFileName;
  GDefs.Add(D);
end;

procedure LoadRegisteredForm(AForm: TComponent);
var
  I, J: Integer;
  D: TFormDef;
  Diags: TFormDiagnostics;
  Msg: string;
begin
  for I := 0 to GDefs.Count - 1 do
  begin
    D := TFormDef(GDefs[I]);
    if D.FormClass = AForm.ClassType then
    begin
      Diags := Walk(D.FormClass, AForm, D.Text, D.FileName);
      if Length(Diags) > 0 then
      begin
        Msg := '';
        for J := 0 to High(Diags) do
          Msg := Msg + Diags[J].ToText + LineEnding;
        raise EFormFileError.Create(Msg);
      end;
      Exit;
    end;
  end;
end;

function CheckFormText(ARootClass: TClass; const AText, AFileName: string): TFormDiagnostics;
begin
  Result := Walk(ARootClass, nil, AText, AFileName);
end;

{ ---- style sheets (UI.Styles), checked with the forms ---- }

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

{ The component names a form file declares: "object Name: Class" lines. }
function StyleFormNames(AFormClass: TClass): TStringArray;
var
  I: Integer;
  L: TStringList;
  S: string;
begin
  Result := nil;
  for I := 0 to GDefs.Count - 1 do
    if AFormClass.InheritsFrom(TFormDef(GDefs[I]).FormClass) then
    begin
      L := TStringList.Create;
      try
        L.Text := TFormDef(GDefs[I]).Text;
        for S in L do
          if SameText(Copy(Trim(S), 1, 7), 'object ') and (Pos(':', S) > 0) then
          begin
            SetLength(Result, Length(Result) + 1);
            Result[High(Result)] := Trim(Copy(Trim(S), 8, Pos(':', Trim(S)) - 8));
          end;
      finally
        L.Free;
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

function HandleFormCheck: Boolean;
var
  I, J: Integer;
  Diags: TFormDiagnostics;
  Out: TStringList;
  Line: string;
begin
  Result := False;
  for I := 1 to ParamCount do
    if ParamStr(I) = '--formcheck' then
    begin
      Result := True;
      Diags := CheckRegisteredForms;
      Out := TStringList.Create;
      try
        Out.Add('[');
        for J := 0 to High(Diags) do
        begin
          Line := '  ' + Diags[J].ToJson;
          if J < High(Diags) then Line := Line + ',';
          Out.Add(Line);
        end;
        Out.Add(']');
        Out.WriteBOM := False;
        Out.SaveToFile(ParamStr(ParamCount), TEncoding.UTF8);
      finally
        Out.Free;
      end;
      if Length(Diags) > 0 then ExitCode := 1 else ExitCode := 0;
      Exit;
    end;
end;

procedure RegisterFormClasses(const AClasses: array of TPersistentClass);
var
  C: TPersistentClass;
begin
  for C in AClasses do
    if GetClass(string(C.ClassName)) = nil then
      RegisterClass(C);
end;

var
  I: Integer;

initialization
  GDefs := TList.Create;

finalization
  for I := 0 to GDefs.Count - 1 do
    TFormDef(GDefs[I]).Free;
  GDefs.Free;

end.
