/// <summary>
///   IDatabaseConnection 구현체 5종(SQLite/MySQL/PostgreSQL/ODBC/Oracle)
///   공통 베이스.
///   엔진 prefix(SCSQL_/SCMY_/SCPG_/...) 와 무관하게 텍스트가 동일했던
///   자명한 메서드들(GetConnected/Execute/Interrupt/Close/Commit/Rollback/
///   3개 savepoint/BeginTransaction)을 끌어올린 것.
///   엔진 차이는 작은 protected 훅으로 흡수한다:
///   - DoDatabaseConnected / DoDatabaseExecute / DoDatabaseClose /
///     DoDatabaseInterrupt : 타입이 다른 FDatabase 에 접근하는 얇은 위임.
///   - CloseCursor : 페이징 커서 finalize — 엔진별 stmt 타입이라 abstract.
///   - BeginTransactionSQL : BeginTransaction 이 실행할 SQL ('BEGIN' /
///     'START TRANSACTION' / 'BEGIN TRANSACTION' / 'SET TRANSACTION READ WRITE').
///   주의(엔진 고유 — 베이스로 올리지 않음):
///   - ODBC 의 Commit/Rollback 은 SCODBC_Commit/SCODBC_Rollback 직접 호출 +
///     예외 발생 형태라 Data.Sql.Odbc.Connection 에서 override 한다.
///   - Oracle 의 ReleaseSavepoint 는 no-op. BeginTransaction/Commit/Rollback 은
///     native SCORA_Begin/Commit/Rollback 직접 호출 형태라 베이스 기본 구현을
///     쓰지 않고 Data.Sql.Oracle.Connection 에서 전면 override 한다.
///   - FetchRows/Query/QueryResult/QueryResultPaged/FetchMore 는 hot path 이며
///     최근 버그 수정이 적용된 코드라 엔진별로 그대로 둔다.
/// </summary>
unit Data.Sql.Connection.Base;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Data.Sql.Provider,
  Data.Sql.QueryResult,
  Data.Sql.Connection.Pool;
{$ENDREGION}

resourcestring
  SDialectOutParamsNotSupported = '이 방언은 OUT 파라미터(RETURNING/PL-SQL OUT)를 지원하지 않습니다';

type
  /// <summary>
  ///   IDatabaseConnection 구현체 공통 베이스.
  ///   IDatabaseConnection 자체는 파생 클래스가 선언한다 — 베이스의 public
  ///   메서드가 인터페이스 메서드를 그대로 충족하므로 매핑은 문제없다.
  ///   추가로 IDbPoolable 옵션 인터페이스를 구현(풀 환원 시 자동 호출).
  /// </summary>
  TBaseConnection = class(TInterfacedObject, IDbPoolable)
  protected
    /// <summary>
    ///   BeginTransaction 호출 시 +1, Commit/Rollback 시 -1.
    ///   풀 반납 시 dangling tx 감지(InTransaction)에 사용.
    /// </summary>
    FTxDepth: Integer;
    /// <summary>
    ///   FDatabase 가 nil 이 아니고 연결되어 있으면 True.
    ///   파생 클래스가 타입이 있는 FDatabase 로 구현.
    /// </summary>
    function DoDatabaseConnected: Boolean; virtual; abstract;
    /// <summary>
    ///   FDatabase.Execute(ASQL) 위임. 파생 클래스가 구현.
    /// </summary>
    procedure DoDatabaseExecute(const ASQL: string); virtual; abstract;
    /// <summary>
    ///   FDatabase 가 nil 이 아니면 FDatabase.Close 위임. 파생 클래스가 구현.
    /// </summary>
    procedure DoDatabaseClose; virtual; abstract;
    /// <summary>
    ///   FDatabase 가 연결되어 있으면 FDatabase.Interrupt 위임.
    ///   파생 클래스가 구현.
    /// </summary>
    procedure DoDatabaseInterrupt; virtual; abstract;
    /// <summary>
    ///   열려 있는 페이징 커서를 finalize 합니다.
    ///   엔진별 stmt 타입이라 파생 클래스가 구현.
    /// </summary>
    procedure CloseCursor; virtual; abstract;
    /// <summary>
    ///   BeginTransaction 이 실행할 SQL 문.
    ///   기본은 표준 SQL 'BEGIN' — 엔진이 다르면 override.
    /// </summary>
    function BeginTransactionSQL: string; virtual;
    /// <summary>
    ///   Ping SQL. 'SELECT 1' — Oracle 은 'SELECT 1 FROM DUAL'.
    /// </summary>
    function PingSQL: string; virtual;
    /// <summary>
    ///   풀에서 in-use 중인지(반납 시 트랜잭션 정리 판단용).
    ///   베이스는 추적 안 함 — 엔진별 필요 시 override.
    /// </summary>
    function InTransaction: Boolean; virtual;
  public
    /// <summary>
    ///   연결 여부.
    /// </summary>
    function GetConnected: Boolean;

    /// <summary>
    ///   SQL 실행 (SELECT 없는 DML/DDL).
    /// </summary>
    /// <param name="ASQL">
    ///   SQL 문
    /// </param>
    procedure Execute(const ASQL: string);
    /// <summary>
    ///   파라미터 바인딩 쿼리 실행. 호출자가 Free.
    ///   IDatabaseConnection 의 동명 메서드를 만족시키되, ExecuteBound 가 <b>인터페이스
    ///   캐스트 없이</b> 가상 디스패치로 이 메서드에 닿을 수 있도록 베이스에 abstract 로
    ///   선언한다(파생은 override). 실제 구현은 파생 방언 클래스.
    /// </summary>
    function QueryResult(const ASQL: string; const AParams: TArray<TParamValue>): TQueryResult; overload; virtual; abstract;
    /// <summary>
    ///   SQL 을 파라미터와 함께 실행하고, Direction=pdOut/pdInOut 파라미터를 실행 후
    ///   값으로 채워 반환한다. 기본 구현은 OUT 파라미터를 지원하지 않는 방언용 —
    ///   pdOut/pdInOut 원소가 있으면 ENotSupported 를 던지고, 없으면 QueryResult 로
    ///   위임한다(IN 전용 실행과 동일). OUT 파라미터를 지원하는 방언(Oracle)은 override.
    /// </summary>
    /// <param name="ASQL">실행할 SQL(RETURNING 절 포함 가능)</param>
    /// <param name="AParams">IN/OUT 파라미터. pdOut/pdInOut 원소는 실행 후 값으로 갱신된다.</param>
    /// <returns>영향받은 행 수</returns>
    /// <exception cref="ENotSupported">이 방언이 OUT 파라미터를 지원하지 않는 경우 발생</exception>
    function ExecuteBound(const ASQL: string; var AParams: TArray<TParamValue>): Int64; virtual;
    /// <summary>
    ///   실행 중인 쿼리를 중단합니다 (thread-safe).
    /// </summary>
    procedure Interrupt;
    /// <summary>
    ///   연결을 닫습니다.
    /// </summary>
    procedure Close;

    /// <summary>
    ///   트랜잭션을 시작합니다.
    /// </summary>
    procedure BeginTransaction; virtual;
    /// <summary>
    ///   트랜잭션을 커밋합니다.
    /// </summary>
    procedure Commit; virtual;
    /// <summary>
    ///   트랜잭션을 롤백합니다.
    /// </summary>
    procedure Rollback; virtual;

    /// <summary>
    ///   SAVEPOINT 를 생성합니다.
    /// </summary>
    /// <param name="AName">
    ///   savepoint 이름
    /// </param>
    procedure BeginSavepoint(const AName: string); virtual;
    /// <summary>
    ///   SAVEPOINT 를 해제합니다.
    /// </summary>
    /// <param name="AName">
    ///   savepoint 이름
    /// </param>
    procedure ReleaseSavepoint(const AName: string); virtual;
    /// <summary>
    ///   SAVEPOINT 로 롤백합니다.
    /// </summary>
    /// <param name="AName">
    ///   savepoint 이름
    /// </param>
    procedure RollbackToSavepoint(const AName: string); virtual;

    { IDbPoolable — 풀 환원 hook }
    /// <summary>
    ///   풀에 환원 직전 호출. 임시 상태 정리(open cursor, 미커밋 tx).
    ///   베이스: CloseCursor + (InTransaction 이면 Rollback). 엔진별 보강 가능.
    /// </summary>
    procedure ResetForReuse; virtual;
    /// <summary>
    ///   가벼운 헬스체크. 기본은 DoDatabaseExecute(PingSQL) — 실패 시 False.
    ///   SELECT 문 실행이 거부되는 엔진은 override.
    /// </summary>
    function Ping: Boolean; virtual;
  end;

implementation

{$REGION 'uses'}
uses
  Data.DB,
  Data.Sql.Connection.Common,
  System.Lang;
{$ENDREGION}

{ TBaseConnection }

{$REGION 'TBaseConnection'}
function TBaseConnection.BeginTransactionSQL: string;
begin
  { 표준 SQL 기본값 — PostgreSQL 가 그대로 사용. }
  Result := 'BEGIN';
end;

function TBaseConnection.GetConnected: Boolean;
begin
  Result := DoDatabaseConnected;
end;

procedure TBaseConnection.Execute(const ASQL: string);
begin
  CloseCursor;
  DoDatabaseExecute(ASQL);
  { FDatabase.Execute 가 DDL 을 자체 검사·무효화하므로 여기서는 추가 처리 불필요. }
end;

function TBaseConnection.ExecuteBound(const ASQL: string; var AParams: TArray<TParamValue>): Int64;
begin
  { 기본 구현: OUT 파라미터를 지원하지 않는 방언. pdOut/pdInOut 이 있으면 명시적 예외. }
  for var I := 0 to High(AParams) do
  begin
    if AParams[I].Direction <> pdIn then
    begin
      raise ENotSupported.Create(SRes(@SDialectOutParamsNotSupported));
    end;
  end;

  { 주의: (Self as IDatabaseConnection) 로 캐스팅하지 않는다 — TBaseConnection 은
    TInterfacedObject 파생이라 refcount 가 0에서 시작한다. 이 접속을 객체 참조(Free 로
    수명 관리)로 소유하는 호출자에게 임시 인터페이스를 만들면 _AddRef(0→1) 후 문장 끝에서
    _Release(1→0) 되어 TInterfacedObject._Release 가 Destroy 를 불러 버린다 —
    ExecuteBound 다음 호출이 "database not connected", 이후 Free 가 EInvalidPointer.
    QueryResult 를 베이스에 virtual abstract 로 선언해 두었으므로 가상 디스패치로
    인터페이스를 거치지 않고 파생 구현에 닿는다. }
  var LResult := QueryResult(ASQL, AParams);
  try
    // 주의: QueryResult 는 실패를 예외가 아니라 Success·ErrorMessage 로 알린다 — ExecuteBound 는 예외로 알리는 계약이라
    //   여기서 바꿔 던진다. 그러지 않으면 제약 위반 INSERT 가 0 을 돌려 성공으로 보였다.
    if not LResult.Success then
    begin
      raise EDatabaseError.Create(LResult.ErrorMessage);
    end;

    Result := LResult.Changes;
  finally
    LResult.Free;
  end;
end;

procedure TBaseConnection.Interrupt;
begin
  DoDatabaseInterrupt;
end;

procedure TBaseConnection.Close;
begin
  CloseCursor;
  DoDatabaseClose;
end;

procedure TBaseConnection.BeginTransaction;
begin
  DoDatabaseExecute(BeginTransactionSQL);
  Inc(FTxDepth);
end;

procedure TBaseConnection.Commit;
begin
  DoDatabaseExecute('COMMIT');
  if FTxDepth > 0 then
  begin
    Dec(FTxDepth);
  end;

end;

procedure TBaseConnection.Rollback;
begin
  DoDatabaseExecute('ROLLBACK');
  if FTxDepth > 0 then
    Dec(FTxDepth);
end;

procedure TBaseConnection.BeginSavepoint(const AName: string);
begin
  DoDatabaseExecute('SAVEPOINT ' + TConnectionCommon.QuoteSavepointName(AName));
end;

procedure TBaseConnection.ReleaseSavepoint(const AName: string);
begin
  DoDatabaseExecute('RELEASE SAVEPOINT ' + TConnectionCommon.QuoteSavepointName(AName));
end;

procedure TBaseConnection.RollbackToSavepoint(const AName: string);
begin
  DoDatabaseExecute('ROLLBACK TO SAVEPOINT ' + TConnectionCommon.QuoteSavepointName(AName));
end;

function TBaseConnection.PingSQL: string;
begin
  Result := 'SELECT 1';
end;

function TBaseConnection.InTransaction: Boolean;
begin
  { FTxDepth 카운터 기반 — BeginTransaction/Commit/Rollback 이 동기화.
    ODBC 처럼 SQL 우회 경로를 쓰는 엔진은 override 에서 inherited; 호출 필수.
    엔진 네이티브 API(PG PQtransactionStatus 등)로 더 정확히 추적하려면 override 가능. }
  Result := FTxDepth > 0;
end;

procedure TBaseConnection.ResetForReuse;
const
  CMaxRollbackTries = 4;
var
  I: Integer;
begin
  try
    CloseCursor;
  except
    { 커서 finalize 실패는 무시 — 연결은 다음 사용 시 다시 시도 }
  end;

  { 중첩 tx 가 있을 수 있으므로 depth 가 0 또는 rollback 실패 시까지 반복.
    상한 가드로 무한 루프 회피(엔진별 rollback 동작 차이). }
  I := 0;
  while InTransaction and (I < CMaxRollbackTries) do
  begin
    try
      Rollback;
    except
      Break;
    end;
    Inc(I);
  end;

  { 안전 reset — 추적이 어긋났을 가능성에 대비 }
  FTxDepth := 0;
end;

function TBaseConnection.Ping: Boolean;
begin
  if not DoDatabaseConnected then
    Exit(False);

  try
    DoDatabaseExecute(PingSQL);
    Result := True;
  except
    Result := False;
  end;
end;

{$ENDREGION}

end.
