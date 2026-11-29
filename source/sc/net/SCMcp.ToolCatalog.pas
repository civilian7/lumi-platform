/// <summary>MCP 도구 정적 카탈로그(라우터) — 도구를 정의하는 유닛이 initialization 에서
/// 자기 도구를 Add 로 자가등록하고, 서버 호스트가 All 을 열거해 TSCMcpServer 에 배선한다.</summary>
/// <remarks>
///   REST 프레임워크의 라우터 self-registration 패턴(cf. SCBroker.Registry)을 차용한 것으로,
///   TSCMcpServer 위에 MCP 서버를 조립할 때 "호스트가 도구를 이름으로 나열" 하는 대신 각 도구
///   유닛이 자가등록하고 호스트는 카탈로그만 열거하게 한다. 서버 바인딩·게이트·감사 래핑 등
///   호스트 정책은 호스트가 열거 시 적용하고, 카탈로그는 순수 메타데이터 + 핸들러만 보관한다.
///
///   <b>수명/스레드</b>: 앱 수명 싱글톤(class var). 등록은 유닛 initialization(로드 시, 단일
///   스레드)에서만, 열거는 서버 생성 시(보통 메인 스레드)만 하는 전제. 핸들러는 서버 인스턴스를
///   캡처하지 않는 순수 클로저로 두면 서버 재생성과 무관하게 재사용해도 안전하다(stale 없음).
///
///   <b>링크 주의</b>: 도구 유닛의 initialization 이 돌려면 그 유닛이 링크돼야 한다 — 서버 호스트
///   (또는 전용 매니페스트 유닛)의 uses 절이 유일한 링크 보장이다. uses 에서 도구 유닛을 빼면
///   컴파일 에러 없이 그 도구들이 조용히 사라진다(cf. 스마트 링커의 미참조 유닛 제거).
/// </remarks>
unit SCMcp.ToolCatalog;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  SCJson,
  SCMcp.ToolRegistry;
{$ENDREGION}

resourcestring
  SToolCatalogAddNameEmpty = 'SCMcpToolCatalog.Add: 이름이 비어 있음';
  SToolCatalogAddDuplicateName = 'SCMcpToolCatalog.Add: 중복 도구 이름 "%s"';

type
  /// <summary>카탈로그 도구 1건 — 이름/설명/입력스키마/핸들러 + 시스템(게이트 대상) 여부.</summary>
  TSCMcpCatalogEntry = record
    Name: string;
    Description: string;
    SchemaJson: string;
    Handler: TSCMcpToolHandler;
    IsSystem: Boolean;   // True 면 호스트의 권한 게이트 대상(예: allow_system_tools). 판정은 호스트.
    /// <summary>메인 스레드로 넘기지 않고 요청을 받은 워커 스레드에서 부른다(<c>TSCMcpServer.SetToolRunsOnWorkerThread</c>).</summary>
    OnWorkerThread: Boolean;
  end;

  /// <summary>MCP 도구 정적 카탈로그. 도구 유닛이 initialization 에서 Add, 호스트가 All 열거.</summary>
  TSCMcpToolCatalog = class
  strict private
    class var FEntries: TList<TSCMcpCatalogEntry>;
    class var FNames: TDictionary<string, Boolean>;
    class constructor Create;
    class destructor Destroy;
  public
    /// <summary>도구를 카탈로그에 등록한다(도구 유닛 initialization 에서 호출).</summary>
    /// <param name="AName">도구 이름(MCP tools/call name). 중복이면 예외.</param>
    /// <param name="ADesc">도구 설명(tools/list description).</param>
    /// <param name="ASchemaJson">inputSchema 객체 JSON.</param>
    /// <param name="AHandler">실행 핸들러(순수 — 서버 미캡처 권장).</param>
    /// <param name="AIsSystem">호스트 권한 게이트 대상이면 True(판정/의미는 호스트가 정의).</param>
    /// <param name="AOnWorkerThread">True 면 워커 스레드에서 부른다 — 결과를 콜백으로 기다리는 도구용.
    ///   그 핸들러의 약속은 <c>TSCMcpToolRegistry.SetRunsOnWorkerThread</c> 참조.</param>
    /// <exception cref="Exception">이름이 비었거나 중복이면 발생(등록 실수 조기검출).</exception>
    class procedure Add(const AName, ADesc, ASchemaJson: string;
      const AHandler: TSCMcpToolHandler; AIsSystem: Boolean = False; AOnWorkerThread: Boolean = False); static;
    /// <summary>등록된 모든 도구를 등록 순서대로 반환한다.</summary>
    class function All: TArray<TSCMcpCatalogEntry>; static;
    /// <summary>등록된 도구 수.</summary>
    class function Count: Integer; static;
  end;

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

class constructor TSCMcpToolCatalog.Create;
begin
  FEntries := TList<TSCMcpCatalogEntry>.Create;
  FNames := TDictionary<string, Boolean>.Create;
end;

class destructor TSCMcpToolCatalog.Destroy;
begin
  FNames.Free;
  FEntries.Free;
end;

class procedure TSCMcpToolCatalog.Add(const AName, ADesc, ASchemaJson: string;
  const AHandler: TSCMcpToolHandler; AIsSystem: Boolean; AOnWorkerThread: Boolean);
var
  LEntry: TSCMcpCatalogEntry;
begin
  if AName = '' then
    raise Exception.Create(SRes(@SToolCatalogAddNameEmpty));
  if FNames.ContainsKey(AName) then
    raise Exception.Create(SRes(@SToolCatalogAddDuplicateName, [AName]));

  LEntry.Name := AName;
  LEntry.Description := ADesc;
  LEntry.SchemaJson := ASchemaJson;
  LEntry.Handler := AHandler;
  LEntry.IsSystem := AIsSystem;
  LEntry.OnWorkerThread := AOnWorkerThread;
  FEntries.Add(LEntry);
  FNames.Add(AName, True);
end;

class function TSCMcpToolCatalog.All: TArray<TSCMcpCatalogEntry>;
begin
  Result := FEntries.ToArray;
end;

class function TSCMcpToolCatalog.Count: Integer;
begin
  Result := FEntries.Count;
end;

end.
