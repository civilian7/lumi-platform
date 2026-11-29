/// <summary>전송 계층과 무관한 JSON-RPC 2.0 / MCP(Model Context Protocol) 코어.</summary>
/// <remarks>
///   <para>HTTP/stdio 등 전송 방식과 완전히 분리되어 있다 — 요청 JSON 문자열을 받아 응답 JSON
///   문자열을 반환할 뿐이며, 실제 전송(예: TSCMcpServer)은 이 클래스를 감싸는 상위 계층이 담당한다.</para>
///
///   <para><b>dual-era 서버</b>다. 두 세대의 MCP 를 같은 엔드포인트에서 동시에 받는다.</para>
///   <list type="bullet">
///     <item><b>modern</b>(2026-07-28~): 핸드셰이크가 없다. 모든 요청이 <c>params._meta</c> 에 {lint:keep}
///     프로토콜 버전·클라이언트 능력을 싣고, 서버는 요청 하나하나를 독립적으로 처리한다.</item>
///     <item><b>legacy</b>(2025-11-25 이하): <c>initialize</c> 핸드셰이크로 세션을 연다. {lint:keep}
///     2025-06-18·2025-03-26 요청은 그대로 에코해 협상한다.</item> {lint:keep}
///   </list>
///
///   <para>주의: 세대 판정은 <b>요청 하나만 보고</b> 한다 — <c>params._meta</c> 에
///   <c>io.modelcontextprotocol/protocolVersion</c> 이 있으면 modern, 없으면 legacy.
///   연결이나 이전 요청에 기대지 않는다(그것이 stateless 의 요지다). legacy 클라이언트도
///   <c>_meta.progressToken</c> 은 보내므로 <b>_meta 의 유무가 아니라 그 키의 유무</b>로 갈라야 한다.</para>
///
///   <para>modern 세대에서는 제거된 메서드(<c>initialize</c>·<c>ping</c>·<c>logging/setLevel</c>)를
///   -32601 로 거절한다. 세대 판정이 자동으로 갈라 주므로 legacy 클라이언트는 영향받지 않는다.</para>
/// </remarks>
unit SCMcp.Protocol;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.NetEncoding,
  SCJson,
  SCLog,
  SCMcp.Types,
  SCMcp.ToolRegistry;
{$ENDREGION}

{ MCP 어휘(프로토콜 버전·예약 _meta 키·확장 식별자·오류 코드·세대/캐시/작업상태 열거형)는
  SCMcp.Types 에 둔다 — 클라이언트(SCHttp.Mcp)도 같은 값을 봐야 하는데, 그러자고 이 유닛을
  uses 하면 서버 유닛 전체가 FBNet.Client 에 암묵 링크돼 E2199 가 난다. }

type

  /// <summary>
  ///   비동기 작업 하나(Tasks 확장 <c>io.modelcontextprotocol/tasks</c>).
  /// </summary>
  /// <remarks>
  ///   주의: 작업 id 는 <b>연결과 무관한 내구성 있는 핸들</b>이다. 클라이언트가 끊겼다 붙어도
  ///   같은 id 로 폴링을 이어 간다 — 그것이 "연결을 붙잡지 않는다"는 이 확장의 요지다.
  /// </remarks>
  TSCMcpTask = class
  public
    TaskId: string;
    Status: TSCMcpTaskStatus;
    StatusMessage: string;
    /// <summary>완료 시 원래 요청이 동기로 돌려줬을 결과 텍스트.</summary>
    ResultText: string;
    /// <summary>실패 시 오류 메시지.</summary>
    ErrorMessage: string;
    /// <summary>입력 대기 시 클라이언트가 채워 줘야 할 요청들(JSON).</summary>
    InputRequestsJson: string;
    /// <summary><c>tasks/update</c> 로 받은 응답(JSON). 도구가 읽는다.</summary>
    InputResponsesJson: string;
  end;

  /// <summary>도구가 "이 요청은 작업 핸들로 끝낸다"고 알리는 예외(Tasks 확장).</summary>
  /// <remarks>MRTR 의 <see cref="EMcpInputRequired"/> 와 같은 방식이다 — 실패가 아니라 흐름 전환이다.</remarks>
  EMcpTaskHandle = class(Exception)
  public
    TaskId: string;
  end;

  /// <summary>
  ///   <c>subscriptions/listen</c> 이 옵트인한 알림 종류.
  /// </summary>
  /// <remarks>
  ///   주의: 서버는 <b>클라이언트가 명시적으로 요청하지 않은 알림을 보내면 안 된다</b>.
  ///   구 규격의 <c>listChanged</c> 능력 광고는 "보낼 수 있다"였지만, 여기서는
  ///   구독 요청이 "보내라"까지 정한다.
  /// </remarks>
  TSCMcpNotificationFilter = record
    ToolsListChanged: Boolean;
    PromptsListChanged: Boolean;
    ResourcesListChanged: Boolean;
    /// <summary>변경 통지를 받을 리소스 URI 목록.</summary>
    ResourceUris: TArray<string>;

    /// <summary>이 구독이 해당 URI 의 변경 통지를 원하는지.</summary>
    function WantsResource(const AUri: string): Boolean;
  end;

  /// <summary>
  ///   열려 있는 <c>subscriptions/listen</c> 하나. 내부용이다.
  /// </summary>
  /// <remarks>
  ///   구독 식별자는 <c>subscriptions/listen</c> 요청의 JSON-RPC id 다. 그래서 id 의
  ///   <b>원래 JSON 타입</b>(숫자/문자열)을 기억해 둔다 — 알림의
  ///   <c>_meta.subscriptionId</c> 에 같은 타입으로 실어야 클라이언트가 대조할 수 있다.
  /// </remarks>
  TSCMcpSubscription = class
  public
    /// <summary>id 의 문자열 표현. 레지스트리 키로 쓴다.</summary>
    IdText: string;
    /// <summary>id 가 JSON 숫자였는지.</summary>
    IdIsNumber: Boolean;
    Filter: TSCMcpNotificationFilter;
    /// <summary>이 구독의 알림이 나갈 채널(HTTP=이 요청의 SSE, stdio=stdout).</summary>
    Sink: TProc<string>;
  end;

  /// <summary>tools/call 처리 직전에 발생하는 이벤트. AAllow 를 False 로 설정하면 도구 실행이
  /// 거부되고 isError content 응답이 반환된다(JSON-RPC 프로토콜 오류가 아님).</summary>
  TSCMcpToolCallEvent = procedure(Sender: TObject; const AToolName: string; const AArgs: TJsonObject; var AAllow: Boolean) of object;

  /// <summary>리소스 없음 — ISCMcpResourceProvider.ReadResource 에서 URI 미존재 시 발생.
  /// 프로토콜이 이를 JSON-RPC -32002(Resource not found)로 매핑한다.</summary>
  EMcpResourceNotFound = class(Exception);

  /// <summary>메인 스레드가 정한 시간 안에 도구를 실행하지 못했다(<see cref="TSCMcpProtocol.MainThreadTimeoutMs"/>).</summary>
  /// <remarks>도구 결과(isError)로 돌아간다 — 클라이언트가 끝없이 기다리지 않게.</remarks>
  EMcpMainThreadTimeout = class(Exception);

  /// <summary>프롬프트 오류(미존재/필수 인자 누락 등) — 프로토콜이 -32602(Invalid params)로 매핑.</summary>
  EMcpPromptError = class(Exception);

  /// <summary>
  ///   도구·프롬프트·리소스 핸들러가 "클라이언트에게 더 물어봐야 한다"고 알리는 예외.
  /// </summary>
  /// <remarks>
  ///   <para>MCP 2026-07-28 의 <b>Multi Round-Trip Requests(MRTR)</b> 를 구현한다. {lint:keep}
  ///   구 규격에서 서버는 처리 도중 클라이언트에게 <c>elicitation/create</c> 같은
  ///   요청을 <b>직접 보냈다</b>. 이제는 그럴 수 없다 — 서버는 결과로
  ///   <c>resultType:"input_required"</c> 를 돌려주고 <b>그 요청은 거기서 끝난다</b>.
  ///   클라이언트가 입력을 모아 <b>새 id 로 같은 요청을 다시</b> 보낸다.</para>
  ///
  ///   <para>주의: 그래서 서버는 왕복 사이에 아무 상태도 들고 있지 않아도 된다. 필요한 문맥은
  ///   <c>RequestState</c> 에 담아 보내고 클라이언트가 그대로 돌려준다. 이것이 이 설계의
  ///   목적이다 — 상태 공유 저장소도, 세션 고정 로드밸런싱도 필요 없어진다.</para>
  ///
  ///   <para>주의: <c>RequestState</c> 는 <b>공격자가 만질 수 있는 입력</b>이다. 클라이언트를
  ///   거쳐 오기 때문이다. 권한·자원 접근·업무 판단에 영향을 준다면 반드시 무결성
  ///   보호(HMAC/AEAD)를 걸고 검증에 실패하면 거절해야 한다. 변조돼도 요청이 실패하는
  ///   것 말고 나쁜 일이 없을 때만 생략할 수 있다.</para>
  /// </remarks>
  EMcpInputRequired = class(Exception)
  public
    /// <summary>클라이언트가 채워 줘야 할 요청들. <c>InputRequests</c> 맵 JSON(키=서버가 정한 식별자).</summary>
    InputRequestsJson: string;
    /// <summary>재시도 때 그대로 돌아올 불투명 문자열. 클라이언트는 열어 보지 않는다.</summary>
    RequestState: string;
  end;

  /// <summary>MCP resources/list 항목. Title/Description/MimeType 는 선택(빈 문자열이면 생략),
  /// Size 는 -1 이면 생략.</summary>
  TSCMcpResource = record
    Uri: string;
    Name: string;
    Title: string;
    Description: string;
    MimeType: string;
    Size: Int64;
  end;

  /// <summary>MCP resources/read 결과 1건. IsBlob=False 면 Text, True 면 BlobBase64(base64) 사용.</summary>
  TSCMcpResourceContent = record
    Uri: string;
    MimeType: string;
    Text: string;
    IsBlob: Boolean;
    BlobBase64: string;
  end;

  /// <summary>리소스 공급자 — 소비자가 구현해 프로토콜에 주입. 미주입이면 resources 능력 미광고.</summary>
  ISCMcpResourceProvider = interface
    ['{6E2A1B44-9C3D-4F17-A5E8-3B7C1D9F2A61}']
    /// <summary>resources/list 항목 목록을 반환한다.</summary>
    function ListResources: TArray<TSCMcpResource>;
    /// <summary>URI 로 리소스 내용을 반환한다. 미존재면 EMcpResourceNotFound 를 발생시킨다.</summary>
    function ReadResource(const AUri: string): TSCMcpResourceContent;
  end;

  /// <summary>MCP prompts/list 의 인자 스펙 1건.</summary>
  TSCMcpPromptArgument = record
    Name: string;
    Description: string;
    Required: Boolean;
  end;

  /// <summary>MCP prompts/list 항목. Title/Description 선택, Arguments 는 인자 스펙 목록.</summary>
  TSCMcpPrompt = record
    Name: string;
    Title: string;
    Description: string;
    Arguments: TArray<TSCMcpPromptArgument>;
  end;

  /// <summary>prompts/get 결과 메시지 1건(v1: 텍스트 콘텐츠만). Role='user'|'assistant'.</summary>
  TSCMcpPromptMessage = record
    Role: string;
    Text: string;
  end;

  /// <summary>prompts/get 결과 — 설명 + 메시지 목록.</summary>
  TSCMcpPromptResult = record
    Description: string;
    Messages: TArray<TSCMcpPromptMessage>;
  end;

  /// <summary>프롬프트 공급자 — 소비자가 구현해 프로토콜에 주입. 미주입이면 prompts 능력 미광고.</summary>
  ISCMcpPromptProvider = interface
    ['{A1D5F3C2-7B84-4E19-9F6A-2C8E1B5D7F33}']
    /// <summary>prompts/list 항목 목록을 반환한다.</summary>
    function ListPrompts: TArray<TSCMcpPrompt>;
    /// <summary>이름+인자로 프롬프트를 렌더링해 반환한다. 미존재/인자오류면 EMcpPromptError.</summary>
    function GetPrompt(const AName: string; AArgs: TJsonObject): TSCMcpPromptResult;
  end;

  /// <summary>completion/complete 의 참조 대상 — 프롬프트 인자 또는 리소스 템플릿 변수.</summary>
  TSCMcpCompletionRef = record
    RefType: string;   // 'ref/prompt' | 'ref/resource'
    Name: string;      // ref/prompt: 프롬프트 이름
    Uri: string;       // ref/resource: 리소스 URI 템플릿
  end;

  /// <summary>인자 자동완성 공급자 — 소비자가 구현해 주입. 미주입이면 completions 능력 미광고.</summary>
  ISCMcpCompletionProvider = interface
    ['{2F9B4C61-8D37-4A52-B1E9-7C4D2A8F5E14}']
    /// <summary>참조/인자명/현재값에 대한 자동완성 후보를 반환한다(최대 100개 권장).</summary>
    function Complete(const ARef: TSCMcpCompletionRef; const AArgName, AArgValue: string): TArray<string>;
  end;

  /// <summary>현재 처리 중인 tools/call 의 실행 컨텍스트 — 도구 메서드가 진행률/로그 알림을 보내고
  /// 취소 여부를 폴링하는 데 쓴다. TSCMcpContext.Current 로 얻는다(전역 McpReportProgress/McpLog
  /// 대신 응집적·테스트 가능한 접근). 컨텍스트 밖(전송 채널/토큰 없음)에서는 모든 호출이 no-op/False.</summary>
  ISCMcpToolContext = interface
    ['{7D3E9A21-4C58-4B1F-8E6A-1F9C2D4B7A85}']
    /// <summary>진행률 알림(notifications/progress). progressToken 없으면 no-op.</summary>
    procedure ReportProgress(AProgress: Double; ATotal: Double = -1; const AMessage: string = '');
    /// <summary>로그 알림(notifications/message). 전송 채널 없으면 no-op.</summary>
    procedure Log(const ALevel, ALogger, AMessage: string);
    /// <summary>이전 왕복에서 요청했던 입력에 대한 클라이언트의 응답(<c>InputResponses</c> 맵).
    /// 첫 호출이거나 응답이 없으면 nil. 프로토콜이 소유하므로 해제하지 말 것.</summary>
    function InputResponses: TJsonObject;
    /// <summary>이전 왕복에서 서버가 실어 보낸 불투명 상태. 없으면 빈 문자열.</summary>
    /// <remarks>주의: 공격자가 만질 수 있는 값이다 — <see cref="EMcpInputRequired"/> 참조.</remarks>
    function RequestState: string;
    /// <summary>클라이언트가 이 요청을 취소(notifications/cancelled)했는지. 도구가 폴링해 조기 중단.</summary>
    function IsCancelled: Boolean;
    /// <summary>이 요청의 progressToken(없으면 빈 문자열).</summary>
    function ProgressToken: string;
  end;

  /// <summary>현재 스레드의 도구 실행 컨텍스트 접근자. 어느 클래스/함수에서든 Current 로 얻는다
  /// (상속 강제 없음 — RTTI 로 등록한 순수 클래스에서도 동작).</summary>
  TSCMcpContext = class
  public
    /// <summary>현재 tools/call 처리 스레드의 컨텍스트. 컨텍스트 밖이면 no-op 컨텍스트를 반환한다
    /// (Assigned 검사 불필요 — 항상 유효한 인터페이스).</summary>
    class function Current: ISCMcpToolContext; static;
  end;

  /// <summary>도구 클래스용 선택적 편의 베이스. 상속하면 Context 로 실행 컨텍스트에 접근한다
  /// (강제 아님 — 순수 TObject 도 RTTI 로 그대로 등록 가능). Context 는 protected 라 도구로 노출되지 않는다.</summary>
  TSCMcpTool = class
  protected
    /// <summary>현재 도구 실행 컨텍스트(= TSCMcpContext.Current).</summary>
    function Context: ISCMcpToolContext;
  end;

  /// <summary>도구 레지스트리를 주입받아 JSON-RPC 2.0 요청을 MCP 규격에 따라 처리하는 전송무관 코어.</summary>
  TSCMcpProtocol = class
  private
    FCacheScope: TSCMcpCacheScope;
    FCacheTtlMs: Integer;
    FCancelLock: TCriticalSection;
    FCancelled: TDictionary<string, Boolean>;
    FCompletionProvider: ISCMcpCompletionProvider;
    FDispatchLock: TCriticalSection;
    FInstructions: string;
    FLoggingEnabled: Boolean;
    FLogLevel: string;
    FMarshalToMainThread: Boolean;
    FMainThreadTimeoutMs: Cardinal;
    FOnMainThreadBusy: TFunc<string>;
    /// <summary>메인 스레드에 넘겼지만 아직 끝나지 않은 일 수(시간 초과로 먼저 돌아온 것 포함).</summary>
    FPendingMarshaled: Integer;
    FNotifySink: TProc<string>;
    FPromptProvider: ISCMcpPromptProvider;
    FPromptsListChanged: Boolean;
    FRegistry: TSCMcpToolRegistry;
    FStopping: Boolean;
    FResourceProvider: ISCMcpResourceProvider;
    FResourcesListChanged: Boolean;
    FServerName: string;
    FServerVersion: string;
    FSubLock: TCriticalSection;
    FSubscriptions: TObjectDictionary<string, TSCMcpSubscription>;
    FTaskLock: TCriticalSection;
    FTaskPollIntervalMs: Integer;
    FTaskSeq: Integer;
    FTaskTtlMs: Integer;
    FTasks: TObjectDictionary<string, TSCMcpTask>;
    FTasksEnabled: Boolean;
    FToolsListChanged: Boolean;

    FOnToolCall: TSCMcpToolCallEvent;

    procedure AddCapabilities(AInto: TJsonObject);
    function BuildCompletionResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildDiscoverResponse(const AId: TJsonDataValueHelper): string;
    function BuildInputRequiredResponse(const AId: TJsonDataValueHelper; AInputRequired: EMcpInputRequired): string;
    function BuildErrorResponse(const AId: TJsonDataValueHelper; ACode: Integer; const AMessage: string): string;
    function BuildInitializeResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildUnsupportedVersionResponse(const AId: TJsonDataValueHelper; const ARequested: string): string;
    function FinishResult(AEnv: TJsonObject; ACacheable: Boolean = False): string;
    procedure FanOutNotification(const AMethod: string; AParams: TJsonObject;
      const AWants: TFunc<TSCMcpSubscription, Boolean>);
    function BuildTaskHandleResponse(const AId: TJsonDataValueHelper; const ATaskId: string): string;
    function BuildTasksCancelResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildTasksGetResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildTasksUpdateResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function ClientSupportsTasks: Boolean;
    procedure FillTaskFields(ATask: TSCMcpTask; AInto: TJsonObject);
    function OpenSubscription(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    procedure SendSubscriptionNotif(ASub: TSCMcpSubscription; const AMethod: string; AParams: TJsonObject);
    function BuildPingResponse(const AId: TJsonDataValueHelper): string;
    function BuildPromptsGetResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildPromptsListResponse(const AId: TJsonDataValueHelper): string;
    function BuildResourcesListResponse(const AId: TJsonDataValueHelper): string;
    function BuildResourcesReadResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildToolResultEnvelope(const AId: TJsonDataValueHelper; const AText: string; AIsError: Boolean): string;
    function BuildToolsCallResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
    function BuildToolsListResponse(const AId: TJsonDataValueHelper): string;
    function DispatchRequest(AReq: TJsonObject): string;
    function NegotiateProtocolVersion(const AClientVersion: string): string;
    function NewEnvelope(const AId: TJsonDataValueHelper): TJsonObject;
    procedure RunMarshaled(const AProc: TThreadProcedure);
    function SetupRequestEra(AReq: TJsonObject; out AError: string): Boolean;
  public
    /// <summary>프로토콜 코어를 생성한다.</summary>
    /// <param name="ARegistry">도구 조회/호출에 쓰일 레지스트리. 소유권은 이전되지 않으며
    /// 호출자가 생성/해제를 책임진다(본 클래스는 참조만 보관).</param>
    /// <param name="AServerName">initialize 응답의 serverInfo.name 에 쓰일 서버 이름</param>
    /// <param name="AServerVersion">initialize 응답의 serverInfo.version 에 쓰일 서버 버전</param>
    constructor Create(ARegistry: TSCMcpToolRegistry; const AServerName, AServerVersion: string);
    destructor Destroy; override;

    /// <summary>JSON-RPC 2.0 요청 문자열 하나를 처리해 응답 문자열을 반환한다.</summary>
    /// <param name="ARequestJson">JSON-RPC 2.0 요청 JSON 문자열</param>
    /// <param name="AIsNotification">요청에 id 가 없는 알림(notification)이면 True.
    /// True 인 경우 반환값은 항상 빈 문자열이며, 호출자는 응답 본문 없이 처리해야 한다(예: HTTP 202).</param>
    /// <returns>JSON-RPC 2.0 응답 JSON 문자열. 알림이면 빈 문자열('')</returns>
    function Handle(const ARequestJson: string; out AIsNotification: Boolean): string; overload;
    /// <summary>요청별 알림 sink 을 지정해 처리한다. 처리 중 progress/log 알림이 이 sink 으로 나간다
    /// (HTTP=이 요청의 SSE 스트림, stdio=stdout). ARequestSink=nil 이면 요청별 알림은 무시된다.</summary>
    function Handle(const ARequestJson: string; out AIsNotification: Boolean; const ARequestSink: TProc<string>): string; overload;

    /// <summary>서버→클라 알림 하나를 전송한다(NotifySink 로 위임). AParams 는 호출자가 소유·해제,
    /// nil 이면 params 없이 보낸다. NotifySink 미설정이면 무시(전송 채널 없음).</summary>
    procedure SendNotification(const AMethod: string; AParams: TJsonObject);
    /// <summary>notifications/tools/list_changed 를 전송한다(도구 목록 변경 통지).</summary>
    procedure NotifyToolsListChanged;
    /// <summary>notifications/resources/list_changed 를 전송한다.</summary>
    procedure NotifyResourcesListChanged;
    /// <summary>notifications/prompts/list_changed 를 전송한다.</summary>
    procedure NotifyPromptsListChanged;
    /// <summary>리소스 하나가 바뀌었음을 구독자에게 알린다(notifications/resources/updated).</summary>
    /// <param name="AUri">바뀐 리소스의 URI. 이 URI 를 구독한 스트림에만 나간다.</param>
    /// <remarks>구 규격의 resources/subscribe 를 대신하는 경로다. legacy 브로드캐스트
    /// 채널로는 나가지 않는다 — 구 클라이언트는 구독한 적이 없기 때문이다.</remarks>
    procedure NotifyResourceUpdated(const AUri: string);

    /// <summary>구독이 아직 열려 있는지. 전송 계층이 스트림을 붙잡을지 판단하는 데 쓴다.</summary>
    function IsSubscriptionOpen(const ASubId: string): Boolean;
    /// <summary>새 비동기 작업을 만들고 그 id 를 돌려준다(Tasks 확장).</summary>
    /// <param name="AStatusMessage">초기 상태 메시지(선택).</param>
    /// <returns>작업 id. 도구가 배경 스레드에 넘겨 진행 상황을 갱신하는 데 쓴다.</returns>
    function CreateTask(const AStatusMessage: string = ''): string;
    /// <summary>작업을 완료 처리한다. 다음 <c>tasks/get</c> 이 이 결과를 돌려준다.</summary>
    procedure CompleteTask(const ATaskId, AResultText: string);
    /// <summary>작업을 실패 처리한다.</summary>
    procedure FailTask(const ATaskId, AMessage: string);
    /// <summary>작업의 진행 상태 메시지를 갱신한다(상태는 working 유지).</summary>
    procedure UpdateTaskStatus(const ATaskId, AMessage: string);
    /// <summary>작업을 입력 대기로 돌린다. 클라이언트가 <c>tasks/update</c> 로 채운다.</summary>
    procedure RequireTaskInput(const ATaskId, AInputRequestsJson: string);
    /// <summary>작업이 <c>tasks/update</c> 로 받은 응답 JSON. 없으면 빈 문자열.</summary>
    function TaskInputResponses(const ATaskId: string): string;

    /// <summary>구독을 정상 종료한다 — 원래 요청에 빈 결과를 답한 뒤 목록에서 지운다.</summary>
    /// <remarks>
    ///   주의: 이 빈 응답이 "정상 종료"의 신호다. 응답 없이 스트림만 끊기면 클라이언트는
    ///   비정상 절단으로 보고 재연결을 시도한다 — 서버 종료 시 그 차이가 중요하다.
    /// </remarks>
    procedure CloseSubscription(const ASubId: string);
    /// <summary>열린 구독을 모두 정상 종료한다(서버 종료 시).</summary>
    procedure CloseAllSubscriptions;
    /// <summary>요청 id 가 클라이언트의 notifications/cancelled 로 취소됐는지 검사한다.
    /// 도구 핸들러가 폴링해 조기 중단하는 데 쓴다(주로 동시 요청 전송에서 유효).</summary>
    function IsCancelled(const ARequestId: string): Boolean;

    /// <summary>서버→클라 알림 전송 채널. 전송(stdio=stdout, HTTP+SSE 등)이 주입한다.
    /// 인자는 완성된 JSON-RPC 알림 문자열. nil(기본)이면 알림은 전송되지 않는다.</summary>
    property NotifySink: TProc<string> read FNotifySink write FNotifySink;
    /// <summary>True + NotifySink 설정 시 initialize 가 capabilities.tools.listChanged=true 를 광고한다.</summary>
    property ToolsListChanged: Boolean read FToolsListChanged write FToolsListChanged;
    /// <summary>True + NotifySink + ResourceProvider 설정 시 resources.listChanged=true 를 광고한다.</summary>
    property ResourcesListChanged: Boolean read FResourcesListChanged write FResourcesListChanged;
    /// <summary>True + NotifySink + PromptProvider 설정 시 prompts.listChanged=true 를 광고한다.</summary>
    property PromptsListChanged: Boolean read FPromptsListChanged write FPromptsListChanged;

    /// <summary>True 면 logging 능력을 광고하고 logging/setLevel 을 처리한다. 도구 핸들러는
    /// McpLog 로 로그를 클라이언트에 보낼 수 있다. 기본 False.</summary>
    property LoggingEnabled: Boolean read FLoggingEnabled write FLoggingEnabled;
    /// <summary>인자 자동완성 공급자. 주입하면 completions 능력을 광고하고 completion/complete 를
    /// 처리한다. nil(기본)이면 completions 미광고.</summary>
    property CompletionProvider: ISCMcpCompletionProvider read FCompletionProvider write FCompletionProvider;

    /// <summary>tools/call 처리 직전에 발생. 핸들러에서 AAllow 를 False 로 설정하면 해당 호출을 거부한다.</summary>
    /// <remarks>이 이벤트와 도구 메서드는 HTTP <b>워커 스레드</b>에서 실행된다(메인/UI 스레드가 아님).
    /// <c>MarshalToMainThread</c> 참조.</remarks>
    property OnToolCall: TSCMcpToolCallEvent read FOnToolCall write FOnToolCall;

    /// <summary>리소스 공급자. 주입하면 initialize 가 capabilities.resources 를 광고하고
    /// resources/list·resources/read 를 처리한다. nil(기본)이면 resources 능력 미광고.</summary>
    /// <remarks>ListResources/ReadResource 는 tools/call 과 동일하게 마샬링/직렬화되어 실행된다.</remarks>
    property ResourceProvider: ISCMcpResourceProvider read FResourceProvider write FResourceProvider;
    /// <summary>프롬프트 공급자. 주입하면 initialize 가 capabilities.prompts 를 광고하고
    /// prompts/list·prompts/get 를 처리한다. nil(기본)이면 prompts 능력 미광고.</summary>
    property PromptProvider: ISCMcpPromptProvider read FPromptProvider write FPromptProvider;

    /// <summary>목록·읽기 결과에 실을 캐시 신선도 힌트(밀리초). 기본 60000(1분).</summary>
    /// <remarks>
    ///   MCP 2026-07-28 은 <c>tools/list</c>·<c>prompts/list</c>·<c>resources/list</c>· {lint:keep}
    ///   <c>resources/read</c>·<c>server/discover</c> 결과에 <c>ttlMs</c> 와 <c>cacheScope</c> 를
    ///   요구한다. 클라이언트가 그동안 재조회를 건너뛸 수 있어 폴링이 줄어든다.
    ///   0 이하로 두면 "캐시하지 말라"는 뜻이 된다.
    ///   legacy 세대 응답에는 실리지 않는다(그 규격에 없는 필드다).
    /// </remarks>
    property CacheTtlMs: Integer read FCacheTtlMs write FCacheTtlMs;
    /// <summary>목록·읽기 결과의 <c>cacheScope</c>. 기본 <c>csPrivate</c>.</summary>
    /// <remarks>
    ///   주의: 기본이 <c>csPrivate</c> 인 것은 안전 쪽 선택이다. 도구·리소스 목록이 인증 주체에
    ///   따라 달라질 수 있는데 <c>csPublic</c> 으로 광고하면 공유 프록시가 남의 목록을
    ///   돌려줄 수 있다. 목록이 누구에게나 같다고 확신할 때만 <c>csPublic</c> 으로 올린다.
    /// </remarks>
    property CacheScope: TSCMcpCacheScope read FCacheScope write FCacheScope;
    /// <summary><c>initialize</c>·<c>server/discover</c> 가 돌려줄 자연어 사용 안내(선택). 빈 문자열이면 생략.</summary>
    property Instructions: string read FInstructions write FInstructions;

    /// <summary>Tasks 확장(<c>io.modelcontextprotocol/tasks</c>) 지원 여부. 기본 False.</summary>
    /// <remarks>
    ///   True 로 두면 능력에 확장을 광고하고 <c>tasks/get</c>·<c>tasks/update</c>·
    ///   <c>tasks/cancel</c> 를 처리한다. 주의: 광고만으로는 작업이 생기지 않는다 — 도구가
    ///   <see cref="CreateTask"/> 로 만들고 <c>McpReturnTask</c> 로 끝내야 한다.
    /// </remarks>
    property TasksEnabled: Boolean read FTasksEnabled write FTasksEnabled;
    /// <summary>작업 핸들의 수명 힌트(밀리초). 기본 1시간.</summary>
    property TaskTtlMs: Integer read FTaskTtlMs write FTaskTtlMs;
    /// <summary>클라이언트에게 권하는 폴링 주기(밀리초). 기본 1초.</summary>
    property TaskPollIntervalMs: Integer read FTaskPollIntervalMs write FTaskPollIntervalMs;

    /// <summary>initialize 응답의 serverInfo.name — 생성자 인자로 초기화되며 이후 변경 가능.</summary>
    property ServerName: string read FServerName write FServerName;
    /// <summary>initialize 응답의 serverInfo.version — 생성자 인자로 초기화되며 이후 변경 가능.</summary>
    property ServerVersion: string read FServerVersion write FServerVersion;

    /// <summary>True 면 tools/call 의 앱 부착 디스패치(OnToolCall 발생 + 레지스트리 CallTool)를
    /// <c>TThread.Synchronize</c> 로 메인 스레드에서 실행한다. 기본 False(워커 스레드에서 실행).</summary>
    /// <remarks>워커 스레드에서 VCL/FMX UI 등 스레드 안전하지 않은 상태를 만지는 도구를 안전하게
    /// 노출하기 위한 옵트인 스위치다. <b>교착 주의</b>: True 로 쓰려면 서버의 Start/Stop 을 메인
    /// 스레드에서 호출하고 앱의 메시지 루프(<c>CheckSynchronize</c>)가 돌아야 한다 — 그렇지 않으면
    /// Synchronize 가 영원히 블록되어 교착한다. False 일 때는 크리티컬 섹션으로만 직렬화한다.</remarks>
    property MarshalToMainThread: Boolean read FMarshalToMainThread write FMarshalToMainThread;
    /// <summary>MarshalToMainThread 일 때 메인 스레드를 기다리는 최대 시간(ms). 0 이면 끝없이 기다린다(Synchronize 와 같다).</summary>
    /// <remarks>
    ///   주의: IDE 처럼 도구가 모달 대화상자를 띄울 수 있는 앱에서 쓴다 — 그 도구는 대화상자가 닫힐 때까지 메인 스레드에서 끝나지
    ///   않고, 클라이언트는 응답 없이 멈춘다. 정한 시간이 지나면 이 호출만 <see cref="EMcpMainThreadTimeout"/>(도구 오류)로
    ///   돌려준다. 메인에서 도는 일은 그대로 끝까지 간다(취소하지 않는다).
    ///   주의: Synchronize 대신 TThread.Queue + 기다림을 쓴다 — 둘 다 CheckSynchronize 로 실행되므로, VCL 모달 루프 안에서도
    ///   (다른 호출이) 계속 실행된다는 성질은 그대로다.
    ///   발상: RadAIBridge(Adriaan Boshoff, MIT) RadAiBridge.MainThread 의 시간 제한·참조 계수 상자 — 그쪽은 창 메시지를
    ///   쓰는데, 모달 중에는 그 메시지가 처리되지 않았다고 그쪽 주석이 적고 있어 우리는 CheckSynchronize 경로를 유지한다.
    /// </remarks>
    property MainThreadTimeoutMs: Cardinal read FMainThreadTimeoutMs write FMainThreadTimeoutMs;
    /// <summary>시간 초과 때 「지금 메인 스레드가 무엇에 막혔는가」를 적어 줄 함수 — <b>워커 스레드에서</b> 불린다(VCL 금지, Win32 만).</summary>
    property OnMainThreadBusy: TFunc<string> read FOnMainThreadBusy write FOnMainThreadBusy;
    /// <summary>서버가 멈추는 중인가 — 참이면 진행 중인 모든 요청이 <c>IsCancelled</c> 에 True 를 받는다.</summary>
    /// <remarks>주의: 워커 스레드 도구(<c>SetRunsOnWorkerThread</c>)가 콜백을 기다리는 중에 앱이 닫히면, 메인
    ///   스레드는 <c>Stop</c> 안에서 <c>CheckSynchronize</c> 만 돌아 윈도우 메시지가 오지 않는다 — 콜백은
    ///   끝내 오지 않고 워커는 제 시간 한도까지 서서 종료가 늦어진다. 이 값으로 곧바로 물러나게 한다.
    ///   <c>TSCMcpServer.Stop</c> 이 세우고 <c>Start</c> 가 내린다.</remarks>
    property Stopping: Boolean read FStopping write FStopping;
  end;

/// <summary>
///   현재 처리 중인 요청을 중단하고 클라이언트에게 추가 입력을 요구한다(MRTR).
/// </summary>
/// <param name="AInputRequestsJson">
///   <c>InputRequests</c> 맵 JSON. 키는 서버가 정하는 식별자, 값은 요청 객체
///   (<c>elicitation/create</c> · <c>sampling/createMessage</c> · <c>roots/list</c>).
///   빈 문자열이면 요청 없이 <paramref name="ARequestState"/> 만 보낸다.
/// </param>
/// <param name="ARequestState">재시도 때 그대로 돌아올 불투명 상태(선택).</param>
/// <exception cref="EMcpInputRequired">항상 발생한다 — 이것이 이 함수의 동작이다.</exception>
/// <remarks>
///   <para>도구 핸들러 안에서 호출한다. 프로토콜이 이 예외를 잡아
///   <c>resultType:"input_required"</c> 결과로 바꾼다. <b>실패가 아니다</b> —
///   일반 예외처럼 <c>isError</c> 로 접히면 클라이언트가 재시도하지 않는다.</para>
///
///   <para>둘 다 비우면 안 된다(스펙: 최소 하나는 있어야 한다).
///   클라이언트가 선언하지 않은 능력을 요구하면 프로토콜이 -32021 로 바꿔 보낸다.</para>
///
///   <example>
///     <code>
///   if TSCMcpContext.Current.InputResponses = nil then
///   begin
///     McpRequireInput('{"who":{"method":"elicitation/create","params":{"mode":"form",' +
///       '"message":"이름을 알려 주세요","requestedSchema":{"type":"object",' +
///       '"properties":{"name":{"type":"string"}}}}}}', '단계1');
///   end;
///     </code>
///   </example>
/// </remarks>
procedure McpRequireInput(const AInputRequestsJson: string; const ARequestState: string = '');

/// <summary>
///   현재 <c>tools/call</c> 을 작업 핸들로 끝낸다(Tasks 확장).
/// </summary>
/// <param name="ATaskId"><c>TSCMcpProtocol.CreateTask</c> 로 받은 작업 id.</param>
/// <exception cref="EMcpTaskHandle">항상 발생한다 — 이것이 이 함수의 동작이다.</exception>
/// <remarks>
///   주의: <b>클라이언트가 Tasks 확장을 선언했는지 먼저 확인해야 한다.</b> 선언하지 않은
///   클라이언트는 <c>resultType:"task"</c> 를 이해하지 못해 결과를 통째로 잃는다.
///   <c>McpClientSupportsTasks</c> 로 확인하고, 지원하지 않으면 동기로 처리할 것.
/// </remarks>
procedure McpReturnTask(const ATaskId: string);

/// <summary>현재 요청의 클라이언트가 Tasks 확장을 선언했는지.</summary>
function McpClientSupportsTasks: Boolean;

/// <summary>
///   Streamable HTTP 요청의 표준 헤더가 본문과 일치하는지 검사한다(MCP 2026-07-28). {lint:keep}
/// </summary>
/// <param name="ABody">요청 본문 JSON.</param>
/// <param name="AGetHeader">헤더 이름을 받아 값을 돌려주는 콜백. 없으면 빈 문자열.</param>
/// <param name="AError">불일치 사유(한글). 통과하면 빈 문자열.</param>
/// <returns>통과면 True.</returns>
/// <remarks>
///   <para>주의: <b>legacy 요청은 무조건 통과</b>시킨다. 이 헤더 규칙은 2026-07-28 이 새로 만든 {lint:keep}
///   것이라 구 클라이언트는 보내지 않는다 — 여기서 막으면 dual-era 가 무너진다.</para>
///
///   <para>헤더를 본문과 대조하는 이유는 편의가 아니라 <b>보안</b>이다. 로드밸런서·게이트웨이는
///   헤더만 보고 라우팅·요금제한을 걸고 서버는 본문을 보고 실행하는데, 둘이 어긋나면
///   "A 로 라우팅되고 B 가 실행되는" 구멍이 된다.</para>
///
///   <para><c>Mcp-Name</c> 은 ASCII 로 실을 수 없는 값이면 <c>=?base64?...?=</c> 형태로
///   오므로 비교 전에 풀어야 한다.</para>
///
///   <para><c>Mcp-Param-{Name}</c> 은 검사하지 않는다 — 그 헤더는 도구 스키마가
///   <c>x-mcp-header</c> 로 지정한 파라미터에만 붙는데, 이 서버는 그 주석을 달지 않으므로
///   "인식하는" 헤더가 없다. 스펙상 인식하지 못하는 <c>Mcp-Param-*</c> 은 통과시키는 것이 맞다.</para>
/// </remarks>
function SCMcpValidateHttpHeaders(const ABody: string; const AGetHeader: TFunc<string, string>;
  out AError: string): Boolean;

/// <summary>
///   헤더 불일치(-32020) JSON-RPC 오류 응답을 만든다.
/// </summary>
/// <param name="ABody">요청 본문 JSON. 여기서 id 를 그대로 옮겨 상관관계를 유지한다.</param>
/// <param name="AMessage">불일치 사유.</param>
/// <returns>완성된 JSON-RPC 오류 응답 문자열.</returns>
function SCMcpBuildHeaderMismatch(const ABody, AMessage: string): string;

/// <summary>
///   JSON-RPC 응답에 실린 오류 코드에 대응하는 HTTP 상태 코드를 돌려준다(MCP 2026-07-28). {lint:keep}
/// </summary>
/// <param name="AResponseJson">완성된 JSON-RPC 응답 문자열.</param>
/// <returns>오류가 없으면 200. -32020/-32021/-32022 는 400, -32601 은 404.</returns>
/// <remarks>
///   주의: legacy 응답에는 쓰지 말 것. 구 규격은 JSON-RPC 오류도 HTTP 200 으로 실어 보내며,
///   상태 코드를 바꾸면 구 클라이언트가 전송 실패로 오인한다.
///   404 + -32601 조합은 "이 엔드포인트가 없다"(구형 HTTP+SSE 서버의 404)와
///   "이 메서드가 없다"를 클라이언트가 구별하게 해 준다.
/// </remarks>
function SCMcpHttpStatusFor(const AResponseJson: string): Integer;

/// <summary>현재 처리 중인 tools/call 에 대해 진행률 알림(notifications/progress)을 보낸다.
/// 도구 핸들러가 실행 중 호출한다 — 클라이언트가 요청 _meta.progressToken 을 준 경우에만 전송되고,
/// 없으면(또는 전송 채널 없으면) 조용히 무시된다(항상 호출해도 안전).</summary>
/// <param name="AProgress">현재까지 진행량(단조 증가 권장).</param>
/// <param name="ATotal">전체량(미상이면 음수 전달 시 생략).</param>
/// <param name="AMessage">사람이 읽을 진행 메시지(선택, 빈 문자열이면 생략).</param>
procedure McpReportProgress(AProgress: Double; ATotal: Double = -1; const AMessage: string = '');

/// <summary>현재 처리 중인 요청의 클라이언트로 로그 메시지(notifications/message)를 보낸다.
/// 전송 채널(요청 sink)이 없으면 no-op. 레벨은 MCP RFC-5424 계열(debug/info/notice/warning/
/// error/critical/alert/emergency). 서버 로깅 능력(logging)이 협상됐을 때 의미가 있다.</summary>
procedure McpLog(const ALevel, ALogger, AMessage: string);

implementation

uses
  SCLang;

resourcestring
  SMcpProtocol_01 = 'MCP-Protocol-Version 헤더가 없습니다';
  SMcpProtocol_02 = 'MCP-Protocol-Version 헤더 "%s" 가 본문 "%s" 와 다릅니다';
  SMcpProtocol_03 = 'Mcp-Method 헤더가 없습니다';
  SMcpProtocol_04 = 'Mcp-Method 헤더 "%s" 가 본문 "%s" 와 다릅니다';
  SMcpProtocol_05 = '%s 요청에 Mcp-Name 헤더가 없습니다';
  SMcpProtocol_06 = 'Mcp-Name 헤더 "%s" 가 본문 "%s" 와 다릅니다';
  SMcpProtocol_07 = 'MCP 도구 "%s" 의 inputSchema 파싱 실패 — 최소 스키마(type=object)로 대체 (%s: %s)';
  SMcpProtocol_08 = 'completion 실패: ';
  SMcpProtocol_09 = '도구 실행이 거부되었습니다';
  SMcpProtocol_10 = '알 수 없는 도구: ';
  SMcpProtocol_11 = 'MCP 도구를 찾을 수 없음: %s (%s: %s)';
  SMcpProtocol_12 = 'MCP 도구 실행 실패: %s (%s: %s)';
  SMcpProtocol_13 = 'MCP 도구 시간 초과: %s — %s';
  SMcpProtocol_14 = 'IDE 메인 스레드가 %d초 안에 이 요청을 끝내지 못했습니다 — 모달 대화상자가 떠 있을 ';
  SMcpProtocol_15 = '가능성이 큽니다%s. 요청은 메인에서 계속 진행 중일 수 있습니다(취소되지 않음).';
  SMcpProtocol_16 = '알 수 없는 작업 id: ';
  SMcpProtocol_17 = '알 수 없는 작업 id: ';
  SMcpProtocol_18 = 'resources/read: uri 파라미터가 필요합니다';
  SMcpProtocol_19 = 'resources/read 실패: ';
  SMcpProtocol_20 = 'prompts/get: name 파라미터가 필요합니다';
  SMcpProtocol_21 = '%s 는 MCP %s 에서 제거되었습니다';
  SMcpProtocol_22 = '메서드를 찾을 수 없음: ';
  SMcpProtocol_23 = '요청 _meta 에 %s 가 없습니다(MCP %s 필수 항목)';

threadvar
  { 현재 스레드에서 처리 중인 요청의 알림 컨텍스트 — Handle 이 per-request sink·프로토콜·요청 id 를,
    tools/call 이 progressToken 을 설정한다. 스레드별이라 HTTP 동시 요청/워커 스레드에서도 격리된다.
    per-request sink 은 progress/log 를 "요청한 그 클라이언트의 채널"(stdio=stdout, HTTP=이 요청의
    SSE 스트림)로 보내기 위한 것으로, 서버 브로드캐스트(list_changed)용 FNotifySink 과 구분된다. }
  GRequestSink: TProc<string>;
  GProgressToken: string;
  GContextProtocol: TSCMcpProtocol;
  GRequestId: string;
  { 주의: 요청 하나의 세대와 그 요청이 선언한 값들. 연결이 아니라 <b>요청</b>에 매달려 있다 —
    stateless 규약이라 같은 연결에 modern 과 legacy 요청이 섞여 들어와도 각각 맞게 처리된다. }
  GEra: TSCMcpEra;
  GReqProtocolVersion: string;
  GReqLogLevel: string;
  { MRTR — 재시도 요청이 실어 온 값들. 요청 처리 동안만 유효하고 소유권은 요청 JSON 에 있다. }
  GInputResponses: TJsonObject;
  GRequestState: string;
  { 클라이언트가 이 요청에서 선언한 능력. 서버가 요구할 수 있는 입력의 범위를 정한다. }
  GReqClientCaps: TJsonObject;

{ Mcp-Name / Mcp-Param-* 의 base64 센티넬(=?base64?...?=)을 푼다. 센티넬이 아니면 원문 그대로. }
function DecodeHeaderSentinel(const AValue: string): string;
const
  PREFIX = '=?base64?';
  SUFFIX = '?=';
begin
  Result := AValue;
  if not (AValue.StartsWith(PREFIX) and AValue.EndsWith(SUFFIX) and
          (Length(AValue) >= Length(PREFIX) + Length(SUFFIX))) then
  begin
    Exit;
  end;

  var LPayload := Copy(AValue, Length(PREFIX) + 1, Length(AValue) - Length(PREFIX) - Length(SUFFIX));
  try
    { UTF-8 바이트를 base64 로 실은 것이므로 되돌릴 때도 UTF-8 로 읽어야 한다. }
    Result := TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(LPayload));
  except
    { 풀리지 않으면 원문으로 비교한다 — 어차피 본문과 다르면 아래에서 불일치로 걸린다. }
    Result := AValue;
  end;
end;

function SCMcpValidateHttpHeaders(const ABody: string; const AGetHeader: TFunc<string, string>;
  out AError: string): Boolean;
begin
  Result := True;
  AError := '';

  { 주의: <c>except</c> 가 <c>Exit</c> 하므로 nil 초기화가 쓰일 길이 없다(H2077).
    주의: <b>이 모양을 기계적으로 지우지 말 것</b> — <c>finally</c> 로 해제하는 자리에서는
    그 nil 이 <b>쓰레기 포인터를 해제하지 않게 막는 장치</b>다. H2077 은 예외 경로를
    보지 못하므로 힌트만 믿고 지우면 그때는 버그가 된다. }
  var LObj: TJsonObject;
  try
    LObj := TJsonObject.Parse(ABody) as TJsonObject;
  except
    { 본문이 JSON 이 아니면 헤더 검사는 의미가 없다 — 파싱 오류는 프로토콜이 -32700 으로 답한다. }
    Exit;
  end;

  try
    var LParams := LObj.O['params'];
    var LMeta := LParams.O['_meta'];
    var LBodyVersion := LMeta.S[MCP_META_PROTOCOL_VERSION];

    { legacy 요청 — 이 헤더 규칙 자체가 없던 시절의 클라이언트다. }
    if LBodyVersion = '' then
    begin
      Exit;
    end;

    var LHdrVersion := AGetHeader('MCP-Protocol-Version');
    if LHdrVersion = '' then
    begin
      AError := SRes(@SMcpProtocol_01);
      Result := False;
      Exit;
    end;

    if LHdrVersion <> LBodyVersion then
    begin
      AError := Format(SRes(@SMcpProtocol_02),
        [LHdrVersion, LBodyVersion]);
      Result := False;
      Exit;
    end;

    var LBodyMethod := LObj.S['method'];
    var LHdrMethod := AGetHeader('Mcp-Method');
    if LHdrMethod = '' then
    begin
      AError := SRes(@SMcpProtocol_03);
      Result := False;
      Exit;
    end;

    { 헤더 <b>이름</b>은 대소문자를 가리지 않지만 <b>값</b>은 가린다(메서드명이므로). }
    if LHdrMethod <> LBodyMethod then
    begin
      AError := Format(SRes(@SMcpProtocol_04), [LHdrMethod, LBodyMethod]);
      Result := False;
      Exit;
    end;

    { Mcp-Name 은 대상을 지목하는 세 메서드에만 필수다. }
    var LBodyName := '';
    if (LBodyMethod = 'tools/call') or (LBodyMethod = 'prompts/get') then
    begin
      LBodyName := LParams.S['name'];
    end
    else
    if LBodyMethod = 'resources/read' then
    begin
      LBodyName := LParams.S['uri'];
    end
    else
    begin
      Exit;
    end;

    var LHdrName := DecodeHeaderSentinel(AGetHeader('Mcp-Name'));
    if LHdrName = '' then
    begin
      AError := Format(SRes(@SMcpProtocol_05), [LBodyMethod]);
      Result := False;
      Exit;
    end;

    if LHdrName <> LBodyName then
    begin
      AError := Format(SRes(@SMcpProtocol_06), [LHdrName, LBodyName]);
      Result := False;
    end;
  finally
    LObj.Free;
  end;
end;

procedure McpRequireInput(const AInputRequestsJson: string; const ARequestState: string);
begin
  var LEx := EMcpInputRequired.Create('추가 입력이 필요합니다');
  LEx.InputRequestsJson := AInputRequestsJson;
  LEx.RequestState := ARequestState;
  raise LEx;
end;

procedure McpReturnTask(const ATaskId: string);
begin
  var LEx := EMcpTaskHandle.Create('작업으로 처리합니다');
  LEx.TaskId := ATaskId;
  raise LEx;
end;

function McpClientSupportsTasks: Boolean;
begin
  Result := Assigned(GContextProtocol) and GContextProtocol.ClientSupportsTasks;
end;

function SCMcpBuildHeaderMismatch(const ABody, AMessage: string): string;
begin
  var LEnv := TJsonObject.Create;
  try
    LEnv.S['jsonrpc'] := '2.0';

    { 요청 id 를 <b>타입 그대로</b> 옮긴다. 본문이 깨져 id 를 못 읽으면 null 로 둔다
      — JSON-RPC 는 id 를 읽을 수 없는 경우의 오류 응답을 허용한다. }
    try
      var LReq := TJsonObject.Parse(ABody) as TJsonObject;
      try
        LEnv.Values['id'] := LReq.Values['id'];
      finally
        LReq.Free;
      end;
    except
      LEnv.Values['id'] := nil;
    end;

    LEnv.O['error'].I['code'] := MCP_ERR_HEADER_MISMATCH;
    LEnv.O['error'].S['message'] := 'Header mismatch: ' + AMessage;
    Result := LEnv.ToJSON;
  finally
    LEnv.Free;
  end;
end;

function SCMcpHttpStatusFor(const AResponseJson: string): Integer;
begin
  Result := 200;
  if AResponseJson = '' then
  begin
    Exit;
  end;

  { except 가 Exit 한다 — 위와 같은 이유로 nil 초기화가 죽은 값이다(H2077). }
  var LObj: TJsonObject;
  try
    LObj := TJsonObject.Parse(AResponseJson) as TJsonObject;
  except
    Exit;
  end;

  try
    if not LObj.Contains('error') then
    begin
      Exit;
    end;

    case LObj.O['error'].I['code'] of
      MCP_ERR_HEADER_MISMATCH,
      MCP_ERR_MISSING_CLIENT_CAPABILITY,
      MCP_ERR_UNSUPPORTED_PROTOCOL_VERSION,
      { -32602 는 필수 _meta 누락(스펙이 400 을 명시)과 평범한 잘못된 인자를 함께 쓴다.
        둘을 코드로 가를 수 없어 400 으로 묶었다 — 클라이언트는 어차피 본문의 JSON-RPC
        오류를 읽고 판단하며, 세대 판별 규칙도 "400 이면 본문을 보라"이므로 오해가 없다. }
      -32602:
        Result := 400;
      -32601:
        Result := 404;
    end;
  finally
    LObj.Free;
  end;
end;

{$REGION 'TSCMcpTaskStatusHelper'}
{$ENDREGION}

{$REGION 'TSCMcpNotificationFilter'}
function TSCMcpNotificationFilter.WantsResource(const AUri: string): Boolean;
begin
  Result := False;
  for var LUri in ResourceUris do
  begin
    if LUri = AUri then
    begin
      Result := True;
      Exit;
    end;
  end;
end;
{$ENDREGION}

{ JSON-RPC 알림 하나를 지정한 sink 으로 보낸다(없으면 no-op). }
procedure SendNotifVia(const ASink: TProc<string>; const AMethod: string; AParams: TJsonObject);
begin
  if not Assigned(ASink) then
  begin
    Exit;
  end;

  var LEnv := TJsonObject.Create;
  try
    LEnv.S['jsonrpc'] := '2.0';
    LEnv.S['method'] := AMethod;
    if AParams <> nil then
      LEnv.O['params'] := AParams.Clone as TJsonObject;
    ASink(LEnv.ToJSON);
  finally
    LEnv.Free;
  end;
end;

type
  { ISCMcpToolContext 구현 — 생성 시점의 (프로토콜/요청id/토큰/sink)을 스냅샷한다. 이 값들은
    한 요청 처리 동안 불변이고, IsCancelled 만 프로토콜의 라이브 취소 집합을 조회하므로
    스냅샷이어도 취소는 실시간 반영된다. }
  TSCMcpToolContextImpl = class(TInterfacedObject, ISCMcpToolContext)
  private
    FProtocol: TSCMcpProtocol;
    FRequestId: string;
    FProgressToken: string;
    FSink: TProc<string>;
  public
    constructor Create(AProtocol: TSCMcpProtocol; const ARequestId, AProgressToken: string; const ASink: TProc<string>);
    procedure ReportProgress(AProgress: Double; ATotal: Double; const AMessage: string);
    procedure Log(const ALevel, ALogger, AMessage: string);
    function IsCancelled: Boolean;
    function ProgressToken: string;
    function InputResponses: TJsonObject;
    function RequestState: string;
  end;

constructor TSCMcpToolContextImpl.Create(AProtocol: TSCMcpProtocol; const ARequestId, AProgressToken: string; const ASink: TProc<string>);
begin
  inherited Create;
  FProtocol := AProtocol;
  FRequestId := ARequestId;
  FProgressToken := AProgressToken;
  FSink := ASink;
end;

procedure TSCMcpToolContextImpl.ReportProgress(AProgress: Double; ATotal: Double; const AMessage: string);
begin
  if (FProgressToken = '') or (not Assigned(FSink)) then
  begin
    Exit;
  end;

  var LParams := TJsonObject.Create;
  try
    LParams.S['progressToken'] := FProgressToken;
    LParams.F['progress'] := AProgress;
    if ATotal >= 0 then
      LParams.F['total'] := ATotal;
    if AMessage <> '' then
      LParams.S['message'] := AMessage;
    SendNotifVia(FSink, 'notifications/progress', LParams);
  finally
    LParams.Free;
  end;
end;

procedure TSCMcpToolContextImpl.Log(const ALevel, ALogger, AMessage: string);
begin
  if not Assigned(FSink) then
  begin
    Exit;
  end;

  { 주의: modern 요청에는 _meta 의 logLevel 이 있을 때만 로그를 보낸다. 스펙이 "그 필드가 없는
    요청에 대해 notifications/message 를 내면 안 된다"고 못박았다 — 세션 단위
    logging/setLevel 이 사라진 자리를 요청 단위 옵트인이 대신한다. }
  if (GEra = meModern) and (GReqLogLevel = '') then
  begin
    Exit;
  end;

  var LParams := TJsonObject.Create;
  try
    if ALevel <> '' then
      LParams.S['level'] := ALevel
    else
      LParams.S['level'] := 'info';
    if ALogger <> '' then
      LParams.S['logger'] := ALogger;
    LParams.O['data'].S['message'] := AMessage;
    SendNotifVia(FSink, 'notifications/message', LParams);
  finally
    LParams.Free;
  end;
end;

function TSCMcpToolContextImpl.IsCancelled: Boolean;
begin
  if FProtocol = nil then
  begin
    Exit(False);
  end;

  // 서버가 멈추는 중이면 id 가 없는 요청도 물러난다(Stopping 주석).
  if FProtocol.Stopping then
  begin
    Exit(True);
  end;

  if FRequestId = '' then
  begin
    Exit(False);
  end;

  Result := FProtocol.IsCancelled(FRequestId);
end;

function TSCMcpToolContextImpl.ProgressToken: string;
begin
  Result := FProgressToken;
end;

function TSCMcpToolContextImpl.InputResponses: TJsonObject;
begin
  { 스냅샷하지 않고 지금 읽는다 — 이 값은 요청 JSON 이 소유하며 요청 처리 동안만 유효하다.
    도구가 보관해 두었다가 나중에 읽으면 이미 해제된 객체를 본다. }
  Result := GInputResponses;
end;

function TSCMcpToolContextImpl.RequestState: string;
begin
  Result := GRequestState;
end;

class function TSCMcpContext.Current: ISCMcpToolContext;
begin
  { 현재 스레드-로컬 상태를 스냅샷한 컨텍스트. 항상 유효한 인터페이스(밖이면 모두 no-op/False). }
  Result := TSCMcpToolContextImpl.Create(GContextProtocol, GRequestId, GProgressToken, GRequestSink);
end;

function TSCMcpTool.Context: ISCMcpToolContext;
begin
  Result := TSCMcpContext.Current;
end;

{ 전역 편의 함수 — 컨텍스트 인터페이스로 위임(하위호환). 신규 코드는 TSCMcpContext.Current 권장. }
procedure McpReportProgress(AProgress: Double; ATotal: Double; const AMessage: string);
begin
  TSCMcpContext.Current.ReportProgress(AProgress, ATotal, AMessage);
end;

procedure McpLog(const ALevel, ALogger, AMessage: string);
begin
  TSCMcpContext.Current.Log(ALevel, ALogger, AMessage);
end;

{ JSON 값을 문자열로 정규화한다 — id/requestId 는 숫자(13)일 수도 문자열("abc")일 수도 있다.
  취소 상관관계(cancelled.requestId ↔ 요청 id)를 위해 양쪽을 같은 규칙으로 문자열화한다. }
function JsonValueToStr(const AObj: TJsonObject; const AKey: string): string;
begin
  if (AObj = nil) or (not AObj.Contains(AKey)) then
  begin
    Exit('');
  end;

  case AObj.Types[AKey] of
    jdtString:
      Result := AObj.S[AKey];
    jdtInt, jdtLong:
      Result := IntToStr(AObj.L[AKey]);
  else
    Result := AObj.S[AKey];
  end;
end;

/// <summary>수동 등록(RegisterTool) 스키마 문자열을 파싱한다. RTTI 로 생성한 스키마는 항상
/// 유효하지만 수동 등록 스키마는 사용자가 임의 문자열을 넘길 수 있어 파싱에 실패할 수 있다 —
/// 한 도구의 스키마가 깨졌다고 tools/list 전체가 500 으로 죽지 않도록 실패 시 최소 유효
/// 스키마(type=object)로 대체한다. 침묵 폴백이 아니라 SCLog 로 경고를 남긴다.</summary>
/// <param name="AToolName">로깅 맥락에 쓰일 도구 이름</param>
/// <param name="ASchemaJson">파싱할 inputSchema JSON 문자열</param>
function ParseSchemaOrFallback(const AToolName, ASchemaJson: string): TJsonObject;
begin
  try
    Result := TJsonObject.Parse(ASchemaJson) as TJsonObject;
  except
    on E: Exception do
    begin
      TSCLog.Instance.Warn(Format(SRes(@SMcpProtocol_07),
        [AToolName, E.ClassName, E.Message]), 'MCP');
      Result := TJsonObject.Create;
      Result.S['type'] := 'object';
    end;
  end;
end;

{$REGION 'TSCMcpProtocol'}

constructor TSCMcpProtocol.Create(ARegistry: TSCMcpToolRegistry; const AServerName, AServerVersion: string);
begin
  inherited Create;

  FRegistry := ARegistry;
  FServerName := AServerName;
  FServerVersion := AServerVersion;
  { 캐시 기본값 — 1분, 공유 캐시 금지. 자세한 근거는 CacheTtlMs/CacheScope 프로퍼티 주석 참조. }
  FCacheTtlMs := 60000;
  FCacheScope := csPrivate;
  FDispatchLock := TCriticalSection.Create;
  FCancelLock := TCriticalSection.Create;
  FCancelled := TDictionary<string, Boolean>.Create;
  FSubLock := TCriticalSection.Create;
  FSubscriptions := TObjectDictionary<string, TSCMcpSubscription>.Create([doOwnsValues]);
  FTaskLock := TCriticalSection.Create;
  FTasks := TObjectDictionary<string, TSCMcpTask>.Create([doOwnsValues]);
  FTaskTtlMs := 60 * 60 * 1000;
  FTaskPollIntervalMs := 1000;
end;

destructor TSCMcpProtocol.Destroy;
begin
  { 남은 구독에 정상 종료 신호를 보낸 뒤 정리한다 — 스트림만 끊기면 클라이언트가
    비정상 절단으로 보고 재연결을 시도한다. }
  CloseAllSubscriptions;
  FreeAndNil(FSubscriptions);
  FreeAndNil(FSubLock);

  FreeAndNil(FTasks);
  FreeAndNil(FTaskLock);

  { 주의: 시간 초과로 먼저 돌아온 일이 아직 큐에 남아 있으면 지금 실행시킨다 — 이 객체가 풀린 뒤 실행되면 해제된 메모리를 만진다. }
  if (TInterlocked.CompareExchange(FPendingMarshaled, 0, 0) > 0) and (TThread.CurrentThread.ThreadID = MainThreadID) then
  begin
    var LDeadline := TThread.GetTickCount64 + 5000;
    while (TInterlocked.CompareExchange(FPendingMarshaled, 0, 0) > 0) and (TThread.GetTickCount64 < LDeadline) do
      CheckSynchronize(10);
  end;

  FreeAndNil(FCancelled);
  FreeAndNil(FCancelLock);
  FreeAndNil(FDispatchLock);

  inherited Destroy;
end;

function TSCMcpProtocol.BuildErrorResponse(const AId: TJsonDataValueHelper; ACode: Integer; const AMessage: string): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    LEnv.O['error'].I['code'] := ACode;
    LEnv.O['error'].S['message'] := AMessage;
    Result := LEnv.ToJSON;
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildCompletionResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LRef: TSCMcpCompletionRef;
  LArgName: string;
  LArgValue: string;
  LValues: TArray<string>;
  LError: string;
begin
  var LRefObj := AParams.O['ref'];
  LRef.RefType := LRefObj.S['type'];
  LRef.Name := LRefObj.S['name'];
  LRef.Uri := LRefObj.S['uri'];
  var LArgObj := AParams.O['argument'];
  LArgName := LArgObj.S['name'];
  LArgValue := LArgObj.S['value'];

  LError := '';
  RunMarshaled(
    procedure
    begin
      try
        LValues := FCompletionProvider.Complete(LRef, LArgName, LArgValue);
      except
        on E: Exception do
          LError := E.Message;
      end;
    end);

  if LError <> '' then
  begin
    Result := BuildErrorResponse(AId, -32603, SRes(@SMcpProtocol_08) + LError);
    Exit;
  end;

  var LEnv := NewEnvelope(AId);
  try
    var LComp := LEnv.O['result'].O['completion'];
    var LArr := LComp.A['values'];
    { 스펙: values 는 최대 100개. 초과분은 잘라내고 total 로 전체 수를 알린다. }
    var LMax := Length(LValues);
    if LMax > 100 then
    begin
      LMax := 100;
    end;

    for var I := 0 to LMax - 1 do
    begin
      LArr.Add(LValues[I]);
    end;

    LComp.I['total'] := Length(LValues);
    LComp.B['hasMore'] := Length(LValues) > 100;
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

procedure TSCMcpProtocol.AddCapabilities(AInto: TJsonObject);
begin
  { 능력 광고 — 지원하는 프리미티브만 노출한다(MCP 협상 규약). tools 는 항상,
    resources/prompts 는 공급자가 주입된 경우에만 광고한다. listChanged 는 알림 전송
    채널(NotifySink)이 있을 때만 광고한다 — 채널 없이 광고하면 통지를 못 지키는 거짓말이 된다. }
  var LHasSink := Assigned(FNotifySink);
  var LCaps := AInto.O['capabilities'];

  var LTools := LCaps.O['tools'];
  if FToolsListChanged and LHasSink then
  begin
    LTools.B['listChanged'] := True;
  end;

  if Assigned(FResourceProvider) then
  begin
    var LRes := LCaps.O['resources'];
    if FResourcesListChanged and LHasSink then
    begin
      LRes.B['listChanged'] := True;
    end;
  end;

  if Assigned(FPromptProvider) then
  begin
    var LPr := LCaps.O['prompts'];
    if FPromptsListChanged and LHasSink then
    begin
      LPr.B['listChanged'] := True;
    end;
  end;

  { logging 은 modern 세대에서 deprecated 다 — modern 요청에는 광고하지 않는다.
    legacy 클라이언트에게는 그대로 광고한다. }
  if FLoggingEnabled and (GEra = meLegacy) then
  begin
    LCaps.O['logging'];
  end;

  if Assigned(FCompletionProvider) then
  begin
    LCaps.O['completions'];
  end;

  { 확장은 modern 전용 개념이다 — legacy 규격에 extensions 필드가 없다. }
  if FTasksEnabled and (GEra = meModern) then
  begin
    LCaps.O['extensions'].O[MCP_EXT_TASKS];
  end;
end;

function TSCMcpProtocol.BuildInitializeResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    LResult.S['protocolVersion'] := NegotiateProtocolVersion(AParams.S['protocolVersion']);
    LResult.O['serverInfo'].S['name'] := FServerName;
    LResult.O['serverInfo'].S['version'] := FServerVersion;
    AddCapabilities(LResult);

    { instructions 는 legacy 규격(InitializeResult)에도 있는 선택 필드다 — initialize 만 하는 클라이언트도 안내를 받는다. }
    if FInstructions <> '' then
    begin
      LResult.S['instructions'] := FInstructions;
    end;

    { legacy 응답이므로 resultType/_meta.serverInfo 를 붙이지 않는다 — FinishResult 가
      세대를 보고 알아서 걸러 주지만, 여기서는 의도를 드러내려고 그대로 통과시킨다. }
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildDiscoverResponse(const AId: TJsonDataValueHelper): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    { 주의: modern 버전만 싣는다. 이 필드는 "클라이언트가 요청별 _meta 에 적을 수 있는 버전"이고,
      legacy 버전은 initialize 로만 닿을 수 있어 여기 적으면 오해를 부른다. }
    LResult.A['supportedVersions'].Add(MCP_PROTOCOL_MODERN);
    AddCapabilities(LResult);

    if FInstructions <> '' then
    begin
      LResult.S['instructions'] := FInstructions;
    end;

    Result := FinishResult(LEnv, True);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildUnsupportedVersionResponse(const AId: TJsonDataValueHelper; const ARequested: string): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LErr := LEnv.O['error'];
    LErr.I['code'] := MCP_ERR_UNSUPPORTED_PROTOCOL_VERSION;
    LErr.S['message'] := 'Unsupported protocol version';
    { data.supported 로 협상 가능한 버전을 알려 준다 — 클라이언트는 이 목록에서 하나를 골라
      같은 요청을 다시 보낸다(재협상 왕복이 따로 없는 대신 이 오류가 그 역할을 한다). }
    LErr.O['data'].A['supported'].Add(MCP_PROTOCOL_MODERN);
    LErr.O['data'].S['requested'] := ARequested;
    Result := LEnv.ToJSON;
  finally
    LEnv.Free;
  end;
end;

{ inputRequests 의 메서드가 요구하는 클라이언트 능력 이름. 모르는 메서드는 빈 문자열. }
function RequiredCapabilityFor(const AMethod: string): string;
begin
  if AMethod = 'elicitation/create' then
  begin
    Result := 'elicitation';
  end
  else
  if AMethod = 'sampling/createMessage' then
  begin
    Result := 'sampling';
  end
  else
  if AMethod = 'roots/list' then
  begin
    Result := 'roots';
  end
  else
  begin
    Result := '';
  end;
end;

function TSCMcpProtocol.BuildInputRequiredResponse(const AId: TJsonDataValueHelper;
  AInputRequired: EMcpInputRequired): string;
var
  LRequests: TJsonObject;
begin
  LRequests := nil;
  if AInputRequired.InputRequestsJson <> '' then
  begin
    try
      LRequests := TJsonObject.Parse(AInputRequired.InputRequestsJson) as TJsonObject;
    except
      LRequests := nil;
    end;
  end;

  try
    { 주의: 클라이언트가 선언하지 않은 능력을 요구하면 안 된다. 예컨대 elicitation 을 지원하지
      않는다고 선언한 클라이언트에게 elicitation/create 를 요구하면, 그 클라이언트는
      영영 채워 줄 수 없는 것을 요구받아 무한히 재시도하거나 그냥 실패한다.
      그래서 요구 대신 -32021 로 "무엇이 없어서 못 한다"를 알려 준다. }
    var LMissing: TArray<string>;
    if LRequests <> nil then
    begin
      for var I := 0 to LRequests.Count - 1 do
      begin
        var LCap := RequiredCapabilityFor(LRequests.Values[LRequests.Names[I]].ObjectValue.S['method']);
        if (LCap <> '') and ((GReqClientCaps = nil) or not GReqClientCaps.Contains(LCap)) then
        begin
          var LSeen := False;
          for var LHave in LMissing do
          begin
            if LHave = LCap then
            begin
              LSeen := True;
              Break;
            end;
          end;

          if not LSeen then
          begin
            LMissing := LMissing + [LCap];
          end;
        end;
      end;
    end;

    if Length(LMissing) > 0 then
    begin
      var LErrEnv := NewEnvelope(AId);
      try
        LErrEnv.O['error'].I['code'] := MCP_ERR_MISSING_CLIENT_CAPABILITY;
        LErrEnv.O['error'].S['message'] := 'Missing required client capability';
        for var LCap in LMissing do
        begin
          LErrEnv.O['error'].O['data'].A['requiredCapabilities'].Add(LCap);
        end;

        Result := LErrEnv.ToJSON;
      finally
        LErrEnv.Free;
      end;

      Exit;
    end;

    var LEnv := NewEnvelope(AId);
    try
      var LResult := LEnv.O['result'];
      { 주의: resultType 이 'complete' 가 아니다 — FinishResult 를 지나지 않고 직접 조립한다. }
      LResult.S['resultType'] := 'input_required';

      if LRequests <> nil then
      begin
        LResult.O['inputRequests'].Assign(LRequests);
      end;

      if AInputRequired.RequestState <> '' then
      begin
        LResult.S['requestState'] := AInputRequired.RequestState;
      end;

      if FServerName <> '' then
      begin
        var LInfo := LResult.O['_meta'].O[MCP_META_SERVER_INFO];
        LInfo.S['name'] := FServerName;
        LInfo.S['version'] := FServerVersion;
      end;

      Result := LEnv.ToJSON;
    finally
      LEnv.Free;
    end;
  finally
    LRequests.Free;
  end;
end;

function TSCMcpProtocol.FinishResult(AEnv: TJsonObject; ACacheable: Boolean): string;
begin
  { legacy 세대에는 손대지 않는다 — resultType·_meta.serverInfo·ttlMs 는 modern 세대에
    생긴 필드라, 구 클라이언트에 보내면 규격에 없는 필드가 섞인다. }
  if (GEra = meModern) and AEnv.Contains('result') then
  begin
    var LResult := AEnv.O['result'];
    LResult.S['resultType'] := 'complete';

    if FServerName <> '' then
    begin
      var LInfo := LResult.O['_meta'].O[MCP_META_SERVER_INFO];
      LInfo.S['name'] := FServerName;
      LInfo.S['version'] := FServerVersion;
    end;

    if ACacheable then
    begin
      LResult.I['ttlMs'] := FCacheTtlMs;
      LResult.S['cacheScope'] := FCacheScope.ToString;
    end;
  end;

  Result := AEnv.ToJSON;
end;

function TSCMcpProtocol.BuildPingResponse(const AId: TJsonDataValueHelper): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    // result: 빈 객체({}) 존재만 보장.
    LEnv.O['result'];
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildToolResultEnvelope(const AId: TJsonDataValueHelper; const AText: string; AIsError: Boolean): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    var LContent := LResult.A['content'].AddObject;
    LContent.S['type'] := 'text';
    LContent.S['text'] := AText;
    LResult.B['isError'] := AIsError;
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildToolsCallResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
{ 아래 지역변수는 앱 부착 클로저(LDispatch)가 캡처하므로 인라인이 아니라 var 블록으로 선언한다. }
var
  LName: string;
  LArgs: TJsonObject;
  LResultText: string;
  LIsError: Boolean;
  LDispatch: TThreadProcedure;
  LInputRequired: EMcpInputRequired;
  LTaskId: string;
begin
  LName := AParams.S['name'];
  LArgs := AParams.O['arguments'];
  LResultText := '';
  LIsError := False;
  LInputRequired := nil;
  LTaskId := '';

  { 진행률 컨텍스트 — 요청 _meta.progressToken 을 스레드로컬에 걸어두면 도구 핸들러가
    McpReportProgress 로 notifications/progress 를 보낼 수 있다(토큰 없으면 no-op). }
  var LProgressToken := '';
  var LMeta := AParams.O['_meta'];
  if LMeta <> nil then
  begin
    LProgressToken := LMeta.S['progressToken'];
  end;

  { 앱 부착부(OnToolCall 발생 → allow 확인 → FRegistry.CallTool → 결과/예외 캡처)를 하나의
    클로저로 묶는다. 이 부분은 HTTP 워커 스레드에서 실행되며 공유 RTTI 인스턴스를 두 스레드가
    동시에 진입하지 않도록 직렬화해야 한다. JSON 응답 조립은 캡처된 결과로 이 클로저 밖에서 한다.
    참고: GRequestSink 는 Handle 이 이미 이 스레드에 설정해 두었다. MarshalToMainThread=True 면
    RunMarshaled 가 메인 스레드에서 실행하므로 progressToken/sink 도 메인 스레드에 옮겨 설정한다. }
  var LOuterSink := GRequestSink;
  var LOuterProto := GContextProtocol;
  var LOuterReqId := GRequestId;
  LDispatch :=
    procedure
    var
      LAllow: Boolean;
    begin
      GRequestSink := LOuterSink;
      GContextProtocol := LOuterProto;
      GRequestId := LOuterReqId;
      GProgressToken := LProgressToken;
      try
      LAllow := True;
      if Assigned(FOnToolCall) then
      begin
        FOnToolCall(Self, LName, LArgs, LAllow);
      end;

      if not LAllow then
      begin
        LResultText := SRes(@SMcpProtocol_09);
        LIsError := True;
        Exit;
      end;

      { 도구 예외는 MCP 규격(SEP-1303)에 따라 JSON-RPC 오류가 아니라
        isError content 응답으로 반환한다(HTTP 200 상당). 로그도 남긴다. }
      try
        LResultText := FRegistry.CallTool(LName, LArgs);
        LIsError := False;
      except
        { 주의: MRTR — 이것은 실패가 아니라 "더 물어봐야 한다"는 신호다. isError 로 접으면
          클라이언트는 도구가 실패했다고 보고 재시도하지 않는다. 밖으로 넘겨
          input_required 결과로 조립한다. }
        on E: EMcpInputRequired do
        begin
          LInputRequired := EMcpInputRequired.Create(E.Message);
          LInputRequired.InputRequestsJson := E.InputRequestsJson;
          LInputRequired.RequestState := E.RequestState;
        end;
        { Tasks 확장 — MRTR 과 같은 이유로 실패가 아니라 흐름 전환이다. }
        on E: EMcpTaskHandle do
        begin
          LTaskId := E.TaskId;
        end;
        on E: EMcpToolNotFound do
        begin
          LResultText := SRes(@SMcpProtocol_10) + LName;
          LIsError := True;
          TSCLog.Instance.Error(Format(SRes(@SMcpProtocol_11),
            [LName, E.ClassName, E.Message]), 'MCP');
        end;
        on E: Exception do
        begin
          LResultText := E.Message;
          LIsError := True;
          TSCLog.Instance.Error(Format(SRes(@SMcpProtocol_12),
            [LName, E.ClassName, E.Message]), 'MCP');
        end;
      end;
      finally
        GProgressToken := '';
      end;
    end;

  { 주의: 워커 스레드 도구는 넘기지 않는다(SetRunsOnWorkerThread) — 결과를 콜백으로 기다리는 도구가
    메인 스레드에서 돌면 기다릴 길이 메시지 펌프뿐이다. 여기서 부르면 <b>이 워커가</b> 기다리고
    메인 스레드는 평소대로 메시지를 돌린다. 직렬화도 하지 않는다 — 그 핸들러가 스스로 Synchronize 한다. }
  if FRegistry.RunsOnWorkerThread(LName) then
  begin
    LDispatch();
  end
  else
  begin
    try
      RunMarshaled(LDispatch);
    except
      { 주의: 시간 초과는 도구 오류로 돌려준다 — 메인에서 아직 도는 LDispatch 가 지역 변수를 나중에 쓸 수 있으므로
        그것들을 읽지 않고 이 메시지로만 응답을 만든다. }
      on E: EMcpMainThreadTimeout do
      begin
        TSCLog.Instance.Warn(Format(SRes(@SMcpProtocol_13), [LName, E.Message]), 'MCP');
        Exit(BuildToolResultEnvelope(AId, E.Message, True));
      end;
    end;
  end;

  if Assigned(LInputRequired) then
  begin
    try
      Result := BuildInputRequiredResponse(AId, LInputRequired);
    finally
      LInputRequired.Free;
    end;

    Exit;
  end;

  if LTaskId <> '' then
  begin
    Result := BuildTaskHandleResponse(AId, LTaskId);
    Exit;
  end;

  Result := BuildToolResultEnvelope(AId, LResultText, LIsError);
end;

{ MarshalToMainThread=True 면 메인 스레드에서 실행(Synchronize 가 직렬화까지 겸함),
  아니면 크리티컬 섹션으로 워커 스레드 간 직렬화한다 — 앱의 도구/공급자 객체는 어느 경우에도
  두 스레드가 동시에 진입하지 않는다. tools/call·resources·prompts 처리가 공유한다. }
type
  /// <summary>워커와 메인이 나눠 갖는 완료 신호 — 인터페이스라 시간 초과 뒤 늦게 끝나도 해제된 것을 만지지 않는다.</summary>
  ISCMarshalBox = interface
    procedure Finish(const AError: string; AHasError: Boolean);
    function Wait(ATimeoutMs: Cardinal): Boolean;
    function HasError: Boolean;
    function ErrorText: string;
  end;

  TSCMarshalBox = class(TInterfacedObject, ISCMarshalBox)
  strict private
    FDone: TEvent;
    FError: string;
    FHasError: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Finish(const AError: string; AHasError: Boolean);
    function Wait(ATimeoutMs: Cardinal): Boolean;
    function HasError: Boolean;
    function ErrorText: string;
  end;

constructor TSCMarshalBox.Create;
begin
  inherited Create;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TSCMarshalBox.Destroy;
begin
  FDone.Free;
  inherited;
end;

procedure TSCMarshalBox.Finish(const AError: string; AHasError: Boolean);
begin
  FError := AError;
  FHasError := AHasError;
  FDone.SetEvent;
end;

function TSCMarshalBox.Wait(ATimeoutMs: Cardinal): Boolean;
begin
  Result := FDone.WaitFor(ATimeoutMs) = wrSignaled;
end;

function TSCMarshalBox.HasError: Boolean;
begin
  Result := FHasError;
end;

function TSCMarshalBox.ErrorText: string;
begin
  Result := FError;
end;

procedure TSCMcpProtocol.RunMarshaled(const AProc: TThreadProcedure);
var
  LBox: ISCMarshalBox;
  LProc: TThreadProcedure;
  LSelf: TSCMcpProtocol;
begin
  if FMarshalToMainThread and (FMainThreadTimeoutMs > 0) and (TThread.CurrentThread.ThreadID <> MainThreadID) then
  begin
    LBox := TSCMarshalBox.Create;
    LProc := AProc;
    LSelf := Self;
    TInterlocked.Increment(FPendingMarshaled);
    TThread.Queue(nil,
      procedure
      begin
        try
          try
            LProc();
            LBox.Finish('', False);
          except
            on E: Exception do
              LBox.Finish(E.Message, True);
          end;
        finally
          TInterlocked.Decrement(LSelf.FPendingMarshaled);
        end;
      end);

    if not LBox.Wait(FMainThreadTimeoutMs) then
    begin
      var LBusy := '';
      if Assigned(FOnMainThreadBusy) then
      begin
        try
          LBusy := FOnMainThreadBusy();
        except
          LBusy := '';
        end;
      end;
      if LBusy <> '' then
        LBusy := ': ' + LBusy;
      raise EMcpMainThreadTimeout.CreateFmt(SRes(@SMcpProtocol_14) +
        SRes(@SMcpProtocol_15),
        [FMainThreadTimeoutMs div 1000, LBusy]);
    end;

    if LBox.HasError then
      raise Exception.Create(LBox.ErrorText);
    Exit;
  end;

  if FMarshalToMainThread then
  begin
    TThread.Synchronize(nil, AProc);
  end
  else
  begin
    FDispatchLock.Enter;
    try
      AProc();
    finally
      FDispatchLock.Leave;
    end;
  end;
end;

procedure TSCMcpProtocol.SendNotification(const AMethod: string; AParams: TJsonObject);
begin
  if not Assigned(FNotifySink) then
  begin
    Exit;
  end;

  var LEnv := TJsonObject.Create;
  try
    LEnv.S['jsonrpc'] := '2.0';
    LEnv.S['method'] := AMethod;
    if AParams <> nil then
    begin
      LEnv.O['params'] := AParams.Clone as TJsonObject;
    end;

    FNotifySink(LEnv.ToJSON);
  finally
    LEnv.Free;
  end;
end;

procedure TSCMcpProtocol.SendSubscriptionNotif(ASub: TSCMcpSubscription; const AMethod: string;
  AParams: TJsonObject);
begin
  if not Assigned(ASub.Sink) then
  begin
    Exit;
  end;

  var LEnv := TJsonObject.Create;
  try
    LEnv.S['jsonrpc'] := '2.0';
    LEnv.S['method'] := AMethod;
    var LP := LEnv.O['params'];
    if AParams <> nil then
    begin
      LP.Assign(AParams);
    end;

    { 모든 알림에 구독 id 를 실어야 한다. stdio 는 채널이 하나뿐이라 이것 없이는
      어느 구독의 알림인지 구별할 방법이 없다. id 는 <b>원래 JSON 타입</b>으로 싣는다. }
    if ASub.IdIsNumber then
    begin
      LP.O['_meta'].L[MCP_META_SUBSCRIPTION_ID] := StrToInt64Def(ASub.IdText, 0);
    end
    else
    begin
      LP.O['_meta'].S[MCP_META_SUBSCRIPTION_ID] := ASub.IdText;
    end;

    ASub.Sink(LEnv.ToJSON);
  finally
    LEnv.Free;
  end;
end;

procedure TSCMcpProtocol.FanOutNotification(const AMethod: string; AParams: TJsonObject;
  const AWants: TFunc<TSCMcpSubscription, Boolean>);
var
  LTargets: TArray<TSCMcpSubscription>;
begin
  { 락 안에서 대상만 추려 내고, 실제 전송은 락 밖에서 한다 — sink 은 소켓 쓰기라
    느릴 수 있고, 그 사이 다른 스레드가 구독을 열고 닫을 수 있다. }
  FSubLock.Enter;
  try
    SetLength(LTargets, 0);
    for var LSub in FSubscriptions.Values do
    begin
      if AWants(LSub) then
      begin
        LTargets := LTargets + [LSub];
      end;
    end;
  finally
    FSubLock.Leave;
  end;

  for var LSub in LTargets do
  begin
    SendSubscriptionNotif(LSub, AMethod, AParams);
  end;
end;

function TSCMcpProtocol.OpenSubscription(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
begin
  Result := '';

  { 알림 없는 구독(id 가 없는 알림 요청)은 붙잡을 대상이 없다. }
  var LIdText := '';
  var LIdIsNumber := False;
  case AId.Typ of
    jdtNone:
      Exit;
    jdtInt, jdtLong, jdtULong:
      begin
        LIdText := IntToStr(AId.LongValue);
        LIdIsNumber := True;
      end;
  else
    LIdText := AId.Value;
  end;

  if LIdText = '' then
  begin
    Exit;
  end;

  var LSub := TSCMcpSubscription.Create;
  LSub.IdText := LIdText;
  LSub.IdIsNumber := LIdIsNumber;
  LSub.Sink := GRequestSink;

  { 서버가 실제로 지원하는 것만 받아들인다. 응답(ack)에는 <b>합의된 부분집합</b>을
    돌려줘야 하므로, 여기서 걸러낸 결과가 곧 ack 의 내용이 된다. }
  var LWant := AParams.O['notifications'];
  LSub.Filter.ToolsListChanged := LWant.B['toolsListChanged'];
  LSub.Filter.PromptsListChanged := LWant.B['promptsListChanged'] and Assigned(FPromptProvider);
  LSub.Filter.ResourcesListChanged := LWant.B['resourcesListChanged'] and Assigned(FResourceProvider);

  if Assigned(FResourceProvider) then
  begin
    var LUris := LWant.A['resourceSubscriptions'];
    for var I := 0 to LUris.Count - 1 do
    begin
      LSub.Filter.ResourceUris := LSub.Filter.ResourceUris + [LUris.S[I]];
    end;
  end;

  FSubLock.Enter;
  try
    { 같은 id 로 다시 열면 앞의 것을 대체한다(재연결 시 흔한 경우). }
    FSubscriptions.AddOrSetValue(LIdText, LSub);
  finally
    FSubLock.Leave;
  end;

  { 주의: ack 이 이 구독의 첫 메시지여야 한다. 그 전에 다른 알림을 보내면 클라이언트는
    아직 구독 id 를 모른 상태에서 알림을 받게 된다. }
  var LAck := TJsonObject.Create;
  try
    var LN := LAck.O['notifications'];
    if LSub.Filter.ToolsListChanged then
    begin
      LN.B['toolsListChanged'] := True;
    end;

    if LSub.Filter.PromptsListChanged then
    begin
      LN.B['promptsListChanged'] := True;
    end;

    if LSub.Filter.ResourcesListChanged then
    begin
      LN.B['resourcesListChanged'] := True;
    end;

    for var LUri in LSub.Filter.ResourceUris do
    begin
      LN.A['resourceSubscriptions'].Add(LUri);
    end;

    SendSubscriptionNotif(LSub, 'notifications/subscriptions/acknowledged', LAck);
  finally
    LAck.Free;
  end;
end;

function TSCMcpProtocol.ClientSupportsTasks: Boolean;
begin
  { 주의: 지원한다고 선언하지 않은 클라이언트에게 작업 핸들을 돌려주면 안 된다. 그 클라이언트는
    resultType:"task" 를 이해하지 못해 결과를 잃어버린다. }
  Result := FTasksEnabled and (GReqClientCaps <> nil) and
            GReqClientCaps.O['extensions'].Contains(MCP_EXT_TASKS);
end;

function TSCMcpProtocol.CreateTask(const AStatusMessage: string): string;
begin
  var LTask := TSCMcpTask.Create;
  LTask.Status := tsWorking;
  LTask.StatusMessage := AStatusMessage;

  FTaskLock.Enter;
  try
    Inc(FTaskSeq);
    { 응답을 보내기 <b>전에</b> 등록한다 — 클라이언트가 핸들을 받자마자 폴링할 수 있어야 한다. }
    LTask.TaskId := Format('task-%d', [FTaskSeq]);
    Result := LTask.TaskId;
    FTasks.Add(Result, LTask);
  finally
    FTaskLock.Leave;
  end;
end;

procedure TSCMcpProtocol.CompleteTask(const ATaskId, AResultText: string);
var
  LTask: TSCMcpTask;
begin
  FTaskLock.Enter;
  try
    if FTasks.TryGetValue(ATaskId, LTask) and not LTask.Status.IsTerminal then
    begin
      LTask.ResultText := AResultText;
      LTask.Status := tsCompleted;
    end;
  finally
    FTaskLock.Leave;
  end;
end;

procedure TSCMcpProtocol.FailTask(const ATaskId, AMessage: string);
var
  LTask: TSCMcpTask;
begin
  FTaskLock.Enter;
  try
    if FTasks.TryGetValue(ATaskId, LTask) and not LTask.Status.IsTerminal then
    begin
      LTask.ErrorMessage := AMessage;
      LTask.Status := tsFailed;
    end;
  finally
    FTaskLock.Leave;
  end;
end;

procedure TSCMcpProtocol.UpdateTaskStatus(const ATaskId, AMessage: string);
var
  LTask: TSCMcpTask;
begin
  FTaskLock.Enter;
  try
    if FTasks.TryGetValue(ATaskId, LTask) and not LTask.Status.IsTerminal then
    begin
      LTask.StatusMessage := AMessage;
    end;
  finally
    FTaskLock.Leave;
  end;
end;

procedure TSCMcpProtocol.RequireTaskInput(const ATaskId, AInputRequestsJson: string);
var
  LTask: TSCMcpTask;
begin
  FTaskLock.Enter;
  try
    if FTasks.TryGetValue(ATaskId, LTask) and not LTask.Status.IsTerminal then
    begin
      LTask.InputRequestsJson := AInputRequestsJson;
      LTask.InputResponsesJson := '';
      LTask.Status := tsInputRequired;
    end;
  finally
    FTaskLock.Leave;
  end;
end;

function TSCMcpProtocol.TaskInputResponses(const ATaskId: string): string;
var
  LTask: TSCMcpTask;
begin
  Result := '';
  FTaskLock.Enter;
  try
    if FTasks.TryGetValue(ATaskId, LTask) then
    begin
      Result := LTask.InputResponsesJson;
    end;
  finally
    FTaskLock.Leave;
  end;
end;

procedure TSCMcpProtocol.FillTaskFields(ATask: TSCMcpTask; AInto: TJsonObject);
begin
  AInto.S['taskId'] := ATask.TaskId;
  AInto.S['status'] := ATask.Status.ToString;
  AInto.I['ttlMs'] := FTaskTtlMs;
  AInto.I['pollIntervalMs'] := FTaskPollIntervalMs;

  if ATask.StatusMessage <> '' then
  begin
    AInto.S['statusMessage'] := ATask.StatusMessage;
  end;
end;

function TSCMcpProtocol.BuildTaskHandleResponse(const AId: TJsonDataValueHelper; const ATaskId: string): string;
var
  LTask: TSCMcpTask;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    { 주의: resultType 이 'complete' 도 'input_required' 도 아닌 세 번째 모양이다. 확장이
      정의한 값이며, 확장을 선언한 클라이언트만 이해한다. }
    LResult.S['resultType'] := 'task';

    FTaskLock.Enter;
    try
      if FTasks.TryGetValue(ATaskId, LTask) then
      begin
        FillTaskFields(LTask, LResult);
      end;
    finally
      FTaskLock.Leave;
    end;

    if FServerName <> '' then
    begin
      var LInfo := LResult.O['_meta'].O[MCP_META_SERVER_INFO];
      LInfo.S['name'] := FServerName;
      LInfo.S['version'] := FServerVersion;
    end;

    Result := LEnv.ToJSON;
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildTasksGetResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LTask: TSCMcpTask;
  LStatus: TSCMcpTaskStatus;
  LResultText: string;
  LErrorMessage: string;
  LInputRequests: string;
begin
  var LTaskId := AParams.S['taskId'];

  FTaskLock.Enter;
  try
    if not FTasks.TryGetValue(LTaskId, LTask) then
    begin
      Result := BuildErrorResponse(AId, -32602, SRes(@SMcpProtocol_16) + LTaskId);
      Exit;
    end;

    { 락 안에서 스냅샷만 뜨고 JSON 조립은 밖에서 한다. }
    LStatus := LTask.Status;
    LResultText := LTask.ResultText;
    LErrorMessage := LTask.ErrorMessage;
    LInputRequests := LTask.InputRequestsJson;
  finally
    FTaskLock.Leave;
  end;

  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    LResult.S['resultType'] := 'complete';

    FTaskLock.Enter;
    try
      if FTasks.TryGetValue(LTaskId, LTask) then
      begin
        FillTaskFields(LTask, LResult);
      end;
    finally
      FTaskLock.Leave;
    end;

    case LStatus of
      tsCompleted:
        begin
          { 원래 요청이 동기로 돌려줬을 결과를 그대로 싣는다. }
          var LContent := LResult.O['result'].A['content'].AddObject;
          LContent.S['type'] := 'text';
          LContent.S['text'] := LResultText;
          LResult.O['result'].B['isError'] := False;
        end;
      tsFailed:
        begin
          LResult.O['error'].I['code'] := -32603;
          LResult.O['error'].S['message'] := LErrorMessage;
        end;
      tsInputRequired:
        if LInputRequests <> '' then
        begin
          try
            var LReq := TJsonObject.Parse(LInputRequests) as TJsonObject;
            try
              LResult.O['inputRequests'].Assign(LReq);
            finally
              LReq.Free;
            end;
          except
            { 요구 목록이 깨졌으면 상태만 알린다 — 클라이언트가 폴링을 이어 갈 수 있다. }
          end;
        end;
    end;

    if FServerName <> '' then
    begin
      LResult.O['_meta'].O[MCP_META_SERVER_INFO].S['name'] := FServerName;
      LResult.O['_meta'].O[MCP_META_SERVER_INFO].S['version'] := FServerVersion;
    end;

    Result := LEnv.ToJSON;
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildTasksUpdateResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LTask: TSCMcpTask;
begin
  var LTaskId := AParams.S['taskId'];

  FTaskLock.Enter;
  try
    if not FTasks.TryGetValue(LTaskId, LTask) then
    begin
      Result := BuildErrorResponse(AId, -32602, SRes(@SMcpProtocol_17) + LTaskId);
      Exit;
    end;

    if AParams.Contains('inputResponses') then
    begin
      LTask.InputResponsesJson := AParams.O['inputResponses'].ToJSON;
      { 입력을 받았으니 다시 진행 상태로. 도구가 TaskInputResponses 로 읽어 이어 간다. }
      if LTask.Status = tsInputRequired then
      begin
        LTask.Status := tsWorking;
        LTask.InputRequestsJson := '';
      end;
    end;
  finally
    FTaskLock.Leave;
  end;

  var LEnv := NewEnvelope(AId);
  try
    LEnv.O['result'];
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildTasksCancelResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LTask: TSCMcpTask;
begin
  var LTaskId := AParams.S['taskId'];

  FTaskLock.Enter;
  try
    { 주의: 취소는 협조적이다 — 의사를 접수할 뿐 멈춘다고 약속하지 않는다.
      이미 끝난 작업은 건드리지 않는다(종료 상태는 되돌아가지 않는다). }
    if FTasks.TryGetValue(LTaskId, LTask) and not LTask.Status.IsTerminal then
    begin
      LTask.Status := tsCancelled;
    end;
  finally
    FTaskLock.Leave;
  end;

  var LEnv := NewEnvelope(AId);
  try
    LEnv.O['result'];
    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.IsSubscriptionOpen(const ASubId: string): Boolean;
begin
  FSubLock.Enter;
  try
    Result := FSubscriptions.ContainsKey(ASubId);
  finally
    FSubLock.Leave;
  end;
end;

procedure TSCMcpProtocol.CloseSubscription(const ASubId: string);
var
  LSub: TSCMcpSubscription;
begin
  FSubLock.Enter;
  try
    if not FSubscriptions.TryGetValue(ASubId, LSub) then
    begin
      Exit;
    end;

    FSubscriptions.ExtractPair(ASubId);
  finally
    FSubLock.Leave;
  end;

  try
    { 원래 subscriptions/listen 요청에 대한 <b>빈 결과</b> — 이것이 정상 종료 신호다. }
    if Assigned(LSub.Sink) then
    begin
      var LEnv := TJsonObject.Create;
      try
        LEnv.S['jsonrpc'] := '2.0';
        if LSub.IdIsNumber then
        begin
          LEnv.L['id'] := StrToInt64Def(LSub.IdText, 0);
        end
        else
        begin
          LEnv.S['id'] := LSub.IdText;
        end;

        var LResult := LEnv.O['result'];
        LResult.S['resultType'] := 'complete';
        if LSub.IdIsNumber then
        begin
          LResult.O['_meta'].L[MCP_META_SUBSCRIPTION_ID] := StrToInt64Def(LSub.IdText, 0);
        end
        else
        begin
          LResult.O['_meta'].S[MCP_META_SUBSCRIPTION_ID] := LSub.IdText;
        end;

        LSub.Sink(LEnv.ToJSON);
      finally
        LEnv.Free;
      end;
    end;
  finally
    LSub.Free;
  end;
end;

procedure TSCMcpProtocol.CloseAllSubscriptions;
var
  LIds: TArray<string>;
begin
  FSubLock.Enter;
  try
    LIds := FSubscriptions.Keys.ToArray;
  finally
    FSubLock.Leave;
  end;

  for var LId in LIds do
  begin
    CloseSubscription(LId);
  end;
end;

procedure TSCMcpProtocol.NotifyResourceUpdated(const AUri: string);
begin
  var LParams := TJsonObject.Create;
  try
    LParams.S['uri'] := AUri;
    FanOutNotification('notifications/resources/updated', LParams,
      function(ASub: TSCMcpSubscription): Boolean
      begin
        Result := ASub.Filter.WantsResource(AUri);
      end);
  finally
    LParams.Free;
  end;
end;

{ 아래 세 알림은 두 경로로 나간다.
    legacy — 브로드캐스트 채널(NotifySink). 구 클라이언트는 initialize 에서 listChanged 를
             보고 "올 수 있다"고 알 뿐 따로 구독하지 않는다.
    modern — subscriptions/listen 으로 그 종류를 옵트인한 스트림에만.
  주의: 두 경로를 합치면 안 된다. modern 클라이언트에 브로드캐스트로 보내면 구독하지 않은
  알림을 보내는 것이 되고(스펙 위반), legacy 클라이언트를 구독 목록에 넣을 방법은 없다. }

procedure TSCMcpProtocol.NotifyToolsListChanged;
begin
  SendNotification('notifications/tools/list_changed', nil);
  FanOutNotification('notifications/tools/list_changed', nil,
    function(ASub: TSCMcpSubscription): Boolean
    begin
      Result := ASub.Filter.ToolsListChanged;
    end);
end;

procedure TSCMcpProtocol.NotifyResourcesListChanged;
begin
  SendNotification('notifications/resources/list_changed', nil);
  FanOutNotification('notifications/resources/list_changed', nil,
    function(ASub: TSCMcpSubscription): Boolean
    begin
      Result := ASub.Filter.ResourcesListChanged;
    end);
end;

procedure TSCMcpProtocol.NotifyPromptsListChanged;
begin
  SendNotification('notifications/prompts/list_changed', nil);
  FanOutNotification('notifications/prompts/list_changed', nil,
    function(ASub: TSCMcpSubscription): Boolean
    begin
      Result := ASub.Filter.PromptsListChanged;
    end);
end;

function TSCMcpProtocol.IsCancelled(const ARequestId: string): Boolean;
begin
  if FStopping then
  begin
    Exit(True);
  end;

  FCancelLock.Enter;
  try
    Result := FCancelled.ContainsKey(ARequestId);
  finally
    FCancelLock.Leave;
  end;
end;

function TSCMcpProtocol.BuildResourcesListResponse(const AId: TJsonDataValueHelper): string;
var
  LList: TArray<TSCMcpResource>;
begin
  RunMarshaled(
    procedure
    begin
      LList := FResourceProvider.ListResources;
    end);

  var LEnv := NewEnvelope(AId);
  try
    var LArr := LEnv.O['result'].A['resources'];
    for var LRes in LList do
    begin
      var LObj := LArr.AddObject;
      LObj.S['uri'] := LRes.Uri;
      LObj.S['name'] := LRes.Name;
      if LRes.Title <> '' then
        LObj.S['title'] := LRes.Title;
      if LRes.Description <> '' then
        LObj.S['description'] := LRes.Description;
      if LRes.MimeType <> '' then
        LObj.S['mimeType'] := LRes.MimeType;
      if LRes.Size >= 0 then
        LObj.L['size'] := LRes.Size;
    end;

    Result := FinishResult(LEnv, True);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildResourcesReadResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LUri: string;
  LContent: TSCMcpResourceContent;
  LNotFound: Boolean;
  LError: string;
begin
  LUri := AParams.S['uri'];
  if LUri = '' then
  begin
    Result := BuildErrorResponse(AId, -32602, SRes(@SMcpProtocol_18));
    Exit;
  end;

  LNotFound := False;
  LError := '';
  RunMarshaled(
    procedure
    begin
      try
        LContent := FResourceProvider.ReadResource(LUri);
      except
        on E: EMcpResourceNotFound do
          LNotFound := True;
        on E: Exception do
          LError := E.Message;
      end;
    end);

  if LNotFound then
  begin
    { 주의: 코드가 세대마다 다르다. modern 세대는 -32002 를 폐기하고 JSON-RPC 규격에 맞춰
      -32602(Invalid params)를 쓴다 — 그런데 구 클라이언트는 -32602 를 "리소스 없음"으로
      알아보지 못한다. 그래서 요청이 선언한 세대에 맞춰 골라 보낸다. data.uri 는 양쪽 공통. }
    var LEnv := NewEnvelope(AId);
    try
      if GEra = meModern then
      begin
        LEnv.O['error'].I['code'] := -32602;
      end
      else
      begin
        LEnv.O['error'].I['code'] := -32002;
      end;

      LEnv.O['error'].S['message'] := 'Resource not found';
      LEnv.O['error'].O['data'].S['uri'] := LUri;
      Result := LEnv.ToJSON;
    finally
      LEnv.Free;
    end;

    Exit;
  end;

  if LError <> '' then
  begin
    Result := BuildErrorResponse(AId, -32603, SRes(@SMcpProtocol_19) + LError);
    Exit;
  end;

  var LEnv := NewEnvelope(AId);
  try
    var LC := LEnv.O['result'].A['contents'].AddObject;
    if LContent.Uri <> '' then
      LC.S['uri'] := LContent.Uri
    else
      LC.S['uri'] := LUri;
    if LContent.MimeType <> '' then
      LC.S['mimeType'] := LContent.MimeType;
    if LContent.IsBlob then
      LC.S['blob'] := LContent.BlobBase64
    else
      LC.S['text'] := LContent.Text;
    Result := FinishResult(LEnv, True);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildPromptsListResponse(const AId: TJsonDataValueHelper): string;
var
  LList: TArray<TSCMcpPrompt>;
begin
  RunMarshaled(
    procedure
    begin
      LList := FPromptProvider.ListPrompts;
    end);

  var LEnv := NewEnvelope(AId);
  try
    var LArr := LEnv.O['result'].A['prompts'];
    for var LP in LList do
    begin
      var LObj := LArr.AddObject;
      LObj.S['name'] := LP.Name;
      if LP.Title <> '' then
        LObj.S['title'] := LP.Title;
      if LP.Description <> '' then
        LObj.S['description'] := LP.Description;
      if Length(LP.Arguments) > 0 then
      begin
        var LArgsArr := LObj.A['arguments'];
        for var LArg in LP.Arguments do
        begin
          var LArgObj := LArgsArr.AddObject;
          LArgObj.S['name'] := LArg.Name;
          if LArg.Description <> '' then
            LArgObj.S['description'] := LArg.Description;
          if LArg.Required then
            LArgObj.B['required'] := True;
        end;
      end;
    end;

    Result := FinishResult(LEnv, True);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildPromptsGetResponse(const AId: TJsonDataValueHelper; AParams: TJsonObject): string;
var
  LName: string;
  LArgs: TJsonObject;
  LRes: TSCMcpPromptResult;
  LError: string;
begin
  LName := AParams.S['name'];
  if LName = '' then
  begin
    Result := BuildErrorResponse(AId, -32602, SRes(@SMcpProtocol_20));
    Exit;
  end;

  LArgs := AParams.O['arguments'];
  LError := '';
  RunMarshaled(
    procedure
    begin
      try
        LRes := FPromptProvider.GetPrompt(LName, LArgs);
      except
        on E: EMcpPromptError do
          LError := E.Message;
        on E: Exception do
          LError := E.Message;
      end;
    end);

  if LError <> '' then
  begin
    { 미존재/인자오류는 -32602(Invalid params) }
    Result := BuildErrorResponse(AId, -32602, LError);
    Exit;
  end;

  var LEnv := NewEnvelope(AId);
  try
    var LResult := LEnv.O['result'];
    if LRes.Description <> '' then
      LResult.S['description'] := LRes.Description;
    var LMsgs := LResult.A['messages'];
    for var LMsg in LRes.Messages do
    begin
      var LObj := LMsgs.AddObject;
      if LMsg.Role <> '' then
        LObj.S['role'] := LMsg.Role
      else
        LObj.S['role'] := 'user';
      var LContent := LObj.O['content'];
      LContent.S['type'] := 'text';
      LContent.S['text'] := LMsg.Text;
    end;

    Result := FinishResult(LEnv);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.BuildToolsListResponse(const AId: TJsonDataValueHelper): string;
begin
  var LEnv := NewEnvelope(AId);
  try
    var LToolsArr := LEnv.O['result'].A['tools'];

    { 이름순 고정 — MCP modern 규격이 결정적 순서를 권고한다. 순서가 흔들리면 목록을
      캐시한 클라이언트가 매번 무효화하고, LLM 프롬프트 캐시도 계속 빗나간다.
      등록 순서는 RTTI 순회·해시 순서에 좌우되므로 여기서 확정한다. }
    var LTools := FRegistry.ListTools;
    TArray.Sort<TSCMcpToolInfo>(LTools, TComparer<TSCMcpToolInfo>.Construct(
      function(const A, B: TSCMcpToolInfo): Integer
      begin
        Result := CompareStr(A.Name, B.Name);
      end));

    for var LInfo in LTools do
    begin
      var LToolObj := LToolsArr.AddObject;
      LToolObj.S['name'] := LInfo.Name;
      LToolObj.S['description'] := LInfo.Description;

      // 저장된 inputSchema 문자열을 파싱해 실제 JSON 객체로 붙인다(문자열 그대로 넣지 않음).
      // 개별 도구 단위로 파싱 실패를 가드한다(ParseSchemaOrFallback 참조).
      var LSchema := ParseSchemaOrFallback(LInfo.Name, LInfo.InputSchemaJson);
      try
        LToolObj.O['inputSchema'] := LSchema.Clone as TJsonObject;
      finally
        LSchema.Free;
      end;
    end;

    Result := FinishResult(LEnv, True);
  finally
    LEnv.Free;
  end;
end;

function TSCMcpProtocol.DispatchRequest(AReq: TJsonObject): string;
begin
  var LMethod := AReq.S['method'];
  { Values[] 로 읽으면 id 의 실제 JSON 타입(문자열/숫자/없음)을 그대로 보존한다.
    L[]/I[] 처럼 Int64 로 강제 변환하지 않으므로 문자열 id(UUID 등)에서도 예외가 발생하지 않는다. }
  var LId := AReq.Values['id'];

  { 주의: server/discover 는 버전 검사 이전에 답한다. 이 메서드의 존재 이유가 "당신은 어떤 버전을
    받습니까"를 묻는 것인데, 여기서 버전 불일치로 막으면 물어볼 방법 자체가 사라진다.
    stdio 에서는 세대 판별 탐침으로도 쓰인다. }
  if LMethod = 'server/discover' then
  begin
    Result := BuildDiscoverResponse(LId);
    Exit;
  end;

  { modern 요청이 우리가 모르는 버전을 선언했으면 여기서 끊는다. 클라이언트는 data.supported
    에서 하나를 골라 같은 요청을 다시 보낸다. }
  if (GEra = meModern) and (GReqProtocolVersion <> MCP_PROTOCOL_MODERN) then
  begin
    Result := BuildUnsupportedVersionResponse(LId, GReqProtocolVersion);
    Exit;
  end;

  { modern 세대에 없는 메서드들 — modern 요청이 부르면 없는 메서드다. legacy 요청은
    세대 판정에서 이미 갈라져 아래 분기로 그대로 간다. }
  if (GEra = meModern) and
     ((LMethod = 'initialize') or (LMethod = 'notifications/initialized') or
      (LMethod = 'ping') or (LMethod = 'logging/setLevel')) then
  begin
    Result := BuildErrorResponse(LId, -32601,
      Format(SRes(@SMcpProtocol_21), [LMethod, MCP_PROTOCOL_MODERN]));
    Exit;
  end;

  { 주의: subscriptions/listen 은 <b>지금 응답하지 않는다</b>. 이 요청의 응답은 구독이 끝날 때
    보내는 빈 결과이고, 그때까지는 스트림이 열려 있어야 한다. 여기서 빈 문자열을 돌려주면
    전송 계층이 "아직 응답 없음"으로 보고 스트림을 붙잡는다. }
  if (GEra = meModern) and (LMethod = 'subscriptions/listen') then
  begin
    Result := OpenSubscription(LId, AReq.O['params']);
    Exit;
  end;

  { Tasks 확장. 확장을 켜지 않았으면 이 메서드들은 존재하지 않는다(-32601 로 떨어진다). }
  if FTasksEnabled and (GEra = meModern) then
  begin
    if LMethod = 'tasks/get' then
    begin
      Result := BuildTasksGetResponse(LId, AReq.O['params']);
      Exit;
    end;

    if LMethod = 'tasks/update' then
    begin
      Result := BuildTasksUpdateResponse(LId, AReq.O['params']);
      Exit;
    end;

    if LMethod = 'tasks/cancel' then
    begin
      Result := BuildTasksCancelResponse(LId, AReq.O['params']);
      Exit;
    end;
  end;

  if LMethod = 'initialize' then
  begin
    Result := BuildInitializeResponse(LId, AReq.O['params']);
  end
  else
  if LMethod = 'notifications/initialized' then
  begin
    Result := '';
  end
  else
  if LMethod = 'notifications/cancelled' then
  begin
    { 클라이언트가 요청 취소 통지 — requestId 를 취소 집합에 넣어 도구 핸들러가 IsCancelled 로
      폴링해 조기 중단할 수 있게 한다(주로 HTTP 동시 요청에서 유효). 응답 없음(알림). }
    var LCancelId := JsonValueToStr(AReq.O['params'], 'requestId');
    if LCancelId <> '' then
    begin
      FCancelLock.Enter;
      try
        FCancelled.AddOrSetValue(LCancelId, True);
      finally
        FCancelLock.Leave;
      end;
    end;

    Result := '';
  end
  else
  if LMethod = 'ping' then
  begin
    Result := BuildPingResponse(LId);
  end
  else
  if LMethod = 'tools/list' then
  begin
    Result := BuildToolsListResponse(LId);
  end
  else
  if LMethod = 'tools/call' then
  begin
    Result := BuildToolsCallResponse(LId, AReq.O['params']);
  end
  else
  if (LMethod = 'resources/list') and Assigned(FResourceProvider) then
  begin
    Result := BuildResourcesListResponse(LId);
  end
  else
  if (LMethod = 'resources/read') and Assigned(FResourceProvider) then
  begin
    Result := BuildResourcesReadResponse(LId, AReq.O['params']);
  end
  else
  if (LMethod = 'prompts/list') and Assigned(FPromptProvider) then
  begin
    Result := BuildPromptsListResponse(LId);
  end
  else
  if (LMethod = 'prompts/get') and Assigned(FPromptProvider) then
  begin
    Result := BuildPromptsGetResponse(LId, AReq.O['params']);
  end
  else
  if (LMethod = 'completion/complete') and Assigned(FCompletionProvider) then
  begin
    Result := BuildCompletionResponse(LId, AReq.O['params']);
  end
  else
  if (LMethod = 'logging/setLevel') and FLoggingEnabled then
  begin
    { 클라이언트가 최소 로그 레벨 지정 — 저장만 하고 빈 result 반환. 필터링은 소비자 정책. }
    FLogLevel := AReq.O['params'].S['level'];
    var LEnv := NewEnvelope(LId);
    try
      LEnv.O['result'];
      Result := LEnv.ToJSON;
    finally
      LEnv.Free;
    end;
  end
  else
  begin
    Result := BuildErrorResponse(LId, -32601, SRes(@SMcpProtocol_22) + LMethod);
  end;
end;

function TSCMcpProtocol.Handle(const ARequestJson: string; out AIsNotification: Boolean): string;
begin
  { 기본 요청 sink 은 서버 브로드캐스트 채널(FNotifySink) — stdio 는 이게 stdout 이라 progress/log 가
    그대로 나간다. HTTP 는 요청별 SSE 스트림을 쓰려면 sink 인자 오버로드를 호출한다. }
  Result := Handle(ARequestJson, AIsNotification, FNotifySink);
end;

function TSCMcpProtocol.Handle(const ARequestJson: string; out AIsNotification: Boolean;
  const ARequestSink: TProc<string>): string;
var
  LReq: TJsonObject;
begin
  AIsNotification := False;

  try
    LReq := TJsonObject.Parse(ARequestJson) as TJsonObject;
  except
    on E: Exception do
    begin
      Result := '{"jsonrpc":"2.0","id":null,"error":{"code":-32700,"message":"Parse error"}}';
      Exit;
    end;
  end;

  { 이 스레드의 요청 컨텍스트 설정 — 처리 중 TSCMcpContext.Current(및 McpReportProgress/McpLog)가
    sink·프로토콜·요청 id 를 읽는다. IsCancelled 는 요청 id 로 취소 집합을 조회하므로 id 도 저장한다. }
  var LPrevSink := GRequestSink;
  var LPrevProto := GContextProtocol;
  var LPrevReqId := GRequestId;
  var LPrevEra := GEra;
  var LPrevVer := GReqProtocolVersion;
  var LPrevLogLevel := GReqLogLevel;
  GRequestSink := ARequestSink;
  GContextProtocol := Self;
  GRequestId := JsonValueToStr(LReq, 'id');
  try
    AIsNotification := not LReq.Contains('id');

    { 세대·버전·로그레벨을 요청에서 뽑는다. 이후 모든 응답 조립이 이 값을 본다. }
    var LEraError := '';
    if SetupRequestEra(LReq, LEraError) then
    begin
      Result := DispatchRequest(LReq);
    end
    else
    begin
      Result := BuildErrorResponse(LReq.Values['id'], -32602, LEraError);
    end;

    if AIsNotification then
    begin
      Result := '';
    end;
  finally
    GRequestSink := LPrevSink;
    GContextProtocol := LPrevProto;
    GRequestId := LPrevReqId;
    GEra := LPrevEra;
    GReqProtocolVersion := LPrevVer;
    GReqLogLevel := LPrevLogLevel;
    LReq.Free;
  end;
end;

function TSCMcpProtocol.SetupRequestEra(AReq: TJsonObject; out AError: string): Boolean;
begin
  Result := True;
  AError := '';
  GEra := meLegacy;
  GReqProtocolVersion := '';
  GReqLogLevel := '';
  GInputResponses := nil;
  GRequestState := '';
  GReqClientCaps := nil;

  if not AReq.Contains('params') then
  begin
    Exit;
  end;

  var LParams := AReq.O['params'];

  { MRTR 재시도가 실어 온 값들 — 세대와 무관하게 그냥 읽어 둔다(legacy 는 보내지 않는다). }
  if LParams.Contains('inputResponses') then
  begin
    GInputResponses := LParams.O['inputResponses'];
  end;

  GRequestState := LParams.S['requestState'];

  if not LParams.Contains('_meta') then
  begin
    Exit;
  end;

  var LMeta := LParams.O['_meta'];

  { 주의: _meta 가 있다고 modern 이 아니다. legacy 클라이언트도 progressToken 을 _meta 로 보낸다.
    갈림길은 protocolVersion 키 하나다. }
  if not LMeta.Contains(MCP_META_PROTOCOL_VERSION) then
  begin
    Exit;
  end;

  GEra := meModern;
  GReqProtocolVersion := LMeta.S[MCP_META_PROTOCOL_VERSION];
  GReqLogLevel := LMeta.S[MCP_META_LOG_LEVEL];

  { clientCapabilities 는 필수다. 빠지면 형식 오류(-32602)이지 버전 오류가 아니다 —
    서버가 클라이언트 능력을 모른 채로는 무엇을 되돌려도 규격 위반이 될 수 있다. }
  if not LMeta.Contains(MCP_META_CLIENT_CAPABILITIES) then
  begin
    AError := Format(SRes(@SMcpProtocol_23),
      [MCP_META_CLIENT_CAPABILITIES, MCP_PROTOCOL_MODERN]);
    Result := False;
    Exit;
  end;

  GReqClientCaps := LMeta.O[MCP_META_CLIENT_CAPABILITIES];
end;

function TSCMcpProtocol.NegotiateProtocolVersion(const AClientVersion: string): string;
const
  SUPPORTED_VERSIONS: array[0..2] of string = ('2025-11-25', '2025-06-18', '2025-03-26');
begin
  Result := SUPPORTED_PROTOCOL;

  for var LVer in SUPPORTED_VERSIONS do
  begin
    if LVer = AClientVersion then
    begin
      Result := AClientVersion;
      Exit;
    end;
  end;
end;

function TSCMcpProtocol.NewEnvelope(const AId: TJsonDataValueHelper): TJsonObject;
begin
  Result := TJsonObject.Create;
  Result.S['jsonrpc'] := '2.0';
  { Values[] 대입은 원본 id 의 JSON 타입(문자열/숫자/누락→null)을 그대로 복제한다
    (JsonDataObjects 의 SetInternValue 가 Typ 별로 분기 복사). 요청 id 와 응답 id 가
    반드시 동일 타입·값이어야 하는 JSON-RPC 상관관계(correlation) 요구사항을 만족한다. }
  Result.Values['id'] := AId;
end;

{$ENDREGION}

end.
