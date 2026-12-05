/// <summary>
///   <c>TDataSource</c> 바인딩 data-aware 그리드.
/// </summary>
/// <remarks>
///   배선 자체는 <c>TGridDataBinder</c> 가 갖고 있다 — 이 클래스는 그리드 재정의를
///   바인더로 넘기는 껍데기다. 밴드 그리드판(<c>TDbBandGrid</c>)이 같은 배선을
///   나눠 쓰기 위해서다(상속 계보가 갈라져 있어 상속으로는 나눌 수 없다).
/// </remarks>
unit SCDbGrid;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Winapi.Windows,
  Vcl.Controls,
  Data.DB,
  SCGrid,
  Vcl.GridDataBinder;
{$ENDREGION}

type
  /// <summary>data-aware 그리드 동작 옵션. 정의는 <c>Vcl.GridDataBinder</c> 에 있다.</summary>
  TDbGridOption = Vcl.GridDataBinder.TDbGridOption;
  TDbGridOptions = Vcl.GridDataBinder.TDbGridOptions;

  /// <summary>TDataSource 바인딩 data-aware 그리드.</summary>
  /// <remarks>
  ///   주의: <b>헤더 정렬(<c>goSorting</c>)을 켜기 전에 읽을 것.</b> 이 클래스는
  ///   <c>SortByColumn</c> 을 재정의하지 <b>않는다</b>. 그래서 그냥 켜면 기반 그리드가
  ///   <b>지금 페치된 버퍼만</b> <c>GetCell</c> 문자열 비교로 정렬한다 — 큰 데이터셋에서는
  ///   <b>전체가 아닌 일부만</b> 정렬된 결과가 나오고, 숫자·날짜 열도 텍스트로 비교된다
  ///   (1, 10, 2, 20, 3 …).
  ///   <para>정렬은 <b>데이터를 들고 있는 쪽</b>이 해야 한다. 기반의
  ///   <see cref="TCustomGrid.OnSortRows"/> 로 통째로 넘기면 그리드는 다시 그리기만 한다 —
  ///   <c>OnSortCompare</c>(쌍 단위)와 달리 그리드가 <c>GetCell</c> 을 한 번도 부르지 않는다.</para>
  ///   <para>주의: 어떤 방법으로 넘길지는 <b>앱이 정한다</b>. 클라이언트 데이터셋이면
  ///   <c>IndexFieldNames</c> 한 줄이면 되고, 서버 질의면 <c>ORDER BY</c> 를 바꿔 다시
  ///   가져와야 한다. 컴포넌트가 어느 한쪽을 고르면 다른 쪽이 막히므로 고르지 않는다.</para>
  /// </remarks>
  /// <example>
  ///   <code>
  ///   grid.Options := grid.Options + [goSorting];
  ///   grid.OnSortRows := GridSortRows;
  ///
  ///   procedure TForm1.GridSortRows(Sender: TObject; const AKeys: TArray&lt;TSortKey&gt;;
  ///     var AMap: TArray&lt;Integer&gt;; var AHandled: Boolean);
  ///   begin
  ///     if Length(AKeys) = 0 then
  ///       Exit;
  ///
  ///     var LField := grid.Columns[AKeys[0].ColIndex].FieldName;
  ///     if AKeys[0].Order = soDescending then
  ///       LField := LField + ':D';
  ///
  ///     ClientDataSet1.IndexFieldNames := LField;
  ///
  ///     { 데이터셋이 순서를 바꿨으므로 그리드는 원래 순서 그대로 그리면 된다. }
  ///     AHandled := True;
  ///   end;
  ///   </code>
  /// </example>
  [ComponentPlatforms(pfidWindows)]
  TDbGrid = class(TGrid)
  strict private
    FBinder: TGridDataBinder;
    function  GetDataSource: TDataSource;
    function  GetDbOptions: TDbGridOptions;
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbOptions(AValue: TDbGridOptions);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <summary>
    ///   클릭·키 입력으로 선택이 바뀐 뒤 데이터셋 커서를 그 행으로 맞춘다.
    /// </summary>
    /// <remarks>
    ///   주의: 기반 그리드는 마우스·키보드 경로에서 <c>FRow</c> 를 <b>직접</b> 대입하므로
    ///   <c>SetRow</c> 오버라이드만으로는 사용자 입력을 잡지 못한다.
    ///   그래서 입력 처리 뒤에 한 번 더 맞춘다.
    /// </remarks>
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    procedure Paint; override;
    procedure SetRow(AValue: Integer); override;
    function  UIACellEditable(const ARow, ACol: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>컬럼의 룩업 목록을 데이터셋에서 공급하도록 물립니다.</summary>
    /// <param name="ACol">대상 컬럼 인덱스.</param>
    /// <param name="ADataSource">목록이 들어 있는 데이터셋. nil 이면 룩업을 풉니다.</param>
    /// <param name="AKeyField">저장할 값의 필드명.</param>
    /// <param name="ADisplayField">보여줄 값의 필드명. 비우면 키 필드를 씁니다.</param>
    /// <remarks>
    ///   주의: 프로퍼티가 아니라 메서드인 이유는 룩업 소스가 <b>컬럼마다 다르기</b> 때문이다
    ///   (부서 컬럼은 부서 테이블, 등급 컬럼은 등급 테이블). 그리드에 프로퍼티 하나를 두면
    ///   컬럼 중 하나만 룩업을 쓸 수 있어 쓸모가 없다.
    ///   주의: 명령형 호출이다 — 대상 컬럼에 <c>LookupList</c> 가 이미 채워져 있어도 지우고
    ///   다시 물린다(그러지 않으면 우선순위상 그 목록이 이겨 커서를 영영 읽지 않는다).
    ///   주의: 목록은 처음 필요할 때 한 번만 읽는다 — 데이터셋이라면 <b>Open 한 뒤에</b> 이
    ///   메서드를 부르거나, 나중에 열었다면 <see cref="TCustomGrid.RefreshLookup"/> 을 불러야 한다.
    /// </remarks>
    procedure BindLookup(ACol: Integer; ADataSource: TDataSource;
      const AKeyField: string; const ADisplayField: string = '');

    /// <summary>데이터 배선. 커서 접근 등 세부가 필요할 때 쓴다.</summary>
    property Binder: TGridDataBinder read FBinder;
  published
    /// <summary>바인딩할 TDataSource. 설정 시 데이터셋 레코드가 격자에 표시됩니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>data-aware 동작 옵션. (상속된 TGrid.Options 렌더링 옵션과 이름 충돌을
    ///   피하기 위해 DbOptions 로 명명.)</summary>
    property DbOptions: TDbGridOptions read GetDbOptions write SetDbOptions
      default [dgEditing, dgConfirmDelete];
    /// <summary>행을 데이터셋에서 읽으므로 기본이 가상 모드다.</summary>
    property DataMode default gdmVirtual;
  end;

implementation

{$REGION 'uses'}
uses
  { TDataSetCursor — 룩업 소스로 데이터셋을 감싸는 커서. }
  Vcl.DataSetBinding,
  Data.MemDS;   // TMemDataset - registered with the grid (the form file's Data Access)
{$ENDREGION}

{$REGION 'TDbGrid'}

constructor TDbGrid.Create(AOwner: TComponent);
begin
  inherited;

  FBinder := TGridDataBinder.Create(Self);
end;

destructor TDbGrid.Destroy;
begin
  FreeAndNil(FBinder);

  inherited;
end;

procedure TDbGrid.BindLookup(ACol: Integer; ADataSource: TDataSource;
  const AKeyField: string; const ADisplayField: string);
begin
  if (ACol < 0) or (ACol >= Columns.Count) then
  begin
    Exit;
  end;

  var LColumn := Columns[ACol];

  if not Assigned(ADataSource) or not Assigned(ADataSource.DataSet) then
  begin
    { 주의: 세 속성이 각자 Changed 를 내보내면 TGridColumns.Update 가 세 번 돈다. 묶어서 한 번으로. }
    Columns.BeginUpdate;
    try
      LColumn.LookupCursor := nil;
      LColumn.LookupKeyField := '';
      LColumn.LookupDisplayField := '';
    finally
      Columns.EndUpdate;
    end;

    Exit;
  end;

  { 주의: 명령형 호출이므로 기존 목록을 비우고 물린다 — 그러지 않으면 우선순위 ①(앱이 직접 채운
    목록이 이긴다)에 막혀 커서를 영영 읽지 않고, 실패 신호도 남지 않는다. }
  LColumn.LookupList.Clear;

  { 주의: 세 속성이 각자 Changed 를 내보내면 TGridColumns.Update 가 세 번 돈다. 묶어서 한 번으로. }
  Columns.BeginUpdate;
  try
    { 커서는 인터페이스라 컬럼이 붙들고 있는 동안 살아 있다 — 여기서 수명을 따로 관리하지 않는다. }
    LColumn.LookupCursor := TDataSetCursor.Create(ADataSource.DataSet);
    LColumn.LookupKeyField := AKeyField;
    LColumn.LookupDisplayField := ADisplayField;
  finally
    Columns.EndUpdate;
  end;
end;

function TDbGrid.GetDataSource: TDataSource;
begin
  Result := FBinder.DataSource;
end;

function TDbGrid.GetDbOptions: TDbGridOptions;
begin
  Result := FBinder.Options;
end;

procedure TDbGrid.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if FBinder.HandleKeyDown(Key, Shift) then
  begin
    Exit;
  end;

  inherited;

  { 방향키로 선택을 옮겼으면 데이터셋 커서도 따라간다(MouseDown 과 같은 사정). }
  FBinder.SyncDataSetToRow;
end;

procedure TDbGrid.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  FBinder.SyncDataSetToRow;
end;

procedure TDbGrid.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  { 드래그로 선택을 끌고 다닌 경우 놓는 시점의 행이 최종이다. }
  FBinder.SyncDataSetToRow;
end;

procedure TDbGrid.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  if FBinder <> nil then
  begin
    FBinder.Notification(AComponent, AOperation);
  end;
end;

procedure TDbGrid.Paint;
begin
  var LWasReading: Boolean;

  if not FBinder.BeginPaintScan(LWasReading) then
  begin
    inherited;

    Exit;
  end;

  try
    inherited;
  finally
    FBinder.EndPaintScan(LWasReading);
  end;
end;

procedure TDbGrid.SetDataSource(AValue: TDataSource);
begin
  FBinder.DataSource := AValue;
end;

procedure TDbGrid.SetDbOptions(AValue: TDbGridOptions);
begin
  FBinder.Options := AValue;
end;

procedure TDbGrid.SetRow(AValue: Integer);
begin
  FBinder.BeforeRowChange;

  inherited;

  { 선택 행을 데이터셋의 현재 레코드로 만든다 — 같은 DataSource 에 붙은 편집 컨트롤이
    그리드 선택을 따라오게 하는 지점이다(SyncDataSetToRow 의 remarks 참조). }
  FBinder.SyncDataSetToRow;
end;

function TDbGrid.UIACellEditable(const ARow, ACol: Integer): Boolean;
begin
  // 그리드 공통 판정(goReadOnly·컬럼 ReadOnly·BLOB·삭제행 등)이 먼저.
  Result := inherited UIACellEditable(ARow, ACol);

  if not Result then
  begin
    Exit;
  end;

  Result := FBinder.IsCellEditable(ARow, ACol);
end;

{$ENDREGION}

initialization
  { the form file finds them by name (the palette's Data Controls page; the data source and the in-memory dataset
    they are bound to: Data Access) }
  RegisterClasses([TDataSource, TMemDataset, TDbGrid]);

end.
