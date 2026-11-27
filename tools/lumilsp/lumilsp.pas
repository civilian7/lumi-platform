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
  LumiExe := ExtractFilePath(ParamStr(0)) + 'lumi.exe';
  try
    while ReadMessage(Msg) do
    try
      Method := JStr(Msg, 'method');
      if Method = 'initialize' then
      begin
        Sync := TJSONObject.Create(['openClose', True, 'change', 0, 'save', TJSONObject.Create(['includeText', False])]);
        Caps := TJSONObject.Create(['textDocumentSync', Sync,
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
        if Assigned(Doc) then
          PublishFor(UriToPath(JStr(Doc, 'uri')));
      end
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
