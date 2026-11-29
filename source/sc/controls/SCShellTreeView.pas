/// <summary>
///   TSCShellTreeView — TSCCustomTreeView 확장. 셸 폴더를 D2D 트리로 표시.
///   시스템 아이콘 표시, 폴더 지연 확장, 선택 변경 시 OnChange 발생.
/// </summary>
unit SCShellTreeView;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  Winapi.D2D1,
  Vcl.Controls,
  SCAsync,
  SCProperty,
  SCShellCore,
  SCShellListView,
  SCTreeView;
{$ENDREGION}

type
  TSCShellTreeView = class;

  /// <summary>
  ///   바탕화면 루트 특수 노드(Linux/휴대기기/네트워크) 표시 여부 그룹 프로퍼티.
  ///   값은 소유 트리의 필드/세터에 위임한다.
  /// </summary>
  TSCShellVisibility = class(TSCProperty)
  private
    FTree: TSCShellTreeView;

    function  GetShowLinux: Boolean;
    function  GetShowMobileDevices: Boolean;
    function  GetShowNetwork: Boolean;
    procedure SetShowLinux(const AValue: Boolean);
    procedure SetShowMobileDevices(const AValue: Boolean);
    procedure SetShowNetwork(const AValue: Boolean);
  public
    constructor Create(ATree: TSCShellTreeView); reintroduce;
  published
    /// <summary>바탕화면 루트에서 Linux(WSL) 노드를 표시할지 여부. 기본 False.</summary>
    property ShowLinux: Boolean read GetShowLinux write SetShowLinux default False;
    /// <summary>바탕화면 루트에서 휴대기기(모바일·포터블 등 가상 항목)를 표시할지 여부. 기본 False.</summary>
    property ShowMobileDevices: Boolean read GetShowMobileDevices write SetShowMobileDevices default False;
    /// <summary>바탕화면 루트에서 네트워크 노드를 표시할지 여부. 기본 False(네트워크 탐색 지연 방지).</summary>
    property ShowNetwork: Boolean read GetShowNetwork write SetShowNetwork default False;
  end;

  /// <summary>
  ///   셸 폴더 D2D 트리. TSCCustomTreeView 를 확장해 시스템 아이콘 표시와
  ///   폴더 지연 확장을 제공한다. 선택 변경 시 OnChange 이벤트를 발생시키며,
  ///   ShellList(TSCShellListView)가 연결돼 있으면 해당 리스트의 RootFolder 를
  ///   선택된 경로로 자동 갱신한다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCShellTreeView = class(TSCCustomTreeView)
  private
    FAllowShellMenu: Boolean;
    FIconCache: TSCShellIconCache;
    FLastDeviceGen: Cardinal;
    FRootFolder: string;
    FShellList: TSCShellListView;
    FShowLinux: Boolean;
    FShowMobileDevices: Boolean;
    FShowNetwork: Boolean;
    FVisibility: TSCShellVisibility;
    FAsyncLoad: Boolean;
    { 이 컨트롤이 아직 살아 있는가 — 워커의 결과가 돌아올 때 읽는다. }
    FAlive: ISCAliveToken;
    FEnumerated: TDictionary<string, Boolean>;   // 이미 자식을 읽은 폴더(DoNodeExpand 참조)
    { 요청 일련번호. 늦게 도착한 옛 결과를 버리는 데 쓴다. }
    FLoadGen: Integer;
    FLoading: Boolean;
    { 적재 중에 들어온 SelectPath 요청 — 뿌리가 채워진 뒤에 다시 시도한다. }
    FPendingSelect: string;

    FOnChange: TNotifyEvent;
    FOnLoaded: TNotifyEvent;

    function  AcceptDesktopNode(ANode: TSCShellNode): Boolean;
    procedure FillRootNodes(AKids: TObjectList<TSCShellNode>);
    function  GetSelectedPath: string;
    procedure SetRootFolder(const AValue: string);
    procedure SetShellList(AValue: TSCShellListView);
    procedure SetShowLinux(AValue: Boolean);
    procedure SetShowMobileDevices(AValue: Boolean);
    procedure SetShowNetwork(AValue: Boolean);
  protected
    function  GetNodeHasChildren(ANode: TSCTreeNode): Boolean; override;
    function  NodeIconBitmap(ANode: TSCTreeNode): ID2D1Bitmap; override;
    procedure DoNodeClick(ANode: TSCTreeNode); override;
    procedure DoNodeExpand(ANode: TSCTreeNode); override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    /// <summary>
    ///   오른쪽 클릭 처리. <c>AllowShellMenu</c> 가 켜져 있고 선택 노드가 실제 경로이면
    ///   윈도우 기본 컨텍스트 메뉴를 띄웁니다.
    /// </summary>
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    /// <summary>루트 적재가 끝났을 때 <see cref="OnLoaded"/> 를 발생시킵니다.</summary>
    procedure DoLoaded; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>
    ///   체크된 노드의 파일 시스템 경로 목록.
    /// </summary>
    /// <returns>경로 배열. 체크된 것이 없으면 빈 배열.</returns>
    /// <remarks>
    ///   주의: <b>펼쳐 본 적 없는 폴더의 내용은 들어가지 않는다.</b> 셸 트리는 펼칠 때 비로소
    ///   자식을 읽으므로, 체크한 폴더를 한 번도 펼치지 않았다면 그 폴더 <b>자신</b>의 경로만
    ///   나온다. 폴더 안을 전개해 파일 단위로 받고 싶으면 호출측이 그 경로를 직접 순회한다.
    /// </remarks>
    function  CheckedPaths: TArray<string>;
    /// <summary>현재 선택된 셸 노드의 파일 시스템 경로(읽기 전용). 선택 없으면 빈 문자열.</summary>
    property SelectedPath: string read GetSelectedPath;
    /// <summary>
    ///   선택된 노드의 파일 시스템 경로 목록. <see cref="TSCCustomTreeView.MultiSelect"/> 가
    ///   False 면 원소가 최대 하나다(= <see cref="SelectedPath"/>).
    /// </summary>
    function  SelectedPaths: TArray<string>;
    /// <summary>그 폴더가 보이도록 조상을 차례로 펼치고 <b>그 노드를 고른다</b>.</summary>
    /// <param name="APath">고를 폴더의 파일 시스템 경로.</param>
    /// <returns>찾아서 골랐으면 True. 트리에 없는 경로(네트워크·숨김 등)면 False.</returns>
    /// <remarks>
    ///   주의: <b><see cref="SelectedPath"/> 는 읽기 전용이다</b> — 「이 폴더를 골라 둔 채로 열어라」를
    ///   할 방법이 없었다. 폴더 고르개(<c>TSCShellTreeComboBox</c>)는 열릴 때마다 <b>지금 폴더가
    ///   선택된 상태</b>여야 하므로 그 자리를 이 메서드가 채운다.
    ///   <para>주의: <b>펼치면서 읽는다</b> — 셸 트리는 펼칠 때 비로소 자식을 만드니, 위에서부터 한
    ///   겹씩 채우며 내려가야 다음 조각을 찾을 수 있다.</para>
    ///   <para>주의: 경로가 없는 특별 노드(「내 PC」 따위)는 <b>건너뛸 곳</b>으로 보고 한 겹 펼쳐 그
    ///   안에서 다시 찾는다 — 드라이브가 그 아래 있기 때문이다.</para>
    /// </remarks>
    function  SelectPath(const APath: string): Boolean;
    /// <summary>루트를 워커 스레드에서 읽고 있는 중인지.</summary>
    property Loading: Boolean read FLoading;
    /// <summary>루트 적재가 <b>끝났을 때</b> 발생합니다(동기·비동기 모두).</summary>
    /// <remarks>
    ///   주의: <see cref="AsyncLoad"/> 가 켜져 있으면 <see cref="RootFolder"/> 대입이 돌아온
    ///   시점에 트리가 <b>비어 있다</b>. 노드를 세거나 고르는 일은 이 이벤트에서 한다
    ///   (<see cref="SelectPath"/> 는 예외다 — 적재 중이면 <b>끝난 뒤에 저절로</b> 다시 시도한다).
    /// </remarks>
    property OnLoaded: TNotifyEvent read FOnLoaded write FOnLoaded;
  published
    /// <summary>
    ///   오른쪽 클릭 시 <b>윈도우 기본 컨텍스트 메뉴</b>를 띄울지 여부(기본 False).
    ///   주의: 메뉴에 삭제·이름 바꾸기가 들어 있습니다. 기본값이 꺼짐인 이유입니다.
    /// </summary>
    property AllowShellMenu: Boolean read FAllowShellMenu write FAllowShellMenu default False;
    /// <summary>루트를 <b>워커 스레드에서</b> 읽을지 여부(기본 <c>True</c>).</summary>
    /// <remarks>
    ///   주의: 비싼 것은 우리 코드가 아니라 <b>셸 COM 의 항목당 호출</b>이다(
    ///   114개 폴더 트리 64ms 중 <c>IEnumIDList.Next</c> 가 61ms, 우리 코드는 3ms).
    ///   더 빠르게 만들 길이 없어 UI 스레드에서 치우는 것이 처방이다.
    ///   <para>주의: <b>펼치기(<c>DoNodeExpand</c>)는 동기로 남긴다</b> — <see cref="SelectPath"/> 가
    ///   한 겹씩 펼치며 내려가므로, 그 자리를 비동기로 바꾸면 다음 겹을 찾을 수 없다.
    ///   펼치기는 사용자 동작이고 한 폴더 분량이라 멈춤이 짧다.</para>
    /// </remarks>
    property AsyncLoad: Boolean read FAsyncLoad write FAsyncLoad default True;
    /// <summary>노드 ImageIndex 로 아이콘을 그릴 SVG 이미지 리스트.</summary>
    property Images;
    /// <summary>키보드로 노드를 옮기므로 기본으로 탭 정지점이다.</summary>
    property TabStop default True;
    { 주의: 조상(TSCCustomTreeView)이 protected 로 선언한 것을 여기서 published 로 끌어올린다 —
      protected 는 RTTI 가 없어 디자이너에서 만질 수 없고 .dfm 에 적으면 폼 로드가 실패한다. }
    property MultiSelect;
    /// <summary>트리에 표시할 루트 폴더 경로. 빈 문자열이면 바탕화면 루트(내 PC·네트워크 등).</summary>
    property RootFolder: string read FRootFolder write SetRootFolder;
    property ShowCheckBoxes;
    /// <summary>줄 아무 데나 눌러도 펼칠지(기본 True). 끄면 <b>꺾쇠에서만</b> 펼친다.</summary>
    /// <remarks>주의: <b>누르는 것이 곧 고르는 것인 자리에서 끈다</b> — 폴더 고르개처럼 선택이 곧
    ///   결정인 트리에서는 켜 둔 채로 꺾쇠를 눌러도 <b>선택으로 처리되어</b> 안을 들여다보기
    ///   전에 골라져 버린다.</remarks>
    property ToggleOnNodeClick;
    /// <summary>바탕화면 루트 특수 노드 표시 여부 그룹(ShowLinux/ShowMobileDevices/ShowNetwork).</summary>
    property Visibility: TSCShellVisibility read FVisibility;
    /// <summary>
    ///   연결된 셸 리스트 컨트롤(TSCShellListView). 폴더 노드를 클릭하면
    ///   해당 컨트롤의 RootFolder 를 선택된 경로로 갱신한다.
    ///   ShellList 해제 시 FreeNotification 으로 자동 nil 처리된다.
    /// </summary>
    property ShellList: TSCShellListView read FShellList write SetShellList;
    /// <summary>선택된 노드가 변경될 때 발생합니다.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnCheckClick;
    property OnSelectionChange;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Winapi.Windows,
  SCDirect2D;
{$ENDREGION}

{$REGION 'TSCShellVisibility'}
constructor TSCShellVisibility.Create(ATree: TSCShellTreeView);
begin
  inherited Create(ATree);
  FTree := ATree;
end;

function TSCShellVisibility.GetShowLinux: Boolean;
begin
  Result := FTree.FShowLinux;
end;

function TSCShellVisibility.GetShowMobileDevices: Boolean;
begin
  Result := FTree.FShowMobileDevices;
end;

function TSCShellVisibility.GetShowNetwork: Boolean;
begin
  Result := FTree.FShowNetwork;
end;

procedure TSCShellVisibility.SetShowLinux(const AValue: Boolean);
begin
  FTree.SetShowLinux(AValue);
end;

procedure TSCShellVisibility.SetShowMobileDevices(const AValue: Boolean);
begin
  FTree.SetShowMobileDevices(AValue);
end;

procedure TSCShellVisibility.SetShowNetwork(const AValue: Boolean);
begin
  FTree.SetShowNetwork(AValue);
end;
{$ENDREGION}

{$REGION 'TSCShellTreeView'}
constructor TSCShellTreeView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FAsyncLoad := True;
  FAlive := TSCAsync.NewAliveToken;
  FIconCache := TSCShellIconCache.Create;
  ShowHeader := False;

  // 평면 프로퍼티를 OI 에서 그룹핑하는 위임 서브객체. 값은 F필드/사설 세터에 위임한다.
  FVisibility := TSCShellVisibility.Create(Self);
end;

destructor TSCShellTreeView.Destroy;
begin
  { 주의: 표식을 먼저 내린다 — 아직 돌고 있는 워커의 결과가 이 뒤에 도착해도 아무것도 만지지
    않는다. 토큰은 참조 카운트로 살아 있으므로 그 콜백이 안전하게 읽고 물러난다. }
  FAlive.Alive := False;

  if Assigned(FShellList) then
  begin
    FShellList.RemoveFreeNotification(Self);
  end;

  FShellList := nil;
  FreeAndNil(FEnumerated);
  FreeAndNil(FVisibility);
  FreeAndNil(FIconCache);
  inherited Destroy;
end;

procedure TSCShellTreeView.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if (AButton <> mbRight) or (not FAllowShellMenu) then
  begin
    Exit;
  end;

  { inherited 가 이미 눌린 노드를 선택했으므로 SelectedPath 가 대상이 맞다. }
  var LPath := GetSelectedPath;
  if LPath = '' then
  begin
    Exit;
  end;

  var LPt := ClientToScreen(Point(AX, AY));
  SCShowShellContextMenu(Handle, LPath, LPt.X, LPt.Y);
end;

function TSCShellTreeView.CheckedPaths: TArray<string>;
begin
  var LNodes := CheckedNodes;
  SetLength(Result, Length(LNodes));

  var LCount := 0;
  for var LNode in LNodes do
  begin
    if LNode.Data is TSCShellNode then
    begin
      Result[LCount] := TSCShellNode(LNode.Data).PathName;
      Inc(LCount);
    end;
  end;

  { 셸 노드가 아닌 항목(가상 루트 등)은 경로가 없어 건너뛰었다 — 실제로 채운 만큼만 남긴다. }
  SetLength(Result, LCount);
end;

function TSCShellTreeView.SelectedPaths: TArray<string>;
begin
  var LNodes := SelectedNodes;
  SetLength(Result, Length(LNodes));

  var LCount := 0;
  for var LNode in LNodes do
  begin
    if LNode.Data is TSCShellNode then
    begin
      Result[LCount] := TSCShellNode(LNode.Data).PathName;
      Inc(LCount);
    end;
  end;

  SetLength(Result, LCount);
end;

{ APath 가 AFolder 아래(또는 그 자신)인가 — 글자만 견주면 <c>C:\Work</c> 가 <c>C:\Works</c> 에
  걸린다. 경계(구분자)까지 함께 본다. }
function PathIsWithin(const APath, AFolder: string): Boolean;
begin
  if AFolder = '' then
  begin
    Exit(False);
  end;

  var LFolder := ExcludeTrailingPathDelimiter(AFolder);

  if SameText(APath, LFolder) then
  begin
    Exit(True);
  end;

  Result := APath.ToLower.StartsWith(IncludeTrailingPathDelimiter(LFolder).ToLower);
end;

// 파일 시스템 경로가 <b>아닌</b> 셸 통인가 — 「내 PC」·「라이브러리」·「제어판」처럼 안으로는
// 들어갈 수 있지만 자기 경로는 없는 노드.
//
// 주의: <b>빈 문자열만 보면 안 된다</b>. 「내 PC」의 경로는 <c>''</c> 가 아니라
//   <c>::</c> 로 시작하는 CLSID 다. 빈 문자열만 통으로 치면
//   <see cref="TSCShellTreeView.SelectPath"/> 는 <b>드라이브 안의 어떤 폴더도 찾지 못한다</b> —
//   첫 겹에서 「내 PC」를 열지 못하고 그대로 물러나기 때문이다.
//
// 주의: <b>이 주석을 중괄호로 감싸지 말 것</b> — CLSID 를 그대로 적으면 그 안의 닫는 중괄호가
//   주석을 <b>거기서 끝내</b> 엉뚱한 줄에서 파스 에러가 난다(같은 날 실측).
function IsShellContainer(const APath: string): Boolean;
begin
  Result := (APath = '') or APath.StartsWith('::');
end;

function TSCShellTreeView.SelectPath(const APath: string): Boolean;
begin
  Result := False;

  if APath = '' then
  begin
    Exit;
  end;

  { 주의: 뿌리를 아직 읽고 있으면 <b>기억해 두고 물러난다</b> — 지금 걸어도 노드가 없어 빈손으로
    돌아가고, 그러면 폴더 고르개가 매번 맨 위에서 열린다. 적재가 끝나는 자리에서 다시 부른다. }
  if FLoading then
  begin
    FPendingSelect := APath;

    Exit;
  end;

  var LTarget := ExcludeTrailingPathDelimiter(APath);
  var LLevel := RootNodes;
  var LFound: TSCTreeNode := nil;

  { 한 겹씩 내려간다. 각 겹에서 목표를 품은 노드를 찾고, 없으면 경로 없는 특별 노드를 열어 본다. }
  for var LDepth := 0 to 63 do
  begin
    var LNext: TSCTreeNode := nil;

    for var I := 0 to LLevel.Count - 1 do
    begin
      var LNode := LLevel[I];

      if not (LNode.Data is TSCShellNode) then
      begin
        Continue;
      end;

      if PathIsWithin(LTarget, TSCShellNode(LNode.Data).PathName) then
      begin
        LNext := LNode;

        Break;
      end;
    end;

    { 이 겹에 목표로 가는 길이 없다 — 「내 PC」처럼 경로가 없는 통을 열어 그 안에서 다시 본다. }
    if not Assigned(LNext) then
    begin
      var LOpened := False;

      for var I := 0 to LLevel.Count - 1 do
      begin
        var LNode := LLevel[I];

        if (LNode.Data is TSCShellNode) and IsShellContainer(TSCShellNode(LNode.Data).PathName) and
          (LNode.Children.Count = 0) then
        begin
          DoNodeExpand(LNode);
          LNode.Expanded := True;
          LOpened := True;
        end;
      end;

      if not LOpened then
      begin
        Break;
      end;

      { 방금 연 통들의 자식을 이 겹에 이어 다시 찾는다 — 통이 하나라는 보장은 없지만
        드라이브를 품은 것은 「내 PC」 하나뿐이라 첫 번째로 찾아지는 것이 답이다. }
      for var I := 0 to LLevel.Count - 1 do
      begin
        var LNode := LLevel[I];

        for var J := 0 to LNode.Children.Count - 1 do
        begin
          var LChild := LNode.Children[J];

          if (LChild.Data is TSCShellNode) and
            PathIsWithin(LTarget, TSCShellNode(LChild.Data).PathName) then
          begin
            LNext := LChild;

            Break;
          end;
        end;

        if Assigned(LNext) then
        begin
          Break;
        end;
      end;

      if not Assigned(LNext) then
      begin
        Break;
      end;
    end;

    LFound := LNext;

    if SameText(ExcludeTrailingPathDelimiter(TSCShellNode(LNext.Data).PathName), LTarget) then
    begin
      Break;
    end;

    { 아직 목표가 아니다 — 한 겹 더 내려가려면 지금 노드를 채워야 한다. }
    DoNodeExpand(LNext);
    LNext.Expanded := True;
    LLevel := LNext.Children;

    if LLevel.Count = 0 then
    begin
      Break;
    end;
  end;

  if not Assigned(LFound) then
  begin
    Exit;
  end;

  { 주의: 목록을 먼저 다시 세운다 — 방금 코드로 펼친 것이 표시 목록에 들어간 뒤라야 고를 수 있다
    (<c>SelectNode</c> 는 목록에 없는 노드를 그냥 무시한다). }
  BuildFlatList;
  SelectNode(LFound);

  Result := SameText(ExcludeTrailingPathDelimiter(TSCShellNode(LFound.Data).PathName), LTarget);
end;

function TSCShellTreeView.GetSelectedPath: string;
begin
  Result := '';
  var LNode := GetSelectedNode;

  if (LNode <> nil) and (LNode.Data is TSCShellNode) then
  begin
    Result := TSCShellNode(LNode.Data).PathName;
  end;
end;

// 바탕화면 루트의 자식 중 트리에 표시할지 여부(탐색기식 큐레이션).
// 휴지통·제어판·즐겨찾기는 항상 숨기고, 네트워크/Linux/휴대기기는 옵션에 따른다.
function TSCShellTreeView.AcceptDesktopNode(ANode: TSCShellNode): Boolean;
begin
  case ANode.SpecialKind of
    sikRecycleBin,
    sikControlPanel,
    sikQuickAccess:
    begin
      Result := False;
    end;

    sikNetwork:
    begin
      Result := FShowNetwork;
    end;

    sikLinux:
    begin
      Result := FShowLinux;
    end;

    sikOther:
    begin
      Result := FShowMobileDevices;
    end;
  else
    Result := True;   // sikThisPC, sikNormal
  end;
end;

procedure TSCShellTreeView.SetRootFolder(const AValue: string);
var
  { 완료 콜백이 캡처한다 — 인라인 변수는 캡처할 수 없다. }
  LGen: Integer;
begin
  FRootFolder := AValue;
  SelectedIndex := -1;
  ScrollTop := 0;
  RootNodes.Clear;

  if FEnumerated <> nil then
  begin
    FEnumerated.Clear;
  end;

  Inc(FLoadGen);
  LGen := FLoadGen;

  if not FAsyncLoad then
  begin
    FLoading := False;

    var LKids := SCEnumShellChildren(AValue, False);
    try
      FillRootNodes(LKids);
    finally
      LKids.Free;
    end;

    DoLoaded;

    Exit;
  end;

  { 뿌리를 비운 채로 한 번 그린다 — 옛 폴더의 나무가 남아 있으면 지금 뿌리로 읽힌다. }
  BuildFlatList;
  Invalidate;

  FLoading := True;
  SCEnumShellChildrenAsync(AValue, False, FAlive,
    procedure(AItems: TObjectList<TSCShellNode>)
    begin
      { 주의: 그 사이 더 새 요청이 있었다 — 늦게 온 옛 결과로 덮으면 화면이 뒤로 간다. }
      if LGen <> FLoadGen then
      begin
        Exit;
      end;

      FLoading := False;
      FillRootNodes(AItems);
      DoLoaded;

      { 주의: 적재를 기다리다 미뤄 둔 「이 폴더를 골라 둬라」를 이제 처리한다 — 뿌리가 없던
        시점에 부른 SelectPath 는 아무것도 찾지 못하고 False 를 돌려주었을 뿐이다. }
      if FPendingSelect <> '' then
      begin
        var LWanted := FPendingSelect;
        FPendingSelect := '';
        SelectPath(LWanted);
      end;
    end);
end;

procedure TSCShellTreeView.DoLoaded;
begin
  if Assigned(FOnLoaded) then
  begin
    FOnLoaded(Self);
  end;
end;

procedure TSCShellTreeView.FillRootNodes(AKids: TObjectList<TSCShellNode>);
begin
  AKids.OwnsObjects := False;

  for var LSn in AKids do
  begin
    // 바탕화면 루트('')에서만 탐색기식 큐레이션 필터 적용. 일반 폴더는 전부 표시.
    if (FRootFolder = '') and not AcceptDesktopNode(LSn) then
    begin
      LSn.Free;   // 트리로 소유 이전하지 않은 노드는 직접 해제(OwnsObjects=False)
      Continue;
    end;

    var LNode := RootNodes.Add(LSn.DisplayName);
    LNode.Data := LSn;
    LNode.OwnsData := True;
  end;

  BuildFlatList;
  Invalidate;
end;

procedure TSCShellTreeView.SetShowLinux(AValue: Boolean);
begin
  if FShowLinux = AValue then
  begin
    Exit;
  end;

  FShowLinux := AValue;

  if FRootFolder = '' then
  begin
    SetRootFolder('');
  end;
end;

procedure TSCShellTreeView.SetShowMobileDevices(AValue: Boolean);
begin
  if FShowMobileDevices = AValue then
  begin
    Exit;
  end;

  FShowMobileDevices := AValue;

  if FRootFolder = '' then
  begin
    SetRootFolder('');
  end;
end;

procedure TSCShellTreeView.SetShowNetwork(AValue: Boolean);
begin
  if FShowNetwork = AValue then
  begin
    Exit;
  end;

  FShowNetwork := AValue;

  if FRootFolder = '' then
  begin
    SetRootFolder('');
  end;
end;

procedure TSCShellTreeView.SetShellList(AValue: TSCShellListView);
begin
  if FShellList = AValue then
  begin
    Exit;
  end;

  if Assigned(FShellList) then
  begin
    FShellList.RemoveFreeNotification(Self);
  end;

  FShellList := AValue;

  if Assigned(FShellList) then
  begin
    FShellList.FreeNotification(Self);
  end;
end;

procedure TSCShellTreeView.Notification(AComponent: TComponent;
  AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);

  if (AOperation = opRemove) and (AComponent = FShellList) then
  begin
    FShellList := nil;
  end;
end;

function TSCShellTreeView.GetNodeHasChildren(ANode: TSCTreeNode): Boolean;
begin
  Result := (ANode.Data is TSCShellNode) and TSCShellNode(ANode.Data).IsFolder;
end;

function TSCShellTreeView.NodeIconBitmap(ANode: TSCTreeNode): ID2D1Bitmap;
begin
  Result := nil;

  { 디바이스 세대 변화(디바이스 로스/재생성) 감지 → 아이콘 캐시 무효화.
    RenderTarget 은 in-place 재생성되어 D2D 포인터는 불변이므로 DeviceGeneration 으로 감지. }
  if Assigned(D2D) and (D2D.DeviceGeneration <> FLastDeviceGen) then
  begin
    FLastDeviceGen := D2D.DeviceGeneration;
    FIconCache.Invalidate;
  end;

  if (ANode.Data is TSCShellNode) and Assigned(D2D) then
  begin
    Result := FIconCache.IconBitmap(
      TSCShellNode(ANode.Data).SysIconIndex,
      MulDiv(16, CurrentPPI, 96),
      D2D);
  end;
end;

procedure TSCShellTreeView.DoNodeClick(ANode: TSCTreeNode);
begin
  inherited DoNodeClick(ANode);

  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;

  { FShellList 가 있을 때만 SelectedPath(노드 탐색 비용) 계산 }
  if Assigned(FShellList) then
  begin
    FShellList.RootFolder := SelectedPath;
  end;
end;

procedure TSCShellTreeView.DoNodeExpand(ANode: TSCTreeNode);
begin
  inherited DoNodeExpand(ANode);

  if (ANode.Children.Count = 0) and (ANode.Data is TSCShellNode) then
  begin
    { 주의: 하위 폴더가 없는 폴더는 펼칠 때마다 자식이 0 이라 매번 디스크를 다시 읽는다(네트워크 폴더에서는
      펼침 단추를 누를 때마다 멈춘다). 한 번 읽은 폴더는 적어 두고 다시 읽지 않는다. 루트를 다시 채우면 지운다. }
    var LPath := TSCShellNode(ANode.Data).PathName;
    if FEnumerated = nil then
    begin
      FEnumerated := TDictionary<string, Boolean>.Create;
    end;

    if FEnumerated.ContainsKey(LPath) then
    begin
      Exit;
    end;

    FEnumerated.AddOrSetValue(LPath, True);

    var LKids := SCEnumShellChildren(LPath, False);
    try
      LKids.OwnsObjects := False;

      for var LSn in LKids do
      begin
        var LChild := ANode.AddChild(LSn.DisplayName);
        LChild.Data := LSn;
        LChild.OwnsData := True;
      end;

      { 주의: 자식은 <b>지금</b> 생겼다 — 부모를 체크한 시점에는 없었으므로 전파가 닿지 않았다.
        채운 직후 다시 도장을 찍지 않으면, 체크된 폴더를 펼쳤을 때 안이 전부 비어 있고
        부모의 체크 표시도 집계 규칙에 따라 조용히 풀린다.
        주의: 조건을 달지 않는다 — Checked 게터는 이미 자식을 집계하므로 방금 채운 자식(전부
        해제 상태)을 보고 False 를 돌려준다. 저장된 값을 도로 찍는 이 호출 자체가 판별이다. }
      ANode.ApplyCheckToChildren;
    finally
      LKids.Free;
    end;
  end;
end;
{$ENDREGION}

end.
