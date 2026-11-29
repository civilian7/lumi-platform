/// <summary>MCP stdio 전송 서버 — JSON-RPC 2.0 을 stdin(요청)/stdout(응답)으로 주고받는다.
/// HTTP(TSCMcpServer)와 동일한 프로토콜 코어(TSCMcpProtocol)·레지스트리(TSCMcpToolRegistry)를
/// 재사용하며, 전송만 stdio 로 바꾼 것이다.</summary>
/// <remarks>
///   MCP 표준 2대 전송 중 하나. Claude Code/Cursor/Windsurf 등 다수 클라이언트가 MCP 서버를
///   "stdio 로 말하는 하위 프로세스"로 실행한다(mcp.json 의 command). 이 서버로 만든 exe 를
///   그 command 에 지정하면 HTTP 없이 바로 붙는다.
///
///   프레이밍: 요청/응답 모두 <b>한 줄 = JSON 하나</b>(줄바꿈 LF 구분, UTF-8). 응답 JSON 은
///   compact(내장 개행은 JSON 이스케이프 \n)라 한 줄로 나가며, 방어적으로 raw 개행을 제거한다.
///
///   I/O: 파이프 stdin/stdout 에서 Delphi RTL(Readln/Writeln)이 불안정하므로 Win32
///   <c>ReadFile</c>/<c>WriteFile</c> 를 직접 쓴다. 로그는 stdout 을 오염시키지 않도록 stderr 로.
///
///   스레딩: Run 은 호출 스레드에서 블로킹 루프를 돈다(단일 스레드). MarshalToMainThread 는
///   기본 False — 콘솔 앱엔 VCL 메인 루프가 없기 때문이다.
/// </remarks>
unit SCMcp.StdioServer;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  SCJson,
  SCMcp.Protocol,
  SCMcp.ToolRegistry;
{$ENDREGION}

type
  /// <summary>MCP stdio 서버. 도구/공급자를 등록한 뒤 <c>Run</c> 을 호출하면 stdin 이 닫힐 때까지
  /// 요청을 처리한다.</summary>
  TSCMcpStdioServer = class
  private
    FProtocol: TSCMcpProtocol;
    FRegistry: TSCMcpToolRegistry;
    FRunning: Boolean;
    FServerName: string;
    FServerVersion: string;
    FStdOut: THandle;
    FWriteLock: TObject;

    function  GetPromptProvider: ISCMcpPromptProvider;
    function  GetResourceProvider: ISCMcpResourceProvider;
    function  GetToolsListChanged: Boolean;
    procedure ProcessLine(const ALine: string; AStdOut: THandle);
    procedure SetToolsListChanged(AValue: Boolean);
    procedure SetPromptProvider(const AValue: ISCMcpPromptProvider);
    procedure SetResourceProvider(const AValue: ISCMcpResourceProvider);
    procedure SetServerName(const AValue: string);
    procedure SetServerVersion(const AValue: string);
    procedure WriteLineUtf8(AStdOut: THandle; const AText: string);
  public
    /// <summary>stdio 서버를 생성한다(레지스트리/프로토콜 함께 생성).</summary>
    constructor Create;
    destructor Destroy; override;

    /// <summary>RTTI 클래스를 도구로 등록한다(public 메서드 = 도구). 인자 없는 생성자 필요.</summary>
    procedure RegisterClass(AClass: TClass);
    /// <summary>이미 생성된 인스턴스를 도구로 등록한다(상태 주입 가능).</summary>
    procedure RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean = False);
    /// <summary>도구를 수동으로 등록한다(이름/설명/스키마/핸들러).</summary>
    procedure RegisterTool(const AName, ADescription, ASchemaJson: string; const AHandler: TSCMcpToolHandler);
    /// <summary>stdin 이 닫힐 때까지 요청을 읽어 처리하고 응답을 stdout 에 쓴다(블로킹).</summary>
    procedure Run;
    /// <summary>다음 stdin 읽기 이후 루프를 종료하도록 요청한다(블로킹 ReadFile 은 즉시 깨우지 못함).</summary>
    procedure Stop;

    /// <summary>누적 바이트에서 LF 로 끝난 줄을 떼어 UTF-8 로 돌려주고, 남은 부분 줄은 AAccum 에 남긴다.</summary>
    /// <param name="AAccum">누적 버퍼. 떼어 낸 만큼 줄어든다.</param>
    /// <param name="AScanFrom">LF 를 찾기 시작할 자리 — 앞 읽기에서 남은 부분 줄에는 LF 가 없으므로 그 뒤부터 본다.</param>
    /// <param name="AFlush">True 면 LF 없이 남은 마지막 조각도 한 줄로 낸다(stdin 이 닫혔을 때).</param>
    /// <returns>빈 줄을 뺀 완전한 줄들. 줄 끝 CR 은 떼어 낸다.</returns>
    class function TakeLines(var AAccum: TBytes; AScanFrom: Integer; AFlush: Boolean): TArray<string>; static;

    /// <summary>notifications/tools/list_changed 를 stdout 으로 전송한다(도구 목록 변경 통지).</summary>
    procedure NotifyToolsListChanged;
    /// <summary>notifications/resources/list_changed 를 전송한다.</summary>
    procedure NotifyResourcesListChanged;
    /// <summary>notifications/prompts/list_changed 를 전송한다.</summary>
    procedure NotifyPromptsListChanged;

    /// <summary>리소스 공급자(FProtocol 로 위임). 주입하면 resources 능력을 광고·처리한다.</summary>
    property ResourceProvider: ISCMcpResourceProvider read GetResourceProvider write SetResourceProvider;
    /// <summary>프롬프트 공급자(FProtocol 로 위임). 주입하면 prompts 능력을 광고·처리한다.</summary>
    property PromptProvider: ISCMcpPromptProvider read GetPromptProvider write SetPromptProvider;
    /// <summary>True 로 두면 initialize 가 tools.listChanged=true 를 광고한다(FProtocol 로 위임).</summary>
    property ToolsListChanged: Boolean read GetToolsListChanged write SetToolsListChanged;
    /// <summary>initialize 응답의 serverInfo.name.</summary>
    property ServerName: string read FServerName write SetServerName;
    /// <summary>initialize 응답의 serverInfo.version.</summary>
    property ServerVersion: string read FServerVersion write SetServerVersion;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  Winapi.Windows;
{$ENDREGION}

{$REGION 'TSCMcpStdioServer'}

constructor TSCMcpStdioServer.Create;
begin
  inherited Create;

  FServerName := 'SCMcpStdioServer';
  FServerVersion := '1.0';
  FWriteLock := TObject.Create;
  FRegistry := TSCMcpToolRegistry.Create;
  FProtocol := TSCMcpProtocol.Create(FRegistry, FServerName, FServerVersion);
  { stdio 는 단일 스레드 루프 — 메인 스레드 마샬 불필요(콘솔 앱엔 VCL 루프 없음). }
  FProtocol.MarshalToMainThread := False;
  { 서버→클라 알림 채널 — stdout 으로 전달한다(progress/list_changed 등). Run 이 FStdOut 설정.
    단일 스레드라 도구 실행 중 progress 는 응답보다 먼저 순서대로 나간다. }
  FProtocol.NotifySink :=
    procedure(AJson: string)
    begin
      if FStdOut <> 0 then
      begin
        WriteLineUtf8(FStdOut, AJson);
      end;
    end;
end;

destructor TSCMcpStdioServer.Destroy;
begin
  FreeAndNil(FProtocol);
  FreeAndNil(FRegistry);
  FreeAndNil(FWriteLock);

  inherited;
end;

function TSCMcpStdioServer.GetPromptProvider: ISCMcpPromptProvider;
begin
  Result := FProtocol.PromptProvider;
end;

function TSCMcpStdioServer.GetResourceProvider: ISCMcpResourceProvider;
begin
  Result := FProtocol.ResourceProvider;
end;

procedure TSCMcpStdioServer.SetPromptProvider(const AValue: ISCMcpPromptProvider);
begin
  FProtocol.PromptProvider := AValue;
end;

procedure TSCMcpStdioServer.SetResourceProvider(const AValue: ISCMcpResourceProvider);
begin
  FProtocol.ResourceProvider := AValue;
end;

procedure TSCMcpStdioServer.SetServerName(const AValue: string);
begin
  FServerName := AValue;
  FProtocol.ServerName := AValue;
end;

procedure TSCMcpStdioServer.SetServerVersion(const AValue: string);
begin
  FServerVersion := AValue;
  FProtocol.ServerVersion := AValue;
end;

function TSCMcpStdioServer.GetToolsListChanged: Boolean;
begin
  Result := FProtocol.ToolsListChanged;
end;

procedure TSCMcpStdioServer.SetToolsListChanged(AValue: Boolean);
begin
  FProtocol.ToolsListChanged := AValue;
end;

procedure TSCMcpStdioServer.NotifyToolsListChanged;
begin
  FProtocol.NotifyToolsListChanged;
end;

procedure TSCMcpStdioServer.NotifyResourcesListChanged;
begin
  FProtocol.NotifyResourcesListChanged;
end;

procedure TSCMcpStdioServer.NotifyPromptsListChanged;
begin
  FProtocol.NotifyPromptsListChanged;
end;

procedure TSCMcpStdioServer.RegisterClass(AClass: TClass);
begin
  FRegistry.RegisterRttiClass(AClass);
end;

procedure TSCMcpStdioServer.RegisterInstance(AInstance: TObject; AOwnsInstance: Boolean);
begin
  FRegistry.RegisterInstance(AInstance, AOwnsInstance);
end;

procedure TSCMcpStdioServer.RegisterTool(const AName, ADescription, ASchemaJson: string;
  const AHandler: TSCMcpToolHandler);
begin
  FRegistry.RegisterTool(AName, ADescription, ASchemaJson, AHandler);
end;

procedure TSCMcpStdioServer.WriteLineUtf8(AStdOut: THandle; const AText: string);
var
  LBytes: TBytes;
  LTotal: Integer;
  LOffset: Integer;
  LWritten: DWORD;
begin
  LBytes := TEncoding.UTF8.GetBytes(AText + #10);
  LTotal := Length(LBytes);
  LOffset := 0;
  { 주의: 한 줄을 통째로 잠그고 쓴다 — Notify* 는 다른 스레드에서도 불려, 잠그지 않으면 응답 줄 한가운데에
    알림이 끼어 JSON-RPC 프레이밍이 깨진다. }
  TMonitor.Enter(FWriteLock);
  try
    { WriteFile 은 파이프에 부분 쓰기(LWritten < 요청)를 할 수 있다 — 실제 쓴 바이트만큼
      전진하며 전량 쓸 때까지 반복한다. 반환값을 무시하면 응답 tail 이 유실된다. }
    while LOffset < LTotal do
    begin
      if not WriteFile(AStdOut, LBytes[LOffset], DWORD(LTotal - LOffset), LWritten, nil) then
      begin
        Break;
      end;

      if LWritten = 0 then
      begin
        Break;
      end;

      Inc(LOffset, Integer(LWritten));
    end;
  finally
    TMonitor.Exit(FWriteLock);
  end;
end;

class function TSCMcpStdioServer.TakeLines(var AAccum: TBytes; AScanFrom: Integer; AFlush: Boolean): TArray<string>;

  procedure Emit(AStart, ALen: Integer);
  begin
    if (ALen > 0) and (AAccum[AStart + ALen - 1] = 13) then
    begin
      Dec(ALen);
    end;

    if ALen > 0 then
    begin
      Result := Result + [TEncoding.UTF8.GetString(AAccum, AStart, ALen)];
    end;
  end;

begin
  Result := nil;
  var LStart := 0;
  for var I := System.Math.Max(0, AScanFrom) to High(AAccum) do
  begin
    if AAccum[I] = 10 then
    begin
      Emit(LStart, I - LStart);
      LStart := I + 1;
    end;
  end;

  if AFlush and (LStart < Length(AAccum)) then
  begin
    Emit(LStart, Length(AAccum) - LStart);
    LStart := Length(AAccum);
  end;

  AAccum := Copy(AAccum, LStart, Length(AAccum) - LStart);
end;

procedure TSCMcpStdioServer.ProcessLine(const ALine: string; AStdOut: THandle);
var
  LIsNotif: Boolean;
  LResp: string;
begin
  LResp := FProtocol.Handle(ALine, LIsNotif);
  { 알림(id 없음)엔 응답을 내지 않는다. }
  if LIsNotif or (LResp = '') then
  begin
    Exit;
  end;

  { 한 줄 = JSON 하나 보장 — compact JSON 이라 raw 개행은 없지만 방어적으로 제거. }
  LResp := LResp.Replace(#13, '').Replace(#10, ' ');
  WriteLineUtf8(AStdOut, LResp);
end;

procedure TSCMcpStdioServer.Run;
var
  LStdIn, LStdOut: THandle;
  LBuf: array[0..8191] of Byte;
  LRead: DWORD;
  LAccum: TBytes;
begin
  LStdIn := GetStdHandle(STD_INPUT_HANDLE);
  LStdOut := GetStdHandle(STD_OUTPUT_HANDLE);
  FStdOut := LStdOut;   { NotifySink 가 progress/알림을 이 핸들로 쓴다 }
  SetLength(LAccum, 0);
  FRunning := True;

  while FRunning do
  begin
    { 파이프 stdin — Win32 ReadFile 직접 사용. 실패/EOF(0바이트)면 종료. }
    if not ReadFile(LStdIn, LBuf[0], Length(LBuf), LRead, nil) then
    begin
      Break;
    end;

    if LRead = 0 then
    begin
      Break;
    end;

    { 읽은 바이트를 누적 버퍼에 이어붙인다(부분 라인 대비). 앞에서 남은 부분 줄에는 LF 가 없으므로
      새로 붙인 자리부터 찾는다 — 처음부터 다시 훑으면 큰 요청에서 O(n²) 이 된다. }
    var LOld := Length(LAccum);
    SetLength(LAccum, LOld + Integer(LRead));
    Move(LBuf[0], LAccum[LOld], LRead);

    for var LLine in TakeLines(LAccum, LOld, False) do
    begin
      ProcessLine(LLine, LStdOut);
    end;
  end;

  { 주의: 마지막 요청이 LF 없이 끝나도(EOF) 버리지 않고 처리한다. }
  for var LLine in TakeLines(LAccum, 0, True) do
  begin
    ProcessLine(LLine, LStdOut);
  end;
end;

procedure TSCMcpStdioServer.Stop;
begin
  FRunning := False;
end;

{$ENDREGION}

end.
