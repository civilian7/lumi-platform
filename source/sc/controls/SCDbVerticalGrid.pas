/// <summary>
///   <c>TDataSource</c> 에 바인딩되는 세로 그리드 — 행이 필드, 열이 레코드.
/// </summary>
/// <remarks>
///   주의: 값 접근은 전부 <see cref="ISCDataCursor"/> 를 거친다. 스캔 규칙
///   (<c>DisableControls</c> · <c>RecNo</c> 복원 · 편집 중 이동 금지)이 어댑터 안에 있어
///   이 컨트롤은 축만 신경 쓰면 된다. <c>TSCDbGrid</c> 와 같은 계약을 <b>축을 뒤집어</b>
///   쓰는 것이 요점이다 — 계약이 첫 소비처에 물들지 않았다는 증거이기도 하다.
///
///   <para>레코드 <b>생성·삭제</b>는 계약에 넣지 않고 데이터셋을 직접 다룬다. 소스마다
///   의미가 너무 다르고, 이 컨트롤은 어차피 <c>TDataSource</c> 를 아는 물건이다.</para>
/// </remarks>
unit SCDbVerticalGrid;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Data.DB,
  SCDataBinding,
  SCGrid,
  SCVerticalGrid;
{$ENDREGION}

type
  TSCDbVerticalGrid = class;

  /// <summary>데이터셋 이벤트를 <see cref="TSCDbVerticalGrid"/> 로 위임하는 내부 링크.</summary>
  TSCDbVertGridDataLink = class(TDataLink)
  strict private
    FGrid: TSCDbVerticalGrid;
  protected
    procedure ActiveChanged; override;
    procedure DataSetChanged; override;
    procedure DataSetScrolled(ADistance: Integer); override;
    procedure LayoutChanged; override;
    procedure RecordChanged(AField: TField); override;
  public
    /// <summary>링크를 만든다.</summary>
    /// <param name="AGrid">통지를 받을 그리드.</param>
    constructor Create(AGrid: TSCDbVerticalGrid);
  end;

  /// <summary>데이터셋에 바인딩되는 세로 그리드.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbVerticalGrid = class(TSCVerticalGrid)
  strict private
    FAutoRows: Boolean;
    FCursor: ISCDataCursor;
    /// 커서가 만들어질 때의 데이터셋(바뀌면 커서를 다시 만든다)
    FCursorDataSet: TDataSet;
    FDataLink: TSCDbVertGridDataLink;
    /// <summary>
    ///   셀을 읽으려고 커서를 옮기는 중인지.
    /// </summary>
    /// <remarks>
    ///   주의: <b>재도색 루프를 끊는 가드다.</b> <c>EndScan</c> 의 <c>EnableControls</c> 가
    ///   데이터셋 변경 통지를 쏘고, 그것을 그대로 <c>Invalidate</c> 하면 페인트가 다음
    ///   페인트를 예약해 화면이 멈추지 않고 다시 그려진다. 스캔 중에 들어오는 통지는
    ///   <b>이 컨트롤 자신이 만든 것</b>이라 무시해도 된다.
    /// </remarks>
    FReadingCells: Boolean;
    procedure AutoCreateRows;
    /// <summary>현재 데이터셋에 대한 커서. 없으면 nil.</summary>
    function  Cursor: ISCDataCursor;
    /// <summary>행의 <c>DataField</c> 에 대응하는 커서 필드 인덱스. 없으면 -1.</summary>
    function  FieldIndexOfRow(ARow: Integer): Integer;
    function  GetDataSource: TDataSource;
    /// <summary>다중 모드의 값 열 개수를 데이터셋 레코드 수에 맞춘다.</summary>
    procedure RefreshRecordCount;
    procedure ReleaseCursor;
    procedure SetDataSource(AValue: TDataSource);
  protected
    procedure DataLinkActiveChanged; virtual;
    procedure DataLinkChanged; virtual;
    procedure DataLinkLayoutChanged; virtual;
    procedure DataLinkRecordChanged(AField: TField); virtual;
    procedure DataLinkScrolled; virtual;

    function  GetCellText(ARow, ARecord: Integer): string; override;
    procedure SetCellText(ARow, ARecord: Integer; const AText: string); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    /// <summary>
    ///   한 번의 그리기를 <b>하나의 스캔 구간</b>으로 묶는다.
    /// </summary>
    /// <remarks>
    ///   주의: 스캔은 페인트 진입/이탈에 건다 — 셀마다 걸면 열고 닫기만 반복해 의미가 없다.
    ///   보이는 셀을 훑는 동안 커서가 옮겨 다니지만 이탈 시점에 원래 위치로 돌아온다.
    /// </remarks>
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    /// <summary>바인딩할 <c>TDataSource</c>. 설정하면 필드가 행으로 자동 생성됩니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
  end;

implementation

{$REGION 'uses'}
uses
  SCDataSetBinding,
  SCDbMapping,
  SCLog;
{$ENDREGION}

{$REGION 'TSCDbVertGridDataLink'}

constructor TSCDbVertGridDataLink.Create(AGrid: TSCDbVerticalGrid);
begin
  inherited Create;

  FGrid := AGrid;
end;

procedure TSCDbVertGridDataLink.ActiveChanged;
begin
  FGrid.DataLinkActiveChanged;
end;

procedure TSCDbVertGridDataLink.DataSetChanged;
begin
  if SCIsScanEcho(DataSet) then
  begin
    Exit;
  end;

  FGrid.DataLinkChanged;
end;

procedure TSCDbVertGridDataLink.DataSetScrolled(ADistance: Integer);
begin
  FGrid.DataLinkScrolled;
end;

procedure TSCDbVertGridDataLink.LayoutChanged;
begin
  FGrid.DataLinkLayoutChanged;
end;

procedure TSCDbVertGridDataLink.RecordChanged(AField: TField);
begin
  FGrid.DataLinkRecordChanged(AField);
end;

{$ENDREGION}

{$REGION 'TSCDbVerticalGrid'}

constructor TSCDbVerticalGrid.Create(AOwner: TComponent);
begin
  inherited;

  FDataLink := TSCDbVertGridDataLink.Create(Self);
end;

destructor TSCDbVerticalGrid.Destroy;
begin
  { 커서를 먼저 놓는다 — 링크가 사라진 뒤에 커서가 데이터셋을 만지는 일이 없게. }
  ReleaseCursor;

  FreeAndNil(FDataLink);

  inherited;
end;

procedure TSCDbVerticalGrid.ReleaseCursor;
begin
  FCursor := nil;
  FCursorDataSet := nil;
end;

function TSCDbVerticalGrid.Cursor: ISCDataCursor;
begin
  var LDs := FDataLink.DataSet;
  if (LDs = nil) or not FDataLink.Active then
  begin
    Exit(nil);
  end;

  { 같은 DataSource 라도 DataSet 이 갈릴 수 있다 — 어댑터는 생성 시점의 데이터셋을
    붙들고 있으므로 바뀌었으면 새로 만든다. }
  if (FCursor = nil) or (FCursorDataSet <> LDs) then
  begin
    FCursor := TSCDataSetCursor.Create(LDs);
    FCursorDataSet := LDs;
  end;

  Result := FCursor;
end;

function TSCDbVerticalGrid.FieldIndexOfRow(ARow: Integer): Integer;
begin
  Result := -1;

  var LRow := RowAt(ARow);
  if (LRow = nil) or (LRow.DataField = '') then
  begin
    Exit;
  end;

  var LCursor := Cursor;
  if LCursor = nil then
  begin
    Exit;
  end;

  Result := LCursor.IndexOfField(LRow.DataField);
end;

procedure TSCDbVerticalGrid.AutoCreateRows;
begin
  var LDs := FDataLink.DataSet;
  if LDs = nil then
  begin
    Exit;
  end;

  // 사용자가 직접 정의한 행(자동생성 아님)이 있으면 건드리지 않는다.
  if (Rows.Count > 0) and not FAutoRows then
  begin
    Exit;
  end;

  Rows.Clear;
  FAutoRows := True;

  for var I := 0 to LDs.FieldCount - 1 do
  begin
    var LField := LDs.Fields[I];
    if not LField.Visible then
    begin
      Continue;
    end;

    var LRow := Rows.AddRow(LField.DisplayLabel, LField.FieldName);
    LRow.ReadOnly := LField.ReadOnly;

    var LColumnType: TSCColumnType;
    var LEditorKind: TSCEditorKind;
    MapFieldToEditor(LField, LColumnType, LEditorKind);
    LRow.ColumnType := LColumnType;
    LRow.EditorKind := LEditorKind;

    if LField.EditMask <> '' then
    begin
      LRow.EditMask := LField.EditMask;
    end;

    if (LField is TNumericField) and (TNumericField(LField).DisplayFormat <> '') then
    begin
      LRow.DisplayFormat := TNumericField(LField).DisplayFormat;
    end
    else
    if (LField is TDateTimeField) and (TDateTimeField(LField).DisplayFormat <> '') then
    begin
      LRow.DisplayFormat := TDateTimeField(LField).DisplayFormat;
    end;
  end;
end;

procedure TSCDbVerticalGrid.RefreshRecordCount;
begin
  { 단일 모드는 값 열이 언제나 하나다 — 레코드 수를 따라갈 이유가 없다. }
  if LayoutStyle = vlsSingleRecord then
  begin
    Exit;
  end;

  var LCursor := Cursor;
  if LCursor = nil then
  begin
    RecordCount := 0;

    Exit;
  end;

  RecordCount := LCursor.RecordCount;
end;

function TSCDbVerticalGrid.GetCellText(ARow, ARecord: Integer): string;
begin
  var LCursor := Cursor;
  if LCursor = nil then
  begin
    { 데이터셋이 없으면 수동/가상 모드로 동작한다 — 디자인타임에도 모양을 볼 수 있어야 한다. }
    Exit(inherited GetCellText(ARow, ARecord));
  end;

  Result := '';

  var LFieldIndex := FieldIndexOfRow(ARow);
  if LFieldIndex < 0 then
  begin
    Exit;
  end;

  { 단일 모드는 언제나 현재 레코드를 본다. }
  if LayoutStyle = vlsSingleRecord then
  begin
    Exit(LCursor.GetAsString(LFieldIndex));
  end;

  if (ARecord < 0) or (ARecord >= LCursor.RecordCount) then
  begin
    Exit;
  end;

  { 주의: 편집·삽입 중인 <b>현재</b> 레코드는 이동 없이 라이브 값에서 읽는다. 사용자가 친 값은
    아직 확정되지 않아 임의 행 접근으로는 보이지 않는다. }
  if (LCursor.State in [dstEdit, dstInsert]) and (LCursor.RecNo = ARecord) then
  begin
    Exit(LCursor.GetAsString(LFieldIndex));
  end;

  { 페인트 중이면 바깥 스캔이 이미 열려 있어 여기 호출은 카운트만 올린다. 페인트 밖
    (편집기 시작 등)에서 들어온 경우에만 실제로 열고 닫힌다.
    주의: 위험한 이동(편집 중 다른 레코드)은 어댑터가 거부하므로 여기서 상태를 다시 보지 않는다. }
  LCursor.BeginScan;
  try
    Result := LCursor.GetAsStringAt(ARecord, LFieldIndex);
  finally
    LCursor.EndScan;
  end;
end;

procedure TSCDbVerticalGrid.SetCellText(ARow, ARecord: Integer; const AText: string);
begin
  var LCursor := Cursor;
  if LCursor = nil then
  begin
    inherited SetCellText(ARow, ARecord, AText);

    Exit;
  end;

  if ReadOnly then
  begin
    Exit;
  end;

  var LRow := RowAt(ARow);
  if (LRow = nil) or LRow.ReadOnly then
  begin
    Exit;
  end;

  var LFieldIndex := FieldIndexOfRow(ARow);
  if LFieldIndex < 0 then
  begin
    Exit;
  end;

  { 단일 모드에서 고칠 대상은 화면에 보이는 그 레코드 — 곧 현재 레코드다. }
  var LTarget := ARecord;
  if LayoutStyle = vlsSingleRecord then
  begin
    LTarget := LCursor.RecNo;
  end;

  { 주의: 셀마다 새 바인딩을 만든다 — 하나를 캐시해 대상만 갈아 끼우면 들고 있던 참조가
    조용히 다른 셀을 가리킨다. 쓰기는 사용자가 셀을 확정할 때 한 번이라 부담이 없다. }
  var LBinding := LCursor.BindFieldAt(LTarget, LFieldIndex);
  if not LBinding.BeginEdit then
  begin
    { 계산·조회 필드나 읽기전용 소스 — 조용히 삼키면 "입력이 사라지는" 것으로 보인다. }
    TSCLog.Instance.Warn(System.SysUtils.Format('셀을 편집할 수 없어 입력을 버렸다: %s (레코드 %d)',
      [LRow.DataField, LTarget]), 'DBVGRID');

    Exit;
  end;

  try
    AssignBindingFromText(LBinding, LRow.ColumnType, AText, FormatSettings);

    { 값은 이미 레코드에 들어갔다. 여기서 Post 하지 않는 것이 요점 — 행을 옮길 때마다
      확정되면 여러 필드를 채우는 삽입 레코드가 첫 입력만으로 나간다. }
    LBinding.CommitRecord;
  except
    on E: Exception do
    begin
      TSCLog.Instance.Error(System.SysUtils.Format('셀 편집 반영 실패: %s = "%s" (%s: %s)',
        [LRow.DataField, AText, E.ClassName, E.Message]), 'DBVGRID');
      raise;
    end;
  end;
end;

procedure TSCDbVerticalGrid.Paint;
begin
  var LCursor := Cursor;
  if LCursor = nil then
  begin
    inherited;

    Exit;
  end;

  var LWasReading := FReadingCells;

  FReadingCells := True;
  LCursor.BeginScan;
  try
    inherited;
  finally
    LCursor.EndScan;
    FReadingCells := LWasReading;
  end;
end;

procedure TSCDbVerticalGrid.DataLinkActiveChanged;
begin
  if FDataLink.Active then
  begin
    AutoCreateRows;
  end
  else
  begin
    { 닫힌 데이터셋을 붙든 커서를 남겨 두지 않는다. }
    ReleaseCursor;

    if FAutoRows then
    begin
      Rows.Clear;
      FAutoRows := False;
    end;
  end;

  RefreshRecordCount;
  Invalidate;
end;

procedure TSCDbVerticalGrid.DataLinkChanged;
begin
  if FReadingCells then
  begin
    Exit;
  end;

  RefreshRecordCount;
  Invalidate;
end;

procedure TSCDbVerticalGrid.DataLinkLayoutChanged;
begin
  if FReadingCells then
  begin
    Exit;
  end;

  if FDataLink.Active then
  begin
    AutoCreateRows;
  end;

  RefreshRecordCount;
  Invalidate;
end;

procedure TSCDbVerticalGrid.DataLinkRecordChanged(AField: TField);
begin
  if FReadingCells then
  begin
    Exit;
  end;

  Invalidate;
end;

procedure TSCDbVerticalGrid.DataLinkScrolled;
begin
  if FReadingCells then
  begin
    Exit;
  end;

  { 단일 모드는 현재 레코드가 곧 화면 내용이라 이동만으로 전부 다시 그려야 한다. }
  Invalidate;
end;

procedure TSCDbVerticalGrid.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  if (AOperation = opRemove) and (FDataLink <> nil) and (AComponent = DataSource) then
  begin
    DataSource := nil;
  end;
end;

function TSCDbVerticalGrid.GetDataSource: TDataSource;
begin
  Result := FDataLink.DataSource;
end;

procedure TSCDbVerticalGrid.SetDataSource(AValue: TDataSource);
begin
  { 소스가 갈리면 커서를 먼저 놓는다 — 어댑터가 옛 데이터셋을 붙들고 있게 두지 않는다. }
  ReleaseCursor;

  FDataLink.DataSource := AValue;

  if AValue <> nil then
  begin
    AValue.FreeNotification(Self);
  end;

  RefreshRecordCount;
  Invalidate;
end;

{$ENDREGION}

end.
