/// <summary>
///   MCP 가 <b>선으로 주고받는 어휘</b> — 프로토콜 버전, 예약 <c>_meta</c> 키, 확장 식별자,
///   예약 오류 코드, 그리고 그 값들을 담는 열거형.
/// </summary>
/// <remarks>
///   주의: 이 유닛이 <b>따로 있는 이유</b>는 클라이언트와 서버가 <b>같은 상수를 봐야</b> 하기
///   때문이다. 서버쪽 <c>SCMcp.Protocol</c> 이 이것을 들고 클라이언트(<c>SCHttp.Mcp</c>)가
///   그것을 <c>uses</c> 하면, 컴파일러가 서버 유닛들을 <c>FBNet.Client</c> 에도 <b>암묵적으로</b>
///   링크해 두 패키지를 함께 쓰는 앱이 <c>E2199 both contain unit 'SCMcp.Protocol'</c> 로 멈춘다.
///   <para>그래서 어휘만 <b>둘 다 requires 하는 FBCore</b> 에 둔다. 값을 한 벌로
///   유지하면서 패키지 사이에 새 의존을 만들지 않는 유일한 자리다. 이 유닛은 RTL 밖의
///   어떤 것에도 기대지 않는다 — 그래야 어느 쪽에서 써도 딸려 오는 것이 없다.</para>
/// </remarks>
unit SCMcp.Types;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

const
  /// <summary>요청별 <c>_meta</c> 방식(modern)의 프로토콜 버전.</summary>
  MCP_PROTOCOL_MODERN = '2026-07-28';

  /// <summary><c>initialize</c> 핸드셰이크 방식(legacy) 중 우리가 지원하는 최신 버전.</summary>
  /// <remarks>legacy 협상에서 클라이언트가 모르는 버전을 보내면 이 값으로 답한다.</remarks>
  MCP_PROTOCOL_LEGACY_LATEST = '2025-11-25';

  /// <summary><c>initialize</c> 협상의 기본 응답값. <see cref="MCP_PROTOCOL_LEGACY_LATEST"/> 와 같다.</summary>
  /// <remarks>
  ///   주의: modern 버전이 아니라 <b>legacy 최신</b>이다. <c>initialize</c> 를 보냈다는 것 자체가
  ///   legacy 클라이언트라는 뜻이므로, 여기서 modern 버전을 답하면 상대가 이해할 수 없는
  ///   프로토콜을 광고하는 셈이 된다.
  /// </remarks>
  SUPPORTED_PROTOCOL = MCP_PROTOCOL_LEGACY_LATEST;

  { 요청·응답 _meta 의 예약 키(MCP modern 판). io.modelcontextprotocol/ 접두어는 스펙 예약분이다. }

  /// <summary>요청 <c>_meta</c> — 이 요청의 프로토콜 버전(필수). <b>세대 판정의 기준</b>이다.</summary>
  MCP_META_PROTOCOL_VERSION = 'io.modelcontextprotocol/protocolVersion';
  /// <summary>요청 <c>_meta</c> — 클라이언트 이름·버전(선택).</summary>
  MCP_META_CLIENT_INFO = 'io.modelcontextprotocol/clientInfo';
  /// <summary>요청 <c>_meta</c> — 이 요청에 관련된 클라이언트 능력(필수).</summary>
  MCP_META_CLIENT_CAPABILITIES = 'io.modelcontextprotocol/clientCapabilities';
  /// <summary>요청 <c>_meta</c> — 이 요청에 대해 서버가 낼 최소 로그 레벨(선택).</summary>
  MCP_META_LOG_LEVEL = 'io.modelcontextprotocol/logLevel';
  /// <summary>결과 <c>_meta</c> — 서버 이름·버전.</summary>
  MCP_META_SERVER_INFO = 'io.modelcontextprotocol/serverInfo';
  /// <summary>알림 <c>_meta</c> — 그 알림을 낳은 구독 요청의 식별자.</summary>
  MCP_META_SUBSCRIPTION_ID = 'io.modelcontextprotocol/subscriptionId';

  /// <summary>Tasks 확장 식별자. 능력의 <c>extensions</c> 맵 키로 쓴다.</summary>
  MCP_EXT_TASKS = 'io.modelcontextprotocol/tasks';

  { MCP 예약 오류 코드. 스펙이 -32020~-32099 를 자기 몫으로 못박았고, -32000~-32019 는
    정책 이전에 구현들이 먼저 쓴 구간이라 새로 할당하지 않는다. }

  /// <summary>HTTP 헤더와 본문이 어긋남(<c>Mcp-Method</c>/<c>Mcp-Name</c>/버전 헤더).</summary>
  MCP_ERR_HEADER_MISMATCH = -32020;
  /// <summary>요청 처리에 필요한 클라이언트 능력이 선언되지 않음.</summary>
  MCP_ERR_MISSING_CLIENT_CAPABILITY = -32021;
  /// <summary>요청이 선언한 프로토콜 버전을 서버가 지원하지 않음.</summary>
  MCP_ERR_UNSUPPORTED_PROTOCOL_VERSION = -32022;

type
  /// <summary>요청 하나가 어느 세대의 MCP 인지.</summary>
  TSCMcpEra = (
    /// <summary><c>initialize</c> 핸드셰이크 기반(<see cref="MCP_PROTOCOL_LEGACY_LATEST"/> 이하).</summary>
    meLegacy,
    /// <summary>요청별 <c>_meta</c> 기반(<see cref="MCP_PROTOCOL_MODERN"/> 이상).</summary>
    meModern
  );

  /// <summary>캐시 가능한 결과를 공유 중간자(프록시 등)가 캐시해도 되는지.</summary>
  TSCMcpCacheScope = (
    /// <summary>이 클라이언트 전용 — 공유 캐시 금지.</summary>
    csPrivate,
    /// <summary>공유 캐시 허용.</summary>
    csPublic
  );

  /// <summary>캐시 범위를 MCP <c>cacheScope</c> 필드의 <c>public</c> 또는 <c>private</c> 문자열로 변환한다.</summary>
  TSCMcpCacheScopeHelper = record helper for TSCMcpCacheScope
    /// <summary>MCP <c>cacheScope</c> 필드에 실릴 문자열을 반환한다.</summary>
    function ToString: string;
  end;

  /// <summary>비동기 작업(Tasks 확장)의 상태.</summary>
  /// <remarks><c>tsCompleted</c>·<c>tsFailed</c>·<c>tsCancelled</c> 는 종료 상태이며 되돌아가지 않는다.</remarks>
  TSCMcpTaskStatus = (
    tsWorking,
    tsInputRequired,
    tsCompleted,
    tsFailed,
    tsCancelled
  );

  /// <summary>비동기 작업 상태를 MCP <c>status</c> 문자열로 변환하고 종료 상태인지 판별한다.</summary>
  TSCMcpTaskStatusHelper = record helper for TSCMcpTaskStatus
    /// <summary>MCP <c>status</c> 필드에 실릴 문자열.</summary>
    function ToString: string;
    /// <summary>더 이상 변하지 않는 상태인지.</summary>
    function IsTerminal: Boolean;
  end;

implementation

{$REGION 'TSCMcpCacheScopeHelper'}
function TSCMcpCacheScopeHelper.ToString: string;
begin
  case Self of
    csPublic:
      Result := 'public';
  else
    Result := 'private';
  end;
end;
{$ENDREGION}

{$REGION 'TSCMcpTaskStatusHelper'}
function TSCMcpTaskStatusHelper.ToString: string;
begin
  case Self of
    tsInputRequired:
      Result := 'input_required';
    tsCompleted:
      Result := 'completed';
    tsFailed:
      Result := 'failed';
    tsCancelled:
      Result := 'cancelled';
  else
    Result := 'working';
  end;
end;

function TSCMcpTaskStatusHelper.IsTerminal: Boolean;
begin
  Result := Self in [tsCompleted, tsFailed, tsCancelled];
end;
{$ENDREGION}

end.
