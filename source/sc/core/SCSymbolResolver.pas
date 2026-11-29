/// <summary>
///   PDB 기반 심볼 해석기 (dbghelp.dll 얇은 래퍼).
///   기존 `.dbg` 포맷·`map2dbg`·자체 파서를 폐기하고 `dbghelp.SymFromAddrW` +
///   `SymGetLineFromAddrW64`로 표준 API를 사용한다. `SymInitializeW(invade=True)`로
///   EXE + 모든 로드된 DLL의 PDB를 자동 등록 (Build ID GUID 매칭).
///   PoC 결과: `docs/design/format/pdb-poc-report.md` — 자기 심볼 100% 해석.
///   파이프라인 스펙: `docs/design/format/pdb-pipeline.md`.
/// </summary>
unit SCSymbolResolver;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>주소 해석으로 얻은 함수명과 오프셋, 소스 파일과 줄 번호, 모듈명 및 조회 상태를 담는다.</summary>
  TSCSymbolInfo = record
    FunctionName: string;
    FileName: string;
    Line: Integer;
    Module: string;
    Offset: UInt64;
    FnOk: Boolean;
    LineOk: Boolean;
    /// <summary>
    ///   이름이 <b>export 테이블에서 추정</b>된 것인지(<c>SYMFLAG_EXPORT</c>). True 면
    ///   실제 심볼이 아니라 "가장 가까운 export" 이므로 <b>다른 함수의 이름일 수 있다.</b>
    /// </summary>
    /// <remarks>
    ///   주의: PDB 없는 시스템 DLL(ntdll·kernel32 등)이 대표적이다 — dbghelp 는 export 만 보고
    ///   가장 가까운 것을 돌려주므로 <c>RtlUserThreadStart</c> 를
    ///   <c>RtlInitializeExceptionChain +$6A</c> 처럼 <b>엉뚱한 이름</b>으로 답한다.
    ///   그럴듯하게 틀린 이름은 없는 것보다 나쁘므로 소비자는 이 값이 True 면
    ///   <c>모듈!0x주소</c> 로 떨어뜨리는 편이 정직하다.
    /// </remarks>
    FnFromExport: Boolean;
  end;

  /// <summary>DbgHelp로 현재 프로세스의 런타임 주소를 해석하고 위치 문자열로 서식화한다.</summary>
  TSCSymbolResolver = class
  strict private
    class var FAvailable: Boolean;
    class var FEnabled: Boolean;
    class var FInitialized: Boolean;
    class var FLock: TRTLCriticalSection;
    class var FSearchPath: string;   { dbghelp가 내부 보관하므로 프로세스 수명 동안 유지 }

    class constructor Create;
    class destructor Destroy;

    class function  EnsureLoaded: Boolean; static;
  public
    /// <summary>
    ///   dbghelp.dll 을 쓸지. 기본 True. <c>TSCCrashReport.UseDbgHelp</c> 가 이 값을
    ///   관리한다(그쪽 setter 에서 동기화) — 여기를 직접 바꾸는 것은 테스트 등 예외적
    ///   상황에서만 쓴다.
    /// </summary>
    /// <remarks>
    ///   주의: <see cref="Initialize"/> <b>이전</b>에 설정해야 효과가 있다 — <c>Resolve</c>/
    ///   <c>EnsureLoaded</c> 를 통한 자가 초기화(첫 주소 해석 시점)도 포함해서다.
    ///   False 로 두면 <c>Initialize</c> 가 dbghelp.dll 을 아예 로드하지 않고
    ///   <c>FAvailable=False</c> 로만 완료 처리한다.
    /// </remarks>
    class property Enabled: Boolean read FEnabled write FEnabled;

    /// <summary>
    ///   SymCleanup. finalization 및 테스트용.
    /// </summary>
    class procedure Finalize;

    /// <summary>
    ///   간단한 포맷: "Unit.Function +$offset (file.pas:line)".
    /// </summary>
    /// <param name="AAddr">서식화할 런타임 주소. 심볼을 못 찾으면 이 값이 그대로 출력된다</param>
    /// <returns>사람이 읽을 수 있는 위치 문자열</returns>
    class function  FormatAddress(AAddr: UInt64): string; overload;

    /// <summary>
    ///   이미 해석해 둔 <see cref="TSCSymbolInfo"/> 로 서식만 만듭니다. 호출자가
    ///   <see cref="Resolve"/> 결과를 채택할지 판단한 뒤 그 값을 그대로 넘길 때 씁니다.
    /// </summary>
    /// <param name="AAddr">해석에 쓴 원본 주소. 심볼이 없을 때의 출력에 쓰인다</param>
    /// <param name="AInfo">같은 주소로 얻은 해석 결과</param>
    /// <returns>사람이 읽을 수 있는 위치 문자열</returns>
    /// <remarks>
    ///   주의: 크래시 리포트 경로에서 <b>같은 주소를 두 번 해석하지 않기 위한</b> 오버로드다.
    ///   <c>Resolve</c> 한 번이 <c>SymFromAddrW</c>·<c>SymGetLineFromAddrW64</c>·
    ///   <c>SymGetModuleInfoW64</c> 세 번을 <b>전역 락 안에서</b> 돈다. 인자 없는
    ///   <see cref="FormatAddress"/> 는 내부에서 다시 <c>Resolve</c> 하므로, 채택 여부를
    ///   가리려고 이미 <c>Resolve</c> 한 호출자가 그것을 쓰면 프레임마다 왕복이 두 배가 된다.
    ///   <c>AInfo</c> 는 반드시 <c>AAddr</c> 로 얻은 것이어야 한다 — 다른 주소의 결과를
    ///   넘기면 조용히 엉뚱한 위치가 찍힌다.
    /// </remarks>
    class function  FormatAddress(AAddr: UInt64; const AInfo: TSCSymbolInfo): string; overload;

    /// <summary>
    ///   dbghelp 로드 + SymInitializeW(invade=True). <see cref="Enabled"/> 가 False 면
    ///   dbghelp.dll 을 로드하지 않고 <c>FAvailable=False</c> 로 즉시 완료 처리한다.
    ///   실패 허용 — 이 경우 모든 Resolve가 빈 TSCSymbolInfo 반환.
    /// </summary>
    class procedure Initialize;

    /// <summary>
    ///   심볼 해석 사용 가능 여부.
    /// </summary>
    class function  IsAvailable: Boolean; static; inline;

    /// <summary>
    ///   추가 PDB 경로를 명시적으로 로드 (DLL이 LoadLibrary 후 로드된 경우).
    /// </summary>
    class function  LoadModule(const AImagePath: string): UInt64;

    /// <summary>
    ///   주소 → 심볼 정보. dbghelp 미로드 시 FnOk=False.
    /// </summary>
    class function  Resolve(AAddr: UInt64): TSCSymbolInfo;
  end;

implementation

{$REGION 'dbghelp API (런타임 바인딩)'}
type
  PSymbolInfoW = ^TSymbolInfoW;
  TSymbolInfoW = record
    SizeOfStruct: ULONG;
    TypeIndex: ULONG;
    Reserved: array[0..1] of UInt64;
    Index: ULONG;
    Size: ULONG;
    ModBase: UInt64;
    Flags: ULONG;
    Value: UInt64;
    Address: UInt64;
    Register: ULONG;
    Scope: ULONG;
    Tag: ULONG;
    NameLen: ULONG;
    MaxNameLen: ULONG;
    Name: array[0..255] of WideChar;
  end;

  PImagehlpLineW64 = ^TImagehlpLineW64;
  TImagehlpLineW64 = record
    SizeOfStruct: DWORD;
    Key: Pointer;
    LineNumber: DWORD;
    FileName: PWideChar;
    Address: UInt64;
  end;

  PImagehlpModuleW64 = ^TImagehlpModuleW64;
  TImagehlpModuleW64 = record
    SizeOfStruct: DWORD;
    BaseOfImage: UInt64;
    ImageSize: DWORD;
    TimeDateStamp: DWORD;
    CheckSum: DWORD;
    NumSyms: DWORD;
    SymType: DWORD;
    ModuleName: array[0..31] of WideChar;
    ImageName: array[0..255] of WideChar;
    LoadedImageName: array[0..255] of WideChar;
    LoadedPdbName: array[0..255] of WideChar;
    CVSig: DWORD;
    CVData: array[0..MAX_PATH*3 - 1] of WideChar;
    PdbSig: DWORD;
    PdbSig70: TGUID;
    PdbAge: DWORD;
    PdbUnmatched: BOOL;
    DbgUnmatched: BOOL;
    LineNumbers: BOOL;
    GlobalSymbols: BOOL;
    TypeInfo: BOOL;
    SourceIndexed: BOOL;
    Publics: BOOL;
    MachineType: DWORD;
    Reserved: DWORD;
  end;

  TSymInitializeW = function(hProcess: THandle; UserSearchPath: PWideChar; InvadeProcess: BOOL): BOOL; stdcall;
  TSymCleanup = function(hProcess: THandle): BOOL; stdcall;
  TSymSetOptions = function(SymOptions: DWORD): DWORD; stdcall;
  TSymLoadModuleExW = function(hProcess: THandle; hFile: THandle; ImageName: PWideChar; ModuleName: PWideChar; BaseOfDll: UInt64; DllSize: DWORD; Data: Pointer; Flags: DWORD): UInt64; stdcall;
  TSymFromAddrW = function(hProcess: THandle; Address: UInt64; Displacement: PUInt64; Symbol: PSymbolInfoW): BOOL; stdcall;
  TSymGetLineFromAddrW64 = function(hProcess: THandle; dwAddr: UInt64; pdwDisplacement: PDWORD; Line: PImagehlpLineW64): BOOL; stdcall;
  TSymGetModuleInfoW64 = function(hProcess: THandle; qwAddr: UInt64; ModuleInfo: PImagehlpModuleW64): BOOL; stdcall;

const
  /// <summary>SYMBOL_INFO.Flags — 이 심볼은 export 테이블에서 얻은 것(실제 심볼 아님).</summary>
  SYMFLAG_EXPORT               = $00000200;

  SYMOPT_CASE_INSENSITIVE      = $00000001;
  SYMOPT_UNDNAME               = $00000002;
  SYMOPT_DEFERRED_LOADS        = $00000004;
  SYMOPT_LOAD_LINES            = $00000010;
  SYMOPT_OMAP_FIND_NEAREST     = $00000020;
  SYMOPT_FAIL_CRITICAL_ERRORS  = $00000200;

var
  _SymInitializeW: TSymInitializeW;
  _SymCleanup: TSymCleanup;
  _SymSetOptions: TSymSetOptions;
  _SymLoadModuleExW: TSymLoadModuleExW;
  _SymFromAddrW: TSymFromAddrW;
  _SymGetLineFromAddrW64: TSymGetLineFromAddrW64;
  _SymGetModuleInfoW64: TSymGetModuleInfoW64;
  _SymRefreshModuleList: function(hProcess: THandle): BOOL; stdcall;
  _DbgHelp: HMODULE;

function LoadDbgHelp: Boolean;
begin
  if _DbgHelp <> 0 then
    Exit(Assigned(_SymInitializeW));

  _DbgHelp := LoadLibrary('dbghelp.dll');
  if _DbgHelp = 0 then
    Exit(False);

  @_SymInitializeW        := GetProcAddress(_DbgHelp, 'SymInitializeW');
  @_SymCleanup            := GetProcAddress(_DbgHelp, 'SymCleanup');
  @_SymSetOptions         := GetProcAddress(_DbgHelp, 'SymSetOptions');
  @_SymLoadModuleExW      := GetProcAddress(_DbgHelp, 'SymLoadModuleExW');
  @_SymFromAddrW          := GetProcAddress(_DbgHelp, 'SymFromAddrW');
  @_SymGetLineFromAddrW64 := GetProcAddress(_DbgHelp, 'SymGetLineFromAddrW64');
  @_SymGetModuleInfoW64   := GetProcAddress(_DbgHelp, 'SymGetModuleInfoW64');
  @_SymRefreshModuleList  := GetProcAddress(_DbgHelp, 'SymRefreshModuleList');

  Result := Assigned(_SymInitializeW) and Assigned(_SymFromAddrW);
end;
{$ENDREGION}

{$REGION 'TSCSymbolResolver'}
class constructor TSCSymbolResolver.Create;
begin
  { 임계영역은 어떤 EnsureLoaded/Resolve 보다 먼저 존재해야 하므로 클래스 생성자에서 1회 생성.
    Initialize 가 직접 생성하면 FInitialized=True 를 본 동시 호출자가 미초기화 CS 에
    진입하는 경합이 발생할 수 있다. }
  InitializeCriticalSection(FLock);

  { class var 는 0/False 로 시작하므로 명시 — 기본은 dbghelp 사용. }
  FEnabled := True;
end;

class destructor TSCSymbolResolver.Destroy;
begin
  DeleteCriticalSection(FLock);
end;

class function TSCSymbolResolver.EnsureLoaded: Boolean;
begin
  if FInitialized then
    Exit(FAvailable);

  Initialize;
  Result := FAvailable;
end;

class procedure TSCSymbolResolver.Finalize;
begin
  if not FInitialized then
    Exit;

  if FAvailable and Assigned(_SymCleanup) then
    _SymCleanup(GetCurrentProcess);

  { CS 는 클래스 소멸자에서 해제 — 여기서 삭제하면 재초기화 시 미초기화 CS 진입 위험. }
  FInitialized := False;
  FAvailable := False;
end;

class function TSCSymbolResolver.FormatAddress(AAddr: UInt64): string;
begin
  Result := FormatAddress(AAddr, Resolve(AAddr));
end;

{ 델파이 64비트 패키지의 export 이름(Itanium 꼴 「_ZN6System4Math5RoundE…」)을 「System.Math.Round」로 푼다.
  꼴이 아니면 빈 문자열. 매개변수 부분(E 뒤)은 버린다 — 콜스택에서는 어디인지만 알면 된다. }
function DemangleDelphiExport(const AName: string): string;
begin
  Result := '';
  var P := 1;
  if AName.StartsWith('_') then
  begin
    Inc(P);
  end;

  if Copy(AName, P, 1) <> 'Z' then
  begin
    Exit;
  end;

  Inc(P);
  var LNested := Copy(AName, P, 1) = 'N';
  if LNested then
  begin
    Inc(P);
    // const·volatile 한정자
    while (P <= Length(AName)) and CharInSet(AName[P], ['K', 'V', 'r']) do
    begin
      Inc(P);
    end;
  end;

  while (P <= Length(AName)) and CharInSet(AName[P], ['0'..'9']) do
  begin
    var LLen := 0;
    while (P <= Length(AName)) and CharInSet(AName[P], ['0'..'9']) do
    begin
      LLen := LLen * 10 + Ord(AName[P]) - Ord('0');
      Inc(P);
    end;

    if (LLen <= 0) or (P + LLen - 1 > Length(AName)) then
    begin
      Exit('');
    end;

    if Result <> '' then
    begin
      Result := Result + '.';
    end;

    Result := Result + Copy(AName, P, LLen);
    Inc(P, LLen);
    if not LNested then
    begin
      Break;
    end;
  end;
end;

{ 그 주소가 델파이 패키지(.bpl) 안인가 — 그러면 그 모듈 파일 이름, 아니면 빈 문자열. }
function PackageModuleOf(AAddr: UInt64): string;
var
  LInfo: TMemoryBasicInformation;
  LPath: array[0..MAX_PATH] of Char;
begin
  Result := '';
  // 이미지의 할당 바탕이 곧 모듈 핸들이다(참조 수를 건드리지 않는다).
  if (VirtualQuery(Pointer(AAddr), LInfo, SizeOf(LInfo)) = 0) or (LInfo.AllocationBase = nil) then
  begin
    Exit;
  end;

  if GetModuleFileName(HMODULE(LInfo.AllocationBase), LPath, Length(LPath)) = 0 then
  begin
    Exit;
  end;

  Result := ExtractFileName(LPath);
  if not SameText(ExtractFileExt(Result), '.bpl') then
  begin
    Result := '';
  end;
end;

class function TSCSymbolResolver.FormatAddress(AAddr: UInt64; const AInfo: TSCSymbolInfo): string;
begin
  { 주의: 델파이 패키지(.bpl)는 interface 의 루틴을 <b>모두</b> 내보낸다 — export 이름이 곧 그 루틴이다.
    시스템 DLL 의 「가장 가까운 export」 와 달리 믿을 만하므로 '~' 를 달지 않고 「유닛.클래스.메서드」 로
    풀어 모듈 이름을 붙인다. 달아 두면 콜스택 필터가 시스템 프레임으로 보고 지워, .dbg 없는 BPL 에서 난
    예외의 스택이 RTL 한 줄만 남는다. (implementation 루틴은 내보내지 않으므로 앞 export 로 잡히는데,
    그 경우 오프셋이 커서 ResolveAddress 가 먼저 걸러 낸다.) }
  if AInfo.FnOk and AInfo.FnFromExport then
  begin
    var LPackage := PackageModuleOf(AAddr);
    var LName := DemangleDelphiExport(AInfo.FunctionName);
    if (LPackage <> '') and (LName <> '') then
    begin
      Result := Format('%s +$%x <%s>', [LName, AInfo.Offset, LPackage]);
      Exit;
    end;
  end;

  if AInfo.FnOk then
  begin
    if AInfo.Offset > 0 then
      Result := Format('%s +$%x', [AInfo.FunctionName, AInfo.Offset])
    else
      Result := AInfo.FunctionName;

    { 주의: export 에서 추정한 이름은 '~' 를 앞에 붙여 확실한 심볼과 구별한다. PDB 없는 시스템
      DLL 은 dbghelp 가 "가장 가까운 export" 를 돌려주므로 이름이 엉뚱할 수 있다(실측:
      RtlUserThreadStart 자리에 RtlInitializeExceptionChain +$6A). 이름을 버리면 맞는
      것까지 잃으므로 버리지 않고 신뢰도를 표시한다 — 스캔 프레임의 '?' 와 같은 원칙. }
    if AInfo.FnFromExport then
      Result := '~' + Result;

    if AInfo.LineOk then
      Result := Format('%s (%s:%d)', [Result, ExtractFileName(AInfo.FileName), AInfo.Line]);
  end
  else
  if AInfo.Module <> '' then
    Result := Format('%s +$%x', [AInfo.Module, AAddr])
  else
    Result := Format('0x%.16x', [AAddr]);
end;

class procedure TSCSymbolResolver.Initialize;
begin
  if FInitialized then
    Exit;

  { check-then-act 를 락으로 직렬화 — 두 스레드가 동시에 진입해 _SymInitializeW 를 중복 호출하는
    레이스를 막는다. 락 획득 후 재확인(그 사이 다른 스레드가 초기화를 끝냈을 수 있음). }
  EnterCriticalSection(FLock);
  try
    if FInitialized then
      Exit;

    FAvailable := False;

    { 주의: C1(리뷰) — TSCCrashReport.UseDbgHelp=False 게이트가 여기서 최종적으로 먹혀야 한다.
      EnsureLoaded/Resolve 를 통한 자가 초기화(첫 주소 해석 시점)까지 포함해 이 클래스로
      들어오는 모든 경로가 결국 Initialize 를 거치므로, "로드 자체를 막는다" 계약을
      지키는 유일한 자리가 여기다. }
    if not FEnabled then
    begin
      FInitialized := True;
      Exit;
    end;

    if not LoadDbgHelp then
    begin
      { dbghelp 로드 실패도 1회 시도로 간주 — 매 호출 재시도 방지를 위해 초기화 완료 표시. }
      FInitialized := True;
      Exit;
    end;

    { 옵션: 대소문자 무시, undecorated name, 지연 로드 + 라인 정보, 근접 매칭, 실패 허용 }
    _SymSetOptions(SYMOPT_CASE_INSENSITIVE or SYMOPT_UNDNAME or
                   SYMOPT_DEFERRED_LOADS or SYMOPT_LOAD_LINES or
                   SYMOPT_OMAP_FIND_NEAREST or SYMOPT_FAIL_CRITICAL_ERRORS);

    { 심볼 검색 경로: EXE 옆 + bin/pdb/. 사내 심볼 서버는 추후 CR-7에서 확장.
      dbghelp가 이 문자열의 PWideChar를 내부 보관하므로 **클래스 필드에 저장**하여
      프로세스 수명 동안 메모리 유지 (로컬 string 이면 함수 리턴 후 dangling). }
    FSearchPath := ExtractFilePath(ParamStr(0)) + ';' +
                   ExtractFilePath(ParamStr(0)) + 'pdb';

    { invade=True → 로드된 모든 모듈(EXE + DLL) PDB 자동 매핑 (GUID 매칭) }
    if _SymInitializeW(GetCurrentProcess, PWideChar(FSearchPath), True) then
      FAvailable := True;

    { 모든 설정이 끝난 뒤 마지막에 초기화 완료를 표시 — 동시 호출자가 미완료 상태를 보지 않게 한다. }
    FInitialized := True;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

class function TSCSymbolResolver.IsAvailable: Boolean;
begin
  Result := FAvailable;
end;

class function TSCSymbolResolver.LoadModule(const AImagePath: string): UInt64;
begin
  Result := 0;
  if not EnsureLoaded then
    Exit;

  if not Assigned(_SymLoadModuleExW) then
    Exit;

  EnterCriticalSection(FLock);
  try
    Result := _SymLoadModuleExW(GetCurrentProcess, 0,
      PWideChar(AImagePath), nil, 0, 0, nil, 0);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

class function TSCSymbolResolver.Resolve(AAddr: UInt64): TSCSymbolInfo;
var
  LSym: TSymbolInfoW;
  LLine: TImagehlpLineW64;
  LMod: TImagehlpModuleW64;
  LDisp: UInt64;
  LLineDisp: DWORD;
begin
  FillChar(Result, SizeOf(Result), 0);
  if not EnsureLoaded then
    Exit;

  EnterCriticalSection(FLock);
  try
    { 함수명 }
    FillChar(LSym, SizeOf(LSym), 0);
    LSym.SizeOfStruct := SizeOf(LSym) - SizeOf(LSym.Name);  { Windows 계약: Name 필드 제외 }
    LSym.MaxNameLen := Length(LSym.Name) - 1;  { 널 종결자 여유 }

    { 주의: 초기화 뒤에 올라온 모듈(지연 적재 sc_*.dll·플러그인 BPL·액션 DLL)은 dbghelp 가 모른다 — 못 찾으면 모듈 목록을
      한 번 새로 고치고 다시 묻는다. 그러지 않으면 그 프레임이 모듈 이름도 없는 0x… 로 찍혔다. }
    var LFound := _SymFromAddrW(GetCurrentProcess, AAddr, @LDisp, @LSym);
    if not LFound and Assigned(_SymRefreshModuleList) and _SymRefreshModuleList(GetCurrentProcess) then
    begin
      LFound := _SymFromAddrW(GetCurrentProcess, AAddr, @LDisp, @LSym);
    end;

    if LFound then
    begin
      Result.FunctionName := LSym.Name;
      Result.Offset := LDisp;
      Result.FnOk := True;
      { 주의: SYMFLAG_EXPORT = 이 이름은 실제 심볼이 아니라 export 테이블에서 고른 "가장 가까운
        것"이다. PDB 없는 시스템 DLL 이 전부 여기 해당하고, 그 이름은 대개 엉뚱하다. }
      Result.FnFromExport := (LSym.Flags and SYMFLAG_EXPORT) <> 0;
    end;

    { 라인 }
    if Assigned(_SymGetLineFromAddrW64) then
    begin
      FillChar(LLine, SizeOf(LLine), 0);
      LLine.SizeOfStruct := SizeOf(LLine);
      if _SymGetLineFromAddrW64(GetCurrentProcess, AAddr, @LLineDisp, @LLine) then
      begin
        if LLine.FileName <> nil then
          Result.FileName := LLine.FileName;

        Result.Line := LLine.LineNumber;
        Result.LineOk := Result.Line > 0;
      end;
    end;

    { 모듈 }
    if Assigned(_SymGetModuleInfoW64) then
    begin
      FillChar(LMod, SizeOf(LMod), 0);
      LMod.SizeOfStruct := SizeOf(LMod);
      if _SymGetModuleInfoW64(GetCurrentProcess, AAddr, @LMod) then
        Result.Module := LMod.ModuleName;
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;
{$ENDREGION}

initialization

finalization
  TSCSymbolResolver.Finalize;

end.
