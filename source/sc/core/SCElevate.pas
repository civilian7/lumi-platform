/// <summary>
///   일반 권한으로 도는 앱이 <b>특정 작업 하나만</b> 관리자 권한으로 시키기 위한 도우미.
///   앱 자신은 그대로 살아 있고, 승격된 <b>다른 프로세스</b>가 그 일을 하고 끝난다.
/// </summary>
/// <remarks>
///   <para>주의: <b>실행 중인 프로세스는 승격시킬 수 없다.</b> UAC 승격은 커널이 새 토큰을
///   만들어 <b>새 프로세스</b>에 붙이는 일이고, 그것을 실제로 하는 것은 AppInfo 서비스다.
///   기존 프로세스의 무결성 수준을 올리는 API 는 없다 — <c>AdjustTokenPrivileges</c> 는
///   <b>이미 가진</b> 특권을 켜는 것이지 없는 권한을 만들지 못한다. 그래서 이 유닛이 하는
///   일은 「승격」이 아니라 <b>「승격된 프로세스를 띄우고 기다리기」</b>다.</para>
///
///   <para>주의: <b>표준 출력을 받을 수 없다.</b> 승격은 <c>ShellExecuteEx</c> 로만 되는데
///   그것은 파이프를 걸 수단이 없다(<c>CreateProcess</c> 라면 되지만 그쪽은 승격을 못 한다 —
///   그래서 <c>TSCProcess</c> 로는 이 일을 할 수 없다). 결과는 <b>종료 코드</b>로 받거나,
///   자식이 <b>파일에 써 두고</b> 부모가 읽는다. 그 이상은 방법이 없다.</para>
///
///   <para><b>같은 exe 를 다시 쓰는 것이 가장 간단하다</b> — 도우미 exe 를 따로 만들 필요가 없다. 표준 길은
///   <b>이름 붙은 작업</b>이다:</para>
///   <code>
///   // 작업을 등록한다(그 기능이 든 유닛의 initialization) — 인자를 받고, 결과 글을 돌려주고, 종료 코드를 낸다.
///   TSCElevate.RegisterTask('hosts.write',
///     function(const AArgs: TArray&lt;string&gt;; out AResult: string): Integer
///     begin
///       TFile.WriteAllText('C:\Windows\System32\drivers\etc\hosts', AArgs[0]);
///       Result := 0;
///     end);
///
///   // .dpr 최상단 — 폼을 만들기 전. 승격된 자식으로 떴으면 그 작업만 하고 끝난다.
///   begin
///     if TSCElevate.HandleTask then Exit;
///     Application.Initialize;
///     ...
///
///   // 앱 쪽 — 이미 관리자면 그 자리에서, 아니면 UAC 를 거쳐 승격된 자기 자신으로.
///   var LText: string;
///   var LRes := TSCElevate.RunTask('hosts.write', [LNewText], Handle, 60000, LText);
///   if LRes.Cancelled then ...      // 사용자가 거부 — 오류가 아니다
///   else if LRes.Succeeded then ...
///   </code>
///   <para>인자는 실행 인자 규약(<c>SCCommandLine</c>)으로 넘긴다 — 따옴표·공백이 든 값도 그대로 간다. 결과 글은
///   임시 파일로 돌아온다(아래 「표준 출력을 받을 수 없다」). 주의: 비밀값은 인자로 넘기지 않는다 — 프로세스 목록에 보인다.</para>
///   <para>앱 전체를 관리자로 다시 띄우려면 <c>RestartElevated</c>(지금 앱은 부른 쪽이 닫는다).</para>
///
///   <para>주의: <b>승격된 프로세스는 무결성 수준이 다르다.</b> 그래서 그쪽 창에는 탐색기에서
///   파일을 <b>끌어다 놓을 수 없고</b>(UIPI 가 낮은 무결성의 입력·메시지를 막는다), 매핑된
///   네트워크 드라이브가 보이지 않으며, 일반 프로세스가 보낸 윈도 메시지가 닿지 않는다.
///   승격된 자식이 <b>화면을 오래 붙들지 않게</b> 설계하면 이 문제를 대부분 피한다.</para>
///
///   <para>주의: 권한이 <b>계속</b> 필요하면 이 길이 아니라 서비스(<c>TSCService</c>)다 —
///   그쪽은 UAC 창이 한 번도 뜨지 않는다. 이 유닛은 <b>가끔 한 번</b>을 위한 것이다.</para>
/// </remarks>
unit SCElevate;

interface

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>승격된 자식에서 도는 작업. 인자를 받아 결과 글(<paramref name="AResult"/>)을 남기고 종료 코드를 돌려준다(0 = 성공).</summary>
  TSCElevatedTaskProc = reference to function(const AArgs: TArray<string>; out AResult: string): Integer;

  /// <summary>승격 실행의 결과. 실패 원인을 구별할 수 있게 갈라 둔다.</summary>
  TSCElevateResult = record
    /// <summary>승격된 프로세스를 띄웠는가. False 면 아래 <see cref="Cancelled"/> 를 본다.</summary>
    Launched: Boolean;
    /// <summary>
    ///   사용자가 UAC 동의를 <b>거부</b>했는가(<c>ERROR_CANCELLED</c>).
    /// </summary>
    /// <remarks>
    ///   주의: <b>이것은 오류가 아니라 정상 경로다.</b> 예외로 다루면 사용자가 "아니오"를 누른
    ///   것뿐인데 오류 창이 하나 더 뜬다. 조용히 물러나거나 안내 한 줄이면 된다.
    /// </remarks>
    Cancelled: Boolean;
    /// <summary>기다리다 시간이 다 됐는가. 이때 자식은 <b>아직 돌고 있을 수 있다</b>.</summary>
    TimedOut: Boolean;
    /// <summary>
    ///   <b>이미 승격돼 있어서</b> 아무것도 띄우지 않았는가(<see cref="TSCElevate.RunSelf"/> 전용).
    ///   이때 호출자는 그 일을 <b>직접</b> 하면 된다.
    /// </summary>
    AlreadyElevated: Boolean;
    /// <summary>자식의 종료 코드. 띄우지 못했거나 시간이 다 됐으면 의미 없다.</summary>
    ExitCode: Integer;
    /// <summary>실패 원인의 Win32 오류 코드. 없으면 0.</summary>
    Win32Error: DWORD;
    /// <summary>띄웠고, 기다렸고, 종료 코드가 0 인가.</summary>
    function Succeeded: Boolean;
  end;

  /// <summary>관리자 권한이 필요한 작업을 승격된 프로세스로 시키는 헬퍼.</summary>
  TSCElevate = class
  public
    /// <summary>이 프로세스가 <b>승격된 상태</b>로 도는지 확인합니다.</summary>
    /// <returns>승격돼 있으면 <c>True</c>. 조회에 실패하면 <c>False</c>.</returns>
    /// <remarks>
    ///   주의: UAC 를 꺼 둔 시스템이나 내장 Administrator 계정에서는 <b>항상</b> <c>True</c> 다 —
    ///   그 경우 애초에 승격이라는 단계가 없다. "승격이 필요한가"를 판단할 때는 이것만
    ///   보면 되고, <see cref="Run"/> 을 부르기 전에 확인해 <b>이미 승격돼 있으면 그냥
    ///   직접 하는</b> 것이 UAC 창을 한 번 아끼는 길이다.
    /// </remarks>
    class function IsElevated: Boolean; static;

    /// <summary>
    ///   지정한 실행 파일을 <b>관리자 권한으로</b> 띄우고 끝날 때까지 기다립니다.
    /// </summary>
    /// <param name="AExe">실행 파일 경로.</param>
    /// <param name="AArgs">인자 문자열. 공백이 든 값은 호출자가 따옴표로 감쌉니다.</param>
    /// <param name="AOwnerWnd">
    ///   UAC 동의 창의 주인 창. <c>0</c> 이면 임자가 없어 <b>앱 뒤로 숨을 수 있다</b> —
    ///   폼의 <c>Handle</c> 을 넘기십시오.
    /// </param>
    /// <param name="AWaitMs">
    ///   기다릴 시간(ms). <c>INFINITE</c> 면 끝날 때까지. 주의: 사용자가 UAC 창을 그냥 두면
    ///   그동안 계속 기다리므로, UI 스레드에서 부를 때는 유한한 값을 주십시오.
    /// </param>
    /// <returns>결과 레코드. 원인별로 갈라져 있습니다.</returns>
    /// <remarks>
    ///   주의: <b>표준 출력을 받을 수 없다</b>(유닛 주석 참조). 결과는 종료 코드나 파일로 받습니다.
    /// </remarks>
    class function Run(const AExe: string; const AArgs: string = '';
      AOwnerWnd: HWND = 0; AWaitMs: Cardinal = INFINITE): TSCElevateResult; static;

    /// <summary>
    ///   <b>자기 자신</b>을 관리자 권한으로 다시 띄우고 끝날 때까지 기다립니다.
    ///   도우미 exe 를 따로 두지 않는 가장 간단한 길입니다.
    /// </summary>
    /// <param name="AArgs">
    ///   자식에게 줄 인자. 주의: <b>자식이 UI 를 띄우지 않고 그 일만 하고 끝나도록</b> 하는
    ///   표식을 반드시 담으십시오(유닛 주석의 <c>.dpr</c> 관문 예시 참조). 표식이 없으면
    ///   앱이 통째로 하나 더 뜬다.
    /// </param>
    /// <param name="AOwnerWnd">UAC 동의 창의 주인 창.</param>
    /// <param name="AWaitMs">기다릴 시간(ms).</param>
    /// <returns>결과 레코드.</returns>
    class function RunSelf(const AArgs: string; AOwnerWnd: HWND = 0;
      AWaitMs: Cardinal = INFINITE): TSCElevateResult; static;

    /// <summary>이름 붙은 작업을 등록한다(그 기능이 든 유닛의 initialization 에서). 같은 이름이면 덮는다.</summary>
    class procedure RegisterTask(const AName: string; const AProc: TSCElevatedTaskProc); static;
    /// <summary>
    ///   <c>.dpr</c> 최상단(폼 전)에서 부른다. 승격된 자식으로 떴으면 그 작업을 돌리고 결과를 남긴 뒤 True(종료 코드는
    ///   <c>ExitCode</c>) — 부른 쪽은 곧바로 끝낸다. 아니면 아무것도 하지 않고 False.
    /// </summary>
    class function HandleTask: Boolean; overload; static;
    /// <summary><see cref="HandleTask"/> 와 같되 인자를 준다(시험).</summary>
    class function HandleTask(const AArgs: TArray<string>): Boolean; overload; static;
    /// <summary>
    ///   작업을 관리자 권한으로 돌린다 — 이미 관리자면 이 프로세스에서 바로, 아니면 UAC 를 거쳐 승격된 자기 자신으로.
    /// </summary>
    /// <param name="AResultText">작업이 남긴 결과 글.</param>
    class function RunTask(const AName: string; const AArgs: TArray<string>; AOwnerWnd: HWND; AWaitMs: Cardinal;
      out AResultText: string): TSCElevateResult; static;
    /// <summary>승격된 자식에게 줄 인자를 만든다(시험·진단).</summary>
    class function TaskArgs(const AName, AResultFile: string; const AArgs: TArray<string>): TArray<string>; static;
    /// <summary>
    ///   앱 전체를 관리자 권한으로 새로 띄운다(기다리지 않는다). 띄웠으면 True — 부른 쪽이 지금 앱을 닫는다.
    ///   사용자가 거부하면 False(<paramref name="ACancelled"/>).
    /// </summary>
    class function RestartElevated(const AArgs: TArray<string>; AOwnerWnd: HWND; out ACancelled: Boolean): Boolean; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.SyncObjs,
  Winapi.ShellAPI,
  SCCommandLine;
{$ENDREGION}

const
  ARG_TASK = 'sc-elevated-task';
  ARG_RESULT = 'sc-elevated-result';
  { 작업이 없거나 예외로 끝났을 때의 종료 코드. }
  EXIT_NO_TASK = 9001;
  EXIT_TASK_FAILED = 9002;

var
  GTasks: TDictionary<string, TSCElevatedTaskProc>;
  GTasksLock: TCriticalSection;

{$REGION 'TSCElevateResult'}
function TSCElevateResult.Succeeded: Boolean;
begin
  Result := Launched and (not TimedOut) and (ExitCode = 0);
end;
{$ENDREGION}

{$REGION 'TSCElevate'}
class function TSCElevate.IsElevated: Boolean;
begin
  Result := False;

  var LToken: THandle := 0;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, LToken) then
  begin
    Exit;
  end;

  try
    var LElevation := Default(TTokenElevation);
    var LSize: DWORD := 0;
    if GetTokenInformation(LToken, TokenElevation, @LElevation, SizeOf(LElevation), LSize) then
    begin
      Result := LElevation.TokenIsElevated <> 0;
    end;
  finally
    CloseHandle(LToken);
  end;
end;

class function TSCElevate.Run(const AExe, AArgs: string; AOwnerWnd: HWND;
  AWaitMs: Cardinal): TSCElevateResult;
begin
  Result := Default(TSCElevateResult);

  if AExe = '' then
  begin
    Result.Win32Error := ERROR_INVALID_PARAMETER;
    Exit;
  end;

  var LInfo := Default(TShellExecuteInfo);
  LInfo.cbSize := SizeOf(LInfo);

  { 주의: <c>SEE_MASK_NOCLOSEPROCESS</c> 로 프로세스 핸들을 받아야 기다릴 수 있다.
    주의: <c>SEE_MASK_FLAG_NO_UI</c> — 실패를 <b>윈도가 제 오류 창으로</b> 알리지 않게 막는다.
      거부(ERROR_CANCELLED)는 정상 경로라 앱이 직접 다루어야 하는데, 그대로 두면 사용자가
      "아니오"를 누른 뒤 오류 창을 하나 더 보게 된다. }
  LInfo.fMask := SEE_MASK_NOCLOSEPROCESS or SEE_MASK_FLAG_NO_UI;
  { 주의: 주인 창을 준다 — 없으면 동의 창이 임자 없이 떠 앱 뒤로 숨는다. }
  LInfo.Wnd := AOwnerWnd;
  { 이 한 낱말이 승격이다. }
  LInfo.lpVerb := 'runas';
  LInfo.lpFile := PChar(AExe);
  if AArgs <> '' then
  begin
    LInfo.lpParameters := PChar(AArgs);
  end;

  LInfo.nShow := SW_SHOWNORMAL;

  if not ShellExecuteEx(@LInfo) then
  begin
    Result.Win32Error := GetLastError;
    Result.Cancelled := Result.Win32Error = ERROR_CANCELLED;

    Exit;
  end;

  { 주의: 핸들을 못 받는 경우가 있다(연결된 앱이 이미 떠 있어 그쪽으로 넘어간 경우 등).
    띄우기는 했으므로 Launched 는 True 지만 종료 코드는 알 수 없다. }
  if LInfo.hProcess = 0 then
  begin
    Result.Launched := True;
    Result.TimedOut := True;

    Exit;
  end;

  Result.Launched := True;
  try
    var LWait := WaitForSingleObject(LInfo.hProcess, AWaitMs);
    if LWait <> WAIT_OBJECT_0 then
    begin
      Result.TimedOut := True;
      if LWait = WAIT_FAILED then
      begin
        Result.Win32Error := GetLastError;
      end;

      Exit;
    end;

    var LCode: DWORD := 0;
    if GetExitCodeProcess(LInfo.hProcess, LCode) then
    begin
      Result.ExitCode := Integer(LCode);
    end
    else
    begin
      Result.Win32Error := GetLastError;
      Result.TimedOut := True;
    end;
  finally
    CloseHandle(LInfo.hProcess);
  end;
end;

class function TSCElevate.RunSelf(const AArgs: string; AOwnerWnd: HWND;
  AWaitMs: Cardinal): TSCElevateResult;
begin
  Result := Default(TSCElevateResult);

  { 주의: <b>이미 승격돼 있으면 띄우지 않는다.</b> 이것이 무한 재귀를 <b>구조적으로</b> 막는
    유일한 장치다.
    주의: 이 가드가 없으면 이렇게 된다: 자식이 「나는
    승격된 자식이다」를 알아보는 관문을 <b>한 글자 때문에</b> 놓치면(<c>FindCmdLineSwitch</c>
    는 선행 스위치 문자를 <b>딱 한 개만</b> 떼어 내므로 <c>--task</c> 는 <c>-task</c> 로 남아
    <c>'task'</c> 와 맞지 않는다), 자식이 자기를 다시 승격 실행한다. 그런데 자식은 이미
    승격돼 있어 <b>UAC 창도 뜨지 않고</b> 곧바로 손자를 낳는다 — 창과 프로세스가 <b>끝없이</b>
    늘어난다.
    관문을 <b>호출자가 정확히 짜야만</b> 안전한 API 는 안전한 API 가 아니다. 그래서 여기서
    막는다: 승격된 프로세스에서 부르면 아무것도 하지 않고 <c>AlreadyElevated</c> 로 답한다. }
  if IsElevated then
  begin
    Result.AlreadyElevated := True;

    Exit;
  end;

  Result := Run(ParamStr(0), AArgs, AOwnerWnd, AWaitMs);
end;

class procedure TSCElevate.RegisterTask(const AName: string; const AProc: TSCElevatedTaskProc);
begin
  GTasksLock.Enter;
  try
    GTasks.AddOrSetValue(AName.ToLower, AProc);
  finally
    GTasksLock.Leave;
  end;
end;

function TryTask(const AName: string; out AProc: TSCElevatedTaskProc): Boolean;
begin
  GTasksLock.Enter;
  try
    Result := GTasks.TryGetValue(AName.ToLower, AProc);
  finally
    GTasksLock.Leave;
  end;
end;

class function TSCElevate.TaskArgs(const AName, AResultFile: string; const AArgs: TArray<string>): TArray<string>;
begin
  { 작업 인자는 -- 뒤에 — 작업 인자가 - 로 시작해도 우리 옵션으로 읽히지 않는다. }
  Result := ['--' + ARG_TASK + '=' + AName, '--' + ARG_RESULT + '=' + AResultFile, '--'] + AArgs;
end;

class function TSCElevate.HandleTask: Boolean;
begin
  Result := HandleTask(TSCCommandLine.ProcessArgs);
end;

class function TSCElevate.HandleTask(const AArgs: TArray<string>): Boolean;
begin
  var LName := '';
  if not TSCCommandLine.FindValue(AArgs, [ARG_TASK], LName) then
  begin
    Exit(False);
  end;

  { 이 표식이 있으면 무슨 일이 있어도 True — 부른 쪽이 앱을 띄우지 않게. 자식이 앱으로 자라면 승격된 창이 하나 더 뜬다. }
  Result := True;
  var LResultFile := '';
  TSCCommandLine.FindValue(AArgs, [ARG_RESULT], LResultFile);

  var LTaskArgs: TArray<string> := nil;
  var LSep := -1;
  for var I := 0 to High(AArgs) do
  begin
    if AArgs[I] = '--' then
    begin
      LSep := I;
      Break;
    end;
  end;

  if LSep >= 0 then
  begin
    LTaskArgs := Copy(AArgs, LSep + 1, MaxInt);
  end;

  var LText := '';
  var LProc: TSCElevatedTaskProc;
  if not TryTask(LName, LProc) then
  begin
    ExitCode := EXIT_NO_TASK;
    LText := 'unknown task: ' + LName;
  end
  else
  begin
    try
      ExitCode := LProc(LTaskArgs, LText);
    except
      on E: Exception do
      begin
        ExitCode := EXIT_TASK_FAILED;
        LText := E.ClassName + ': ' + E.Message;
      end;
    end;
  end;

  if LResultFile <> '' then
  begin
    try
      TFile.WriteAllText(LResultFile, LText, TEncoding.UTF8);
    except
      { 결과를 못 남겨도 종료 코드는 간다. }
    end;
  end;
end;

class function TSCElevate.RunTask(const AName: string; const AArgs: TArray<string>; AOwnerWnd: HWND;
  AWaitMs: Cardinal; out AResultText: string): TSCElevateResult;
begin
  Result := Default(TSCElevateResult);
  AResultText := '';

  { 이미 관리자면 UAC 없이 이 프로세스에서 — 같은 등록을 쓴다. }
  if IsElevated then
  begin
    Result.AlreadyElevated := True;
    Result.Launched := True;
    var LProc: TSCElevatedTaskProc;
    if not TryTask(AName, LProc) then
    begin
      Result.ExitCode := EXIT_NO_TASK;
      Exit;
    end;

    try
      Result.ExitCode := LProc(AArgs, AResultText);
    except
      on E: Exception do
      begin
        Result.ExitCode := EXIT_TASK_FAILED;
        AResultText := E.ClassName + ': ' + E.Message;
      end;
    end;

    Exit;
  end;

  var LResultFile := TPath.Combine(TPath.GetTempPath, 'sc-elevated-' + TGUID.NewGuid.ToString + '.txt');
  try
    Result := Run(ParamStr(0), SCBuildCommandLine(TaskArgs(AName, LResultFile, AArgs)), AOwnerWnd, AWaitMs);
    if TFile.Exists(LResultFile) then
    begin
      AResultText := TFile.ReadAllText(LResultFile, TEncoding.UTF8);
    end;
  finally
    if TFile.Exists(LResultFile) then
    begin
      TFile.Delete(LResultFile);
    end;
  end;
end;

class function TSCElevate.RestartElevated(const AArgs: TArray<string>; AOwnerWnd: HWND;
  out ACancelled: Boolean): Boolean;
begin
  ACancelled := False;
  var LInfo := Default(TShellExecuteInfo);
  LInfo.cbSize := SizeOf(LInfo);
  LInfo.fMask := SEE_MASK_FLAG_NO_UI;
  LInfo.Wnd := AOwnerWnd;
  LInfo.lpVerb := 'runas';
  LInfo.lpFile := PChar(ParamStr(0));
  var LParams := SCBuildCommandLine(AArgs);
  if LParams <> '' then
  begin
    LInfo.lpParameters := PChar(LParams);
  end;

  LInfo.nShow := SW_SHOWNORMAL;
  Result := ShellExecuteEx(@LInfo);
  if not Result then
  begin
    ACancelled := GetLastError = ERROR_CANCELLED;
  end;
end;
{$ENDREGION}

initialization
  GTasks := TDictionary<string, TSCElevatedTaskProc>.Create;
  GTasksLock := TCriticalSection.Create;

finalization
  FreeAndNil(GTasks);
  FreeAndNil(GTasksLock);

end.
