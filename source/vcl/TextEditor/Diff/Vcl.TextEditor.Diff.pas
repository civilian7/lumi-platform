unit Vcl.TextEditor.Diff;

{$I Vcl.TextEditor.Defines.inc}

(*
  TextEditor.SCDiff — diff 알고리즘 + 행 모델 (순수, UI 무관)
  =========================================================
  Myers O(ND) 라인 diff → side-by-side 정렬용 행 목록(TDiffRow). 인접한 삭제+삽입은
  drkModified 로 묶어 좌/우를 한 행에 배치(나머지는 added/deleted, 그 외 equal).
  문자 단위(인라인)는 공통 prefix/suffix 트림으로 변경 범위 1개씩 산출.

  Monaco DiffEditor 를 기준 모델로 함(알고리즘은 git 계열 Myers).
  순수 함수라 단위테스트 가능.

  주의: 큰 문서 대비: MyersDiff 는 공통 앞뒤를 먼저 잘라 가운데만 비교하고, 그래도 편집
  거리가 MYERS_MAX_D 를 넘으면 통째 교체로 물러난다(유효하지만 최소는 아닌 스크립트).
  PairModifiedLines 도 D×I 가 PAIR_MAX_PRODUCT 를 넘으면 유사도 탐색 대신 위치로 짝짓는다.
  Task 6(타이핑마다 재비교)이 이 층 위에 서므로 두 상한 모두 실측 근거가 있다.
*)

{$REGION 'uses'}
interface

uses
  System.SysUtils,
  System.Types,
  System.Math;
{$ENDREGION}

type
  TDiffRowKind = (
    drkEqual,
    drkModified,
    drkAdded,
    drkDeleted
  );

  TDiffRow = record
    LeftLine: Integer;   // 원본(old) 0-base 줄, -1 = filler
    RightLine: Integer;  // 신규(new) 0-base 줄, -1 = filler
    Kind: TDiffRowKind;
  end;
  TDiffRows = TArray<TDiffRow>;

  TDiffCharRange = record
    StartCol: Integer;  // 0-base 시작
    Len: Integer;
  end;
  TDiffCharRanges = TArray<TDiffCharRange>;

  TDiffEditKind = (sekEqual, sekDelete, sekInsert);

  TDiffEdit = record
    Kind: TDiffEditKind;
    AIndex: Integer; // old 줄 인덱스(삭제/동등), 그 외 -1
    BIndex: Integer; // new 줄 인덱스(삽입/동등), 그 외 -1
  end;
  TDiffEdits = TArray<TDiffEdit>;

  TDiffHunk = record
    FirstRow: Integer;     // 행 목록 인덱스(포함)
    LastRow: Integer;      // (포함)
    LeftStart: Integer;    // old 0기반 첫 줄. 순수 추가면 「그 뒤에 올 old 줄」
    LeftCount: Integer;
    RightStart: Integer;   // new 0기반 첫 줄. 순수 삭제면 「그 뒤에 올 new 줄」
    RightCount: Integer;
  end;
  TDiffHunks = TArray<TDiffHunk>;

  TDiffFold = record     // 좌우 같은 길이의 같은 구간 중 접을 부분(0기반, 포함)
    LeftFrom: Integer;
    LeftTo: Integer;
    RightFrom: Integer;
    RightTo: Integer;
  end;
  TDiffFolds = TArray<TDiffFold>;

  /// <summary>다른 자리로 옮겨진 줄 덩어리 한 짝 — 왼쪽에서 지워진 줄과 오른쪽에 더해진 줄이 비교용 줄로 똑같다.</summary>
  TDiffMove = record
    /// <summary>왼쪽(old) 0 기반 첫 줄.</summary>
    LeftStart: Integer;
    /// <summary>오른쪽(new) 0 기반 첫 줄.</summary>
    RightStart: Integer;
    /// <summary>줄 수 — 좌우가 같다(정확히 같은 줄만 짝짓는다).</summary>
    Count: Integer;
    /// <summary>왼쪽 덩어리가 든 헌크(BuildHunks 결과 인덱스).</summary>
    LeftHunk: Integer;
    /// <summary>오른쪽 덩어리가 든 헌크 — 늘 <c>LeftHunk</c> 와 다르다.</summary>
    RightHunk: Integer;
  end;
  TDiffMoves = TArray<TDiffMove>;

/// <summary>텍스트를 줄 배열로 분할(#13#10/#13 → #10 정규화).</summary>
function SplitLines(const AText: string): TArray<string>;
/// <summary>Myers O(ND) 로 두 줄 배열의 편집 스크립트(순방향 순서) 산출. 공통 앞뒤는 잘라서
/// 가운데만 비교하고, 그래도 편집 거리가 MYERS_MAX_D 를 넘으면 가운데 전체를 삭제+삽입으로
/// 돌려준다(유효한 스크립트, 최소는 아님).</summary>
function MyersDiff(const AOld, ANew: TArray<string>): TDiffEdits;
/// <summary>편집 스크립트를 side-by-side 정렬 행으로 변환(삭제+삽입 → modified 페어링).</summary>
function BuildRows(const AEdits: TDiffEdits): TDiffRows;
/// <summary>두 줄 배열의 정렬 행을 한 번에 산출(MyersDiff + BuildRowsPaired).</summary>
function DiffLines(const AOld, ANew: TArray<string>): TDiffRows;
/// <summary>두 문자열의 변경 범위(공통 prefix/suffix 트림). 차이 없으면 False.</summary>
function DiffCharsRanges(const AOld, ANew: string; out AOldRange, ANewRange: TDiffCharRange): Boolean;
/// <summary>공백 정규화 — 좌우 트림 + 내부 공백/탭 런을 단일 공백으로(공백무시 diff 비교용).</summary>
function NormalizeWhitespace(const ALine: string): string;
/// <summary>삭제·추가 목록을 닮은 것끼리 순서를 지키며 짝짓는다(유사도 ≥ PAIR_SIMILARITY).
/// D×I 가 PAIR_MAX_PRODUCT 를 넘으면 유사도 탐색 대신 앞에서부터 위치로 짝짓는다.</summary>
/// <param name="AOld">삭제된 줄(원본의 부분집합, 원문 순서)</param>
/// <param name="ANew">추가된 줄(신규의 부분집합, 원문 순서)</param>
/// <returns>짝지어진 (old 인덱스, new 인덱스) 목록. 원소 순서는 원문 순서를 보존하며 교차 짝은 만들지 않는다.</returns>
function PairModifiedLines(const AOld, ANew: TArray<string>): TArray<TPoint>;
/// <summary>편집 스크립트를 side-by-side 정렬 행으로 변환. 수정 짝은 PairModifiedLines 로 정한다(위치 기반 짝짓기 폐기).</summary>
function BuildRowsPaired(const AEdits: TDiffEdits; const AOld, ANew: TArray<string>): TDiffRows;
/// <summary>낱말 단위로 바뀐 구간을 찾는다. 절반 넘게 바뀌었거나 두 줄이 같으면 False(구간 비움) — 그런 줄은 줄 배경만 칠한다.</summary>
/// <param name="AOldRanges">old 쪽 바뀐 낱말 구간(0기반 열, 붙어 있는 낱말은 하나로 합침)</param>
/// <param name="ANewRanges">new 쪽 바뀐 낱말 구간</param>
/// <returns>강조할 구간이 있으면 True, 절반 넘게 바뀌었거나 같으면 False</returns>
function DiffWordRanges(const AOld, ANew: string; out AOldRanges, ANewRanges: TDiffCharRanges): Boolean;
/// <summary>정렬 행 목록을 연속된 변경 구간(헌크) 단위로 묶는다. 헌크 사이의 동일 줄은 포함하지 않는다.</summary>
/// <param name="ARows">BuildRowsPaired 등으로 만든 정렬 행 목록</param>
/// <returns>변경 구간 목록(행 인덱스·좌우 시작줄·개수)</returns>
function BuildHunks(const ARows: TDiffRows): TDiffHunks;
/// <summary>변경 없는(equal) 구간 중 앞뒤로 AContext 줄만 남기고 접을 수 있는 범위를 찾는다.</summary>
/// <param name="ARows">BuildRowsPaired 등으로 만든 정렬 행 목록</param>
/// <param name="AContext">접은 구간 앞뒤로 남길 줄 수</param>
/// <returns>접을 수 있는 좌우 줄 범위 목록(0기반, 포함). 문맥을 뺀 나머지가 2줄 미만이면 접지 않는다</returns>
function UnchangedFolds(const ARows: TDiffRows; const AContext: Integer): TDiffFolds;
/// <summary>한 헌크에서 지워진 줄 덩어리가 <b>다른</b> 헌크에 그대로 더해진 곳(옮겨진 코드)을 찾는다.</summary>
/// <param name="ARows">BuildRowsPaired 로 만든 정렬 행 목록.</param>
/// <param name="AHunks">변경으로 세는 헌크 — 여기 든 행의 줄만 후보다(빈 줄 무시로 뺀 헌크는 넘기지 않으면 빠진다).</param>
/// <param name="AOld">왼쪽 비교용 줄(무시 옵션 정규화가 끝난 열쇠) — 행을 만들 때 쓴 것과 같아야 한다.</param>
/// <param name="ANew">오른쪽 비교용 줄.</param>
/// <returns>옮겨진 짝 목록(왼쪽 줄 순). 덩어리는 MOVE_MIN_LINES 줄 이상이고, 처음·끝 줄이 빈 줄이 아니며(빈 줄뿐인
///   덩어리는 그래서 빠진다), 좌우 각각 한 헌크 안에서 연속이다. 한 줄은 한 짝에만 든다 — 같은 덩어리가 두 곳에 더해졌으면
///   먼저 나온 자리 하나만 짝짓는다. 같은 헌크 안의 삭제·추가(제자리 수정)는 옮김이 아니다.</returns>
/// <remarks>
///   비교용 줄이 정확히 같은 것만 본다(근사 일치 없음). 후보는 해시(사전)로 찾고, 한 줄에서 볼 후보는
///   MOVE_MAX_CANDIDATES 개, 한 덩어리는 MOVE_MAX_LINES 줄까지다(더 길면 이어지는 짝으로 나뉜다). 한쪽의 변경 줄이
///   MOVE_MAX_CHANGED_LINES 를 넘으면(사실상 통째 재작성) 찾지 않는다.
/// </remarks>
function DetectMovedBlocks(const ARows: TDiffRows; const AHunks: TDiffHunks;
  const AOld, ANew: TArray<string>): TDiffMoves;

/// <summary>git diff 와 같은 통합 diff 텍스트 — <c>--- AOldName</c>, <c>+++ ANewName</c>, 헌크마다
///   <c>@@ -a,b +c,d @@</c> 와 앞뒤 AContext 줄. 같으면 빈 문자열.</summary>
/// <remarks>AHunkCount: 헌크 수(가까운 변경은 git 처럼 한 헌크로 합친다).</remarks>
function UnifiedDiff(const AOld, ANew: TArray<string>; const AOldName, ANewName: string; AContext: Integer;
  out AHunkCount: Integer): string;

const
  PAIR_SIMILARITY = 0.4;     // 이 이상 닮아야 한 줄의 수정으로 본다

  WORD_CHANGE_LIMIT = 0.5;   // 이 비율을 넘게 바뀌면 낱말 강조를 생략

  // 유사도 탐색은 D×I 번 LineSimilarity 를 부른다 — 헌크가 크면(예: 파일 전체 재작성)
  // 값싼 위치 짝짓기로 떨어진다. 200×200 을 예로 든 상한(뷰어가 어차피 DiffWordRanges 로
  // 한 줄 단위 낱말 강조를 다시 걸러 준다).
  PAIR_MAX_PRODUCT = 40000;

  // 두 줄 길이 합이 이보다 크면 DiffCharsRanges(공통 prefix/suffix 트림) 자체가 비싸다 —
  // 유사도 탐색에서는 그 쌍을 닮지 않은 것(0)으로 본다.
  PAIR_MAX_LINE_LEN = 2000;

  // Myers O(ND) 는 실제 편집 거리 D 에 비례해 메모리(트레이스)·시간이 는다. 완전히 다른
  // 5000줄 재작성이면 D≈10000 이라 트레이스가 수백MB 로 는다 — 이 상한을 넘으면 최소
  // 스크립트를 포기하고 통째 교체(유효하지만 최소는 아님)로 돌아간다.
  MYERS_MAX_D = 2000;

  // 옮겨진 코드 — VS Code 의 기준(3줄)을 따른다. 두 줄짜리는 `end;`·`}` 처럼 흔한 줄끼리 우연히 맞기 쉽다.
  MOVE_MIN_LINES = 3;
  // 같은 줄이 여러 번 나오면(빈 줄 사이의 `end;` 등) 후보가 줄 수만큼 는다 — 줄마다 앞에서부터 이만큼만 본다.
  MOVE_MAX_CANDIDATES = 16;
  // 한 덩어리를 늘려 보는 상한 — 후보마다의 비교 비용을 묶는다. 더 긴 덩어리는 이어지는 짝 여럿이 된다.
  MOVE_MAX_LINES = 1000;
  // 한쪽 변경 줄이 이보다 많으면 통째 재작성이다 — 옮김을 가려 봐야 읽을 거리가 되지 않고 사전만 커진다.
  MOVE_MAX_CHANGED_LINES = 50000;

implementation

{$REGION 'uses'}
uses
  System.Character,
  System.Generics.Collections;
{$ENDREGION}

type
  // 주의: 값 하나 늘 때마다 배열을 통째로 복사(Result := Result + [x])하면 O(n²) 다. 용량을
  // 두 배씩 늘리고 끝에 한 번만 자르는 성장 목록 — 이 유닛의 모든 「모으기」가 이것을 쓴다.
  TGrowList<T> = record
    Items: TArray<T>;
    Count: Integer;
    procedure Init;
    procedure Add(const AItem: T);
    function Done: TArray<T>;
  end;

procedure TGrowList<T>.Init;
begin
  Items := nil;
  Count := 0;
end;

procedure TGrowList<T>.Add(const AItem: T);
begin
  if Count >= Length(Items) then
  begin
    SetLength(Items, Max(4, Length(Items) * 2));
  end;

  Items[Count] := AItem;
  Inc(Count);
end;

function TGrowList<T>.Done: TArray<T>;
begin
  SetLength(Items, Count);
  Result := Items;
end;

function SplitLines(const AText: string): TArray<string>;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

function NormalizeWhitespace(const ALine: string): string;
begin
  var LSB := TStringBuilder.Create;
  try
    var LInWs := False;
    for var LI := 1 to Length(ALine) do
    begin
      if CharInSet(ALine[LI], [#9, ' ']) then
        LInWs := True
      else
      begin
        if LInWs and (LSB.Length > 0) then
          LSB.Append(' ');
        LInWs := False;
        LSB.Append(ALine[LI]);
      end;
    end;
    Result := LSB.ToString;
  finally
    LSB.Free;
  end;
end;

// 잘라낸 가운데 구간만 도는 O(ND) 본체. d 가 MYERS_MAX_D 를 넘으면 최소 스크립트를
// 포기하고 가운데 전체를 삭제+삽입으로 돌려준다 — 유효한 편집 스크립트이지만 최소는 아니다.
function MyersDiffBounded(const AOld, ANew: TArray<string>): TDiffEdits;
var
  LTrace: TArray<TArray<Integer>>;

  function NewEdit(AKind: TDiffEditKind; AAI, ABI: Integer): TDiffEdit;
  begin
    Result.Kind := AKind;
    Result.AIndex := AAI;
    Result.BIndex := ABI;
  end;

  function FullReplace: TDiffEdits;
  begin
    SetLength(Result, Length(AOld) + Length(ANew));
    var LN := 0;
    for var LI := 0 to High(AOld) do
    begin
      Result[LN] := NewEdit(sekDelete, LI, -1);
      Inc(LN);
    end;

    for var LI := 0 to High(ANew) do
    begin
      Result[LN] := NewEdit(sekInsert, -1, LI);
      Inc(LN);
    end;
  end;

begin
  Result := nil;
  var LN := Length(AOld);
  var LM := Length(ANew);
  var LMax := LN + LM;

  // 동일/빈 입력 빠른 처리
  if LMax = 0 then
  begin
    Exit;
  end;

  var LBound := Min(LMax, MYERS_MAX_D);

  // V[k] : k 대각선에서 도달한 최대 x. d 는 LBound 를 못 넘으므로 |k|<=LBound 뿐이다 —
  // 인덱스는 k+LBound 로 오프셋(가운데 길이 LMax 와 무관하게 폭이 고정된다).
  var LV: TArray<Integer>;
  SetLength(LV, 2 * LBound + 1);

  // 실제로 쓰는 것은 최대 LBound+1 단계뿐 — 미리 잡아 두면 단계마다의 재할당이 없다.
  SetLength(LTrace, LBound + 1);

  var LFound := False;
  var LFoundD := 0;
  for var LD := 0 to LBound do
  begin
    // 주의: 단계 d 에서 실제 쓰는 대각선은 k∈[-d,d] 뿐이다 — 그 구간만 저장한다. 전체(LV)를
    // 그대로 복사하면 트레이스 총량이 O(LBound×LMax) 로 가운데 길이에 비례해 는다
    // (10만 줄씩이면 수GB). 이렇게 좁히면 O(LBound²)(≈16MB, MYERS_MAX_D=2000 기준)로 묶인다.
    LTrace[LD] := Copy(LV, LBound - LD, 2 * LD + 1);

    var LK := -LD;
    while LK <= LD do
    begin
      var LX: Integer;
      if (LK = -LD) or ((LK <> LD) and (LV[LK - 1 + LBound] < LV[LK + 1 + LBound])) then
        LX := LV[LK + 1 + LBound]        // 아래로(삽입)
      else
        LX := LV[LK - 1 + LBound] + 1;   // 오른쪽으로(삭제)

      var LY := LX - LK;

      // 대각선(동등) 따라 전진
      while (LX < LN) and (LY < LM) and (AOld[LX] = ANew[LY]) do
      begin
        Inc(LX);
        Inc(LY);
      end;

      LV[LK + LBound] := LX;

      if (LX >= LN) and (LY >= LM) then
      begin
        LFound := True;
        LFoundD := LD;
        Break;
      end;

      Inc(LK, 2);
    end;

    if LFound then
    begin
      Break;
    end;
  end;

  if not LFound then
  begin
    // d 상한을 넘었다 — 정확한 최소 스크립트를 포기하고 통째 교체로 유효성만 지킨다.
    Exit(FullReplace);
  end;

  // 역추적 → 역순 편집(성장 목록) 누적 후 뒤집기
  var LRev: TGrowList<TDiffEdit>;
  LRev.Init;
  var LX := LN;
  var LY := LM;
  for var LD := LFoundD downto 1 do
  begin
    // LTrace[LD] 는 이제 k∈[-LD,LD] 만 담은 좁은 배열이다 — 오프셋은 LMax 가 아니라 LD.
    var LVPrev := LTrace[LD];
    var LK := LX - LY;

    var LPrevK: Integer;
    if (LK = -LD) or ((LK <> LD) and (LVPrev[LK - 1 + LD] < LVPrev[LK + 1 + LD])) then
      LPrevK := LK + 1
    else
      LPrevK := LK - 1;

    var LPrevX := LVPrev[LPrevK + LD];
    var LPrevY := LPrevX - LPrevK;

    // (LX,LY) 에서 (LPrevX+1?,..) 까지의 대각선 = 동등 이동
    while (LX > LPrevX) and (LY > LPrevY) do
    begin
      LRev.Add(NewEdit(sekEqual, LX - 1, LY - 1));
      Dec(LX);
      Dec(LY);
    end;

    if LX = LPrevX then
      LRev.Add(NewEdit(sekInsert, -1, LPrevY))   // 아래 이동 = 삽입
    else
      LRev.Add(NewEdit(sekDelete, LPrevX, -1));  // 오른쪽 이동 = 삭제

    LX := LPrevX;
    LY := LPrevY;
  end;

  // D=0 구간(맨 앞 공통 대각선) 처리
  while (LX > 0) and (LY > 0) do
  begin
    LRev.Add(NewEdit(sekEqual, LX - 1, LY - 1));
    Dec(LX);
    Dec(LY);
  end;

  // 뒤집어 순방향으로
  var LRevArr := LRev.Done;
  SetLength(Result, Length(LRevArr));
  for var LI := 0 to High(LRevArr) do
  begin
    Result[LI] := LRevArr[High(LRevArr) - LI];
  end;
end;

function MyersDiff(const AOld, ANew: TArray<string>): TDiffEdits;
begin
  var LN := Length(AOld);
  var LM := Length(ANew);

  // 공통 앞·뒤를 먼저 잘라낸다 — 실제 편집은 대부분 국소적이라 이것만으로도 가운데가
  // 크게 줄어든다(전체 재작성처럼 정말 다른 경우에만 가운데가 그대로 크다).
  var LPrefix := 0;
  while (LPrefix < LN) and (LPrefix < LM) and (AOld[LPrefix] = ANew[LPrefix]) do
  begin
    Inc(LPrefix);
  end;

  var LSuffix := 0;
  while (LSuffix < LN - LPrefix) and (LSuffix < LM - LPrefix) and
    (AOld[LN - 1 - LSuffix] = ANew[LM - 1 - LSuffix]) do
  begin
    Inc(LSuffix);
  end;

  var LMidOld := Copy(AOld, LPrefix, LN - LPrefix - LSuffix);
  var LMidNew := Copy(ANew, LPrefix, LM - LPrefix - LSuffix);
  var LMidEdits := MyersDiffBounded(LMidOld, LMidNew);

  var LGrow: TGrowList<TDiffEdit>;
  LGrow.Init;

  var LEdit: TDiffEdit;
  for var LI := 0 to LPrefix - 1 do
  begin
    LEdit.Kind := sekEqual;
    LEdit.AIndex := LI;
    LEdit.BIndex := LI;
    LGrow.Add(LEdit);
  end;

  // 가운데 결과의 인덱스는 잘라낸 조각 기준(0부터) — 앞쪽 길이만큼 되돌린다.
  for var LMidEdit in LMidEdits do
  begin
    LEdit := LMidEdit;
    if LEdit.AIndex >= 0 then
    begin
      Inc(LEdit.AIndex, LPrefix);
    end;

    if LEdit.BIndex >= 0 then
    begin
      Inc(LEdit.BIndex, LPrefix);
    end;

    LGrow.Add(LEdit);
  end;

  for var LI := 0 to LSuffix - 1 do
  begin
    LEdit.Kind := sekEqual;
    LEdit.AIndex := LN - LSuffix + LI;
    LEdit.BIndex := LM - LSuffix + LI;
    LGrow.Add(LEdit);
  end;

  Result := LGrow.Done;
end;

function BuildRows(const AEdits: TDiffEdits): TDiffRows;
var
  LPendDel: TArray<Integer>;
  LPendIns: TArray<Integer>;

  procedure AddRow(ALeft, ARight: Integer; AKind: TDiffRowKind);
  begin
    var LRow: TDiffRow;
    LRow.LeftLine := ALeft;
    LRow.RightLine := ARight;
    LRow.Kind := AKind;
    Result := Result + [LRow];
  end;

  procedure Flush;
  begin
    var LPaired := Min(Length(LPendDel), Length(LPendIns));
    for var LI := 0 to LPaired - 1 do
      AddRow(LPendDel[LI], LPendIns[LI], drkModified);
    for var LI := LPaired to High(LPendDel) do
      AddRow(LPendDel[LI], -1, drkDeleted);
    for var LI := LPaired to High(LPendIns) do
      AddRow(-1, LPendIns[LI], drkAdded);
    LPendDel := nil;
    LPendIns := nil;
  end;

begin
  Result := nil;
  for var LEdit in AEdits do
  begin
    case LEdit.Kind of
      sekDelete:
        LPendDel := LPendDel + [LEdit.AIndex];
      sekInsert:
        LPendIns := LPendIns + [LEdit.BIndex];
      sekEqual:
        begin
          Flush;
          AddRow(LEdit.AIndex, LEdit.BIndex, drkEqual);
        end;
    end;
  end;
  Flush;
end;

// 두 줄의 닮은 정도(0~1) — DiffCharsRanges 로 바뀐 글자 수를 재어 비율로 뒤집는다.
function LineSimilarity(const AOld, ANew: string): Double;
begin
  var LMax := Max(Length(AOld), Length(ANew));
  if LMax = 0 then
  begin
    Exit(1);
  end;

  // 두 줄이 너무 길면 트림(DiffCharsRanges) 자체가 비싸다 — 닮음 탐색에서는 제외한다.
  if Length(AOld) + Length(ANew) > PAIR_MAX_LINE_LEN then
  begin
    Exit(0);
  end;

  var LOldR: TDiffCharRange;
  var LNewR: TDiffCharRange;
  if not DiffCharsRanges(AOld, ANew, LOldR, LNewR) then
  begin
    Exit(1);
  end;

  Result := (LMax - Max(LOldR.Len, LNewR.Len)) / LMax;
end;

function PairModifiedLines(const AOld, ANew: TArray<string>): TArray<TPoint>;
begin
  var LOldCount := Length(AOld);
  var LNewCount := Length(ANew);

  // 유사도 탐색은 D×I 번 LineSimilarity 를 부른다 — 헌크가 크면(예: 파일 전체 재작성)
  // 값싼 위치 짝짓기로 떨어진다. 낱말 강조는 뷰어가 DiffWordRanges 로 다시 거른다.
  if Int64(LOldCount) * Int64(LNewCount) > PAIR_MAX_PRODUCT then
  begin
    var LN := Min(LOldCount, LNewCount);
    SetLength(Result, LN);
    for var LK := 0 to LN - 1 do
    begin
      Result[LK] := TPoint.Create(LK, LK);
    end;

    Exit;
  end;

  // 짝은 많아야 min(old,new) 쌍 — 미리 상한만큼 잡고 끝에 한 번만 자른다(재할당 없음).
  SetLength(Result, Min(LOldCount, LNewCount));
  var LCount := 0;
  var LFrom := 0;
  for var I := 0 to LOldCount - 1 do
  begin
    for var J := LFrom to LNewCount - 1 do
    begin
      if LineSimilarity(AOld[I], ANew[J]) >= PAIR_SIMILARITY then
      begin
        Result[LCount] := TPoint.Create(I, J);
        Inc(LCount);
        LFrom := J + 1;
        Break;
      end;
    end;
  end;

  SetLength(Result, LCount);
end;

function BuildRowsPaired(const AEdits: TDiffEdits; const AOld, ANew: TArray<string>): TDiffRows;
var
  LRows: TGrowList<TDiffRow>;
  LPendDel: TGrowList<Integer>;
  LPendIns: TGrowList<Integer>;

  procedure AddRow(ALeft, ARight: Integer; AKind: TDiffRowKind);
  begin
    var LRow: TDiffRow;
    LRow.LeftLine := ALeft;
    LRow.RightLine := ARight;
    LRow.Kind := AKind;
    LRows.Add(LRow);
  end;

  procedure Flush;
  begin
    var LOldLines: TArray<string>;
    var LNewLines: TArray<string>;
    SetLength(LOldLines, LPendDel.Count);
    for var LIdx := 0 to LPendDel.Count - 1 do
    begin
      LOldLines[LIdx] := AOld[LPendDel.Items[LIdx]];
    end;

    SetLength(LNewLines, LPendIns.Count);
    for var LIdx := 0 to LPendIns.Count - 1 do
    begin
      LNewLines[LIdx] := ANew[LPendIns.Items[LIdx]];
    end;

    var LPairs := PairModifiedLines(LOldLines, LNewLines);
    var LD := 0;
    var LI := 0;
    for var LPair in LPairs do
    begin
      // 짝 앞의 짝 없는 삭제·추가를 먼저 — 순서가 원문 순서와 같아야 뷰 존 자리가 맞는다.
      while LD < LPair.X do
      begin
        AddRow(LPendDel.Items[LD], -1, drkDeleted);
        Inc(LD);
      end;

      while LI < LPair.Y do
      begin
        AddRow(-1, LPendIns.Items[LI], drkAdded);
        Inc(LI);
      end;

      AddRow(LPendDel.Items[LD], LPendIns.Items[LI], drkModified);
      Inc(LD);
      Inc(LI);
    end;

    while LD < LPendDel.Count do
    begin
      AddRow(LPendDel.Items[LD], -1, drkDeleted);
      Inc(LD);
    end;

    while LI < LPendIns.Count do
    begin
      AddRow(-1, LPendIns.Items[LI], drkAdded);
      Inc(LI);
    end;

    LPendDel.Init;
    LPendIns.Init;
  end;

begin
  LRows.Init;
  LPendDel.Init;
  LPendIns.Init;
  for var LEdit in AEdits do
  begin
    case LEdit.Kind of
      sekDelete:
        LPendDel.Add(LEdit.AIndex);
      sekInsert:
        LPendIns.Add(LEdit.BIndex);
      sekEqual:
        begin
          Flush;
          AddRow(LEdit.AIndex, LEdit.BIndex, drkEqual);
        end;
    end;
  end;
  Flush;
  Result := LRows.Done;
end;

function DiffLines(const AOld, ANew: TArray<string>): TDiffRows;
begin
  Result := BuildRowsPaired(MyersDiff(AOld, ANew), AOld, ANew);
end;

function DiffCharsRanges(const AOld, ANew: string; out AOldRange, ANewRange: TDiffCharRange): Boolean;
begin
  if AOld = ANew then
  begin
    AOldRange.StartCol := 0; AOldRange.Len := 0;
    ANewRange.StartCol := 0; ANewRange.Len := 0;
    Exit(False);
  end;

  var LLenA := Length(AOld);
  var LLenB := Length(ANew);

  // 공통 prefix
  var LPre := 0;
  while (LPre < LLenA) and (LPre < LLenB) and (AOld[LPre + 1] = ANew[LPre + 1]) do
    Inc(LPre);

  // 공통 suffix (prefix 와 겹치지 않게)
  var LSuf := 0;
  while (LSuf < (LLenA - LPre)) and (LSuf < (LLenB - LPre)) and
    (AOld[LLenA - LSuf] = ANew[LLenB - LSuf]) do
    Inc(LSuf);

  AOldRange.StartCol := LPre;
  AOldRange.Len := LLenA - LPre - LSuf;
  ANewRange.StartCol := LPre;
  ANewRange.Len := LLenB - LPre - LSuf;
  Result := True;
end;

type
  TWordToken = record
    Text: string;
    Start: Integer;   // 0기반 열
  end;

// 낱말 문자 — 식별자 덩어리를 이룬다(한글 음절도 Unicode 상 문자라 포함된다).
function IsWordChar(const AChar: Char): Boolean;
begin
  Result := AChar.IsLetterOrDigit or (AChar = '_');
end;

// 낱말 = 식별자 덩어리 / 공백 덩어리 / 그 밖의 한 글자(서로게이트 쌍은 한 글자로 친다)
function Tokenize(const AText: string): TArray<TWordToken>;
begin
  var LTokens: TGrowList<TWordToken>;
  LTokens.Init;
  var I := 1;
  while I <= Length(AText) do
  begin
    var LStart := I;
    if IsWordChar(AText[I]) then
    begin
      while (I <= Length(AText)) and IsWordChar(AText[I]) do
      begin
        Inc(I);
      end;
    end
    else
    if CharInSet(AText[I], [' ', #9]) then
    begin
      while (I <= Length(AText)) and CharInSet(AText[I], [' ', #9]) do
      begin
        Inc(I);
      end;
    end
    else
    if AText[I].IsHighSurrogate and (I < Length(AText)) then
    begin
      Inc(I, 2);
    end
    else
    begin
      Inc(I);
    end;

    var LToken: TWordToken;
    LToken.Text := Copy(AText, LStart, I - LStart);
    LToken.Start := LStart - 1;
    LTokens.Add(LToken);
  end;

  Result := LTokens.Done;
end;

function TokenTexts(const ATokens: TArray<TWordToken>): TArray<string>;
begin
  SetLength(Result, Length(ATokens));
  for var I := 0 to High(ATokens) do
  begin
    Result[I] := ATokens[I].Text;
  end;
end;

// 붙어 있는 바뀐 낱말을 한 구간으로 합친다.
procedure AppendRange(var ARanges: TGrowList<TDiffCharRange>; const AToken: TWordToken);
begin
  if (ARanges.Count > 0) and
    (ARanges.Items[ARanges.Count - 1].StartCol + ARanges.Items[ARanges.Count - 1].Len = AToken.Start) then
  begin
    Inc(ARanges.Items[ARanges.Count - 1].Len, Length(AToken.Text));
  end
  else
  begin
    var LRange: TDiffCharRange;
    LRange.StartCol := AToken.Start;
    LRange.Len := Length(AToken.Text);
    ARanges.Add(LRange);
  end;
end;

function DiffWordRanges(const AOld, ANew: string; out AOldRanges, ANewRanges: TDiffCharRanges): Boolean;
begin
  AOldRanges := nil;
  ANewRanges := nil;
  if AOld = ANew then
  begin
    Exit(False);
  end;

  var LOldTok := Tokenize(AOld);
  var LNewTok := Tokenize(ANew);
  var LOldGrow: TGrowList<TDiffCharRange>;
  var LNewGrow: TGrowList<TDiffCharRange>;
  LOldGrow.Init;
  LNewGrow.Init;
  var LChanged := 0;
  for var LEdit in MyersDiff(TokenTexts(LOldTok), TokenTexts(LNewTok)) do
  begin
    case LEdit.Kind of
      sekDelete:
        begin
          AppendRange(LOldGrow, LOldTok[LEdit.AIndex]);
          Inc(LChanged, Length(LOldTok[LEdit.AIndex].Text));
        end;
      sekInsert:
        begin
          AppendRange(LNewGrow, LNewTok[LEdit.BIndex]);
          Inc(LChanged, Length(LNewTok[LEdit.BIndex].Text));
        end;
    end;
  end;

  // 절반 넘게 바뀐 줄은 얼룩덜룩해 오히려 읽기 어렵다 — 줄 배경만 칠한다.
  if LChanged > WORD_CHANGE_LIMIT * (Length(AOld) + Length(ANew)) then
  begin
    Exit(False);
  end;

  AOldRanges := LOldGrow.Done;
  ANewRanges := LNewGrow.Done;
  Result := True;
end;

function BuildHunks(const ARows: TDiffRows): TDiffHunks;
begin
  var LHunks: TGrowList<TDiffHunk>;
  LHunks.Init;
  var LNextLeft := 0;
  var LNextRight := 0;
  var I := 0;
  while I <= High(ARows) do
  begin
    if ARows[I].Kind = drkEqual then
    begin
      LNextLeft := ARows[I].LeftLine + 1;
      LNextRight := ARows[I].RightLine + 1;
      Inc(I);
      Continue;
    end;

    var LHunk: TDiffHunk;
    LHunk.FirstRow := I;
    LHunk.LeftStart := LNextLeft;
    LHunk.RightStart := LNextRight;
    LHunk.LeftCount := 0;
    LHunk.RightCount := 0;
    while (I <= High(ARows)) and (ARows[I].Kind <> drkEqual) do
    begin
      if ARows[I].LeftLine >= 0 then
      begin
        Inc(LHunk.LeftCount);
        LNextLeft := ARows[I].LeftLine + 1;
      end;

      if ARows[I].RightLine >= 0 then
      begin
        Inc(LHunk.RightCount);
        LNextRight := ARows[I].RightLine + 1;
      end;

      Inc(I);
    end;

    LHunk.LastRow := I - 1;
    LHunks.Add(LHunk);
  end;

  Result := LHunks.Done;
end;

function UnchangedFolds(const ARows: TDiffRows; const AContext: Integer): TDiffFolds;
begin
  var LFolds: TGrowList<TDiffFold>;
  LFolds.Init;
  var I := 0;
  while I <= High(ARows) do
  begin
    if ARows[I].Kind <> drkEqual then
    begin
      Inc(I);
      Continue;
    end;

    var LRunStart := I;
    while (I <= High(ARows)) and (ARows[I].Kind = drkEqual) do
    begin
      Inc(I);
    end;

    var LRunEnd := I - 1;
    // 문서 처음·끝에 닿은 구간은 한쪽 문맥만 남긴다.
    var LFrom := LRunStart;
    if LRunStart > 0 then
    begin
      LFrom := LRunStart + AContext;
    end;

    var LTo := LRunEnd;
    if LRunEnd < High(ARows) then
    begin
      LTo := LRunEnd - AContext;
    end;

    if LTo - LFrom + 1 >= 2 then   // 한 줄만 숨기는 접기는 오히려 자리를 먹는다
    begin
      var LFold: TDiffFold;
      LFold.LeftFrom := ARows[LFrom].LeftLine;
      LFold.LeftTo := ARows[LTo].LeftLine;
      LFold.RightFrom := ARows[LFrom].RightLine;
      LFold.RightTo := ARows[LTo].RightLine;
      LFolds.Add(LFold);
    end;
  end;

  Result := LFolds.Done;
end;

function IsBlankKey(const ALine: string): Boolean;
begin
  Result := ALine.Trim = '';
end;

function DetectMovedBlocks(const ARows: TDiffRows; const AHunks: TDiffHunks;
  const AOld, ANew: TArray<string>): TDiffMoves;
begin
  Result := nil;
  // 줄마다 그 줄이 든 헌크(-1 = 변경 아님). 좌우를 따로 두는 까닭 — 수정 짝 행이라도 한쪽 줄만 옮겨진 것일 수 있다.
  var LOldHunk: TArray<Integer>;
  var LNewHunk: TArray<Integer>;
  SetLength(LOldHunk, Length(AOld));
  SetLength(LNewHunk, Length(ANew));
  for var I := 0 to High(LOldHunk) do
  begin
    LOldHunk[I] := -1;
  end;

  for var I := 0 to High(LNewHunk) do
  begin
    LNewHunk[I] := -1;
  end;

  var LOldChanged := 0;
  var LNewChanged := 0;
  for var H := 0 to High(AHunks) do
  begin
    for var R := AHunks[H].FirstRow to Min(AHunks[H].LastRow, High(ARows)) do
    begin
      var LRow := ARows[R];
      if (LRow.LeftLine >= 0) and (LRow.LeftLine < Length(LOldHunk)) then
      begin
        LOldHunk[LRow.LeftLine] := H;
        Inc(LOldChanged);
      end;

      if (LRow.RightLine >= 0) and (LRow.RightLine < Length(LNewHunk)) then
      begin
        LNewHunk[LRow.RightLine] := H;
        Inc(LNewChanged);
      end;

    end;

  end;

  if (LOldChanged < MOVE_MIN_LINES) or (LNewChanged < MOVE_MIN_LINES) or
    (LOldChanged > MOVE_MAX_CHANGED_LINES) or (LNewChanged > MOVE_MAX_CHANGED_LINES) then
  begin
    Exit;
  end;

  // 오른쪽 변경 줄의 열쇠 → 그 열쇠의 첫 줄. 같은 열쇠의 다음 줄은 LNext 로 잇는다(줄 순, 목록 객체를 줄마다 만들지 않게).
  var LNext: TArray<Integer>;
  SetLength(LNext, Length(ANew));
  var LHeads := TDictionary<string, Integer>.Create;
  try
    for var J := High(ANew) downto 0 do
    begin
      LNext[J] := -1;
      if (LNewHunk[J] < 0) or IsBlankKey(ANew[J]) then
      begin
        Continue;
      end;

      var LHead: Integer;
      if LHeads.TryGetValue(ANew[J], LHead) then
      begin
        LNext[J] := LHead;
      end;

      LHeads.AddOrSetValue(ANew[J], J);
    end;

    var LUsed: TArray<Boolean>;
    SetLength(LUsed, Length(ANew));
    var LMoves: TGrowList<TDiffMove>;
    LMoves.Init;
    var I := 0;
    while I <= High(AOld) do
    begin
      // 주의: 덩어리는 빈 줄로 시작하지 않는다 — 빈 줄은 어디에나 있어 후보가 넘치고, 덩어리 경계로서 뜻도 없다.
      var LFirst: Integer;
      if (LOldHunk[I] < 0) or IsBlankKey(AOld[I]) or not LHeads.TryGetValue(AOld[I], LFirst) then
      begin
        Inc(I);
        Continue;
      end;

      var LBestStart := -1;
      var LBestCount := 0;
      var LCandidates := 0;
      var J := LFirst;
      var LPrev := -1;
      while (J >= 0) and (LCandidates < MOVE_MAX_CANDIDATES) do
      begin
        // 주의: 짝지어 쓴 줄은 사슬에서 떼어 낸다 — 남겨 두면 상한(MOVE_MAX_CANDIDATES)을 쓴 줄이 채워 뒤의 빈 후보를 못 본다.
        //   한 줄은 한 번만 떼어지므로 모두 합쳐 O(n) 이다.
        if LUsed[J] then
        begin
          var LAfter := LNext[J];
          if LPrev < 0 then
          begin
            if LAfter < 0 then
            begin
              LHeads.Remove(AOld[I]);
            end
            else
            begin
              LHeads[AOld[I]] := LAfter;
            end;

          end
          else
          begin
            LNext[LPrev] := LAfter;
          end;

          J := LAfter;
          Continue;
        end;

        Inc(LCandidates);
        if LNewHunk[J] <> LOldHunk[I] then
        begin
          var K := 0;
          while (K < MOVE_MAX_LINES) and (I + K <= High(AOld)) and (J + K <= High(ANew)) and
            (LOldHunk[I + K] = LOldHunk[I]) and (LNewHunk[J + K] = LNewHunk[J]) and not LUsed[J + K] and
            (AOld[I + K] = ANew[J + K]) do
          begin
            Inc(K);
          end;

          // 끝의 빈 줄은 덩어리에서 뺀다 — 시작과 같은 까닭이다.
          while (K > 0) and IsBlankKey(AOld[I + K - 1]) do
          begin
            Dec(K);
          end;

          if K > LBestCount then
          begin
            LBestStart := J;
            LBestCount := K;
          end;

        end;

        LPrev := J;
        J := LNext[J];
      end;

      if LBestCount < MOVE_MIN_LINES then
      begin
        Inc(I);
        Continue;
      end;

      var LMove: TDiffMove;
      LMove.LeftStart := I;
      LMove.RightStart := LBestStart;
      LMove.Count := LBestCount;
      LMove.LeftHunk := LOldHunk[I];
      LMove.RightHunk := LNewHunk[LBestStart];
      LMoves.Add(LMove);
      for var K := 0 to LBestCount - 1 do
      begin
        LUsed[LBestStart + K] := True;
      end;

      Inc(I, LBestCount);
    end;

    Result := LMoves.Done;
  finally
    LHeads.Free;
  end;
end;

function UnifiedDiff(const AOld, ANew: TArray<string>; const AOldName, ANewName: string; AContext: Integer;
  out AHunkCount: Integer): string;
begin
  Result := '';
  AHunkCount := 0;

  var LEdits := MyersDiff(AOld, ANew);
  var LCount := Length(LEdits);

  { the old and new line before each edit }
  var LOldBefore, LNewBefore: TArray<Integer>;
  SetLength(LOldBefore, LCount + 1);
  SetLength(LNewBefore, LCount + 1);
  for var LIndex := 0 to LCount - 1 do
  begin
    LOldBefore[LIndex + 1] := LOldBefore[LIndex] + (if LEdits[LIndex].Kind = sekInsert then 0 else 1);
    LNewBefore[LIndex + 1] := LNewBefore[LIndex] + (if LEdits[LIndex].Kind = sekDelete then 0 else 1);
  end;

  var LBuilder := TStringBuilder.Create;
  try
    var LIndex := 0;
    while LIndex < LCount do
    begin
      if LEdits[LIndex].Kind = sekEqual then
      begin
        Inc(LIndex);
        Continue;
      end;

      { a hunk: from AContext lines before this change to AContext after the last change closer than 2 * AContext }
      var LFirst := Max(0, LIndex - AContext);
      var LLastChange := LIndex;
      var LScan := LIndex + 1;
      while LScan < LCount do
      begin
        if LEdits[LScan].Kind <> sekEqual then
        begin
          if LScan - LLastChange - 1 > 2 * AContext then
            Break;
          LLastChange := LScan;
        end;
        Inc(LScan);
      end;
      var LLast := Min(LCount - 1, LLastChange + AContext);

      if AHunkCount = 0 then
        LBuilder.Append('--- ').Append(AOldName).Append(#10).Append('+++ ').Append(ANewName).Append(#10);
      Inc(AHunkCount);

      var LOldCount := LOldBefore[LLast + 1] - LOldBefore[LFirst];
      var LNewCount := LNewBefore[LLast + 1] - LNewBefore[LFirst];
      var LOldStart := if LOldCount = 0 then LOldBefore[LFirst] else LOldBefore[LFirst] + 1;
      var LNewStart := if LNewCount = 0 then LNewBefore[LFirst] else LNewBefore[LFirst] + 1;
      LBuilder.Append(Format('@@ -%d,%d +%d,%d @@', [LOldStart, LOldCount, LNewStart, LNewCount])).Append(#10);

      for var LEditIndex := LFirst to LLast do
        case LEdits[LEditIndex].Kind of
          sekEqual:
            LBuilder.Append(' ').Append(AOld[LEdits[LEditIndex].AIndex]).Append(#10);
          sekDelete:
            LBuilder.Append('-').Append(AOld[LEdits[LEditIndex].AIndex]).Append(#10);
          sekInsert:
            LBuilder.Append('+').Append(ANew[LEdits[LEditIndex].BIndex]).Append(#10);
        end;

      LIndex := LLast + 1;
    end;

    Result := LBuilder.ToString;
  finally
    LBuilder.Free;
  end;
end;

end.
