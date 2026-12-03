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

  and MCP's (the Model Context Protocol - an agent such as the claude CLI
  through `lumi mcp`): initialize, ping, tools/list, tools/call. The tools:
  the commands RegisterMcpTool named, one each ('.' as '_'), and two that
  reach every command - commands (find them) and call (run one). A
  notification (no id) gets no answer.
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

{ MCP: a command offered as a tool of its own (the ones an agent uses most; the rest through call). AReadOnly:
  it changes nothing; ADestructive: what it changes is not easily undone }
procedure RegisterMcpTool(const AId: string; AReadOnly: Boolean = False; ADestructive: Boolean = False);
{ MCP: the server's name and version (initialize); the program's name by default }
procedure SetMcpServerInfo(const AName, AVersion: string);

{ Where clients find this instance: %LOCALAPPDATA%\Lumi\<AKind>\<pid>.json. }
procedure RegisterCommandInstance(const AKind: string);
function CommandInstanceFile(const AKind: string): string;

implementation

uses
  Win32.Foundation, Win32.Storage.FileSystem, Win32.System.Threading, Win32.System.Console, Variants, Net.Json, Net.Http.Server, UI.Commands;

type
  { a request's params not as the method wants them (-32602) }
  EJsonRpcParams = class(Exception);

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
  GHttpServer: TSCHttpServer;

function JsonText(const AValue: Variant): string;
begin
  Result := JsonValueText(AValue);
end;

function ErrorResponse(const AId: string; ACode: Integer; const AMessage: string): string;
begin
  Result := Format('{"jsonrpc":"2.0","id":%s,"error":{"code":%d,"message":%s}}',
    [AId, ACode, JsonText(AMessage)]);
end;

{ the command on the UI thread; its result as JSON }
function RunOnUi(const ACommand, AArgsJson: string): string;
begin
  var Output := '';
  var Failure := '';
  var Work: TThreadProcedure := procedure
    begin
      try
        Output := ExecuteCommand(ACommand, AArgsJson);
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

{ ---- MCP ---- }

type
  TMcpTool = record
    Id: string;
    ReadOnly, Destructive: Boolean;
  end;

var
  GMcpTools: TArray<TMcpTool>;
  GMcpName, GMcpVersion: string;

procedure RegisterMcpTool(const AId: string; AReadOnly: Boolean; ADestructive: Boolean);
begin
  var Tool: TMcpTool;
  Tool.Id := AId;
  Tool.ReadOnly := AReadOnly;
  Tool.Destructive := ADestructive;
  GMcpTools := GMcpTools + [Tool];
end;

procedure SetMcpServerInfo(const AName, AVersion: string);
begin
  GMcpName := AName;
  GMcpVersion := AVersion;
end;

{ a tool's name: letters, digits, '_' and '-' only }
function McpToolName(const AId: string): string;
begin
  Result := AId.Replace('.', '_');
end;

{ a menu's words without the access key's '&' and the '...' }
function PlainTitle(const ATitle: string): string;
begin
  Result := ATitle.Replace('&&', #1).Replace('&', '').Replace(#1, '&');
  if Result.EndsWith('...') then
    SetLength(Result, Length(Result) - 3);
end;

function OnUi(const AWork: TFunc<string>): string;
begin
  var Output := '';
  var Work: TThreadProcedure := procedure begin Output := AWork(); end;
  if GetCurrentThreadId = MainThreadID then
    Work()
  else
    TThread.Synchronize(nil, Work);
  Result := Output;
end;

function McpToolsJson: string;
begin
  var Tools := TJsonArray.Create;
  try
    for var Tool in GMcpTools do
    begin
      var Command := FindCommand(Tool.Id);
      if Command = nil then
        Continue;
      var Schema := ParseJsonObject(Command.Schema);
      if Schema = nil then
        Schema := JsonObjectOf(['type', 'object']);
      var Title := PlainTitle(Command.TitleText);
      Tools.Add(JsonObjectOf(['name', McpToolName(Tool.Id), 'title', Title,
        'description', Title + ' (the IDE''s ' + Command.Id + (if Command.Shortcut <> '' then ', ' + Command.Shortcut else '') + ')',
        'inputSchema', Schema,
        'annotations', JsonObjectOf(['readOnlyHint', Tool.ReadOnly, 'destructiveHint', Tool.Destructive])]));
    end;
    Tools.Add(JsonObjectOf(['name', 'commands', 'title', 'Commands',
      'description', 'All the commands: id, title, category, shortcut, enabled now, the arguments'' JSON schema. ' +
        'query: words found in the id or the title (all of them when empty). Run one with call.',
      'inputSchema', JsonObjectOf(['type', 'object', 'properties', JsonObjectOf(['query', JsonObjectOf(['type', 'string'])])]),
      'annotations', JsonObjectOf(['readOnlyHint', True])]));
    Tools.Add(JsonObjectOf(['name', 'call', 'title', 'Call',
      'description', 'Runs a command (an id from commands) with its arguments; what it gives back.',
      'inputSchema', JsonObjectOf(['type', 'object', 'properties', JsonObjectOf(['command', JsonObjectOf(['type', 'string']),
        'args', JsonObjectOf(['type', 'object'])]), 'required', JsonArrayOf(['command'])]),
      'annotations', JsonObjectOf(['destructiveHint', True])]));
    Result := '{"tools":' + Tools.ToJSON(True) + '}';
  finally
    Tools.Free;
  end;
end;

{ the commands whose id or title has every word of AQuery }
function McpCommandsJson(const AQuery: string): string;
begin
  var Words := AQuery.ToLower.Split([' '], TStringSplitOptions.ExcludeEmpty);
  var List := TJsonArray.Create;
  try
    for var Id in CommandIds do
    begin
      var Command := FindCommand(Id);
      var Title := PlainTitle(Command.TitleText);
      var Found := True;
      for var Word in Words do
        if not Id.ToLower.Contains(Word) and not Title.ToLower.Contains(Word) then
          Found := False;
      if Found then
        List.Add(JsonObjectOf(['id', Id, 'title', Title, 'category', Command.Category, 'shortcut', Command.Shortcut,
          'enabled', Command.IsEnabled, 'schema', ParseJsonObject(Command.Schema)]));
    end;
    Result := List.ToJSON(True);
  finally
    List.Free;
  end;
end;

{ a tool's result: the command's JSON as text }
function McpResult(const AText: string; AIsError: Boolean): string;
begin
  var Content := JsonObjectOf(['content', JsonArrayOf([JsonObjectOf(['type', 'text', 'text', AText])]), 'isError', AIsError]);
  try
    Result := Content.ToJSON(True);
  finally
    Content.Free;
  end;
end;

function McpRequest(const AMethod: string; ARequest: TJsonObject): string;
begin
  var Params := if ARequest.Contains('params') and (ARequest.Types['params'] = jdtObject) then ARequest.O['params'] else nil;
  if AMethod = 'initialize' then
  begin
    var Version := if Assigned(Params) and (Params.S['protocolVersion'] <> '') then Params.S['protocolVersion'] else '2025-06-18';
    var Name := if GMcpName <> '' then GMcpName else ChangeFileExt(ExtractFileName(ParamStr(0)), '');
    var Answer := JsonObjectOf(['protocolVersion', Version, 'capabilities', JsonObjectOf(['tools', JsonObjectOf([])]),
      'serverInfo', JsonObjectOf(['name', Name, 'version', GMcpVersion])]);
    try
      Result := Answer.ToJSON(True);
    finally
      Answer.Free;
    end;
  end
  else if AMethod = 'ping' then
    Result := '{}'
  else if AMethod = 'tools/list' then
    Result := OnUi(function: string begin Result := McpToolsJson; end)
  else
  begin
    { tools/call }
    var Name := if Assigned(Params) then Params.S['name'] else '';
    var Arguments := if Assigned(Params) and Params.Contains('arguments') and (Params.Types['arguments'] = jdtObject) then
      Params.O['arguments'] else nil;
    var CommandId := '';
    var ArgsJson := '';
    if Name = 'commands' then
    begin
      var Query := if Assigned(Arguments) then Arguments.S['query'] else '';
      Exit(McpResult(OnUi(function: string begin Result := McpCommandsJson(Query); end), False));
    end
    else if Name = 'call' then
    begin
      CommandId := if Assigned(Arguments) then Arguments.S['command'] else '';
      if Assigned(Arguments) and Arguments.Contains('args') and (Arguments.Types['args'] = jdtObject) then
        ArgsJson := Arguments.O['args'].ToJSON(True);
    end
    else
    begin
      for var Tool in GMcpTools do
        if McpToolName(Tool.Id) = Name then
          CommandId := Tool.Id;
      if CommandId = '' then
        raise EJsonRpcParams.Create('no tool "' + Name + '"');
      if Assigned(Arguments) then
        ArgsJson := Arguments.ToJSON(True);
    end;
    try
      Result := McpResult(RunOnUi(CommandId, ArgsJson), False);
    except
      on E: Exception do
        Result := McpResult(E.Message, True);
    end;
  end;
end;

function HandleCommandRequest(const ARequest: string): string;
begin
  var Request := ParseJsonObject(ARequest);
  if Request = nil then
    Exit(ErrorResponse('null', -32700, 'not a JSON object'));
  try
  { the id as it came: a number or a string }
  var Id := 'null';
  if Request.Contains('id') then
    Id := if Request.Types['id'] = jdtString then JsonText(Request.S['id']) else Request.S['id'];
  var Method := Request.S['method'];
  if Method = '' then
    Exit(ErrorResponse(Id, -32600, 'no method'));
  { a notification (MCP's notifications/initialized ...): no answer }
  if not Request.Contains('id') and Method.StartsWith('notifications/') then
    Exit('');
  try
    if (Method = 'initialize') or (Method = 'ping') or (Method = 'tools/list') or (Method = 'tools/call') then
      Result := Format('{"jsonrpc":"2.0","id":%s,"result":%s}', [Id, McpRequest(Method, Request)])
    else if Method = 'ide/commands' then
      Result := Format('{"jsonrpc":"2.0","id":%s,"result":%s}', [Id, CommandsOnUi])
    else if Method = 'ide/call' then
    begin
      var CommandId := '';
      var ArgsJson := '';
      if Request.Contains('params') and (Request.Types['params'] = jdtObject) then
      begin
        var Params := Request.O['params'];
        CommandId := Params.S['command'];
        if Params.Contains('args') and (Params.Types['args'] = jdtObject) then
          ArgsJson := Params.O['args'].ToJSON(True);
      end;
      if CommandId = '' then
        Exit(ErrorResponse(Id, -32602, 'ide/call needs params.command'));
      Result := Format('{"jsonrpc":"2.0","id":%s,"result":%s}', [Id, RunOnUi(CommandId, ArgsJson)]);
    end
    else
      Result := ErrorResponse(Id, -32601, 'no method "' + Method + '"');
  except
    on E: EJsonRpcParams do
      Result := ErrorResponse(Id, -32602, E.Message);
    on E: Exception do
      Result := ErrorResponse(Id, -32000, E.Message);
  end;
  finally
    Request.Free;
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
    if not ReadFile(AInput, PByte(@Buffer[0]), SizeOf(Buffer), @Count, nil) or (Count = 0) then
      Break;
    var Chunk: RawByteString;
    SetString(Chunk, PAnsiChar(@Buffer[0]), Count);
    Pending := Pending + Chunk;
    var LineEnd := Pos(#10, Pending);
    while LineEnd > 0 do
    begin
      var Line := Copy(Pending, 1, LineEnd - 1);
      System.Delete(Pending, 1, LineEnd);
      if (Line <> '') and (Line[Length(Line)] = #13) then
        SetLength(Line, Length(Line) - 1);
      if Trim(string(Line)) <> '' then
      begin
        var Reply := HandleCommandRequest(UTF8ToString(Line));
        { a notification: nothing back }
        if Reply <> '' then
        begin
          var Answer := UTF8Encode(Reply) + #10;
          var Written: DWORD := 0;
          if not WriteFile(AOutput, PByte(PAnsiChar(Answer)), Length(Answer), @Written, nil) then
            Exit;
        end;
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

function StartCommandHttp(APort: Word): Word;
begin
  { 0: the first free port of 48700..48799 }
  var First := if APort = 0 then 48700 else APort;
  var Last := if APort = 0 then 48799 else APort;
  for var Port := First to Last do
  begin
    var Server := TSCHttpServer.Create(Port);
    Server.SetBindAddress('127.0.0.1');
    Server.Post('/rpc', procedure(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse)
      begin
        var Reply := HandleCommandRequest(AReq.Body);
        ARes.Json(if Reply = '' then 202 else 200, Reply);
      end);
    if Server.Start then
    begin
      GHttpServer := Server;
      GHttpPort := Port;
      Exit(Port);
    end;
    Server.Free;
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
  if Assigned(GHttpServer) then
    GHttpServer.Stop;
  FreeAndNil(GHttpServer);
end;

finalization
  StopCommandServers;

end.
