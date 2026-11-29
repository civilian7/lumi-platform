/// <summary>
///   범용 팝업 컨테이너. borderless 플로팅 윈도우로 자식 컨트롤을 호스팅합니다.
/// </summary>
unit SCPopupControl;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Forms,
  SCBase,   // SCFadeInPopup* — 등장 페이드는 라이브러리 전체가 같은 규칙을 쓴다
  SCTheme,
  SCUIAProvider;
{$ENDREGION}

type
  /// <summary>
  ///   범용 팝업 윈도우. 자식 컨트롤을 호스팅하고, 외부 클릭 시 자동으로 닫힙니다.
  /// </summary>
  TSCPopupControl = class(TCustomForm, ISCAccessible)
  strict private
    // UIA 루트 프로바이더 — TSCPopupControl 은 TSCCustomControl 이 아닌 TCustomForm 직접
    // 상속이라 TSCCustomControl.WMGetObject 자동 인프라가 없다. SCBase.TSCCustomControl /
    // SCBar.Popup(TSCPopupWindow) 와 동일한 WM_GETOBJECT 처리 + 수명관리 패턴을 복제한다.
    // 호스팅하는 콘텐츠 컨트롤(자체 HWND)은 자식 윈도우로 UIA 트리에 자동 노출되므로,
    // 이 루트는 팝업 창 자체를 urPane 으로 최소 노출한다(자식 요소는 콘텐츠가 담당).
    // UIA 루트 프로바이더 호스팅(생성·수명·해제) — TSCUIAHost 가 전담한다.
    FUIAHost: TSCUIAHost;
    procedure WMGetObject(var AMessage: TMessage); message WM_GETOBJECT;
  private
    FClosing: Boolean;
    FAnchorHeight: Integer;
    FContent: TWinControl;

    procedure CMDialogKey(var AMsg: TCMDialogKey); message CM_DIALOGKEY;
    procedure WMActivate(var AMsg: TWMActivate); message WM_ACTIVATE;
  protected
    procedure CreateParams(var AParams: TCreateParams); override;
    /// <summary>팝업을 열기 전 포그라운드였던 창에 활성화를 돌려준다.</summary>
    /// <param name="APrevWnd">돌려줄 창 핸들. 0이거나 이미 사라졌으면 아무것도 하지 않는다.</param>
    procedure RestoreForeground(APrevWnd: HWND);

    // ISCAccessible — 팝업 호스트 루트(urPane). 콘텐츠 요소는 자식 컨트롤이 노출.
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
    /// <summary>
    ///   <paramref name="AContent"/> 를 담는 테두리 없는 최상위 팝업을 만든다. 크기는 콘텐츠 크기를 따르고,
    ///   콘텐츠는 이 창의 자식(<c>alClient</c>)이 된다. 띄우는 것은 <see cref="ShowAt"/>.
    /// </summary>
    /// <param name="AContent">담을 컨트롤. <c>nil</c> 이면 빈 팝업.</param>
    /// <remarks>
    ///   주의: 콘텐츠가 이 창의 자식이 되므로 <b>팝업을 해제하면 콘텐츠도 함께 해제된다</b>(VCL 자식 해제).
    ///   다시 쓸 콘텐츠라면 해제 전에 <c>Parent</c> 를 되돌려 둔다.
    /// </remarks>
    constructor CreatePopup(AContent: TWinControl);
    destructor Destroy; override;

    /// <summary>
    ///   팝업을 닫습니다.
    /// </summary>
    procedure ClosePopup;
    /// <summary>
    ///   화면 좌표에 팝업을 표시합니다. 모달 루프로 동작합니다.
    /// </summary>
    procedure ShowAt(AX, AY: Integer);
    /// <summary>팝업을 붙이는 기준 컨트롤의 높이(픽셀, 사이 간격 포함). 위로 뒤집을 때 그만큼 더 올려 컨트롤을 가리지 않는다.</summary>
    property AnchorHeight: Integer read FAnchorHeight write FAnchorHeight;

    /// <summary>포커스를 줄 수 있을 때만 준다 — 받을 수 없는 상태면 조용히 넘어갑니다.</summary>
    /// <remarks>
    ///   주의: VCL <c>SetFocus</c> 는 숨김·비활성 상태에서 <c>EInvalidOperation</c> 을 던진다.
    ///   포커스는 편의 동작이라 실패가 예외일 이유가 없다.
    /// </remarks>
    procedure SetFocus; override;
  end;

/// <summary>
///   TSCPopupControl이 활성 상태인지 반환합니다.
/// </summary>
function HasActivePopupControl: Boolean;

/// <summary>
///   열려 있는 팝업 가운데 <paramref name="AFrom"/> 을 <b>담고 있지 않은</b> 것을 모두 곧바로 닫습니다.
/// </summary>
/// <remarks>
///   주의: <b>드롭다운은 한 번에 하나만 열린다</b>.
///   팝업은 비활성화되면 <c>FClosing</c> 만 세우고 자기 메시지 루프가 끝나야 사라지는데, 새 팝업의 루프가 그 안에서
///   돌면 앞 팝업의 루프는 끝나지 못해 화면에 남는다. 그래서 새 팝업을 열기 <b>전에</b> 앞의 것을 숨긴다.
///   <para>주의: <paramref name="AFrom"/> 을 담은 팝업(예: 드롭다운 패널 안의 콤보)은 남긴다 — 그것은 부모다.</para>
/// </remarks>
/// <param name="AFrom">새 팝업을 여는 컨트롤.</param>
procedure SCCloseUnrelatedPopups(AFrom: TControl);

var
  /// <summary>
  ///   시험용 — 걸려 있으면 <c>ShowAt</c> 이 창을 띄우지 않고 이것을 부른다. 시험은 받은 팝업의 내용(목록·단추)을
  ///   직접 눌러 고르거나 <c>ClosePopup</c> 한다. 돌아오면 팝업이 닫힌 것으로 본다.
  /// </summary>
  /// <remarks>
  ///   주의: 앱 코드에서 쓰지 않는다. 모달 루프·포그라운드 가져오기를 건너뛰므로 시험 프로세스가 사용자의 화면과
  ///   입력을 빼앗지 않고, 끝나지 않는 루프에 갇히지도 않는다.
  /// </remarks>
  SCPopupDriver: TProc<TSCPopupControl>;

implementation

{$REGION 'Standalone'}

var
  GPopupControlCount: Integer = 0;
  { 지금 ShowAt 루프를 돌고 있는 팝업들 — 연 차례대로. }
  GOpenPopups: TArray<TSCPopupControl>;

function HasActivePopupControl: Boolean;
begin
  Result := GPopupControlCount > 0;
end;

procedure SCCloseUnrelatedPopups(AFrom: TControl);
begin
  for var LPopup in GOpenPopups do
  begin
    if Assigned(AFrom) and LPopup.ContainsControl(AFrom) then
    begin
      Continue;
    end;

    LPopup.ClosePopup;

    { 주의: 곧바로 숨긴다 — FClosing 만 세우면 루프가 끝날 때까지(= 새 팝업이 닫힐 때까지) 화면에 남는다.
      VCL 의 Visible 은 건드리지 않는다: 루프는 FClosing 을 보고 나가고, 정리는 ShowAt 의 finally 가 한다. }
    if LPopup.HandleAllocated then
    begin
      ShowWindow(LPopup.Handle, SW_HIDE);
    end;
  end;
end;

procedure RegisterOpenPopup(APopup: TSCPopupControl);
begin
  GOpenPopups := GOpenPopups + [APopup];
end;

procedure UnregisterOpenPopup(APopup: TSCPopupControl);
begin
  for var I := High(GOpenPopups) downto 0 do
  begin
    if GOpenPopups[I] = APopup then
    begin
      Delete(GOpenPopups, I, 1);
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCPopupControl'}

constructor TSCPopupControl.CreatePopup(AContent: TWinControl);
begin
  inherited CreateNew(nil);

  { 주의: <b>콘텐츠와 같은 배율로 먼저 맞춘다.</b> VCL 의 <c>CreateNew</c> 는 DPI 를
    맞춰 주지 않아 이 창의 <c>CurrentPPI</c> 는 96 인데, 넘겨받은 콘텐츠는 150% 화면의
    폼에서 만들어져 144 다. 그대로 <c>Parent</c> 를 바꾸면 <b>VCL 이 자식을 새 부모의
    배율로 다시 재어</b> 콘텐츠가 그 자리에서 3분의 2로 줄어든다.
    주의: 붙이기 <b>전에</b> 해야 한다 — 붙은 뒤에는 이미 줄어든 뒤다. }
  if (AContent <> nil) and (AContent.CurrentPPI > 0) then
  begin
    ScaleForPPI(AContent.CurrentPPI);
  end
  else
  begin
    ScaleForCurrentDPI;
  end;

  FContent := AContent;
  FClosing := False;

  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  Position := poDesigned;
  Color := Theme('bg');

  if FContent <> nil then
  begin
    Width := FContent.Width;
    Height := FContent.Height;
    FContent.Parent := Self;
    FContent.Align := alClient;
  end;
end;

destructor TSCPopupControl.Destroy;
begin
  { 주의: 루프 도중 파괴돼도 목록에 죽은 참조가 남지 않게. }
  UnregisterOpenPopup(Self);

  // UIA 프로바이더 정리 — 무효화·연결 해제·SendMessage 컨텍스트 예외 처리까지
  // TSCUIAHost.Release 안에 있다.
  FUIAHost.Release;

  inherited;
end;

procedure TSCPopupControl.WMGetObject(var AMessage: TMessage);
begin
  // 소멸 중 가드·루트 판별·프로바이더 생성은 전부 TSCUIAHost 안에 있다.
  if not FUIAHost.HandleGetObject(Self, AMessage) then
  begin
    inherited;
  end;
end;

procedure TSCPopupControl.ClosePopup;
begin
  FClosing := True;
end;

procedure TSCPopupControl.CreateParams(var AParams: TCreateParams);
begin
  inherited;
  AParams.Style := WS_POPUP;
  AParams.ExStyle := WS_EX_TOOLWINDOW or WS_EX_TOPMOST;
end;

procedure TSCPopupControl.ShowAt(AX, AY: Integer);
begin
  var LMonitor := Screen.MonitorFromPoint(Point(AX, AY));

  // 주의: 부모 없이 만든 콘텐츠(Create(nil))는 CurrentPPI 가 96 에 머물러, CreatePopup 이 그 배율을
  //   따르면 150% 화면에서 팝업이 통째로 96DPI 크기로 뜬다. 뜰 모니터의 DPI 로 맞춘다 —
  //   경계 계산보다 먼저여야 크기가 맞는다.
  // 주의: <b><c>CurrentPPI</c> 와 견주지 않는다</b>. 핸들이 있으면 그것은 VCL 이 쥔 배율이
  //   아니라 <b>창의 실제 DPI</b>(<c>GetDpiForWindow</c>)라, 창이 이미 그 모니터에 있으면 둘이 같아
  //   보여 <b>맞추기를 건너뛰고</b> VCL 의 배율은 96 에 남는다 — 줄은 크게 그리는데 창은 96 크기라
  //   목록이 모자란다. <c>ScaleForPPI</c> 는 VCL 이 쥔 값과 같으면 스스로 아무것도 하지 않는다.
  if Assigned(LMonitor) and (LMonitor.PixelsPerInch > 0) then
  begin
    ScaleForPPI(LMonitor.PixelsPerInch);
  end;

  if LMonitor <> nil then
  begin
    if AX + Width > LMonitor.WorkareaRect.Right then
      AX := LMonitor.WorkareaRect.Right - Width;
    { 주의: 아래에 자리가 없어 위로 뒤집을 때는 <b>기준 컨트롤의 높이만큼 더</b> 올린다. 넘어온 Y 는 컨트롤의
      아래 끝이라, 팝업 높이만 빼면 팝업이 컨트롤을 덮어 친 글자가 보이지 않는다. }
    if AY + Height > LMonitor.WorkareaRect.Bottom then
      AY := AY - Height - FAnchorHeight;
    if AX < LMonitor.WorkareaRect.Left then
      AX := LMonitor.WorkareaRect.Left;
    if AY < LMonitor.WorkareaRect.Top then
      AY := LMonitor.WorkareaRect.Top;
  end;

  Left := AX;
  Top := AY;

  Inc(GPopupControlCount);
  RegisterOpenPopup(Self);

  if Assigned(SCPopupDriver) then
  begin
    try
      HandleNeeded;
      SCPopupDriver(Self);
    finally
      Dec(GPopupControlCount);
      UnregisterOpenPopup(Self);
    end;

    Exit;
  end;

  { 주의: 열기 직전의 포그라운드 창을 기억한다 — 닫을 때 돌려주기 위해서다. 팝업 메뉴가
    호스팅한 콤보의 드롭다운처럼, 이 창을 띄운 쪽이 활성화를 잃으면 스스로 닫히는
    창일 수 있다. 돌려주지 않으면 드롭다운을 고른 뒤 메뉴가 죽은 채로 남는다. }
  var LPrevForeground := GetForegroundWindow;
  SCAttachPopupOwner(Self, LPrevForeground);

  { 등장 페이드 — 툭 튀어나오지 않게. 보이기 전에 투명하게 만들어 두어야 첫 프레임이
    번쩍이지 않는다. }
  SCFadeInPopupPrepare(Self);
  Show;
  SCFadeInPopupRun(Self);

  SetForegroundWindow(Handle);

  { 콘텐츠 컨트롤에 키보드 포커스 전달 }
  if (FContent <> nil) and FContent.CanFocus then
    FContent.SetFocus
  else
  begin
    for var I := 0 to ControlCount - 1 do
    begin
      if (Controls[I] is TWinControl) and TWinControl(Controls[I]).CanFocus then
      begin
        TWinControl(Controls[I]).SetFocus;
        Break;
      end;
    end;
  end;

  try
    while Visible and not FClosing do
    begin
      Application.HandleMessage;
      if Application.Terminated then
        Break;
    end;
  finally
    Dec(GPopupControlCount);
    UnregisterOpenPopup(Self);
    { HandleMessage 루프 도중 팝업이 파괴됐을 수 있다 — 핸들이 사라진 폼에
      Hide 를 호출하면 폴트한다. csDestroying 일 때는 건너뛴다. }
    if not (csDestroying in ComponentState) then
      Hide;

    RestoreForeground(LPrevForeground);
  end;
end;

procedure TSCPopupControl.SetFocus;
begin
  if not SCCanTakeFocus(Self) then
  begin
    Exit;
  end;

  inherited SetFocus;
end;

{ 열기 전 포그라운드였던 창에 활성화를 돌려준다.

  주의: 단, 지금 포그라운드가 <b>다른 프로세스</b>면 돌려주지 않는다 — 사용자가 다른 앱을
  클릭해서 이 팝업이 닫힌 경우이고, 거기서 활성화를 빼앗아 오면 남의 창을 가로채는
  꼴이 된다. }
procedure TSCPopupControl.RestoreForeground(APrevWnd: HWND);
begin
  if (APrevWnd = 0) or not IsWindow(APrevWnd) then
  begin
    Exit;
  end;

  var LFore := GetForegroundWindow;
  if LFore = APrevWnd then
  begin
    Exit;
  end;

  var LPid: DWORD := 0;
  if LFore <> 0 then
  begin
    GetWindowThreadProcessId(LFore, LPid);
  end;

  if LPid <> GetCurrentProcessId then
  begin
    Exit;
  end;

  SetForegroundWindow(APrevWnd);
end;

procedure TSCPopupControl.CMDialogKey(var AMsg: TCMDialogKey);
begin
  // ESC 키 → 팝업 닫기. 모든 팝업 종류(달력·콤보 등)에 공통 적용
  if AMsg.CharCode = VK_ESCAPE then
  begin
    ClosePopup;
    AMsg.Result := 1;
    Exit;
  end;

  inherited;
end;

procedure TSCPopupControl.WMActivate(var AMsg: TWMActivate);
begin
  inherited;

  if AMsg.Active = WA_INACTIVE then
    ClosePopup;
end;

{ ---- ISCAccessible — 팝업 호스트 루트(urPane). 호스팅하는 콘텐츠 컨트롤이 자체 HWND 로
  UIA 트리에 자식으로 자동 노출되므로, 루트는 팝업 창 자체만 최소 노출한다(내부 요소 없음). }

function TSCPopupControl.UIARole: TSCUIARole;
begin
  Result := urPane;
end;

function TSCPopupControl.UIAName: string;
begin
  Result := Hint;
  if Result = '' then
  begin
    Result := Name;
  end;
end;

function TSCPopupControl.UIAValue: string;
begin
  Result := '';
end;

function TSCPopupControl.UIAPatterns: TSCUIAPatterns;
begin
  // 팝업 호스트 루트는 패턴 없음(콘텐츠 컨트롤이 자체 패턴을 노출).
  Result := [];
end;

function TSCPopupControl.UIAEnabled: Boolean;
begin
  Result := Enabled;
end;

procedure TSCPopupControl.UIAInvoke;
begin
  // no-op.
end;

function TSCPopupControl.UIAToggleState: TSCUIAToggle;
begin
  Result := utOff;
end;

procedure TSCPopupControl.UIAToggle;
begin
  // no-op.
end;

function TSCPopupControl.UIAReadOnly: Boolean;
begin
  Result := True;
end;

procedure TSCPopupControl.UIASetValue(const AValue: string);
begin
  // no-op.
end;

function TSCPopupControl.UIAElements: TSCUIAElements;
begin
  // 콘텐츠는 자식 컨트롤(자체 HWND)이 노출 — 루트는 내부 요소 없음.
  Result := nil;
end;

procedure TSCPopupControl.UIAElementInvoke(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCPopupControl.UIAElementSelect(const AId: Integer);
begin
  // 내부 요소 없음(no-op).
end;

procedure TSCPopupControl.UIAElementExpand(const AId: Integer; AExpand: Boolean);
begin
  // no-op.
end;

function TSCPopupControl.UIASelected: Boolean;
begin
  Result := False;
end;

procedure TSCPopupControl.UIASelectSelf;
begin
  // no-op.
end;

procedure TSCPopupControl.UIAElementToggle(const AId: Integer);
begin
  // no-op.
end;

function TSCPopupControl.UIARange: TSCUIARange;
begin
  Result := Default(TSCUIARange);
end;

procedure TSCPopupControl.UIARangeSetValue(const AValue: Double);
begin
  // RangeValue 패턴 미지원(no-op).
end;

function TSCPopupControl.UIAExpanded: Boolean;
begin
  Result := False;
end;

procedure TSCPopupControl.UIAExpandSelf(const AExpand: Boolean);
begin
  // no-op.
end;

{$ENDREGION}

end.
