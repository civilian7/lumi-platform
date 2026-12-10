/// <summary>
///   Oracle SQL 방언 구현.
/// </summary>
unit Data.Sql.Oracle.Dialect;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Data.Sql.Provider;
{$ENDREGION}

type
  /// <summary>
  ///   Oracle 방언. 더블쿼트 인용, FETCH FIRST(11g 는 ROWNUM), GENERATED ALWAYS AS IDENTITY 등.
  /// </summary>
  TOracleDialect = class(TInterfacedObject, ISQLDialect)
  private
    FServerMajor: TFunc<Integer>;
    function  IsLegacy: Boolean;
  public
    /// <summary>서버 버전을 모르는 방언 — 12c 이상 문법(FETCH FIRST·OFFSET)을 낸다.</summary>
    constructor Create; overload;
    /// <summary>접속한 서버의 주 버전을 물어 문법을 고르는 방언.</summary>
    /// <param name="AServerMajor">서버 주 버전(11·12·19…)을 돌려주는 함수. 0 이면 모르는 것으로 보고 12c 이상 문법.
    ///   주의: 방언은 접속 전에 만들어지므로 값이 아니라 함수로 받는다 — 매번 그 시점의 연결을 본다.</param>
    constructor Create(const AServerMajor: TFunc<Integer>); overload;
    /// <summary>서버 버전에 관계없이 자동 번호 열 정의에 쓰는 GENERATED ALWAYS AS IDENTITY 절을 돌려준다.</summary>
    function AutoIncrementSQL: string;
    /// <summary>SELECT 결과를 12c 이상 문법의 FETCH FIRST 또는 구버전의 ROWNUM으로 제한한다. ALimit이 0 이하면 원문을 돌려준다.</summary>
    function BuildSelectLimit(const ASQL: string; ALimit: Integer): string;
    /// <summary>SELECT에 OFFSET·FETCH NEXT 또는 구버전의 ROWNUM을 적용한다. 0 이하인 건너뛸 행 수나 최대 행 수는 적용하지 않는다.</summary>
    /// <remarks>주의: 12c 미만 서버에서 AOffset이 양수면 결과에 RN__ 열이 추가된다.</remarks>
    function BuildSelectPage(const ASQL: string; ALimit, AOffset: Integer): string;
    /// <summary>데이터베이스 서버의 현재 시각과 시간대를 구하는 SYSTIMESTAMP 표현식을 돌려준다.</summary>
    function CurrentTimestampSQL: string;
    /// <summary>SQL의 실행 계획을 생성할 때 문장 앞에 붙이는 EXPLAIN PLAN FOR를 돌려준다.</summary>
    function ExplainPrefix: string;
    /// <summary>열 정의에 쓸 수 있는 NUMBER, VARCHAR2, TIMESTAMP 등 미리 정해진 Oracle 자료형 목록을 돌려준다.</summary>
    function GetColumnTypes: TArray<string>;
    /// <summary>방언 식별자 oracle을 소문자로 돌려준다.</summary>
    function GetDialectName: string;
    /// <summary>시퀀스의 값 순환(CYCLE)과 캐시 해제(NOCACHE) 체크박스를 기본 해제 상태로 돌려준다.</summary>
    function GetSequenceOptions: TArray<TDDLOption>;
    /// <summary>테이블 DDL의 추가 옵션 목록으로 nil을 돌려준다.</summary>
    function GetTableOptions: TArray<TDDLOption>;
    /// <summary>트리거의 실행 시점과 이벤트 선택 항목, FOR EACH ROW와 OR REPLACE 체크박스를 돌려준다.</summary>
    function GetTriggerOptions: TArray<TDDLOption>;
    /// <summary>뷰 DDL의 OR REPLACE와 FORCE 체크박스를 기본 해제 상태로 돌려준다.</summary>
    function GetViewOptions: TArray<TDDLOption>;
    /// <summary>세션에서 마지막 생성 키를 조회하는 공통 SQL이 없어 빈 문자열을 돌려준다.</summary>
    function LastInsertIdSQL: string;
    /// <summary>키 열 이름을 인용해 INSERT 결과를 :ret_key 출력 바인드로 받는 RETURNING 절을 만든다.</summary>
    /// <remarks>ATable은 사용하지 않는다.</remarks>
    function BuildInsertReturning(const ATable, AKeyCol: string): string;
    /// <summary>1부터 시작하는 위치 바인드 이름을 :1, :2 형식으로 만든다. AIndex가 0 이하면 :1을 돌려준다.</summary>
    function ParamPlaceholder(AIndex: Integer): string;
    /// <summary>식별자를 큰따옴표로 감싸고 내부 큰따옴표는 두 번 쓴다.</summary>
    function QuoteIdentifier(const AName: string): string;
    /// <summary>문자열 값을 작은따옴표로 감싸고 내부 작은따옴표는 두 번 쓴다.</summary>
    function QuoteLiteral(const AValue: string): string;
  end;

implementation

{$REGION 'TOracleDialect'}
constructor TOracleDialect.Create;
begin
  inherited Create;
end;

constructor TOracleDialect.Create(const AServerMajor: TFunc<Integer>);
begin
  inherited Create;
  FServerMajor := AServerMajor;
end;

function TOracleDialect.IsLegacy: Boolean;
begin
  // FETCH FIRST·OFFSET … ROWS 는 12c 부터다 — 11g 는 ORA-00933.
  var LMajor := 0;
  if Assigned(FServerMajor) then
  begin
    LMajor := FServerMajor();
  end;

  Result := (LMajor > 0) and (LMajor < 12);
end;

function TOracleDialect.QuoteIdentifier(const AName: string): string;
begin
  Result := '"' + AName.Replace('"', '""') + '"';
end;

function TOracleDialect.QuoteLiteral(const AValue: string): string;
begin
  { Oracle: 작은따옴표 인용, 내부 작은따옴표는 중복 이스케이프. 백슬래시는 특수문자 아님. }
  Result := '''' + AValue.Replace('''', '''''') + '''';
end;

function TOracleDialect.BuildSelectLimit(const ASQL: string; ALimit: Integer): string;
begin
  if ALimit <= 0 then
  begin
    Result := ASQL;
  end
  else
  if IsLegacy then
  begin
    Result := 'SELECT * FROM (' + ASQL + ') WHERE ROWNUM <= ' + IntToStr(ALimit);
  end
  else
  begin
    Result := ASQL + ' FETCH FIRST ' + IntToStr(ALimit) + ' ROWS ONLY';
  end;
end;

function TOracleDialect.BuildSelectPage(const ASQL: string; ALimit, AOffset: Integer): string;
begin
  { Oracle 12c+: OFFSET M ROWS FETCH NEXT N ROWS ONLY }
  Result := ASQL;
  if (ALimit <= 0) and (AOffset <= 0) then
  begin
    Exit;
  end;

  if IsLegacy then
  begin
    // 11g — ROWNUM 은 바깥에서 매겨야 건너뛸 수 있다. 주의: 결과에 RN__ 열이 하나 더 붙는다(열을 모르니 뺄 수 없다).
    if AOffset <= 0 then
    begin
      Exit(BuildSelectLimit(ASQL, ALimit));
    end;

    var LUpper := '';
    if ALimit > 0 then
    begin
      LUpper := ' WHERE ROWNUM <= ' + IntToStr(AOffset + ALimit);
    end;

    Exit('SELECT * FROM (SELECT Q__.*, ROWNUM RN__ FROM (' + ASQL + ') Q__' + LUpper + ') WHERE RN__ > ' +
      IntToStr(AOffset));
  end;

  if AOffset > 0 then
    Result := Result + ' OFFSET ' + IntToStr(AOffset) + ' ROWS';

  if ALimit > 0 then
    Result := Result + ' FETCH NEXT ' + IntToStr(ALimit) + ' ROWS ONLY';
end;

function TOracleDialect.ParamPlaceholder(AIndex: Integer): string;
begin
  // Oracle 바인드 변수는 :1, :2 ... 1-based — 0/음수 인덱스는 :1 로 하한 가드
  if AIndex <= 0 then
  begin
    Result := ':1';
  end
  else
  begin
    Result := ':' + IntToStr(AIndex);
  end;
end;

function TOracleDialect.GetDialectName: string;
begin
  Result := 'oracle';
end;

function TOracleDialect.AutoIncrementSQL: string;
begin
  Result := 'GENERATED ALWAYS AS IDENTITY';
end;

function TOracleDialect.CurrentTimestampSQL: string;
begin
  Result := 'SYSTIMESTAMP';
end;

function TOracleDialect.ExplainPrefix: string;
begin
  Result := 'EXPLAIN PLAN FOR';
end;

function TOracleDialect.GetColumnTypes: TArray<string>;
begin
  Result := TArray<string>.Create(
    'NUMBER', 'NUMBER(10)', 'NUMBER(10,2)',
    'VARCHAR2(255)', 'CHAR(1)', 'NVARCHAR2(255)', 'CLOB', 'NCLOB', 'BLOB',
    'DATE', 'TIMESTAMP', 'RAW(2000)', 'XMLTYPE');
end;

function TOracleDialect.GetSequenceOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 2);

  L.Key := 'cycle';
  L.Caption := 'CYCLE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[0] := L;

  L.Key := 'nocache';
  L.Caption := 'NOCACHE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[1] := L;
end;

function TOracleDialect.GetTableOptions: TArray<TDDLOption>;
begin
  Result := nil;
end;

function TOracleDialect.GetTriggerOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 4);

  L.Key := 'timing';
  L.Caption := 'Timing';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('BEFORE', 'AFTER', 'INSTEAD OF');
  L.DefaultValue := 'BEFORE';
  Result[0] := L;

  L.Key := 'event';
  L.Caption := 'Event';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('INSERT', 'UPDATE', 'DELETE');
  L.DefaultValue := 'INSERT';
  Result[1] := L;

  L.Key := 'for_each_row';
  L.Caption := 'FOR EACH ROW';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[2] := L;

  L.Key := 'or_replace';
  L.Caption := 'OR REPLACE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[3] := L;
end;

function TOracleDialect.GetViewOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 2);

  L.Key := 'or_replace';
  L.Caption := 'OR REPLACE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[0] := L;

  L.Key := 'force';
  L.Caption := 'FORCE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[1] := L;
end;

function TOracleDialect.LastInsertIdSQL: string;
begin
  { Oracle 은 세션 범용 "마지막 생성키" 조회(LAST_INSERT_ID 상당)가 없다 — 시퀀스/트리거 조합에
    따라 CURRVAL 대상 시퀀스가 달라 세션 전역으로 특정 불가하다. 정식 지원은 INSERT 문 자체의
    RETURNING 절로 생성키를 즉시 받는 방식이 필요하다. 이는 (1)SCOracle.dll(OCI) 계층에 OUT
    바인드 export 신설, (2)TParamValue 방향(In/Out) 개념, (3)IDatabaseConnection OUT 값
    회수 경로, (4)Oracle 실행부 OUT 디스패치까지 4계층 대공사라 별도 프로젝트로 분리했다.
    현재는 빈 문자열=생성키 회수 스킵(INSERT 자체는 정상, 무회귀 안전 동작). }
  Result := '';
end;

function TOracleDialect.BuildInsertReturning(const ATable, AKeyCol: string): string;
begin
  // Oracle 은 세션 전역 last-insert-id 가 없어 INSERT 문에 RETURNING 절로 생성키를 즉시 받는다.
  //   OUT 바인드 파라미터 이름은 ':ret_key' 로 고정(TQuery 가 동일 이름으로 pdOut 파라미터 추가).
  Result := ' RETURNING ' + QuoteIdentifier(AKeyCol) + ' INTO :ret_key';
end;

{$ENDREGION}

end.
