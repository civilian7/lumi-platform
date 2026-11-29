/// <summary>
///   TSCShellListView — TSCListView 확장. 셸 폴더 내용을 4모드로 표시.
///   시스템 아이콘 캐시, 폴더 더블클릭 진입, PerMonitorV2 DPI 지원.
/// </summary>
unit SCShellListView;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.UITypes,
  System.Generics.Collections,
  Winapi.D2D1,
  Vcl.Controls,
  SCAsync,
  SCShellCore,
  SCListView;
{$ENDREGION}

type
  /// <summary>
  ///   셸 폴더 내용을 표시하는 D2D 리스트 컨트롤.
  ///   TSCListView 를 확장해 시스템 아이콘 표시, 폴더 더블클릭 진입,
  ///   이름/크기/종류/수정일 4컬럼 상세 뷰를 제공한다.
  ///   RootFolder 가 변경되면 SCEnumShellChildren 으로 자식 항목을 열거한다.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCShellListView = class(TSCListView)
  private
    FIconCache: TSCShellIconCache;
    FLastDeviceGen: Cardinal;
    FAllowExecute: Boolean;
    FAllowShellMenu: Boolean;
    FFileMask: string;
    FNameFilter: string;
    FRootFolder: string;
    FShowFiles: Boolean;
    FShowFolders: Boolean;
    FShowParentItem: Boolean;
    { <c>..</c> 줄을 실제로 냈는가 — 뿌리에 부모가 없으면 켜 두어도 내지 않는다. }
    FHasParentRow: Boolean;
    { <c>..</c> 줄에 쓸 폴더 아이콘 인덱스. 처음 쓸 때 한 번만 셸에 묻는다(-1 이면 아직). }
    FParentIconIndex: Integer;
    FAsyncLoad: Boolean;
    { 이 컨트롤이 아직 살아 있는가 — 워커의 결과가 돌아올 때 읽는다. }
    FAlive: ISCAliveToken;
    { 요청 일련번호. 늦게 도착한 옛 결과를 버리는 데 쓴다. }
    FLoadGen: Integer;
    FLoading: Boolean;
    { 마지막으로 열거한 폴더의 항목 전부(걸러 낸 것 포함)와 그 폴더·조건. 필터만 바뀌면 디스크를 다시 읽지 않고
      이것을 다시 거른다. 아이템의 Data 는 여기 든 노드를 가리키기만 한다. }
    FAllNodes: TObjectList<TSCShellNode>;
    FNodesFolder: string;
    FNodesShowFiles: Boolean;
    FNodesValid: Boolean;

    FOnFolderChanged: TNotifyEvent;
    FOnLoaded: TNotifyEvent;

    /// <summary>열거 결과를 아이템으로 옮긴다(동기·비동기 공통 경로).</summary>
    procedure FillItems(AKids: TObjectList<TSCShellNode>);
    /// <summary>들고 있는 열거 결과를 지금의 필터로 걸러 아이템으로 낸다.</summary>
    procedure BuildItemsFromNodes;
    /// <summary>필터가 바뀌었다 — 열거 결과가 지금 폴더의 것이면 다시 거르기만 하고, 아니면 다시 읽는다.</summary>
    procedure RefilterItems;
    /// <summary>이름이 FileMask 의 패턴 중 하나에 맞는지.</summary>
    function  MatchesMask(const AName: string): Boolean;
    procedure ReloadItems;
    procedure SetFileMask(const AValue: string);
    procedure SetNameFilter(const AValue: string);
    procedure SetRootFolder(const AValue: string);
    procedure SetShowFiles(AValue: Boolean);
    procedure SetShowFolders(AValue: Boolean);
    procedure SetShowParentItem(AValue: Boolean);
    { 지금 뿌리에 올라갈 부모가 있는가(파일 시스템 폴더이고 드라이브 루트가 아니다). }
    function  HasParentFolder: Boolean;
    /// <summary>생성자가 만든 네 칸(이름·크기·형식·수정한 날) 그대로면 <c>.dfm</c> 에 쓰지 않는다.</summary>
    /// <remarks>주의: 칸 제목은 언어 키에서 오므로 쓰면 화면 문구가 실리고 언어를 바꿔도 따라가지 않는다.</remarks>
    function  IsColumnsStored: Boolean;
  protected
    /// <summary>
    ///   아이템 인덱스에 해당하는 시스템 아이콘 D2D 비트맵을 반환합니다.
    ///   ViewStyle 이 lvsLargeIcon 이면 32px, 그 외는 16px(96DPI 기준)로 요청합니다.
    ///   D2D 인스턴스 변화(디바이스 로스) 감지 시 캐시를 자동 무효화합니다.
    /// </summary>
    /// <param name="AIndex">아이템 인덱스(0-based).</param>
    /// <returns>D2D 아이콘 비트맵. 조회 실패 또는 D2D 미준비 시 nil.</returns>
    function  ItemIconBitmap(AIndex: Integer): ID2D1Bitmap; override;
    /// <summary>
    ///   아이템 더블클릭 처리. 선택 항목이 폴더이면 RootFolder 를 변경해 진입하고,
    ///   파일이면 inherited 를 호출해 OnItemDblClick 이벤트를 정상 발생시킵니다.
    /// </summary>
    procedure DblClick; override;
    /// <summary>
    ///   오른쪽 클릭 처리. <c>AllowShellMenu</c> 가 켜져 있고 선택 항목이 실제 경로이면
    ///   윈도우 기본 컨텍스트 메뉴를 띄웁니다.
    /// </summary>
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    /// <summary>목록 적재가 끝났을 때 <see cref="OnLoaded"/> 를 발생시킵니다.</summary>
    procedure DoLoaded; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>
    ///   선택 항목의 전체 경로. 선택이 없거나 셸 노드가 아니면 빈 문자열입니다.
    /// </summary>
    function  SelectedPath: string;

    /// <summary>
    ///   선택된 모든 항목의 전체 경로. <c>MultiSelect</c> 가 꺼져 있으면 최대 1개입니다.
    /// </summary>
    /// <returns>경로 배열. 폴더도 포함되므로 호출측에서 걸러 씁니다.</returns>
    function  SelectedPaths: TArray<string>;

    /// <summary>
    ///   부모 폴더로 이동합니다. 이미 최상위이면 아무 것도 하지 않습니다.
    /// </summary>
    procedure GoUp;

    /// <summary>
    ///   현재 폴더를 다시 읽습니다(파일이 외부에서 바뀐 뒤 갱신).
    /// </summary>
    procedure RefreshFolder;
    /// <summary>
    ///   지금 폴더를 워커 스레드에서 읽고 있는 중인지(<see cref="AsyncLoad"/> 가 켜졌을 때만
    ///   <c>True</c> 가 될 수 있습니다).
    /// </summary>
    /// <remarks>
    ///   주의: 적재 중에는 목록이 <b>비어 있다</b> — 옛 폴더의 내용을 남겨 두면 이미 딴 폴더로
    ///   옮겨 간 사용자가 그것을 지금 폴더로 읽는다. 「몇 개인가」를 묻기 전에 이 값을 본다.
    /// </remarks>
    property Loading: Boolean read FLoading;
    /// <summary>
    ///   현재 폴더(<see cref="RootFolder"/>)가 바뀐 뒤 발생합니다.
    /// </summary>
    /// <remarks>더블클릭으로 폴더에 들어가거나 <see cref="GoUp"/> 로 올라갈 때도 발생한다.</remarks>
    property OnFolderChanged: TNotifyEvent read FOnFolderChanged write FOnFolderChanged;
    /// <summary>목록 적재가 <b>끝났을 때</b> 발생합니다(동기·비동기 모두).</summary>
    /// <remarks>
    ///   주의: <see cref="AsyncLoad"/> 가 켜져 있으면 <see cref="RootFolder"/> 대입이 돌아온
    ///   <b>시점에는 목록이 비어 있다</b>. 항목을 세거나 고르는 일은 이 이벤트에서 한다.
    /// </remarks>
    property OnLoaded: TNotifyEvent read FOnLoaded write FOnLoaded;
  published
    property Columns stored IsColumnsStored;
    /// <summary>
    ///   표시할 파일 패턴. 세미콜론으로 여러 개(<c>*.txt;*.md</c>). 빈 값이면 모두 표시합니다.
    /// </summary>
    /// <remarks>
    ///   폴더는 이 값과 무관하게 항상 보인다 — 걸러 버리면 탐색을 할 수 없기 때문이다.
    /// </remarks>
    property FileMask: string read FFileMask write SetFileMask;

    /// <summary>
    ///   이름에 이 글자가 들어간 항목만 표시합니다(대소문자 무시). 빈 값이면 모두.
    /// </summary>
    /// <remarks>
    ///   <see cref="FileMask"/> 와 <b>함께(AND)</b> 걸린다 — 형식 필터를 유지한 채 검색하기
    ///   위해서다. 폴더에도 적용된다(탐색기의 검색과 같은 감각).
    /// </remarks>
    property NameFilter: string read FNameFilter write SetNameFilter;

    /// <summary>
    ///   파일을 더블클릭하면 <b>연결 프로그램으로 실행</b>할지 여부(기본 False).
    ///   주의: 켜면 실제로 프로그램이 실행되므로 의도적으로 켜는 화면에서만 사용하십시오.
    ///   폴더 더블클릭 진입은 이 값과 무관하게 항상 동작합니다.
    /// </summary>
    property AllowExecute: Boolean read FAllowExecute write FAllowExecute default False;

    /// <summary>
    ///   오른쪽 클릭 시 <b>윈도우 기본 컨텍스트 메뉴</b>를 띄울지 여부(기본 False).
    ///   주의: 메뉴에 삭제·이름 바꾸기가 들어 있습니다. 기본값이 꺼짐인 이유입니다.
    /// </summary>
    property AllowShellMenu: Boolean read FAllowShellMenu write FAllowShellMenu default False;

    /// <summary>
    ///   폴더를 <b>워커 스레드에서</b> 읽을지 여부(기본 <c>True</c>).
    /// </summary>
    /// <remarks>
    ///   주의: <b>비싼 것은 우리 코드가 아니라 셸 COM 이다</b>(386개 파일 폴더
    ///   216ms 중 <c>GetDisplayNameOf</c> 81ms · 형식 이름 79ms · 속성 24ms, 우리 코드는
    ///   합쳐서 5ms 미만). 더 빠르게 만들 길이 없어 <b>UI 스레드에서 치우는 것</b>이 처방이다.
    ///   네트워크 드라이브에서는 이 값이 초 단위라 켜 두지 않으면 창이 그대로 멈춘다.
    ///   <para>주의: <b>켜면 <see cref="RootFolder"/> 대입이 돌아온 시점에 목록이 비어 있다.</b>
    ///   바로 뒤에서 항목을 세거나 고르는 코드는 <see cref="OnLoaded"/> 로 옮긴다 —
    ///   그러지 않으면 「폴더를 열었는데 아무것도 없다」로 보인다.</para>
    ///   <para>적재 중에 다른 폴더를 요청하면 <b>늦게 도착한 옛 결과는 버린다</b>(일련번호로
    ///   판별). 폴더를 빠르게 연달아 누를 때 이전 폴더의 내용이 나중에 덮어쓰지 않는다.</para>
    /// </remarks>
    property AsyncLoad: Boolean read FAsyncLoad write FAsyncLoad default True;

    /// <summary>
    ///   표시할 셸 폴더 경로. 빈 문자열이면 바탕화면 루트.
    ///   값이 변경되면 아이템 목록을 자동으로 갱신합니다.
    ///   동일 경로를 재설정하면 갱신하지 않습니다(순환 갱신 방지).
    /// </summary>
    property RootFolder: string read FRootFolder write SetRootFolder;
    /// <summary>
    ///   True(기본값)이면 파일도 포함해 표시하고, False 이면 폴더만 표시합니다.
    ///   변경 시 목록을 자동으로 갱신합니다.
    /// </summary>
    property ShowFiles: Boolean read FShowFiles write SetShowFiles default True;
    /// <summary>
    ///   True(기본값)이면 하위 폴더도 함께 표시합니다. 변경 시 목록을 자동으로 갱신합니다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>끄면 이 컨트롤만으로는 폴더를 옮겨 다닐 수 없다</b> — 더블클릭으로 들어갈 폴더가
    ///   목록에 없기 때문이다. 옆에 폴더 트리를 두고 <b>목록에는 파일만</b> 맡기는 배치를 위한
    ///   것이다(그런 짝이 없는 화면에서 끄면 <see cref="GoUp"/> 말고는 길이 없다).
    /// </remarks>
    property ShowFolders: Boolean read FShowFolders write SetShowFolders default True;
    /// <summary>
    ///   목록 <b>맨 앞</b>에 상위 폴더로 올라가는 <c>..</c> 줄을 낼지. 기본 False.
    /// </summary>
    /// <remarks>
    ///   주의: <b><see cref="ShowFolders"/> 를 끈 화면을 위한 것이다</b> — 폴더가 목록에 없으면
    ///   더블클릭으로 올라갈 곳도 없어져, <see cref="GoUp"/> 을 부를 길이 화면에서 사라진다.
    ///   <para>주의: <b>올라갈 곳이 없으면 켜 두어도 내지 않는다</b> — 드라이브 루트나 가상 폴더에서
    ///   <c>..</c> 만 덩그러니 서면 눌러도 아무 일이 없다.</para>
    ///   <para>주의: 이 줄은 셸 노드가 아니다(<c>Data</c> 가 <c>nil</c>). <see cref="SelectedPath"/>·
    ///   <see cref="SelectedPaths"/> 는 그래서 이 줄을 저절로 건너뛴다.</para>
    /// </remarks>
    property ShowParentItem: Boolean read FShowParentItem write SetShowParentItem default False;
  end;

implementation

{$REGION 'uses'}
uses
  SCBase,
  SCLang,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Types,
  Winapi.Windows,
  Winapi.ShellAPI,   { SHGetFileInfo — '..' 줄에 쓸 폴더 아이콘 }
  SCDirect2D;
{$ENDREGION}

{ 사람 친화적 파일 크기 문자열 반환. 폴더(ASize < 0)면 빈 문자열. }
function FormatShellSize(ASize: Int64): string;
const
  ONE_KB = Int64(1024);
  ONE_MB = Int64(1024) * 1024;
  ONE_GB = Int64(1024) * 1024 * 1024;
begin
  if ASize < 0 then
  begin
    Result := '';
    Exit;
  end;

  if ASize < ONE_KB then
  begin
    Result := Format('%d B', [ASize]);
  end
  else
  if ASize < ONE_MB then
  begin
    Result := Format('%.1f KB', [ASize / ONE_KB]);
  end
  else
  if ASize < ONE_GB then
  begin
    Result := Format('%.1f MB', [ASize / ONE_MB]);
  end
  else
  begin
    Result := Format('%.1f GB', [ASize / ONE_GB]);
  end;
end;

{$REGION 'TSCShellListView'}

constructor TSCShellListView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FShowFiles := True;
  FShowFolders := True;
  FShowParentItem := False;
  FParentIconIndex := -1;
  FAsyncLoad := True;
  FAlive := TSCAsync.NewAliveToken;
  FIconCache := TSCShellIconCache.Create;

  { 컬럼 4개 추가 — 96DPI 기준 논리 픽셀, 렌더 시 MulDiv 로 DPI 스케일 }
  var LCol := Columns.Add;
  LCol.Caption := SLang('shelllistview.col.name');
  LCol.Width   := 200;

  LCol := Columns.Add;
  LCol.Caption   := SLang('shelllistview.col.size');
  LCol.Width     := 80;
  LCol.Alignment := taRightJustify;   // 파일 크기는 우측정렬(탐색기식)

  LCol := Columns.Add;
  LCol.Caption := SLang('shelllistview.col.type');
  LCol.Width   := 120;

  LCol := Columns.Add;
  LCol.Caption := SLang('shelllistview.col.modified');
  LCol.Width   := 130;
end;

function TSCShellListView.IsColumnsStored: Boolean;
const
  CKeys: array[0..3] of string = ('shelllistview.col.name', 'shelllistview.col.size', 'shelllistview.col.type',
    'shelllistview.col.modified');
  CWidths: array[0..3] of Integer = (200, 80, 120, 130);
begin
  var LDefault := Columns.Count = Length(CKeys);
  for var I := 0 to Columns.Count - 1 do
  begin
    if not LDefault then
    begin
      Break;
    end;

    var LCol := Columns[I];
    var LAlign := taLeftJustify;
    if I = 1 then
    begin
      LAlign := taRightJustify;
    end;

    LDefault := (LCol.Caption = SLang(CKeys[I])) and (LCol.Width = CWidths[I]) and (LCol.Alignment = LAlign);
  end;

  Result := SCStoredUnlessDefault(Self, LDefault);
end;

destructor TSCShellListView.Destroy;
begin
  { 주의: 표식을 먼저 내린다 — 아직 돌고 있는 워커의 결과가 이 뒤에 도착해도 아무것도 만지지
    않는다. 토큰은 참조 카운트로 살아 있으므로 그 콜백이 안전하게 읽고 물러난다. }
  FAlive.Alive := False;
  FreeAndNil(FIconCache);
  inherited Destroy;

  // 아이템이 가리키던 노드는 아이템이 다 사라진 뒤에 내린다.
  FreeAndNil(FAllNodes);
end;

function TSCShellListView.MatchesMask(const AName: string): Boolean;
begin
  if FFileMask = '' then
  begin
    Exit(True);
  end;

  for var LPart in FFileMask.Split([';']) do
  begin
    var LPat := LPart.Trim;
    if LPat = '' then
    begin
      Continue;
    end;

    { '*.*' 는 '모두'를 뜻한다 — MatchesMask 규칙으로는 점 없는 이름이 빠진다. }
    if (LPat = '*') or (LPat = '*.*') then
    begin
      Exit(True);
    end;

    if TPath.MatchesPattern(AName, LPat, False) then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

procedure TSCShellListView.ReloadItems;
var
  { 완료 콜백이 캡처한다 — 인라인 변수는 캡처할 수 없다. }
  LGen: Integer;
begin
  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  { 주의: 목록은 <b>지금</b> 비운다 — 비동기로 읽는 동안 옛 폴더의 내용을 남겨 두면, 이미 딴
    폴더로 옮겨 간 사용자가 그것을 지금 폴더의 내용으로 읽는다. }
  ClearItems;
  FNodesValid := False;
  if FAllNodes <> nil then
  begin
    FAllNodes.Clear;
  end;

  Inc(FLoadGen);
  LGen := FLoadGen;

  if not FAsyncLoad then
  begin
    FLoading := False;

    var LKids := SCEnumShellChildren(FRootFolder, FShowFiles);
    try
      FillItems(LKids);
    finally
      LKids.Free;
    end;

    DoLoaded;

    Exit;
  end;

  FLoading := True;
  SCEnumShellChildrenAsync(FRootFolder, FShowFiles, FAlive,
    procedure(AItems: TObjectList<TSCShellNode>)
    begin
      { 주의: 그 사이 더 새 요청이 있었다 — 늦게 온 옛 결과로 덮으면 화면이 뒤로 간다. }
      if LGen <> FLoadGen then
      begin
        Exit;
      end;

      FLoading := False;
      FillItems(AItems);
      DoLoaded;
    end);
end;

procedure TSCShellListView.DoLoaded;
begin
  if Assigned(FOnLoaded) then
  begin
    FOnLoaded(Self);
  end;
end;

procedure TSCShellListView.FillItems(AKids: TObjectList<TSCShellNode>);
begin
  { 노드를 전부 넘겨받아 든다 — 걸러 낸 것도 버리지 않는다(필터가 바뀌면 다시 쓴다). }
  if FAllNodes = nil then
  begin
    FAllNodes := TObjectList<TSCShellNode>.Create(True);
  end;

  AKids.OwnsObjects := False;
  for var LNode in AKids do
  begin
    FAllNodes.Add(LNode);
  end;

  AKids.Clear;

  FNodesFolder := FRootFolder;
  FNodesShowFiles := FShowFiles;
  FNodesValid := True;

  BuildItemsFromNodes;
end;

procedure TSCShellListView.RefilterItems;
begin
  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  { 주의: 필터(형식·이름·폴더 표시)는 열거 결과를 거르는 것뿐이다 — 디스크를 다시 읽을 까닭이 없다. 검색 칸에
    한 글자 칠 때마다 다시 열거하면 네트워크 폴더에서는 글자마다 멈춘다. }
  if FLoading then
  begin
    Exit;   // 읽는 중이다 — 도착하면 지금의 필터로 거른다.
  end;

  if not FNodesValid or (FNodesFolder <> FRootFolder) or (FNodesShowFiles <> FShowFiles) then
  begin
    ReloadItems;

    Exit;
  end;

  ClearItems;
  BuildItemsFromNodes;
  DoLoaded;
end;

procedure TSCShellListView.BuildItemsFromNodes;
begin
  BeginUpdate;   { 대량 추가 — 레이아웃 1회만(O(N²) 방지) }
  try
    { 주의: <c>..</c> 는 <b>맨 앞</b>이다 — 탐색기·명령 프롬프트가 그 자리에 두고, 정렬해도
      맨 위에 남는다. 올라갈 곳이 없으면 내지 않는다(ShowParentItem 의 설명 참조). }
    FHasParentRow := FShowParentItem and HasParentFolder;

    if FHasParentRow then
    begin
      var LUp := AddItem('..');
      LUp.SubItems.Add('');
      LUp.SubItems.Add('');
      LUp.SubItems.Add('');
    end;

    for var LSn in FAllNodes do
    begin
      { 형식 필터는 파일에만 — 폴더를 거르면 탐색 자체가 막힌다.
        이름 검색은 폴더에도 적용한다(탐색기의 검색과 같은 감각). }
      var LDrop := not LSn.IsFolder and not MatchesMask(LSn.DisplayName);

      { 주의: 폴더를 내지 않기로 했으면 여기서 뗀다 — 열거 쪽에는 「파일만」을 부탁할 인자가 없다. }
      if LSn.IsFolder and not FShowFolders then
      begin
        LDrop := True;
      end;

      if not LDrop and (FNameFilter <> '') then
      begin
        LDrop := not ContainsText(LSn.DisplayName, FNameFilter);
      end;

      if LDrop then
      begin
        Continue;
      end;

      var LIt := AddItem(LSn.DisplayName);
      LIt.Data     := LSn;
      LIt.OwnsData := False;   // 노드의 주인은 FAllNodes 다

      { 크기: 폴더는 빈 문자열, 파일은 사람친화 크기 }
      if LSn.IsFolder then
      begin
        LIt.SubItems.Add('');
      end
      else
      begin
        LIt.SubItems.Add(FormatShellSize(LSn.Size));
      end;

      LIt.SubItems.Add(LSn.TypeName);

      { 수정일: 0 이면 빈 문자열 }
      if LSn.Modified = 0 then
      begin
        LIt.SubItems.Add('');
      end
      else
      begin
        LIt.SubItems.Add(FormatDateTime('yyyy-mm-dd hh:nn', LSn.Modified));
      end;
    end;
  finally
    EndUpdate;
  end;
end;

procedure TSCShellListView.SetRootFolder(const AValue: string);
begin
  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  { 순환 갱신 방지: 동일 경로이면 즉시 반환(트리-리스트 동기 시 무한루프 차단) }
  if FRootFolder = AValue then
  begin
    Exit;
  end;

  FRootFolder := AValue;
  ReloadItems;

  if Assigned(FOnFolderChanged) then
  begin
    FOnFolderChanged(Self);
  end;
end;

procedure TSCShellListView.SetFileMask(const AValue: string);
begin
  if FFileMask = AValue then
  begin
    Exit;
  end;

  FFileMask := AValue;
  RefilterItems;
end;

procedure TSCShellListView.SetNameFilter(const AValue: string);
begin
  if FNameFilter = AValue then
  begin
    Exit;
  end;

  FNameFilter := AValue;
  RefilterItems;
end;

procedure TSCShellListView.SetShowFolders(AValue: Boolean);
begin
  if FShowFolders = AValue then
  begin
    Exit;
  end;

  FShowFolders := AValue;
  RefilterItems;
end;

procedure TSCShellListView.SetShowParentItem(AValue: Boolean);
begin
  if FShowParentItem = AValue then
  begin
    Exit;
  end;

  FShowParentItem := AValue;
  RefilterItems;
end;

function TSCShellListView.HasParentFolder: Boolean;
begin
  { 주의: 셸 네임스페이스에 물어야 한다 — 드라이브 루트('C:\')의 부모는 「내 PC」이지 없음이
    아니다. 경로 문자열을 자르는 옛 판정은 거기서 False 를 주어 <c>..</c> 줄을 내지 않았다. }
  Result := (FRootFolder <> '') and (SCShellParentOf(FRootFolder) <> '');
end;

procedure TSCShellListView.SetShowFiles(AValue: Boolean);
begin
  if FShowFiles = AValue then
  begin
    Exit;
  end;

  FShowFiles := AValue;
  ReloadItems;
end;

function TSCShellListView.ItemIconBitmap(AIndex: Integer): ID2D1Bitmap;
begin
  Result := nil;

  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  { 디바이스 세대 변화(디바이스 로스/재생성) 감지 → 아이콘 캐시 무효화.
    RenderTarget in-place 재생성으로 D2D 포인터는 불변 → DeviceGeneration 으로 감지. }
  if Assigned(D2D) and (D2D.DeviceGeneration <> FLastDeviceGen) then
  begin
    FLastDeviceGen := D2D.DeviceGeneration;
    FIconCache.Invalidate;
  end;

  if not Assigned(D2D) then
  begin
    Exit;
  end;

  { 주의: <c>..</c> 줄은 셸 노드가 없다 — 폴더 아이콘을 속성만으로 물어 쓴다(디스크를 보지 않는다). }
  if FHasParentRow and (AIndex = 0) then
  begin
    if FParentIconIndex < 0 then
    begin
      var LInfo: TSHFileInfo;
      FillChar(LInfo, SizeOf(LInfo), 0);

      if SHGetFileInfo('folder', FILE_ATTRIBUTE_DIRECTORY, LInfo, SizeOf(LInfo),
        SHGFI_SYSICONINDEX or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES) <> 0 then
      begin
        FParentIconIndex := LInfo.iIcon;
      end;
    end;

    if FParentIconIndex >= 0 then
    begin
      Result := FIconCache.IconBitmap(FParentIconIndex, MulDiv(16, CurrentPPI, 96), D2D);
    end;

    Exit;
  end;

  if not (Items[AIndex].Data is TSCShellNode) then
  begin
    Exit;
  end;

  var LSize := 16;

  if ViewStyle = lvsLargeIcon then
  begin
    LSize := 32;
  end;

  Result := FIconCache.IconBitmap(
    TSCShellNode(Items[AIndex].Data).SysIconIndex,
    MulDiv(LSize, CurrentPPI, 96),
    D2D);
end;

function TSCShellListView.SelectedPath: string;
begin
  Result := '';
  if (SelectedIndex < 0) or (SelectedIndex >= Count) then
  begin
    Exit;
  end;

  if Items[SelectedIndex].Data is TSCShellNode then
  begin
    Result := TSCShellNode(Items[SelectedIndex].Data).PathName;
  end;
end;

function TSCShellListView.SelectedPaths: TArray<string>;
begin
  Result := [];

  for var I in SelectedIndices do
  begin
    if Items[I].Data is TSCShellNode then
    begin
      Result := Result + [TSCShellNode(Items[I].Data).PathName];
    end;
  end;
end;

procedure TSCShellListView.GoUp;
begin
  if FRootFolder = '' then
  begin
    Exit;
  end;

  { 주의: <b>한 단계는 셸 네임스페이스가 정한다</b>. 경로 문자열을 자르면
    <c>C:\</c> 에서 「내 PC」를 건너뛰고 바탕화면으로 <b>두 단계</b> 올라간다
    (<c>C:\Users</c> → <c>C:\</c> → <b>바탕화면</b>). 자세한 근거는
    <see cref="SCShellParentOf"/> 의 설명에 있다. }
  RootFolder := SCShellParentOf(FRootFolder);
end;

procedure TSCShellListView.RefreshFolder;
begin
  ReloadItems;
end;

procedure TSCShellListView.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;

  { 주의: <c>..</c> 를 <b>좌표로</b> 받는다.
    <see cref="DblClick"/> 는 <c>SelectedIndex</c> 에 기대는데, 그 값이 이 줄을 가리키지
    <b>않는</b> 순간이 있다 — 그러면 조용히 아무 일도 일어나지 않는다. 눌린 자리는 어긋날 수
    없으므로 이쪽을 <b>주된 길</b>로 둔다(<c>DblClick</c> 쪽은 키보드 경로를 위해 남긴다). }
  if FHasParentRow and (AButton = mbLeft) and (ssDouble in AShift) and (IndexAt(AX, AY) = 0) then
  begin
    GoUp;

    Exit;
  end;

  if (AButton <> mbRight) or (not FAllowShellMenu) then
  begin
    Exit;
  end;

  { 주의: 오른쪽 클릭은 선택을 옮기지 않는다 — 눌린 항목을 먼저 선택해야 메뉴 대상이 맞는다.
    그대로 두면 A 가 선택된 채 B 를 눌러 「삭제」를 고르면 A 가 지워진다. 빈 곳이면 메뉴를 띄우지 않는다. }
  var LHit := IndexAt(AX, AY);
  if LHit < 0 then
  begin
    Exit;
  end;

  SelectedIndex := LHit;

  var LPath := SelectedPath;
  if LPath = '' then
  begin
    Exit;
  end;

  var LPt := ClientToScreen(Point(AX, AY));
  SCShowShellContextMenu(Handle, LPath, LPt.X, LPt.Y);
end;

procedure TSCShellListView.DblClick;
begin
  if csDestroying in ComponentState then
  begin
    Exit;
  end;

  { 주의: <c>..</c> 줄 — 셸 노드가 없으므로 아래 판정에 걸리지 않는다. 여기서 먼저 받는다.
    주의: <b>인덱스가 아니라 <u>내용</u>으로 가른다</b>: 셸 노드가 없는 줄은 이것뿐이다.
    <c>SelectedIndex = 0</c> 으로 보던 판은 선택이 그 줄에 있지 <b>않은</b> 순간(더블클릭의
    두 번째 누름에서 선택이 아직 옮겨지지 않은 경우 등)에 조용히 새어 나갔다. }
  if FHasParentRow and (SelectedIndex >= 0) and (SelectedIndex < Count) and
    not (Items[SelectedIndex].Data is TSCShellNode) then
  begin
    GoUp;

    Exit;
  end;

  if (SelectedIndex >= 0) and (SelectedIndex < Count) then
  begin
    var LItem := Items[SelectedIndex];

    if LItem.Data is TSCShellNode then
    begin
      var LNode := TSCShellNode(LItem.Data);

      if LNode.IsFolder then
      begin
        { 폴더: 진입(RootFolder 변경) — inherited 호출 안 함(OnItemDblClick 억제) }
        RootFolder := LNode.PathName;
        Exit;
      end;

      { 파일 실행은 opt-in 이다. 꺼져 있으면 OnItemDblClick 만 발생시킨다. }
      if FAllowExecute and SCShellExecuteItem(LNode.PathName) then
      begin
        Exit;
      end;
    end;
  end;

  { 파일 또는 선택 없음: 기본 동작(OnItemDblClick 발생) }
  inherited;
end;

{$ENDREGION}

end.
