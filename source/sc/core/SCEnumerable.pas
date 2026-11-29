/// <summary>
///   LINQ 스타일 컬렉션 쿼리(즉시평가/eager — 각 연산이 새 배열 생성, lazy 아님).
///     동일타입 변환(Where/Take/Skip/Reverse/Distinct/Sort/Concat)은 TSCEnumerable&lt;T&gt; fluent 메서드,
///     타입변환(Map)은 TSCEnum 독립 제네릭 클래스 메서드(컴파일 안정).
/// </summary>
unit SCEnumerable;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;
{$ENDREGION}

resourcestring
  SEnumerableFirstNoMatchingElement = 'TSCEnumerable.First: 조건을 만족하는 원소 없음';

type
  /// <summary>First에서 조건을 만족하는 원소가 없을 때 발생하는 예외.</summary>
  ESCEnumError = class(Exception);

  /// <summary>
  ///   배열 위의 fluent 쿼리(eager). From 으로 시작, 변환 체인 후 종단 연산.
  /// </summary>
  TSCEnumerable<T> = record
  strict private
    FItems: TArray<T>;
  public
    /// <summary>ASeed에서 시작해 누적값과 각 원소를 AFunc에 순서대로 전달해 얻은 최종값.</summary>
    function  Aggregate(const ASeed: T; const AFunc: TFunc<T, T, T>): T;
    /// <summary>모든 원소가 조건을 만족하는지 여부(빈 배열이면 True).</summary>
    function  All(const APredicate: TFunc<T, Boolean>): Boolean;
    /// <summary>조건을 만족하는 원소가 하나라도 있는지 여부.</summary>
    function  Any(const APredicate: TFunc<T, Boolean>): Boolean;
    /// <summary>현재 원소 뒤에 AOther의 원소를 순서대로 이어 붙인 새 배열.</summary>
    function  Concat(const AOther: TSCEnumerable<T>): TSCEnumerable<T>;
    /// <summary>기본 동등성 비교자로 AValue와 같은 원소가 있는지 여부.</summary>
    function  Contains(const AValue: T): Boolean;
    /// <summary>현재 배열에 들어 있는 전체 원소 수.</summary>
    function  Count: Integer;
    /// <summary>기본 동등성 비교자로 중복을 판별해 각 값의 첫 원소만 남긴 새 배열.</summary>
    function  Distinct: TSCEnumerable<T>;
    /// <summary>조건을 만족하는 첫 원소. 해당 원소가 없으면 ESCEnumError 발생.</summary>
    function  First(const APredicate: TFunc<T, Boolean>): T;           // 없으면 ESCEnumError
    /// <summary>조건을 만족하는 첫 원소. 해당 원소가 없으면 Default(T).</summary>
    /// <remarks>주의: 일치하는 원소의 값이 Default(T)일 수 있으므로 반환값만으로는 일치 여부를 구분할 수 없음.</remarks>
    function  FirstOrDefault(const APredicate: TFunc<T, Boolean>): T;  // 없으면 Default(T)
    /// <summary>각 원소에 배열 순서대로 AAction을 한 번씩 호출.</summary>
    procedure ForEach(const AAction: TProc<T>);
    /// <summary>입력 배열을 복사 없이 참조하는 쿼리의 시작점.</summary>
    /// <remarks>주의: 같은 배열을 공유하므로 입력 배열의 원소를 수정하면 쿼리에도 반영됨.</remarks>
    class function From(const AItems: TArray<T>): TSCEnumerable<T>; static;
    /// <summary>현재 배열에 원소가 하나도 없는지 여부.</summary>
    function  IsEmpty: Boolean;
    /// <summary>현재 원소의 순서를 뒤집은 새 배열.</summary>
    function  Reverse: TSCEnumerable<T>;
    /// <summary>앞에서 ACount개를 건너뛴 뒤 남은 원소를 담은 새 배열.</summary>
    /// <param name="ACount">건너뛸 원소 수. 음수는 0, 배열 길이 초과는 배열 길이로 처리.</param>
    function  Skip(ACount: Integer): TSCEnumerable<T>;
    /// <summary>기본 비교자로 현재 원소를 오름차순 정렬한 새 배열.</summary>
    function  Sort: TSCEnumerable<T>;                                  // 기본 비교자
    /// <summary>AComparison이 정하는 순서로 현재 원소를 정렬한 새 배열.</summary>
    function  SortBy(const AComparison: TComparison<T>): TSCEnumerable<T>;
    /// <summary>앞에서 ACount개의 원소를 담은 새 배열.</summary>
    /// <param name="ACount">가져올 원소 수. 음수는 0, 배열 길이 초과는 배열 길이로 처리.</param>
    function  Take(ACount: Integer): TSCEnumerable<T>;
    /// <summary>현재 배열의 원소를 같은 순서로 복사한 새 배열.</summary>
    function  ToArray: TArray<T>;
    /// <summary>조건을 만족하는 원소만 기존 순서대로 담은 새 배열.</summary>
    function  Where(const APredicate: TFunc<T, Boolean>): TSCEnumerable<T>;
  end;

  /// <summary>
  ///   타입 변환/생성 헬퍼(독립 제네릭 클래스 메서드).
  /// </summary>
  TSCEnum = class
    /// <summary>
    ///   각 원소를 변환한 새 배열.
    /// </summary>
    class function Map<TSource, TResult>(const ASource: TArray<TSource>; const ASelector: TFunc<TSource, TResult>): TArray<TResult>; static;
    /// <summary>
    ///   [AStart, AStart+ACount) 정수 배열.
    /// </summary>
    class function Range(AStart, ACount: Integer): TArray<Integer>; static;
  end;

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

{$REGION 'TSCEnumerable<T>'}
class function TSCEnumerable<T>.From(const AItems: TArray<T>): TSCEnumerable<T>;
begin
  Result.FItems := AItems;
end;

function TSCEnumerable<T>.Where(const APredicate: TFunc<T, Boolean>): TSCEnumerable<T>;
begin
  var LList := TList<T>.Create;
  try
    for var LItem in FItems do
      if APredicate(LItem) then
        LList.Add(LItem);

    Result := TSCEnumerable<T>.From(LList.ToArray);
  finally
    LList.Free;
  end;
end;

function TSCEnumerable<T>.Take(ACount: Integer): TSCEnumerable<T>;
begin
  if ACount < 0 then
    ACount := 0;

  var LN := System.Length(FItems);
  if ACount > LN then
    ACount := LN;

  var LRes: TArray<T>;
  SetLength(LRes, ACount);

  for var I := 0 to ACount - 1 do
    LRes[I] := FItems[I];

  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.Skip(ACount: Integer): TSCEnumerable<T>;
begin
  if ACount < 0 then
    ACount := 0;

  var LN := System.Length(FItems);
  if ACount > LN then
    ACount := LN;

  var LRes: TArray<T>;
  SetLength(LRes, LN - ACount);
  for var I := 0 to (LN - ACount) - 1 do
    LRes[I] := FItems[ACount + I];

  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.Reverse: TSCEnumerable<T>;
begin
  var LN := System.Length(FItems);
  var LRes: TArray<T>;
  SetLength(LRes, LN);

  for var I := 0 to LN - 1 do
    LRes[I] := FItems[LN - 1 - I];

  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.Distinct: TSCEnumerable<T>;
begin
  var LSeen := TDictionary<T, Byte>.Create;
  var LList := TList<T>.Create;
  try
    for var LItem in FItems do
      if not LSeen.ContainsKey(LItem) then
      begin
        LSeen.Add(LItem, 0);
        LList.Add(LItem);
      end;

    Result := TSCEnumerable<T>.From(LList.ToArray);
  finally
    LList.Free;
    LSeen.Free;
  end;
end;

function TSCEnumerable<T>.Sort: TSCEnumerable<T>;
begin
  var LRes := Copy(FItems);
  TArray.Sort<T>(LRes);
  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.SortBy(const AComparison: TComparison<T>): TSCEnumerable<T>;
begin
  { 주의: 안정 정렬이다 — 같다고 본 것끼리는 원래 순서를 지킨다. TArray.Sort(퀵 정렬)는 안정하지 않아, SortBy 를 키마다
    이어 부르는 여러 키 정렬(LINQ 의 ThenBy 처럼)이 앞 키의 순서를 흩뜨렸다. 원래 자리를 둘째 키로 삼는다. }
  var LIndex: TArray<Integer>;
  SetLength(LIndex, Length(FItems));
  for var I := 0 to High(LIndex) do
  begin
    LIndex[I] := I;
  end;

  var LItems := FItems;
  TArray.Sort<Integer>(LIndex, TComparer<Integer>.Construct(
    function(const A, B: Integer): Integer
    begin
      Result := AComparison(LItems[A], LItems[B]);
      if Result = 0 then
      begin
        Result := A - B;
      end;
    end));

  var LRes: TArray<T>;
  SetLength(LRes, Length(LIndex));
  for var I := 0 to High(LIndex) do
  begin
    LRes[I] := LItems[LIndex[I]];
  end;

  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.Concat(const AOther: TSCEnumerable<T>): TSCEnumerable<T>;
begin
  var LN1 := System.Length(FItems);
  var LN2 := System.Length(AOther.FItems);
  var LRes: TArray<T>;

  SetLength(LRes, LN1 + LN2);
  for var I := 0 to LN1 - 1 do
    LRes[I] := FItems[I];

  for var I := 0 to LN2 - 1 do
    LRes[LN1 + I] := AOther.FItems[I];

  Result := TSCEnumerable<T>.From(LRes);
end;

function TSCEnumerable<T>.ToArray: TArray<T>;
begin
  Result := Copy(FItems);
end;

function TSCEnumerable<T>.Count: Integer;
begin
  Result := System.Length(FItems);
end;

function TSCEnumerable<T>.IsEmpty: Boolean;
begin
  Result := System.Length(FItems) = 0;
end;

function TSCEnumerable<T>.Any(const APredicate: TFunc<T, Boolean>): Boolean;
begin
  for var LItem in FItems do
    if APredicate(LItem) then
      Exit(True);

  Result := False;
end;

function TSCEnumerable<T>.All(const APredicate: TFunc<T, Boolean>): Boolean;
begin
  for var LItem in FItems do
    if not APredicate(LItem) then
      Exit(False);

  Result := True;
end;

function TSCEnumerable<T>.Contains(const AValue: T): Boolean;
begin
  var LCmp := TEqualityComparer<T>.Default;
  for var LItem in FItems do
    if LCmp.Equals(LItem, AValue) then
      Exit(True);

  Result := False;
end;

function TSCEnumerable<T>.First(const APredicate: TFunc<T, Boolean>): T;
begin
  for var LItem in FItems do
    if APredicate(LItem) then
      Exit(LItem);

  raise ESCEnumError.Create(SRes(@SEnumerableFirstNoMatchingElement));
end;

function TSCEnumerable<T>.FirstOrDefault(const APredicate: TFunc<T, Boolean>): T;
begin
  for var LItem in FItems do
    if APredicate(LItem) then
      Exit(LItem);

  Result := Default(T);
end;

function TSCEnumerable<T>.Aggregate(const ASeed: T; const AFunc: TFunc<T, T, T>): T;
begin
  Result := ASeed;
  for var LItem in FItems do
    Result := AFunc(Result, LItem);
end;

procedure TSCEnumerable<T>.ForEach(const AAction: TProc<T>);
begin
  for var LItem in FItems do
    AAction(LItem);
end;

{$ENDREGION}

{$REGION 'TSCEnum'}

class function TSCEnum.Map<TSource, TResult>(const ASource: TArray<TSource>; const ASelector: TFunc<TSource, TResult>): TArray<TResult>;
begin
  SetLength(Result, System.Length(ASource));
  for var I := 0 to System.Length(ASource) - 1 do
    Result[I] := ASelector(ASource[I]);
end;

class function TSCEnum.Range(AStart, ACount: Integer): TArray<Integer>;
begin
  if ACount < 0 then
    ACount := 0;

  SetLength(Result, ACount);
  for var I := 0 to ACount - 1 do
    Result[I] := AStart + I;
end;

{$ENDREGION}

end.
