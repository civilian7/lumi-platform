unit Vcl.Sql.Design;

{ TQuery's component editor with a data preview: what the designed query returns, its first rows, without
  changing anything. In the design package dcldbsql.

  The design is not touched: the preview opens a connection of its own from the database's settings. What may
  run is held two ways: one SELECT (or WITH) statement only, and a connection that cannot keep a change - SQLite's
  file opened read-only (TDatabase would also switch it to WAL), the others' statement inside a transaction that
  is always rolled back. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Data.Sql.Components,
  Vcl.Designer, Vcl.Designer.Editors, Vcl.Inspector.Types, Vcl.Inspector.Editors;
{$ENDREGION}

type
  { SQL editor, parameters editor, data preview }
  TQueryPreviewEditor = class(TQueryEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

{ The editor of a TQuery's SQL property: the SELECT, INSERT, UPDATE and DELETE in tabs, the last three made from the
  first, and the first run to see what it returns }
type
  TQuerySqlEditor = class(TInspectorEditor)
  public
    function GetAttributes: TInspectorEditorAttributes; override;
    function Edit: Boolean; override;
  end;

{ Mapper.StatementId: the statement ids of the mapper's XML as a list; a global id (the registry's) may still be typed }
type
  TStatementIdEditor = class(TTextInspectorEditor)
  public
    function GetEditKind: TInspectorEditKind; override;
    procedure GetValues(AList: TStrings); override;
  end;

{ '' the statement may be previewed; else why not }
function SqlPreviewRefusal(const ASql: string): string;

{ The first AMaxRows rows of AQuery (a TQuery). ABaseFolder: where a relative SQLite file is. AValues: name=text
  for parameters, over the design's values ('' null); nil the design's. Raises what stops it. }
function PreviewQueryData(AQuery: TComponent; const ABaseFolder: string; AValues: TStrings;
  AMaxRows: Integer): TDataPreview;

implementation

{$REGION 'uses'}
uses
  System.SysUtils, System.IOUtils, System.Lang, System.Math, System.StrUtils, System.UITypes,
  Data.DB, Data.Sql.Provider, Data.Sql.Manager, Data.Sql.QueryResult, Data.Sql.ModifySql,
  Data.Sql.SQLite.Api, Data.Sql.SQLite.Database, Data.Sql.SQLite.Connection, Data.Sql.SQLite.Provider,
  Vcl.Db.Design, Vcl.Controls, Vcl.Forms, Vcl.Bar, Vcl.Buttons, Vcl.Edit, Vcl.Grid, Vcl.Labels, Vcl.PageControl,
  Vcl.Panel, Vcl.Splitter, Vcl.ComboBox, Vcl.CheckControls, Vcl.ValEdit, Vcl.Base.Dialogs,
  Vcl.TextEditor.SQL, Vcl.TextEditor.SQL.Editor, Vcl.TextEditor.SQL.SQLite, Vcl.TextEditor.SQL.PostgreSQL,
  Vcl.TextEditor.SQL.MySQL, Vcl.TextEditor.SQL.Oracle, Vcl.TextEditor.SQL.SQLServer;
{$ENDREGION}

const
  PreviewRows = 100;

resourcestring
  SVerbDataPreview = '데이터 미리보기...';
  SPreviewTitle = '데이터 미리보기 - %s';
  SPreviewRun = '실행(&R)';
  SPreviewClose = '닫기';
  SPreviewRowCount = '%d행';
  SPreviewMoreRows = '처음 %d행';
  SPreviewEmptyStatement = 'SQL 이 비어 있습니다';
  SPreviewNotSelect = 'SELECT 문만 미리 볼 수 있습니다';
  SPreviewOneStatement = '문장 하나만 미리 볼 수 있습니다';
  SPreviewForbiddenWord = '데이터를 바꿀 수 있는 SQL 입니다: %s';
  SPreviewNoDatabase = 'Database 속성이 비어 있습니다';
  SPreviewNoDatabaseName = 'DatabaseName 속성이 비어 있습니다';
  SPreviewNoFile = '데이터베이스 파일이 없습니다: %s';
  SPreviewPooled = 'Pool 을 쓰는 데이터베이스는 미리 볼 수 없습니다';
  SSqlTitle = 'SQL 편집 - %s';
  SSqlGenerate = '자동 생성';
  SSqlRun = '실행';
  SSqlOk = '확인';
  SSqlCancel = '취소';
  SSqlGenerated = '%d개 만듦';
  SSqlRefreshSchema = '스키마 새로고침';
  SSqlSchemaLoaded = '자동완성용 테이블 및 뷰 %d개를 읽었습니다';
  SSqlSchemaNoProvider = '스키마 조회를 지원하는 데이터베이스 드라이버가 없습니다';
  SDbTitle = '데이터베이스 연결 - %s';
  SDbConnection = '연결';
  SDbParameters = '드라이버 옵션';
  SDbPooling = '연결 풀';
  SDbTest = '연결 테스트';
  SDbTestOk = '연결에 성공했습니다.';
  SDbConnected = '현재 연결됨';
  SDbDisconnected = '현재 연결되지 않음';
  SDbDisconnect = '적용 시 현재 연결 닫기';
  SDbBrowse = '파일 선택…';
  SDbNoPool = '(공유 풀 없음)';
  SDbUriHint = 'URI를 입력하면 개별 접속 설정보다 우선합니다.';
  SDbParamsHint = '선택한 드라이버의 기본값입니다. 필요한 값만 수정하세요.';
  SDbPoolHint = '공유 풀을 선택하면 이 컴포넌트의 내장 풀 설정보다 우선합니다.';
  SDbInvalidNumber = '%s 값은 %d~%d 사이의 정수여야 합니다.';
  SDbInvalidPoolSize = '최소 연결 수는 최대 연결 수보다 클 수 없습니다.';

type
  { the query's own statement building (macros, parameters, a mapper's), which is its descendants' }
  TQueryStatement = class(TQuery)
  public
    function Statement(out AParams: TArray<TParamValue>): string;
  end;

  TQueryPreviewDialog = class(TForm)
  private
    FQuery: TComponent;
    FBaseFolder: string;
    FNames: TArray<string>;
    FEdits: TArray<TEdit>;
    FGrid: TGrid;
    FStatus: TLabel;
    procedure Build;
    procedure RunClick(ASender: TObject);
    procedure Run;
  public
    class procedure Execute(AQuery: TComponent; const ABaseFolder: string);
  end;

function TQueryStatement.Statement(out AParams: TArray<TParamValue>): string;
begin
  Result := BuildExecutionSQL(AParams);
end;

{$REGION 'the statement'}
function SqlPreviewRefusal(const ASql: string): string;
const
  Forbidden: array[0..18] of string = ('insert', 'update', 'delete', 'merge', 'upsert', 'drop', 'create', 'alter',
    'truncate', 'attach', 'detach', 'pragma', 'grant', 'revoke', 'exec', 'execute', 'call', 'into', 'vacuum');
begin
  var Words: TArray<string> := nil;
  var Ended := False;
  var At := 1;
  while At <= Length(ASql) do
  begin
    var Current := ASql[At];
    var Next := if At < Length(ASql) then ASql[At + 1] else #0;
    if (Current = '-') and (Next = '-') then
    begin
      while (At <= Length(ASql)) and (ASql[At] <> #10) do
        Inc(At);
    end
    else if (Current = '/') and (Next = '*') then
    begin
      Inc(At, 2);
      while (At < Length(ASql)) and not ((ASql[At] = '*') and (ASql[At + 1] = '/')) do
        Inc(At);
      Inc(At, 2);
    end
    else if Current <= ' ' then
      Inc(At)
    else if Current = ';' then
    begin
      Ended := True;
      Inc(At);
    end
    else
    begin
      if Ended then
        Exit(SRes(@SPreviewOneStatement));
      { a string or a quoted name: its words are not the statement's }
      if CharInSet(Current, ['''', '"', '`', '[']) then
      begin
        var Closing: Char := if Current = '[' then ']' else Current;
        Inc(At);
        while (At <= Length(ASql)) and (ASql[At] <> Closing) do
          Inc(At);
        Inc(At);
      end
      else if CharInSet(Current, ['A'..'Z', 'a'..'z', '_']) or (Current > #127) then
      begin
        var Start := At;
        while (At <= Length(ASql)) and (CharInSet(ASql[At], ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (ASql[At] > #127)) do
          Inc(At);
        Words := Words + [LowerCase(Copy(ASql, Start, At - Start))];
      end
      else
        Inc(At);
    end;
  end;

  if Length(Words) = 0 then
    Exit(SRes(@SPreviewEmptyStatement));
  if (Words[0] <> 'select') and (Words[0] <> 'with') then
    Exit(SRes(@SPreviewNotSelect));
  for var Word_ in Words do
    for var Bad in Forbidden do
      if Word_ = Bad then
        Exit(SRes(@SPreviewForbiddenWord, [UpperCase(Bad)]));
  Result := '';
end;
{$ENDREGION}

{$REGION 'running'}
{ a text typed for a parameter, as its type (unknown: a whole number as one, else text) }
procedure SetParamText(AParam: TParam; const AText: string);
begin
  var Number: Int64 := 0;
  if AText = '' then
  begin
    if AParam.DataType = ftUnknown then
      AParam.DataType := ftString;
    AParam.Clear;
  end
  else if AParam.DataType <> ftUnknown then
    AParam.Value := AText
  else if TryStrToInt64(AText, Number) then
    AParam.AsLargeInt := Number
  else
    AParam.AsString := AText;
end;

function StatementOf(AQuery: TQuery; AValues: TStrings; out AParams: TArray<TParamValue>;
  const ASql: string = ''): string;
begin
  { a mapper's statement is made from the query as it is }
  if AQuery.Mapper.Active then
    Exit(TQueryStatement(AQuery).Statement(AParams));

  var Probe := TQueryStatement.Create(nil);
  try
    if ASql <> '' then
      Probe.SQL.Text := ASql
    else
      Probe.SQL.Assign(AQuery.SQL);
    for var I := 0 to Probe.Macros.Count - 1 do
      for var J := 0 to AQuery.Macros.Count - 1 do
        if SameText(AQuery.Macros[J].Name, Probe.Macros[I].Name) then
          Probe.Macros[I].Assign(AQuery.Macros[J]);
    for var I := 0 to Probe.Params.Count - 1 do
    begin
      var Param := Probe.Params[I];
      var Designed := AQuery.FindParam(Param.Name);
      if Assigned(Designed) then
        Param.Assign(Designed);
      if Assigned(AValues) and (AValues.IndexOfName(Param.Name) >= 0) then
        SetParamText(Param, AValues.Values[Param.Name]);
    end;
    Result := Probe.Statement(AParams);
  finally
    Probe.Free;
  end;
end;

{ an SQLite database opened to read only: nothing can change it, and its journal mode stays }
function OpenReadOnlySQLite(ADatabase: TDatabase; const ABaseFolder: string): TSQLiteDatabase;
begin
  var Name := if ADatabase.URI <> '' then TDialects.ExtractPath(ADatabase.URI) else ADatabase.DatabaseName;
  if Name = '' then
    raise EDatabaseError.Create(SRes(@SPreviewNoDatabaseName));
  if TPath.IsRelativePath(Name) and (ABaseFolder <> '') then
    Name := ExpandFileName(IncludeTrailingPathDelimiter(ABaseFolder) + Name.Replace('/', '\'));
  if not FileExists(Name) then
    raise EDatabaseError.Create(SRes(@SPreviewNoFile, [Name]));

  var Opened := TSQLiteDatabase.Create;
  try
    var OpenName := if ADatabase.URI = '' then SQLitePathWithOptions(Name, ADatabase.Params, True) else Name;
    Opened.Open(OpenName, SCSQL_OPEN_READONLY);
    if ADatabase.Password <> '' then
      Opened.SetKey(ADatabase.Password);
  except
    Opened.Free;
    raise;
  end;
  Result := Opened;
end;

{ a server's connection of the preview's own, from the designed database's settings }
function PreviewDatabaseOf(ADatabase: TDatabase): TDatabase;
begin
  Result := TDatabase.Create(nil);
  try
    Result.Driver := ADatabase.Driver;
    Result.DatabaseName := ADatabase.DatabaseName;
    Result.Server := ADatabase.Server;
    Result.Port := ADatabase.Port;
    Result.UserName := ADatabase.UserName;
    Result.Password := ADatabase.Password;
    Result.Params := ADatabase.Params;
    Result.URI := ADatabase.URI;
    { its own connection, closed with it: nothing of the preview stays in a shared pool }
    Result.Pooling.Enabled := False;
  except
    Result.Free;
    raise;
  end;
end;

function PreviewQueryText(AQuery: TComponent; const ABaseFolder: string; AValues: TStrings;
  AMaxRows: Integer; const ASql: string): TDataPreview;
begin
  Result := Default(TDataPreview);
  var Query := AQuery as TQuery;
  if Query.Database = nil then
    raise EDatabaseError.Create(SRes(@SPreviewNoDatabase));

  var Params: TArray<TParamValue>;
  var Sql := StatementOf(Query, AValues, Params, ASql).Trim;
  var Refusal := SqlPreviewRefusal(Sql);
  if Refusal <> '' then
    raise EDatabaseError.Create(Refusal);
  while Sql.EndsWith(';') do
    Sql := Sql.Substring(0, Sql.Length - 1).TrimRight;

  if Assigned(Query.Database.Pool) then
    raise EDatabaseError.Create(SRes(@SPreviewPooled));
  var Driver := Query.Database.Driver;
  { one row more than shown tells whether there are more; the others have no common way to say it in SQL }
  if Driver in [dbSQLite, dbPostgreSQL, dbMySQL] then
    Sql := 'SELECT * FROM (' + sLineBreak + Sql + sLineBreak + ') AS preview_rows LIMIT ' + IntToStr(AMaxRows + 1);

  var Database: TDatabase := nil;
  var Connection: IDatabaseConnection := nil;
  try
    if Driver = dbSQLite then
      Connection := TSQLiteConnection.Create(OpenReadOnlySQLite(Query.Database, ABaseFolder), True)
    else
    begin
      Database := PreviewDatabaseOf(Query.Database);
      Database.Connected := True;
      Connection := Database.Connection;
      Connection.BeginTransaction;
    end;

    try
      var Answer: TQueryResult := if Length(Params) > 0 then Connection.QueryResult(Sql, Params)
        else Connection.QueryResult(Sql);
      try
        if Answer = nil then
          Exit;
        if not Answer.Success then
          raise EDatabaseError.Create(Answer.ErrorMessage);
        for var Column in Answer.Columns do
          Result.Columns := Result.Columns + [Column.Name];
        var Count := Answer.RowCount;
        Result.More := Count > AMaxRows;
        if Result.More then
          Count := AMaxRows;
        SetLength(Result.Rows, Count);
        for var I := 0 to Count - 1 do
          Result.Rows[I] := Copy(Answer.Rows[I]);
      finally
        Answer.Free;
      end;
    finally
      if Driver <> dbSQLite then
        Connection.Rollback;
    end;
  finally
    Connection := nil;
    Database.Free;
  end;
end;

function PreviewQueryData(AQuery: TComponent; const ABaseFolder: string; AValues: TStrings;
  AMaxRows: Integer): TDataPreview;
begin
  Result := PreviewQueryText(AQuery, ABaseFolder, AValues, AMaxRows, '');
end;
{$ENDREGION}

{$REGION 'TQuerySqlDialog'}
type
  TQuerySqlDialog = class(TForm)
  private
    FQuery: TQuery;
    FBaseFolder: string;
    FContent: TPanel;
    FPages: TPageControl;
    FEditors: array[0..3] of TSQLEditor;
    FSchema: TSQLSchemaCache;
    FGrid: TGrid;
    FSplitter: TSplitter;
    FResultsRatio: Double;
    FStatus: TToolItem;
    FColumns: TArray<string>;
    procedure Build;
    procedure GenerateClick(ASender: TObject);
    procedure RunClick(ASender: TObject);
    procedure RefreshSchemaClick(ASender: TObject);
    procedure LayoutResults(ASender: TObject);
    procedure ResultsSplitterMoved(ASender: TObject);
    { the SELECT run: its rows shown, its columns known; False: it failed (why in the status) }
    function Run(AShowResults: Boolean): Boolean;
    { INSERT, UPDATE and DELETE from the SELECT; AOnlyEmpty: those with no text yet }
    procedure Generate(AOnlyEmpty: Boolean);
    function KeysOfQuery: TArray<string>;
  public
    destructor Destroy; override;
    { True: the statements were taken over by the query }
    class function Execute(AQuery: TQuery; const ABaseFolder: string): Boolean;
  end;

const
  SqlTabNames: array[0..3] of string = ('SELECT', 'INSERT', 'UPDATE', 'DELETE');

function EditorDialect(ADatabase: TDatabase): TSQLDialect;
begin
  Result := sdGeneric;
  if ADatabase = nil then
    Exit;
  var Dialect := ADatabase.Dialect;
  if Dialect = TDialects.SQLite then
    Result := sdSQLite
  else if Dialect = TDialects.PostgreSQL then
    Result := sdPostgreSQL
  else if Dialect = TDialects.MySQL then
    Result := sdMySQL
  else if Dialect = TDialects.Oracle then
    Result := sdOracle
  else if Dialect = TDialects.MSSQL then
    Result := sdSQLServer;
end;

destructor TQuerySqlDialog.Destroy;
begin
  if Assigned(FContent) then
    FContent.OnResize := nil;
  FreeAndNil(FSplitter);
  for var I := 0 to High(FEditors) do
    FEditors[I].Free;
  FSchema.Free;
  inherited;
end;

class function TQuerySqlDialog.Execute(AQuery: TQuery; const ABaseFolder: string): Boolean;
begin
  Result := False;
  var Dialog := TQuerySqlDialog.CreateNew(nil);
  try
    Dialog.ScaleForCurrentDPI;
    Dialog.FQuery := AQuery;
    Dialog.FBaseFolder := ABaseFolder;
    Dialog.Build;
    if Dialog.ShowModal <> mrOk then
      Exit;

    var Texts: array[0..3] of string;
    for var I := 0 to 3 do
      Texts[I] := Dialog.FEditors[I].Lines.Text.TrimRight;
    { with a SELECT given, the others are made when they are empty: a run was not needed to have them }
    Result := (Texts[0] <> AQuery.SQL.Text.TrimRight) or (Texts[1] <> AQuery.SQLInsert.Text.TrimRight) or
      (Texts[2] <> AQuery.SQLUpdate.Text.TrimRight) or (Texts[3] <> AQuery.SQLDelete.Text.TrimRight);
    if not Result then
      Exit;
    AQuery.SQL.Text := Texts[0];
    AQuery.SQLInsert.Text := Texts[1];
    AQuery.SQLUpdate.Text := Texts[2];
    AQuery.SQLDelete.Text := Texts[3];
    { what ApplyUpdates needs to find the row again }
    var Generated := Default(TModifySql);
    var Reason := '';
    if (AQuery.TableName = '') and GenerateModifySql(Texts[0], ['x'], nil, Generated, Reason) then
      AQuery.TableName := Generated.Table;
    if (AQuery.KeyFields = '') and (Length(Dialog.FColumns) > 0) then
      AQuery.KeyFields := string.Join(';', Dialog.KeysOfQuery);
  finally
    Dialog.Free;
  end;
end;

function TQuerySqlDialog.KeysOfQuery: TArray<string>;
begin
  Result := nil;
  for var Key in FQuery.KeyFields.Split([',', ';']) do
    if Trim(Key) <> '' then
      Result := Result + [Trim(Key)];
  if Length(Result) = 0 then
  begin
    { the column named id, else the first: the same the generator takes }
    Result := [FColumns[0]];
    for var Column in FColumns do
      if SameText(Column, 'id') then
        Exit([Column]);
  end;
end;

procedure TQuerySqlDialog.Build;
begin
  Caption := SRes(@SSqlTitle, [FQuery.Name]);
  Width := ScaleValue(860);
  Height := ScaleValue(700);
  Position := poScreenCenter;
  BorderStyle := bsSizeable;

  var Toolbar := TToolBar.Create(Self);
  Toolbar.Parent := Self;
  Toolbar.SetBounds(ScaleValue(12), ScaleValue(4), ClientWidth - ScaleValue(24), ScaleValue(30));
  Toolbar.Anchors := [akLeft, akTop, akRight];
  var RunTool := Toolbar.AddButton('play', procedure begin RunClick(Self); end);
  RunTool.Caption := SRes(@SSqlRun);
  RunTool.Hint := RunTool.Caption + ' (F5)';
  RunTool.DisplayStyle := dsIconAndText;
  var GenerateTool := Toolbar.AddButton('code', procedure begin GenerateClick(Self); end);
  GenerateTool.Caption := SRes(@SSqlGenerate);
  GenerateTool.DisplayStyle := dsIconAndText;
  Toolbar.AddSeparator;
  var RefreshTool := Toolbar.AddButton('refresh', procedure begin RefreshSchemaClick(Self); end);
  RefreshTool.Caption := SRes(@SSqlRefreshSchema);
  RefreshTool.DisplayStyle := dsIconAndText;
  RefreshTool.Enabled := Assigned(FQuery.Database);

  Toolbar.AddSpacer;
  FStatus := Toolbar.AddText('');

  FContent := TPanel.Create(Self);
  FContent.Parent := Self;
  FContent.SetBounds(ScaleValue(12), ScaleValue(36), ClientWidth - ScaleValue(24),
    ClientHeight - ScaleValue(88));
  FContent.Anchors := [akLeft, akTop, akRight, akBottom];
  FPages := TPageControl.Create(Self);
  FPages.Parent := FContent;
  FPages.Align := alClient;
  FPages.TabStyle := tsLine;
  FPages.TabPadding := 10;
  var Texts: array[0..3] of string;
  Texts[0] := FQuery.SQL.Text;
  Texts[1] := FQuery.SQLInsert.Text;
  Texts[2] := FQuery.SQLUpdate.Text;
  Texts[3] := FQuery.SQLDelete.Text;
  var Dialect := EditorDialect(FQuery.Database);
  var Language := case Dialect of
    sdSQLite: 'SQL - SQLite';
    sdPostgreSQL: 'SQL - PostgreSQL';
    sdMySQL: 'SQL - MySQL';
    sdOracle: 'SQL - Oracle';
    sdSQLServer: 'SQL - Transact';
  else 'SQL - Standard';
  FSchema := TSQLSchemaCache.Create;
  FSchema.Dialect := Dialect;
  var Metadata: ISQLMetadataProvider := TSQLSchemaCacheProvider.Create(FSchema);
  for var I := 0 to 3 do
  begin
    var Sheet := FPages.AddTab(SqlTabNames[I]);
    var Editor := TSQLEditor.Create(Self);
    FEditors[I] := Editor;
    Editor.Parent := Sheet;
    Editor.Align := alClient;
    Editor.Fonts.Text.Name := 'D2Coding';
    Editor.Dialect := Dialect;
    Editor.MetadataProvider := Metadata;
    Editor.SetLanguage(Language);
    Editor.Lines.Text := Texts[I];
  end;
  FPages.ActivePage := FPages.Pages[0];
  FEditors[0].OnExecute :=
    procedure(ASender: TObject; const ASql: string; AStartLine, AEndLine: Integer)
    begin
      RunClick(ASender);
    end;

  var CancelButton := TButton.Create(Self);
  CancelButton.Parent := Self;
  CancelButton.Caption := SRes(@SSqlCancel);
  CancelButton.Cancel := True;
  CancelButton.ModalResult := mrCancel;
  CancelButton.SetBounds(ClientWidth - ScaleValue(108), ClientHeight - ScaleValue(42), ScaleValue(96), ScaleValue(30));
  CancelButton.Anchors := [akRight, akBottom];

  var OkButton := TButton.Create(Self);
  OkButton.Parent := Self;
  OkButton.Caption := SRes(@SSqlOk);
  OkButton.ModalResult := mrOk;
  OkButton.SetBounds(ClientWidth - ScaleValue(212), ClientHeight - ScaleValue(42), ScaleValue(96), ScaleValue(30));
  OkButton.Anchors := [akRight, akBottom];

  FGrid := TGrid.Create(Self);
  FGrid.Visible := False;
  FGrid.Parent := FContent;
  FGrid.Align := alBottom;
  FGrid.Options := FGrid.Options + [goReadOnly] - [goIndicator];

  FSplitter := TSplitter.Create(Self);
  FSplitter.Visible := False;
  FSplitter.Parent := FContent;
  FSplitter.Align := alBottom;
  FSplitter.HotZone := 8;
  FSplitter.LinkedControl := FGrid;
  FSplitter.OnMoved := ResultsSplitterMoved;
  FResultsRatio := 1 / 3;
  FContent.OnResize := LayoutResults;
end;

procedure TQuerySqlDialog.LayoutResults(ASender: TObject);
begin
  FSplitter.Visible := FGrid.Visible;
  if FGrid.Visible then
  begin
    var Area := Max(0, FContent.ClientHeight - FSplitter.Height);
    var Minimum := Min(ScaleValue(90), Area div 2);
    FSplitter.MinSize := Minimum;
    FSplitter.MaxSize := Area - Minimum;
    FGrid.Height := EnsureRange(Round(Area * FResultsRatio), Minimum, Area - Minimum);
  end;
end;

procedure TQuerySqlDialog.ResultsSplitterMoved(ASender: TObject);
begin
  var Area := FContent.ClientHeight - FSplitter.Height;
  if Area > 0 then
    FResultsRatio := FGrid.Height / Area;
end;

function TQuerySqlDialog.Run(AShowResults: Boolean): Boolean;
begin
  Result := False;
  var Select := FEditors[0].Lines.Text.Trim;
  if Select = '' then
  begin
    FStatus.Caption := SRes(@SPreviewEmptyStatement);
    if AShowResults then
    begin
      FGrid.Visible := False;
      LayoutResults(Self);
    end;
    Exit;
  end;
  try
    var Preview := PreviewQueryText(FQuery, FBaseFolder, nil, PreviewRows, Select);
    if AShowResults then
    begin
      FGrid.Columns.Clear;
      for var Column in Preview.Columns do
        FGrid.Columns.AddColumn(Column, ScaleValue(120));
      FGrid.FixedRows := 0;
      FGrid.RowCount := Length(Preview.Rows);
      for var I := 0 to High(Preview.Rows) do
        for var J := 0 to High(Preview.Rows[I]) do
          FGrid.Cells[J, I] := Preview.Rows[I][J];
      FGrid.Visible := True;
      LayoutResults(Self);
    end;
    FColumns := Preview.Columns;
    FStatus.Caption := if Preview.More then SRes(@SPreviewMoreRows, [Length(Preview.Rows)])
      else SRes(@SPreviewRowCount, [Length(Preview.Rows)]);
    Result := True;
  except
    on Failure: Exception do
    begin
      if AShowResults then
      begin
        FGrid.Visible := False;
        LayoutResults(Self);
      end;
      FStatus.Caption := Failure.Message;
    end;
  end;
end;

procedure TQuerySqlDialog.Generate(AOnlyEmpty: Boolean);
begin
  if Length(FColumns) = 0 then
    Exit;
  var Generated := Default(TModifySql);
  var Reason := '';
  if not GenerateModifySql(FEditors[0].Lines.Text, FColumns, KeysOfQuery, Generated, Reason) then
  begin
    FStatus.Caption := Reason;
    Exit;
  end;
  var Texts: array[1..3] of string;
  Texts[1] := Generated.Insert;
  Texts[2] := Generated.Update;
  Texts[3] := Generated.Delete;
  var Made := 0;
  for var I := 1 to 3 do
    if (not AOnlyEmpty) or (Trim(FEditors[I].Lines.Text) = '') then
    begin
      FEditors[I].Lines.Text := Texts[I];
      Inc(Made);
    end;
  FStatus.Caption := FStatus.Caption + '  ' + SRes(@SSqlGenerated, [Made]);
end;

procedure TQuerySqlDialog.GenerateClick(ASender: TObject);
begin
  { the columns come from a run of the SELECT }
  if Run(False) then
    Generate(False);
end;

procedure TQuerySqlDialog.RunClick(ASender: TObject);
begin
  { a SELECT run is also how the empty ones are filled: INSERT, UPDATE, DELETE appear without asking }
  if Run(True) then
    Generate(True);
end;

procedure TQuerySqlDialog.RefreshSchemaClick(ASender: TObject);
begin
  var Database := FQuery.Database;
  if Database = nil then
    Exit;
  try
    var Provider: IDatabaseProvider;
    var Dialect := Database.Dialect;
    if Dialect = TDialects.SQLite then
      Provider := TSQLiteDatabaseProvider.Create(OpenReadOnlySQLite(Database, FBaseFolder), True)
    else
    begin
      var Factory := TDatabaseManager.Instance.GetFactory(Dialect);
      if Factory = nil then
        raise EDatabaseError.Create(SRes(@SSqlSchemaNoProvider));
      Provider := Factory.CreateProvider(Database.ConnectionURI, Database.Password);
    end;

    var Tables := Provider.GetTables;
    var Metadata: TArray<TSQLTableInfo>;
    SetLength(Metadata, Length(Tables));
    for var I := 0 to High(Tables) do
    begin
      Metadata[I].TableName := Tables[I].Name;
      Metadata[I].TableType := Tables[I].TableType;
      var Columns := Provider.GetColumns(Tables[I].Name);
      SetLength(Metadata[I].Columns, Length(Columns));
      for var J := 0 to High(Columns) do
      begin
        Metadata[I].Columns[J].ColumnName := Columns[J].Name;
        Metadata[I].Columns[J].DataType := Columns[J].ColType;
        Metadata[I].Columns[J].Nullable := not Columns[J].NotNull;
        Metadata[I].Columns[J].IsPK := Columns[J].PK > 0;
        Metadata[I].Columns[J].FKTable := Columns[J].FKTable;
        Metadata[I].Columns[J].FKColumn := Columns[J].FKColumn;
      end;
    end;
    FSchema.Clear;
    for var Table in Metadata do
      FSchema.AddTable(Table);
    FStatus.Caption := SRes(@SSqlSchemaLoaded, [Length(Metadata)]);
  except
    on Failure: Exception do
      FStatus.Caption := Failure.Message;
  end;
end;
{$ENDREGION}

{$REGION 'TDatabaseConnectionDialog'}
type
  TDatabaseField = (dfUri, dfServer, dfPort, dfDatabase, dfUser, dfPassword,
    dfMinPool, dfMaxPool, dfIdleTimeout, dfAcquireTimeout);

  TDatabaseConnectionDialog = class(TForm)
  private
    FDatabase: TDatabase;
    FBaseFolder: string;
    FFields: array[TDatabaseField] of TEdit;
    FDriver, FPool: TComboBox;
    FParams: TValueListEditor;
    FImplicitOptions: TArray<string>;
    FDriverOptions: array[TDatabaseDriver] of TArray<string>;
    FDriverPorts: array[TDatabaseDriver] of string;
    FEditedDriver: TDatabaseDriver;
    FUsePooling, FValidate, FDisconnect: TCheckBox;
    FStatus: TLabel;
    FBrowse: TButton;
    FChanged: Boolean;
    procedure AddLabel(APage: TPageTabSheet; const AText: string; ALeft, ATop, AWidth: Integer);
    procedure AddField(APage: TPageTabSheet; AField: TDatabaseField; const AValue: string;
      ALeft, ATop, AWidth: Integer);
    procedure Build;
    procedure BrowseClick(Sender: TObject);
    procedure DriverChanged(Sender: TObject);
    procedure LoadOptions;
    function OptionIndex(const AName: string): Integer;
    function OptionLines: TArray<string>;
    procedure TestClick(Sender: TObject);
    procedure ApplyClick(Sender: TObject);
    function ReadDraft: TDatabase;
  public
    class function Execute(ADatabase: TDatabase; const ABaseFolder: string): Boolean;
  end;

const
  DatabaseFieldNames: array[TDatabaseField] of string = ('URI', 'Server', 'Port', 'DatabaseName',
    'UserName', 'Password', 'MinPoolSize', 'MaxPoolSize', 'IdleTimeoutMs', 'AcquireTimeoutMs');
  DatabaseDefaultPorts: array[TDatabaseDriver] of Integer = (0, 5432, 3306, 1521, 1433, 0);

class function TDatabaseConnectionDialog.Execute(ADatabase: TDatabase; const ABaseFolder: string): Boolean;
begin
  var Dialog := TDatabaseConnectionDialog.CreateNew(nil);
  try
    Dialog.ScaleForCurrentDPI;
    Dialog.FDatabase := ADatabase;
    Dialog.FBaseFolder := ABaseFolder;
    Dialog.Build;
    Result := (Dialog.ShowModal = mrOk) and Dialog.FChanged;
  finally
    Dialog.Free;
  end;
end;

procedure TDatabaseConnectionDialog.AddLabel(APage: TPageTabSheet; const AText: string;
  ALeft, ATop, AWidth: Integer);
begin
  var LabelControl := TLabel.Create(Self);
  LabelControl.Parent := APage;
  LabelControl.Caption := AText;
  LabelControl.SetBounds(ScaleValue(ALeft), ScaleValue(ATop), ScaleValue(AWidth), ScaleValue(19));
end;

procedure TDatabaseConnectionDialog.AddField(APage: TPageTabSheet; AField: TDatabaseField;
  const AValue: string; ALeft, ATop, AWidth: Integer);
begin
  AddLabel(APage, DatabaseFieldNames[AField], ALeft, ATop, AWidth);
  var Edit := TEdit.Create(Self);
  Edit.Parent := APage;
  if AField = dfPassword then
    Edit.PasswordChar := '*';
  Edit.Text := AValue;
  Edit.SetBounds(ScaleValue(ALeft), ScaleValue(ATop + 19), ScaleValue(AWidth), ScaleValue(26));
  FFields[AField] := Edit;
end;

procedure TDatabaseConnectionDialog.Build;
begin
  Caption := SRes(@SDbTitle, [FDatabase.Name]);
  Width := ScaleValue(644);
  Height := ScaleValue(396);
  BorderStyle := bsDialog;
  Position := poScreenCenter;
  ModalInside := miWindow;

  var Pages := TPageControl.Create(Self);
  Pages.Parent := Self;
  Pages.TabStyle := tsLine;
  Pages.TabPadding := 10;
  Pages.SetBounds(ScaleValue(12), ScaleValue(6), ClientWidth - ScaleValue(24), ScaleValue(314));
  var Connection := Pages.AddTab(SRes(@SDbConnection));
  var Params := Pages.AddTab(SRes(@SDbParameters));
  var Pooling := Pages.AddTab(SRes(@SDbPooling));
  Pages.ActivePage := Connection;

  AddLabel(Connection, 'Driver', 16, 12, 190);
  FDriver := TComboBox.Create(Self);
  FDriver.Parent := Connection;
  for var Name in ['SQLite', 'PostgreSQL', 'MySQL', 'Oracle', 'SQL Server', 'ODBC'] do
    FDriver.Items.Add(Name);
  FDriver.ItemIndex := Ord(FDatabase.Driver);
  FDriver.SetBounds(ScaleValue(16), ScaleValue(31), ScaleValue(190), ScaleValue(26));
  AddField(Connection, dfServer, FDatabase.Server, 218, 12, 270);
  AddField(Connection, dfPort, IntToStr(FDatabase.Port), 500, 12, 104);
  AddField(Connection, dfDatabase, FDatabase.DatabaseName, 16, 66, 474);
  AddField(Connection, dfUser, FDatabase.UserName, 16, 120, 288);
  AddField(Connection, dfPassword, FDatabase.Password, 316, 120, 288);
  AddField(Connection, dfUri, FDatabase.URI, 16, 174, 588);
  AddLabel(Connection, SRes(@SDbUriHint), 16, 222, 588);

  FBrowse := TButton.Create(Self);
  FBrowse.Parent := Connection;
  FBrowse.Caption := SRes(@SDbBrowse);
  FBrowse.SetBounds(ScaleValue(500), ScaleValue(85), ScaleValue(104), ScaleValue(26));
  FBrowse.OnClick := BrowseClick;
  FFields[dfUri].OnChange := DriverChanged;

  FDisconnect := TCheckBox.Create(Self);
  FDisconnect.Parent := Connection;
  FDisconnect.Caption := SRes(@SDbDisconnect);
  FDisconnect.SetBounds(ScaleValue(16), ScaleValue(247), ScaleValue(400), ScaleValue(24));
  FDisconnect.Visible := FDatabase.Connected;

  AddLabel(Params, SRes(@SDbParamsHint), 16, 12, 588);
  FParams := TValueListEditor.Create(Self);
  FParams.Parent := Params;
  FParams.KeyWidth := 195;
  FParams.ShowClearButton := True;
  FParams.SetBounds(ScaleValue(16), ScaleValue(36), ScaleValue(588), ScaleValue(235));
  FEditedDriver := FDatabase.Driver;
  FDriverOptions[FEditedDriver] := FDatabase.Params.ToStringArray;
  LoadOptions;
  FDriver.OnChange := DriverChanged;
  DriverChanged(nil);

  AddLabel(Pooling, 'Pool', 16, 12, 588);
  FPool := TComboBox.Create(Self);
  FPool.Parent := Pooling;
  FPool.SetBounds(ScaleValue(16), ScaleValue(31), ScaleValue(588), ScaleValue(26));
  FPool.Items.Add(SRes(@SDbNoPool));
  if Assigned(FDatabase.Owner) then
    for var I := 0 to FDatabase.Owner.ComponentCount - 1 do
    begin
      var Candidate := FDatabase.Owner.Components[I];
      if (Candidate is TDbPool) and (Candidate.Name <> '') then
        FPool.Items.AddObject(Candidate.Name, Candidate);
    end;
  var PoolIndex := FPool.Items.IndexOfObject(FDatabase.Pool);
  if Assigned(FDatabase.Pool) and (PoolIndex < 0) then
    PoolIndex := FPool.Items.AddObject(FDatabase.Pool.Name, FDatabase.Pool);
  FPool.ItemIndex := Max(0, PoolIndex);
  AddLabel(Pooling, SRes(@SDbPoolHint), 16, 64, 588);
  FUsePooling := TCheckBox.Create(Self);
  FUsePooling.Parent := Pooling;
  FUsePooling.Caption := 'Pooling.Enabled';
  FUsePooling.Checked := FDatabase.Pooling.Enabled;
  FUsePooling.SetBounds(ScaleValue(16), ScaleValue(94), ScaleValue(288), ScaleValue(24));
  AddField(Pooling, dfMinPool, IntToStr(FDatabase.Pooling.MinPoolSize), 16, 132, 288);
  AddField(Pooling, dfMaxPool, IntToStr(FDatabase.Pooling.MaxPoolSize), 316, 132, 288);
  AddField(Pooling, dfIdleTimeout, IntToStr(FDatabase.Pooling.IdleTimeoutMs), 16, 186, 288);
  AddField(Pooling, dfAcquireTimeout, IntToStr(FDatabase.Pooling.AcquireTimeoutMs), 316, 186, 288);
  FValidate := TCheckBox.Create(Self);
  FValidate.Parent := Pooling;
  FValidate.Caption := 'ValidateOnAcquire';
  FValidate.Checked := FDatabase.Pooling.ValidateOnAcquire;
  FValidate.SetBounds(ScaleValue(316), ScaleValue(94), ScaleValue(288), ScaleValue(24));

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.Caption := if FDatabase.Connected then SRes(@SDbConnected) else SRes(@SDbDisconnected);
  FStatus.SetBounds(ScaleValue(14), ScaleValue(326), ClientWidth - ScaleValue(28), ScaleValue(22));
  var TestButton := TButton.Create(Self);
  TestButton.Parent := Self;
  TestButton.Caption := SRes(@SDbTest);
  TestButton.OnClick := TestClick;
  TestButton.SetBounds(ScaleValue(14), ClientHeight - ScaleValue(42), ScaleValue(126), ScaleValue(30));
  var CancelButton := TButton.Create(Self);
  CancelButton.Parent := Self;
  CancelButton.Caption := SRes(@SSqlCancel);
  CancelButton.Cancel := True;
  CancelButton.ModalResult := mrCancel;
  CancelButton.SetBounds(ClientWidth - ScaleValue(108), ClientHeight - ScaleValue(42), ScaleValue(96), ScaleValue(30));
  var ApplyButton := TButton.Create(Self);
  ApplyButton.Parent := Self;
  ApplyButton.Caption := SRes(@SSqlOk);
  ApplyButton.OnClick := ApplyClick;
  ApplyButton.SetBounds(ClientWidth - ScaleValue(212), ClientHeight - ScaleValue(42), ScaleValue(96), ScaleValue(30));
end;

procedure TDatabaseConnectionDialog.DriverChanged(Sender: TObject);
begin
  if FDriver.ItemIndex < 0 then
    Exit;
  var Driver := TDatabaseDriver(FDriver.ItemIndex);
  if FEditedDriver <> Driver then
  begin
    FDriverOptions[FEditedDriver] := OptionLines;
    FDriverPorts[FEditedDriver] := FFields[dfPort].Text;
    var Port := FDriverPorts[Driver];
    FFields[dfPort].Text := if Port <> '' then Port else IntToStr(DatabaseDefaultPorts[Driver]);
    FEditedDriver := Driver;
    LoadOptions;
  end;
  FBrowse.Enabled := (FDriver.ItemIndex = Ord(dbSQLite)) and (FFields[dfUri].Text.Trim = '');
end;

function TDatabaseConnectionDialog.OptionIndex(const AName: string): Integer;
begin
  for var I := 0 to FParams.Items.Count - 1 do
    if SameText(FParams.Items[I].Key, AName) then
      Exit(I);
  Result := -1;
end;

function TDatabaseConnectionDialog.OptionLines: TArray<string>;
begin
  Result := nil;
  for var I := 0 to FParams.Items.Count - 1 do
  begin
    var Item := FParams.Items[I];
    var Line := Item.Key + '=' + Item.Value;
    if (IndexStr(Line, FImplicitOptions) < 0) and
      ((Item.Value <> '') or (IndexStr(Line, FDriverOptions[FEditedDriver]) >= 0)) then
      Result := Result + [Line];
  end;
end;

procedure TDatabaseConnectionDialog.LoadOptions;
  procedure AddDefault(const AName, AValue: string; const AChoices: string = '');
  begin
    var Index := OptionIndex(AName);
    if Index < 0 then
    begin
      Index := FParams.Items.Count;
      FParams.AddItem(AName, AValue);
      FImplicitOptions := FImplicitOptions + [AName + '=' + AValue];
    end;
    if AChoices <> '' then
      FParams.SetItemEditor(Index, vekCombo, AChoices);
  end;
begin
  FParams.Clear;
  FImplicitOptions := nil;
  for var Line in FDriverOptions[FEditedDriver] do
  begin
    var At := Pos('=', Line);
    if At > 1 then
      FParams.AddItem(Trim(Copy(Line, 1, At - 1)), Copy(Line, At + 1, MaxInt));
  end;
  case FEditedDriver of
    dbSQLite:
      begin
        AddDefault('mode', 'rwc', 'ro;rw;rwc');
        AddDefault('cache', 'private', 'private;shared');
      end;
    dbPostgreSQL:
      begin
        var Legacy := OptionIndex('ssl');
        var Mode := if Legacy < 0 then 'prefer' else
          (if FParams.Items[Legacy].Value = '1' then 'require' else 'prefer');
        AddDefault('sslmode', Mode, 'disable;allow;prefer;require;verify-ca;verify-full');
        AddDefault('ssl', '', '0;1');
        AddDefault('sslrootcert', '');
        AddDefault('schema', '');
        AddDefault('options', '');
        AddDefault('dual', '0', '0;1');
      end;
    dbMySQL:
      begin
        AddDefault('ssl', '0', '0;1');
        AddDefault('dual', '0', '0;1');
      end;
    dbOracle:
      begin
        AddDefault('sysdba', '0', '0;1');
        AddDefault('dual', '0', '0;1');
      end;
    dbSQLServer, dbODBC:
      begin
        AddDefault('driver', if OptionIndex('dsn') < 0 then 'SQL Server' else '');
        AddDefault('dsn', '');
        AddDefault('trusted_connection', '', 'yes');
        AddDefault('trusted', '', 'yes');
        AddDefault('encrypt', '', 'yes;no');
        AddDefault('trustservercertificate', '', 'yes;no');
      end;
  end;
end;

procedure TDatabaseConnectionDialog.BrowseClick(Sender: TObject);
begin
  var Dialog := TFileOpenDialog.Create(nil);
  try
    Dialog.InitialDir := FBaseFolder;
    Dialog.FileName := FFields[dfDatabase].Text;
    Dialog.Filter := 'SQLite (*.db;*.sqlite;*.sqlite3)|*.db;*.sqlite;*.sqlite3|*.*|*.*';
    if Dialog.Execute(Handle) then
      FFields[dfDatabase].Text := Dialog.FileName;
  finally
    Dialog.Free;
  end;
end;

function TDatabaseConnectionDialog.ReadDraft: TDatabase;
  function ReadNumber(AField: TDatabaseField; AMin, AMax: Integer): Integer;
  begin
    if not TryStrToInt(FFields[AField].Text, Result) or (Result < AMin) or (Result > AMax) then
      raise EDatabaseError.Create(SRes(@SDbInvalidNumber, [DatabaseFieldNames[AField], AMin, AMax]));
  end;
begin
  Result := TDatabase.Create(nil);
  try
    Result.Driver := TDatabaseDriver(FDriver.ItemIndex);
    Result.URI := FFields[dfUri].Text.Trim;
    Result.Server := FFields[dfServer].Text;
    Result.Port := ReadNumber(dfPort, 0, 65535);
    Result.DatabaseName := FFields[dfDatabase].Text;
    Result.UserName := FFields[dfUser].Text;
    Result.Password := FFields[dfPassword].Text;
    for var Line in OptionLines do
      Result.Params.Add(Line);
    if FPool.ItemIndex > 0 then
      Result.Pool := TDbPool(FPool.Items.Objects[FPool.ItemIndex]);
    Result.Pooling.Enabled := FUsePooling.Checked;
    Result.Pooling.MinPoolSize := ReadNumber(dfMinPool, 0, MaxInt);
    Result.Pooling.MaxPoolSize := ReadNumber(dfMaxPool, 1, MaxInt);
    if Result.Pooling.MinPoolSize > Result.Pooling.MaxPoolSize then
      raise EDatabaseError.Create(SRes(@SDbInvalidPoolSize));
    Result.Pooling.IdleTimeoutMs := ReadNumber(dfIdleTimeout, 0, MaxInt);
    Result.Pooling.AcquireTimeoutMs := ReadNumber(dfAcquireTimeout, 0, MaxInt);
    Result.Pooling.ValidateOnAcquire := FValidate.Checked;
  except
    Result.Free;
    raise;
  end;
end;

procedure TDatabaseConnectionDialog.TestClick(Sender: TObject);
begin
  try
    var Draft := autofree ReadDraft;
    var Dialect := Draft.Dialect;
    if Assigned(Draft.Pool) then
    begin
      Draft.URI := Draft.Pool.URI;
      Draft.Password := Draft.Pool.Password;
      Dialect := Draft.Pool.Dialect;
      if Dialect = '' then
        Dialect := Draft.Dialect;
    end;
    if SameText(Dialect, TDialects.SQLite) then
    begin
      var Connection := OpenReadOnlySQLite(Draft, FBaseFolder);
      Connection.Free;
    end
    else
    begin
      var Factory := TDatabaseManager.Instance.GetFactory(Dialect);
      if Factory = nil then
        raise EDatabaseError.Create(SRes(@SSqlSchemaNoProvider));
      var Connection := Factory.CreateProvider(Draft.ConnectionURI, Draft.Password);
      Connection := nil;
    end;
    FStatus.Caption := SRes(@SDbTestOk);
  except
    on Failure: Exception do
      FStatus.Caption := Failure.Message;
  end;
end;

procedure TDatabaseConnectionDialog.ApplyClick(Sender: TObject);
begin
  try
    var Draft := autofree ReadDraft;
    var Current := FDatabase;
    var Before := Current.Pooling;
    var After := Draft.Pooling;
    var SettingsChanged := (Current.Driver <> Draft.Driver) or (Current.URI <> Draft.URI) or
      (Current.Server <> Draft.Server) or (Current.Port <> Draft.Port) or
      (Current.DatabaseName <> Draft.DatabaseName) or (Current.UserName <> Draft.UserName) or
      (Current.Password <> Draft.Password) or (Current.Params.Text <> Draft.Params.Text) or
      (Current.Pool <> Draft.Pool) or (Before.Enabled <> After.Enabled) or
      (Before.MinPoolSize <> After.MinPoolSize) or (Before.MaxPoolSize <> After.MaxPoolSize) or
      (Before.IdleTimeoutMs <> After.IdleTimeoutMs) or (Before.AcquireTimeoutMs <> After.AcquireTimeoutMs) or
      (Before.ValidateOnAcquire <> After.ValidateOnAcquire);
    var Disconnect := Current.Connected and (SettingsChanged or FDisconnect.Checked);
    if Disconnect then
      Current.Connected := False;
    if SettingsChanged then
    begin
      Current.Driver := Draft.Driver;
      Current.URI := Draft.URI;
      Current.Server := Draft.Server;
      Current.Port := Draft.Port;
      Current.DatabaseName := Draft.DatabaseName;
      Current.UserName := Draft.UserName;
      Current.Password := Draft.Password;
      Current.Params.Assign(Draft.Params);
      if Current.Pool <> Draft.Pool then
        Current.Pool := Draft.Pool;
      Current.Pooling.Assign(Draft.Pooling);
    end;
    FChanged := SettingsChanged or Disconnect;
    ModalResult := mrOk;
  except
    on Failure: Exception do
      FStatus.Caption := Failure.Message;
  end;
end;

function EditDatabaseProperty(AComponent: TComponent): Boolean;
begin
  Result := TDatabaseConnectionDialog.Execute(AComponent as TDatabase, DesignBaseFolderOf(AComponent));
end;
{$ENDREGION}

{$REGION 'TQuerySqlEditor'}
function TStatementIdEditor.GetEditKind: TInspectorEditKind;
begin
  Result := iekComboText;
end;

procedure TStatementIdEditor.GetValues(AList: TStrings);
begin
  if not (Item.Instance is TMapper) then
    Exit;
  { an XML that does not parse gives no ids: the list is empty, the id still typed }
  for var Id in TMapper(Item.Instance).StatementIds do
    AList.Add(Id);
end;

function TQuerySqlEditor.GetAttributes: TInspectorEditorAttributes;
begin
  Result := [ieaDialog];
end;

function TQuerySqlEditor.Edit: Boolean;
begin
  Result := False;
  var Query := Item.Instance as TQuery;
  if Query = nil then
    Exit;
  Result := TQuerySqlDialog.Execute(Query, DesignBaseFolderOf(Query));
end;
{$ENDREGION}

{ the verb's SQL editor (and a double click) opens the same window }
function EditQuerySqlProperty(AComponent: TComponent): Boolean;
begin
  Result := TQuerySqlDialog.Execute(AComponent as TQuery, DesignBaseFolderOf(AComponent));
end;

{$REGION 'TQueryPreviewDialog'}
class procedure TQueryPreviewDialog.Execute(AQuery: TComponent; const ABaseFolder: string);
begin
  var Dialog := TQueryPreviewDialog.CreateNew(nil);
  try
    { CreateNew leaves the form at 96 DPI: scaled before the controls }
    Dialog.ScaleForCurrentDPI;
    Dialog.FQuery := AQuery;
    Dialog.FBaseFolder := ABaseFolder;
    Dialog.Build;
    Dialog.Run;
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

procedure TQueryPreviewDialog.Build;
begin
  var Query := FQuery as TQuery;
  Caption := SRes(@SPreviewTitle, [Query.Name]);
  Width := ScaleValue(720);
  Height := ScaleValue(580);
  Position := poScreenCenter;

  var Top := ScaleValue(12);
  for var I := 0 to Query.Params.Count - 1 do
  begin
    var Param := Query.Params[I];

    var Name := TLabel.Create(Self);
    Name.Parent := Self;
    Name.Caption := Param.Name;
    Name.SetBounds(ScaleValue(12), Top + ScaleValue(4), ScaleValue(140), ScaleValue(20));

    var Edit := TEdit.Create(Self);
    Edit.Parent := Self;
    Edit.SetBounds(ScaleValue(160), Top, ScaleValue(320), ScaleValue(26));
    Edit.Text := if Param.IsNull then '' else Param.AsString;

    FNames := FNames + [Param.Name];
    FEdits := FEdits + [Edit];
    Inc(Top, ScaleValue(32));
  end;

  var RunButton := TButton.Create(Self);
  RunButton.Parent := Self;
  RunButton.Caption := SRes(@SPreviewRun);
  RunButton.Default := True;
  RunButton.OnClick := RunClick;
  RunButton.SetBounds(ScaleValue(12), Top, ScaleValue(96), ScaleValue(30));

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.SetBounds(ScaleValue(120), Top + ScaleValue(6), ClientWidth - ScaleValue(132), ScaleValue(20));
  Inc(Top, ScaleValue(40));

  var CloseButton := TButton.Create(Self);
  CloseButton.Parent := Self;
  CloseButton.Caption := SRes(@SPreviewClose);
  CloseButton.Cancel := True;
  CloseButton.ModalResult := mrCancel;
  CloseButton.SetBounds(ClientWidth - ScaleValue(108), ClientHeight - ScaleValue(42), ScaleValue(96), ScaleValue(30));
  CloseButton.Anchors := [akRight, akBottom];

  FGrid := TGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.SetBounds(ScaleValue(12), Top, ClientWidth - ScaleValue(24), ClientHeight - Top - ScaleValue(52));
  FGrid.Anchors := [akLeft, akTop, akRight, akBottom];
  FGrid.Options := FGrid.Options + [goReadOnly] - [goIndicator];
end;

procedure TQueryPreviewDialog.RunClick(ASender: TObject);
begin
  Run;
end;

procedure TQueryPreviewDialog.Run;
begin
  var Values := TStringList.Create;
  try
    { name=value kept even when the value is empty (a null) }
    for var I := 0 to High(FNames) do
      Values.Add(FNames[I] + Values.NameValueSeparator + FEdits[I].Text);
    try
      var Preview := PreviewQueryData(FQuery, FBaseFolder, Values, PreviewRows);
      FGrid.Columns.Clear;
      for var Column in Preview.Columns do
        FGrid.Columns.AddColumn(Column, ScaleValue(120));
      FGrid.FixedRows := 0;
      FGrid.RowCount := Length(Preview.Rows);
      for var I := 0 to High(Preview.Rows) do
        for var J := 0 to High(Preview.Rows[I]) do
          FGrid.Cells[J, I] := Preview.Rows[I][J];
      FStatus.Caption := if Preview.More then SRes(@SPreviewMoreRows, [Length(Preview.Rows)])
        else SRes(@SPreviewRowCount, [Length(Preview.Rows)]);
    except
      on Failure: Exception do
      begin
        FGrid.Columns.Clear;
        FGrid.RowCount := 0;
        FStatus.Caption := Failure.Message;
      end;
    end;
  finally
    Values.Free;
  end;
end;
{$ENDREGION}

{$REGION 'TQueryPreviewEditor'}
function TQueryPreviewEditor.GetVerbCount: Integer;
begin
  Result := inherited GetVerbCount + 1 + DataSetVerbCount;
end;

function TQueryPreviewEditor.GetVerb(AIndex: Integer): string;
begin
  var Own := inherited GetVerbCount;
  if AIndex < Own then
    Result := inherited GetVerb(AIndex)
  else if AIndex = Own then
    Result := SRes(@SVerbDataPreview)
  else
    Result := DataSetVerbName(AIndex - Own - 1);
end;

function TQueryPreviewEditor.GetVerbIcon(AIndex: Integer): string;
begin
  var Own := inherited GetVerbCount;
  if AIndex < Own then
    Result := inherited GetVerbIcon(AIndex)
  else if AIndex = Own then
    Result := 'table'
  else
    Result := DataSetVerbIcon(AIndex - Own - 1);
end;

procedure TQueryPreviewEditor.ExecuteVerb(AIndex: Integer);
begin
  var Own := inherited GetVerbCount;
  if AIndex < Own then
    inherited ExecuteVerb(AIndex)
  else if AIndex = Own then
    TQueryPreviewDialog.Execute(Component, Designer.BaseFolder)
  else
    ExecuteDataSetVerb(Designer, TDataSet(Component), AIndex - Own - 1);
end;
{$ENDREGION}

var
  Strings_: array[0..38] of TResStringItem;

initialization
  Strings_[0].Res := @SVerbDataPreview; Strings_[0].Name := 'SVerbDataPreview';
  Strings_[1].Res := @SPreviewTitle; Strings_[1].Name := 'SPreviewTitle';
  Strings_[2].Res := @SPreviewRun; Strings_[2].Name := 'SPreviewRun';
  Strings_[3].Res := @SPreviewClose; Strings_[3].Name := 'SPreviewClose';
  Strings_[4].Res := @SPreviewRowCount; Strings_[4].Name := 'SPreviewRowCount';
  Strings_[5].Res := @SPreviewMoreRows; Strings_[5].Name := 'SPreviewMoreRows';
  Strings_[6].Res := @SPreviewEmptyStatement; Strings_[6].Name := 'SPreviewEmptyStatement';
  Strings_[7].Res := @SPreviewNotSelect; Strings_[7].Name := 'SPreviewNotSelect';
  Strings_[8].Res := @SPreviewOneStatement; Strings_[8].Name := 'SPreviewOneStatement';
  Strings_[9].Res := @SPreviewForbiddenWord; Strings_[9].Name := 'SPreviewForbiddenWord';
  Strings_[10].Res := @SPreviewNoDatabase; Strings_[10].Name := 'SPreviewNoDatabase';
  Strings_[11].Res := @SPreviewNoDatabaseName; Strings_[11].Name := 'SPreviewNoDatabaseName';
  Strings_[12].Res := @SPreviewNoFile; Strings_[12].Name := 'SPreviewNoFile';
  Strings_[13].Res := @SPreviewPooled; Strings_[13].Name := 'SPreviewPooled';
  Strings_[14].Res := @SSqlTitle; Strings_[14].Name := 'SSqlTitle';
  Strings_[15].Res := @SSqlGenerate; Strings_[15].Name := 'SSqlGenerate';
  Strings_[16].Res := @SSqlRun; Strings_[16].Name := 'SSqlRun';
  Strings_[17].Res := @SSqlOk; Strings_[17].Name := 'SSqlOk';
  Strings_[18].Res := @SSqlCancel; Strings_[18].Name := 'SSqlCancel';
  Strings_[19].Res := @SSqlGenerated; Strings_[19].Name := 'SSqlGenerated';
  Strings_[20].Res := @SSqlRefreshSchema; Strings_[20].Name := 'SSqlRefreshSchema';
  Strings_[21].Res := @SSqlSchemaLoaded; Strings_[21].Name := 'SSqlSchemaLoaded';
  Strings_[22].Res := @SSqlSchemaNoProvider; Strings_[22].Name := 'SSqlSchemaNoProvider';
  Strings_[23].Res := @SDbTitle; Strings_[23].Name := 'SDbTitle';
  Strings_[24].Res := @SDbConnection; Strings_[24].Name := 'SDbConnection';
  Strings_[25].Res := @SDbParameters; Strings_[25].Name := 'SDbParameters';
  Strings_[26].Res := @SDbPooling; Strings_[26].Name := 'SDbPooling';
  Strings_[27].Res := @SDbTest; Strings_[27].Name := 'SDbTest';
  Strings_[28].Res := @SDbTestOk; Strings_[28].Name := 'SDbTestOk';
  Strings_[29].Res := @SDbConnected; Strings_[29].Name := 'SDbConnected';
  Strings_[30].Res := @SDbDisconnected; Strings_[30].Name := 'SDbDisconnected';
  Strings_[31].Res := @SDbDisconnect; Strings_[31].Name := 'SDbDisconnect';
  Strings_[32].Res := @SDbBrowse; Strings_[32].Name := 'SDbBrowse';
  Strings_[33].Res := @SDbNoPool; Strings_[33].Name := 'SDbNoPool';
  Strings_[34].Res := @SDbUriHint; Strings_[34].Name := 'SDbUriHint';
  Strings_[35].Res := @SDbParamsHint; Strings_[35].Name := 'SDbParamsHint';
  Strings_[36].Res := @SDbPoolHint; Strings_[36].Name := 'SDbPoolHint';
  Strings_[37].Res := @SDbInvalidNumber; Strings_[37].Name := 'SDbInvalidNumber';
  Strings_[38].Res := @SDbInvalidPoolSize; Strings_[38].Name := 'SDbInvalidPoolSize';
  SCRegisterResStrings('Vcl.Sql.Design', Strings_);
  DataPreviewProvider := PreviewQueryData;
  DataPreviewClass := TQuery;
  RegisterPropertyDialog(TQuery, 'SQL', EditQuerySqlProperty);
  RegisterPropertyDialog(TDatabase, 'Params', EditDatabaseProperty);

finalization
  { the code and the strings live in this package: off the registries before it is unloaded }
  DataPreviewProvider := nil;
  DataPreviewClass := nil;
  UnregisterPropertyDialog(EditQuerySqlProperty);
  UnregisterPropertyDialog(EditDatabaseProperty);
  SCUnregisterResStrings(Strings_);

end.
