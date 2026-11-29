/// <summary>
///   TSCProperty — 컴포넌트의 그룹 프로퍼티(서브객체, 예: Border/Title/Description)용 베이스.
///   TSCPersistent(변경 알림·배치)에 다음을 특화한다:
///   (1) Owner 역참조 + GetOwner override — Object Inspector 그룹핑/스트리밍 문맥과
///       서브객체→소유 컨트롤 접근을 제공한다.
///   (2) 변경 종류(kind) — 색/표시 변경(pcRepaint)과 크기/폰트 변경(pcRelayout)을 구분해
///       소유 컨트롤이 재도색만 할지 재레이아웃까지 할지 판단할 수 있게 한다. 별도 이벤트를
///       신설하지 않고 TSCPersistent 의 OnChanged 를 그대로 쓰되, 소유 컨트롤 핸들러가
///       LastChange 를 읽어 종류를 판별한다(TSCBorder 등 기존 OnChange 계약과 충돌 없음).
///   (3) DPI 스케일 훅(ChangeScale) + ScaleValue — 96DPI 논리값 픽셀 프로퍼티를 소유 컨트롤의
///       ChangeScale 에서 일괄 스케일할 수 있게 한다.
///   테마 색 해석(clNone→Theme)은 core 레이어라 여기 두지 않는다(controls 의 Paint 에서 처리).
/// </summary>
unit SCProperty;

interface

{$REGION 'uses'}
uses
  System.Classes,
  SCPersistent;
{$ENDREGION}

type
  /// <summary>서브객체 변경이 소유 컨트롤에 요구하는 갱신 종류.</summary>
  TSCPropertyChange = (
    pcRepaint,    // 색·표시 등 — 재도색만
    pcRelayout    // 크기·폰트·표시 여부 등 — 부모 레이아웃 재계산까지
  );

  /// <summary>
  ///   변경 알림·Owner·DPI 훅을 제공하는 그룹 프로퍼티 베이스.
  /// </summary>
  TSCProperty = class(TSCPersistent)
  strict private
    FLastChange: TSCPropertyChange;
    FOwner: TPersistent;
  protected
    /// <summary>OI/스트리밍 문맥용 소유자. 생성자에서 받은 AOwner 를 반환한다.</summary>
    function  GetOwner: TPersistent; override;
    /// <summary>96DPI 논리값을 현재 배율로 스케일한다(D=0 이면 원값 반환).</summary>
    function  ScaleValue(AValue, M, D: Integer): Integer;
  public
    /// <summary>소유자(서브객체가 속한 컨트롤/부모 프로퍼티)를 받아 생성한다.</summary>
    /// <param name="AOwner">소유자. nil 허용(디자인타임 문맥 없이 생성 가능).</param>
    constructor Create(AOwner: TPersistent = nil); reintroduce;

    /// <summary>변경 종류를 기록하고 알림을 발생시킨다(배치 중이면 지연). 소유 컨트롤 핸들러는
    ///   LastChange 로 재도색/재레이아웃을 판단한다.</summary>
    /// <param name="AKind">이 변경이 요구하는 갱신 종류.</param>
    procedure Change(AKind: TSCPropertyChange);
    /// <summary>DPI 변경 시 소유 컨트롤의 ChangeScale 에서 호출된다. 픽셀 값을 보관하는
    ///   서브클래스가 오버라이드하여 ScaleValue 로 재계산한다. 기본 구현은 무동작.</summary>
    procedure ChangeScale(M, D: Integer); virtual;

    /// <summary>가장 최근 Change 로 기록된 갱신 종류. 소유 컨트롤 OnChanged 핸들러가 읽는다.</summary>
    property LastChange: TSCPropertyChange read FLastChange;
    /// <summary>이 서브객체를 소유한 컨트롤/부모(생성자 AOwner).</summary>
    property Owner: TPersistent read FOwner;
  end;

  /// <summary>
  ///   사방 안쪽 여백 그룹 프로퍼티 — 균일값 <see cref="All"/> 하나와, 그것을 변별로
  ///   덮어쓰는 <see cref="Left"/>/<see cref="Top"/>/<see cref="Right"/>/<see cref="Bottom"/>.
  /// </summary>
  /// <remarks>
  ///   <para>변별 값이 <b>−1(기본)</b> 이면 <see cref="All"/> 을 쓴다. 대부분의 경우는
  ///   <c>All</c> 만 건드리면 되고, 내부 항목 정렬 때문에 한쪽만 달라야 할 때 그 변만 준다.
  ///   실제로 적용할 값은 <see cref="Effective"/> 로 읽는다.</para>
  ///
  ///   <para>주의: <c>All</c> 의 기본값은 <b>소유 컨트롤마다 다르다</b>(그룹박스 6, 다른 곳 0).
  ///   <c>default</c> 지시어는 컴파일 타임 상수만 받으므로 쓸 수 없다 — 생성자에서 받은
  ///   기본값을 <c>FDefAll</c> 에 보관하고 <c>stored</c> 로 판정한다(<c>TSCBorder</c> 와 같은 방식).
  ///   이걸 빠뜨리면 손대지 않은 폼에도 <c>All</c> 이 매번 <c>.dfm</c> 에 기록된다.</para>
  /// </remarks>
  TSCPadding = class(TSCProperty)
  strict private
    FAll: Integer;
    FBottom: Integer;
    FDefAll: Integer;
    FLeft: Integer;
    FRight: Integer;
    FTop: Integer;
    function  GetEffective(AIndex: Integer): Integer;
    function  GetValue(AIndex: Integer): Integer;
    function  IsAllStored: Boolean;
    procedure SetAll(const AValue: Integer);
    procedure SetValue(AIndex: Integer; AValue: Integer);
  public
    /// <summary>소유자와 <see cref="All"/> 기본값을 받아 생성한다.</summary>
    /// <param name="AOwner">이 여백 그룹을 소유한 컨트롤/부모.</param>
    /// <param name="ADefaultAll">균일 여백 기본값. <c>stored</c> 판정 기준이 된다.</param>
    constructor Create(AOwner: TPersistent = nil; ADefaultAll: Integer = 0); reintroduce;
    procedure Assign(ASource: TPersistent); override;

    /// <summary>
    ///   실제 적용할 변별 여백 — 그 변이 −1 이면 <see cref="All"/>, 아니면 그 변의 값.
    /// </summary>
    /// <param name="AIndex">0=Left, 1=Top, 2=Right, 3=Bottom.</param>
    property Effective[AIndex: Integer]: Integer read GetEffective;
  published
    /// <summary>네 변 공통 여백. 변별 값이 −1 이면 이 값이 쓰인다.</summary>
    property All: Integer read FAll write SetAll stored IsAllStored;
    /// <summary>왼쪽 여백. −1(기본)이면 <see cref="All"/>.</summary>
    property Left: Integer index 0 read GetValue write SetValue default -1;
    /// <summary>위쪽 여백. −1(기본)이면 <see cref="All"/>.</summary>
    property Top: Integer index 1 read GetValue write SetValue default -1;
    /// <summary>오른쪽 여백. −1(기본)이면 <see cref="All"/>.</summary>
    property Right: Integer index 2 read GetValue write SetValue default -1;
    /// <summary>아래쪽 여백. −1(기본)이면 <see cref="All"/>.</summary>
    property Bottom: Integer index 3 read GetValue write SetValue default -1;
  end;

implementation

{$REGION 'TSCProperty'}

constructor TSCProperty.Create(AOwner: TPersistent);
begin
  inherited Create;

  FOwner := AOwner;
  FLastChange := pcRepaint;
end;

procedure TSCProperty.Change(AKind: TSCPropertyChange);
begin
  FLastChange := AKind;
  Changed;   // TSCPersistent.Changed → OnChanged 발화(배치 중이면 지연)
end;

procedure TSCProperty.ChangeScale(M, D: Integer);
begin
  // 기본 무동작 — 픽셀 값을 보관하는 서브클래스가 오버라이드한다.
end;

function TSCProperty.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

function TSCProperty.ScaleValue(AValue, M, D: Integer): Integer;
begin
  if D = 0 then
  begin
    Exit(AValue);
  end;

  Result := (AValue * M) div D;
end;

{$ENDREGION}

{$REGION 'TSCPadding'}

constructor TSCPadding.Create(AOwner: TPersistent; ADefaultAll: Integer);
begin
  inherited Create(AOwner);

  FAll := ADefaultAll;
  FDefAll := ADefaultAll;
  { −1 = 균일값(All)을 따른다. }
  FBottom := -1;
  FLeft := -1;
  FRight := -1;
  FTop := -1;
end;

procedure TSCPadding.Assign(ASource: TPersistent);
begin
  if ASource is TSCPadding then
  begin
    var LSrc := TSCPadding(ASource);
    FAll := LSrc.FAll;
    FBottom := LSrc.FBottom;
    FLeft := LSrc.FLeft;
    FRight := LSrc.FRight;
    FTop := LSrc.FTop;
    { 주의: FDefAll 은 옮기지 않는다 — 소유 컨트롤이 정하는 값이라 원본을 따라가면
      stored 판정 기준이 엉뚱해진다. }
    Change(pcRelayout);

    Exit;
  end;

  inherited;
end;

function TSCPadding.GetEffective(AIndex: Integer): Integer;
begin
  Result := GetValue(AIndex);
  if Result < 0 then
  begin
    Result := FAll;
  end;
end;

function TSCPadding.GetValue(AIndex: Integer): Integer;
begin
  case AIndex of
    0: Result := FLeft;
    1: Result := FTop;
    2: Result := FRight;
  else
    Result := FBottom;
  end;
end;

function TSCPadding.IsAllStored: Boolean;
begin
  Result := FAll <> FDefAll;
end;

procedure TSCPadding.SetAll(const AValue: Integer);
begin
  { 균일값에 음수는 뜻이 없다 — 0 으로 클램프한다. (변별 −1 은 "All 을 따른다"는
    별개의 뜻이므로 그쪽은 클램프하지 않는다.) }
  var LNew := AValue;
  if LNew < 0 then
  begin
    LNew := 0;
  end;

  if FAll <> LNew then
  begin
    FAll := LNew;
    Change(pcRelayout);
  end;
end;

procedure TSCPadding.SetValue(AIndex: Integer; AValue: Integer);
begin
  if GetValue(AIndex) = AValue then
  begin
    Exit;
  end;

  case AIndex of
    0: FLeft := AValue;
    1: FTop := AValue;
    2: FRight := AValue;
  else
    FBottom := AValue;
  end;

  Change(pcRelayout);
end;

{$ENDREGION}

end.
