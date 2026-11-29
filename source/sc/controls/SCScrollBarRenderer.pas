/// <summary>
///   스크롤바의 <b>모양·기하·히트테스트 단일 출처(SSOT)</b>.
///   상태를 갖지 않는 렌더러로, 호출자(스크롤 컨트롤러 / 독립 TSCScrollBar / 그리드 등
///   자체 스크롤을 그리던 컨트롤)가 <see cref="TSCScrollBarState"/> 를 채워 넘기면
///   그리기와 좌표 계산을 모두 여기서 처리한다.
/// </summary>
/// <remarks>
///   <b>Windows 11 표준 2단계 동작</b>을 단일 규격으로 구현한다 — 모든 컨트롤이 동일하게 따른다.
///   <list type="number">
///     <item>숨김 — 마우스가 컨트롤 밖에 있고 포커스도 없으면 아무것도 그리지 않는다.</item>
///     <item>얇은 바 — 컨트롤 위에 마우스가 있거나 포커스를 가지면 <b>썸만</b> 얇게 표시.
///           트랙·화살표는 그리지 않는다.</item>
///     <item>굵은 바 — 마우스가 스크롤바 띠 위로 오면 트랙 + 굵은 썸 + <b>화살표</b>를 표시.</item>
///   </list>
///
///   주의: <b>자리를 차지하는 띠(<c>Bounds</c>)는 얇은 폭(<c>Width</c>=8)으로 고정</b>이고,
///   확장되면 <b>안쪽으로만</b> 확장 폭(<c>WidthExpanded</c>=17)까지 넓어져 내용 위에 겹친다
///   (<see cref="TSCScrollBarRenderer.ActiveBounds"/>). 예약 폭이 변하지 않으므로 호버할 때마다
///   콘텐츠가 리플로우되지 않는다.
/// </remarks>
unit SCScrollBarRenderer;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  System.Types,
  System.Math,
  Winapi.Windows,
  SCDirect2D,
  SCTheme,
  SCColor;
{$ENDREGION}

type
  /// <summary>스크롤바 방향.</summary>
  TSCSBOrientation = (
    sboVertical,
    sboHorizontal
  );

  /// <summary>스크롤바 구성 요소 — 히트테스트 결과.</summary>
  TSCScrollBarPart = (
    sbpNone,
    /// <summary>썸(드래그 손잡이).</summary>
    sbpThumb,
    /// <summary>썸보다 앞쪽 트랙(페이지 뒤로).</summary>
    sbpTrackBefore,
    /// <summary>썸보다 뒤쪽 트랙(페이지 앞으로).</summary>
    sbpTrackAfter,
    /// <summary>시작쪽 화살표(위/왼쪽).</summary>
    sbpArrowLess,
    /// <summary>끝쪽 화살표(아래/오른쪽).</summary>
    sbpArrowMore
  );

  /// <summary>
  ///   마커가 놓일 <b>레인</b>. 트랙 폭(가로바는 높이)을 나눠 서로 다른 의미의 마커가
  ///   겹치지 않게 한다(예: 왼쪽=검색 일치, 오른쪽=오류).
  /// </summary>
  TSCScrollMarkLane = (
    smlFull,     // 트랙 전체 폭
    smlNear,     // 시작쪽 1/3 (세로바=왼쪽, 가로바=위쪽)
    smlCenter,   // 가운데 1/3
    smlFar       // 끝쪽 1/3 (세로바=오른쪽, 가로바=아래쪽)
  );

  /// <summary>마커 모양.</summary>
  TSCScrollMarkShape = (
    smsBar,      // 채운 사각형(기본)
    smsLine,     // 1px 선 — 위치만 표시
    smsDot       // 작은 원
  );

  /// <summary>
  ///   스크롤바 트랙에 겹쳐 그리는 <b>위치 마커</b>. 콘텐츠 전체가 트랙 전체에 대응하는
  ///   개요(overview ruler) 좌표계다 — VS Code 의 검색 일치/오류 표시와 같은 개념.
  /// </summary>
  /// <remarks>
  ///   <c>StartPos</c>/<c>EndPos</c> 는 <b>콘텐츠 좌표</b>(스크롤 축 기준 픽셀)다.
  ///   현재 스크롤 위치와 무관하게 항상 콘텐츠 전체 대비 비율로 배치되므로,
  ///   호출자는 스크롤할 때마다 값을 다시 계산할 필요가 없다.
  /// </remarks>
  TSCScrollMark = record
    /// <summary>시작 위치(콘텐츠 좌표).</summary>
    StartPos: Integer;
    /// <summary>끝 위치(콘텐츠 좌표). StartPos 와 같으면 최소 두께로 그린다.</summary>
    EndPos: Integer;
    /// <summary>색.</summary>
    Color: TColor;
    /// <summary>불투명도(0~1).</summary>
    Alpha: Single;
    /// <summary>레인.</summary>
    Lane: TSCScrollMarkLane;
    /// <summary>모양.</summary>
    Shape: TSCScrollMarkShape;
  end;

  /// <summary>마커 배열.</summary>
  TSCScrollMarks = TArray<TSCScrollMark>;

  /// <summary>스크롤바 렌더 메트릭·알파의 <b>단일 출처</b>. 크기 값은 96 DPI 기준 논리값이므로
  ///   사용 시점에 <c>MulDiv(값, PPI, 96)</c> 으로 스케일한다.
  ///   값을 바꾸면 이 렌더러를 쓰는 모든 컨트롤의 모양이 함께 변한다 — 한쪽에만 복사하지 말 것.</summary>
  TSCScrollBarMetrics = record
  public
    const
      { 주의: 아래 수치는 눈대중이 아니라 실측값이다.
          · GetSystemMetrics(SM_CXVSCROLL) = 17, SM_CYVSCROLL = 17 (96DPI)
          · Windows 스크롤바 스크린샷 픽셀 덤프(measure-scrollbar.ps1):

              y=22 ........##......    2
              y=23 .......####.....    4
              y=24 ......+####+....    4(+AA)
              y=25 .....+######+...    6(+AA)
              y=26 .....########...    8
              y=27 .....########...    8     → 밑변 8, 높이 6

              트랙 띠 16px, 썸 6px(중앙 정렬, 비율 0.375)

          한때 높이를 4 로 잡았다가 삼각형이 납작해 "모양이 다르다"는 지적을 받았다. }

      /// <summary>자리를 차지하는 띠 폭 — 레이아웃이 예약하는 폭은 늘 이 값이다.</summary>
      /// <remarks>
      ///   주의: 17(Windows SM_CXVSCROLL)을 늘 예약하면 17 띠 가운데 4px 썸만 놓여
      ///   <b>오른쪽 6~7px 이 비어 보인다</b>. 그래서 평소에는 썸 4 + 양옆 2 만 차지하고, 호버·끌기 때만 <c>WidthExpanded</c> 로
      ///   넓혀 <b>넓어진 부분은 내용 위에 겹친다</b>(Windows 11·VS Code 방식).
      /// </remarks>
      Width = 8;
      /// <summary>확장(호버·끌기) 단계의 띠 폭 — Windows SM_CXVSCROLL 실측 = 17.
      ///   <c>Width</c> 를 넘는 부분은 자리를 차지하지 않고 내용 위에 겹쳐 그린다.</summary>
      WidthExpanded = 17;
      /// <summary>얇은 단계에서 실제로 그려지는 썸 두께(오버레이 힌트).</summary>
      ThumbThin = 4;
      /// <summary>굵은(확장) 단계의 썸 두께 — Windows 실측 6px.
      ///   비율로는 6/17 ≒ 0.35 로, 트랙을 꽉 채우지 않고 가운데에 가늘게 놓인다.
      ///   (초기 10/14≒0.71, 이후 8/16=0.5 는 모두 실측보다 두꺼웠다.)</summary>
      ThumbThick = 6;
      /// <summary>썸 최소 길이.</summary>
      MinThumb = 20;
      /// <summary>마커의 축 방향 최소 두께(96DPI 기준) — 한 줄짜리 마커가 사라지지 않게 한다.</summary>
      MarkMinExtent = 2;
      /// <summary>썸 길이 방향 양끝 여백 — Windows 실측 1px(트랙 시작 32 → 썸 시작 33).</summary>
      ThumbInset = 1;
      /// <summary>화살표 삼각형 밑변과 버튼의 <b>트랙 쪽 가장자리</b> 사이 거리.
      ///   Windows 실측: 버튼 y15..31(17px) 안에서 삼각형이 y22..27 — 위 7 / 아래 4 로
      ///   <b>중앙이 아니라 트랙 쪽으로 치우쳐</b> 있다. 이 값(4)이 삼각형–썸 간격을 결정한다
      ///   (4 + ThumbInset 1 = 5행, Windows 실측 간격과 일치).</summary>
      ArrowGlyphMargin = 4;
      /// <summary>얇은 단계 썸 모서리 반경(오버레이라 둥글게).</summary>
      ThumbRadiusThin = 2;
      /// <summary>굵은(확장) 단계 썸 모서리 반경 — 두께의 절반이면 양끝이 완전히 둥근
      ///   알약(pill) 형태가 된다. Windows 스크롤바 썸이 이 모양이다.</summary>
      ThumbRadiusThick = ThumbThick div 2;
      /// <summary>구 이름 호환 별칭(TextEditor 가 참조). 얇은 단계 반경과 같다.
      ///   TextEditor 는 아직 자체 스크롤바를 그리므로 이 값만 공유한다.</summary>
      ThumbRadius = ThumbRadiusThin;
      /// <summary>화살표 버튼 길이(띠 방향) — Windows SM_CYVSCROLL 실측 = 17(정사각).
      ///   화살표를 감출 때도 이 영역은 예약된다.</summary>
      ArrowSize = WidthExpanded;
      /// <summary>화살표 삼각형 밑변 — Windows 실측 8px.</summary>
      ArrowGlyphW = 8;
      /// <summary>화살표 삼각형 높이 — Windows 실측 6px(y 22..27).
      ///   밑변의 절반(4)으로 잡으면 납작해 보인다.</summary>
      ArrowGlyphH = 6;
      /// <summary>화살표 꼭짓점의 <b>평평한 부분</b> 폭(96DPI 논리 px).
      ///   Windows 글리프는 꼭짓점이 한 점이 아니라 <b>2px 평평한 사다리꼴</b>이다
      ///   (꼭대기 행이 `##`). 그래서 좌우 AA 가 `+####+` 처럼 대칭으로 깔린다.
      ///   <para>
      ///   주의: 한 점짜리 삼각형으로 그리면 꼭짓점이 픽셀 경계에 걸려 한쪽에만 AA 가 생기고
      ///   글리프가 기울어 보인다. 뭉툭 처리를 스트로크로 흉내내던 방식(ArrowGlyphSoften)은
      ///   크기가 커지거나 홀수 폭이 되는 부작용이 있어 폐기했다 — 기하 자체를 사다리꼴로 만든다.
      ///   </para></summary>
      ArrowGlyphTip = 2;
      /// <summary>
      ///   확장된 띠가 <b>내용 위에 겹칠 때</b> 까는 배경(<c>scrollbar.track</c>)의 불투명도.
      /// </summary>
      /// <remarks>
      ///   주의: 반투명으로 깔면 밑의 글자가 흐릿하게 비쳐 지저분해진다. 겹칠 때는 밑을 가리는 것이 목적이므로 불투명이다.
      /// </remarks>
      OverlayTrackAlpha = 1.0;
      /// <summary>얇은 단계 썸 불투명도(콘텐츠 위에 얹히는 오버레이라 살짝 비친다).</summary>
      ThumbAlpha = 0.9;
      /// <summary>굵은(확장) 단계 썸 불투명도 — <b>단색</b>.
      ///   Windows 썸은 반투명이 아니라 단색 중간 회색(scrollbar 토큰 = #AEAEAE)이다.
      ///   알파로 흐리게 하면 트랙과 구분이 흐려진다.</summary>
      ThumbExpandedAlpha = 1.0;
      /// <summary>썸 호버/드래그 시 불투명도(색 토큰이 scrollbar.hover 로 바뀐다).</summary>
      ThumbActiveAlpha = 1.0;
  end;

  /// <summary>렌더러에 넘기는 스크롤바 한 개의 상태 스냅샷.</summary>
  TSCScrollBarState = record
    /// <summary>방향.</summary>
    Orientation: TSCSBOrientation;
    /// <summary>자리를 차지하는 띠 영역(클라이언트 좌표, 컨트롤 오른쪽/아래 가장자리).
    ///   보통 폭/높이가 <see cref="TSCScrollBarRenderer.BarThickness"/> 이다. 확장되면 렌더러가
    ///   안쪽으로 넓혀 그린다(<see cref="TSCScrollBarRenderer.ActiveBounds"/>).</summary>
    Bounds: TRect;
    /// <summary>전체 콘텐츠 길이(스크롤 축 기준).</summary>
    ContentSize: Integer;
    /// <summary>보이는 길이(스크롤 축 기준).</summary>
    ViewSize: Integer;
    /// <summary>현재 스크롤 오프셋.</summary>
    Offset: Integer;
    /// <summary>현재 DPI.</summary>
    PPI: Integer;
    /// <summary>2단계(굵게 + 트랙 + 화살표) 여부. 보통 "띠 위 호버 또는 드래그 중".</summary>
    Expanded: Boolean;
    /// <summary>썸이 강조 상태(호버).</summary>
    ThumbHot: Boolean;
    /// <summary>썸을 드래그 중.</summary>
    Dragging: Boolean;
    /// <summary>현재 강조할 화살표(sbpArrowLess/sbpArrowMore). 그 외 값이면 강조 없음.</summary>
    HotArrow: TSCScrollBarPart;
    /// <summary>확장 단계에서 화살표를 그릴지. False 면 화살표 없이 트랙+썸만.</summary>
    ShowArrows: Boolean;
    /// <summary>트랙에 겹쳐 그릴 위치 마커. 비어 있으면 아무것도 그리지 않는다.</summary>
    Marks: TSCScrollMarks;
  end;

  /// <summary>커스텀 드로잉이 끼어드는 시점.</summary>
  TSCScrollMarkStage = (
    /// <summary>트랙·마커를 그린 뒤, 썸을 그리기 <b>전</b>. 썸에 가려도 되는 배경용.</summary>
    smgBeforeThumb,
    /// <summary>썸·화살표까지 다 그린 <b>뒤</b>(최상단). 강조·배지용.</summary>
    smgAfterThumb
  );

  /// <summary>
  ///   스크롤바 커스텀 드로잉 콜백. 좌표 계산에 필요한 값은 모두 <c>AState</c> 에 있고,
  ///   콘텐츠 좌표 → 픽셀 변환은 <see cref="TSCScrollBarRenderer.ContentToTrackPos"/> 를 쓴다.
  /// </summary>
  /// <param name="ASender">이벤트를 노출한 컨트롤.</param>
  /// <param name="AD2D">그릴 캔버스. 좌표는 <b>호스트 클라이언트 기준</b>이다.</param>
  /// <param name="AState">현재 스크롤바 상태(기하·오프셋·DPI).</param>
  /// <param name="AStage">호출 시점.</param>
  TSCScrollMarkDrawEvent = procedure(ASender: TObject; AD2D: TSCD2DCanvas;
    const AState: TSCScrollBarState; AStage: TSCScrollMarkStage) of object;

  /// <summary>스크롤바 렌더러(무상태). 모든 메서드가 class 메서드다.</summary>
  TSCScrollBarRenderer = class
  public
    /// <summary>자리를 차지하는 띠 폭(px) — 레이아웃이 예약할 폭. 확장 여부와 무관하다.</summary>
    /// <param name="APPI">현재 DPI.</param>
    /// <returns>DPI 로 스케일된 띠 폭.</returns>
    class function BarThickness(APPI: Integer): Integer; static;
    /// <summary>확장 단계의 띠 폭(px). <c>BarThickness</c> 를 넘는 부분은 내용 위에 겹친다.
    ///   독립 스크롤바 컨트롤처럼 겹칠 자리가 없는 호출자는 이 폭으로 <c>Bounds</c> 를 잡는다.</summary>
    /// <param name="APPI">현재 DPI.</param>
    /// <returns>DPI 로 스케일된 확장 띠 폭.</returns>
    class function ExpandedThickness(APPI: Integer): Integer; static;
    /// <summary>
    ///   지금 그리고 히트테스트하는 띠 영역. 확장 단계에서 <c>Bounds</c> 가 확장 폭보다 얇으면
    ///   <b>안쪽</b>(세로바는 왼쪽, 가로바는 위쪽)으로 넓힌 사각형, 그 외에는 <c>Bounds</c> 그대로.
    /// </summary>
    /// <remarks>
    ///   호출자가 「마우스가 스크롤바 위인가」를 판정할 때는 <c>Bounds</c> 가 아니라 이 값을 쓴다 —
    ///   그래야 넓어진 띠에서 마우스가 벗어나기 전까지 확장이 유지되고, 겹친 부분의 클릭이
    ///   내용으로 새지 않는다.
    /// </remarks>
    class function ActiveBounds(const AState: TSCScrollBarState): TRect; static;
    /// <summary>
    ///   화살표 버튼 하나가 <b>차지하는 길이</b>(띠 방향, px). ShowArrows 가 False 일 때만 0.
    /// </summary>
    /// <remarks>
    ///   주의: 확장 여부와 무관하게 항상 같은 값이다. Windows 와 동일하게 <b>화살표를 그리지 않을
    ///   때에도 그 영역은 비워 두고</b> 트랙·썸은 그 안쪽에만 그린다.
    ///   이렇게 해야 얇은 단계 ↔ 굵은 단계에서 <b>썸의 위치·길이가 변하지 않는다</b>
    ///   (확장 시에만 영역을 빼면 호버할 때마다 썸이 튄다).
    /// </remarks>
    class function ArrowExtent(const AState: TSCScrollBarState): Integer; static;
    /// <summary>화살표를 실제로 <b>그릴지</b> 여부(확장 단계 + ShowArrows).</summary>
    class function ArrowsVisible(const AState: TSCScrollBarState): Boolean; static;
    /// <summary>화살표 버튼 영역. 화살표가 없으면 빈 사각형.</summary>
    /// <param name="ALess">True 면 시작쪽(위/왼쪽), False 면 끝쪽(아래/오른쪽).</param>
    class function ArrowRect(const AState: TSCScrollBarState; ALess: Boolean): TRect; static;
    /// <summary>썸이 움직이는 트랙 영역(화살표를 제외한 구간).</summary>
    class function TrackRect(const AState: TSCScrollBarState): TRect; static;
    /// <summary>현재 오프셋에 해당하는 썸 영역.</summary>
    class function ThumbRect(const AState: TSCScrollBarState): TRect; static;
    /// <summary>좌표가 어느 구성 요소에 있는지 판정한다.</summary>
    class function HitTest(const AState: TSCScrollBarState; AX, AY: Integer): TSCScrollBarPart; static;
    /// <summary>스크롤 가능 최대 오프셋.</summary>
    class function MaxOffset(const AState: TSCScrollBarState): Integer; static;
    /// <summary>썸을 APos(띠 방향 좌표)로 끌었을 때의 오프셋.</summary>
    class function OffsetFromThumbPos(const AState: TSCScrollBarState; APos: Integer): Integer; static;
    /// <summary>
    ///   콘텐츠 좌표를 트랙 위 픽셀 좌표로 옮긴다(개요 좌표계 — 콘텐츠 전체가 트랙 전체에 대응).
    /// </summary>
    /// <param name="AState">현재 상태.</param>
    /// <param name="APos">콘텐츠 좌표(스크롤 축).</param>
    /// <returns>세로바면 Y, 가로바면 X 픽셀 좌표. 콘텐츠가 없으면 트랙 시작점.</returns>
    class function ContentToTrackPos(const AState: TSCScrollBarState; APos: Integer): Integer; static;
    /// <summary>마커 하나가 차지하는 사각형.</summary>
    class function MarkRect(const AState: TSCScrollBarState; const AMark: TSCScrollMark): TRect; static;
    /// <summary>상태에 담긴 마커를 모두 그린다. <c>Paint</c> 가 내부에서 호출한다.</summary>
    class procedure PaintMarks(AD2D: TSCD2DCanvas; const AState: TSCScrollBarState); static;
    /// <summary>상태에 맞춰 스크롤바를 그린다.</summary>
    /// <param name="AD2D">캔버스.</param>
    /// <param name="AState">상태.</param>
    /// <param name="ASender">커스텀 드로잉 콜백에 넘길 Sender. 콜백이 없으면 무시된다.</param>
    /// <param name="AOnDraw">커스텀 드로잉 콜백. nil 이면 훅을 부르지 않는다.</param>
    class procedure Paint(AD2D: TSCD2DCanvas; const AState: TSCScrollBarState;
      ASender: TObject = nil; AOnDraw: TSCScrollMarkDrawEvent = nil); static;
  end;

implementation

{$REGION 'TSCScrollBarRenderer'}

class function TSCScrollBarRenderer.BarThickness(APPI: Integer): Integer;
begin
  Result := MulDiv(TSCScrollBarMetrics.Width, APPI, 96);
end;

class function TSCScrollBarRenderer.ExpandedThickness(APPI: Integer): Integer;
begin
  Result := MulDiv(TSCScrollBarMetrics.WidthExpanded, APPI, 96);
end;

class function TSCScrollBarRenderer.ActiveBounds(const AState: TSCScrollBarState): TRect;
begin
  Result := AState.Bounds;
  if (not AState.Expanded) or Result.IsEmpty then
  begin
    Exit;
  end;

  // 띠는 컨트롤의 오른쪽/아래 가장자리에 붙어 있으므로 바깥이 아니라 안쪽(내용 쪽)으로 넓힌다.
  var LWide := ExpandedThickness(AState.PPI);
  if AState.Orientation = sboVertical then
  begin
    if Result.Width < LWide then
    begin
      Result.Left := Result.Right - LWide;
    end;
  end
  else
  begin
    if Result.Height < LWide then
    begin
      Result.Top := Result.Bottom - LWide;
    end;
  end;
end;

class function TSCScrollBarRenderer.ArrowExtent(const AState: TSCScrollBarState): Integer;
begin
  Result := 0;
  if not AState.ShowArrows then
  begin
    Exit;
  end;

  // 주의: Expanded 를 보지 않는다 — 화살표를 감춰도 영역은 그대로 예약해야
  //   얇음↔굵음 전환에서 썸이 움직이지 않는다(Windows 동작과 동일).
  Result := MulDiv(TSCScrollBarMetrics.ArrowSize, AState.PPI, 96);

  { 너무 짧은 스크롤바에서는 화살표를 포기한다 — 양끝 화살표 + 최소 썸이 들어갈 길이가
    안 되면 트랙이 0 이 되어 썸이 아예 사라진다. Windows 도 짧아지면 화살표를 없앤다. }
  var LBarLen: Integer;
  if AState.Orientation = sboVertical then
  begin
    LBarLen := AState.Bounds.Height;
  end
  else
  begin
    LBarLen := AState.Bounds.Width;
  end;

  var LNeed := Result * 2 + MulDiv(TSCScrollBarMetrics.MinThumb, AState.PPI, 96);
  if LBarLen < LNeed then
  begin
    Result := 0;
  end;
end;

class function TSCScrollBarRenderer.ArrowsVisible(const AState: TSCScrollBarState): Boolean;
begin
  Result := AState.ShowArrows and AState.Expanded;
end;

class function TSCScrollBarRenderer.ArrowRect(const AState: TSCScrollBarState; ALess: Boolean): TRect;
begin
  Result := TRect.Empty;

  var LArrow := ArrowExtent(AState);
  if LArrow <= 0 then
  begin
    Exit;
  end;

  var LB := ActiveBounds(AState);
  if AState.Orientation = sboVertical then
  begin
    if ALess then
    begin
      Result := Rect(LB.Left, LB.Top, LB.Right, LB.Top + LArrow);
    end
    else
    begin
      Result := Rect(LB.Left, LB.Bottom - LArrow, LB.Right, LB.Bottom);
    end;
  end
  else
  begin
    if ALess then
    begin
      Result := Rect(LB.Left, LB.Top, LB.Left + LArrow, LB.Bottom);
    end
    else
    begin
      Result := Rect(LB.Right - LArrow, LB.Top, LB.Right, LB.Bottom);
    end;
  end;
end;

class function TSCScrollBarRenderer.TrackRect(const AState: TSCScrollBarState): TRect;
begin
  Result := ActiveBounds(AState);

  var LArrow := ArrowExtent(AState);
  if LArrow <= 0 then
  begin
    Exit;
  end;

  if AState.Orientation = sboVertical then
  begin
    Inc(Result.Top, LArrow);
    Dec(Result.Bottom, LArrow);
  end
  else
  begin
    Inc(Result.Left, LArrow);
    Dec(Result.Right, LArrow);
  end;
end;

class function TSCScrollBarRenderer.MaxOffset(const AState: TSCScrollBarState): Integer;
begin
  Result := Max(0, AState.ContentSize - AState.ViewSize);
end;

class function TSCScrollBarRenderer.ThumbRect(const AState: TSCScrollBarState): TRect;
begin
  Result := TRect.Empty;

  if (AState.ContentSize <= 0) or (AState.ViewSize <= 0) or (AState.ContentSize <= AState.ViewSize) then
  begin
    Exit;
  end;

  var LTrack := TrackRect(AState);
  var LInset := MulDiv(TSCScrollBarMetrics.ThumbInset, AState.PPI, 96);
  var LMinThumb := MulDiv(TSCScrollBarMetrics.MinThumb, AState.PPI, 96);

  // 두께는 단계에 따라 다르다 — 지금 띠(ActiveBounds) 중앙에 정렬해 그린다.
  var LThickLogical := TSCScrollBarMetrics.ThumbThin;
  if AState.Expanded then
  begin
    LThickLogical := TSCScrollBarMetrics.ThumbThick;
  end;

  var LThick := MulDiv(LThickLogical, AState.PPI, 96);

  { 띠 폭을 넘지 않도록 클램프 — 호출자가 Bounds 를 규격보다 좁게 준 경우
    (드롭다운 팝업 등) 썸이 밖으로 삐져나오는 것을 막는다. }
  var LBandThick: Integer;
  if AState.Orientation = sboVertical then
  begin
    LBandThick := LTrack.Width;
  end
  else
  begin
    LBandThick := LTrack.Height;
  end;

  if LThick > LBandThick then
  begin
    LThick := LBandThick;
  end;

  var LMax := MaxOffset(AState);

  if AState.Orientation = sboVertical then
  begin
    var LTrackLen := LTrack.Height - LInset * 2;
    if LTrackLen <= 0 then
    begin
      Exit;
    end;

    var LLen := Max(LMinThumb, MulDiv(LTrackLen, AState.ViewSize, AState.ContentSize));
    if LLen > LTrackLen then
    begin
      LLen := LTrackLen;
    end;

    var LPos := LTrack.Top + LInset;
    if LMax > 0 then
    begin
      LPos := LPos + MulDiv(LTrackLen - LLen, AState.Offset, LMax);
    end;

    { 띠 안에서 썸을 중앙에 놓는다 — 남는 여백을 반으로 나눈다.
      주의: 화살표 글리프와 <b>같은 중심</b>이 되어야 한다. 글리프는 밑변이
      [LCX − LW div 2, +LW] = 띠 17 / 폭 8 기준 [4,12] 로 중심 8.0 이다.
      썸도 [5,11] 로 중심 8.0 이 되도록 여백을 내림으로 나눈다(올림하면 [6,12]=9.0 로 어긋난다). }
    var LLead := (LTrack.Width - LThick) div 2;
    Result := Rect(LTrack.Left + LLead, LPos, LTrack.Left + LLead + LThick, LPos + LLen);
  end
  else
  begin
    var LTrackLen := LTrack.Width - LInset * 2;
    if LTrackLen <= 0 then
    begin
      Exit;
    end;

    var LLen := Max(LMinThumb, MulDiv(LTrackLen, AState.ViewSize, AState.ContentSize));
    if LLen > LTrackLen then
    begin
      LLen := LTrackLen;
    end;

    var LPos := LTrack.Left + LInset;
    if LMax > 0 then
    begin
      LPos := LPos + MulDiv(LTrackLen - LLen, AState.Offset, LMax);
    end;

    { 가로바도 동일 규칙(위 주석 참조). }
    var LLead := (LTrack.Height - LThick) div 2;
    Result := Rect(LPos, LTrack.Top + LLead, LPos + LLen, LTrack.Top + LLead + LThick);
  end;
end;

class function TSCScrollBarRenderer.OffsetFromThumbPos(const AState: TSCScrollBarState; APos: Integer): Integer;
begin
  Result := 0;

  var LMax := MaxOffset(AState);
  if LMax <= 0 then
  begin
    Exit;
  end;

  var LTrack := TrackRect(AState);
  var LInset := MulDiv(TSCScrollBarMetrics.ThumbInset, AState.PPI, 96);
  var LThumb := ThumbRect(AState);

  var LTrackLen: Integer;
  var LThumbLen: Integer;
  var LRel: Integer;

  if AState.Orientation = sboVertical then
  begin
    LTrackLen := LTrack.Height - LInset * 2;
    LThumbLen := LThumb.Height;
    LRel := APos - (LTrack.Top + LInset);
  end
  else
  begin
    LTrackLen := LTrack.Width - LInset * 2;
    LThumbLen := LThumb.Width;
    LRel := APos - (LTrack.Left + LInset);
  end;

  var LSpan := LTrackLen - LThumbLen;
  if LSpan <= 0 then
  begin
    Exit;
  end;

  Result := EnsureRange(MulDiv(LRel, LMax, LSpan), 0, LMax);
end;

class function TSCScrollBarRenderer.HitTest(const AState: TSCScrollBarState; AX, AY: Integer): TSCScrollBarPart;
begin
  Result := sbpNone;

  var LPt := Point(AX, AY);
  if not ActiveBounds(AState).Contains(LPt) then
  begin
    Exit;
  end;

  { 화살표는 '보일 때'만 클릭 대상이다 — 감춰진 상태에서 보이지 않는 버튼을 누르게 하면 안 된다.
    (영역 자체는 항상 예약돼 있지만, 그때는 아무 동작도 하지 않는다.) }
  if ArrowsVisible(AState) then
  begin
    if ArrowRect(AState, True).Contains(LPt) then
    begin
      Exit(sbpArrowLess);
    end;

    if ArrowRect(AState, False).Contains(LPt) then
    begin
      Exit(sbpArrowMore);
    end;
  end
  else
  begin
    { 감춰진 화살표 영역 — 트랙이 아니므로 페이지 스크롤도 하지 않는다. }
    if (not ArrowRect(AState, True).IsEmpty) and
       (ArrowRect(AState, True).Contains(LPt) or ArrowRect(AState, False).Contains(LPt)) then
    begin
      Exit(sbpNone);
    end;
  end;

  var LThumb := ThumbRect(AState);

  // 썸 히트는 띠 폭 전체로 넓힌다 — 얇게 그려진 상태에서도 잡기 쉬워야 한다.
  if AState.Orientation = sboVertical then
  begin
    if (not LThumb.IsEmpty) and (AY >= LThumb.Top) and (AY < LThumb.Bottom) then
    begin
      Exit(sbpThumb);
    end;

    if LThumb.IsEmpty or (AY < LThumb.Top) then
    begin
      Exit(sbpTrackBefore);
    end;

    Exit(sbpTrackAfter);
  end;

  if (not LThumb.IsEmpty) and (AX >= LThumb.Left) and (AX < LThumb.Right) then
  begin
    Exit(sbpThumb);
  end;

  if LThumb.IsEmpty or (AX < LThumb.Left) then
  begin
    Exit(sbpTrackBefore);
  end;

  Result := sbpTrackAfter;
end;

class function TSCScrollBarRenderer.ContentToTrackPos(const AState: TSCScrollBarState;
  APos: Integer): Integer;
begin
  var LTrack := TrackRect(AState);

  var LStart := LTrack.Top;
  var LLen := LTrack.Height;
  if AState.Orientation = sboHorizontal then
  begin
    LStart := LTrack.Left;
    LLen := LTrack.Width;
  end;

  if (AState.ContentSize <= 0) or (LLen <= 0) then
  begin
    Result := LStart;
    Exit;
  end;

  Result := LStart + Round(EnsureRange(APos / AState.ContentSize, 0, 1) * LLen);
end;

class function TSCScrollBarRenderer.MarkRect(const AState: TSCScrollBarState;
  const AMark: TSCScrollMark): TRect;
begin
  var LTrack := TrackRect(AState);
  var LFrom := ContentToTrackPos(AState, Min(AMark.StartPos, AMark.EndPos));
  var LTo := ContentToTrackPos(AState, Max(AMark.StartPos, AMark.EndPos));

  { 아주 짧은 구간도 보이도록 최소 두께를 준다 — 한 줄짜리 마커가 사라지는 것을 막는다. }
  var LMin := MulDiv(TSCScrollBarMetrics.MarkMinExtent, AState.PPI, 96);
  if LTo - LFrom < LMin then
  begin
    LTo := LFrom + LMin;
  end;

  { 레인 — 트랙의 <b>가로 방향</b>(가로바는 세로 방향)을 3등분한다. }
  var LCrossFrom := LTrack.Left;
  var LCrossTo := LTrack.Right;
  if AState.Orientation = sboHorizontal then
  begin
    LCrossFrom := LTrack.Top;
    LCrossTo := LTrack.Bottom;
  end;

  var LCross := LCrossTo - LCrossFrom;
  var LThird := LCross div 3;

  case AMark.Lane of
    smlNear:
      begin
        LCrossTo := LCrossFrom + LThird;
      end;

    smlCenter:
      begin
        LCrossFrom := LCrossFrom + LThird;
        LCrossTo := LCrossFrom + LThird;
      end;

    smlFar:
      begin
        LCrossFrom := LCrossTo - LThird;
      end;
  end;

  if AState.Orientation = sboHorizontal then
  begin
    Result := Rect(LFrom, LCrossFrom, LTo, LCrossTo);
  end
  else
  begin
    Result := Rect(LCrossFrom, LFrom, LCrossTo, LTo);
  end;
end;

class procedure TSCScrollBarRenderer.PaintMarks(AD2D: TSCD2DCanvas; const AState: TSCScrollBarState);
begin
  for var I := 0 to High(AState.Marks) do
  begin
    var LMark := AState.Marks[I];
    var LRect := MarkRect(AState, LMark);
    if LRect.IsEmpty then
    begin
      Continue;
    end;

    var LAlpha := LMark.Alpha;
    if LAlpha <= 0 then
    begin
      LAlpha := 1.0;   // 0 은 "지정 안 함"으로 본다 — 기본값 레코드가 안 보이는 사고를 막는다
    end;

    case LMark.Shape of
      smsLine:
        begin
          { 축 방향 1px 선 — 위치만 알리는 용도 }
          if AState.Orientation = sboHorizontal then
          begin
            LRect.Right := LRect.Left + Max(1, MulDiv(1, AState.PPI, 96));
          end
          else
          begin
            LRect.Bottom := LRect.Top + Max(1, MulDiv(1, AState.PPI, 96));
          end;

          AD2D.FillRect(LRect, LMark.Color, LAlpha);
        end;

      smsDot:
        begin
          var LD := Min(LRect.Width, LRect.Height);
          AD2D.FillRoundRect(Rect(LRect.Left, LRect.Top, LRect.Left + LD, LRect.Top + LD),
            LD div 2, LMark.Color, LAlpha);
        end;
    else
      begin
        AD2D.FillRect(LRect, LMark.Color, LAlpha);
      end;
    end;
  end;
end;

class procedure TSCScrollBarRenderer.Paint(AD2D: TSCD2DCanvas; const AState: TSCScrollBarState;
  ASender: TObject; AOnDraw: TSCScrollMarkDrawEvent);

  { 화살표 글리프 — Windows 스크롤바와 동일하게 <b>꼭짓점이 평평한 사다리꼴</b>.
    한 점짜리 삼각형은 꼭짓점이 픽셀 경계에 걸려 한쪽에만 AA 가 생겨 기울어 보인다.
    ADir: 0=위,1=아래,2=왼쪽,3=오른쪽 }
  procedure DrawArrow(const ARect: TRect; ADir: Integer; AColor: TColor);
  begin
    var LW := MulDiv(TSCScrollBarMetrics.ArrowGlyphW, AState.PPI, 96);
    var LH := MulDiv(TSCScrollBarMetrics.ArrowGlyphH, AState.PPI, 96);
    var LTip := MulDiv(TSCScrollBarMetrics.ArrowGlyphTip, AState.PPI, 96);
    var LMargin := MulDiv(TSCScrollBarMetrics.ArrowGlyphMargin, AState.PPI, 96);
    var LCX := (ARect.Left + ARect.Right) div 2;
    var LCY := (ARect.Top + ARect.Bottom) div 2;

    { 밑변은 시작점 + LW 로 정확한 폭을 만든다(±(LW div 2)는 홀수에서 1px 줄어든다).
      평평한 꼭짓점을 밑변과 같은 중심에 놓아 좌우 기울기를 대칭으로 만든다. }
    var LStart := LW div 2;
    var LTipOff := (LW - LTip) div 2;   // 밑변 시작점 기준 꼭짓점 시작 위치

    { 주의: 글리프는 버튼 중앙이 아니라 트랙 쪽 가장자리에서 LMargin 떨어진 곳에 밑변을 둔다
      (Windows 실측). 중앙 정렬하면 썸과의 간격이 실물보다 넓어진다. }
    case ADir of
      0:  // 위 — 밑변이 아래(트랙 쪽), 평평한 꼭짓점이 위
        begin
          var LBase := ARect.Bottom - LMargin;
          var LL := LCX - LStart;
          AD2D.FillPolygon([Point(LL + LTipOff, LBase - LH),
                            Point(LL + LTipOff + LTip, LBase - LH),
                            Point(LL + LW, LBase),
                            Point(LL, LBase)], AColor);
        end;
      1:  // 아래
        begin
          var LBase := ARect.Top + LMargin;
          var LL := LCX - LStart;
          AD2D.FillPolygon([Point(LL + LTipOff, LBase + LH),
                            Point(LL + LTipOff + LTip, LBase + LH),
                            Point(LL + LW, LBase),
                            Point(LL, LBase)], AColor);
        end;
      2:  // 왼쪽 — 가로 방향은 폭/높이 축을 바꿔 쓴다
        begin
          var LBase := ARect.Right - LMargin;
          var LT := LCY - LStart;
          AD2D.FillPolygon([Point(LBase - LH, LT + LTipOff),
                            Point(LBase - LH, LT + LTipOff + LTip),
                            Point(LBase, LT + LW),
                            Point(LBase, LT)], AColor);
        end;
    else  // 오른쪽
      begin
        var LBase := ARect.Left + LMargin;
        var LT := LCY - LStart;
        AD2D.FillPolygon([Point(LBase + LH, LT + LTipOff),
                          Point(LBase + LH, LT + LTipOff + LTip),
                          Point(LBase, LT + LW),
                          Point(LBase, LT)], AColor);
      end;
    end;
  end;

begin
  if AState.Bounds.IsEmpty then
  begin
    Exit;
  end;

  var LThumb := ThumbRect(AState);
  if LThumb.IsEmpty then
  begin
    Exit;   // 스크롤할 내용이 없음
  end;

  { 1단계(얇음)에서는 배경을 그리지 않는다 — 썸만 콘텐츠 위에 얹힌다.
    2단계에서는 띠 전체(Bounds)를 한 가지 색으로 칠한다.

    주의: 화살표 자리에 별도 배경을 칠하지 않는다 — Windows 실물(사용자 제공 스크린샷)에서
      화살표 뒤 배경과 트랙 배경이 같은 색이고, 버튼 경계선이 보이지 않는다.
      한때 scrollbar.button 으로 구분해 칠했으나 그게 "호버 시 모양이 다르다"의 원인이었다.
      (토큰 자체는 남겨 두어 원하는 테마가 덮어쓸 수 있게 한다.)
    썸이 움직이는 구간은 여전히 TrackRect(화살표 영역 제외)로 제한된다 — 배경 칠과 별개다. }
  { 주의: <b>호버해도 트랙 배경을 칠하지 않는다</b>.
    확장 단계에서 알려야 할 것은 <b>「지금 잡을 수 있다」</b>이고, 그것은 <b>굵어진 썸과
    위아래 화살표</b>가 이미 말한다. 띠를 통째로 덮으면 <b>내용 위에 색판이 얹혀</b>
    글이 흐려지고, 마우스가 스칠 때마다 <b>넓은 면적이 깜빡여</b> 시선을 뺏는다.
    주의: <b>색을 바꿔 칠하는 것도 답이 아니다.</b> <c>scrollbar.track</c>(밝은 색)은
      어두운 바탕에서 <b>밝은 띠</b>가 되고, 썸 색을 옅게 깔아도 색판은 남는다 —
      「어느 색으로 칠할까」가 아니라 <b>칠할 이유가 없다</b>.
    주의: <c>scrollbar.track</c> 토큰은 그대로 둔다 — 테마가 굳이 띠를 그리고 싶으면 쓸 수
      있게 남긴 자리다. 기본 경로는 읽지 않는다.
    주의: <b>예외 — 확장된 띠가 내용 위에 겹칠 때</b>(얇은 띠 + 호버 확장).
      그때는 굵은 썸과 화살표가 글자 <b>위에</b> 놓여 글자와 뒤섞이므로, 밑을 가리는
      불투명 배경을 깐다(Windows 11 오버레이 스크롤바와 같다). 겹치지 않는 경우
      (독립 스크롤바처럼 Bounds 가 이미 확장 폭)는 위 규칙대로 칠하지 않는다. }
  var LActive := ActiveBounds(AState);
  if (LActive.Width <> AState.Bounds.Width) or (LActive.Height <> AState.Bounds.Height) then
  begin
    AD2D.FillRect(LActive, Theme('scrollbar.track'), TSCScrollBarMetrics.OverlayTrackAlpha);
  end;

  { 위치 마커 — 트랙 위, 썸 아래. 개요(overview ruler) 좌표계라 스크롤 위치와 무관하다. }
  PaintMarks(AD2D, AState);

  if Assigned(AOnDraw) then
  begin
    AOnDraw(ASender, AD2D, AState, smgBeforeThumb);
  end;

  { 썸 — 단계별로 두께·반경·색이 다르다.
    얇은 단계는 오버레이 힌트라 진하게, 확장 단계는 Windows 처럼 트랙 폭을 채우는
    중간 회색 사각형으로 그린다(같은 진한 색을 넓게 칠하면 지나치게 무겁다). }
  var LRadiusLogical := TSCScrollBarMetrics.ThumbRadiusThin;
  var LColor := Theme('scrollbar.thumb');
  var LAlpha := TSCScrollBarMetrics.ThumbAlpha;

  { 확장 단계의 기본 색은 scrollbar.thumb.hover 다.
    Windows 실측(9.png)에서 확장된 스크롤바의 썸과 화살표가 <b>모두 #858585</b> 로 같고,
    우리 라이트 테마의 scrollbar.thumb.hover(#888888)가 이 값과 사실상 같다.
    기본 토큰 scrollbar.thumb(#AEAEAE)은 그보다 밝아 확장 상태에 쓰면 실물보다 흐리다. }
  if AState.Expanded then
  begin
    LRadiusLogical := TSCScrollBarMetrics.ThumbRadiusThick;
    LAlpha := TSCScrollBarMetrics.ThumbExpandedAlpha;
    LColor := Theme('scrollbar.thumb.hover');
  end;

  if AState.Dragging or AState.ThumbHot then
  begin
    LColor := Theme('scrollbar.thumb.hover');
    LAlpha := TSCScrollBarMetrics.ThumbActiveAlpha;
  end;

  var LRadius := MulDiv(LRadiusLogical, AState.PPI, 96);
  if LRadius > 0 then
  begin
    AD2D.FillRoundRect(LThumb, LRadius, LColor, LAlpha);
  end
  else
  begin
    AD2D.FillRect(LThumb, LColor, LAlpha);
  end;

  { 화살표는 확장 단계에서만 그린다(영역은 항상 예약돼 있다).
    주의: 여기서 Exit 하지 않는다 — 아래 커스텀 드로잉 훅은 화살표 유무와 무관하게 불려야 한다. }
  if ArrowsVisible(AState) then
  begin
    { 화살표는 썸과 <b>같은 색</b>이다(Windows 실측: 둘 다 #858585).
      기본 토큰(#AEAEAE)을 쓰면 화살표만 썸보다 밝아진다.
      개별 화살표에 마우스가 올라가면 그것만 한 단계 강조한다. }
    var LArrowBase := Theme('scrollbar.thumb.hover');

    var LLessColor := LArrowBase;
    if AState.HotArrow = sbpArrowLess then
    begin
      LLessColor := Theme('scrollbar.thumb.pressed');
    end;

    var LMoreColor := LArrowBase;
    if AState.HotArrow = sbpArrowMore then
    begin
      LMoreColor := Theme('scrollbar.thumb.pressed');
    end;

    if AState.Orientation = sboVertical then
    begin
      DrawArrow(ArrowRect(AState, True), 0, LLessColor);
      DrawArrow(ArrowRect(AState, False), 1, LMoreColor);
    end
    else
    begin
      DrawArrow(ArrowRect(AState, True), 2, LLessColor);
      DrawArrow(ArrowRect(AState, False), 3, LMoreColor);
    end;
  end;

  if Assigned(AOnDraw) then
  begin
    AOnDraw(ASender, AD2D, AState, smgAfterThumb);
  end;
end;
{$ENDREGION}

end.
