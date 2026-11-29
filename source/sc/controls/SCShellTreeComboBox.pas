{ 폴더 고르개 — <b>드롭다운이 목록이 아니라 <u>트리</u></b>인 콤보.

  주의: <b>왜 콤보로는 안 되는가</b>: <c>TSCComboBox</c> 의 드롭다운은 평평한 목록이라 폴더 계층을
  담을 수 없다. 조상 사슬을 항목으로 늘어놓는 흉내는 <b>형제 폴더로 건너뛸 길</b>이 없어,
  옆 폴더 하나 보려고 콤보를 닫고 트리를 다시 열어야 한다.

  주의: <c>TSCShellTreeView</c> 를 <c>DropdownControl</c> 로 얹는다 — 셸 아이콘·지연 확장·특별 노드
  큐레이션이 이미 그 안에 있다. 이 유닛이 더하는 것은 <b>「지금 폴더가 선택된 채로 열린다」</b>와
  <b>「고르면 닫힌다」</b> 둘뿐이다. }
unit SCShellTreeComboBox;

interface

{$REGION 'uses'}
uses
  System.Classes,
  SCButtonEdit,
  SCTreeView,
  SCShellTreeView;
{$ENDREGION}

type
  /// <summary>폴더 하나를 고르는 칸. 드롭다운에 셸 폴더 <b>트리</b>가 열린다.</summary>
  /// <remarks>
  ///   주의: 칸은 <b>읽기 전용</b>이다 — 경로는 고르는 것이지 치는 것이 아니다. 손으로 친 경로를
  ///   받으려면 존재·권한·형식을 다 검사해야 하는데, 그 일은 이 칸이 할 일이 아니다.
  ///   <para>주의: <see cref="Path"/> 를 코드로 넣으면 <see cref="OnChange"/> 는 <b>나지 않는다</b> —
  ///   이벤트는 <b>사용자가 고른 것</b>만 알린다(그러지 않으면 값을 되돌려 넣는 쪽이 자기
  ///   이벤트에 되감긴다).</para>
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCShellTreeComboBox = class(TSCDropdownEdit)
  private
    FPath: string;
    { 트리의 뿌리를 이미 한 번 요청했는가 — 처음 열 때만 채운다. }
    FRootRequested: Boolean;
    FTree: TSCShellTreeView;

    FOnChange: TNotifyEvent;
    procedure SetPath(const AValue: string);
    procedure TreeChanged(ASender: TObject);
    procedure TreeNodeDblClick(ANode: TSCTreeNode);
  protected
    /// <summary>언제나 False — 글자는 <c>Path</c> 다.</summary>
    /// <returns>False.</returns>
    function  IsTextStored: Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>드롭다운을 연다 — <b>열기 직전에</b> 지금 폴더를 트리에서 골라 둔다.</summary>
    /// <remarks>주의: <c>OnDropdown</c> 이벤트를 쓰지 않는다 — 그것은 <b>소비자의 자리</b>이고,
    ///   여기서 가로채면 이 칸을 쓰는 쪽이 그 이벤트를 아예 못 쓴다.</remarks>
    procedure ShowDropdown; override;
    /// <summary>드롭다운에 얹힌 트리. 보이기 옵션을 만질 때 쓴다.</summary>
    property Tree: TSCShellTreeView read FTree;
  published
    /// <summary>고른 폴더의 경로. 코드로 넣어도 <see cref="OnChange"/> 는 나지 않는다.</summary>
    property Path: string read FPath write SetPath;
    /// <summary>읽기 전용. 기본 True — 경로는 트리에서 고른다.</summary>
    property ReadOnly default True;
    /// <summary>드롭다운 높이. 기본 320.</summary>
    property DropdownHeight default 320;
    /// <summary><b>사용자가</b> 폴더를 고쳤을 때.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.IOUtils;
{$ENDREGION}

type
  // 셸 트리는 OnNodeDblClick 을 공개하지 않는다 — 키보드 Enter 를 받으려고 연다.
  TShellTreeAccess = class(TSCShellTreeView);

{$REGION 'TSCShellTreeComboBox'}
constructor TSCShellTreeComboBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  { 주의: 경로는 고르는 것이지 치는 것이 아니다 — 손으로 친 값을 받으면 존재·권한·형식 검사가
    이 칸의 일이 된다. }
  ReadOnly := True;

  FTree := TSCShellTreeView.Create(Self);

  { 주의: <b>Parent 를 여기서 주지 않는다</b> — 드롭다운이 열릴 때 팝업이 데려간다(그 전에 붙이면
    칸 옆에 트리가 그대로 보인다). 수명은 Owner 인 이 컨트롤이 갖는다. }
  FTree.OnChange := TreeChanged;
  { 주의: 키보드로도 고를 수 있어야 한다 — OnChange 는 마우스 클릭에서만 오고, 트리의 Enter 는 두 번 누르기로 간다.
    그것을 받지 않으면 화살표로 폴더를 찾아 Enter 를 눌러도 아무것도 정해지지 않았다. }
  TShellTreeAccess(FTree).OnNodeDblClick := TreeNodeDblClick;

  DropdownControl := FTree;
  DropdownHeight := 320;
end;

function TSCShellTreeComboBox.IsTextStored: Boolean;
begin
  Result := False;
end;

procedure TSCShellTreeComboBox.SetPath(const AValue: string);
begin
  if SameText(FPath, AValue) then
  begin
    Exit;
  end;

  FPath := AValue;

  { 칸에는 <b>전체 경로</b>를 적는다 — 폴더 이름만 적으면 같은 이름이 여럿일 때 어디인지 모른다. }
  Text := FPath;
end;

procedure TSCShellTreeComboBox.ShowDropdown;
begin
  { 주의: <b>뿌리는 여기서 채운다</b> — 아무도 <c>RootFolder</c> 를 넣어 주지 않으면 트리는
    <b>빈 채로 열린다</b>(생성자는 트리를 만들기만 했다). 컴파일도 통과하고 예외도 없이
    드롭다운만 비어 있어 오래 드러나지 않았다.
    주의: 생성자가 아니라 <b>처음 열 때</b>인 까닭: 한 번도 열지 않는 폼에서까지 셸 열거 값을
    치를 이유가 없다. 두 번째부터는 노드가 있으므로 다시 읽지 않는다. }
  if not FRootRequested then
  begin
    FRootRequested := True;
    FTree.RootFolder := '';
  end;

  { 주의: <b>열기 <u>전에</u> 고른다</b> —<c>inherited</c> 는 자체 모달 루프를
    돌아 <b>닫힐 때까지 돌아오지 않는다</b>. 뒤에 두면 사용자가 이미 고르고 닫은 다음에야
    선택이 바뀐다.
    주의: 그러지 않으면 늘 맨 위에서 시작해, 깊은 폴더를 쓰는 사람은 열 때마다 같은 길을 다시
    내려가야 한다.
    주의: 뿌리를 방금 요청했으면 트리는 아직 읽는 중이다 — <c>SelectPath</c> 가 그 경로를
    기억해 두었다가 적재가 끝난 자리에서 스스로 다시 고른다. }
  if (FPath <> '') and TDirectory.Exists(FPath) then
  begin
    FTree.SelectPath(FPath);
  end;

  inherited;
end;

procedure TSCShellTreeComboBox.TreeNodeDblClick(ANode: TSCTreeNode);
begin
  TreeChanged(FTree);
end;

procedure TSCShellTreeComboBox.TreeChanged(ASender: TObject);
begin
  var LPath := FTree.SelectedPath;

  { 폴더가 아닌 것(특별 노드)을 눌렀다 — 고를 값이 아니므로 열어 둔 채로 둔다. }
  if (LPath = '') or not TDirectory.Exists(LPath) then
  begin
    Exit;
  end;

  FPath := LPath;
  Text := FPath;

  { 값을 확정하고 닫는다 — 폴더를 고르는 일에 「확인」을 한 번 더 누를 이유가 없다. }
  AcceptDropdownValue(FPath);

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;
{$ENDREGION}

end.
