unit TextEditor.SCRowLayout;

{$I TextEditor.Defines.inc}

(*
  TextEditor.SCRowLayout — 뷰 행의 세로 배치(순수, UI 무관)
  ======================================================
  뷰 행(접기·줄 바꿈이 반영된 행)마다 윗변 픽셀을 누적해 두고, 픽셀 → 행을 이진 탐색으로 푼다.
  뷰 존(글자가 아닌 빈 칸)은 붙은 행의 윗변과 글자 사이에 들어간다.
  주의: 편집기에서 줄의 화면 Y 는 이 레코드에서만 나온다 — 손으로 뷰 존 높이를 더하지 않는다.
  주의: 행 높이는 기본이 균일(LineHeight)이고, 행별 높이를 주면 그 행만 다르다(실시간 미리보기의 제목 크기).
    행의 높이도 여기서만 묻는다(RowHeight) — 줄 높이로 짐작하면 큰 행에서 캐럿·칠하기가 어긋난다.
*)

interface

type
  /// <summary>행 위에 붙는 뷰 존 하나(이미 px 로 계산된 높이).</summary>
  TSCRowZone = record
    Row: Integer;
    Height: Integer;
    ZoneIndex: Integer;
  end;
  TSCRowZones = TArray<TSCRowZone>;

  /// <summary>스크롤 앵커 — 맨 위 행이 속한 글줄과 그 글줄 안의 줄 바꿈 행 번호.</summary>
  /// <remarks>배치를 다시 지을 때 뷰 행이 아니라 이것으로 되돌아간다. 위쪽이 접히면 뷰 행 번호가 통째로 밀려
  ///   같은 행 번호가 다른 글줄을 가리키기 때문이다.</remarks>
  TSCScrollAnchor = record
    TextLine: Integer;   // 1 기반 글줄
    WrapRow: Integer;    // 그 글줄의 첫 행에서 몇 번째 행인가(0 기반)
  end;

  /// <summary>뷰 행의 세로 배치. <see cref="Build"/> 로 만든 뒤 조회한다.</summary>
  TSCRowLayout = record
  private
    FRowCount: Integer;
    FLineHeight: Integer;
    FPastEnd: Integer;
    FHeights: TArray<Integer>;     // 행별 글자 행 높이. 비었으면 균일(FLineHeight)
    FTops: TArray<Integer>;        // 길이 RowCount+1. [r] = 행 r 의 뷰 존 포함 윗변, [RowCount] = 끝 뷰 존 윗변
    FZoneAbove: TArray<Integer>;   // 길이 RowCount+1. 행 r 위 뷰 존 높이 합
    FZones: TSCRowZones;           // Row 오름차순, 같은 Row 는 추가 순서(안정 정렬)
    function  ClampRow(const ARow: Integer): Integer;
  public
    /// <summary>배치를 만든다.</summary>
    /// <param name="ARowCount">뷰 행 수(0 이상)</param>
    /// <param name="ALineHeight">행 높이 px(1 미만이면 1)</param>
    /// <param name="AZones">뷰 존. Row 는 0..ARowCount 로 잘라 쓴다</param>
    /// <param name="APastEnd">문서 끝 여백 px</param>
    /// <param name="ARowHeights">행별 글자 행 높이 px. 비우면(기본) 모든 행이 <c>ALineHeight</c> 다.
    ///   배열보다 뒤의 행과 1 미만인 값은 <c>ALineHeight</c> 로 친다.</param>
    procedure Build(const ARowCount, ALineHeight: Integer; const AZones: TSCRowZones; const APastEnd: Integer;
      const ARowHeights: TArray<Integer> = nil);
    /// <summary>행별 높이로 지었는가(하나라도 기본 높이와 다른 행이 있는가).</summary>
    function  HasRowHeights: Boolean;
    /// <summary>행 r 의 글자 행 높이 px(뷰 존 제외). 범위 밖이면 기본 높이.</summary>
    function  RowHeight(const ARow: Integer): Integer;
    /// <summary>행 r 위 뷰 존까지 포함한 윗변 px. r 은 0..RowCount 로 자른다.</summary>
    function  RowTop(const ARow: Integer): Integer;
    /// <summary>행 r 의 글자 윗변 px.</summary>
    function  RowTextTop(const ARow: Integer): Integer;
    /// <summary>행 r 위 뷰 존 높이 합.</summary>
    function  ZoneHeightAbove(const ARow: Integer): Integer;
    /// <summary>콘텐츠 Y 가 걸친 행. 뷰 존 안이면 그 칸이 붙은 행, 끝 너머면 마지막 행.</summary>
    function  RowAtY(const AY: Integer): Integer;
    /// <summary>행 r 위 뷰 존들(추가 순서).</summary>
    function  ZonesAt(const ARow: Integer): TSCRowZones;
    /// <summary>전체 높이 = 행 + 모든 뷰 존 + 문서 끝 여백.</summary>
    function  ContentHeight: Integer;
    function  RowCount: Integer;
    function  LineHeight: Integer;
    /// <summary>뷰 행이 속한 글줄 앵커를 구한다.</summary>
    /// <param name="ACache">줄 번호 캐시. [v](1 기반 뷰 행) = 1 기반 글줄, [0] 은 쓰지 않는다. 비어 있으면 행 = 글줄.</param>
    /// <param name="ARow">0 기반 뷰 행.</param>
    /// <returns>글줄과 그 글줄 안의 줄 바꿈 행 번호.</returns>
    class function AnchorAt(const ACache: array of Integer; const ARow: Integer): TSCScrollAnchor; static;
    /// <summary>앵커가 놓인 0 기반 뷰 행을 구한다.</summary>
    /// <param name="ACache">줄 번호 캐시(<c>AnchorAt</c> 과 같은 모양). 글줄 번호가 줄지 않는 순서여야 한다.</param>
    /// <param name="ARowCount">뷰 행 수.</param>
    /// <param name="AAnchor">되돌아갈 앵커.</param>
    /// <returns>그 글줄의 줄 바꿈 행(줄어 없으면 글줄의 마지막 행). 글줄이 숨었으면 앞의 보이는 글줄의 첫 행,
    ///   문서 끝을 넘었으면 마지막 글줄의 첫 행.</returns>
    class function RowOfAnchor(const ACache: array of Integer; const ARowCount: Integer;
      const AAnchor: TSCScrollAnchor): Integer; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math;
{$ENDREGION}

class function TSCRowLayout.AnchorAt(const ACache: array of Integer; const ARow: Integer): TSCScrollAnchor;
begin
  var LView := Max(ARow, 0) + 1;
  if LView >= Length(ACache) then
  begin
    Result.TextLine := LView;
    Result.WrapRow := 0;
    Exit;
  end;

  Result.TextLine := ACache[LView];
  var LFirst := LView;
  while (LFirst > 1) and (ACache[LFirst - 1] = Result.TextLine) do
  begin
    Dec(LFirst);
  end;

  Result.WrapRow := LView - LFirst;
end;

procedure TSCRowLayout.Build(const ARowCount, ALineHeight: Integer; const AZones: TSCRowZones; const APastEnd: Integer;
  const ARowHeights: TArray<Integer>);
begin
  FRowCount := Max(ARowCount, 0);
  FLineHeight := Max(ALineHeight, 1);
  FPastEnd := Max(APastEnd, 0);

  // 주의: 모든 행이 기본 높이면 배열을 들지 않는다 — 균일 배치가 기본 경로이고, 조회도 그쪽이 빠르다.
  FHeights := nil;
  for var I := 0 to Min(High(ARowHeights), FRowCount - 1) do
  begin
    if (ARowHeights[I] >= 1) and (ARowHeights[I] <> FLineHeight) then
    begin
      SetLength(FHeights, FRowCount);
      for var J := 0 to FRowCount - 1 do
      begin
        FHeights[J] := FLineHeight;
        if (J <= High(ARowHeights)) and (ARowHeights[J] >= 1) then
        begin
          FHeights[J] := ARowHeights[J];
        end;

      end;

      Break;
    end;

  end;

  SetLength(FTops, FRowCount + 1);
  SetLength(FZoneAbove, FRowCount + 1);
  for var I := 0 to FRowCount do
  begin
    FZoneAbove[I] := 0;
  end;

  // 안정 정렬 — 같은 행의 뷰 존은 추가 순서대로 그려야 코드렌즈 단추 순서가 흔들리지 않는다.
  // 주의: 행별 계수 정렬(O(RowCount + S))이다. 삽입 정렬은 뷰 존 수의 제곱이라, 추가마다 다시 짓는
  //   호출자(SQL 문장 재스캔·비교 화면의 빗금 수백 개)에서 세제곱으로 불어났다.
  var LStart: TArray<Integer>;
  SetLength(LStart, FRowCount + 2);
  for var I := 0 to High(LStart) do
  begin
    LStart[I] := 0;
  end;

  for var LZone in AZones do
  begin
    Inc(LStart[ClampRow(LZone.Row) + 1]);
  end;

  for var I := 1 to High(LStart) do
  begin
    Inc(LStart[I], LStart[I - 1]);
  end;

  SetLength(FZones, Length(AZones));
  for var LZone in AZones do
  begin
    var LCopy := LZone;
    LCopy.Row := ClampRow(LZone.Row);
    LCopy.Height := Max(LZone.Height, 0);
    FZones[LStart[LCopy.Row]] := LCopy;
    Inc(LStart[LCopy.Row]);
    Inc(FZoneAbove[LCopy.Row], LCopy.Height);
  end;

  var LY := 0;
  for var I := 0 to FRowCount - 1 do
  begin
    FTops[I] := LY;
    Inc(LY, FZoneAbove[I] + RowHeight(I));
  end;

  FTops[FRowCount] := LY;
end;

function TSCRowLayout.ClampRow(const ARow: Integer): Integer;
begin
  Result := EnsureRange(ARow, 0, FRowCount);
end;

function TSCRowLayout.ContentHeight: Integer;
begin
  if Length(FTops) = 0 then
  begin
    Exit(0);
  end;

  Result := FTops[FRowCount] + FZoneAbove[FRowCount] + FPastEnd;
end;

function TSCRowLayout.HasRowHeights: Boolean;
begin
  Result := Length(FHeights) > 0;
end;

function TSCRowLayout.LineHeight: Integer;
begin
  Result := FLineHeight;
end;

function TSCRowLayout.RowHeight(const ARow: Integer): Integer;
begin
  if (ARow >= 0) and (ARow < Length(FHeights)) then
  begin
    Exit(FHeights[ARow]);
  end;

  Result := Max(FLineHeight, 1);
end;

function TSCRowLayout.RowAtY(const AY: Integer): Integer;
begin
  if FRowCount = 0 then
  begin
    Exit(0);
  end;

  // FTops[r] <= AY 인 가장 큰 r(0..RowCount-1)
  var LLow := 0;
  var LHigh := FRowCount - 1;
  Result := 0;
  while LLow <= LHigh do
  begin
    var LMid := (LLow + LHigh) shr 1;
    if FTops[LMid] <= AY then
    begin
      Result := LMid;
      LLow := LMid + 1;
    end
    else
    begin
      LHigh := LMid - 1;
    end;
  end;
end;

function TSCRowLayout.RowCount: Integer;
begin
  Result := FRowCount;
end;

class function TSCRowLayout.RowOfAnchor(const ACache: array of Integer; const ARowCount: Integer;
  const AAnchor: TSCScrollAnchor): Integer;
begin
  if ARowCount <= 0 then
  begin
    Exit(0);
  end;

  var LAnchor := Max(AAnchor.TextLine, 1);
  var LLast := Min(ARowCount, High(ACache));
  if LLast < 1 then
  begin
    Exit(EnsureRange(LAnchor - 1 + Max(AAnchor.WrapRow, 0), 0, ARowCount - 1));
  end;

  // ACache[v] >= LAnchor 인 가장 작은 v(1..LLast). 없으면 LLast + 1.
  var LLow := 1;
  var LHigh := LLast;
  var LFound := LLast + 1;
  while LLow <= LHigh do
  begin
    var LMid := (LLow + LHigh) shr 1;
    if ACache[LMid] >= LAnchor then
    begin
      LFound := LMid;
      LHigh := LMid - 1;
    end
    else
    begin
      LLow := LMid + 1;
    end;
  end;

  if (LFound <= LLast) and (ACache[LFound] = LAnchor) then
  begin
    // 줄 바꿈이 줄어 그 행이 없으면 글줄의 마지막 행에 멈춘다
    var LView := LFound;
    var LWrap := AAnchor.WrapRow;
    while (LWrap > 0) and (LView < LLast) and (ACache[LView + 1] = LAnchor) do
    begin
      Inc(LView);
      Dec(LWrap);
    end;

    Exit(LView - 1);
  end;

  if LFound <= 1 then
  begin
    Exit(0);
  end;

  // 앵커 글줄이 숨었거나(접힘) 문서 끝을 넘었다 — 앞의 보이는 글줄의 첫 행으로 간다
  var LPrev := LFound - 1;
  var LText := ACache[LPrev];
  while (LPrev > 1) and (ACache[LPrev - 1] = LText) do
  begin
    Dec(LPrev);
  end;

  Result := LPrev - 1;
end;

function TSCRowLayout.RowTextTop(const ARow: Integer): Integer;
begin
  if Length(FTops) = 0 then
  begin
    Exit(0);
  end;

  var LRow := ClampRow(ARow);
  Result := RowTop(LRow) + FZoneAbove[LRow];
end;

function TSCRowLayout.RowTop(const ARow: Integer): Integer;
begin
  if Length(FTops) = 0 then
  begin
    Exit(0);
  end;

  Result := FTops[ClampRow(ARow)];
end;

function TSCRowLayout.ZoneHeightAbove(const ARow: Integer): Integer;
begin
  if Length(FZoneAbove) = 0 then
  begin
    Exit(0);
  end;

  Result := FZoneAbove[ClampRow(ARow)];
end;

function TSCRowLayout.ZonesAt(const ARow: Integer): TSCRowZones;
begin
  // FZones 는 Row 오름차순이다 — 그 행의 첫 칸을 이진 탐색으로 찾고 그 구간만 복사한다.
  //   그리기가 보이는 행마다 부르므로 전체 순회는 뷰 존 수만큼 매 프레임 곱해진다.
  var LLow := 0;
  var LHigh := High(FZones);
  var LFirst := Length(FZones);
  while LLow <= LHigh do
  begin
    var LMid := (LLow + LHigh) shr 1;
    if FZones[LMid].Row >= ARow then
    begin
      LFirst := LMid;
      LHigh := LMid - 1;
    end
    else
    begin
      LLow := LMid + 1;
    end;
  end;

  var LLast := LFirst;
  while (LLast < Length(FZones)) and (FZones[LLast].Row = ARow) do
  begin
    Inc(LLast);
  end;

  Result := Copy(FZones, LFirst, LLast - LFirst);
end;

end.
