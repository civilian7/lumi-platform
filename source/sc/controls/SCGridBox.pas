/// <summary>
///   제목·접기·푸터를 갖춘 격자 상자 <c>TSCGridBox</c> — <c>TSCContentPanel</c> 의 본문이
///   <c>TSCGridPanel</c> 인 조립품.
/// </summary>
/// <remarks>
///   <para>새 동작은 하나도 없다. 제목·설명·접기/펼치기·푸터·제목 줄 단추는 전부
///   <c>TSCContentPanel</c> 것이고, 칸 나누기·칸 병합·칸 글자는 전부 <c>TSCGridPanel</c>
///   것이다. 이 유닛이 하는 일은 <b>둘을 미리 이어 두는 것</b>뿐이다 —
///   폼에 컨트롤 하나만 놓으면 되도록.</para>
///
///   <para>주의: <b>제목을 격자의 한 행으로 만들지 말 것.</b> 첫 행을 합쳐 제목처럼 쓰면
///   그 행이 데이터 행 번호를 한 칸씩 밀고, 배경색·모서리·병합선을 제목만 다르게
///   맞추는 일이 계속 따라붙는다. 제목은 <b>틀</b>이 갖는 것이지 <b>내용</b>이
///   갖는 것이 아니다.</para>
///
///   <para>같은 구성을 손으로 짜도 된다 — 폼에 <c>TSCContentPanel</c> 을 놓고 그 안에
///   <c>TSCGridPanel</c> 을 <c>alClient</c> 로 놓으면 이 컴포넌트와 똑같다. 그쪽은
///   본문에 격자 말고 다른 것도 넣을 수 있고, 이쪽은 컴포넌트가 하나로 끝난다.</para>
/// </remarks>
unit SCGridBox;

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Controls,
  SCContentPanel,
  SCGridPanel;
{$ENDREGION}

type
  /// <summary>
  ///   제목 줄과 푸터를 가진 격자 상자. 본문이 <see cref="Grid"/> 하나로 고정된
  ///   <c>TSCContentPanel</c> 이다.
  /// </summary>
  /// <remarks>
  ///   <para>디자이너에서 이 상자 위에 컨트롤을 놓으면 <b>격자의 자식</b>이 된다 —
  ///   어느 칸에 놓을지는 <c>Grid.ControlCollection</c> 에서 정한다.</para>
  ///   <para>접기는 <see cref="TSCContentPanel.CollapseMode"/> 를 <c>ccmBody</c> 로
  ///   두어 <b>격자 전체</b>를 감춘다(기본값이 설명만 접는 것과 다르다). 그래서 이
  ///   상자는 <c>alTop</c> 으로 쌓아 두면 아코디언이 된다.</para>
  /// </remarks>
  /// <example>
  ///   <code>
  ///   var LBox := TSCGridBox.Create(Self);
  ///   LBox.Parent := Self;              // Parent 를 가장 먼저
  ///   LBox.Align := alTop;
  ///   LBox.Title.Text := '진료 접수';
  ///   LBox.Grid.ControlCollection.AddText(0, 0, '환자명');
  ///   </code>
  /// </example>
  [ComponentPlatforms(pfidWindows)]
  TSCGridBox = class(TSCContentPanel)
  private
    FGrid: TSCGridPanel;
  protected
    /// <summary><c>.dfm</c> 에서 읽은 자식이 담길 컨테이너 — 격자다.</summary>
    function  GetChildParent: TComponent; override;
    /// <summary>쓰기 직전에 격자의 Explicit 크기를 지금 크기로 맞춘다.</summary>
    /// <remarks>
    ///   주의: 격자는 늘 <c>alClient</c> 라 Explicit 값은 쓰이지 않는데, 정렬로만 크기가 바뀌어
    ///   만들 때의 0 이 남는다. 그대로 두면 <c>Grid.ExplicitWidth = 0</c> 이 <c>.dfm</c> 에 실리고,
    ///   다시 읽으면 사라져 저장할 때마다 폼이 바뀐 것으로 보인다.
    /// </remarks>
    /// <param name="Writer">쓰는 쪽.</param>
    procedure WriteState(Writer: TWriter); override;
  public
    { 주의: 조상(TSCContentPanel)에서 public 이라 여기서 protected 로 좁히면 H2269 가 난다 —
      좁혀도 조상 타입으로 참조하면 그대로 보이므로 <b>좁혀지지도 않는다</b>. }
    /// <summary>조상이 넘기는 자식에 더해, 격자에 놓인 자식 가운데 <c>Root</c> 소유인 것을 넘긴다 — <c>.dfm</c> 에 기록되게.</summary>
    /// <remarks>
    ///   주의: <see cref="GetChildParent"/> 와 짝이다 — 쓸 때 꺼내고 읽을 때 같은 자리로
    ///   되돌려야 왕복이 성립한다. 조상(<c>TSCContentPanel</c>)이 본문 섹션에 대해
    ///   같은 일을 하는 것과 같은 이유다.
    /// </remarks>
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    /// <summary>
    ///   상자를 만들고 내부 격자를 본문에 끼운다. 접기 모드는 <c>ccmBody</c>(격자째 접기).
    /// </summary>
    /// <param name="AOwner">소유자. 보통 폼.</param>
    constructor Create(AOwner: TComponent); override;
  published
    /// <summary>
    ///   본문 격자. 열·행·칸 정의를 여기서 한다(Object Inspector 에서 펼쳐진다).
    /// </summary>
    /// <remarks>
    ///   주의: 서브컴포넌트라 <b>해제하지 않는다</b> — 상자가 만들고 상자가 없앤다.
    ///   다른 격자로 갈아 끼울 수 없다. 그래야 하는 화면이면 이 상자 대신
    ///   <c>TSCContentPanel</c> + <c>TSCGridPanel</c> 조합을 쓴다.
    /// </remarks>
    property Grid: TSCGridPanel read FGrid;
    /// <summary>제목 줄로 격자를 통째로 여닫는다 — 이 상자의 기본이다.</summary>
    property CollapseMode default ccmBody;
  end;

implementation

{$REGION 'TSCGridBox'}

constructor TSCGridBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  { 제목 줄로 격자를 통째로 여닫는다 — 조상의 기본값(설명만 접기)은 이 상자에선 뜻이 없다. }
  CollapseMode := ccmBody;

  FGrid := TSCGridPanel.Create(Self);
  FGrid.Name := 'Grid';
  FGrid.SetSubComponent(True);   { OI 에서 펼쳐지고, 값이 상자의 .dfm 에 함께 실린다 }

  { SetContent 가 Parent(본문 섹션) → alClient 순으로 붙인다 — 헤더/푸터를 침범하지 않는다. }
  SetContent(FGrid);
end;

type
  TControlAccess = class(TControl);

procedure TSCGridBox.WriteState(Writer: TWriter);
begin
  if Assigned(FGrid) then
  begin
    TControlAccess(FGrid).UpdateExplicitBounds;
  end;

  inherited;
end;

function TSCGridBox.GetChildParent: TComponent;
begin
  Result := FGrid;
end;

procedure TSCGridBox.GetChildren(Proc: TGetChildProc; Root: TComponent);
begin
  { 조상이 패널 직속(HeaderContent 등)과 본문 섹션 직속을 넘긴다. 격자는 우리 소유라
    거기에 끼지 않으므로, 격자의 자식은 여기서 따로 넘긴다. }
  inherited GetChildren(Proc, Root);

  if not Assigned(FGrid) then
  begin
    Exit;
  end;

  for var I := 0 to FGrid.ControlCount - 1 do
  begin
    if FGrid.Controls[I].Owner = Root then
    begin
      Proc(FGrid.Controls[I]);
    end;
  end;
end;

{$ENDREGION}

end.
