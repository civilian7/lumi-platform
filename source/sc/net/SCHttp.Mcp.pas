{******************************************************************************}
{                                                                              }
{       COMPONENT core library                                                  }
{                                                                              }
{       MCP(Model Context Protocol) 클라이언트 — core SCHttp 기반 전송          }
{       (JSON 은 SCJson, 타입/헬퍼는 JSON-RPC 2.0 + MCP)                        }
{                                                                              }
{******************************************************************************}
unit SCHttp.Mcp;

{
  MCP 메시지는 JSON-RPC 2.0(UTF-8). 본 유닛은 메시지 생성 헬퍼와 MCP 콘텐츠 빌더,
  에러 코드/예외를 제공한다. JSON 객체/배열은 SCJson(TJsonObject/TJsonArray).
}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.NetEncoding,
  SCJson,
  SCHttp.Client,
  { 세대 구분(TSCMcpEra)·_meta 예약 키·MCP 오류 코드는 <b>어휘 유닛</b>이 정의한다.
    주의: 서버쪽 SCMcp.Protocol 을 uses 하면 안 된다 — 그 유닛과 딸린 서버 유닛들이
      FBNet.Client 에도 암묵 링크돼, 두 패키지를 함께 쓰는 앱이 E2199 로 멈춘다. }
  SCMcp.Types;
{$ENDREGION}

const
  MCP_PROTOCOL_VERSION = '2025-11-25';
  MCP_SUPPORTED_VERSIONS: array[0..3] of string =
    ('2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05');

  // JSON-RPC 2.0 표준 에러 코드
  JSONRPC_PARSE_ERROR      = -32700;
  JSONRPC_INVALID_REQUEST  = -32600;
  JSONRPC_METHOD_NOT_FOUND = -32601;
  JSONRPC_INVALID_PARAMS   = -32602;
  JSONRPC_INTERNAL_ERROR   = -32603;

type
  /// <summary>
  ///   MCP/JSON-RPC 에러(코드 포함). 핸들러에서 raise 하면 JSON-RPC error 로 변환.
  /// </summary>
  EMCPError = class(Exception)
  public
    Code: Integer;
    constructor Create(const ACode: Integer; const AMessage: string);
  end;

  /// <summary>
  ///   서버→클라 알림 콜백(method, params). params 는 호출 동안만 유효(nil 가능).
  /// </summary>
  TMCPNotifyProc = reference to procedure(const AMethod: string; const AParams: TJsonObject);
  /// <summary>
  ///   서버→클라 요청 핸들러(sampling/createMessage·elicitation/create·roots/list 등).
  ///     결과 객체 반환(호출자가 소유권 넘김 → 클라가 Free). EMCPError raise 시 에러 응답.
  /// </summary>
  TMCPServerRequestProc = reference to function(const AMethod: string; const AParams: TJsonObject): TJsonObject;

  /// <summary>
  ///   생존 플래그. SSE 콜백 클로저가 캡처하여, 클라이언트 해제 후 큐에 남은
  ///     메인 스레드 디스패치가 해제된 인스턴스를 건드리지 않도록 막는다.
  /// </summary>
  IMCPAliveFlag = interface
    ['{6F2C1B7A-3D44-4E91-9C8B-1A2E5D7F0C33}']
    /// <summary>생존 상태를 돌려준다.</summary>
    function GetAlive: Boolean;
    /// <summary>생존 플래그를 내린다. 이후 Alive 는 False 를 돌려준다.</summary>
    procedure Kill;
    /// <summary>클라이언트가 아직 해제되지 않았으면 True.</summary>
    property Alive: Boolean read GetAlive;
  end;

  /// <summary>
  ///   전송 비의존 MCP 클라이언트 베이스.
  /// </summary>
  TSCMcpClientBase = class
  protected
    FIdSeq: Integer;
    FProtocolVersion: string;
    FCapSampling: Boolean;
    FCapElicitation: Boolean;
    FCapRoots: Boolean;

    FClientName: string;
    FClientVersion: string;
    FEra: TSCMcpEra;
    FLastResultType: string;
    FSupportsTasks: Boolean;

    FOnNotification: TMCPNotifyProc;
    FOnServerRequest: TMCPServerRequestProc;

    /// <summary>
    ///   요청 JSON 1건 전송 후 응답 JSON 반환(빈문자열=응답없음/오류).
    /// </summary>
    function  Roundtrip(const ARequestJson: string): string; virtual; abstract;
    /// <summary>
    ///   알림 JSON 1건 전송(응답 없음).
    /// </summary>
    procedure SendNotify(const ANotifyJson: string); virtual; abstract;

    /// <summary>modern 세대면 요청 params 에 필수 <c>_meta</c> 를 채운다.</summary>
    procedure StampRequestMeta(AParams: TJsonObject; const ALogLevel: string = '');
    function  Rpc(const AMethod: string; const AParams: TJsonObject): TJsonObject;
    procedure NotifyMethod(const AMethod: string; const AParams: TJsonObject);
    function  RpcArray(const AMethod, AArrayKey: string): TJsonArray;
    /// <summary>
    ///   nextCursor 를 따라가며 모든 페이지를 모은 배열 반환(페이지네이션 자동 처리).
    /// </summary>
    function  RpcArrayPaged(const AMethod, AArrayKey: string): TJsonArray;
    /// <summary>
    ///   서버→클라 메시지 JSON 처리. 알림→OnNotification, 요청(id 有)→OnServerRequest 후 응답 POST. 처리 시 True.
    /// </summary>
    function  DispatchNotificationJson(const AJson: string): Boolean;
    /// <summary>
    ///   서버→클라 요청 처리: 핸들러 호출 → 결과/에러 응답을 POST(SendNotify).
    /// </summary>
    procedure HandleServerRequest(const AMsg: TJsonObject);
  public
    /// <summary>
    ///   initialize 핸드셰이크 + initialized 알림. 결과(serverInfo/capabilities) 반환.
    /// </summary>
    /// <remarks>주의: legacy 경로다. modern 서버에는 이 메서드가 없다 — <see cref="DetectEra"/> 참조.</remarks>
    function  Initialize(const AClientName: string = 'sc-mcp-client'; const AClientVersion: string = '1.0'): TJsonObject;

    /// <summary>
    ///   <c>server/discover</c> 로 서버의 지원 버전·능력·신원을 한 번에 가져온다(modern).
    /// </summary>
    /// <returns>DiscoverResult 객체. 호출자가 해제한다.</returns>
    function  Discover: TJsonObject;

    /// <summary>
    ///   서버가 어느 세대인지 알아내고 <see cref="Era"/> 를 그에 맞춘다.
    /// </summary>
    /// <returns>판정된 세대.</returns>
    /// <remarks>
    ///   <para><c>server/discover</c> 를 먼저 던져 본다. 정상 응답이나 <b>인식 가능한 modern
    ///   오류</b>(-32022 등)가 오면 modern 서버다 — 그 경우 폴백하지 않고 버전을 맞춰
    ///   재시도하는 것이 맞다. 그 밖의 오류면 legacy 로 보고 <c>initialize</c> 로 내려간다.</para>
    ///
    ///   <para>주의: 세대는 <b>서버의 성질</b>이지 요청의 성질이 아니다. 서버 프로세스(stdio)나
    ///   오리진(HTTP) 단위로 한 번만 판정해 재사용할 것 — 매 요청 탐침은 낭비다.</para>
    /// </remarks>
    function  DetectEra: TSCMcpEra;

    /// <summary>tools/list 를 끝까지 따라가 모은 도구 배열을 돌려준다.</summary>
    function  ListTools: TJsonArray;
    /// <summary>도구를 호출한다. AProgressToken 을 주면 요청 _meta.progressToken 에 실어
    /// 서버가 notifications/progress 를 보내게 한다(OnNotification 으로 수신). AArgs 는 소유권 이전.</summary>
    function  CallTool(const AName: string; const AArgs: TJsonObject = nil;
      const AProgressToken: string = ''): TJsonObject;
    /// <summary>resources/list 를 끝까지 따라가 모은 리소스 배열을 돌려준다.</summary>
    function  ListResources: TJsonArray;
    /// <summary>resources/templates/list 를 끝까지 따라가 모은 리소스 템플릿 배열을 돌려준다.</summary>
    function  ListResourceTemplates: TJsonArray;
    /// <summary>AUri 의 리소스 내용을 읽는다(resources/read).</summary>
    function  ReadResource(const AUri: string): TJsonObject;
    /// <summary>AUri 리소스의 변경 알림을 구독한다(resources/subscribe).</summary>
    procedure SubscribeResource(const AUri: string);
    /// <summary>AUri 리소스의 구독을 해제한다(resources/unsubscribe).</summary>
    procedure UnsubscribeResource(const AUri: string);
    /// <summary>prompts/list 를 끝까지 따라가 모은 프롬프트 배열을 돌려준다.</summary>
    function  ListPrompts: TJsonArray;
    /// <summary>이름의 프롬프트를 인자와 함께 가져온다(prompts/get). AArgs 는 소유권 이전.</summary>
    function  GetPrompt(const AName: string; const AArgs: TJsonObject = nil): TJsonObject;
    /// <summary>
    ///   자동완성 요청. ARef={type, name|uri}(소유권 이전). 결과 completion 객체({values,total,hasMore}) 반환.
    /// </summary>
    function  Complete(const ARef: TJsonObject; const AArgName, AArgValue: string): TJsonObject;
    /// <summary>서버에 ping 을 보내 응답을 확인한다. 응답 내용은 버린다.</summary>
    procedure Ping;
    /// <summary>
    ///   서버 로그 최소 레벨 설정(logging/setLevel). debug..emergency.
    /// </summary>
    procedure SetLogLevel(const ALevel: string);
    /// <summary>
    ///   요청 취소 알림 전송(notifications/cancelled). ARequestId=취소할 요청 id.
    /// </summary>
    procedure Cancel(const ARequestId: string; const AReason: string = '');

    /// <summary>협상된 MCP 프로토콜 버전.</summary>
    property ProtocolVersion: string read FProtocolVersion;
    /// <summary>
    ///   서버→클라 알림 수신 콜백(stdio 인터리브 알림 / HTTP SSE 알림 공용).
    /// </summary>
    property OnNotification: TMCPNotifyProc read FOnNotification write FOnNotification;
    /// <summary>
    ///   서버→클라 요청 핸들러(sampling/elicitation/roots 등). 미설정 시 -32601 응답.
    /// </summary>
    property OnServerRequest: TMCPServerRequestProc read FOnServerRequest write FOnServerRequest;
    /// <summary>
    ///   initialize 에 sampling capability 광고(기본 False). Initialize 전에 설정.
    /// </summary>
    property SupportsSampling: Boolean read FCapSampling write FCapSampling;
    /// <summary>
    ///   initialize 에 elicitation capability 광고(기본 False).
    /// </summary>
    property SupportsElicitation: Boolean read FCapElicitation write FCapElicitation;
    /// <summary>
    ///   initialize 에 roots capability 광고(기본 False).
    /// </summary>
    property SupportsRoots: Boolean read FCapRoots write FCapRoots;

    /// <summary>이 클라이언트가 말할 MCP 세대. 기본 <c>meLegacy</c>(하위호환).</summary>
    /// <remarks>
    ///   주의: 기본을 legacy 로 두는 것은 의도다. 상대 서버를 모르는 채 modern 으로 말하면
    ///   구 서버는 <c>_meta</c> 를 무시하고 <c>initialize</c> 를 기다리다 아무것도 못 한다.
    ///   <see cref="DetectEra"/> 로 판정하거나 명시적으로 설정할 것.
    /// </remarks>
    property Era: TSCMcpEra read FEra write FEra;
    /// <summary>요청 <c>_meta</c> 에 실을 클라이언트 이름.</summary>
    property ClientName: string read FClientName write FClientName;
    /// <summary>요청 <c>_meta</c> 에 실을 클라이언트 버전.</summary>
    property ClientVersion: string read FClientVersion write FClientVersion;
    /// <summary>Tasks 확장 지원을 능력에 선언할지(기본 False).</summary>
    /// <remarks>주의: 선언하지 않으면 서버는 작업 핸들을 돌려주지 않는다(돌려주면 결과를 잃는다).</remarks>
    property SupportsTasks: Boolean read FSupportsTasks write FSupportsTasks;
    /// <summary>마지막 응답의 <c>resultType</c>. 없으면 <c>'complete'</c> 로 본다.</summary>
    /// <remarks>
    ///   주의: <c>'input_required'</c> 면 결과가 최종이 아니다 — <c>inputRequests</c> 를 채워
    ///   <b>새 id 로 같은 요청을 다시</b> 보내야 한다. <c>'task'</c> 면 작업 핸들이다.
    ///   구 서버는 이 필드를 보내지 않으므로 <b>없으면 complete</b> 로 해석해야 한다.
    /// </remarks>
    property LastResultType: string read FLastResultType;
  end;

  /// <summary>
  ///   core SCHttp(Streamable HTTP, POST) 전송 MCP 클라이언트.
  /// </summary>
  TSCMcpClient = class(TSCMcpClientBase)
  private
    FAccessToken: string;
    FAlive: IMCPAliveFlag;
    FAuthHeaderName: string;
    FAuthHeaderValue: string;
    FClient: ISCHttpClient;
    FSessionId: string;
    FSseData: string;
    FSseHasData: Boolean;
    FSsePartial: string;
    FStreamHandle: ISCHttpStreamHandle;
    FUrl: string;
    procedure ApplyStandardHeaders(const ARequest: ISCHttpClientRequest; const ABodyJson: string);
    function  BuildRequest(const AMethod: TSCHttpMethod): ISCHttpClientRequest;
    function  PostBody(const ABodyJson: string; out AStatusCode: Integer): string;
    procedure DeleteSession;
    procedure ProcessSseChunk(const AChunk: string);
    procedure ProcessSseLine(const ALine: string);
  protected
    function  Roundtrip(const ARequestJson: string): string; override;
    procedure SendNotify(const ANotifyJson: string); override;
  public
    /// <summary>
    ///   AUrl=MCP 엔드포인트(예 http://host/mcp). AClient nil 이면 내부 생성.
    /// </summary>
    constructor Create(const AUrl: string; const AClient: ISCHttpClient = nil);
    destructor Destroy; override;

    /// <summary>
    ///   GET SSE 스트림을 백그라운드로 수신 → OnNotification 발화. 콜백은 메인 스레드에서 호출됨
    ///     (메인 스레드 메시지 루프 필요). 이미 수신 중이면 무시.
    /// </summary>
    procedure StartNotifications;
    /// <summary>
    ///   SSE 수신 중단(스트림 Cancel).
    /// </summary>
    procedure StopNotifications;
    /// <summary>
    ///   RFC 9728 보호 리소스 메타데이터 조회(origin/.well-known/oauth-protected-resource).
    ///     실패 시 nil. 호출자 Free.
    /// </summary>
    function  DiscoverProtectedResource: TJsonObject;

    /// <summary>
    ///   임의의 인증 헤더 1건을 모든 요청에 첨부합니다(Basic/Custom 헤더 등).
    ///     AName 이 빈 문자열이면 첨부하지 않습니다. AccessToken(Bearer)과 함께 쓰면
    ///     둘 다 적용됩니다(보통 둘 중 하나만 설정).
    /// </summary>
    procedure SetAuthHeader(const AName, AValue: string);

    /// <summary>
    ///   OAuth Bearer 액세스 토큰. 설정 시 모든 요청에 Authorization: Bearer 헤더 첨부.
    /// </summary>
    property AccessToken: string read FAccessToken write FAccessToken;
    /// <summary>현재 사용 중인 HTTP 클라이언트.</summary>
    property HttpClient: ISCHttpClient read FClient;
    /// <summary>서버가 발급한 MCP 세션 ID(응답 헤더에서 갱신).</summary>
    property SessionId: string read FSessionId;
    /// <summary>MCP 엔드포인트 URL.</summary>
    property Url: string read FUrl;
  end;

/// <summary>
///   요청 id 를 응답 객체로 복사(타입 보존: 문자열/정수). id 없으면 미설정.
/// </summary>
procedure MCPCopyId(const ASrc, ADest: TJsonObject);
/// <summary>
///   응답 객체를 error 로 만든다(result 제거 후 error 설정).
/// </summary>
procedure MCPSetError(const ADest: TJsonObject; const ACode: Integer; const AMessage: string);
/// <summary>
///   콘텐츠 배열에 텍스트 콘텐츠 {type:'text', text:...} 추가.
/// </summary>
procedure MCPAddTextContent(const AContent: TJsonArray; const AText: string);
/// <summary>
///   콘텐츠 배열에 이미지 콘텐츠 {type:'image', data(base64), mimeType} 추가.
/// </summary>
procedure MCPAddImageContent(const AContent: TJsonArray; const ABase64, AMimeType: string);
/// <summary>
///   콘텐츠 배열에 오디오 콘텐츠 {type:'audio', data(base64), mimeType} 추가.
/// </summary>
procedure MCPAddAudioContent(const AContent: TJsonArray; const ABase64, AMimeType: string);
/// <summary>
///   콘텐츠 배열에 리소스 링크 {type:'resource_link', uri, name, ...} 추가(빈 값은 생략).
/// </summary>
procedure MCPAddResourceLink(const AContent: TJsonArray; const AUri, AName, AMimeType, ADescription: string);
/// <summary>
///   콘텐츠 배열에 임베디드 리소스 {type:'resource', resource:{uri, mimeType, text|blob}} 추가.
///     ABlob 이 True 면 resource.blob(base64), 아니면 resource.text 로 넣는다.
/// </summary>
procedure MCPAddEmbeddedResource(const AContent: TJsonArray; const AUri, AMimeType, AData: string; const ABlob: Boolean = False);
/// <summary>
///   resources/read contents 배열에 텍스트 항목 {uri, mimeType, text} 추가.
/// </summary>
procedure MCPAddResourceText(const AContents: TJsonArray; const AUri, AMimeType, AText: string);
/// <summary>
///   resources/read contents 배열에 바이너리 항목 {uri, mimeType, blob(base64)} 추가.
/// </summary>
procedure MCPAddResourceBlob(const AContents: TJsonArray; const AUri, AMimeType, ABase64: string);
/// <summary>
///   prompts/get messages 배열에 텍스트 메시지 {role, content:{type:'text', text}} 추가.
/// </summary>
procedure MCPAddPromptText(const AMessages: TJsonArray; const ARole, AText: string);
/// <summary>
///   prompts/get messages 배열에 이미지 메시지 {role, content:{type:'image', data, mimeType}} 추가.
/// </summary>
procedure MCPAddPromptImage(const AMessages: TJsonArray; const ARole, ABase64, AMimeType: string);
/// <summary>
///   prompts/get messages 배열에 오디오 메시지 {role, content:{type:'audio', data, mimeType}} 추가.
/// </summary>
procedure MCPAddPromptAudio(const AMessages: TJsonArray; const ARole, ABase64, AMimeType: string);
/// <summary>
///   prompts/get messages 배열에 임베디드 리소스 메시지 추가(ABlob=True 면 blob, 아니면 text).
/// </summary>
procedure MCPAddPromptResource(const AMessages: TJsonArray; const ARole, AUri, AMimeType, AData: string; const ABlob: Boolean = False);
/// <summary>
///   대상 객체를 도구 결과 {content:[{text}], isError} 로 채운다.
/// </summary>
procedure MCPBuildToolResult(const ATarget: TJsonObject; const AText: string; const AIsError: Boolean);

/// <summary>
///   협상: 클라 요청 버전이 지원 목록이면 그대로, 아니면 서버 기본 버전.
/// </summary>
function MCPNegotiateVersion(const AClientVersion: string): string;
/// <summary>
///   지원 프로토콜 버전 여부.
/// </summary>
function MCPIsSupportedVersion(const AVersion: string): Boolean;

implementation

constructor EMCPError.Create(const ACode: Integer; const AMessage: string);
begin
  inherited Create(AMessage);
  Code := ACode;
end;

procedure MCPCopyId(const ASrc, ADest: TJsonObject);
begin
  case ASrc.Types['id'] of
    jdtString:
      ADest.S['id'] := ASrc.S['id'];
    jdtInt:
      ADest.I['id'] := ASrc.I['id'];
    jdtLong, jdtULong:
      ADest.L['id'] := ASrc.L['id'];
    // id 없음/기타 → 미설정(요청은 항상 id 보유, 파싱오류만 미설정)
  end;
end;

procedure MCPSetError(const ADest: TJsonObject; const ACode: Integer; const AMessage: string);
var
  LErr: TJsonObject;
begin
  if ADest.Contains('result') then
    ADest.Remove('result');
  LErr := ADest.O['error'];
  LErr.I['code'] := ACode;
  LErr.S['message'] := AMessage;
end;

procedure MCPAddTextContent(const AContent: TJsonArray; const AText: string);
var
  LItem: TJsonObject;
begin
  LItem := AContent.AddObject;
  LItem.S['type'] := 'text';
  LItem.S['text'] := AText;
end;

procedure MCPAddImageContent(const AContent: TJsonArray; const ABase64, AMimeType: string);
var
  LItem: TJsonObject;
begin
  LItem := AContent.AddObject;
  LItem.S['type'] := 'image';
  LItem.S['data'] := ABase64;
  LItem.S['mimeType'] := AMimeType;
end;

procedure MCPAddAudioContent(const AContent: TJsonArray; const ABase64, AMimeType: string);
var
  LItem: TJsonObject;
begin
  LItem := AContent.AddObject;
  LItem.S['type'] := 'audio';
  LItem.S['data'] := ABase64;
  LItem.S['mimeType'] := AMimeType;
end;

procedure MCPAddResourceLink(const AContent: TJsonArray; const AUri, AName, AMimeType, ADescription: string);
var
  LItem: TJsonObject;
begin
  LItem := AContent.AddObject;
  LItem.S['type'] := 'resource_link';
  LItem.S['uri'] := AUri;
  if (AName <> '') then
  begin
    LItem.S['name'] := AName;
  end;

  if (AMimeType <> '') then
  begin
    LItem.S['mimeType'] := AMimeType;
  end;

  if (ADescription <> '') then
  begin
    LItem.S['description'] := ADescription;
  end;

end;

procedure MCPAddEmbeddedResource(const AContent: TJsonArray; const AUri, AMimeType, AData: string; const ABlob: Boolean);
var
  LItem, LRes: TJsonObject;
begin
  LItem := AContent.AddObject;
  LItem.S['type'] := 'resource';
  LRes := LItem.O['resource'];
  LRes.S['uri'] := AUri;
  if (AMimeType <> '') then
  begin
    LRes.S['mimeType'] := AMimeType;
  end;

  if ABlob then
  begin
    LRes.S['blob'] := AData;
  end
  else
  begin
    LRes.S['text'] := AData;
  end;

end;

procedure MCPAddResourceText(const AContents: TJsonArray; const AUri, AMimeType, AText: string);
var
  LItem: TJsonObject;
begin
  LItem := AContents.AddObject;
  LItem.S['uri'] := AUri;
  if (AMimeType <> '') then
  begin
    LItem.S['mimeType'] := AMimeType;
  end;

  LItem.S['text'] := AText;
end;

procedure MCPAddResourceBlob(const AContents: TJsonArray; const AUri, AMimeType, ABase64: string);
var
  LItem: TJsonObject;
begin
  LItem := AContents.AddObject;
  LItem.S['uri'] := AUri;
  if (AMimeType <> '') then
  begin
    LItem.S['mimeType'] := AMimeType;
  end;

  LItem.S['blob'] := ABase64;
end;

procedure MCPAddPromptText(const AMessages: TJsonArray; const ARole, AText: string);
var
  LMsg, LContent: TJsonObject;
begin
  LMsg := AMessages.AddObject;
  LMsg.S['role'] := ARole;
  LContent := LMsg.O['content'];
  LContent.S['type'] := 'text';
  LContent.S['text'] := AText;
end;

procedure MCPAddPromptImage(const AMessages: TJsonArray; const ARole, ABase64, AMimeType: string);
var
  LMsg, LContent: TJsonObject;
begin
  LMsg := AMessages.AddObject;
  LMsg.S['role'] := ARole;
  LContent := LMsg.O['content'];
  LContent.S['type'] := 'image';
  LContent.S['data'] := ABase64;
  LContent.S['mimeType'] := AMimeType;
end;

procedure MCPAddPromptAudio(const AMessages: TJsonArray; const ARole, ABase64, AMimeType: string);
var
  LMsg, LContent: TJsonObject;
begin
  LMsg := AMessages.AddObject;
  LMsg.S['role'] := ARole;
  LContent := LMsg.O['content'];
  LContent.S['type'] := 'audio';
  LContent.S['data'] := ABase64;
  LContent.S['mimeType'] := AMimeType;
end;

procedure MCPAddPromptResource(const AMessages: TJsonArray; const ARole, AUri, AMimeType, AData: string; const ABlob: Boolean);
var
  LMsg, LContent, LRes: TJsonObject;
begin
  LMsg := AMessages.AddObject;
  LMsg.S['role'] := ARole;
  LContent := LMsg.O['content'];
  LContent.S['type'] := 'resource';
  LRes := LContent.O['resource'];
  LRes.S['uri'] := AUri;
  if (AMimeType <> '') then
  begin
    LRes.S['mimeType'] := AMimeType;
  end;

  if ABlob then
  begin
    LRes.S['blob'] := AData;
  end
  else
  begin
    LRes.S['text'] := AData;
  end;

end;

procedure MCPBuildToolResult(const ATarget: TJsonObject; const AText: string; const AIsError: Boolean);
begin
  MCPAddTextContent(ATarget.A['content'], AText);
  ATarget.B['isError'] := AIsError;
end;

function MCPNegotiateVersion(const AClientVersion: string): string;
var
  V: string;
begin
  for V in MCP_SUPPORTED_VERSIONS do
    if (V = AClientVersion) then
    begin
      Exit(AClientVersion);
    end;

  Result := MCP_PROTOCOL_VERSION;
end;

function MCPIsSupportedVersion(const AVersion: string): Boolean;
var
  V: string;
begin
  for V in MCP_SUPPORTED_VERSIONS do
    if (V = AVersion) then
    begin
      Exit(True);
    end;

  Result := False;
end;

{$REGION 'TSCMcpClientBase'}
procedure TSCMcpClientBase.StampRequestMeta(AParams: TJsonObject; const ALogLevel: string);
begin
  if FEra <> meModern then
  begin
    Exit;
  end;

  var LMeta := AParams.O['_meta'];
  LMeta.S[MCP_META_PROTOCOL_VERSION] := MCP_PROTOCOL_MODERN;

  if FClientName <> '' then
  begin
    LMeta.O[MCP_META_CLIENT_INFO].S['name'] := FClientName;
    LMeta.O[MCP_META_CLIENT_INFO].S['version'] := FClientVersion;
  end;

  { clientCapabilities 는 <b>필수</b>다 — 빈 객체라도 있어야 한다. 서버는 이걸 보고
    무엇을 요구해도 되는지 판단하므로, 없으면 -32602 로 거절당한다. }
  var LCaps := LMeta.O[MCP_META_CLIENT_CAPABILITIES];
  if FCapSampling then
  begin
    LCaps.O['sampling'];
  end;

  if FCapElicitation then
  begin
    LCaps.O['elicitation'];
  end;

  if FCapRoots then
  begin
    LCaps.O['roots'];
  end;

  if FSupportsTasks then
  begin
    LCaps.O['extensions'].O[MCP_EXT_TASKS];
  end;

  { 로그는 요청 단위 옵트인이다 — 이 필드가 없으면 서버는 notifications/message 를 내지 않는다. }
  if ALogLevel <> '' then
  begin
    LMeta.S[MCP_META_LOG_LEVEL] := ALogLevel;
  end;
end;

function TSCMcpClientBase.Discover: TJsonObject;
begin
  Result := Rpc('server/discover', nil);
end;

function TSCMcpClientBase.DetectEra: TSCMcpEra;
begin
  var LPrev := FEra;
  FEra := meModern;
  try
    var LResult := Discover;
    try
      FEra := meModern;
      Result := FEra;
      Exit;
    finally
      LResult.Free;
    end;
  except
    on E: EMCPError do
    begin
      { 주의: 인식 가능한 modern 오류는 "modern 서버인데 이 요청이 안 맞다"는 뜻이다.
        여기서 legacy 로 내려가면 말이 통하는 서버를 두고 구 규격으로 되돌아가게 된다. }
      if (E.Code = MCP_ERR_UNSUPPORTED_PROTOCOL_VERSION) or
         (E.Code = MCP_ERR_MISSING_CLIENT_CAPABILITY) or
         (E.Code = MCP_ERR_HEADER_MISMATCH) then
      begin
        FEra := meModern;
      end
      else
      begin
        FEra := meLegacy;
      end;
    end;
    on Exception do
    begin
      { 전송 오류·구 서버의 이해 불가 응답 — legacy 로 본다. }
      FEra := meLegacy;
    end;
  end;

  if FEra = meLegacy then
  begin
    { 판정에 실패했더라도 호출자가 명시적으로 modern 을 설정해 두었다면 존중한다. }
    if LPrev = meModern then
    begin
      FEra := meModern;
    end;
  end;

  Result := FEra;
end;

function TSCMcpClientBase.Rpc(const AMethod: string; const AParams: TJsonObject): TJsonObject;
var
  LReq, LResp: TJsonObject;
  LBodyStr: string;
  LBase: TJsonBaseObject;
  LErr: TJsonObject;
begin
  Inc(FIdSeq);
  LReq := TJsonObject.Create;
  try
    LReq.S['jsonrpc'] := '2.0';
    LReq.I['id'] := FIdSeq;
    LReq.S['method'] := AMethod;
    if (AParams <> nil) then
    begin
      LReq.O['params'].Assign(AParams);
      AParams.Free;
    end
    else
      LReq.O['params'];   // 빈 {}

    { modern 이면 여기서 요청별 _meta 를 채운다 — 핸드셰이크가 없으므로 매 요청이
      스스로 버전과 능력을 밝혀야 한다. }
    StampRequestMeta(LReq.O['params']);

    LBodyStr := Roundtrip(LReq.ToJSON);
  finally
    LReq.Free;
  end;

  if (Trim(LBodyStr) = '') then
    raise EMCPError.Create(JSONRPC_INTERNAL_ERROR, 'Empty response');

  try
    LBase := TJsonObject.Parse(LBodyStr);
  except
    raise EMCPError.Create(JSONRPC_PARSE_ERROR, 'Invalid JSON response');
  end;
  if not (LBase is TJsonObject) then
  begin
    LBase.Free;
    raise EMCPError.Create(JSONRPC_PARSE_ERROR, 'Invalid JSON response');
  end;

  LResp := TJsonObject(LBase);
  try
    if (LResp.Types['error'] = jdtObject) then
    begin
      LErr := LResp.O['error'];
      raise EMCPError.Create(LErr.I['code'], LErr.S['message']);
    end;

    if (LResp.Types['result'] = jdtObject) then
    begin
      { 주의: 구 서버는 resultType 을 보내지 않는다 — 없으면 'complete' 로 해석해야 한다.
        이 기본값이 없으면 legacy 응답이 전부 "알 수 없는 결과"가 된다. }
      FLastResultType := LResp.O['result'].S['resultType'];
      if FLastResultType = '' then
      begin
        FLastResultType := 'complete';
      end;

      Result := LResp.ExtractObject('result');
    end
    else
    begin
      FLastResultType := 'complete';
      Result := TJsonObject.Create;
    end;
  finally
    LResp.Free;
  end;
end;

procedure TSCMcpClientBase.NotifyMethod(const AMethod: string; const AParams: TJsonObject);
var
  LReq: TJsonObject;
begin
  LReq := TJsonObject.Create;
  try
    LReq.S['jsonrpc'] := '2.0';
    LReq.S['method'] := AMethod;
    if (AParams <> nil) then
    begin
      LReq.O['params'].Assign(AParams);
      AParams.Free;
    end;
    SendNotify(LReq.ToJSON);
  finally
    LReq.Free;
  end;
end;

function TSCMcpClientBase.RpcArray(const AMethod, AArrayKey: string): TJsonArray;
var
  LRes: TJsonObject;
begin
  LRes := Rpc(AMethod, nil);
  try
    if (LRes.Types[AArrayKey] = jdtArray) then
      Result := LRes.ExtractArray(AArrayKey)
    else
      Result := TJsonArray.Create;
  finally
    LRes.Free;
  end;
end;

function TSCMcpClientBase.RpcArrayPaged(const AMethod, AArrayKey: string): TJsonArray;
const
  MAX_PAGES = 1024;   // 페이지 무한 폭주(악성 서버) 방어.
var
  LCursor: string;
  LPrevCursor: string;
  LParams, LRes: TJsonObject;
  LArr: TJsonArray;
  I: Integer;
  LPage: Integer;
begin
  Result := TJsonArray.Create;
  try
    LCursor := '';
    LPrevCursor := #1;   // 첫 비교가 항상 다르도록.
    LPage := 0;
    repeat
      if (LCursor = '') then
        LParams := nil
      else
      begin
        LParams := TJsonObject.Create;
        LParams.S['cursor'] := LCursor;
      end;

      LRes := Rpc(AMethod, LParams);   // Rpc 가 LParams 소유권 인수
      try
        if (LRes.Types[AArrayKey] = jdtArray) then
        begin
          LArr := LRes.A[AArrayKey];
          for I := 0 to LArr.Count - 1 do
            Result.AddObject.Assign(LArr.O[I]);   // 페이지 항목을 결과로 복사
        end;
        LPrevCursor := LCursor;
        LCursor := LRes.S['nextCursor'];
      finally
        LRes.Free;
      end;
      Inc(LPage);
      // 진행성 검사: cursor 가 동일하게 반복되면 서버가 무한 루프 유도 → 중단.
      if (LCursor <> '') and (LCursor = LPrevCursor) then
      begin
        Break;
      end;

      if (LPage >= MAX_PAGES) then
      begin
        Break;
      end;

    until (LCursor = '');
  except
    Result.Free;
    raise;
  end;
end;

function TSCMcpClientBase.Initialize(const AClientName, AClientVersion: string): TJsonObject;
var
  LParams, LInfo: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['protocolVersion'] := MCP_PROTOCOL_VERSION;
  var LCaps := LParams.O['capabilities'];
  if FCapSampling then
  begin
    LCaps.O['sampling'];
  end;

  if FCapElicitation then
  begin
    LCaps.O['elicitation'];
  end;

  if FCapRoots then
  begin
    LCaps.O['roots'].B['listChanged'] := False;
  end;
  LInfo := LParams.O['clientInfo'];
  LInfo.S['name'] := AClientName;
  LInfo.S['version'] := AClientVersion;

  Result := Rpc('initialize', LParams);
  FProtocolVersion := Result.S['protocolVersion'];
  if (FProtocolVersion = '') then
  begin
    FProtocolVersion := MCP_PROTOCOL_VERSION;
  end;

  NotifyMethod('notifications/initialized', nil);
end;

function TSCMcpClientBase.ListTools: TJsonArray;
begin
  Result := RpcArrayPaged('tools/list', 'tools');
end;

function TSCMcpClientBase.CallTool(const AName: string; const AArgs: TJsonObject;
  const AProgressToken: string): TJsonObject;
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['name'] := AName;
  if (AArgs <> nil) then
  begin
    LParams.O['arguments'].Assign(AArgs);
    AArgs.Free;
  end
  else
    LParams.O['arguments'];   // 빈 {}

  // 진행률을 원하면 _meta.progressToken 을 실어 서버가 notifications/progress 를 보내게 한다.
  if (AProgressToken <> '') then
  begin
    LParams.O['_meta'].S['progressToken'] := AProgressToken;
  end;

  Result := Rpc('tools/call', LParams);
end;

function TSCMcpClientBase.ListResources: TJsonArray;
begin
  Result := RpcArrayPaged('resources/list', 'resources');
end;

function TSCMcpClientBase.ListResourceTemplates: TJsonArray;
begin
  Result := RpcArrayPaged('resources/templates/list', 'resourceTemplates');
end;

function TSCMcpClientBase.ReadResource(const AUri: string): TJsonObject;
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['uri'] := AUri;
  Result := Rpc('resources/read', LParams);
end;

procedure TSCMcpClientBase.SubscribeResource(const AUri: string);
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['uri'] := AUri;
  Rpc('resources/subscribe', LParams).Free;
end;

procedure TSCMcpClientBase.UnsubscribeResource(const AUri: string);
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['uri'] := AUri;
  Rpc('resources/unsubscribe', LParams).Free;
end;

function TSCMcpClientBase.ListPrompts: TJsonArray;
begin
  Result := RpcArrayPaged('prompts/list', 'prompts');
end;

function TSCMcpClientBase.GetPrompt(const AName: string; const AArgs: TJsonObject): TJsonObject;
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['name'] := AName;
  if (AArgs <> nil) then
  begin
    LParams.O['arguments'].Assign(AArgs);
    AArgs.Free;
  end;
  Result := Rpc('prompts/get', LParams);
end;

function TSCMcpClientBase.Complete(const ARef: TJsonObject; const AArgName, AArgValue: string): TJsonObject;
var
  LParams, LArg, LRes: TJsonObject;
begin
  LParams := TJsonObject.Create;
  if (ARef <> nil) then
  begin
    LParams.O['ref'].Assign(ARef);
    ARef.Free;
  end;
  LArg := LParams.O['argument'];
  LArg.S['name'] := AArgName;
  LArg.S['value'] := AArgValue;

  LRes := Rpc('completion/complete', LParams);
  try
    if (LRes.Types['completion'] = jdtObject) then
      Result := LRes.ExtractObject('completion')
    else
      Result := TJsonObject.Create;
  finally
    LRes.Free;
  end;
end;

procedure TSCMcpClientBase.Ping;
begin
  Rpc('ping', nil).Free;
end;

procedure TSCMcpClientBase.SetLogLevel(const ALevel: string);
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['level'] := ALevel;
  Rpc('logging/setLevel', LParams).Free;
end;

procedure TSCMcpClientBase.Cancel(const ARequestId, AReason: string);
var
  LParams: TJsonObject;
begin
  LParams := TJsonObject.Create;
  LParams.S['requestId'] := ARequestId;
  if (AReason <> '') then
  begin
    LParams.S['reason'] := AReason;
  end;
  NotifyMethod('notifications/cancelled', LParams);
end;

function TSCMcpClientBase.DispatchNotificationJson(const AJson: string): Boolean;
var
  LBase: TJsonBaseObject;
  LMsg: TJsonObject;
begin
  Result := False;
  try
    LBase := TJsonObject.Parse(AJson);
  except
    Exit(False);
  end;
  if not (LBase is TJsonObject) then
  begin
    LBase.Free;
    Exit(False);
  end;

  LMsg := TJsonObject(LBase);
  try
    if (LMsg.Types['method'] <> jdtNone) and (LMsg.Types['id'] <> jdtNone) then
    begin
      // 서버→클라 요청(method + id): 핸들러 호출 후 응답 POST
      Result := True;
      HandleServerRequest(LMsg);
    end
    else
    if (LMsg.Types['method'] <> jdtNone) and (LMsg.Types['id'] = jdtNone) then
    begin
      // 알림(method, id 없음)
      Result := True;
      if Assigned(FOnNotification) then
      begin
        if (LMsg.Types['params'] = jdtObject) then
          FOnNotification(LMsg.S['method'], LMsg.O['params'])
        else
          FOnNotification(LMsg.S['method'], nil);
      end;
    end;
  finally
    LMsg.Free;
  end;
end;

procedure TSCMcpClientBase.HandleServerRequest(const AMsg: TJsonObject);
var
  LResp, LResult, LParams: TJsonObject;
begin
  LResp := TJsonObject.Create;
  try
    LResp.S['jsonrpc'] := '2.0';
    MCPCopyId(AMsg, LResp);
    try
      if not Assigned(FOnServerRequest) then
        MCPSetError(LResp, JSONRPC_METHOD_NOT_FOUND, 'No handler: ' + AMsg.S['method'])
      else
      begin
        if (AMsg.Types['params'] = jdtObject) then
        begin
          LParams := AMsg.O['params'];
        end
        else
        begin
          LParams := nil;
        end;
        LResult := FOnServerRequest(AMsg.S['method'], LParams);
        try
          if (LResult <> nil) then
          begin
            LResp.O['result'].Assign(LResult);
          end
          else
          begin
            LResp.O['result'];
          end;
        finally
          LResult.Free;
        end;
      end;
    except
      on E: EMCPError do MCPSetError(LResp, E.Code, E.Message);
      on E: Exception do MCPSetError(LResp, JSONRPC_INTERNAL_ERROR, E.Message);
    end;
    SendNotify(LResp.ToJSON);   // 응답을 POST(서버는 202 반환)
  finally
    LResp.Free;
  end;
end;
{$ENDREGION}

// SSE 응답 텍스트의 한 data 페이로드가 JSON-RPC 응답(result/error 보유)인지.
function McpIsJsonRpcResponse(const AJson: string): Boolean;
var
  LBase: TJsonBaseObject;
begin
  Result := False;
  if (Trim(AJson) = '') then
  begin
    Exit;
  end;

  try
    LBase := TJsonObject.Parse(AJson);
  except
    Exit(False);
  end;

  try
    if (LBase is TJsonObject) then
    begin
      Result := TJsonObject(LBase).Contains('result') or TJsonObject(LBase).Contains('error');
    end;
  finally
    LBase.Free;
  end;
end;

// SSE 'data:' 필드 라인이면 값(접두어 'data:' 와 선행 공백 1개 제거)을 AValue 로 추출하고 True.
// 'data:' 라인이 아니면 False.
function McpTryParseSseData(const ALine: string; out AValue: string): Boolean;
begin
  Result := ALine.StartsWith('data:');
  if not Result then
  begin
    Exit;
  end;

  AValue := ALine.Substring(5);
  if AValue.StartsWith(' ') then
  begin
    AValue := AValue.Substring(1);
  end;
end;

// SSE(text/event-stream) 본문에서 JSON-RPC 응답(result/error) data 를 추출한다.
// MCP Streamable HTTP 표준: 서버는 응답 이전에 관련 알림/서버요청을 스트림에 보낼 수 있다
// (progress/log/elicitation 등). 응답이 아닌 이벤트는 AOnOther 로 흘려 호출자가 디스패치하게
// 하고, 첫 응답을 반환한다. 응답을 못 찾으면 마지막 data(없으면 '')를 반환한다.
function McpExtractSseJsonResponse(const ASse: string; const AOnOther: TProc<string> = nil): string;
var
  LData: string;
  LHasData: Boolean;
  LLast: string;

  procedure FlushEvent;
  begin
    if not LHasData then
    begin
      Exit;
    end;

    LLast := LData;
    if not McpIsJsonRpcResponse(LData) then
    begin
      // 응답이 아닌 메시지(알림/서버요청) — 표준상 응답보다 먼저 올 수 있다. 디스패치 위임.
      if Assigned(AOnOther) then
      begin
        AOnOther(LData);
      end;
    end;

    LData := '';
    LHasData := False;
  end;

begin
  Result := '';
  LData := '';
  LHasData := False;
  LLast := '';

  for var LLine in ASse.Replace(#13#10, #10).Replace(#13, #10).Split([#10]) do
  begin
    if (LLine = '') then
    begin
      // 이벤트 경계
      if LHasData and McpIsJsonRpcResponse(LData) then
      begin
        Exit(LData);
      end;

      FlushEvent;
      Continue;
    end;

    var LVal: string;
    if McpTryParseSseData(LLine, LVal) then
    begin
      if LHasData then
      begin
        LData := LData + #10 + LVal;
      end
      else
      begin
        LData := LVal;
      end;

      LHasData := True;
    end;
  end;

  // 빈 줄로 끝나지 않은 마지막 이벤트 처리
  if LHasData and McpIsJsonRpcResponse(LData) then
  begin
    Exit(LData);
  end;

  FlushEvent;
  Result := LLast;
end;

{$REGION 'TSCMcpClient (HTTP)'}
type
  // 생존 플래그 구현. 인터페이스 RC 로 수명 관리 → 클라가 먼저 해제돼도 클로저가 잡고 있는 동안 유효.
  TMCPAliveFlag = class(TInterfacedObject, IMCPAliveFlag)
  strict private
    FAlive: Boolean;
    function GetAlive: Boolean;
    procedure Kill;
  public
    constructor Create;
  end;

constructor TMCPAliveFlag.Create;
begin
  inherited Create;
  FAlive := True;
end;

function TMCPAliveFlag.GetAlive: Boolean;
begin
  Result := FAlive;
end;

procedure TMCPAliveFlag.Kill;
begin
  FAlive := False;
end;

constructor TSCMcpClient.Create(const AUrl: string; const AClient: ISCHttpClient);
begin
  inherited Create;
  FAlive := TMCPAliveFlag.Create;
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

destructor TSCMcpClient.Destroy;
begin
  // 큐에 남은 SSE 디스패치가 해제된 Self 를 건드리지 못하도록 생존 플래그를 먼저 끈다.
  if Assigned(FAlive) then
  begin
    FAlive.Kill;
  end;

  StopNotifications;
  DeleteSession;
  FClient := nil;
  inherited;
end;

{ Mcp-Name / Mcp-Param-* 값이 ASCII 헤더로 안전하지 않으면 base64 센티넬로 감싼다. }
function EncodeHeaderValue(const AValue: string): string;
begin
  var LSafe := AValue <> '';
  for var LCh in AValue do
  begin
    if (Ord(LCh) < 32) or (Ord(LCh) > 126) then
    begin
      LSafe := False;
      Break;
    end;
  end;

  { 앞뒤 공백이 있거나 센티넬 모양이면 그대로 실을 수 없다(수신 측이 오해한다). }
  if LSafe and ((AValue <> AValue.Trim) or
                (AValue.StartsWith('=?base64?') and AValue.EndsWith('?='))) then
  begin
    LSafe := False;
  end;

  if LSafe then
  begin
    Result := AValue;
    Exit;
  end;

  Result := '=?base64?' + TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(AValue)) + '?=';
end;

procedure TSCMcpClient.ApplyStandardHeaders(const ARequest: ISCHttpClientRequest; const ABodyJson: string);
begin
  try
    var LObj := TJsonObject.Parse(ABodyJson) as TJsonObject;
    try
      var LMethod := LObj.S['method'];
      if LMethod = '' then
      begin
        Exit;
      end;

      ARequest.Header('Mcp-Method', LMethod);

      { Mcp-Name 은 대상을 지목하는 세 메서드에만 붙인다. }
      var LName := '';
      if (LMethod = 'tools/call') or (LMethod = 'prompts/get') then
      begin
        LName := LObj.O['params'].S['name'];
      end
      else
      if LMethod = 'resources/read' then
      begin
        LName := LObj.O['params'].S['uri'];
      end;

      if LName <> '' then
      begin
        ARequest.Header('Mcp-Name', EncodeHeaderValue(LName));
      end;
    finally
      LObj.Free;
    end;
  except
    { 본문이 JSON 이 아니면 헤더를 붙일 근거가 없다 — 서버가 파싱 오류로 답한다. }
  end;
end;

function TSCMcpClient.BuildRequest(const AMethod: TSCHttpMethod): ISCHttpClientRequest;
begin
  Result := FClient.NewRequest
    .Method(AMethod)
    .Url(FUrl);

  { 주의: modern 에는 프로토콜 세션이 없다 — 세션 헤더를 보내면 안 된다(서버는 무시하지만
    구 규격을 말한다는 신호가 되어 중간자가 오해할 수 있다). }
  if (FEra <> meModern) and (FSessionId <> '') then
  begin
    Result := Result.Header('Mcp-Session-Id', FSessionId);
  end;

  if FEra = meModern then
  begin
    { modern 은 버전 헤더가 <b>필수</b>이며 본문 _meta 와 같아야 한다. }
    Result := Result.Header('MCP-Protocol-Version', MCP_PROTOCOL_MODERN);
  end
  else
  if (FProtocolVersion <> '') then
  begin
    Result := Result.Header('MCP-Protocol-Version', FProtocolVersion);
  end;

  if (FAccessToken <> '') then
  begin
    Result := Result.Bearer(FAccessToken);
  end;

  if (FAuthHeaderName <> '') then
  begin
    Result := Result.Header(FAuthHeaderName, FAuthHeaderValue);
  end;
end;

procedure TSCMcpClient.SetAuthHeader(const AName, AValue: string);
begin
  FAuthHeaderName := AName;
  FAuthHeaderValue := AValue;
end;

function TSCMcpClient.PostBody(const ABodyJson: string; out AStatusCode: Integer): string;
var
  LReq: ISCHttpClientRequest;
  LResp: ISCHttpClientResponse;
  LSid: string;
begin
  Result := '';
  AStatusCode := 0;

  LReq := BuildRequest(hmPost);
  LReq.Accept('application/json, text/event-stream');
  LReq.ContentType('application/json');

  { 주의: modern 은 본문의 일부를 헤더로 복제해야 한다. 중간자가 본문을 파싱하지 않고
    라우팅할 수 있게 하려는 것이고, 서버는 둘이 같은지 검사한다(-32020). }
  if FEra = meModern then
  begin
    ApplyStandardHeaders(LReq, ABodyJson);
  end;

  LReq.Body(ABodyJson);

  LResp := LReq.Send;
  if not Assigned(LResp) then
  begin
    Exit;
  end;

  AStatusCode := LResp.StatusCode;

  // 세션 만료(404) — 표준: 클라이언트는 새 InitializeRequest 로 세션을 다시 시작해야 한다.
  // 여기서는 세션 id 를 비워 다음 Initialize 가 새 세션으로 시작되게 한다(호출자가 재초기화).
  if (AStatusCode = 404) and (FSessionId <> '') then
  begin
    FSessionId := '';
  end;

  LSid := LResp.GetHeader('Mcp-Session-Id');
  if (LSid <> '') then
  begin
    FSessionId := LSid;
  end;

  Result := LResp.Body;

  // Streamable HTTP: POST 응답이 SSE(text/event-stream)일 수 있다. 표준상 응답 이전에 관련
  // 알림/서버요청(progress/log 등)이 올 수 있으므로, 그것들을 DispatchNotificationJson 으로
  // 흘려(OnNotification/OnServerRequest 로 전달) 유실을 막고, 응답만 추출해 반환한다.
  var LCType := LResp.GetHeader('Content-Type');
  if LCType.ToLower.Contains('text/event-stream')
    or Result.TrimLeft.StartsWith('event:')
    or Result.TrimLeft.StartsWith('data:') then
  begin
    Result := McpExtractSseJsonResponse(Result,
      procedure(AOther: string)
      begin
        DispatchNotificationJson(AOther);
      end);
  end;
end;

function TSCMcpClient.Roundtrip(const ARequestJson: string): string;
var
  LStatus: Integer;
begin
  Result := PostBody(ARequestJson, LStatus);
end;

procedure TSCMcpClient.SendNotify(const ANotifyJson: string);
var
  LStatus: Integer;
begin
  PostBody(ANotifyJson, LStatus);   // 202 기대, 본문 무시
end;

procedure TSCMcpClient.StartNotifications;
var
  LReq: ISCHttpClientRequest;
  LAlive: IMCPAliveFlag;   // 클로저가 캡처하므로 var 블록에 선언(인라인 캡처 금지)
begin
  if Assigned(FStreamHandle) and (not FStreamHandle.IsDone) then
  begin
    Exit;
  end;

  StopNotifications;   // 종료된 이전 핸들 정리(없으면 no-op)

  FSseData := '';
  FSseHasData := False;
  FSsePartial := '';

  LReq := BuildRequest(hmGet);
  LReq.Accept('text/event-stream');

  // 생존 플래그를 클로저가 값으로 캡처(인터페이스 RC). 콜백은 메인 스레드에서 실행되며
  // Destroy 도 메인 스레드에서 Kill 을 먼저 호출하므로, 해제된 Self 접근(UAF)을 차단한다.
  LAlive := FAlive;
  FStreamHandle := LReq.SendStream(
    procedure(const AChunk: string; ADone: Boolean; const AError: string)
    begin
      if (not Assigned(LAlive)) or (not LAlive.Alive) then
      begin
        // 클라이언트가 이미 해제됨 → Self 접근 금지.
        Exit;
      end;

      if ADone then
      begin
        // 스트림 종료(정상/오류). 재연결·오류 전파는 현재 범위 밖(YAGNI).
        Exit;
      end;

      ProcessSseChunk(AChunk);
    end);
end;

procedure TSCMcpClient.StopNotifications;
begin
  if not Assigned(FStreamHandle) then
  begin
    Exit;
  end;

  FStreamHandle.Cancel;
  FStreamHandle := nil;
end;

procedure TSCMcpClient.DeleteSession;
begin
  // MCP Streamable HTTP: 세션 종료를 서버에 알림(best-effort). 실패는 무시.
  if (FSessionId = '') or (not Assigned(FClient)) then
  begin
    Exit;
  end;

  try
    BuildRequest(hmDelete).Send;
  except
    // 종료 경로 — 네트워크 오류 무시.
  end;
end;

procedure TSCMcpClient.ProcessSseChunk(const AChunk: string);
begin
  // AChunk 는 SSE raw 텍스트. 하나의 논리 라인이 두 청크에 걸쳐 쪼개질 수 있으므로
  // 직전 호출에서 남은 미완성 라인(FSsePartial)을 앞에 붙인 뒤 개행으로 분할한다.
  // 마지막 조각이 개행으로 끝나지 않으면 미완성으로 보고 다음 청크까지 보관한다.
  var LData := FSsePartial + AChunk.Replace(#13#10, #10).Replace(#13, #10);
  FSsePartial := '';

  var LLines := LData.Split([#10]);

  // 마지막 조각이 완결되었는지 여부: 입력이 개행으로 끝났으면 모든 라인이 완결.
  var LComplete := LData.EndsWith(#10);
  var LCount := Length(LLines);
  if (not LComplete) and (LCount > 0) then
  begin
    // 마지막 조각은 미완성 → 보관 후 처리 대상에서 제외.
    FSsePartial := LLines[LCount - 1];
    Dec(LCount);
  end;

  for var I := 0 to LCount - 1 do
  begin
    ProcessSseLine(LLines[I]);
  end;
end;

procedure TSCMcpClient.ProcessSseLine(const ALine: string);
begin
  if (ALine = '') then
  begin
    // 빈 줄 = 이벤트 경계 → dispatch
    if FSseHasData then
    begin
      DispatchNotificationJson(FSseData);   // 파싱 실패 시 무시(반환값 불필요)
      FSseData := '';
      FSseHasData := False;
    end;

    Exit;
  end;

  if (ALine[1] = ':') then
  begin
    Exit;   // 주석 라인
  end;

  var LVal: string;
  if McpTryParseSseData(ALine, LVal) then
  begin
    if FSseHasData then
    begin
      FSseData := FSseData + #10 + LVal;
    end
    else
    begin
      FSseData := LVal;
    end;

    FSseHasData := True;
  end;
  // event:/id:/retry: 등 기타 필드는 무시
end;

function TSCMcpClient.DiscoverProtectedResource: TJsonObject;
begin
  Result := nil;
  // FUrl 에서 origin(scheme://authority) 추출
  var LOrigin := FUrl;
  var LP := Pos('://', FUrl);
  if (LP > 0) then
  begin
    var LQ := Pos('/', FUrl, LP + 3);
    if (LQ > 0) then
    begin
      LOrigin := Copy(FUrl, 1, LQ - 1);
    end;
  end;

  var LResp := FClient.Get(LOrigin + '/.well-known/oauth-protected-resource');
  if not Assigned(LResp) or (LResp.StatusCode <> 200) then
  begin
    Exit;
  end;

  var LStr := LResp.Body;
  if (Trim(LStr) = '') then
  begin
    Exit;
  end;

  var LBase: TJsonBaseObject;
  try
    LBase := TJsonObject.Parse(LStr);
  except
    // JSON 파싱 실패 시 nil 반환 (디스커버리는 best-effort)
    Exit(nil);
  end;

  if (LBase is TJsonObject) then
  begin
    Result := TJsonObject(LBase);
  end
  else
  begin
    LBase.Free;
  end;
end;
{$ENDREGION}

end.
