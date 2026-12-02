unit IdeAssistant;

{ The IDE's AI assistant (View > AI Assistant): a conversation with Claude through the Messages API, whose tools
  are the IDE's own commands - the open API (UI.Commands) - so it can read the editor, build, place components.
  Raw HTTP (no SDK for Pascal): POST /v1/messages with the conversation, the assistant's content kept as it came
  (thinking blocks included) and given back on the next request; a tool_use stop runs the tools and answers with
  their tool_result blocks, all in one user message, until the model stops.

  What this unit does not do: the network and the tools' running are given to it (Transport, RunTool), so the
  loop can be tested without the network and the IDE decides how a command runs and what needs the user's
  approval. }

interface

uses
  SysUtils, Classes, Net.Json;

const
  AssistantApiUrl = 'https://api.anthropic.com/v1/messages';
  AssistantApiVersion = '2026-10-21';
  AssistantModel = 'claude-opus-5-5';
  { refusals routed to a fallback model by the server (Claude Opus 5.5's default) }
  AssistantBeta = 'server-side-fallback-2026-07-01';
  { a turn's tool rounds at most (a model that keeps calling tools is stopped) }
  AssistantMaxRounds = 24;

type
  { one request: the body sent, the HTTP status and body back ('' and 0 when it did not get through: AError) }
  TAssistantTransport = reference to function(const ABody: string; out AStatus: Integer; out AError: string): string;
  { a tool call: its result text; AIsError when it failed or the user declined it }
  TAssistantToolRun = reference to function(const AName: string; AInput: TJsonObject; out AIsError: Boolean): string;
  { what the conversation shows: kind 'text' (the assistant's words), 'tool' (a call: name and input),
    'result' (its result), 'error', 'done' }
  TAssistantOutput = reference to procedure(const AKind, AText: string);

  TIdeAssistant = class
  private
    FMessages: TJsonArray;
    FSystem: string;
  public
    constructor Create;
    destructor Destroy; override;
    { the tools: run_command (an IDE command by id, its parameters as an object) and list_commands }
    class function ToolsJson: string; static;
    { the next request's body }
    function RequestBody: string;
    { a user's message, then the rounds until the model stops (end_turn, max_tokens, refusal) or the rounds run
      out; the stop reason ('' when the request failed) }
    function Ask(const AText: string; const ATransport: TAssistantTransport; const ARunTool: TAssistantToolRun;
      const AOutput: TAssistantOutput): string;
    { a new conversation }
    procedure Clear;
    property Messages: TJsonArray read FMessages;
    property SystemPrompt: string read FSystem write FSystem;
  end;

implementation

const
  DefaultSystem =
    'You are the assistant inside lumiStudio, an IDE for Object Pascal (a Delphi-like dialect on Free Pascal) ' +
    'with a form designer. The user''s project is open in it. Use the tools to look at the editor, the form ' +
    'being designed and the build, and to act in the IDE: list_commands gives the commands and what they take; ' +
    'run_command runs one. The user approves every command that changes something, and may decline: then ' +
    'say what you would have done instead of trying again. Keep answers short; when you change code, say which ' +
    'file and what.';

constructor TIdeAssistant.Create;
begin
  inherited Create;
  FMessages := TJsonArray.Create;
  FSystem := DefaultSystem;
end;

destructor TIdeAssistant.Destroy;
begin
  FMessages.Free;
  inherited Destroy;
end;

procedure TIdeAssistant.Clear;
begin
  FMessages.Clear;
end;

class function TIdeAssistant.ToolsJson: string;
begin
  Result :=
    '[{"name":"list_commands","description":"Lists the IDE''s commands: their ids, titles and what they take. ' +
    'Call it before run_command when you do not know a command''s id.",' +
    '"input_schema":{"type":"object","properties":{},"additionalProperties":false}},' +
    '{"name":"run_command","description":"Runs one IDE command by its id (for example ide.state, editor.text, ' +
    'editor.setText, ide.build, designer.add) and returns what it returns. Commands that change something ' +
    'are shown to the user for approval first.",' +
    '"input_schema":{"type":"object","properties":{' +
    '"id":{"type":"string","description":"The command''s id, as list_commands gives it."},' +
    '"params":{"type":"object","description":"The command''s parameters, when it takes any."}},' +
    '"required":["id"]}}]';
end;

function TIdeAssistant.RequestBody: string;
begin
  var Body := TJsonObject.Create;
  try
    Body.S['model'] := AssistantModel;
    Body.I['max_tokens'] := 16000;
    Body.S['system'] := FSystem;
    { thinking stays as the model has it (adaptive); effort: Claude Opus 5.5's default, said out loud }
    Body.O['output_config'].S['effort'] := 'medium';
    Body.S['fallbacks'] := 'default';
    Body.A['tools'] := TJsonArray(TJsonBaseObject.Parse(ToolsJson));
    Body.A['messages'] := FMessages.Clone;
    Result := Body.ToJSON(True);
  finally
    Body.Free;
  end;
end;

function TIdeAssistant.Ask(const AText: string; const ATransport: TAssistantTransport;
  const ARunTool: TAssistantToolRun; const AOutput: TAssistantOutput): string;
begin
  Result := '';
  var UserMessage := TJsonObject.Create;
  UserMessage.S['role'] := 'user';
  UserMessage.S['content'] := AText;
  FMessages.Add(UserMessage);
  for var Round := 1 to AssistantMaxRounds do
  begin
    var Status := 0;
    var Failure := '';
    var Reply := ATransport(RequestBody, Status, Failure);
    if Failure <> '' then
    begin
      AOutput('error', Failure);
      Exit('');
    end;
    var Response := ParseJsonObject(Reply);
    if Response = nil then
    begin
      AOutput('error', Format('HTTP %d: %s', [Status, Copy(Reply, 1, 500)]));
      Exit('');
    end;
    try
      if (Status < 200) or (Status >= 300) or (Response.S['type'] = 'error') then
      begin
        AOutput('error', Format('HTTP %d: %s', [Status, Response.O['error'].S['message']]));
        Exit('');
      end;
      { the assistant's content as it came - thinking blocks too: the next request gives it back unchanged }
      var Content := Response.A['content'];
      var Assistant := TJsonObject.Create;
      Assistant.S['role'] := 'assistant';
      Assistant.A['content'] := Content.Clone;
      FMessages.Add(Assistant);
      for var Index := 0 to Content.Count - 1 do
        if Content.O[Index].S['type'] = 'text' then
          AOutput('text', Content.O[Index].S['text']);
      Result := Response.S['stop_reason'];
      if Result <> 'tool_use' then
      begin
        if Result = 'refusal' then
          AOutput('error', 'refusal')
        else if Result = 'max_tokens' then
          AOutput('error', 'max_tokens');
        AOutput('done', Result);
        Exit;
      end;
      { every tool call of the turn, their results together in one user message }
      var Results := TJsonArray.Create;
      for var Index := 0 to Content.Count - 1 do
      begin
        var Block := Content.O[Index];
        if Block.S['type'] <> 'tool_use' then
          Continue;
        AOutput('tool', Block.S['name'] + ' ' + Block.O['input'].ToJSON(True));
        var IsError := False;
        var Output := '';
        try
          Output := ARunTool(Block.S['name'], Block.O['input'], IsError);
        except
          on E: Exception do
          begin
            Output := E.Message;
            IsError := True;
          end;
        end;
        AOutput('result', Output);
        var ToolResult := TJsonObject.Create;
        ToolResult.S['type'] := 'tool_result';
        ToolResult.S['tool_use_id'] := Block.S['id'];
        ToolResult.S['content'] := Output;
        if IsError then
          ToolResult.B['is_error'] := True;
        Results.Add(ToolResult);
      end;
      var ToolMessage := TJsonObject.Create;
      ToolMessage.S['role'] := 'user';
      ToolMessage.A['content'] := Results;
      FMessages.Add(ToolMessage);
    finally
      Response.Free;
    end;
  end;
  AOutput('error', Format('stopped after %d tool rounds', [AssistantMaxRounds]));
end;

end.
