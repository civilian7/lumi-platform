/// <summary>
///   TSCService 공용 타입·상수와 <b>순수 규칙 함수</b>. SCM 을 부르지 않으므로
///   서비스 밖(설치기·GUI·도구)에서도 그대로 쓸 수 있다.
/// </summary>
unit SCService.Types;

interface

{$REGION 'uses'}
uses
  System.Types,
  Winapi.WinSvc;
{$ENDREGION}

const
  /// <summary>성공.</summary>
  SC_SVC_OK            = 0;
  /// <summary>일반 실패.</summary>
  SC_SVC_FAIL          = 1;
  /// <summary>권한 없음(승격 거부 포함).</summary>
  SC_SVC_ACCESS_DENIED = 2;
  /// <summary>그런 서비스가 없음.</summary>
  SC_SVC_NOT_FOUND     = 3;
  /// <summary>이미 그 상태.</summary>
  SC_SVC_ALREADY       = 4;
  /// <summary>목표 상태까지 가지 못함.</summary>
  SC_SVC_TIMEOUT       = 5;

  /// <summary>인스턴스 이름 최대 길이.</summary>
  SC_SVC_INSTANCE_MAXLEN = 32;

type
  /// <summary>커맨드라인으로 갈린 실행 모습.</summary>
  /// <remarks>
  ///   주의: <c>smBackground</c> 는 <c>smNone</c> 다음에 둔다(맨 뒤가 아니다) — 이 열거형은
  ///   아직 어디에도 값으로 저장되지 않으므로, 순서를 옮길 수 있는 마지막 시점에
  ///   자리를 잡아 둔다. 나중에 저장되기 시작하면 뒤에만 추가해야 한다.
  /// </remarks>
  TSCServiceMode = (
    smNone,
    smBackground,
    smService,
    smConsole,
    smCommand
  );

  /// <summary>SCM 에 등록할 시작 유형.</summary>
  TSCServiceStartType = (
    sstAuto,
    sstAutoDelayed,
    sstManual,
    sstDisabled
  );

  /// <summary>설치에 필요한 값 묶음.</summary>
  TSCServiceInstallOptions = record
    Account: string;
    Description: string;
    DisplayName: string;
    ExtraArgs: string;
    Instance: string;
    Password: string;
    PreShutdownMs: Cardinal;
    RestartDelaysMs: TArray<Cardinal>;
    StartType: TSCServiceStartType;
  end;

/// <summary>인스턴스 이름이 규칙에 맞는지 검사합니다.</summary>
/// <param name="AName">검사할 이름. 빈 문자열은 「기본 인스턴스」라 True 입니다.</param>
/// <returns>영숫자·<c>_</c>·<c>-</c> 로만 이루어지고 1~32자면 True.</returns>
/// <remarks>
///   주의: <c>/</c> 와 <c>\</c> 는 서비스 이름에 금지이고, 공백·한글이 섞이면
///   <c>CreateService</c> 가 애매한 오류로 실패해 원인을 찾기 어렵다.
/// </remarks>
function SCIsValidInstanceName(const AName: string): Boolean;

/// <summary>베이스 이름과 인스턴스로 실제 서비스 이름을 만듭니다.</summary>
/// <param name="ABaseName">인스턴스 접미어를 뺀 이름(보통 exe 이름).</param>
/// <param name="AInstance">인스턴스 이름. 비면 기본 인스턴스입니다.</param>
/// <returns>인스턴스가 비면 <c>ABaseName</c>, 아니면 <c>ABaseName$AInstance</c>.</returns>
/// <remarks>주의: SQL Server 의 <c>MSSQL$…</c> 관례다. <c>$</c> 는 서비스 이름에 허용된다.</remarks>
function SCComposeServiceName(const ABaseName, AInstance: string): string;

/// <summary>인스턴스별 데이터 폴더를 만듭니다.</summary>
/// <param name="AVendor">벤더 폴더 이름(예: <c>FullBit</c>).</param>
/// <param name="AAppName">앱 폴더 이름(보통 서비스의 베이스 이름).</param>
/// <param name="AInstance">인스턴스 이름. 비면 <c>default</c> 로 갑니다.</param>
/// <param name="AMode">데이터 루트를 가릅니다 — <c>smBackground</c> 는 사용자별
///   (<c>%LOCALAPPDATA%</c>), 그 외는 <c>%ProgramData%</c> 입니다.</param>
/// <returns>인스턴스 데이터 폴더의 전체 경로. 폴더를 만들지는 않습니다.</returns>
/// <remarks>
///   주의: 기본 인스턴스도 <c>instances\default\</c> 를 쓴다 — 서비스 이름에는 접미어를
///   붙이지 않지만(사람이 보는 이름) 폴더는 일관되게 두어 코드에 예외 분기를 만들지 않는다.
///   <para>주의: <c>smBackground</c> 는 <c>%ProgramData%</c> 를 쓰지 않는다 — LocalSystem
///   이 아니라 로그인한 사용자가 도는 프로세스라, 사양서 15.5절대로 사용자별 루트를
///   쓴다. <c>TPath</c> 에 <c>%LOCALAPPDATA%</c> 전용 게터가 따로 없어 <c>GetCachePath</c>
///   를 쓴다 — <c>System.IOUtils.pas</c> 의 Windows 구현(<c>TPath.GetCachePath</c>)이
///   <c>SHGetFolderPath(CSIDL_LOCAL_APPDATA)</c> 를 그대로 돌려준다(소스에서
///   확인).</para>
/// </remarks>
function SCServiceDataDir(const AVendor, AAppName, AInstance: string;
  AMode: TSCServiceMode): string;

/// <summary>백그라운드 정지 신호 이벤트의 이름을 만듭니다.</summary>
/// <param name="AServiceName">인스턴스가 반영된 서비스 이름
///   (<see cref="SCComposeServiceName"/> 참조).</param>
/// <returns><c>Local\SC.&lt;서비스 이름&gt;.stop</c> 형태의 커널 객체 이름.</returns>
/// <remarks>
///   주의: <c>Local\</c> 다(<c>Global\</c> 이 아니다) — <c>Global\</c> 네임스페이스에
///   커널 객체를 만들려면 <c>SeCreateGlobalPrivilege</c> 가 필요해 표준 사용자에게
///   실패할 수 있다. 백그라운드는 로그인한 사용자 세션의 물건이라 세션 지역 이름이
///   맞다. 서비스가 쓰는 <c>Global\</c> 접두어와 통일하지 않는다 — 「관리자로
///   띄우면 되고 아니면 안 되는」 현상을 피하기 위해서다.
/// </remarks>
function SCBackgroundStopEventName(const AServiceName: string): string;

/// <summary><c>CreateService</c> 에 넘길 <c>lpBinaryPathName</c> 을 만듭니다.</summary>
/// <param name="AExePath">실행 파일의 전체 경로(보통 <c>ParamStr(0)</c>).</param>
/// <param name="AInstance">인스턴스 이름. 비면 <c>--instance</c> 를 붙이지 않습니다.</param>
/// <param name="AExtraArgs">뒤에 그대로 이어 붙일 추가 인자. 비어도 됩니다.</param>
/// <returns><c>"경로" --service [--instance=…] [추가 인자]</c> 형태의 문자열.</returns>
/// <remarks>
///   주의: 경로에 공백이 있으면 <b>따옴표가 필수</b>다 — 없으면 로더가 <c>C:\Program.exe</c>
///   를 찾는다. <c>Vcl.SvcMgr</c> 가 인자를 붙이지 못해 다중 인스턴스를 막고 있던 자리다.
/// </remarks>
function SCComposeBinaryPath(const AExePath, AInstance, AExtraArgs: string): string;

/// <summary>시작 유형을 SCM 의 <c>dwStartType</c> 값으로 바꿉니다.</summary>
/// <param name="AValue">바꿀 시작 유형.</param>
/// <returns><c>SERVICE_AUTO_START</c> · <c>SERVICE_DEMAND_START</c> ·
///   <c>SERVICE_DISABLED</c> 중 하나.</returns>
/// <remarks>주의: <c>sstAutoDelayed</c> 도 <c>SERVICE_AUTO_START</c> 다 — 「지연」은
///   <c>ChangeServiceConfig2</c> 로 따로 세운다.
///   <para>주의: <c>DWORD</c> 의 <b>자체 별칭을 선언하지 않는다</b>. RTL 과 같은 이름을 다시
///   선언하면 두 별칭이 같은 <c>UInt32</c> 라 대개 조용히 통과하다가, <c>uses</c> 순서가
///   바뀌는 날 가려짐(shadowing)으로 터진다 — 이 저장소가 두 번 당한 자리다.
///   이름 자체는 <c>System.Types</c> 에서 온다. 「<c>Winapi.Windows</c> 의존을 피하려고」
///   그러는 것은 아니다 — 바로 위의 <c>Winapi.WinSvc</c> 가 인터페이스부에서 그것을
///   쓰므로 이 유닛은 어차피 그것에 의존한다.</para></remarks>
function SCServiceStartTypeToNT(AValue: TSCServiceStartType): DWORD;

/// <summary>서비스 데이터 폴더 트리를 잠근다 — SYSTEM·Administrators 전체 권한, Users 읽기·실행, 상속 끊음.</summary>
/// <param name="ARoot">잠글 꼭대기(<c>%ProgramData%\회사\앱</c>). 아래 폴더는 상속으로 따른다.</param>
/// <param name="ADataDir">실제로 쓸 데이터 폴더(<c>ARoot</c> 아래). 꼭대기부터 이 폴더까지 연결 지점이 없는지 본다.</param>
/// <param name="AError">실패 사유(out).</param>
/// <returns>안전하게 쓸 수 있으면 <c>True</c>.</returns>
/// <remarks>
///   주의: <c>%ProgramData%</c> 아래는 일반 사용자도 폴더를 만들 수 있고, 만든 사람이 주인이 된다 — 설치 전에 폴더를
///   먼저 만들고 그 안을 연결 지점(junction)으로 바꿔 두면 LocalSystem 서비스가 그 사용자가 고른 곳에 로그·설정을 쓰고
///   거기서 읽었다. 그래서 경로에 연결 지점이 있으면 거부하고, 주인을 Administrators 로 바꾸고 권한을 새로 건다.
///   <para>주의: 주인 바꾸기는 관리자·SYSTEM 이어야 된다 — 안 되면 권한만 건다(그래도 다른 사용자의 쓰기는 막힌다).</para>
/// </remarks>
function SCSecureServiceDataTree(const ARoot, ADataDir: string; out AError: string): Boolean;

implementation

{$REGION 'uses'}
uses
  System.IOUtils,
  System.Character,
  System.SysUtils,
  Winapi.Windows,
  Winapi.AccCtrl,
  Winapi.AclAPI,
  SCLang;
{$ENDREGION}

function SCIsValidInstanceName(const AName: string): Boolean;
begin
  if AName = '' then
  begin
    Exit(True);
  end;

  if Length(AName) > SC_SVC_INSTANCE_MAXLEN then
  begin
    Exit(False);
  end;

  for var I := Low(AName) to High(AName) do
  begin
    var LCh := AName[I];

    if LCh.IsLetterOrDigit and (Ord(LCh) < 128) then
    begin
      Continue;
    end;

    if (LCh = '_') or (LCh = '-') then
    begin
      Continue;
    end;

    Exit(False);
  end;

  Result := True;
end;

function SCComposeServiceName(const ABaseName, AInstance: string): string;
begin
  if AInstance = '' then
  begin
    Exit(ABaseName);
  end;

  Result := ABaseName + '$' + AInstance;
end;

function SCServiceDataDir(const AVendor, AAppName, AInstance: string;
  AMode: TSCServiceMode): string;
begin
  var LInstance := AInstance;

  if LInstance = '' then
  begin
    LInstance := 'default';
  end;

  var LRoot: string;

  if AMode = smBackground then
  begin
    LRoot := TPath.GetCachePath;
  end
  else
  begin
    LRoot := TPath.GetPublicPath;
  end;

  Result := TPath.Combine(TPath.Combine(TPath.Combine(TPath.Combine(
    LRoot, AVendor), AAppName), 'instances'), LInstance);
end;

function SCBackgroundStopEventName(const AServiceName: string): string;
begin
  Result := 'Local\SC.' + AServiceName + '.stop';
end;

function SCComposeBinaryPath(const AExePath, AInstance, AExtraArgs: string): string;
begin
  Result := '"' + AExePath + '" --service';

  if AInstance <> '' then
  begin
    Result := Result + ' --instance=' + AInstance;
  end;

  if AExtraArgs <> '' then
  begin
    Result := Result + ' ' + AExtraArgs;
  end;
end;

function SCServiceStartTypeToNT(AValue: TSCServiceStartType): DWORD;
begin
  case AValue of
    sstManual:
      Result := SERVICE_DEMAND_START;
    sstDisabled:
      Result := SERVICE_DISABLED;
  else
    Result := SERVICE_AUTO_START;
  end;
end;

resourcestring
  SServiceDataNotUnderRoot = '데이터 폴더가 잠글 꼭대기 아래에 있지 않습니다: %s';
  SServiceDataJunction = '데이터 폴더 경로에 연결 지점이 있어 쓰지 않습니다: %s';
  SServiceDataSdFailed = '보안 서술자를 만들지 못했습니다(오류 %d)';
  SServiceDataAclFailed = '데이터 폴더 권한을 걸지 못했습니다: %s (오류 %d)';

function ConvertStringSecurityDescriptorToSecurityDescriptorW(StringSecurityDescriptor: PWideChar;
  StringSDRevision: DWORD; out SecurityDescriptor: PSECURITY_DESCRIPTOR; SecurityDescriptorSize: PULONG): BOOL;
  stdcall; external advapi32 name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

const
  { 주인 Administrators, 보호된 DACL — SYSTEM·Administrators 전체(FA), Users 읽기·실행(0x1200a9), 아래로 상속(OICI). }
  // RTL 에 선언이 없다(winnt.h).
  PROTECTED_DACL_SECURITY_INFORMATION = $80000000;
  SERVICE_DATA_SDDL = 'O:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;BU)';

function SCSecureServiceDataTree(const ARoot, ADataDir: string; out AError: string): Boolean;
begin
  AError := '';
  var LRoot := ExcludeTrailingPathDelimiter(ARoot);
  var LDir := ExcludeTrailingPathDelimiter(ADataDir);
  if not SameText(Copy(LDir, 1, Length(LRoot)), LRoot) then
  begin
    AError := SRes(@SServiceDataNotUnderRoot, [LDir]);
    Exit(False);
  end;

  // 꼭대기부터 데이터 폴더까지 — 연결 지점이 하나라도 있으면 남이 길을 돌려놓은 것이다.
  var LPath := LDir;
  while Length(LPath) >= Length(LRoot) do
  begin
    var LAttr := GetFileAttributes(PChar(LPath));
    if (LAttr <> INVALID_FILE_ATTRIBUTES) and ((LAttr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
    begin
      AError := SRes(@SServiceDataJunction, [LPath]);
      Exit(False);
    end;

    if SameText(LPath, LRoot) then
    begin
      Break;
    end;

    LPath := ExtractFileDir(LPath);
  end;

  var LSd: PSECURITY_DESCRIPTOR := nil;
  if not ConvertStringSecurityDescriptorToSecurityDescriptorW(SERVICE_DATA_SDDL, 1, LSd, nil) then
  begin
    AError := SRes(@SServiceDataSdFailed, [GetLastError]);
    Exit(False);
  end;

  try
    var LDacl: PACL := nil;
    var LPresent, LDefaulted: BOOL;
    var LOwner: PSID := nil;
    GetSecurityDescriptorDacl(LSd, LPresent, LDacl, LDefaulted);
    GetSecurityDescriptorOwner(LSd, LOwner, LDefaulted);

    var LInfo: SECURITY_INFORMATION := DACL_SECURITY_INFORMATION or PROTECTED_DACL_SECURITY_INFORMATION;
    var LErr := SetNamedSecurityInfoW(PChar(LRoot), SE_FILE_OBJECT, LInfo or OWNER_SECURITY_INFORMATION, LOwner,
      nil, LDacl, nil);
    if LErr = ERROR_INVALID_OWNER then
    begin
      // 관리자가 아니면 주인은 못 바꾼다 — 권한만 건다.
      LErr := SetNamedSecurityInfoW(PChar(LRoot), SE_FILE_OBJECT, LInfo, nil, nil, LDacl, nil);
    end;

    if LErr <> ERROR_SUCCESS then
    begin
      AError := SRes(@SServiceDataAclFailed, [LRoot, LErr]);
      Exit(False);
    end;
  finally
    LocalFree(HLOCAL(LSd));
  end;

  Result := True;
end;

end.
