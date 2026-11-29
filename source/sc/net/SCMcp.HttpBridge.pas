/// <summary>stdio ↔ HTTP 다리 — Claude Desktop·Claude Code 처럼 stdio 로만 붙는 AI 앱을 앱의 로컬 MCP 서버(HTTP)에 잇는다.</summary>
/// <remarks>
///   스스로 답하는 것: initialize · ping · tools/list(앱이 꺼져 있어도 답해야 한다 — 클라이언트는 켜질 때 목록을 한 번만
///   받는다). 넘기는 것: tools/call. 알림과 응답 메시지에는 답하지 않는다.
///   서버에 닿지 못하면 JSON-RPC 오류가 아니라 도구 결과(isError)로 안내한다 — 오류로 답하면 클라이언트가 서버를
///   고장으로 보고 끊을 수 있다. 닿지 못하면 앱을 띄우고(tools/call 에서만) 포트가 열릴 때까지 같은 요청을 다시 보낸다.
///   LumiMD.McpBridgeCore 의 일반판이다. VCL 을 끌지 않는다.
/// </remarks>
unit SCMcp.HttpBridge;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

resourcestring
  SMcpBridgeUnreachable = '%0:s에 연결하지 못했습니다. %0:s을(를) 켜고 AI 연결이 켜져 있는지 확인한 뒤 다시 시도하십시오.';
  SMcpBridgeUnreachableAt = '%0:s에 연결하지 못했습니다. %0:s을(를) 켜고 %1:s에서 AI 연결이 켜져 있는지 확인한 뒤 다시 시도하십시오.';
  SMcpBridgeLaunchFailed = '%0:s을(를) 실행하지 못했습니다. 다리 프로그램과 같은 폴더에 %1:s 이(가) 있는지 확인하십시오.';
  SMcpBridgeLaunchTimeout = '%0:s을(를) 실행했지만 AI 연결이 응답하지 않습니다. %0:s 창에 열린 대화상자가 있는지 확인한 뒤 다시 시도하십시오.';
  SMcpBridgeNoAnswer = '%0:s이(가) 요청을 받았지만 제시간에 답하지 않았습니다. 아직 처리 중일 수 있으니 결과를 먼저 확인하고, 필요할 때만 다시 시도하십시오.';
  SMcpBridgeUnauthorized = '%0:s이(가) 이 연결의 토큰을 받아들이지 않았습니다. %0:s에서 이 AI 앱을 다시 등록하십시오.';
  SMcpBridgeUnauthorizedAt = '%0:s이(가) 이 연결의 토큰을 받아들이지 않았습니다. %1:s에서 이 AI 앱을 다시 등록하십시오.';

const
  /// <summary>띄운 뒤 다시 보내는 횟수 — 간격과 합쳐 약 20초. 기동이 세션을 되살리느라 느려도 이 안에 선다.</summary>
  MCP_BRIDGE_LAUNCH_TRIES = 40;
  /// <summary>띄운 뒤 다시 보내는 간격(밀리초).</summary>
  MCP_BRIDGE_LAUNCH_STEP_MS = 500;
  /// <summary>연결 상한(밀리초). 이것을 넘겨 실패했으면 요청은 닿았고 답만 못 받은 것으로 본다.</summary>
  MCP_BRIDGE_CONNECT_MS = 2000;
  /// <summary>보내기·받기 상한(밀리초).</summary>
  MCP_BRIDGE_IO_MS = 60000;

type
  /// <summary>HTTP 한 번의 결과.</summary>
  TSCMcpBridgeHttpResult = record
    /// <summary>응답 본문.</summary>
    Body: string;
    /// <summary>응답의 Content-Type.</summary>
    ContentType: string;
    /// <summary>실패했지만 요청이 서버에 닿았을 수 있다(연결은 됐고 답이 오지 않았다). 이때는 다시 보내지도 띄우지도 않는다.</summary>
    Delivered: Boolean;
    /// <summary>HTTP 상태.</summary>
    Status: Integer;
  end;

  /// <summary>본문을 서버에 POST 한다. 닿지 못하면 False, 답을 기다리다 실패했으면 AResult.Delivered 를 True 로.</summary>
  TSCMcpBridgeSend = reference to function(const ABody: string; out AResult: TSCMcpBridgeHttpResult): Boolean;

  /// <summary>앱을 띄운다. 프로세스를 만들었으면 True.</summary>
  TSCMcpBridgeLaunch = reference to function: Boolean;

  /// <summary>밀리초만큼 기다린다.</summary>
  TSCMcpBridgeWait = reference to procedure(AMs: Integer);

  /// <summary>한 번 넘긴 결과.</summary>
  TSCMcpBridgeForward = (
    bfwOk,
    bfwUnreachable,
    bfwBadReply,
    bfwNoAnswer,
    bfwUnauthorized
  );

  /// <summary>앱이 꺼져 있어도 tools/list 에 낼 도구 하나.</summary>
  TSCMcpBridgeTool = record
    /// <summary>설명.</summary>
    Description: string;
    /// <summary>이름.</summary>
    Name: string;
    /// <summary>입력 JSON Schema 글. 읽히지 않으면 빈 객체 스키마로 낸다.</summary>
    SchemaJson: string;
  end;

  /// <summary>앱마다 다른 것 — 이름·판·도구 목록·띄울 exe·안내 문구.</summary>
  TSCMcpBridgeConfig = record
    /// <summary>띄울 때 줄 인자(예: '--mcp').</summary>
    AppArgs: string;
    /// <summary>띄울 exe. 상대 경로면 다리 exe 의 폴더 기준. 빈 글이면 띄우지 않는다.</summary>
    AppExe: string;
    /// <summary>안내 문구에 들어갈 앱 이름.</summary>
    AppTitle: string;
    /// <summary>--port 가 없을 때의 포트.</summary>
    DefaultPort: Integer;
    /// <summary>앱 안에서 AI 연결을 켜고 등록하는 곳의 경로(예: '설정 ▸ AI 연결'). 기본 문구가 이 경로로 안내한다.
    ///   빈 글이면 경로 없는 일반 문구를 쓴다 — 앱마다 메뉴가 다르므로 없는 메뉴로 안내하지 않게 한다.</summary>
    SettingsHint: string;
    /// <summary>앱을 띄우지 못했을 때의 안내. 빈 글이면 기본 문구.</summary>
    LaunchFailedText: string;
    /// <summary>띄웠는데 끝내 응답이 없을 때의 안내. 빈 글이면 기본 문구.</summary>
    LaunchTimeoutText: string;
    /// <summary>stderr 줄의 머리(예: 'lumimd-mcp').</summary>
    LogPrefix: string;
    /// <summary>닿았지만 답이 없을 때의 안내. 빈 글이면 기본 문구.</summary>
    NoAnswerText: string;
    /// <summary>initialize 의 serverInfo.name.</summary>
    ServerName: string;
    /// <summary>initialize 의 serverInfo.version.</summary>
    ServerVersion: string;
    /// <summary>tools/list 에 낼 도구.</summary>
    Tools: TArray<TSCMcpBridgeTool>;
    /// <summary>401 일 때의 안내. 빈 글이면 기본 문구.</summary>
    UnauthorizedText: string;
    /// <summary>닿지 못했거나 남의 응답일 때의 안내. 빈 글이면 기본 문구.</summary>
    UnreachableText: string;

    /// <summary>필수 칸을 채운 설정. 판은 '1', LogPrefix 는 서버 이름 소문자 + '-mcp'.</summary>
    /// <param name="AServerName">serverInfo.name.</param>
    /// <param name="AAppTitle">안내 문구의 앱 이름.</param>
    /// <param name="AAppExe">띄울 exe(빈 글이면 띄우지 않음).</param>
    /// <param name="ADefaultPort">기본 포트.</param>
    /// <returns>설정.</returns>
    class function Create(const AServerName, AAppTitle, AAppExe: string;
      ADefaultPort: Integer): TSCMcpBridgeConfig; static;
  end;

  /// <summary>stdin 바이트를 줄로 자르는 버퍼. 바이트로 모은 뒤 자르므로 읽기 덩이 경계에서 UTF-8 글자가 잘려도 깨지지 않는다.</summary>
  TSCMcpLineBuffer = record
  private
    FPending: TBytes;
  public
    /// <summary>읽은 덩이를 덧붙인다.</summary>
    /// <param name="AChunk">읽기 버퍼.</param>
    /// <param name="ACount">그중 유효한 바이트 수. 0 이하면 아무것도 하지 않는다.</param>
    procedure Append(const AChunk: TBytes; ACount: Integer);
    /// <summary>완성된 줄을 꺼낸다(LF 는 떼고, CR 은 남긴다 — 디코드 뒤 트림이 뗀다).</summary>
    /// <param name="AEof">입력이 끝났으면 True — 개행 없는 마지막 조각도 한 줄로 낸다.</param>
    /// <returns>줄들. 없으면 빈 배열.</returns>
    function  TakeLines(AEof: Boolean): TArray<TBytes>;
  end;

  /// <summary>다리의 판단. 한 스레드에서 줄마다 Handle 을 부른다.</summary>
  TSCMcpHttpBridge = class
  private
    FConfig: TSCMcpBridgeConfig;
    FLaunch: TSCMcpBridgeLaunch;
    FSend: TSCMcpBridgeSend;
    FWait: TSCMcpBridgeWait;
    function  Forward(const ALine: string; out AReply: string): TSCMcpBridgeForward;
    function  ForwardAfterLaunch(const ALine: string; out AReply: string; out ANotice: string): Boolean;
    function  InitializeResult(const AWantVersion: string): string;
    function  LaunchFailedText: string;
    function  LaunchTimeoutText: string;
    function  NoAnswerText: string;
    function  ToolsListResult: string;
    function  UnauthorizedText: string;
    function  UnreachableText: string;
  public
    /// <summary>설정과 전송을 받아 만든다.</summary>
    /// <param name="AConfig">앱마다 다른 것.</param>
    /// <param name="ASend">서버에 POST 하는 함수.</param>
    /// <param name="ALaunch">서버에 닿지 못할 때 앱을 띄우는 함수. nil 이면 띄우지 않고 곧바로 안내한다.</param>
    /// <param name="AWait">다시 보내기 전에 기다리는 함수. nil 이면 기다리지 않는다.</param>
    constructor Create(const AConfig: TSCMcpBridgeConfig; const ASend: TSCMcpBridgeSend;
      const ALaunch: TSCMcpBridgeLaunch = nil; const AWait: TSCMcpBridgeWait = nil);

    /// <summary>stdin 의 한 줄(JSON-RPC 메시지 하나)을 처리한다.</summary>
    /// <param name="ALine">디코드·트림한 줄.</param>
    /// <returns>stdout 에 쓸 한 줄(JSON). 빈 글이면 쓰지 않는다(알림·응답 메시지).</returns>
    function  Handle(const ALine: string): string;

    /// <summary>다리 프로세스 전체 — 인자(--port, --token-file)를 읽고, stdin 이 닫힐 때까지 줄마다 처리해 stdout 에 쓴다.</summary>
    /// <param name="AConfig">앱마다 다른 것.</param>
    /// <returns>종료 코드. 정상 0, 처리하지 못한 예외 1(까닭은 stderr).</returns>
    /// <remarks>stdout 에는 JSON-RPC 메시지만 쓴다 — 다른 글이 한 줄이라도 섞이면 클라이언트가 끊는다.
    ///   토큰은 요청마다 --token-file 에서 읽는다. 앱의 다리 .dpr 은 설정을 채워 이것 하나를 부른다.</remarks>
    class function Run(const AConfig: TSCMcpBridgeConfig): Integer; static;
  end;

/// <summary>토큰 파일에서 Authorization 헤더 값을 만든다.</summary>
/// <param name="ATokenFile">--token-file 로 받은 경로. 빈 글이면 헤더 없음.</param>
/// <returns>'Bearer &lt;토큰&gt;'. 파일이 없거나 풀리지 않으면 빈 글 — 서버가 401 로 답하고 다리가 다시 등록을 안내한다.</returns>
function SCMcpBridgeAuthHeader(const ATokenFile: string): string;

/// <summary>한 줄의 바이트를 엄격한 UTF-8 로 디코드한다.</summary>
/// <param name="ABytes">줄 바이트(LF 제외).</param>
/// <param name="ALine">디코드한 글. 실패하면 빈 글.</param>
/// <returns>올바른 UTF-8 이면 True(빈 줄 포함). 깨졌으면 False — 예외를 던지지 않는다.</returns>
function SCMcpBridgeDecodeLine(const ABytes: TBytes; out ALine: string): Boolean;

/// <summary>다리의 명령줄 인자를 읽는다.</summary>
/// <param name="AArgs">ParamStr(1..) 들.</param>
/// <param name="ADefaultPort">--port 가 없거나 1~65535 밖일 때의 포트.</param>
/// <param name="APort">포트.</param>
/// <param name="ATokenFile">--token-file 의 값. 없으면 빈 글.</param>
procedure SCMcpBridgeParseArgs(const AArgs: TArray<string>; ADefaultPort: Integer; out APort: Integer;
  out ATokenFile: string);

/// <summary>stdin 한 줄을 처리해 stdout 에 쓸 글을 돌려준다 — 디코드·BOM 떼기·트림 뒤 Handle.</summary>
/// <param name="ABridge">판단.</param>
/// <param name="ABytes">줄 바이트.</param>
/// <returns>쓸 한 줄. 깨진 UTF-8 이면 -32700(id null). 빈 줄·알림이면 빈 글.</returns>
function SCMcpBridgeProcessLine(ABridge: TSCMcpHttpBridge; const ABytes: TBytes): string;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  Winapi.Windows,
  Winapi.Winsock2,   { 루프백 연결 거부 확인 — LoopbackRefused }
  SCHttp.Client,
  SCJson,
  SCJsonHelpers,
  SCLang,
  SCMcp.Token;
{$ENDREGION}

const
  // 다리가 아는 판 — 청한 판이 여기 있으면 그대로, 없으면 첫 것(가장 새 판). LumiMD 다리와 같은 목록이다.
  KNOWN_VERSIONS: array[0..2] of string = (
    '2025-06-18',
    '2025-03-26',
    '2024-11-05'
  );
  HTTP_UNAUTHORIZED = 401;

// 객체의 한 값을 압축 JSON 글로 — 문자열 id 는 따옴표째 돌려줘야 클라이언트가 응답을 짝짓는다.
function JsonValueText(AObj: TJsonObject; const AKey: string): string;
begin
  if not Assigned(AObj) or not AObj.Contains(AKey) then
  begin
    Exit('null');
  end;

  case AObj.Types[AKey] of
    jdtString:
    begin
      // 이스케이프를 라이브러리에 맡긴다 — 한 칸짜리 배열로 싸서 직렬화하고 괄호를 걷는다.
      var LArr := TJsonArray.Create;
      try
        LArr.Add(AObj.S[AKey]);
        Result := LArr.ToJSON;
        Result := Result.Substring(1, Result.Length - 2);
      finally
        LArr.Free;
      end;
    end;
    jdtArray:
    begin
      Result := AObj.A[AKey].ToJSON;
    end;
    jdtObject:
    begin
      Result := AObj.O[AKey].ToJSON;
    end;
    jdtBool:
    begin
      Result := BoolToStr(AObj.B[AKey], True).ToLower;
    end;
    jdtNone:
    begin
      Result := 'null';
    end;
  else
    begin
      Result := AObj.Values[AKey].Value;
    end;
  end;
end;

function Reply(const AIdJson, AResultJson: string): string;
begin
  Result := '{"jsonrpc":"2.0","id":' + AIdJson + ',"result":' + AResultJson + '}';
end;

function ErrorReply(const AIdJson: string; ACode: Integer; const AMessage: string): string;
begin
  var LErr := TJsonObject.Create;
  try
    LErr.I['code'] := ACode;
    LErr.S['message'] := AMessage;
    Result := '{"jsonrpc":"2.0","id":' + AIdJson + ',"error":' + LErr.ToJSON + '}';
  finally
    LErr.Free;
  end;
end;

function ToolNotice(const AIdJson, AText: string): string;
begin
  var LRes := TJsonObject.Create;
  try
    var LItem := LRes.A['content'].AddObject;
    LItem.S['type'] := 'text';
    LItem.S['text'] := AText;
    LRes.B['isError'] := True;
    Result := Reply(AIdJson, LRes.ToJSON);
  finally
    LRes.Free;
  end;
end;

// SSE 면 마지막 data: 줄의 JSON 을, 아니면 본문을 그대로.
function ExtractJson(const AResult: TSCMcpBridgeHttpResult): string;
begin
  if not AResult.ContentType.StartsWith('text/event-stream', True) then
  begin
    Exit(AResult.Body.Trim);
  end;

  Result := '';

  for var LLine in AResult.Body.Replace(#13, '', [rfReplaceAll]).Split([#10]) do
  begin
    if LLine.StartsWith('data:') then
    begin
      Result := LLine.Substring(5).Trim;
    end;
  end;
end;

procedure WriteLineTo(AHandle: THandle; const AText: string);
begin
  var LBytes := TEncoding.UTF8.GetBytes(AText + #10);
  var LWritten: DWORD := 0;

  if Length(LBytes) > 0 then
  begin
    WriteFile(AHandle, LBytes[0], Length(LBytes), LWritten, nil);
    FlushFileBuffers(AHandle);
  end;
end;

// 주의: 127.0.0.1:APort 가 연결을 거부하는가 — 듣는 소켓이 없다는 뜻이다. Windows 는 루프백에서도 거부를 받으면 SYN 을
//   다시 보내 거부가 약 2 초 뒤에야 온다(2.07 초). 걸린 시간만으로는 「앱이 꺼져 있다」와 「요청이
//   들어갔는데 답이 늦다」를 가를 수 없어, 거부 여부를 따로 묻는다.
function LoopbackRefused(APort: Integer): Boolean;
var
  LAddr: TSockAddrIn;
  LData: TWSAData;
begin
  Result := False;

  if WSAStartup($0202, LData) <> 0 then
  begin
    Exit;
  end;

  try
    var LSock := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);

    if LSock = INVALID_SOCKET then
    begin
      Exit;
    end;

    try
      FillChar(LAddr, SizeOf(LAddr), 0);
      LAddr.sin_family := AF_INET;
      LAddr.sin_port := htons(APort);
      LAddr.sin_addr.S_addr := htonl(INADDR_LOOPBACK);

      if connect(LSock, PSockAddr(@LAddr)^, SizeOf(LAddr)) = SOCKET_ERROR then
      begin
        Result := WSAGetLastError = WSAECONNREFUSED;
      end;
    finally
      closesocket(LSock);
    end;
  finally
    WSACleanup;
  end;
end;

function LaunchApp(const AExe, AArgs, APrefix: string; AErr: THandle): Boolean;
begin
  if not TFile.Exists(AExe) then
  begin
    WriteLineTo(AErr, Format('%s: app not found: %s', [APrefix, AExe]));

    Exit(False);
  end;

  var LCmd := Format('"%s" %s', [AExe, AArgs]).TrimRight;
  var LDir := ExtractFilePath(AExe);
  var LStartup: TStartupInfo;
  var LInfo: TProcessInformation;

  FillChar(LStartup, SizeOf(LStartup), 0);
  LStartup.cb := SizeOf(LStartup);

  // 주의: 잡에서 떼어 띄운다 — Claude(Node)는 자식을 「닫으면 함께 죽는」 잡에 넣는다. 떼지 않으면 AI 앱을 끄는 순간
  //   우리 앱도 죽고 저장하지 않은 글이 사라진다. 떼기를 허락하지 않는 잡이면 그때만 잡 안에서 띄운다.
  // 주의: CreateProcess 는 명령줄 버퍼를 고쳐 쓸 수 있다 — 쓸 수 있는 사본을 준다.
  UniqueString(LCmd);
  Result := CreateProcess(nil, PChar(LCmd), nil, nil, False, CREATE_BREAKAWAY_FROM_JOB, nil, PChar(LDir),
    LStartup, LInfo);

  if not Result then
  begin
    WriteLineTo(AErr, Format('%s: breakaway refused (%d), launching inside the job', [APrefix, GetLastError]));
    UniqueString(LCmd);
    Result := CreateProcess(nil, PChar(LCmd), nil, nil, False, 0, nil, PChar(LDir), LStartup, LInfo);
  end;

  if not Result then
  begin
    WriteLineTo(AErr, Format('%s: CreateProcess failed (%d)', [APrefix, GetLastError]));

    Exit;
  end;

  CloseHandle(LInfo.hThread);
  CloseHandle(LInfo.hProcess);
end;

function SCMcpBridgeAuthHeader(const ATokenFile: string): string;
begin
  Result := '';

  if ATokenFile = '' then
  begin
    Exit;
  end;

  var LToken: string;

  if TSCMcpToken.ReadFile(ATokenFile, LToken) then
  begin
    Result := 'Bearer ' + LToken;
  end;
end;

function SCMcpBridgeDecodeLine(const ABytes: TBytes; out ALine: string): Boolean;
begin
  ALine := '';

  if Length(ABytes) = 0 then
  begin
    Exit(True);
  end;

  // 주의: TEncoding.UTF8 은 깨진 바이트 하나에 예외를 던진다 — 그 예외가 읽기 루프 밖으로 올라가 다리가 죽었다.
  //   MB_ERR_INVALID_CHARS 로 묻고 0 이면 깨진 줄로 가른다.
  var LLen := MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, PAnsiChar(@ABytes[0]), Length(ABytes), nil, 0);

  if LLen = 0 then
  begin
    Exit(False);
  end;

  SetLength(ALine, LLen);
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, PAnsiChar(@ABytes[0]), Length(ABytes), PChar(ALine), LLen);
  Result := True;
end;

procedure SCMcpBridgeParseArgs(const AArgs: TArray<string>; ADefaultPort: Integer; out APort: Integer;
  out ATokenFile: string);
begin
  APort := ADefaultPort;
  ATokenFile := '';

  for var I := 0 to High(AArgs) - 1 do
  begin
    if SameText(AArgs[I], '--port') then
    begin
      var LPort := StrToIntDef(AArgs[I + 1], 0);

      if (LPort >= 1) and (LPort <= 65535) then
      begin
        APort := LPort;
      end;
    end
    else
    if SameText(AArgs[I], '--token-file') then
    begin
      ATokenFile := AArgs[I + 1];
    end;
  end;
end;

function SCMcpBridgeProcessLine(ABridge: TSCMcpHttpBridge; const ABytes: TBytes): string;
begin
  Result := '';

  var LLine: string;

  if not SCMcpBridgeDecodeLine(ABytes, LLine) then
  begin
    Exit(ErrorReply('null', -32700, 'Parse error'));
  end;

  // 일부 셸의 파이프는 BOM 을 붙여 보낸다.
  if LLine.StartsWith(#$FEFF) then
  begin
    LLine := LLine.Substring(1);
  end;

  LLine := LLine.Trim;

  if LLine = '' then
  begin
    Exit;
  end;

  Result := ABridge.Handle(LLine);
end;

procedure RunLoop(ABridge: TSCMcpHttpBridge; AErr: THandle; const APrefix: string);
begin
  var LOut := GetStdHandle(STD_OUTPUT_HANDLE);
  var LIn := GetStdHandle(STD_INPUT_HANDLE);
  var LBuffer := Default(TSCMcpLineBuffer);
  var LChunk: TBytes;
  SetLength(LChunk, 65536);

  while True do
  begin
    var LRead: DWORD := 0;
    var LEof := (not ReadFile(LIn, LChunk[0], Length(LChunk), LRead, nil)) or (LRead = 0);

    if not LEof then
    begin
      LBuffer.Append(LChunk, Integer(LRead));
    end;

    for var LLine in LBuffer.TakeLines(LEof) do
    begin
      var LReply := '';

      try
        LReply := SCMcpBridgeProcessLine(ABridge, LLine);
      except
        // 이 요청에는 답하지 못한다 — stdout 을 더럽히지 않게 stderr 로만 남기고 다음 줄로 간다.
        on E: Exception do
        begin
          WriteLineTo(AErr, Format('%s: %s: %s', [APrefix, E.ClassName, E.Message]));
        end;
      end;

      if LReply <> '' then
      begin
        WriteLineTo(LOut, LReply);
      end;
    end;

    if LEof then
    begin
      Break;
    end;
  end;
end;

{$REGION 'TSCMcpLineBuffer'}
procedure TSCMcpLineBuffer.Append(const AChunk: TBytes; ACount: Integer);
begin
  if ACount <= 0 then
  begin
    Exit;
  end;

  FPending := FPending + Copy(AChunk, 0, ACount);
end;

function TSCMcpLineBuffer.TakeLines(AEof: Boolean): TArray<TBytes>;
begin
  Result := nil;

  var LAt := 0;

  for var I := 0 to High(FPending) do
  begin
    if FPending[I] = 10 then
    begin
      Result := Result + [Copy(FPending, LAt, I - LAt)];
      LAt := I + 1;
    end;
  end;

  FPending := Copy(FPending, LAt, MaxInt);

  // 주의: EOF 앞의 마지막 줄은 개행이 없어도 한 메시지다 — 버리면 마지막 요청에 답이 없다.
  if AEof and (Length(FPending) > 0) then
  begin
    Result := Result + [FPending];
    FPending := nil;
  end;
end;
{$ENDREGION}

{$REGION 'TSCMcpBridgeConfig'}
class function TSCMcpBridgeConfig.Create(const AServerName, AAppTitle, AAppExe: string;
  ADefaultPort: Integer): TSCMcpBridgeConfig;
begin
  Result := Default(TSCMcpBridgeConfig);
  Result.ServerName := AServerName;
  Result.ServerVersion := '1';
  Result.AppTitle := AAppTitle;
  Result.AppExe := AAppExe;
  Result.DefaultPort := ADefaultPort;
  Result.LogPrefix := AServerName.ToLower + '-mcp';
end;
{$ENDREGION}

{$REGION 'TSCMcpHttpBridge'}
constructor TSCMcpHttpBridge.Create(const AConfig: TSCMcpBridgeConfig; const ASend: TSCMcpBridgeSend;
  const ALaunch: TSCMcpBridgeLaunch; const AWait: TSCMcpBridgeWait);
begin
  inherited Create;
  FConfig := AConfig;
  FSend := ASend;
  FLaunch := ALaunch;
  FWait := AWait;
end;

function TSCMcpHttpBridge.Forward(const ALine: string; out AReply: string): TSCMcpBridgeForward;
begin
  AReply := '';

  // 주의: initialize 를 먼저 보내지 않는다 — 앱 서버는 무상태라 tools/call 을 곧바로 받는다.
  var LResult: TSCMcpBridgeHttpResult;

  if not FSend(ALine, LResult) then
  begin
    if LResult.Delivered then
    begin
      Exit(bfwNoAnswer);
    end;

    Exit(bfwUnreachable);
  end;

  // 토큰이 맞지 않는 것이다 — 다시 보내도 띄워도 같다.
  if LResult.Status = HTTP_UNAUTHORIZED then
  begin
    Exit(bfwUnauthorized);
  end;

  // 주의: 2xx 이고 JSON 으로 읽혀야만 넘긴다 — 포트를 다른 프로그램이 쓰면 HTML·평문이 오고, 그것을 그대로
  //   stdout 에 쓰면 클라이언트가 연결을 끊는다. 다시 직렬화해 반드시 한 줄로 낸다.
  if (LResult.Status < 200) or (LResult.Status > 299) then
  begin
    Exit(bfwBadReply);
  end;

  var LObj := TSCJsonHelper.TryParseObj(ExtractJson(LResult));

  if not Assigned(LObj) then
  begin
    Exit(bfwBadReply);
  end;

  try
    AReply := LObj.ToJSON;
  finally
    LObj.Free;
  end;

  Result := bfwOk;
end;

function TSCMcpHttpBridge.ForwardAfterLaunch(const ALine: string; out AReply: string;
  out ANotice: string): Boolean;
begin
  AReply := '';
  ANotice := UnreachableText;
  Result := False;

  if not Assigned(FLaunch) then
  begin
    Exit;
  end;

  if not FLaunch() then
  begin
    ANotice := LaunchFailedText;

    Exit;
  end;

  // 이미 떠 있는 앱에 넘겨진 경우도 같은 길이다 — 포트가 열릴 때까지 같은 요청을 다시 보낸다.
  for var I := 1 to MCP_BRIDGE_LAUNCH_TRIES do
  begin
    if Assigned(FWait) then
    begin
      FWait(MCP_BRIDGE_LAUNCH_STEP_MS);
    end;

    case Forward(ALine, AReply) of
      bfwOk:
      begin
        Exit(True);
      end;
      bfwBadReply:
      begin
        Exit;
      end;
      bfwNoAnswer:
      begin
        ANotice := NoAnswerText;

        Exit;
      end;
      bfwUnauthorized:
      begin
        ANotice := UnauthorizedText;

        Exit;
      end;
    end;
  end;

  ANotice := LaunchTimeoutText;
end;

function TSCMcpHttpBridge.Handle(const ALine: string): string;
begin
  Result := '';

  var LReq := TSCJsonHelper.TryParseObj(ALine);

  if not Assigned(LReq) then
  begin
    Exit(ErrorReply('null', -32700, 'Parse error'));
  end;

  try
    if not LReq.Contains('id') then
    begin
      Exit;
    end;

    // 주의: method 가 없으면 요청이 아니라 클라이언트의 응답이다 — 답하면(-32601 등) 규약 위반이다.
    if not LReq.Contains('method') then
    begin
      Exit;
    end;

    var LId := JsonValueText(LReq, 'id');
    var LMethod := LReq.Str('method');

    if LMethod = 'initialize' then
    begin
      var LWant := LReq.PathObj('params').Str('protocolVersion');
      Exit(Reply(LId, InitializeResult(LWant)));
    end;

    if LMethod = 'ping' then
    begin
      Exit(Reply(LId, '{}'));
    end;

    if LMethod = 'tools/list' then
    begin
      Exit(Reply(LId, ToolsListResult));
    end;

    if LMethod = 'tools/call' then
    begin
      var LReply: string;

      case Forward(ALine, LReply) of
        bfwOk:
        begin
          Exit(LReply);
        end;
        bfwBadReply:
        begin
          Exit(ToolNotice(LId, UnreachableText));
        end;
        bfwNoAnswer:
        begin
          Exit(ToolNotice(LId, NoAnswerText));
        end;
        bfwUnauthorized:
        begin
          Exit(ToolNotice(LId, UnauthorizedText));
        end;
      end;

      var LNotice: string;

      if ForwardAfterLaunch(ALine, LReply, LNotice) then
      begin
        Exit(LReply);
      end;

      Exit(ToolNotice(LId, LNotice));
    end;

    Result := ErrorReply(LId, -32601, 'Method not found: ' + LMethod);
  finally
    LReq.Free;
  end;
end;

function TSCMcpHttpBridge.InitializeResult(const AWantVersion: string): string;
begin
  var LVersion := KNOWN_VERSIONS[0];

  for var LKnown in KNOWN_VERSIONS do
  begin
    if LKnown = AWantVersion then
    begin
      LVersion := LKnown;
    end;
  end;

  var LRes := TJsonObject.Create;
  try
    LRes.S['protocolVersion'] := LVersion;
    LRes.O['capabilities'].O['tools'].B['listChanged'] := False;
    LRes.O['serverInfo'].S['name'] := FConfig.ServerName;
    LRes.O['serverInfo'].S['version'] := FConfig.ServerVersion;
    Result := LRes.ToJSON;
  finally
    LRes.Free;
  end;
end;

function TSCMcpHttpBridge.LaunchFailedText: string;
begin
  if FConfig.LaunchFailedText <> '' then
  begin
    Exit(FConfig.LaunchFailedText);
  end;

  Result := SRes(@SMcpBridgeLaunchFailed, [FConfig.AppTitle, ExtractFileName(FConfig.AppExe)]);
end;

function TSCMcpHttpBridge.LaunchTimeoutText: string;
begin
  if FConfig.LaunchTimeoutText <> '' then
  begin
    Exit(FConfig.LaunchTimeoutText);
  end;

  Result := SRes(@SMcpBridgeLaunchTimeout, [FConfig.AppTitle]);
end;

function TSCMcpHttpBridge.NoAnswerText: string;
begin
  if FConfig.NoAnswerText <> '' then
  begin
    Exit(FConfig.NoAnswerText);
  end;

  Result := SRes(@SMcpBridgeNoAnswer, [FConfig.AppTitle]);
end;

class function TSCMcpHttpBridge.Run(const AConfig: TSCMcpBridgeConfig): Integer;
var
  // 주의: 전송·띄우기 함수가 잡는다 — 클로저가 캡처하는 변수는 var 블록에 둔다.
  LAppArgs: string;
  LErr: THandle;
  LExe: string;
  LHttp: ISCHttpClient;
  LPort: Integer;
  LPrefix: string;
  LTokenFile: string;
  LUrl: string;
begin
  Result := 0;
  LErr := GetStdHandle(STD_ERROR_HANDLE);
  LPrefix := AConfig.LogPrefix;
  LAppArgs := AConfig.AppArgs;

  try
    var LArgs: TArray<string> := nil;

    for var I := 1 to ParamCount do
    begin
      LArgs := LArgs + [ParamStr(I)];
    end;

    SCMcpBridgeParseArgs(LArgs, AConfig.DefaultPort, LPort, LTokenFile);

    LUrl := Format('http://127.0.0.1:%d/mcp', [LPort]);
    LHttp := TSCHttpClient.New;
    LHttp.SetTimeouts(MCP_BRIDGE_CONNECT_MS, MCP_BRIDGE_IO_MS, MCP_BRIDGE_IO_MS);

    LExe := AConfig.AppExe;

    if (LExe <> '') and not TPath.IsPathRooted(LExe) then
    begin
      LExe := TPath.Combine(ExtractFilePath(ParamStr(0)), LExe);
    end;

    var LLaunch: TSCMcpBridgeLaunch := nil;

    if LExe <> '' then
    begin
      LLaunch :=
        function: Boolean
        begin
          Result := LaunchApp(LExe, LAppArgs, LPrefix, LErr);
        end;
    end;

    var LBridge := TSCMcpHttpBridge.Create(AConfig,
      function(const ABody: string; out AResult: TSCMcpBridgeHttpResult): Boolean
      begin
        AResult := Default(TSCMcpBridgeHttpResult);

        // 주의: 닿았는지는 걸린 시간으로 가른다. 루프백에서 연결 거부는 즉시 오고, 듣는
        //   소켓이 있으면 연결은 곧바로 맺어진다 — 연결 상한을 넘겨서야 실패했다면 요청은 이미 들어갔고 답만 못 받은
        //   것이다. 그때 다시 보내면 앱이 같은 일을 두 번 한다. HTTP 클라이언트가 시간 초과를 따로 알려 주지 않는다.
        // 주의: 다만 Windows 는 루프백의 연결 거부도 약 2 초 걸려 이 상한을 넘는다 — 넘었으면 포트가 거부하는지 한 번 더
        //   묻는다(LoopbackRefused). 거부하면 앱이 꺼진 것이라 띄운다.
        var LStart := GetTickCount64;

        try
          var LReq := LHttp.NewRequest
            .Method(hmPost)
            .Url(LUrl)
            .ContentType('application/json')
            .Accept('application/json, text/event-stream')
            .Body(ABody);

          // 주의: 토큰은 요청마다 파일에서 읽는다 — 앱에서 새로 만들어도 다리를 다시 등록하지 않아도 된다(설계 D3).
          var LAuth := SCMcpBridgeAuthHeader(LTokenFile);

          if LAuth <> '' then
          begin
            LReq := LReq.Header('Authorization', LAuth);
          end;

          var LResp := LReq.Send;

          // 연결이 안 되면 상태 0 — 닿지 못한 것으로 친다.
          if LResp.StatusCode = 0 then
          begin
            AResult.Delivered := (GetTickCount64 - LStart >= MCP_BRIDGE_CONNECT_MS) and not LoopbackRefused(LPort);

            Exit(False);
          end;

          AResult.Status := LResp.StatusCode;
          AResult.Body := LResp.Body;
          AResult.ContentType := LResp.GetHeader('Content-Type');
          Result := True;
        except
          // 닿지 못함으로 처리한다 — 판단 쪽이 도구 결과로 안내한다. 까닭은 stderr 에만 남긴다.
          on E: Exception do
          begin
            WriteLineTo(LErr, Format('%s: %s: %s', [LPrefix, E.ClassName, E.Message]));
            AResult.Delivered := (GetTickCount64 - LStart >= MCP_BRIDGE_CONNECT_MS) and not LoopbackRefused(LPort);
            Result := False;
          end;
        end;
      end,
      LLaunch,
      procedure(AMs: Integer)
      begin
        Sleep(AMs);
      end);
    try
      RunLoop(LBridge, LErr, LPrefix);
    finally
      LBridge.Free;
    end;
  except
    // 주의: 프로세스의 끝이다 — stdout 을 더럽히지 않으려고 여기서 받아 stderr 에 남기고 종료 코드로 알린다.
    on E: Exception do
    begin
      WriteLineTo(LErr, Format('%s: %s: %s', [LPrefix, E.ClassName, E.Message]));
      Result := 1;
    end;
  end;
end;

function TSCMcpHttpBridge.ToolsListResult: string;
begin
  var LRes := TJsonObject.Create;
  try
    var LTools := LRes.A['tools'];

    for var LDef in FConfig.Tools do
    begin
      var LTool := LTools.AddObject;
      LTool.S['name'] := LDef.Name;
      LTool.S['description'] := LDef.Description;

      var LSchema := TSCJsonHelper.TryParseObj(LDef.SchemaJson);

      if Assigned(LSchema) then
      begin
        // 부모가 소유한다 — 따로 해제하지 않는다.
        LTool.O['inputSchema'] := LSchema;
      end
      else
      begin
        // 깨진 스키마 하나 때문에 클라이언트가 목록 전체를 버리지 않게 빈 객체 스키마로 낸다.
        LTool.O['inputSchema'].S['type'] := 'object';
      end;
    end;

    Result := LRes.ToJSON;
  finally
    LRes.Free;
  end;
end;

function TSCMcpHttpBridge.UnauthorizedText: string;
begin
  if FConfig.UnauthorizedText <> '' then
  begin
    Exit(FConfig.UnauthorizedText);
  end;

  if FConfig.SettingsHint <> '' then
  begin
    Exit(SRes(@SMcpBridgeUnauthorizedAt, [FConfig.AppTitle, FConfig.SettingsHint]));
  end;

  Result := SRes(@SMcpBridgeUnauthorized, [FConfig.AppTitle]);
end;

function TSCMcpHttpBridge.UnreachableText: string;
begin
  if FConfig.UnreachableText <> '' then
  begin
    Exit(FConfig.UnreachableText);
  end;

  if FConfig.SettingsHint <> '' then
  begin
    Exit(SRes(@SMcpBridgeUnreachableAt, [FConfig.AppTitle, FConfig.SettingsHint]));
  end;

  Result := SRes(@SMcpBridgeUnreachable, [FConfig.AppTitle]);
end;
{$ENDREGION}

end.
