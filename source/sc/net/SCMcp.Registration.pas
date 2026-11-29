/// <summary>로컬 MCP 서버를 AI 앱에 등록하는 재료 — 클라이언트마다 명령줄 또는 설정 JSON 조각을 만든다.</summary>
/// <remarks>
///   앱의 「AI 연결」 화면은 이것을 보여 주기만 한다. 클라이언트 문법은 각 공식 문서를 따른다 —
///   Claude Code: code.claude.com/docs/en/mcp · Gemini CLI: geminicli.com/docs/tools/mcp-server ·
///   Codex: learn.chatgpt.com/docs/extend/mcp (openai/codex mcp_cmd.rs) ·
///   VS Code: code.visualstudio.com/docs/copilot/reference/mcp-configuration · Cursor: cursor.com/docs/context/mcp.
///   제품이 자주 바뀌므로 문법을 고칠 때는 다시 확인하고 이 머리말의 날짜를 고친다.
///   다리(stdio)를 쓰는 클라이언트에는 토큰 값이 아니라 토큰 파일 경로만 싣는다.
/// </remarks>
unit SCMcp.Registration;

interface

resourcestring
  SMcpRegCodexNote = 'Codex 는 토큰을 환경 변수 %0:s 에서 읽습니다. 명령을 실행하기 전에 명령 프롬프트에서 ' +
    'setx %0:s "%1:s" 를 한 번 실행하고, 새로 연 터미널에서 Codex 를 시작하십시오.';

type
  /// <summary>등록 재료를 만들 AI 앱.</summary>
  TSCMcpClientKind = (
    mckClaudeCode,
    mckClaudeDesktop,
    mckGeminiCli,
    mckCodexCli,
    mckVsCode,
    mckCursor
  );

  /// <summary>TSCMcpClientKind 의 표시 이름(제품 이름이라 번역하지 않는다).</summary>
  TSCMcpClientKindHelper = record helper for TSCMcpClientKind
    /// <summary>제품 이름.</summary>
    /// <returns>예: 'Claude Code'.</returns>
    function ToString: string;
  end;

  /// <summary>등록 재료를 만들 때 넣는 값.</summary>
  TSCMcpRegistrationInput = record
    /// <summary>다리 exe 전체 경로(Claude Code·Claude Desktop).</summary>
    BridgeExe: string;
    /// <summary>서버 포트.</summary>
    Port: Integer;
    /// <summary>클라이언트 설정에 들어갈 서버 이름(예: 'lumimd').</summary>
    ServerId: string;
    /// <summary>토큰. 빈 글이면 헤더·환경 변수 안내를 싣지 않는다.</summary>
    Token: string;
    /// <summary>토큰 파일 경로. 빈 글이면 다리에 --token-file 을 싣지 않는다. Token 이 비어 있으면 이 값은 무시한다.</summary>
    TokenFile: string;
  end;

  /// <summary>클라이언트 하나에 넣을 등록 — 명령줄이거나 설정 JSON 조각.</summary>
  TSCMcpClientRegistration = record
    /// <summary>클라이언트.</summary>
    Kind: TSCMcpClientKind;
    /// <summary>명령으로 등록하는 클라이언트의 명령 한 줄. 아니면 빈 글.</summary>
    CommandLine: string;
    /// <summary>파일로 등록하는 클라이언트의 압축 JSON 조각. 아니면 빈 글.</summary>
    ConfigJson: string;
    /// <summary>그 설정 파일의 기본 자리 — 환경 변수를 펼치지 않은 글(예: %APPDATA%\Code\User\mcp.json).</summary>
    ConfigFile: string;
    /// <summary>덧붙일 안내(예: Codex 의 환경 변수). 토큰이 들어 있을 수 있다 — 화면에만 보이고 로그에 남기지 않는다.</summary>
    Note: string;
  end;

/// <summary>클라이언트 하나의 등록 재료를 만든다.</summary>
/// <param name="AKind">클라이언트.</param>
/// <param name="AInput">서버 이름·포트·토큰·다리 경로.</param>
/// <returns>등록 재료. 쓰지 않는 칸은 빈 글.</returns>
function SCMcpBuildRegistration(AKind: TSCMcpClientKind; const AInput: TSCMcpRegistrationInput): TSCMcpClientRegistration;

/// <summary>로컬 MCP 서버 주소.</summary>
/// <param name="APort">포트.</param>
/// <returns>http://127.0.0.1:&lt;포트&gt;/mcp</returns>
function SCMcpServerUrl(APort: Integer): string;

/// <summary>Codex 가 토큰을 읽을 환경 변수 이름.</summary>
/// <param name="AServerId">서버 이름.</param>
/// <returns>대문자, 하이픈은 밑줄, 끝에 _MCP_TOKEN.</returns>
function SCMcpTokenEnvName(const AServerId: string): string;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  SCJson,
  SCLang;
{$ENDREGION}

const
  CLAUDE_DESKTOP_CONFIG = '%APPDATA%\Claude\claude_desktop_config.json';
  CODEX_CONFIG = '%USERPROFILE%\.codex\config.toml';
  CURSOR_CONFIG = '%USERPROFILE%\.cursor\mcp.json';
  VSCODE_CONFIG = '%APPDATA%\Code\User\mcp.json';

function BearerValue(const AToken: string): string;
begin
  Result := 'Bearer ' + AToken;
end;

function ClaudeCodeCommand(const AInput: TSCMcpRegistrationInput): string;
begin
  Result := Format('claude mcp add --scope user --transport stdio %s -- "%s" --port %d',
    [AInput.ServerId, AInput.BridgeExe, AInput.Port]);

  if (AInput.Token <> '') and (AInput.TokenFile <> '') then
  begin
    Result := Result + Format(' --token-file "%s"', [AInput.TokenFile]);
  end;
end;

function ClaudeDesktopJson(const AInput: TSCMcpRegistrationInput): string;
begin
  var LRoot := TJsonObject.Create;
  try
    var LEntry := LRoot.O['mcpServers'].O[AInput.ServerId];
    LEntry.S['command'] := AInput.BridgeExe;

    var LArgs := LEntry.A['args'];
    LArgs.Add('--port');
    LArgs.Add(IntToStr(AInput.Port));

    if (AInput.Token <> '') and (AInput.TokenFile <> '') then
    begin
      LArgs.Add('--token-file');
      LArgs.Add(AInput.TokenFile);
    end;

    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

function GeminiCommand(const AInput: TSCMcpRegistrationInput): string;
begin
  var LUrl := SCMcpServerUrl(AInput.Port);

  if AInput.Token = '' then
  begin
    Result := Format('gemini mcp add --scope user --transport http %s %s', [AInput.ServerId, LUrl]);
    Exit;
  end;

  Result := Format('gemini mcp add --scope user --transport http --header "Authorization: %s" %s %s',
    [BearerValue(AInput.Token), AInput.ServerId, LUrl]);
end;

function CodexCommand(const AInput: TSCMcpRegistrationInput): string;
begin
  Result := Format('codex mcp add %s --url %s', [AInput.ServerId, SCMcpServerUrl(AInput.Port)]);

  // 주의: Codex 의 mcp add 에는 헤더 플래그가 없다 — 토큰은 환경 변수 이름으로만 넘긴다.
  if AInput.Token <> '' then
  begin
    Result := Result + ' --bearer-token-env-var ' + SCMcpTokenEnvName(AInput.ServerId);
  end;
end;

function VsCodeJson(const AInput: TSCMcpRegistrationInput): string;
begin
  var LRoot := TJsonObject.Create;
  try
    var LEntry := LRoot.O['servers'].O[AInput.ServerId];
    LEntry.S['type'] := 'http';
    LEntry.S['url'] := SCMcpServerUrl(AInput.Port);

    if AInput.Token <> '' then
    begin
      LEntry.O['headers'].S['Authorization'] := BearerValue(AInput.Token);
    end;

    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

function CursorJson(const AInput: TSCMcpRegistrationInput): string;
begin
  var LRoot := TJsonObject.Create;
  try
    var LEntry := LRoot.O['mcpServers'].O[AInput.ServerId];
    LEntry.S['url'] := SCMcpServerUrl(AInput.Port);

    if AInput.Token <> '' then
    begin
      LEntry.O['headers'].S['Authorization'] := BearerValue(AInput.Token);
    end;

    Result := LRoot.ToJSON;
  finally
    LRoot.Free;
  end;
end;

function SCMcpBuildRegistration(AKind: TSCMcpClientKind; const AInput: TSCMcpRegistrationInput): TSCMcpClientRegistration;
begin
  Result := Default(TSCMcpClientRegistration);
  Result.Kind := AKind;

  case AKind of
    mckClaudeCode:
    begin
      Result.CommandLine := ClaudeCodeCommand(AInput);
    end;
    mckClaudeDesktop:
    begin
      Result.ConfigJson := ClaudeDesktopJson(AInput);
      Result.ConfigFile := CLAUDE_DESKTOP_CONFIG;
    end;
    mckGeminiCli:
    begin
      Result.CommandLine := GeminiCommand(AInput);
    end;
    mckCodexCli:
    begin
      Result.CommandLine := CodexCommand(AInput);
      Result.ConfigFile := CODEX_CONFIG;

      if AInput.Token <> '' then
      begin
        Result.Note := SRes(@SMcpRegCodexNote, [SCMcpTokenEnvName(AInput.ServerId), AInput.Token]);
      end;
    end;
    mckVsCode:
    begin
      Result.ConfigJson := VsCodeJson(AInput);
      Result.ConfigFile := VSCODE_CONFIG;
    end;
    mckCursor:
    begin
      Result.ConfigJson := CursorJson(AInput);
      Result.ConfigFile := CURSOR_CONFIG;
    end;
  end;
end;

function SCMcpServerUrl(APort: Integer): string;
begin
  Result := Format('http://127.0.0.1:%d/mcp', [APort]);
end;

function SCMcpTokenEnvName(const AServerId: string): string;
begin
  // 환경 변수 이름이 되므로 영숫자 아닌 글자(하이픈·점·공백 등)는 모두 밑줄로 바꾼다.
  var LName := AServerId.ToUpper;

  for var I := 1 to LName.Length do
  begin
    if not CharInSet(LName[I], ['A'..'Z', '0'..'9', '_']) then
    begin
      LName[I] := '_';
    end;
  end;

  Result := LName + '_MCP_TOKEN';
end;

{$REGION 'TSCMcpClientKindHelper'}
function TSCMcpClientKindHelper.ToString: string;
begin
  case Self of
    mckClaudeCode:
    begin
      Result := 'Claude Code';
    end;
    mckClaudeDesktop:
    begin
      Result := 'Claude Desktop';
    end;
    mckGeminiCli:
    begin
      Result := 'Gemini CLI';
    end;
    mckCodexCli:
    begin
      Result := 'Codex CLI';
    end;
    mckVsCode:
    begin
      Result := 'VS Code';
    end;
    mckCursor:
    begin
      Result := 'Cursor';
    end;
  else
    begin
      Result := '';
    end;
  end;
end;
{$ENDREGION}

end.
