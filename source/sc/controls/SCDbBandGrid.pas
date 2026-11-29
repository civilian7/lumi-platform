/// <summary>
///   <c>TDataSource</c> 바인딩 <b>밴드</b> 그리드. 컬럼을 밴드로 묶으면서 데이터셋을 붙인다.
/// </summary>
/// <remarks>
///   주의: <c>TSCDbGrid</c> 와 이 클래스는 상속 계보가 갈라져 있다 — 각각 <c>TSCGrid</c>·
///   <c>TSCBandGrid</c> 를 상속한다. 단일 상속으로는 DB 배선을 나눠 가질 수 없으므로
///   배선을 <c>TSCGridDataBinder</c> 로 떼어 두 그리드가 <b>가지고</b> 쓴다.
///   두 클래스의 재정의가 서로 베낀 것처럼 보이는 이유이며, 실제 규칙은 바인더 한 곳에만 있다.
/// </remarks>
unit SCDbBandGrid;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Winapi.Windows,
  Vcl.Controls,
  Data.DB,
  SCBandGrid,
  SCGrid,
  SCGridDataBinder;
{$ENDREGION}

type
  /// <summary>TDataSource 바인딩 밴드 그리드.</summary>
  /// <remarks>
  ///   주의: <b>헤더 정렬(<c>goSorting</c>)의 함정은 <see cref="TSCDbGrid"/> 와 같다</b> —
  ///   재정의가 없어 켜면 <b>페치된 버퍼만</b> 문자열로 정렬된다. 정렬은
  ///   <see cref="TSCCustomGrid.OnSortRows"/> 로 데이터셋에 넘긴다. 예제는 그쪽 문서에.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbBandGrid = class(TSCBandGrid)
  strict private
    FBinder: TSCGridDataBinder;
    function  GetDataSource: TDataSource;
    function  GetDbOptions: TSCDbGridOptions;
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbOptions(AValue: TSCDbGridOptions);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    procedure Paint; override;
    procedure SetRow(AValue: Integer); override;
    function  UIACellEditable(const ARow, ACol: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>데이터 배선. 커서 접근 등 세부가 필요할 때 쓴다.</summary>
    property Binder: TSCGridDataBinder read FBinder;
  published
    /// <summary>바인딩할 TDataSource. 설정 시 데이터셋 레코드가 격자에 표시됩니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>data-aware 동작 옵션.</summary>
    property DbOptions: TSCDbGridOptions read GetDbOptions write SetDbOptions
      default [dgEditing, dgConfirmDelete];
    /// <summary>데이터 배선이 가상 모드로 둔다(<see cref="TSCGridDataBinder"/>).</summary>
    property DataMode default gdmVirtual;
  end;

implementation

{$REGION 'TSCDbBandGrid'}

constructor TSCDbBandGrid.Create(AOwner: TComponent);
begin
  inherited;

  FBinder := TSCGridDataBinder.Create(Self);
end;

destructor TSCDbBandGrid.Destroy;
begin
  FreeAndNil(FBinder);

  inherited;
end;

function TSCDbBandGrid.GetDataSource: TDataSource;
begin
  Result := FBinder.DataSource;
end;

function TSCDbBandGrid.GetDbOptions: TSCDbGridOptions;
begin
  Result := FBinder.Options;
end;

procedure TSCDbBandGrid.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if FBinder.HandleKeyDown(Key, Shift) then
  begin
    Exit;
  end;

  inherited;

  FBinder.SyncDataSetToRow;
end;

procedure TSCDbBandGrid.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  FBinder.SyncDataSetToRow;
end;

procedure TSCDbBandGrid.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  FBinder.SyncDataSetToRow;
end;

procedure TSCDbBandGrid.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  if FBinder <> nil then
  begin
    FBinder.Notification(AComponent, AOperation);
  end;
end;

procedure TSCDbBandGrid.Paint;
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

procedure TSCDbBandGrid.SetDataSource(AValue: TDataSource);
begin
  FBinder.DataSource := AValue;
end;

procedure TSCDbBandGrid.SetDbOptions(AValue: TSCDbGridOptions);
begin
  FBinder.Options := AValue;
end;

procedure TSCDbBandGrid.SetRow(AValue: Integer);
begin
  FBinder.BeforeRowChange;

  inherited;

  FBinder.SyncDataSetToRow;
end;

function TSCDbBandGrid.UIACellEditable(const ARow, ACol: Integer): Boolean;
begin
  Result := inherited UIACellEditable(ARow, ACol);

  if not Result then
  begin
    Exit;
  end;

  Result := FBinder.IsCellEditable(ARow, ACol);
end;

{$ENDREGION}

end.
