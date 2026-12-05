unit Vcl.TextEditor.SQL;

{$REGION 'uses'}
interface

uses
  System.Classes,
  System.SysUtils,
  System.Generics.Collections;
{$ENDREGION}

type
  /// <summary>SQL 문장 1개의 범위와 텍스트. 줄은 0-base, 문자는 1-base (에디터 TextPosition 규약).</summary>
  TSQLStatement = record
    StartLine: Integer;
    StartChar: Integer;
    EndLine: Integer;
    EndChar: Integer;
    Text: string;
  end;

  TSQLStatements = TArray<TSQLStatement>;

  /// <summary>SQL 방언. 키워드/함수 사전 선택과 호환 모드에 사용.</summary>
  TSQLDialect = (sdGeneric, sdOracle, sdPostgreSQL, sdMySQL, sdMariaDB, sdSQLServer, sdFirebird, sdInterBase, sdSQLite);

  /// <summary>SQL 컬럼 메타데이터 — 자동완성 후보·hover 표시에 사용.</summary>
  TSQLColumnInfo = record
    ColumnName: string;
    DataType: string;
    Nullable: Boolean;
    IsPK: Boolean;
    Comment: string;
    /// <summary>외래 키가 가리키는 테이블·열. 외래 키가 아니면 빈칸 — JOIN … ON 조건 후보에 쓴다.</summary>
    FKTable: string;
    FKColumn: string;
  end;

  /// <summary>SQL 테이블 메타데이터.</summary>
  TSQLTableInfo = record
    Schema: string;
    TableName: string;
    TableType: string; // 'TABLE' | 'VIEW' 등
    Columns: TArray<TSQLColumnInfo>;
    Comment: string;
  end;

  /// <summary>SQL 함수 메타데이터 — 자동완성 시 시그니처/설명 표시.</summary>
  TSQLFunctionInfo = record
    Name: string;          // 'COUNT'
    Signature: string;     // 'COUNT(expr)' 또는 'COUNT(*)'
    Description: string;   // '행 수 집계'
    Category: string;      // 'Aggregate' | 'String' | 'Date' | 'Math' | 'Window' | ...
    class function Create(const AName, ASignature, ADescription, ACategory: string): TSQLFunctionInfo; static;
  end;

  /// <summary>방언별 키워드/함수 사전 — 각 방언 유닛이 initialization 에서 등록.</summary>
  TSQLDialectDescriptor = record
    Dialect: TSQLDialect;
    Name: string;
    Keywords: TArray<string>;
    Functions: TArray<TSQLFunctionInfo>;
  end;

  /// <summary>방언 레지스트리 — 셀프 등록 패턴. 새 방언 추가는 새 유닛 작성 후
  /// initialization 에서 RegisterDialect 호출만 하면 됨(레지스트리/에디터 코드 무수정).</summary>
  TSQLDialectRegistry = class
  strict private
    class var FDescriptors: TDictionary<TSQLDialect, TSQLDialectDescriptor>;
    class constructor Create;
    class destructor Destroy;
  public
    class procedure RegisterDialect(const ADescriptor: TSQLDialectDescriptor); static;
    class function Find(const ADialect: TSQLDialect; out ADescriptor: TSQLDialectDescriptor): Boolean; static;
    class function Keywords(const ADialect: TSQLDialect): TArray<string>; static;
    class function Functions(const ADialect: TSQLDialect): TArray<TSQLFunctionInfo>; static;
    class function RegisteredDialects: TArray<TSQLDialect>; static;
  end;

  /// <summary>SQL 메타데이터 공급자 인터페이스 — 호스트-에디터 경계 추상화.
  /// 기본 구현은 in-memory 캐시(TSQLSchemaCache 어댑터). 호스트가 실제 DB 레이어를 붙이려면
  /// 이 인터페이스를 구현해 TSQLEditor.MetadataProvider 에 대입(lazy load · refresh · 캐시 정책 자체 결정).</summary>
  ISQLMetadataProvider = interface
    ['{F8C20B40-5E4F-4F02-A7C3-3C61F4F50A11}']
    function GetTables(const ASchemaName: string = ''): TArray<TSQLTableInfo>;
    function FindTable(const AName: string; out AInfo: TSQLTableInfo): Boolean;
    function FindColumns(const ATableName: string): TArray<TSQLColumnInfo>;
    procedure Invalidate;
  end;

  /// <summary>스키마 캐시 — 호스트(DB 레이어)가 채워주는 테이블/컬럼 메타.
  /// TSQLEditor 가 컨텍스트 인지 자동완성·hover 에서 조회. 어댑터(TSQLSchemaCacheProvider)를 통해
  /// ISQLMetadataProvider 로도 노출.</summary>
  TSQLSchemaCache = class
  strict private
    FDialect: TSQLDialect;
    FTables: TDictionary<string, TSQLTableInfo>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure AddTable(const AInfo: TSQLTableInfo);
    function FindTable(const AName: string; out AInfo: TSQLTableInfo): Boolean;
    function FindColumns(const ATableName: string): TArray<TSQLColumnInfo>;
    function GetTableNames(const AFilter: string = ''): TArray<string>;
    function GetTables(const AFilter: string = ''): TArray<TSQLTableInfo>;
    property Dialect: TSQLDialect read FDialect write FDialect;
  end;

  /// <summary>TSQLSchemaCache 를 ISQLMetadataProvider 로 노출하는 ref-counted 어댑터.
  /// TSQLEditor 의 기본 공급자로 사용. 호스트가 실제 DB 공급자로 교체 가능.</summary>
  TSQLSchemaCacheProvider = class(TInterfacedObject, ISQLMetadataProvider)
  strict private
    FCache: TSQLSchemaCache;
  public
    constructor Create(const ACache: TSQLSchemaCache);
    function GetTables(const ASchemaName: string = ''): TArray<TSQLTableInfo>;
    function FindTable(const AName: string; out AInfo: TSQLTableInfo): Boolean;
    function FindColumns(const ATableName: string): TArray<TSQLColumnInfo>;
    procedure Invalidate;
  end;

/// <summary>SQL 텍스트를 실행 가능한 문장 단위로 분할한다.</summary>
/// <param name="ALines">분할할 SQL 줄 목록(에디터 Lines)</param>
/// <returns>문장 배열. 공백/주석만인 구간과 DELIMITER 명령은 제외된다.</returns>
/// <remarks>문자열('...'), 식별자("..."/`...`), 줄주석(--), 블록주석(/* */, 중첩),
///  PostgreSQL 달러쿼트($$..$$ / $tag$..$tag$), MySQL DELIMITER 변경을 인식한다.</remarks>
function SplitSQLStatements(const ALines: TStrings): TSQLStatements;

/// <summary>주어진 위치(0-base 줄, 1-base 문자)를 포함하는 문장 인덱스. 없으면 -1.</summary>
function SQLStatementIndexAt(const AStatements: TSQLStatements; const ALine, AChar: Integer): Integer;

implementation

{$REGION 'TSQLSplitter'}
type
  TSQLSplitterState = (ssNormal, ssLineComment, ssBlockComment, ssSingle, ssDouble, ssBacktick, ssDollar);

  TSQLSplitter = class
  strict private
    FLines: TStrings;
    FList: TList<TSQLStatement>;
    FState: TSQLSplitterState;
    FLine: Integer;          // 현재 줄(0-base)
    FCol: Integer;           // 현재 열(1-base)
    FDelimiter: string;      // 문장 종결자(기본 ';', DELIMITER 로 변경 가능)
    FBlockDepth: Integer;    // 블록주석 중첩 깊이
    FDollarTag: string;      // 달러쿼트 종료 태그(예: '$$', '$body$')
    FHasContent: Boolean;    // 현재 문장에 코드 내용이 있는지
    FStartLine: Integer;
    FStartChar: Integer;
    FEndLine: Integer;
    FEndChar: Integer;
    function CurrentLine: string; inline;
    procedure MarkContent;   // 현재 위치를 문장 내용으로 표시(시작/끝 갱신)
    procedure Emit;          // 누적 문장 방출(내용 있을 때만)
    function ExtractText: string;
    function TryDelimiterCommand: Boolean;
    function MatchesDelimiter: Boolean;
    function TryDollarOpen(out ATag: string): Boolean;
    procedure ProcessNormal;
  public
    function Split(const ALines: TStrings): TSQLStatements;
  end;

function IsLetterOrUnderscore(const ACh: Char): Boolean; inline;
begin
  Result := (ACh = '_') or ((ACh >= 'A') and (ACh <= 'Z')) or ((ACh >= 'a') and (ACh <= 'z'));
end;

function IsIdentChar(const ACh: Char): Boolean; inline;
begin
  Result := IsLetterOrUnderscore(ACh) or ((ACh >= '0') and (ACh <= '9'));
end;

function TSQLSplitter.CurrentLine: string;
begin
  Result := FLines[FLine];
end;

procedure TSQLSplitter.MarkContent;
begin
  if not FHasContent then
  begin
    FHasContent := True;
    FStartLine := FLine;
    FStartChar := FCol;
  end;

  FEndLine := FLine;
  FEndChar := FCol;
end;

function TSQLSplitter.ExtractText: string;
begin
  if FStartLine = FEndLine then
    Exit(Copy(FLines[FStartLine], FStartChar, FEndChar - FStartChar + 1));

  Result := Copy(FLines[FStartLine], FStartChar, MaxInt);

  for var LIndex := FStartLine + 1 to FEndLine - 1 do
    Result := Result + sLineBreak + FLines[LIndex];

  Result := Result + sLineBreak + Copy(FLines[FEndLine], 1, FEndChar);
end;

procedure TSQLSplitter.Emit;
begin
  if FHasContent then
  begin
    var LStatement: TSQLStatement;
    LStatement.StartLine := FStartLine;
    LStatement.StartChar := FStartChar;
    LStatement.EndLine := FEndLine;
    LStatement.EndChar := FEndChar;
    LStatement.Text := ExtractText;
    FList.Add(LStatement);
  end;

  FHasContent := False;
end;

function TSQLSplitter.TryDelimiterCommand: Boolean;
const
  LKeyword = 'DELIMITER';
begin
  Result := False;

  var LText := CurrentLine;
  if FCol + LKeyword.Length - 1 > LText.Length then
    Exit;

  if not SameText(Copy(LText, FCol, LKeyword.Length), LKeyword) then
    Exit;

  var LPos := FCol + LKeyword.Length;

  // 'DELIMITER' 뒤에 공백(또는 줄 끝)이 와야 명령으로 인정(DELIMITERX 같은 식별자 배제)
  if (LPos <= LText.Length) and (LText[LPos] > ' ') then
    Exit;

  while (LPos <= LText.Length) and (LText[LPos] <= ' ') do
    Inc(LPos);

  var LNewDelimiter := '';
  while (LPos <= LText.Length) and (LText[LPos] > ' ') do
  begin
    LNewDelimiter := LNewDelimiter + LText[LPos];
    Inc(LPos);
  end;

  if LNewDelimiter <> '' then
    FDelimiter := LNewDelimiter;

  FCol := LText.Length + 1; // 줄 나머지 소비(명령은 문장으로 방출하지 않음)
  Result := True;
end;

function TSQLSplitter.MatchesDelimiter: Boolean;
begin
  var LText := CurrentLine;
  Result := (FDelimiter <> '') and (FCol + FDelimiter.Length - 1 <= LText.Length) and
    (Copy(LText, FCol, FDelimiter.Length) = FDelimiter);
end;

function TSQLSplitter.TryDollarOpen(out ATag: string): Boolean;
begin
  Result := False;
  ATag := '';

  var LText := CurrentLine; // LText[FCol] = '$'
  var LPos := FCol + 1;

  // 선택적 태그: [A-Za-z_][A-Za-z0-9_]*
  if (LPos <= LText.Length) and IsLetterOrUnderscore(LText[LPos]) then
    while (LPos <= LText.Length) and IsIdentChar(LText[LPos]) do
      Inc(LPos);

  if (LPos <= LText.Length) and (LText[LPos] = '$') then
  begin
    ATag := Copy(LText, FCol, LPos - FCol + 1); // 양끝 '$' 포함
    Result := True;
  end;
end;

procedure TSQLSplitter.ProcessNormal;
begin
  var LText := CurrentLine;
  var LCh := LText[FCol];

  // 문장 시작 지점에서만 DELIMITER 명령 인식
  if not FHasContent and (LCh > ' ') and TryDelimiterCommand then
    Exit;

  // 문장 종결자
  if MatchesDelimiter then
  begin
    Emit;
    Inc(FCol, FDelimiter.Length);
    Exit;
  end;

  // 주석 시작
  if (LCh = '-') and (FCol < LText.Length) and (LText[FCol + 1] = '-') then
  begin
    FState := ssLineComment;
    Inc(FCol, 2);
    Exit;
  end;

  if (LCh = '/') and (FCol < LText.Length) and (LText[FCol + 1] = '*') then
  begin
    FState := ssBlockComment;
    FBlockDepth := 1;
    Inc(FCol, 2);
    Exit;
  end;

  // 문자열/식별자
  if LCh = '''' then
  begin
    MarkContent;
    FState := ssSingle;
    Inc(FCol);
    Exit;
  end;

  if LCh = '"' then
  begin
    MarkContent;
    FState := ssDouble;
    Inc(FCol);
    Exit;
  end;

  if LCh = '`' then
  begin
    MarkContent;
    FState := ssBacktick;
    Inc(FCol);
    Exit;
  end;

  // 달러쿼트(PostgreSQL)
  if LCh = '$' then
  begin
    var LTag: string;
    if TryDollarOpen(LTag) then
    begin
      MarkContent; // 여는 '$' 부터 내용
      FDollarTag := LTag;
      FState := ssDollar;
      FEndChar := FCol + LTag.Length - 1; // 여는 태그 전체를 내용 끝으로
      Inc(FCol, LTag.Length);
      Exit;
    end;
  end;

  // 일반 문자: 비공백이면 내용
  if LCh > ' ' then
    MarkContent;

  Inc(FCol);
end;

function TSQLSplitter.Split(const ALines: TStrings): TSQLStatements;
begin
  FLines := ALines;
  FList := TList<TSQLStatement>.Create;
  try
    FState := ssNormal;
    FDelimiter := ';';
    FHasContent := False;

    for var LLineIndex := 0 to FLines.Count - 1 do
    begin
      FLine := LLineIndex; // for 제어변수는 로컬이어야 하므로 필드에 복사
      FCol := 1;
      var LText := CurrentLine;

      while FCol <= LText.Length do
        case FState of
          ssNormal:
            ProcessNormal;

          ssLineComment:
            FCol := LText.Length + 1; // 줄 끝까지 무시(줄 끝에서 normal 복귀)

          ssBlockComment:
            begin
              if (LText[FCol] = '*') and (FCol < LText.Length) and (LText[FCol + 1] = '/') then
              begin
                Dec(FBlockDepth);
                Inc(FCol, 2);
                if FBlockDepth <= 0 then
                  FState := ssNormal;
              end
              else
              if (LText[FCol] = '/') and (FCol < LText.Length) and (LText[FCol + 1] = '*') then
              begin
                Inc(FBlockDepth); // 중첩(PostgreSQL)
                Inc(FCol, 2);
              end
              else
                Inc(FCol);
            end;

          ssSingle:
            begin
              MarkContent;
              if LText[FCol] = '''' then
              begin
                if (FCol < LText.Length) and (LText[FCol + 1] = '''') then
                begin
                  Inc(FCol); // '' 이스케이프 — 한 문자 더 소비
                  FEndChar := FCol;
                  Inc(FCol);
                end
                else
                begin
                  FState := ssNormal;
                  Inc(FCol);
                end;
              end
              else
                Inc(FCol);
            end;

          ssDouble:
            begin
              MarkContent;
              if LText[FCol] = '"' then
              begin
                if (FCol < LText.Length) and (LText[FCol + 1] = '"') then
                begin
                  Inc(FCol);
                  FEndChar := FCol;
                  Inc(FCol);
                end
                else
                begin
                  FState := ssNormal;
                  Inc(FCol);
                end;
              end
              else
                Inc(FCol);
            end;

          ssBacktick:
            begin
              MarkContent;
              if LText[FCol] = '`' then
                FState := ssNormal;
              Inc(FCol);
            end;

          ssDollar:
            begin
              MarkContent;
              if (LText[FCol] = '$') and (FCol + FDollarTag.Length - 1 <= LText.Length) and
                (Copy(LText, FCol, FDollarTag.Length) = FDollarTag) then
              begin
                FEndChar := FCol + FDollarTag.Length - 1;
                Inc(FCol, FDollarTag.Length);
                FState := ssNormal;
              end
              else
                Inc(FCol);
            end;
        end;

      // 줄 끝: 줄주석은 종료. 문자열/블록주석/달러쿼트는 다음 줄로 이어짐.
      if FState = ssLineComment then
        FState := ssNormal;
    end;

    Emit; // 종결자 없이 끝난 마지막 문장
    Result := FList.ToArray;
  finally
    FList.Free;
  end;
end;
{$ENDREGION}

function SplitSQLStatements(const ALines: TStrings): TSQLStatements;
begin
  if (ALines = nil) or (ALines.Count = 0) then
    Exit(nil);

  var LSplitter := TSQLSplitter.Create;
  try
    Result := LSplitter.Split(ALines);
  finally
    LSplitter.Free;
  end;
end;

function SQLStatementIndexAt(const AStatements: TSQLStatements; const ALine, AChar: Integer): Integer;
begin
  Result := -1;

  for var LIndex := 0 to High(AStatements) do
  begin
    var LStatement := AStatements[LIndex];

    // (ALine, AChar) 가 [Start .. End] 범위 안인가
    var LAfterStart := (ALine > LStatement.StartLine) or
      ((ALine = LStatement.StartLine) and (AChar >= LStatement.StartChar));
    var LBeforeEnd := (ALine < LStatement.EndLine) or
      ((ALine = LStatement.EndLine) and (AChar <= LStatement.EndChar + 1)); // 끝 직후 캐럿 포함

    if LAfterStart and LBeforeEnd then
      Exit(LIndex);
  end;
end;

class function TSQLFunctionInfo.Create(const AName, ASignature, ADescription, ACategory: string): TSQLFunctionInfo;
begin
  Result.Name := AName;
  Result.Signature := ASignature;
  Result.Description := ADescription;
  Result.Category := ACategory;
end;

{$REGION 'TSQLDialectRegistry'}
class constructor TSQLDialectRegistry.Create;
begin
  FDescriptors := TDictionary<TSQLDialect, TSQLDialectDescriptor>.Create;
end;

class destructor TSQLDialectRegistry.Destroy;
begin
  FreeAndNil(FDescriptors);
end;

class procedure TSQLDialectRegistry.RegisterDialect(const ADescriptor: TSQLDialectDescriptor);
begin
  if Assigned(FDescriptors) then
    FDescriptors.AddOrSetValue(ADescriptor.Dialect, ADescriptor);
end;

class function TSQLDialectRegistry.Find(const ADialect: TSQLDialect;
  out ADescriptor: TSQLDialectDescriptor): Boolean;
begin
  Result := Assigned(FDescriptors) and FDescriptors.TryGetValue(ADialect, ADescriptor);
end;

class function TSQLDialectRegistry.Keywords(const ADialect: TSQLDialect): TArray<string>;
begin
  var LDescriptor: TSQLDialectDescriptor;
  if Find(ADialect, LDescriptor) then
    Result := LDescriptor.Keywords
  else
  if (ADialect <> sdGeneric) and Find(sdGeneric, LDescriptor) then
    Result := LDescriptor.Keywords // 등록 안 된 방언은 sdGeneric 으로 폴백
  else
    Result := nil;
end;

class function TSQLDialectRegistry.Functions(const ADialect: TSQLDialect): TArray<TSQLFunctionInfo>;
begin
  var LDescriptor: TSQLDialectDescriptor;
  if Find(ADialect, LDescriptor) then
    Result := LDescriptor.Functions
  else
  if (ADialect <> sdGeneric) and Find(sdGeneric, LDescriptor) then
    Result := LDescriptor.Functions
  else
    Result := nil;
end;

class function TSQLDialectRegistry.RegisteredDialects: TArray<TSQLDialect>;
begin
  if not Assigned(FDescriptors) then
    Exit(nil);

  SetLength(Result, FDescriptors.Count);
  var LIndex := 0;
  for var LKey in FDescriptors.Keys do
  begin
    Result[LIndex] := LKey;
    Inc(LIndex);
  end;
end;
{$ENDREGION}

{$REGION 'TSQLSchemaCache'}
constructor TSQLSchemaCache.Create;
begin
  inherited;
  FTables := TDictionary<string, TSQLTableInfo>.Create;
  FDialect := sdGeneric;
end;

destructor TSQLSchemaCache.Destroy;
begin
  FTables.Free;
  inherited;
end;

procedure TSQLSchemaCache.Clear;
begin
  FTables.Clear;
end;

procedure TSQLSchemaCache.AddTable(const AInfo: TSQLTableInfo);
begin
  FTables.AddOrSetValue(AInfo.TableName.ToUpper, AInfo);
end;

function TSQLSchemaCache.FindTable(const AName: string; out AInfo: TSQLTableInfo): Boolean;
begin
  Result := FTables.TryGetValue(AName.ToUpper, AInfo);
end;

function TSQLSchemaCache.FindColumns(const ATableName: string): TArray<TSQLColumnInfo>;
begin
  var LInfo: TSQLTableInfo;
  if FTables.TryGetValue(ATableName.ToUpper, LInfo) then
    Result := LInfo.Columns
  else
    Result := nil;
end;

function TSQLSchemaCache.GetTableNames(const AFilter: string): TArray<string>;
begin
  var LList := TList<string>.Create;
  try
    var LUpperFilter := AFilter.ToUpper;
    for var LInfo in FTables.Values do
      if (AFilter = '') or (Pos(LUpperFilter, LInfo.TableName.ToUpper) > 0) then
        LList.Add(LInfo.TableName);
    LList.Sort;
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

function TSQLSchemaCache.GetTables(const AFilter: string): TArray<TSQLTableInfo>;
begin
  var LList := TList<TSQLTableInfo>.Create;
  try
    var LUpperFilter := AFilter.ToUpper;
    for var LInfo in FTables.Values do
      if (AFilter = '') or (Pos(LUpperFilter, LInfo.TableName.ToUpper) > 0) then
        LList.Add(LInfo);
    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;
{$ENDREGION}

{$REGION 'TSQLSchemaCacheProvider'}
constructor TSQLSchemaCacheProvider.Create(const ACache: TSQLSchemaCache);
begin
  inherited Create;
  FCache := ACache;
end;

function TSQLSchemaCacheProvider.GetTables(const ASchemaName: string): TArray<TSQLTableInfo>;
begin
  // 현재 캐시는 schema 분리 없음 — schema 인자는 향후 확장용(무시).
  Result := FCache.GetTables('');
end;

function TSQLSchemaCacheProvider.FindTable(const AName: string; out AInfo: TSQLTableInfo): Boolean;
begin
  Result := FCache.FindTable(AName, AInfo);
end;

function TSQLSchemaCacheProvider.FindColumns(const ATableName: string): TArray<TSQLColumnInfo>;
begin
  Result := FCache.FindColumns(ATableName);
end;

procedure TSQLSchemaCacheProvider.Invalidate;
begin
  // in-memory 캐시는 호스트가 직접 채움 — 어댑터에선 무동작(필요 시 FCache.Clear 로 변경).
end;
{$ENDREGION}

procedure RegisterGenericDialect;
begin
  var LDescriptor: TSQLDialectDescriptor;
  LDescriptor.Dialect := sdGeneric;
  LDescriptor.Name := 'SQL (Standard)';
  LDescriptor.Keywords := [
    'SELECT', 'FROM', 'WHERE', 'GROUP', 'ORDER', 'HAVING', 'BY', 'AS',
    'INSERT', 'INTO', 'VALUES', 'UPDATE', 'SET', 'DELETE',
    'JOIN', 'INNER', 'OUTER', 'LEFT', 'RIGHT', 'FULL', 'CROSS', 'ON', 'USING',
    'AND', 'OR', 'NOT', 'NULL', 'IS', 'LIKE', 'BETWEEN', 'IN', 'EXISTS', 'ANY', 'ALL', 'SOME',
    'CREATE', 'TABLE', 'INDEX', 'VIEW', 'SCHEMA', 'DROP', 'ALTER', 'ADD', 'COLUMN', 'RENAME',
    'PRIMARY', 'KEY', 'FOREIGN', 'REFERENCES', 'UNIQUE', 'CHECK', 'DEFAULT', 'CONSTRAINT',
    'BEGIN', 'END', 'IF', 'ELSE', 'CASE', 'WHEN', 'THEN', 'COMMIT', 'ROLLBACK',
    'DECLARE', 'RETURN', 'PROCEDURE', 'FUNCTION', 'RETURNS', 'TRIGGER',
    'DISTINCT', 'UNION', 'INTERSECT', 'EXCEPT', 'LIMIT', 'OFFSET', 'FETCH',
    'TRUE', 'FALSE', 'CAST', 'CONVERT'
  ];
  LDescriptor.Functions := [
    TSQLFunctionInfo.Create('COUNT', 'COUNT(expr)', '행 수 집계', 'Aggregate'),
    TSQLFunctionInfo.Create('SUM', 'SUM(expr)', '합계', 'Aggregate'),
    TSQLFunctionInfo.Create('AVG', 'AVG(expr)', '평균', 'Aggregate'),
    TSQLFunctionInfo.Create('MIN', 'MIN(expr)', '최소', 'Aggregate'),
    TSQLFunctionInfo.Create('MAX', 'MAX(expr)', '최대', 'Aggregate'),
    TSQLFunctionInfo.Create('UPPER', 'UPPER(s)', '대문자 변환', 'String'),
    TSQLFunctionInfo.Create('LOWER', 'LOWER(s)', '소문자 변환', 'String'),
    TSQLFunctionInfo.Create('LENGTH', 'LENGTH(s)', '문자열 길이', 'String'),
    TSQLFunctionInfo.Create('SUBSTRING', 'SUBSTRING(s, pos, len)', '부분 문자열', 'String'),
    TSQLFunctionInfo.Create('TRIM', 'TRIM(s)', '양끝 공백 제거', 'String'),
    TSQLFunctionInfo.Create('COALESCE', 'COALESCE(a, b, ...)', '첫 NOT NULL 값', 'Conditional'),
    TSQLFunctionInfo.Create('NULLIF', 'NULLIF(a, b)', 'a=b 면 NULL', 'Conditional'),
    TSQLFunctionInfo.Create('CURRENT_DATE', 'CURRENT_DATE', '현재 날짜', 'Date'),
    TSQLFunctionInfo.Create('CURRENT_TIMESTAMP', 'CURRENT_TIMESTAMP', '현재 시각', 'Date')
  ];
  TSQLDialectRegistry.RegisterDialect(LDescriptor);
end;

initialization
  RegisterGenericDialect;

end.
