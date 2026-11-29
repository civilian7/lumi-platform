/// <summary>
///   JSON-RPC 2.0 의 HTTP 전송 — <c>[[SCJsonRpc.Client]]</c> 의 기본 채널.
/// </summary>
/// <remarks>
///   메시지 한 건을 <c>POST</c> 의 본문으로 실어 보내고 응답 본문을 그대로 돌려준다.
///   봉투 해석·id 짝 맞추기는 하지 않는다 — 그것은 <c>TSCJsonRpcClient</c> 의 몫이다.
///   <para>주의: <b>2xx 가 아니어도 본문이 JSON 이면 그대로 올린다.</b> 서버 오류를
///   <c>500</c> + JSON-RPC <c>error</c> 객체로 답하는 서버가 흔한데, 상태 코드만 보고
///   전송 실패로 접으면 <c>error.code</c> 가 통째로 사라진다 — 호출자는 「왜 실패했는지」를
///   영영 알 수 없게 된다.</para>
///   <para>주의: <b>동기 전송은 <c>sc_http.dll</c> 의 전역 잠금으로 직렬화된다</b>
///   (<c>[[SCHttp.Client]]</c> 의 <c>EnterDllScope</c>). 그래서 비동기 호출을 여럿 띄워도
///   실제로 겹쳐 나가지는 않는다 — 겹치기를 기대하고 설계하지 말 것.</para>
///   <para>주의: <b>비동기 콜백 경로(<c>SendAsync</c>·<c>SendConcurrent</c>)를 쓰지 않는다.</b>
///   그 경로의 콜백은 메인 스레드 큐로 마샬링되는데, 워커가 그 결과를 기다리는 동안
///   메인이 블록해 있으면 큐가 펌프되지 않아 교착한다. 여기서는 동기 <c>Send</c> 만
///   쓰고, 병렬성은 <c>TSCJsonRpcClient</c> 가 띄우는 워커 스레드로 얻는다.</para>
/// </remarks>
/// <example>
///   <code>
///   var LTransport := TSCJsonRpcHttpTransport.Create('https://api.example.com/rpc');
///   (LTransport as TSCJsonRpcHttpTransport).SetBearer(LToken);
///
///   var LClient := TSCJsonRpcClient.Create(LTransport);
///   try
///     var LResp := LClient.Call('ping');
///     ShowMessage(LResp.ResultText);
///   finally
///     LClient.Free;
///   end;
///   </code>
/// </example>
unit SCJsonRpc.Http;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.SyncObjs,
  SCHttp.Client,
  SCJsonRpc.Client;
{$ENDREGION}

const
  /// <summary>연결에 주는 기본 제한 시간(밀리초).</summary>
  SC_JSONRPC_HTTP_CONNECT_TIMEOUT = 10000;
  /// <summary>보내기에 주는 기본 제한 시간(밀리초).</summary>
  SC_JSONRPC_HTTP_SEND_TIMEOUT = 30000;

type
  /// <summary>JSON-RPC 메시지를 HTTP POST 로 나르는 전송.</summary>
  /// <remarks>
  ///   주의: <b>참조 카운트로 산다</b>(<c>TInterfacedObject</c>). 인터페이스 변수로만 들고
  ///   수동으로 <c>Free</c> 하지 않는다.
  ///   <para>주의: 여러 스레드가 동시에 불러도 된다 — 헤더 스냅숏과 제한 시간 적용을 내부
  ///   잠금 아래에서 한다.</para>
  /// </remarks>
  TSCJsonRpcHttpTransport = class(TInterfacedObject, ISCJsonRpcTransport)
  strict private
    FClient: ISCHttpClient;
    FConnectTimeoutMs: Integer;
    FHeaders: TSCHttpHeaders;
    FLock: TCriticalSection;
    FSendTimeoutMs: Integer;
    FUrl: string;

    FOnInbound: TSCJsonRpcInboundProc;
    function  Execute(const AMessageJson: string; const ATimeoutMs: Integer): ISCHttpClientResponse;
    function  GetEndpoint: string;
    function  GetIsDuplex: Boolean;
    procedure Close;
    procedure RaiseTransportFailure(const AErrorText: string);
    function  Roundtrip(const AMessageJson: string; const ATimeoutMs: Integer): string;
    procedure SendOneWay(const AMessageJson: string; const ATimeoutMs: Integer);
    procedure SetOnInbound(const AProc: TSCJsonRpcInboundProc);
  public
    /// <summary>종단점 URL 로 전송을 만듭니다.</summary>
    /// <param name="AUrl">JSON-RPC 종단점 URL. 비어 있으면 예외입니다.</param>
    /// <param name="AClient">
    ///   쓸 HTTP 클라이언트. nil 이면 이 전송 전용으로 하나 만듭니다.
    /// </param>
    /// <exception cref="ESCJsonRpcTransportError">URL 이 비어 있을 때.</exception>
    /// <remarks>
    ///   주의: <b>넘겨받은 클라이언트의 제한 시간을 고쳐 쓴다.</b> 남과 나눠 쓰는 클라이언트를
    ///   넘기면 그쪽 설정이 바뀌니, 설정이 다른 곳과 섞이면 곤란할 때는 nil 을 준다.
    /// </remarks>
    constructor Create(const AUrl: string; const AClient: ISCHttpClient = nil);
    destructor  Destroy; override;

    /// <summary>요청마다 실을 헤더를 지웁니다.</summary>
    procedure ClearHeaders;

    /// <summary><c>Authorization: Bearer ...</c> 를 답니다.</summary>
    /// <param name="AToken">실을 토큰. 빈 문자열이면 헤더를 뗍니다.</param>
    procedure SetBearer(const AToken: string);

    /// <summary>요청마다 실을 헤더를 답니다.</summary>
    /// <param name="AName">헤더 이름(대소문자를 가리지 않습니다).</param>
    /// <param name="AValue">헤더 값.</param>
    procedure SetHeader(const AName, AValue: string);

    /// <summary>연결에 주는 제한 시간(밀리초).</summary>
    property ConnectTimeoutMs: Integer read FConnectTimeoutMs write FConnectTimeoutMs;
    /// <summary>보내기에 주는 제한 시간(밀리초).</summary>
    property SendTimeoutMs: Integer read FSendTimeoutMs write FSendTimeoutMs;
    /// <summary>종단점 URL.</summary>
    property Url: string read FUrl;
  end;

/// <summary>HTTP 종단점에 붙는 JSON-RPC 클라이언트를 한 줄로 만듭니다.</summary>
/// <param name="AUrl">JSON-RPC 종단점 URL.</param>
/// <returns>새 클라이언트. <b>호출자가 해제합니다.</b></returns>
/// <exception cref="ESCJsonRpcTransportError">URL 이 비어 있을 때.</exception>
function SCJsonRpcHttpClient(const AUrl: string): TSCJsonRpcClient;

implementation

{$REGION 'uses'}
uses
  System.StrUtils;
{$ENDREGION}

function SCJsonRpcHttpClient(const AUrl: string): TSCJsonRpcClient;
begin
  Result := TSCJsonRpcClient.Create(TSCJsonRpcHttpTransport.Create(AUrl));
end;

/// 본문이 JSON 처럼 생겼는지 — 상태 코드가 2xx 가 아닐 때 「오류 객체인가」를 가른다.
function LooksLikeJson(const AText: string): Boolean;
begin
  var LTrimmed := Trim(AText);
  Result := (LTrimmed <> '') and CharInSet(LTrimmed[Low(LTrimmed)], ['{', '[']);
end;

{$REGION 'TSCJsonRpcHttpTransport'}

constructor TSCJsonRpcHttpTransport.Create(const AUrl: string; const AClient: ISCHttpClient);
begin
  inherited Create;

  if (Trim(AUrl) = '') then
  begin
    raise ESCJsonRpcTransportError.Create('JSON-RPC 종단점 URL 이 비어 있습니다.');
  end;

  FConnectTimeoutMs := SC_JSONRPC_HTTP_CONNECT_TIMEOUT;
  FHeaders := TSCHttpHeaders.Create;
  FLock := TCriticalSection.Create;
  FSendTimeoutMs := SC_JSONRPC_HTTP_SEND_TIMEOUT;
  FUrl := AUrl;

  if Assigned(AClient) then
  begin
    FClient := AClient;
  end
  else
  begin
    FClient := TSCHttpClient.New;
  end;
end;

destructor TSCJsonRpcHttpTransport.Destroy;
begin
  FOnInbound := nil;
  FClient := nil;
  FreeAndNil(FHeaders);
  FreeAndNil(FLock);

  inherited;
end;

procedure TSCJsonRpcHttpTransport.ClearHeaders;
begin
  FLock.Enter;
  try
    FHeaders.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TSCJsonRpcHttpTransport.Close;
begin
  // HTTP 는 요청마다 새로 붙으므로 닫을 것이 없다. 인터페이스를 맞추기 위한 자리다.
end;

function TSCJsonRpcHttpTransport.Execute(const AMessageJson: string;
  const ATimeoutMs: Integer): ISCHttpClientResponse;
begin
  var LRecv := ATimeoutMs;
  if (LRecv <= 0) then
  begin
    LRecv := SC_JSONRPC_DEFAULT_TIMEOUT;
  end;

  // 주의: 잠금은 이 전송의 헤더·제한 시간이 한 요청 안에서 흔들리지 않게 한다. 어차피
  //   sc_http.dll 의 동기 전송이 전역 잠금으로 직렬화되므로 여기서 잃는 병렬성은 없다.
  FLock.Enter;
  try
    FClient.SetTimeouts(FConnectTimeoutMs, FSendTimeoutMs, LRecv);

    var LRequest := FClient.NewRequest
      .Method(hmPost)
      .Url(FUrl)
      .Accept('application/json')
      .Json(AMessageJson);

    for var LName in FHeaders.Names do
    begin
      var LValue := FHeaders.GetValue(LName);
      if (LValue <> '') then
      begin
        LRequest.Header(LName, LValue);
      end;
    end;

    // 주의: 동기 Send 만 쓴다 — SendAsync/SendConcurrent 는 콜백을 메인 큐로 마샬링해
    //   메인이 블록한 상황에서 교착한다.
    Result := LRequest.Send;
  finally
    FLock.Leave;
  end;
end;

function TSCJsonRpcHttpTransport.GetEndpoint: string;
begin
  Result := FUrl;
end;

function TSCJsonRpcHttpTransport.GetIsDuplex: Boolean;
begin
  Result := False;
end;

procedure TSCJsonRpcHttpTransport.RaiseTransportFailure(const AErrorText: string);
begin
  // 주의: sc_http.dll 은 상태 0 + 오류 글로 실패를 알린다 — 「끊긴 것」과 「시간이 다한 것」을
  //   코드로 가르지 않는다. 그래서 글에서 알아본다. 못 알아보면 전송 실패로 둔다
  //   (시간 초과를 전송 실패로 부르는 쪽이 그 반대보다 덜 위험하다 — 재시도 판단이
  //   보수적으로 간다).
  var LLower := LowerCase(AErrorText);
  if ContainsText(LLower, 'timeout') or ContainsText(LLower, 'timed out') or
     ContainsText(LLower, 'time out') then
  begin
    raise ESCJsonRpcTimeoutError.CreateFmt('%s 로 보낸 요청이 시간 안에 끝나지 않았습니다: %s',
      [FUrl, AErrorText]);
  end;

  raise ESCJsonRpcTransportError.CreateFmt('%s 에 붙지 못했습니다: %s', [FUrl, AErrorText]);
end;

function TSCJsonRpcHttpTransport.Roundtrip(const AMessageJson: string;
  const ATimeoutMs: Integer): string;
begin
  var LResponse := Execute(AMessageJson, ATimeoutMs);
  var LStatus := LResponse.StatusCode;
  var LBody := LResponse.Body;

  if (LStatus = 0) then
  begin
    RaiseTransportFailure(LBody);
  end;

  // 204/205 는 「보낼 것이 없다」다 — 알림만 담은 배치의 정상 응답이다.
  if (LStatus = 204) or (LStatus = 205) then
  begin
    Exit('');
  end;

  if (LStatus >= 200) and (LStatus < 300) then
  begin
    Exit(LBody);
  end;

  // 주의: 2xx 가 아니어도 JSON 이면 올린다 — 500 + error 객체로 답하는 서버가 흔하다.
  if LooksLikeJson(LBody) then
  begin
    Exit(LBody);
  end;

  raise ESCJsonRpcTransportError.CreateFmt('%s 가 HTTP %d 로 답했습니다: %s',
    [FUrl, LStatus, Copy(LBody, 1, 200)]);
end;

procedure TSCJsonRpcHttpTransport.SendOneWay(const AMessageJson: string;
  const ATimeoutMs: Integer);
begin
  var LResponse := Execute(AMessageJson, ATimeoutMs);
  var LStatus := LResponse.StatusCode;

  if (LStatus = 0) then
  begin
    RaiseTransportFailure(LResponse.Body);
  end;

  // 주의: 알림에도 <b>HTTP 상태는 본다</b>. 404·401 을 삼키면 「보냈다고 믿었는데 아무 데도
  //   닿지 않은」 상태가 조용히 이어진다 — 알림은 응답이 없어 다른 단서가 없다.
  if (LStatus < 200) or (LStatus >= 300) then
  begin
    raise ESCJsonRpcTransportError.CreateFmt('%s 가 알림에 HTTP %d 로 답했습니다.',
      [FUrl, LStatus]);
  end;
end;

procedure TSCJsonRpcHttpTransport.SetBearer(const AToken: string);
begin
  if (AToken = '') then
  begin
    // 값이 빈 헤더는 Execute 가 싣지 않는다 — 떼는 길이다(TSCHttpHeaders 에 Remove 가 없다).
    SetHeader('Authorization', '');

    Exit;
  end;

  SetHeader('Authorization', 'Bearer ' + AToken);
end;

procedure TSCJsonRpcHttpTransport.SetHeader(const AName, AValue: string);
begin
  FLock.Enter;
  try
    FHeaders.SetValue(AName, AValue);
  finally
    FLock.Leave;
  end;
end;

procedure TSCJsonRpcHttpTransport.SetOnInbound(const AProc: TSCJsonRpcInboundProc);
begin
  // HTTP 는 서버가 먼저 말을 걸 수 없어 이 콜백이 불릴 일이 없다. 그래도 보관은 한다 —
  // SSE 를 얹은 파생 전송이 이 자리를 그대로 쓴다.
  FOnInbound := AProc;
end;

{$ENDREGION}

end.
