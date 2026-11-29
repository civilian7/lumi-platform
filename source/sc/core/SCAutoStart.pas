{ 로그인할 때 프로그램이 저절로 뜨게 한다 (<c>HKCU</c> 의 <c>Run</c> 키).

  주의: <b>트레이 상주 프로그램에는 이것이 「있으면 좋은 것」이 아니다.</b> 창도 작업
  표시줄 항목도 없어서, 꺼져 있다는 사실을 사용자가 <b>알아차릴 방법이 없다</b> —
  누르면 아무 일도 안 일어나는 앱으로 보인다.
  주의: <b>서비스로 대신할 수 없는 일이 있다.</b> Windows 서비스는 Session 0 격리 때문에
  사용자 세션의 화면·스피커에 닿지 못한다 — 그런 프로그램은 「자동 로그온 + 트레이
  상주」가 유일한 길이고, 그 절반이 여기다. }
unit SCAutoStart;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>
  ///   로그인 시 자동 실행 등록을 읽고 쓴다. 상태의 원본은 <b>레지스트리</b>이고
  ///   설정 파일에 사본을 두지 않는다.
  /// </summary>
  /// <remarks>
  ///   주의: <b>설정 파일에 두지 않는 이유</b>: 포터블 배포에서 <c>settings.ini</c> 는
  ///   USB 에 딸려 다른 컴퓨터로 간다. 자동 실행은 <b>이 컴퓨터의 사정</b>이라
  ///   따라가면 안 된다 — 라이선스 키를 레지스트리에 둔 것과 같은 이유다.
  ///
  ///   주의: <b><c>HKCU</c> 다</b>(<c>HKLM</c> 이 아니다). 관리자 권한이 필요 없고,
  ///   「압축 풀고 실행」으로 배포되는 프로그램은 애초에 권한을 요구할 수 없다.
  ///
  ///   주의: <b>이름은 실행파일에서 딴다</b> — 한 폴더에 여러 exe 를 두는 제품이 있다 —
  ///   같은 값 이름을 쓰면 나중에 켠 쪽이 상대의 등록을 <b>덮어써 조용히 지운다</b>.
  /// </remarks>
  TSCAutoStart = class
  strict private
    class function RunKeyPath: string; static;
    class function ValueName(const AInstance: string): string; static;
    class function CommandLine(const AArgs: string): string; static;
    class procedure SplitCommandLine(const ACommandLine: string; out AModule, AArgs: string); static;
  public
    /// <summary>지금 등록돼 있는 명령줄. 없으면 빈 문자열.</summary>
    class function Registered: string; overload; static;
    /// <summary>인스턴스 하나의 등록된 명령줄. 없으면 빈 문자열.</summary>
    /// <param name="AInstance">인스턴스 이름(<c>--instance=</c> 의 값). 빈 문자열이면 기본 등록.</param>
    class function Registered(const AInstance: string): string; overload; static;

    /// <summary>로그인 시 자동 실행되도록 등록돼 있는지.</summary>
    /// <returns>등록돼 있으면 <c>True</c>. 레지스트리를 읽지 못해도 <c>False</c>.</returns>
    class function IsEnabled: Boolean; overload; static;
    /// <summary>인스턴스 하나가 로그인 시 자동 실행되도록 등록돼 있는지.</summary>
    /// <param name="AInstance">인스턴스 이름. 빈 문자열이면 기본 등록.</param>
    class function IsEnabled(const AInstance: string): Boolean; overload; static;

    /// <summary>자동 실행을 켜거나 끈다.</summary>
    /// <param name="AValue">켤지 여부. 끄면 값을 지운다.</param>
    /// <returns>레지스트리에 실제로 반영됐으면 <c>True</c>.</returns>
    class function SetEnabled(AValue: Boolean): Boolean; overload; static;

    /// <summary>인자를 함께 등록한다(예: <c>--background --instance=seoul</c>).</summary>
    /// <param name="AValue">켤지 여부. 끄면 <c>AArgs</c> 와 무관하게 값을 지운다.</param>
    /// <param name="AArgs">실행 파일 경로 뒤에 그대로 이어 붙일 인자.</param>
    /// <returns>레지스트리에 실제로 반영됐으면 <c>True</c>.</returns>
    /// <remarks>
    ///   주의: 기존 <c>CommandLine</c> 은 <c>'"' + ParamStr(0) + '"'</c> 뿐이라 인자를
    ///   실을 수 없었다 — <c>--background --instance=seoul</c> 을 등록할 방법이
    ///   없었다(<c>Vcl.SvcMgr.TServiceApplication</c> 이 <c>Path := ParamStr(0)</c>
    ///   로 다중 인스턴스를 막던 것과 같은 모양). 이 오버로드가 그 통로를 연다.
    ///   <para>주의: 무인자 판(<c>SetEnabled(AValue)</c>)은 이 오버로드에
    ///   <c>SetEnabled(AValue, '')</c> 로 위임하므로 기존 호출부는 한 줄도
    ///   바뀌지 않는다.</para>
    ///   <para>주의: <see cref="Sync"/> 는 경로만 다시 쓴다 — 인자는 건드리지 않는다
    ///   (이 오버로드로 등록해 둔 <c>--background</c> 류가 <c>Sync</c> 호출로
    ///   사라지지 않는다).</para>
    /// </remarks>
    class function SetEnabled(AValue: Boolean; const AArgs: string): Boolean; overload; static;
    /// <summary>인스턴스마다 따로 자동 실행을 켜거나 끈다.</summary>
    /// <param name="AValue">켤지 여부. 끄면 그 인스턴스의 값만 지운다.</param>
    /// <param name="AArgs">실행 파일 경로 뒤에 이어 붙일 인자(예: <c>--background --instance=seoul</c>).</param>
    /// <param name="AInstance">인스턴스 이름. 값 이름이 「실행파일$인스턴스」 가 된다.</param>
    /// <returns>레지스트리에 실제로 반영됐으면 <c>True</c>.</returns>
    /// <remarks>
    ///   주의: 인스턴스를 여럿 등록하려면 이것을 쓴다 — 값 이름이 실행파일 하나뿐이면 나중에 등록한 인스턴스가 앞의 것을
    ///   덮어써, 앞의 인스턴스가 조용히 자동 실행에서 빠진다.
    /// </remarks>
    class function SetEnabled(AValue: Boolean; const AArgs, AInstance: string): Boolean; overload; static;

    /// <summary><b>옛 이름</b>으로 남은 자동 실행 등록을 지운다.</summary>
    /// <param name="AValueName">지울 값 이름(실행파일 이름, 확장자 없이).</param>
    /// <returns>지웠으면 <c>True</c>. 원래 없었으면 <c>False</c>.</returns>
    /// <remarks>
    ///   주의: <b>실행파일 이름을 바꾸면 옛 등록이 고아로 남는다.</b> 값 이름이 실행파일에서
    ///   나오므로 <see cref="Sync"/> 는 <b>자기 이름의 값만</b> 보고, 옛 값은 <b>없는 파일을
    ///   가리킨 채</b> 남는다. 사용자에게는 「지웠는데 여전히 등록돼 있다」로 보이고,
    ///   작업 관리자의 시작 프로그램 목록에 <b>죽은 항목</b>이 남는다.
    ///   주의: 개명한 판이 <b>기동할 때 한 번</b> 부른다.
    ///   주의: <b>이름을 확인하고 부를 것</b> — 남의 프로그램 등록을 지울 수 있다.
    /// </remarks>
    class function Forget(const AValueName: string): Boolean; static;

    /// <summary>
    ///   등록된 경로가 지금 실행 중인 파일과 다르면 <b>지금 것으로 고친다</b>.
    ///   등록돼 있지 않으면 아무 일도 하지 않는다.
    /// </summary>
    /// <returns>고쳤으면 <c>True</c>.</returns>
    /// <remarks>
    ///   주의: <b>기동할 때마다 부른다.</b> 「압축 풀고 실행」 배포에서는 사용자가
    ///   폴더를 <b>옮기거나 새 판으로 갈아 끼운다</b>. 그러면 등록된 경로가 없는
    ///   파일을 가리켜 <b>다음 로그인부터 조용히 안 뜬다</b> — 트레이 상주라
    ///   안 떴다는 것조차 눈에 안 띈다.
    ///   주의: 끄고 켜는 것으로는 못 고친다. 사용자는 <b>이미 켜 놓았다고 믿고</b> 있어
    ///   설정 창을 다시 열 이유가 없다.
    /// </remarks>
    class function Sync: Boolean; overload; static;
    /// <summary>인스턴스 하나의 등록 경로를 지금 실행 파일로 고친다(<see cref="Sync"/> 와 같은 규칙).</summary>
    /// <param name="AInstance">인스턴스 이름. 빈 문자열이면 기본 등록.</param>
    class function Sync(const AInstance: string): Boolean; overload; static;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.Win.Registry;
{$ENDREGION}

{$REGION 'TSCAutoStart'}

class function TSCAutoStart.RunKeyPath: string;
begin
  Result := 'Software\Microsoft\Windows\CurrentVersion\Run';
end;

class function TSCAutoStart.ValueName(const AInstance: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
  if AInstance <> '' then
  begin
    Result := Result + '$' + AInstance;
  end;
end;

class function TSCAutoStart.CommandLine(const AArgs: string): string;
begin
  { 주의: 따옴표로 감싼다 — 경로에 공백이 있으면(「Program Files」·바탕 화면의 한글 폴더)
    셸이 첫 공백에서 끊어 엉뚱한 것을 실행하려 든다. }
  Result := '"' + ParamStr(0) + '"';

  if AArgs <> '' then
  begin
    Result := Result + ' ' + AArgs;
  end;
end;

class function TSCAutoStart.Registered: string;
begin
  Result := Registered('');
end;

class function TSCAutoStart.Registered(const AInstance: string): string;
var
  LReg: TRegistry;
begin
  Result := '';

  LReg := TRegistry.Create(KEY_READ);
  try
    LReg.RootKey := HKEY_CURRENT_USER;
    if LReg.OpenKeyReadOnly(RunKeyPath) and LReg.ValueExists(ValueName(AInstance)) then
    begin
      Result := LReg.ReadString(ValueName(AInstance));
    end;
  except
    { 못 읽으면 「등록 안 됨」으로 본다 — 이것 때문에 프로그램이 멈출 이유는 없다. }
    Result := '';
  end;

  LReg.Free;
end;

class function TSCAutoStart.IsEnabled: Boolean;
begin
  Result := Registered <> '';
end;

class function TSCAutoStart.IsEnabled(const AInstance: string): Boolean;
begin
  Result := Registered(AInstance) <> '';
end;

class function TSCAutoStart.Forget(const AValueName: string): Boolean;
var
  LReg: TRegistry;
begin
  Result := False;

  if AValueName = '' then
  begin
    Exit;
  end;

  LReg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    LReg.RootKey := HKEY_CURRENT_USER;
    if LReg.OpenKey(RunKeyPath, False) and LReg.ValueExists(AValueName) then
    begin
      Result := LReg.DeleteValue(AValueName);
    end;
  except
    { 정책으로 잠긴 컴퓨터가 있다. 못 지워도 기동을 막지 않는다 — 남는 것은 죽은
      항목 하나뿐이다. }
    Result := False;
  end;

  LReg.Free;
end;

class function TSCAutoStart.SetEnabled(AValue: Boolean): Boolean;
begin
  Result := SetEnabled(AValue, '');
end;

class function TSCAutoStart.SetEnabled(AValue: Boolean; const AArgs: string): Boolean;
begin
  Result := SetEnabled(AValue, AArgs, '');
end;

class function TSCAutoStart.SetEnabled(AValue: Boolean; const AArgs, AInstance: string): Boolean;
begin
  Result := False;
  var LName := ValueName(AInstance);

  var LReg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    LReg.RootKey := HKEY_CURRENT_USER;

    if LReg.OpenKey(RunKeyPath, True) then
    begin
      if AValue then
      begin
        LReg.WriteString(LName, CommandLine(AArgs));
        Result := True;
      end
      else
      begin
        { 주의: 없는 값을 지우면 예외다 — 이미 꺼져 있는 것도 「껐다」로 본다. }
        Result := True;

        if LReg.ValueExists(LName) then
        begin
          Result := LReg.DeleteValue(LName);
        end;
      end;
    end;
  except
    { 정책으로 막힌 컴퓨터가 있다(그룹 정책이 Run 키를 잠근다). 사유는 부르는 쪽이
      False 를 보고 화면에 알린다 — 조용히 성공한 척하면 사용자는 켰다고 믿는다. }
    Result := False;
  end;

  LReg.Free;
end;

class procedure TSCAutoStart.SplitCommandLine(const ACommandLine: string; out AModule, AArgs: string);
begin
  var LIndex := 1;

  if (LIndex <= Length(ACommandLine)) and (ACommandLine[LIndex] = '"') then
  begin
    // 따옴표로 감싼 경로 — 닫는 따옴표까지가 실행 파일 부분이다.
    Inc(LIndex);

    while (LIndex <= Length(ACommandLine)) and (ACommandLine[LIndex] <> '"') do
    begin
      Inc(LIndex);
    end;

    Inc(LIndex);
  end
  else
  begin
    // 따옴표 없는 경로 — 첫 공백까지가 실행 파일 부분이다.
    while (LIndex <= Length(ACommandLine)) and (ACommandLine[LIndex] <> ' ') do
    begin
      Inc(LIndex);
    end;
  end;

  AModule := Copy(ACommandLine, 1, LIndex - 1);
  AArgs := Trim(Copy(ACommandLine, LIndex, MaxInt));
end;

class function TSCAutoStart.Sync: Boolean;
begin
  Result := Sync('');
end;

class function TSCAutoStart.Sync(const AInstance: string): Boolean;
begin
  Result := False;

  var LNow := Registered(AInstance);

  if LNow = '' then
  begin
    Exit;
  end;

  // 주의: 전체 문자열을 통째로 비교하지 않는다 — SetEnabled(AValue, AArgs) 로 인자를
  //   실어 등록한 값(예: --background --instance=seoul)은 무인자 CommandLine 과
  //   절대 같아지지 않아, 옛 비교(SameText(LNow, CommandLine))라면 「경로가
  //   바뀐 것」으로 오판해 매번 다시 쓰면서 인자를 지운다. 등록된 값에서 실행
  //   파일 부분만 떼어 비교하고, 인자는 그대로 살려 다시 쓴다.
  var LModule := '';
  var LArgs := '';
  SplitCommandLine(LNow, LModule, LArgs);

  if SameText(LModule, '"' + ParamStr(0) + '"') then
  begin
    Exit;
  end;

  Result := SetEnabled(True, LArgs, AInstance);
end;

{$ENDREGION}

end.
