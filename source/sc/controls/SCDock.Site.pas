unit SCDock.Site;

{
  SC 도킹 컴포넌트 — 도크 존 컨테이너.

  레이아웃 트리(SCDock.Layout)의 리프 하나에 대응하는 화면 영역이다. 그 리프가 담은 패널
  개수에 따라 표시 방식이 자동으로 바뀐다.
    - 패널 1개  → 패널을 사이트에 직접 채운다(패널 자신의 캡션바가 제목을 표시).
    - 패널 2개↑ → 내부에 TSCPageControl 을 만들어 **탭 도킹**으로 전환한다(탭이 제목을
      대신하므로 각 패널의 캡션바는 끈다).

  [SC* 베이스 사용]
  표준 VCL TPanel/TPageControl 이 아니라 TSCPanel + TSCPageControl 을 쓴다(문서 25 원칙).
  탭 전환·드래그 재정렬·닫기 버튼이 이미 갖춰져 있어 탭 도킹을 새로 저작할 필요가 없다.

  [수명]
  사이트는 패널을 **소유하지 않는다**. 패널의 Owner 는 매니저(또는 폼)이며 사이트는 화면
  배치만 담당한다. 표시 방식 전환 시 패널을 재부모화할 뿐이고, 페이지 컨트롤을 해제하기
  전에는 반드시 패널을 먼저 떼어내 함께 파괴되지 않게 한다.

  설계: LumiReport/docs/design/25-sc-docking-component.md §2·§3
}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  SCPanel,
  SCPageControl,
  SCDock.TabControl,
  SCDock.Panel;
{$ENDREGION}

type
  TSCDockSite = class;

  /// <summary>활성 패널이 바뀌었을 때.</summary>
  TSCDockSiteEvent = procedure(ASender: TSCDockSite) of object;
  /// <summary>사이트 안의 패널을 닫으려 할 때.</summary>
  TSCDockSitePanelEvent = procedure(ASender: TSCDockSite; APanel: TSCDockPanel) of object;
  /// <summary>
  ///   같은 탭 그룹 안에서 탭 순서가 바뀌었음을 알린다.
  /// </summary>
  /// <param name="ASender">해당 사이트.</param>
  /// <param name="APanel">옮겨진 패널.</param>
  /// <param name="ANewIndex">새 탭 위치.</param>
  TSCDockPanelReorderEvent = procedure(ASender: TSCDockSite; APanel: TSCDockPanel;
    ANewIndex: Integer) of object;

  TSCDockSiteDragEvent = procedure(ASender: TSCDockSite; APanel: TSCDockPanel;
    const AScreenPos: TPoint) of object;

  /// <summary>
  ///   도크 존 컨테이너. 패널 개수에 따라 단일 표시 ↔ 탭 표시로 자동 전환한다.
  /// </summary>
  TSCDockSite = class(TSCPanel)
  private
    FPanels: TObjectList<TSCDockPanel>;   // 소유하지 않음(OwnsObjects=False)
    FPendingCloseId: string;              // 탭 ✕ 로 닫을 판 — 메시지가 풀린 뒤 닫는다
    FTabPosition: TSCTabPosition;
    FTabs: TSCDockTabControl;
    FUpdating: Boolean;

    FOnActivePanelChanged: TSCDockSiteEvent;
    FOnPanelDragStart: TSCDockSiteDragEvent;
    FOnPanelDragMove: TSCDockSiteDragEvent;
    FOnPanelDragEnd: TSCDockSiteDragEvent;
    FOnPanelReorder: TSCDockPanelReorderEvent;
    function  GetActivePanel: TSCDockPanel;
    function  GetPanel(AIndex: Integer): TSCDockPanel;
    function  GetPanelCount: Integer;
    /// <summary>탭 모드에 필요한 페이지 컨트롤을 만든다(이미 있으면 그대로).</summary>
    procedure EnsureTabs;
    /// <summary>페이지 컨트롤을 해제한다 — 패널을 먼저 떼어내 함께 파괴되지 않게 한다.</summary>
    procedure DiscardTabs;
    /// <summary>
    ///   재구성이 그 판을 이 사이트에 앉혀도 되는지 — 부모가 없거나 아직 이 사이트 안일 때만.
    /// </summary>
    /// <remarks>
    ///   주의: <c>OwnsPanelWindow</c> 의 반대쪽 함정이다. 트리가 잎을 새로 만들면 PlaceNode 가 새
    ///   사이트에 판을 먼저 붙이고 PruneControls 가 옛 사이트를 나중에 비우는데, 옛 사이트가
    ///   판을 하나씩 빼며 재구성할 때 <b>남은 판을 새 사이트에서 도로 빼앗았다</b>. 그 뒤
    ///   RemovePanel 이 「내 것」으로 보고 부모를 끊어, 탭 묶음의 판이 내용 없는 탭이 됐다.
    /// </remarks>
    function  CanPlacePanel(APanel: TSCDockPanel): Boolean;
    /// <summary>
    ///   새 활성 시트가 화면에 나온 뒤 — 활성 판 변경을 알린다.
    /// </summary>
    /// <remarks>
    ///   주의: <c>OnTabChange</c> 가 아니라 시트의 <c>OnShow</c> 에서 알린다. 페이지 컨트롤은
    ///   <c>OnTabChange</c> 를 시트 보임을 바꾸기 <b>전에</b> 부르므로, 그 자리에서 판의 실제
    ///   보임을 재면 옛 탭이 보이는 것으로 나온다.
    /// </remarks>
    procedure HandleSheetShow(ASender: TObject);
    /// <summary>탭 ✕ — 범용 컨트롤이 시트째(판까지) 해제하지 못하게 막고, 판의 닫기 경로로 넘긴다.</summary>
    procedure HandleTabBeforeClose(ASender: TObject; ATabIndex: Integer; var AAllow: Boolean);
    procedure HandleTabDragStart(ASender: TSCDockTabControl; ATabIndex: Integer; const AScreenPos: TPoint);
    procedure HandleTabDragMove(ASender: TSCDockTabControl; ATabIndex: Integer; const AScreenPos: TPoint);
    procedure HandleTabDragEnd(ASender: TSCDockTabControl; ATabIndex: Integer; const AScreenPos: TPoint);
    procedure HandleTabReorder(ASender: TSCDockTabControl; AFromIndex, AToIndex: Integer);
    procedure SetActivePanel(AValue: TSCDockPanel);
    procedure SetTabPosition(AValue: TSCTabPosition);
    /// <summary>미뤄 둔 탭 닫기를 실행한다(<see cref="HandleTabBeforeClose"/>).</summary>
    procedure WMDockTabClose(var AMessage: TMessage); message WM_USER + 311;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    /// <summary>패널 개수에 맞는 표시 방식으로 재구성한다.</summary>
    procedure Rebuild; virtual;
    /// <summary>활성 패널 변경 통지.</summary>
    procedure DoActivePanelChanged; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>패널을 이 존에 넣고 활성으로 만든다. 이미 있으면 활성만 바꾼다.</summary>
    procedure AddPanel(APanel: TSCDockPanel);
    /// <summary>패널을 이 존에서 뺀다(파괴하지 않는다).</summary>
    /// <returns>실제로 빠졌으면 True.</returns>
    function  RemovePanel(APanel: TSCDockPanel): Boolean;
    /// <summary>
    ///   사이트 안에서 패널의 <b>표시 순서</b>를 바꾼다(탭 순서 변경 반영용).
    /// </summary>
    /// <param name="APanel">옮길 패널.</param>
    /// <param name="ANewIndex">새 위치.</param>
    procedure MovePanel(APanel: TSCDockPanel; ANewIndex: Integer);
    /// <summary>
    ///   그 패널의 <b>창이 아직 이 사이트 안에</b> 있는지(직속 자식이거나 이 사이트의 탭 시트 안).
    /// </summary>
    /// <remarks>
    ///   주의: 떼어낼지 판단하는 유일한 기준이다. 그냥 "부모가 있으면 떼어낸다" 로 두면,
    ///   재배치 과정에서 <b>이미 다른 사이트로 옮겨간</b> 패널을 뒤늦게 정리되는 옛 사이트가
    ///   떼어내 <b>고아</b>로 만든다(PlaceNode 가 먼저 붙이고 PruneControls 가 나중에 정리한다).
    ///   반대로 "직속 자식일 때만" 으로 두면 탭 시트 안의 패널을 못 떼어내 시트와 함께
    ///   파괴된다. 두 함정 사이의 정확한 조건이 이것이다.
    /// </remarks>
    function  OwnsPanelWindow(APanel: TSCDockPanel): Boolean;
    /// <summary>패널 ID 로 찾는다(없으면 nil).</summary>
    function  FindPanel(const APanelId: string): TSCDockPanel;
    /// <summary>탭 캡션을 각 패널의 현재 Title 로 갱신한다.</summary>
    procedure RefreshTitles;

    /// <summary>현재 활성 패널(없으면 nil).</summary>
    property ActivePanel: TSCDockPanel read GetActivePanel write SetActivePanel;
    /// <summary>이 존이 탭 표시 중인지(패널 2개 이상).</summary>
    function  IsTabbed: Boolean;
    /// <summary>이 존에 등록된 패널의 개수.</summary>
    property PanelCount: Integer read GetPanelCount;
    /// <summary>이 존의 패널을 표시 순서에 따른 0부터 시작하는 인덱스로 조회한다.</summary>
    property Panels[AIndex: Integer]: TSCDockPanel read GetPanel;
    /// <summary>
    ///   탭 표시(패널 2개 이상)일 때 탭 줄의 자리. 기본 <c>tpTop</c>.
    /// </summary>
    /// <remarks>
    ///   패널이 하나뿐이라 탭 줄이 없을 때도 값을 들고 있다가, 탭 표시로 바뀌는 순간 적용한다.
    ///   보통 매니저의 <c>TabPosition</c> 이 모든 사이트에 내려 준다.
    /// </remarks>
    property TabPosition: TSCTabPosition read FTabPosition write SetTabPosition default tpTop;

    /// <summary>활성 패널이 바뀌었을 때.</summary>
    property OnActivePanelChanged: TSCDockSiteEvent read FOnActivePanelChanged write FOnActivePanelChanged;
    /// <summary>탭 드래그 시작(매니저가 가이드 표시).</summary>
    property OnPanelDragStart: TSCDockSiteDragEvent read FOnPanelDragStart write FOnPanelDragStart;
    /// <summary>탭 드래그 이동.</summary>
    property OnPanelDragMove: TSCDockSiteDragEvent read FOnPanelDragMove write FOnPanelDragMove;
    /// <summary>탭 드래그 종료(매니저가 도킹/플로팅 결정).</summary>
    property OnPanelDragEnd: TSCDockSiteDragEvent read FOnPanelDragEnd write FOnPanelDragEnd;
    /// <summary>
    ///   같은 탭 그룹 안에서 탭 순서가 바뀌었을 때 발생한다(매니저가 트리에 반영한다).
    /// </summary>
    property OnPanelReorder: TSCDockPanelReorderEvent read FOnPanelReorder write FOnPanelReorder;
  end;

implementation

{$REGION 'TSCDockSite'}

constructor TSCDockSite.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // 패널은 매니저 소유 — 사이트는 배치만 한다.
  FPanels := TObjectList<TSCDockPanel>.Create(False);
  FTabPosition := tpTop;
end;

destructor TSCDockSite.Destroy;
begin
  // 페이지 컨트롤이 패널을 데리고 죽지 않도록 먼저 떼어낸다.
  DiscardTabs;
  FreeAndNil(FPanels);
  inherited;
end;

function TSCDockSite.GetActivePanel: TSCDockPanel;
begin
  Result := nil;
  if FPanels.Count = 0 then
  begin
    Exit;
  end;

  if not IsTabbed then
  begin
    Exit(FPanels[0]);
  end;

  if Assigned(FTabs) and (FTabs.ActiveTabIndex >= 0) and (FTabs.ActiveTabIndex < FPanels.Count) then
  begin
    Result := FPanels[FTabs.ActiveTabIndex];
  end;
end;

function TSCDockSite.GetPanel(AIndex: Integer): TSCDockPanel;
begin
  Result := FPanels[AIndex];
end;

function TSCDockSite.GetPanelCount: Integer;
begin
  Result := FPanels.Count;
end;

function TSCDockSite.IsTabbed: Boolean;
begin
  Result := FPanels.Count > 1;
end;

procedure TSCDockSite.EnsureTabs;
begin
  if Assigned(FTabs) then
  begin
    Exit;
  end;

  // 도크 전용 탭 컨트롤 — 탭 드래그를 스크린 좌표로 통지(세로 자유, 프리뷰는 매니저 가이드).
  FTabs := TSCDockTabControl.Create(Self);
  // Parent 를 가장 먼저 지정한다(윈도우 핸들 확보).
  FTabs.Parent := Self;
  FTabs.Align := alClient;
  { 주의: <b>워크스페이스 문서 탭과 같은 모양·같은 높이로 둔다</b>. 따로 정하면 같은 창 안에
    <b>생김새가 다른 탭 두 벌</b>이 나란히 놓여 도크 탭이 문서 탭보다 낮고 각져 보인다.
    스타일·높이는 컴포넌트 기본값(<c>tsLine</c> + <c>TAB_BAR_H</c>)을 그대로 쓴다 — 값을
    여기 박아 두면 기본값이 바뀔 때 이쪽만 옛 모양으로 남는다.
    주의: <c>TSCDockTabControl</c> 생성자도 스타일을 정하지 않는다. }
  FTabs.TabPosition := FTabPosition;

  // 좁은 도크 폭에서도 여러 탭이 잘리지 않도록 최소폭·좌우 패딩만 줄인다(모양·높이는 그대로).
  FTabs.TabMinWidth := 36;
  FTabs.TabPadding := 12;
  { 추가 버튼은 없고, 닫기는 <b>마우스가 올라간 탭에만</b> 보인다.
    주의: 도구창은 문서와 달리 닫는 일이 드물다 — 활성 탭에 늘 ×가 떠 있으면 좁은 도크에서
      제목보다 그것이 먼저 눈에 든다. 폭은 tcsNone 이 아닌 한 미리 잡아 두므로 호버에
      따라 탭이 들썩이지 않는다(GetTabWidth). }
  FTabs.ShowAddButton := False;
  FTabs.TabCloseStyle := tcsHover;
  // 탭 드래그 → 매니저 가이드/도킹 세션으로 중계.
  FTabs.OnTabDragStart := HandleTabDragStart;
  FTabs.OnTabDragMove := HandleTabDragMove;
  FTabs.OnTabDragEnd := HandleTabDragEnd;
  FTabs.OnTabReorder := HandleTabReorder;
  FTabs.OnBeforeTabClose := HandleTabBeforeClose;
end;

procedure TSCDockSite.DiscardTabs;
begin
  if not Assigned(FTabs) then
  begin
    Exit;
  end;

  // 주의: 패널을 먼저 사이트 직속으로 되돌린다 — 페이지 컨트롤/시트 파괴가 패널을 데려가지
  // 않게 하는 방어선이다(패널 소유자는 매니저다).
  for var LPanel in FPanels do
  begin
    if (LPanel.Parent <> Self) and CanPlacePanel(LPanel) then
    begin
      LPanel.Parent := Self;
    end;
  end;

  { 주의: 탭을 끌어 놓은 결과로 이 탭 컨트롤이 없어지는 경우, 지금은 <b>그 컨트롤의 마우스 처리 한가운데</b>다.
    여기서 해제하면 처리기가 돌아온 뒤 해제된 자기를 읽는다. 창과 주인 관계만 끊어 화면에서 치우고,
    해제는 메시지 루프로 미룬다. }
  var LTabs := FTabs;
  FTabs := nil;

  if LTabs.Busy then
  begin
    LTabs.Visible := False;
    LTabs.Parent := nil;
    RemoveComponent(LTabs);
    TThread.ForceQueue(nil,
      procedure
      begin
        LTabs.Free;
      end);
  end
  else
  begin
    LTabs.Free;
  end;
end;

function TSCDockSite.CanPlacePanel(APanel: TSCDockPanel): Boolean;
begin
  Result := not Assigned(APanel.Parent) or OwnsPanelWindow(APanel);
end;

procedure TSCDockSite.AddPanel(APanel: TSCDockPanel);
begin
  if not Assigned(APanel) then
  begin
    Exit;
  end;

  if FPanels.IndexOf(APanel) < 0 then
  begin
    FPanels.Add(APanel);
    { 주의: <b>패널의 OnClose 를 가로채지 않는다.</b> 여기서 자기 핸들러를 꽂고
      RemovePanel 에서 nil 로 지우면 — 플로팅으로 나가는 순간(사이트에서 빠지는 순간)
      <b>닫기 단추에 핸들러가 사라져</b> 눌러도 아무 일이 없다.
      닫기는 매니저가 등록 시점에 한 번 배선하고 끝까지 들고 있는다 — 한 슬롯에
      주인이 둘이면 늦게 손댄 쪽이 이긴다. }
    // 패널이 먼저 파괴될 수 있다(패널 Owner 는 폼, 사이트 Owner 는 매니저 — 파괴 순서가
    // 보장되지 않는다). 통지를 받아 참조를 끊지 않으면 종료 시 AV 가 난다.
    APanel.FreeNotification(Self);
  end;

  { 남의 자리(다른 사이트·팝아웃·떠 있는 창)에 얹힌 채 들어오면 먼저 떼어 낸다 —
    재구성은 남의 창에 얹힌 판을 가져오지 않는다(CanPlacePanel). }
  if not CanPlacePanel(APanel) then
  begin
    APanel.Parent := nil;
  end;

  Rebuild;
  SetActivePanel(APanel);
end;

procedure TSCDockSite.MovePanel(APanel: TSCDockPanel; ANewIndex: Integer);
begin
  var LOld := FPanels.IndexOf(APanel);
  if LOld < 0 then
  begin
    Exit;
  end;

  if ANewIndex < 0 then
  begin
    ANewIndex := 0;
  end;

  if ANewIndex > FPanels.Count - 1 then
  begin
    ANewIndex := FPanels.Count - 1;
  end;

  if ANewIndex = LOld then
  begin
    Exit;
  end;

  FPanels.Move(LOld, ANewIndex);
  Rebuild;
  SetActivePanel(APanel);
end;

function TSCDockSite.OwnsPanelWindow(APanel: TSCDockPanel): Boolean;
begin
  Result := False;
  if not Assigned(APanel) or not Assigned(APanel.Parent) then
  begin
    Exit;
  end;

  if APanel.Parent = Self then
  begin
    Exit(True);
  end;

  { 탭 모드 — 패널의 부모는 시트이고, 시트의 부모가 이 사이트의 탭 컨트롤이다. }
  Result := Assigned(FTabs) and (APanel.Parent.Parent = FTabs);
end;

function TSCDockSite.RemovePanel(APanel: TSCDockPanel): Boolean;
begin
  var LIndex := FPanels.IndexOf(APanel);
  Result := LIndex >= 0;
  if not Result then
  begin
    Exit;
  end;

  FPanels.Delete(LIndex);

  { 사이트에서 빠지는 패널은 화면에서도 떼어낸다(호출자가 다른 곳에 붙이거나 해제한다).
    주의: 단, <b>아직 이 사이트 안에 있을 때만</b>이다 — 자세한 이유는 OwnsPanelWindow 참조. }
  if OwnsPanelWindow(APanel) then
  begin
    APanel.Parent := nil;
  end;

  APanel.RemoveFreeNotification(Self);
  Rebuild;
end;

procedure TSCDockSite.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);

  // 파괴되는 패널을 목록에서 즉시 지운다 — 죽은 포인터를 잡고 있지 않게 하는 방어선이다.
  // 죽어가는 컴포넌트는 건드리지 않고 목록에서 빼기만 한다(Parent 대입 등 금지).
  if (Operation = opRemove) and (AComponent is TSCDockPanel) and Assigned(FPanels) then
  begin
    var LIndex := FPanels.IndexOf(TSCDockPanel(AComponent));
    if LIndex >= 0 then
    begin
      FPanels.Delete(LIndex);
      if not (csDestroying in ComponentState) then
      begin
        Rebuild;
      end;
    end;
  end;
end;

function TSCDockSite.FindPanel(const APanelId: string): TSCDockPanel;
begin
  for var LPanel in FPanels do
  begin
    if SameText(LPanel.PanelId, APanelId) then
    begin
      Exit(LPanel);
    end;
  end;

  Result := nil;
end;

procedure TSCDockSite.Rebuild;
begin
  if FUpdating then
  begin
    Exit;
  end;

  FUpdating := True;
  try
    if IsTabbed then
    begin
      EnsureTabs;

      // 탭 수를 패널 수에 맞춘다.
      while FTabs.TabCount < FPanels.Count do
      begin
        FTabs.AddTab('');
      end;

      { 주의: 탭을 줄이기 <b>전에</b> 패널을 전부 시트에서 떼어낸다.
        <c>CloseTab</c> 은 마지막에 시트를 <c>Free</c> 하는데, VCL 은 파괴되는 부모가 자식
        컨트롤을 함께 파괴한다 — 시트 안에 패널이 남아 있으면 <b>패널이 통째로 사라진다</b>.
        게다가 닫는 것은 항상 <b>마지막</b> 시트라, 정작 없어지는 것은 방금 뺀 패널이 아니라
        그 자리에 있던 <b>멀쩡한 패널</b>이 된다. DiscardTabs 도 같은 방어를 한다. }
      if FTabs.TabCount > FPanels.Count then
      begin
        for var LPanel in FPanels do
        begin
          { 이미 다른 사이트로 옮겨간 패널은 건드리지 않는다(건드리면 그쪽에서 고아가 된다). }
          if OwnsPanelWindow(LPanel) and (LPanel.Parent <> Self) then
          begin
            LPanel.Parent := Self;
          end;
        end;
      end;

      while FTabs.TabCount > FPanels.Count do
      begin
        FTabs.CloseTab(FTabs.TabCount - 1);
      end;

      { 각 패널을 대응 시트에 넣는다.
        주의: <b>탭 묶음에서도 판의 캡션줄을 둔다</b>(Visual Studio 도구 창 묶음과 같은
        구조). 활성 시트의 판만 보이므로 머리줄이 곧 「활성 판의 제목 + 핀·✕」가 된다. 캡션줄을 끄면
        탭이 둘 이상일 때 핀·닫기 단추가 <b>사라진다</b>. 탭 줄은 그래서 아래에
        둔다(TSCWorkbench.TabPosition 기본 tpBottom) — 위에 두면 탭과 머리줄이 겹쳐 제목이 두 번 보인다. }
      for var I := 0 to FPanels.Count - 1 do
      begin
        var LPanel := FPanels[I];
        var LSheet := FTabs.Tabs[I];
        LSheet.Caption := LPanel.Title;
        LSheet.OnShow := HandleSheetShow;

        if not CanPlacePanel(LPanel) then
        begin
          Continue;
        end;

        if LPanel.Parent <> LSheet then
        begin
          // Parent 를 가장 먼저 지정한다(윈도우 핸들 확보).
          LPanel.Parent := LSheet;
        end;

        LPanel.ShowCaption := True;
        LPanel.Align := alClient;
      end;
    end
    else
    begin
      // 단일(또는 빈) 존 — 페이지 컨트롤을 걷어내고 패널을 직접 채운다.
      DiscardTabs;

      if (FPanels.Count = 1) and CanPlacePanel(FPanels[0]) then
      begin
        var LPanel := FPanels[0];
        if LPanel.Parent <> Self then
        begin
          LPanel.Parent := Self;
        end;

        // 단일 표시에서는 패널 자신의 캡션바가 제목·핀·닫기를 제공한다.
        LPanel.ShowCaption := True;
        LPanel.Align := alClient;
      end;
    end;

    { 트리 재배치·호스트 사이 이관·띄운 창에서 되돌아오기가 모두 여기서 판을 앉힌다 —
      한 곳에서 배율을 맞추면 그 경로가 전부 덮인다. }
    for var LPanel in FPanels do
    begin
      if OwnsPanelWindow(LPanel) then
      begin
        SCDockMatchPPI(LPanel);
      end;
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TSCDockSite.RefreshTitles;
begin
  if not Assigned(FTabs) then
  begin
    Exit;
  end;

  for var I := 0 to FPanels.Count - 1 do
  begin
    if I < FTabs.TabCount then
    begin
      FTabs.Tabs[I].Caption := FPanels[I].Title;
    end;
  end;
end;

procedure TSCDockSite.SetActivePanel(AValue: TSCDockPanel);
begin
  if not Assigned(AValue) then
  begin
    Exit;
  end;

  var LIndex := FPanels.IndexOf(AValue);
  if LIndex < 0 then
  begin
    Exit;
  end;

  if IsTabbed and Assigned(FTabs) then
  begin
    if FTabs.ActiveTabIndex <> LIndex then
    begin
      FTabs.ActiveTabIndex := LIndex;   // 새 시트의 OnShow(HandleSheetShow)가 통지를 발생시킨다
      Exit;
    end;
  end;

  DoActivePanelChanged;
end;

procedure TSCDockSite.SetTabPosition(AValue: TSCTabPosition);
begin
  FTabPosition := AValue;
  if Assigned(FTabs) then
  begin
    FTabs.TabPosition := AValue;
  end;
end;

procedure TSCDockSite.HandleSheetShow(ASender: TObject);
begin
  if FUpdating then
  begin
    Exit;
  end;

  DoActivePanelChanged;
end;

procedure TSCDockSite.HandleTabDragStart(ASender: TSCDockTabControl; ATabIndex: Integer;
  const AScreenPos: TPoint);
begin
  if (ATabIndex < 0) or (ATabIndex >= FPanels.Count) then
  begin
    Exit;
  end;

  if Assigned(FOnPanelDragStart) then
  begin
    FOnPanelDragStart(Self, FPanels[ATabIndex], AScreenPos);
  end;
end;

procedure TSCDockSite.HandleTabDragMove(ASender: TSCDockTabControl; ATabIndex: Integer;
  const AScreenPos: TPoint);
begin
  if (ATabIndex < 0) or (ATabIndex >= FPanels.Count) then
  begin
    Exit;
  end;

  if Assigned(FOnPanelDragMove) then
  begin
    FOnPanelDragMove(Self, FPanels[ATabIndex], AScreenPos);
  end;
end;

procedure TSCDockSite.HandleTabDragEnd(ASender: TSCDockTabControl; ATabIndex: Integer;
  const AScreenPos: TPoint);
begin
  if (ATabIndex < 0) or (ATabIndex >= FPanels.Count) then
  begin
    Exit;
  end;

  // 취소된 끌기는 순서 변경으로도 보지 않는다 — 매니저가 표시만 거두게 곧바로 넘긴다.
  if GSCDockDragCancel then
  begin
    if Assigned(FOnPanelDragEnd) then
    begin
      FOnPanelDragEnd(Self, FPanels[ATabIndex], AScreenPos);
    end;

    Exit;
  end;

  { 주의: 같은 탭 바 안에서 끝났으면 <b>순서 변경</b>이다 — 도킹 세션으로 넘기지 않는다.
    (넘기면 자기 존이 대상에서 제외돼 아무 일도 일어나지 않는다 — 재정렬이 불가능했던 이유다.) }
  if Assigned(FTabs) then
  begin
    var LLocal := FTabs.ScreenToClient(AScreenPos);
    var LOver := FTabs.TabIndexAtPos(LLocal.X, LLocal.Y);
    { 주의: 같은 자리로 돌아와 놓았어도 <b>알린다</b>(제자리 재정렬 = 아무 일도 없음). 끌기
      시작에서 매니저가 띄운 가이드 오버레이·고스트를 거두는 것이 이 통지뿐이다 —
      여기서 그냥 나가면 <b>다이아몬드가 화면에 남는다</b>. 도킹 세션(DragEnd)으로 넘기면
      제자리 재도킹이 되므로 그쪽은 아니다. }
    if (LOver >= 0) and Assigned(FOnPanelReorder) then
    begin
      FOnPanelReorder(Self, FPanels[ATabIndex], LOver);
      Exit;
    end;

    if LOver = ATabIndex then
    begin
      Exit;
    end;
  end;

  if Assigned(FOnPanelDragEnd) then
  begin
    FOnPanelDragEnd(Self, FPanels[ATabIndex], AScreenPos);
  end;
end;

procedure TSCDockSite.HandleTabBeforeClose(ASender: TObject; ATabIndex: Integer; var AAllow: Boolean);
begin
  { 주의: <b>범용 닫기를 막는다.</b> 범용 컨트롤은 탭을 닫으면 그 <b>시트를 해제</b>하는데, 시트 안에는
    판이 들어 있어 판까지 함께 파괴된다 — 매니저는 죽은 판을 계속 쥐고 있다가 다음 배치에서
    <b>EInvalidPointer·AV</b> 로 터진다.
    판의 캡션 ✕ 와 같은 닫기 경로(판의 OnClose → 매니저 UndockPanel)로 보낸다.
    주의: 지금 닫지 않고 미룬다 — 그 경로가 이 사이트의 탭 컨트롤을 해제할 수 있는데(판이 하나 남으면
      탭을 걷는다), 지금은 바로 그 컨트롤의 마우스 처리 한가운데다.
    주의: <b>재구성 중의 닫기는 막지 않는다</b> — Rebuild 가 남는 탭을 CloseTab 으로 줄이는데(판은 미리 떼어
      둔다), 그것까지 막으면 <c>while TabCount > PanelCount</c> 가 끝나지 않는다(시험이 멈췄다). }
  if FUpdating then
  begin
    Exit;
  end;

  AAllow := False;

  if (ATabIndex < 0) or (ATabIndex >= FPanels.Count) or not HandleAllocated then
  begin
    Exit;
  end;

  FPendingCloseId := FPanels[ATabIndex].PanelId;
  PostMessage(Handle, WM_USER + 311, 0, 0);
end;

procedure TSCDockSite.WMDockTabClose(var AMessage: TMessage);
begin
  var LId := FPendingCloseId;
  FPendingCloseId := '';

  // 그 사이 판이 다른 곳으로 갔거나 사라졌으면 할 일이 없다.
  var LPanel := FindPanel(LId);
  if not Assigned(LPanel) or not Assigned(LPanel.OnClose) then
  begin
    Exit;
  end;

  LPanel.OnClose(LPanel);
end;

procedure TSCDockSite.HandleTabReorder(ASender: TSCDockTabControl; AFromIndex, AToIndex: Integer);
begin
  if (AFromIndex < 0) or (AFromIndex >= FPanels.Count) or not Assigned(FOnPanelReorder) then
  begin
    Exit;
  end;

  // 매니저가 트리와 이 사이트의 목록을 함께 옮긴다(HandleSiteReorder) — 여기서 직접 옮기지 않는다.
  FOnPanelReorder(Self, FPanels[AFromIndex], AToIndex);
end;

procedure TSCDockSite.DoActivePanelChanged;
begin
  if Assigned(FOnActivePanelChanged) then
  begin
    FOnActivePanelChanged(Self);
  end;
end;

{$ENDREGION}

end.
