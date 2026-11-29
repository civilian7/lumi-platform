/// <summary>
///   TSCTreeList 에 TDataSource 바인딩을 추가한 data-aware 트리 리스트.
///   데이터셋을 훑어 노드 트리를 구축(자기참조 기본, 레벨 옵션)하고 각 노드에
///   레코드 위치(RecNo)를 보유해 셀을 읽는다. (v1은 읽기 전용 — 편집/삭제는 후속 작업)
/// </summary>
unit SCDbTreeList;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Variants,
  System.Generics.Collections,
  Winapi.Windows,
  Vcl.Controls,
  Data.DB,
  SCGrid,
  SCTreeList;
{$ENDREGION}

type
  TSCDbTreeList = class;

  /// <summary>계층 판별 방식.</summary>
  TSCTreeListHierarchyMode = (
    hmSelfRef,   // KeyField/ParentField 자기참조
    hmLevel      // LevelField 깊이 기반(데이터셋 순서 신뢰)
  );

  /// <summary>data-aware 트리 리스트 동작 옵션.</summary>
  TSCDbTreeListOption = (
    dtEditing,
    dtConfirmDelete
  );
  /// <summary><see cref="TSCDbTreeListOption"/> 의 집합.</summary>
  TSCDbTreeListOptions = set of TSCDbTreeListOption;

  /// <summary>데이터셋 이벤트를 TSCDbTreeList 로 위임하는 내부 TDataLink.</summary>
  TSCDbTreeListDataLink = class(TDataLink)
  strict private
    FTreeList: TSCDbTreeList;
  protected
    procedure ActiveChanged; override;
    procedure DataSetChanged; override;
    procedure DataSetScrolled(ADistance: Integer); override;
    procedure LayoutChanged; override;
  public
    constructor Create(ATreeList: TSCDbTreeList);
  end;

  /// <summary>TDataSource 바인딩 data-aware 트리 리스트.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbTreeList = class(TSCTreeList)
  strict private
    FAutoColumns: Boolean;
    { 마지막 구축 때의 레코드 수(-1 = 구축 안 됨) — 달라지면 추가·삭제·필터로 구조가 바뀐 것이다. }
    FBuiltCount: Integer;
    FDataLink: TSCDbTreeListDataLink;
    FHierarchyMode: TSCTreeListHierarchyMode;
    FKeyField: string;
    FLevelField: string;
    FNodeKeys: TDictionary<TSCTreeListNode, string>;   // 노드 → KeyField 값(재구축 시 상태 복원의 열쇠)
    FOptions: TSCDbTreeListOptions;
    FParentField: string;
    FRootValue: Variant;
    /// <summary>노드 하나를 만들어 Tag(RecNo)와 키(FNodeKeys)를 적는다.</summary>
    function  AddNodeWithValues(AParent: TSCTreeListNode; const AValues: TArray<string>; ARecNo: Integer;
      AHasKey: Boolean; const ANodeKey: string): TSCTreeListNode;
    /// <summary>모든 노드를 전위 순서로 모은다 — 재귀가 아니라 깊은 사슬에서도 스택이 넘치지 않는다.</summary>
    function  AllNodes: TArray<TSCTreeListNode>;
    procedure AssignFieldFromText(AField: TField; AColumnType: TSCColumnType; const AText: string);
    procedure AutoCreateColumns;
    procedure BuildTree;
    /// <summary>데이터셋 커서를 그 노드의 레코드로 옮긴다. 찾지 못하면 False.</summary>
    function  SeekNodeRecord(ANode: TSCTreeListNode): Boolean;
    procedure BuildTreeLevel;
    procedure BuildTreeSelfRef;
    /// <summary>펼쳐진(자식이 있는) 노드의 <see cref="KeyField"/> 값을 모은다.</summary>
    function  CaptureExpandedKeys: TArray<string>;
    /// <summary>현재 트리에서 체크(또는 선택)된 노드의 <see cref="KeyField"/> 값을 모은다.</summary>
    /// <param name="AChecked">True=체크된 노드, False=선택된 노드.</param>
    /// <returns>키 값 배열. 키 필드가 없거나 해당 노드가 없으면 빈 배열.</returns>
    function  CaptureKeys(AChecked: Boolean): TArray<string>;

    function  GetDataSource: TDataSource;
    /// <summary>현재 레코드의 컬럼별 표시 글자를 미리 찾아 둔 필드에서 읽는다.</summary>
    function  ReadRowValues(const AFields: TArray<TField>): TArray<string>;
    /// <summary>현재 레코드의 노드 셀을 라이브 필드 값으로 고쳐 쓴다. 커서는 옮기지 않는다.</summary>
    procedure RefreshCurrentNode;
    /// <summary>컬럼마다 DataField 에 해당하는 필드를 한 번 찾는다(없으면 nil).</summary>
    function  ResolveColumnFields: TArray<TField>;
    /// <summary>재구축이 끝난 트리에 <see cref="CaptureKeys"/> 로 떠 둔 체크·선택을 되돌린다.</summary>
    procedure RestoreKeys(const ACheckedKeys, ASelectedKeys, AExpandedKeys: TArray<string>);
    procedure SetDataSource(AValue: TDataSource);
    function  IsRootValueStored: Boolean;
    procedure SetKeyField(const AValue: string);
    procedure SetLevelField(const AValue: string);
    procedure SetParentField(const AValue: string);
  protected
    procedure DataLinkActiveChanged; virtual;
    procedure DataLinkChanged; virtual;
    procedure DataLinkLayoutChanged; virtual;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    function  ReadCell(ANode: TSCTreeListNode; ACol: Integer): string; override;
    procedure WriteCell(ANode: TSCTreeListNode; ACol: Integer; const AText: string); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>
    ///   체크된 노드의 <see cref="KeyField"/> 값 목록.
    /// </summary>
    /// <returns>키 값 배열. 체크된 것이 없거나 키 필드가 비어 있으면 빈 배열.</returns>
    /// <remarks>
    ///   주의: <c>hmLevel</c> 모드에는 키 필드가 없어 <b>늘 빈 배열</b>이다. 그 모드에서는
    ///   데이터셋이 갱신될 때 체크 상태도 보존되지 않는다(노드를 다시 만들면서 어느 레코드가
    ///   어느 노드였는지 알 방법이 없다) — 체크를 쓸 거면 <c>hmSelfRef</c> 로 둔다.
    /// </remarks>
    function  CheckedKeys: TArray<string>;
  published
    /// <summary>바인딩할 TDataSource.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>고유 키 필드명(hmSelfRef).</summary>
    property KeyField: string read FKeyField write SetKeyField;
    /// <summary>부모 키 필드명(hmSelfRef).</summary>
    property ParentField: string read FParentField write SetParentField;
    /// <summary>최상위 노드로 취급할 부모값(기본 Null).</summary>
    property RootValue: Variant read FRootValue write FRootValue stored IsRootValueStored;
    /// <summary>깊이 필드명(hmLevel).</summary>
    property LevelField: string read FLevelField write SetLevelField;
    /// <summary>계층 판별 방식.</summary>
    property HierarchyMode: TSCTreeListHierarchyMode read FHierarchyMode write FHierarchyMode default hmSelfRef;
    /// <summary>data-aware 동작 옵션(상속 Options 렌더 옵션과 이름 충돌 회피).</summary>
    property DbOptions: TSCDbTreeListOptions read FOptions write FOptions default [dtEditing, dtConfirmDelete];
  end;

implementation

{$REGION 'uses'}
uses
  SCDataSetBinding,
  SCGlyphs,   // cgsChecked — 노드 체크 상태 판정(TSCCheckGlyphState)
  SCLang,
  SCLog;
{$ENDREGION}

{$REGION 'field mapping'}

// 필드 타입 → 컬럼 타입/에디터 종류 매핑(자립 구현 — db 패키지 비의존, SCDbGrid.pas 와 동일).
procedure MapFieldToColumn(const AField: TField; const AColumn: TSCGridColumn);
begin
  case AField.DataType of
    ftShortint, ftByte, ftSmallint, ftWord, ftInteger, ftLongWord, ftLargeint:
      begin
        AColumn.ColumnType := ctNumber;
        AColumn.EditorKind := ekSpin;
      end;

    ftSingle, ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended:
      begin
        AColumn.ColumnType := ctNumber;
        AColumn.EditorKind := ekText;
      end;

    ftBoolean:
      begin
        AColumn.ColumnType := ctBoolean;
        AColumn.EditorKind := ekCheckBox;
      end;

    ftDate, ftTime, ftDateTime, ftTimeStamp:
      begin
        AColumn.ColumnType := ctDate;
        AColumn.EditorKind := ekDate;
      end;

    ftBlob, ftGraphic:
      begin
        AColumn.ColumnType := ctBlob;
        AColumn.EditorKind := ekImage;
      end;
  else
    begin
      AColumn.ColumnType := ctText;
      AColumn.EditorKind := ekText;
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbTreeListDataLink'}

constructor TSCDbTreeListDataLink.Create(ATreeList: TSCDbTreeList);
begin
  inherited Create;

  FTreeList := ATreeList;
end;

procedure TSCDbTreeListDataLink.ActiveChanged;
begin
  FTreeList.DataLinkActiveChanged;
end;

procedure TSCDbTreeListDataLink.DataSetChanged;
begin
  if SCIsScanEcho(DataSet) then
  begin
    Exit;
  end;

  FTreeList.DataLinkChanged;
end;

procedure TSCDbTreeListDataLink.DataSetScrolled(ADistance: Integer);
begin
  // 주의: 조상은 스크롤을 DataSetChanged 로 넘긴다 — 트리는 현재 레코드를 표시하지 않으므로
  //   커서가 움직였다고 다시 읽거나 그릴 것이 없다. 다른 그리드가 스크롤할 때마다 트리 전체를 그렸다.
end;

procedure TSCDbTreeListDataLink.LayoutChanged;
begin
  FTreeList.DataLinkLayoutChanged;
end;

{$ENDREGION}

{$REGION 'TSCDbTreeList'}

constructor TSCDbTreeList.Create(AOwner: TComponent);
begin
  inherited;

  FHierarchyMode := hmSelfRef;
  FOptions := [dtEditing, dtConfirmDelete];
  FRootValue := Null;
  FBuiltCount := -1;
  FNodeKeys := TDictionary<TSCTreeListNode, string>.Create;

  FDataLink := TSCDbTreeListDataLink.Create(Self);
end;

destructor TSCDbTreeList.Destroy;
begin
  FreeAndNil(FDataLink);
  FreeAndNil(FNodeKeys);

  inherited;
end;

function TSCDbTreeList.AddNodeWithValues(AParent: TSCTreeListNode; const AValues: TArray<string>;
  ARecNo: Integer; AHasKey: Boolean; const ANodeKey: string): TSCTreeListNode;
begin
  if AParent = nil then
  begin
    Result := Nodes.Add(AValues);
  end
  else
  begin
    Result := AParent.AddChild(AValues);
  end;

  Result.Tag := ARecNo;

  { 노드의 <b>정체</b>를 키 값으로 적어 둔다 — Tag(RecNo)는 레코드가 추가·삭제되면 다른
    레코드를 가리키므로 재구축 후 체크·선택을 되돌리는 근거로 쓸 수 없다. }
  if AHasKey then
  begin
    FNodeKeys.AddOrSetValue(Result, ANodeKey);
  end;
end;

function TSCDbTreeList.AllNodes: TArray<TSCTreeListNode>;
begin
  var LResult := TList<TSCTreeListNode>.Create;
  var LStack := TList<TSCTreeListNode>.Create;
  try
    for var I := Nodes.Roots.Count - 1 downto 0 do
    begin
      LStack.Add(Nodes.Roots[I]);
    end;

    while LStack.Count > 0 do
    begin
      var LNode := LStack.Last;
      LStack.Delete(LStack.Count - 1);
      LResult.Add(LNode);
      for var I := LNode.Children.Count - 1 downto 0 do
      begin
        LStack.Add(LNode.Children[I]);
      end;
    end;

    Result := LResult.ToArray;
  finally
    LStack.Free;
    LResult.Free;
  end;
end;

function TSCDbTreeList.ResolveColumnFields: TArray<TField>;
begin
  var LDs := FDataLink.DataSet;
  SetLength(Result, Columns.Count);
  for var I := 0 to Columns.Count - 1 do
  begin
    var LFld := Columns[I].DataField;
    if LFld <> '' then
    begin
      Result[I] := LDs.FindField(LFld);
    end;
  end;
end;

function TSCDbTreeList.ReadRowValues(const AFields: TArray<TField>): TArray<string>;
begin
  SetLength(Result, Length(AFields));
  for var I := 0 to High(AFields) do
  begin
    if AFields[I] <> nil then
    begin
      Result[I] := AFields[I].DisplayText;
    end;
  end;
end;

function TSCDbTreeList.CaptureKeys(AChecked: Boolean): TArray<string>;
begin
  Result := nil;
  if FNodeKeys.Count = 0 then
  begin
    Exit;
  end;

  var LResult := TList<string>.Create;
  try
    for var LNode in AllNodes do
    begin
      var LWanted: Boolean;
      if AChecked then
      begin
        LWanted := LNode.CheckState = cgsChecked;
      end
      else
      begin
        LWanted := LNode.Selected;
      end;

      var LKey: string;
      if LWanted and FNodeKeys.TryGetValue(LNode, LKey) then
      begin
        LResult.Add(LKey);
      end;
    end;

    Result := LResult.ToArray;
  finally
    LResult.Free;
  end;
end;

function TSCDbTreeList.CaptureExpandedKeys: TArray<string>;
begin
  Result := nil;
  if FNodeKeys.Count = 0 then
  begin
    Exit;
  end;

  var LResult := TList<string>.Create;
  try
    for var LNode in AllNodes do
    begin
      var LKey: string;
      if LNode.Expanded and LNode.HasChildren and FNodeKeys.TryGetValue(LNode, LKey) then
      begin
        LResult.Add(LKey);
      end;
    end;

    Result := LResult.ToArray;
  finally
    LResult.Free;
  end;
end;

function TSCDbTreeList.CheckedKeys: TArray<string>;
begin
  Result := CaptureKeys(True);
end;

procedure TSCDbTreeList.RestoreKeys(const ACheckedKeys, ASelectedKeys, AExpandedKeys: TArray<string>);
begin
  if (Length(ACheckedKeys) = 0) and (Length(ASelectedKeys) = 0) and (Length(AExpandedKeys) = 0) then
  begin
    Exit;
  end;

  var LChecked := TDictionary<string, Boolean>.Create;
  var LSelected := TDictionary<string, Boolean>.Create;
  var LExpanded := TDictionary<string, Boolean>.Create;
  // 주의: 펼침은 노드마다 가시 목록을 다시 짓는다 — 묶지 않으면 펼친 노드 수 × 전체 노드가 된다.
  BeginUpdate;
  try
    for var LKey in ACheckedKeys do
    begin
      LChecked.AddOrSetValue(LKey, True);
    end;

    for var LKey in ASelectedKeys do
    begin
      LSelected.AddOrSetValue(LKey, True);
    end;

    for var LKey in AExpandedKeys do
    begin
      LExpanded.AddOrSetValue(LKey, True);
    end;

    for var LNode in AllNodes do
    begin
      var LKey: string;
      if FNodeKeys.TryGetValue(LNode, LKey) then
      begin
        if LChecked.ContainsKey(LKey) then
        begin
          { 잎만 세운다 — 부모는 자손 집계라 자식이 서면 따라 선다. 부모에 먼저 쓰면
            그 시점에 아직 서지 않은 자식까지 덮어써 체크가 번진다. }
          if not LNode.HasChildren then
          begin
            LNode.Checked := True;
          end;
        end;

        LNode.Selected := LSelected.ContainsKey(LKey);

        if LNode.HasChildren and LExpanded.ContainsKey(LKey) then
        begin
          LNode.Expanded := True;
        end;
      end;
    end;
  finally
    EndUpdate;
    LExpanded.Free;
    LSelected.Free;
    LChecked.Free;
  end;

  { 노드에 되돌린 선택을 화면(그리드의 행 선택 집합)에도 반영한다 — 재구축 중에 돌아간
    RebuildVisible 은 아직 복원 전의 상태(전부 해제)를 보고 갔다. }
  if MultiSelect then
  begin
    for var I := 0 to RowCount - 1 do
    begin
      var LNode := VisibleNode(I);
      SetRowSelected(I, Assigned(LNode) and LNode.Selected);
    end;
  end;

  Invalidate;
end;

procedure TSCDbTreeList.AssignFieldFromText(AField: TField; AColumnType: TSCColumnType; const AText: string);
begin
  // ctBoolean 은 빈값을 NULL 이 아니라 False 로 저장(체크박스 미체크 = False).
  if AColumnType = ctBoolean then
  begin
    SCFieldSetBoolean(AField, SameText(AText, 'True') or (AText = '1') or SameText(AText, 'Y'));
    Exit;
  end;

  if AText = '' then
  begin
    AField.Clear;
    Exit;
  end;

  case AColumnType of
    ctNumber:
    begin
      AField.AsFloat := StrToFloat(AText, FormatSettings);
    end;

    ctDate:
    begin
      AField.AsDateTime := StrToDateTime(AText, FormatSettings);
    end;
  else
    begin
      AField.AsString := AText;
    end;
  end;
end;

procedure TSCDbTreeList.AutoCreateColumns;
begin
  var LDs := FDataLink.DataSet;
  if LDs = nil then
  begin
    Exit;
  end;

  // 사용자가 직접 정의한 컬럼(자동생성 아님)이 있으면 건드리지 않는다.
  if (Columns.Count > 0) and (not FAutoColumns) then
  begin
    Exit;
  end;

  // 이전 자동생성분은 비우고 현재 필드로 재생성한다.
  Columns.Clear;
  FAutoColumns := True;

  for var I := 0 to LDs.FieldCount - 1 do
  begin
    var LField := LDs.Fields[I];
    if not LField.Visible then
    begin
      Continue;
    end;

    var LCol := Columns.AddColumn(LField.DisplayLabel, LField.DisplayWidth * 8 + 16);
    LCol.DataField := LField.FieldName;
    LCol.ReadOnly := LField.ReadOnly;
    MapFieldToColumn(LField, LCol);

    // 필드 마스크/서식을 컬럼에 반영(에디터·표시에 사용됨).
    if LField.EditMask <> '' then
    begin
      LCol.EditMask := LField.EditMask;
    end;

    if (LField is TNumericField) and (TNumericField(LField).DisplayFormat <> '') then
    begin
      LCol.DisplayFormat := TNumericField(LField).DisplayFormat;
    end
    else
    if (LField is TDateTimeField) and (TDateTimeField(LField).DisplayFormat <> '') then
    begin
      LCol.DisplayFormat := TDateTimeField(LField).DisplayFormat;
    end;
  end;
end;

procedure TSCDbTreeList.BuildTree;
begin
  FBuiltCount := -1;

  { 주의: 데이터셋이 바뀔 때마다 노드를 <b>통째로 다시 만든다</b> — 그대로 두면 사용자가 켠
    체크와 다중 선택이 매번 조용히 사라진다(레코드는 그대로인데 화면만 초기화되므로 버그로
    보이지도 않는다). 노드가 파괴되기 전에 <b>키 값</b>으로 떠 두고, 새 노드에 되돌린다.
    주의: 캡처는 반드시 FNodeKeys 를 비우기 <b>전에</b> — 비운 뒤에는 어느 노드가 어느 레코드였는지
    알 수 없다. }
  var LCheckedKeys := CaptureKeys(True);
  var LSelectedKeys := CaptureKeys(False);
  // 추가·삭제·필터로 다시 지을 때 펼쳐 둔 가지가 접히지 않게 한다.
  var LExpandedKeys := CaptureExpandedKeys;

  { 아래 경로들이 노드를 해제한다 — 해제된 포인터를 키로 든 항목을 남기지 않는다. }
  FNodeKeys.Clear;

  var LDs := FDataLink.DataSet;
  if (LDs = nil) or (not LDs.Active) then
  begin
    Nodes.Clear;
    Exit;
  end;

  // 모드별 필수 필드명이 아직 설정되지 않았으면(디자인타임 배선 도중 등) 구축을 시도하지 않는다.
  // 설정 미완료는 정상 상태이므로 별도 로깅 없이 조용히 스킵한다.
  if FHierarchyMode = hmLevel then
  begin
    if FLevelField = '' then
    begin
      Nodes.Clear;
      Exit;
    end;
  end
  else
  begin
    if (FKeyField = '') or (FParentField = '') then
    begin
      Nodes.Clear;
      Exit;
    end;
  end;

  LDs.DisableControls;
  try
    var LBm := LDs.GetBookmark;
    try
      if FHierarchyMode = hmLevel then
      begin
        BuildTreeLevel;
      end
      else
      begin
        BuildTreeSelfRef;
      end;

      { EnableControls 가 곧바로 DataSetChanged 를 보낸다 — 그 전에 적어 둬야 재구축이 되풀이되지 않는다. }
      FBuiltCount := LDs.RecordCount;
    finally
      if LDs.BookmarkValid(LBm) then
      begin
        LDs.GotoBookmark(LBm);
      end;

      LDs.FreeBookmark(LBm);
    end;
  finally
    LDs.EnableControls;
  end;

  { 새 노드가 다 만들어진 뒤에 되돌린다(FNodeKeys 가 다시 채워져 있어야 짝을 찾는다). }
  RestoreKeys(LCheckedKeys, LSelectedKeys, LExpandedKeys);
end;

procedure TSCDbTreeList.BuildTreeLevel;
begin
  var LDs := FDataLink.DataSet;

  // 필드가 없으면(오타 등) 예외 대신 경고 로그 후 조용히 종료한다.
  var LLevelFld := LDs.FindField(FLevelField);
  if LLevelFld = nil then
  begin
    TSCLog.Instance.Warn(Format('트리 구축: 필드 %s 를 찾을 수 없음', [FLevelField]), 'TreeList');
    Nodes.Clear;
    Exit;
  end;

  // 컬럼·키 필드는 레코드마다가 아니라 한 번만 찾는다.
  var LFields := ResolveColumnFields;
  var LKeyFld: TField := nil;
  if FKeyField <> '' then
  begin
    LKeyFld := LDs.FindField(FKeyField);
  end;

  var LStack := TList<TSCTreeListNode>.Create;   // index = level
  try
    BeginUpdate;
    try
      Nodes.Clear;
      LStack.Clear;

      LDs.First;
      while not LDs.Eof do
      begin
        var LLevel := LLevelFld.AsInteger;
        if LLevel < 0 then
        begin
          LLevel := 0;
        end;

        var LParent: TSCTreeListNode := nil;
        if (LLevel > 0) and (LLevel - 1 < LStack.Count) then
        begin
          LParent := LStack[LLevel - 1];
        end;

        var LNodeKey := '';
        if LKeyFld <> nil then
        begin
          LNodeKey := LKeyFld.AsString;
        end;

        var LNode := AddNodeWithValues(LParent, ReadRowValues(LFields), LDs.RecNo, LKeyFld <> nil, LNodeKey);

        // 스택을 현재 레벨까지 맞춘다.
        while LStack.Count > LLevel do
        begin
          LStack.Delete(LStack.Count - 1);
        end;

        if LStack.Count = LLevel then
        begin
          LStack.Add(LNode);
        end
        else
        begin
          LStack[LLevel] := LNode;
        end;

        LDs.Next;
      end;
    finally
      EndUpdate;
    end;
  finally
    LStack.Free;
  end;
end;

procedure TSCDbTreeList.BuildTreeSelfRef;
begin
  var LDs := FDataLink.DataSet;

  // 필드가 없으면(오타 등) 예외 대신 경고 로그 후 조용히 종료한다.
  var LKeyFld := LDs.FindField(FKeyField);
  if LKeyFld = nil then
  begin
    TSCLog.Instance.Warn(Format('트리 구축: 필드 %s 를 찾을 수 없음', [FKeyField]), 'TreeList');
    Nodes.Clear;
    Exit;
  end;

  var LParFld := LDs.FindField(FParentField);
  if LParFld = nil then
  begin
    TSCLog.Instance.Warn(Format('트리 구축: 필드 %s 를 찾을 수 없음', [FParentField]), 'TreeList');
    Nodes.Clear;
    Exit;
  end;

  { 주의: 레코드를 한 번만 읽어(필드는 한 번 찾아 둔다) 부모 → 자식 목록을 만들고, 루트에서
    내려가며 노드를 만든다. 전체 O(n). 「부모가 준비된 레코드를 붙인다」를 반복하면 패스
    수만큼 O(n) 이 되풀이된다.
    형제 순서는 <b>데이터셋 순서</b>다. 사전(TDictionary) 열거 순서를 쓰면 해시에 따라
    갈려 같은 데이터도 레코드 수가 바뀌면 순서가 달라진다.
    같은 키가 둘 이상이면 자식은 뒤의 레코드 밑으로 간다(키 → 레코드 사전이 마지막 것을 남긴다). }
  var LFields := ResolveColumnFields;
  var LRootText := VarToStr(FRootValue);

  var LRecNos := TList<Integer>.Create;
  var LKeys := TList<string>.Create;
  // FNodeKeys 에는 AsString 을 적는다 — 부모 판정용 LKeys(VarToStr(Value))와 갈리는 타입이 있다.
  var LNodeKeys := TList<string>.Create;
  var LParents := TList<string>.Create;
  var LValues := TList<TArray<string>>.Create;
  var LKeyToRec := TDictionary<string, Integer>.Create;
  try
    LDs.First;
    while not LDs.Eof do
    begin
      var LKey := VarToStr(LKeyFld.Value);
      LKeyToRec.AddOrSetValue(LKey, LKeys.Count);
      LRecNos.Add(LDs.RecNo);
      LKeys.Add(LKey);
      LNodeKeys.Add(LKeyFld.AsString);
      LParents.Add(VarToStr(LParFld.Value));
      LValues.Add(ReadRowValues(LFields));
      LDs.Next;
    end;

    var LCount := LKeys.Count;

    { 자식 목록 — 레코드 순서를 지키는 연결 목록(첫 자식·다음 형제·마지막 자식). }
    var LFirstChild: TArray<Integer>;
    var LLastChild: TArray<Integer>;
    var LNextSibling: TArray<Integer>;
    SetLength(LFirstChild, LCount);
    SetLength(LLastChild, LCount);
    SetLength(LNextSibling, LCount);
    for var I := 0 to LCount - 1 do
    begin
      LFirstChild[I] := -1;
      LLastChild[I] := -1;
      LNextSibling[I] := -1;
    end;

    var LRoots := TList<Integer>.Create;
    try
      for var I := 0 to LCount - 1 do
      begin
        var LPar := LParents[I];
        var LParIdx := -1;

        // RootValue 판정: 부모값이 비었거나 RootValue 와 같거나 Key맵에 없으면 루트.
        if (LPar = '') or SameText(LPar, LRootText) or (not LKeyToRec.TryGetValue(LPar, LParIdx)) then
        begin
          LRoots.Add(I);
          Continue;
        end;

        if LLastChild[LParIdx] < 0 then
        begin
          LFirstChild[LParIdx] := I;
        end
        else
        begin
          LNextSibling[LLastChild[LParIdx]] := I;
        end;

        LLastChild[LParIdx] := I;
      end;

      var LBuilt: TArray<Boolean>;
      SetLength(LBuilt, LCount);

      BeginUpdate;
      try
        Nodes.Clear;

        { 루트마다 너비 우선으로 내려간다 — 재귀가 아니라 깊은 사슬에서도 스택이 넘치지 않는다. }
        var LQueueIdx := TList<Integer>.Create;
        var LQueueNode := TList<TSCTreeListNode>.Create;
        try
          for var LRoot in LRoots do
          begin
            LQueueIdx.Clear;
            LQueueNode.Clear;
            LBuilt[LRoot] := True;
            LQueueIdx.Add(LRoot);
            LQueueNode.Add(AddNodeWithValues(nil, LValues[LRoot], LRecNos[LRoot], True, LNodeKeys[LRoot]));

            var LHead := 0;
            while LHead < LQueueIdx.Count do
            begin
              var LIdx := LQueueIdx[LHead];
              var LNode := LQueueNode[LHead];
              Inc(LHead);

              var LChild := LFirstChild[LIdx];
              while LChild >= 0 do
              begin
                if not LBuilt[LChild] then
                begin
                  LBuilt[LChild] := True;
                  LQueueIdx.Add(LChild);
                  LQueueNode.Add(AddNodeWithValues(LNode, LValues[LChild], LRecNos[LChild], True, LNodeKeys[LChild]));
                end;

                LChild := LNextSibling[LChild];
              end;
            end;
          end;
        finally
          LQueueNode.Free;
          LQueueIdx.Free;
        end;

        // 순환/미아: 루트에서 닿지 않은 레코드는 루트로 폴백 + 로깅.
        for var I := 0 to LCount - 1 do
        begin
          if LBuilt[I] then
          begin
            Continue;
          end;

          AddNodeWithValues(nil, LValues[I], LRecNos[I], True, LNodeKeys[I]);
          TSCLog.Instance.Warn(Format('트리 구축: 부모 미해결 레코드 RecNo=%d 를 루트로 폴백', [LRecNos[I]]), 'TreeList');
        end;
      finally
        EndUpdate;
      end;
    finally
      LRoots.Free;
    end;
  finally
    LKeyToRec.Free;
    LValues.Free;
    LParents.Free;
    LNodeKeys.Free;
    LKeys.Free;
    LRecNos.Free;
  end;
end;

procedure TSCDbTreeList.DataLinkActiveChanged;
begin
  if FDataLink.Active then
  begin
    AutoCreateColumns;
    BuildTree;
  end
  else
  begin
    if FAutoColumns then
    begin
      Columns.Clear;
      FAutoColumns := False;
    end;

    Nodes.Clear;
    FBuiltCount := -1;
  end;

  Invalidate;
end;

function TSCDbTreeList.SeekNodeRecord(ANode: TSCTreeListNode): Boolean;
begin
  Result := False;

  var LDs := FDataLink.DataSet;
  if (LDs = nil) or not LDs.Active or (ANode = nil) then
  begin
    Exit;
  end;

  LDs.RecNo := ANode.Tag;

  { 주의: 노드는 지을 때의 <b>레코드 번호</b>를 들고 있다. 그 뒤로 데이터셋의 순서가 달라지면(정렬 변경, 건수가 같은
    재조회·필터 교체, 정렬 키 수정) 그 번호는 다른 레코드다 — 그대로 쓰면 다른 레코드를 고치거나 지운다.
    키 필드가 있으면 그 값으로 확인하고, 어긋났으면 키로 다시 찾는다. 다음 통지에서 트리를 다시 짓게 표시해 둔다. }
  var LKey: string;
  if (FKeyField = '') or not FNodeKeys.TryGetValue(ANode, LKey) then
  begin
    Exit(LDs.RecNo = ANode.Tag);
  end;

  var LKeyFld := LDs.FindField(FKeyField);
  if LKeyFld = nil then
  begin
    Exit(LDs.RecNo = ANode.Tag);
  end;

  if LKeyFld.AsString = LKey then
  begin
    Exit(True);
  end;

  FBuiltCount := -1;
  Result := LDs.Locate(FKeyField, LKey, []);
  if Result then
  begin
    ANode.Tag := LDs.RecNo;
  end;
end;

procedure TSCDbTreeList.DataLinkChanged;
begin
  var LDs := FDataLink.DataSet;

  { 편집·삽입 중에는 손대지 않는다 — 재구축은 커서를 옮겨 조기 Post 를 부르고, 편집 중인
    값은 ReadCell 이 라이브 필드에서 읽는다. }
  if (LDs <> nil) and LDs.Active and (LDs.State = dsBrowse) then
  begin
    { 레코드 수가 바뀌었으면 추가·삭제·필터다 — 노드의 Tag(RecNo)가 전부 어긋났으므로 다시 짓는다.
      같으면 값만 바뀐 것이고, Post·Cancel 뒤의 커서는 바로 그 레코드 위에 있다. }
    if (LDs.RecordCount >= 0) and (LDs.RecordCount <> FBuiltCount) then
    begin
      BuildTree;
    end
    else
    begin
      RefreshCurrentNode;
    end;
  end;

  Invalidate;
end;

procedure TSCDbTreeList.DataLinkLayoutChanged;
begin
  if FDataLink.Active then
  begin
    AutoCreateColumns;
    BuildTree;
  end;

  Invalidate;
end;

function TSCDbTreeList.GetDataSource: TDataSource;
begin
  Result := FDataLink.DataSource;
end;


procedure TSCDbTreeList.KeyDown(var Key: Word; Shift: TShiftState);
begin
  var LDs := FDataLink.DataSet;

  if (Key = VK_DELETE) and (ssCtrl in Shift) and (dtEditing in FOptions)
    and (LDs <> nil) and LDs.Active and (not LDs.IsEmpty) then
  begin
    var LConfirm := True;
    if dtConfirmDelete in FOptions then
    begin
      LConfirm := Winapi.Windows.MessageBox(Handle, PChar(SLang('dbtreelist.delete.confirm')),
        PChar(SLang('dbtreelist.delete.title')), MB_YESNO or MB_ICONQUESTION) = IDYES;
    end;

    if LConfirm then
    begin
      var LSel := Selected;
      if LSel <> nil then
      begin
        // 고른 노드의 레코드를 확실히 찾았을 때만 지운다 — 못 찾으면 다른 레코드를 지우게 된다.
        if SeekNodeRecord(LSel) then
        begin
          LDs.Delete;   // 레코드 수가 줄어 DataLinkChanged 가 재구축한다
        end;
      end;
    end;

    Key := 0;
    Exit;
  end;

  inherited;
end;

procedure TSCDbTreeList.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  if (AOperation = opRemove) and (FDataLink <> nil) and (AComponent = DataSource) then
  begin
    DataSource := nil;
  end;
end;

function TSCDbTreeList.ReadCell(ANode: TSCTreeListNode; ACol: Integer): string;
begin
  // ANode 가 nil 이면 inherited(ANode.Cells 접근)로 위임 시 AV 이므로 즉시 빈 문자열 반환.
  if ANode = nil then
  begin
    Result := '';
    Exit;
  end;

  var LDs := FDataLink.DataSet;
  if (LDs = nil) or (not FDataLink.Active) then
  begin
    Result := inherited ReadCell(ANode, ACol);   // 노드 Cells 폴백
    Exit;
  end;

  // 편집/삽입 중인 현재 레코드는 RecNo 이동 없이 라이브 필드에서 읽는다
  // (이동하면 CheckBrowseMode 로 조기 Post 가 유발되므로 — SCDbGrid.HandleGetCellText 참고).
  if (LDs.State in [dsEdit, dsInsert]) and (LDs.RecNo = ANode.Tag) then
  begin
    Result := '';
    if (ACol >= 0) and (ACol < Columns.Count) then
    begin
      var LFld := Columns[ACol].DataField;
      if LFld <> '' then
      begin
        var LF := LDs.FindField(LFld);
        if LF <> nil then
        begin
          Result := LF.DisplayText;
        end;
      end;
    end;

    Exit;
  end;

  { 주의: 그리기 중에 커서를 옮기지 않는다 — 셀 값은 구축 때 노드에 담아 두었고 바뀌면
    DataLinkChanged 가 고쳐 쓴다. 셀마다 RecNo 를 옮겨 읽으면 그린 뒤 데이터셋의
    현재 레코드가 마지막에 그린 행으로 가 있고(같은 데이터셋을 쓰는 다른 컨트롤이 따라
    움직인다), 그 이동의 통지가 다시 그리기를 불러 끝없이 돌 수도 있다. }
  Result := inherited ReadCell(ANode, ACol);
end;

procedure TSCDbTreeList.RefreshCurrentNode;
begin
  var LDs := FDataLink.DataSet;
  if LDs.IsEmpty then
  begin
    Exit;
  end;

  var LRecNo := LDs.RecNo;
  for var LNode in AllNodes do
  begin
    if LNode.Tag = LRecNo then
    begin
      var LValues := ReadRowValues(ResolveColumnFields);
      for var I := 0 to High(LValues) do
      begin
        LNode.Cells[I] := LValues[I];
      end;

      Exit;
    end;
  end;
end;

function TSCDbTreeList.IsRootValueStored: Boolean;
begin
  Result := not VarIsNull(FRootValue);
end;

procedure TSCDbTreeList.SetDataSource(AValue: TDataSource);
begin
  FDataLink.DataSource := AValue;

  if AValue <> nil then
  begin
    AValue.FreeNotification(Self);
  end;
end;

procedure TSCDbTreeList.SetLevelField(const AValue: string);
begin
  if FLevelField = AValue then
  begin
    Exit;
  end;

  FLevelField := AValue;

  // 깊이 필드가 바뀌면 계층이 달라진다 — 키·부모 필드와 같이 다시 짓는다.
  if FDataLink.Active then
  begin
    BuildTree;
  end;
end;

procedure TSCDbTreeList.SetKeyField(const AValue: string);
begin
  if FKeyField = AValue then
  begin
    Exit;
  end;

  FKeyField := AValue;

  if FDataLink.Active then
  begin
    BuildTree;
  end;
end;

procedure TSCDbTreeList.SetParentField(const AValue: string);
begin
  if FParentField = AValue then
  begin
    Exit;
  end;

  FParentField := AValue;

  if FDataLink.Active then
  begin
    BuildTree;
  end;
end;

procedure TSCDbTreeList.WriteCell(ANode: TSCTreeListNode; ACol: Integer; const AText: string);
begin
  if not (dtEditing in FOptions) then
  begin
    Exit;
  end;

  var LDs := FDataLink.DataSet;
  if (LDs = nil) or (not LDs.Active) or (ANode = nil) then
  begin
    Exit;
  end;

  if (ACol < 0) or (ACol >= Columns.Count) then
  begin
    Exit;
  end;

  var LFldName := Columns[ACol].DataField;
  if LFldName = '' then
  begin
    Exit;
  end;

  if not SeekNodeRecord(ANode) then
  begin
    Exit;
  end;

  if not FDataLink.Edit then
  begin
    Exit;
  end;

  { 주의: 글자를 필드 형으로 바꾸다 실패하거나(숫자 칸에 글자) Post 가 거부되면 편집을 거둔다. 남겨 두면 다음 셀을
    쓸 때의 커서 이동이 이 반쯤 고친 레코드를 확정해 버린다. }
  try
    var LField := LDs.FindField(LFldName);
    if LField <> nil then
    begin
      AssignFieldFromText(LField, Columns[ACol].ColumnType, AText);
    end;

    // 노드 셀은 Post 의 통지(DataLinkChanged → RefreshCurrentNode)가 필드의 표시 글자로 고쳐 쓴다.
    LDs.Post;
  except
    LDs.Cancel;
    raise;
  end;
end;

{$ENDREGION}

end.
