/// <summary>
///   드롭다운 버튼 패밀리 베이스. TSCDropDownContent(팝업 콘텐츠) +
///   TSCCustomDropDownButton(팝업 호스팅 버튼). 구체 버튼은 이를 상속.
/// </summary>
unit SCDropDownButton;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Types,
  System.UITypes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.ActnList,   { TCustomAction — ActionChange 재정의 }
  Vcl.Controls,
  SCBase,
  SCButtons,
  SCButtonTypes,
  SCImageList,
  SCStyle,
  SCDirect2D,
  SCTreeView,
  SCUIAProvider,
  SCEvents,   { TSCNotifyProc — 메뉴 줄의 클릭 }
  SCColor;
{$ENDREGION}

const
  // UIA ExpandCollapse/Invoke 패턴의 비동기 오픈/클로즈 트리거 메시지.
  // UIAExpandSelf/UIAInvoke 가 블로킹 드롭다운(DropDown 의 자체 모달 루프 ShowAt)을 직접 호출하면
  // RunMain(TThread.Synchronize) 안에서 UIA 스레드가 팝업이 닫힐 때까지 hang 되므로, PostMessage 로
  // 메인 스레드에 위임하고 즉시 반환한다. WParam <> 0 = Expand(열기), 0 = Collapse(닫기).
  CM_SCUIA_EXPAND = WM_APP + 218;

type
  /// <summary>드롭다운 팝업에 들어갈 콘텐츠 베이스. Esc·CloseDropDown·미리보기/확정 신호 제공.</summary>
  TSCDropDownContent = class(TSCCustomControl, ISCAccessible)
  private
    FOnCommit: TNotifyEvent;
    FOnPreview: TNotifyEvent;
    FOnRequestClose: TNotifyEvent;
  protected
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    /// <summary>OnPreview 발생(닫지 않음 — 라이브 반영).</summary>
    procedure DoPreview;
    /// <summary>OnCommit 발생 후 드롭다운 닫기.</summary>
    procedure DoCommit;

    // ISCAccessible — 팝업 콘텐츠 공통(base-lift). TSCCustomControl 이 자체 HWND 라 이 콘텐츠는
    // 팝업으로 표시되는 동안 UIA 트리에 자동 노출된다. 파생 콘텐츠(리스트/다컬럼/트리/체크)가
    // 역할·항목·항목동작을 override 로 세분화한다. 콘텐츠는 이미 열린 팝업 내부이므로 루트
    // 자체의 Expand/Invoke/Value/Range 는 미해당(no-op)이다.
    function  UIARole: TSCUIARole; virtual;
    function  UIAName: string; virtual;
    function  UIAValue: string; virtual;
    function  UIAPatterns: TSCUIAPatterns; virtual;
    function  UIAEnabled: Boolean; virtual;
    procedure UIAInvoke; virtual;
    function  UIAToggleState: TSCUIAToggle; virtual;
    procedure UIAToggle; virtual;
    function  UIAReadOnly: Boolean; virtual;
    procedure UIASetValue(const AValue: string); virtual;
    function  UIAElements: TSCUIAElements; virtual;
    procedure UIAElementInvoke(const AId: Integer); virtual;
    procedure UIAElementSelect(const AId: Integer); virtual;
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean); virtual;
    function  UIASelected: Boolean; virtual;
    procedure UIASelectSelf; virtual;
    procedure UIAElementToggle(const AId: Integer); virtual;
    function  UIARange: TSCUIARange; virtual;
    procedure UIARangeSetValue(const AValue: Double); virtual;
    function  UIAExpanded: Boolean; virtual;
    procedure UIAExpandSelf(const AExpand: Boolean); virtual;
  public
    /// <summary>항목 아이콘(ImageIndex) 렌더용 이미지 리스트. 호스트 버튼이 설정하며 팝업 수명 동안만 참조.</summary>
    Images: TSCImageList;
    /// <summary>팝업 권장 크기(서브클래스 구현).</summary>
    function PreferredSize: TSize; virtual; abstract;
    /// <summary>호스트 팝업(TSCPopupControl)을 닫습니다.</summary>
    procedure CloseDropDown;

    /// <summary>사용자가 값을 <b>확정</b>했을 때 호스트 버튼에 알립니다. 발생 후 팝업이 닫힙니다.</summary>
    property OnCommit: TNotifyEvent read FOnCommit write FOnCommit;
    /// <summary>
    ///   확정 전 <b>미리보기</b> 알림. 팝업을 닫지 않으므로 값이 바뀔 때마다 여러 번 발생합니다.
    /// </summary>
    property OnPreview: TNotifyEvent read FOnPreview write FOnPreview;
    /// <summary>콘텐츠가 팝업을 닫아 달라고 요청할 때 발생합니다(ESC 등).</summary>
    property OnRequestClose: TNotifyEvent read FOnRequestClose write FOnRequestClose;
  end;

  /// <summary>드롭다운 버튼 베이스. 버튼 외형+화살표 렌더 + 팝업 호스팅·수명관리.</summary>
  TSCCustomDropDownButton = class(TSCButtonControl, ISCAccessible)
  private
    FActivePopup: TObject;
    FAliveFlag: PBoolean;    // DropDown 모달 루프 중 본체 파괴 감지용 스택 생존 플래그(nil=루프 밖)
    { 주의: <c>Caption</c> 의 캐시 — 주인은 <c>TControl.Caption</c>, 갱신은 <c>CMTextChanged</c> 뿐. }
    FCaption: string;
    FDroppedDown: Boolean;
    FIconName: string;
    FImageIndex: Integer;
    FImagesLink: TSCImageListLink;
    FLastCloseTick: Cardinal;
    FShowArrow: Boolean;
    FVariant: TSCButtonVariant;
    procedure SetShowArrow(AValue: Boolean);

    procedure ContentCommit(ASender: TObject);
    procedure ContentPreview(ASender: TObject);
    function  GetImages: TSCImageList;
    procedure SetIconName(const AValue: string);
    procedure SetImageIndex(AValue: Integer);
    procedure SetImages(AValue: TSCImageList);
    procedure SetVariant(AValue: TSCButtonVariant);
    procedure CMSCUIAExpand(var AMessage: TMessage); message CM_SCUIA_EXPAND;
    procedure CMTextChanged(var AMsg: TMessage); message CM_TEXTCHANGED;
  protected
    /// <summary>연결된 액션의 <c>ImageIndex</c> 를 이 단추로 옮깁니다.</summary>
    /// <param name="Sender">값을 공급하는 액션.</param>
    /// <param name="CheckDefaults">True 면 이미 값이 설정된 프로퍼티는 건드리지 않습니다.</param>
    /// <remarks>
    ///   캡션·활성·힌트·표시는 <c>TControl.ActionChange</c> 가 이미 처리한다 —
    ///   액션 링크가 모르는 <c>ImageIndex</c> 만 여기서 옮긴다.
    /// </remarks>
    procedure ActionChange(Sender: TObject; CheckDefaults: Boolean); override;
    function  CreateDropContent: TSCDropDownContent; virtual; abstract;
    procedure DoClick; override;
    procedure DoContentCommit(AContent: TSCDropDownContent); virtual;
    procedure DoContentPreview(AContent: TSCDropDownContent); virtual;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    // ISCAccessible — UIA 드롭다운 버튼(Invoke + ExpandCollapse). base-lift 로 파생 4종
    // (TSCDropDownButton/TSCListButton/TSCDropDownTreeViewButton/TSCDropDownCheckBoxButton)이 상속.
    // 역할/이름/값은 파생이 세분화할 수 있도록 virtual. 드롭다운은 블로킹 모달이므로 열기/닫기는
    // PostMessage(CM_SCUIA_EXPAND) 로 비동기 위임한다.
    function  UIARole: TSCUIARole; virtual;
    function  UIAName: string; virtual;
    function  UIAValue: string; virtual;
    function  UIAPatterns: TSCUIAPatterns; virtual;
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

    /// <summary>드롭다운을 엽니다(팝업 호스팅·모달 루프).</summary>
    procedure DropDown; virtual;
    /// <summary>열린 드롭다운을 닫습니다.</summary>
    procedure CloseUp;

    /// <summary>드롭다운이 열려 있는지. 여닫는 것은 <see cref="DropDown"/>/<see cref="CloseUp"/> 입니다.</summary>
    property DroppedDown: Boolean read FDroppedDown;
  published
    /// <summary>
    ///   연결할 액션. 캡션·힌트·활성·표시를 액션에서 끌어오고, 클릭하면 액션을 실행합니다.
    /// </summary>
    property Action;
    /// <summary>버튼에 표시할 텍스트.</summary>
    property Caption;
    /// <summary>버튼 아이콘의 SVG 레지스트리 이름. <see cref="ImageIndex"/> 가 유효하면 그쪽이 우선합니다.</summary>
    property IconName: string read FIconName write SetIconName;
    /// <summary>버튼 아이콘용 SVG 이미지 리스트.</summary>
    property Images: TSCImageList read GetImages write SetImages;
    /// <summary>Images 의 아이콘 인덱스. -1(기본)이면 IconName 을 쓴다.</summary>
    property ImageIndex: Integer read FImageIndex write SetImageIndex default -1;
    /// <summary>오른쪽 끝에 드롭다운 화살표를 그릴지(기본 True).</summary>
    property ShowArrow: Boolean read FShowArrow write SetShowArrow default True;
    /// <summary>버튼 외형 변형(기본/강조/외곽선 등). 기본 <c>bvDefault</c>.</summary>
    property Variant: TSCButtonVariant read FVariant write SetVariant default bvDefault;
    property Size;
  end;

  TSCDropDownItems = class;

  /// <summary>드롭다운 리스트 항목.</summary>
  TSCDropDownItem = class(TCollectionItem)
  private
    FCaption: string;
    FChecked: Boolean;
    FColor: TColor;
    FEnabled: Boolean;
    FIconName: string;
    FImageIndex: Integer;
    FItems: TSCDropDownItems;
    FSeparator: Boolean;
    FTag: NativeInt;
    procedure SetItems(AValue: TSCDropDownItems);
    procedure SetChecked(AValue: Boolean);
    procedure SetEnabled(AValue: Boolean);
    procedure SetIconName(const AValue: string);
    procedure SetCaption(const AValue: string);
    procedure SetColor(AValue: TColor);
    procedure SetImageIndex(AValue: Integer);
  public
    constructor Create(ACollection: TCollection); override;
    destructor Destroy; override;
    /// <summary>하위 항목이 있는지 — 있으면 이 항목은 고르는 줄이 아니라 하위 메뉴를 여는 줄이다.</summary>
    function HasChildren: Boolean;
  published
    /// <summary>항목에 표시할 텍스트.</summary>
    property Caption: string read FCaption write SetCaption;
    /// <summary>
    ///   하위 항목. 하나라도 있으면 이 줄에 마우스를 올렸을 때 하위 메뉴가 열린다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>하위 메뉴·구분선이 하나라도 있으면 드롭다운이 메뉴로 열린다</b>(예: AI 공급자·모델 선택기).
    ///   그때는 줄마다의 아이콘·체크·비활성이 메뉴의 것으로 그려지고, 고른 줄은 <see cref="TSCDropDownButton.SelectedItem"/> 이다.
    /// </remarks>
    property Items: TSCDropDownItems read FItems write SetItems;
    /// <summary>True 면 고를 수 없는 가로 구분선 한 줄. 캡션 등은 무시된다.</summary>
    property Separator: Boolean read FSeparator write FSeparator default False;
    /// <summary>
    ///   체크 상태. <see cref="TSCDropDownCheckBoxButton"/> 에서만 화면에 나타납니다.
    /// </summary>
    property Checked: Boolean read FChecked write SetChecked default False;
    /// <summary>항목 글자색. <c>clNone</c>(기본)이면 테마 색을 씁니다.</summary>
    property Color: TColor read FColor write SetColor default clNone;
    /// <summary>False 면 회색으로 그려지고 고를 수 없습니다.</summary>
    property Enabled: Boolean read FEnabled write SetEnabled default True;
    /// <summary>항목 아이콘의 SVG 레지스트리 이름. <see cref="ImageIndex"/> 가 유효하면 그쪽이 우선합니다.</summary>
    property IconName: string read FIconName write SetIconName;
    /// <summary>드롭다운 버튼 Images 의 아이콘 인덱스. -1(기본)이면 IconName 을 쓴다.</summary>
    property ImageIndex: Integer read FImageIndex write SetImageIndex default -1;
    /// <summary>호출측이 자유롭게 쓰는 사용자 데이터. 컴포넌트는 해석하지 않습니다.</summary>
    property Tag: NativeInt read FTag write FTag default 0;
  end;

  /// <summary>드롭다운 리스트 항목 컬렉션.</summary>
  TSCDropDownItems = class(TSCOwnedCollection)
  private
    function GetItem(AIndex: Integer): TSCDropDownItem;
  protected
    { 주의: 항목이 부르는 <c>Changed</c> 를 다시 그리기로 잇는다 — 이 재정의가 없어서
      항목의 캡션·색·아이콘을 코드로 바꿔도 <b>화면은 그대로</b>였다
      (<c>TCollection.Update</c> 기본 구현이 비어 있다). }
    procedure Update(AItem: TCollectionItem); override;
  public
    /// <summary>캡션·아이콘을 지정해 항목을 추가합니다.</summary>
    /// <param name="ACaption">표시 텍스트.</param>
    /// <param name="AIconName">SVG 아이콘 이름(선택).</param>
    /// <returns>추가된 항목.</returns>
    function Add(const ACaption: string; const AIconName: string = ''): TSCDropDownItem;

    /// <summary>인덱스로 항목에 접근합니다.</summary>
    property Items[AIndex: Integer]: TSCDropDownItem read GetItem; default;
  end;

  /// <summary>아이템 리스트를 표시하는 드롭다운 콘텐츠.</summary>
  TSCDropDownList = class(TSCDropDownContent)
  private
    FCommittedIndex: Integer;
    FHoverIndex: Integer;
    FScrollHover: Boolean;   // 스크롤바 띠 위 호버 — 공용 규격의 확장(2단계) 조건
    FScrollTop: Integer;
    { 고해상도 휠에서 아직 한 칸을 못 채운 델타. <c>SCWheelNotches</c> 가 쓴다. }
    FWheelRem: Integer;
    FSourceItems: TSCDropDownItems;
    FVisibleRows: Integer;

    function IndexAt(AY: Integer): Integer;
    function MaxScroll: Integer;
    function RowHeightPx: Integer;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
  protected
    function  DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 리스트 항목(urListItem)을 노출. Select/Invoke = 항목 선택·확정.
    function  UIAElements: TSCUIAElements; override;
    procedure UIAElementInvoke(const AId: Integer); override;
    procedure UIAElementSelect(const AId: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>항목 수·행 높이·<see cref="VisibleRows"/> 로 계산한 팝업 권장 크기.</summary>
    function PreferredSize: TSize; override;

    /// <summary>마지막으로 확정된 항목 인덱스. 확정 전이면 -1.</summary>
    property CommittedIndex: Integer read FCommittedIndex;
    /// <summary>표시할 항목 목록. 호스트 버튼이 자기 <c>Items</c> 를 넘겨 줍니다(비소유 참조).</summary>
    property SourceItems: TSCDropDownItems read FSourceItems write FSourceItems;
    /// <summary>스크롤 없이 한 번에 보일 행 수. 이보다 많으면 스크롤바가 생깁니다.</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows;
  end;

  /// <summary>범용 드롭다운 버튼. Items 리스트에서 하나를 선택.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDropDownButton = class(TSCCustomDropDownButton)
  private
    FAutoCaption: Boolean;
    FItems: TSCDropDownItems;
    FMenuPicked: TSCDropDownItem;
    FSelectedIndex: Integer;
    FSelectedItem: TSCDropDownItem;
    FVisibleRows: Integer;

    FOnSelect: TNotifyEvent;
    /// <summary>항목을 확정한다 — 선택을 적고 캡션을 바꾸고 OnSelect 를 낸다. 목록·메뉴 두 길이 함께 쓴다.</summary>
    procedure CommitItem(AItem: TSCDropDownItem);
    /// <summary>하위 메뉴·구분선이 있는지 — 있으면 목록 대신 메뉴로 연다.</summary>
    function  NeedsMenu: Boolean;
    /// <summary>메뉴 줄의 클릭 — 고른 항목을 붙잡는다. 주의: 반복문 안에서 익명 함수를 바로 만들면 반복 변수를 변수째
    ///   붙잡아 모든 줄이 마지막 항목을 고른다 — 인자로 받아 따로 붙잡는다.</summary>
    function  MenuPick(AItem: TSCDropDownItem): TSCNotifyProc;
    procedure ShowAsMenu;
    function  IsItemsStored: Boolean;
  protected
    function  CreateDropContent: TSCDropDownContent; override;
    procedure DoContentCommit(AContent: TSCDropDownContent); override;
    procedure SetItems(AValue: TSCDropDownItems);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>항목을 연다 — 하위 메뉴·구분선이 있으면 메뉴로, 아니면 목록으로.</summary>
    procedure DropDown; override;

    /// <summary>선택된 최상위 항목 인덱스. 선택 없음은 -1. 하위 메뉴의 줄을 고르면 그 줄을 품은 최상위 항목의 인덱스다.</summary>
    property SelectedIndex: Integer read FSelectedIndex write FSelectedIndex;
    /// <summary>마지막으로 고른 항목(하위 메뉴의 줄일 수 있다). 고른 적이 없으면 nil.</summary>
    property SelectedItem: TSCDropDownItem read FSelectedItem;
  published
    /// <summary>드롭다운 항목 목록.</summary>
    /// <remarks>
    ///   setter 필수 — setter 없는 published 프로퍼티는 DFM 스트리밍 시
    ///   EReadError(SReadOnlyProperty)로 실패한다(TCollection 은 TPersistent).
    /// </remarks>
    property Items: TSCDropDownItems read FItems write SetItems stored IsItemsStored;
    /// <summary>드롭다운에 스크롤 없이 보일 행 수(기본 8).</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows default 8;
    /// <summary>항목을 고르면 버튼 글자를 그 항목의 캡션으로 바꿀지(기본 True). 버튼 글자를 직접 정하는 쪽은 끈다.</summary>
    property AutoCaption: Boolean read FAutoCaption write FAutoCaption default True;

    /// <summary>항목을 골라 확정했을 때 발생합니다. <see cref="SelectedIndex"/> 가 이미 갱신된 뒤입니다.</summary>
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
  end;

  /// <summary>멀티컬럼 리스트 컬럼.</summary>
  TSCListColumn = class(TCollectionItem)
  private
    FCaption: string;
    FWidth: Integer;
    procedure SetCaption(const AValue: string);
    procedure SetWidth(AValue: Integer);
  public
    constructor Create(ACollection: TCollection); override;
  published
    /// <summary>컬럼 머리글 텍스트.</summary>
    property Caption: string read FCaption write SetCaption;
    /// <summary>컬럼 너비(96DPI 기준 논리 px, 기본 100).</summary>
    property Width: Integer read FWidth write SetWidth default 100;
  end;

  /// <summary><see cref="TSCListColumn"/> 의 컬렉션.</summary>
  TSCListColumns = class(TSCOwnedCollection)
  private
    function GetItem(AIndex: Integer): TSCListColumn;
  public
    /// <summary>머리글·너비를 지정해 컬럼을 추가합니다.</summary>
    /// <param name="ACaption">머리글 텍스트.</param>
    /// <param name="AWidth">컬럼 너비(96DPI 논리 px, 기본 100).</param>
    /// <returns>추가된 컬럼.</returns>
    function Add(const ACaption: string; AWidth: Integer = 100): TSCListColumn;

    /// <summary>인덱스로 컬럼에 접근합니다.</summary>
    property Items[AIndex: Integer]: TSCListColumn read GetItem; default;
  end;

  /// <summary>멀티컬럼 리스트 행(셀 배열).</summary>
  TSCListRow = class(TCollectionItem)
  private
    FCells: TArray<string>;
    FTag: NativeInt;
  public
    /// <summary>
    ///   컬럼 순서대로 담긴 셀 텍스트. 컬럼 수보다 짧으면 남는 칸은 빈칸으로 그립니다.
    /// </summary>
    /// <remarks>주의: 동적 배열이라 <c>.dfm</c> 에 실리지 않습니다 — 코드로 채우십시오.</remarks>
    property Cells: TArray<string> read FCells write FCells;
    /// <summary>호출측이 자유롭게 쓰는 사용자 데이터. 컴포넌트는 해석하지 않습니다.</summary>
    property Tag: NativeInt read FTag write FTag;
  end;

  /// <summary><see cref="TSCListRow"/> 의 컬렉션.</summary>
  TSCListRows = class(TSCOwnedCollection)
  private
    function GetItem(AIndex: Integer): TSCListRow;
  public
    /// <summary>셀 텍스트를 나열해 행을 추가합니다.</summary>
    /// <param name="ACells">컬럼 순서대로의 셀 텍스트.</param>
    /// <returns>추가된 행.</returns>
    function Add(const ACells: array of string): TSCListRow;

    /// <summary>인덱스로 행에 접근합니다.</summary>
    property Items[AIndex: Integer]: TSCListRow read GetItem; default;
  end;

  /// <summary>멀티컬럼 리스트 드롭다운 콘텐츠(헤더+행).</summary>
  TSCMultiColumnList = class(TSCDropDownContent)
  private
    FCommittedRow: Integer;
    FHoverRow: Integer;
    FScrollTop: Integer;
    { 고해상도 휠에서 아직 한 칸을 못 채운 델타. <c>SCWheelNotches</c> 가 쓴다. }
    FWheelRem: Integer;
    FShowHeader: Boolean;
    FSourceColumns: TSCListColumns;
    FSourceRows: TSCListRows;
    FVisibleRows: Integer;
    FScrollHover: Boolean;   // 스크롤바 띠 위 호버 — 공용 규격의 확장(2단계) 조건

    function  HeaderHeightPx: Integer;
    function  MaxScroll: Integer;
    function  RowHeightPx: Integer;
    function  RowAt(AY: Integer): Integer;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
  protected
    function  DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 다컬럼 리스트를 urDataGrid 로, 각 행을 urDataItem(셀 연결 이름)으로 노출.
    // 커밋이 행 단위(FCommittedRow)이므로 셀 단위 대신 행 요약 요소로 노출한다.
    function  UIARole: TSCUIARole; override;
    function  UIAElements: TSCUIAElements; override;
    procedure UIAElementInvoke(const AId: Integer); override;
    procedure UIAElementSelect(const AId: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>컬럼 너비 합·행 수·헤더 표시 여부로 계산한 팝업 권장 크기.</summary>
    function PreferredSize: TSize; override;

    /// <summary>마지막으로 확정된 행 인덱스. 확정 전이면 -1.</summary>
    property CommittedRow: Integer read FCommittedRow;
    /// <summary>컬럼 머리글 줄을 표시할지.</summary>
    property ShowHeader: Boolean read FShowHeader write FShowHeader;
    /// <summary>표시할 컬럼 정의. 호스트 버튼이 넘겨 줍니다(비소유 참조).</summary>
    property SourceColumns: TSCListColumns read FSourceColumns write FSourceColumns;
    /// <summary>표시할 행. 호스트 버튼이 넘겨 줍니다(비소유 참조).</summary>
    property SourceRows: TSCListRows read FSourceRows write FSourceRows;
    /// <summary>스크롤 없이 한 번에 보일 행 수.</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows;
  end;

  /// <summary>멀티컬럼 리스트 드롭다운 버튼. 행 선택.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCListButton = class(TSCCustomDropDownButton)
  private
    FColumns: TSCListColumns;
    FRows: TSCListRows;
    FSelectedRow: Integer;
    FShowHeader: Boolean;
    FVisibleRows: Integer;

    FOnSelect: TNotifyEvent;
    procedure SetShowHeader(AValue: Boolean);
    function  IsColumnsStored: Boolean;
    function  IsRowsStored: Boolean;
  protected
    function  CreateDropContent: TSCDropDownContent; override;
    procedure DoContentCommit(AContent: TSCDropDownContent); override;
    procedure SetColumns(AValue: TSCListColumns);
    procedure SetRows(AValue: TSCListRows);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>선택된 행 인덱스. 선택 없음은 -1.</summary>
    property SelectedRow: Integer read FSelectedRow write FSelectedRow;
  published
    /// <summary>컬럼 정의. 폼 디자이너에서 편집할 수 있습니다.</summary>
    property Columns: TSCListColumns read FColumns write SetColumns stored IsColumnsStored;
    /// <summary>표시할 행. 폼 디자이너에서 편집할 수 있습니다.</summary>
    property Rows: TSCListRows read FRows write SetRows stored IsRowsStored;
    /// <summary>컬럼 머리글 줄을 표시할지(기본 False).</summary>
    property ShowHeader: Boolean read FShowHeader write SetShowHeader default False;
    /// <summary>드롭다운에 스크롤 없이 보일 행 수(기본 8).</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows default 8;

    /// <summary>행을 골라 확정했을 때 발생합니다. <see cref="SelectedRow"/> 가 이미 갱신된 뒤입니다.</summary>
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
  end;

  /// <summary>트리뷰를 호스팅하는 드롭다운 콘텐츠. 더블클릭으로 노드 선택·커밋.</summary>
  TSCTreeDropContent = class(TSCDropDownContent)
  private
    FCommittedNode: TSCTreeNode;
    FTree: TSCTreeView;
    procedure TreeNodeDblClick(ANode: TSCTreeNode);
  protected
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 호스팅된 TSCTreeView 의 ISCAccessible 로 위임한다(계층/확장/선택 재구현
    // 없이 트리 자체 구현을 재사용). Id 공간은 FTree.UIAElements 와 동일하게 유지된다.
    function  UIARole: TSCUIARole; override;
    function  UIAElements: TSCUIAElements; override;
    procedure UIAElementInvoke(const AId: Integer); override;
    procedure UIAElementSelect(const AId: Integer); override;
    procedure UIAElementExpand(const AId: Integer; AExpand: Boolean); override;
  public
    /// <summary>이미 만들어진 트리뷰를 팝업 안에 <b>얹어</b> 콘텐츠를 만듭니다.</summary>
    /// <param name="ATree">호스팅할 트리뷰. 소유권은 넘어오지 않습니다 — 호출측이 계속 가집니다.</param>
    /// <remarks>
    ///   주의: 팝업 창은 열 때마다 새로 만들고 닫을 때 파괴되므로, 소멸자에서 트리의 <c>Parent</c> 를
    ///   놓아 준다. 안 그러면 VCL 이 자식으로 보고 함께 해제해 버린다.
    /// </remarks>
    constructor CreateHosting(ATree: TSCTreeView);
    destructor Destroy; override;

    /// <summary>호스팅한 트리의 내용에 맞춘 팝업 권장 크기.</summary>
    function PreferredSize: TSize; override;

    /// <summary>더블클릭으로 확정된 노드. 확정 전이면 nil.</summary>
    property CommittedNode: TSCTreeNode read FCommittedNode;
  end;

  /// <summary>트리뷰 드롭다운 버튼. 트리 노드에서 선택.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDropDownTreeViewButton = class(TSCCustomDropDownButton)
  private
    FSelectedNode: TSCTreeNode;
    FTree: TSCTreeView;

    FOnSelect: TNotifyEvent;
    function  GetRootNodes: TSCTreeNodes;
  protected
    function  CreateDropContent: TSCDropDownContent; override;
    procedure DoContentCommit(AContent: TSCDropDownContent); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>현재 선택된 노드(없으면 nil). 읽기 전용 객체 참조라 스트리밍하지 않습니다.</summary>
    property SelectedNode: TSCTreeNode read FSelectedNode;
  published
    /// <summary>
    ///   드롭다운 트리의 루트 노드. 폼 디자이너에서 편집할 수 있습니다.
    /// </summary>
    /// <remarks>
    ///   주의: 내부 트리뷰가 실제 소유자다 — 여기서는 그 컬렉션을 그대로 내보인다.
    ///   컬렉션 프로퍼티는 <b>읽기 지정자만으로도 스트리밍</b>된다(값을 대입하는 것이 아니라
    ///   기존 컬렉션에 항목을 채우기 때문).
    /// </remarks>
    property RootNodes: TSCTreeNodes read GetRootNodes;
    /// <summary>노드를 골라 확정했을 때 발생합니다. <see cref="SelectedNode"/> 가 이미 갱신된 뒤입니다.</summary>
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
  end;

  /// <summary>체크박스 항목 리스트 콘텐츠. 클릭으로 토글(닫지 않음).
  /// 하단에 고정 푸터(전체선택/전체해제) 제공 — 행이 많아 스크롤돼도 푸터는 고정.</summary>
  TSCCheckDropList = class(TSCDropDownContent)
  private
    FFooterHover: Integer;
    FHoverIndex: Integer;
    FScrollHover: Boolean;   // 스크롤바 띠 위 호버 — 공용 규격의 확장(2단계) 조건
    FScrollTop: Integer;
    { 고해상도 휠에서 아직 한 칸을 못 채운 델타. <c>SCWheelNotches</c> 가 쓴다. }
    FWheelRem: Integer;
    FSourceItems: TSCDropDownItems;
    FVisibleRows: Integer;

    function  FooterButtonAt(AX, AY: Integer): Integer;
    function  FooterHeightPx: Integer;
    function  IndexAt(AY: Integer): Integer;
    function  ListViewBottom: Integer;
    function  MaxScroll: Integer;
    function  RowHeightPx: Integer;
    procedure SetAllChecked(AValue: Boolean);
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
  protected
    function  DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;

    // ISCAccessible — 체크 항목(urListItem + Checked)을 노출. Toggle/Invoke = 체크 토글.
    // 체크리스트는 지속 선택 상태가 없어(체크로 표현) Select 는 no-op 이다.
    function  UIAElements: TSCUIAElements; override;
    procedure UIAElementInvoke(const AId: Integer); override;
    procedure UIAElementToggle(const AId: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;

    /// <summary>항목 수·<see cref="VisibleRows"/>·고정 푸터 높이를 더한 팝업 권장 크기.</summary>
    function PreferredSize: TSize; override;

    /// <summary>표시할 항목 목록. 호스트 버튼이 넘겨 줍니다(비소유 참조).</summary>
    property SourceItems: TSCDropDownItems read FSourceItems write FSourceItems;
    /// <summary>스크롤 없이 한 번에 보일 행 수. 푸터는 스크롤과 무관하게 늘 보입니다.</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows;
  end;

  /// <summary>체크박스 드롭다운 버튼(다중선택). 체크 항목 조회.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDropDownCheckBoxButton = class(TSCCustomDropDownButton)
  private
    FItems: TSCDropDownItems;
    FVisibleRows: Integer;

    FOnCheckChange: TNotifyEvent;
    function  IsItemsStored: Boolean;
  protected
    function  CreateDropContent: TSCDropDownContent; override;
    procedure DoContentPreview(AContent: TSCDropDownContent); override;
    procedure SetItems(AValue: TSCDropDownItems);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>체크된 항목 수.</summary>
    function CheckedCount: Integer;
    /// <summary>체크된 항목 캡션 배열.</summary>
    function CheckedCaptions: TArray<string>;
  published
    /// <summary>체크 목록의 항목. 폼 디자이너에서 편집할 수 있습니다.</summary>
    property Items: TSCDropDownItems read FItems write SetItems stored IsItemsStored;
    /// <summary>드롭다운에 스크롤 없이 보일 행 수(기본 8).</summary>
    property VisibleRows: Integer read FVisibleRows write FVisibleRows default 8;

    /// <summary>
    ///   체크 상태가 바뀔 때마다 발생합니다. <b>드롭다운이 열린 채</b>로 여러 번 옵니다
    ///   (체크 목록은 하나를 고르고 닫는 것이 아니라 여러 개를 켜고 끄는 UI 이기 때문).
    /// </summary>
    property OnCheckChange: TNotifyEvent read FOnCheckChange write FOnCheckChange;
  end;

implementation

{$REGION 'uses'}
uses
  SCLang,
  SCButtonRender,
  SCScrollBarRenderer,
  SCTheme,
  SCPopupControl,
  SCBar,            { TSCMenuItems — 하위 메뉴·구분선이 있으면 메뉴로 연다(TSCDropDownButton.ShowAsMenu) }
  SCBar.Popup,      { ShowBarPopupItems }
  SCUIAutomation,   { UIA_*PropertyId · ExpandCollapseState_* }
  SCSvg,
  SCUtils;
{$ENDREGION}

const
  CDropArrowAreaW = 20;

{$REGION 'TSCDropDownContent'}

procedure TSCDropDownContent.CloseDropDown;
begin
  if Assigned(FOnRequestClose) then
  begin
    FOnRequestClose(Self);
  end;

  if (Parent <> nil) and (Parent is TSCPopupControl) then
  begin
    TSCPopupControl(Parent).ClosePopup;
  end;
end;

procedure TSCDropDownContent.DoCommit;
begin
  if Assigned(FOnCommit) then
  begin
    FOnCommit(Self);
  end;

  CloseDropDown;
end;

procedure TSCDropDownContent.DoPreview;
begin
  if Assigned(FOnPreview) then
  begin
    FOnPreview(Self);
  end;
end;

procedure TSCDropDownContent.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  if AKey = VK_ESCAPE then
  begin
    CloseDropDown;
    Exit;
  end;

  inherited;
end;

function TSCDropDownContent.UIARole: TSCUIARole;
begin
  // 기본 콘텐츠 = 항목 목록형. 파생(다컬럼=urDataGrid / 트리=urTree)이 필요시 override.
  Result := urList;
end;

function TSCDropDownContent.UIAName: string;
begin
  Result := Name;
end;

function TSCDropDownContent.UIAValue: string;
begin
  Result := '';
end;

function TSCDropDownContent.UIAPatterns: TSCUIAPatterns;
begin
  Result := [upSelection];
end;

function TSCDropDownContent.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCDropDownContent.UIAInvoke;
begin
  // 콘텐츠 루트 자체는 Invoke 대상 아님(항목이 Invoke 대상) — no-op.
end;

function TSCDropDownContent.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCDropDownContent.UIAToggle;
begin
  // Toggle 패턴 미지원 — no-op.
end;

function TSCDropDownContent.UIAReadOnly: Boolean;
begin
  // Value 패턴 미광고 — 항상 읽기 전용.
  Result := True;
end;

procedure TSCDropDownContent.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원 — no-op.
end;

function TSCDropDownContent.UIAElements: TSCUIAElements;
begin
  // 파생 콘텐츠가 항목(리스트 항목/행/노드/체크 항목)을 노출하도록 override. 베이스는 빈 목록.
  Result := nil;
end;

procedure TSCDropDownContent.UIAElementInvoke(const AId: Integer);
begin
  // 파생이 항목 확정/실행을 override.
end;

procedure TSCDropDownContent.UIAElementSelect(const AId: Integer);
begin
  // 파생이 항목 선택을 override.
end;

procedure TSCDropDownContent.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 파생(트리)이 노드 확장/축소를 override.
end;

function TSCDropDownContent.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCDropDownContent.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님 — no-op.
end;

procedure TSCDropDownContent.UIAElementToggle(const AId: Integer);
begin
  // 파생(체크리스트)이 항목 체크 토글을 override.
end;

function TSCDropDownContent.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCDropDownContent.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — no-op.
end;

function TSCDropDownContent.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCDropDownContent.UIAExpandSelf(const AExpand: Boolean);
begin
  // 콘텐츠는 이미 열린 팝업 내부 — 루트 확장/축소 개념 없음(no-op).
end;

{$ENDREGION}

{$REGION 'TSCCustomDropDownButton'}

procedure TSCCustomDropDownButton.SetShowArrow(AValue: Boolean);
begin
  if FShowArrow <> AValue then
  begin
    FShowArrow := AValue;
    Invalidate;   { 값만 바꾸고 끝내지 않는다 — 코드로 바꿔도 화면이 그대로이던 자리 }
  end;
end;

constructor TSCCustomDropDownButton.Create(AOwner: TComponent);
begin
  inherited;

  FImageIndex := -1;
  FImagesLink := TSCImageListLink.Create(Self);
  FShowArrow := True;
  FVariant := bvDefault;
  Width := 120;
  Height := 28;
end;

destructor TSCCustomDropDownButton.Destroy;
begin
  { DropDown 모달 루프 도중 호스트 폼이 닫혀 본체가 파괴되면 스택의 생존 플래그를 끈다 —
    루프 복귀 후 finally 가 이미 해제된 Self 필드를 만지지 않도록. }
  if FAliveFlag <> nil then
  begin
    FAliveFlag^ := False;
  end;

  FreeAndNil(FImagesLink);
  inherited;
end;

function TSCCustomDropDownButton.GetImages: TSCImageList;
begin
  Result := FImagesLink.Images;
end;

procedure TSCCustomDropDownButton.SetImages(AValue: TSCImageList);
begin
  FImagesLink.Images := AValue;
end;

procedure TSCCustomDropDownButton.SetImageIndex(AValue: Integer);
begin
  if FImageIndex <> AValue then
  begin
    FImageIndex := AValue;
    Invalidate;
  end;
end;

procedure TSCCustomDropDownButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;
  if Assigned(FImagesLink) then
  begin
    FImagesLink.HandleNotification(AComponent, AOperation);
  end;
end;

procedure TSCCustomDropDownButton.CloseUp;
begin
  if FActivePopup <> nil then
  begin
    TSCPopupControl(FActivePopup).ClosePopup;
  end;
end;

procedure TSCCustomDropDownButton.ContentCommit(ASender: TObject);
begin
  DoContentCommit(ASender as TSCDropDownContent);
end;

procedure TSCCustomDropDownButton.ContentPreview(ASender: TObject);
begin
  DoContentPreview(ASender as TSCDropDownContent);
end;

procedure TSCCustomDropDownButton.DoClick;
begin
  // 직전 닫힘(버튼 재클릭으로 인한 비활성 닫힘) 직후면 재오픈하지 않음 → 토글 닫기
  if GetTickCount - FLastCloseTick < 250 then
  begin
    FLastCloseTick := 0;
    Exit;
  end;

  DropDown;
end;

procedure TSCCustomDropDownButton.DoContentCommit(AContent: TSCDropDownContent);
begin
  // 서브클래스가 콘텐츠 타입 값을 읽어 적용
end;

procedure TSCCustomDropDownButton.DoContentPreview(AContent: TSCDropDownContent);
begin
  // 서브클래스가 라이브 미리보기 반영
end;

procedure TSCCustomDropDownButton.DropDown;
begin
  if FDroppedDown then
  begin
    Exit;
  end;

  var LContent := CreateDropContent;
  if LContent = nil then
  begin
    Exit;
  end;

  LContent.OnPreview := ContentPreview;
  LContent.OnCommit := ContentCommit;

  var LSz := LContent.PreferredSize;
  LContent.SetBounds(0, 0, LSz.cx, LSz.cy);

  var LPopup := TSCPopupControl.CreatePopup(LContent);
  FActivePopup := LPopup;

  { ShowAt 은 자체 모달 루프(Application.HandleMessage)를 돈다. 그 도중 호스트 폼이 닫히면
    본체(Self)가 파괴될 수 있으므로 스택 지역 생존 플래그로 감지한다. 파괴되면 Self 필드
    (FActivePopup/FDroppedDown/FLastCloseTick)와 Invalidate(가상)는 만지지 않는다.
    LContent/LPopup(둘 다 Owner=nil)은 지역 참조이므로 항상 해제해 누수를 막는다.
    재진입 대비 이전 플래그 저장/복원. }
  var LPrevFlag := FAliveFlag;
  var LAlive := True;
  FAliveFlag := @LAlive;
  try
    FDroppedDown := True;
    Invalidate;
    { 주의: 목록이 열린 것을 알리지 않으면 스크린리더가 항목을 찾으러 가지 않는다. }
    NotifyUIAProperty(UIA_ExpandCollapseExpandCollapseStatePropertyId,
      Ord(ExpandCollapseState_Collapsed), Ord(ExpandCollapseState_Expanded));

    var LPt := ClientToScreen(Point(0, Height + 2));
    LPopup.AnchorHeight := Height + 4;
    LPopup.ShowAt(LPt.X, LPt.Y);
  finally
    // AV 회피: 팝업 Free 전 콘텐츠 분리 (Self 생존 여부와 무관하게 지역 객체 정리)
    LContent.Parent := nil;
    LContent.OnPreview := nil;
    LContent.OnCommit := nil;
    LPopup.Free;
    LContent.Free;

    if LAlive then
    begin
      FAliveFlag := LPrevFlag;
      FActivePopup := nil;
      FDroppedDown := False;
      FLastCloseTick := GetTickCount;
      Invalidate;
      NotifyUIAProperty(UIA_ExpandCollapseExpandCollapseStatePropertyId,
        Ord(ExpandCollapseState_Expanded), Ord(ExpandCollapseState_Collapsed));
    end;
  end;
end;

procedure TSCCustomDropDownButton.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 둥근 모서리 바깥을 부모색으로 먼저 덮는다 — 안 덮으면 네 귀퉁이에 직전 내용이 남는다. }
  D2D.Clear(ParentBgColor);

  var LRect := ClientRect;
  var LState := ButtonState;
  var LColors := SCButtonColors(FVariant, LState, Enabled);
  var LStyle := ResolvedStyle(LState);

  { variant 자체를 파트 축으로 노출 — StyleClass 축과 별개로 프리셋이
    variant 별로(::primary/::danger 등) 색을 지정할 수 있다. 미지정 시
    SCButtonColors 리터럴 그대로 폴백(회귀 0). }
  var LVariantStyle := ResolvedPartStyle(LowerCase(FVariant.ToString), LState);

  var LM := SCButtonMetrics(Size);
  var LRadius := MulDiv(LM.Radius, FCurrentPPI, 96);

  { 배경 — StyleClass Bg 우선, 그다음 variant 파트, 미지정 시 Variant 색 }
  var LBg: TColor;
  if SCResolveColor(LStyle.Bg, SCPickColor(LVariantStyle.Bg, LColors.Bg), LBg) then
  begin
    if LRadius > 0 then
    begin
      D2D.FillRoundRect(LRect, LRadius, LBg);
    end
    else
    begin
      D2D.FillRect(LRect, LBg);
    end;
  end;

  { 테두리 — StyleClass BorderColor 우선, 그다음 variant 파트, 미지정 시 Variant 색 }
  var LBorder: TColor;
  if SCResolveColor(LStyle.BorderColor, SCPickColor(LVariantStyle.BorderColor, LColors.Border), LBorder) then
  begin
    if LRadius > 0 then
    begin
      D2D.DrawRoundRectOutline(LRect, LRadius, LBorder, 1.0, 1.0);
    end
    else
    begin
      D2D.DrawRect(LRect, LBorder, 1.0, 1.0);
    end;
  end;

  { 텍스트색 + 콘텐츠 + 화살표 — StyleClass Fg 우선, 그다음 variant 파트, 미지정 시 Variant 색 }
  var LFgDraw: Boolean;
  var LFg := StyleTextColor(LStyle, SCPickColor(LVariantStyle.Fg, LColors.Fg), LFgDraw);
  if LFgDraw then
  begin
    var LArrowW := 0;
    if FShowArrow then
    begin
      LArrowW := MulDiv(CDropArrowAreaW, FCurrentPPI, 96);
    end;

    var LIconSz := MulDiv(LM.IconSize, FCurrentPPI, 96);
    var LGap := MulDiv(LM.Gap, FCurrentPPI, 96);
    var LPadH := MulDiv(LM.PadH, FCurrentPPI, 96);
    var LPadV := MulDiv(LM.PadV, FCurrentPPI, 96);
    var LContentRect := Rect(LRect.Left, LRect.Top, LRect.Right - LArrowW, LRect.Bottom);

    { Images/ImageIndex 우선 — 유효하면 해당 아이콘을 직접 전달 }
    var LBtnIcon := SCItemIcon(FImagesLink.Images, FImageIndex, FIconName);
    SCDrawButtonContent(D2D, LContentRect, bdIconText, ipLeft,
      FIconName, FCaption, '',
      LIconSz, LGap, Rect(LPadH, LPadV, LPadH, LPadV), LFg, LFg,
      Font.Name, SCPickInt(LStyle.FontSize, Font.Size), LBtnIcon);

    if FShowArrow then
    begin
      SCDrawDropChevron(D2D, LRect, Theme('text.secondary'), FCurrentPPI);
    end;

    { 포커스 — TSCButton·TSCToggleButton 과 <b>같은</b> 표시(글자색 점선).
      주의: 이 블록이 없으면 드롭다운 버튼 4종이 탭을 받아도 화면이 그대로다. }
    if Focused and Enabled then
    begin
      var LInset := MulDiv(3, FCurrentPPI, 96);
      D2D.DrawFocusRect(Rect(LRect.Left + LInset, LRect.Top + LInset,
        LRect.Right - LInset, LRect.Bottom - LInset), LFg, 0.55);
    end;
  end;
end;

procedure TSCCustomDropDownButton.ActionChange(Sender: TObject; CheckDefaults: Boolean);
begin
  inherited;

  if not (Sender is TCustomAction) then
  begin
    Exit;
  end;

  var LAct := TCustomAction(Sender);

  { TControl.ActionChange 가 Caption/Enabled/Visible/Hint 를 이미 처리했다. }
  if not CheckDefaults or (FImageIndex = -1) then
  begin
    ImageIndex := LAct.ImageIndex;
  end;

  if (LAct.ImageName <> '') and (not CheckDefaults or (IconName = '')) then
  begin
    IconName := LAct.ImageName;
  end;
end;

procedure TSCCustomDropDownButton.CMTextChanged(var AMsg: TMessage);
begin
  inherited;

  FCaption := Caption;
  Invalidate;
end;

procedure TSCCustomDropDownButton.SetIconName(const AValue: string);
begin
  if FIconName <> AValue then
  begin
    FIconName := AValue;
    Invalidate;
  end;
end;

procedure TSCCustomDropDownButton.SetVariant(AValue: TSCButtonVariant);
begin
  if FVariant <> AValue then
  begin
    FVariant := AValue;
    Invalidate;
  end;
end;

function TSCCustomDropDownButton.UIARole: TSCUIARole;
begin
  // split 버튼 개념(분리된 메인/화살표)이 없는 단일 드롭다운 버튼 → urButton.
  Result := urButton;
end;

function TSCCustomDropDownButton.UIAName: string;
begin
  Result := SCUIACaptionName(FCaption);
  if Result = '' then
  begin
    Result := Hint;
  end;

  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCCustomDropDownButton.UIAValue: string;
begin
  // 현재 선택을 반영하는 캡션(파생이 DoContentCommit 에서 갱신).
  Result := FCaption;
end;

function TSCCustomDropDownButton.UIAPatterns: TSCUIAPatterns;
begin
  Result := [upInvoke, upExpandCollapse];
end;

function TSCCustomDropDownButton.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCCustomDropDownButton.UIAInvoke;
begin
  // 드롭다운 버튼의 주 동작 = 드롭다운 열기. DropDown 은 블로킹 모달 루프라 직접 호출하면
  // UIA 스레드가 hang 되므로, ExpandSelf 와 동일하게 PostMessage 로 비동기 위임한다.
  // 마우스 경로(DoClick)는 비활성 시 발생하지 않으므로 UIA 오픈도 동일하게 차단.
  if not Enabled then
  begin
    Exit;
  end;

  if not HandleAllocated then
  begin
    Exit;
  end;

  PostMessage(Handle, CM_SCUIA_EXPAND, WPARAM(Ord(True)), 0);
end;

function TSCCustomDropDownButton.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCCustomDropDownButton.UIAToggle;
begin
  // Toggle 패턴 미지원 — 무동작.
end;

function TSCCustomDropDownButton.UIAReadOnly: Boolean;
begin
  // Value 패턴 미광고(고정 선택형) — 항상 읽기 전용.
  Result := True;
end;

procedure TSCCustomDropDownButton.UIASetValue(const AValue: string);
begin
  // Value 패턴 미지원 — 무동작.
end;

function TSCCustomDropDownButton.UIAElements: TSCUIAElements;
begin
  // 드롭다운 콘텐츠(리스트/트리/체크리스트) 항목의 UIA 노출은 백로그 — 루트 역할 + Expand 만 제공.
  Result := nil;
end;

procedure TSCCustomDropDownButton.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 미노출(no-op).
end;

procedure TSCCustomDropDownButton.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 미노출(no-op).
end;

procedure TSCCustomDropDownButton.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 내부 요소 미노출(no-op).
end;

function TSCCustomDropDownButton.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCCustomDropDownButton.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCCustomDropDownButton.UIAElementToggle(const AId: Integer);
begin
  // 내부 요소 미노출(no-op).
end;

function TSCCustomDropDownButton.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCCustomDropDownButton.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCCustomDropDownButton.UIAExpanded: Boolean;
begin
  Result := FDroppedDown;
end;

procedure TSCCustomDropDownButton.UIAExpandSelf(const AExpand: Boolean);
begin
  // 주의: 블로킹 금지: DropDown 은 ShowAt 의 모달 루프로 팝업이 닫힐 때까지 반환하지 않는다.
  // UIAExpandSelf 는 RunMain(TThread.Synchronize) 안에서 실행되므로 여기서 직접 열면 UIA 스레드가
  // hang 된다. PostMessage 로 메인 스레드에 위임하고 즉시 반환한다.
  // 마우스 경로(DoClick)는 비활성 시 발생하지 않으므로 UIA 오픈/클로즈도 동일하게 차단.
  if not Enabled then
  begin
    Exit;
  end;

  if not HandleAllocated then
  begin
    Exit;
  end;

  PostMessage(Handle, CM_SCUIA_EXPAND, WPARAM(Ord(AExpand)), 0);
end;

procedure TSCCustomDropDownButton.CMSCUIAExpand(var AMessage: TMessage);
begin
  // UIAExpandSelf/UIAInvoke 가 PostMessage 로 위임한 지연 오픈/클로즈 처리(메인 스레드 실행).
  // 여기서 도는 DropDown 의 모달 루프는 메인 스레드 소유이므로 UIA 스레드와 무관하다.
  // 마우스 경로(DoClick)는 비활성 시 발생하지 않으므로 UIA 오픈/클로즈도 동일하게 차단.
  if not Enabled then
  begin
    Exit;
  end;

  if AMessage.WParam <> 0 then
  begin
    // Expand: 이미 열려 있으면 no-op(중복 방지).
    if not FDroppedDown then
    begin
      DropDown;
    end;
  end
  else
  begin
    // Collapse: 열려 있을 때만 닫는다.
    if FActivePopup <> nil then
    begin
      CloseUp;
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCDropDownItem'}

procedure TSCDropDownItem.SetCaption(const AValue: string);
begin
  if FCaption <> AValue then
  begin
    FCaption := AValue;
    Changed(True);          { 글자 폭이 달라진다 — 배치까지 }
  end;
end;

procedure TSCDropDownItem.SetColor(AValue: TColor);
begin
  if FColor <> AValue then
  begin
    FColor := AValue;
    Changed(False);
  end;
end;

procedure TSCDropDownItem.SetImageIndex(AValue: Integer);
begin
  if FImageIndex <> AValue then
  begin
    FImageIndex := AValue;
    Changed(False);
  end;
end;

procedure TSCDropDownItem.SetChecked(AValue: Boolean);
begin
  if FChecked <> AValue then
  begin
    FChecked := AValue;
    Changed(False);   { 컬렉션의 Update 가 소유 컨트롤을 다시 그린다 }
  end;
end;

procedure TSCDropDownItem.SetEnabled(AValue: Boolean);
begin
  if FEnabled <> AValue then
  begin
    FEnabled := AValue;
    Changed(False);   { 컬렉션의 Update 가 소유 컨트롤을 다시 그린다 }
  end;
end;

procedure TSCDropDownItem.SetIconName(const AValue: string);
begin
  if FIconName <> AValue then
  begin
    FIconName := AValue;
    Changed(False);   { 컬렉션의 Update 가 소유 컨트롤을 다시 그린다 }
  end;
end;

constructor TSCDropDownItem.Create(ACollection: TCollection);
begin
  inherited;

  FColor := clNone;
  FEnabled := True;
  FImageIndex := -1;
  FItems := TSCDropDownItems.Create(Self, TSCDropDownItem);
end;

destructor TSCDropDownItem.Destroy;
begin
  FItems.Free;

  inherited;
end;

function TSCDropDownItem.HasChildren: Boolean;
begin
  Result := FItems.Count > 0;
end;

procedure TSCDropDownItem.SetItems(AValue: TSCDropDownItems);
begin
  FItems.Assign(AValue);
end;

{$ENDREGION}

{$REGION 'TSCDropDownItems'}

function TSCDropDownItems.Add(const ACaption: string; const AIconName: string): TSCDropDownItem;
begin
  Result := TSCDropDownItem(inherited Add);
  Result.FCaption := ACaption;
  Result.FIconName := AIconName;
end;

procedure TSCDropDownItems.Update(AItem: TCollectionItem);
begin
  inherited Update(AItem);

  { 소유자는 드롭다운 계열 컨트롤이다 — 목록을 다시 그리게 한다. }
  var LOwner := GetOwner;
  if LOwner is TControl then
  begin
    TControl(LOwner).Invalidate;
  end;
end;

function TSCDropDownItems.GetItem(AIndex: Integer): TSCDropDownItem;
begin
  Result := TSCDropDownItem(inherited Items[AIndex]);
end;

{$ENDREGION}

{$REGION 'TSCDropDownList'}

const
  CDDRowH   = 26;
  CDDPadH   = 10;
  CDDIconSz = 16;

constructor TSCDropDownList.Create(AOwner: TComponent);
begin
  inherited;

  FCommittedIndex := -1;   // -1=미커밋. 0 초기화 시 UIA Selected 가 항목0을 항상 True 로 오보고
  FVisibleRows := 8;
end;

function TSCDropDownList.RowHeightPx: Integer;
begin
  Result := MulDiv(CDDRowH, FCurrentPPI, 96);
end;

function TSCDropDownList.MaxScroll: Integer;
begin
  var LCount := 0;

  if FSourceItems <> nil then
  begin
    LCount := FSourceItems.Count;
  end;

  Result := LCount * RowHeightPx - (Height - MulDiv(8, FCurrentPPI, 96));

  if Result < 0 then
  begin
    Result := 0;
  end;
end;

function TSCDropDownList.IndexAt(AY: Integer): Integer;
begin
  if (FSourceItems = nil) or (RowHeightPx <= 0) then
  begin
    Exit(-1);
  end;

  Result := (AY + FScrollTop) div RowHeightPx;

  if (Result < 0) or (Result >= FSourceItems.Count) then
  begin
    Result := -1;
  end;
end;

function TSCDropDownList.PreferredSize: TSize;
begin
  Result.cx := MulDiv(160, FCurrentPPI, 96);

  var LCount := 0;

  if FSourceItems <> nil then
  begin
    LCount := FSourceItems.Count;
  end;

  var LShown := LCount;

  if (FVisibleRows > 0) and (LShown > FVisibleRows) then
  begin
    LShown := FVisibleRows;
  end;

  Result.cy := LShown * RowHeightPx + MulDiv(8, FCurrentPPI, 96);
end;

function TSCDropDownList.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    FScrollTop := FScrollTop - SCWheelNotches(FWheelRem, AWheelDelta) * RowHeightPx;

    if FScrollTop < 0 then
    begin
      FScrollTop := 0;
    end;

    if FScrollTop > LMax then
    begin
      FScrollTop := LMax;
    end;

    Invalidate;
    Exit(True);
  end;

  Result := inherited DoMouseWheel(AShift, AWheelDelta, AMousePos);
end;

procedure TSCDropDownList.CMMouseLeave(var AMsg: TMessage);
begin

  if FScrollHover then
  begin
    FScrollHover := False;
    Invalidate;
  end;
  inherited;

  if FHoverIndex >= 0 then
  begin
    FHoverIndex := -1;
    ChangeHotPart(SCNoPart);
    Invalidate;
  end;
end;

procedure TSCDropDownList.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin

  { 스크롤바 띠 호버 — 공용 규격의 2단계(트랙+화살표) 전환 조건.
    다른 모든 컨트롤과 동일하게 동작해야 하므로 팝업도 예외를 두지 않는다.
    주의: 확장된 동안은 넓어진 띠로 잰다 — 얇은 띠로 재면 넓어진 쪽으로 옮기는 순간 접힌다. }
  var LBarW := TSCScrollBarRenderer.BarThickness(FCurrentPPI);
  if FScrollHover then
  begin
    LBarW := TSCScrollBarRenderer.ExpandedThickness(FCurrentPPI);
  end;

  var LOnBar := (MaxScroll > 0) and (AX >= Width - LBarW - MulDiv(2, FCurrentPPI, 96));
  if LOnBar <> FScrollHover then
  begin
    FScrollHover := LOnBar;
    Invalidate;
  end;
  inherited;

  var LIdx := IndexAt(AY);

  if LIdx <> FHoverIndex then
  begin
    FHoverIndex := LIdx;
    ChangeHotPart(LIdx);   { 항목 인덱스가 곧 부분 ID — "없음"인 -1 이 SCNoPart 와 맞는다 }
    Invalidate;
  end;
end;

procedure TSCDropDownList.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton = mbLeft then
  begin
    var LIdx := IndexAt(AY);

    if (LIdx >= 0) and FSourceItems[LIdx].Enabled then
    begin
      FCommittedIndex := LIdx;
      DoCommit;
    end;
  end;
end;

procedure TSCDropDownList.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LStyle := ResolvedStyle(ssNormal);
  var LBg: TColor;
  SCResolveColor(LStyle.Bg, Theme('menu.bg'), LBg);
  D2D.Clear(LBg);

  var LRowH   := RowHeightPx;
  var LPad    := MulDiv(CDDPadH, FCurrentPPI, 96);
  var LIconSz := MulDiv(CDDIconSz, FCurrentPPI, 96);
  var LTop    := MulDiv(4, FCurrentPPI, 96);

  D2D.SetFont(Font.Name, Font.Size);

  { 항목 색 — 루프 밖에서 상태당 1회만 해석(핫패스, TSCSegmentedButton 과 동일 패턴) }
  var LItemStyle := ResolvedPartStyle('item', ssNormal);
  var LFgNormal: TColor;
  SCResolveColor(LItemStyle.Fg, Theme('menu.item.fg'), LFgNormal);
  var LItemDisabledStyle := ResolvedPartStyle('item', ssDisabled);
  var LFgDisabled: TColor;
  SCResolveColor(LItemDisabledStyle.Fg, Theme('menu.item.disabled.fg'), LFgDisabled);
  var LItemHoverStyle := ResolvedPartStyle('item', ssHover);
  var LHoverBg: TColor;
  SCResolveColor(LItemHoverStyle.Bg, Theme('menu.item.hover.bg'), LHoverBg);

  { 행 렌더링 — 클립 영역 안에서 FScrollTop 오프셋 적용 }
  var LClipRect := Rect(0, LTop, Width, Height - LTop);
  D2D.PushClip(LClipRect);

  if FSourceItems <> nil then
  begin
    for var I := 0 to FSourceItems.Count - 1 do
    begin
      var LItem    := FSourceItems[I];
      var LRowTop  := LTop + I * LRowH - FScrollTop;
      var LRowRect := Rect(0, LRowTop, Width, LRowTop + LRowH);

      { hover 배경은 진행률만큼 차오르고 빠진다. }
      if LItem.Enabled then
      begin
        var LHoverT := PartHoverAlpha(I);
        if LHoverT > 0.001 then
        begin
          D2D.FillRect(LRowRect, LHoverBg, LHoverT);
        end;
      end;

      var LFg := LFgNormal;

      if not LItem.Enabled then
      begin
        LFg := LFgDisabled;
      end;

      var LX  := LPad;
      var LCY := LRowRect.Top + (LRowH - LIconSz) div 2;

      { 색 스와치 }
      if LItem.Color <> clNone then
      begin
        D2D.FillRoundRect(Rect(LX, LCY, LX + LIconSz, LCY + LIconSz), MulDiv(3, FCurrentPPI, 96), LItem.Color);
        LX := LX + LIconSz + MulDiv(6, FCurrentPPI, 96);
      end
      else
      begin
        { 아이콘 — Images/ImageIndex 우선, 미지정 시 IconName(레지스트리) }
        var LIcon := SCItemIcon(Images, LItem.ImageIndex, LItem.IconName);
        if LIcon <> nil then
        begin
          LIcon.Draw(D2D, LX, LCY, LIconSz, LFg);
          LX := LX + LIconSz + MulDiv(6, FCurrentPPI, 96);
        end;
      end;

      { 캡션 }
      D2D.DrawTextRect(Rect(LX, LRowRect.Top, Width - LPad, LRowRect.Bottom), LItem.Caption, taLeftJustify, LFg);

      { 체크 표시 }
      if LItem.Checked then
      begin
        D2D.DrawTextRect(Rect(Width - LPad - LIconSz, LRowRect.Top, Width - LPad, LRowRect.Bottom),
          'v', taCenter, Theme('accent'));
      end;
    end;
  end;

  D2D.PopClip;

  { 스크롤바 — 행수 초과 시. 공용 렌더러에 위임.
    팝업은 수명이 짧아 호버 확장을 쓰지 않는다(Expanded=False → 얇은 썸만). }
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    var LSbPad  := MulDiv(2, FCurrentPPI, 96);
    var LSbTop  := MulDiv(4, FCurrentPPI, 96);
    var LSbView := Height - MulDiv(8, FCurrentPPI, 96);
    var LSbW    := TSCScrollBarRenderer.BarThickness(FCurrentPPI);

    var LState := Default(TSCScrollBarState);
    LState.Orientation := sboVertical;
    LState.Bounds      := Rect(Width - LSbW - LSbPad, LSbTop, Width - LSbPad, LSbTop + LSbView);
    LState.ContentSize := LSbView + LMax;
    LState.ViewSize    := LSbView;
    LState.Offset      := FScrollTop;
    LState.PPI         := FCurrentPPI;
    LState.Expanded    := FScrollHover;
    LState.ShowArrows  := True;

    TSCScrollBarRenderer.Paint(D2D, LState);
  end;

  var LOuterBorder: TColor;
  SCResolveColor(LStyle.BorderColor, Theme('border'), LOuterBorder);
  D2D.DrawRoundRectOutline(ClientRect, SCControlRadius(ThemeMetric('radius.lg', 8), FCurrentPPI), LOuterBorder, 0.5);
end;

function TSCDropDownList.UIAElements: TSCUIAElements;
begin
  // 프로바이더가 메인 스레드에서 호출한다(VCL 접근 안전). 값복사 스냅샷을 반환한다.
  Result := nil;
  if FSourceItems = nil then
  begin
    Exit;
  end;

  var LList := TList<TSCUIAElement>.Create;
  try
    var LRowH := RowHeightPx;
    var LTop := MulDiv(4, FCurrentPPI, 96);

    for var I := 0 to FSourceItems.Count - 1 do
    begin
      var LRowTop := LTop + I * LRowH - FScrollTop;
      var LTopLeft := ClientToScreen(Point(0, LRowTop));
      var LBotRight := ClientToScreen(Point(Width, LRowTop + LRowH));

      var LElement := Default(TSCUIAElement);
      LElement.Id := I;
      LElement.Role := urListItem;
      LElement.Name := SCUIACaptionName(FSourceItems[I].Caption);
      LElement.Value := '';
      LElement.Bounds := TRect.Create(LTopLeft.X, LTopLeft.Y, LBotRight.X, LBotRight.Y);
      LElement.Patterns := [upSelectionItem, upInvoke];
      LElement.Row := -1;
      LElement.Col := -1;
      LElement.Selected := (I = FCommittedIndex);
      LElement.Checked := FSourceItems[I].Checked;
      LElement.Enabled := FSourceItems[I].Enabled;
      LElement.Level := -1;
      LElement.Expandable := False;
      LElement.Expanded := False;
      LElement.ParentId := -1;

      LList.Add(LElement);
    end;

    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

procedure TSCDropDownList.UIAElementSelect(const AId: Integer);
begin
  if (FSourceItems = nil) or (AId < 0) or (AId >= FSourceItems.Count) then
  begin
    Exit;
  end;

  if not FSourceItems[AId].Enabled then
  begin
    Exit;
  end;

  // 항목 선택 = 확정(커밋 후 드롭다운 닫힘).
  FCommittedIndex := AId;
  DoCommit;
end;

procedure TSCDropDownList.UIAElementInvoke(const AId: Integer);
begin
  UIAElementSelect(AId);
end;

{$ENDREGION}

{$REGION 'TSCDropDownButton'}

function TSCDropDownButton.IsItemsStored: Boolean;
begin
  Result := Items.Count > 0;
end;

constructor TSCDropDownButton.Create(AOwner: TComponent);
begin
  inherited;

  FItems := TSCDropDownItems.Create(Self, TSCDropDownItem);
  FSelectedIndex := -1;
  FVisibleRows := 8;
  FAutoCaption := True;
end;

function TSCDropDownButton.NeedsMenu: Boolean;
begin
  for var I := 0 to FItems.Count - 1 do
  begin
    if FItems[I].Separator or FItems[I].HasChildren then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

procedure TSCDropDownButton.DropDown;
begin
  if NeedsMenu then
  begin
    ShowAsMenu;
  end
  else
  begin
    inherited;
  end;
end;

function TSCDropDownButton.MenuPick(AItem: TSCDropDownItem): TSCNotifyProc;
begin
  Result :=
    procedure(ASender: TObject)
    begin
      FMenuPicked := AItem;
    end;
end;

procedure TSCDropDownButton.ShowAsMenu;

  { 항목 나무를 메뉴 나무로 옮긴다 — 메뉴 엔진(SCBar.Popup)이 하위 메뉴·구분선·체크·비활성을 이미 그린다. }
  procedure Mirror(ASource: TSCDropDownItems; ATarget: TSCMenuItems; AHandlers: TComponent);
  begin
    for var I := 0 to ASource.Count - 1 do
    begin
      var LSrc := ASource[I];
      var LDst := ATarget.Add;

      if LSrc.Separator then
      begin
        LDst.Caption := '-';
        Continue;
      end;

      LDst.Caption := LSrc.Caption;
      LDst.IconName := LSrc.IconName;
      LDst.Enabled := LSrc.Enabled;
      LDst.Checked := LSrc.Checked;

      if LSrc.HasChildren then
      begin
        Mirror(LSrc.Items, LDst.Items, AHandlers);
      end
      else
      begin
        LDst.OnClick := SCEvent(AHandlers, MenuPick(LSrc));
      end;
    end;
  end;

begin
  if FDroppedDown then
  begin
    Exit;
  end;

  var LMenu := TSCMenuItems.Create(nil);
  { 항목에 건 람다의 주인 — 메뉴와 함께 풀어, 펼칠 때마다 어댑터가 이 버튼 아래 쌓이지 않게 한다. }
  var LHandlers := TComponent.Create(nil);
  var LPrevFlag := FAliveFlag;
  var LAlive := True;
  FAliveFlag := @LAlive;
  try
    Mirror(FItems, LMenu, LHandlers);
    FMenuPicked := nil;
    FDroppedDown := True;
    Invalidate;

    var LPt := ClientToScreen(Point(0, Height + 2));
    { 주의: 메뉴는 닫힐 때까지 돌아오지 않는다(모달). 그 사이 이 버튼이 풀릴 수 있어 생존 플래그를 본다. }
    ShowBarPopupItems(LMenu, LPt.X, LPt.Y, ZoomFactor);
  finally
    LMenu.Free;
    LHandlers.Free;

    if LAlive then
    begin
      FAliveFlag := LPrevFlag;
      FDroppedDown := False;
      FLastCloseTick := GetTickCount;
      Invalidate;
    end;
  end;

  if LAlive and Assigned(FMenuPicked) then
  begin
    var LPicked := FMenuPicked;
    FMenuPicked := nil;
    CommitItem(LPicked);
  end;
end;

procedure TSCDropDownButton.CommitItem(AItem: TSCDropDownItem);
begin
  FSelectedItem := AItem;

  { 최상위 인덱스 — 하위 메뉴의 줄이면 그 줄을 품은 최상위 항목까지 거슬러 오른다. }
  var LTop := AItem;
  while (LTop.Collection <> nil) and (LTop.Collection.Owner is TSCDropDownItem) do
  begin
    LTop := TSCDropDownItem(LTop.Collection.Owner);
  end;

  if LTop.Collection = FItems then
  begin
    FSelectedIndex := LTop.Index;
  end
  else
  begin
    FSelectedIndex := -1;
  end;

  if FAutoCaption and (AItem.Caption <> '') then
  begin
    Caption := AItem.Caption;
  end;

  Invalidate;

  if Assigned(FOnSelect) then
  begin
    FOnSelect(Self);
  end;
end;

destructor TSCDropDownButton.Destroy;
begin
  FItems.Free;

  inherited;
end;

procedure TSCDropDownButton.SetItems(AValue: TSCDropDownItems);
begin
  FItems.Assign(AValue);
end;

function TSCDropDownButton.CreateDropContent: TSCDropDownContent;
begin
  var LList := TSCDropDownList.Create(nil);
  LList.SourceItems := FItems;
  LList.VisibleRows := FVisibleRows;
  LList.Images := GetImages;   // 항목 ImageIndex 렌더용
  Result := LList;
end;

procedure TSCDropDownButton.DoContentCommit(AContent: TSCDropDownContent);
begin
  var LIdx := TSCDropDownList(AContent).CommittedIndex;

  if LIdx >= 0 then
  begin
    CommitItem(FItems[LIdx]);
  end;
end;

{$ENDREGION}

{$REGION 'TSCListColumn / TSCListColumns'}

procedure TSCListColumn.SetCaption(const AValue: string);
begin
  if FCaption <> AValue then
  begin
    FCaption := AValue;

    { 값만 바꾸고 끝내지 않는다 — 컬렉션의 Update 가 이 알림을 받아 다시 그린다. }
    Changed(True);
  end;
end;

procedure TSCListColumn.SetWidth(AValue: Integer);
begin
  if FWidth <> AValue then
  begin
    FWidth := AValue;

    { 값만 바꾸고 끝내지 않는다 — 컬렉션의 Update 가 이 알림을 받아 다시 그린다. }
    Changed(True);
  end;
end;

constructor TSCListColumn.Create(ACollection: TCollection);
begin
  inherited;

  FWidth := 100;
end;

function TSCListColumns.Add(const ACaption: string; AWidth: Integer): TSCListColumn;
begin
  Result := TSCListColumn(inherited Add);
  Result.FCaption := ACaption;
  Result.FWidth := AWidth;
end;

function TSCListColumns.GetItem(AIndex: Integer): TSCListColumn;
begin
  Result := TSCListColumn(inherited Items[AIndex]);
end;

{$ENDREGION}

{$REGION 'TSCListRow / TSCListRows'}

function TSCListRows.Add(const ACells: array of string): TSCListRow;
begin
  Result := TSCListRow(inherited Add);
  SetLength(Result.FCells, Length(ACells));
  for var I := 0 to High(ACells) do
  begin
    Result.FCells[I] := ACells[I];
  end;
end;

function TSCListRows.GetItem(AIndex: Integer): TSCListRow;
begin
  Result := TSCListRow(inherited Items[AIndex]);
end;

{$ENDREGION}

{$REGION 'TSCMultiColumnList'}

const
  CMCHeaderH = 26;
  CMCRowH    = 24;
  CMCPadH    = 8;

constructor TSCMultiColumnList.Create(AOwner: TComponent);
begin
  inherited;

  FCommittedRow := -1;   // -1=미커밋. 0 초기화 시 UIA Selected 가 행0을 항상 True 로 오보고
  FShowHeader := False;
  FVisibleRows := 8;
end;

function TSCMultiColumnList.HeaderHeightPx: Integer;
begin
  if not FShowHeader then
  begin
    Exit(0);
  end;

  Result := MulDiv(CMCHeaderH, FCurrentPPI, 96);
end;

function TSCMultiColumnList.RowHeightPx: Integer;
begin
  Result := MulDiv(CMCRowH, FCurrentPPI, 96);
end;

function TSCMultiColumnList.RowAt(AY: Integer): Integer;
begin
  if (FSourceRows = nil) or (RowHeightPx <= 0) then
  begin
    Exit(-1);
  end;

  if AY < HeaderHeightPx then
  begin
    Exit(-1);
  end;

  Result := (AY - HeaderHeightPx + FScrollTop) div RowHeightPx;

  if (Result < 0) or (Result >= FSourceRows.Count) then
  begin
    Result := -1;
  end;
end;

function TSCMultiColumnList.MaxScroll: Integer;
begin
  var LCount := 0;

  if FSourceRows <> nil then
  begin
    LCount := FSourceRows.Count;
  end;

  Result := LCount * RowHeightPx - (Height - HeaderHeightPx - MulDiv(4, FCurrentPPI, 96));

  if Result < 0 then
  begin
    Result := 0;
  end;
end;

function TSCMultiColumnList.PreferredSize: TSize;
begin
  var LW := MulDiv(CMCPadH, FCurrentPPI, 96) * 2;

  if FSourceColumns <> nil then
  begin
    for var I := 0 to FSourceColumns.Count - 1 do
    begin
      LW := LW + MulDiv(FSourceColumns[I].Width, FCurrentPPI, 96);
    end;
  end;

  var LCount := 0;

  if FSourceRows <> nil then
  begin
    LCount := FSourceRows.Count;
  end;

  var LShown := LCount;

  if (FVisibleRows > 0) and (LShown > FVisibleRows) then
  begin
    LShown := FVisibleRows;
  end;

  Result.cx := LW;
  Result.cy := HeaderHeightPx + LShown * RowHeightPx + MulDiv(4, FCurrentPPI, 96);
end;

function TSCMultiColumnList.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    FScrollTop := FScrollTop - SCWheelNotches(FWheelRem, AWheelDelta) * RowHeightPx;

    if FScrollTop < 0 then
    begin
      FScrollTop := 0;
    end;

    if FScrollTop > LMax then
    begin
      FScrollTop := LMax;
    end;

    Invalidate;
    Exit(True);
  end;

  Result := inherited DoMouseWheel(AShift, AWheelDelta, AMousePos);
end;

procedure TSCMultiColumnList.CMMouseLeave(var AMsg: TMessage);
begin

  if FScrollHover then
  begin
    FScrollHover := False;
    Invalidate;
  end;
  inherited;

  if FHoverRow >= 0 then
  begin
    FHoverRow := -1;
    ChangeHotPart(SCNoPart);
    Invalidate;
  end;
end;

procedure TSCMultiColumnList.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin

  { 스크롤바 띠 호버 — 공용 규격의 2단계(트랙+화살표) 전환 조건.
    다른 모든 컨트롤과 동일하게 동작해야 하므로 팝업도 예외를 두지 않는다.
    주의: 확장된 동안은 넓어진 띠로 잰다 — 얇은 띠로 재면 넓어진 쪽으로 옮기는 순간 접힌다. }
  var LBarW := TSCScrollBarRenderer.BarThickness(FCurrentPPI);
  if FScrollHover then
  begin
    LBarW := TSCScrollBarRenderer.ExpandedThickness(FCurrentPPI);
  end;

  var LOnBar := (MaxScroll > 0) and (AX >= Width - LBarW - MulDiv(2, FCurrentPPI, 96));
  if LOnBar <> FScrollHover then
  begin
    FScrollHover := LOnBar;
    Invalidate;
  end;
  inherited;

  var LRow := RowAt(AY);

  if LRow <> FHoverRow then
  begin
    FHoverRow := LRow;
    ChangeHotPart(LRow);   { 행 인덱스가 곧 부분 ID — "없음"인 -1 이 SCNoPart 와 맞는다 }
    Invalidate;
  end;
end;

procedure TSCMultiColumnList.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton = mbLeft then
  begin
    var LRow := RowAt(AY);

    if LRow >= 0 then
    begin
      FCommittedRow := LRow;
      DoCommit;
    end;
  end;
end;

procedure TSCMultiColumnList.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LStyle := ResolvedStyle(ssNormal);
  var LBg: TColor;
  SCResolveColor(LStyle.Bg, Theme('menu.bg'), LBg);
  D2D.Clear(LBg);
  var LBorderCol: TColor;
  SCResolveColor(LStyle.BorderColor, Theme('border'), LBorderCol);

  var LPad     := MulDiv(CMCPadH, FCurrentPPI, 96);
  var LHeaderH := HeaderHeightPx;
  var LRowH    := RowHeightPx;
  var LPadBot  := MulDiv(4, FCurrentPPI, 96);

  D2D.SetFont(Font.Name, Font.Size);

  { 헤더 — 고정(스크롤 영향 없음) }
  if FShowHeader then
  begin
    var LHeaderStyle := ResolvedPartStyle('header', ssNormal);
    var LHeaderFg: TColor;
    SCResolveColor(LHeaderStyle.Fg, Theme('text.secondary'), LHeaderFg);

    if FSourceColumns <> nil then
    begin
      var LX := LPad;

      for var C := 0 to FSourceColumns.Count - 1 do
      begin
        var LCW := MulDiv(FSourceColumns[C].Width, FCurrentPPI, 96);

        D2D.DrawTextRect(Rect(LX, 0, LX + LCW, LHeaderH), FSourceColumns[C].Caption,
          taLeftJustify, LHeaderFg);

        LX := LX + LCW;
      end;
    end;

    D2D.DrawHLine(0, Width, LHeaderH, LBorderCol);
  end;

  { 항목 색 — 루프 밖에서 1회만 해석(핫패스) }
  var LItemStyle := ResolvedPartStyle('item', ssNormal);
  var LItemFg: TColor;
  SCResolveColor(LItemStyle.Fg, Theme('menu.item.fg'), LItemFg);
  var LItemHoverStyle := ResolvedPartStyle('item', ssHover);
  var LHoverBg: TColor;
  SCResolveColor(LItemHoverStyle.Bg, Theme('menu.item.hover.bg'), LHoverBg);

  { 행 렌더링 — 헤더 아래 클립 영역, FScrollTop 오프셋 적용 }
  var LClipRect := Rect(0, LHeaderH, Width, Height - LPadBot);
  D2D.PushClip(LClipRect);

  if FSourceRows <> nil then
  begin
    for var R := 0 to FSourceRows.Count - 1 do
    begin
      var LRowTop  := LHeaderH + R * LRowH - FScrollTop;
      var LRowRect := Rect(0, LRowTop, Width, LRowTop + LRowH);

      { hover 배경은 진행률만큼 차오르고 빠진다. }
      var LHoverT := PartHoverAlpha(R);
      if LHoverT > 0.001 then
      begin
        D2D.FillRect(LRowRect, LHoverBg, LHoverT);
      end;

      var LRow := FSourceRows[R];
      var LX   := LPad;

      if FSourceColumns <> nil then
      begin
        for var C := 0 to FSourceColumns.Count - 1 do
        begin
          var LCW   := MulDiv(FSourceColumns[C].Width, FCurrentPPI, 96);
          var LCell := '';

          if C <= High(LRow.Cells) then
          begin
            LCell := LRow.Cells[C];
          end;

          D2D.DrawTextRect(Rect(LX, LRowTop, LX + LCW, LRowTop + LRowH), LCell,
            taLeftJustify, LItemFg);

          LX := LX + LCW;
        end;
      end;
    end;
  end;

  D2D.PopClip;

  { 스크롤바 — 헤더 아래부터, 행수 초과 시만. 공용 렌더러에 위임. }
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    var LSbPad  := MulDiv(2, FCurrentPPI, 96);
    var LSbView := Height - LHeaderH - LPadBot;
    var LSbW    := TSCScrollBarRenderer.BarThickness(FCurrentPPI);

    var LState := Default(TSCScrollBarState);
    LState.Orientation := sboVertical;
    LState.Bounds      := Rect(Width - LSbW - LSbPad, LHeaderH, Width - LSbPad, LHeaderH + LSbView);
    LState.ContentSize := LSbView + LMax;
    LState.ViewSize    := LSbView;
    LState.Offset      := FScrollTop;
    LState.PPI         := FCurrentPPI;
    LState.Expanded    := FScrollHover;
    LState.ShowArrows  := True;

    TSCScrollBarRenderer.Paint(D2D, LState);
  end;

  D2D.DrawRoundRectOutline(ClientRect, SCControlRadius(ThemeMetric('radius.lg', 8), FCurrentPPI), LBorderCol, 0.5);
end;

function TSCMultiColumnList.UIARole: TSCUIARole;
begin
  Result := urDataGrid;
end;

function TSCMultiColumnList.UIAElements: TSCUIAElements;
begin
  // 프로바이더가 메인 스레드에서 호출한다(VCL 접근 안전). 값복사 스냅샷을 반환한다.
  Result := nil;
  if FSourceRows = nil then
  begin
    Exit;
  end;

  var LList := TList<TSCUIAElement>.Create;
  try
    var LRowH := RowHeightPx;
    var LHeaderH := HeaderHeightPx;

    for var R := 0 to FSourceRows.Count - 1 do
    begin
      var LRowTop := LHeaderH + R * LRowH - FScrollTop;
      var LTopLeft := ClientToScreen(Point(0, LRowTop));
      var LBotRight := ClientToScreen(Point(Width, LRowTop + LRowH));

      var LRow := FSourceRows[R];

      // 행 요약 이름 = 비어있지 않은 셀을 구분자로 연결(스크린리더가 행 전체를 읽도록).
      var LName := '';
      for var C := 0 to High(LRow.Cells) do
      begin
        if LRow.Cells[C] = '' then
        begin
          Continue;
        end;

        if LName <> '' then
        begin
          LName := LName + ' | ';
        end;

        LName := LName + LRow.Cells[C];
      end;

      var LElement := Default(TSCUIAElement);
      LElement.Id := R;
      LElement.Role := urDataItem;
      LElement.Name := LName;
      LElement.Value := '';
      LElement.Bounds := TRect.Create(LTopLeft.X, LTopLeft.Y, LBotRight.X, LBotRight.Y);
      LElement.Patterns := [upSelectionItem, upInvoke];
      LElement.Row := R;
      LElement.Col := -1;
      LElement.Selected := (R = FCommittedRow);
      LElement.Enabled := True;
      LElement.Level := -1;
      LElement.Expandable := False;
      LElement.Expanded := False;
      LElement.ParentId := -1;

      LList.Add(LElement);
    end;

    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

procedure TSCMultiColumnList.UIAElementSelect(const AId: Integer);
begin
  if (FSourceRows = nil) or (AId < 0) or (AId >= FSourceRows.Count) then
  begin
    Exit;
  end;

  // 행 선택 = 확정(커밋 후 드롭다운 닫힘).
  FCommittedRow := AId;
  DoCommit;
end;

procedure TSCMultiColumnList.UIAElementInvoke(const AId: Integer);
begin
  UIAElementSelect(AId);
end;

{$ENDREGION}

{$REGION 'TSCListButton'}

function TSCListButton.IsRowsStored: Boolean;
begin
  Result := Rows.Count > 0;
end;

function TSCListButton.IsColumnsStored: Boolean;
begin
  Result := Columns.Count > 0;
end;

procedure TSCListButton.SetShowHeader(AValue: Boolean);
begin
  if FShowHeader <> AValue then
  begin
    FShowHeader := AValue;
    Invalidate;   { 값만 바꾸고 끝내지 않는다 — 코드로 바꿔도 화면이 그대로이던 자리 }
  end;
end;

constructor TSCListButton.Create(AOwner: TComponent);
begin
  inherited;

  FColumns := TSCListColumns.Create(Self, TSCListColumn);
  FRows := TSCListRows.Create(Self, TSCListRow);
  FSelectedRow := -1;
  FShowHeader := False;
  FVisibleRows := 8;
end;

destructor TSCListButton.Destroy;
begin
  FRows.Free;
  FColumns.Free;

  inherited;
end;

procedure TSCListButton.SetColumns(AValue: TSCListColumns);
begin
  FColumns.Assign(AValue);
end;

procedure TSCListButton.SetRows(AValue: TSCListRows);
begin
  FRows.Assign(AValue);
end;

function TSCListButton.CreateDropContent: TSCDropDownContent;
begin
  var LList := TSCMultiColumnList.Create(nil);
  LList.SourceColumns := FColumns;
  LList.SourceRows := FRows;
  LList.ShowHeader := FShowHeader;
  LList.VisibleRows := FVisibleRows;
  Result := LList;
end;

procedure TSCListButton.DoContentCommit(AContent: TSCDropDownContent);
begin
  var LRow := TSCMultiColumnList(AContent).CommittedRow;

  if LRow >= 0 then
  begin
    FSelectedRow := LRow;

    if (LRow <= FRows.Count - 1) and (Length(FRows[LRow].Cells) > 0) then
    begin
      Caption := FRows[LRow].Cells[0];
    end;

    Invalidate;

    if Assigned(FOnSelect) then
    begin
      FOnSelect(Self);
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCTreeDropContent'}

constructor TSCTreeDropContent.CreateHosting(ATree: TSCTreeView);
begin
  inherited Create(nil);

  FTree := ATree;

  if FTree <> nil then
  begin
    FTree.Parent := Self;
    FTree.Align := alClient;
    FTree.AlignWithMargins := True;
    FTree.OnNodeDblClick := TreeNodeDblClick;
    FTree.BuildFlatList;
    FTree.Invalidate;
  end;
end;

destructor TSCTreeDropContent.Destroy;
begin
  // 트리는 버튼 소유 — 콘텐츠와 함께 free 되지 않도록 분리
  if FTree <> nil then
  begin
    FTree.OnNodeDblClick := nil;
    FTree.Parent := nil;
  end;

  inherited;
end;

function TSCTreeDropContent.PreferredSize: TSize;
begin
  Result.cx := MulDiv(240, FCurrentPPI, 96);
  Result.cy := MulDiv(300, FCurrentPPI, 96);
end;

procedure TSCTreeDropContent.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LStyle := ResolvedStyle(ssNormal);
  var LBg: TColor;
  SCResolveColor(LStyle.Bg, Theme('menu.bg'), LBg);
  D2D.Clear(LBg);
  var LBorderCol: TColor;
  SCResolveColor(LStyle.BorderColor, Theme('border'), LBorderCol);
  D2D.DrawRoundRectOutline(ClientRect, SCControlRadius(ThemeMetric('radius.lg', 8), FCurrentPPI), LBorderCol, 0.5);
end;

procedure TSCTreeDropContent.TreeNodeDblClick(ANode: TSCTreeNode);
begin
  FCommittedNode := ANode;
  DoCommit;
end;

function TSCTreeDropContent.UIARole: TSCUIARole;
begin
  Result := urTree;
end;

function TSCTreeDropContent.UIAElements: TSCUIAElements;
var
  LAcc: ISCAccessible;
begin
  // 트리 계층(Level/Expandable/Expanded/ParentId)은 FTree 의 ISCAccessible 이 이미 계산한다.
  Result := nil;
  if (FTree <> nil) and Supports(FTree, ISCAccessible, LAcc) then
  begin
    Result := LAcc.UIAElements;
  end;
end;

procedure TSCTreeDropContent.UIAElementSelect(const AId: Integer);
var
  LAcc: ISCAccessible;
begin
  if (FTree <> nil) and Supports(FTree, ISCAccessible, LAcc) then
  begin
    LAcc.UIAElementSelect(AId);
  end;
end;

procedure TSCTreeDropContent.UIAElementInvoke(const AId: Integer);
var
  LAcc: ISCAccessible;
begin
  if (FTree <> nil) and Supports(FTree, ISCAccessible, LAcc) then
  begin
    LAcc.UIAElementInvoke(AId);
  end;
end;

procedure TSCTreeDropContent.UIAElementExpand(const AId: Integer; AExpand: Boolean);
var
  LAcc: ISCAccessible;
begin
  if (FTree <> nil) and Supports(FTree, ISCAccessible, LAcc) then
  begin
    LAcc.UIAElementExpand(AId, AExpand);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDropDownTreeViewButton'}

constructor TSCDropDownTreeViewButton.Create(AOwner: TComponent);
begin
  inherited;

  FTree := TSCTreeView.Create(Self);
end;

destructor TSCDropDownTreeViewButton.Destroy;
begin
  // FTree 는 Owner=Self 라 inherited 가 해제. 명시 free 불필요.
  inherited;
end;

function TSCDropDownTreeViewButton.CreateDropContent: TSCDropDownContent;
begin
  Result := TSCTreeDropContent.CreateHosting(FTree);
end;

procedure TSCDropDownTreeViewButton.DoContentCommit(AContent: TSCDropDownContent);
begin
  FSelectedNode := TSCTreeDropContent(AContent).CommittedNode;

  if FSelectedNode <> nil then
  begin
    Caption := FSelectedNode.Text;
    Invalidate;

    if Assigned(FOnSelect) then
    begin
      FOnSelect(Self);
    end;
  end;
end;

function TSCDropDownTreeViewButton.GetRootNodes: TSCTreeNodes;
begin
  Result := FTree.RootNodes;
end;

{$ENDREGION}

{$REGION 'TSCCheckDropList'}

const
  CCkRowH    = 26;
  CCkPadH    = 8;
  CCkBoxSz   = 14;
  CCkFooterH = 34;   // 푸터(전체선택/전체해제) 논리 높이(96DPI 기준)
  CCkFooterPad = 6;  // 푸터 좌우/버튼 간 여백
  CCkFooterBtnPad = 5;  // 푸터 버튼 상하 여백

constructor TSCCheckDropList.Create(AOwner: TComponent);
begin
  inherited;

  FFooterHover := -1;
  FHoverIndex := -1;
  FVisibleRows := 8;
end;

function TSCCheckDropList.RowHeightPx: Integer;
begin
  Result := MulDiv(CCkRowH, FCurrentPPI, 96);
end;

function TSCCheckDropList.FooterHeightPx: Integer;
begin
  Result := MulDiv(CCkFooterH, FCurrentPPI, 96);
end;

function TSCCheckDropList.ListViewBottom: Integer;
begin
  { 스크롤되는 리스트 영역의 하단 경계 — 그 아래는 고정 푸터 }
  Result := Height - FooterHeightPx;
end;

function TSCCheckDropList.FooterButtonAt(AX, AY: Integer): Integer;
begin
  { 0 = 전체선택, 1 = 전체해제, -1 = 푸터 버튼 영역 아님 }
  Result := -1;

  if AY < ListViewBottom then
  begin
    Exit;
  end;

  var LPad := MulDiv(CCkFooterPad, FCurrentPPI, 96);
  var LBtnW := (Width - 2 * LPad - LPad) div 2;

  if (AX >= LPad) and (AX < LPad + LBtnW) then
  begin
    Result := 0;
  end
  else
  if (AX >= LPad + LBtnW + LPad) and (AX <= Width - LPad) then
  begin
    Result := 1;
  end;
end;

procedure TSCCheckDropList.SetAllChecked(AValue: Boolean);
begin
  if FSourceItems = nil then
  begin
    Exit;
  end;

  var LChanged := False;

  for var I := 0 to FSourceItems.Count - 1 do
  begin
    if FSourceItems[I].Enabled and (FSourceItems[I].Checked <> AValue) then
    begin
      FSourceItems[I].Checked := AValue;
      LChanged := True;
    end;
  end;

  if LChanged then
  begin
    Invalidate;
    DoPreview;
  end;
end;

function TSCCheckDropList.IndexAt(AY: Integer): Integer;
begin
  if (FSourceItems = nil) or (RowHeightPx <= 0) then
  begin
    Exit(-1);
  end;

  Result := (AY + FScrollTop) div RowHeightPx;

  if (Result < 0) or (Result >= FSourceItems.Count) then
  begin
    Result := -1;
  end;
end;

function TSCCheckDropList.MaxScroll: Integer;
begin
  var LCount := 0;

  if FSourceItems <> nil then
  begin
    LCount := FSourceItems.Count;
  end;

  { 뷰포트 높이 = ListViewBottom - 상단 패딩(4). 푸터 높이는 ListViewBottom 에 이미 반영됨. }
  Result := LCount * RowHeightPx - (ListViewBottom - MulDiv(4, FCurrentPPI, 96));

  if Result < 0 then
  begin
    Result := 0;
  end;
end;

function TSCCheckDropList.PreferredSize: TSize;
begin
  Result.cx := MulDiv(180, FCurrentPPI, 96);

  var LCount := 0;

  if FSourceItems <> nil then
  begin
    LCount := FSourceItems.Count;
  end;

  var LShown := LCount;

  if (FVisibleRows > 0) and (LShown > FVisibleRows) then
  begin
    LShown := FVisibleRows;
  end;

  { 행 영역 + 상하 패딩 + 고정 푸터 }
  Result.cy := LShown * RowHeightPx + MulDiv(8, FCurrentPPI, 96) + FooterHeightPx;
end;

function TSCCheckDropList.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    FScrollTop := FScrollTop - SCWheelNotches(FWheelRem, AWheelDelta) * RowHeightPx;

    if FScrollTop < 0 then
    begin
      FScrollTop := 0;
    end;

    if FScrollTop > LMax then
    begin
      FScrollTop := LMax;
    end;

    Invalidate;
    Exit(True);
  end;

  Result := inherited DoMouseWheel(AShift, AWheelDelta, AMousePos);
end;

procedure TSCCheckDropList.CMMouseLeave(var AMsg: TMessage);
begin

  if FScrollHover then
  begin
    FScrollHover := False;
    Invalidate;
  end;
  inherited;

  if (FHoverIndex >= 0) or (FFooterHover >= 0) then
  begin
    FHoverIndex := -1;
    FFooterHover := -1;
    ChangeHotPart(SCNoPart);
    Invalidate;
  end;
end;

procedure TSCCheckDropList.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin

  { 스크롤바 띠 호버 — 공용 규격의 2단계(트랙+화살표) 전환 조건.
    다른 모든 컨트롤과 동일하게 동작해야 하므로 팝업도 예외를 두지 않는다.
    주의: 확장된 동안은 넓어진 띠로 잰다 — 얇은 띠로 재면 넓어진 쪽으로 옮기는 순간 접힌다. }
  var LBarW := TSCScrollBarRenderer.BarThickness(FCurrentPPI);
  if FScrollHover then
  begin
    LBarW := TSCScrollBarRenderer.ExpandedThickness(FCurrentPPI);
  end;

  var LOnBar := (MaxScroll > 0) and (AX >= Width - LBarW - MulDiv(2, FCurrentPPI, 96));
  if LOnBar <> FScrollHover then
  begin
    FScrollHover := LOnBar;
    Invalidate;
  end;
  inherited;

  var LNeedInvalidate := False;

  var LFooterBtn := FooterButtonAt(AX, AY);

  if LFooterBtn <> FFooterHover then
  begin
    FFooterHover := LFooterBtn;
    LNeedInvalidate := True;
  end;

  { 푸터 영역 위에서는 행 호버 해제 }
  var LIdx := -1;

  if AY < ListViewBottom then
  begin
    LIdx := IndexAt(AY);
  end;

  if LIdx <> FHoverIndex then
  begin
    FHoverIndex := LIdx;
    ChangeHotPart(LIdx);   { 항목 인덱스가 곧 부분 ID — "없음"인 -1 이 SCNoPart 와 맞는다 }
    LNeedInvalidate := True;
  end;

  if LNeedInvalidate then
  begin
    Invalidate;
  end;
end;

procedure TSCCheckDropList.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
  begin
    Exit;
  end;

  { 푸터 버튼 우선 처리 — 전체선택/전체해제 }
  var LFooterBtn := FooterButtonAt(AX, AY);

  if LFooterBtn = 0 then
  begin
    SetAllChecked(True);
    Exit;
  end;

  if LFooterBtn = 1 then
  begin
    SetAllChecked(False);
    Exit;
  end;

  { 리스트 영역 행 토글 (푸터 영역 제외) }
  if AY < ListViewBottom then
  begin
    var LIdx := IndexAt(AY);

    if (LIdx >= 0) and FSourceItems[LIdx].Enabled then
    begin
      FSourceItems[LIdx].Checked := not FSourceItems[LIdx].Checked;
      Invalidate;
      DoPreview;
    end;
  end;
end;

procedure TSCCheckDropList.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var LStyle := ResolvedStyle(ssNormal);
  var LBg: TColor;
  SCResolveColor(LStyle.Bg, Theme('menu.bg'), LBg);
  D2D.Clear(LBg);

  var LRowH := RowHeightPx;
  var LPad  := MulDiv(CCkPadH, FCurrentPPI, 96);
  var LBox  := MulDiv(CCkBoxSz, FCurrentPPI, 96);
  var LTop  := MulDiv(4, FCurrentPPI, 96);

  D2D.SetFont(Font.Name, Font.Size);

  { 항목 색 — 루프 밖에서 상태당 1회만 해석(핫패스) }
  var LItemStyle := ResolvedPartStyle('item', ssNormal);
  var LFgNormal: TColor;
  SCResolveColor(LItemStyle.Fg, Theme('menu.item.fg'), LFgNormal);
  var LItemDisabledStyle := ResolvedPartStyle('item', ssDisabled);
  var LFgDisabled: TColor;
  SCResolveColor(LItemDisabledStyle.Fg, Theme('menu.item.disabled.fg'), LFgDisabled);
  var LItemHoverStyle := ResolvedPartStyle('item', ssHover);
  var LHoverBg: TColor;
  SCResolveColor(LItemHoverStyle.Bg, Theme('menu.item.hover.bg'), LHoverBg);

  if FSourceItems <> nil then
  begin
    D2D.PushClip(Rect(0, LTop, Width, ListViewBottom));

    for var I := 0 to FSourceItems.Count - 1 do
    begin
      var LItem    := FSourceItems[I];
      var LRowTop  := LTop + I * LRowH - FScrollTop;
      var LRowRect := Rect(0, LRowTop, Width, LRowTop + LRowH);

      { hover 배경은 진행률만큼 차오르고 빠진다. }
      if LItem.Enabled then
      begin
        var LHoverT := PartHoverAlpha(I);
        if LHoverT > 0.001 then
        begin
          D2D.FillRect(LRowRect, LHoverBg, LHoverT);
        end;
      end;

      var LFg := LFgNormal;

      if not LItem.Enabled then
      begin
        LFg := LFgDisabled;
      end;

      { 체크박스 글리프 }
      var LBoxY    := LRowTop + (LRowH - LBox) div 2;
      var LBoxRect := Rect(LPad, LBoxY, LPad + LBox, LBoxY + LBox);

      if LItem.Checked then
      begin
        D2D.FillRoundRect(LBoxRect, MulDiv(2, FCurrentPPI, 96), Theme('accent'));
        D2D.DrawLine(LBoxRect.Left + MulDiv(3, FCurrentPPI, 96), LBoxY + LBox div 2,
          LBoxRect.Left + MulDiv(6, FCurrentPPI, 96), LBoxRect.Bottom - MulDiv(3, FCurrentPPI, 96),
          $FFFFFF, 1.0, 1.5);
        D2D.DrawLine(LBoxRect.Left + MulDiv(6, FCurrentPPI, 96), LBoxRect.Bottom - MulDiv(3, FCurrentPPI, 96),
          LBoxRect.Right - MulDiv(2, FCurrentPPI, 96), LBoxY + MulDiv(3, FCurrentPPI, 96),
          $FFFFFF, 1.0, 1.5);
      end
      else
      begin
        D2D.DrawRoundRectOutline(LBoxRect, MulDiv(2, FCurrentPPI, 96), Theme('border'), 0.8);
      end;

      { 캡션 }
      var LTextX := LPad + LBox + MulDiv(8, FCurrentPPI, 96);
      D2D.DrawTextRect(Rect(LTextX, LRowTop, Width - LPad, LRowTop + LRowH), LItem.Caption, taLeftJustify, LFg);
    end;

    D2D.PopClip;
  end;

  { 스크롤바 — 뷰포트(푸터 위쪽)에만 표시. 공용 렌더러에 위임. }
  var LMax := MaxScroll;

  if LMax > 0 then
  begin
    var LSbPad  := MulDiv(2, FCurrentPPI, 96);
    var LSbView := ListViewBottom - LTop;
    var LSbW    := TSCScrollBarRenderer.BarThickness(FCurrentPPI);

    var LState := Default(TSCScrollBarState);
    LState.Orientation := sboVertical;
    LState.Bounds      := Rect(Width - LSbW - LSbPad, LTop, Width - LSbPad, LTop + LSbView);
    LState.ContentSize := LSbView + LMax;
    LState.ViewSize    := LSbView;
    LState.Offset      := FScrollTop;
    LState.PPI         := FCurrentPPI;
    LState.Expanded    := FScrollHover;
    LState.ShowArrows  := True;

    TSCScrollBarRenderer.Paint(D2D, LState);
  end;

  { 고정 푸터 — 전체선택 / 전체해제 (스크롤 영향 없음) }
  var LFooterTop := ListViewBottom;

  { 상단 구분선 }
  D2D.DrawLine(0, LFooterTop, Width, LFooterTop, Theme('border'), 1.0, 1.0);

  var LFPad   := MulDiv(CCkFooterPad, FCurrentPPI, 96);
  var LBPad   := MulDiv(CCkFooterBtnPad, FCurrentPPI, 96);
  var LBtnW   := (Width - 2 * LFPad - LFPad) div 2;
  var LBtnTop := LFooterTop + LBPad;
  var LBtnBot := Height - LBPad;
  var LRadius := MulDiv(4, FCurrentPPI, 96);

  var LBtnCaptions: array[0..1] of string;
  LBtnCaptions[0] := SLang('dropdown.selectall');
  LBtnCaptions[1] := SLang('dropdown.deselectall');

  for var I := 0 to 1 do
  begin
    var LBtnLeft := LFPad + I * (LBtnW + LFPad);
    var LBtnRect := Rect(LBtnLeft, LBtnTop, LBtnLeft + LBtnW, LBtnBot);

    var LBtnBg := Theme('button.bg');

    if FFooterHover = I then
    begin
      LBtnBg := Theme('button.hover');
    end;

    D2D.FillRoundRect(LBtnRect, LRadius, LBtnBg);
    D2D.DrawRoundRectOutline(LBtnRect, LRadius, Theme('border'), 0.8);
    D2D.DrawTextRect(LBtnRect, LBtnCaptions[I], taCenter, Theme('button.fg'));
  end;

  var LOuterBorder: TColor;
  SCResolveColor(LStyle.BorderColor, Theme('border'), LOuterBorder);
  D2D.DrawRoundRectOutline(ClientRect, SCControlRadius(ThemeMetric('radius.lg', 8), FCurrentPPI), LOuterBorder, 0.5);
end;

function TSCCheckDropList.UIAElements: TSCUIAElements;
begin
  // 프로바이더가 메인 스레드에서 호출한다(VCL 접근 안전). 값복사 스냅샷을 반환한다.
  // 고정 푸터(전체선택/전체해제)는 항목이 아니므로 노출하지 않는다.
  Result := nil;
  if FSourceItems = nil then
  begin
    Exit;
  end;

  var LList := TList<TSCUIAElement>.Create;
  try
    var LRowH := RowHeightPx;
    var LTop := MulDiv(4, FCurrentPPI, 96);

    for var I := 0 to FSourceItems.Count - 1 do
    begin
      var LRowTop := LTop + I * LRowH - FScrollTop;
      var LTopLeft := ClientToScreen(Point(0, LRowTop));
      var LBotRight := ClientToScreen(Point(Width, LRowTop + LRowH));

      var LElement := Default(TSCUIAElement);
      LElement.Id := I;
      LElement.Role := urListItem;
      LElement.Name := SCUIACaptionName(FSourceItems[I].Caption);
      LElement.Value := '';
      LElement.Bounds := TRect.Create(LTopLeft.X, LTopLeft.Y, LBotRight.X, LBotRight.Y);
      LElement.Patterns := [upSelectionItem, upToggle, upInvoke];
      LElement.Row := -1;
      LElement.Col := -1;
      LElement.Selected := False;
      LElement.Checked := FSourceItems[I].Checked;
      LElement.Enabled := FSourceItems[I].Enabled;
      LElement.Level := -1;
      LElement.Expandable := False;
      LElement.Expanded := False;
      LElement.ParentId := -1;

      LList.Add(LElement);
    end;

    Result := LList.ToArray;
  finally
    LList.Free;
  end;
end;

procedure TSCCheckDropList.UIAElementToggle(const AId: Integer);
begin
  if (FSourceItems = nil) or (AId < 0) or (AId >= FSourceItems.Count) then
  begin
    Exit;
  end;

  if not FSourceItems[AId].Enabled then
  begin
    Exit;
  end;

  // 항목 활성화/토글 = 체크 전환(라이브 미리보기, 드롭다운은 닫지 않음).
  FSourceItems[AId].Checked := not FSourceItems[AId].Checked;
  Invalidate;
  DoPreview;
end;

procedure TSCCheckDropList.UIAElementInvoke(const AId: Integer);
begin
  UIAElementToggle(AId);
end;

{$ENDREGION}

{$REGION 'TSCDropDownCheckBoxButton'}

function TSCDropDownCheckBoxButton.IsItemsStored: Boolean;
begin
  Result := Items.Count > 0;
end;

constructor TSCDropDownCheckBoxButton.Create(AOwner: TComponent);
begin
  inherited;

  FItems := TSCDropDownItems.Create(Self, TSCDropDownItem);
  FVisibleRows := 8;
end;

destructor TSCDropDownCheckBoxButton.Destroy;
begin
  FItems.Free;

  inherited;
end;

procedure TSCDropDownCheckBoxButton.SetItems(AValue: TSCDropDownItems);
begin
  FItems.Assign(AValue);
end;

function TSCDropDownCheckBoxButton.CheckedCaptions: TArray<string>;
begin
  SetLength(Result, 0);

  for var I := 0 to FItems.Count - 1 do
  begin
    if FItems[I].Checked then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FItems[I].Caption;
    end;
  end;
end;

function TSCDropDownCheckBoxButton.CheckedCount: Integer;
begin
  Result := 0;

  for var I := 0 to FItems.Count - 1 do
  begin
    if FItems[I].Checked then
    begin
      Inc(Result);
    end;
  end;
end;

function TSCDropDownCheckBoxButton.CreateDropContent: TSCDropDownContent;
begin
  var LList := TSCCheckDropList.Create(nil);
  LList.SourceItems := FItems;
  LList.VisibleRows := FVisibleRows;
  Result := LList;
end;

procedure TSCDropDownCheckBoxButton.DoContentPreview(AContent: TSCDropDownContent);
begin
  Invalidate;

  if Assigned(FOnCheckChange) then
  begin
    FOnCheckChange(Self);
  end;
end;

{$ENDREGION}

end.
