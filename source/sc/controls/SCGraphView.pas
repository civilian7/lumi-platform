{ 노드-링크 그래프 보기 — 점과 선을 받아 스스로 배치하고, 확대·이동·끌기·강조를 한다.

  주의: <b>무엇의 그래프인지 모른다.</b> 점은 열쇠(<c>Id</c>)와 이름뿐이고, 누르면 열쇠를 알려 줄 뿐이다 — 문서
  그래프·의존 관계·가계 어느 것이든 부르는 쪽이 뜻을 붙인다. 배치는 <see cref="TSCGraphLayout"/> 가 맡고, 이
  컨트롤은 화면 좌표와 손놀림만 다룬다.

  주의: <b>좌표는 둘이다.</b> 배치는 <b>논리 좌표</b>(96DPI 픽셀, DPI 와 무관)에서 풀고, 그릴 때
  <c>확대 × 배율</c> 을 곱하고 이동을 더해 장치 픽셀로 옮긴다. 그래서 모니터를 옮겨도 배치가 흔들리지 않는다.

  주의: <b>사용자가 화면을 만지기 전에는 늘 「전체 보기」를 따라간다.</b> 점이 자리를 찾아가는 동안 화면 밖으로
  흩어지면 볼 것이 없다. 한 번이라도 확대·이동하면 그때부터는 사용자의 시점을 지킨다. }
unit SCGraphView;

interface

{$REGION 'uses'}
uses
  SCActionTargets,
  System.Classes,
  System.Types,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  SCBase,
  SCDirect2D,
  SCUIAProvider,
  SCGraphLayout;
{$ENDREGION}

type
  /// <summary>점 이름을 언제 보일지.</summary>
  TSCGraphLabels = (
    glAuto,
    glAlways,
    glNever
  );

  /// <summary>점 하나에 대한 알림.</summary>
  /// <param name="ASender">그래프 보기.</param>
  /// <param name="AId">그 점의 열쇠. 점에서 벗어났으면(호버) 빈 문자열.</param>
  TSCGraphNodeEvent = procedure(ASender: TObject; const AId: string) of object;

  /// <summary>떠 있는 확대 막대에서 맞힌 자리.</summary>
  TSCZoomBarHit = (
    zbhNone,
    zbhIn,
    zbhOut,
    zbhFit,
    zbhTrack,
    zbhActual
  );

  /// <summary>논리 좌표(96DPI) ↔ 화면 좌표 변환과 확대·이동 값.</summary>
  /// <remarks>주의: 원점은 <b>클라이언트 가운데</b>다 — <c>화면 = 가운데 + 이동 + 논리 × (확대 × 배율)</c>.
  ///   이동값은 장치 px 라 DPI 가 바뀌면 <see cref="Rescale"/> 로 같은 비율만큼 옮겨야 보던 자리가 남는다.
  ///   <para>그래프 보기(<see cref="TSCGraphView"/>)와 다른 확대·이동 화면(예: 앱의 캔버스)이 함께 쓴다.</para></remarks>
  TSCZoomViewport = record
    /// <summary>확대(1 = 실제 크기).</summary>
    Zoom: Single;
    /// <summary>가로 이동(장치 px).</summary>
    PanX: Single;
    /// <summary>세로 이동(장치 px).</summary>
    PanY: Single;

    /// <summary>확대 1, 이동 0.</summary>
    class function Create: TSCZoomViewport; static;
    /// <summary>화면 점을 논리 점으로.</summary>
    /// <param name="AX">화면(클라이언트) 가로 자리.</param>
    /// <param name="AY">화면(클라이언트) 세로 자리.</param>
    /// <param name="AClientW">클라이언트 폭(장치 px).</param>
    /// <param name="AClientH">클라이언트 높이(장치 px).</param>
    /// <param name="ADeviceScale">DPI 배율(<c>CurrentPPI / 96</c>).</param>
    /// <returns>논리 좌표.</returns>
    function  ToLogical(AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale: Single): TPointF;
    /// <summary>논리 점을 화면 점으로(<see cref="ToLogical"/> 의 역).</summary>
    /// <returns>클라이언트 좌표(장치 px).</returns>
    function  ToScreen(AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale: Single): TPointF;
    /// <summary>확대를 바꾸되 화면 자리(AX, AY)의 논리 점이 제자리에 남게 한다.</summary>
    /// <param name="AZoom">새 확대 — <paramref name="AMinZoom"/>~<paramref name="AMaxZoom"/> 로 자른다.</param>
    procedure ZoomAt(AZoom, AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale, AMinZoom, AMaxZoom: Single);
    /// <summary>논리 상자가 여백을 두고 화면에 들어오게 확대·이동한다.</summary>
    /// <param name="ABox">들어와야 할 논리 상자.</param>
    /// <param name="AMargin">가장자리 여백(96DPI 논리 px).</param>
    /// <param name="AMaxFitZoom">맞출 때 넘지 않을 확대 — 상자가 납작하면 끝없이 커지는 것을 막는다(그래프는 1).</param>
    procedure FitBox(const ABox: TRectF; AClientW, AClientH: Integer; ADeviceScale, AMargin, AMinZoom, AMaxZoom,
      AMaxFitZoom: Single);
    /// <summary>화면 px 만큼 옮긴다.</summary>
    procedure PanBy(ADX, ADY: Single);
    /// <summary>DPI 가 M/D 로 바뀌었다 — 이동값을 같은 비율로 옮긴다(<c>ChangeScale</c> 에서 부른다).</summary>
    procedure Rescale(M, D: Integer);
  end;

  /// <summary>설계 화면에서 넣는 점 하나 — <see cref="TSCGraphView.Nodes"/> 의 항목.</summary>
  /// <remarks>값을 바꾸면 곧바로 그래프에 들어간다. 자리는 배치가 정하므로 담지 않는다.</remarks>
  TSCGraphNodeItem = class(TCollectionItem)
  private
    FCaption: string;
    FColor: TColor;
    FDim: Boolean;
    FGroup: Integer;
    FId: string;
    procedure SetCaption(const AValue: string);
    procedure SetColor(AValue: TColor);
    procedure SetDim(AValue: Boolean);
    procedure SetGroup(AValue: Integer);
    procedure SetId(const AValue: string);
  protected
    function  GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    /// <summary>그래프에 넣을 점 자료.</summary>
    function  ToNode: TSCGraphNode;
  published
    /// <summary>점의 열쇠 — 선이 이 값으로 점을 가리킨다. 비어 있으면 그래프에 넣지 않는다.</summary>
    property Id: string read FId write SetId;
    /// <summary>점 옆에 보일 이름.</summary>
    property Caption: string read FCaption write SetCaption;
    /// <summary>색 무리. 같은 값이면 같은 색이다.</summary>
    property Group: Integer read FGroup write SetGroup default 0;
    /// <summary>흐리게 그릴지.</summary>
    property Dim: Boolean read FDim write SetDim default False;
    /// <summary>점의 색. <c>clNone</c> 이면 무리 색을 쓴다.</summary>
    property Color: TColor read FColor write SetColor default clNone;
  end;

  /// <summary>설계 화면에서 넣는 선 하나 — <see cref="TSCGraphView.Edges"/> 의 항목.</summary>
  TSCGraphEdgeItem = class(TCollectionItem)
  private
    FFromId: string;
    FToId: string;
    procedure SetFromId(const AValue: string);
    procedure SetToId(const AValue: string);
  protected
    function  GetDisplayName: string; override;
  public
    procedure Assign(ASource: TPersistent); override;
  published
    /// <summary>선이 나가는 점의 열쇠.</summary>
    property FromId: string read FFromId write SetFromId;
    /// <summary>선이 들어가는 점의 열쇠. 모르는 점·자기 자신을 가리키면 그래프에 넣지 않는다(항목은 남는다).</summary>
    property ToId: string read FToId write SetToId;
  end;

  /// <summary>점 목록 — <see cref="TSCGraphView.Nodes"/>.</summary>
  TSCGraphNodes = class(TOwnedCollection)
  private
    function  GetItem(AIndex: Integer): TSCGraphNodeItem;
  protected
    procedure Update(AItem: TCollectionItem); override;
  public
    /// <summary>항목을 하나 더한다.</summary>
    function  Add: TSCGraphNodeItem;
    /// <summary>번호로 항목을 얻는다.</summary>
    property Items[AIndex: Integer]: TSCGraphNodeItem read GetItem; default;
  end;

  /// <summary>선 목록 — <see cref="TSCGraphView.Edges"/>.</summary>
  TSCGraphEdges = class(TOwnedCollection)
  private
    function  GetItem(AIndex: Integer): TSCGraphEdgeItem;
  protected
    procedure Update(AItem: TCollectionItem); override;
  public
    /// <summary>항목을 하나 더한다.</summary>
    function  Add: TSCGraphEdgeItem;
    /// <summary>번호로 항목을 얻는다.</summary>
    property Items[AIndex: Integer]: TSCGraphEdgeItem read GetItem; default;
  end;

  /// <summary>오른쪽 가장자리에 떠 있는 확대 막대(확대·로그 눈금 슬라이더·축소·창에 맞춤·실제 크기) — 그리기와 맞히기.</summary>
  /// <remarks>주의: 컨트롤이 아니다 — 쓰는 컨트롤이 제 <c>DoPaintD2D</c> 맨 끝에서 <see cref="Paint"/> 를, 마우스 처리 맨 앞에서
  ///   <see cref="HitTest"/> 를 부른다. 그리기와 맞히기가 <b>같은 식</b>을 쓰므로 둘이 어긋나지 않는다.
  ///   <para>주의: <c>APPI</c> 는 치수를 키우는 배율이다 — 앱 줌을 쓰는 컨트롤은 <c>CurrentPPI × ZoomFactor</c> 를 넘긴다.</para></remarks>
  TSCZoomBar = class
  private
    FHover: TSCZoomBarHit;
    FMaxZoom: Single;
    FMinZoom: Single;
    FSliderDrag: Boolean;
    function  BarRect(const AClient: TRect; APPI: Integer): TRect;
    function  ThumbY(AZoom: Single; const AClient: TRect; APPI: Integer): Integer;
    function  TrackRect(const AClient: TRect; APPI: Integer): TRect;
  public
    /// <summary>만든다.</summary>
    /// <param name="AMinZoom">슬라이더 맨 아래 확대.</param>
    /// <param name="AMaxZoom">슬라이더 맨 위 확대.</param>
    constructor Create(AMinZoom, AMaxZoom: Single);

    /// <summary>그 자리가 막대의 어디인가.</summary>
    /// <param name="AX">클라이언트 가로 자리.</param>
    /// <param name="AY">클라이언트 세로 자리.</param>
    /// <param name="AClient">막대를 띄울 클라이언트 사각형.</param>
    /// <param name="APPI">치수 배율(96 = 100%).</param>
    /// <returns>맞힌 자리. 막대 밖이면 <c>zbhNone</c>.</returns>
    function  HitTest(AX, AY: Integer; const AClient: TRect; APPI: Integer): TSCZoomBarHit;
    /// <summary>막대를 그린다 — 호버한 단추의 설명은 막대 왼쪽에 직접 그린다.</summary>
    /// <param name="ACanvas">열린 D2D 프레임.</param>
    /// <param name="AFontName">글꼴 이름(보통 컨트롤의 <c>Font.Name</c>).</param>
    /// <param name="AZoom">지금 확대 — 손잡이 자리와 퍼센트 글에 쓴다.</param>
    procedure Paint(ACanvas: TSCD2DCanvas; const AFontName: string; AZoom: Single; const AClient: TRect; APPI: Integer);
    /// <summary>슬라이더의 세로 자리를 확대로(로그 눈금) — 확대를 바꾸지는 않는다. 부르는 쪽이 제 뷰포트에 넣는다.</summary>
    function  ZoomFromSlider(AY: Integer; const AClient: TRect; APPI: Integer): Single;

    /// <summary>마우스가 올라간 자리 — 그리기가 강조에 쓴다. 바뀌면 부르는 쪽이 다시 그린다.</summary>
    property Hover: TSCZoomBarHit read FHover write FHover;
    /// <summary>슬라이더 맨 위 확대.</summary>
    property MaxZoom: Single read FMaxZoom;
    /// <summary>슬라이더 맨 아래 확대.</summary>
    property MinZoom: Single read FMinZoom;
    /// <summary>슬라이더를 끄는 중인가.</summary>
    property SliderDrag: Boolean read FSliderDrag write FSliderDrag;
  end;

  /// <summary>노드-링크 그래프 보기.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCGraphView = class(TSCCustomControl, ISCAccessible, ISCViewTarget)
  private
    FDownAt: TPoint;
    FDragNode: Integer;
    FDragging: Boolean;
    FEdges: TSCGraphEdges;
    FFocusId: string;
    FHot: Integer;
    FLastAt: TPoint;
    FLayout: TSCGraphLayout;
    { 코드(AddNode 따위)가 그래프를 바꾼 횟수와, Nodes·Edges 가 마지막으로 그래프와 맞춘 판.
      주의: 둘이 다르면 Nodes·Edges 를 읽는 순간 그래프에서 다시 뜬다 — 그래서 .dfm 에 쓰는 것은 늘 지금 그래프다. }
    FModelVersion: Integer;
    FNodes: TSCGraphNodes;
    FPanning: Boolean;
    FSelected: Integer;
    FShowLabels: TSCGraphLabels;
    FShowZoomBar: Boolean;
    FSnapVersion: Integer;
    FSyncing: Boolean;
    FTimer: TTimer;
    FUpdateCount: Integer;
    FUserMoved: Boolean;
    FViewport: TSCZoomViewport;
    FZoomBar: TSCZoomBar;

    FOnNodeClick: TSCGraphNodeEvent;
    FOnNodeHover: TSCGraphNodeEvent;
    procedure CancelDrag;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    procedure WMCancelMode(var AMsg: TMessage); message WM_CANCELMODE;
    function  DeviceScale: Single;
    procedure FitView;
    procedure ApplyModel;
    function  GetEdgeCount: Integer;
    function  GetEdges: TSCGraphEdges;
    function  GetNodeCount: Integer;
    function  GetNodes: TSCGraphNodes;
    function  IsEdgesStored: Boolean;
    function  IsNodesStored: Boolean;
    procedure ModelChanged;
    procedure SetEdges(AValue: TSCGraphEdges);
    procedure SetNodes(AValue: TSCGraphNodes);
    procedure SnapshotModel;
    function  NodeAt(AX, AY: Integer): Integer;
    function  NodeColor(const ANode: TSCGraphPlaced): TColor;
    function  NodeRadius(const ANode: TSCGraphPlaced): Single;
    function  OrderedIndexes: TArray<Integer>;
    procedure PaintGraph(ACanvas: TSCD2DCanvas);
    procedure SetFocusId(const AValue: string);
    procedure SetHot(AValue: Integer);
    procedure SetShowLabels(AValue: TSCGraphLabels);
    procedure SetShowZoomBar(AValue: Boolean);
    procedure SetZoomAt(AZoom, AX, AY: Single);
    procedure StartLayout;
    function  ToLogical(AX, AY: Single): TPointF;
    function  ToScreen(AX, AY: Single): TPointF;
    procedure Tick(ASender: TObject);
    function  ZoomBarPPI: Integer;
  protected
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure DoEnter; override;
    procedure DoExit; override;
    function  DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    /// <summary>점을 눌렀다 — <see cref="OnNodeClick"/> 를 낸다.</summary>
    procedure DoNodeClick(const AId: string); virtual;
    /// <summary>호버한 점이 바뀌었다 — <see cref="OnNodeHover"/> 를 낸다.</summary>
    procedure DoNodeHover(const AId: string); virtual;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Loaded; override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure Resize; override;
    procedure ThemeChanged; override;
    function  WantKeyDlgCode: Word; override;

    { ISCAccessible }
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
    procedure UIAElementInvoke(const AId: Integer);
    procedure UIAElementSelect(const AId: Integer);
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean);
    function  UIASelected: Boolean;
    procedure UIASelectSelf;
    procedure UIAElementToggle(const AId: Integer);
    function  UIARange: TSCUIARange;
    procedure UIARangeSetValue(const AValue: Double);
    function  UIAExpanded: Boolean;
    procedure UIAExpandSelf(const AExpand: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>점·선을 한꺼번에 넣기 시작한다 — <see cref="EndUpdate"/> 까지 배치와 그리기를 미룬다.</summary>
    procedure BeginUpdate;
    /// <summary>넣기를 끝낸다 — 새 점을 이웃 곁에 놓고 배치를 돌린다.</summary>
    procedure EndUpdate;
    /// <summary>점·선을 모두 지운다. 사용자의 시점도 잊는다(다음 배치는 다시 전체 보기를 따라간다).</summary>
    procedure Clear;
    /// <summary>선만 모두 지운다 — 점과 자리는 그대로. 선을 통째로 다시 넣을 때(<see cref="BeginUpdate"/> 안에서).</summary>
    procedure ClearEdges;
    /// <summary>점을 더한다. 같은 <c>Id</c> 가 있으면 이름·무리·흐림만 바꾸고 자리는 그대로 둔다.</summary>
    /// <param name="ANode">점. <c>Id</c> 는 비울 수 없다(비면 무시).</param>
    procedure AddNode(const ANode: TSCGraphNode);
    /// <summary>선을 더한다. 모르는 점·자기 자신·같은 방향의 거듭은 무시한다.</summary>
    procedure AddEdge(const AFrom, ATo: string);
    /// <summary>점과 그 점에 닿은 선을 지운다.</summary>
    procedure RemoveNode(const AId: string);
    /// <summary>그 점에서 나가는 선만 지운다 — 한 점의 선을 다시 넣을 때(<see cref="BeginUpdate"/> 안에서).</summary>
    procedure RemoveEdgesFrom(const AId: string);
    /// <summary>모든 점이 화면에 들어오게 확대·이동한다. 이후 배치가 움직여도 계속 따라간다.</summary>
    procedure FitAll;
    /// <summary>보기 명령을 할 수 있는가(ISCViewTarget).</summary>
    function  CanView(ACommand: TSCViewCommand): Boolean;
    /// <summary>보기 명령을 수행한다(ISCViewTarget).</summary>
    procedure ExecuteView(ACommand: TSCViewCommand);
    /// <summary>그 점을 화면 가운데로 옮긴다(확대는 그대로).</summary>
    procedure CenterOn(const AId: string);
    /// <summary>그 열쇠의 점이 있는가.</summary>
    function  HasNode(const AId: string): Boolean;

    /// <summary>강조를 고정할 점 — 호버하지 않을 때 이 점과 이웃을 밝힌다. 비우면 고정 없음.</summary>
    property FocusId: string read FFocusId write SetFocusId;
    /// <summary>점 수.</summary>
    property NodeCount: Integer read GetNodeCount;
    /// <summary>선 수.</summary>
    property EdgeCount: Integer read GetEdgeCount;
  published
    property Align;
    property Anchors;
    /// <summary>선 목록 — 설계 화면에서 넣는 선. 읽으면 지금 그래프의 선이다(<see cref="AddEdge"/> 로 넣은 것도).</summary>
    /// <remarks>주의: 점보다 먼저 넣어도 된다 — 바뀔 때마다 선을 모두 다시 넣는다.</remarks>
    property Edges: TSCGraphEdges read GetEdges write SetEdges stored IsEdgesStored;
    property Enabled;
    property Font;
    property Hint;
    /// <summary>점 목록 — 설계 화면에서 넣는 점. 읽으면 지금 그래프의 점이다(<see cref="AddNode"/> 로 넣은 것도).</summary>
    /// <remarks>주의: 코드로 그래프를 바꾼 뒤 이 목록을 읽으면 항목을 새로 만든다 — 그 전에 쥐고 있던 항목은 사라진다.</remarks>
    property Nodes: TSCGraphNodes read GetNodes write SetNodes stored IsNodesStored;
    property ParentFont;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    /// <summary>점 이름을 언제 보일지 — <c>glAuto</c> 는 충분히 확대했거나 강조 중인 점만.</summary>
    property ShowLabels: TSCGraphLabels read FShowLabels write SetShowLabels default glAuto;
    /// <summary>오른쪽 가장자리에 떠 있는 확대 막대(확대·슬라이더·축소·창에 맞춤·실제 크기)를 보일지.</summary>
    /// <remarks>ERD 뷰어(<c>TSCErdViewer</c>)와 같은 모양·같은 자리다 — 두 화면을 오가도 손이 같은 곳으로 간다.</remarks>
    property ShowZoomBar: Boolean read FShowZoomBar write SetShowZoomBar default True;
    /// <summary>점을 눌렀다(끌지 않고 뗐다). 키보드 Enter 도 같다.</summary>
    property OnNodeClick: TSCGraphNodeEvent read FOnNodeClick write FOnNodeClick;
    /// <summary>마우스가 올라간 점이 바뀌었다. 점을 벗어나면 빈 열쇠로 온다.</summary>
    property OnNodeHover: TSCGraphNodeEvent read FOnNodeHover write FOnNodeHover;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Winapi.Windows,
  SCLang,   { SLangDef — 확대 막대의 설명 }
  SCTheme;
{$ENDREGION}

const
  /// <summary>확대의 한계.</summary>
  ZOOM_MIN = 0.1;
  ZOOM_MAX = 4.0;
  /// <summary>「전체 보기」의 가장자리 여백(96DPI 논리 px).</summary>
  FIT_MARGIN = 40;
  /// <summary>점 반지름 — 바닥과 연결 수에 따른 덧셈의 상한(96DPI 논리 px).</summary>
  NODE_R_MIN = 4.0;
  NODE_R_GROW = 9.0;
  /// <summary>점을 맞혔다고 치는 여유(장치 px 에 더함, 96DPI 논리 px).</summary>
  HIT_SLOP = 3;
  /// <summary>이름과 점 사이(96DPI 논리 px).</summary>
  LABEL_GAP = 2;
  /// <summary><c>glAuto</c> 에서 이름을 보이기 시작하는 확대.</summary>
  LABEL_ZOOM = 0.8;
  /// <summary><c>glAuto</c> 에서 점이 이만큼 적으면 확대와 상관없이 이름을 보인다.</summary>
  LABEL_FEW = 30;
  /// <summary>배치 한 틱(ms).</summary>
  TICK_MS = 16;
  /// <summary>한 틱에 쓸 계산량(점 쌍 수) — 점이 많으면 틱마다 걸음 수를 줄인다.</summary>
  TICK_BUDGET = 400000;
  /// <summary>설계 화면에서 한 번에 풀 틱 수.</summary>
  DESIGN_TICKS = 60;

  { 확대 막대(96DPI 논리값) — ERD 뷰어와 같은 치수. 주의: 그리기와 맞히기가 <b>같은 식</b>을 쓴다. }
  ZB_BTN = 26;
  ZB_MARGIN = 10;
  ZB_GAP = 6;
  ZB_TRACK = 100;
  ZB_THUMB_R = 7;
  /// <summary>「+」·「−」 한 번에 바뀌는 비율.</summary>
  ZB_STEP = 1.25;

  /// <summary>무리 색 — 밝은·어두운 테마 양쪽에서 읽히는 중간 채도. 0 번은 테마의 강조색을 쓴다.</summary>
  GROUP_COLORS: array[0..9] of TColor = (
    0,
    $00F48542,
    $003543EA,
    $0005BCFB,
    $0053A834,
    $00BC47AB,
    $00C1AC00,
    $004370FF,
    $0042B37C,
    $007A40EC
  );

{$REGION 'TSCZoomViewport'}

class function TSCZoomViewport.Create: TSCZoomViewport;
begin
  Result.Zoom := 1.0;
  Result.PanX := 0;
  Result.PanY := 0;
end;

procedure TSCZoomViewport.FitBox(const ABox: TRectF; AClientW, AClientH: Integer; ADeviceScale, AMargin, AMinZoom,
  AMaxZoom, AMaxFitZoom: Single);
begin
  var LMargin := AMargin * ADeviceScale;
  var LAvailW := Max(1.0, AClientW - 2 * LMargin);
  var LAvailH := Max(1.0, AClientH - 2 * LMargin);
  var LBoxW := Max(1.0, ABox.Width) * ADeviceScale;
  var LBoxH := Max(1.0, ABox.Height) * ADeviceScale;

  Zoom := EnsureRange(Min(Min(LAvailW / LBoxW, LAvailH / LBoxH), AMaxFitZoom), AMinZoom, AMaxZoom);

  var LScale := Zoom * ADeviceScale;
  PanX := -(ABox.Left + ABox.Width / 2) * LScale;
  PanY := -(ABox.Top + ABox.Height / 2) * LScale;
end;

procedure TSCZoomViewport.PanBy(ADX, ADY: Single);
begin
  PanX := PanX + ADX;
  PanY := PanY + ADY;
end;

procedure TSCZoomViewport.Rescale(M, D: Integer);
begin
  PanX := PanX * M / D;
  PanY := PanY * M / D;
end;

function TSCZoomViewport.ToLogical(AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale: Single): TPointF;
begin
  var LScale := Zoom * ADeviceScale;
  Result.X := (AX - AClientW / 2 - PanX) / LScale;
  Result.Y := (AY - AClientH / 2 - PanY) / LScale;
end;

function TSCZoomViewport.ToScreen(AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale: Single): TPointF;
begin
  var LScale := Zoom * ADeviceScale;
  Result.X := AClientW / 2 + PanX + AX * LScale;
  Result.Y := AClientH / 2 + PanY + AY * LScale;
end;

procedure TSCZoomViewport.ZoomAt(AZoom, AX, AY: Single; AClientW, AClientH: Integer; ADeviceScale, AMinZoom,
  AMaxZoom: Single);
begin
  var LBefore := ToLogical(AX, AY, AClientW, AClientH, ADeviceScale);
  Zoom := EnsureRange(AZoom, AMinZoom, AMaxZoom);

  var LScale := Zoom * ADeviceScale;
  PanX := AX - AClientW / 2 - LBefore.X * LScale;
  PanY := AY - AClientH / 2 - LBefore.Y * LScale;
end;

{$ENDREGION}

{$REGION 'TSCZoomBar'}

constructor TSCZoomBar.Create(AMinZoom, AMaxZoom: Single);
begin
  inherited Create;

  FMinZoom := AMinZoom;
  FMaxZoom := AMaxZoom;
  FHover := zbhNone;
end;

{ 오른쪽 가장자리, 세로 가운데 — ERD 뷰어와 같은 자리. }
function TSCZoomBar.BarRect(const AClient: TRect; APPI: Integer): TRect;
begin
  var LRight := AClient.Right - MulDiv(ZB_MARGIN, APPI, 96);
  var LHeight := MulDiv(ZB_BTN, APPI, 96) * 4 + MulDiv(ZB_TRACK, APPI, 96) + MulDiv(ZB_GAP, APPI, 96) * 4;
  Result.Left := LRight - MulDiv(ZB_BTN, APPI, 96);
  Result.Right := LRight;
  Result.Top := AClient.Top + (AClient.Height - LHeight) div 2;
  Result.Bottom := Result.Top + LHeight;
end;

function TSCZoomBar.HitTest(AX, AY: Integer; const AClient: TRect; APPI: Integer): TSCZoomBarHit;
begin
  Result := zbhNone;

  var LBtn := MulDiv(ZB_BTN, APPI, 96);
  var LGap := MulDiv(ZB_GAP, APPI, 96);
  var LBar := BarRect(AClient, APPI);

  if (AX < LBar.Left - MulDiv(4, APPI, 96)) or (AX > LBar.Right + MulDiv(4, APPI, 96)) then
  begin
    Exit;
  end;

  if (AY >= LBar.Top) and (AY < LBar.Top + LBtn) then
  begin
    Exit(zbhIn);
  end;

  var LTrack := TrackRect(AClient, APPI);

  if (AY >= LTrack.Top) and (AY <= LTrack.Bottom) then
  begin
    Exit(zbhTrack);
  end;

  var LOutTop := LTrack.Bottom + LGap;

  if (AY >= LOutTop) and (AY < LOutTop + LBtn) then
  begin
    Exit(zbhOut);
  end;

  var LFitTop := LOutTop + LBtn + LGap;

  if (AY >= LFitTop) and (AY < LFitTop + LBtn) then
  begin
    Exit(zbhFit);
  end;

  var LActualTop := LFitTop + LBtn + LGap;

  if (AY >= LActualTop) and (AY < LActualTop + LBtn) then
  begin
    Exit(zbhActual);
  end;
end;

procedure TSCZoomBar.Paint(ACanvas: TSCD2DCanvas; const AFontName: string; AZoom: Single; const AClient: TRect;
  APPI: Integer);

  procedure DrawButton(ACX, ACY, ARadius: Integer; const ALabel: string; AFontSize: Integer; AHit: TSCZoomBarHit);
  begin
    var LHot := FHover = AHit;
    var LBg := Theme('button.bg');
    var LFg := Theme('text');
    var LAlpha: Single := 0.7;

    if LHot then
    begin
      LBg := Theme('accent');
      LFg := clWhite;
      LAlpha := 0.95;
    end;

    ACanvas.FillCircle(ACX, ACY, ARadius, LBg, LAlpha);
    ACanvas.SetFont(AFontName, AFontSize);

    // 기호(+ · − · ⤢)는 기준선 탓에 아래로 처져 보인다 — 한 점 올린다(ERD 뷰어와 같은 보정).
    ACanvas.DrawText(ALabel, ACX - ACanvas.TextWidth(ALabel) div 2,
      ACY - ACanvas.TextHeight(ALabel) div 2 - 1, LFg);
  end;

begin
  var LBtn := MulDiv(ZB_BTN, APPI, 96);
  var LGap := MulDiv(ZB_GAP, APPI, 96);
  var LBar := BarRect(AClient, APPI);
  var LTrack := TrackRect(AClient, APPI);
  var LRadius := LBtn div 2;
  var LCX := (LBar.Left + LBar.Right) div 2;
  var LPad := MulDiv(4, APPI, 96);

  // 반투명 알약 — 뒤의 그림이 비쳐 「떠 있다」로 읽힌다.
  ACanvas.FillRoundRect(Rect(LBar.Left - LPad, LBar.Top - LPad, LBar.Right + LPad, LBar.Bottom + LPad),
    LRadius + LPad, Theme('bg'), 0.5);

  DrawButton(LCX, LBar.Top + LRadius, LRadius, '+', 14, zbhIn);

  ACanvas.DrawLine(LCX, LTrack.Top + MulDiv(6, APPI, 96), LCX, LTrack.Bottom - MulDiv(6, APPI, 96), Theme('border'),
    0.3, MulDiv(2, APPI, 96));
  ACanvas.FillCircle(LCX, ThumbY(AZoom, AClient, APPI), MulDiv(ZB_THUMB_R, APPI, 96), Theme('accent'), 0.8);

  var LOutY := LTrack.Bottom + LGap + LRadius;
  var LFitY := LOutY + LBtn + LGap;
  var LActualY := LFitY + LBtn + LGap;

  DrawButton(LCX, LOutY, LRadius, '-', 14, zbhOut);
  DrawButton(LCX, LFitY, LRadius, '⤢', 13, zbhFit);
  DrawButton(LCX, LActualY, LRadius, '1:1', 7, zbhActual);

  ACanvas.SetFont(AFontName, 7);
  var LPercent := IntToStr(Round(AZoom * 100)) + '%';
  ACanvas.DrawText(LPercent, LCX - ACanvas.TextWidth(LPercent) div 2, LActualY + LRadius + MulDiv(4, APPI, 96),
    Theme('text.secondary'), 0.5);

  if FHover in [zbhIn, zbhOut, zbhFit, zbhActual] then
  begin
    var LTip: string;
    var LTipCY: Integer;

    case FHover of
      zbhIn:
      begin
        LTip := SLangDef('graph.zoom_in', '확대');
        LTipCY := LBar.Top + LRadius;
      end;
      zbhOut:
      begin
        LTip := SLangDef('graph.zoom_out', '축소');
        LTipCY := LOutY;
      end;
      zbhFit:
      begin
        LTip := SLangDef('graph.fit', '창에 맞춤');
        LTipCY := LFitY;
      end;
    else
      LTip := SLangDef('graph.zoom_actual', '실제 크기');
      LTipCY := LActualY;
    end;

    // 주의: 설명은 막대 <b>왼쪽</b>에 직접 그린다 — 막대는 한 컨트롤 안의 그림이라 단추마다 힌트를 걸 수 없다.
    ACanvas.SetFont(AFontName, 8);
    var LTipPad := MulDiv(6, APPI, 96);
    var LTipW := ACanvas.TextWidth(LTip);
    var LTipH := ACanvas.TextHeight(LTip);
    var LTipX := LBar.Left - LTipW - LTipPad * 2 - MulDiv(8, APPI, 96);
    var LTipY := LTipCY - (LTipH + LTipPad * 2) div 2;
    var LTipRect := Rect(LTipX, LTipY, LTipX + LTipW + LTipPad * 2, LTipY + LTipH + LTipPad * 2);

    ACanvas.FillRoundRect(LTipRect, MulDiv(4, APPI, 96), Theme('button.bg'), 0.9);
    ACanvas.DrawRoundRectOutline(LTipRect, MulDiv(4, APPI, 96), Theme('border'), 0.5, 1.0);
    ACanvas.DrawText(LTip, LTipX + LTipPad, LTipY + LTipPad, Theme('text'));
  end;
end;

function TSCZoomBar.ThumbY(AZoom: Single; const AClient: TRect; APPI: Integer): Integer;
begin
  var LTrack := TrackRect(AClient, APPI);
  var LRatio := (Ln(EnsureRange(AZoom, FMinZoom, FMaxZoom)) - Ln(FMinZoom)) / (Ln(FMaxZoom) - Ln(FMinZoom));
  Result := LTrack.Bottom - Round(LRatio * (LTrack.Bottom - LTrack.Top));
end;

function TSCZoomBar.TrackRect(const AClient: TRect; APPI: Integer): TRect;
begin
  var LBar := BarRect(AClient, APPI);
  var LTop := LBar.Top + MulDiv(ZB_BTN, APPI, 96) + MulDiv(ZB_GAP, APPI, 96);
  Result := Rect(LBar.Left, LTop, LBar.Right, LTop + MulDiv(ZB_TRACK, APPI, 96));
end;

{ 슬라이더는 <b>로그 눈금</b>이다 — 0.1~4 배를 고르게 펴야 1 배 둘레를 손으로 고를 수 있다. }
function TSCZoomBar.ZoomFromSlider(AY: Integer; const AClient: TRect; APPI: Integer): Single;
begin
  var LTrack := TrackRect(AClient, APPI);
  var LRatio := 1.0 - EnsureRange((AY - LTrack.Top) / Max(LTrack.Bottom - LTrack.Top, 1), 0.0, 1.0);
  Result := Exp(Ln(FMinZoom) + LRatio * (Ln(FMaxZoom) - Ln(FMinZoom)));
end;

{$ENDREGION}

{$REGION 'TSCGraphView'}

{ TSCGraphNodeItem }

constructor TSCGraphNodeItem.Create(ACollection: TCollection);
begin
  inherited;

  FColor := clNone;
end;

procedure TSCGraphNodeItem.Assign(ASource: TPersistent);
begin
  if ASource is TSCGraphNodeItem then
  begin
    var LSource := TSCGraphNodeItem(ASource);
    FId := LSource.FId;
    FCaption := LSource.FCaption;
    FGroup := LSource.FGroup;
    FDim := LSource.FDim;
    FColor := LSource.FColor;
    Changed(False);

    Exit;
  end;

  inherited;
end;

function TSCGraphNodeItem.GetDisplayName: string;
begin
  Result := FCaption;
  if Result = '' then
  begin
    Result := FId;
  end;

  if Result = '' then
  begin
    Result := inherited GetDisplayName;
  end;
end;

procedure TSCGraphNodeItem.SetCaption(const AValue: string);
begin
  if FCaption <> AValue then
  begin
    FCaption := AValue;
    Changed(False);
  end;
end;

procedure TSCGraphNodeItem.SetColor(AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Changed(False);
  end;
end;

procedure TSCGraphNodeItem.SetDim(AValue: Boolean);
begin
  if FDim <> AValue then
  begin
    FDim := AValue;
    Changed(False);
  end;
end;

procedure TSCGraphNodeItem.SetGroup(AValue: Integer);
begin
  if FGroup <> AValue then
  begin
    FGroup := AValue;
    Changed(False);
  end;
end;

procedure TSCGraphNodeItem.SetId(const AValue: string);
begin
  if FId <> AValue then
  begin
    FId := AValue;
    Changed(False);
  end;
end;

function TSCGraphNodeItem.ToNode: TSCGraphNode;
begin
  Result := Default(TSCGraphNode);
  Result.Id := FId;
  Result.Caption := FCaption;
  Result.Group := FGroup;
  Result.Dim := FDim;
  Result.UseColor := FColor <> clNone;
  Result.Color := FColor;
end;

{ TSCGraphEdgeItem }

procedure TSCGraphEdgeItem.Assign(ASource: TPersistent);
begin
  if ASource is TSCGraphEdgeItem then
  begin
    FFromId := TSCGraphEdgeItem(ASource).FFromId;
    FToId := TSCGraphEdgeItem(ASource).FToId;
    Changed(False);

    Exit;
  end;

  inherited;
end;

function TSCGraphEdgeItem.GetDisplayName: string;
begin
  if (FFromId = '') and (FToId = '') then
  begin
    Exit(inherited GetDisplayName);
  end;

  Result := FFromId + ' -> ' + FToId;
end;

procedure TSCGraphEdgeItem.SetFromId(const AValue: string);
begin
  if FFromId <> AValue then
  begin
    FFromId := AValue;
    Changed(False);
  end;
end;

procedure TSCGraphEdgeItem.SetToId(const AValue: string);
begin
  if FToId <> AValue then
  begin
    FToId := AValue;
    Changed(False);
  end;
end;

{ TSCGraphNodes }

function TSCGraphNodes.Add: TSCGraphNodeItem;
begin
  Result := TSCGraphNodeItem(inherited Add);
end;

function TSCGraphNodes.GetItem(AIndex: Integer): TSCGraphNodeItem;
begin
  Result := TSCGraphNodeItem(inherited Items[AIndex]);
end;

procedure TSCGraphNodes.Update(AItem: TCollectionItem);
begin
  inherited;

  if GetOwner is TSCGraphView then
  begin
    TSCGraphView(GetOwner).ModelChanged;
  end;
end;

{ TSCGraphEdges }

function TSCGraphEdges.Add: TSCGraphEdgeItem;
begin
  Result := TSCGraphEdgeItem(inherited Add);
end;

function TSCGraphEdges.GetItem(AIndex: Integer): TSCGraphEdgeItem;
begin
  Result := TSCGraphEdgeItem(inherited Items[AIndex]);
end;

procedure TSCGraphEdges.Update(AItem: TCollectionItem);
begin
  inherited;

  if GetOwner is TSCGraphView then
  begin
    TSCGraphView(GetOwner).ModelChanged;
  end;
end;

{ TSCGraphView }

constructor TSCGraphView.Create(AOwner: TComponent);
begin
  inherited;

  ControlStyle := ControlStyle + [csCaptureMouse, csOpaque];
  TabStop := True;
  Width := 320;
  Height := 240;

  FLayout := TSCGraphLayout.Create;
  FNodes := TSCGraphNodes.Create(Self, TSCGraphNodeItem);
  FEdges := TSCGraphEdges.Create(Self, TSCGraphEdgeItem);
  FViewport := TSCZoomViewport.Create;
  FZoomBar := TSCZoomBar.Create(ZOOM_MIN, ZOOM_MAX);
  FHot := -1;
  FSelected := -1;
  FDragNode := -1;
  FShowLabels := glAuto;
  FShowZoomBar := True;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := TICK_MS;
  FTimer.OnTimer := Tick;
end;

destructor TSCGraphView.Destroy;
begin
  // 주의: 타이머부터 — 해제 중에 틱이 와서 이미 내린 배치를 읽지 않게.
  FTimer.Enabled := False;
  // 끄는 중에 해제되면 조상의 포커스 이탈 처리가 CancelDrag 를 부른다 — 그때 배치는 이미 없다.
  FDragNode := -1;
  FreeAndNil(FZoomBar);
  // 목록이 그래프보다 먼저 — 목록이 내려가며 알리는 변경이 이미 내린 그래프를 만지지 않게.
  FreeAndNil(FEdges);
  FreeAndNil(FNodes);
  FreeAndNil(FLayout);

  inherited;
end;

procedure TSCGraphView.AddEdge(const AFrom, ATo: string);
begin
  FLayout.AddEdge(AFrom, ATo);
  Inc(FModelVersion);

  if FUpdateCount = 0 then
  begin
    StartLayout;
  end;
end;

procedure TSCGraphView.AddNode(const ANode: TSCGraphNode);
begin
  if ANode.Id = '' then
  begin
    Exit;
  end;

  FLayout.AddNode(ANode);
  Inc(FModelVersion);

  if FUpdateCount = 0 then
  begin
    FLayout.PlaceFresh;
    StartLayout;
  end;
end;

{ Nodes·Edges 를 그래프에 넣는다 — 목록에 없는 점은 빼고, 있는 점은 자리를 지킨 채 값만 바꾸고, 선은 모두 다시 넣는다. }
procedure TSCGraphView.ApplyModel;
begin
  if not Assigned(FLayout) or not Assigned(FNodes) or not Assigned(FEdges) then
  begin
    Exit;
  end;

  CancelDrag;
  FSyncing := True;
  try
    BeginUpdate;
    try
      var LKeep := TDictionary<string, Boolean>.Create;
      try
        for var I := 0 to FNodes.Count - 1 do
        begin
          if FNodes[I].Id <> '' then
          begin
            LKeep.AddOrSetValue(FNodes[I].Id, True);
          end;
        end;

        for var I := FLayout.Count - 1 downto 0 do
        begin
          var LId := FLayout.Node(I).Node.Id;
          if not LKeep.ContainsKey(LId) then
          begin
            FLayout.RemoveNode(LId);
          end;
        end;
      finally
        LKeep.Free;
      end;

      for var I := 0 to FNodes.Count - 1 do
      begin
        if FNodes[I].Id <> '' then
        begin
          FLayout.AddNode(FNodes[I].ToNode);
        end;
      end;

      FLayout.ClearEdges;
      for var I := 0 to FEdges.Count - 1 do
      begin
        FLayout.AddEdge(FEdges[I].FromId, FEdges[I].ToId);
      end;
    finally
      FHot := -1;
      FSelected := -1;
      EndUpdate;
    end;
  finally
    FSyncing := False;
    FSnapVersion := FModelVersion;
  end;
end;

procedure TSCGraphView.BeginUpdate;
begin
  Inc(FUpdateCount);
  FLayout.BeginBatch;
end;

{ 끌기·화면 이동을 접는다 — 마우스를 뗀 소식이 오지 않는 길(모달·Alt+Tab·점이 지워짐)에서 부른다.
  주의: <b>고정을 먼저 푼다</b> — 번호를 버린 뒤에는 어느 점을 고정해 두었는지 알 길이 없어, 그 점이 영영
  움직이지 않는다. }
procedure TSCGraphView.CancelDrag;
begin
  if (FDragNode >= 0) and Assigned(FLayout) and (FDragNode < FLayout.Count) then
  begin
    FLayout.SetPinned(FDragNode, False);
  end;

  FDragNode := -1;
  FPanning := False;
  FDragging := False;

  // 소멸자가 막대를 먼저 내린다 — 그 뒤 포커스가 빠지며(DoExit) 여기로 올 수 있다.
  if Assigned(FZoomBar) then
  begin
    FZoomBar.SliderDrag := False;
  end;
end;

procedure TSCGraphView.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;

  // 이동값은 장치 px 다 — 배율이 바뀌면 같은 비율로 옮겨야 보던 자리가 그대로 남는다.
  FViewport.Rescale(M, D);
end;

procedure TSCGraphView.CenterOn(const AId: string);
begin
  var LIndex := FLayout.IndexOf(AId);
  if LIndex < 0 then
  begin
    Exit;
  end;

  var LNode := FLayout.Node(LIndex);
  var LScale := FViewport.Zoom * DeviceScale;
  FViewport.PanX := -LNode.X * LScale;
  FViewport.PanY := -LNode.Y * LScale;
  FUserMoved := True;
  Invalidate;
end;

procedure TSCGraphView.Clear;
begin
  CancelDrag;
  FLayout.Clear;
  Inc(FModelVersion);
  FHot := -1;
  FSelected := -1;
  FDragNode := -1;
  FUserMoved := False;
  FTimer.Enabled := False;
  Invalidate;
end;

procedure TSCGraphView.ClearEdges;
begin
  FLayout.ClearEdges;
  Inc(FModelVersion);

  if FUpdateCount = 0 then
  begin
    StartLayout;
  end;
end;

procedure TSCGraphView.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;

  if Assigned(FZoomBar) and (FZoomBar.Hover <> zbhNone) then
  begin
    FZoomBar.Hover := zbhNone;
    Invalidate;
  end;

  SetHot(-1);
end;

function TSCGraphView.DeviceScale: Single;
begin
  Result := CurrentPPI / 96;
end;

procedure TSCGraphView.DoEnter;
begin
  inherited;

  Invalidate;
end;

procedure TSCGraphView.DoExit;
begin
  inherited;

  CancelDrag;
  Invalidate;
end;

function TSCGraphView.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  Result := True;

  var LAt := ScreenToClient(AMousePos);
  SetZoomAt(FViewport.Zoom * Power(1.15, AWheelDelta / WHEEL_DELTA), LAt.X, LAt.Y);
end;

procedure TSCGraphView.DoNodeClick(const AId: string);
begin
  if Assigned(FOnNodeClick) then
  begin
    FOnNodeClick(Self, AId);
  end;
end;

procedure TSCGraphView.DoNodeHover(const AId: string);
begin
  if Assigned(FOnNodeHover) then
  begin
    FOnNodeHover(Self, AId);
  end;
end;

procedure TSCGraphView.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  ACanvas.Clear(Theme('bg'));
  PaintGraph(ACanvas);

  // 주의: 막대는 <b>맨 나중</b>에 — 점과 이름 위에 떠 있어야 한다.
  if FShowZoomBar then
  begin
    FZoomBar.Paint(ACanvas, Font.Name, FViewport.Zoom, ClientRect, ZoomBarPPI);
  end;
end;

procedure TSCGraphView.PaintGraph(ACanvas: TSCD2DCanvas);
begin

  var LCount := FLayout.Count;
  if LCount = 0 then
  begin
    Exit;
  end;

  // 강조할 점: 호버가 이기고, 없으면 고정 점, 없으면 키보드로 고른 점.
  var LActive := FHot;
  if LActive < 0 then
  begin
    LActive := FLayout.IndexOf(FFocusId);
  end;

  if (LActive < 0) and Focused then
  begin
    LActive := FSelected;
  end;

  var LLit: TArray<Boolean>;
  SetLength(LLit, LCount);
  if LActive >= 0 then
  begin
    LLit[LActive] := True;
    for var I := 0 to FLayout.EdgeCount - 1 do
    begin
      var LEdge := FLayout.Edge(I);
      if LEdge.A = LActive then
      begin
        LLit[LEdge.B] := True;
      end
      else
      if LEdge.B = LActive then
      begin
        LLit[LEdge.A] := True;
      end;
    end;
  end;

  var LPoints: TArray<TPointF>;
  SetLength(LPoints, LCount);
  for var I := 0 to LCount - 1 do
  begin
    var LNode := FLayout.Node(I);
    LPoints[I] := ToScreen(LNode.X, LNode.Y);
  end;

  var LLine := Theme('border');
  var LAccent := Theme('accent');
  var LText := Theme('text');
  var LDimText := Theme('text.secondary');
  var LWidth := Max(1.0, DeviceScale);

  for var I := 0 to FLayout.EdgeCount - 1 do
  begin
    var LEdge := FLayout.Edge(I);
    var LA := LPoints[LEdge.A];
    var LB := LPoints[LEdge.B];

    if (LActive >= 0) and ((LEdge.A = LActive) or (LEdge.B = LActive)) then
    begin
      ACanvas.DrawLine(Round(LA.X), Round(LA.Y), Round(LB.X), Round(LB.Y), LAccent, 0.9, LWidth * 1.5);
    end
    else
    begin
      var LAlpha: Single := 0.8;
      if LActive >= 0 then
      begin
        LAlpha := 0.25;
      end;

      ACanvas.DrawLine(Round(LA.X), Round(LA.Y), Round(LB.X), Round(LB.Y), LLine, LAlpha, LWidth);
    end;
  end;

  var LZoomScale := FViewport.Zoom * DeviceScale;

  for var I := 0 to LCount - 1 do
  begin
    var LNode := FLayout.Node(I);
    var LRadius := Max(2.0, NodeRadius(LNode) * LZoomScale);
    var LAlpha: Single := 1.0;

    if LNode.Node.Dim then
    begin
      LAlpha := 0.45;
    end;

    if (LActive >= 0) and not LLit[I] then
    begin
      LAlpha := LAlpha * 0.35;
    end;

    var LColor := NodeColor(LNode);
    if LNode.Node.Dim then
    begin
      LColor := LDimText;
    end;

    ACanvas.FillCircle(Round(LPoints[I].X), Round(LPoints[I].Y), Round(LRadius), LColor, LAlpha);

    if (I = LActive) or ((I = FSelected) and Focused) then
    begin
      var LRing := Round(LRadius + 3 * DeviceScale);
      ACanvas.DrawEllipse(Rect(Round(LPoints[I].X) - LRing, Round(LPoints[I].Y) - LRing,
        Round(LPoints[I].X) + LRing, Round(LPoints[I].Y) + LRing), LAccent, 1.0, 2 * DeviceScale);
    end;
  end;

  if FShowLabels = glNever then
  begin
    Exit;
  end;

  ACanvas.SetFont(Font.Name, Font.Size);

  // 주의: 이름은 <b>점을 다 그린 뒤에</b> 쓴다 — 점 위에 글자가 와야 읽힌다.
  var LAll := (FShowLabels = glAlways) or (FViewport.Zoom >= LABEL_ZOOM) or (LCount <= LABEL_FEW);

  for var I := 0 to LCount - 1 do
  begin
    if not LAll and not LLit[I] then
    begin
      Continue;
    end;

    var LNode := FLayout.Node(I);
    var LCaption := LNode.Node.Caption;
    if LCaption = '' then
    begin
      Continue;
    end;

    var LRadius := Max(2.0, NodeRadius(LNode) * LZoomScale);
    var LTextW := ACanvas.TextWidth(LCaption);
    var LX := Round(LPoints[I].X) - LTextW div 2;
    var LY := Round(LPoints[I].Y + LRadius + LABEL_GAP * DeviceScale);

    if (LX > ClientWidth) or (LX + LTextW < 0) or (LY > ClientHeight) or (LY < -Round(30 * DeviceScale)) then
    begin
      Continue;
    end;

    var LColor := LText;
    var LAlpha: Single := 1.0;
    if LNode.Node.Dim then
    begin
      LColor := LDimText;
    end;

    if (LActive >= 0) and not LLit[I] then
    begin
      LAlpha := 0.35;
    end;

    ACanvas.DrawText(LCaption, LX, LY, LColor, LAlpha);
  end;
end;

procedure TSCGraphView.EndUpdate;
begin
  if FUpdateCount = 0 then
  begin
    Exit;
  end;

  Dec(FUpdateCount);
  FLayout.EndBatch;

  if FUpdateCount > 0 then
  begin
    Exit;
  end;

  FLayout.PlaceFresh;

  if FHot >= FLayout.Count then
  begin
    FHot := -1;
  end;

  if FSelected >= FLayout.Count then
  begin
    FSelected := -1;
  end;

  StartLayout;
  Invalidate;
end;

procedure TSCGraphView.FitAll;
begin
  FUserMoved := False;
  FitView;
  Invalidate;
end;

procedure TSCGraphView.FitView;
begin
  if FLayout.Count = 0 then
  begin
    FViewport := TSCZoomViewport.Create;

    Exit;
  end;

  { 주의: 핸들이 없으면 맞추지 않는다 — ClientWidth 가 핸들을 강제로 만들어, 부모가 아직 없으면
    「has no parent window」 로 터진다(코드로 만든 그래프에 부모를 붙이기 전에 점을 넣은 경우).
    자리를 받으면 Resize 와 배치 타이머가 다시 맞춘다. }
  if not HandleAllocated then
  begin
    Exit;
  end;

  // 주의: 점 하나·둘처럼 상자가 납작하면 끝없이 커진다 — 1 배를 넘겨 확대하지 않는다.
  FViewport.FitBox(FLayout.Bounds, ClientWidth, ClientHeight, DeviceScale, FIT_MARGIN, ZOOM_MIN, ZOOM_MAX, 1.0);
end;

function TSCGraphView.GetEdgeCount: Integer;
begin
  Result := FLayout.EdgeCount;
end;

function TSCGraphView.GetEdges: TSCGraphEdges;
begin
  if FSnapVersion <> FModelVersion then
  begin
    SnapshotModel;
  end;

  Result := FEdges;
end;

function TSCGraphView.GetNodeCount: Integer;
begin
  Result := FLayout.Count;
end;

function TSCGraphView.GetNodes: TSCGraphNodes;
begin
  if FSnapVersion <> FModelVersion then
  begin
    SnapshotModel;
  end;

  Result := FNodes;
end;

function TSCGraphView.IsEdgesStored: Boolean;
begin
  Result := GetEdges.Count > 0;
end;

function TSCGraphView.IsNodesStored: Boolean;
begin
  Result := GetNodes.Count > 0;
end;

procedure TSCGraphView.Loaded;
begin
  inherited;

  if (FNodes.Count > 0) or (FEdges.Count > 0) then
  begin
    ApplyModel;
  end;
end;

{ 목록 항목이 바뀌었다 — 그래프에 들인다. 읽는 중이면 Loaded 에서 한 번에. }
procedure TSCGraphView.ModelChanged;
begin
  if FSyncing or (csLoading in ComponentState) or (csDestroying in ComponentState) then
  begin
    Exit;
  end;

  ApplyModel;
end;

procedure TSCGraphView.SetEdges(AValue: TSCGraphEdges);
begin
  FEdges.Assign(AValue);
end;

procedure TSCGraphView.SetNodes(AValue: TSCGraphNodes);
begin
  FNodes.Assign(AValue);
end;

{ 지금 그래프를 Nodes·Edges 로 뜬다 — 코드가 그래프를 바꾼 뒤 처음 읽을 때. }
procedure TSCGraphView.SnapshotModel;
begin
  FSyncing := True;
  FNodes.BeginUpdate;
  FEdges.BeginUpdate;
  try
    FNodes.Clear;
    FEdges.Clear;

    for var I := 0 to FLayout.Count - 1 do
    begin
      var LNode := FLayout.Node(I).Node;
      var LItem := FNodes.Add;
      LItem.FId := LNode.Id;
      LItem.FCaption := LNode.Caption;
      LItem.FGroup := LNode.Group;
      LItem.FDim := LNode.Dim;
      if LNode.UseColor then
      begin
        LItem.FColor := LNode.Color;
      end;
    end;

    for var I := 0 to FLayout.EdgeCount - 1 do
    begin
      var LEdge := FLayout.Edge(I);
      var LItem := FEdges.Add;
      LItem.FFromId := FLayout.Node(LEdge.A).Node.Id;
      LItem.FToId := FLayout.Node(LEdge.B).Node.Id;
    end;
  finally
    FEdges.EndUpdate;
    FNodes.EndUpdate;
    FSyncing := False;
    FSnapVersion := FModelVersion;
  end;
end;

function TSCGraphView.HasNode(const AId: string): Boolean;
begin
  Result := FLayout.IndexOf(AId) >= 0;
end;

procedure TSCGraphView.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;

  var LOrder := OrderedIndexes;
  if Length(LOrder) = 0 then
  begin
    Exit;
  end;

  var LAt := -1;
  for var I := 0 to High(LOrder) do
  begin
    if LOrder[I] = FSelected then
    begin
      LAt := I;
    end;
  end;

  case Key of
    VK_RIGHT,
    VK_DOWN:
    begin
      LAt := (LAt + 1) mod Length(LOrder);
    end;
    VK_LEFT,
    VK_UP:
    begin
      if LAt <= 0 then
      begin
        LAt := High(LOrder);
      end
      else
      begin
        Dec(LAt);
      end;
    end;
    VK_HOME:
    begin
      LAt := 0;
    end;
    VK_END:
    begin
      LAt := High(LOrder);
    end;
    VK_RETURN:
    begin
      if FSelected >= 0 then
      begin
        DoNodeClick(FLayout.Node(FSelected).Node.Id);
      end;

      Key := 0;

      Exit;
    end;
  else
    Exit;
  end;

  Key := 0;
  FSelected := LOrder[LAt];

  // 고른 점이 화면 밖이면 데려온다 — 키보드로는 그 점을 볼 길이 이것뿐이다.
  var LNode := FLayout.Node(FSelected);
  var LPoint := ToScreen(LNode.X, LNode.Y);
  if (LPoint.X < 0) or (LPoint.Y < 0) or (LPoint.X > ClientWidth) or (LPoint.Y > ClientHeight) then
  begin
    CenterOn(LNode.Node.Id);
  end;

  NotifyUIAStructureChanged;
  Invalidate;
end;

procedure TSCGraphView.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if CanFocus and not Focused then
  begin
    SetFocus;
  end;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  // 주의: 막대가 점보다 먼저 — 막대 밑에 점이 있어도 막대를 눌렀다.
  if FShowZoomBar then
  begin
    case FZoomBar.HitTest(AX, AY, ClientRect, ZoomBarPPI) of
      zbhIn:
      begin
        SetZoomAt(FViewport.Zoom * ZB_STEP, ClientWidth / 2, ClientHeight / 2);

        Exit;
      end;
      zbhOut:
      begin
        SetZoomAt(FViewport.Zoom / ZB_STEP, ClientWidth / 2, ClientHeight / 2);

        Exit;
      end;
      zbhFit:
      begin
        FitAll;

        Exit;
      end;
      zbhActual:
      begin
        SetZoomAt(1.0, ClientWidth / 2, ClientHeight / 2);

        Exit;
      end;
      zbhTrack:
      begin
        FZoomBar.SliderDrag := True;
        SetZoomAt(FZoomBar.ZoomFromSlider(AY, ClientRect, ZoomBarPPI), ClientWidth / 2, ClientHeight / 2);

        Exit;
      end;
    end;
  end;

  FDownAt := Point(AX, AY);
  FLastAt := FDownAt;
  FDragging := False;
  FDragNode := NodeAt(AX, AY);
  FPanning := FDragNode < 0;

  if FDragNode >= 0 then
  begin
    FLayout.SetPinned(FDragNode, True);
  end;
end;

procedure TSCGraphView.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if FZoomBar.SliderDrag then
  begin
    SetZoomAt(FZoomBar.ZoomFromSlider(AY, ClientRect, ZoomBarPPI), ClientWidth / 2, ClientHeight / 2);

    Exit;
  end;

  if FShowZoomBar and (FDragNode < 0) and not FPanning then
  begin
    var LBarHit := FZoomBar.HitTest(AX, AY, ClientRect, ZoomBarPPI);
    if LBarHit <> FZoomBar.Hover then
    begin
      FZoomBar.Hover := LBarHit;
      Invalidate;
    end;

    // 막대 위에서는 점을 짚지 않는다 — 막대 밑의 점이 밝아지면 무엇을 누를지 헷갈린다.
    if LBarHit <> zbhNone then
    begin
      SetHot(-1);

      Exit;
    end;
  end;

  if (FDragNode >= 0) or FPanning then
  begin
    // 주의: 눌렀다 뗀 손떨림을 끌기로 보지 않는다 — 시스템 끌기 임계값을 넘어야 끌기다.
    if not FDragging and ((Abs(AX - FDownAt.X) > GetSystemMetrics(SM_CXDRAG)) or
      (Abs(AY - FDownAt.Y) > GetSystemMetrics(SM_CYDRAG))) then
    begin
      FDragging := True;
    end;

    if not FDragging then
    begin
      Exit;
    end;

    if FDragNode >= 0 then
    begin
      var LAt := ToLogical(AX, AY);
      FLayout.MoveTo(FDragNode, LAt.X, LAt.Y);
      FLayout.Heat(SC_GRAPH_IDEAL * 0.3);
      FUserMoved := True;
      StartLayout;
    end
    else
    begin
      FViewport.PanBy(AX - FLastAt.X, AY - FLastAt.Y);
      FUserMoved := True;
    end;

    FLastAt := Point(AX, AY);
    Invalidate;

    Exit;
  end;

  SetHot(NodeAt(AX, AY));
end;

procedure TSCGraphView.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  if FZoomBar.SliderDrag then
  begin
    FZoomBar.SliderDrag := False;

    Exit;
  end;

  var LNode := FDragNode;
  var LDragged := FDragging;
  FDragNode := -1;
  FPanning := False;
  FDragging := False;

  if LNode < 0 then
  begin
    Exit;
  end;

  FLayout.SetPinned(LNode, False);

  if not LDragged then
  begin
    FSelected := LNode;
    Invalidate;
    DoNodeClick(FLayout.Node(LNode).Node.Id);
  end;
end;

function TSCGraphView.NodeAt(AX, AY: Integer): Integer;
begin
  Result := -1;

  var LBest := MaxSingle;
  var LZoomScale := FViewport.Zoom * DeviceScale;

  // 주의: 뒤에 그린 점이 위에 있다 — 겹치면 뒤에서부터 맞힌다.
  for var I := FLayout.Count - 1 downto 0 do
  begin
    var LNode := FLayout.Node(I);
    var LPoint := ToScreen(LNode.X, LNode.Y);
    var LReach := Max(2.0, NodeRadius(LNode) * LZoomScale) + HIT_SLOP * DeviceScale;
    var LDist := Sqrt(Sqr(LPoint.X - AX) + Sqr(LPoint.Y - AY));

    if (LDist <= LReach) and (LDist < LBest) then
    begin
      LBest := LDist;
      Result := I;
    end;
  end;
end;

function TSCGraphView.NodeColor(const ANode: TSCGraphPlaced): TColor;
begin
  if ANode.Node.UseColor then
  begin
    Exit(ANode.Node.Color);
  end;

  var LSlot := ANode.Node.Group mod Length(GROUP_COLORS);
  if LSlot < 0 then
  begin
    LSlot := LSlot + Length(GROUP_COLORS);
  end;

  if LSlot = 0 then
  begin
    Result := Theme('accent');
  end
  else
  begin
    Result := GROUP_COLORS[LSlot];
  end;
end;

function TSCGraphView.NodeRadius(const ANode: TSCGraphPlaced): Single;
begin
  // 주의: 연결이 많을수록 크게 — 다만 제곱근으로 눌러 허브 하나가 화면을 덮지 않게.
  Result := NODE_R_MIN + Min(NODE_R_GROW, 2 * Sqrt(ANode.Degree));
end;

{ 키보드로 돌 차례 — 이름순. 자리 순서로 돌면 배치가 움직일 때마다 차례가 바뀐다. }
function TSCGraphView.OrderedIndexes: TArray<Integer>;
begin
  SetLength(Result, FLayout.Count);
  for var I := 0 to High(Result) do
  begin
    Result[I] := I;
  end;

  var LLayout := FLayout;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const A, B: Integer): Integer
    begin
      Result := CompareText(LLayout.Node(A).Node.Caption, LLayout.Node(B).Node.Caption);
    end));
end;

procedure TSCGraphView.RemoveEdgesFrom(const AId: string);
begin
  FLayout.RemoveEdgesFrom(AId);
  Inc(FModelVersion);

  if FUpdateCount = 0 then
  begin
    StartLayout;
  end;
end;

procedure TSCGraphView.RemoveNode(const AId: string);
begin
  CancelDrag;
  FLayout.RemoveNode(AId);
  Inc(FModelVersion);

  // 번호가 당겨졌다 — 쥐고 있던 번호는 이제 다른 점이다.
  FHot := -1;
  FSelected := -1;

  if FUpdateCount = 0 then
  begin
    StartLayout;
  end;
end;

procedure TSCGraphView.Resize;
begin
  inherited;

  if not FUserMoved then
  begin
    FitView;
  end;
end;

procedure TSCGraphView.SetFocusId(const AValue: string);
begin
  if FFocusId = AValue then
  begin
    Exit;
  end;

  FFocusId := AValue;
  Invalidate;
end;

procedure TSCGraphView.SetHot(AValue: Integer);
begin
  if FHot = AValue then
  begin
    Exit;
  end;

  FHot := AValue;
  Invalidate;

  if AValue >= 0 then
  begin
    DoNodeHover(FLayout.Node(AValue).Node.Id);
  end
  else
  begin
    DoNodeHover('');
  end;
end;

procedure TSCGraphView.SetShowLabels(AValue: TSCGraphLabels);
begin
  if FShowLabels = AValue then
  begin
    Exit;
  end;

  FShowLabels := AValue;
  Invalidate;
end;

procedure TSCGraphView.SetShowZoomBar(AValue: Boolean);
begin
  if FShowZoomBar = AValue then
  begin
    Exit;
  end;

  FShowZoomBar := AValue;
  FZoomBar.Hover := zbhNone;
  Invalidate;
end;

{ 확대를 바꾸되 그 화면 자리(AX, AY)의 논리 점이 제자리에 남게 한다. }
procedure TSCGraphView.SetZoomAt(AZoom, AX, AY: Single);
begin
  FViewport.ZoomAt(AZoom, AX, AY, ClientWidth, ClientHeight, DeviceScale, ZOOM_MIN, ZOOM_MAX);
  FUserMoved := True;
  Invalidate;
end;

procedure TSCGraphView.StartLayout;
begin
  if not FLayout.Settled and not (csDesigning in ComponentState) then
  begin
    FTimer.Enabled := True;
  end;

  // 설계 화면에는 타이머를 돌리지 않는다 — 대신 몇 틱 분량을 한 번에 풀어, 점이 한곳에 겹쳐 보이지 않게 한다.
  if csDesigning in ComponentState then
  begin
    var LCount := Max(1, FLayout.Count);
    var LIters := EnsureRange(TICK_BUDGET div (LCount * LCount), 1, 8);
    for var I := 1 to DESIGN_TICKS do
    begin
      if FLayout.Settled then
      begin
        Break;
      end;

      FLayout.Step(LIters);
    end;
  end;

  if not FUserMoved then
  begin
    FitView;
  end;

  Invalidate;
end;

procedure TSCGraphView.ThemeChanged;
begin
  inherited;

  Invalidate;
end;

procedure TSCGraphView.Tick(ASender: TObject);
begin
  // 주의: 단추가 이미 떨어졌는데 끌기가 남아 있으면 접는다 — 뗀 소식을 놓친 길이 WM_CANCELMODE 말고도 있다.
  // 왼손잡이 설정이면 주 단추가 오른쪽이다.
  var LPrimary := VK_LBUTTON;
  if GetSystemMetrics(SM_SWAPBUTTON) <> 0 then
  begin
    LPrimary := VK_RBUTTON;
  end;

  if (FDragNode >= 0) and (GetAsyncKeyState(LPrimary) >= 0) then
  begin
    CancelDrag;
  end;

  var LCount := Max(1, FLayout.Count);
  var LIters := EnsureRange(TICK_BUDGET div (LCount * LCount), 1, 8);
  FLayout.Step(LIters);

  if not FUserMoved then
  begin
    FitView;
  end;

  if FLayout.Settled and (FDragNode < 0) then
  begin
    FTimer.Enabled := False;
  end;

  Invalidate;
end;

function TSCGraphView.ToLogical(AX, AY: Single): TPointF;
begin
  Result := FViewport.ToLogical(AX, AY, ClientWidth, ClientHeight, DeviceScale);
end;

function TSCGraphView.ToScreen(AX, AY: Single): TPointF;
begin
  Result := FViewport.ToScreen(AX, AY, ClientWidth, ClientHeight, DeviceScale);
end;

procedure TSCGraphView.WMCancelMode(var AMsg: TMessage);
begin
  inherited;

  CancelDrag;
end;

{ 막대 치수의 배율 — <c>Sc()</c> 처럼 앱 줌까지 반영한다(그래야 모양이 그대로다). }
function TSCGraphView.ZoomBarPPI: Integer;
begin
  Result := Round(CurrentPPI * ZoomFactor);
end;

function TSCGraphView.WantKeyDlgCode: Word;
begin
  // 주의: Tab 은 가로채지 않는다 — 가로채면 키보드 사용자가 이 컨트롤에서 빠져나갈 길이 없다. 점은 화살표로 돈다.
  Result := DLGC_WANTARROWS;
end;

{ ISCAccessible }

function TSCGraphView.UIARole: TSCUIARole;
begin
  Result := urList;
end;

function TSCGraphView.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCGraphView.UIAValue: string;
begin
  Result := '';
end;

function TSCGraphView.UIAPatterns: TSCUIAPatterns;
begin
  Result := [];
end;

function TSCGraphView.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCGraphView.UIAInvoke;
begin
  // 그래프 전체는 누를 대상이 아니다 — 점(요소)을 누른다.
end;

function TSCGraphView.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCGraphView.UIAToggle;
begin
  // Toggle 패턴 미지원.
end;

function TSCGraphView.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCGraphView.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원.
end;

function TSCGraphView.UIAElements: TSCUIAElements;
begin
  Result := nil;

  var LZoomScale := FViewport.Zoom * DeviceScale;

  for var LIndex in OrderedIndexes do
  begin
    var LNode := FLayout.Node(LIndex);
    var LPoint := ToScreen(LNode.X, LNode.Y);
    var LRadius := Round(Max(2.0, NodeRadius(LNode) * LZoomScale));
    var LTopLeft := ClientToScreen(Point(Round(LPoint.X) - LRadius, Round(LPoint.Y) - LRadius));
    var LBottomRight := ClientToScreen(Point(Round(LPoint.X) + LRadius, Round(LPoint.Y) + LRadius));

    var LElement := Default(TSCUIAElement);
    // 주의: 0 을 피한다 — 요소 번호 0 은 「컨트롤 자신」과 헷갈리는 소비자가 있다.
    LElement.Id := LIndex + 1;
    LElement.Role := urListItem;
    LElement.Name := LNode.Node.Caption;
    LElement.Bounds := TRect.Create(LTopLeft, LBottomRight);
    LElement.Patterns := [upInvoke];
    LElement.Row := -1;
    LElement.Col := -1;
    LElement.Enabled := True;
    LElement.Selected := LIndex = FSelected;
    LElement.Focused := Focused and (LIndex = FSelected);
    LElement.Level := -1;
    LElement.ParentId := -1;
    Result := Result + [LElement];
  end;
end;

procedure TSCGraphView.UIAElementInvoke(const AId: Integer);
begin
  var LIndex := AId - 1;
  if (LIndex >= 0) and (LIndex < FLayout.Count) then
  begin
    DoNodeClick(FLayout.Node(LIndex).Node.Id);
  end;
end;

procedure TSCGraphView.UIAElementSelect(const AId: Integer);
begin
  var LIndex := AId - 1;
  if (LIndex >= 0) and (LIndex < FLayout.Count) then
  begin
    FSelected := LIndex;
    Invalidate;
  end;
end;

procedure TSCGraphView.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 펼칠 것이 없다.
end;

function TSCGraphView.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCGraphView.UIASelectSelf;
begin
  // 선택 항목형 컨트롤이 아니다.
end;

procedure TSCGraphView.UIAElementToggle(const AId: Integer);
begin
  // 토글할 요소가 없다.
end;

function TSCGraphView.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCGraphView.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원.
end;

function TSCGraphView.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCGraphView.UIAExpandSelf(const AExpand: Boolean);
begin
  // 펼칠 것이 없다.
end;

{$ENDREGION}

{$REGION 'TSCGraphView (ISCViewTarget)'}
function TSCGraphView.CanView(ACommand: TSCViewCommand): Boolean;
begin
  Result := ACommand = vwZoomFit;
end;

procedure TSCGraphView.ExecuteView(ACommand: TSCViewCommand);
begin
  if ACommand = vwZoomFit then
  begin
    FitAll;
  end;
end;
{$ENDREGION}

end.
