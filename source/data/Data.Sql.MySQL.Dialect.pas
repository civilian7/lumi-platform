/// <summary>
///   MySQL SQL 방언 구현.
/// </summary>
unit Data.Sql.MySQL.Dialect;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Data.Sql.Provider;
{$ENDREGION}

type
  /// <summary>
  ///   MySQL 방언. backtick 인용, LIMIT, AUTO_INCREMENT 등.
  /// </summary>
  TMySQLDialect = class(TInterfacedObject, ISQLDialect)
  public
    /// <summary>자동 증가 컬럼 선언에 붙이는 AUTO_INCREMENT 키워드를 반환한다.</summary>
    function AutoIncrementSQL: string;
    /// <summary>행 수 제한이 양수일 때만 SELECT 문 끝에 LIMIT 절을 붙인다.</summary>
    function BuildSelectLimit(const ASQL: string; ALimit: Integer): string;
    /// <summary>SELECT 문에 양수인 행 수 제한과 오프셋을 붙인다. 제한 없이 건너뛸 때는 MySQL의 최대 LIMIT 값을 사용한다.</summary>
    function BuildSelectPage(const ASQL: string; ALimit, AOffset: Integer): string;
    /// <summary>현재 날짜와 시각을 구하는 NOW() 표현식을 반환한다.</summary>
    function CurrentTimestampSQL: string;
    /// <summary>실행 계획을 조회할 SQL 문 앞에 붙이는 EXPLAIN 키워드를 반환한다.</summary>
    function ExplainPrefix: string;
    /// <summary>DDL 디자이너에서 컬럼 정의에 사용할 MySQL 타입 후보 목록을 반환한다.</summary>
    function GetColumnTypes: TArray<string>;
    /// <summary>SQL 방언 식별자로 mysql을 반환한다.</summary>
    function GetDialectName: string;
    /// <summary>시퀀스 생성 옵션을 제공하지 않아 nil을 반환한다.</summary>
    function GetSequenceOptions: TArray<TDDLOption>;
    /// <summary>테이블 생성 시 존재 여부 검사, 스토리지 엔진, 문자 집합, 정렬 규칙을 지정할 옵션을 반환한다.</summary>
    function GetTableOptions: TArray<TDDLOption>;
    /// <summary>트리거의 실행 시점, 대상 이벤트, 행 단위 실행을 지정할 옵션을 반환한다.</summary>
    function GetTriggerOptions: TArray<TDDLOption>;
    /// <summary>뷰 생성 시 기존 뷰를 대체할 OR REPLACE 옵션을 반환한다.</summary>
    function GetViewOptions: TArray<TDDLOption>;
    /// <summary>현재 연결에서 생성된 AUTO_INCREMENT 값을 조회하는 SELECT LAST_INSERT_ID() 문을 반환한다.</summary>
    function LastInsertIdSQL: string;
    /// <summary>MySQL INSERT 문에 붙일 생성 키 회수 절이 없어 빈 문자열을 반환한다.</summary>
    function BuildInsertReturning(const ATable, AKeyCol: string): string;
    /// <summary>매개변수 인덱스와 관계없이 위치 기반 바인딩에 쓰는 ?를 반환한다.</summary>
    function ParamPlaceholder(AIndex: Integer): string;
    /// <summary>이름 안의 백틱을 두 번 쓰고 이름 전체를 백틱으로 감싼다.</summary>
    function QuoteIdentifier(const AName: string): string;
    /// <summary>백슬래시와 작은따옴표를 백슬래시로 이스케이프한 뒤 값을 작은따옴표로 감싼다.</summary>
    /// <remarks>주의: NO_BACKSLASH_ESCAPES 모드에서는 백슬래시가 이스케이프 문자로 해석되지 않아 값이 달라질 수 있다.</remarks>
    function QuoteLiteral(const AValue: string): string;
  end;

implementation

{$REGION 'TMySQLDialect'}
function TMySQLDialect.QuoteIdentifier(const AName: string): string;
begin
  Result := '`' + AName.Replace('`', '``') + '`';
end;

function TMySQLDialect.QuoteLiteral(const AValue: string): string;
begin
  { MySQL 기본 모드(NO_BACKSLASH_ESCAPES 미설정)는 백슬래시가 이스케이프 문자다.
    백슬래시를 먼저 이스케이프한 뒤 작은따옴표를 이스케이프해야, 값이 '\' 로 끝나도
    닫는 따옴표가 무력화되지 않는다(순서 중요 — 따옴표 이스케이프 후 처리하면
    새로 생긴 \' 의 \ 가 다시 이스케이프되어 이중 처리된다). }
  Result := '''' + AValue.Replace('\', '\\').Replace('''', '\''') + '''';
end;

function TMySQLDialect.BuildSelectLimit(const ASQL: string; ALimit: Integer): string;
begin
  if ALimit > 0 then
    Result := ASQL + ' LIMIT ' + IntToStr(ALimit)
  else
    Result := ASQL;
end;

function TMySQLDialect.BuildSelectPage(const ASQL: string; ALimit, AOffset: Integer): string;
begin
  Result := ASQL;

  if ALimit > 0 then
  begin
    Result := Result + ' LIMIT ' + IntToStr(ALimit);
  end
  else
  begin
    // ALimit <= 0 은 무제한으로 취급. MySQL 은 OFFSET 단독 사용이 문법 오류이므로
    // 양수 OFFSET 이 있으면 반드시 LIMIT 가 선행해야 한다(2^64-1 = 무제한).
    if AOffset > 0 then
    begin
      Result := Result + ' LIMIT 18446744073709551615';
    end;
  end;

  if AOffset > 0 then
  begin
    Result := Result + ' OFFSET ' + IntToStr(AOffset);
  end;
end;

function TMySQLDialect.ParamPlaceholder(AIndex: Integer): string;
begin
  Result := '?';
end;

function TMySQLDialect.GetDialectName: string;
begin
  Result := 'mysql';
end;

function TMySQLDialect.AutoIncrementSQL: string;
begin
  Result := 'AUTO_INCREMENT';
end;

function TMySQLDialect.CurrentTimestampSQL: string;
begin
  Result := 'NOW()';
end;

function TMySQLDialect.ExplainPrefix: string;
begin
  Result := 'EXPLAIN';
end;

function TMySQLDialect.GetColumnTypes: TArray<string>;
begin
  Result := TArray<string>.Create(
    'INT', 'BIGINT', 'TINYINT', 'SMALLINT', 'DECIMAL(10,2)', 'FLOAT', 'DOUBLE',
    'VARCHAR(255)', 'CHAR(1)', 'TEXT', 'MEDIUMTEXT', 'LONGTEXT', 'BLOB',
    'DATE', 'DATETIME', 'TIMESTAMP', 'BOOLEAN', 'ENUM', 'JSON');
end;

function TMySQLDialect.GetSequenceOptions: TArray<TDDLOption>;
begin
  Result := nil;
end;

function TMySQLDialect.GetTableOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 4);

  L.Key := 'if_not_exists';
  L.Caption := 'IF NOT EXISTS';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[0] := L;

  L.Key := 'engine';
  L.Caption := 'ENGINE';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('InnoDB', 'MyISAM', 'MEMORY');
  L.DefaultValue := 'InnoDB';
  Result[1] := L;

  L.Key := 'charset';
  L.Caption := 'CHARACTER SET';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('utf8mb4', 'utf8', 'latin1');
  L.DefaultValue := 'utf8mb4';
  Result[2] := L;

  L.Key := 'collation';
  L.Caption := 'COLLATE';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('utf8mb4_general_ci', 'utf8mb4_unicode_ci');
  L.DefaultValue := 'utf8mb4_general_ci';
  Result[3] := L;
end;

function TMySQLDialect.GetTriggerOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 3);

  L.Key := 'timing';
  L.Caption := 'Timing';
  L.Kind := dokCombo;
  L.Items := TArray<string>.Create('BEFORE', 'AFTER');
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
  L.DefaultValue := '1';
  Result[2] := L;
end;

function TMySQLDialect.GetViewOptions: TArray<TDDLOption>;
var
  L: TDDLOption;
begin
  SetLength(Result, 1);

  L.Key := 'or_replace';
  L.Caption := 'OR REPLACE';
  L.Kind := dokCheckBox;
  L.Items := nil;
  L.DefaultValue := '0';
  Result[0] := L;
end;

function TMySQLDialect.LastInsertIdSQL: string;
begin
  { MySQL 세션(연결) 마지막 INSERT 의 AUTO_INCREMENT 값 }
  Result := 'SELECT LAST_INSERT_ID()';
end;

function TMySQLDialect.BuildInsertReturning(const ATable, AKeyCol: string): string;
begin
  // 대다수 방언은 INSERT 후 별도 SELECT(LastInsertIdSQL)로 회수하므로 RETURNING 미사용.
  Result := '';
end;

{$ENDREGION}

end.
