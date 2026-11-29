/// <summary>
///   조직도 — 상자와 잇는 선으로 <b>계층</b>을 그린다.
/// </summary>
/// <remarks>
///   조직·분류·구성 트리를 <b>위에서 아래로</b> 펼쳐 보이는 자리다. 같은 계층 데이터라도
///   <see cref="TSCTreeView"/> 는 목록으로 접고 펴는 반면 이쪽은 <b>한눈에 관계를 보이는</b> 것이 목적이다.
///   <para>주의: 배치는 고전적인 <b>tidy tree</b> 방식이다 — 잎을 왼쪽부터 차례로 놓고, 부모는
///   자식들의 <b>가운데</b>에 둔다. 그래서 형제가 늘어도 선이 꼬이지 않는다.</para>
///   <para>주의: 플로차트(임의 연결)가 아니라 <b>트리</b>다. 한 노드에 부모는 하나뿐이다 —
///   임의 그래프는 선이 겹치지 않게 놓는 문제가 통째로 달라서 여기에 얹지 않는다.</para>
/// </remarks>
unit SCOrgChart;

interface

{$REGION 'uses'}
uses
  Winapi.Windows,   { VK_* · DLGC_WANTARROWS · MulDiv }
  Winapi.Messages,
  System.Classes,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  Vcl.Controls,
  SCCanvas,        { TSCCanvasBase — ISCPrintable.PrintPage 의 캔버스 }
  SCDirect2D,
  SCPrint,         { ISCPrintable — 인쇄 계약 }
  SCBase,
  SCScrollControl,
  SCUIAProvider,
  SCColor;   { ISCAccessible — 접근성 계약 }
{$ENDREGION}

type
  TSCOrgChart = class;
  TSCOrgNodes = class;

  /// <summary>조직도의 상자 하나.</summary>
  TSCOrgNode = class(TCollectionItem)
  private
    FCaption: string;
    FChildren: TSCOrgNodes;
    FColor: TColor;
    FSubText: string;
    FTag: NativeInt;

    { 배치 결과 — Layout 이 채우고 Paint 가 읽는다(픽셀). }
    FBoxX: Integer;
    FBoxY: Integer;
    procedure SetColor(AValue: TColor);

    procedure SetCaption(const AValue: string);
    procedure SetChildren(AValue: TSCOrgNodes);
    procedure SetSubText(const AValue: string);
  protected
    function  GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;

    /// <summary>자식 상자를 더한다.</summary>
    /// <param name="ACaption">이름.</param>
    /// <param name="ASubText">아래 줄에 작게 붙는 글(직책 등).</param>
    /// <returns>더해진 상자.</returns>
    function  AddChild(const ACaption: string; const ASubText: string = ''): TSCOrgNode;
  published
    /// <summary>상자에 크게 쓰는 이름.</summary>
    property Caption: string read FCaption write SetCaption;
    /// <summary>자식 상자들. 폼 디자이너에서 단계별로 편집할 수 있다.</summary>
    property Children: TSCOrgNodes read FChildren write SetChildren;
    /// <summary>상자 색. <c>clNone</c>(기본)이면 테마 색을 쓴다.</summary>
    property Color: TColor read FColor write SetColor default clNone;
    /// <summary>이름 아래에 작게 붙는 글(직책·인원 등).</summary>
    property SubText: string read FSubText write SetSubText;
    /// <summary>호출측이 쓰는 임의 값.</summary>
    property Tag: NativeInt read FTag write FTag default 0;
  end;

  /// <summary>상자 컬렉션.</summary>
  TSCOrgNodes = class(TSCOwnedCollection)
  private
    function  GetItem(AIndex: Integer): TSCOrgNode;
    procedure SetItem(AIndex: Integer; AValue: TSCOrgNode);
  protected
    { 주의: 항목이 부르는 <c>Changed</c> 를 <b>다시 그리기로 잇는다</b> — 이 재정의가 없으면
      항목 세터가 <c>Changed</c> 를 불러도 아무 일도 일어나지 않는다
      (<c>TCollection.Update</c> 기본 구현이 비어 있다). }
    procedure Update(AItem: TCollectionItem); override;
    procedure Notify(AItem: TCollectionItem; AAction: TCollectionNotification); override;
  public
    constructor Create(AOwner: TPersistent);

    /// <summary>상자를 더한다.</summary>
    function  Add(const ACaption: string; const ASubText: string = ''): TSCOrgNode; overload;

    /// <summary>인덱스로 상자에 접근합니다.</summary>
    property Items[AIndex: Integer]: TSCOrgNode read GetItem write SetItem; default;
  end;

  /// <summary>상자 관련 이벤트.</summary>
  TSCOrgNodeEvent = procedure(ASender: TObject; ANode: TSCOrgNode) of object;

  /// <summary>조직도 컨트롤.</summary>
  /// <remarks>
  ///   주의: <b>접근성</b>: 상자 하나가 트리 항목 하나다(<c>urTree</c> + <c>urTreeItem</c>).
  ///   <c>Level</c>·<c>ParentId</c> 를 함께 내야 낭독기가 <b>「누구 밑의 누구」</b>를 말할 수 있다 —
  ///   평평한 목록으로 내면 조직도에서 <b>계층이라는 정보 자체가 사라진다</b>.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCOrgChart = class(TSCScrollControl, ISCPrintable, ISCAccessible)
  private
    FBoxHeight: Integer;
    FBoxWidth: Integer;
    FHGap: Integer;
    FRoots: TSCOrgNodes;
    FSelected: TSCOrgNode;
    FVGap: Integer;
    FPrintScale: Single;      // PreparePrint 가 잰 축소 배율 — PrintPage 가 그대로 쓴다

    FOnNodeClick: TSCOrgNodeEvent;
    procedure SetBoxHeight(AValue: Integer);
    procedure SetBoxWidth(AValue: Integer);
    procedure SetHGap(AValue: Integer);
    function  IsRootsStored: Boolean;
    procedure SetRoots(AValue: TSCOrgNodes);
    procedure SetVGap(AValue: Integer);
  protected
    /// <summary>
    ///   상자 좌표를 다시 계산한다 — 잎을 왼쪽부터 놓고 부모를 자식들 가운데에 둔다.
    /// </summary>
    /// <returns>배치가 차지한 전체 크기(픽셀).</returns>
    /// <remarks>주의: 그리기 전에 <b>반드시</b> 부른다. 좌표를 노드에 적어 두므로 Paint·히트테스트가
    ///   같은 값을 본다 — 두 곳에서 따로 계산하면 클릭 자리와 그림이 어긋난다.</remarks>
    function  Layout: TSize;
    /// <summary>그 자리에 있는 상자(없으면 nil).</summary>
    function  NodeAt(AX, AY: Integer): TSCOrgNode;
    /// <summary>DFS 차례로 센 <c>AId</c> 번째 상자(없으면 nil) — UIA 요소 Id 의 해석.</summary>
    /// <remarks>
    ///   주의: Id 를 <b>DFS 차례</b>로 두는 까닭: 트리는 인덱스가 하나로 떨어지지 않는데,
    ///   화면에 그려지는 차례와 같아야 낭독기가 「셋째 상자」를 사람이 보는 것과 같이
    ///   가리킨다. 상자가 더해지면 번호가 밀리지만 그때는 트리가 통째로 다시 읽힌다.
    /// </remarks>
    function  NodeById(AId: Integer): TSCOrgNode;

    /// <summary>고른 노드의 부모를 찾는다(루트면 <c>nil</c>).</summary>
    /// <param name="ANode">찾을 노드.</param>
    /// <returns>부모 노드. 없으면 <c>nil</c>.</returns>
    function  ParentOf(ANode: TSCOrgNode): TSCOrgNode;
    /// <summary>상자가 지워지려 한다 — 선택이 그것이면 끊는다. 노드 컬렉션이 부른다.</summary>
    /// <param name="ANode">지워질 상자.</param>
    procedure NodeRemoving(ANode: TSCOrgNode);
    /// <summary>그 노드가 속한 형제 목록과 그 안 인덱스.</summary>
    /// <param name="ANode">찾을 노드.</param>
    /// <param name="AIndex">형제 목록 안의 인덱스.</param>
    /// <returns>형제 컬렉션. 못 찾으면 <c>nil</c>.</returns>
    function  SiblingsOf(ANode: TSCOrgNode; out AIndex: Integer): TSCOrgNodes;
    /// <summary>노드를 고르고 화면 안으로 들인다.</summary>
    /// <param name="ANode">고를 노드. <c>nil</c> 이면 아무 일도 없다.</param>
    procedure SelectNode(ANode: TSCOrgNode);
    /// <summary>고른 노드가 보이도록 스크롤을 맞춘다.</summary>
    procedure EnsureNodeVisible;
    /// <summary>트리 구조를 따라 노드 사이를 옮기고 Enter/Space 로 고른다.</summary>
    /// <remarks>
    ///   <para>주의: 이동은 <b>트리 의미</b>를 따른다 — ↑ 부모, ↓ 첫 자식, ←/→ 형제.
    ///   조직도에서 위아래는 <b>계층</b>이고 좌우는 <b>동급</b>이라, 화면 좌표로 가장
    ///   가까운 상자를 고르는 방식보다 뜻이 분명하다(대시보드 타일은 계층이 없어
    ///   기하학적 방식을 썼다 — 같은 문제가 아니다).</para>
    /// </remarks>
    /// <param name="AKey">눌린 가상 키 코드. 처리했으면 0 으로 지운다.</param>
    /// <param name="AShift">보조 키 상태.</param>
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure WMGetDlgCode(var AMessage: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>모든 상자를 지운다.</summary>
    procedure Clear;

    { ISCPrintable — 도표 전체를 한 장에 맞춰 축소해 그린다. }
    /// <summary>
    ///   주어진 지면에 맞춰 배치를 계산하고 총 페이지 수를 돌려줍니다(<c>ISCPrintable</c>).
    /// </summary>
    /// <param name="APage">지면 정보.</param>
    /// <returns>도표가 있으면 1, 없으면 0.</returns>
    /// <remarks>
    ///   주의: 조직도는 <b>한 장에 맞춰 축소</b>합니다 — 타일로 쪼개면 선이 페이지 경계에서 끊겨
    ///   누가 누구 밑인지 알 수 없게 됩니다. 사람이 많아 글자가 너무 작아지면 가지를 접어
    ///   범위를 줄여 인쇄하십시오. 확대는 하지 않습니다(작은 도표를 늘리면 흉합니다).
    /// </remarks>
    function  PreparePrint(const APage: TSCPrintPageInfo): Integer;
    /// <summary>계산된 배치로 한 페이지를 캔버스에 그립니다(<c>ISCPrintable</c>).</summary>
    /// <param name="ACanvas">그릴 캔버스.</param>
    /// <param name="APage">그릴 페이지 정보.</param>
    procedure PrintPage(ACanvas: TSCCanvasBase; const APage: TSCPrintPageInfo);

    { ISCAccessible — 조직 트리(Selection FragmentRoot + 상자 프래그먼트). }
    function  UIARole: TSCUIARole;
    function  UIAName: string;
    function  UIAValue: string;
    function  UIAPatterns: TSCUIAPatterns;
    function  UIAEnabled: Boolean;
    procedure UIAInvoke;
    function  UIAToggleState: TSCUIAToggle;
    procedure UIAToggle;
    function  UIAReadOnly: Boolean;
    procedure UIASetValue(const AValue: string);
    function  UIAElements: TSCUIAElements;
    procedure UIAElementInvoke(const AId: Integer); virtual;
    procedure UIAElementSelect(const AId: Integer); virtual;
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);

    /// <summary>현재 고른 상자(없으면 nil).</summary>
    property SelectedNode: TSCOrgNode read FSelected;
  published
    /// <summary>상자 높이(96DPI 논리값). 기본 44.</summary>
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 44;
    /// <summary>상자 폭(96DPI 논리값). 기본 120.</summary>
    property BoxWidth: Integer read FBoxWidth write SetBoxWidth default 120;
    /// <summary>형제 사이 가로 간격(96DPI 논리값). 기본 16.</summary>
    property HGap: Integer read FHGap write SetHGap default 16;
    /// <summary>계층 사이 세로 간격(96DPI 논리값). 기본 32.</summary>
    property VGap: Integer read FVGap write SetVGap default 32;
    /// <summary>최상위 상자들. 여러 개면 나란히 놓인다.</summary>
    property Roots: TSCOrgNodes read FRoots write SetRoots stored IsRootsStored;

    /// <summary>상자를 눌렀을 때 발생합니다.</summary>
    property OnNodeClick: TSCOrgNodeEvent read FOnNodeClick write FOnNodeClick;

    property Align;
    property Anchors;
    property Color;
    property Font;
    property Height;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property Width;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  SCTheme;
{$ENDREGION}

{$REGION 'TSCOrgNode'}

constructor TSCOrgNode.Create(ACollection: TCollection);
begin
  FColor := clNone;

  { 주의: 하위 컬렉션은 <c>inherited</c> 보다 먼저 만든다 — <c>inherited</c> 안에서 이 항목이
    컬렉션에 끼워지므로, 그 순간 배치를 다시 재는 통지가 걸려 있으면 <c>Children</c> 이
    nil 인 채로 읽힌다. 지금은 그 통지가 없지만, 생기면 접근 위반이 난다(같은 모양의 SCKanban 참고). }
  FChildren := TSCOrgNodes.Create(Self);

  inherited;
end;

destructor TSCOrgNode.Destroy;
begin
  FreeAndNil(FChildren);

  inherited;
end;

function TSCOrgNode.AddChild(const ACaption, ASubText: string): TSCOrgNode;
begin
  Result := FChildren.Add(ACaption, ASubText);
end;

function TSCOrgNode.GetDisplayName: string;
begin
  if FCaption <> '' then
  begin
    Result := FCaption;
  end
  else
  begin
    Result := inherited GetDisplayName;
  end;
end;

procedure TSCOrgNode.SetCaption(const AValue: string);
begin
  if FCaption <> AValue then
  begin
    FCaption := AValue;
    Changed(False);
  end;
end;

procedure TSCOrgNode.SetChildren(AValue: TSCOrgNodes);
begin
  FChildren.Assign(AValue);
end;

procedure TSCOrgNode.SetSubText(const AValue: string);
begin
  if FSubText <> AValue then
  begin
    FSubText := AValue;
    Changed(False);
  end;
end;

{$ENDREGION}

{$REGION 'TSCOrgNodes'}

procedure TSCOrgNodes.Notify(AItem: TCollectionItem; AAction: TCollectionNotification);
begin
  { 주의: 조직도는 선택한 상자를 포인터로 든다. 상자가 지워질 때 끊지 않으면 그 뒤의 화살표 키가 해제된
    상자를 읽는다. 자식 목록의 주인은 상자이므로, 주인을 거슬러 올라가 조직도를 찾는다.
    자손은 따로 볼 필요가 없다 — 상자가 지워지면 그 자식들도 하나씩 이 통지를 낸다. }
  if AAction in [cnDeleting, cnExtracting] then
  begin
    var LOwner := Owner;
    while (LOwner is TSCOrgNode) and (TSCOrgNode(LOwner).Collection <> nil) do
    begin
      LOwner := TSCOrgNode(LOwner).Collection.Owner;
    end;

    if LOwner is TSCOrgChart then
    begin
      TSCOrgChart(LOwner).NodeRemoving(TSCOrgNode(AItem));
    end;
  end;

  inherited;
end;

procedure TSCOrgNodes.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);

  var LOwner := GetOwner;
  if LOwner is TControl then
  begin
    TControl(LOwner).Invalidate;
  end;
end;

procedure TSCOrgNode.SetColor(AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Changed(False);   { 컬렉션의 Update 가 소유 컨트롤을 다시 그린다 }
  end;
end;

constructor TSCOrgNodes.Create(AOwner: TPersistent);
begin
  inherited Create(AOwner, TSCOrgNode);
end;

function TSCOrgNodes.Add(const ACaption, ASubText: string): TSCOrgNode;
begin
  Result := TSCOrgNode(inherited Add);
  Result.Caption := ACaption;
  Result.SubText := ASubText;
end;

function TSCOrgNodes.GetItem(AIndex: Integer): TSCOrgNode;
begin
  Result := TSCOrgNode(inherited Items[AIndex]);
end;

procedure TSCOrgNodes.SetItem(AIndex: Integer; AValue: TSCOrgNode);
begin
  inherited SetItem(AIndex, AValue);
end;

{$ENDREGION}

{$REGION 'TSCOrgChart'}

constructor TSCOrgChart.Create(AOwner: TComponent);
begin
  inherited;

  ControlStyle := ControlStyle + [csOpaque];

  FRoots := TSCOrgNodes.Create(Self);
  FBoxWidth := 120;
  FBoxHeight := 44;
  FHGap := 16;
  FVGap := 32;

  ScrollBarVisible := sbvBoth;
  TabStop := True;

  { 팔레트에서 끌지 않고 눌러 놓으면 생성자의 크기가 그대로 쓰인다 — 0×0 이면 폼에서 보이지 않는다. }
  Width := 400;
  Height := 300;
end;

destructor TSCOrgChart.Destroy;
begin
  FSelected := nil;   { 컬렉션 원소 약참조 — dangling 방지 }

  inherited;

  FreeAndNil(FRoots);
end;

procedure TSCOrgChart.Clear;
begin
  FSelected := nil;
  FRoots.Clear;
  Invalidate;
end;

function TSCOrgChart.Layout: TSize;
var
  LBoxW: Integer;
  LBoxH: Integer;
  LHGap: Integer;
  LVGap: Integer;
  LCursorX: Integer;   // 다음 잎을 놓을 X — 왼쪽부터 차례로 채운다
  LMaxRight: Integer;
  LMaxBottom: Integer;

  { 한 노드를 배치하고 그 노드가 차지한 가로 구간의 <b>가운데</b> X 를 돌려준다. }
  function Place(ANode: TSCOrgNode; ADepth: Integer): Integer;
  begin
    var LY := ADepth * (LBoxH + LVGap);

    if ANode.Children.Count = 0 then
    begin
      { 잎 — 커서 자리에 놓고 커서를 한 칸 민다. }
      ANode.FBoxX := LCursorX;
      ANode.FBoxY := LY;

      Result := LCursorX + LBoxW div 2;
      Inc(LCursorX, LBoxW + LHGap);
    end
    else
    begin
      var LFirst := 0;
      var LLast := 0;

      for var I := 0 to ANode.Children.Count - 1 do
      begin
        var LC := Place(ANode.Children[I], ADepth + 1);

        if I = 0 then
        begin
          LFirst := LC;
        end;

        LLast := LC;
      end;

      { 주의: 부모는 자식들의 <b>가운데</b>에 둔다 — 왼쪽 정렬로 두면 자식이 늘 때마다
        선이 사선으로 길어져 읽기 어려워진다. }
      Result := (LFirst + LLast) div 2;
      ANode.FBoxX := Result - LBoxW div 2;
      ANode.FBoxY := LY;
    end;

    if ANode.FBoxX + LBoxW > LMaxRight then
    begin
      LMaxRight := ANode.FBoxX + LBoxW;
    end;

    if LY + LBoxH > LMaxBottom then
    begin
      LMaxBottom := LY + LBoxH;
    end;
  end;

begin
  LBoxW := MulDiv(FBoxWidth, CurrentPPI, 96);
  LBoxH := MulDiv(FBoxHeight, CurrentPPI, 96);
  LHGap := MulDiv(FHGap, CurrentPPI, 96);
  LVGap := MulDiv(FVGap, CurrentPPI, 96);

  LCursorX := LHGap;
  LMaxRight := 0;
  LMaxBottom := 0;

  for var I := 0 to FRoots.Count - 1 do
  begin
    Place(FRoots[I], 0);
  end;

  Result.cx := LMaxRight + LHGap;
  Result.cy := LMaxBottom + LVGap;
end;

function TSCOrgChart.NodeAt(AX, AY: Integer): TSCOrgNode;
var
  LBoxW: Integer;
  LBoxH: Integer;

  function Hit(ANodes: TSCOrgNodes): TSCOrgNode;
  begin
    Result := nil;

    for var I := 0 to ANodes.Count - 1 do
    begin
      var LNode := ANodes[I];
      var LR := Rect(LNode.FBoxX - ScrollLeft, LNode.FBoxY - ScrollTop,
        LNode.FBoxX - ScrollLeft + LBoxW, LNode.FBoxY - ScrollTop + LBoxH);

      if PtInRect(LR, Point(AX, AY)) then
      begin
        Exit(LNode);
      end;

      Result := Hit(LNode.Children);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;

begin
  LBoxW := MulDiv(FBoxWidth, CurrentPPI, 96);
  LBoxH := MulDiv(FBoxHeight, CurrentPPI, 96);

  Result := Hit(FRoots);
end;

procedure TSCOrgChart.NodeRemoving(ANode: TSCOrgNode);
begin
  if FSelected = ANode then
  begin
    FSelected := nil;
    Invalidate;
  end;
end;

function TSCOrgChart.ParentOf(ANode: TSCOrgNode): TSCOrgNode;

  function Walk(ANodes: TSCOrgNodes; AParent: TSCOrgNode): TSCOrgNode;
  begin
    Result := nil;

    for var I := 0 to ANodes.Count - 1 do
    begin
      if ANodes[I] = ANode then
      begin
        Exit(AParent);
      end;

      Result := Walk(ANodes[I].Children, ANodes[I]);
      if Assigned(Result) then
      begin
        Exit;
      end;
    end;
  end;

begin
  Result := nil;

  if Assigned(ANode) then
  begin
    Result := Walk(FRoots, nil);
  end;
end;

function TSCOrgChart.SiblingsOf(ANode: TSCOrgNode; out AIndex: Integer): TSCOrgNodes;
begin
  Result := nil;
  AIndex := -1;

  if not Assigned(ANode) then
  begin
    Exit;
  end;

  var LParent := ParentOf(ANode);
  if Assigned(LParent) then
  begin
    Result := LParent.Children;
  end
  else
  begin
    Result := FRoots;
  end;

  for var I := 0 to Result.Count - 1 do
  begin
    if Result[I] = ANode then
    begin
      AIndex := I;
      Exit;
    end;
  end;

  { 목록에 없으면 형제를 말할 수 없다. }
  Result := nil;
end;

procedure TSCOrgChart.EnsureNodeVisible;
begin
  { 주의: 핸들이 없으면 굴리지 않는다 — Client 크기를 읽으면 핸들이 강제로 생겨, 부모가 아직 없으면
    「has no parent window」 로 터진다. 코드로 만든 조직도에 부모를 붙이기 전에 데이터 소스를 이으면
    선택 동기화가 이 길을 탄다. }
  if not Assigned(FSelected) or not HandleAllocated then
  begin
    Exit;
  end;

  var LBoxW := MulDiv(FBoxWidth, CurrentPPI, 96);
  var LBoxH := MulDiv(FBoxHeight, CurrentPPI, 96);

  if FSelected.FBoxX < ScrollLeft then
  begin
    ScrollLeft := FSelected.FBoxX;
  end
  else
  if FSelected.FBoxX + LBoxW > ScrollLeft + ClientWidth then
  begin
    ScrollLeft := FSelected.FBoxX + LBoxW - ClientWidth;
  end;

  if FSelected.FBoxY < ScrollTop then
  begin
    ScrollTop := FSelected.FBoxY;
  end
  else
  if FSelected.FBoxY + LBoxH > ScrollTop + ClientHeight then
  begin
    ScrollTop := FSelected.FBoxY + LBoxH - ClientHeight;
  end;
end;

procedure TSCOrgChart.SelectNode(ANode: TSCOrgNode);
begin
  if not Assigned(ANode) or (ANode = FSelected) then
  begin
    Exit;
  end;

  FSelected := ANode;
  EnsureNodeVisible;
  Invalidate;
end;

procedure TSCOrgChart.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  if FRoots.Count = 0 then
  begin
    inherited KeyDown(AKey, AShift);
    Exit;
  end;

  { 아직 아무것도 고르지 않았으면 첫 루트부터 — 키보드로 처음 들어왔을 때 기준이 필요하다. }
  if not Assigned(FSelected) then
  begin
    if AKey in [VK_UP, VK_DOWN, VK_LEFT, VK_RIGHT, VK_HOME] then
    begin
      SelectNode(FRoots[0]);
      AKey := 0;
      Exit;
    end;
  end;

  case AKey of
    VK_UP:
    begin
      SelectNode(ParentOf(FSelected));
      AKey := 0;
    end;

    VK_DOWN:
    begin
      if Assigned(FSelected) and (FSelected.Children.Count > 0) then
      begin
        SelectNode(FSelected.Children[0]);
      end;

      AKey := 0;
    end;

    VK_LEFT, VK_RIGHT:
    begin
      var LIndex := -1;
      var LSiblings := SiblingsOf(FSelected, LIndex);

      if Assigned(LSiblings) and (LIndex >= 0) then
      begin
        var LNew := LIndex;
        if AKey = VK_LEFT then
        begin
          Dec(LNew);
        end
        else
        begin
          Inc(LNew);
        end;

        { 형제 끝에서 순환하지 않는다 — 옆 가지로 건너뛰면 어디로 갔는지 알 수 없다. }
        if (LNew >= 0) and (LNew < LSiblings.Count) then
        begin
          SelectNode(LSiblings[LNew]);
        end;
      end;

      AKey := 0;
    end;

    VK_HOME:
    begin
      SelectNode(FRoots[0]);
      AKey := 0;
    end;

    VK_RETURN, VK_SPACE:
    begin
      if Assigned(FSelected) and Assigned(FOnNodeClick) then
      begin
        FOnNodeClick(Self, FSelected);
      end;

      AKey := 0;
    end;
  end;

  inherited KeyDown(AKey, AShift);
end;

procedure TSCOrgChart.WMGetDlgCode(var AMessage: TWMGetDlgCode);
begin
  inherited;

  AMessage.Result := AMessage.Result or DLGC_WANTARROWS;
end;

procedure TSCOrgChart.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if CanFocus and not Focused then
  begin
    SetFocus;
  end;

  var LNode := NodeAt(AX, AY);
  if LNode = FSelected then
  begin
    Exit;
  end;

  FSelected := LNode;
  Invalidate;

  if Assigned(LNode) and Assigned(FOnNodeClick) then
  begin
    FOnNodeClick(Self, LNode);
  end;
end;

function TSCOrgChart.PreparePrint(const APage: TSCPrintPageInfo): Integer;
begin
  FPrintScale := 1.0;

  if FRoots.Count = 0 then
  begin
    Exit(0);
  end;

  var LSize := Layout;
  if (LSize.cx <= 0) or (LSize.cy <= 0) then
  begin
    Exit(0);
  end;

  { 넘칠 때만 줄인다 — 작은 도표를 종이만큼 늘리면 상자만 커지고 보기 흉하다. }
  var LSX := APage.ContentRect.Width / LSize.cx;
  var LSY := APage.ContentRect.Height / LSize.cy;

  FPrintScale := LSX;
  if LSY < FPrintScale then
  begin
    FPrintScale := LSY;
  end;

  if FPrintScale > 1.0 then
  begin
    FPrintScale := 1.0;
  end;

  Result := 1;
end;

procedure TSCOrgChart.PrintPage(ACanvas: TSCCanvasBase; const APage: TSCPrintPageInfo);

  { 한 노드와 그 자식들을 그린다. 화면 Paint 와 같은 배치 결과(FBoxX/FBoxY)를 축소해 쓴다. }
  procedure DrawNode(ANode: TSCOrgNode);
  begin
    var LX := APage.ContentRect.Left + ANode.FBoxX * FPrintScale;
    var LY := APage.ContentRect.Top + ANode.FBoxY * FPrintScale;
    // 주의: FBoxX/FBoxY 는 Layout 이 배율로 올린 화면 px 다 — 상자 크기도 같은 단위로 맞춰야 선·상자가 어긋나지 않는다.
    var LW := MulDiv(FBoxWidth, CurrentPPI, 96) * FPrintScale;
    var LH := MulDiv(FBoxHeight, CurrentPPI, 96) * FPrintScale;
    var LRect := TRectF.Create(LX, LY, LX + LW, LY + LH);

    ACanvas.StrokeRect(LRect, TSCColor.FromColor(clBlack), 0.5);
    ACanvas.DrawText(ANode.Caption, LX + 4 * FPrintScale, LY + 4 * FPrintScale,
      TSCColor.FromColor(clBlack));

    if ANode.SubText <> '' then
    begin
      ACanvas.DrawText(ANode.SubText, LX + 4 * FPrintScale, LY + LH / 2,
        TSCColor.FromColor(clGray));
    end;

    for var I := 0 to ANode.Children.Count - 1 do
    begin
      var LChild := ANode.Children[I];

      { 부모 아래 중앙 → 자식 위 중앙. 꺾인 선 대신 직선으로 잇는다(종이에서 충분히 읽힌다). }
      ACanvas.DrawLine(LX + LW / 2, LY + LH,
        APage.ContentRect.Left + LChild.FBoxX * FPrintScale + LW / 2,
        APage.ContentRect.Top + LChild.FBoxY * FPrintScale,
        TSCColor.FromColor(clGray), 0.4);

      DrawNode(LChild);
    end;
  end;

const
  PRINT_FONT_PT = 9;
begin
  if FRoots.Count = 0 then
  begin
    Exit;
  end;

  Layout;                             { FBoxX/FBoxY 를 확정한다 }

  var LPt := PRINT_FONT_PT * FPrintScale;
  if LPt < 5 then
  begin
    LPt := 5;                         { 너무 작으면 읽을 수 없다 — 하한을 둔다 }
  end;

  ACanvas.SetFont(Font.Name, LPt);

  for var I := 0 to FRoots.Count - 1 do
  begin
    DrawNode(FRoots[I]);
  end;
end;

procedure TSCOrgChart.Resize;
begin
  inherited;

  var LSize := Layout;
  SetContentSize(LSize.cx, LSize.cy);
end;

procedure TSCOrgChart.SetBoxHeight(AValue: Integer);
begin
  if AValue < 16 then
  begin
    AValue := 16;
  end;

  if FBoxHeight <> AValue then
  begin
    FBoxHeight := AValue;
    Invalidate;
  end;
end;

procedure TSCOrgChart.SetBoxWidth(AValue: Integer);
begin
  if AValue < 24 then
  begin
    AValue := 24;
  end;

  if FBoxWidth <> AValue then
  begin
    FBoxWidth := AValue;
    Invalidate;
  end;
end;

procedure TSCOrgChart.SetHGap(AValue: Integer);
begin
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if FHGap <> AValue then
  begin
    FHGap := AValue;
    Invalidate;
  end;
end;

function TSCOrgChart.IsRootsStored: Boolean;
begin
  Result := FRoots.Count > 0;
end;

procedure TSCOrgChart.SetRoots(AValue: TSCOrgNodes);
begin
  FRoots.Assign(AValue);
  Invalidate;
end;

procedure TSCOrgChart.SetVGap(AValue: Integer);
begin
  if AValue < 0 then
  begin
    AValue := 0;
  end;

  if FVGap <> AValue then
  begin
    FVGap := AValue;
    Invalidate;
  end;
end;

procedure TSCOrgChart.DoPaintD2D(ACanvas: TSCD2DCanvas);
var
  LBoxW: Integer;
  LBoxH: Integer;
  LLineColor: TColor;

  procedure PaintNodes(ANodes: TSCOrgNodes);
  begin
    for var I := 0 to ANodes.Count - 1 do
    begin
      var LNode := ANodes[I];
      var LX := LNode.FBoxX - ScrollLeft;
      var LY := LNode.FBoxY - ScrollTop;
      var LRect := Rect(LX, LY, LX + LBoxW, LY + LBoxH);

      { 자식으로 가는 선 — 상자를 그리기 <b>전에</b> 그어야 선이 상자 위로 지나가지 않는다. }
      for var K := 0 to LNode.Children.Count - 1 do
      begin
        var LC := LNode.Children[K];
        var LCX := LC.FBoxX - ScrollLeft + LBoxW div 2;
        var LCY := LC.FBoxY - ScrollTop;
        var LMidY := (LY + LBoxH + LCY) div 2;

        D2D.DrawVLine(LX + LBoxW div 2, LY + LBoxH, LMidY, LLineColor, 0.8);
        D2D.DrawHLine(LX + LBoxW div 2, LCX, LMidY, LLineColor, 0.8);
        D2D.DrawVLine(LCX, LMidY, LCY, LLineColor, 0.8);
      end;

      { 화면 밖이면 상자는 건너뛴다(선은 이미 그렸다 — 잘려도 무방). }
      if (LRect.Right >= 0) and (LRect.Left <= Width) and
        (LRect.Bottom >= 0) and (LRect.Top <= Height) then
      begin
        var LFill := LNode.Color;
        if LFill = clNone then
        begin
          LFill := Theme('bg.card');
        end;

        D2D.FillRoundRect(LRect, MulDiv(4, CurrentPPI, 96), LFill);

        var LBorder := Theme('border');
        var LBorderAlpha: Single := 1.0;
        if LNode = FSelected then
        begin
          LBorder := Theme('accent');

          { 주의: 포커스가 없으면 선택 테두리를 죽인다(Windows 표준) — 그대로 진하면 키보드가
            지금 어디로 가는지 알 수 없다. 지우지는 않는다(선택 자리는 읽혀야 한다). }
          if not Focused then
          begin
            LBorderAlpha := 0.45;
          end;
        end;

        D2D.DrawRoundRectOutline(LRect, MulDiv(4, CurrentPPI, 96), LBorder, LBorderAlpha, 1);

        { 키보드 커서 — 화살표가 옮기는 상자를 점선으로 두른다. Focused 일 때만. }
        if Focused and (LNode = FSelected) then
        begin
          var LInset := MulDiv(2, CurrentPPI, 96);
          D2D.DrawFocusRect(Rect(LRect.Left + LInset, LRect.Top + LInset, LRect.Right - LInset, LRect.Bottom - LInset),
            Theme('text'), 0.55);
        end;

        var LPad := MulDiv(4, CurrentPPI, 96);

        if LNode.SubText = '' then
        begin
          D2D.DrawTextRect(Rect(LRect.Left + LPad, LRect.Top, LRect.Right - LPad, LRect.Bottom),
            LNode.Caption, taCenter, Theme('text'), 1.0, 0, True);
        end
        else
        begin
          var LHalf := LRect.Height div 2;
          D2D.DrawTextRect(Rect(LRect.Left + LPad, LRect.Top, LRect.Right - LPad, LRect.Top + LHalf),
            LNode.Caption, taCenter, Theme('text'), 1.0, 0, True);
          D2D.DrawTextRect(Rect(LRect.Left + LPad, LRect.Top + LHalf, LRect.Right - LPad, LRect.Bottom),
            LNode.SubText, taCenter, Theme('text.secondary'), 1.0, 0, True);
        end;
      end;

      PaintNodes(LNode.Children);
    end;
  end;

begin
  D2D.SetFont(Font.Name, Font.Size);

  var LBg := Color;
  if (LBg = clNone) or (LBg = clDefault) then
  begin
    LBg := Theme('bg');
  end;

  D2D.FillRect(ClientRect, LBg);

  { 주의: 그리기 직전에 배치를 다시 계산한다 — 노드가 바뀌었는데 옛 좌표로 그리면
    선과 상자가 따로 논다. 계산 결과를 노드에 적어 두므로 히트테스트도 같은 값을 본다. }
  var LSize := Layout;
  SetContentSize(LSize.cx, LSize.cy);

  LBoxW := MulDiv(FBoxWidth, CurrentPPI, 96);
  LBoxH := MulDiv(FBoxHeight, CurrentPPI, 96);
  LLineColor := Theme('border.strong');

  PaintNodes(FRoots);

  PaintScrollBars(D2D);
end;

{$ENDREGION}

{$REGION 'TSCOrgChart — ISCAccessible'}

function TSCOrgChart.NodeById(AId: Integer): TSCOrgNode;
var
  LSeen: Integer;

  function Walk(ANodes: TSCOrgNodes): TSCOrgNode;
  begin
    Result := nil;

    for var I := 0 to ANodes.Count - 1 do
    begin
      if LSeen = AId then
      begin
        Exit(ANodes[I]);
      end;

      Inc(LSeen);
      Result := Walk(ANodes[I].Children);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;

begin
  Result := nil;
  if AId < 0 then
  begin
    Exit;
  end;

  LSeen := 0;
  Result := Walk(FRoots);
end;

function TSCOrgChart.UIARole: TSCUIARole;
begin
  Result := urTree;
end;

function TSCOrgChart.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCOrgChart.UIAValue: string;
begin
  Result := '';
end;

function TSCOrgChart.UIAPatterns: TSCUIAPatterns;
begin
  Result := [upSelection, upScroll];
end;

function TSCOrgChart.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCOrgChart.UIAInvoke;
begin
  // 트리 루트는 Invoke 대상이 아니다.
end;

function TSCOrgChart.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCOrgChart.UIAToggle;
begin
  // no-op.
end;

function TSCOrgChart.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCOrgChart.UIASetValue(const AValue: string);
begin
  // no-op.
end;

function TSCOrgChart.UIAElements: TSCUIAElements;
var
  LBoxW: Integer;
  LBoxH: Integer;
  LNextId: Integer;
  LResult: TSCUIAElements;

  procedure Walk(ANodes: TSCOrgNodes; AParentId, ALevel: Integer);
  begin
    for var I := 0 to ANodes.Count - 1 do
    begin
      var LNode := ANodes[I];
      var LId := LNextId;
      Inc(LNextId);

      var LRect := Rect(LNode.FBoxX - ScrollLeft, LNode.FBoxY - ScrollTop,
        LNode.FBoxX - ScrollLeft + LBoxW, LNode.FBoxY - ScrollTop + LBoxH);
      var LTopLeft := ClientToScreen(LRect.TopLeft);
      var LBotRight := ClientToScreen(LRect.BottomRight);

      var LElement := Default(TSCUIAElement);
      LElement.Id := LId;
      LElement.Role := urTreeItem;
      LElement.Name := LNode.Caption;
      LElement.Value := LNode.SubText;   { 직책 등 — 상자 아래 작은 글과 같은 것 }
      LElement.Bounds := TRect.Create(LTopLeft.X, LTopLeft.Y, LBotRight.X, LBotRight.Y);
      LElement.Patterns := [upSelectionItem, upInvoke];
      LElement.Row := -1;
      LElement.Col := -1;
      LElement.Selected := LNode = FSelected;
      LElement.Enabled := True;

      { 주의: 계층을 함께 낸다 — 이것이 없으면 조직도가 <b>평평한 목록</b>으로 읽혀
        「누구 밑의 누구」라는 정보가 통째로 사라진다. }
      LElement.Level := ALevel;
      LElement.ParentId := AParentId;

      LResult := LResult + [LElement];
      Walk(LNode.Children, LId, ALevel + 1);
    end;
  end;

begin
  Result := nil;
  if FRoots.Count = 0 then
  begin
    Exit;
  end;

  { 주의: 배치 좌표(FBoxX/FBoxY)는 Layout 이 채운다 — 그리기 전에 물어 오면 0 이 나와
    모든 상자가 왼쪽 위에 겹친 것으로 보고된다. }
  Layout;

  LBoxW := MulDiv(FBoxWidth, CurrentPPI, 96);
  LBoxH := MulDiv(FBoxHeight, CurrentPPI, 96);
  LNextId := 0;
  LResult := nil;

  { 주의: 트리는 <b>전부</b> 낸다 — 화면 밖을 빼면 부모가 빠져 자식의 ParentId 가 허공을
    가리키고, 그 순간 계층이 무너진다. 조직도는 상자 수가 애초에 많지 않다. }
  Walk(FRoots, -1, 0);
  Result := LResult;
end;

procedure TSCOrgChart.UIAElementInvoke(const AId: Integer);
begin
  var LNode := NodeById(AId);
  if LNode = nil then
  begin
    Exit;
  end;

  FSelected := LNode;
  Invalidate;

  if Assigned(FOnNodeClick) then
  begin
    FOnNodeClick(Self, LNode);
  end;
end;

procedure TSCOrgChart.UIAElementSelect(const AId: Integer);
begin
  var LNode := NodeById(AId);
  if LNode = nil then
  begin
    Exit;
  end;

  FSelected := LNode;
  Invalidate;
end;

procedure TSCOrgChart.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 조직도는 접었다 펴는 기능이 없다(전부 펼친 채로 그린다).
end;

function TSCOrgChart.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCOrgChart.UIASelectSelf;
begin
  // no-op.
end;

procedure TSCOrgChart.UIAElementToggle(const AId: Integer);
begin
  // 상자는 체크 상태가 없다.
end;

function TSCOrgChart.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCOrgChart.UIARangeSetValue(const AValue: Double);
begin
  // no-op.
end;

function TSCOrgChart.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCOrgChart.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

end.
