/// <summary>
///   「항상 위」 창 때문에 모달 대화상자가 뒤로 숨어 앱이 멈춘 것처럼 되는 것을 막는다.
/// </summary>
/// <remarks>
///   모달이 뜨면 주인 창들이 막힌다 — 그 모달이 우리 앱의 다른 「항상 위」 창 밑에 깔리면 누를 수도, 꺼낼 수도 없어 강제 종료
///   말고는 길이 없다. VCL 은 <c>ShowModal</c> 때 「항상 위」 창을 잠시 내리지만(<c>NormalizeTopMosts</c>) 두 경우를 놓친다:
///   <list type="bullet">
///     <item>주인이 메인 폼(또는 앱 창)이 <b>아닌</b> 「항상 위」 창 — 다른 폼이 주인인 떠 있는 창, 주인 없는 창.</item>
///     <item>VCL <c>ShowModal</c> 이 <b>아닌</b> 모달 — <c>Winapi.MessageBox</c>·작업 대화상자·공용 대화상자. 이것들은 주인 폼만 막고
///       앱 창은 건드리지 않아 VCL 의 내리기가 돌지 않는다(실측: 주인 없는 「항상 위」 창 밑에 메시지 상자가 깔렸다).</item>
///   </list>
///   그래서 사건에 기대지 않고 <b>상태를 본다</b>: 300ms 마다 이 앱의 창 중 「주인이 막힌, 보이고 켜진 창」(= 모달)을 찾아,
///   다른 「항상 위」 창이 있으면 그 모달을 「항상 위」 층으로 올린다. 모달이 아니게 되면 되돌린다. 사용자가 「항상 위」로 둔 창은
///   건드리지 않는다. 덤으로, 모달이 어느 모니터에도 없으면(떼어 낸 모니터) 주인 창의 모니터 가운데로 옮긴다.
///   SCForm 이 uses 하므로 SC 폼을 쓰는 앱은 따로 켜지 않아도 돈다. 끄려면 <c>TSCTopMostGuard.Enabled := False</c>.
/// </remarks>
unit SCTopMostGuard;

interface

type
  TSCTopMostGuard = class
  public
    /// <summary>지금 한 번 본다(시험·진단). 평소에는 타이머가 부른다.</summary>
    class procedure Check; static;
    /// <summary>켜고 끈다. 기본 켬.</summary>
    class procedure SetEnabled(AValue: Boolean); static;
    class function GetEnabled: Boolean; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Winapi.Windows,
  Winapi.MultiMon,
  Vcl.ExtCtrls;
{$ENDREGION}

const
  CHECK_MS = 300;

type
  TGuardHost = class
  strict private
    FTimer: TTimer;
    FPromoted: TList<HWND>;
    FMoved: TList<HWND>;
    procedure Tick(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Check;
    property Timer: TTimer read FTimer;
  end;

  TWindowScan = record
    Modals: TList<HWND>;
    TopMosts: TList<HWND>;
  end;
  PWindowScan = ^TWindowScan;

var
  GHost: TGuardHost;
  GEnabled: Boolean = True;

function IsOurs(AWnd: HWND): Boolean;
begin
  var LPid: DWORD := 0;
  GetWindowThreadProcessId(AWnd, LPid);
  Result := LPid = GetCurrentProcessId;
end;

function IsTopMost(AWnd: HWND): Boolean;
begin
  Result := GetWindowLong(AWnd, GWL_EXSTYLE) and WS_EX_TOPMOST <> 0;
end;

{ 모달 — 보이고 켜졌고, 주인이 막혀 있다. }
function IsBlockingModal(AWnd: HWND): Boolean;
begin
  if not IsWindowVisible(AWnd) or not IsWindowEnabled(AWnd) then
  begin
    Exit(False);
  end;

  var LOwner := GetWindow(AWnd, GW_OWNER);
  Result := (LOwner <> 0) and not IsWindowEnabled(LOwner);
end;

function ScanProc(AWnd: HWND; AParam: LPARAM): BOOL; stdcall;
begin
  Result := True;
  if not IsOurs(AWnd) or not IsWindowVisible(AWnd) then
  begin
    Exit;
  end;

  var LScan := PWindowScan(AParam);
  if IsBlockingModal(AWnd) then
  begin
    LScan.Modals.Add(AWnd);
  end
  else
  if IsTopMost(AWnd) then
  begin
    LScan.TopMosts.Add(AWnd);
  end;
end;

{ 어느 모니터에도 없으면 주인의 모니터 작업 영역 가운데로. }
procedure BringOnScreen(AWnd: HWND);
begin
  if MonitorFromWindow(AWnd, MONITOR_DEFAULTTONULL) <> 0 then
  begin
    Exit;
  end;

  var LOwner := GetWindow(AWnd, GW_OWNER);
  var LMon := MonitorFromWindow(LOwner, MONITOR_DEFAULTTONEAREST);
  var LInfo: TMonitorInfo;
  LInfo.cbSize := SizeOf(LInfo);
  var R: TRect;
  if not GetMonitorInfo(LMon, @LInfo) or not GetWindowRect(AWnd, R) then
  begin
    Exit;
  end;

  var W := R.Width;
  var H := R.Height;
  var LWork := LInfo.rcWork;
  SetWindowPos(AWnd, 0, LWork.Left + (LWork.Width - W) div 2, LWork.Top + (LWork.Height - H) div 2, 0, 0,
    SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
end;

{$REGION 'TGuardHost'}
constructor TGuardHost.Create;
begin
  inherited;
  FPromoted := TList<HWND>.Create;
  FMoved := TList<HWND>.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := CHECK_MS;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := GEnabled;
end;

destructor TGuardHost.Destroy;
begin
  FTimer.Free;
  FMoved.Free;
  FPromoted.Free;
  inherited;
end;

procedure TGuardHost.Tick(Sender: TObject);
begin
  try
    Check;
  except
    { 지키는 쪽이 앱을 넘어뜨리면 안 된다. }
  end;
end;

procedure TGuardHost.Check;
begin
  var LScan: TWindowScan;
  LScan.Modals := TList<HWND>.Create;
  LScan.TopMosts := TList<HWND>.Create;
  try
    EnumWindows(@ScanProc, LPARAM(@LScan));

    { 모달이 아니게 된 창은 우리가 올린 「항상 위」를 되돌린다. }
    for var I := FPromoted.Count - 1 downto 0 do
    begin
      var W := FPromoted[I];
      if not IsWindow(W) then
      begin
        FPromoted.Delete(I);
      end
      else
      if not LScan.Modals.Contains(W) then
      begin
        SetWindowPos(W, HWND_NOTOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
        FPromoted.Delete(I);
      end;
    end;

    for var I := FMoved.Count - 1 downto 0 do
    begin
      if not LScan.Modals.Contains(FMoved[I]) then
      begin
        FMoved.Delete(I);
      end;
    end;

    for var M in LScan.Modals do
    begin
      if not FMoved.Contains(M) then
      begin
        BringOnScreen(M);
        FMoved.Add(M);
      end;

      { 가릴 수 있는 「항상 위」 창이 있을 때만 올린다 — 없으면 건드리지 않는다. }
      if (LScan.TopMosts.Count > 0) and not IsTopMost(M) then
      begin
        SetWindowPos(M, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
        FPromoted.Add(M);
      end;
    end;
  finally
    LScan.TopMosts.Free;
    LScan.Modals.Free;
  end;
end;
{$ENDREGION}

{$REGION 'TSCTopMostGuard'}
class procedure TSCTopMostGuard.Check;
begin
  if Assigned(GHost) then
  begin
    GHost.Check;
  end;
end;

class procedure TSCTopMostGuard.SetEnabled(AValue: Boolean);
begin
  GEnabled := AValue;
  if Assigned(GHost) then
  begin
    GHost.Timer.Enabled := AValue;
  end;
end;

class function TSCTopMostGuard.GetEnabled: Boolean;
begin
  Result := GEnabled;
end;
{$ENDREGION}

initialization
  { 주의: 메인 스레드의 initialization — 타이머는 메시지 루프(모달 루프 포함)가 돌린다. 메시지 상자의 루프 안에서도 돈다. }
  { 주의: IDE(디자인 패키지가 이 유닛을 싣는다) 안에서는 돌리지 않는다 — IDE 의 창은 IDE 가 다룬다. }
  if (MainThreadID = GetCurrentThreadId) and not SameText(ExtractFileName(ParamStr(0)), 'bds.exe') then
  begin
    GHost := TGuardHost.Create;
  end;

finalization
  FreeAndNil(GHost);

end.
