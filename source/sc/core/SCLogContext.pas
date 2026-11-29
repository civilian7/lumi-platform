unit SCLogContext;

/// <summary>이 스레드가 지금 처리 중인 요청의 상관관계 값.</summary>
/// <remarks>
///   <para>주의: <b><c>threadvar</c> 로 두는 근거는 실측이다</b>(설계 §4.6): 미들웨어에서
///   심고 핸들러에서 읽어 비교한 결과 <b>10/10 일치</b>했고, 그 사이 서로 다른 워커
///   스레드가 실제로 쓰였다 — 단일 스레드라서 우연히 맞은 것이 아니다.</para>
///
///   <para>주의: <b>이것이 증명하는 것은 <u>동기 핸들러 경로</u>뿐이다.</b> SSE 처럼 응답이
///   나중에 이어지는 경로는 그때 다른 스레드에 있으므로 threadvar 로 따라가지 못한다 —
///   그런 경로는 값을 <b>명시적으로 넘겨야</b> 한다.</para>
///
///   <para>주의: <b>이 유닛은 HTTP 를 모른다.</b> 값을 심는 것은 상위 계층의 미들웨어이고
///   읽는 것은 로그 싱크(<c>SCLogSink</c>)다. 가운데에 이 유닛을 두어 <b>코어가 HTTP 를
///   모른 채로</b> 값을 읽게 한다.</para>
///
///   <para>주의: <b>요청이 끝나면 반드시 <see cref="Clear"/> 를 부른다.</b> IOCP 워커는
///   재사용되므로 안 지우면 다음 요청 줄에 <b>이전 요청의 id</b> 가 붙는다 —
///   「대개 맞는」 상관관계는 없는 것보다 나쁘다.</para>
/// </remarks>

interface

type
  /// <summary>요청 상관관계 컨텍스트. 인스턴스를 만들지 않는다.</summary>
  TSCLogContext = class
  public
    /// <summary>이 스레드의 trace·span 을 심는다.</summary>
    /// <param name="ATraceId">W3C trace-id(32 hex). 빈 문자열이면 지운 것과 같다.</param>
    /// <param name="ASpanId">W3C span-id(16 hex).</param>
    class procedure SetRequest(const ATraceId, ASpanId: string); static;

    /// <summary>이 스레드가 처리 중인 라우트 <b>패턴</b>을 심는다.</summary>
    /// <param name="ARoute">예: <c>/svc.sample/items/:id</c>.</param>
    /// <remarks>
    ///   주의: <b>실제 경로가 아니라 패턴이어야 한다.</b> <c>/items/12345</c> 를 넣으면
    ///   카디널리티가 폭발해 «이 라우트의 p95» 같은 집계가 통째로 무의미해진다.
    /// </remarks>
    class procedure SetRoute(const ARoute: string); static;

    /// <summary>전부 지운다. <b>요청이 끝나면 반드시 부른다.</b></summary>
    class procedure Clear; static;

    /// <summary>이 스레드의 trace-id. 없으면 빈 문자열.</summary>
    class function TraceId: string; static;
    /// <summary>이 스레드의 span-id. 없으면 빈 문자열.</summary>
    class function SpanId: string; static;
    /// <summary>이 스레드가 처리 중인 라우트 패턴. 없으면 빈 문자열.</summary>
    class function Route: string; static;
  end;

implementation

threadvar
  GTraceId: string;
  GSpanId: string;
  GRoute: string;

{$REGION 'TSCLogContext'}

class procedure TSCLogContext.SetRequest(const ATraceId, ASpanId: string);
begin
  GTraceId := ATraceId;
  GSpanId := ASpanId;
end;

class procedure TSCLogContext.SetRoute(const ARoute: string);
begin
  GRoute := ARoute;
end;

class procedure TSCLogContext.Clear;
begin
  GTraceId := '';
  GSpanId := '';
  GRoute := '';
end;

class function TSCLogContext.TraceId: string;
begin
  Result := GTraceId;
end;

class function TSCLogContext.SpanId: string;
begin
  Result := GSpanId;
end;

class function TSCLogContext.Route: string;
begin
  Result := GRoute;
end;

{$ENDREGION}

end.
