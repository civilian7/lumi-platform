{******************************************************************************}
{       Delphi network library                                                          }
{       라인(CRLF) 기반 텍스트 프로토콜 공통 토대                                }
{       - TcpClient Line 파생, 평문/implicit TLS/STARTTLS                       }
{******************************************************************************}
unit Net.LineClient;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,

  Net.SocketAPI,
  Net.Socket.Base,
  Net.SslSocket.Base,
  Net.SslSocket,
  Net.TcpClient,

  System.SyncObjsExt;
{$ENDREGION}

type
  /// <summary>줄 프로토콜의 TLS 방식. ltmNone=평문, ltmImplicit=연결 즉시 TLS, ltmStartTLS=평문으로 시작해 STARTTLS 뒤 TLS 전환.</summary>
  TLineTlsMode = (ltmNone, ltmImplicit, ltmStartTLS);
  TLineProc = reference to procedure(const ALine: string);

  /// <summary>줄 단위 수신 연결. 받은 바이트를 줄로 나눠 OnLine 핸들러 또는 수신 큐로 넘긴다.</summary>
  TLineClientConnection = class(TTcpConnection)
  private
    FLineBuf: TBytes;
    FMaxLineLength: Integer;
    FLineLock: ILockable;
    FLineQueue: TQueue<TBytes>;
    FLineEvent: TEvent;
    FLineClosed: Boolean;
  protected
    procedure ParseRecvData(const ABuf: Pointer; const ALen: Integer); override;
  public
    constructor Create(const AOwner: TSocketBase; const AClientSocket: TSocket;
      const AConnectType: TConnectType; const AConnectedCb: TConnectionCallback); override;
    destructor Destroy; override;

    /// <summary>OnLine 핸들러가 있으면 콜백, 없으면 큐에 적재+시그널</summary>
    procedure EnqueueLine(const ALine: TBytes);
    /// <summary>큐에서 라인 1개 꺼냄(비어 있으면 ATimeoutMs 대기). 연결 종료 시 False.</summary>
    function DequeueLine(const ATimeoutMs: Integer; out ALine: TBytes): Boolean;
    /// <summary>연결 종료 시 동기 대기자를 깨움</summary>
    procedure MarkLineClosed;
    /// <summary>STARTTLS 직전 호출 — 큐/미완성 버퍼에 잔여 평문이 있으면 True.
    ///   잔여가 있다면 서버가 STARTTLS 응답 외 추가 평문을 미리 보낸 것 → injection 위험.</summary>
    function HasPendingPlaintext: Boolean;
  end;

  /// <summary>줄 단위(CRLF) 텍스트 프로토콜 클라이언트 인터페이스.</summary>
  ILineClient = interface(ITcpClient)
    ['{D3F8A6C1-2E7B-4A95-8C0D-6B1F9E3A7D24}']
    /// <summary>Encoding 속성의 읽기 구현.</summary>
    function GetEncoding: TEncoding;
    /// <summary>Encoding 속성의 쓰기 구현. nil 은 무시한다.</summary>
    procedure SetEncoding(const AValue: TEncoding);
    /// <summary>OnLine 속성의 읽기 구현.</summary>
    function GetOnLine: TLineProc;
    /// <summary>OnLine 속성의 쓰기 구현.</summary>
    procedure SetOnLine(const AValue: TLineProc);
    /// <summary>TlsMode 속성의 읽기 구현.</summary>
    function GetTlsMode: TLineTlsMode;

    /// <summary>AText 에 CRLF 를 붙여 보낸다. ACallback 으로 전송 결과를 받는다.</summary>
    procedure SendLine(const AText: string; const ACallback: TTcpSendCallback = nil);
    /// <summary>AText 에 CRLF 를 붙여 보내고, ATimeoutMs 동안 기다려 성공 여부를 반환한다.</summary>
    function SendLineSync(const AText: string; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>수신 큐에서 한 줄을 ATimeoutMs 동안 기다려 꺼낸다. 줄이 없거나 연결이 끊기면 False.
    ///   주의: OnLine 이 할당돼 있으면 줄이 큐에 쌓이지 않아 ReadLine 은 항상 False 가 된다.</summary>
    function ReadLine(const ATimeoutMs: Integer; out ALine: string): Boolean;

    /// <summary>줄 텍스트의 인코딩(기본 UTF-8).</summary>
    property Encoding: TEncoding read GetEncoding write SetEncoding;
    /// <summary>줄을 받을 때 호출되는 핸들러. 할당하면 줄은 큐 대신 이 핸들러로 전달된다.</summary>
    property OnLine: TLineProc read GetOnLine write SetOnLine;
    /// <summary>생성 시 정한 TLS 방식(읽기 전용).</summary>
    property TlsMode: TLineTlsMode read GetTlsMode;
  end;

  /// <summary>줄 단위 텍스트 프로토콜 클라이언트 구현. TLS 방식은 생성자 인자로 정한다.</summary>
  TLineClient = class(TTcpClient, ILineClient)
  private
    FEncoding: TEncoding;
    FOnLine: TLineProc;
    FTlsMode: TLineTlsMode;
  protected
    function CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket;
      const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection; override;
    procedure LogicDisconnected(const AConnection: IConnection); override;

    function GetEncoding: TEncoding;
    procedure SetEncoding(const AValue: TEncoding);
    function GetOnLine: TLineProc;
    procedure SetOnLine(const AValue: TLineProc);
    function GetTlsMode: TLineTlsMode;
  public
    constructor Create(const ATlsMode: TLineTlsMode = ltmNone; const AIoThreads: Integer = 1); reintroduce;

    /// <summary>OnLine 핸들러 할당 여부 반환 (TLineClientConnection 에서 사용)</summary>
    function HasLineHandler: Boolean;
    /// <summary>라인 문자열을 OnLine 콜백으로 전달 (TLineClientConnection 에서 사용)</summary>
    procedure DispatchLine(const AData: TBytes);

    /// <summary>AText 에 CRLF 를 붙여 보낸다. ACallback 으로 전송 결과를 받는다.</summary>
    procedure SendLine(const AText: string; const ACallback: TTcpSendCallback = nil);
    /// <summary>AText 에 CRLF 를 붙여 보내고, ATimeoutMs 동안 기다려 성공 여부를 반환한다.</summary>
    function SendLineSync(const AText: string; const ATimeoutMs: Integer = 0): Boolean;
    /// <summary>수신 큐에서 한 줄을 ATimeoutMs 동안 기다려 꺼낸다. 줄이 없거나 연결이 끊기면 False.
    ///   주의: OnLine 이 할당돼 있으면 줄이 큐에 쌓이지 않아 ReadLine 은 항상 False 가 된다.</summary>
    function ReadLine(const ATimeoutMs: Integer; out ALine: string): Boolean;

    /// <summary>줄 텍스트의 인코딩(기본 UTF-8).</summary>
    property Encoding: TEncoding read GetEncoding write SetEncoding;
    /// <summary>줄을 받을 때 호출되는 핸들러. 할당하면 줄은 큐 대신 이 핸들러로 전달된다.</summary>
    property OnLine: TLineProc read GetOnLine write SetOnLine;
    /// <summary>생성 시 정한 TLS 방식(읽기 전용).</summary>
    property TlsMode: TLineTlsMode read GetTlsMode;
  end;

implementation

const
  CRLF = #13#10;

{$REGION 'TLineClientConnection'}

constructor TLineClientConnection.Create(const AOwner: TSocketBase; const AClientSocket: TSocket;
  const AConnectType: TConnectType; const AConnectedCb: TConnectionCallback);
begin
  inherited Create(AOwner, AClientSocket, AConnectType, AConnectedCb);
  FMaxLineLength := 64 * 1024;
  FLineLock := TSafeObject.Create;
  FLineQueue := TQueue<TBytes>.Create;
  FLineEvent := TEvent.Create(nil, True, False, '');
end;

destructor TLineClientConnection.Destroy;
begin
  FreeAndNil(FLineQueue);
  FreeAndNil(FLineEvent);
  inherited Destroy;
end;

procedure TLineClientConnection.ParseRecvData(const ABuf: Pointer; const ALen: Integer);
var
  LPrev, I, LStart, LEnd: Integer;
  LLine: TBytes;
  LBuf: TBytes;
begin
  if (ALen <= 0) then Exit;

  LPrev := Length(FLineBuf);
  SetLength(FLineBuf, LPrev + ALen);
  Move(ABuf^, FLineBuf[LPrev], ALen);
  LBuf := FLineBuf;

  { 남은 조각에는 LF 가 없으므로 새로 받은 자리부터 찾는다. 줄마다 나머지를 복사하지 않고 시작 위치만 옮기며,
    남은 조각은 끝에 한 번만 잘라 둔다 — 줄마다 복사·처음부터 다시 찾기는 받은 양의 제곱으로 느려진다. }
  LStart := 0;
  I := LPrev;
  while (I < Length(LBuf)) do
  begin
    if (LBuf[I] = 10) then
    begin
      // 주의: 상한은 줄 하나에 건다. 버퍼 전체에 걸면 짧은 줄이 한꺼번에 많이 온 것만으로 연결이 끊긴다.
      if (I - LStart > FMaxLineLength) then
      begin
        FLineBuf := nil;
        Close;
        Exit;
      end;
      LEnd := I;
      if (LEnd > LStart) and (LBuf[LEnd - 1] = 13) then
        Dec(LEnd);
      LLine := Copy(LBuf, LStart, LEnd - LStart);
      LStart := I + 1;
      EnqueueLine(LLine);
    end;
    Inc(I);
  end;

  if (LStart > 0) then
    FLineBuf := Copy(LBuf, LStart, MaxInt);
  if (Length(FLineBuf) > FMaxLineLength) then
  begin
    FLineBuf := nil;
    Close;
  end;
end;

procedure TLineClientConnection.EnqueueLine(const ALine: TBytes);
var
  LClient: TLineClient;
begin
  LClient := Owner as TLineClient;
  if LClient.HasLineHandler then
    LClient.DispatchLine(ALine)
  else
  begin
    FLineLock.Enter;
    try
      FLineQueue.Enqueue(ALine);
      FLineEvent.SetEvent;
    finally
      FLineLock.Leave;
    end;
  end;
end;

function TLineClientConnection.DequeueLine(const ATimeoutMs: Integer; out ALine: TBytes): Boolean;
var
  LWait: Cardinal;
begin
  FLineLock.Enter;
  try
    if (FLineQueue.Count > 0) then
    begin
      ALine := FLineQueue.Dequeue;
      if (FLineQueue.Count = 0) and (not FLineClosed) then
        FLineEvent.ResetEvent;
      Exit(True);
    end;

    if FLineClosed then
    begin
      ALine := nil;
      Exit(False);
    end;

    FLineEvent.ResetEvent;
  finally
    FLineLock.Leave;
  end;

  if (ATimeoutMs <= 0) then
    LWait := INFINITE
  else
    LWait := Cardinal(ATimeoutMs);

  FLineEvent.WaitFor(LWait);

  FLineLock.Enter;
  try
    if (FLineQueue.Count > 0) then
    begin
      ALine := FLineQueue.Dequeue;
      if (FLineQueue.Count = 0) and (not FLineClosed) then
        FLineEvent.ResetEvent;
      Exit(True);
    end;

    ALine := nil;
    Result := False;
  finally
    FLineLock.Leave;
  end;
end;

procedure TLineClientConnection.MarkLineClosed;
begin
  FLineLock.Enter;
  try
    FLineClosed := True;
    FLineEvent.SetEvent;
  finally
    FLineLock.Leave;
  end;
end;

function TLineClientConnection.HasPendingPlaintext: Boolean;
begin
  FLineLock.Enter;
  try
    Result := (FLineQueue.Count > 0) or (Length(FLineBuf) > 0);
  finally
    FLineLock.Leave;
  end;
end;

{$ENDREGION}

{$REGION 'TLineClient'}

constructor TLineClient.Create(const ATlsMode: TLineTlsMode; const AIoThreads: Integer);
begin
  // ltmNone=평문, 그 외=SSL 소켓. ltmStartTLS 는 deferred(평문 시작).
  inherited Create(ATlsMode <> ltmNone, AIoThreads);
  FTlsMode := ATlsMode;
  FEncoding := TEncoding.UTF8;
  if (ATlsMode = ltmStartTLS) then
    SetDeferTls(True);
end;

function TLineClient.CreateConnection(const AOwner: TSocketBase; const AClientSocket: TSocket;
  const AConnectType: TConnectType; const AConnectCb: TConnectionCallback): IConnection;
begin
  Result := TLineClientConnection.Create(AOwner, AClientSocket, AConnectType, AConnectCb);
  if (FTlsMode = ltmStartTLS) then
    (Result as TTcpConnection).SetSslDeferred;
end;

procedure TLineClient.LogicDisconnected(const AConnection: IConnection);
begin
  (AConnection as TLineClientConnection).MarkLineClosed;
  inherited LogicDisconnected(AConnection);
end;

function TLineClient.HasLineHandler: Boolean;
begin
  Result := Assigned(FOnLine);
end;

procedure TLineClient.DispatchLine(const AData: TBytes);
begin
  // 사용자 콜백의 예외가 IO 스레드를 죽이면 후속 라인 처리 영원히 멈춤. 흡수 + 경고.
  if Assigned(FOnLine) then
  try
    FOnLine(FEncoding.GetString(AData));
  except
    // 라이브러리 차원에선 무시. 사용자 핸들러 안에서 자체 로깅 기대.
  end;
end;

function TLineClient.GetEncoding: TEncoding;
begin
  Result := FEncoding;
end;

procedure TLineClient.SetEncoding(const AValue: TEncoding);
begin
  if (AValue <> nil) then
    FEncoding := AValue;
end;

function TLineClient.GetOnLine: TLineProc;
begin
  Result := FOnLine;
end;

procedure TLineClient.SetOnLine(const AValue: TLineProc);
begin
  FOnLine := AValue;
end;

function TLineClient.GetTlsMode: TLineTlsMode;
begin
  Result := FTlsMode;
end;

/// <summary>명령 한 줄에 CR·LF·NUL 이 섞이면 거부한다 — 인자에 숨은 줄바꿈이 명령을 하나 더 끼워 넣지 못하게.</summary>
procedure CheckLineText(const AText: string);
begin
  for var I := 1 to Length(AText) do
  begin
    case AText[I] of
      #0, #10, #13:
        raise EArgumentException.Create('Line command must not contain CR, LF or NUL');
    end;
  end;
end;

procedure TLineClient.SendLine(const AText: string; const ACallback: TTcpSendCallback);
var
  LBytes, LCrlf, LOut: TBytes;
begin
  CheckLineText(AText);
  LBytes := FEncoding.GetBytes(AText);
  LCrlf := TEncoding.ANSI.GetBytes(CRLF);
  LOut := Concat(LBytes, LCrlf);
  Send(LOut, ACallback);
end;

function TLineClient.SendLineSync(const AText: string; const ATimeoutMs: Integer): Boolean;
var
  LBytes, LCrlf, LOut: TBytes;
begin
  CheckLineText(AText);
  LBytes := FEncoding.GetBytes(AText);
  LCrlf := TEncoding.ANSI.GetBytes(CRLF);
  LOut := Concat(LBytes, LCrlf);
  Result := SendSync(LOut, ATimeoutMs);
end;

function TLineClient.ReadLine(const ATimeoutMs: Integer; out ALine: string): Boolean;
var
  LConn: IConnection;
  LBytes: TBytes;
begin
  // 주의: 상대가 응답 줄을 보내고 곧바로 닫으면(POP3·SMTP 의 QUIT) 현재 연결은 이미 비어 있다.
  //   끊긴 마지막 연결의 큐에 남은 줄을 꺼내야 응답을 잃지 않는다.
  LConn := CurrentConnection;
  if (LConn = nil) then
  begin
    ALine := '';
    Exit(False);
  end;

  if not (LConn as TLineClientConnection).DequeueLine(ATimeoutMs, LBytes) then
  begin
    ALine := '';
    Exit(False);
  end;

  ALine := FEncoding.GetString(LBytes);
  Result := True;
end;

{$ENDREGION}

end.
