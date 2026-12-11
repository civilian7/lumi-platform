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
  Vcl.Designer, Vcl.Designer.Editors;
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

{ '' the statement may be previewed; else why not }
function SqlPreviewRefusal(const ASql: string): string;

{ The first AMaxRows rows of AQuery (a TQuery). ABaseFolder: where a relative SQLite file is. AValues: name=text
  for parameters, over the design's values ('' null); nil the design's. Raises what stops it. }
function PreviewQueryData(AQuery: TComponent; const ABaseFolder: string; AValues: TStrings;
  AMaxRows: Integer): TDataPreview;

implementation

{$REGION 'uses'}
uses
  System.SysUtils, System.IOUtils, System.Lang, System.UITypes,
  Data.DB, Data.Sql.Provider, Data.Sql.QueryResult,
  Data.Sql.SQLite.Api, Data.Sql.SQLite.Database, Data.Sql.SQLite.Connection,
  Vcl.Controls, Vcl.Forms, Vcl.Buttons, Vcl.Edit, Vcl.Grid, Vcl.Labels;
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

function StatementOf(AQuery: TQuery; AValues: TStrings; out AParams: TArray<TParamValue>): string;
begin
  { a mapper's statement is made from the query as it is }
  if AQuery.Mapper.Active then
    Exit(TQueryStatement(AQuery).Statement(AParams));

  var Probe := TQueryStatement.Create(nil);
  try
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
function ReadOnlySQLite(ADatabase: TDatabase; const ABaseFolder: string): IDatabaseConnection;
begin
  var Name := if ADatabase.URI <> '' then ADatabase.URI else ADatabase.DatabaseName;
  if Name = '' then
    raise EDatabaseError.Create(SRes(@SPreviewNoDatabaseName));
  if TPath.IsRelativePath(Name) and (ABaseFolder <> '') then
    Name := ExpandFileName(IncludeTrailingPathDelimiter(ABaseFolder) + Name.Replace('/', '\'));
  if not FileExists(Name) then
    raise EDatabaseError.Create(SRes(@SPreviewNoFile, [Name]));

  var Opened := TSQLiteDatabase.Create;
  try
    Opened.Open(Name, SCSQL_OPEN_READONLY);
    if ADatabase.Password <> '' then
      Opened.SetKey(ADatabase.Password);
  except
    Opened.Free;
    raise;
  end;
  Result := TSQLiteConnection.Create(Opened, True);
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

function PreviewQueryData(AQuery: TComponent; const ABaseFolder: string; AValues: TStrings;
  AMaxRows: Integer): TDataPreview;
begin
  Result := Default(TDataPreview);
  var Query := AQuery as TQuery;
  if Query.Database = nil then
    raise EDatabaseError.Create(SRes(@SPreviewNoDatabase));

  var Params: TArray<TParamValue>;
  var Sql := StatementOf(Query, AValues, Params).Trim;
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
      Connection := ReadOnlySQLite(Query.Database, ABaseFolder)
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
{$ENDREGION}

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
  Result := inherited GetVerbCount + 1;
end;

function TQueryPreviewEditor.GetVerb(AIndex: Integer): string;
begin
  Result := if AIndex < inherited GetVerbCount then inherited GetVerb(AIndex) else SRes(@SVerbDataPreview);
end;

function TQueryPreviewEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := if AIndex < inherited GetVerbCount then inherited GetVerbIcon(AIndex) else 'table';
end;

procedure TQueryPreviewEditor.ExecuteVerb(AIndex: Integer);
begin
  if AIndex < inherited GetVerbCount then
    inherited ExecuteVerb(AIndex)
  else
    TQueryPreviewDialog.Execute(Component, Designer.BaseFolder);
end;
{$ENDREGION}

var
  Strings_: array[0..13] of TResStringItem;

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
  SCRegisterResStrings('Vcl.Sql.Design', Strings_);
  DataPreviewProvider := PreviewQueryData;
  DataPreviewClass := TQuery;

finalization
  { the code and the strings live in this package: off the registries before it is unloaded }
  DataPreviewProvider := nil;
  DataPreviewClass := nil;
  SCUnregisterResStrings(Strings_);

end.
