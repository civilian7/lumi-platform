unit UI.CommandServer;

(* Other programs run an application's commands (UI.Commands): JSON-RPC 2.0,
  one message a line (UTF-8), over

  - a named pipe, \\.\pipe\<name> (StartCommandPipe): a running IDE, for AI
    agents, scripts, `lumi ide call`. Local clients only (remote ones are
    refused); the pipe's default security lets only this user, the
    administrators and the system write to it.
  - standard input and output (StartCommandStdio): a program started by
    the one that talks to it.
  - local HTTP, 127.0.0.1 only (StartCommandHttp): POST /rpc with one
    message as the body.

  Methods:
    ide/commands                       -> the commands (UI.Commands.CommandsJson)
    ide/call {command, args}           -> what the command gives
  Errors: -32700 not JSON, -32600 not a request, -32601 no such method,
  -32000 the command failed (its message).

  A command runs on the UI thread (TThread.Synchronize): a request waits for
  it. RegisterCommandInstance writes %LOCALAPPDATA%\Lumi\<kind>\<pid>.json
  (pid, pipe, http port) so a client finds a running instance; it goes when
  the servers stop. *)

interface

uses
  SysUtils, Classes;

{ One request in, its response out (on any thread; the command runs on the UI thread). }
function HandleCommandRequest(const ARequest: string): string;

{ The pipe's name for this process: '<APrefix>-<pid>'. }
function CommandPipeName(const APrefix: string): string;
procedure StartCommandPipe(const AName: string);
procedure StartCommandStdio;
{ 0: a free port. Returns the port. }
function StartCommandHttp(APort: Word = 0): Word;
procedure StopCommandServers;

{ Where clients find this instance: %LOCALAPPDATA%\Lumi\<AKind>\<pid>.json. }
procedure RegisterCommandInstance(const AKind: string);
function CommandInstanceFile(const AKind: string): string;

implementation

uses
  Windows, Variants, mormot.core.base, mormot.core.unicode, mormot.core.text, mormot.core.variants,
  mormot.net.sock, mormot.net.http, mormot.net.server, UI.Commands;

const
  PIPE_ACCESS_DUPLEX = $00000003;
  PIPE_TYPE_BYTE = 0;
  PIPE_READMODE_BYTE = 0;
  PIPE_WAIT = 0;
  PIPE_REJECT_REMOTE_CLIENTS = 8;
  PIPE_UNLIMITED_INSTANCES = 255;
  ERROR_PIPE_CONNECTED = 535;

function CreateNamedPipeW(lpName: PWideChar; dwOpenMode, dwPipeMode, nMaxInstances, nOutBufferSize,
  nInBufferSize, nDefaultTimeOut: DWORD; lpSecurityAttributes: Pointer): THandle; stdcall; external 'kernel32.dll';
function ConnectNamedPipe(hNamedPipe: THandle; lpOverlapped: Pointer): BOOL; stdcall; external 'kernel32.dll';
function DisconnectNamedPipe(hNamedPipe: THandle): BOOL; stdcall; external 'kernel32.dll';

var
  GPipeName, GInstanceFile: string;
  GHttpPort: Word;
  GStopping: Boolean;
  GHttpServer: THttpServer;

function JsonText(const AValue: Variant): string;
begin
  if VarIsNull(AValue) or VarIsEmpty(AValue) then
    Exit('null');
  if _Safe(AValue)^.Kind <> dvUndefined then
    Exit(Utf8ToString(_Safe(AValue)^.ToJson));
  var Wrapper := _ObjFast(['v', AValue]);
  var Text := Utf8ToString(_Safe(Wrapper)^.ToJson);
  Result := Copy(Text, Length('{"v":') + 1, Length(Text) - Length('{"v":') - 1);
end;

function ErrorResponse(const AId: string; ACode: Integer; const AMessage: string): string;
begin
  Result := Format('{"jsonrpc":"2.0","id":%s,"error":{"code":%d,"message":%s}}',
    [AId, ACode, JsonText(AMessage)]);
end;

{ the command on the UI thread; its result as JSON }
function RunOnUi(const ACommand: string; const AArgs: Variant): string;
begin
  var Output := '';
  var Failure := '';
  var Work: TThreadProcedure := procedure
    begin
      try
        Output := JsonText(ExecuteCommandArgs(ACommand, AArgs));
      except
        on E: Exception do
          Failure := E.Message;
      end;
    end;
  if GetCurrentThreadId = MainThreadID then
    Work()
  else
    TThread.Synchronize(nil, Work);
  if Failure <> '' then
    raise ECommandError.Create(Failure);
  Result := Output;
end;

function CommandsOnUi: string;
begin
  var Output := '';
  var Work: TThreadProcedure := procedure begin Output := CommandsJson; end;
  if GetCurrentThreadId = MainThreadID then
    Work()
  else
    TThread.Synchronize(nil, Work);
  Result := Output;
end;

function HandleCommandRequest(const ARequest: string): string;
begin
  var Request := _JsonFast(StringToUtf8(ARequest));
  var Doc := _Safe(Request);
  if Doc^.Kind <> dvObject then
    Exit(ErrorResponse('null', -32700, 'not a JSON object'));
  var Id := 'null';
  if Doc^.GetValueIndex('id') >= 0 then
    Id := JsonText(Doc^.Value['id']);
  var Method := '';
  if Doc^.GetValueIndex('method') >= 0 then
    Method := VariantToString(Doc^.Value['method']);
  if Method = '' then
    Exit(ErrorResponse(Id, -32600, 'no method'));
  var Params: Variant := Null;
  if Doc^.GetValueIndex('params') >= 0 then
    Params := Doc^.Value['params'];
  try
    if Method = 'ide/commands' then
      Result := Format('{"jsonrpc":"2.0","id":%s,"result":%s}', [Id, CommandsOnUi])
    else if Method = 'ide/call' then
    begin
      var CommandId := '';
      var Args: Variant := Null;
      if _Safe(Params)^.Kind = dvObject then
      begin
        if _Safe(Params)^.GetValueIndex('command') >= 0 then
          CommandId := VariantToString(_Safe(Params)^.Value['command']);
        if _Safe(Params)^.GetValueIndex('args') >= 0 then
          Args := _Safe(Params)^.Value['args'];
      end;
      if CommandId = '' then
        Exit(ErrorResponse(Id, -32602, 'ide/call needs params.command'));
      Result := Format('{"jsonrpc":"2.0","id":%s,"result":%s}', [Id, RunOnUi(CommandId, Args)]);
    end
    else
      Result := ErrorResponse(Id, -32601, 'no method "' + Method + '"');
  except
    on E: Exception do
      Result := ErrorResponse(Id, -32000, E.Message);
  end;
end;

{ ---- a line protocol over a handle: read a line, answer a line ---- }

procedure ServeLines(AInput, AOutput: THandle);
begin
  var Pending: RawByteString := '';
  var Buffer: array[0..4095] of AnsiChar;
  while not GStopping do
  begin
    var Count: DWORD := 0;
    if not ReadFile(AInput, Buffer, SizeOf(Buffer), Count, nil) or (Count = 0) then
      Break;
    var Chunk: RawByteString;
    SetString(Chunk, PAnsiChar(@Buffer[0]), Count);
    Pending := Pending + Chunk;
    var LineEnd := Pos(#10, Pending);
    while LineEnd > 0 do
    begin
      var Line := Copy(Pending, 1, LineEnd - 1);
      Delete(Pending, 1, LineEnd);
      if (Line <> '') and (Line[Length(Line)] = #13) then
        SetLength(Line, Length(Line) - 1);
      if Trim(string(Line)) <> '' then
      begin
        var Answer := UTF8Encode(HandleCommandRequest(UTF8ToString(Line))) + #10;
        var Written: DWORD := 0;
        if not WriteFile(AOutput, PAnsiChar(Answer)^, Length(Answer), Written, nil) then
          Exit;
      end;
      LineEnd := Pos(#10, Pending);
    end;
  end;
end;

{ ---- named pipe: one thread per connection ---- }

procedure ServeConnection(APipe: THandle);
begin
  TThread.CreateAnonymousThread(procedure
    begin
      try
        ServeLines(APipe, APipe);
      finally
        FlushFileBuffers(APipe);
        DisconnectNamedPipe(APipe);
        CloseHandle(APipe);
      end;
    end).Start;
end;

function CommandPipeName(const APrefix: string): string;
begin
  Result := APrefix + '-' + IntToStr(GetCurrentProcessId);
end;

procedure StartCommandPipe(const AName: string);
begin
  GPipeName := AName;
  var FullName := UnicodeString('\\.\pipe\' + AName);
  TThread.CreateAnonymousThread(procedure
    begin
      while not GStopping do
      begin
        var Pipe := CreateNamedPipeW(PWideChar(FullName), PIPE_ACCESS_DUPLEX,
          PIPE_TYPE_BYTE or PIPE_READMODE_BYTE or PIPE_WAIT or PIPE_REJECT_REMOTE_CLIENTS,
          PIPE_UNLIMITED_INSTANCES, 65536, 65536, 0, nil);
        if Pipe = INVALID_HANDLE_VALUE then
          Exit;
        if ConnectNamedPipe(Pipe, nil) or (GetLastError = ERROR_PIPE_CONNECTED) then
        begin
          if GStopping then
          begin
            CloseHandle(Pipe);
            Exit;
          end;
          ServeConnection(Pipe);
        end
        else
          CloseHandle(Pipe);
      end;
    end).Start;
end;

procedure StartCommandStdio;
begin
  var Input := GetStdHandle(STD_INPUT_HANDLE);
  var Output := GetStdHandle(STD_OUTPUT_HANDLE);
  if (Input = 0) or (Input = INVALID_HANDLE_VALUE) or (Output = 0) or (Output = INVALID_HANDLE_VALUE) then
    Exit;
  TThread.CreateAnonymousThread(procedure begin ServeLines(Input, Output); end).Start;
end;

{ ---- local HTTP ---- }

type
  THttpHandler = class
    function Request(Ctxt: THttpServerRequestAbstract): cardinal;
  end;

function THttpHandler.Request(Ctxt: THttpServerRequestAbstract): cardinal;
begin
  Ctxt.OutContentType := 'application/json; charset=utf-8';
  if (Ctxt.Method <> 'POST') or (Ctxt.Url <> '/rpc') then
  begin
    Ctxt.OutContent := '{"error":"POST /rpc"}';
    Exit(404);
  end;
  { the body's bytes are UTF-8 as they are: no code page conversion on the way }
  var Body: RawUtf8;
  FastSetString(Body, pointer(Ctxt.InContent), length(Ctxt.InContent));
  var Answer := StringToUtf8(HandleCommandRequest(Utf8ToString(Body)));
  var Bytes: RawByteString;
  FastSetRawByteString(Bytes, pointer(Answer), length(Answer));
  Ctxt.OutContent := Bytes;
  Result := 200;
end;

var
  GHttpHandler: THttpHandler;

function StartCommandHttp(APort: Word): Word;
begin
  GHttpHandler := THttpHandler.Create;
  { 0: the first free port of 48700..48799 }
  var First := if APort = 0 then 48700 else APort;
  var Last := if APort = 0 then 48799 else APort;
  for var Port := First to Last do
  begin
    try
      GHttpServer := THttpServer.Create(StringToUtf8('127.0.0.1:' + IntToStr(Port)), nil, nil, 'lumi', 2);
      GHttpServer.OnRequest := GHttpHandler.Request;
      GHttpServer.WaitStarted(5);
      GHttpPort := Port;
      Exit(Port);
    except
      FreeAndNil(GHttpServer);
    end;
  end;
  raise Exception.CreateFmt('no free port for the command server (%d..%d)', [First, Last]);
end;

{ ---- the instance file ---- }

function CommandInstanceFile(const AKind: string): string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'Lumi\' + AKind + '\' +
    IntToStr(GetCurrentProcessId) + '.json';
end;

procedure RegisterCommandInstance(const AKind: string);
begin
  GInstanceFile := CommandInstanceFile(AKind);
  ForceDirectories(ExtractFilePath(GInstanceFile));
  var Lines := TStringList.Create;
  try
    Lines.Text := Format('{"pid":%d,"pipe":%s,"http":%d,"program":%s}', [GetCurrentProcessId,
      JsonText(if GPipeName <> '' then '\\.\pipe\' + GPipeName else ''), GHttpPort, JsonText(ParamStr(0))]);
    Lines.WriteBOM := False;
    Lines.SaveToFile(GInstanceFile, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;

procedure StopCommandServers;
begin
  GStopping := True;
  if GInstanceFile <> '' then
    SysUtils.DeleteFile(GInstanceFile);
  GInstanceFile := '';
  { the waiting pipe thread: a connection of our own lets it see the stop }
  if GPipeName <> '' then
  begin
    var Wake := CreateFileW(PWideChar(UnicodeString('\\.\pipe\' + GPipeName)), GENERIC_READ or GENERIC_WRITE, 0, nil,
      OPEN_EXISTING, 0, 0);
    if Wake <> INVALID_HANDLE_VALUE then
      CloseHandle(Wake);
  end;
  FreeAndNil(GHttpServer);
  FreeAndNil(GHttpHandler);
end;

finalization
  StopCommandServers;

end.
