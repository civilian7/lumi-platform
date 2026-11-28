program lumilsp;

{ Language server (LSP 3.17, JSON-RPC over stdin/stdout) for platform
  projects.

  Diagnostics come from the build tool itself: on open and on save the server
  runs `lumi check --json` (or `lumi build --json`) for the project that holds the
  document (the nearest directory with lumi.json) and publishes what it
  reports - compiler errors, form-file errors, mode violations. Editors, AI
  agents and the command line therefore see one and the same set of
  diagnostics. }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Process, fpjson, jsonparser, LumiUses;

var
  StdIn, StdOut: THandleStream;
  Published: TStringList;   // file URIs that currently carry diagnostics
  LumiExe: string;

function JStr(O: TJSONObject; const AName: string): string;
var
  D: TJSONData;
begin
  Result := '';
  if O = nil then Exit;
  D := O.Find(UTF8Encode(AName));
  if Assigned(D) and (D.JSONType = jtString) then Result := D.AsUnicodeString;
end;

function JInt(O: TJSONObject; const AName: string; ADefault: Integer): Integer;
var
  D: TJSONData;
begin
  D := O.Find(UTF8Encode(AName));
  if Assigned(D) and (D.JSONType = jtNumber) then Result := D.AsInteger else Result := ADefault;
end;

{ ---- framing ---- }

function ReadMessage(out AJson: TJSONObject): Boolean;
var
  Line: RawByteString;
  C: AnsiChar;
  Len: Integer;
  Body: RawByteString;
begin
  Result := False;
  Len := -1;
  repeat
    Line := '';
    repeat
      if StdIn.Read(C, 1) <> 1 then
        Exit;
      if C <> #10 then
        Line := Line + C;
    until C = #10;
    if (Line <> '') and (Line[Length(Line)] = #13) then
      SetLength(Line, Length(Line) - 1);
    if Pos('Content-Length:', Line) = 1 then
      Len := StrToIntDef(Trim(string(Copy(Line, 16, MaxInt))), -1);
  until Line = '';
  if Len < 0 then
    Exit;
  SetLength(Body, Len);
  if (Len > 0) and (StdIn.Read(Body[1], Len) <> Len) then
    Exit;
  AJson := TJSONObject(GetJSON(Body));
  Result := True;
end;

procedure Send(AJson: TJSONObject);
var
  Body, Head: RawByteString;
begin
  Body := AJson.AsJSON;
  Head := 'Content-Length: ' + RawByteString(IntToStr(Length(Body))) + #13#10#13#10;
  StdOut.WriteBuffer(Head[1], Length(Head));
  StdOut.WriteBuffer(Body[1], Length(Body));
  AJson.Free;
end;

procedure Reply(AId: TJSONData; AResult: TJSONData);
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.Add('jsonrpc', '2.0');
  O.Add('id', AId.Clone);
  O.Add('result', AResult);
  Send(O);
end;

procedure Notify(const AMethod: string; AParams: TJSONObject);
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  O.Add('jsonrpc', '2.0');
  O.Add('method', TJSONString.Create(UTF8Encode(AMethod)));
  O.Add('params', AParams);
  Send(O);
end;

{ ---- URIs ---- }

function UriToPath(const AUri: string): string;
var
  S: RawByteString;
  I: Integer;
begin
  S := UTF8Encode(AUri);
  if Pos('file:///', S) = 1 then
    Delete(S, 1, 8);
  I := 1;
  Result := '';
  while I <= Length(S) do
  begin
    if (S[I] = '%') and (I + 2 <= Length(S)) then
    begin
      Result := Result + '';
      S[I] := AnsiChar(StrToInt('$' + string(Copy(S, I + 1, 2))));
      Delete(S, I + 1, 2);
    end;
    Inc(I);
  end;
  Result := StringReplace(UTF8Decode(S), '/', '\', [rfReplaceAll]);
end;

function PathToUri(const APath: string): string;
var
  S: RawByteString;
  I: Integer;
  C: AnsiChar;
begin
  S := UTF8Encode(StringReplace(ExpandFileName(APath), '\', '/', [rfReplaceAll]));
  Result := 'file:///';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C in ['A'..'Z', 'a'..'z', '0'..'9', '/', '-', '_', '.', '~'] then
      Result := Result + string(C)
    else if (C = ':') and (I = 2) then
      Result := Result + '%3A'
    else
      Result := Result + '%' + IntToHex(Ord(C), 2);
  end;
end;

function ProjectDirOf(const APath: string): string;
var
  D: string;
begin
  D := ExtractFileDir(APath);
  while D <> '' do
  begin
    if FileExists(IncludeTrailingPathDelimiter(D) + 'lumi.json') then
      Exit(D);
    if ExtractFileDir(D) = D then Break;
    D := ExtractFileDir(D);
  end;
  Result := '';
end;

{ ---- diagnostics ---- }

function RunLumi(const ADir: string): TJSONObject;
var
  P: TProcess;
  Buf: TStringStream;
  Chunk: array[0..4095] of Byte;
  N: Integer;
begin
  P := TProcess.Create(nil);
  Buf := TStringStream.Create('');
  try
    P.Executable := LumiExe;
    P.Parameters.Add('build');
    P.Parameters.Add(ADir);
    P.Parameters.Add('--json');
    P.Options := [poUsePipes, poNoConsole];
    P.Execute;
    repeat
      N := P.Output.Read(Chunk, SizeOf(Chunk));
      if N > 0 then Buf.Write(Chunk, N);
    until (N = 0) and not P.Running;
    P.WaitOnExit;
    Result := TJSONObject(GetJSON(Buf.DataString));
  finally
    Buf.Free;
    P.Free;
  end;
end;

procedure PublishFor(const ADocPath: string);
var
  Dir, Uri: string;
  R: TJSONObject;
  Diags: TJSONArray;
  ByFile: TStringList;
  I, K, L, C: Integer;
  D, LspDiag, Range, Start, Stop, Params: TJSONObject;
  Item: TJSONArray;
begin
  Dir := ProjectDirOf(ADocPath);
  if Dir = '' then
    Exit;
  R := RunLumi(Dir);
  ByFile := TStringList.Create;
  ByFile.OwnsObjects := True;
  try
    Diags := R.Get('diagnostics', TJSONArray(nil));
    if Assigned(Diags) then
      for I := 0 to Diags.Count - 1 do
      begin
        D := Diags.Objects[I];
        Uri := PathToUri(JStr(D, 'file'));
        K := ByFile.IndexOf(Uri);
        if K < 0 then
          K := ByFile.AddObject(Uri, TJSONArray.Create);
        L := JInt(D, 'line', 1) - 1;
        if L < 0 then L := 0;
        C := JInt(D, 'column', 1) - 1;
        if C < 0 then C := 0;
        Start := TJSONObject.Create(['line', L, 'character', C]);
        Stop := TJSONObject.Create(['line', L, 'character', C + 1]);
        Range := TJSONObject.Create(['start', Start, 'end', Stop]);
        LspDiag := TJSONObject.Create;
        LspDiag.Add('range', Range);
        if JStr(D, 'severity') = 'warning' then LspDiag.Add('severity', 2) else LspDiag.Add('severity', 1);
        LspDiag.Add('code', TJSONString.Create(UTF8Encode(JStr(D, 'code'))));
        LspDiag.Add('source', 'lumi');
        LspDiag.Add('message', TJSONString.Create(UTF8Encode(JStr(D, 'message'))));
        { lumi's fix rides along, for the code action }
        if D.Find('fix') is TJSONObject then
          LspDiag.Add('data', D.Find('fix').Clone);
        TJSONArray(ByFile.Objects[K]).Add(LspDiag);
      end;
    { clear files that no longer have diagnostics }
    for I := 0 to Published.Count - 1 do
      if ByFile.IndexOf(Published[I]) < 0 then
      begin
        Params := TJSONObject.Create;
        Params.Add('uri', TJSONString.Create(UTF8Encode(Published[I])));
        Params.Add('diagnostics', TJSONArray.Create);
        Notify('textDocument/publishDiagnostics', Params);
      end;
    Published.Clear;
    for I := 0 to ByFile.Count - 1 do
    begin
      Item := TJSONArray(ByFile.Objects[I]);
      ByFile.Objects[I] := nil;
      Params := TJSONObject.Create;
      Params.Add('uri', TJSONString.Create(UTF8Encode(ByFile[I])));
      Params.Add('diagnostics', Item);
      Notify('textDocument/publishDiagnostics', Params);
      Published.Add(ByFile[I]);
    end;
  finally
    ByFile.Free;
    R.Free;
  end;
end;

{ ---- quick fixes: add a missing unit to uses, remove an unused one ---- }

function PosJson(const AText: string; AOffset: Integer): TJSONObject;
var
  L, C: Integer;
begin
  OffsetToPos(AText, AOffset, L, C);
  Result := TJSONObject.Create(['line', L, 'character', C]);
end;

function CodeActions(AParams: TJSONObject): TJSONArray;
var
  Uri, Path, Text, AddU, RemoveU, Title: string;
  Diags: TJSONArray;
  D, Fix, Edit, Changes, Action: TJSONObject;
  I: Integer;
  E: TTextEdit;
  Ok, Bom: Boolean;
begin
  Result := TJSONArray.Create;
  Uri := JStr(TJSONObject(AParams.FindPath('textDocument')), 'uri');
  Path := UriToPath(Uri);
  if not FileExists(Path) then
    Exit;
  Text := ReadSource(Path, Bom);
  Diags := TJSONArray(AParams.FindPath('context.diagnostics'));
  if not Assigned(Diags) then
    Exit;
  for I := 0 to Diags.Count - 1 do
  begin
    D := Diags.Objects[I];
    if not (D.Find('data') is TJSONObject) then
      Continue;
    Fix := TJSONObject(D.Find('data'));
    AddU := JStr(Fix, 'addUses');
    RemoveU := JStr(Fix, 'removeUses');
    if AddU <> '' then
    begin
      Ok := AddUsesEdit(Text, AddU, E);
      Title := 'Add ' + AddU + ' to uses';
    end
    else if RemoveU <> '' then
    begin
      Ok := RemoveUsesEdit(Text, RemoveU, E);
      Title := 'Remove ' + RemoveU + ' from uses';
    end
    else
      Ok := False;
    if not Ok then
      Continue;
    Edit := TJSONObject.Create(['range', TJSONObject.Create(['start', PosJson(Text, E.Start),
      'end', PosJson(Text, E.Start + E.Length)]), 'newText', TJSONString.Create(UTF8Encode(E.Text))]);
    Changes := TJSONObject.Create;
    Changes.Add(UTF8Encode(Uri), TJSONArray.Create([Edit]));
    Action := TJSONObject.Create;
    Action.Add('title', TJSONString.Create(UTF8Encode(Title)));
    Action.Add('kind', 'quickfix');
    Action.Add('isPreferred', True);
    Action.Add('diagnostics', TJSONArray.Create([D.Clone]));
    Action.Add('edit', TJSONObject.Create(['changes', Changes]));
    Result.Add(Action);
  end;
end;

{ ---- completion in form files ----
  What a form file can say comes from the program itself: the build's form
  check writes out\formschema.json (UI.FormFile.FormSchemaJson) - the forms,
  their component fields, and every class with its published properties.
  The block the cursor is in is found by reading the text before it. }

type
  TDocText = class
    Text: string;
  end;

var
  Docs: TStringList;   // uri -> TDocText, the editor's current text

function DocText(const AUri: string): string;
begin
  var Index := Docs.IndexOf(AUri);
  if Index >= 0 then
    Exit(TDocText(Docs.Objects[Index]).Text);
  Result := '';
  var Path := UriToPath(AUri);
  if FileExists(Path) then
  begin
    var Lines := TStringList.Create;
    try
      Lines.LoadFromFile(Path, TEncoding.UTF8);
      Result := Lines.Text;
    finally
      Lines.Free;
    end;
  end;
end;

procedure SetDocText(const AUri, AText: string);
begin
  var Index := Docs.IndexOf(AUri);
  if Index < 0 then
    Index := Docs.AddObject(AUri, TDocText.Create);
  TDocText(Docs.Objects[Index]).Text := AText;
end;

function LoadSchema(const ADocPath: string): TJSONObject;
begin
  Result := nil;
  var Dir := ProjectDirOf(ADocPath);
  if Dir = '' then
    Exit;
  var SchemaFile := IncludeTrailingPathDelimiter(Dir) + 'out\formschema.json';
  if not FileExists(SchemaFile) then
    Exit;
  var Lines := TStringList.Create;
  try
    Lines.LoadFromFile(SchemaFile, TEncoding.UTF8);
    var Data := GetJSON(UTF8Encode(Lines.Text));
    if Data is TJSONObject then
      Result := TJSONObject(Data)
    else
      Data.Free;
  finally
    Lines.Free;
  end;
end;

function SchemaClass(ASchema: TJSONObject; const AName: string): TJSONObject;
begin
  Result := nil;
  var Classes := ASchema.Find('classes');
  if (AName <> '') and (Classes is TJSONObject) and (TJSONObject(Classes).Find(UTF8Encode(AName)) is TJSONObject) then
    Result := TJSONObject(TJSONObject(Classes).Find(UTF8Encode(AName)));
end;

function SchemaProp(ASchema: TJSONObject; const AClassName, AProp: string): TJSONObject;
begin
  Result := nil;
  var ClassInfo := SchemaClass(ASchema, AClassName);
  if ClassInfo = nil then
    Exit;
  var Props := ClassInfo.Find('props');
  if Props is TJSONArray then
    for var Index := 0 to TJSONArray(Props).Count - 1 do
      if SameText(JStr(TJSONArray(Props).Objects[Index], 'name'), AProp) then
        Exit(TJSONArray(Props).Objects[Index]);
end;

{ is AClass one of the forms? }
function IsFormClass(ASchema: TJSONObject; const AClass: string): Boolean;
begin
  Result := False;
  var Forms := ASchema.Find('forms');
  if Forms is TJSONArray then
    for var Index := 0 to TJSONArray(Forms).Count - 1 do
      if SameText(JStr(TJSONArray(Forms).Objects[Index], 'class'), AClass) then
        Exit(True);
end;

{ the class of a component field of the form class (an inherited block) }
function FieldClass(ASchema: TJSONObject; const AFormClass, AField: string): string;
begin
  Result := '';
  var Forms := ASchema.Find('forms');
  if not (Forms is TJSONArray) then
    Exit;
  for var Index := 0 to TJSONArray(Forms).Count - 1 do
  begin
    var Form := TJSONArray(Forms).Objects[Index];
    if SameText(JStr(Form, 'class'), AFormClass) and (Form.Find('fields') is TJSONObject) then
      Exit(JStr(TJSONObject(Form.Find('fields')), AField));
  end;
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ The classes of the blocks open before the text's end (innermost last; ''
  where not known, '[' for a [ ] list); ARoot gets the form's class.
  Strings and comments are skipped. }
function OpenBlocks(const AText: string; ASchema: TJSONObject; out ARoot: string): TStringList;
begin
  Result := TStringList.Create;
  ARoot := '';
  var Recent := TStringList.Create;   // the tokens since the last brace
  try
    var Index := 1;
    while Index <= Length(AText) do
    begin
      var Ch := AText[Index];
      if (Ch = '/') and (Index < Length(AText)) and (AText[Index + 1] = '/') then
      begin
        while (Index <= Length(AText)) and (AText[Index] <> #10) do
          Inc(Index);
        Continue;
      end;
      if (Ch = '/') and (Index < Length(AText)) and (AText[Index + 1] = '*') then
      begin
        var Close := Pos('*/', AText, Index + 2);
        Index := if Close = 0 then Length(AText) + 1 else Close + 2;
        Continue;
      end;
      if Ch = '"' then
      begin
        if Copy(AText, Index, 3) = '"""' then
        begin
          var Close := Pos('"""', AText, Index + 3);
          Index := if Close = 0 then Length(AText) + 1 else Close + 3;
        end
        else
        begin
          Inc(Index);
          while (Index <= Length(AText)) and not (AText[Index] in ['"', #10]) do
            Inc(Index, if AText[Index] = '\' then 2 else 1);
          Inc(Index);
        end;
        Recent.Add('"');
        Continue;
      end;
      if IsIdentChar(Ch) then
      begin
        var Start := Index;
        while (Index <= Length(AText)) and IsIdentChar(AText[Index]) do
          Inc(Index);
        Recent.Add(Copy(AText, Start, Index - Start));
        Continue;
      end;
      case Ch of
        '{':
          begin
            var Count := Recent.Count;
            var Opened := '';
            if (Count >= 3) and (Recent[Count - 2] = 'extends') then
              Opened := Recent[Count - 3]
            else if (Count >= 3) and (Recent[Count - 2] = ':') then
              Opened := Recent[Count - 1]
            else if (Count >= 2) and (Recent[Count - 2] = 'inherited') then
              Opened := FieldClass(ASchema, ARoot, Recent[Count - 1])
            else if (Count >= 2) and (Recent[Count - 1] = '=') and (Result.Count > 0) then
            begin
              var Prop := SchemaProp(ASchema, Result[Result.Count - 1], Recent[Count - 2]);
              if Assigned(Prop) then
                Opened := JStr(Prop, 'class');
            end;
            if (Result.Count = 0) and (ARoot = '') then
              ARoot := Opened;
            Result.Add(Opened);
            Recent.Clear;
          end;
        '}':
          begin
            if (Result.Count > 0) and (Result[Result.Count - 1] <> '[') then
              Result.Delete(Result.Count - 1);
            Recent.Clear;
          end;
        '[':
          begin
            Result.Add('[');
            Recent.Clear;
          end;
        ']':
          begin
            if (Result.Count > 0) and (Result[Result.Count - 1] = '[') then
              Result.Delete(Result.Count - 1);
            Recent.Clear;
          end;
        ':', '=':
          Recent.Add(Ch);
        #10:
          { a property's value ends with its line: what follows is not "Name =" any more }
          if (Recent.Count > 0) and (Recent[Recent.Count - 1] <> ':') and (Recent[Recent.Count - 1] <> '=') then
            Recent.Clear;
      end;
      Inc(Index);
    end;
  finally
    Recent.Free;
  end;
end;

function Item(const ALabel: string; AKind: Integer; const ADetail: string): TJSONObject;
begin
  Result := TJSONObject.Create(['label', TJSONString.Create(UTF8Encode(ALabel)), 'kind', AKind,
    'detail', TJSONString.Create(UTF8Encode(ADetail))]);
end;

const
  KindValue = 12;
  KindClass = 7;
  KindProperty = 10;
  KindEnumMember = 20;
  KindReference = 18;
  KindSnippet = 15;

function Completion(AParams: TJSONObject): TJSONObject;
begin
  var Items := TJSONArray.Create;
  Result := TJSONObject.Create(['isIncomplete', False, 'items', Items]);
  var Uri := JStr(TJSONObject(AParams.FindPath('textDocument')), 'uri');
  if not SameText(ExtractFileExt(UriToPath(Uri)), '.form') then
    Exit;
  var Schema := LoadSchema(UriToPath(Uri));
  if Schema = nil then
    Exit;
  try
    var Text := DocText(Uri).Replace(#13, '');
    var LineIndex := JInt(TJSONObject(AParams.FindPath('position')), 'line', 0);
    var Column := JInt(TJSONObject(AParams.FindPath('position')), 'character', 0);
    var Lines := Text.Split([#10]);
    if LineIndex > High(Lines) then
      Exit;
    var Before := '';
    for var Index := 0 to LineIndex - 1 do
      Before := Before + Lines[Index] + #10;
    var LinePrefix := Copy(Lines[LineIndex], 1, Column);
    var Root: string;
    var Blocks := OpenBlocks(Before + LinePrefix, Schema, Root);
    try
      var Current := if Blocks.Count > 0 then Blocks[Blocks.Count - 1] else '';
      var Trimmed := Trim(LinePrefix);
      var Equals := Pos('=', Trimmed);
      var Colon := Pos(':', Trimmed);
      if Equals > 0 then
      begin
        { a value: Name = | ; inside a set: Name = [a, | }
        var PropName := Trim(Copy(Trimmed, 1, Equals - 1));
        var Owner := Current;
        if Current = '[' then
          Owner := if Blocks.Count > 1 then Blocks[Blocks.Count - 2] else '';
        var Prop := SchemaProp(Schema, Owner, PropName);
        if Prop = nil then
          Exit;
        var Kind := JStr(Prop, 'kind');
        if (Kind = 'enum') or (Kind = 'set') then
        begin
          var Values := Prop.Find('values');
          if Values is TJSONArray then
            for var Index := 0 to TJSONArray(Values).Count - 1 do
              Items.Add(Item(TJSONArray(Values).Strings[Index], KindEnumMember, PropName));
        end
        else if Kind = 'boolean' then
        begin
          Items.Add(Item('true', KindValue, PropName));
          Items.Add(Item('false', KindValue, PropName));
        end
        else if Kind = 'reference' then
        begin
          { the components of this form file: "Name: Type {" }
          for var Line in Lines do
          begin
            var Declaration := Trim(Line);
            var DeclColon := Pos(':', Declaration);
            if (DeclColon > 1) and Declaration.EndsWith('{') and not Declaration.StartsWith('form ') then
              Items.Add(Item(Trim(Copy(Declaration, 1, DeclColon - 1)), KindReference,
                Trim(Copy(Declaration, DeclColon + 1, Length(Declaration) - DeclColon - 1))));
          end;
        end
        else if (Kind = 'picture') or (Kind = 'lines') or (Kind = 'text') then
          Items.Add(Item('file("")', KindSnippet, 'a ' + Kind + ' from a file beside the form'));
      end
      else if Colon > 0 then
      begin
        { a new component: Name: | }
        var Classes := Schema.Find('classes');
        if Classes is TJSONObject then
          for var Index := 0 to TJSONObject(Classes).Count - 1 do
            if (TJSONObject(Classes).Items[Index] is TJSONObject) and
              TJSONObject(TJSONObject(Classes).Items[Index]).Get('component', False) and
              { a form is not placed on another form }
              (IsFormClass(Schema, UTF8Decode(TJSONObject(Classes).Names[Index])) = False) then
              Items.Add(Item(UTF8Decode(TJSONObject(Classes).Names[Index]), KindClass,
                JStr(TJSONObject(TJSONObject(Classes).Items[Index]), 'parent')));
      end
      else if (Current <> '') and (Current <> '[') then
      begin
        { a property of the block's class }
        var ClassInfo := SchemaClass(Schema, Current);
        if ClassInfo = nil then
          Exit;
        var Props := ClassInfo.Find('props');
        var HasBounds := 0;
        if Props is TJSONArray then
          for var Index := 0 to TJSONArray(Props).Count - 1 do
          begin
            var Prop := TJSONArray(Props).Objects[Index];
            var PropName := JStr(Prop, 'name');
            if SameText(PropName, 'Name') then
              Continue;
            if SameText(PropName, 'Left') or SameText(PropName, 'Top') or SameText(PropName, 'Width') or
              SameText(PropName, 'Height') then
              Inc(HasBounds);
            Items.Add(Item(PropName, KindProperty, JStr(Prop, 'kind') +
              (if JStr(Prop, 'class') <> '' then ' ' + JStr(Prop, 'class') else '')));
          end;
        if HasBounds = 4 then
          Items.Add(Item('Bounds', KindProperty, '(left, top, width, height)'));
      end;
    finally
      Blocks.Free;
    end;
  finally
    Schema.Free;
  end;
end;

{ ---- go to definition in form files: an event's handler in the unit, a
  referenced component's declaration in the form file ---- }

function LocationJson(const APath: string; ALine, AColumn: Integer): TJSONObject;
begin
  var Position := TJSONObject.Create(['line', ALine, 'character', AColumn]);
  Result := TJSONObject.Create(['uri', TJSONString.Create(UTF8Encode(PathToUri(APath))),
    'range', TJSONObject.Create(['start', Position, 'end', Position.Clone])]);
end;

{ "procedure TClass.AMethod" in the project's units, for AClass and its ancestors }
function FindHandler(ASchema: TJSONObject; const AProjectDir, AClass, AMethod: string): TJSONObject;
begin
  Result := nil;
  var Candidates := TStringList.Create;
  var Lines := TStringList.Create;
  try
    var Current := AClass;
    while (Current <> '') and (Candidates.IndexOf(Current) < 0) do
    begin
      Candidates.Add(Current);
      var ClassInfo := SchemaClass(ASchema, Current);
      Current := if Assigned(ClassInfo) then JStr(ClassInfo, 'parent') else '';
    end;
    var Search: TSearchRec;
    if FindFirst(IncludeTrailingPathDelimiter(AProjectDir) + '*.pas', faAnyFile, Search) <> 0 then
      Exit;
    try
      repeat
        var UnitPath := IncludeTrailingPathDelimiter(AProjectDir) + Search.Name;
        Lines.LoadFromFile(UnitPath, TEncoding.UTF8);
        for var LineIndex := 0 to Lines.Count - 1 do
        begin
          var Line := Trim(Lines[LineIndex]);
          if not (Line.StartsWith('procedure ', True) or Line.StartsWith('function ', True)) then
            Continue;
          for var Candidate in Candidates do
          begin
            var Wanted := Candidate + '.' + AMethod;
            var At := Pos(LowerCase(Wanted), LowerCase(Line));
            if (At > 0) and ((At + Length(Wanted) > Length(Line)) or not IsIdentChar(Line[At + Length(Wanted)])) then
              Exit(LocationJson(UnitPath, LineIndex, Pos(LowerCase(Wanted), LowerCase(Lines[LineIndex])) - 1));
          end;
        end;
      until FindNext(Search) <> 0;
    finally
      FindClose(Search);
    end;
  finally
    Lines.Free;
    Candidates.Free;
  end;
end;

function Definition(AParams: TJSONObject): TJSONData;
begin
  Result := TJSONNull.Create;
  var Uri := JStr(TJSONObject(AParams.FindPath('textDocument')), 'uri');
  var Path := UriToPath(Uri);
  if not SameText(ExtractFileExt(Path), '.form') then
    Exit;
  var Schema := LoadSchema(Path);
  if Schema = nil then
    Exit;
  try
    var Lines := DocText(Uri).Replace(#13, '').Split([#10]);
    var LineIndex := JInt(TJSONObject(AParams.FindPath('position')), 'line', 0);
    if LineIndex > High(Lines) then
      Exit;
    { Name = Value: the word after = is what the cursor names }
    var Line := Lines[LineIndex];
    var Equals := Pos('=', Line);
    if Equals = 0 then
      Exit;
    var PropName := Trim(Copy(Line, 1, Equals - 1));
    var Value := Trim(Copy(Line, Equals + 1, MaxInt));
    if (Value = '') or not IsIdentChar(Value[1]) then
      Exit;
    var Before := '';
    for var Index := 0 to LineIndex - 1 do
      Before := Before + Lines[Index] + #10;
    var Root: string;
    var Blocks := OpenBlocks(Before, Schema, Root);
    try
      var Owner := if Blocks.Count > 0 then Blocks[Blocks.Count - 1] else '';
      var Prop := SchemaProp(Schema, Owner, PropName);
      if Prop = nil then
        Exit;
      if JStr(Prop, 'kind') = 'event' then
      begin
        var Found := FindHandler(Schema, ProjectDirOf(Path), Root, Value);
        if Assigned(Found) then
        begin
          Result.Free;
          Result := Found;
        end;
      end
      else if JStr(Prop, 'kind') = 'reference' then
        for var Index := 0 to High(Lines) do
        begin
          var Declaration := TrimLeft(Lines[Index]);
          if Declaration.StartsWith(Value) and (Length(Declaration) > Length(Value)) and
            (Trim(Copy(Declaration, Length(Value) + 1, MaxInt)).StartsWith(':')) then
          begin
            Result.Free;
            Result := LocationJson(Path, Index, Length(Lines[Index]) - Length(Declaration));
            Exit;
          end;
        end;
    finally
      Blocks.Free;
    end;
  finally
    Schema.Free;
  end;
end;

{ ---- dispatch ---- }

var
  Msg: TJSONObject;
  Method: string;
  Caps, Sync, Info: TJSONObject;
  ShutdownRequested: Boolean;
  Doc: TJSONObject;
begin
  StdIn := THandleStream.Create(GetStdHandle(STD_INPUT_HANDLE));
  StdOut := THandleStream.Create(GetStdHandle(STD_OUTPUT_HANDLE));
  Published := TStringList.Create;
  Docs := TStringList.Create;
  Docs.OwnsObjects := True;
  LumiExe := ExtractFilePath(ParamStr(0)) + 'lumi.exe';
  try
    while ReadMessage(Msg) do
    try
      Method := JStr(Msg, 'method');
      if Method = 'initialize' then
      begin
        { full text on change: completion reads the editor's text }
        Sync := TJSONObject.Create(['openClose', True, 'change', 1, 'save', TJSONObject.Create(['includeText', False])]);
        Caps := TJSONObject.Create(['textDocumentSync', Sync,
          'definitionProvider', True,
          'completionProvider', TJSONObject.Create(['triggerCharacters', TJSONArray.Create([' ', '=', ':', '[', ','])]),
          'codeActionProvider', TJSONObject.Create(['codeActionKinds', TJSONArray.Create(['quickfix'])])]);
        Info := TJSONObject.Create(['name', 'lumilsp', 'version', '0.1']);
        Reply(Msg.Find('id'), TJSONObject.Create(['capabilities', Caps, 'serverInfo', Info]));
      end
      else if Method = 'shutdown' then
      begin
        ShutdownRequested := True;
        Reply(Msg.Find('id'), TJSONNull.Create);
      end
      else if Method = 'exit' then
        Break
      else if (Method = 'textDocument/didOpen') or (Method = 'textDocument/didSave') then
      begin
        Doc := TJSONObject(Msg.FindPath('params.textDocument'));
        if Assigned(Doc) and (Doc.Find('text') is TJSONString) then
          SetDocText(JStr(Doc, 'uri'), JStr(Doc, 'text'));
        if Assigned(Doc) then
          PublishFor(UriToPath(JStr(Doc, 'uri')));
      end
      else if Method = 'textDocument/didChange' then
      begin
        Doc := TJSONObject(Msg.FindPath('params.textDocument'));
        var Changes := Msg.FindPath('params.contentChanges');
        if Assigned(Doc) and (Changes is TJSONArray) and (TJSONArray(Changes).Count > 0) then
          SetDocText(JStr(Doc, 'uri'), JStr(TJSONArray(Changes).Objects[TJSONArray(Changes).Count - 1], 'text'));
      end
      else if Method = 'textDocument/didClose' then
      begin
        Doc := TJSONObject(Msg.FindPath('params.textDocument'));
        if Assigned(Doc) and (Docs.IndexOf(JStr(Doc, 'uri')) >= 0) then
          Docs.Delete(Docs.IndexOf(JStr(Doc, 'uri')));
      end
      else if Method = 'textDocument/definition' then
        Reply(Msg.Find('id'), Definition(TJSONObject(Msg.Find('params'))))
      else if Method = 'textDocument/completion' then
        Reply(Msg.Find('id'), Completion(TJSONObject(Msg.Find('params'))))
      else if Method = 'textDocument/codeAction' then
        Reply(Msg.Find('id'), CodeActions(TJSONObject(Msg.Find('params'))))
      else if Assigned(Msg.Find('id')) then
        Reply(Msg.Find('id'), TJSONNull.Create);
    finally
      Msg.Free;
    end;
  finally
    Published.Free;
    StdOut.Free;
    StdIn.Free;
  end;
  if ShutdownRequested then Halt(0) else Halt(1);
end.
