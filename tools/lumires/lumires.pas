program lumires;

(* The platform's resource compiler: a resource script (.rc) into a resource file (.res), which the compiler links
   ({$R name.res}). It replaces the toolchain's fpcres for the platform's builds.

     lumires <script.rc> [-o <file.res>] [-I <dir>]... [-D <name>[=<value>]]...

   The script is UTF-8 (a byte order mark is fine; UTF-16 with one too): a letter past ASCII needs no \xHHHH, which
   fpcres cannot read (it takes every byte as ANSI and writes '?').

   The preprocessor: #define NAME value (no macros with arguments), #undef, #ifdef, #ifndef, #if, #elif, #else,
   #endif, #include "file" (beside the including file, then the -I folders), #pragma (code_page is accepted: the
   script is UTF-8 whatever it says), #error; comments // and /* */; { } for BEGIN END; the -D names.

   The statements: LANGUAGE; STRINGTABLE; VERSIONINFO (FILEVERSION, PRODUCTVERSION, FILEFLAGSMASK, FILEFLAGS,
   FILEOS, FILETYPE, FILESUBTYPE, BLOCK, VALUE); <id> <type> "file" or BEGIN ... END with the data inline, the type
   ICON, CURSOR, BITMAP, FONT, HTML, MANIFEST, RCDATA, a number, or a name of the program's own. A file's folder is the
   script's own. Dialogs and menus are not here (the platform's forms are not resources of this kind).

   An error is one line - file(line): error LUMIRES0001: text - and the exit code 1. *)

{$APPTYPE CONSOLE}
{$IFDEF LUMIRES_ICON}{$R lumires.res}{$ENDIF}

uses
  SysUtils, Classes, Generics.Collections;

type
  ERcError = class(Exception)
  public
    FileName: string;
    Line: Integer;
    Code: string;
  end;

  { a token: I identifier, N number, S string, W wide string, P one-character symbol }
  TTok = record
    Kind: Char;
    Text: string;
    Raw: string;
    Num: Int64;
    Long: Boolean;
    FileName: string;
    Line: Integer;
  end;

  { a resource's type or name: a number, or a name }
  TResId = record
    Name: string;
    Num: Word;
    function IsName: Boolean;
  end;

  TResEntry = record
    TypeId, NameId: TResId;
    Lang: Word;
    Flags: Word;
    Data: TBytes;
  end;

  TStringBundle = class
    Texts: array[0..15] of string;
    Defined: array[0..15] of Boolean;
    Lang: Word;
    BundleId: Integer;
  end;

function TResId.IsName: Boolean;
begin
  Result := Name <> '';
end;

function NumId(ANum: Integer): TResId;
begin
  Result.Name := '';
  Result.Num := Word(ANum);
end;

function NameId(const AName: string): TResId;
begin
  Result.Name := UpperCase(AName);
  Result.Num := 0;
end;

procedure Fail(const AFile: string; ALine: Integer; const ACode, AText: string);
begin
  var Error := ERcError.Create(AText);
  Error.FileName := AFile;
  Error.Line := ALine;
  Error.Code := ACode;
  raise Error;
end;

{ ---- bytes ---- }

type
  TByteWriter = class
  private
    FStream: TMemoryStream;
  public
    constructor Create;
    destructor Destroy; override;
    procedure U8(AValue: Integer);
    procedure U16(AValue: Integer);
    procedure U32(AValue: Int64);
    procedure Bytes(const AData: TBytes);
    procedure WideZ(const AText: string);
    procedure Wide(const AText: string);
    procedure ResId(const AId: TResId);
    procedure Align4;
    function Position: Integer;
    function ToBytes: TBytes;
    procedure PatchU16(APosition, AValue: Integer);
  end;

constructor TByteWriter.Create;
begin
  inherited Create;
  FStream := TMemoryStream.Create;
end;

destructor TByteWriter.Destroy;
begin
  FStream.Free;
  inherited Destroy;
end;

procedure TByteWriter.U8(AValue: Integer);
begin
  var Value := Byte(AValue and $FF);
  FStream.WriteBuffer(Value, 1);
end;

procedure TByteWriter.U16(AValue: Integer);
begin
  U8(AValue);
  U8(AValue shr 8);
end;

procedure TByteWriter.U32(AValue: Int64);
begin
  U16(Integer(AValue and $FFFF));
  U16(Integer((AValue shr 16) and $FFFF));
end;

procedure TByteWriter.Bytes(const AData: TBytes);
begin
  if Length(AData) > 0 then
    FStream.WriteBuffer(AData[0], Length(AData));
end;

procedure TByteWriter.Wide(const AText: string);
begin
  for var I := 1 to Length(AText) do
    U16(Ord(AText[I]));
end;

procedure TByteWriter.WideZ(const AText: string);
begin
  Wide(AText);
  U16(0);
end;

procedure TByteWriter.ResId(const AId: TResId);
begin
  if AId.IsName then
    WideZ(AId.Name)
  else
  begin
    U16($FFFF);
    U16(AId.Num);
  end;
end;

procedure TByteWriter.Align4;
begin
  while FStream.Position mod 4 <> 0 do
    U8(0);
end;

function TByteWriter.Position: Integer;
begin
  Result := FStream.Position;
end;

function TByteWriter.ToBytes: TBytes;
begin
  SetLength(Result, FStream.Size);
  if FStream.Size > 0 then
    Move(PByte(FStream.Memory)^, Result[0], FStream.Size);
end;

procedure TByteWriter.PatchU16(APosition, AValue: Integer);
begin
  var Memory := PByte(FStream.Memory);
  Memory[APosition] := Byte(AValue and $FF);
  Memory[APosition + 1] := Byte((AValue shr 8) and $FF);
end;

function ReadFileBytes(const APath: string): TBytes;
begin
  var Stream := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Result[0], Stream.Size);
  finally
    Stream.Free;
  end;
end;

{ the script's text: UTF-8 (with or without a byte order mark) or UTF-16 with one }
function ReadScriptText(const APath: string): string;
begin
  var Data := ReadFileBytes(APath);
  if (Length(Data) >= 2) and (Data[0] = $FF) and (Data[1] = $FE) then
    Result := TEncoding.Unicode.GetString(Data, 2, Length(Data) - 2)
  else if (Length(Data) >= 3) and (Data[0] = $EF) and (Data[1] = $BB) and (Data[2] = $BF) then
    Result := TEncoding.UTF8.GetString(Data, 3, Length(Data) - 3)
  else
    Result := TEncoding.UTF8.GetString(Data);
end;

{ ---- preprocessor and lexer ---- }

type
  TCondLevel = record
    ParentActive: Boolean;
    Taken: Boolean;
    Active: Boolean;
  end;

  TLexer = class
  private
    FMacros: TDictionary<string, string>;
    FIncludeDirs: TStringList;
    FConds: TList<TCondLevel>;
    function Active: Boolean;
    procedure Directive(const AName, ARest, AFile: string; ALine, ADepth: Integer);
    function Evaluate(const AExpression, AFile: string; ALine: Integer): Boolean;
    function FindInclude(const AName, AFromFile: string): string;
    procedure Emit(AKind: Char; const AText, ARaw: string; ANum: Int64; ALong: Boolean; const AFile: string; ALine: Integer);
  public
    Tokens: TList<TTok>;
    constructor Create(AIncludeDirs: TStringList);
    destructor Destroy; override;
    procedure Define(const AName, AValue: string);
    procedure Run(const AText, AFile: string; ADepth: Integer; AFirstLine: Integer);
    procedure LexFile(const APath: string; ADepth: Integer);
  end;

constructor TLexer.Create(AIncludeDirs: TStringList);
begin
  inherited Create;
  FMacros := TDictionary<string, string>.Create;
  FIncludeDirs := AIncludeDirs;
  FConds := TList<TCondLevel>.Create;
  Tokens := TList<TTok>.Create;
end;

destructor TLexer.Destroy;
begin
  Tokens.Free;
  FConds.Free;
  FMacros.Free;
  inherited Destroy;
end;

procedure TLexer.Define(const AName, AValue: string);
begin
  FMacros.AddOrSetValue(AName, AValue);
end;

function TLexer.Active: Boolean;
begin
  Result := (FConds.Count = 0) or FConds[FConds.Count - 1].Active;
end;

procedure TLexer.Emit(AKind: Char; const AText, ARaw: string; ANum: Int64; ALong: Boolean; const AFile: string; ALine: Integer);
begin
  var Token: TTok;
  Token.Kind := AKind;
  Token.Text := AText;
  Token.Raw := ARaw;
  Token.Num := ANum;
  Token.Long := ALong;
  Token.FileName := AFile;
  Token.Line := ALine;
  Tokens.Add(Token);
end;

function IsIdentStart(C: Char): Boolean;
begin
  Result := ((C >= 'A') and (C <= 'Z')) or ((C >= 'a') and (C <= 'z')) or (C = '_');
end;

function IsDigit(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsHexDigit(C: Char): Boolean;
begin
  Result := IsDigit(C) or ((C >= 'A') and (C <= 'F')) or ((C >= 'a') and (C <= 'f'));
end;

function HexValue(C: Char): Integer;
begin
  if IsDigit(C) then
    Result := Ord(C) - Ord('0')
  else
    Result := (Ord(C) or $20) - Ord('a') + 10;
end;

function TLexer.FindInclude(const AName, AFromFile: string): string;
begin
  var Beside := ExtractFilePath(ExpandFileName(AFromFile)) + AName;
  if FileExists(Beside) then
    Exit(Beside);
  for var I := 0 to FIncludeDirs.Count - 1 do
  begin
    var Candidate := IncludeTrailingPathDelimiter(FIncludeDirs[I]) + AName;
    if FileExists(Candidate) then
      Exit(Candidate);
  end;
  Result := '';
end;

{ #if's expression: numbers, names (a macro's value, or 0), defined NAME, defined(NAME), ! && || == != < > <= >= + -,
  parentheses }
function TLexer.Evaluate(const AExpression, AFile: string; ALine: Integer): Boolean;
var
  Text: string;
  Position: Integer;

  procedure SkipBlanks;
  begin
    while (Position <= Length(Text)) and (Text[Position] <= ' ') do
      Inc(Position);
  end;

  function Accept(const AOperator: string): Boolean;
  begin
    SkipBlanks;
    Result := Copy(Text, Position, Length(AOperator)) = AOperator;
    if Result then
      Inc(Position, Length(AOperator));
  end;

  function Ident: string;
  begin
    SkipBlanks;
    var Start := Position;
    while (Position <= Length(Text)) and (IsIdentStart(Text[Position]) or IsDigit(Text[Position])) do
      Inc(Position);
    Result := Copy(Text, Start, Position - Start);
  end;

  function ParseOr: Int64; forward;

  function Primary: Int64;
  begin
    SkipBlanks;
    if Position > Length(Text) then
      Fail(AFile, ALine, 'LUMIRES0020', 'the expression of #if ends too soon');
    if Accept('(') then
    begin
      Result := ParseOr;
      if not Accept(')') then
        Fail(AFile, ALine, 'LUMIRES0020', '")" is missing in the expression of #if');
    end
    else if Accept('!') then
      Result := Ord(Primary = 0)
    else if Accept('-') then
      Result := -Primary
    else if IsDigit(Text[Position]) then
    begin
      var Start := Position;
      if (Text[Position] = '0') and (Position < Length(Text)) and ((Text[Position + 1] = 'x') or (Text[Position + 1] = 'X')) then
      begin
        Inc(Position, 2);
        while (Position <= Length(Text)) and IsHexDigit(Text[Position]) do
          Inc(Position);
        Result := StrToInt64('$' + Copy(Text, Start + 2, Position - Start - 2));
      end
      else
      begin
        while (Position <= Length(Text)) and IsDigit(Text[Position]) do
          Inc(Position);
        Result := StrToInt64(Copy(Text, Start, Position - Start));
      end;
      while (Position <= Length(Text)) and ((Text[Position] = 'L') or (Text[Position] = 'l')) do
        Inc(Position);
    end
    else
    begin
      var Name := Ident;
      if Name = '' then
        Fail(AFile, ALine, 'LUMIRES0020', 'unexpected "' + Text[Position] + '" in the expression of #if');
      if Name = 'defined' then
      begin
        var Parenthesis := Accept('(');
        Result := Ord(FMacros.ContainsKey(Ident));
        if Parenthesis and not Accept(')') then
          Fail(AFile, ALine, 'LUMIRES0020', '")" is missing after defined(');
      end
      else
      begin
        var Value: string;
        if FMacros.TryGetValue(Name, Value) and (Trim(Value) <> '') then
          Result := StrToInt64Def(Trim(Value), 0)
        else
          Result := 0;
      end;
    end;
  end;

  function Additive: Int64;
  begin
    Result := Primary;
    while True do
      if Accept('+') then
        Result := Result + Primary
      else if Accept('-') then
        Result := Result - Primary
      else
        Break;
  end;

  function Compare: Int64;
  begin
    Result := Additive;
    while True do
      if Accept('==') then
        Result := Ord(Result = Additive)
      else if Accept('!=') then
        Result := Ord(Result <> Additive)
      else if Accept('<=') then
        Result := Ord(Result <= Additive)
      else if Accept('>=') then
        Result := Ord(Result >= Additive)
      else if Accept('<') then
        Result := Ord(Result < Additive)
      else if Accept('>') then
        Result := Ord(Result > Additive)
      else
        Break;
  end;

  function ParseAnd: Int64;
  begin
    Result := Compare;
    while Accept('&&') do
    begin
      var Right := Compare;
      Result := Ord((Result <> 0) and (Right <> 0));
    end;
  end;

  function ParseOr: Int64;
  begin
    Result := ParseAnd;
    while Accept('||') do
    begin
      var Right := ParseAnd;
      Result := Ord((Result <> 0) or (Right <> 0));
    end;
  end;

begin
  Text := AExpression;
  Position := 1;
  Result := ParseOr <> 0;
end;

procedure TLexer.Directive(const AName, ARest, AFile: string; ALine, ADepth: Integer);

  procedure Push(AValue: Boolean);
  begin
    var Level: TCondLevel;
    Level.ParentActive := Active;
    Level.Taken := Level.ParentActive and AValue;
    Level.Active := Level.Taken;
    FConds.Add(Level);
  end;

begin
  var Rest := Trim(ARest);
  if (AName = 'if') or (AName = 'ifdef') or (AName = 'ifndef') then
  begin
    var Value := False;
    if Active then
      if AName = 'if' then
        Value := Evaluate(Rest, AFile, ALine)
      else
        Value := FMacros.ContainsKey(Rest) = (AName = 'ifdef');
    Push(Value);
  end
  else if AName = 'elif' then
  begin
    if FConds.Count = 0 then
      Fail(AFile, ALine, 'LUMIRES0021', '#elif without #if');
    var Level := FConds[FConds.Count - 1];
    Level.Active := Level.ParentActive and not Level.Taken and Evaluate(Rest, AFile, ALine);
    Level.Taken := Level.Taken or Level.Active;
    FConds[FConds.Count - 1] := Level;
  end
  else if AName = 'else' then
  begin
    if FConds.Count = 0 then
      Fail(AFile, ALine, 'LUMIRES0021', '#else without #if');
    var Level := FConds[FConds.Count - 1];
    Level.Active := Level.ParentActive and not Level.Taken;
    Level.Taken := True;
    FConds[FConds.Count - 1] := Level;
  end
  else if AName = 'endif' then
  begin
    if FConds.Count = 0 then
      Fail(AFile, ALine, 'LUMIRES0021', '#endif without #if');
    FConds.Delete(FConds.Count - 1);
  end
  else if not Active then
    Exit
  else if AName = 'define' then
  begin
    var Stop := 1;
    while (Stop <= Length(Rest)) and (IsIdentStart(Rest[Stop]) or IsDigit(Rest[Stop])) do
      Inc(Stop);
    var Name := Copy(Rest, 1, Stop - 1);
    if Name = '' then
      Fail(AFile, ALine, 'LUMIRES0022', '#define needs a name');
    if (Stop <= Length(Rest)) and (Rest[Stop] = '(') then
      Fail(AFile, ALine, 'LUMIRES0023', 'macros with arguments are not supported: ' + Name);
    FMacros.AddOrSetValue(Name, Trim(Copy(Rest, Stop, MaxInt)));
  end
  else if AName = 'undef' then
    FMacros.Remove(Rest)
  else if AName = 'include' then
  begin
    if (Length(Rest) < 2) or not (CharInSet(Rest[1], ['"', '<'])) then
      Fail(AFile, ALine, 'LUMIRES0024', '#include needs "file"');
    var Name := Copy(Rest, 2, Length(Rest) - 2);
    var Found := FindInclude(Name, AFile);
    if Found = '' then
      Fail(AFile, ALine, 'LUMIRES0025', 'include file not found: ' + Name);
    if ADepth > 32 then
      Fail(AFile, ALine, 'LUMIRES0026', 'includes are nested too deep: ' + Name);
    LexFile(Found, ADepth + 1);
  end
  else if AName = 'pragma' then
    { code_page and the like: the script is UTF-8 }
  else if AName = 'error' then
    Fail(AFile, ALine, 'LUMIRES0027', '#error ' + Rest)
  else
    Fail(AFile, ALine, 'LUMIRES0028', 'unsupported directive #' + AName);
end;

procedure TLexer.LexFile(const APath: string; ADepth: Integer);
begin
  Run(ReadScriptText(APath), APath, ADepth, 1);
end;

procedure TLexer.Run(const AText, AFile: string; ADepth: Integer; AFirstLine: Integer);
var
  I, Line: Integer;
  AtLineStart: Boolean;

  { a string's text: the quotes doubled "" is one ", the escapes of C }
  procedure ReadString(AWide: Boolean);
  begin
    var Decoded := '';
    var Raw := '';
    Inc(I);
    while True do
    begin
      if (I > Length(AText)) or (AText[I] = #10) then
        Fail(AFile, Line, 'LUMIRES0003', 'a string is not closed');
      var C := AText[I];
      if C = '"' then
      begin
        if (I < Length(AText)) and (AText[I + 1] = '"') then
        begin
          Decoded := Decoded + '"';
          Raw := Raw + '"';
          Inc(I, 2);
          Continue;
        end;
        Inc(I);
        Break;
      end;
      if (C = '\') and (I < Length(AText)) then
      begin
        Raw := Raw + C;
        Inc(I);
        C := AText[I];
        Raw := Raw + C;
        Inc(I);
        case C of
          'n': Decoded := Decoded + #10;
          't': Decoded := Decoded + #9;
          'r': Decoded := Decoded + #13;
          'a': Decoded := Decoded + #7;
          'b': Decoded := Decoded + #8;
          'f': Decoded := Decoded + #12;
          'v': Decoded := Decoded + #11;
          'x', 'X':
            begin
              var Value := 0;
              var Digits := 0;
              var Limit := if AWide then 4 else 2;
              while (I <= Length(AText)) and IsHexDigit(AText[I]) and (Digits < Limit) do
              begin
                Value := Value * 16 + HexValue(AText[I]);
                Raw := Raw + AText[I];
                Inc(I);
                Inc(Digits);
              end;
              Decoded := Decoded + Char(Value);
            end;
          '0'..'7':
            begin
              var Value := Ord(C) - Ord('0');
              var Digits := 1;
              while (I <= Length(AText)) and (AText[I] >= '0') and (AText[I] <= '7') and (Digits < 3) do
              begin
                Value := Value * 8 + (Ord(AText[I]) - Ord('0'));
                Raw := Raw + AText[I];
                Inc(I);
                Inc(Digits);
              end;
              Decoded := Decoded + Char(Value);
            end;
        else
          Decoded := Decoded + C;
        end;
        Continue;
      end;
      Decoded := Decoded + C;
      Raw := Raw + C;
      Inc(I);
    end;
    Emit(if AWide then 'W' else 'S', Decoded, Raw, 0, False, AFile, Line);
  end;

  procedure ReadDirective;
  begin
    Inc(I);
    var Body := '';
    var StartLine := Line;
    while I <= Length(AText) do
    begin
      var C := AText[I];
      if C = #10 then
        Break;
      if (C = '\') and (I < Length(AText)) and ((AText[I + 1] = #10) or ((AText[I + 1] = #13) and (I + 1 < Length(AText)) and (AText[I + 2] = #10))) then
      begin
        Inc(I, if AText[I + 1] = #13 then 3 else 2);
        Inc(Line);
        Body := Body + ' ';
        Continue;
      end;
      if (C = '/') and (I < Length(AText)) and (AText[I + 1] = '/') then
      begin
        while (I <= Length(AText)) and (AText[I] <> #10) do
          Inc(I);
        Break;
      end;
      if (C = '/') and (I < Length(AText)) and (AText[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < Length(AText)) and not ((AText[I] = '*') and (AText[I + 1] = '/')) do
        begin
          if AText[I] = #10 then
            Inc(Line);
          Inc(I);
        end;
        Inc(I, 2);
        Body := Body + ' ';
        Continue;
      end;
      Body := Body + C;
      Inc(I);
    end;
    Body := Trim(Body);
    var Stop := 1;
    while (Stop <= Length(Body)) and IsIdentStart(Body[Stop]) do
      Inc(Stop);
    Directive(Copy(Body, 1, Stop - 1), Copy(Body, Stop, MaxInt), AFile, StartLine, ADepth);
  end;

begin
  I := 1;
  Line := AFirstLine;
  AtLineStart := True;
  while I <= Length(AText) do
  begin
    var C := AText[I];
    if C = #10 then
    begin
      Inc(Line);
      AtLineStart := True;
      Inc(I);
      Continue;
    end;
    if C <= ' ' then
    begin
      Inc(I);
      Continue;
    end;
    if (C = '/') and (I < Length(AText)) and (AText[I + 1] = '/') then
    begin
      while (I <= Length(AText)) and (AText[I] <> #10) do
        Inc(I);
      Continue;
    end;
    if (C = '/') and (I < Length(AText)) and (AText[I + 1] = '*') then
    begin
      Inc(I, 2);
      while (I < Length(AText)) and not ((AText[I] = '*') and (AText[I + 1] = '/')) do
      begin
        if AText[I] = #10 then
          Inc(Line);
        Inc(I);
      end;
      Inc(I, 2);
      Continue;
    end;
    if (C = '#') and AtLineStart then
    begin
      ReadDirective;
      Continue;
    end;
    AtLineStart := False;
    if not Active then
    begin
      while (I <= Length(AText)) and (AText[I] <> #10) do
        Inc(I);
      Continue;
    end;
    if (C = '"') or ((C = 'L') and (I < Length(AText)) and (AText[I + 1] = '"')) then
    begin
      if C = 'L' then
      begin
        Inc(I);
        ReadString(True);
      end
      else
        ReadString(False);
    end
    else if IsIdentStart(C) then
    begin
      var Start := I;
      while (I <= Length(AText)) and (IsIdentStart(AText[I]) or IsDigit(AText[I])) do
        Inc(I);
      var Name := Copy(AText, Start, I - Start);
      var Value: string;
      if FMacros.TryGetValue(Name, Value) then
      begin
        if ADepth > 40 then
          Fail(AFile, Line, 'LUMIRES0029', 'the macro ' + Name + ' expands without end');
        Run(Value, AFile, ADepth + 1, Line);
      end
      else
        Emit('I', Name, Name, 0, False, AFile, Line);
    end
    else if IsDigit(C) then
    begin
      var Start := I;
      var Value: Int64;
      if (C = '0') and (I < Length(AText)) and ((AText[I + 1] = 'x') or (AText[I + 1] = 'X')) then
      begin
        Inc(I, 2);
        var DigitsStart := I;
        while (I <= Length(AText)) and IsHexDigit(AText[I]) do
          Inc(I);
        if I = DigitsStart then
          Fail(AFile, Line, 'LUMIRES0004', 'a hexadecimal number has no digits');
        Value := StrToInt64('$' + Copy(AText, DigitsStart, I - DigitsStart));
      end
      else
      begin
        while (I <= Length(AText)) and IsDigit(AText[I]) do
          Inc(I);
        Value := StrToInt64(Copy(AText, Start, I - Start));
      end;
      var IsLong := (I <= Length(AText)) and ((AText[I] = 'L') or (AText[I] = 'l'));
      if IsLong then
        Inc(I);
      Emit('N', '', '', Value, IsLong, AFile, Line);
    end
    else
    begin
      Inc(I);
      if C = '{' then
        Emit('I', 'BEGIN', 'BEGIN', 0, False, AFile, Line)
      else if C = '}' then
        Emit('I', 'END', 'END', 0, False, AFile, Line)
      else
        Emit('P', C, C, 0, False, AFile, Line);
    end;
  end;
end;

{ ---- the compiler ---- }

type
  TCompiler = class
  private
    FTokens: TList<TTok>;
    FPosition: Integer;
    FLang: Word;
    FNextIconId: Integer;
    FNextCursorId: Integer;
    FLastLong: Boolean;
    FIncludeDirs: TStringList;
    function Peek: TTok;
    function Next: TTok;
    function AtEnd: Boolean;
    function IsWord(const AWord: string): Boolean;
    function IsSymbol(C: Char): Boolean;
    procedure Expect(const AWord: string);
    procedure Error(const ACode, AText: string);
    function Expression: Int64;
    function ExprOr: Int64;
    function ExprAnd: Int64;
    function ExprAdd: Int64;
    function ExprUnary: Int64;
    function ParseId: TResId;
    function ParseType: TResId;
    function LangValue: Word;
    function ConcatStrings: string;
    function ReadResourceFile(const AToken: TTok): TBytes;
    procedure Add(const ATypeId, ANameId: TResId; AFlags: Word; const AData: TBytes);
    procedure AddIcon(const ANameId: TResId; const AFile: TBytes; ACursor: Boolean; const AToken: TTok);
    procedure AddBitmap(const ANameId: TResId; const AFile: TBytes; const AToken: TTok);
    function InlineData: TBytes;
    procedure StringTable;
    procedure VersionInfo(const ANameId: TResId);
    function VersionBlock(AWriter: TByteWriter; const AKey: string; AIsText: Boolean): Integer;
    procedure Statement;
  public
    Entries: TList<TResEntry>;
    Bundles: TObjectList<TStringBundle>;
    constructor Create(ATokens: TList<TTok>; AIncludeDirs: TStringList);
    destructor Destroy; override;
    procedure Compile;
    procedure Save(const APath: string);
  end;

const
  RT_CURSOR = 1;
  RT_BITMAP = 2;
  RT_ICON = 3;
  RT_STRING = 6;
  RT_FONT = 8;
  RT_RCDATA = 10;
  RT_GROUP_CURSOR = 12;
  RT_GROUP_ICON = 14;
  RT_VERSION = 16;
  RT_HTML = 23;
  RT_MANIFEST = 24;
  { moveable, pure, discardable (as rc.exe gives images) and moveable, pure }
  FlagsImage = $1030;
  FlagsData = $0030;

constructor TCompiler.Create(ATokens: TList<TTok>; AIncludeDirs: TStringList);
begin
  inherited Create;
  FTokens := ATokens;
  FIncludeDirs := AIncludeDirs;
  FLang := $0409;
  FNextIconId := 1;
  FNextCursorId := 1;
  Entries := TList<TResEntry>.Create;
  Bundles := TObjectList<TStringBundle>.Create(True);
end;

destructor TCompiler.Destroy;
begin
  Bundles.Free;
  Entries.Free;
  inherited Destroy;
end;

function TCompiler.AtEnd: Boolean;
begin
  Result := FPosition >= FTokens.Count;
end;

function TCompiler.Peek: TTok;
begin
  if AtEnd then
  begin
    Result.Kind := #0;
    Result.Text := '';
    Result.FileName := '';
    Result.Line := 0;
    if FTokens.Count > 0 then
    begin
      Result.FileName := FTokens[FTokens.Count - 1].FileName;
      Result.Line := FTokens[FTokens.Count - 1].Line;
    end;
  end
  else
    Result := FTokens[FPosition];
end;

function TCompiler.Next: TTok;
begin
  Result := Peek;
  if not AtEnd then
    Inc(FPosition);
end;

procedure TCompiler.Error(const ACode, AText: string);
begin
  var Token := Peek;
  Fail(Token.FileName, Token.Line, ACode, AText);
end;

function TCompiler.IsWord(const AWord: string): Boolean;
begin
  var Token := Peek;
  Result := (Token.Kind = 'I') and SameText(Token.Text, AWord);
end;

function TCompiler.IsSymbol(C: Char): Boolean;
begin
  var Token := Peek;
  Result := (Token.Kind = 'P') and (Token.Text = C);
end;

procedure TCompiler.Expect(const AWord: string);
begin
  if not IsWord(AWord) then
    Error('LUMIRES0005', AWord + ' is expected');
  Next;
end;

{ the names the platform's scripts (and winver.h, winnt.h) give numbers }
function KnownConstant(const AName: string; out AValue: Int64): Boolean;
begin
  Result := True;
  var Name := UpperCase(AName);
  if Name = 'LANG_NEUTRAL' then AValue := 0
  else if Name = 'LANG_ENGLISH' then AValue := $09
  else if Name = 'LANG_KOREAN' then AValue := $12
  else if Name = 'LANG_JAPANESE' then AValue := $11
  else if Name = 'LANG_CHINESE' then AValue := $04
  else if Name = 'LANG_GERMAN' then AValue := $07
  else if Name = 'LANG_FRENCH' then AValue := $0C
  else if Name = 'LANG_SPANISH' then AValue := $0A
  else if Name = 'SUBLANG_NEUTRAL' then AValue := 0
  else if Name = 'SUBLANG_DEFAULT' then AValue := 1
  else if Name = 'SUBLANG_ENGLISH_US' then AValue := 1
  else if Name = 'SUBLANG_KOREAN' then AValue := 1
  else if Name = 'VS_FF_DEBUG' then AValue := $01
  else if Name = 'VS_FF_PRERELEASE' then AValue := $02
  else if Name = 'VS_FF_PATCHED' then AValue := $04
  else if Name = 'VS_FF_PRIVATEBUILD' then AValue := $08
  else if Name = 'VS_FF_INFOINFERRED' then AValue := $10
  else if Name = 'VS_FF_SPECIALBUILD' then AValue := $20
  else if Name = 'VOS_UNKNOWN' then AValue := 0
  else if Name = 'VOS__WINDOWS32' then AValue := $04
  else if Name = 'VOS_NT' then AValue := $40000
  else if Name = 'VOS_NT_WINDOWS32' then AValue := $40004
  else if Name = 'VFT_UNKNOWN' then AValue := 0
  else if Name = 'VFT_APP' then AValue := 1
  else if Name = 'VFT_DLL' then AValue := 2
  else if Name = 'VFT_DRV' then AValue := 3
  else if Name = 'VFT_FONT' then AValue := 4
  else if Name = 'VFT2_UNKNOWN' then AValue := 0
  else if Name = 'VS_VERSION_INFO' then AValue := 1
  else
    Result := False;
end;

function TCompiler.ExprUnary: Int64;
begin
  var Token := Peek;
  if IsSymbol('-') then
  begin
    Next;
    Result := -ExprUnary;
  end
  else if IsSymbol('~') then
  begin
    Next;
    Result := not ExprUnary;
  end
  else if IsSymbol('(') then
  begin
    Next;
    Result := Expression;
    if not IsSymbol(')') then
      Error('LUMIRES0006', '")" is expected');
    Next;
  end
  else if Token.Kind = 'N' then
  begin
    Next;
    FLastLong := Token.Long;
    Result := Token.Num;
  end
  else if (Token.Kind = 'I') and KnownConstant(Token.Text, Result) then
    Next
  else if Token.Kind = 'I' then
    Error('LUMIRES0007', 'the name ' + Token.Text + ' has no value (#define it, or give a number)')
  else
    Error('LUMIRES0008', 'a number is expected');
end;

function TCompiler.ExprAdd: Int64;
begin
  Result := ExprUnary;
  while IsSymbol('+') or IsSymbol('-') do
    if Next.Text = '+' then
      Result := Result + ExprUnary
    else
      Result := Result - ExprUnary;
end;

function TCompiler.ExprAnd: Int64;
begin
  Result := ExprAdd;
  while IsSymbol('&') do
  begin
    Next;
    Result := Result and ExprAdd;
  end;
end;

function TCompiler.ExprOr: Int64;
begin
  Result := ExprAnd;
  while IsSymbol('|') do
  begin
    Next;
    Result := Result or ExprAnd;
  end;
end;

function TCompiler.Expression: Int64;
begin
  Result := ExprOr;
end;

{ a resource's name: a number, a name (upper case, as rc.exe does) or a string }
function TCompiler.ParseId: TResId;
begin
  var Token := Peek;
  var Known: Int64;
  if (Token.Kind = 'I') and not KnownConstant(Token.Text, Known) then
  begin
    Next;
    Result := NameId(Token.Text);
  end
  else if (Token.Kind = 'S') or (Token.Kind = 'W') then
  begin
    Next;
    Result := NameId(Token.Text);
  end
  else
    Result := NumId(Integer(Expression));
end;

function TCompiler.ParseType: TResId;
begin
  var Token := Peek;
  if Token.Kind = 'I' then
  begin
    Next;
    var Name := UpperCase(Token.Text);
    if Name = 'ICON' then Exit(NumId(RT_GROUP_ICON));
    if Name = 'CURSOR' then Exit(NumId(RT_GROUP_CURSOR));
    if Name = 'BITMAP' then Exit(NumId(RT_BITMAP));
    if Name = 'FONT' then Exit(NumId(RT_FONT));
    if Name = 'RCDATA' then Exit(NumId(RT_RCDATA));
    if Name = 'HTML' then Exit(NumId(RT_HTML));
    if Name = 'MANIFEST' then Exit(NumId(RT_MANIFEST));
    if Name = 'VERSIONINFO' then Exit(NumId(RT_VERSION));
    Exit(NameId(Token.Text));
  end;
  Result := NumId(Integer(Expression));
end;

function TCompiler.LangValue: Word;
begin
  var Primary := Expression;
  if not IsSymbol(',') then
    Error('LUMIRES0009', 'LANGUAGE has two values: the language and the sublanguage');
  Next;
  var Sub := Expression;
  Result := Word((Primary and $3FF) or ((Sub and $3F) shl 10));
end;

function TCompiler.ConcatStrings: string;
begin
  Result := '';
  if not ((Peek.Kind = 'S') or (Peek.Kind = 'W')) then
    Error('LUMIRES0010', 'a string is expected');
  while (Peek.Kind = 'S') or (Peek.Kind = 'W') do
    Result := Result + Next.Text;
end;

function TCompiler.ReadResourceFile(const AToken: TTok): TBytes;
begin
  var Name := AToken.Raw;
  var Candidates := TStringList.Create;
  try
    if (Length(Name) > 1) and (Name[2] = ':') or (Copy(Name, 1, 1) = '\') or (Copy(Name, 1, 1) = '/') then
      Candidates.Add(Name)
    else
    begin
      Candidates.Add(ExtractFilePath(ExpandFileName(AToken.FileName)) + Name);
      for var I := 0 to FIncludeDirs.Count - 1 do
        Candidates.Add(IncludeTrailingPathDelimiter(FIncludeDirs[I]) + Name);
    end;
    for var I := 0 to Candidates.Count - 1 do
      if FileExists(Candidates[I]) then
        Exit(ReadFileBytes(Candidates[I]));
  finally
    Candidates.Free;
  end;
  Fail(AToken.FileName, AToken.Line, 'LUMIRES0011', 'resource file not found: ' + Name);
end;

procedure TCompiler.Add(const ATypeId, ANameId: TResId; AFlags: Word; const AData: TBytes);
begin
  for var I := 0 to Entries.Count - 1 do
  begin
    var Other := Entries[I];
    if (Other.Lang = FLang) and (Other.TypeId.Name = ATypeId.Name) and (Other.TypeId.Num = ATypeId.Num) and
      (Other.NameId.Name = ANameId.Name) and (Other.NameId.Num = ANameId.Num) then
      Error('LUMIRES0012', 'the resource is defined twice: ' + (if ANameId.IsName then ANameId.Name else IntToStr(ANameId.Num)));
  end;
  var Entry: TResEntry;
  Entry.TypeId := ATypeId;
  Entry.NameId := ANameId;
  Entry.Lang := FLang;
  Entry.Flags := AFlags;
  Entry.Data := AData;
  Entries.Add(Entry);
end;

function Slice(const AData: TBytes; AOffset, ACount: Integer): TBytes;
begin
  SetLength(Result, ACount);
  if ACount > 0 then
    Move(AData[AOffset], Result[0], ACount);
end;

function Word16(const AData: TBytes; AOffset: Integer): Integer;
begin
  Result := AData[AOffset] or (AData[AOffset + 1] shl 8);
end;

function Word32(const AData: TBytes; AOffset: Integer): Int64;
begin
  Result := Int64(Word16(AData, AOffset)) or (Int64(Word16(AData, AOffset + 2)) shl 16);
end;

{ an .ico or .cur: its images (RT_ICON or RT_CURSOR, one number each) and the group that lists them }
procedure TCompiler.AddIcon(const ANameId: TResId; const AFile: TBytes; ACursor: Boolean; const AToken: TTok);
begin
  var Kind := if ACursor then 2 else 1;
  if (Length(AFile) < 6) or (Word16(AFile, 0) <> 0) or (Word16(AFile, 2) <> Kind) then
    Fail(AToken.FileName, AToken.Line, 'LUMIRES0013', 'not an ' + (if ACursor then '.cur' else '.ico') + ' file: ' + AToken.Raw);
  var Count := Word16(AFile, 4);
  if Length(AFile) < 6 + Count * 16 then
    Fail(AToken.FileName, AToken.Line, 'LUMIRES0013', 'the directory of the file is cut short: ' + AToken.Raw);
  var Group := TByteWriter.Create;
  try
    Group.U16(0);
    Group.U16(Kind);
    Group.U16(Count);
    for var I := 0 to Count - 1 do
    begin
      var Entry := 6 + I * 16;
      var Size := Integer(Word32(AFile, Entry + 8));
      var Offset := Integer(Word32(AFile, Entry + 12));
      if (Offset < 0) or (Offset + Size > Length(AFile)) then
        Fail(AToken.FileName, AToken.Line, 'LUMIRES0013', 'an image lies past the end of the file: ' + AToken.Raw);
      var Image := Slice(AFile, Offset, Size);
      if ACursor then
      begin
        { a cursor's image begins with its hot spot; the group names the bitmap's own size }
        var Part := TByteWriter.Create;
        try
          Part.U16(Word16(AFile, Entry + 4));
          Part.U16(Word16(AFile, Entry + 6));
          Part.Bytes(Image);
          Image := Part.ToBytes;
        finally
          Part.Free;
        end;
        Group.U16(Word32(Image, 4 + 4));
        Group.U16(Word32(Image, 4 + 8));
        Group.U16(1);
        Group.U16(Word16(Image, 4 + 14));
        Group.U32(Length(Image));
        Group.U16(FNextCursorId);
        Add(NumId(RT_CURSOR), NumId(FNextCursorId), FlagsImage, Image);
        Inc(FNextCursorId);
      end
      else
      begin
        Group.U8(AFile[Entry]);
        Group.U8(AFile[Entry + 1]);
        Group.U8(AFile[Entry + 2]);
        Group.U8(0);
        Group.U16(Word16(AFile, Entry + 4));
        Group.U16(Word16(AFile, Entry + 6));
        Group.U32(Size);
        Group.U16(FNextIconId);
        Add(NumId(RT_ICON), NumId(FNextIconId), FlagsImage, Image);
        Inc(FNextIconId);
      end;
    end;
    Add(NumId(if ACursor then RT_GROUP_CURSOR else RT_GROUP_ICON), ANameId, FlagsImage, Group.ToBytes);
  finally
    Group.Free;
  end;
end;

{ a .bmp without its 14-byte file header }
procedure TCompiler.AddBitmap(const ANameId: TResId; const AFile: TBytes; const AToken: TTok);
begin
  if (Length(AFile) < 14) or (AFile[0] <> Ord('B')) or (AFile[1] <> Ord('M')) then
    Fail(AToken.FileName, AToken.Line, 'LUMIRES0014', 'not a .bmp file: ' + AToken.Raw);
  Add(NumId(RT_BITMAP), ANameId, FlagsImage, Slice(AFile, 14, Length(AFile) - 14));
end;

{ BEGIN ... END data: numbers (16 bits, 32 with the L), strings (UTF-8; L strings UTF-16), without a terminator }
function TCompiler.InlineData: TBytes;
begin
  var Writer := TByteWriter.Create;
  try
    Expect('BEGIN');
    while not IsWord('END') do
    begin
      if AtEnd then
        Error('LUMIRES0015', 'END is missing');
      var Token := Peek;
      if Token.Kind = 'S' then
      begin
        Next;
        Writer.Bytes(TEncoding.UTF8.GetBytes(Token.Text));
      end
      else if Token.Kind = 'W' then
      begin
        Next;
        Writer.Wide(Token.Text);
      end
      else if IsSymbol(',') then
        Next
      else
      begin
        FLastLong := False;
        var Value := Expression;
        if FLastLong then
          Writer.U32(Value)
        else
          Writer.U16(Integer(Value and $FFFF));
      end;
    end;
    Next;
    Result := Writer.ToBytes;
  finally
    Writer.Free;
  end;
end;

procedure TCompiler.StringTable;
begin
  { options (memory flags) before BEGIN }
  while (Peek.Kind = 'I') and not IsWord('BEGIN') do
    Next;
  Expect('BEGIN');
  while not IsWord('END') do
  begin
    if AtEnd then
      Error('LUMIRES0015', 'END is missing');
    var Id := Expression;
    if IsSymbol(',') then
      Next;
    var Text := ConcatStrings;
    if (Id < 0) or (Id > $FFFF) then
      Error('LUMIRES0016', 'a string number is from 0 to 65535');
    var Bundle: TStringBundle := nil;
    for var I := 0 to Bundles.Count - 1 do
      if (Bundles[I].Lang = FLang) and (Bundles[I].BundleId = Integer(Id shr 4) + 1) then
        Bundle := Bundles[I];
    if Bundle = nil then
    begin
      Bundle := TStringBundle.Create;
      Bundle.Lang := FLang;
      Bundle.BundleId := Integer(Id shr 4) + 1;
      Bundles.Add(Bundle);
    end;
    if Bundle.Defined[Id and 15] then
      Error('LUMIRES0012', 'the string is defined twice: ' + IntToStr(Id));
    Bundle.Defined[Id and 15] := True;
    Bundle.Texts[Id and 15] := Text;
  end;
  Next;
end;

{ a VERSIONINFO block's body: VALUE and BLOCK lines until END; the bytes are written, the length returned }
function TCompiler.VersionBlock(AWriter: TByteWriter; const AKey: string; AIsText: Boolean): Integer;
begin
  Expect('BEGIN');
  while not IsWord('END') do
  begin
    if AtEnd then
      Error('LUMIRES0015', 'END is missing');
    if IsWord('BLOCK') then
    begin
      Next;
      var Key := ConcatStrings;
      AWriter.Align4;
      var Start := AWriter.Position;
      AWriter.U16(0);
      AWriter.U16(0);
      AWriter.U16(1);
      AWriter.WideZ(Key);
      AWriter.Align4;
      VersionBlock(AWriter, Key, SameText(AKey, 'StringFileInfo'));
      AWriter.PatchU16(Start, AWriter.Position - Start);
    end
    else if IsWord('VALUE') then
    begin
      Next;
      var Key := ConcatStrings;
      AWriter.Align4;
      var Start := AWriter.Position;
      AWriter.U16(0);
      AWriter.U16(0);
      if AIsText then
      begin
        { a string: its length in characters, the terminator included }
        var Value := '';
        if IsSymbol(',') then
        begin
          Next;
          if (Peek.Kind = 'S') or (Peek.Kind = 'W') then
            Value := ConcatStrings;
        end;
        AWriter.U16(1);
        AWriter.WideZ(Key);
        AWriter.Align4;
        AWriter.WideZ(Value);
        AWriter.PatchU16(Start + 2, Length(Value) + 1);
      end
      else
      begin
        { numbers (the Translation: language and code page), 16 bits each }
        AWriter.U16(0);
        AWriter.WideZ(Key);
        AWriter.Align4;
        var Count := 0;
        while IsSymbol(',') do
        begin
          Next;
          AWriter.U16(Integer(Expression and $FFFF));
          Inc(Count);
        end;
        AWriter.PatchU16(Start + 2, Count * 2);
      end;
      AWriter.PatchU16(Start, AWriter.Position - Start);
    end
    else
      Error('LUMIRES0017', 'BLOCK or VALUE is expected');
  end;
  Next;
  Result := AWriter.Position;
end;

procedure TCompiler.VersionInfo(const ANameId: TResId);
begin
  var FileVersion: Int64 := 0;
  var ProductVersion: Int64 := 0;
  var FlagsMask: Int64 := 0;
  var FileFlags: Int64 := 0;
  var FileOS: Int64 := 0;
  var FileType: Int64 := 0;
  var FileSubtype: Int64 := 0;
  var FileMajor := 0;
  var ProductMajor := 0;
  var FileLow := 0;
  var ProductLow := 0;
  { the fixed information, then BEGIN }
  while not IsWord('BEGIN') do
  begin
    if AtEnd then
      Error('LUMIRES0015', 'BEGIN is missing');
    var Word := UpperCase(Next.Text);
    if (Word = 'FILEVERSION') or (Word = 'PRODUCTVERSION') then
    begin
      var Parts: array[0..3] of Integer;
      for var I := 0 to 3 do
      begin
        if I > 0 then
        begin
          if not IsSymbol(',') then
            Error('LUMIRES0018', Word + ' has four numbers');
          Next;
        end;
        Parts[I] := Integer(Expression and $FFFF);
      end;
      if Word = 'FILEVERSION' then
      begin
        FileMajor := (Parts[0] shl 16) or Parts[1];
        FileLow := (Parts[2] shl 16) or Parts[3];
      end
      else
      begin
        ProductMajor := (Parts[0] shl 16) or Parts[1];
        ProductLow := (Parts[2] shl 16) or Parts[3];
      end;
    end
    else if Word = 'FILEFLAGSMASK' then FlagsMask := Expression
    else if Word = 'FILEFLAGS' then FileFlags := Expression
    else if Word = 'FILEOS' then FileOS := Expression
    else if Word = 'FILETYPE' then FileType := Expression
    else if Word = 'FILESUBTYPE' then FileSubtype := Expression
    else
      Error('LUMIRES0019', 'unknown VERSIONINFO statement ' + Word);
  end;
  var Writer := TByteWriter.Create;
  try
    Writer.U16(0);
    Writer.U16(52);
    Writer.U16(0);
    Writer.WideZ('VS_VERSION_INFO');
    Writer.Align4;
    Writer.U32($FEEF04BD);
    Writer.U32($00010000);
    Writer.U32(FileMajor);
    Writer.U32(FileLow);
    Writer.U32(ProductMajor);
    Writer.U32(ProductLow);
    Writer.U32(FlagsMask);
    Writer.U32(FileFlags);
    Writer.U32(FileOS);
    Writer.U32(FileType);
    Writer.U32(FileSubtype);
    Writer.U32(0);
    Writer.U32(0);
    VersionBlock(Writer, 'VS_VERSION_INFO', False);
    Writer.PatchU16(0, Writer.Position);
    Add(NumId(RT_VERSION), ANameId, FlagsData, Writer.ToBytes);
  finally
    Writer.Free;
  end;
end;

procedure TCompiler.Statement;
begin
  if IsWord('LANGUAGE') then
  begin
    Next;
    FLang := LangValue;
    Exit;
  end;
  if IsWord('STRINGTABLE') then
  begin
    Next;
    StringTable;
    Exit;
  end;
  var NameToken := Peek;
  var Id := ParseId;
  var TypeToken := Peek;
  var TypeId := ParseType;
  if (not TypeId.IsName) and (TypeId.Num = RT_VERSION) then
  begin
    VersionInfo(Id);
    Exit;
  end;
  { memory options }
  while (Peek.Kind = 'I') and not IsWord('BEGIN') do
    Next;
  if IsWord('BEGIN') then
  begin
    if (not TypeId.IsName) and ((TypeId.Num = RT_GROUP_ICON) or (TypeId.Num = RT_GROUP_CURSOR) or (TypeId.Num = RT_BITMAP)) then
      Error('LUMIRES0030', 'an ICON, CURSOR or BITMAP is a file: its name in quotes');
    Add(TypeId, Id, FlagsData, InlineData);
    Exit;
  end;
  var FileToken := Peek;
  if FileToken.Kind <> 'S' then
    Error('LUMIRES0031', 'a file name in quotes or BEGIN is expected after ' + (if TypeToken.Kind = 'I' then TypeToken.Text else 'the type'));
  Next;
  var Data := ReadResourceFile(FileToken);
  if not TypeId.IsName then
    case TypeId.Num of
      RT_GROUP_ICON: begin AddIcon(Id, Data, False, FileToken); Exit; end;
      RT_GROUP_CURSOR: begin AddIcon(Id, Data, True, FileToken); Exit; end;
      RT_BITMAP: begin AddBitmap(Id, Data, FileToken); Exit; end;
    end;
  Add(TypeId, Id, FlagsData, Data);
  if NameToken.Kind = #0 then
    Exit;
end;

procedure TCompiler.Compile;
begin
  while not AtEnd do
    Statement;
  { the string tables, as 16-string bundles }
  for var I := 0 to Bundles.Count - 1 do
  begin
    var Bundle := Bundles[I];
    var Writer := TByteWriter.Create;
    try
      for var J := 0 to 15 do
      begin
        if Bundle.Defined[J] then
        begin
          Writer.U16(Length(Bundle.Texts[J]));
          Writer.Wide(Bundle.Texts[J]);
        end
        else
          Writer.U16(0);
      end;
      var Saved := FLang;
      FLang := Bundle.Lang;
      Add(NumId(RT_STRING), NumId(Bundle.BundleId), FlagsData, Writer.ToBytes);
      FLang := Saved;
    finally
      Writer.Free;
    end;
  end;
end;

procedure TCompiler.Save(const APath: string);
begin
  var Writer := TByteWriter.Create;
  try
    { the empty first resource that marks a 32-bit .res }
    Writer.U32(0);
    Writer.U32(32);
    Writer.U16($FFFF);
    Writer.U16(0);
    Writer.U16($FFFF);
    Writer.U16(0);
    Writer.U32(0);
    Writer.U16(0);
    Writer.U16(0);
    Writer.U32(0);
    Writer.U32(0);
    for var I := 0 to Entries.Count - 1 do
    begin
      var Entry := Entries[I];
      var Head := TByteWriter.Create;
      try
        Head.ResId(Entry.TypeId);
        Head.ResId(Entry.NameId);
        Head.Align4;
        Head.U32(0);
        Head.U16(Entry.Flags);
        Head.U16(Entry.Lang);
        Head.U32(0);
        Head.U32(0);
        Writer.U32(Length(Entry.Data));
        Writer.U32(Head.Position + 8);
        Writer.Bytes(Head.ToBytes);
      finally
        Head.Free;
      end;
      Writer.Bytes(Entry.Data);
      Writer.Align4;
    end;
    var Stream := TFileStream.Create(APath, fmCreate);
    try
      var Data := Writer.ToBytes;
      if Length(Data) > 0 then
        Stream.WriteBuffer(Data[0], Length(Data));
    finally
      Stream.Free;
    end;
  finally
    Writer.Free;
  end;
end;

{ ---- the command line ---- }

function Run: Integer;
begin
  var Script := '';
  var Output := '';
  var IncludeDirs := TStringList.Create;
  var Defines := TStringList.Create;
  try
    var I := 1;
    while I <= ParamCount do
    begin
      var Arg := ParamStr(I);
      if (Arg = '-o') and (I < ParamCount) then
      begin
        Inc(I);
        Output := ParamStr(I);
      end
      else if (Arg = '-I') and (I < ParamCount) then
      begin
        Inc(I);
        IncludeDirs.Add(ParamStr(I));
      end
      else if (Arg = '-D') and (I < ParamCount) then
      begin
        Inc(I);
        Defines.Add(ParamStr(I));
      end
      else if (Arg = '-of') and (I < ParamCount) then
        Inc(I)  { fpcres's "-of res": the only format there is }
      else if Copy(Arg, 1, 2) = '-I' then
        IncludeDirs.Add(Copy(Arg, 3, MaxInt))
      else if Copy(Arg, 1, 2) = '-D' then
        Defines.Add(Copy(Arg, 3, MaxInt))
      else if (Arg <> '') and (Arg[1] = '-') then
      begin
        WriteLn(ErrOutput, 'lumires: unknown option ' + Arg);
        Exit(2);
      end
      else
        Script := Arg;
      Inc(I);
    end;
    if Script = '' then
    begin
      WriteLn('lumires <script.rc> [-o <file.res>] [-I <dir>]... [-D <name>[=<value>]]...');
      Exit(2);
    end;
    if Output = '' then
      Output := ChangeFileExt(Script, '.res');
    var Lexer := TLexer.Create(IncludeDirs);
    try
      for var J := 0 to Defines.Count - 1 do
      begin
        var Equal := Pos('=', Defines[J]);
        if Equal > 0 then
          Lexer.Define(Copy(Defines[J], 1, Equal - 1), Copy(Defines[J], Equal + 1, MaxInt))
        else
          Lexer.Define(Defines[J], '1');
      end;
      var Compiler: TCompiler := nil;
      try
        if not FileExists(Script) then
          Fail(Script, 0, 'LUMIRES0001', 'script not found');
        Lexer.LexFile(Script, 0);
        Compiler := TCompiler.Create(Lexer.Tokens, IncludeDirs);
        Compiler.Compile;
        Compiler.Save(Output);
        Result := 0;
      finally
        Compiler.Free;
      end;
    finally
      Lexer.Free;
    end;
  finally
    Defines.Free;
    IncludeDirs.Free;
  end;
end;

begin
  try
    ExitCode := Run;
  except
    on E: ERcError do
    begin
      if E.Line > 0 then
        WriteLn(ErrOutput, E.FileName + '(' + IntToStr(E.Line) + '): error ' + E.Code + ': ' + E.Message)
      else
        WriteLn(ErrOutput, E.FileName + ': error ' + E.Code + ': ' + E.Message);
      ExitCode := 1;
    end;
    on E: Exception do
    begin
      WriteLn(ErrOutput, 'lumires: error LUMIRES0000: ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
