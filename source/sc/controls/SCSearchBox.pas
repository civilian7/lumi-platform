/// <summary>
///   웹 스타일 검색 입력 컨트롤. 비활성 시 placeholder, 클릭 시 편집 활성화.
/// </summary>
unit SCSearchBox;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  System.SysUtils,
  System.Types,
  System.Classes,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  SCBase,
  SCEdit,
  SCDirect2D,
  SCStyle,
  SCLang,
  SCLog,
  SCSearchHistory,
  SCSearchSuggest,
  SCSvg,
  SCTheme,
  SCUIAProvider,
  SCColor;
{$ENDREGION}

type
  /// <summary>검색어 하나를 전달하는 이벤트.</summary>
  TSCSearchTextEvent = procedure(ASender: TObject; const AText: string) of object;

  /// <summary>입력한 접두어에 맞는 후보를 <paramref name="AItems"/> 에 채워 넣는 이벤트.</summary>
  TSCSearchSuggestEvent = procedure(ASender: TObject; const APrefix: string;
    AItems: TStrings) of object;

  /// <summary><see cref="TSCSearchTextEvent"/> 와 같은 인자의 익명 메서드 — <see cref="SCEvent"/> 로 건다.</summary>
  TSCSearchTextProc = reference to procedure(ASender: TObject; const AText: string);

  /// <summary><see cref="TSCSearchSuggestEvent"/> 와 같은 인자의 익명 메서드 — <see cref="SCEvent"/> 로 건다.</summary>
  TSCSearchSuggestProc = reference to procedure(ASender: TObject; const APrefix: string;
    AItems: TStrings);

  /// <summary>
  ///   검색 입력 상자. 자동완성·히스토리·확장 애니메이션을 갖춘 한 줄 편집기입니다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCSearchBox = class(TSCCustomControl, ISCAccessible)
  private
    FBorderStyle: TSCBorderStyle;  // 외곽선 스타일(기본 sbsSolid)
    { UIA 값 변경 통지의 직전 값 — 같은 값을 되풀이해 보내지 않기 위한 기준선. }
    FUIAValueLast: string;
    FFillOnFocusOnly: Boolean;     // True=포커스일 때만 배경 채움(기본 True)
    FBackColor: TColor;            // clNone=테마색
    FIconAtRight: Boolean;
    FDebounceTimer: TTimer;
    FEdit: TSCEdit;
    FEditing: Boolean;
    FEscClears: Boolean;
    FExpandWidth: Integer;
    FFocusTimer: TTimer;
    /// <summary>마우스가 이 컨트롤 안에 있는지 — <b>호버 테두리</b>에 쓴다.</summary>
    /// <remarks>
    ///   주의: <c>CM_MOUSEENTER</c>·<c>CM_MOUSELEAVE</c> 로만 갱신한다. 내부에 늘 떠 있는 자식이
    ///   없으므로(편집칸은 편집 중에만 보이고, 그때는 <c>ssFocus</c> 가 이긴다) 부모가
    ///   받는 enter/leave 가 그대로 맞는다.
    /// </remarks>
    FMouseInside: Boolean;
    FHoverClear: Boolean;
    FHoverDrop: Boolean;
    FSearchWhileComposing: Boolean;
    FSuppressChange: Boolean;   // SetText 프로그램적 설정 중 OnTextChanged 억제
    FPlaceholder: string;
    FPlaceholderKey: string;
    FAutoComplete: Boolean;
    FHistoryId: string;
    FMaxSuggestions: Integer;
    FSuggestions: TStringList;
    FSuggestView: TSCSuggestView;   // lazy — 자동완성을 실제로 쓸 때만 만든다
    FOnActivate: TNotifyEvent;
    FOnDeactivate: TNotifyEvent;
    FOnGetSuggestions: TSCSearchSuggestEvent;
    FOnKeyDown: TKeyEvent;
    FOnSearch: TSCSearchTextEvent;
    FOnTextChanged: TSCSearchTextEvent;

    function  ClearBtnRect: TRect;
    /// <summary>히스토리 펼침 단추(▾)의 자리 — 오른쪽 끝. 단추가 없으면 빈 사각형.</summary>
    function  DropBtnRect: TRect;
    /// <summary>히스토리를 쓰는 상자(HistoryId + AutoComplete)만 펼침 단추를 둔다.</summary>
    function  HasDropButton: Boolean;
    function  CollectSuggestions(const APrefix: string): TArray<string>;
    procedure DoDebounceTimer(Sender: TObject);
    procedure DoEditChange(Sender: TObject);
    /// <summary>IME 조합 중 글자가 바뀔 때 — 자동완성 후보·강조만 갱신한다.</summary>
    procedure DoEditCompositionChange(Sender: TObject);
    procedure DoEditExit(Sender: TObject);
    procedure DoEditKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    procedure DoEditKeyPress(Sender: TObject; var AKey: Char);
    procedure DoFocusCheck(Sender: TObject);
    procedure DoSuggestFooter(ASender: TObject);
    procedure DoSuggestPick(ASender: TObject; const AText: string);
    function  HasText: Boolean;
    procedure HideSuggest;
    function  HistoryFooterText: string;
    procedure LayoutEdit;
    function  SuggestView: TSCSuggestView;
    procedure SetBorderStyle(const AValue: TSCBorderStyle);
    procedure SetFillOnFocusOnly(const AValue: Boolean);
    procedure SetBackColor(const AValue: TColor);
    procedure SetIconAtRight(const AValue: Boolean);
    procedure SetEditing(AValue: Boolean);
    procedure SetSuggestions(const AValue: TStringList);
    /// <summary>빈 칸에서 — 히스토리 전체를 최근 순으로 펼친다(맨 아래 「검색 기록 지우기」).</summary>
    procedure ShowHistory;
    procedure UpdateSuggest;
    { 키가 있으면 안내 글은 키에서 다시 읽으므로 .dfm 에 쓰지 않는다 — 화면 문구가 실리고 언어를 따라가지 않는다. }
    function  IsPlaceholderKeyStored: Boolean;
    function  IsPlaceholderStored: Boolean;
  protected
    /// <summary>탭으로 들어오면 편집 모드를 열고 내부 편집칸에 포커스를 넘긴다.</summary>
    procedure DoEnter; override;
    { 이벤트 디스패처 — 메서드 포인터판 먼저, 익명판 나중에 부른다(SCEvents 규약). }
    procedure DoActivate; virtual;
    procedure DoDeactivate; virtual;
    procedure DoGetSuggestions(const APrefix: string; AItems: TStrings); virtual;
    procedure DoSearch(const AText: string); virtual;
    procedure DoTextChanged(const AText: string); virtual;
    procedure ApplyDensity(ADensity: TSCDensity); override;
    procedure Click; override;
    procedure CMMouseEnter(var AMsg: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
    procedure Resize; override;
    procedure ThemeChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    // ISCAccessible — 검색어 입력(Value=검색 텍스트).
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

    /// <summary>
    ///   편집 모드를 활성화합니다 (F11 등에서 호출).
    /// </summary>
    procedure Activate;
    /// <summary>언어가 바뀔 때 <c>PlaceholderKey</c> 로 안내문을 다시 읽습니다.</summary>
    procedure ApplyLanguage; override;
    /// <summary>
    ///   검색 텍스트를 초기화하고 편집 모드를 종료합니다.
    /// </summary>
    procedure Clear;
    /// <summary>
    ///   검색 텍스트를 설정합니다 (OnTextChanged 발생하지 않음).
    /// </summary>
    procedure SetText(const AValue: string);
    /// <summary>
    ///   현재 검색 텍스트
    /// </summary>
    function Text: string;

    /// <summary>
    ///   현재 검색어를 <b>확정</b>합니다 — 히스토리에 기록하고 <see cref="OnSearch"/> 를 발생시킵니다.
    ///   Enter 키가 이 동작을 합니다(제안 목록에서 항목을 고르는 중이 아닐 때).
    /// </summary>
    /// <remarks>
    ///   <see cref="HistoryId"/> 가 비어 있으면 기록은 건너뛰고 <see cref="OnSearch"/> 만 발생합니다.
    ///   빈 검색어는 아무 일도 하지 않습니다.
    /// </remarks>
    procedure CommitSearch;

    /// <summary>
    ///   편집 중 여부
    /// </summary>
    property Editing: Boolean read FEditing;

    /// <summary>자리표시 문구. <see cref="Placeholder"/> 와 같은 값입니다.</summary>
    /// <remarks>주의: 에디트 계열은 VCL 표준 이름 <c>TextHint</c> 로 같은 것을 내놓습니다 —
    ///   형제끼리 이름이 갈리면 코드를 옮길 때 걸립니다. <c>.dfm</c> 호환을 위해 published 는
    ///   <c>Placeholder</c> 하나만 두고 이 별칭은 코드 전용입니다.</remarks>
    property TextHint: string read FPlaceholder write FPlaceholder;

  published
    /// <summary>
    ///   자동완성 사용 여부(기본 False). 켜면 입력할 때마다 히스토리·<see cref="Suggestions"/>·
    ///   <see cref="OnGetSuggestions"/> 에서 후보를 모아 아래에 드롭다운으로 보여 줍니다.
    /// </summary>
    /// <remarks>
    ///   주의: 기본값이 False 라 기존 코드의 동작은 달라지지 않습니다.
    ///   드롭다운은 <b>포커스를 빼앗지 않으므로</b> 목록이 떠 있어도 계속 타이핑할 수 있습니다.
    /// </remarks>
    property AutoComplete: Boolean read FAutoComplete write FAutoComplete default False;
    /// <summary>
    ///   히스토리 그룹 Id. <b>같은 Id 를 쓰는 검색 상자끼리 히스토리를 공유</b>합니다
    ///   (<see cref="TSCSearchHistory"/>). 비우면(기본) 히스토리를 쓰지 않습니다.
    /// </summary>
    property HistoryId: string read FHistoryId write FHistoryId;
    /// <summary>드롭다운에 표시할 최대 후보 수(기본 10).</summary>
    property MaxSuggestions: Integer read FMaxSuggestions write FMaxSuggestions default 10;
    /// <summary>
    ///   정적 후보 목록. 히스토리와 함께 접두어 일치로 걸러집니다(히스토리가 먼저 옵니다).
    /// </summary>
    property Suggestions: TStringList read FSuggestions write SetSuggestions;
    /// <summary>
    ///   ESC 키 동작. True(기본)이면 ESC 가 검색 텍스트를 비웁니다.
    ///   False 이면 ESC 를 OnSearchKeyDown 으로 전달해 호출부가 처리합니다
    ///   (예: 인라인 찾기 바 닫기).
    /// </summary>
    property EscClears: Boolean read FEscClears write FEscClears default True;
    /// <summary>
    ///   편집 모드 시 확장 너비 (0이면 확장 없음)
    /// </summary>
    property ExpandWidth: Integer read FExpandWidth write FExpandWidth default 0;
    /// <summary>
    ///   placeholder 텍스트 (정적). 언어 전환에 자동 대응하려면 PlaceholderKey 사용.
    /// </summary>
    property Placeholder: string read FPlaceholder write FPlaceholder stored IsPlaceholderStored;
    /// <summary>
    ///   placeholder 의 SLang 키. 설정 시 Placeholder 갱신 + 언어 전환 시 자동 재설정.
    /// </summary>
    property PlaceholderKey: string read FPlaceholderKey write FPlaceholderKey stored IsPlaceholderKeyStored;

    /// <summary>
    ///   편집 모드 시작 콜백
    /// </summary>
    property OnActivate: TNotifyEvent read FOnActivate write FOnActivate;
    /// <summary>
    ///   편집 모드 종료 콜백
    /// </summary>
    property OnDeactivate: TNotifyEvent read FOnDeactivate write FOnDeactivate;
    /// <summary>
    ///   동적 후보 공급 콜백. 현재 입력값을 받아 후보를 <c>AList</c> 에 채웁니다.
    ///   히스토리·<see cref="Suggestions"/> 로 모은 뒤 <b>마지막에</b> 호출되며, 중복은 제거됩니다.
    /// </summary>
    /// <remarks>
    ///   주의: UI 스레드에서 호출되므로 <b>빠르게</b> 반환해야 합니다. DB 조회처럼 느린 작업은
    ///   미리 캐시해 두고 여기서는 메모리만 훑으십시오.
    /// </remarks>
    property OnGetSuggestions: TSCSearchSuggestEvent read FOnGetSuggestions write FOnGetSuggestions;
    /// <summary>
    ///   키 입력 콜백
    /// </summary>
    property OnSearchKeyDown: TKeyEvent read FOnKeyDown write FOnKeyDown;
    /// <summary>
    ///   검색 확정 콜백(Enter). <see cref="CommitSearch"/> 가 발생시킵니다.
    /// </summary>
    property OnSearch: TSCSearchTextEvent read FOnSearch write FOnSearch;
    /// <summary>
    ///   IME <b>조합 중인 글자</b>로도 검색합니다. 기본 True.
    /// </summary>
    /// <remarks>
    ///   주의: <b>끄면 한국어에서만 검색이 고장 난 것처럼 보인다.</b> 영어는 자판을 누를 때마다
    ///   글자가 확정되지만, 한글은 한 음절이 확정될 때까지 <b>편집기 텍스트에 아직 없다</b> —
    ///   「지도」를 치면 「지」가 확정되는 것은 <c>ㄷ</c> 를 누르는 순간이고, 「도」는 끝까지
    ///   미확정으로 남는다. 그래서 다 치고도 아무것도 안 걸러진다.
    ///   영어로만 시험하면 이 결함이 <b>한 번도 드러나지 않는다</b>.
    ///   <para>목록을 좁히는 <b>즉시 필터</b>에는 켜 두는 것이 맞다(기본값). 서버 조회처럼
    ///   한 번이 비싼 검색이라면 꺼서 확정된 글자로만 돌린다 — 그 경우에도 200ms 디바운스는
    ///   그대로 걸린다.</para>
    /// </remarks>
    property SearchWhileComposing: Boolean read FSearchWhileComposing write FSearchWhileComposing default True;
    /// <summary>검색어가 바뀔 때마다 발생합니다.</summary>
    property OnTextChanged: TSCSearchTextEvent read FOnTextChanged write FOnTextChanged;
    /// <summary>
    ///   외곽선 스타일(기본 sbsSolid). 비편집·검색어 없음 상태에서만 그려집니다.
    ///   sbsSolid 에서는 기존 실선 외곽선(alpha 0.25)과 픽셀 동일하게 렌더링됩니다.
    /// </summary>
    property BorderStyle: TSCBorderStyle read FBorderStyle write SetBorderStyle default sbsSolid;
    /// <summary>
    ///   True(기본)면 <b>포커스를 가졌을 때만</b> 박스 배경을 채우고, 그 외에는 호스트
    ///   배경이 그대로 비쳐 보입니다(외곽선만 표시). 툴바·내비게이션 헤더처럼 배경색이
    ///   있는 곳에 얹었을 때 검색창만 다른 색 사각으로 튀어 보이는 것을 막습니다.
    ///   False 면 상태와 무관하게 항상 배경을 채웁니다(구 동작).
    /// </summary>
    property FillOnFocusOnly: Boolean read FFillOnFocusOnly write SetFillOnFocusOnly default True;
    /// <summary>
    ///   상자 색. <c>clNone</c>(기본)이면 테마(<c>bg.secondary</c>). 정하면 채움·입력칸·바깥 배경을 모두 이 색으로 칠한다 —
    ///   배경색이 있는 헤더에 얹어 편집 중에도 다른 색 상자로 튀지 않게 할 때(<c>BorderStyle = sbsNone</c> 과 함께).
    /// </summary>
    property BackColor: TColor read FBackColor write SetBackColor default clNone;
    /// <summary>
    ///   돋보기를 오른쪽 끝에 둔다(기본 False = 왼쪽). 검색어가 있으면 그 자리에 지우기(×)가 대신 선다 — 둘이 나란히 서지 않는다.
    /// </summary>
    property IconAtRight: Boolean read FIconAtRight write SetIconAtRight default False;
  end;

/// <summary>람다를 <see cref="TSCSearchTextEvent"/>(<c>OnSearch</c>·<c>OnTextChanged</c>) 로 바꾼다.</summary>
/// <param name="AOwner">람다를 쥔 어댑터의 주인 — 보통 검색 상자 자신. 주인이 해제될 때 람다도 풀린다.</param>
/// <param name="AProc">부를 람다.</param>
/// <returns>이벤트 프로퍼티에 대입할 메서드 포인터.</returns>
function SCEvent(AOwner: TComponent; const AProc: TSCSearchTextProc): TSCSearchTextEvent; overload;
/// <summary>람다를 <see cref="TSCSearchSuggestEvent"/>(<c>OnGetSuggestions</c>) 로 바꾼다.</summary>
/// <param name="AOwner">어댑터의 주인.</param>
/// <param name="AProc">부를 람다.</param>
/// <returns>이벤트 프로퍼티에 대입할 메서드 포인터.</returns>
function SCEvent(AOwner: TComponent; const AProc: TSCSearchSuggestProc): TSCSearchSuggestEvent; overload;

resourcestring
  SSearchBoxAutoCompleteDebugFormat = '자동완성: 입력=''%s'' 후보=%d 정적=%d 히스토리Id=''%s''';
  SSearchBoxAutoCompleteShowFailedFormat = '자동완성 표시 실패 (%s: %s)';

implementation

{$REGION 'uses'}
uses
  System.Math,
  SCEvents,         { SCEventCheckOwner }
  SCUIAutomation;   { UIA_ValueValuePropertyId }
{$ENDREGION}

type
  TControlAccess = class(TControl);

  { 람다 하나를 쥐고 검색 상자의 이벤트로 내놓는 어댑터 — SCEvents.SCEvent 와 같은 짜임(주인과 함께 해제). }
  TSCSearchEventAdapter = class(TComponent)
  public
    TextProc: TSCSearchTextProc;
    SuggestProc: TSCSearchSuggestProc;
    procedure Text(ASender: TObject; const AText: string);
    procedure Suggest(ASender: TObject; const APrefix: string; AItems: TStrings);
  end;

{ 주의: 부르는 동안 지역 변수로 붙잡는다 — 람다가 주인을 해제해 어댑터가 함께 사라져도 도는 클로저는 산다. }

procedure TSCSearchEventAdapter.Text(ASender: TObject; const AText: string);
begin
  var LProc := TextProc;
  LProc(ASender, AText);
end;

procedure TSCSearchEventAdapter.Suggest(ASender: TObject; const APrefix: string; AItems: TStrings);
begin
  var LProc := SuggestProc;
  LProc(ASender, APrefix, AItems);
end;

function SCEvent(AOwner: TComponent; const AProc: TSCSearchTextProc): TSCSearchTextEvent;
begin
  Result := nil;
  if Assigned(AProc) then
  begin
    SCEventCheckOwner(AOwner);
    var LAdapter := TSCSearchEventAdapter.Create(AOwner);
    LAdapter.TextProc := AProc;
    Result := LAdapter.Text;
  end;
end;

function SCEvent(AOwner: TComponent; const AProc: TSCSearchSuggestProc): TSCSearchSuggestEvent;
begin
  Result := nil;
  if Assigned(AProc) then
  begin
    SCEventCheckOwner(AOwner);
    var LAdapter := TSCSearchEventAdapter.Create(AOwner);
    LAdapter.SuggestProc := AProc;
    Result := LAdapter.Suggest;
  end;
end;

const
  { 생성자가 세우는 안내 글 키 — stored 판정도 이것과 견준다. }
  CDefaultPlaceholderKey = 'nav.filter_hint';
  CPAD_RIGHT = 6;   // 아이콘·지우기 버튼 때문에 생긴 비대칭 — 밀도와 무관, 그대로 유지
  CICON_SIZE = 16;
  CICON_GAP = 4;
  CCLEAR_SIZE = 16;
  CCLEAR_PAD = 6;
  // 히스토리 펼침 단추(▾) — 지우기 단추와 같은 크기·간격.
  CDROP_SIZE = 16;

  { hover 전환용 부분 ID — ChangeHotPart/PartHoverAlpha 참조. }
  CPartClear = 0;
  CPartDrop = 1;

{$REGION 'TSCSearchBox'}
procedure TSCSearchBox.DoActivate;
begin
  if Assigned(FOnActivate) then
  begin
    FOnActivate(Self);
  end;
end;

procedure TSCSearchBox.DoDeactivate;
begin
  if Assigned(FOnDeactivate) then
  begin
    FOnDeactivate(Self);
  end;
end;

procedure TSCSearchBox.DoGetSuggestions(const APrefix: string; AItems: TStrings);
begin
  if Assigned(FOnGetSuggestions) then
  begin
    FOnGetSuggestions(Self, APrefix, AItems);
  end;
end;

procedure TSCSearchBox.DoSearch(const AText: string);
begin
  if Assigned(FOnSearch) then
  begin
    FOnSearch(Self, AText);
  end;
end;

procedure TSCSearchBox.DoTextChanged(const AText: string);
begin
  { 주의: 내부 TSCEdit 가 아니라 <b>이 컨트롤</b>이 UIA 값을 보고하므로 여기서 알린다.
    SetText 는 프로그램 설정 경로라 타이핑을 놓친다.
    주의: 디바운스 뒤에 불리는 것이 오히려 알맞다 — 글자마다 보내면 시끄럽다. }
  NotifyUIAProperty(UIA_ValueValuePropertyId, FUIAValueLast, AText);
  FUIAValueLast := AText;

  if Assigned(FOnTextChanged) then
  begin
    FOnTextChanged(Self, AText);
  end;
end;

function TSCSearchBox.IsPlaceholderKeyStored: Boolean;
begin
  Result := SCStoredUnlessDefault(Self, FPlaceholderKey = CDefaultPlaceholderKey);
end;

function TSCSearchBox.IsPlaceholderStored: Boolean;
begin
  Result := SCStoredUnlessDefault(Self, FPlaceholderKey <> '');
end;

constructor TSCSearchBox.Create(AOwner: TComponent);
begin
  inherited;
  { 내부 FEdit 이 TAB 순회에 포함되도록(WS_EX_CONTROLPARENT) }
  ControlStyle := ControlStyle + [csAcceptsControls];
  { 주의: <b>본체가 탭을 받아야 키보드로 글자를 넣을 수 있다.</b> 내부 편집칸은 편집 모드에
    들어가야 Visible 이 되는데(SetEditing), <b>Visible=False 인 자식은 VCL 탭 순회에 들어가지
    않는다</b>. 본체가 탭을 받아 DoEnter 에서 편집을 여는 것이 키보드의 유일한 진입로다. }
  TabStop := True;
  FEditing := False;
  FBorderStyle := sbsSolid;
  FFillOnFocusOnly := True;
  FBackColor := clNone;
  FEscClears := True;
  FHoverClear := False;
  FAutoComplete := False;   // 기본 꺼짐 — 기존 코드의 동작을 바꾸지 않는다
  FMaxSuggestions := 10;
  FSuggestions := TStringList.Create;
  FPlaceholderKey := CDefaultPlaceholderKey;
  FPlaceholder := SLangDef(FPlaceholderKey, '검색...');
  Height := SCControlHeight(csMedium, ScPPI);
  { 팔레트에서 끌지 않고 눌러 놓으면 생성자의 크기가 그대로 쓰인다 — 폭이 0 이면 폼에서 보이지 않는다. }
  Width := 200;

  FEdit := TSCEdit.Create(Self);
  FEdit.Parent := Self;
  // TSCEdit 의 Standalone 모드 OFF — Standalone=True 시 자체 외곽선을 그리며
  // 포커스 시 강조색 테두리(파란색)가 표시됨. SCSearchBox 가 자체 둥근 외곽선
  // 책임지므로 내부 FEdit 는 테두리 없이. (D2D 컨트롤은 BorderStyle/Ctl3D 무의미)
  FEdit.Standalone := False;
  FEdit.StyleElements := [];
  // SCSearchBox 는 자체 지우기(X) 버튼을 제공하므로 내부 FEdit 의 기본 Clear 버튼은 끈다(중복 X 방지)
  FEdit.ShowClearButton := False;
  FEdit.Font.Assign(Font);
  FEdit.SyncBaseFontSize;   // 부모가 대입한 폰트를 FEdit 의 기준값으로 재씨앗(밀도 오인 방지)
  FEdit.Visible := False;
  FEdit.OnChange := DoEditChange;
  { 주의: 조합 중에도 후보·강조를 갱신한다 — OnChange 는 한글 한 음절이 확정돼야 오므로
    그것만 보면 강조가 한 글자씩 늦는다("맑으" 를 치는 동안 "맑" 까지만 강조됨). }
  FEdit.OnCompositionChange := DoEditCompositionChange;
  FEdit.OnExit := DoEditExit;
  FEdit.OnKeyDown := DoEditKeyDown;
  FEdit.OnKeyPress := DoEditKeyPress;

  FDebounceTimer := TTimer.Create(Self);
  FSearchWhileComposing := True;
  FDebounceTimer.Interval := 200;
  FDebounceTimer.Enabled := False;
  FDebounceTimer.OnTimer := DoDebounceTimer;

  FFocusTimer := TTimer.Create(Self);
  FFocusTimer.Interval := 150;
  FFocusTimer.Enabled := False;
  FFocusTimer.OnTimer := DoFocusCheck;

  ThemeChanged;
end;

destructor TSCSearchBox.Destroy;
begin
  { 두 타이머 모두 비활성화 — 소멸 직전 큐에 들어간 debounce 콜백이
    teardown 이후 부모를 캡처한 FOnTextChanged 를 호출하는 것을 방지. }
  FFocusTimer.Enabled := False;
  FDebounceTimer.Enabled := False;

  { 제안 팝업은 톱레벨 창이라 Owner=Self 여도 우리보다 먼저 사라지지 않는다.
    남아 있으면 소멸된 검색 상자를 앵커로 잡은 창이 화면에 뜬 채로 남는다. }
  FreeAndNil(FSuggestView);
  FreeAndNil(FSuggestions);

  inherited;
end;

procedure TSCSearchBox.Activate;
begin
  if not FEditing then
    SetEditing(True)
  else
  if FEdit.CanFocus then
    FEdit.SetFocus;
end;

procedure TSCSearchBox.ApplyDensity(ADensity: TSCDensity);
begin
  inherited;

  var LSize := SCDensityToSize(ADensity);
  Height := SCControlHeight(LSize, ScPPI);

  { 주의: 현재 크기가 라이브러리가 정한 값과 다르면 개발자가 손댄 것이다. 비켜준다. }
  if Font.Size <> BaseFontSize then
  begin
    Exit;
  end;

  { compact 는 caption(12px=9pt), 나머지는 body(14px=10pt). 되돌릴 수도 있어야 하므로
    normal/relaxed 에서도 대입한다 — 기준값을 같이 갱신하므로 불변식은 유지된다. }
  var LScale := tsBody;
  if LSize = csSmall then
  begin
    LScale := tsCaption;
  end;

  { 토큰은 px, VCL Font.Size 는 pt. 96DPI 기준으로 환산한다(DPI 스케일은 VCL 몫). }
  { 주의: 줌만 곱한다 — pt→px 는 캔버스가 PPI 로 하므로 DPI 를 여기서 또 곱하면 두 배다.
    이 곱을 빠뜨리면 ApplyDensity 가 줌으로 커진 글꼴을 <b>원래 크기로 되돌린다</b>. }
  var LPt := Round(MulDiv(SCTypeSize(LScale, 96), 72, 96) * ZoomFactor);
  if Font.Size <> LPt then
  begin
    Font.Size := LPt;
    BaseFontSize := Font.Size;
  end;
end;

procedure TSCSearchBox.ApplyLanguage;
begin
  inherited;
  if FPlaceholderKey <> '' then
  begin
    FPlaceholder := SLangDef(FPlaceholderKey, '검색...');
    Invalidate;
  end;
end;

procedure TSCSearchBox.Clear;
begin
  HideSuggest;
  FEdit.Text := '';
  SetEditing(False);
end;

function TSCSearchBox.CollectSuggestions(const APrefix: string): TArray<string>;
var
  LSeen: TStringList;
  LDynamic: TStringList;
begin
  Result := nil;

  var LPrefix := APrefix.Trim;
  var LLower := LPrefix.ToLower;

  // 중복 제거용 — 히스토리 > 정적 목록 > 동적 콜백 순으로 우선한다.
  LSeen := TStringList.Create;
  try
    LSeen.CaseSensitive := False;
    LSeen.Sorted := True;
    LSeen.Duplicates := dupIgnore;

    { 1) 히스토리 — 최근 사용 순이라 가장 먼저 보여 준다. }
    if FHistoryId <> '' then
    begin
      for var LText in TSCSearchHistory.Instance.&Match(FHistoryId, LPrefix, FMaxSuggestions) do
      begin
        if LSeen.IndexOf(LText) < 0 then
        begin
          LSeen.Add(LText);
          Result := Result + [LText];
        end;
      end;
    end;

    { 2) 정적 후보 목록. }
    for var LText in FSuggestions do
    begin
      if Length(Result) >= FMaxSuggestions then
      begin
        Break;
      end;

      // 입력값과 완전히 같은 항목은 제안할 이유가 없다.
      if (LLower <> '') and (not LText.ToLower.StartsWith(LLower) or SameText(LText, LPrefix)) then
      begin
        Continue;
      end;

      if LSeen.IndexOf(LText) < 0 then
      begin
        LSeen.Add(LText);
        Result := Result + [LText];
      end;
    end;

    { 3) 동적 콜백 — 호출측이 현재 입력값을 보고 채운다. }
    if Assigned(FOnGetSuggestions) then
    begin
      LDynamic := TStringList.Create;
      try
        DoGetSuggestions(LPrefix, LDynamic);

        for var LText in LDynamic do
        begin
          if Length(Result) >= FMaxSuggestions then
          begin
            Break;
          end;

          // 동적 후보는 호출측이 이미 걸렀다고 보고 접두어 검사를 하지 않는다
          // (퍼지 매칭·동의어 등 다른 규칙을 쓸 수 있어야 한다).
          if (LText <> '') and (LSeen.IndexOf(LText) < 0) then
          begin
            LSeen.Add(LText);
            Result := Result + [LText];
          end;
        end;
      finally
        LDynamic.Free;
      end;
    end;
  finally
    LSeen.Free;
  end;
end;

procedure TSCSearchBox.CommitSearch;
begin
  var LText := FEdit.Text.Trim;
  if LText = '' then
  begin
    Exit;
  end;

  HideSuggest;

  if FHistoryId <> '' then
  begin
    TSCSearchHistory.Instance.Add(FHistoryId, LText);
  end;

  DoSearch(LText);
end;

function TSCSearchBox.ClearBtnRect: TRect;
begin
  { DPI 스케일 — 96DPI 논리값을 현재 DPI 로 변환 }
  var LClearSize := MulDiv(CCLEAR_SIZE, CurrentPPI, 96);
  var LRight := Width - MulDiv(CPAD_RIGHT, CurrentPPI, 96);
  // 펼침 단추가 있으면 그 왼쪽 — 지우기(×)는 글에 붙고, 펼치기(▾)는 늘 끝에 있다.
  if HasDropButton then
  begin
    LRight := DropBtnRect.Left - MulDiv(CCLEAR_PAD, CurrentPPI, 96);
  end;

  var LY := (Height - LClearSize) div 2;
  Result := Rect(LRight - LClearSize, LY, LRight, LY + LClearSize);
end;

function TSCSearchBox.DropBtnRect: TRect;
begin
  Result := TRect.Empty;
  if not HasDropButton then
  begin
    Exit;
  end;

  var LSize := MulDiv(CDROP_SIZE, CurrentPPI, 96);
  var LPadRight := MulDiv(CPAD_RIGHT, CurrentPPI, 96);
  var LY := (Height - LSize) div 2;
  Result := Rect(Width - LPadRight - LSize, LY, Width - LPadRight, LY + LSize);
end;

function TSCSearchBox.HasDropButton: Boolean;
begin
  Result := FAutoComplete and (FHistoryId <> '');
end;

procedure TSCSearchBox.Click;
begin
  inherited;
end;

procedure TSCSearchBox.CMMouseEnter(var AMsg: TMessage);
begin
  inherited;

  if not FMouseInside then
  begin
    FMouseInside := True;
    Invalidate;
  end;
end;

procedure TSCSearchBox.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;
  if FHoverClear or FHoverDrop then
  begin
    FHoverClear := False;
    FHoverDrop := False;
    ChangeHotPart(SCNoPart);
    Invalidate;
  end;

  if FMouseInside then
  begin
    FMouseInside := False;
    Invalidate;
  end;
end;

procedure TSCSearchBox.DoDebounceTimer(Sender: TObject);
begin
  FDebounceTimer.Enabled := False;

  { 주의: 조합 중인 글자를 <b>포함해</b> 넘긴다. 조합이 없으면 Text 와 같은 값이므로
    영어 입력에는 아무 변화가 없다 — 달라지는 것은 한글·일본어·중국어뿐이다. }
  if FSearchWhileComposing then
  begin
    DoTextChanged(FEdit.TextWithComposition);
    Exit;
  end;

  DoTextChanged(FEdit.Text);
end;

procedure TSCSearchBox.DoEditChange(Sender: TObject);
begin
  { (x) 버튼 공간 확보/해제 }
  LayoutEdit;
  Invalidate;

  if FSuppressChange then
  begin
    Exit;   // SetText 로 프로그램적 설정 — OnTextChanged 발생 안 함(계약)
  end;

  { 자동완성은 디바운스하지 않는다 — 목록이 200ms 늦게 뜨면 타이핑을 따라오지 못한 것처럼
    보인다. 후보 수집은 메모리 연산이라 매 입력마다 해도 부담이 없다. }
  UpdateSuggest;

  { 디바운스: 200ms 후 콜백 호출 }
  FDebounceTimer.Enabled := False;
  FDebounceTimer.Enabled := True;
end;

procedure TSCSearchBox.DoEditCompositionChange(Sender: TObject);
begin
  if FSuppressChange then
  begin
    Exit;
  end;

  UpdateSuggest;
  Invalidate;

  { 주의: 조합 중에도 검색을 돌린다. 「미확정 글자로 검색하면 안 된다」는 규칙은
    <b>영어 기준</b>이다 — 한글은 한 음절이 통째로 미확정이라 막으면
    그동안 아무 일도 일어나지 않는다. 디바운스가 있으니 비용도 같다. }
  if not FSearchWhileComposing then
  begin
    Exit;
  end;

  FDebounceTimer.Enabled := False;
  FDebounceTimer.Enabled := True;
end;

function TSCSearchBox.SuggestView: TSCSuggestView;
begin
  if not Assigned(FSuggestView) then
  begin
    FSuggestView := TSCSuggestView.Create(Self);
    FSuggestView.OnPick := DoSuggestPick;
    FSuggestView.OnFooter := DoSuggestFooter;
  end;

  Result := FSuggestView;
end;

procedure TSCSearchBox.UpdateSuggest;
begin
  if not FAutoComplete then
  begin
    HideSuggest;
    Exit;
  end;

  { 주의: Text 가 아니라 조합 중 글자까지 포함한 값을 본다 — 화면에 보이는 그대로 강조해야 한다. }
  var LText := FEdit.TextWithComposition;
  if LText.Trim = '' then
  begin
    // 빈 입력에서 전체 히스토리를 쏟아 내지 않는다 — 목록이 화면을 덮어 방해가 된다.
    HideSuggest;
    Exit;
  end;

  { 주의: 여기서 난 예외는 반드시 잡아 로그로 남긴다.
    이 경로는 OnChange 안에서 도는데, 그 OnChange 가 UIA SetValue 로 촉발되면 예외가
    COM 경계(SCUIAProvider)에서 조용히 흡수된다 — 드롭다운이 안 뜨는데 아무 데도 기록이
    남지 않아 원인을 찾을 수 없다. 자동완성 실패로 타이핑을 막아서도 안 되므로 삼키되,
    로그는 남긴다. }
  try
    var LItems := CollectSuggestions(LText);
    TSCLog.Instance.Debug(SRes(@SSearchBoxAutoCompleteDebugFormat, [LText, Length(LItems), FSuggestions.Count, FHistoryId]), 'SearchBox');

    if Length(LItems) = 0 then
    begin
      HideSuggest;
      Exit;
    end;

    var LView := SuggestView;
    LView.FooterText := HistoryFooterText;
    LView.SetItems(LItems);
    LView.MatchText := LText.Trim;   // 입력한 부분을 항목에서 강조
    LView.ShowBelow(Self);
  except
    on E: Exception do
    begin
      TSCLog.Instance.Error(SRes(@SSearchBoxAutoCompleteShowFailedFormat, [E.ClassName, E.Message]), 'SearchBox');
      HideSuggest;
    end;
  end;
end;

// 히스토리를 쓰고 기록이 있으면 「검색 기록 지우기」 줄의 글, 아니면 빈 값(줄 없음).
function TSCSearchBox.HistoryFooterText: string;
begin
  Result := '';
  if (FHistoryId <> '') and (Length(TSCSearchHistory.Instance.Items(FHistoryId)) > 0) then
  begin
    Result := SLangDef('searchbox.history.clear', '검색 기록 지우기');
  end;
end;

procedure TSCSearchBox.ShowHistory;
begin
  if not FAutoComplete or (FHistoryId = '') then
  begin
    Exit;
  end;

  var LItems := TSCSearchHistory.Instance.&Match(FHistoryId, '', FMaxSuggestions);
  if Length(LItems) = 0 then
  begin
    HideSuggest;
    Exit;
  end;

  var LView := SuggestView;
  LView.FooterText := HistoryFooterText;
  LView.SetItems(LItems);
  LView.MatchText := '';
  LView.ShowBelow(Self);
end;

procedure TSCSearchBox.DoSuggestFooter(ASender: TObject);
begin
  TSCSearchHistory.Instance.Clear(FHistoryId);
  HideSuggest;
end;

procedure TSCSearchBox.DoEditExit(Sender: TObject);
begin
  HideSuggest;
  SetEditing(False);
end;

procedure TSCSearchBox.DoSuggestPick(ASender: TObject; const AText: string);
begin
  // 제안을 고르면 그 값으로 채우고 곧바로 확정한다 — 한 번 더 Enter 를 치게 하지 않는다.
  SetText(AText);
  CommitSearch;

  // SetText 는 계약상 OnTextChanged 를 발생시키지 않으므로, 고른 값이 검색에 반영되도록
  // 여기서 한 번 알린다(호출측은 보통 OnTextChanged 로 필터링한다).
  DoTextChanged(AText);
end;

procedure TSCSearchBox.HideSuggest;
begin
  if Assigned(FSuggestView) then
  begin
    FSuggestView.HidePopup;
  end;
end;

procedure TSCSearchBox.DoEditKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  // 주의: 제안 팝업이 먼저 키를 본다. 팝업은 포커스가 없어 키를 직접 받지 못하므로
  //   여기서 위임한다. 위/아래·Enter(선택 있을 때)·ESC 만 소비하고 나머지는 흘려보낸다.
  if FAutoComplete and Assigned(FSuggestView) and FSuggestView.Visible then
  begin
    if FSuggestView.HandleKey(AKey) then
    begin
      Exit;
    end;
  end;

  // ↓ — 빈 칸이면 히스토리를 펼친다(치기 전에도 지난 검색어를 고를 수 있게). 칸에 글이 있으면 흘려보낸다.
  if (AKey = VK_DOWN) and FAutoComplete and (FHistoryId <> '') and (FEdit.TextWithComposition.Trim = '') and
    not (Assigned(FSuggestView) and FSuggestView.Visible) and
    (Length(TSCSearchHistory.Instance.Items(FHistoryId)) > 0) then
  begin
    ShowHistory;
    AKey := 0;
    Exit;
  end;

  // Enter — 제안에서 고르는 중이 아니면 현재 입력값을 확정한다.
  if AKey = VK_RETURN then
  begin
    CommitSearch;
    // 키를 소비하지는 않는다. 기존 코드가 OnSearchKeyDown 으로 Enter 를 처리하고 있을 수 있어
    // 여기서 막으면 회귀가 된다(확정과 기존 처리는 양립한다).
  end;

  // EscClears(기본 True): ESC 시 텍스트를 비운다. False 면 ESC 를 호출부
  // (OnSearchKeyDown)로 넘겨 직접 처리하게 한다(인라인 찾기 바의 닫기 등).
  if (AKey = VK_ESCAPE) and FEscClears then
  begin
    FDebounceTimer.Enabled := False;
    Clear;
    DoTextChanged('');
    AKey := 0;
    Exit;
  end;

  if Assigned(FOnKeyDown) then
    FOnKeyDown(Sender, AKey, AShift);
end;

procedure TSCSearchBox.DoEditKeyPress(Sender: TObject; var AKey: Char);
begin
  { ESC/Enter Beep 방지 }
  if CharInSet(AKey, [#13, #27]) then
    AKey := #0;
end;

procedure TSCSearchBox.SetSuggestions(const AValue: TStringList);
begin
  FSuggestions.Assign(AValue);
end;

procedure TSCSearchBox.DoFocusCheck(Sender: TObject);
begin
  if FEditing and FEdit.HandleAllocated and (GetFocus <> FEdit.Handle) then
    SetEditing(False);
end;

function TSCSearchBox.HasText: Boolean;
begin
  Result := FEdit.Text <> '';
end;

procedure TSCSearchBox.LayoutEdit;
begin
  { DPI 스케일 — 96DPI 논리값을 현재 DPI 로 변환. 좌측 여백은 밀도를 따른다
    (SCControlPadding 은 이미 device px 를 반환하므로 다시 스케일하지 않는다). }
  var LPadLeft := SCControlPadding(SCDensityToSize(ResolvedDensity), CurrentPPI);
  var LIconSize := MulDiv(CICON_SIZE, CurrentPPI, 96);
  var LIconGap := MulDiv(CICON_GAP, CurrentPPI, 96);
  var LPadRight := MulDiv(CPAD_RIGHT, CurrentPPI, 96);
  var LClearSize := MulDiv(CCLEAR_SIZE, CurrentPPI, 96);
  var LClearPad := MulDiv(CCLEAR_PAD, CurrentPPI, 96);

  var LEditLeft := LPadLeft + LIconSize + LIconGap;
  var LEditRight := Width - LPadRight;
  // 돋보기가 오른쪽이면 그 자리(검색어가 있으면 ×)를 늘 비워 둔다 — 글을 칠 때 편집칸 폭이 바뀌지 않는다.
  if FIconAtRight then
  begin
    LEditLeft := LPadLeft;
    LEditRight := LEditRight - Max(LIconSize, LClearSize) - LClearPad;
  end;
  // 주의: 편집칸이 단추 자리를 덮으면 그 자리의 클릭이 편집칸으로 가서 단추가 눌리지 않는다.
  if HasDropButton then
    LEditRight := LEditRight - MulDiv(CDROP_SIZE, CurrentPPI, 96) - LClearPad;
  if HasText and not FIconAtRight then
    LEditRight := LEditRight - LClearSize - LClearPad;

  { TEdit의 실제 높이 (폰트 기준) }
  var LEditH := Abs(FEdit.Font.Height) + MulDiv(4, CurrentPPI, 96);
  if LEditH < MulDiv(16, CurrentPPI, 96) then
    LEditH := MulDiv(16, CurrentPPI, 96);

  var LEditTop := (Height - LEditH) div 2;
  FEdit.SetBounds(LEditLeft, LEditTop, LEditRight - LEditLeft, LEditH);

  { D2D TSCEdit 는 자체 레이아웃 — 편집 영역 재계산만 요청 }
  FEdit.UpdateEditRect;
end;

procedure TSCSearchBox.MouseDown(AButton: TMouseButton; AShift: TShiftState;
  AX, AY: Integer);
begin
  inherited;

  if AButton <> mbLeft then
    Exit;

  { (x) 버튼 클릭 }
  if HasText and PtInRect(ClearBtnRect, Point(AX, AY)) then
  begin
    Clear;
    DoTextChanged('');
    Exit;
  end;

  { ▾ 단추 — 히스토리를 펼치고 접는다. 글이 있어도 전체 히스토리를 보인다. }
  if HasDropButton and PtInRect(DropBtnRect, Point(AX, AY)) then
  begin
    if Assigned(FSuggestView) and FSuggestView.Visible then
    begin
      HideSuggest;
      Exit;
    end;

    // 편집을 먼저 연다 — 목록이 떠 있는 동안 ↑↓·Enter 가 편집칸으로 와야 고를 수 있다.
    if not FEditing then
      SetEditing(True);
    ShowHistory;
    Exit;
  end;

  { 편집 모드 활성화 }
  if not FEditing then
    SetEditing(True);

  // 빈 칸을 누르면 지난 검색어를 보인다(브라우저 주소창처럼).
  if not HasText then
    ShowHistory;
end;

procedure TSCSearchBox.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  var LNewHover := HasText and PtInRect(ClearBtnRect, Point(AX, AY));
  var LNewDrop := HasDropButton and PtInRect(DropBtnRect, Point(AX, AY));
  if (LNewHover <> FHoverClear) or (LNewDrop <> FHoverDrop) then
  begin
    FHoverClear := LNewHover;
    FHoverDrop := LNewDrop;

    if FHoverClear then
    begin
      Cursor := crArrow;
      ChangeHotPart(CPartClear);
    end
    else
    if FHoverDrop then
    begin
      Cursor := crArrow;
      ChangeHotPart(CPartDrop);
    end
    else
    begin
      Cursor := crDefault;
      ChangeHotPart(SCNoPart);
    end;

    Invalidate;
  end;
end;

procedure TSCSearchBox.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  { 상태 산정 — 비활성 > 편집(포커스) > 호버 > 일반.
    주의: <b>호버 상태를 내야 시트의 <c>:hover</c> 규칙이 걸린다</b>(콤보·날짜칸과 같다).
    주의: 편집 중에는 <c>ssFocus</c> 가 이기므로, 그때 내부 편집칸이
      떠 마우스가 자식 위로 가더라도 호버 여부는 아무 영향이 없다. }
  var LState := ssNormal;
  if not Enabled then
  begin
    LState := ssDisabled;
  end
  else
  if FEditing then
  begin
    LState := ssFocus;
  end
  else
  if FMouseInside then
  begin
    LState := ssHover;
  end;

  var LStyle := ResolvedStyle(LState);

  { backdrop — 둥근 모서리 바깥의 호스트 배경. 검색박스 색과 무관하므로 항상 부모색(회귀 0). }
  if FBackColor <> clNone then
    D2D.Clear(FBackColor)
  else
  if Parent <> nil then
    D2D.Clear(TControlAccess(Parent).Color)
  else
    D2D.Clear(Theme('bg.secondary'));

  { 둥근 배경 채우기. 테두리는 비포커스·텍스트 없음 상태에만 (시각적 정돈).
    편집 중이거나 검색어 있을 때는 배경만. }
  var LR := Rect(1, 1, Width - 1, Height - 1);
  { 코너 반지름은 전역 설정(radius.md)을 따른다 — 다른 에디터와 동일(이전엔 알약형). device px }
  var LRadius := SCControlRadius(LStyle.Radius, CurrentPPI);

  { FillOnFocusOnly(기본 True)면 포커스를 가졌을 때만 배경을 채운다. 비포커스에서는
    backdrop(호스트 색)이 그대로 보여, 배경색이 있는 헤더/툴바에 얹어도 검색창만
    다른 색 사각으로 튀지 않는다. }
  if FEditing or (not FFillOnFocusOnly) then
  begin
    var LBoxBg: TColor;
    if FBackColor <> clNone then
    begin
      D2D.FillRoundRect(LR, LRadius, FBackColor);
    end
    else
    if SCResolveColor(LStyle.Bg, Theme('bg.secondary'), LBoxBg) then
    begin
      D2D.FillRoundRect(LR, LRadius, LBoxBg);
    end;
  end;

  { 외곽선 — 비포커스에서는 배경이 없으므로 검색어 유무와 무관하게 그려 박스 윤곽을 유지한다.
    (구 동작: 검색어가 있으면 외곽선도 배경도 없어 텍스트만 떠 보였다) }
  // 채움을 늘 하면(FillOnFocusOnly = False) 테두리도 늘 그린다 — 포커스가 오가도 모양이 같다.
  if not FEditing or not FFillOnFocusOnly then
  begin
    var LBorderCol: TColor;
    if SCResolveColor(LStyle.BorderColor, Theme('border'), LBorderCol) then
    begin
      SCRenderBorderStyle(D2D, LR, FBorderStyle, LBorderCol, 1.0, LRadius,
        CurrentPPI, FEditing, 0.25);
    end;
  end;

  { 검색 아이콘 — DPI 스케일. 좌측 여백은 밀도를 따른다(SCControlPadding 은 이미
    device px 를 반환하므로 다시 스케일하지 않는다). 색은 부분(part) 스타일 'icon'. }
  var LIconSize := MulDiv(CICON_SIZE, CurrentPPI, 96);
  var LPadLeft := SCControlPadding(SCDensityToSize(ResolvedDensity), CurrentPPI);
  var LIconGap := MulDiv(CICON_GAP, CurrentPPI, 96);
  var LIconX := LPadLeft;
  if FIconAtRight then
  begin
    LIconX := ClearBtnRect.Left + (ClearBtnRect.Width - LIconSize) div 2;
  end;

  var LIconY := (Height - LIconSize) div 2;
  var LIconColor: TColor;
  SCResolveColor(ResolvedPartStyle('icon', LState).Fg, Theme('text.secondary'), LIconColor);
  if not (FIconAtRight and HasText) then
  begin
    SvgIcons.Draw('search', D2D, LIconX, LIconY, LIconSize, LIconColor);
  end;

  { 비활성 시: placeholder 또는 입력된 텍스트 표시 }
  if not FEditing then
  begin
    { 주의: 편집 중일 때 글자가 놓이는 자리와 <b>같은 x</b> 여야 한다. 편집 중에는 FEdit 이
      자기 안쪽 여백만큼 더 들여서 그리는데, 여기서 그 몫을 빼먹어 포커스가 오갈 때
      글자가 옆으로 튀었다. 여백 값을 여기서 다시 계산하지 않고 <b>에디트에게 묻는다</b>
      — 밀도·DPI 가 바뀌면 그쪽 값도 같이 바뀐다. }
    var LTextX := LPadLeft + LIconSize + LIconGap + FEdit.ContentRect.Left;
    if FIconAtRight then
    begin
      LTextX := LPadLeft + FEdit.ContentRect.Left;
    end;

    D2D.SetFont(Font.Name, Font.Size);
    StyleApplyFont(LStyle);
    var LTextY := (Height - D2D.TextHeight('A')) div 2;
    // 주의: 글은 오른쪽 단추(×·▾) 앞에서 자른다 — 안 그러면 폭이 좁을 때 안내문이 ▾ 위까지 그려진다.
    var LTextRight := Width - MulDiv(CPAD_RIGHT, CurrentPPI, 96);
    if HasText then
    begin
      LTextRight := ClearBtnRect.Left;
    end
    else
    if HasDropButton then
    begin
      LTextRight := DropBtnRect.Left;
    end;

    D2D.PushClip(Rect(LTextX, 0, LTextRight, Height));
    try
      if HasText then
      begin
        var LTextDraw: Boolean;
        var LTextCol := StyleTextColor(LStyle, Theme('text'), LTextDraw);
        if LTextDraw then
        begin
          D2D.DrawText(FEdit.Text, LTextX, LTextY, LTextCol);
        end;
      end
      else
      begin
        { placeholder 색 — 부분(part) 스타일 'placeholder'. }
        var LPlaceholderColor: TColor;
        SCResolveColor(ResolvedPartStyle('placeholder', LState).Fg, Theme('text.secondary'), LPlaceholderColor);
        D2D.DrawText(FPlaceholder, LTextX, LTextY, LPlaceholderColor, 0.6);
      end;
    finally
      D2D.PopClip;
    end;
  end;

  { (x) 클리어 버튼 — 텍스트가 있을 때만. 색은 부분(part) 스타일 'clearbutton'.
    ClearBtnRect 와 동일한 DPI 스케일 값을 사용해 그리기/히트테스트 영역 일치 보장. }
  if HasText then
  begin
    var LClearPartStyle := ResolvedPartStyle('clearbutton', LState);
    var LCR := ClearBtnRect;
    { ClearBtnRect 가 이미 스케일된 LClearSize 기준으로 반환하므로 동일 값 재계산 }
    var LClearSize := MulDiv(CCLEAR_SIZE, CurrentPPI, 96);
    var LClearHalf := LClearSize div 2;
    { hover 배경은 진행률만큼 차오르고 빠진다. }
    var LClearAlpha := PartHoverAlpha(CPartClear) * 0.6;
    if LClearAlpha > 0.001 then
    begin
      var LClearBgColor: TColor;
      SCResolveColor(LClearPartStyle.Bg, Theme('button.bg'), LClearBgColor);
      D2D.FillCircle(LCR.Left + LClearHalf, LCR.Top + LClearHalf,
        LClearHalf, LClearBgColor, LClearAlpha);
    end;

    { × 아이콘 }
    var LClearFgColor: TColor;
    SCResolveColor(LClearPartStyle.Fg, Theme('text.secondary'), LClearFgColor);
    var LCX := LCR.Left + LClearHalf;
    var LCY := LCR.Top + LClearHalf;
    var LS := MulDiv(3, CurrentPPI, 96);
    D2D.DrawLine(LCX - LS, LCY - LS, LCX + LS, LCY + LS, LClearFgColor, 1.0, 1.5);
    D2D.DrawLine(LCX + LS, LCY - LS, LCX - LS, LCY + LS, LClearFgColor, 1.0, 1.5);
  end;

  { ▾ 히스토리 펼침 단추 — 지우기 단추와 같은 부분 스타일·hover 모양. }
  if HasDropButton then
  begin
    var LDropPartStyle := ResolvedPartStyle('clearbutton', LState);
    var LDR := DropBtnRect;
    var LDropHalf := LDR.Width div 2;
    var LDropAlpha := PartHoverAlpha(CPartDrop) * 0.6;
    if LDropAlpha > 0.001 then
    begin
      var LDropBgColor: TColor;
      SCResolveColor(LDropPartStyle.Bg, Theme('button.bg'), LDropBgColor);
      D2D.FillCircle(LDR.Left + LDropHalf, LDR.Top + LDropHalf, LDropHalf, LDropBgColor, LDropAlpha);
    end;

    var LDropFgColor: TColor;
    SCResolveColor(LDropPartStyle.Fg, Theme('text.secondary'), LDropFgColor);
    var LDX := LDR.Left + LDropHalf;
    var LDY := LDR.Top + LDropHalf;
    var LW := MulDiv(4, CurrentPPI, 96);
    var LH := MulDiv(2, CurrentPPI, 96);
    D2D.DrawLine(LDX - LW, LDY - LH, LDX, LDY + LH, LDropFgColor, 1.0, 1.5);
    D2D.DrawLine(LDX, LDY + LH, LDX + LW, LDY - LH, LDropFgColor, 1.0, 1.5);
  end;
end;

procedure TSCSearchBox.Resize;
begin
  inherited;
  if FEditing then
    LayoutEdit;
end;

procedure TSCSearchBox.SetBorderStyle(const AValue: TSCBorderStyle);
begin
  if FBorderStyle <> AValue then
  begin
    FBorderStyle := AValue;
    Invalidate;
  end;
end;

procedure TSCSearchBox.SetIconAtRight(const AValue: Boolean);
begin
  if FIconAtRight = AValue then
  begin
    Exit;
  end;

  FIconAtRight := AValue;
  LayoutEdit;
  Invalidate;
end;

procedure TSCSearchBox.SetBackColor(const AValue: TColor);
begin
  if FBackColor = AValue then
  begin
    Exit;
  end;

  FBackColor := AValue;
  ThemeChanged;
  Invalidate;
end;

procedure TSCSearchBox.SetFillOnFocusOnly(const AValue: Boolean);
begin
  if FFillOnFocusOnly <> AValue then
  begin
    FFillOnFocusOnly := AValue;
    Invalidate;
  end;
end;

procedure TSCSearchBox.DoEnter;
begin
  inherited;

  { 편집 모드가 곧 "글자를 넣을 수 있는 상태" 다 — 여기서 열지 않으면 탭으로 들어와도
    아무것도 할 수 없다. SetEditing 이 내부 편집칸에 포커스를 넘긴다. }
  if not FEditing then
  begin
    SetEditing(True);
  end;
end;

procedure TSCSearchBox.SetEditing(AValue: Boolean);
begin
  if FEditing = AValue then
    Exit;

  FEditing := AValue;
  FEdit.Visible := FEditing;

  if FEditing then
  begin
    DoActivate;
    LayoutEdit;
    if FEdit.CanFocus then   // 포커스 불가 상태(미표시/비활성 부모)서 SetFocus 는 EInvalidOperation
      FEdit.SetFocus;
    FFocusTimer.Enabled := True;
  end
  else
  begin
    FFocusTimer.Enabled := False;
    DoDeactivate;
  end;

  Invalidate;
end;

procedure TSCSearchBox.SetText(const AValue: string);
begin
  // 프로그램적 설정은 OnTextChanged 를 발생시키지 않는다(공개 계약). FEdit.Text 대입이 유발하는
  // DoEditChange 의 디바운스 재무장을 억제하고, 대기 중이던 디바운스도 취소한다.
  FSuppressChange := True;
  try
    FEdit.Text := AValue;
  finally
    FSuppressChange := False;
  end;

  FDebounceTimer.Enabled := False;
  Invalidate;
end;

function TSCSearchBox.Text: string;
begin
  Result := FEdit.Text;
end;

procedure TSCSearchBox.ThemeChanged;
begin
  Color := Theme('bg.secondary');
  FEdit.Color := Theme('bg.secondary');
  if FBackColor <> clNone then
  begin
    Color := FBackColor;
    FEdit.Color := FBackColor;
  end;

  FEdit.Font.Color := Theme('text');
  FEdit.Font.Name := SLang('system.font');
  FEdit.Font.Size := Font.Size;
  FEdit.SyncBaseFontSize;   // 부모가 대입한 폰트를 FEdit 의 기준값으로 재씨앗(밀도 오인 방지)
  Invalidate;
end;

function TSCSearchBox.UIARole: TSCUIARole;
begin
  Result := urEdit;
end;

function TSCSearchBox.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCSearchBox.UIAValue: string;
begin
  Result := Text;
end;

function TSCSearchBox.UIAPatterns: TSCUIAPatterns;
begin
  // Invoke = "지금 입력된 말로 검색을 실행" — Enter 와 같은 동작.
  // 보조 기술이 값을 채운 뒤 검색을 <b>실행할 방법</b>이 있어야 한다. Value 만 노출하면
  // 값은 넣을 수 있는데 확정할 길이 없어 반쪽짜리가 된다.
  Result := [upValue, upInvoke];
end;

function TSCSearchBox.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCSearchBox.UIAInvoke;
begin
  // Enter 와 동일 — 현재 입력값을 확정한다(히스토리 기록 + OnSearch).
  CommitSearch;
end;

function TSCSearchBox.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCSearchBox.UIAToggle;
begin
  // Toggle 패턴 미지원(no-op).
end;

function TSCSearchBox.UIAReadOnly: Boolean;
begin
  Result := False;
end;

procedure TSCSearchBox.UIASetValue(const AValue: string);
begin
  // SetText(프로그램적 설정, OnTextChanged 억제)가 아니라 실제 타이핑과 동일한 경로를 태운다.
  // FEdit.Text 대입 → DoEditChange → 디바운스 타이머 → OnTextChanged(디바운스 검색 트리거).
  if FEdit.Text = AValue then
  begin
    Exit;
  end;

  FEdit.Text := AValue;

  // 주의: 대입만으로는 부족하다. TSCCustomEdit.SetText 는 VCL 관례와 달리 OnChange 를 발생시키지
  //   않으므로(조용한 세터), 여기서 변경 경로를 직접 태워야 실제 타이핑과 같아진다.
  //   이걸 빼면 보조 기술로 채운 검색어에 대해 디바운스 검색도, 자동완성도 돌지 않는다
  //   — 위 주석이 말하는 계약이 실제로는 지켜지지 않고 있었다.
  DoEditChange(FEdit);
end;

function TSCSearchBox.UIAElements: TSCUIAElements;
begin
  Result := nil;
end;

procedure TSCSearchBox.UIAElementInvoke(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSearchBox.UIAElementSelect(const AId: Integer);
begin
  // 단일 요소 — 내부 요소 없음.
end;

procedure TSCSearchBox.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // 단일요소 — 확장/축소 개념 없음(no-op).
end;

function TSCSearchBox.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCSearchBox.UIASelectSelf;
begin
  // 선택 항목형 컨트롤 아님(no-op).
end;

procedure TSCSearchBox.UIAElementToggle(const AId: Integer);
begin
  // 토글 가능한 내부 요소 없음(no-op).
end;

function TSCSearchBox.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCSearchBox.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원 — 무동작.
end;

function TSCSearchBox.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCSearchBox.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

end.
