/// <summary>
///   도구 막대를 얹은 트리 패널 — <c>TSCToolBar</c> + <c>TSCTreeView</c> 한 벌.
/// </summary>
/// <remarks>
///   트리 하나만 놓는 자리는 드물다. 대개 그 위나 아래에 <b>모두 펼치기·접기·정렬</b>
///   같은 단추 줄이 붙고, 항목이 많으면 <b>걸러 보는 칸</b>이 필요하다. 그 셋을 매번
///   손으로 조립하면 자리마다 여백·순서·높이가 조금씩 달라진다 — 실제로 리포트
///   디자이너에서 그런 조합이 <b>다섯 자리</b>(데이터·클래스·변수·함수·리포트 트리)에
///   흩어져 있었고, 미리보기 개요까지 여섯이었다.
///
///   주의: <b>거르는 칸은 여기서 만들지 않는다.</b> <see cref="TSCTreeView"/> 가 이미
///   <c>FilterText</c>·<c>ApplyFilter</c>·<c>MatchesFilter</c> 와 검색 상자를 들고 있다.
///   <see cref="ShowFilter"/> 는 그것을 켜는 스위치일 뿐이고, 무엇을 남길지 규칙을 바꾸려면
///   트리에서 <c>MatchesFilter</c> 를 재정의한다.
///
///   주의: <b>도구 막대를 먼저 만든다</b> — 생성자가 <c>alTop</c>/<c>alBottom</c> 을 세우므로,
///   그 뒤에 만드는 <c>alClient</c> 트리가 남은 자리를 차지한다. 순서를 뒤집으면 트리가
///   도구 막대 자리까지 먹는다.
/// </remarks>
unit SCTreePanel;

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Controls,
  SCPanel,
  SCBar,
  SCTreeView;
{$ENDREGION}

type
  /// <summary>도구 막대를 트리의 위에 둘지 아래에 둘지.</summary>
  TSCTreePanelBarPosition = (
    tbpTop,
    tbpBottom
  );

  /// <summary>도구 막대 + 트리를 한 벌로 묶은 패널.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCTreePanel = class(TSCPanel)
  private
    FBar: TSCToolBar;
    FBarPosition: TSCTreePanelBarPosition;
    FTree: TSCTreeView;
    function  GetShowFilter: Boolean;
    function  GetShowToolBar: Boolean;
    procedure SetBarPosition(AValue: TSCTreePanelBarPosition);
    procedure SetShowFilter(AValue: Boolean);
    procedure SetShowToolBar(AValue: Boolean);
  protected
    /// <summary>담을 트리를 만든다. 거르는 규칙 등을 바꾸려면 파생해서 여기서 파생 트리를 낸다.</summary>
    /// <remarks>주의: <c>MatchesFilter</c> 처럼 <b>가상 메서드</b>로 열려 있는 것은 이벤트가 없으므로,
    ///   트리를 파생해 얹는 길이 필요하다. 생성자에서 한 번만 불린다.</remarks>
    function  CreateTreeControl: TSCTreeView; virtual;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>얹은 도구 막대. 단추는 <c>AddButton</c>·<c>AddToggle</c>·<c>AddDropdown</c> 으로 채운다.</summary>
    property ToolBar: TSCToolBar read FBar;
    /// <summary>패널이 담고 있는 트리. 노드·이벤트·필터 규칙은 모두 이쪽으로 다룬다.</summary>
    property Tree: TSCTreeView read FTree;
  published
    /// <summary>도구 막대를 트리의 위(기본)에 둘지 아래에 둘지.</summary>
    property BarPosition: TSCTreePanelBarPosition read FBarPosition write SetBarPosition default tbpTop;
    /// <summary>트리 위쪽에 거르는 칸을 보입니다(<c>TSCTreeView.ShowSearch</c> 와 같은 것).</summary>
    property ShowFilter: Boolean read GetShowFilter write SetShowFilter default False;
    /// <summary>도구 막대를 보입니다. 끄면 트리가 패널 전체를 차지합니다.</summary>
    property ShowToolBar: Boolean read GetShowToolBar write SetShowToolBar default True;
  end;

implementation

{$REGION 'TSCTreePanel'}

constructor TSCTreePanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FBarPosition := tbpTop;

  { 주의: 도구 막대를 <b>먼저</b> — alTop 을 차지한 뒤에 트리가 남은 자리를 채운다. }
  FBar := TSCToolBar.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;

  FTree := CreateTreeControl;
  FTree.Parent := Self;
  FTree.Align := alClient;
end;

function TSCTreePanel.CreateTreeControl: TSCTreeView;
begin
  Result := TSCTreeView.Create(Self);
end;

function TSCTreePanel.GetShowFilter: Boolean;
begin
  Result := FTree.ShowSearch;
end;

function TSCTreePanel.GetShowToolBar: Boolean;
begin
  Result := FBar.Visible;
end;

procedure TSCTreePanel.SetBarPosition(AValue: TSCTreePanelBarPosition);
begin
  if FBarPosition = AValue then
  begin
    Exit;
  end;

  FBarPosition := AValue;

  if FBarPosition = tbpBottom then
  begin
    FBar.Align := alBottom;
  end
  else
  begin
    FBar.Align := alTop;
  end;
end;

procedure TSCTreePanel.SetShowFilter(AValue: Boolean);
begin
  FTree.ShowSearch := AValue;
end;

procedure TSCTreePanel.SetShowToolBar(AValue: Boolean);
begin
  FBar.Visible := AValue;
end;

{$ENDREGION}

end.
