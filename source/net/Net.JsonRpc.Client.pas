/// <summary>
///   범용 JSON-RPC 2.0 클라이언트 — 전송(transport) 비의존 계층.
/// </summary>
/// <remarks>
///   요청/응답·알림·배치·오류 객체·표준 오류코드를 규격대로 다룬다. 실제 바이트를
///   나르는 일은 <see cref="IJsonRpcTransport"/> 가 맡으므로 이 유닛은 HTTP 도
///   소켓도 파이프도 모른다. HTTP 전송은 <c>[[Net.JsonRpc.Http]]</c> 에 있다.
///   <para>주의: <b>응답이 요청 순서대로 온다고 가정하지 않는다.</b> 단건이든 배치든
///   <c>id</c> 로 짝을 맞춘다 — 규격이 순서를 보장하지 않고(§6), 실제로 뒤섞어 보내는
///   서버가 있다.</para>
///   <para>주의: <b>「id 가 null」과 「id 키가 없음」은 다른 것이다.</b> 알림은 <b>키가
///   없는</b> 쪽뿐이고, 오류 응답의 <c>"id":null</c> 은 「서버가 어느 요청인지 알아내지
///   못했다」는 뜻이다(§5). 이 클라이언트는 그 응답을 <b>짝이 맞는 것으로</b> 받아들인다 —
///   버리면 호출자가 영영 답을 못 받는다.</para>
///   <para>주의: <b>서버 오류와 전송 오류는 다른 것이다.</b> 서버가 <c>error</c> 객체로 답한
///   것은 <b>정상적인 왕복</b>이라 예외가 아니다(<see cref="IJsonRpcResponse.IsError"/> 로
///   본다). 연결이 끊기거나 시간이 다한 것만 예외다. 둘을 뭉치면 「서버가 -32601 로
///   답했다」와 「서버가 죽었다」를 호출자가 구별하지 못한다.</para>
///   <para>주의: JSON 은 <b><c>System.JsonDataObjects</c></b> 이다. RTL <c>System.JSON</c> 은 비 ASCII 를 전부
///   <c>\uXXXX</c> 로 부풀려 한글 한 글자가 여섯 자가 된다.</para>
///   <para>주의: <b>비동기 완료는 워커 스레드에서 온다.</b> 기본값
///   (<see cref="TJsonRpcClient.MarshalCallbacks"/> = True)은 콜백을 메인 스레드로
///   넘기는데, 그 큐를 펌프하지 않는 콘솔·서비스 앱에서는 <b>콜백이 영영 실행되지
///   않는다</b> — 그런 앱은 이 값을 False 로 두거나 <see cref="IJsonRpcFuture"/> 를 쓴다
///   (Future 는 이벤트로 깨어나므로 펌프가 필요 없다).</para>
///   <para>주의: <b>해제한 뒤에 오는 콜백은 <c>TThread.RemoveQueuedEvents(nil)</c> 로 막을 수
///   없다</b> — 그 호출은 아무것도 지우지 않는다(RTL 판정이 nil 에서 늘 거짓이다).
///   그래서 「실행되지 않게」가 아니라 「실행돼도 아무것도 만지지 않게」 한다:
///   클라이언트가 생존 표식(<c>IAliveToken</c>)을 들고, 소멸자에서 내린다.</para>
/// </remarks>
/// <example>
///   <code>
///   var LClient := SCJsonRpcHttpClient('http://127.0.0.1:8080/rpc');
///   try
///     // 동기 — 이름 있는 인자
///     var LParams := TJsonObject.Create;
///     LParams.I['a'] := 2;
///     LParams.I['b'] := 3;
///     var LResp := LClient.Call('sum', LParams);        // LParams 는 여기서 해제된다
///     if LResp.IsError then
///       ShowMessage(LResp.ErrorText)
///     else
///       ShowMessage(LResp.ResultText);
///
///     // 알림 — 응답 없음
///     LClient.Notify('log.write');
///
///     // 배치 — id 로 짝을 맞춰 요청 순서대로 돌아온다
///     var LBatch := LClient.NewBatch;
///     LBatch.Add('ping');
///     LBatch.Add('version');
///     for var LItem in LBatch.Send do
///     begin
///       if Assigned(LItem.Response) then
///         Memo1.Lines.Add(LItem.Method + ' = ' + LItem.Response.ResultText);
///     end;
///
///     // 비동기 — Future(펌프 불필요)
///     var LFuture := LClient.CallFuture('slow');
///     if LFuture.Wait(5000) then
///       Memo1.Lines.Add(LFuture.Response.ResultText);
///   finally
///     LClient.Free;
///   end;
///   </code>
/// </example>
unit Net.JsonRpc.Client;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  System.JsonDataObjects,
  System.Async;
{$ENDREGION}

const
  /// <summary>이 클라이언트가 말하는 규격 판번호.</summary>
  SC_JSONRPC_VERSION = '2.0';

  /// <summary>보낸 것이 올바른 JSON 이 아니다.</summary>
  SC_JSONRPC_PARSE_ERROR = -32700;
  /// <summary>JSON 이기는 한데 요청 객체가 아니다.</summary>
  SC_JSONRPC_INVALID_REQUEST = -32600;
  /// <summary>그런 메서드가 없다.</summary>
  SC_JSONRPC_METHOD_NOT_FOUND = -32601;
  /// <summary>인자가 규격에 맞지 않는다.</summary>
  SC_JSONRPC_INVALID_PARAMS = -32602;
  /// <summary>처리 도중 서버 쪽에서 난 오류.</summary>
  SC_JSONRPC_INTERNAL_ERROR = -32603;
  /// <summary>구현이 정의하는 서버 오류 구간의 아래끝(포함).</summary>
  SC_JSONRPC_SERVER_ERROR_MIN = -32099;
  /// <summary>구현이 정의하는 서버 오류 구간의 위끝(포함).</summary>
  SC_JSONRPC_SERVER_ERROR_MAX = -32000;

  /// <summary>왕복 하나에 주는 기본 제한 시간(밀리초).</summary>
  SC_JSONRPC_DEFAULT_TIMEOUT = 30000;

type
  /// <summary>이 클라이언트가 내는 모든 예외의 뿌리.</summary>
  /// <remarks>
  ///   주의: 서버가 <c>error</c> 객체로 답한 것은 <b>여기에 오지 않는다</b> — 그것은 정상적인
  ///   왕복이라 <see cref="IJsonRpcResponse"/> 로 돌아온다.
  ///   <see cref="IJsonRpcResponse.RaiseOnError"/> 를 부를 때만 예외가 된다.
  /// </remarks>
  EJsonRpcClientError = class(Exception);

  /// <summary>바이트를 나르지 못했다 — 연결 실패·HTTP 오류·채널 끊김.</summary>
  EJsonRpcTransportError = class(EJsonRpcClientError);

  /// <summary>제한 시간 안에 답이 오지 않았다.</summary>
  EJsonRpcTimeoutError = class(EJsonRpcClientError);

  /// <summary>답은 왔는데 JSON-RPC 2.0 규격에 맞지 않는다(파싱 실패 포함).</summary>
  EJsonRpcProtocolError = class(EJsonRpcClientError);

  /// <summary>호출자가 취소해 결과를 버렸다.</summary>
  EJsonRpcCancelledError = class(EJsonRpcClientError);

  /// <summary>서버가 <c>error</c> 객체로 답했다.</summary>
  /// <remarks>
  ///   주의: 이 예외는 <see cref="IJsonRpcResponse.RaiseOnError"/> 나
  ///   <see cref="IJsonRpcFuture.Value"/> 를 부를 때만 난다. 호출 자체는 던지지 않는다.
  /// </remarks>
  EJsonRpcServerError = class(EJsonRpcClientError)
  strict private
    FCode: Integer;
    FData: string;
  public
    /// <summary>서버가 보낸 오류 객체로 예외를 만듭니다.</summary>
    /// <param name="ACode">JSON-RPC 오류 코드.</param>
    /// <param name="AMessage">서버가 보낸 사람이 읽을 메시지.</param>
    /// <param name="AData">서버가 보낸 <c>error.data</c> 의 JSON 표현. 없으면 빈 문자열.</param>
    constructor Create(const ACode: Integer; const AMessage: string; const AData: string = '');

    /// <summary>서버가 보낸 JSON-RPC 오류 코드.</summary>
    property Code: Integer read FCode;
    /// <summary><c>error.data</c> 의 JSON 표현. 없으면 빈 문자열.</summary>
    property Data: string read FData;
  end;

  /// <summary>요청 식별자의 갈래.</summary>
  TJsonRpcIdKind = (
    rikNone,
    rikNumber,
    rikString
  );

  /// <summary>JSON-RPC 요청 식별자. 숫자·문자열 양쪽을 담는다.</summary>
  /// <remarks>
  ///   주의: <c>rikNone</c> 은 두 가지를 뜻한다 — 요청에서는 <b>알림</b>(id 키를 싣지 않는다),
  ///   응답에서는 <b><c>"id":null</c></b>(서버가 어느 요청인지 알아내지 못했다).
  /// </remarks>
  TJsonRpcId = record
  public
    /// <summary>담고 있는 값의 갈래.</summary>
    Kind: TJsonRpcIdKind;
    /// <summary><c>rikNumber</c> 일 때의 값.</summary>
    Num: Int64;
    /// <summary><c>rikString</c> 일 때의 값.</summary>
    Text: string;

    /// <summary>숫자 식별자를 만듭니다.</summary>
    /// <param name="AValue">실을 정수.</param>
    /// <returns>만들어진 식별자.</returns>
    class function FromNumber(const AValue: Int64): TJsonRpcId; static;

    /// <summary>문자열 식별자를 만듭니다.</summary>
    /// <param name="AValue">실을 문자열.</param>
    /// <returns>만들어진 식별자.</returns>
    class function FromText(const AValue: string): TJsonRpcId; static;

    /// <summary>「식별자 없음」을 만듭니다(알림 또는 <c>"id":null</c>).</summary>
    /// <returns>빈 식별자.</returns>
    class function None: TJsonRpcId; static;

    /// <summary>JSON 객체의 <c>id</c> 를 형 그대로 읽어 옵니다.</summary>
    /// <param name="AObj">읽을 객체. nil 이어도 됩니다.</param>
    /// <returns>읽어 낸 식별자. 키가 없거나 <c>null</c> 이면 <c>rikNone</c>.</returns>
    class function ReadFrom(const AObj: TJsonObject): TJsonRpcId; static;

    /// <summary>식별자가 비어 있는지 봅니다.</summary>
    /// <returns>비어 있으면 True.</returns>
    function  IsNone: Boolean;

    /// <summary>사전 키로 쓸 수 있는 문자열을 돌려줍니다.</summary>
    /// <returns>갈래까지 섞은 키. 숫자 1 과 문자열 "1" 이 서로 다른 키가 됩니다.</returns>
    /// <remarks>
    ///   주의: 갈래를 섞지 않으면 숫자 <c>1</c> 과 문자열 <c>"1"</c> 이 같은 키가 되어,
    ///   둘을 함께 보낸 배치에서 엉뚱한 응답이 짝지어진다.
    /// </remarks>
    function  Key: string;

    /// <summary>다른 식별자와 같은지 봅니다.</summary>
    /// <param name="AOther">견줄 식별자.</param>
    /// <returns>갈래와 값이 모두 같으면 True.</returns>
    function  Matches(const AOther: TJsonRpcId): Boolean;

    /// <summary>사람이 읽을 표기를 돌려줍니다(로그용).</summary>
    /// <returns>숫자면 그 숫자, 문자열이면 따옴표를 두른 글, 없으면 <c>null</c>.</returns>
    function  ToString: string;

    /// <summary>JSON 객체에 <c>id</c> 를 형 그대로 싣습니다.</summary>
    /// <param name="AObj">채울 객체.</param>
    /// <remarks>주의: <c>rikNone</c> 이면 <b>키를 아예 넣지 않는다</b> — 그것이 알림이다.</remarks>
    procedure WriteTo(const AObj: TJsonObject);
  end;

  /// <summary>왕복이 실패한 까닭의 갈래.</summary>
  TJsonRpcFailureKind = (
    rfkNone,
    rfkTransport,
    rfkTimeout,
    rfkProtocol,
    rfkCancelled
  );

  /// <summary>실패 갈래를 한글 낱말로 바꾸는 헬퍼이다.</summary>
  TJsonRpcFailureKindHelper = record helper for TJsonRpcFailureKind
  public
    /// <summary>갈래를 사람이 읽을 한 낱말로 바꿉니다.</summary>
    /// <returns>한글 낱말.</returns>
    function ToString: string;
  end;

  /// <summary>비동기 왕복이 실패했을 때 전해지는 사유.</summary>
  /// <remarks>
  ///   주의: 예외 <b>객체</b>가 아니라 값이다 — 콜백이 나중에 실행될 때 예외 인스턴스가 이미
  ///   해제돼 있을 걱정을 없애려고 갈래와 글만 옮겨 담는다.
  /// </remarks>
  TJsonRpcFailure = record
  public
    /// <summary>실패한 까닭의 갈래. <c>rfkNone</c> 이면 실패가 아니다.</summary>
    Kind: TJsonRpcFailureKind;
    /// <summary>사람이 읽을 설명.</summary>
    Text: string;

    /// <summary>「실패 아님」을 만듭니다.</summary>
    /// <returns>빈 사유.</returns>
    class function None: TJsonRpcFailure; static;

    /// <summary>갈래와 설명으로 사유를 만듭니다.</summary>
    /// <param name="AKind">실패 갈래.</param>
    /// <param name="AText">사람이 읽을 설명.</param>
    /// <returns>만들어진 사유.</returns>
    class function Make(const AKind: TJsonRpcFailureKind; const AText: string): TJsonRpcFailure; static;

    /// <summary>실패인지 봅니다.</summary>
    /// <returns><c>rfkNone</c> 이 아니면 True.</returns>
    function  IsFailure: Boolean;

    /// <summary>실패라면 갈래에 맞는 예외를 던집니다.</summary>
    /// <exception cref="EJsonRpcTransportError">전송 실패일 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 규격에 맞지 않을 때.</exception>
    /// <exception cref="EJsonRpcCancelledError">호출자가 취소했을 때.</exception>
    procedure RaiseIf;
  end;

  /// <summary>서버가 먼저 보내온 메시지(알림·서버→클라 요청)를 올려 줄 때 부르는 콜백.</summary>
  /// <remarks>주의: 부르는 스레드는 전송 계층이 정한다 — VCL 을 직접 만지지 않는다.</remarks>
  TJsonRpcInboundProc = reference to procedure(const AMessageJson: string);

  /// <summary>JSON-RPC 메시지를 실제로 나르는 채널.</summary>
  /// <remarks>
  ///   주의: 구현이 해야 할 일은 <b>바이트를 옮기는 것뿐</b>이다. 봉투를 해석하거나 id 를 짝
  ///   맞추지 않는다 — 그것은 <see cref="TJsonRpcClient"/> 가 한다.
  ///   <para>주의: <b>실패는 예외로 알린다</b> — 나르지 못했으면
  ///   <see cref="EJsonRpcTransportError"/>, 시간이 다했으면
  ///   <see cref="EJsonRpcTimeoutError"/> 를 던진다. 빈 문자열은 「응답이 없다」는
  ///   <b>정상</b>이지 실패가 아니다(알림만 보낸 배치가 그렇다).</para>
  ///   <para>주의: <b>여러 스레드가 동시에 부른다</b>고 보고 만들 것. 클라이언트는 비동기
  ///   호출마다 워커를 띄워 이 인터페이스를 부른다.</para>
  ///   <para>WebSocket·파이프·stdio 처럼 양방향인 채널은 <see cref="Roundtrip"/> 안에서
  ///   짝이 맞는 답이 올 때까지 읽고, 그 사이에 온 서버발 메시지는
  ///   <see cref="SetOnInbound"/> 로 받은 콜백에 넘기면 된다.</para>
  /// </remarks>
  IJsonRpcTransport = interface
    ['{1B5A9E34-7C62-4D08-9F41-3A6E2D7B85C0}']
    /// <summary><see cref="Endpoint"/> 의 게터.</summary>
    function  GetEndpoint: string;
    /// <summary><see cref="IsDuplex"/> 의 게터.</summary>
    function  GetIsDuplex: Boolean;

    /// <summary>채널을 닫습니다. 이미 닫혀 있으면 아무 일도 하지 않습니다.</summary>
    procedure Close;

    /// <summary>메시지 한 건을 보내고 응답 본문을 돌려줍니다.</summary>
    /// <param name="AMessageJson">보낼 요청 또는 배치 JSON.</param>
    /// <param name="ATimeoutMs">제한 시간(밀리초). 0 이하면 구현 기본값.</param>
    /// <returns>응답 JSON. 응답이 없으면 빈 문자열.</returns>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    function  Roundtrip(const AMessageJson: string; const ATimeoutMs: Integer): string;

    /// <summary>응답을 기다리지 않고 한 방향으로 보냅니다(알림).</summary>
    /// <param name="AMessageJson">보낼 알림 JSON.</param>
    /// <param name="ATimeoutMs">제한 시간(밀리초). 0 이하면 구현 기본값.</param>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    procedure SendOneWay(const AMessageJson: string; const ATimeoutMs: Integer);

    /// <summary>서버가 먼저 보내오는 메시지를 받을 콜백을 답니다.</summary>
    /// <param name="AProc">받을 콜백. nil 이면 뗍니다.</param>
    /// <remarks>주의: 단방향(요청/응답) 채널은 이것을 무시해도 된다.</remarks>
    procedure SetOnInbound(const AProc: TJsonRpcInboundProc);

    /// <summary>사람이 읽을 종단점 이름. 로그·오류 메시지에 쓴다.</summary>
    property Endpoint: string read GetEndpoint;
    /// <summary>양방향 채널인지. WebSocket·파이프·stdio 가 True.</summary>
    property IsDuplex: Boolean read GetIsDuplex;
  end;

  /// <summary>응답 한 건.</summary>
  /// <remarks>
  ///   주의: <see cref="ResultObject"/>·<see cref="ResultArray"/> 가 돌려주는 것은
  ///   <b>빌려 주는 참조</b>다 — 이 응답이 살아 있는 동안만 쓸 수 있고 해제하면 안 된다.
  ///   더 오래 들고 있어야 하면 <c>Clone</c> 한다.
  /// </remarks>
  IJsonRpcResponse = interface
    ['{4E7C0B91-2D58-4A36-8C7F-91B3E5D26A47}']
    /// <summary><see cref="ErrorCode"/> 의 게터.</summary>
    function  GetErrorCode: Integer;
    /// <summary><see cref="ErrorData"/> 의 게터.</summary>
    function  GetErrorData: string;
    /// <summary><see cref="ErrorText"/> 의 게터.</summary>
    function  GetErrorText: string;
    /// <summary><see cref="Id"/> 의 게터.</summary>
    function  GetId: TJsonRpcId;
    /// <summary><see cref="IsError"/> 의 게터.</summary>
    function  GetIsError: Boolean;
    /// <summary><see cref="RawJson"/> 의 게터.</summary>
    function  GetRawJson: string;

    /// <summary><c>result</c> 키가 실려 있는지 봅니다.</summary>
    /// <returns>있으면 True. 오류 응답이면 False.</returns>
    function  HasResult: Boolean;

    /// <summary>오류 응답이면 예외를 던지고, 아니면 자기 자신을 돌려줍니다.</summary>
    /// <returns>자기 자신. <c>Call(...).RaiseOnError.ResultText</c> 처럼 이어 쓸 수 있습니다.</returns>
    /// <exception cref="EJsonRpcServerError">서버가 <c>error</c> 로 답했을 때.</exception>
    function  RaiseOnError: IJsonRpcResponse;

    /// <summary><c>result</c> 를 배열로 봅니다.</summary>
    /// <returns>배열이 아니면 nil. <b>빌려 주는 참조라 해제하지 않습니다.</b></returns>
    function  ResultArray: TJsonArray;

    /// <summary><c>result</c> 를 참거짓으로 봅니다.</summary>
    /// <param name="ADefault">없거나 형이 맞지 않을 때 돌려줄 값.</param>
    /// <returns>읽어 낸 값.</returns>
    function  ResultBool(const ADefault: Boolean = False): Boolean;

    /// <summary><c>result</c> 를 실수로 봅니다.</summary>
    /// <param name="ADefault">없거나 형이 맞지 않을 때 돌려줄 값.</param>
    /// <returns>읽어 낸 값.</returns>
    function  ResultFloat(const ADefault: Double = 0): Double;

    /// <summary><c>result</c> 를 정수로 봅니다.</summary>
    /// <param name="ADefault">없거나 형이 맞지 않을 때 돌려줄 값.</param>
    /// <returns>읽어 낸 값.</returns>
    function  ResultInt(const ADefault: Int64 = 0): Int64;

    /// <summary><c>result</c> 를 JSON 표기 그대로 돌려줍니다.</summary>
    /// <returns><c>result</c> 의 JSON 텍스트. 없으면 빈 문자열.</returns>
    function  ResultJson: string;

    /// <summary><c>result</c> 를 객체로 봅니다.</summary>
    /// <returns>객체가 아니면 nil. <b>빌려 주는 참조라 해제하지 않습니다.</b></returns>
    function  ResultObject: TJsonObject;

    /// <summary><c>result</c> 를 문자열로 봅니다.</summary>
    /// <returns>문자열 표현. 객체·배열이면 빈 문자열.</returns>
    function  ResultText: string;

    /// <summary>오류 코드. 오류 응답이 아니면 0.</summary>
    property ErrorCode: Integer read GetErrorCode;
    /// <summary><c>error.data</c> 의 JSON 표현. 없으면 빈 문자열.</summary>
    property ErrorData: string read GetErrorData;
    /// <summary>사람이 읽을 오류 메시지. 오류 응답이 아니면 빈 문자열.</summary>
    property ErrorText: string read GetErrorText;
    /// <summary>이 응답이 답하는 요청의 식별자.</summary>
    property Id: TJsonRpcId read GetId;
    /// <summary>서버가 <c>error</c> 로 답했는지.</summary>
    property IsError: Boolean read GetIsError;
    /// <summary>받은 응답 객체의 JSON 원문.</summary>
    property RawJson: string read GetRawJson;
  end;

  /// <summary>배치에 넣은 요청 하나와 그에 짝지어진 응답.</summary>
  TJsonRpcBatchItem = record
  public
    /// <summary>이 요청에 붙인 식별자.</summary>
    Id: TJsonRpcId;
    /// <summary>부른 메서드 이름.</summary>
    Method: string;
    /// <summary>짝지어진 응답. <b>서버가 그 id 에 답하지 않았으면 nil</b>.</summary>
    Response: IJsonRpcResponse;
  end;

  /// <summary>한 번에 묶어 보낼 요청 꾸러미.</summary>
  /// <remarks>
  ///   주의: 배치는 <b>요청과 알림을 섞어</b> 담을 수 있다. 알림에는 id 가 없으므로 응답도
  ///   없고, <see cref="Send"/> 의 결과에도 들어가지 않는다.
  ///   <para>주의: <b>전부 알림이면 서버는 아무것도 돌려주지 않는다</b>(§6). 그때
  ///   <see cref="Send"/> 는 빈 배열을 돌려주며, 그것은 실패가 아니다.</para>
  /// </remarks>
  IJsonRpcBatch = interface
    ['{9A2F6C13-8B47-4E05-A1D9-6C38F04B7E25}']
    /// <summary>인자 없는 요청을 담습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <returns>이 요청에 붙은 식별자.</returns>
    function  Add(const AMethod: string): TJsonRpcId; overload;

    /// <summary>이름 있는 인자로 요청을 담습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어가 여기서 해제됩니다.</b></param>
    /// <returns>이 요청에 붙은 식별자.</returns>
    function  Add(const AMethod: string; const AParams: TJsonObject): TJsonRpcId; overload;

    /// <summary>위치 인자로 요청을 담습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 배열. <b>소유권이 넘어가 여기서 해제됩니다.</b></param>
    /// <returns>이 요청에 붙은 식별자.</returns>
    function  Add(const AMethod: string; const AParams: TJsonArray): TJsonRpcId; overload;

    /// <summary>인자 없는 알림을 담습니다.</summary>
    /// <param name="AMethod">알릴 메서드 이름.</param>
    procedure AddNotification(const AMethod: string); overload;

    /// <summary>이름 있는 인자로 알림을 담습니다.</summary>
    /// <param name="AMethod">알릴 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어가 여기서 해제됩니다.</b></param>
    procedure AddNotification(const AMethod: string; const AParams: TJsonObject); overload;

    /// <summary>담긴 메시지 수(요청 + 알림).</summary>
    /// <returns>메시지 수.</returns>
    function  Count: Integer;

    /// <summary>꾸러미를 보내고 응답을 요청 순서대로 짝지어 돌려줍니다.</summary>
    /// <param name="ATimeoutMs">제한 시간(밀리초). 0 이하면 클라이언트 기본값.</param>
    /// <returns>
    ///   담은 <b>요청</b>의 수만큼, <b>담은 순서대로</b>. 서버가 그 id 에 답하지 않았으면
    ///   그 자리의 <c>Response</c> 는 nil 입니다. 전부 알림이었으면 빈 배열입니다.
    /// </returns>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 배열이 아닐 때.</exception>
    /// <remarks>
    ///   주의: <b>서버가 보낸 차례대로 돌려주지 않는다</b> — id 로 짝을 맞춰 <b>담은 차례</b>로
    ///   늘어놓는다. 규격이 순서를 보장하지 않기 때문이다(§6).
    /// </remarks>
    function  Send(const ATimeoutMs: Integer = 0): TArray<TJsonRpcBatchItem>;

    /// <summary>지금까지 담은 것을 JSON 배열 문자열로 돌려줍니다(로그·디버깅용).</summary>
    /// <returns>JSON 배열 텍스트.</returns>
    function  ToJson: string;
  end;

  /// <summary>비동기 호출이 끝났을 때 부르는 콜백.</summary>
  /// <remarks>
  ///   주의: <c>AResponse</c> 는 <b>왕복이 성공했을 때만</b> Assigned 다. 실패하면 nil 이고
  ///   <c>AFailure</c> 가 채워진다. 서버가 <c>error</c> 로 답한 것은 <b>성공한 왕복</b>이라
  ///   <c>AResponse.IsError</c> 로 온다.
  /// </remarks>
  TJsonRpcReplyProc = reference to procedure(const AResponse: IJsonRpcResponse;
    const AFailure: TJsonRpcFailure);

  /// <summary>아직 오지 않은 응답을 나타내는 손잡이.</summary>
  /// <remarks>
  ///   주의: <see cref="Wait"/> 는 <b>이벤트로 깨어난다</b> — 메인 스레드 큐를 펌프하지 않는
  ///   콘솔·서비스 앱에서도 동작한다. 콜백(<see cref="TJsonRpcReplyProc"/>)과 달리
  ///   <c>MarshalCallbacks</c> 의 영향을 받지 않는다.
  /// </remarks>
  IJsonRpcFuture = interface
    ['{6D41B8E7-05C3-4A92-B73E-2F8A1C609D54}']
    /// <summary><see cref="Failure"/> 의 게터.</summary>
    function  GetFailure: TJsonRpcFailure;
    /// <summary><see cref="IsDone"/> 의 게터.</summary>
    function  GetIsDone: Boolean;
    /// <summary><see cref="Response"/> 의 게터.</summary>
    function  GetResponse: IJsonRpcResponse;

    /// <summary>결과를 버립니다.</summary>
    /// <remarks>
    ///   주의: <b>협력형이다</b> — 이미 나간 요청을 서버에서 되돌리지는 못한다. 아직 오지
    ///   않았으면 결과를 버리고 콜백을 부르지 않으며, <see cref="Wait"/> 가 곧바로
    ///   깨어난다. 이미 끝났으면 아무 일도 하지 않는다.
    /// </remarks>
    procedure Cancel;

    /// <summary>끝날 때까지 기다린 뒤 응답을 돌려줍니다.</summary>
    /// <param name="ATimeoutMs">기다릴 시간(밀리초). 음수면 무한정.</param>
    /// <returns>서버가 보낸 응답(오류 응답일 수도 있습니다).</returns>
    /// <exception cref="EJsonRpcTimeoutError">기다리는 동안 끝나지 않았을 때.</exception>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 규격에 맞지 않을 때.</exception>
    /// <exception cref="EJsonRpcCancelledError">취소됐을 때.</exception>
    function  Value(const ATimeoutMs: Integer = -1): IJsonRpcResponse;

    /// <summary>끝날 때까지 기다립니다.</summary>
    /// <param name="ATimeoutMs">기다릴 시간(밀리초). 음수면 무한정.</param>
    /// <returns>끝났으면 True, 시간이 다했으면 False.</returns>
    function  Wait(const ATimeoutMs: Integer = -1): Boolean;

    /// <summary>실패 사유. 성공했으면 <c>rfkNone</c>.</summary>
    property Failure: TJsonRpcFailure read GetFailure;
    /// <summary>끝났는지(성공·실패·취소 모두 포함).</summary>
    property IsDone: Boolean read GetIsDone;
    /// <summary>받은 응답. 아직이거나 실패했으면 nil.</summary>
    property Response: IJsonRpcResponse read GetResponse;
  end;

  /// <summary>범용 JSON-RPC 2.0 클라이언트.</summary>
  /// <remarks>
  ///   주의: <b>전송을 소유하지 않는다</b> — 참조 카운트로 붙잡을 뿐이다. 한 전송을 여러
  ///   클라이언트가 나눠 써도 된다.
  ///   <para>주의: <b>여러 스레드가 동시에 불러도 된다.</b> 식별자 발급은
  ///   <c>TInterlocked</c> 로 하고, 짝 맞추기는 호출마다 지역에서 끝난다.</para>
  /// </remarks>
  TJsonRpcClient = class
  private
    FAlive: IAliveToken;
    FIdPrefix: string;
    FIdSeq: Integer;
    FMarshalCallbacks: Boolean;
    FTimeoutMs: Integer;
    FTransport: IJsonRpcTransport;
    FUseStringIds: Boolean;

    FOnServerMessage: TJsonRpcInboundProc;
    function  EffectiveTimeout(const ATimeoutMs: Integer): Integer;
    function  InboundProc: TJsonRpcInboundProc;
    procedure SendRequestAsync(const AMethod: string; const AParamsObj: TJsonObject;
      const AParamsArr: TJsonArray; const AFuture: IInterface);
    function  StartCall(const AMethod: string; const AParamsObj: TJsonObject;
      const AParamsArr: TJsonArray; const AOnReply: TJsonRpcReplyProc): IJsonRpcFuture;
  public
    /// <summary>전송을 물려 클라이언트를 만듭니다.</summary>
    /// <param name="ATransport">메시지를 나를 채널. nil 이면 예외입니다.</param>
    /// <exception cref="EJsonRpcTransportError">전송이 nil 일 때.</exception>
    constructor Create(const ATransport: IJsonRpcTransport);
    destructor  Destroy; override;

    /// <summary>인자 없이 메서드를 부르고 답을 기다립니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <returns>서버가 보낸 응답(오류 응답일 수도 있습니다).</returns>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 규격에 맞지 않을 때.</exception>
    /// <remarks>
    ///   주의: <b>왕복은 워커 스레드가 하고 이쪽은 <see cref="TimeoutMs"/> 만큼만 기다린다.</b>
    ///   전송 계층의 제한 시간을 믿지 않으려는 것이다 — <c>sc_http.dll</c> 은
    ///   recv 제한 시간을 400ms 로 줘도 2.5초 걸리는 응답을 <b>그대로 돌려준다</b>.
    ///   전송에만 맡기면 「제한 시간이 있는데 안 걸리는」 가짜 안전장치가 된다.
    ///   <para>주의: 마감시한이 지나도 <b>워커는 계속 돈다</b> — 이미 나간 요청을 되돌릴 수는
    ///   없다. 결과를 버릴 뿐이고, 그동안 다음 호출이 전송 잠금을 기다릴 수 있다.</para>
    ///   <para>주의: <b>메인 스레드에서 불러도 교착하지 않는다</b> — 기다림이 이벤트이지
    ///   메인 큐가 아니다.</para>
    /// </remarks>
    function  Call(const AMethod: string): IJsonRpcResponse; overload;

    /// <summary>이름 있는 인자로 메서드를 부르고 답을 기다립니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어가 이 호출이 해제합니다.</b></param>
    /// <returns>서버가 보낸 응답(오류 응답일 수도 있습니다).</returns>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 규격에 맞지 않을 때.</exception>
    /// <remarks>
    ///   주의: <b>예외가 나도 <c>AParams</c> 는 해제된다.</b> 그렇지 않으면 전송이 실패할
    ///   때마다 조용히 샌다.
    /// </remarks>
    function  Call(const AMethod: string; const AParams: TJsonObject): IJsonRpcResponse; overload;

    /// <summary>위치 인자로 메서드를 부르고 답을 기다립니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 배열. <b>소유권이 넘어가 이 호출이 해제합니다.</b></param>
    /// <returns>서버가 보낸 응답(오류 응답일 수도 있습니다).</returns>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <exception cref="EJsonRpcTimeoutError">제한 시간을 넘겼을 때.</exception>
    /// <exception cref="EJsonRpcProtocolError">응답이 규격에 맞지 않을 때.</exception>
    function  Call(const AMethod: string; const AParams: TJsonArray): IJsonRpcResponse; overload;

    /// <summary>인자 없이 메서드를 부르고 결과를 콜백으로 받습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AOnReply">완료 콜백. nil 이면 예외입니다.</param>
    /// <exception cref="EJsonRpcClientError">콜백이 nil 일 때.</exception>
    procedure CallAsync(const AMethod: string; const AOnReply: TJsonRpcReplyProc); overload;

    /// <summary>이름 있는 인자로 메서드를 부르고 결과를 콜백으로 받습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어갑니다.</b></param>
    /// <param name="AOnReply">완료 콜백. nil 이면 예외입니다.</param>
    /// <exception cref="EJsonRpcClientError">콜백이 nil 일 때.</exception>
    /// <remarks>
    ///   주의: <b>콜백은 이 클라이언트가 해제된 뒤에 도착할 수 있다.</b> 기본값
    ///   (<see cref="MarshalCallbacks"/> = True)에서는 생존 표식이 그 실행을 막지만,
    ///   False 로 두면 <b>워커 스레드에서 곧바로</b> 불린다 — 그때 폼이나 컨트롤을
    ///   만지지 말 것.
    /// </remarks>
    procedure CallAsync(const AMethod: string; const AParams: TJsonObject;
      const AOnReply: TJsonRpcReplyProc); overload;

    /// <summary>인자 없이 메서드를 부르고 손잡이를 돌려받습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <returns>결과를 기다릴 수 있는 손잡이.</returns>
    function  CallFuture(const AMethod: string): IJsonRpcFuture; overload;

    /// <summary>이름 있는 인자로 메서드를 부르고 손잡이를 돌려받습니다.</summary>
    /// <param name="AMethod">부를 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어갑니다.</b></param>
    /// <returns>결과를 기다릴 수 있는 손잡이.</returns>
    function  CallFuture(const AMethod: string; const AParams: TJsonObject): IJsonRpcFuture; overload;

    /// <summary>빈 배치 꾸러미를 만듭니다.</summary>
    /// <returns>요청·알림을 담을 꾸러미.</returns>
    function  NewBatch: IJsonRpcBatch;

    /// <summary>다음 요청 식별자를 발급합니다.</summary>
    /// <returns><see cref="UseStringIds"/> 에 따라 숫자 또는 문자열 식별자.</returns>
    function  NewId: TJsonRpcId;

    /// <summary>인자 없이 알림을 보냅니다.</summary>
    /// <param name="AMethod">알릴 메서드 이름.</param>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    /// <remarks>주의: 알림에는 <b>응답이 없다</b> — 서버가 그 이름을 모르더라도 알 길이 없다.</remarks>
    procedure Notify(const AMethod: string); overload;

    /// <summary>이름 있는 인자로 알림을 보냅니다.</summary>
    /// <param name="AMethod">알릴 메서드 이름.</param>
    /// <param name="AParams">인자 객체. <b>소유권이 넘어갑니다.</b></param>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    procedure Notify(const AMethod: string; const AParams: TJsonObject); overload;

    /// <summary>위치 인자로 알림을 보냅니다.</summary>
    /// <param name="AMethod">알릴 메서드 이름.</param>
    /// <param name="AParams">인자 배열. <b>소유권이 넘어갑니다.</b></param>
    /// <exception cref="EJsonRpcTransportError">나르지 못했을 때.</exception>
    procedure Notify(const AMethod: string; const AParams: TJsonArray); overload;

    /// <summary>문자열 식별자에 붙일 앞머리. 기본 <c>'sc'</c>.</summary>
    property IdPrefix: string read FIdPrefix write FIdPrefix;
    /// <summary>비동기 콜백을 메인 스레드로 넘길지. 기본 True.</summary>
    /// <remarks>
    ///   주의: <b>메인 큐를 펌프하지 않는 앱에서는 False 로 둔다.</b> 콘솔·서비스에는
    ///   VCL 메시지 루프가 없어, True 로 두면 콜백이 <b>영영 실행되지 않는다</b>.
    ///   <see cref="IJsonRpcFuture"/> 는 이 값과 무관하게 동작한다.
    /// </remarks>
    property MarshalCallbacks: Boolean read FMarshalCallbacks write FMarshalCallbacks;
    /// <summary>왕복 하나에 주는 제한 시간(밀리초). 기본 30000.</summary>
    /// <remarks>
    ///   주의: <b>두 군데에 쓰인다</b> — 전송에 넘기기도 하고, <see cref="Call"/> 이 스스로
    ///   그만큼만 기다리기도 한다. 전송이 이 값을 무시해도 호출은 제때 돌아온다.
    ///   <para>주의: <see cref="CallFuture"/> 로 받은 손잡이에는 <b>적용되지 않는다</b> —
    ///   거기서는 <c>Wait</c>·<c>Value</c> 에 준 값이 마감시한이다.</para>
    /// </remarks>
    property TimeoutMs: Integer read FTimeoutMs write FTimeoutMs;
    /// <summary>메시지를 나르는 채널.</summary>
    property Transport: IJsonRpcTransport read FTransport;
    /// <summary>식별자를 문자열로 발급할지. 기본 False(숫자).</summary>
    /// <remarks>주의: 규격은 둘 다 허용한다. 서버 로그에서 눈에 띄게 하려면 문자열이 낫다.</remarks>
    property UseStringIds: Boolean read FUseStringIds write FUseStringIds;

    /// <summary>서버가 먼저 보내온 메시지(알림·서버→클라 요청)를 받을 자리.</summary>
    /// <remarks>주의: 부르는 스레드는 전송이 정한다 — 여기서 VCL 을 직접 만지지 않는다.</remarks>
    property OnServerMessage: TJsonRpcInboundProc read FOnServerMessage write FOnServerMessage;
  end;

/// <summary>요청 메시지 하나를 JSON 객체로 빚습니다.</summary>
/// <param name="AMethod">부를 메서드 이름.</param>
/// <param name="AId">붙일 식별자. <c>rikNone</c> 이면 알림이 됩니다.</param>
/// <param name="AParamsObj">이름 있는 인자. <b>소유권이 넘어갑니다.</b> nil 가능.</param>
/// <param name="AParamsArr">위치 인자. <b>소유권이 넘어갑니다.</b> nil 가능.</param>
/// <returns>만들어진 요청 객체. 호출자가 해제합니다.</returns>
/// <remarks>
///   주의: 인자는 <b>복사해</b> 싣고 원본은 해제한다 — 누가 소유하는지를 호출자가 고민하지
///   않게 하려는 것이다. 둘 다 주면 이름 있는 쪽이 이깁니다.
/// </remarks>
function SCJsonRpcBuildRequest(const AMethod: string; const AId: TJsonRpcId;
  const AParamsObj: TJsonObject = nil; const AParamsArr: TJsonArray = nil): TJsonObject;

implementation

{$REGION 'uses'}
uses
  System.JsonHelpers,
  System.Log;
{$ENDREGION}

const
  LOG_TAG = 'JSONRPC';

type
  /// <summary>완료를 통지받는 쪽. 워커가 이 통로로만 미래를 건드린다.</summary>
  IJsonRpcCompletable = interface
    ['{2C8D5F60-4B19-47AE-93C2-7D04A61E8B35}']
    procedure Complete(const AResponse: IJsonRpcResponse; const AFailure: TJsonRpcFailure);
  end;

  TJsonRpcResponseObj = class(TInterfacedObject, IJsonRpcResponse)
  strict private
    FNode: TJsonObject;
    function  ErrorNode: TJsonObject;
    function  GetErrorCode: Integer;
    function  GetErrorData: string;
    function  GetErrorText: string;
    function  GetId: TJsonRpcId;
    function  GetIsError: Boolean;
    function  GetRawJson: string;
    function  HasResult: Boolean;
    function  RaiseOnError: IJsonRpcResponse;
    function  ResultArray: TJsonArray;
    function  ResultBool(const ADefault: Boolean = False): Boolean;
    function  ResultFloat(const ADefault: Double = 0): Double;
    function  ResultInt(const ADefault: Int64 = 0): Int64;
    function  ResultJson: string;
    function  ResultObject: TJsonObject;
    function  ResultText: string;
  public
    constructor Create(const ANode: TJsonObject);
    destructor  Destroy; override;
  end;

  TJsonRpcFutureObj = class(TInterfacedObject, IJsonRpcFuture, IJsonRpcCompletable)
  strict private
    FAlive: IAliveToken;
    FCancelled: Integer;
    FDone: Integer;
    FEvent: TEvent;
    FFailure: TJsonRpcFailure;
    FLock: TCriticalSection;
    FMarshal: Boolean;
    FOnReply: TJsonRpcReplyProc;
    FResponse: IJsonRpcResponse;
    procedure Complete(const AResponse: IJsonRpcResponse; const AFailure: TJsonRpcFailure);
    procedure Cancel;
    procedure InvokeReply(const AResponse: IJsonRpcResponse; const AFailure: TJsonRpcFailure);
    function  GetFailure: TJsonRpcFailure;
    function  GetIsDone: Boolean;
    function  GetResponse: IJsonRpcResponse;
    function  Value(const ATimeoutMs: Integer = -1): IJsonRpcResponse;
    function  Wait(const ATimeoutMs: Integer = -1): Boolean;
  public
    constructor Create(const AOnReply: TJsonRpcReplyProc; const AAlive: IAliveToken;
      AMarshal: Boolean);
    destructor  Destroy; override;
  end;

  TJsonRpcBatchObj = class(TInterfacedObject, IJsonRpcBatch)
  strict private
    FClient: TJsonRpcClient;
    FItems: TList<TJsonRpcBatchItem>;
    FMessages: TJsonArray;
    function  Add(const AMethod: string): TJsonRpcId; overload;
    function  Add(const AMethod: string; const AParams: TJsonObject): TJsonRpcId; overload;
    function  Add(const AMethod: string; const AParams: TJsonArray): TJsonRpcId; overload;
    procedure AddNotification(const AMethod: string); overload;
    procedure AddNotification(const AMethod: string; const AParams: TJsonObject); overload;
    function  Count: Integer;
    function  Push(const AMethod: string; const AId: TJsonRpcId;
      const AParamsObj: TJsonObject; const AParamsArr: TJsonArray): TJsonRpcId;
    function  Send(const ATimeoutMs: Integer = 0): TArray<TJsonRpcBatchItem>;
    function  ToJson: string;
  public
    constructor Create(const AClient: TJsonRpcClient);
    destructor  Destroy; override;
  end;

{$REGION '자유 함수'}

function SCJsonRpcBuildRequest(const AMethod: string; const AId: TJsonRpcId;
  const AParamsObj: TJsonObject; const AParamsArr: TJsonArray): TJsonObject;
begin
  // 주의: 인자의 소유권은 <b>어떤 경로로 나가든</b> 여기서 끝난다. 예외 경로에서 빠뜨리면
  //   전송이 실패할 때마다 조용히 샌다 — 그래서 finally 로 묶는다.
  try
    Result := TJsonObject.Create;
    try
      Result.S['jsonrpc'] := SC_JSONRPC_VERSION;
      Result.S['method'] := AMethod;
      AId.WriteTo(Result);

      // 둘 다 왔으면 이름 있는 쪽이 이긴다 — 규격상 params 는 하나다.
      if Assigned(AParamsObj) then
      begin
        Result.O['params'].Assign(AParamsObj);
      end
      else
      if Assigned(AParamsArr) then
      begin
        Result.A['params'].Assign(AParamsArr);
      end;
    except
      FreeAndNil(Result);

      raise;
    end;
  finally
    AParamsObj.Free;
    AParamsArr.Free;
  end;
end;

/// 응답 객체 하나가 규격에 맞는지 보고 응답 인터페이스로 감싼다. ANode 는 소유권 이전.
function WrapResponseNode(const ANode: TJsonObject): IJsonRpcResponse;
begin
  var LHasResult := ANode.Contains('result');
  var LHasError := (ANode.Types['error'] = jdtObject);

  // 주의: result 와 error 는 <b>정확히 하나</b>여야 한다(§5). 둘 다 없으면 응답이 아니고,
  //   둘 다 있으면 어느 쪽을 믿어야 할지 알 수 없다 — 조용히 한쪽을 고르면 「성공했는데
  //   값이 비어 있다」처럼 원인에서 먼 자리에서 드러난다.
  if not LHasResult and not LHasError then
  begin
    ANode.Free;

    raise EJsonRpcProtocolError.Create('응답에 result 도 error 도 없습니다.');
  end;

  if LHasResult and LHasError then
  begin
    ANode.Free;

    raise EJsonRpcProtocolError.Create('응답에 result 와 error 가 함께 실려 있습니다.');
  end;

  Result := TJsonRpcResponseObj.Create(ANode);
end;

/// 서버가 보낸 메시지가 응답이 아니라 서버발 요청·알림인지 본다.
function IsServerOriginated(const ANode: TJsonObject): Boolean;
begin
  Result := (ANode.Types['method'] = jdtString);
end;

/// 응답 하나가 AId 에 답하는 것으로 받아들일 수 있는지 본다.
function IdAccepted(const AResponseId, ARequestId: TJsonRpcId; AIsError: Boolean): Boolean;
begin
  if AResponseId.Matches(ARequestId) then
  begin
    Exit(True);
  end;

  // 주의: 오류 응답의 "id":null 은 <b>짝이 맞는 것으로 받아들인다</b>. 규격은 요청을
  //   해석하지 못했을 때 id 를 null 로 실으라고 못박는데(§5), 그것을 버리면 호출자는
  //   영영 답을 받지 못하고 제한 시간까지 기다리게 된다.
  Result := AIsError and AResponseId.IsNone;
end;

function FailureFromException(E: Exception): TJsonRpcFailure;
begin
  if E is EJsonRpcTimeoutError then
  begin
    Exit(TJsonRpcFailure.Make(rfkTimeout, E.Message));
  end;

  if E is EJsonRpcProtocolError then
  begin
    Exit(TJsonRpcFailure.Make(rfkProtocol, E.Message));
  end;

  if E is EJsonRpcCancelledError then
  begin
    Exit(TJsonRpcFailure.Make(rfkCancelled, E.Message));
  end;

  if E is EJsonRpcTransportError then
  begin
    Exit(TJsonRpcFailure.Make(rfkTransport, E.Message));
  end;

  // 우리 갈래가 아닌 예외는 <b>무엇이었는지</b>를 함께 남긴다 — 사유가 값으로만 전해지므로
  // 클래스 이름을 잃으면 나중에 원인을 되짚을 단서가 없다.
  Result := TJsonRpcFailure.Make(rfkTransport, Format('%s: %s', [E.ClassName, E.Message]));
end;

/// 단건 요청의 답을 해석한다. 짝이 맞지 않는 것은 서버발 메시지로 돌린다.
function ParseSingleReply(const AReplyJson: string; const AId: TJsonRpcId;
  const AInbound: TJsonRpcInboundProc): IJsonRpcResponse;
begin
  if (Trim(AReplyJson) = '') then
  begin
    raise EJsonRpcProtocolError.CreateFmt('요청 %s 에 대한 응답이 비어 있습니다.',
      [AId.ToString]);
  end;

  // 주의: 파싱 실패가 정상 경로다 — 손으로 try..except 를 적지 않고 헬퍼를 쓴다.
  var LNode := TJsonHelper.TryParseObj(AReplyJson);
  if not Assigned(LNode) then
  begin
    var LArr := TJsonHelper.TryParseArr(AReplyJson);
    if not Assigned(LArr) then
    begin
      raise EJsonRpcProtocolError.Create('응답 JSON 을 해석하지 못했습니다.');
    end;

    // 단건을 보냈는데 배열이 왔다 — 그 안에서 내 id 를 찾는다(그래도 규격 위반은 아니다).
    try
      for var I := 0 to LArr.Count - 1 do
      begin
        if (LArr.Types[I] <> jdtObject) then
        begin
          Continue;
        end;

        var LItem := LArr.O[I];
        if IsServerOriginated(LItem) then
        begin
          if Assigned(AInbound) then
          begin
            AInbound(LItem.ToJSON);
          end;

          Continue;
        end;

        if IdAccepted(TJsonRpcId.ReadFrom(LItem), AId, LItem.Types['error'] = jdtObject) then
        begin
          Exit(WrapResponseNode(LItem.Clone));
        end;
      end;
    finally
      LArr.Free;
    end;

    raise EJsonRpcProtocolError.CreateFmt('배열 응답에 요청 %s 의 답이 없습니다.',
      [AId.ToString]);
  end;

  try
    if IsServerOriginated(LNode) then
    begin
      if Assigned(AInbound) then
      begin
        AInbound(LNode.ToJSON);
      end;

      raise EJsonRpcProtocolError.CreateFmt(
        '요청 %s 의 답 대신 서버발 메시지가 왔습니다.', [AId.ToString]);
    end;

    if not IdAccepted(TJsonRpcId.ReadFrom(LNode), AId, LNode.Types['error'] = jdtObject) then
    begin
      raise EJsonRpcProtocolError.CreateFmt('응답 id(%s)가 요청 id(%s)와 다릅니다.',
        [TJsonRpcId.ReadFrom(LNode).ToString, AId.ToString]);
    end;
  except
    LNode.Free;

    raise;
  end;

  Result := WrapResponseNode(LNode);
end;

{$ENDREGION}

{$REGION 'EJsonRpcServerError'}

constructor EJsonRpcServerError.Create(const ACode: Integer; const AMessage: string;
  const AData: string);
begin
  inherited Create(AMessage);

  FCode := ACode;
  FData := AData;
end;

{$ENDREGION}

{$REGION 'TJsonRpcId'}

class function TJsonRpcId.FromNumber(const AValue: Int64): TJsonRpcId;
begin
  Result.Kind := rikNumber;
  Result.Num := AValue;
  Result.Text := '';
end;

class function TJsonRpcId.FromText(const AValue: string): TJsonRpcId;
begin
  Result.Kind := rikString;
  Result.Num := 0;
  Result.Text := AValue;
end;

class function TJsonRpcId.None: TJsonRpcId;
begin
  Result.Kind := rikNone;
  Result.Num := 0;
  Result.Text := '';
end;

class function TJsonRpcId.ReadFrom(const AObj: TJsonObject): TJsonRpcId;
begin
  Result := TJsonRpcId.None;
  if not Assigned(AObj) or not AObj.Contains('id') then
  begin
    Exit;
  end;

  case AObj.Types['id'] of
    jdtString:
      begin
        Result := TJsonRpcId.FromText(AObj.S['id']);
      end;
    jdtInt, jdtLong, jdtULong:
      begin
        Result := TJsonRpcId.FromNumber(AObj.L['id']);
      end;
    jdtFloat:
      begin
        // 주의: 규격이 권하지 않는 실수 id. 그래도 서버가 보냈으면 받아 둔다 — 우리가 버리면
        //   호출자가 답을 못 받는다.
        Result := TJsonRpcId.FromNumber(Trunc(AObj.F['id']));
      end;
  end;

  // null·객체·배열이면 rikNone 그대로다 — 오류 응답의 "id":null 이 여기로 온다.
end;

function TJsonRpcId.IsNone: Boolean;
begin
  Result := (Kind = rikNone);
end;

function TJsonRpcId.Key: string;
begin
  case Kind of
    rikNumber:
      begin
        Result := 'n:' + IntToStr(Num);
      end;
    rikString:
      begin
        Result := 's:' + Text;
      end;
  else
    Result := '';
  end;
end;

function TJsonRpcId.Matches(const AOther: TJsonRpcId): Boolean;
begin
  if (Kind <> AOther.Kind) then
  begin
    Exit(False);
  end;

  case Kind of
    rikNumber:
      begin
        Result := (Num = AOther.Num);
      end;
    rikString:
      begin
        Result := (Text = AOther.Text);
      end;
  else
    Result := True;
  end;
end;

function TJsonRpcId.ToString: string;
begin
  case Kind of
    rikNumber:
      begin
        Result := IntToStr(Num);
      end;
    rikString:
      begin
        Result := '"' + Text + '"';
      end;
  else
    Result := 'null';
  end;
end;

procedure TJsonRpcId.WriteTo(const AObj: TJsonObject);
begin
  case Kind of
    rikNumber:
      begin
        AObj.L['id'] := Num;
      end;
    rikString:
      begin
        AObj.S['id'] := Text;
      end;
  end;

  // 주의: rikNone 은 키를 아예 넣지 않는다 — 그것이 알림이다. {"id":null} 은 알림이 아니다.
end;

{$ENDREGION}

{$REGION 'TJsonRpcFailureKindHelper'}

function TJsonRpcFailureKindHelper.ToString: string;
begin
  case Self of
    rfkTransport:
      begin
        Result := '전송 실패';
      end;
    rfkTimeout:
      begin
        Result := '시간 초과';
      end;
    rfkProtocol:
      begin
        Result := '규격 위반';
      end;
    rfkCancelled:
      begin
        Result := '취소됨';
      end;
  else
    Result := '정상';
  end;
end;

{$ENDREGION}

{$REGION 'TJsonRpcFailure'}

class function TJsonRpcFailure.None: TJsonRpcFailure;
begin
  Result.Kind := rfkNone;
  Result.Text := '';
end;

class function TJsonRpcFailure.Make(const AKind: TJsonRpcFailureKind;
  const AText: string): TJsonRpcFailure;
begin
  Result.Kind := AKind;
  Result.Text := AText;
end;

function TJsonRpcFailure.IsFailure: Boolean;
begin
  Result := (Kind <> rfkNone);
end;

procedure TJsonRpcFailure.RaiseIf;
begin
  case Kind of
    rfkTransport:
      begin
        raise EJsonRpcTransportError.Create(Text);
      end;
    rfkTimeout:
      begin
        raise EJsonRpcTimeoutError.Create(Text);
      end;
    rfkProtocol:
      begin
        raise EJsonRpcProtocolError.Create(Text);
      end;
    rfkCancelled:
      begin
        raise EJsonRpcCancelledError.Create(Text);
      end;
  end;
end;

{$ENDREGION}

{$REGION 'TJsonRpcResponseObj'}

constructor TJsonRpcResponseObj.Create(const ANode: TJsonObject);
begin
  inherited Create;

  FNode := ANode;
end;

destructor TJsonRpcResponseObj.Destroy;
begin
  FreeAndNil(FNode);

  inherited;
end;

function TJsonRpcResponseObj.ErrorNode: TJsonObject;
begin
  // 주의: O['error'] 를 그냥 읽으면 <b>키를 만들어 붙인다</b> — 읽기처럼 생겼는데 부작용이
  //   있다. 먼저 형을 묻는다.
  if (FNode.Types['error'] = jdtObject) then
  begin
    Result := FNode.O['error'];
  end
  else
  begin
    Result := nil;
  end;
end;

function TJsonRpcResponseObj.GetErrorCode: Integer;
begin
  Result := ErrorNode.Int('code', 0);
end;

function TJsonRpcResponseObj.GetErrorData: string;
begin
  Result := '';

  var LError := ErrorNode;
  if not Assigned(LError) or not LError.Contains('data') then
  begin
    Exit;
  end;

  case LError.Types['data'] of
    jdtObject:
      begin
        Result := LError.O['data'].ToJSON;
      end;
    jdtArray:
      begin
        Result := LError.A['data'].ToJSON;
      end;
  else
    Result := LError.S['data'];
  end;
end;

function TJsonRpcResponseObj.GetErrorText: string;
begin
  Result := ErrorNode.Str('message', '');
end;

function TJsonRpcResponseObj.GetId: TJsonRpcId;
begin
  Result := TJsonRpcId.ReadFrom(FNode);
end;

function TJsonRpcResponseObj.GetIsError: Boolean;
begin
  Result := (FNode.Types['error'] = jdtObject);
end;

function TJsonRpcResponseObj.GetRawJson: string;
begin
  Result := FNode.ToJSON;
end;

function TJsonRpcResponseObj.HasResult: Boolean;
begin
  Result := FNode.Contains('result');
end;

function TJsonRpcResponseObj.RaiseOnError: IJsonRpcResponse;
begin
  Result := Self;
  if not GetIsError then
  begin
    Exit;
  end;

  raise EJsonRpcServerError.Create(GetErrorCode,
    Format('JSON-RPC 오류 %d: %s', [GetErrorCode, GetErrorText]), GetErrorData);
end;

function TJsonRpcResponseObj.ResultArray: TJsonArray;
begin
  if (FNode.Types['result'] = jdtArray) then
  begin
    Result := FNode.A['result'];
  end
  else
  begin
    Result := nil;
  end;
end;

function TJsonRpcResponseObj.ResultBool(const ADefault: Boolean): Boolean;
begin
  Result := FNode.Bool('result', ADefault);
end;

function TJsonRpcResponseObj.ResultFloat(const ADefault: Double): Double;
begin
  Result := FNode.Float('result', ADefault);
end;

function TJsonRpcResponseObj.ResultInt(const ADefault: Int64): Int64;
begin
  Result := FNode.Long('result', ADefault);
end;

function TJsonRpcResponseObj.ResultJson: string;
begin
  Result := '';
  if not FNode.Contains('result') then
  begin
    Exit;
  end;

  case FNode.Types['result'] of
    jdtObject:
      begin
        Exit(FNode.O['result'].ToJSON);
      end;
    jdtArray:
      begin
        Exit(FNode.A['result'].ToJSON);
      end;
  end;

  // 원시값(문자열·수·참거짓·null)은 스스로를 직렬화할 길이 없다. 한 겹 씌워 뽑은 뒤
  // 주의: 고정 길이 앞머리 {"v": 와 닫는 } 를 도려낸다(compact 직렬화라 자리가 정해져 있다).
  var LWrap := TJsonObject.Create;
  try
    LWrap['v'] := FNode['result'];

    var LText := LWrap.ToJSON;
    if (Length(LText) > 6) then
    begin
      Result := Copy(LText, 6, Length(LText) - 6);
    end;
  finally
    LWrap.Free;
  end;
end;

function TJsonRpcResponseObj.ResultObject: TJsonObject;
begin
  if (FNode.Types['result'] = jdtObject) then
  begin
    Result := FNode.O['result'];
  end
  else
  begin
    Result := nil;
  end;
end;

function TJsonRpcResponseObj.ResultText: string;
begin
  case FNode.Types['result'] of
    jdtObject, jdtArray:
      begin
        Result := '';
      end;
  else
    Result := FNode.Str('result', '');
  end;
end;

{$ENDREGION}

{$REGION 'TJsonRpcFutureObj'}

constructor TJsonRpcFutureObj.Create(const AOnReply: TJsonRpcReplyProc;
  const AAlive: IAliveToken; AMarshal: Boolean);
begin
  inherited Create;

  FAlive := AAlive;
  FEvent := TEvent.Create(nil, True, False, '');
  FFailure := TJsonRpcFailure.None;
  FLock := TCriticalSection.Create;
  FMarshal := AMarshal;
  FOnReply := AOnReply;
end;

destructor TJsonRpcFutureObj.Destroy;
begin
  FreeAndNil(FEvent);
  FreeAndNil(FLock);

  inherited;
end;

procedure TJsonRpcFutureObj.Cancel;
begin
  TInterlocked.Exchange(FCancelled, 1);

  Complete(nil, TJsonRpcFailure.Make(rfkCancelled, '호출자가 취소했습니다.'));
end;

procedure TJsonRpcFutureObj.Complete(const AResponse: IJsonRpcResponse;
  const AFailure: TJsonRpcFailure);
var
  LFailure: TJsonRpcFailure;
  LResponse: IJsonRpcResponse;
begin
  // 주의: 먼저 도착한 쪽만 이긴다 — 취소와 정상 완료가 겹쳐도 결과가 뒤집히지 않는다.
  if (TInterlocked.CompareExchange(FDone, 1, 0) <> 0) then
  begin
    Exit;
  end;

  FLock.Enter;
  try
    FResponse := AResponse;
    FFailure := AFailure;
    LResponse := AResponse;
    LFailure := AFailure;
  finally
    FLock.Leave;
  end;

  FEvent.SetEvent;

  // 취소된 뒤에 온 결과로는 콜백을 부르지 않는다 — 버리기로 한 것을 되살리지 않는다.
  if (TInterlocked.CompareExchange(FCancelled, 0, 0) = 1) and not LFailure.IsFailure then
  begin
    Exit;
  end;

  InvokeReply(LResponse, LFailure);
end;

procedure TJsonRpcFutureObj.InvokeReply(const AResponse: IJsonRpcResponse;
  const AFailure: TJsonRpcFailure);
var
  LFailure: TJsonRpcFailure;   // 클로저가 캡처 — 반드시 var 블록
  LProc: TJsonRpcReplyProc;
  LResponse: IJsonRpcResponse;
begin
  LProc := FOnReply;
  if not Assigned(LProc) then
  begin
    Exit;
  end;

  LFailure := AFailure;
  LResponse := AResponse;

  if FMarshal and Assigned(FAlive) then
  begin
    // 주의: 생존 표식을 캡처한다. 클라이언트가 해제되면 PostAlive 가 그냥 물러난다 —
    //   RemoveQueuedEvents(nil) 은 아무것도 지우지 않으므로 그 길은 쓰지 않는다.
    TAsync.PostAlive(FAlive,
      procedure
      begin
        LProc(LResponse, LFailure);
      end);

    Exit;
  end;

  try
    LProc(LResponse, LFailure);
  except
    on E: Exception do
    begin
      TSCLog.Instance.Error(Format('완료 콜백에서 예외: %s: %s', [E.ClassName, E.Message]), LOG_TAG);
    end;
  end;
end;

function TJsonRpcFutureObj.GetFailure: TJsonRpcFailure;
begin
  FLock.Enter;
  try
    Result := FFailure;
  finally
    FLock.Leave;
  end;
end;

function TJsonRpcFutureObj.GetIsDone: Boolean;
begin
  Result := (TInterlocked.CompareExchange(FDone, 0, 0) = 1);
end;

function TJsonRpcFutureObj.GetResponse: IJsonRpcResponse;
begin
  FLock.Enter;
  try
    Result := FResponse;
  finally
    FLock.Leave;
  end;
end;

function TJsonRpcFutureObj.Value(const ATimeoutMs: Integer): IJsonRpcResponse;
begin
  if not Wait(ATimeoutMs) then
  begin
    raise EJsonRpcTimeoutError.CreateFmt('%d ms 안에 응답이 오지 않았습니다.', [ATimeoutMs]);
  end;

  GetFailure.RaiseIf;

  Result := GetResponse;
  if not Assigned(Result) then
  begin
    raise EJsonRpcProtocolError.Create('완료됐는데 응답도 실패 사유도 없습니다.');
  end;
end;

function TJsonRpcFutureObj.Wait(const ATimeoutMs: Integer): Boolean;
begin
  var LTimeout: Cardinal := INFINITE;
  if (ATimeoutMs >= 0) then
  begin
    LTimeout := Cardinal(ATimeoutMs);
  end;

  Result := (FEvent.WaitFor(LTimeout) = wrSignaled);
end;

{$ENDREGION}

{$REGION 'TJsonRpcBatchObj'}

constructor TJsonRpcBatchObj.Create(const AClient: TJsonRpcClient);
begin
  inherited Create;

  FClient := AClient;
  FItems := TList<TJsonRpcBatchItem>.Create;
  FMessages := TJsonArray.Create;
end;

destructor TJsonRpcBatchObj.Destroy;
begin
  FreeAndNil(FMessages);
  FreeAndNil(FItems);

  inherited;
end;

function TJsonRpcBatchObj.Add(const AMethod: string): TJsonRpcId;
begin
  Result := Push(AMethod, FClient.NewId, nil, nil);
end;

function TJsonRpcBatchObj.Add(const AMethod: string; const AParams: TJsonObject): TJsonRpcId;
begin
  Result := Push(AMethod, FClient.NewId, AParams, nil);
end;

function TJsonRpcBatchObj.Add(const AMethod: string; const AParams: TJsonArray): TJsonRpcId;
begin
  Result := Push(AMethod, FClient.NewId, nil, AParams);
end;

procedure TJsonRpcBatchObj.AddNotification(const AMethod: string);
begin
  Push(AMethod, TJsonRpcId.None, nil, nil);
end;

procedure TJsonRpcBatchObj.AddNotification(const AMethod: string; const AParams: TJsonObject);
begin
  Push(AMethod, TJsonRpcId.None, AParams, nil);
end;

function TJsonRpcBatchObj.Count: Integer;
begin
  Result := FMessages.Count;
end;

function TJsonRpcBatchObj.Push(const AMethod: string; const AId: TJsonRpcId;
  const AParamsObj: TJsonObject; const AParamsArr: TJsonArray): TJsonRpcId;
begin
  Result := AId;

  var LRequest := SCJsonRpcBuildRequest(AMethod, AId, AParamsObj, AParamsArr);
  try
    // 주의: AddObject 가 만든 빈 객체에 <b>복사</b>해 넣는다. Add(TJsonObject) 는 소유권을
    //   가져가는데, 그 사실을 부르는 쪽에서 읽어 낼 수 없어 이중 해제로 이어지기 쉽다.
    FMessages.AddObject.Assign(LRequest);
  finally
    LRequest.Free;
  end;

  if AId.IsNone then
  begin
    Exit;
  end;

  var LItem: TJsonRpcBatchItem;
  LItem.Id := AId;
  LItem.Method := AMethod;
  LItem.Response := nil;
  FItems.Add(LItem);
end;

function TJsonRpcBatchObj.Send(const ATimeoutMs: Integer): TArray<TJsonRpcBatchItem>;
begin
  Result := [];
  if (FMessages.Count = 0) then
  begin
    Exit;
  end;

  var LTimeout := FClient.EffectiveTimeout(ATimeoutMs);
  var LPayload := FMessages.ToJSON;

  // 주의: 전부 알림이면 서버는 <b>아무것도 돌려주지 않는다</b>(§6). 응답을 기다리면 제한
  //   시간만큼 헛되이 멈춘다.
  if (FItems.Count = 0) then
  begin
    FClient.Transport.SendOneWay(LPayload, LTimeout);

    Exit;
  end;

  var LReply := FClient.Transport.Roundtrip(LPayload, LTimeout);
  if (Trim(LReply) = '') then
  begin
    raise EJsonRpcProtocolError.Create('요청이 섞인 배치인데 응답이 비어 있습니다.');
  end;

  var LArr := TJsonHelper.TryParseArr(LReply);
  if not Assigned(LArr) then
  begin
    // 배치에 단일 오류 객체로 답하는 서버가 있다 — 규격이 허용한다(§6, 요청 자체가
    // 잘못됐을 때). 그러면 그 오류를 모든 항목에 나누어 준다.
    var LSingle := TJsonHelper.TryParseObj(LReply);
    if not Assigned(LSingle) then
    begin
      raise EJsonRpcProtocolError.Create('배치 응답 JSON 을 해석하지 못했습니다.');
    end;

    var LShared := WrapResponseNode(LSingle);
    SetLength(Result, FItems.Count);
    for var I := 0 to FItems.Count - 1 do
    begin
      Result[I] := FItems[I];
      Result[I].Response := LShared;
    end;

    Exit;
  end;

  // 주의: <b>id 로 짝을 맞춘다.</b> 규격이 순서를 보장하지 않으므로 온 차례대로 나눠 주면
  //   조용히 엉뚱한 답이 붙는다.
  var LByKey := TDictionary<string, IJsonRpcResponse>.Create;
  try
    try
      for var I := 0 to LArr.Count - 1 do
      begin
        if (LArr.Types[I] <> jdtObject) then
        begin
          Continue;
        end;

        var LNode := LArr.O[I];
        if IsServerOriginated(LNode) then
        begin
          var LInbound := FClient.InboundProc;
          if Assigned(LInbound) then
          begin
            LInbound(LNode.ToJSON);
          end;

          Continue;
        end;

        var LId := TJsonRpcId.ReadFrom(LNode);
        if LId.IsNone then
        begin
          TSCLog.Instance.Warn('배치 응답에 id 가 없는 항목이 있어 버립니다.', LOG_TAG);

          Continue;
        end;

        LByKey.AddOrSetValue(LId.Key, WrapResponseNode(LNode.Clone));
      end;
    finally
      LArr.Free;
    end;

    SetLength(Result, FItems.Count);
    for var I := 0 to FItems.Count - 1 do
    begin
      Result[I] := FItems[I];

      var LFound: IJsonRpcResponse;
      if LByKey.TryGetValue(FItems[I].Id.Key, LFound) then
      begin
        Result[I].Response := LFound;
      end;
    end;
  finally
    LByKey.Free;
  end;
end;

function TJsonRpcBatchObj.ToJson: string;
begin
  Result := FMessages.ToJSON;
end;

{$ENDREGION}

{$REGION 'TJsonRpcClient'}

constructor TJsonRpcClient.Create(const ATransport: IJsonRpcTransport);
var
  LAlive: IAliveToken;      // 아래 클로저가 캡처 — 반드시 var 블록
  LSelf: TJsonRpcClient;
begin
  inherited Create;

  if not Assigned(ATransport) then
  begin
    raise EJsonRpcTransportError.Create('전송(transport)이 지정되지 않았습니다.');
  end;

  FAlive := TAsync.NewAliveToken;
  FIdPrefix := 'sc';
  FMarshalCallbacks := True;
  FTimeoutMs := SC_JSONRPC_DEFAULT_TIMEOUT;
  FTransport := ATransport;

  LAlive := FAlive;
  LSelf := Self;

  // 주의: 클로저가 Self 를 잡되 <b>생존 표식으로 가린다</b>. 전송은 우리보다 오래 살 수
  //   있으므로(참조 카운트를 남이 들고 있다) 표식 없이 잡으면 해제 뒤 호출이 UAF 다.
  FTransport.SetOnInbound(
    procedure(const AMessageJson: string)
    begin
      if not LAlive.Alive then
      begin
        Exit;
      end;

      var LProc: TJsonRpcInboundProc := LSelf.FOnServerMessage;
      if Assigned(LProc) then
      begin
        LProc(AMessageJson);
      end;
    end);
end;

destructor TJsonRpcClient.Destroy;
begin
  // 주의: 가장 먼저 표식을 내린다 — 이 뒤에 실행되는 콜백은 아무것도 만지지 않는다.
  //   「실행되지 않게」할 방법은 없다(RemoveQueuedEvents(nil) 은 no-op 이다).
  if Assigned(FAlive) then
  begin
    FAlive.Alive := False;
  end;

  // 전송이 우리에게 올려 주던 통로를 끊는다 — 우리가 사라진 뒤에 부르면 안 된다.
  if Assigned(FTransport) then
  begin
    FTransport.SetOnInbound(nil);
  end;

  FOnServerMessage := nil;
  FTransport := nil;
  FAlive := nil;

  inherited;
end;

function TJsonRpcClient.Call(const AMethod: string): IJsonRpcResponse;
begin
  Result := StartCall(AMethod, nil, nil, nil).Value(FTimeoutMs);
end;

function TJsonRpcClient.Call(const AMethod: string; const AParams: TJsonObject): IJsonRpcResponse;
begin
  Result := StartCall(AMethod, AParams, nil, nil).Value(FTimeoutMs);
end;

function TJsonRpcClient.Call(const AMethod: string; const AParams: TJsonArray): IJsonRpcResponse;
begin
  Result := StartCall(AMethod, nil, AParams, nil).Value(FTimeoutMs);
end;

procedure TJsonRpcClient.CallAsync(const AMethod: string; const AOnReply: TJsonRpcReplyProc);
begin
  CallAsync(AMethod, nil, AOnReply);
end;

procedure TJsonRpcClient.CallAsync(const AMethod: string; const AParams: TJsonObject;
  const AOnReply: TJsonRpcReplyProc);
begin
  if not Assigned(AOnReply) then
  begin
    AParams.Free;

    raise EJsonRpcClientError.Create('CallAsync: 완료 콜백이 nil 입니다.');
  end;

  StartCall(AMethod, AParams, nil, AOnReply);
end;

function TJsonRpcClient.CallFuture(const AMethod: string): IJsonRpcFuture;
begin
  Result := StartCall(AMethod, nil, nil, nil);
end;

function TJsonRpcClient.CallFuture(const AMethod: string; const AParams: TJsonObject): IJsonRpcFuture;
begin
  Result := StartCall(AMethod, AParams, nil, nil);
end;

function TJsonRpcClient.EffectiveTimeout(const ATimeoutMs: Integer): Integer;
begin
  if (ATimeoutMs > 0) then
  begin
    Result := ATimeoutMs;
  end
  else
  begin
    Result := FTimeoutMs;
  end;
end;

function TJsonRpcClient.InboundProc: TJsonRpcInboundProc;
begin
  Result := FOnServerMessage;
end;

function TJsonRpcClient.NewBatch: IJsonRpcBatch;
begin
  Result := TJsonRpcBatchObj.Create(Self);
end;

function TJsonRpcClient.NewId: TJsonRpcId;
begin
  var LSeq := TInterlocked.Increment(FIdSeq);
  if FUseStringIds then
  begin
    Result := TJsonRpcId.FromText(Format('%s-%d', [FIdPrefix, LSeq]));
  end
  else
  begin
    Result := TJsonRpcId.FromNumber(LSeq);
  end;
end;

procedure TJsonRpcClient.Notify(const AMethod: string);
begin
  Notify(AMethod, TJsonObject(nil));
end;

procedure TJsonRpcClient.Notify(const AMethod: string; const AParams: TJsonObject);
begin
  var LRequest := SCJsonRpcBuildRequest(AMethod, TJsonRpcId.None, AParams, nil);
  var LPayload: string;
  try
    LPayload := LRequest.ToJSON;
  finally
    LRequest.Free;
  end;

  FTransport.SendOneWay(LPayload, FTimeoutMs);
end;

procedure TJsonRpcClient.Notify(const AMethod: string; const AParams: TJsonArray);
begin
  var LRequest := SCJsonRpcBuildRequest(AMethod, TJsonRpcId.None, nil, AParams);
  var LPayload: string;
  try
    LPayload := LRequest.ToJSON;
  finally
    LRequest.Free;
  end;

  FTransport.SendOneWay(LPayload, FTimeoutMs);
end;

procedure TJsonRpcClient.SendRequestAsync(const AMethod: string; const AParamsObj: TJsonObject;
  const AParamsArr: TJsonArray; const AFuture: IInterface);
var
  LCompletable: IJsonRpcCompletable;   // 아래 클로저가 캡처 — 반드시 var 블록
  LId: TJsonRpcId;
  LInbound: TJsonRpcInboundProc;
  LPayload: string;
  LTimeout: Integer;
  LTransport: IJsonRpcTransport;
begin
  LId := NewId;

  var LRequest := SCJsonRpcBuildRequest(AMethod, LId, AParamsObj, AParamsArr);
  try
    LPayload := LRequest.ToJSON;
  finally
    LRequest.Free;
  end;

  LCompletable := AFuture as IJsonRpcCompletable;
  LInbound := FOnServerMessage;
  LTimeout := FTimeoutMs;

  // 주의: 워커는 <b>클라이언트를 잡지 않는다</b> — 전송 인터페이스만 캡처한다. 그래야 호출
  //   도중에 클라이언트를 해제해도 워커가 죽은 객체를 읽지 않는다.
  LTransport := FTransport;

  // 주의: sc_http 계열 콜백은 BeginThread 를 거치지 않는 스레드에서 오므로 RTL 이 이 플래그를
  //   세워 주지 않는다. 꺼져 있으면 FastMM 이 잠금을 건너뛰어 힙이 깨진다.
  System.IsMultiThread := True;

  TThread.CreateAnonymousThread(
    procedure
    begin
      try
        var LReply := LTransport.Roundtrip(LPayload, LTimeout);
        LCompletable.Complete(ParseSingleReply(LReply, LId, LInbound), TJsonRpcFailure.None);
      except
        on E: Exception do
        begin
          LCompletable.Complete(nil, FailureFromException(E));
        end;
      end;
    end).Start;
end;

function TJsonRpcClient.StartCall(const AMethod: string; const AParamsObj: TJsonObject;
  const AParamsArr: TJsonArray; const AOnReply: TJsonRpcReplyProc): IJsonRpcFuture;
begin
  Result := TJsonRpcFutureObj.Create(AOnReply, FAlive, FMarshalCallbacks);
  try
    SendRequestAsync(AMethod, AParamsObj, AParamsArr, Result);
  except
    on E: Exception do
    begin
      (Result as IJsonRpcCompletable).Complete(nil, FailureFromException(E));

      raise;
    end;
  end;
end;

{$ENDREGION}

end.
