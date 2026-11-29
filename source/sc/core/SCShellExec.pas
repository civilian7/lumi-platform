/// <summary>
///   셸 명령 실행 + stdout/stderr 캡처.
///   주의: 알맹이는 <see cref="SCProcess"/> 의 <c>TSCProcess</c> 이고, 이 유닛은 그 위에 얹은
///   <b>얇은 파사드</b>입니다 — 기존 호출부가 한 글자도 바뀌지 않게 시그니처·반환형·의미를
///   그대로 유지합니다. 새 코드는 <c>TSCProcess</c> 를 직접 쓰세요.
/// </summary>
unit SCShellExec;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>프로세스의 종료 코드, 표준 출력과 표준 오류, 실행 경과 시간(밀리초)을 담습니다.</summary>
  TSCShellResult = record
    ExitCode: Integer;
    StdOut: string;
    StdErr: string;
    ElapsedMs: Integer;
  end;

/// <summary>
///   셸 명령을 실행하고 결과를 반환합니다.
/// </summary>
/// <param name="ACommand">
///   실행할 명령 (cmd /c 자동 래핑)
/// </param>
/// <param name="ATimeoutMs">
///   타임아웃 (0=무제한, 기본 30초)
/// </param>
/// <param name="AWorkDir">
///   작업 디렉터리 (빈 문자열=현재)
/// </param>
/// <returns>종료 코드 · stdout · stderr · 경과 시간. 제한 시간을 넘기면 종료 코드 -2.</returns>
/// <remarks>
///   주의: 이 함수의 계약은 「<b>셸</b> 명령을 준다」입니다 — 그래서 <c>cmd.exe /c</c> 로 감쌉니다.
///   파이프(<c>|</c>)·리다이렉션(<c>&gt;</c>)·내장 명령(<c>dir</c>·<c>set</c>)이 그대로 동작합니다.
///   주의: 대신 <c>cmd</c> 의 따옴표 벗기기 규칙에 걸립니다 — 인용이 중요한 실행에는
///   <see cref="ShellExecArgs"/> 를 쓰세요(그쪽은 셸을 거치지 않습니다).
/// </remarks>
function ShellExec(const ACommand: string; ATimeoutMs: Cardinal = 30000;  const AWorkDir: string = ''): TSCShellResult;

/// <summary>
///   프로그램 + 인수 배열로 실행합니다.
/// </summary>
/// <param name="AProgram">실행 파일</param>
/// <param name="AArgs">인수 배열. 각 인수는 <c>CommandLineToArgvW</c> 규칙으로 인용됩니다.</param>
/// <param name="ATimeoutMs">타임아웃 (0=무제한, 기본 30초)</param>
/// <param name="AWorkDir">작업 디렉터리 (빈 문자열=현재)</param>
/// <returns>종료 코드 · stdout · stderr · 경과 시간</returns>
/// <remarks>주의: 셸을 거치지 않습니다 — 파이프·리다이렉션은 동작하지 않습니다.</remarks>
function ShellExecArgs(const AProgram: string; const AArgs: array of string; ATimeoutMs: Cardinal = 30000; const AWorkDir: string = ''): TSCShellResult;

/// <summary>
///   PATH에서 실행 파일을 찾습니다. 없으면 빈 문자열.
/// </summary>
function ShellWhich(const AName: string): string;

/// <summary>
///   단일 명령행 인수를 Windows CommandLineToArgvW 규칙에 맞게 인용합니다.
///   (백슬래시 런 처리 + 내부 따옴표 이스케이프). 인용이 필요 없으면 원문 그대로.
///   사용자 입력을 명령행에 안전하게 합치기 위한 헬퍼입니다.
/// </summary>
function ShellQuoteArg(const AArg: string): string;

implementation

{$REGION 'uses'}
uses
  SCProcess;
{$ENDREGION}

const
  // 주의: 이 유닛이 내는 제한 시간 표시다. 소비처가 이 stderr 를 사용자에게 그대로
  //   보이므로 문구를 바꾸지 않는다(TSCProcess 는 한국어로 다르게 적는다 — 아래 참조).
  TIMEOUT_MSG = 'Process timed out';

function ShellQuoteArg(const AArg: string): string;
begin
  Result := SCProcess.SCQuoteArg(AArg);
end;

function ShellExecInternal(const ACmdLine: string; ATimeoutMs: Cardinal; const AWorkDir: string): TSCShellResult;
begin
  var LOptions := TSCProcOptions.Create;
  LOptions.TimeoutMs := ATimeoutMs;
  LOptions.WorkDir := AWorkDir;

  var LRun := TSCProcess.ExecCmdLine(ACmdLine, LOptions);

  Result.ExitCode := LRun.ExitCode;
  Result.StdOut := LRun.StdOut;
  Result.StdErr := LRun.StdErr;
  Result.ElapsedMs := LRun.ElapsedMs;

  if not LRun.TimedOut then
  begin
    Exit;
  end;

  { 주의: TSCProcess 는 제한 시간을 넘기면 stderr 뒤에 한국어 안내를 덧붙인다. 이 파사드의
    계약은 위 TIMEOUT_MSG 이므로 덧붙은 부분을 떼고 바꿔 단다.
    주의: 문구가 달라져 떼지 못하면 그냥 덧붙인다 — 표시가 사라지는 것(-2 인데 사유가 없는 것)이
    한 줄 더 붙는 것보다 나쁘다. }
  var LText := Result.StdErr;
  var LNote := Format('제한 시간 %d ms 를 넘겨 트리째 세웠습니다.', [ATimeoutMs]);

  if LText.EndsWith(LNote) then
  begin
    Delete(LText, Length(LText) - Length(LNote) + 1, Length(LNote));

    if LText.EndsWith(sLineBreak) then
    begin
      Delete(LText, Length(LText) - Length(sLineBreak) + 1, Length(sLineBreak));
    end;
  end;

  if LText <> '' then
  begin
    LText := LText + sLineBreak;
  end;

  Result.StdErr := LText + TIMEOUT_MSG;
end;

function ShellExec(const ACommand: string; ATimeoutMs: Cardinal; const AWorkDir: string): TSCShellResult;
begin
  { 주의: cmd.exe /c 감싸기를 유지한다 — 이 함수의 계약이 「셸 명령을 준다」이기 때문이다.
    소비처(SCUia.Script.Shell 의 shell.run)가 JS 쪽에 「cmd.exe 로 명령을 실행」이라고
    문서화해 두었고, 사용자 스크립트가 파이프·리다이렉션을 그대로 쓴다.
    주의: TSCProcess.ExecCmdLine 자체는 감싸지 않는다(cmd 의 따옴표 벗기기 때문). 셸이 필요한
    쪽만 여기서 명시적으로 감싼다 — 사양 §5.6 이 말하는 「부르는 쪽이 명시」가 이 자리다. }
  { 주의: cmd.exe 는 시스템 폴더의 전체 경로로 부른다 — 이름만 주면 앱 폴더·현재 폴더부터 찾아, 내려받기 폴더에서
    문서를 연 앱이 거기 놓인 가짜 cmd.exe 를 돌렸다.
    주의: /s /c "…" 로 감싼다 — 그래야 cmd 가 명령의 첫·끝 따옴표만 벗겨 「"C:\Program Files\x.exe" "인자"」 가 깨지지 않는다. }
  var LSysDir: array[0..MAX_PATH] of Char;
  var LLen := GetSystemDirectory(LSysDir, Length(LSysDir));
  var LCmd := 'cmd.exe';
  if (LLen > 0) and (LLen < Length(LSysDir)) then
  begin
    LCmd := IncludeTrailingPathDelimiter(string(LSysDir)) + 'cmd.exe';
  end;

  Result := ShellExecInternal('"' + LCmd + '" /s /c "' + ACommand + '"', ATimeoutMs, AWorkDir);
end;

function ShellExecArgs(const AProgram: string; const AArgs: array of string; ATimeoutMs: Cardinal; const AWorkDir: string): TSCShellResult;
begin
  Result := ShellExecInternal(SCBuildCmdLine(AProgram, AArgs), ATimeoutMs, AWorkDir);
end;

function ShellWhich(const AName: string): string;
begin
  Result := SCProcess.SCWhich(AName);
end;

end.
