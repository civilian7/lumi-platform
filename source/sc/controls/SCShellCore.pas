unit SCShellCore;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.D2D1,
  Winapi.ShlObj,
  Winapi.ShellAPI,
  Winapi.ActiveX,
  Winapi.CommCtrl,
  Vcl.Shell.ShellCtrls,
  SCAsync,
  SCDirect2D;
{$ENDREGION}

type
  /// <summary>
  ///   셸 항목의 특수 분류(탐색기식 트리에서 표시 필터링에 사용).
  ///   바탕화면 루트의 자식만 sikThisPC/sikNetwork 등으로 분류되고,
  ///   일반 파일시스템 폴더·파일은 sikNormal 이다.
  /// </summary>
  TSCShellItemKind = (
    sikNormal,
    sikThisPC,
    sikNetwork,
    sikLinux,
    sikRecycleBin,
    sikControlPanel,
    sikQuickAccess,
    sikOther
  );

  /// <summary>
  ///   셸 항목 하나를 나타내는 경량 노드.
  ///   DisplayName·PathName·IsFolder·SysIconIndex·Size·Modified·TypeName 과
  ///   AbsoluteID(절대 PIDL — 이 노드가 소유)를 보유한다.
  /// </summary>
  TSCShellNode = class
  private
    FAbsoluteID: PItemIDList;
    FDisplayName: string;
    FIsFolder: Boolean;
    FModified: TDateTime;
    FPathName: string;
    FSize: Int64;
    FSpecialKind: TSCShellItemKind;
    FSysIconIndex: Integer;
    FSysIconResolved: Boolean;
    FTypeName: string;

    function GetSysIconIndex: Integer;
  public
    destructor Destroy; override;
    /// <summary>절대 PIDL. 이 노드가 소유하며 소멸 시 CoTaskMemFree 로 해제된다.</summary>
    property AbsoluteID: PItemIDList read FAbsoluteID;
    /// <summary>셸에서 표시되는 이름.</summary>
    property DisplayName: string read FDisplayName;
    /// <summary>폴더 여부.</summary>
    property IsFolder: Boolean read FIsFolder;
    /// <summary>특수 분류(내 PC/네트워크/Linux/휴지통 등). 일반 항목은 sikNormal.</summary>
    property SpecialKind: TSCShellItemKind read FSpecialKind;
    /// <summary>파일 수정 시각. 폴더이거나 정보 조회 실패 시 0.</summary>
    property Modified: TDateTime read FModified;
    /// <summary>원시 파싱 이름. 파일시스템 항목은 전체 경로("C:\..."), 가상 폴더는 "::{GUID}". ParseDisplayName 으로 재해석 가능.</summary>
    property PathName: string read FPathName;
    /// <summary>파일 크기(바이트). 폴더 또는 조회 실패 시 -1.</summary>
    property Size: Int64 read FSize;
    /// <summary>시스템 이미지 리스트의 아이콘 인덱스.</summary>
    /// <remarks>
    ///   주의: <b>처음 읽을 때</b> 셸에 물어 캐시한다. 아이콘은 화면에 보이는 행에만 필요한데
    ///   열거 시점에 전부 조회하면 폴더 하나 여는 데 그 비용을 다 치른다
    ///   (System32 5184개 기준 1.2초). 목록은 대개 수십 행만 보인다.
    /// </remarks>
    property SysIconIndex: Integer read GetSysIconIndex;
    /// <summary>셸에서 반환하는 파일 형식 이름(예: "텍스트 문서").</summary>
    property TypeName: string read FTypeName;
  end;

/// <summary>APath 경로('' 이면 Desktop 루트)의 자식 셸 항목을 열거한다.</summary>
/// <param name="APath">열거할 폴더 경로. 빈 문자열이면 바탕화면 루트를 사용한다.</param>
/// <param name="AIncludeFiles">True 이면 파일도 포함, False 이면 폴더만 포함.</param>
/// <returns>
///   폴더 우선 · 이름순으로 정렬된 TSCShellNode 소유 리스트.
///   호출자가 Free 해야 한다.
/// </returns>
function SCEnumShellChildren(const APath: string; AIncludeFiles: Boolean): TObjectList<TSCShellNode>;

type
  /// <summary><see cref="SCEnumShellChildrenAsync"/> 의 결과를 받는 콜백. 메인 스레드에서 불린다.</summary>
  /// <remarks>
  ///   주의: <b>리스트를 <c>Free</c> 하지 않는다</b> — 콜백이 끝나면 호출한 쪽이 해제한다.
  ///   노드를 컨트롤로 넘길 거면 동기 판과 똑같이 <c>OwnsObjects := False</c> 로 내리고 옮긴다.
  /// </remarks>
  TSCShellEnumDoneProc = reference to procedure(AItems: TObjectList<TSCShellNode>);

/// <summary>
///   <see cref="SCEnumShellChildren"/> 을 <b>워커 스레드</b>에서 돌리고, 결과를 메인 스레드의
///   <paramref name="AOnDone"/> 으로 넘깁니다. 폴더를 여는 동안 UI 가 멈추지 않습니다.
/// </summary>
/// <param name="APath">열거할 폴더 경로. 빈 문자열이면 바탕화면 루트.</param>
/// <param name="AIncludeFiles">True 이면 파일도 포함, False 이면 폴더만.</param>
/// <param name="AAlive">
///   요청한 컨트롤의 생존 표식. 컨트롤이 소멸자에서 <c>Alive := False</c> 로 내리면 결과는
///   버려진다(<c>nil</c> 을 주면 검사하지 않는다).
/// </param>
/// <param name="AOnDone">결과를 받을 콜백. 메인 스레드에서 정확히 한 번 불린다.</param>
/// <remarks>
///   주의: <b>왜 「전체 열거」를 통째로 워커에 넣는가</b>: 비싼 것이 우리 코드가 아니라
///   <b>셸 COM 의 항목당 호출</b>이기 때문이다(386개 파일 폴더 216ms 중
///   <c>GetDisplayNameOf</c> 81ms · 형식 이름 79ms · 속성 24ms — 우리 코드는 합쳐서 5ms 미만).
///   더 빠르게 만들 길이 없으니 <b>UI 스레드에서 치우는 것</b>이 유일한 처방이다.
///   <para>주의: <b>PIDL 과 <c>IShellFolder</c> 는 스레드를 넘지 않는다</b> — 워커가 아파트를 열고,
///   바인딩·열거·정렬까지 그 안에서 끝낸 뒤 <see cref="TSCShellNode"/> 만 넘긴다(문자열과
///   PIDL 복사본뿐이라 넘겨도 안전하다).</para>
///   <para>주의: 결과 리스트는 콜백이 돌아온 뒤 <b>이 함수가</b> 해제한다. 버려질 때(표식이 내려간
///   경우)도 해제하므로 누수가 없다.</para>
/// </remarks>
procedure SCEnumShellChildrenAsync(const APath: string; AIncludeFiles: Boolean;
  const AAlive: ISCAliveToken; const AOnDone: TSCShellEnumDoneProc);

/// <summary>
///   셸 네임스페이스에서 <b>바로 위 부모</b>의 파싱 이름을 돌려줍니다.
///   올라갈 곳이 없으면(바탕화면 루트이거나 그 직속) 빈 문자열입니다.
/// </summary>
/// <param name="APath">지금 폴더의 파싱 이름. 전체 경로 또는 <c>"::{GUID}"</c>.</param>
/// <returns>부모의 파싱 이름. 부모가 바탕화면이거나 해석에 실패하면 빈 문자열.</returns>
/// <remarks>
///   주의: <b>경로 문자열을 자르면 안 된다</b> — <c>"C:\"</c> 의 부모는 상위 경로가 아니라
///   <b>「내 PC」</b>이고 그 부모가 바탕화면이다. <c>TPath.GetDirectoryName</c> 은
///   <c>"C:\"</c> 에서 빈 문자열을 주므로, 그 값으로 올라가면 <b>「내 PC」를 건너뛰고
///   두 단계</b> 올라간다(<c>C:\Users</c> → <c>C:\</c> → <b>바탕화면</b>).
///   <para>그래서 절대 PIDL 의 <b>마지막 SHITEMID 하나</b>만 떼어 부모를 구한다 — 가상 폴더·
///   드라이브·라이브러리에서 탐색기와 같은 한 단계가 된다.</para>
/// </remarks>
function SCShellParentOf(const APath: string): string;

/// <summary>
///   셸 항목을 기본 동작으로 엽니다(탐색기에서 더블클릭한 것과 같습니다) —
///   문서는 연결 프로그램으로, 실행 파일은 실행됩니다.
/// </summary>
/// <remarks>
///   주의: <b>실제로 프로그램을 실행</b>합니다. 호출부는 사용자의 명시적 동작(더블클릭·메뉴
///   선택)에서만 부르고, 컨트롤에서는 opt-in 프로퍼티 뒤에 두십시오.
/// </remarks>
/// <param name="APath">파일 또는 폴더의 전체 경로. 가상 폴더("::{GUID}")는 열 수 없습니다.</param>
/// <returns>셸이 실행을 받아들였으면 True.</returns>
function SCShellExecuteItem(const APath: string): Boolean;

/// <summary>
///   셸 항목의 <b>윈도우 기본 컨텍스트 메뉴</b>를 화면 좌표에 띄우고, 사용자가 고른
///   명령을 실행합니다(열기·보내기·속성·삭제 등 탐색기와 동일한 목록).
/// </summary>
/// <remarks>
///   주의: 메뉴에는 <b>삭제·이름 바꾸기처럼 되돌리기 어려운 명령</b>이 들어 있습니다.
///   컨트롤에서는 opt-in 프로퍼티 뒤에 두고 기본값은 꺼 두십시오.
/// </remarks>
/// <param name="AOwner">메뉴를 소유할 창 핸들. 0 이면 아무 것도 하지 않습니다.</param>
/// <param name="APath">대상 경로.</param>
/// <param name="AX">화면 X 좌표.</param>
/// <param name="AY">화면 Y 좌표.</param>
/// <returns>메뉴가 떴으면 True(명령을 골랐는지와 무관).</returns>
function SCShowShellContextMenu(AOwner: HWND; const APath: string; AX, AY: Integer): Boolean;

/// <summary>
///   시스템 이미지 리스트 핸들을 반환합니다.
///   SHGetFileInfo 의 SHGFI_SYSICONINDEX 플래그를 이용해 Windows 가 관리하는
///   전역 이미지 리스트를 가져옵니다. 반환된 핸들은 시스템 소유이며 해제하지 않습니다.
/// </summary>
/// <param name="ALarge">True 이면 32×32 대형, False 이면 16×16 소형 아이콘 리스트.</param>
/// <returns>시스템 이미지 리스트 핸들. 실패 시 0.</returns>
function SystemImageList(ALarge: Boolean): HIMAGELIST;

type
  /// <summary>
  ///   셸 아이콘 D2D 비트맵 캐시. 트리·리스트 컨트롤이 컨트롤별로 보유한다.
  ///   디바이스 로스 시 Invalidate 로 캐시를 비운 뒤 다음 렌더에서 자동 재생성된다.
  /// </summary>
  TSCShellIconCache = class
private
  FCache: TDictionary<Int64, ID2D1Bitmap>;
public
  constructor Create;
  destructor Destroy; override;
  /// <summary>
  ///   시스템 아이콘 인덱스와 크기에 해당하는 D2D 비트맵을 반환합니다.
  ///   캐시 히트 시 즉시 반환. 미스 시 ImageList_GetIcon → WIC 변환 후 캐시.
  ///   변환 실패(nil) 도 캐시하여 동일 키의 반복 시도를 방지합니다.
  /// </summary>
  /// <param name="ASysIconIndex">시스템 이미지 리스트의 아이콘 인덱스.</param>
  /// <param name="ASizePx">요청 크기(픽셀). 크기에 맞는 시스템 이미지 리스트(소형 16/대형 32/특대 48/점보 256)를 선택해 고DPI에서도 선명합니다.</param>
  /// <param name="AD2D">비트맵 생성에 사용할 D2D 캔버스.</param>
  /// <returns>D2D 비트맵. 변환 실패 또는 캐시에 nil 저장된 경우 nil.</returns>
  function IconBitmap(ASysIconIndex, ASizePx: Integer; AD2D: TSCD2DCanvas): ID2D1Bitmap;
  /// <summary>
  ///   캐시를 전부 비웁니다. D2D 디바이스 로스(렌더타깃 재생성) 후 호출하십시오.
  /// </summary>
  procedure Invalidate;
end;

resourcestring
  SShellCoreEnumFailedFormat = '셸 열거 실패: %s (%s: %s)';

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.Generics.Defaults,
  SCLog,
  SCUtils,
  SCLang;
{$ENDREGION}

function SystemImageList(ALarge: Boolean): HIMAGELIST;
var
  LInfo: TSHFileInfo;
begin
  var LFlags: UINT := SHGFI_SYSICONINDEX;

  if ALarge then
  begin
    LFlags := LFlags or SHGFI_LARGEICON;
  end
  else
  begin
    LFlags := LFlags or SHGFI_SMALLICON;
  end;

  Result := HIMAGELIST(SHGetFileInfo('C:\', 0, LInfo, SizeOf(LInfo), LFlags));
end;

const
  SC_IID_IImageList: TGUID = '{46EB5926-582E-4017-9FDF-E8998DAA0950}';

// 요청 픽셀 크기에 맞는 시스템 이미지 리스트(SMALL/LARGE/EXTRALARGE/JUMBO)에서
// 아이콘 핸들을 추출한다. 고DPI(150/200%)에서 16/32 고정 아이콘 업스케일로 흐려지는
// 문제를 방지 — 타깃보다 같거나 큰 원본 리스트를 골라 다운스케일(선명)하게 한다.
// 반환 HICON 은 호출자가 DestroyIcon 으로 해제. 실패 시 0.
function SizedSystemIcon(ASizePx, AIndex: Integer): HICON;
var
  LShil: Integer;
  LListPtr: Pointer;
begin
  Result := 0;

  if ASizePx <= 16 then
  begin
    LShil := SHIL_SMALL;
  end
  else
  if ASizePx <= 32 then
  begin
    LShil := SHIL_LARGE;
  end
  else
  if ASizePx <= 48 then
  begin
    LShil := SHIL_EXTRALARGE;
  end
  else
  begin
    LShil := SHIL_JUMBO;
  end;

  // SHGetImageList 의 out 은 Pointer 형 — 원시 포인터로 받고 사용 후 _Release.
  // IImageList 인터페이스 포인터는 HIMAGELIST 와 호환되어 ImageList_GetIcon 에 그대로 전달.
  LListPtr := nil;
  if Succeeded(SHGetImageList(LShil, SC_IID_IImageList, LListPtr)) and (LListPtr <> nil) then
  begin
    try
      Result := ImageList_GetIcon(HIMAGELIST(LListPtr), AIndex, ILD_TRANSPARENT);
    finally
      IUnknown(LListPtr)._Release;   // SHGetImageList 가 부여한 참조 해제
    end;
  end;
end;

{$REGION 'TSCShellIconCache'}
constructor TSCShellIconCache.Create;
begin
  inherited Create;
  FCache := TDictionary<Int64, ID2D1Bitmap>.Create;
end;

destructor TSCShellIconCache.Destroy;
begin
  FreeAndNil(FCache);
  inherited Destroy;
end;

function TSCShellIconCache.IconBitmap(ASysIconIndex, ASizePx: Integer; AD2D: TSCD2DCanvas): ID2D1Bitmap;
begin
  var LKey := (Int64(ASysIconIndex) shl 16) or ASizePx;

  if FCache.TryGetValue(LKey, Result) then
  begin
    Exit;
  end;

  var LIcon := SizedSystemIcon(ASizePx, ASysIconIndex);

  if LIcon <> 0 then
  begin
    try
      Result := AD2D.CreateBitmapFromHIcon(LIcon);
    finally
      DestroyIcon(LIcon);
    end;
  end;

  FCache.Add(LKey, Result);
end;

procedure TSCShellIconCache.Invalidate;
begin
  FCache.Clear;
end;
{$ENDREGION}

{$REGION 'TSCShellNode'}
destructor TSCShellNode.Destroy;
begin
  if FAbsoluteID <> nil then
  begin
    CoTaskMemFree(FAbsoluteID);
    FAbsoluteID := nil;
  end;

  inherited Destroy;
end;

function TSCShellNode.GetSysIconIndex: Integer;
begin
  if FSysIconResolved then
  begin
    Result := FSysIconIndex;
    Exit;
  end;

  { 실패해도 다시 묻지 않는다 — 못 얻는 항목을 그릴 때마다 셸을 두드리면
    스크롤이 그만큼 느려진다. }
  FSysIconResolved := True;
  FSysIconIndex := 0;

  var LSfi: TSHFileInfo;
  FillChar(LSfi, SizeOf(LSfi), 0);

  // 가상 항목(::{GUID})은 경로가 없으므로 PIDL 로 묻는다.
  // (중괄호 주석 안에 '}' 가 있으면 거기서 주석이 닫힌다 — 그래서 // 로 쓴다.)
  if (FPathName = '') or FPathName.StartsWith('::') then
  begin
    if FAbsoluteID <> nil then
    begin
      if SHGetFileInfo(PChar(FAbsoluteID), 0, LSfi, SizeOf(LSfi),
           SHGFI_PIDL or SHGFI_SYSICONINDEX or SHGFI_SMALLICON) <> 0 then
      begin
        FSysIconIndex := LSfi.iIcon;
      end;
    end;
  end
  else
  begin
    if SHGetFileInfo(PChar(FPathName), 0, LSfi, SizeOf(LSfi),
         SHGFI_SYSICONINDEX or SHGFI_SMALLICON) <> 0 then
    begin
      FSysIconIndex := LSfi.iIcon;
    end;
  end;

  Result := FSysIconIndex;
end;
{$ENDREGION}

// 파일 크기 · 수정 시각 · 형식 이름을 채운다. 접근 실패는 의도적으로 무시한다.
// 확장자 → 셸 형식 이름 캐시.
// 주의: 한 폴더에 같은 확장자가 수백 개씩 있는 것이 보통이라, 확장자 단위로 한 번만
//   물으면 호출 수가 항목 수에서 확장자 종수로 줄어든다(System32: 4984 -> 수십).
var
  GTypeNameCache: TDictionary<string, string> = nil;
  { 주의: 폴더 열거는 풀 스레드에서 돈다 — 큰 폴더를 읽는 중에 폴더를 또 바꾸면 워커 둘이 동시에 이 캐시를 쓰고,
    트리의 동기 열거(메인)와도 겹친다. 잠그지 않으면 재해시 도중의 접근으로 사전이 깨진다. }
  GTypeNameLock: TObject = nil;

/// <summary>확장자로 셸 형식 이름을 얻는다(캐시).</summary>
/// <remarks>
///   주의: <c>SHGFI_USEFILEATTRIBUTES</c> 를 준다 — 실제 파일을 건드리지 말고 <b>확장자만</b>
///   보고 판단하라는 뜻이다. 이것이 없으면 셸이 파일마다 디스크를 열어 확인한다
///   (System32 4984개 기준 2087ms -> 71ms).
/// </remarks>
function ShellTypeNameOf(const AFileName: string): string;
begin
  var LExt := LowerCase(TPath.GetExtension(AFileName));

  { 확장자가 없는 파일은 이름 자체가 형식을 좌우할 수 있어 캐시하지 않는다. }
  if LExt <> '' then
  begin
    TMonitor.Enter(GTypeNameLock);
    try
      if GTypeNameCache.TryGetValue(LExt, Result) then
      begin
        Exit;
      end;
    finally
      TMonitor.Exit(GTypeNameLock);
    end;
  end;

  Result := '';

  var LSfi: TSHFileInfo;
  FillChar(LSfi, SizeOf(LSfi), 0);   // 미초기화 시 실패하면 szTypeName 이 스택 가비지
  if SHGetFileInfo(PChar(AFileName), FILE_ATTRIBUTE_NORMAL, LSfi, SizeOf(LSfi),
       SHGFI_TYPENAME or SHGFI_USEFILEATTRIBUTES) <> 0 then
  begin
    Result := PChar(@LSfi.szTypeName);
  end;

  // 셸에 묻는 동안은 잠그지 않는다 — 같은 확장자를 두 스레드가 함께 물어도 답이 같다.
  if LExt <> '' then
  begin
    TMonitor.Enter(GTypeNameLock);
    try
      GTypeNameCache.AddOrSetValue(LExt, Result);
    finally
      TMonitor.Exit(GTypeNameLock);
    end;
  end;
end;

procedure FillFileInfo(const ANode: TSCShellNode);
begin
  ANode.FSize := -1;

  if ANode.FIsFolder then
  begin
    Exit;
  end;

  if ANode.FPathName = '' then
  begin
    Exit;
  end;

  { 크기·수정 시각을 한 번의 호출로 얻는다.
    주의: TFile.GetSize 와 GetLastWriteTime 은 각각 따로 파일을 조회한다 — 같은 정보를
      두 번 묻는 셈이라 GetFileAttributesEx 한 번으로 합친다(612ms -> 136ms). }
  var LAttr: TWin32FileAttributeData;
  if GetFileAttributesEx(PChar(ANode.FPathName), GetFileExInfoStandard, @LAttr) then
  begin
    ANode.FSize := (Int64(LAttr.nFileSizeHigh) shl 32) or LAttr.nFileSizeLow;

    var LLocal: TSystemTime;
    var LFt: TFileTime;
    if FileTimeToLocalFileTime(LAttr.ftLastWriteTime, LFt) and
       FileTimeToSystemTime(LFt, LLocal) then
    begin
      { 날짜가 유효 범위를 벗어나면(손상된 타임스탬프) 0 으로 둔다. }
      try
        ANode.FModified := SystemTimeToDateTime(LLocal);
      except
        on E: EConvertError do
        begin
          ANode.FModified := 0;
        end;
      end;
    end;
  end;

  // 파일 형식 이름
  try
    ANode.FTypeName := ShellTypeNameOf(ANode.FPathName);
  except
    on E: Exception do
    begin
      // 셸 형식 조회 실패 — 의도적 무시
    end;
  end;
end;

// 부모 SF 기준 자식의 '원시 파싱 이름'(SHGDN_FORPARSING)을 반환한다.
// 파일시스템 항목은 전체 경로("C:\..."), 가상 항목은 "::{GUID}" 형태.
// 주의: TShellFolder.PathName 은 RTL 이 "::{...}" 를 표시 이름으로 되돌리므로
// 분류·내비게이션에 쓸 수 없다 → GetDisplayNameOf 를 직접 호출해 원시값을 얻는다.
function ParseNameOf(const ASF: IShellFolder; APidl: PItemIDList): string;
var
  LSr: TStrRet;
begin
  Result := '';
  FillChar(LSr, SizeOf(LSr), 0);

  if ASF.GetDisplayNameOf(APidl, SHGDN_FORPARSING, LSr) <> S_OK then
  begin
    Exit;
  end;

  case LSr.uType of
    STRRET_WSTR:
    begin
      Result := LSr.pOleStr;
      CoTaskMemFree(LSr.pOleStr);
    end;

    STRRET_OFFSET:
    begin
      Result := string(PAnsiChar(PByte(APidl) + LSr.uOffset));
    end;

    STRRET_CSTR:
    begin
      Result := string(PAnsiChar(@LSr.cStr[0]));
    end;
  end;
end;

// 가상 항목의 파싱 이름("::{GUID}...")을 보고 특수 분류를 판정한다.
function ClassifyShellKind(const APathName: string): TSCShellItemKind;
begin
  Result := sikNormal;

  // 파일시스템 경로("C:\", "::{" 로 시작하지 않음)는 일반 항목
  if (APathName = '') or (Pos('::{', APathName) <> 1) then
  begin
    Exit;
  end;

  var LP := UpperCase(APathName);

  if Pos('20D04FE0-3AEA-1069', LP) > 0 then
  begin
    Result := sikThisPC;
  end
  else
  if (Pos('F02C1A0D-BE21-4350', LP) > 0) or (Pos('208D2C60-3AEA-1069', LP) > 0) then
  begin
    Result := sikNetwork;
  end
  else
  if Pos('B2B4A4D1-2754-4140', LP) > 0 then
  begin
    Result := sikLinux;
  end
  else
  if Pos('645FF040-5081-101B', LP) > 0 then
  begin
    Result := sikRecycleBin;
  end
  else
  if (Pos('26EE0668-A00A-44D7', LP) > 0) or (Pos('21EC2020-3AEA-1069', LP) > 0) then
  begin
    Result := sikControlPanel;
  end
  else
  if (Pos('679F85CB-0220-4080', LP) > 0)   // 즐겨찾기(Quick access)
  or (Pos('F874310E-B6B7-47DC', LP) > 0)   // 홈(Home)
  or (Pos('E88865EA-0E1C-4E20', LP) > 0)   // 갤러리(Gallery)
  or (Pos('031E4825-7B94-4DC3', LP) > 0)   // 라이브러리(Libraries)
  or (Pos('5399E694-6CE5-4D6C', LP) > 0)   // 동영상 등 가상 라이브러리 중복
  or (Pos('2CC5CA98', LP) > 0) then        // "이 컴퓨터 정보" 도움말 링크
  begin
    Result := sikQuickAccess;   // Windows11 셸 의사-루트 — 항상 숨김
  end
  else
  begin
    Result := sikOther;
  end;
end;

// APath 경로('' 이면 바탕화면 루트 — 탐색기처럼 내 PC/네트워크/Linux 등이 최상위)를
// 나타내는 TShellFolder 를 생성한다. 반환값이 nil 이 아니면 호출자가 Free 해야 한다.
function PathToShellFolder(const APath: string): TShellFolder;
var
  LDesktop: IShellFolder;
  LPidl: PItemIDList;
  LEaten: ULONG;
  LAttr: ULONG;
begin
  Result := nil;

  if SHGetDesktopFolder(LDesktop) <> S_OK then
  begin
    Exit;
  end;

  if APath = '' then
  begin
    // 바탕화면 루트 PIDL 획득(탐색기 트리 최상위 = 바탕화면 네임스페이스)
    if SHGetSpecialFolderLocation(0, CSIDL_DESKTOP, LPidl) = S_OK then
    begin
      try
        Result := TShellFolder.Create(nil, LPidl, LDesktop);
      finally
        CoTaskMemFree(LPidl);
      end;
    end;

    Exit;
  end;

  LAttr := 0;

  if LDesktop.ParseDisplayName(0, nil, PWideChar(APath), LEaten, LPidl, LAttr) <> S_OK then
  begin
    Exit;
  end;

  try
    Result := TShellFolder.Create(nil, LPidl, LDesktop);
  finally
    CoTaskMemFree(LPidl);
  end;
end;

function SCEnumShellChildren(const APath: string; AIncludeFiles: Boolean): TObjectList<TSCShellNode>;
var
  LFolder: TShellFolder;
  LHolder: TShellFolder;
  LFolderSF: IShellFolder;
  LSortDesktop: IShellFolder;
  LSortSF: IShellFolder;   { 비교자가 캡처한다 — 인라인 변수는 캡처 불가 }
  LEnum: IEnumIDList;
  LChildPidl: PItemIDList;
  LFetched: ULONG;
  LFlags: DWORD;
begin
  Result := TObjectList<TSCShellNode>.Create(True);
  LFolder := PathToShellFolder(APath);

  if LFolder = nil then
  begin
    Exit;
  end;

  LHolder := nil;
  try
    // 이 폴더 '자신' 의 IShellFolder 를 확보한다.
    // 주의: TShellFolder.ShellFolder 는 '부모' SF 라서 그대로 EnumObjects 하면
    // 부모의 자식(예: Desktop 내용)이 열거된다 → 반드시 이 폴더의 절대 PIDL 로
    // BindToObject 하여 폴더 자신의 SF 를 얻는다("내 PC"·드라이브·일반 폴더 공통).
    // 바탕화면 루트('')는 자기 자신 BindToObject 가 불가하므로 Desktop SF 를 직접 사용.
    LFolderSF := nil;

    if APath = '' then
    begin
      SHGetDesktopFolder(LFolderSF);
    end
    else
    begin
      LFolder.ShellFolder.BindToObject(LFolder.AbsoluteID, nil, IID_IShellFolder, Pointer(LFolderSF));
    end;

    if LFolderSF = nil then
    begin
      Exit;
    end;

    // 자식의 DisplayName/IsFolder 는 RTL 에서 child.ParentShellFolder
    // (= 부모 TShellFolder 의 .ShellFolder)로 해석된다. PathToShellFolder 가 만든
    // LFolder 의 .ShellFolder 는 Desktop 이라 드라이브 등 '가상 항목'의 이름이 빈다.
    // → .ShellFolder 가 LFolderSF 인 홀더를 만들어 자식의 부모로 사용한다.
    LHolder := TShellFolder.Create(nil, LFolder.AbsoluteID, LFolderSF);

    LFlags := SHCONTF_FOLDERS;

    if AIncludeFiles then
    begin
      LFlags := LFlags or SHCONTF_NONFOLDERS;
    end;

    if LFolderSF.EnumObjects(0, LFlags, LEnum) <> S_OK then
    begin
      Exit;
    end;

    // IEnumIDList.Next 가 반환하는 child PIDL 은
    // TShellFolder.Create 내부에서 CopyPIDL 로 복사된다.
    // 자식 TShellFolder 는 '이 폴더의 SF(LFolderSF)' 를 부모로 생성해야
    // DisplayName/PathName/Icon 이 올바르게 해석된다.
    // AbsoluteID(FFullPIDL) 는 TShellFolder 가 소유하므로
    // ILClone 으로 별도 복제본을 노드에 보유한다.
    while LEnum.Next(1, LChildPidl, LFetched) = S_OK do
    begin
      try
        var LChild := TShellFolder.Create(LHolder, LChildPidl, LFolderSF);
        try
          var LNode := TSCShellNode.Create;
          try
            LNode.FDisplayName  := LChild.DisplayName;
            LNode.FIsFolder     := LChild.IsFolder;
            // 원시 파싱 이름(전체 경로 또는 "::{GUID}") — 분류·내비게이션에 사용
            LNode.FPathName     := ParseNameOf(LFolderSF, LChildPidl);
            { 주의: 아이콘 인덱스는 여기서 묻지 않는다 — SysIconIndex 를 처음 읽을 때
              (즉 화면에 그릴 때) 해석한다. 열거 시점 조회는 System32 에서만 1.2초였다. }
            LNode.FAbsoluteID   := ILClone(LChild.AbsoluteID);
            LNode.FSpecialKind  := ClassifyShellKind(LNode.FPathName);
            FillFileInfo(LNode);
            Result.Add(LNode);   // 성공 시 소유권 리스트로 이전
          except
            LNode.Free;
            raise;
          end;
        finally
          LChild.Free;
        end;
      finally
        { TShellFolder.Create 가 예외를 던져도 IEnumIDList.Next 가 할당한 PIDL 을 반드시 해제한다. }
        CoTaskMemFree(LChildPidl);
        LChildPidl := nil;
      end;
    end;
  finally
    LHolder.Free;   // nil-safe
    LFolder.Free;
  end;

  // 정렬: 폴더 우선 → 셸 네이티브 순서(IShellFolder.CompareIDs) — 탐색기와 동일.
  // CompareIDs 는 드라이브를 문자순(C:→D:→E:)으로, 특수 폴더를 셸 표준 순서로 정렬한다.
  // (단순 DisplayName 알파벳 정렬은 한글 드라이브명 등에서 탐색기와 순서가 어긋난다.)
  //
  // 주의: 비교는 '이 폴더 자신의 SF' 에 '자식(상대) PIDL' 로 묻는다.
  //   CompareIDs 는 원래 자기 폴더 기준 상대 PIDL 을 받는 API 다. 데스크톱 SF 에
  //   절대 PIDL 을 주면 비교 한 번마다 루트부터 폴더 사슬을 다시 풀어 내려간다 —
  //   C:\Windows\System32(5184개) 정렬이 55초에서 61ms 로, 900배 차이가 났다.
  //   ILFindLastID 는 절대 PIDL 안의 마지막 SHITEMID 를 가리키므로 별도 할당이 없다.
  if LFolderSF <> nil then
  begin
    LSortSF := LFolderSF;
  end
  else
  begin
    SHGetDesktopFolder(LSortDesktop);
    LSortSF := LSortDesktop;
  end;

  Result.Sort(TComparer<TSCShellNode>.Construct(
    function(const A, B: TSCShellNode): Integer
    begin
      if A.IsFolder <> B.IsFolder then
      begin
        Result := Ord(B.IsFolder) - Ord(A.IsFolder);
        Exit;
      end;

      if (LSortSF <> nil) and (A.AbsoluteID <> nil) and (B.AbsoluteID <> nil) then
      begin
        // CompareIDs 는 HRESULT 의 하위 16비트(부호 있는 SHORT)에 비교 결과를 담는다.
        Result := SmallInt(LSortSF.CompareIDs(0,
          ILFindLastID(A.AbsoluteID), ILFindLastID(B.AbsoluteID)));
      end
      else
      begin
        Result := AnsiCompareText(A.DisplayName, B.DisplayName);
      end;
    end));
end;

procedure SCEnumShellChildrenAsync(const APath: string; AIncludeFiles: Boolean;
  const AAlive: ISCAliveToken; const AOnDone: TSCShellEnumDoneProc);
var
  { 워커·메인 양쪽 클로저가 캡처한다 — 인라인 변수는 캡처할 수 없다. }
  LPath: string;
  LIncludeFiles: Boolean;
  LAlive: ISCAliveToken;
  LDone: TSCShellEnumDoneProc;
begin
  if not Assigned(AOnDone) then
  begin
    Exit;
  end;

  LPath := APath;
  LIncludeFiles := AIncludeFiles;
  LAlive := AAlive;
  LDone := AOnDone;

  TSCAsync.Run(
    procedure
    var
      LItems: TObjectList<TSCShellNode>;
    begin
      { 주의: 워커 스레드도 <b>제 아파트를 열어야</b> 셸 COM 을 쓸 수 있다 — 안 열면
        SHGetDesktopFolder 부터 CO_E_NOTINITIALIZED 로 실패해 목록이 통째로 빈다.
        주의: 파일시스템 셸 폴더는 인프로세스라 STA 로 열어도 메시지 펌프가 필요 없다. }
      var LCo := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
      try
        try
          LItems := SCEnumShellChildren(LPath, LIncludeFiles);
        except
          on E: Exception do
          begin
            { 주의: 실패해도 <b>빈 목록으로 완료를 알린다</b> — 알리지 않으면 요청한 컨트롤이
              「적재 중」에 붙박여 다음 요청까지 함께 막힌다. }
            TSCLog.Instance.Error(SRes(@SShellCoreEnumFailedFormat, [LPath, E.ClassName, E.Message]), 'Shell');
            LItems := TObjectList<TSCShellNode>.Create(True);
          end;
        end;
      finally
        { 주의: 성공한 초기화만 되돌린다 — S_FALSE(이미 열려 있음)도 짝을 맞춰야 하고,
          RPC_E_CHANGED_MODE 로 실패했으면 남의 아파트를 닫아서는 안 된다. }
        if Succeeded(LCo) then
        begin
          CoUninitialize;
        end;
      end;

      TSCAsync.Post(
        procedure
        begin
          { 주의: 표식이 내려갔으면(요청한 컨트롤이 죽었으면) <b>여기서 버린다</b> —
            PostAlive 로 미루면 프로시저가 조용히 지워져 리스트를 해제할 사람이 없어진다. }
          if Assigned(LAlive) and not LAlive.Alive then
          begin
            LItems.Free;

            Exit;
          end;

          try
            LDone(LItems);
          finally
            LItems.Free;
          end;
        end);
    end);
end;

function SCShellParentOf(const APath: string): string;
var
  LDesktop: IShellFolder;
  LPidl: PItemIDList;
  LEaten: ULONG;
  LAttr: ULONG;
begin
  Result := '';

  if APath = '' then
  begin
    Exit;   { 바탕화면 루트 — 더 올라갈 곳이 없다 }
  end;

  if SHGetDesktopFolder(LDesktop) <> S_OK then
  begin
    Exit;
  end;

  LPidl := nil;
  LEaten := 0;
  LAttr := 0;

  if LDesktop.ParseDisplayName(0, nil, PChar(APath), LEaten, LPidl, LAttr) <> S_OK then
  begin
    Exit;
  end;

  try
    { 주의: 마지막 SHITEMID <b>하나</b>만 뗀다 — 이것이 「한 단계 위」의 정의다. }
    if not ILRemoveLastID(LPidl) then
    begin
      Exit;   { 이미 바탕화면 자신 }
    end;

    { 떼고 나서 비었으면 부모가 바탕화면이다 — 빈 문자열이 그 뜻이다. }
    if ILIsEmpty(LPidl) then
    begin
      Exit;
    end;

    Result := ParseNameOf(LDesktop, LPidl);
  finally
    CoTaskMemFree(LPidl);
  end;
end;

function SCShellExecuteItem(const APath: string): Boolean;
begin
  // 빈 대상·가상 폴더 방어와 「32 이하는 오류」 판정은 전부 SCShellExecute 안에 있다.
  Result := SCUtils.SCShellExecute(APath);
end;

function SCShowShellContextMenu(AOwner: HWND; const APath: string; AX, AY: Integer): Boolean;
var
  LDesktop: IShellFolder;
  LParent: IShellFolder;
  LPidl: PItemIDList;
  LChild: PItemIDList;
  LMenu: IContextMenu;
  LEaten: LongWord;
  LAttrs: LongWord;
  LCmdInfo: TCMInvokeCommandInfo;
begin
  Result := False;
  if (AOwner = 0) or (APath = '') or APath.StartsWith('::') then
  begin
    Exit;
  end;

  if Failed(SHGetDesktopFolder(LDesktop)) then
  begin
    Exit;
  end;

  LEaten := 0;
  LAttrs := 0;
  if Failed(LDesktop.ParseDisplayName(AOwner, nil, PWideChar(APath), LEaten, LPidl, LAttrs)) then
  begin
    Exit;
  end;

  try
    { IContextMenu 는 <b>부모 폴더</b>에서 자식 PIDL 로 얻는다 — 절대 PIDL 을 그대로
      GetUIObjectOf 에 넘기면 실패한다. }
    if Failed(SHBindToParent(LPidl, IShellFolder, Pointer(LParent), LChild)) then
    begin
      Exit;
    end;

    if Failed(LParent.GetUIObjectOf(AOwner, 1, LChild, IContextMenu, nil, Pointer(LMenu))) then
    begin
      Exit;
    end;

    var LPopup := CreatePopupMenu;
    if LPopup = 0 then
    begin
      Exit;
    end;

    try
      if Failed(LMenu.QueryContextMenu(LPopup, 0, 1, $7FFF, CMF_NORMAL)) then
      begin
        Exit;
      end;

      Result := True;

      { 주의: TPM_RETURNCMD 로 <b>선택만 받아온다</b>. 셸이 직접 실행하게 두면 어느 명령이
        돌았는지 알 수 없다. }
      var LCmd := Integer(TrackPopupMenu(LPopup,
        TPM_LEFTALIGN or TPM_RETURNCMD or TPM_RIGHTBUTTON, AX, AY, 0, AOwner, nil));

      if LCmd <= 0 then
      begin
        Exit;
      end;

      FillChar(LCmdInfo, SizeOf(LCmdInfo), 0);
      LCmdInfo.cbSize := SizeOf(LCmdInfo);
      LCmdInfo.hwnd := AOwner;
      LCmdInfo.lpVerb := MakeIntResourceA(LCmd - 1);   // QueryContextMenu 의 시작 ID 가 1
      LCmdInfo.nShow := SW_SHOWNORMAL;

      LMenu.InvokeCommand(LCmdInfo);
    finally
      DestroyMenu(LPopup);
    end;
  finally
    CoTaskMemFree(LPidl);
  end;
end;

initialization
  { 형식 이름 캐시는 처음 쓸 때 만든다(ShellTypeNameOf). 여기서는 할 일이 없지만
    finalization 은 initialization
  { 캐시와 잠금을 여기서 만든다 — 처음 쓸 때 만들면 두 스레드가 동시에 만들 수 있다. }
  GTypeNameLock := TObject.Create;
  GTypeNameCache := TDictionary<string, string>.Create;

finalization
  FreeAndNil(GTypeNameCache);
  FreeAndNil(GTypeNameLock);

end.
