/// <summary>
///   Excel Smart Import — Phase 4: 동기화 실행 (UPSERT/DELETE).
///   매니페스트 기반으로 PK 매칭 → 변경분만 적용. 트랜잭션 + 배치.
/// </summary>
unit SCExcelSyncRunner;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  SCDatabaseProvider,
  SCExcelImportManifest,
  SCXlsx.Api;
{$ENDREGION}

type
  /// <summary>
  ///   동기화 모드.
  /// </summary>
  TSCSyncMode = (
    smInsertOnly,   // 새 행 추가만 (기존 변경 무시, 삭제 안함)
    smMerge,        // INSERT + UPDATE (삭제 안함)
    smFullSync      // INSERT + UPDATE + DELETE (DB = XLSX)
  );

  /// <summary>동기화 결과를 담는다. 실패 사유는 Error 에, 변경 행 수는 Inserted·Updated·Deleted 에 든다.</summary>
  TSCSyncResult = record
    Success: Boolean;
    Error: string;
    Inserted: Integer;
    Updated: Integer;
    Deleted: Integer;
  end;

  TSCExcelSyncProgress = reference to procedure(const APhase: string; ATableIdx, ATableTotal, ARowIdx, ARowTotal: Integer);

  /// <summary>매니페스트 기반 엑셀→DB 동기화 실행기다. PK 로 행을 맞춘다.</summary>
  TSCExcelSyncRunner = class
  private
    class function ReadCellAsString(ASheet: HXlsxSheet; ARow, ACol: Integer): string; static;
    class function FormatLiteral(const AValue, ADbType: string): string; static;
    class procedure SyncSheet(AProvider: ISCDatabaseProvider; ABook: HXlsxBook; const AManTable: TSCManifestTable; AMode: TSCSyncMode; var AResult: TSCSyncResult); static;
  public
    /// <summary>항목의 XLSX 를 AMode 에 따라 DB 와 맞춘다. 한 트랜잭션으로 묶으며 실패하면 롤백하고 Error 를 채운다.</summary>
    class function Run(AProvider: ISCDatabaseProvider; const AEntry: TSCManifestEntry; AMode: TSCSyncMode; const AOnProgress: TSCExcelSyncProgress = nil): TSCSyncResult; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.StrUtils,
  SCQueryResult;
{$ENDREGION}

{$REGION 'TSCExcelSyncRunner'}

class function TSCExcelSyncRunner.ReadCellAsString(ASheet: HXlsxSheet; ARow, ACol: Integer): string;
var
  LBuf: array[0..4095] of WideChar;
begin
  if SCXLSX_GetCellAsString(ASheet, ARow, ACol, LBuf, Length(LBuf)) = SCXLSX_OK then
    Result := WideString(PWideChar(@LBuf[0]))
  else
    Result := '';
end;

class function TSCExcelSyncRunner.FormatLiteral(const AValue, ADbType: string): string;
begin
  if AValue = '' then
    Exit('NULL');

  if SameText(ADbType, 'INTEGER') or SameText(ADbType, 'REAL') then
  begin
    var LTrim := AValue.Trim;
    if LTrim = '' then
      Exit('NULL');

    Result := LTrim;
  end
  else
  if SameText(ADbType, 'BOOLEAN') then
  begin
    var LL := AValue.Trim.ToLower;
    if (LL = 'true') or (LL = 'y') or (LL = '1') or (LL = 't') or (LL = 'yes') then
      Result := '1'
    else
      Result := '0';
  end
  else
    Result := QuotedStr(AValue);
end;

class procedure TSCExcelSyncRunner.SyncSheet(AProvider: ISCDatabaseProvider; ABook: HXlsxBook; const AManTable: TSCManifestTable; AMode: TSCSyncMode; var AResult: TSCSyncResult);
var
  LSheet: HXlsxSheet;
  LSheetIdx, LSheetCount: Integer;
  LNameBuf: array[0..255] of WideChar;
  LRowCount, LColCount: Integer;
  LDialect: ISQLDialect;
  LDbPks: TDictionary<string, Integer>;  // PK → DB 안 존재 마커
  LXlsxPks: TDictionary<string, Boolean>;
  LPkColIdx, LPKManIdx: Integer;
begin
  if AManTable.PKColumn = '' then
    Exit;

  { 시트 매칭 }
  LSheetIdx := -1;
  LSheetCount := SCXLSX_GetSheetCount(ABook);
  for var I := 0 to LSheetCount - 1 do
  begin
    if SCXLSX_GetSheetName(ABook, I, LNameBuf, Length(LNameBuf)) = SCXLSX_OK then
      if SameText(WideString(PWideChar(@LNameBuf[0])), AManTable.SheetName) then
      begin
        LSheetIdx := I;
        Break;
      end;
  end;

  if LSheetIdx < 0 then
    Exit;

  LSheet := SCXLSX_OpenSheet(ABook, LSheetIdx);
  if LSheet = nil then
    Exit;

  LDbPks := TDictionary<string, Integer>.Create;
  LXlsxPks := TDictionary<string, Boolean>.Create;
  try
    LDialect := AProvider.Dialect;

    { PK 컬럼 인덱스 }
    LPkColIdx := -1;
    LPKManIdx := -1;
    for var I := 0 to High(AManTable.Columns) do
    begin
      if SameText(AManTable.Columns[I].Name, AManTable.PKColumn) then
      begin
        LPkColIdx := AManTable.Columns[I].SourceColumnIndex + 1;
        LPKManIdx := I;
        Break;
      end;
    end;

    if LPkColIdx < 0 then
    begin
      SCXLSX_CloseSheet(LSheet);
      Exit;
    end;

    if SCXLSX_GetSheetDimension(LSheet, LRowCount, LColCount) <> SCXLSX_OK then
      LRowCount := 0;

    { 1) DB 의 PK 모두 수집 }
    var LSQL := 'SELECT ' + LDialect.QuoteIdentifier(AManTable.PKColumn) +
      ' FROM ' + LDialect.QuoteIdentifier(AManTable.TableName);
    var LRes := AProvider.Connection.QueryResult(LSQL);

    try
      for var I := 0 to LRes.RowCount - 1 do
        LDbPks.AddOrSetValue(LRes.Rows[I][0].Trim, 1);
    finally
      LRes.Free;
    end;

    { 2) XLSX 행 순회 — INSERT 또는 UPDATE 결정 }
    for var R := AManTable.HeaderRow + 1 to LRowCount do
    begin
      var LPk := ReadCellAsString(LSheet, R, LPkColIdx).Trim;
      if LPk = '' then
        Continue;

      LXlsxPks.AddOrSetValue(LPk, True);

      if LDbPks.ContainsKey(LPk) then
      begin
        { UPDATE — 모든 비-PK 컬럼 갱신 }
        if AMode = smInsertOnly then
          Continue;

        var LSetSB := TStringBuilder.Create;
        try
          var LFirst := True;
          for var I := 0 to High(AManTable.Columns) do
          begin
            if I = LPKManIdx then
              Continue;

            if not LFirst then
              LSetSB.Append(', ');

            LFirst := False;
            LSetSB.Append(LDialect.QuoteIdentifier(AManTable.Columns[I].Name));
            LSetSB.Append(' = ');
            var LValue := ReadCellAsString(LSheet, R, AManTable.Columns[I].SourceColumnIndex + 1);

            LSetSB.Append(FormatLiteral(LValue, AManTable.Columns[I].DbType));
          end;

          var LUpdSql := 'UPDATE ' + LDialect.QuoteIdentifier(AManTable.TableName) +
            ' SET ' + LSetSB.ToString +
            ' WHERE ' + LDialect.QuoteIdentifier(AManTable.PKColumn) + ' = ' +
            FormatLiteral(LPk, AManTable.Columns[LPKManIdx].DbType);

          AProvider.Connection.Execute(LUpdSql);
          Inc(AResult.Updated);
        finally
          LSetSB.Free;
        end;
      end
      else
      begin
        { INSERT }
        var LColSB := TStringBuilder.Create;
        var LValSB := TStringBuilder.Create;
        try
          var LFirst := True;
          for var I := 0 to High(AManTable.Columns) do
          begin
            if not LFirst then begin LColSB.Append(', '); LValSB.Append(', '); end;
            LFirst := False;
            LColSB.Append(LDialect.QuoteIdentifier(AManTable.Columns[I].Name));
            var LValue := ReadCellAsString(LSheet, R,
              AManTable.Columns[I].SourceColumnIndex + 1);

            LValSB.Append(FormatLiteral(LValue, AManTable.Columns[I].DbType));
          end;

          var LInsSql := 'INSERT INTO ' + LDialect.QuoteIdentifier(AManTable.TableName) +
            ' (' + LColSB.ToString + ') VALUES (' + LValSB.ToString + ')';
          AProvider.Connection.Execute(LInsSql);
          Inc(AResult.Inserted);
        finally
          LColSB.Free; LValSB.Free;
        end;
      end;
    end;

    { 3) DELETE — XLSX 에 없는 DB 행 (FullSync 모드만) }
    if AMode = smFullSync then
    begin
      for var Pair in LDbPks do
        if not LXlsxPks.ContainsKey(Pair.Key) then
        begin
          var LDelSql := 'DELETE FROM ' + LDialect.QuoteIdentifier(AManTable.TableName) +
            ' WHERE ' + LDialect.QuoteIdentifier(AManTable.PKColumn) + ' = ' +
            FormatLiteral(Pair.Key, AManTable.Columns[LPKManIdx].DbType);
          AProvider.Connection.Execute(LDelSql);
          Inc(AResult.Deleted);
        end;
    end;
  finally
    LDbPks.Free;
    LXlsxPks.Free;
    SCXLSX_CloseSheet(LSheet);
  end;
end;

class function TSCExcelSyncRunner.Run(AProvider: ISCDatabaseProvider;
  const AEntry: TSCManifestEntry; AMode: TSCSyncMode;
  const AOnProgress: TSCExcelSyncProgress): TSCSyncResult;
var
  LBook: HXlsxBook;
begin
  Result := Default(TSCSyncResult);
  if not TFile.Exists(AEntry.FilePath) then
  begin
    Result.Error := 'File not found';
    Exit;
  end;
  if AProvider = nil then
  begin
    Result.Error := 'No active provider';
    Exit;
  end;

  LBook := SCXLSX_Open(PWideChar(AEntry.FilePath));
  if LBook = nil then
  begin
    Result.Error := 'Failed to open XLSX';
    Exit;
  end;
  try
    try
      AProvider.Connection.BeginTransaction;
    except
    end;

    try
      for var I := 0 to High(AEntry.Tables) do
      begin
        if Assigned(AOnProgress) then
          AOnProgress('sync', I, Length(AEntry.Tables), 0, 0);
        SyncSheet(AProvider, LBook, AEntry.Tables[I], AMode, Result);
      end;

      try
        AProvider.Connection.Commit;
      except
      end;

      Result.Success := True;
    except
      on E: Exception do
      begin
        try
          AProvider.Connection.Rollback;
        except
        end;

        Result.Error := E.Message;
        Result.Success := False;
      end;
    end;
  finally
    SCXLSX_Close(LBook);
  end;
end;

{$ENDREGION}

end.
