/// <summary>
///   그리드 선택 모델. 선택을 <b>서로 겹치지 않는 사각 범위 목록</b>으로 보관한다.
/// </summary>
/// <remarks>
///   셀 하나씩 해시에 담으면 전체 선택 한 번에 (행 × 열) 개의 엔트리가 생긴다. 10만 행에
///   20열이면 200만 개다. 범위로 두면 전체 선택이 사각형 하나다.
///
///   VCL 에 의존하지 않는 순수 로직이라 <c>SCGrid</c> 에서 떼어 두었다.
/// </remarks>
unit SCGridSelection;

interface

{$REGION 'uses'}
uses
  System.Generics.Collections;
{$ENDREGION}

type
  /// <summary>셀 좌표 (Col, Row).</summary>
  TSCCellCoord = record
    Col: Integer;
    Row: Integer;
    class function Create(ACol, ARow: Integer): TSCCellCoord; static;
    /// <summary>64비트 키의 상위 32비트에서 컬럼을, 하위 32비트에서 행을 복원한다.</summary>
    class function FromKey(AKey: Int64): TSCCellCoord; static; inline;
    /// <summary>상위 32비트에 컬럼을, 하위 32비트에 행을 담은 키를 만든다.</summary>
    function ToKey: Int64; inline;
  end;

  /// <summary>사각 셀 범위. 네 경계 모두 <b>포함</b>이다(Right/Bottom 도 선택에 든다).</summary>
  TSCGridRange = record
    Left: Integer;
    Top: Integer;
    Right: Integer;
    Bottom: Integer;

    /// <summary>범위를 만든다. 좌우·상하가 뒤집혀 들어와도 정규화한다.</summary>
    /// <param name="ALeft">한쪽 컬럼.</param>
    /// <param name="ATop">한쪽 행.</param>
    /// <param name="ARight">반대쪽 컬럼.</param>
    /// <param name="ABottom">반대쪽 행.</param>
    /// <returns>정규화된 범위.</returns>
    class function Create(ALeft, ATop, ARight, ABottom: Integer): TSCGridRange; static;

    /// <summary>셀 하나짜리 범위.</summary>
    /// <param name="ACol">컬럼.</param>
    /// <param name="ARow">행.</param>
    /// <returns>1 × 1 범위.</returns>
    class function Cell(ACol, ARow: Integer): TSCGridRange; static;

    /// <summary>아무것도 담지 않은 범위.</summary>
    /// <returns>빈 범위.</returns>
    class function Empty: TSCGridRange; static;

    /// <summary>지정한 셀이 경계를 포함한 범위 안에 있으면 True 를 반환한다.</summary>
    function Contains(ACol, ARow: Integer): Boolean; inline;
    /// <summary>지정한 행이 위아래 경계 안에 있으면 True 를 반환한다. 경계의 행도 포함한다.</summary>
    /// <remarks>주의: 좌우 경계가 뒤집혀 빈 범위여도 행이 위아래 경계 안에 있으면 True 를 반환한다.</remarks>
    function IntersectsRow(ARow: Integer): Boolean; inline;
    /// <summary>두 범위가 경계를 포함해 셀을 하나라도 공유하면 True 를 반환한다. 한쪽이라도 비어 있으면 False 다.</summary>
    function Intersects(const AOther: TSCGridRange): Boolean;
    /// <summary>오른쪽 경계가 왼쪽보다 작거나 아래쪽 경계가 위쪽보다 작으면 True 를 반환한다.</summary>
    function IsEmpty: Boolean; inline;
    /// <summary>경계를 포함한 사각 범위의 전체 셀 수를 반환한다. 빈 범위면 0 을 반환한다.</summary>
    /// <remarks>주의: 오버플로 검사가 꺼져 있으면 셀 수가 Integer 범위를 넘을 때 잘못된 값이 반환될 수 있다.</remarks>
    function CellCount: Integer; inline;
  end;

  /// <summary>
  ///   그리드 선택 상태. 겹치지 않는 사각 범위 목록으로 유지한다.
  /// </summary>
  /// <remarks>
  ///   주의: 불변식 — 목록의 범위는 <b>서로 겹치지 않는다</b>. <c>AddRange</c> 가 기존 범위에서
  ///   새 범위를 먼저 빼기 때문에 저절로 지켜진다. 그래서 <c>CellCount</c> 를 면적 합으로
  ///   구할 수 있다(중복 계산이 없다).
  ///
  ///   좌표는 <b>뷰 인덱스</b>다 — 정렬·필터가 바뀌면 의미가 달라지므로 그리드가 선택을
  ///   비운다. 데이터 인덱스가 아니다.
  /// </remarks>
  TSCGridSelection = class
  private
    FRanges: TList<TSCGridRange>;
    function  GetRange(AIndex: Integer): TSCGridRange;
    function  GetRangeCount: Integer;
    /// 기존 범위 전체에서 ARange 가 덮는 부분을 잘라낸다.
    procedure SubtractFromAll(const ARange: TSCGridRange);
    /// 인접·포함 관계인 범위를 합쳐 개수를 낮게 유지한다.
    procedure Coalesce;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>선택을 모두 지운다.</summary>
    procedure Clear;

    /// <summary>기존 선택을 버리고 범위 하나만 선택한다.</summary>
    /// <param name="ARange">선택할 범위. 비어 있으면 선택만 지운다.</param>
    procedure SelectRange(const ARange: TSCGridRange);

    /// <summary>범위를 선택에 더한다. 겹치는 부분은 중복되지 않는다.</summary>
    /// <param name="ARange">더할 범위. 비어 있으면 아무 일도 하지 않는다.</param>
    procedure AddRange(const ARange: TSCGridRange);

    /// <summary>범위를 선택에서 뺀다. 걸치는 범위는 최대 네 조각으로 쪼갠다.</summary>
    /// <param name="ARange">뺄 범위.</param>
    procedure RemoveRange(const ARange: TSCGridRange);

    /// <summary>셀 하나를 선택/해제로 뒤집는다.</summary>
    /// <param name="ACol">컬럼.</param>
    /// <param name="ARow">행.</param>
    procedure ToggleCell(ACol, ARow: Integer);

    /// <summary>셀이 선택 상태인지.</summary>
    /// <param name="ACol">컬럼.</param>
    /// <param name="ARow">행.</param>
    /// <returns>선택돼 있으면 True.</returns>
    function Contains(ACol, ARow: Integer): Boolean;

    /// <summary>선택된 셀 수. 범위가 겹치지 않으므로 면적 합이다.</summary>
    /// <returns>셀 개수. 선택이 없으면 0.</returns>
    function CellCount: Integer;

    /// <summary>선택 전체를 감싸는 최소 사각형.</summary>
    /// <returns>선택이 없으면 빈 범위.</returns>
    function Bounds: TSCGridRange;

    /// <summary>선택된 셀을 모두 좌표 배열로 펼친다.</summary>
    /// <remarks>
    ///   주의: 비용이 선택 셀 수에 비례한다. 전체 선택 상태에서 부르면 큰 배열이 만들어지므로,
    ///   범위 단위로 처리할 수 있으면 <c>Ranges</c> 를 직접 도는 편이 낫다.
    /// </remarks>
    /// <returns>선택된 셀 좌표. 선택이 없으면 길이 0.</returns>
    function ToArray: TArray<TSCCellCoord>;

    /// <summary>선택을 이루는 사각 범위 수.</summary>
    property RangeCount: Integer read GetRangeCount;

    /// <summary>선택을 이루는 사각 범위.</summary>
    property Ranges[AIndex: Integer]: TSCGridRange read GetRange;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math;
{$ENDREGION}

{$REGION 'TSCCellCoord'}

class function TSCCellCoord.Create(ACol, ARow: Integer): TSCCellCoord;
begin
  Result.Col := ACol;
  Result.Row := ARow;
end;

class function TSCCellCoord.FromKey(AKey: Int64): TSCCellCoord;
begin
  Result.Col := Integer(AKey shr 32);
  Result.Row := Integer(Cardinal(AKey));
end;

function TSCCellCoord.ToKey: Int64;
begin
  Result := (Int64(Col) shl 32) or Cardinal(Row);
end;

{$ENDREGION}

{$REGION 'TSCGridRange'}

class function TSCGridRange.Cell(ACol, ARow: Integer): TSCGridRange;
begin
  Result.Left := ACol;
  Result.Top := ARow;
  Result.Right := ACol;
  Result.Bottom := ARow;
end;

class function TSCGridRange.Create(ALeft, ATop, ARight, ABottom: Integer): TSCGridRange;
begin
  Result.Left := System.Math.Min(ALeft, ARight);
  Result.Right := System.Math.Max(ALeft, ARight);
  Result.Top := System.Math.Min(ATop, ABottom);
  Result.Bottom := System.Math.Max(ATop, ABottom);
end;

class function TSCGridRange.Empty: TSCGridRange;
begin
  { 좌 > 우 로 두어 IsEmpty 가 참이 되게 한다. }
  Result.Left := 0;
  Result.Top := 0;
  Result.Right := -1;
  Result.Bottom := -1;
end;

function TSCGridRange.CellCount: Integer;
begin
  if IsEmpty then
  begin
    Exit(0);
  end;

  Result := (Right - Left + 1) * (Bottom - Top + 1);
end;

function TSCGridRange.Contains(ACol, ARow: Integer): Boolean;
begin
  Result := (ACol >= Left) and (ACol <= Right) and (ARow >= Top) and (ARow <= Bottom);
end;

function TSCGridRange.Intersects(const AOther: TSCGridRange): Boolean;
begin
  if IsEmpty or AOther.IsEmpty then
  begin
    Exit(False);
  end;

  Result := (AOther.Left <= Right) and (AOther.Right >= Left) and
    (AOther.Top <= Bottom) and (AOther.Bottom >= Top);
end;

function TSCGridRange.IntersectsRow(ARow: Integer): Boolean;
begin
  Result := (ARow >= Top) and (ARow <= Bottom);
end;

function TSCGridRange.IsEmpty: Boolean;
begin
  Result := (Right < Left) or (Bottom < Top);
end;

{$ENDREGION}

{$REGION 'TSCGridSelection'}

constructor TSCGridSelection.Create;
begin
  inherited Create;

  FRanges := TList<TSCGridRange>.Create;
end;

destructor TSCGridSelection.Destroy;
begin
  FRanges.Free;

  inherited Destroy;
end;

procedure TSCGridSelection.AddRange(const ARange: TSCGridRange);
begin
  if ARange.IsEmpty then
  begin
    Exit;
  end;

  { 겹치는 부분을 먼저 잘라내야 목록이 disjoint 로 유지된다. }
  SubtractFromAll(ARange);
  FRanges.Add(ARange);
  Coalesce;
end;

function TSCGridSelection.Bounds: TSCGridRange;
begin
  if FRanges.Count = 0 then
  begin
    Exit(TSCGridRange.Empty);
  end;

  Result := FRanges[0];

  for var I := 1 to FRanges.Count - 1 do
  begin
    var LR := FRanges[I];
    Result.Left := System.Math.Min(Result.Left, LR.Left);
    Result.Top := System.Math.Min(Result.Top, LR.Top);
    Result.Right := System.Math.Max(Result.Right, LR.Right);
    Result.Bottom := System.Math.Max(Result.Bottom, LR.Bottom);
  end;
end;

function TSCGridSelection.CellCount: Integer;
begin
  Result := 0;

  for var I := 0 to FRanges.Count - 1 do
  begin
    Result := Result + FRanges[I].CellCount;
  end;
end;

procedure TSCGridSelection.Clear;
begin
  FRanges.Clear;
end;

procedure TSCGridSelection.Coalesce;
begin
  { 세로로 맞닿고 좌우가 같은 범위, 가로로 맞닿고 상하가 같은 범위를 합친다.
    쪼개기를 반복해도 범위 수가 늘어나기만 하는 것을 막는 최소한의 정리다. }
  var LMerged := True;

  while LMerged do
  begin
    LMerged := False;

    for var I := 0 to FRanges.Count - 2 do
    begin
      for var J := I + 1 to FRanges.Count - 1 do
      begin
        var LA := FRanges[I];
        var LB := FRanges[J];

        var LVertical := (LA.Left = LB.Left) and (LA.Right = LB.Right) and
          ((LA.Bottom + 1 = LB.Top) or (LB.Bottom + 1 = LA.Top));
        var LHorizontal := (LA.Top = LB.Top) and (LA.Bottom = LB.Bottom) and
          ((LA.Right + 1 = LB.Left) or (LB.Right + 1 = LA.Left));

        if LVertical or LHorizontal then
        begin
          FRanges[I] := TSCGridRange.Create(
            System.Math.Min(LA.Left, LB.Left), System.Math.Min(LA.Top, LB.Top),
            System.Math.Max(LA.Right, LB.Right), System.Math.Max(LA.Bottom, LB.Bottom));
          FRanges.Delete(J);
          LMerged := True;

          Break;
        end;
      end;

      if LMerged then
      begin
        Break;
      end;
    end;
  end;
end;

function TSCGridSelection.Contains(ACol, ARow: Integer): Boolean;
begin
  for var I := 0 to FRanges.Count - 1 do
  begin
    if FRanges[I].Contains(ACol, ARow) then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

function TSCGridSelection.GetRange(AIndex: Integer): TSCGridRange;
begin
  if (AIndex < 0) or (AIndex >= FRanges.Count) then
  begin
    Exit(TSCGridRange.Empty);
  end;

  Result := FRanges[AIndex];
end;

function TSCGridSelection.GetRangeCount: Integer;
begin
  Result := FRanges.Count;
end;

procedure TSCGridSelection.RemoveRange(const ARange: TSCGridRange);
begin
  if ARange.IsEmpty then
  begin
    Exit;
  end;

  SubtractFromAll(ARange);
  Coalesce;
end;

procedure TSCGridSelection.SelectRange(const ARange: TSCGridRange);
begin
  FRanges.Clear;

  if not ARange.IsEmpty then
  begin
    FRanges.Add(ARange);
  end;
end;

procedure TSCGridSelection.SubtractFromAll(const ARange: TSCGridRange);
begin
  { 걸치는 범위를 위/아래/왼/오 최대 네 조각으로 쪼갠다. 쪼갠 조각은 원본과 ARange 어디에도
    겹치지 않으므로 disjoint 불변식이 유지된다. }
  for var I := FRanges.Count - 1 downto 0 do
  begin
    var LR := FRanges[I];

    if not LR.Intersects(ARange) then
    begin
      Continue;
    end;

    FRanges.Delete(I);

    { 위 조각 }
    if LR.Top < ARange.Top then
    begin
      FRanges.Add(TSCGridRange.Create(LR.Left, LR.Top, LR.Right, ARange.Top - 1));
    end;

    { 아래 조각 }
    if LR.Bottom > ARange.Bottom then
    begin
      FRanges.Add(TSCGridRange.Create(LR.Left, ARange.Bottom + 1, LR.Right, LR.Bottom));
    end;

    { 가운데 띠에서 왼쪽·오른쪽 조각 — 위/아래 조각과 겹치지 않도록 행을 좁힌다. }
    var LMidTop := System.Math.Max(LR.Top, ARange.Top);
    var LMidBottom := System.Math.Min(LR.Bottom, ARange.Bottom);

    if LMidTop <= LMidBottom then
    begin
      if LR.Left < ARange.Left then
      begin
        FRanges.Add(TSCGridRange.Create(LR.Left, LMidTop, ARange.Left - 1, LMidBottom));
      end;

      if LR.Right > ARange.Right then
      begin
        FRanges.Add(TSCGridRange.Create(ARange.Right + 1, LMidTop, LR.Right, LMidBottom));
      end;
    end;
  end;
end;

function TSCGridSelection.ToArray: TArray<TSCCellCoord>;
begin
  SetLength(Result, CellCount);
  var LIndex := 0;

  for var I := 0 to FRanges.Count - 1 do
  begin
    var LR := FRanges[I];

    for var R := LR.Top to LR.Bottom do
    begin
      for var C := LR.Left to LR.Right do
      begin
        Result[LIndex] := TSCCellCoord.Create(C, R);
        Inc(LIndex);
      end;
    end;
  end;
end;

procedure TSCGridSelection.ToggleCell(ACol, ARow: Integer);
begin
  if Contains(ACol, ARow) then
  begin
    RemoveRange(TSCGridRange.Cell(ACol, ARow));
  end
  else
  begin
    AddRange(TSCGridRange.Cell(ACol, ARow));
  end;
end;

{$ENDREGION}

end.
