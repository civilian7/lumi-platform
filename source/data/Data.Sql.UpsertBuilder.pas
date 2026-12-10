/// <summary>
///   SQL Upsert 빌더 — 5개 Provider 의 GenerateUpsert 공통 로직 추출.
///   PK/non-PK 분류 + 컬럼 리스트 헬퍼 + 방언별 Upsert 5종 빌더.
/// </summary>
unit Data.Sql.UpsertBuilder;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Data.Sql.Provider,
  System.Utils;
{$ENDREGION}

type
  /// <summary>삽입에 쓰는 전체 컬럼명과 PK·비PK 컬럼명을 각각 입력 순서대로 담는다.</summary>
  TUpsertCols = record
    All: TArray<string>;
    PKs: TArray<string>;
    NonPKs: TArray<string>;
  end;

  /// <summary>
  ///   Upsert 빌더 — 방언 비종속 도우미 + 방언별 5종 빌더.
  /// </summary>
  TSQLUpsertBuilder = class
  strict private
    /// <summary>
    ///   컬럼 인덱스(0-based) → 안전한 위치 기반 바인드명(:p1, :p2, ...).
    ///   컬럼명에 공백/구두점/한글 등이 있어도 항상 유효한 파라미터명을 보장한다.
    /// </summary>
    class function BindName(const AIndex: Integer): string; static;
  public
    /// <summary>
    ///   컬럼 정보 → PK/non-PK 분류.
    /// </summary>
    class function SplitColumns(const ACols: TArray<TNavColumnInfo>): TUpsertCols; static;

    /// <summary>
    ///   식별자 리스트를 콤마로 결합. ATableAlias 가 비어있지 않으면 'alias.col' 형태로.
    /// </summary>
    class function JoinIdents(ADialect: ISQLDialect; const ACols: TArray<string>; const ASep: string = ', '; const APrefix: string = ''): string; static;

    /// <summary>
    ///   INSERT INTO table (cols) VALUES (:p1, :p2, ...) 공통 prefix.
    /// </summary>
    class function BuildInsertValues(ADialect: ISQLDialect; const ATable: string; const AAllCols: TArray<string>): string; static;

    { ── 방언별 풀 Upsert 빌드 ── }

    /// <summary>
    ///   MySQL: INSERT ... ON DUPLICATE KEY UPDATE col = VALUES(col).
    /// </summary>
    class function BuildMySQL(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string; static;

    /// <summary>
    ///   SQLite/PG 공통: INSERT ... ON CONFLICT (pk) DO UPDATE SET col = excluded.col.
    ///   AExcludedKeyword 는 'excluded' (SQLite 소문자) / 'EXCLUDED' (PG 대문자).
    /// </summary>
    class function BuildOnConflict(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols; const AExcludedKeyword: string): string; static;

    /// <summary>
    ///   MSSQL: MERGE target USING (VALUES (:cols)) AS source(cols) ON ... .
    /// </summary>
    class function BuildMSSQLMerge(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string; static;

    /// <summary>
    ///   Oracle: MERGE INTO t USING (SELECT :col AS col FROM DUAL) s ON ... .
    /// </summary>
    class function BuildOracleMerge(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string; static;
  end;

implementation

{$REGION 'TSQLUpsertBuilder'}

class function TSQLUpsertBuilder.BindName(const AIndex: Integer): string;
begin
  // 위치 기반 바인드명: 컬럼명을 그대로 쓰면 공백/특수문자에서 무효 파라미터가 되므로
  // 항상 유효한 :p1, :p2 ... 토큰을 사용한다.
  Result := ':p' + IntToStr(AIndex + 1);
end;

class function TSQLUpsertBuilder.SplitColumns(const ACols: TArray<TNavColumnInfo>): TUpsertCols;
begin
  Result.All := nil;
  Result.PKs := nil;
  Result.NonPKs := nil;
  for var I := 0 to High(ACols) do
  begin
    Result.All := Result.All + [ACols[I].Name];
    if ACols[I].PK > 0 then
      Result.PKs := Result.PKs + [ACols[I].Name]
    else
      Result.NonPKs := Result.NonPKs + [ACols[I].Name];
  end;
end;

class function TSQLUpsertBuilder.JoinIdents(ADialect: ISQLDialect; const ACols: TArray<string>; const ASep, APrefix: string): string;
begin
  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      for var I := 0 to High(ACols) do
      begin
        if I > 0 then
          LSB.Append(ASep);
        if APrefix <> '' then
          LSB.Append(APrefix);
        LSB.Append(ADialect.QuoteIdentifier(ACols[I]));
      end;
    end
  );
end;

class function TSQLUpsertBuilder.BuildInsertValues(ADialect: ISQLDialect; const ATable: string; const AAllCols: TArray<string>): string;
begin
  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      LSB.Append(FmtKeyword('insert into'));
      LSB.Append(' ');
      LSB.Append(ADialect.QuoteIdentifier(ATable));
      LSB.AppendLine(' (');
      for var I := 0 to High(AAllCols) do
      begin
        if I = 0 then
          LSB.Append('  ' + ADialect.QuoteIdentifier(AAllCols[I]))
        else
          LSB.Append('  , ' + ADialect.QuoteIdentifier(AAllCols[I]));
        LSB.AppendLine;
      end;

      LSB.AppendLine(')');
      LSB.AppendLine(FmtKeyword('values') + ' (');
      for var I := 0 to High(AAllCols) do
      begin
        if I = 0 then
          LSB.Append('  ' + BindName(I))
        else
          LSB.Append('  , ' + BindName(I));
        LSB.AppendLine;
      end;
      LSB.AppendLine(')');
    end
  );
end;

class function TSQLUpsertBuilder.BuildMySQL(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string;
begin
  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      LSB.Append(BuildInsertValues(ADialect, ATable, ACols.All));
      if Length(ACols.NonPKs) > 0 then
      begin
        LSB.AppendLine(FmtKeyword('on duplicate key update'));
        for var I := 0 to High(ACols.NonPKs) do
        begin
          var LQ := ADialect.QuoteIdentifier(ACols.NonPKs[I]);
          if I = 0 then
            LSB.Append('  ' + LQ + ' = ' + FmtKeyword('values') + '(' + LQ + ')')
          else
            LSB.Append('  , ' + LQ + ' = ' + FmtKeyword('values') + '(' + LQ + ')');
          LSB.AppendLine;
        end;
      end
      else
      if Length(ACols.PKs) > 0 then
      begin
        // 갱신 대상(non-PK)이 없는 테이블: no-op 갱신으로 중복키 시 멱등성 보장.
        var LQ := ADialect.QuoteIdentifier(ACols.PKs[0]);
        LSB.AppendLine(FmtKeyword('on duplicate key update'));
        LSB.AppendLine('  ' + LQ + ' = ' + LQ);
      end;

      LSB.Append(';');
    end
  );
end;

class function TSQLUpsertBuilder.BuildOnConflict(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols; const AExcludedKeyword: string): string;
begin
  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      LSB.Append(BuildInsertValues(ADialect, ATable, ACols.All));
      if (Length(ACols.PKs) > 0) and (Length(ACols.NonPKs) > 0) then
      begin
        LSB.Append(FmtKeyword('on conflict') + ' (');
        LSB.Append(JoinIdents(ADialect, ACols.PKs));
        LSB.AppendLine(') ' + FmtKeyword('do update set'));
        for var I := 0 to High(ACols.NonPKs) do
        begin
          var LQ := ADialect.QuoteIdentifier(ACols.NonPKs[I]);
          if I = 0 then
            LSB.Append('  ' + LQ + ' = ' + AExcludedKeyword + '.' + LQ)
          else
            LSB.Append('  , ' + LQ + ' = ' + AExcludedKeyword + '.' + LQ);
          LSB.AppendLine;
        end;
      end
      else
      if Length(ACols.PKs) > 0 then
      begin
        // 갱신 대상(non-PK)이 없는 테이블: 충돌 시 DO NOTHING 으로 멱등성 보장.
        LSB.Append(FmtKeyword('on conflict') + ' (');
        LSB.Append(JoinIdents(ADialect, ACols.PKs));
        LSB.AppendLine(') ' + FmtKeyword('do nothing'));
      end;

      LSB.Append(';');
    end
  );
end;

class function TSQLUpsertBuilder.BuildMSSQLMerge(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string;
begin
  // PK 가 없으면 MERGE 의 ON 조인 조건을 만들 수 없으므로(빈 'ON ()' → 구문 오류)
  // upsert 불가. 안내 주석과 함께 단순 INSERT 로 폴백한다.
  if Length(ACols.PKs) = 0 then
  begin
    Result := '-- 이 테이블은 PK 가 없어 upsert(MERGE) 를 생성할 수 없습니다. 단순 INSERT 로 대체합니다.' + sLineBreak +
      BuildInsertValues(ADialect, ATable, ACols.All) + ';';
    Exit;
  end;

  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      LSB.AppendLine(FmtKeyword('merge') + ' ' + ADialect.QuoteIdentifier(ATable) +
        ' ' + FmtKeyword('as') + ' target');
      LSB.AppendLine(FmtKeyword('using') + ' (' + FmtKeyword('values') + ' (');
      for var I := 0 to High(ACols.All) do
      begin
        if I = 0 then
          LSB.Append('  ' + BindName(I))
        else
          LSB.Append('  , ' + BindName(I));
        LSB.AppendLine;
      end;
      LSB.Append(')) ' + FmtKeyword('as') + ' source (');
      LSB.Append(JoinIdents(ADialect, ACols.All));
      LSB.AppendLine(')');

      LSB.Append(FmtKeyword('on') + ' (');
      for var I := 0 to High(ACols.PKs) do
      begin
        if I > 0 then
          LSB.Append(' ' + FmtKeyword('and') + ' ');
        var LQ := ADialect.QuoteIdentifier(ACols.PKs[I]);
        LSB.Append('target.' + LQ + ' = source.' + LQ);
      end;
      LSB.AppendLine(')');

      if Length(ACols.NonPKs) > 0 then
      begin
        LSB.AppendLine(FmtKeyword('when matched then'));
        LSB.AppendLine('  ' + FmtKeyword('update set'));
        for var I := 0 to High(ACols.NonPKs) do
        begin
          var LQ := ADialect.QuoteIdentifier(ACols.NonPKs[I]);
          if I = 0 then
            LSB.Append('    ' + LQ + ' = source.' + LQ)
          else
            LSB.Append('    , ' + LQ + ' = source.' + LQ);
          LSB.AppendLine;
        end;
      end;

      LSB.AppendLine(FmtKeyword('when not matched then'));
      LSB.Append('  ' + FmtKeyword('insert') + ' (');
      LSB.Append(JoinIdents(ADialect, ACols.All));
      LSB.AppendLine(')');
      LSB.Append('  ' + FmtKeyword('values') + ' (');
      LSB.Append(JoinIdents(ADialect, ACols.All, ', ', 'source.'));
      LSB.AppendLine(')');
      LSB.Append(';');
    end
  );
end;

class function TSQLUpsertBuilder.BuildOracleMerge(ADialect: ISQLDialect; const ATable: string; const ACols: TUpsertCols): string;
begin
  // PK 가 없으면 MERGE 의 ON 조인 조건을 만들 수 없으므로(빈 'ON ()' → 구문 오류)
  // upsert 불가. 안내 주석과 함께 단순 INSERT 로 폴백한다.
  if Length(ACols.PKs) = 0 then
  begin
    Result := '-- 이 테이블은 PK 가 없어 upsert(MERGE) 를 생성할 수 없습니다. 단순 INSERT 로 대체합니다.' + sLineBreak +
      BuildInsertValues(ADialect, ATable, ACols.All) + ';';
    Exit;
  end;

  Result := BuildString(
    procedure(LSB: TStringBuilder)
    begin
      LSB.AppendLine(FmtKeyword('merge into') + ' ' + ADialect.QuoteIdentifier(ATable) + ' t');
      LSB.AppendLine(FmtKeyword('using') + ' (');
      LSB.Append('  ' + FmtKeyword('select'));
      for var I := 0 to High(ACols.All) do
      begin
        if I > 0 then
          LSB.Append(',');
        LSB.Append(' ' + BindName(I) + ' ' + FmtKeyword('as') + ' ' +
          ADialect.QuoteIdentifier(ACols.All[I]));
      end;
      LSB.AppendLine;
      LSB.AppendLine('  ' + FmtKeyword('from') + ' DUAL');
      LSB.AppendLine(') s');

      LSB.Append(FmtKeyword('on') + ' (');
      for var I := 0 to High(ACols.PKs) do
      begin
        if I > 0 then
          LSB.Append(' ' + FmtKeyword('and') + ' ');
        var LQ := ADialect.QuoteIdentifier(ACols.PKs[I]);
        LSB.Append('t.' + LQ + ' = s.' + LQ);
      end;
      LSB.AppendLine(')');

      if Length(ACols.NonPKs) > 0 then
      begin
        LSB.AppendLine(FmtKeyword('when matched then'));
        LSB.AppendLine('  ' + FmtKeyword('update set'));
        for var I := 0 to High(ACols.NonPKs) do
        begin
          var LQ := ADialect.QuoteIdentifier(ACols.NonPKs[I]);
          if I = 0 then
            LSB.Append('    t.' + LQ + ' = s.' + LQ)
          else
            LSB.Append('    , t.' + LQ + ' = s.' + LQ);
          LSB.AppendLine;
        end;
      end;

      LSB.AppendLine(FmtKeyword('when not matched then'));
      LSB.Append('  ' + FmtKeyword('insert') + ' (');
      LSB.Append(JoinIdents(ADialect, ACols.All));
      LSB.AppendLine(')');
      LSB.Append('  ' + FmtKeyword('values') + ' (');
      LSB.Append(JoinIdents(ADialect, ACols.All, ', ', 's.'));
      LSB.AppendLine(')');
      LSB.Append(';');
    end
  );
end;
{$ENDREGION}

end.
