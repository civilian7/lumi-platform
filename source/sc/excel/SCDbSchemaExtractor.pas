/// <summary>
///   현재 DB 의 스키마를 TSCDbTemplate 으로 추출 — Phase 4 사용자 정의 템플릿용.
/// </summary>
unit SCDbSchemaExtractor;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  SCDatabaseProvider,
  SCDbTemplate;
{$ENDREGION}

type
  /// <summary>활성 DB 스키마를 <c>TSCDbTemplate</c> 으로 바꾸는 도우미. 클래스 메서드로만 쓴다.</summary>
  TSCDbSchemaExtractor = class
  public
    /// <summary>
    ///   활성 DB → TSCDbTemplate 변환. 사용자가 이름/설명 수정 가능하도록
    ///   기본값만 채움.
    /// </summary>
    class function Extract(AProvider: ISCDatabaseProvider;
      const ATemplateName, ADescription: string): TSCDbTemplate; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.StrUtils;
{$ENDREGION}

{ TSCDbSchemaExtractor }

{$REGION 'TSCDbSchemaExtractor'}
class function TSCDbSchemaExtractor.Extract(AProvider: ISCDatabaseProvider;
  const ATemplateName, ADescription: string): TSCDbTemplate;
var
  LTables: TArray<TSCNavTableInfo>;
  LCols: TArray<TSCNavColumnInfo>;
  LTblList: TList<TSCDbTplTable>;
  LColList: TList<TSCDbTplColumn>;
  LTbl: TSCDbTplTable;
  LCol: TSCDbTplColumn;
  LSafeId: string;
begin
  Result := Default(TSCDbTemplate);
  if AProvider = nil then
  begin
    Exit;
  end;

  { ID 생성 — 이름을 lowercase + underscore }
  LSafeId := 'user_';
  for var I := 1 to Length(ATemplateName) do
  begin
    var C := ATemplateName[I];
    case C of
      'A'..'Z': LSafeId := LSafeId + Char(Ord(C) + 32);
      'a'..'z', '0'..'9', '_': LSafeId := LSafeId + C;
      ' ', '-': LSafeId := LSafeId + '_';
    end;
  end;
  if LSafeId = 'user_' then
    LSafeId := 'user_' + FormatDateTime('yyyymmddhhnnss', Now);

  Result.Id := LSafeId;
  Result.Name := ATemplateName;
  Result.Category := 'user';
  Result.Icon := '⭐';
  Result.Description := ADescription;

  LTblList := TList<TSCDbTplTable>.Create;
  try
    LTables := AProvider.GetTables;
    for var TInfo in LTables do
    begin
      LTbl := Default(TSCDbTplTable);
      LTbl.Name := TInfo.Name;

      LColList := TList<TSCDbTplColumn>.Create;
      try
        LCols := AProvider.GetColumns(TInfo.Name);
        for var CInfo in LCols do
        begin
          LCol := Default(TSCDbTplColumn);
          LCol.Name := CInfo.Name;
          LCol.DbType := UpperCase(CInfo.ColType);
          { 표준 타입으로 정규화 }
          if LCol.DbType.StartsWith('VARCHAR') or LCol.DbType.StartsWith('CHAR') or
             LCol.DbType.StartsWith('NVARCHAR') or LCol.DbType.StartsWith('NCHAR') then
            LCol.DbType := 'TEXT'
          else if LCol.DbType.StartsWith('NUMERIC') or LCol.DbType.StartsWith('DECIMAL') or
                  LCol.DbType.StartsWith('FLOAT') or LCol.DbType.StartsWith('DOUBLE') then
            LCol.DbType := 'REAL'
          else if LCol.DbType.StartsWith('INT') or LCol.DbType.StartsWith('BIGINT') or
                  LCol.DbType.StartsWith('SMALLINT') or LCol.DbType.StartsWith('TINYINT') then
            LCol.DbType := 'INTEGER'
          else
          if LCol.DbType.StartsWith('TIMESTAMP') or LCol.DbType.StartsWith('DATETIME') then
            LCol.DbType := 'DATE'
          else
          if LCol.DbType.StartsWith('BOOL') or (LCol.DbType = 'BIT') then
            LCol.DbType := 'BOOLEAN';
          if LCol.DbType = '' then
          begin
            LCol.DbType := 'TEXT';
          end;

          LCol.NotNull := CInfo.NotNull;
          LCol.PrimaryKey := CInfo.PK > 0;
          LCol.AutoIncrement := CInfo.AutoIncrement;
          LCol.DefaultValue := CInfo.DefaultValue;
          if CInfo.FKTable <> '' then
          begin
            LCol.FkTable := CInfo.FKTable;
            LCol.FkColumn := CInfo.FKColumn;
          end;
          LColList.Add(LCol);
        end;
        LTbl.Columns := LColList.ToArray;
      finally
        LColList.Free;
      end;

      LTblList.Add(LTbl);
    end;
    Result.Tables := LTblList.ToArray;
  finally
    LTblList.Free;
  end;
end;

{$ENDREGION}

end.
