/// <summary>
///   범용 배열 기반 내보내기 소스. 컬럼명 + 행(TArray&lt;TArray&lt;string&gt;&gt;)을 그대로 받는다.
///   그리드/쿼리결과가 배열로 넘기기만 하면 되며, 외부 의존이 없다.
///   다른 소스의 행 구간만 잘라 내보내는 래퍼(TSCRangeExportSource)도 여기 있다.
/// </summary>
unit SCExport.Source;

interface

{$REGION 'uses'}
uses
  SCExport.Types;
{$ENDREGION}

type
  /// <summary>배열 기반 ISCExportSource 구현.</summary>
  TSCArrayExportSource = class(TInterfacedObject, ISCExportSource)
  strict private
    FColumns: TArray<string>;
    FCursor: Integer;
    FNullMarker: string;
    FRows: TArray<TArray<string>>;
    FTypes: TArray<TSCExportColType>;
  public
    /// <summary>
    ///   생성. ATypes 가 nil 이면 전 컬럼을 ectText 로 간주한다.
    ///   ANullMarker 와 일치하는 값은 NULL 로 처리한다(기본 SC_EXPORT_NULL).
    /// </summary>
    constructor Create(const AColumns: TArray<string>; const ARows: TArray<TArray<string>>;
      const ATypes: TArray<TSCExportColType> = nil; const ANullMarker: string = SC_EXPORT_NULL);

    /// <summary>컬럼 수를 돌려준다.</summary>
    function  ColumnCount: Integer;
    /// <summary>인덱스의 컬럼 이름. 범위 밖이면 빈 문자열이다.</summary>
    function  ColumnName(AIndex: Integer): string;
    /// <summary>인덱스의 컬럼 종류. 종류 배열이 없거나 범위 밖이면 ectText 다.</summary>
    function  ColumnType(AIndex: Integer): TSCExportColType;
    function  MoveNext: Boolean;
    /// <summary>현재 행의 인덱스 값. 커서가 행 밖이거나 범위 밖이면 빈 문자열이다.</summary>
    function  Value(AIndex: Integer): string;
    /// <summary>현재 행의 값이 NULL 마커와 같거나 범위 밖이면 True 다.</summary>
    function  IsNull(AIndex: Integer): Boolean;
    /// <summary>커서를 첫 행 앞으로 되돌린다.</summary>
    procedure Reset;
  end;

  /// <summary>
  ///   다른 소스의 행 구간만 내보내고 진행률을 알리는 소스 래퍼. 컬럼·값은 안쪽 소스를 그대로 쓴다.
  /// </summary>
  TSCRangeExportSource = class(TInterfacedObject, ISCExportSource)
  strict private
    FCount: Integer;
    FDone: Integer;
    FFrom: Integer;
    FInner: ISCExportSource;
    FLastPercent: Integer;
    FSkipped: Integer;

    FOnProgress: TSCExportProgressProc;
  public
    /// <summary>행 구간 래퍼를 만듭니다.</summary>
    /// <param name="AInner">감쌀 소스.</param>
    /// <param name="AFrom">건너뛸 앞쪽 행 수(0-based 시작 행). 음수는 0.</param>
    /// <param name="ACount">내보낼 최대 행 수. 음수면 끝까지.</param>
    /// <param name="AOnProgress">
    ///   진행률 콜백(nil 가능). <c>ACount</c> 가 음수면 전체 행 수를 모르므로 부르지 않는다.
    /// </param>
    /// <remarks>
    ///   주의: 퍼센트가 바뀔 때만 부른다 — 받는 쪽이 매번 메시지 펌프를 돌리는 창이면 행마다 부르는 것만으로
    ///   내보내기가 몇 배 느려진다.
    /// </remarks>
    constructor Create(const AInner: ISCExportSource; AFrom, ACount: Integer;
      const AOnProgress: TSCExportProgressProc = nil);

    /// <summary>안쪽 소스의 컬럼 수를 돌려준다.</summary>
    function  ColumnCount: Integer;
    /// <summary>안쪽 소스의 컬럼 이름을 돌려준다.</summary>
    function  ColumnName(AIndex: Integer): string;
    /// <summary>안쪽 소스의 컬럼 종류를 돌려준다.</summary>
    function  ColumnType(AIndex: Integer): TSCExportColType;
    /// <summary>안쪽 소스의 NULL 판정을 그대로 쓴다.</summary>
    function  IsNull(AIndex: Integer): Boolean;
    function  MoveNext: Boolean;
    /// <summary>안쪽 소스를 되감고 행 수·진행률 상태를 초기화한다.</summary>
    procedure Reset;
    /// <summary>안쪽 소스의 현재 행 값을 돌려준다.</summary>
    function  Value(AIndex: Integer): string;
  end;

implementation

{$REGION 'TSCRangeExportSource'}

constructor TSCRangeExportSource.Create(const AInner: ISCExportSource; AFrom, ACount: Integer;
  const AOnProgress: TSCExportProgressProc);
begin
  inherited Create;

  FInner := AInner;
  FFrom := AFrom;
  if FFrom < 0 then
  begin
    FFrom := 0;
  end;

  FCount := ACount;
  FOnProgress := AOnProgress;
  FLastPercent := -1;
end;

function TSCRangeExportSource.ColumnCount: Integer;
begin
  Result := FInner.ColumnCount;
end;

function TSCRangeExportSource.ColumnName(AIndex: Integer): string;
begin
  Result := FInner.ColumnName(AIndex);
end;

function TSCRangeExportSource.ColumnType(AIndex: Integer): TSCExportColType;
begin
  Result := FInner.ColumnType(AIndex);
end;

function TSCRangeExportSource.IsNull(AIndex: Integer): Boolean;
begin
  Result := FInner.IsNull(AIndex);
end;

function TSCRangeExportSource.MoveNext: Boolean;
begin
  while FSkipped < FFrom do
  begin
    if not FInner.MoveNext then
    begin
      Exit(False);
    end;

    Inc(FSkipped);
  end;

  if (FCount >= 0) and (FDone >= FCount) then
  begin
    Exit(False);
  end;

  Result := FInner.MoveNext;
  if not Result then
  begin
    Exit;
  end;

  Inc(FDone);

  if Assigned(FOnProgress) and (FCount > 0) then
  begin
    var LPercent := FDone * 100 div FCount;
    if LPercent <> FLastPercent then
    begin
      FLastPercent := LPercent;
      FOnProgress(LPercent);
    end;
  end;
end;

procedure TSCRangeExportSource.Reset;
begin
  FInner.Reset;
  FDone := 0;
  FSkipped := 0;
  FLastPercent := -1;
end;

function TSCRangeExportSource.Value(AIndex: Integer): string;
begin
  Result := FInner.Value(AIndex);
end;

{$ENDREGION}

{$REGION 'TSCArrayExportSource'}

constructor TSCArrayExportSource.Create(const AColumns: TArray<string>; const ARows: TArray<TArray<string>>; const ATypes: TArray<TSCExportColType>; const ANullMarker: string);
begin
  inherited Create;
  FColumns := AColumns;
  FRows := ARows;
  FTypes := ATypes;
  FNullMarker := ANullMarker;
  FCursor := -1;
end;

function TSCArrayExportSource.ColumnCount: Integer;
begin
  Result := Length(FColumns);
end;

function TSCArrayExportSource.ColumnName(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < Length(FColumns)) then
    Result := FColumns[AIndex]
  else
    Result := '';
end;

function TSCArrayExportSource.ColumnType(AIndex: Integer): TSCExportColType;
begin
  if (AIndex >= 0) and (AIndex < Length(FTypes)) then
    Result := FTypes[AIndex]
  else
    Result := ectText;
end;

function TSCArrayExportSource.MoveNext: Boolean;
begin
  Inc(FCursor);
  Result := FCursor < Length(FRows);
end;

function TSCArrayExportSource.Value(AIndex: Integer): string;
begin
  if (FCursor >= 0) and (FCursor < Length(FRows)) and (AIndex >= 0) and (AIndex < Length(FRows[FCursor])) then
    Result := FRows[FCursor][AIndex]
  else
    Result := '';
end;

function TSCArrayExportSource.IsNull(AIndex: Integer): Boolean;
begin
  { 행/컬럼 범위를 벗어나거나 NULL 마커와 일치하면 NULL 로 본다. }
  if (FCursor < 0) or (FCursor >= Length(FRows)) then
  begin
    Exit(True);
  end;

  if (AIndex < 0) or (AIndex >= Length(FRows[FCursor])) then
  begin
    Exit(True);
  end;

  Result := FRows[FCursor][AIndex] = FNullMarker;
end;

procedure TSCArrayExportSource.Reset;
begin
  FCursor := -1;
end;

{$ENDREGION}

end.
