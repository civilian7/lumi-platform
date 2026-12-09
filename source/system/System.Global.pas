unit System.Global;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  System.DictionaryExt,
  System.ShellContext;
{$ENDREGION}

const
  /// <summary>
  ///   옛 제품명 상수 — <b>라이브러리는 더 이상 쓰지 않는다</b>. 앱 이름은
  ///   <c>TGlobal.Path.AppName</c> 으로 묻는다.
  /// </summary>
  /// <remarks>
  ///   주의: <b>한 앱(DataChat)의 이름이다 — 라이브러리 코드에서 쓰지 않는다.</b>
  ///   크래시 동의 키·파이프 이름·덤프 머리말 같은 것이 이 값을 따르면 <b>어느 앱에서 돌리든
  ///   DataChat 이라고 적힌다</b>. 라이브러리는 <c>AppName</c> 또는 중립 이름을 쓴다.
  ///   이 상수를 직접 참조하는 옛 앱이 깨지지 않도록 값만 남기고 폐기 표시한다.
  /// </remarks>
  CAppName = 'DataChat' deprecated 'TGlobal.Path.AppName 을 쓰세요';

  /// <summary>
  ///   실행파일 이름조차 얻지 못했을 때의 마지막 앱 이름(중립).
  /// </summary>
  SC_FALLBACK_APP_NAME = 'SCApp';

type
  /// <summary>실행파일 정보와 명령줄 인수, 앱 경로와 실행 상태를 한곳에서 제공한다.</summary>
  TGlobal = class sealed
  strict private
    type
      TPathExt = class
      private
        FAppName: string;
        FItems: IMap<string, string>;
        FPortable: Boolean;
        FRoot: string;
        FSystemInstalled: Boolean;
        FVendor: string;

        function  GetAppName: string;
        function  GetCount: Integer;
        /// <summary><c>%APPDATA%</c>·<c>%LOCALAPPDATA%</c> 아래의 &lt;회사&gt;\&lt;앱&gt;.</summary>
        function  ShellBase(const AVar: string): string;
        /// <summary><b>따라다녀야 하는</b> 것의 뿌리 — 설정·사용자 콘텐츠(<c>%APPDATA%</c>).</summary>
        /// <remarks>주의: 로밍 프로필에서 <b>다른 컴퓨터로 함께 간다</b>. 그래서 <b>큰 것·기계마다
        ///   다른 것</b>은 여기 두지 않는다(<see cref="LocalBase"/>).</remarks>
        function  RoamingBase: string;
        /// <summary><b>그 기계에 머물러야 하는</b> 것의 뿌리 — 캐시·로그(<c>%LOCALAPPDATA%</c>).</summary>
        /// <remarks>주의: 로그는 쉽게 수백 KB 가 된다 — 로밍에 두면 <b>로그인할 때마다 네트워크로
        ///   나른다</b>.</remarks>
        function  LocalBase: string;
        function  GetPath(const AName: string): string;
        procedure SetAppName(const AValue: string);
        procedure SetPath(const AName, Value: string);
        procedure SetVendor(const AValue: string);
      public
        constructor Create;
        destructor Destroy; override;

        /// <summary>경로를 이름으로 등록하고, 대소문자를 무시해 같은 이름이 있으면 값을 바꾼다.</summary>
        procedure Add(const AName, AValue: string);
        /// <summary>등록한 경로 항목을 모두 비운다. 디스크의 폴더는 그대로 둔다.</summary>
        procedure Clear;
        /// <summary>주어진 경로에 폴더가 있는지 확인한다.</summary>
        function  Exists(const APathName: string): Boolean; overload;
        /// <summary>폴더 경로와 파일 이름을 합쳐 그 자리에 파일이 있는지 확인한다.</summary>
        function  Exists(const APathName, AFileName: string): Boolean; overload;
        /// <summary>등록된 경로를 돌며 아직 없는 폴더를 만든다.</summary>
        procedure ForceDirectories;
        /// <summary>포터블인지 설치형인지 판정하고 설정·로그·배포 리소스 등의 표준 경로를 등록한다.</summary>
        procedure InitStandardPaths;

        /// <summary>
        ///   포터블/설치형을 <b>바꾼다</b> — 표시 파일을 적고 쓰기 자료를 옮긴다.
        /// </summary>
        /// <remarks>
        ///   주의: <b>기본은 포터블</b>이다. 표시 파일이 없으면 <c>&lt;exe&gt;\userdata</c> 를 쓴다 —
        ///   압축을 풀어 그 자리에서 도는 것이 표시 없는 상태의 뜻이다. 설치본은 시스템 폴더에
        ///   깔리거나 설치 관리자가 <c>installed.marker</c> 를 함께 깐다.
        /// </remarks>
        /// <param name="AValue">True 면 포터블(프로그램 옆), False 면 설치형.</param>
        /// <param name="AError">실패했으면 사람에게 보일 까닭. 성공이면 빈 문자열.</param>
        /// <returns>바뀌었으면 True. 이미 그 갈래였어도 True.</returns>
        /// <remarks>
        ///   주의: <b>옮기는 것이지 지우는 것이 아니다</b> — 옛 자리의 파일은 그대로 둔다.
        ///   옮기다 실패해도 돌아갈 자리가 남아야 하고, 되돌리기도 그래야 값싸다.
        ///   주의: <b>덮어쓰지 않는다</b>: 새 자리에 같은 이름이 이미 있으면 그쪽을 남긴다.
        ///   오가며 쓰던 사람의 <b>더 최근 설정</b>을 옛 것으로 덮는 것이 가장 나쁜 결말이다.
        ///   주의: <b>표준 경로는 곧바로 다시 계산된다</b>. 그러나 이미 받아 둔 경로 문자열이나
        ///   열어 둔 파일 핸들은 낡으므로, 앱은 이 호출을 <b>다시 켤 때 반영</b>으로 안내하는
        ///   편이 안전하다 — 도는 중에 갈아 끼우면 저장 한 번에 두 자리가 뒤섞인다.
        ///   주의: <c>Program Files</c> 아래에서는 포터블로 <b>바꿀 수 없다</b>(아래 판정 참조).
        /// </remarks>
        function  SetPortable(AValue: Boolean; out AError: string): Boolean;

        /// <summary>
        ///   옛 자리에만 있는 쓰기 자료를 지금 자리로 <b>한 번</b> 베낀다.
        /// </summary>
        /// <param name="ALegacyRoot">옛 판이 쓰던 뿌리 폴더. 없으면 아무 일도 하지 않는다.</param>
        /// <remarks>
        ///   주의: <b>이것이 없으면 「설정이 초기화됐다」가 된다.</b> 경로 규칙을 바꾸는 판올림에서
        ///   사용자가 겪는 것은 「새 규칙」이 아니라 <b>쓰던 것이 사라진 화면</b>이다.
        ///   주의: <b>「폴더가 비었는가」로 판정하지 않는다</b> — 프레임워크가 앱보다 먼저
        ///   <c>logs</c>·<c>config</c> 를 만들어 두므로 그 자리는 늘 비어 있지 않다. 대신
        ///   <c>userdata\.migrated</c> 라는 <b>했다는 표시</b>를 남기고 그것만 본다.
        ///   주의: <b>실패해도 예외를 내지 않는다</b>: 이관은 편의이지 기동 조건이 아니다.
        /// </remarks>
        procedure MigrateFrom(const ALegacyRoot: string);

        /// <summary>
        ///   쓰기 자료를 가르는 <b>앱 이름</b>. 기본은 실행파일 이름.
        /// </summary>
        /// <remarks>
        ///   주의: <b>이 이름은 <u>설치형 경로</u>에만 쓰인다</b>(<c>%APPDATA%\&lt;Vendor&gt;\&lt;App&gt;</c>,
        ///   로그·캐시는 <c>%LOCALAPPDATA%</c> 아래의 같은 이름).
        ///   포터블은 <c>&lt;exe&gt;\userdata</c> 까지이고 이름으로 가르지 않는다 — 포터블 배포는
        ///   <b>제품 하나가 폴더 하나</b>를 쓰는 구조라, 그 안에서 다시 제품으로 가르는 것은
        ///   <b>아무것도 가르지 못하는 한 겹</b>이다.
        ///
        ///   주의: <b>반드시 지정한다.</b> 비우면 <b>실행파일 이름</b>으로 떨어지므로, 파일 이름을
        ///   바꾸는 순간 설치형 자료가 <b>딴 폴더로 가 사라진 것처럼</b> 보인다. 앱이
        ///   <c>.fpr</c> 첫 줄에서 <c>Vendor</c> 와 나란히 준다.
        ///
        ///   주의: 대입하면 표준 경로를 <b>다시 계산</b>한다. 이미 받아 둔 경로 문자열이 있으면
        ///   낡으므로, 쓰려면 <b>기동 초기에</b> 한 번만 대입한다.
        /// </remarks>
        property AppName: string read GetAppName write SetAppName;
        /// <summary>이름으로 등록된 경로 항목 수.</summary>
        property Count: Integer read GetCount;
        /// <summary>지금 이 실행본이 포터블인가 — 바꾸려면 <see cref="SetPortable"/>.</summary>
        property Portable: Boolean read FPortable;
        /// <summary>
        ///   시스템이 관리하는 폴더 아래에 깔려 있는가(<c>Program Files</c>·<c>ProgramData</c>).
        /// </summary>
        /// <remarks>
        ///   주의: <b>여기서는 포터블이 될 수 없다.</b> 관리자로 띄우면 그 폴더에도 <b>써지므로</b>
        ///   「쓸 수 있으면 포터블」로 판정하면 <b>한 대를 여럿이 쓸 때 설정이 새어 나간다</b>.
        ///   표시 파일이 있어도 이쪽이 이긴다 — 설치 관리자가 실수로 표시 파일을 함께 깔아도
        ///   조용히 망가지지 않게.
        /// </remarks>
        property SystemInstalled: Boolean read FSystemInstalled;

        /// <summary>
        ///   회사 이름. 설치형의 쓰기 자료가 <c>%APPDATA%\&lt;Vendor&gt;\&lt;App&gt;</c> 로 묶인다
        ///   (로그·캐시는 <c>%LOCALAPPDATA%</c> 아래의 같은 자리).
        ///   비우면(기본) 그 한 겹이 <b>없다</b>.
        /// </summary>
        /// <remarks>
        ///   주의: <b>라이브러리가 정하지 않는다</b> — 이 유닛은 여러 회사가 쓸 수 있고, 여기에
        ///   이름을 박으면 <b>그것을 쓰는 모든 앱이 그 회사 제품이 된다</b>. 앱이 <c>.fpr</c> 에서
        ///   <c>AppName</c> 과 나란히 지정한다.
        ///   주의: <b>설치형에만 둔다.</b> <c>%APPDATA%</c> 는 <b>온 세상이 함께 쓰는 자리</b>라
        ///   남의 제품과 이름이 부딪칠 수 있어 회사로 한 겹 가른다. 포터블은
        ///   <c>&lt;exe&gt;\userdata</c> — 우리 폴더 안이라 부딪칠 상대가 없다.
        ///   주의: 대입하면 표준 경로를 <b>다시 계산</b>한다. 기동 초기에 한 번만 대입한다.
        /// </remarks>
        property Vendor: string read FVendor write SetVendor;
        /// <summary>대소문자를 무시해 이름으로 경로를 읽거나 등록한다. 등록되지 않은 이름은 빈 문자열.</summary>
        property Paths[const AName: string]: string read GetPath write SetPath; default;
        /// <summary>실행파일이 있는 폴더 경로. 끝에 경로 구분자가 붙는다.</summary>
        property Root: string read FRoot;
      end;

    class var
      FAutoMode: Boolean;
      FContext: IShellContext;
      FPath: TPathExt;
      FRunScriptFile: string;
      FSafeMode: Boolean;
      FShuttingDown: Boolean;

    class constructor Create;
    class destructor Destroy;
  private
    class function GetApplicationName: string; static;
    class function GetApplicationPath: string; static;
    class function GetContext: IShellContext; static;
    class procedure SetContext(const AValue: IShellContext); static;
    class function GetIniFileName: string; static;
    class function GetParam(AName: string): string; static;
    class function GetParamCount: Integer; static;
    class function GetPath: TPathExt; static;
    class function GetVersion: string; static;
  public
    /// <summary>등록된 이름으로 찾은 폴더 경로에 파일 이름을 붙인다.</summary>
    /// <remarks>주의: 등록되지 않은 이름을 주면 파일 이름만 남으므로, 상대 파일 이름은 현재 폴더를 기준으로 열리게 된다.</remarks>
    class function GetFullPath(const APath, AFileName: string): string; overload; static;
    /// <summary>등록된 이름으로 찾은 폴더 경로에 하위 폴더와 파일 이름을 차례로 붙인다.</summary>
    /// <remarks>주의: 등록되지 않은 이름을 주면 하위 폴더부터 경로를 만들므로, 상대 하위 폴더는 현재 폴더를 기준으로 열린다.</remarks>
    class function GetFullPath(const APath, ASubDir, AFileName: string): string; overload; static;

    /// <summary>확장자를 뺀 실행파일 이름.</summary>
    class property ApplicationName: string read GetApplicationName;
    /// <summary>실행파일이 있는 폴더 경로. 끝에 경로 구분자가 붙는다.</summary>
    class property ApplicationPath: string read GetApplicationPath;
    /// <summary>
    ///   앱 전체가 함께 보는 현재 값(예: 지금 환자) — 두기·구독·가드. 레코드로 다루려면 <c>TContextStore</c>.
    /// </summary>
    /// <remarks>
    ///   앱 셸이 서면 셸의 컨텍스트를 여기 걸어 둔다 — 셸·웹 화면·자동화·폼이 모두 같은 값을 본다.
    ///   셸이 없는 앱은 처음 쓸 때 하나 만든다.
    /// </remarks>
    class property Context: IShellContext read GetContext write SetContext;
    /// <summary><c>config</c> 경로 아래 <c>&lt;앱 이름&gt;.ini</c>.</summary>
    class property IniFileName: string read GetIniFileName;
    /// <summary>
    ///   명령줄 스위치 값(<c>-name value</c>, <c>/name:value</c>, 대소문자 무시). 없으면 빈 문자열.
    /// </summary>
    class property Param[AName: string]: string read GetParam;
    /// <summary>실행파일 이름을 뺀 명령줄 인수 수.</summary>
    class property ParamCount: Integer read GetParamCount;
    /// <summary>앱 전체에서 함께 쓰는 경로 목록과 포터블·설치형 상태.</summary>
    class property Path: TPathExt read GetPath;
    /// <summary>exe 버전 리소스(<c>주.부.릴리스.빌드</c>). 리소스가 없으면 <c>0.0.0.0</c>.</summary>
    /// <remarks>
    ///   주의: 사용자 정보(ID·비밀번호)나 전역 키-값을 여기 두지 않는다 — 비밀번호를 프로세스
    ///   수명 동안 평문으로 들고 있게 되고, 전역 키-값은 범위·변경 통지·로그아웃 초기화가 없어
    ///   앞 사용자의 값이 남는다. 세션 정보는 인증 계층(<c>SCAuthz.Session</c>)이, 화면 간 공유
    ///   상태는 <see cref="Context"/> 가 맡는다.
    /// </remarks>
    class property Version: string read GetVersion;

    /// <summary>
    ///   자동화 모드 — MCP/스크립트 실행 중 True. 확인 다이얼로그를 자동 응답.
    /// </summary>
    class property AutoMode: Boolean read FAutoMode write FAutoMode;
    /// <summary>
    ///   --run-script=&lt;file&gt; 경로. 빈 문자열이 아니면 앱은
    ///   헤드리스 모드로 스크립트 실행 후 Terminate. 실행 실패 시 ExitCode=1.
    /// </summary>
    class property RunScriptFile: string read FRunScriptFile write FRunScriptFile;
    /// <summary>
    ///   --safe CLI 플래그. 플러그인·AI·Monaco 풀 등 선택 기능 비활성.
    ///   복구용. 파이썬·스크립트·자동 연결도 생략.
    /// </summary>
    class property SafeMode: Boolean read FSafeMode write FSafeMode;
    /// <summary>
    ///   앱 종료 진행 중 플래그 — TThread.Queue/PostMessage 콜백에서 체크
    /// </summary>
    class property ShuttingDown: Boolean read FShuttingDown write FShuttingDown;
  end;

resourcestring
  SGlobalPortableBlockedBySystemInstall = '시스템 폴더에 설치된 프로그램은 포터블로 바꿀 수 없습니다.';
  SGlobalPortableMarkerNote = '이 파일이 있으면 프로그램 옆 userdata 폴더에 설정을 둡니다(포터블).';
  SGlobalInstalledMarkerNote = '이 파일이 있으면 %APPDATA% 에 설정을 둡니다(설치형).';

implementation

{$REGION 'uses'}
uses
  System.CrashHooks,
  System.Lang,
  System.Utils;
{$ENDREGION}

{$REGION 'TGlobal.TPathExt'}

{ 이 경로가 <paramref name="ARoot"/> 아래인가.
  주의: 대소문자를 무시하되 <b>경로 구분자까지</b> 견준다 — 그러지 않으면
  <c>C:\Program Files Custom</c> 이 <c>C:\Program Files</c> 아래로 잘못 걸린다. }
function IsUnderDir(const APath, ARoot: string): Boolean;
begin
  if (APath = '') or (ARoot = '') then
  begin
    Exit(False);
  end;

  var LRoot := IncludeTrailingPathDelimiter(ARoot);

  Result := SameText(Copy(APath, 1, Length(LRoot)), LRoot);
end;

{ 시스템이 관리하는 폴더 아래인가. 주의: <c>for X in ['a','b']</c> 는 <b>집합</b> 문법이라
  문자열에 쓸 수 없다 — 배열 상수로 둔다. }
function IsSystemLocation(const ADir: string): Boolean;
const
  SYSTEM_ROOT_VARS: array[0..3] of string = (
    'ProgramFiles', 'ProgramFiles(x86)', 'ProgramW6432', 'ProgramData'
  );
begin
  for var LVar in SYSTEM_ROOT_VARS do
  begin
    if IsUnderDir(ADir, GetEnvironmentVariable(LVar)) then
    begin
      Exit(True);
    end;
  end;

  Result := False;
end;

{ <paramref name="ASrc"/> 아래를 <paramref name="ADst"/> 로 베낀다.
  주의: <b>이미 있는 것은 건드리지 않는다</b>(SetPortable 의 설명 참조). }
procedure CopyTreeKeepingTarget(const ASrc, ADst: string);
begin
  if not TDirectory.Exists(ASrc) or SameText(ASrc, ADst) then
  begin
    Exit;
  end;

  if not TDirectory.Exists(ADst) then
  begin
    TDirectory.CreateDirectory(ADst);
  end;

  for var LFile in TDirectory.GetFiles(ASrc) do
  begin
    var LTarget := TPath.Combine(ADst, TPath.GetFileName(LFile));

    if not TFile.Exists(LTarget) then
    begin
      TFile.Copy(LFile, LTarget);
    end;
  end;

  for var LDir in TDirectory.GetDirectories(ASrc) do
  begin
    CopyTreeKeepingTarget(LDir, TPath.Combine(ADst, TPath.GetFileName(LDir)));
  end;
end;

constructor TGlobal.TPathExt.Create;
begin
  FItems := TStringMap<string>.Create;
  FRoot := ExtractFilePath(ParamStr(0));
end;

destructor TGlobal.TPathExt.Destroy;
begin
  inherited;
end;

procedure TGlobal.TPathExt.Add(const AName, AValue: string);
begin
  FItems.Add(AName.ToLower, AValue);
end;

procedure TGlobal.TPathExt.Clear;
begin
  FItems.Clear;
end;

function TGlobal.TPathExt.Exists(const APathName: string): Boolean;
begin
  Result := TDirectory.Exists(APathName);
end;

function TGlobal.TPathExt.Exists(const APathName, AFileName: string): Boolean;
begin
  Result := TFile.Exists(TPath.Combine(APathName, AFileName));
end;

procedure TGlobal.TPathExt.ForceDirectories;
begin
  FItems.ForEach(
    procedure(LPair: TPair<string, string>)
    begin
      var LDir := LPair.Value;
      if not TDirectory.Exists(LDir) then
        TDirectory.CreateDirectory(LDir);
    end
  );
end;

function TGlobal.TPathExt.GetAppName: string;
begin
  Result := FAppName;
  if Result <> '' then
  begin
    Exit;
  end;

  Result := TPath.GetFileNameWithoutExtension(ParamStr(0));
  if Result = '' then
  begin
    Result := SC_FALLBACK_APP_NAME;
  end;
end;

{ <paramref name="AVar"/> 가 가리키는 곳 아래의 <c>&lt;회사&gt;\&lt;앱&gt;</c>. 회사를 지정하지
  않았으면 그 한 겹이 없다 — 라이브러리가 이름을 지어내지 않는다. }
function TGlobal.TPathExt.ShellBase(const AVar: string): string;
begin
  var LRoot := GetEnvironmentVariable(AVar);

  if FVendor = '' then
  begin
    Exit(TPath.Combine(LRoot, GetAppName));
  end;

  Result := TPath.Combine(TPath.Combine(LRoot, FVendor), GetAppName);
end;

function TGlobal.TPathExt.RoamingBase: string;
begin
  Result := ShellBase('APPDATA');

  if TDirectory.Exists(Result) then
  begin
    Exit;
  end;

  { 주의: <b>이미 쓰고 있는 옛 자리는 건드리지 않는다.</b> 이 유닛은 오래 <c>%LOCALAPPDATA%</c>
    하나만 썼다 — 거기에 자료가 있는데 새 자리가 아직 없으면 <b>그것을 계속 쓴다</b>.
    이 되돌림이 없으면 <b>라이브러리를 올리는 것만으로</b> 설정·기록이 통째로 고아가 된다.
    주의: 차례가 중요하다: 회사 한 겹이 있는 쪽을 먼저 본다(그것이 더 최근의 배치다). }
  var LOldVendor := ShellBase('LOCALAPPDATA');

  if TDirectory.Exists(LOldVendor) then
  begin
    Exit(LOldVendor);
  end;

  var LOldPlain := TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), GetAppName);

  if TDirectory.Exists(LOldPlain) then
  begin
    Exit(LOldPlain);
  end;
end;

function TGlobal.TPathExt.LocalBase: string;
begin
  Result := ShellBase('LOCALAPPDATA');
end;

function TGlobal.TPathExt.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TGlobal.TPathExt.GetPath(const AName: string): string;
begin
  { Add 가 키를 소문자로 저장하므로 조회도 소문자로 정규화 (대소문자 불일치 방어) }
  FItems.Get(AName.ToLower, Result);
end;

procedure TGlobal.TPathExt.InitStandardPaths;
begin
  { 쓰기 가능 루트(모든 런타임 상태의 부모):
    - 포터블: <exe>\userdata\<앱 이름>
    - 설치형: %APPDATA%\<벤더>\<앱 이름> (로그·캐시·임시만 %LOCALAPPDATA% — 아래 참조)

    주의: <b>기본은 포터블이다.</b> 표시 파일이 없는 상태는 「압축을 풀어 그 자리에서 돌린다」이고,
    그때 설정을 <c>%LOCALAPPDATA%</c> 로 보내면 <b>폴더째 들고 다녀도 설정은 따라오지 않는다</b> —
    들고 다니려고 그렇게 쓰는 것인데 그 하나가 안 된다. 설치본은 <b>둘 중 하나</b>로 갈린다:
    시스템 폴더에 깔리거나(아래), 설치 관리자가 <c>installed.marker</c> 를 함께 깐다.

    주의: 판정 차례(위에서부터 이긴다):
      ① <c>Program Files</c>·<c>ProgramData</c> 아래 → <b>설치형</b>
      ② <c>portable.marker</c> → <b>포터블</b>
      ③ <c>installed.marker</c> → <b>설치형</b>
      ④ 아무 표시도 없으면 → <b>포터블</b> }

  { 주의: <b>시스템 폴더가 표시 파일을 이긴다.</b> <c>Program Files</c> 에 깔린 것은 무슨 표시가
    있어도 설치형이다 — 관리자로 띄우면 그 폴더에도 <b>써지므로</b>, 「쓸 수 있으면 포터블」로
    두면 한 대를 여럿이 쓸 때 <b>설정이 옆 사람에게 새어 나간다</b>. 설치 관리자가 실수로
    표시 파일을 함께 깔아도 조용히 망가지지 않는다. }
  FSystemInstalled := IsSystemLocation(FRoot);

  FPortable := not FSystemInstalled and
    (TFile.Exists(TPath.Combine(FRoot, 'portable.marker')) or
     not TFile.Exists(TPath.Combine(FRoot, 'installed.marker')));

  { 주의: <b>이미 <c>%LOCALAPPDATA%</c> 에서 쓰고 있으면 그대로 둔다.</b> 기본이 설치형이던
    시절에 쌓인 자료가 있는데 새 규칙만 따르면, <b>라이브러리를 올리는 것만으로</b> 그것이
    통째로 고아가 된다 — 사용자가 보는 것은 「기본이 바뀌었다」가 아니라 <b>사라진 화면</b>이다.
    주의: 표시 파일이 <b>있으면</b> 이 되돌림을 하지 않는다 — 그건 사용자가 명시로 고른 것이다. }
  if FPortable and not TFile.Exists(TPath.Combine(FRoot, 'portable.marker')) and
     TDirectory.Exists(RoamingBase) and
     not TDirectory.Exists(TPath.Combine(FRoot, 'userdata')) then
  begin
    FPortable := False;
  end;

  { 주의: <b>포터블은 <c>&lt;exe&gt;\userdata</c> 까지다 — 제품 이름 한 겹을 두지 않는다.</b>
    포터블 배포는 <b>제품 하나가 폴더 하나</b>를 쓰는 구조이므로,
    그 안에서 다시 제품으로 가르는 것은 <b>아무것도 가르지 못하는 한 겹</b>이다.
    주의: <b>설치형은 다르다</b> — <c>%APPDATA%</c>·<c>%LOCALAPPDATA%</c> 는 온 세상이 함께 쓰는 자리라
    <c>&lt;Vendor&gt;\&lt;App&gt;</c> 로 가른다(<see cref="Vendor"/> 참조).
    주의: <c>AppName</c> 은 그래서 <b>설치형 경로에만</b> 쓰인다(그리고 로그 파일 이름 같은
    라벨에). 포터블 경로는 이름을 바꿔도 움직이지 않는다. }
  var LBase: string;
  if FPortable then
  begin
    LBase := TPath.Combine(FRoot, 'userdata');

    { 주의: <b>이미 제품 이름 한 겹 아래에서 쓰고 있으면 그대로 둔다.</b> 옛 배포본 일부는
      <c>userdata\&lt;App&gt;</c> 를 쓴다 — 그 자리에 자료가 있는데 새 규칙만
      따르면 <b>라이브러리를 올리는 것만으로</b> 통째로 고아가 된다. }
    var LNamed := TPath.Combine(LBase, GetAppName);

    if TDirectory.Exists(LNamed) and
       not TDirectory.Exists(TPath.Combine(LBase, 'config')) then
    begin
      LBase := LNamed;
    end;
  end
  else
  begin
    LBase := RoamingBase;
  end;

  { 주의: <b>따라다닐 것과 머물 것을 가른다</b>.
    <c>%APPDATA%</c>(로밍)는 도메인 환경에서 <b>다른 컴퓨터로 함께 간다</b> — 설정·내 서식은
    그래야 맞다. <c>%LOCALAPPDATA%</c>는 그 기계에 머문다 — 로그·캐시·임시가 그쪽이다.
    주의: <b>로그를 로밍에 두면 로그인할 때마다 네트워크로 나른다</b>: 이 앱만 해도 살아 있는
    세션 파일 하나가 256KB 다.
    주의: <b>포터블은 가르지 않는다.</b> 폴더째 들고 다니는 것이 요점인데 둘로 나누면 절반만
    따라온다 — 그 순간 포터블이 아니다. }
  var LLocal := LBase;

  if not FPortable then
  begin
    LLocal := LocalBase;
  end;

  { 따라다니는 것 }
  Add('userdata', LBase);                             { 런타임 쓰기 루트 자체 }
  Add('config',   TPath.Combine(LBase, 'config'));
  Add('tutorial', TPath.Combine(LBase, 'tutorial'));

  { 머무는 것 — 크고, 버려도 되고, 기계마다 다르다. }
  Add('cache',    TPath.Combine(LLocal, 'cache'));
  Add('logs',     TPath.Combine(LLocal, 'logs'));
  Add('temp',     TPath.Combine(LLocal, 'temp'));
  // 주의: 복구 사본은 캐시와 따로 둔다 — cache 안에 두면 「캐시 비우기」가 사용자의 복구 수단을 함께 지운다.
  //   크기를 알 수 없어 로밍에도 두지 않는다(workspace 와 같은 까닭).
  Add('recovery', TPath.Combine(LLocal, 'recovery'));

  { 읽기전용 배포 리소스 — FRoot 하위 }
  Add('data',     TPath.Combine(FRoot, 'data'));
  Add('web',      TPath.Combine(FRoot, 'data', 'web'));
  Add('help',     TPath.Combine(FRoot, 'help'));

  { 주의: <b>워크스페이스는 머무는 쪽이다.</b> 사용자 콘텐츠지만 <b>크기를 알 수 없다</b> —
    수백 MB 짜리 작업 폴더가 로그인마다 오가면 그 자체가 고장이다. 들고 다녀야 하는
    사람은 포터블로 쓰면 된다(그때는 어차피 한 폴더다). }
  Add('workspace', TPath.Combine(LLocal, 'workspace'));
end;

function TGlobal.TPathExt.SetPortable(AValue: Boolean; out AError: string): Boolean;
begin
  AError := '';

  if AValue = FPortable then
  begin
    Exit(True);
  end;

  if AValue and FSystemInstalled then
  begin
    AError := SRes(@SGlobalPortableBlockedBySystemInstall);

    Exit(False);
  end;

  var LOld := GetPath('userdata');
  var LPortableMark := TPath.Combine(FRoot, 'portable.marker');
  var LInstalledMark := TPath.Combine(FRoot, 'installed.marker');

  try
    { 주의: <b>고른 쪽을 <u>적어</u> 둔다 — 지우기만 하지 않는다.</b> 기본이 포터블이므로
      「표시 없음」은 이미 포터블을 뜻한다. 설치형으로 가려면 그렇게 <b>적혀 있어야</b> 하고,
      포터블로 갈 때도 적어 두어야 「옛 자리를 쓰고 있으면 되돌린다」는 규칙에 걸리지 않는다.
      주의: 표시 파일을 <b>먼저</b> 손댄다 — 여기서 실패하면(읽기 전용 매체) 옮기지도 않는다.
      순서를 뒤집으면 옮겨 놓고 갈래는 그대로인 어정쩡한 상태가 남는다. }
    if AValue then
    begin
      TFile.WriteAllText(LPortableMark, SRes(@SGlobalPortableMarkerNote) + sLineBreak);

      if TFile.Exists(LInstalledMark) then
      begin
        TFile.Delete(LInstalledMark);
      end;
    end
    else
    begin
      TFile.WriteAllText(LInstalledMark, SRes(@SGlobalInstalledMarkerNote) + sLineBreak);

      if TFile.Exists(LPortableMark) then
      begin
        TFile.Delete(LPortableMark);
      end;
    end;

    FPortable := AValue;

    InitStandardPaths;

    CopyTreeKeepingTarget(LOld, GetPath('userdata'));
  except
    on E: Exception do
    begin
      AError := E.Message;

      Exit(False);
    end;
  end;

  Result := True;
end;

procedure TGlobal.TPathExt.MigrateFrom(const ALegacyRoot: string);
begin
  if ALegacyRoot = '' then
  begin
    Exit;
  end;

  var LRoot := GetPath('userdata');

  if SameText(ALegacyRoot, LRoot) or not TDirectory.Exists(ALegacyRoot) then
  begin
    Exit;
  end;

  { 주의: <b>「폴더가 비었는가」로 판정하면 <u>한 번도 돌지 않는다</u>.</b> 프레임워크가 앱보다
    먼저 <c>logs</c>·<c>config</c> 를 만들어 두므로 그 자리는 <b>늘 비어 있지 않다</b>
    (로그 폴더 하나 때문에 이관이 조용히 건너뛰어져 「설정이 초기화됐다」가 된다).
    그래서 <b>했다는 표시</b>를 따로 남긴다 — 그것만이
    「한 번뿐」을 정확히 뜻한다. }
  var LStamp := TPath.Combine(LRoot, '.migrated');

  if TFile.Exists(LStamp) then
  begin
    Exit;
  end;

  try
    if not TDirectory.Exists(LRoot) then
    begin
      TDirectory.CreateDirectory(LRoot);
    end;

    CopyTreeKeepingTarget(ALegacyRoot, LRoot);

    { 주의: 베끼기가 끝난 <b>뒤에</b> 적는다 — 중간에 죽으면 다음에 다시 시도해야 한다.
      이미 온 파일은 덮지 않으므로 다시 돌아도 해롭지 않다. }
    TFile.WriteAllText(LStamp, ALegacyRoot + sLineBreak);
  except
    { 주의: <b>실패해도 그냥 간다.</b> 이관은 편의이지 기동 조건이 아니다 — 여기서 예외를 내면
      설정이 없는 것보다 나쁜, <b>아예 뜨지 않는</b> 앱이 된다. }
    on Exception do
    begin
      { 삼키는 까닭은 위에 적었다. 로그는 여기서 남기지 않는다 — core 는 System.Log 에 기대지 않는다. }
    end;
  end;
end;

procedure TGlobal.TPathExt.SetAppName(const AValue: string);
begin
  if SameText(FAppName, AValue) then
  begin
    Exit;
  end;

  FAppName := AValue;

  { 이름이 바뀌면 표준 경로가 통째로 달라진다 — 다시 계산한다. }
  InitStandardPaths;
end;

procedure TGlobal.TPathExt.SetVendor(const AValue: string);
begin
  if SameText(FVendor, AValue) then
  begin
    Exit;
  end;

  FVendor := AValue;

  { 회사가 바뀌면 설치형 경로가 통째로 달라진다 — 다시 계산한다. }
  InitStandardPaths;
end;

procedure TGlobal.TPathExt.SetPath(const AName, Value: string);
begin
  { GetPath 와 일관되게 소문자 키로 저장 }
  FItems.Add(AName.ToLower, Value);
end;
{$ENDREGION}

{$REGION 'TGlobal'}
class constructor TGlobal.Create;
begin
  FPath := TPathExt.Create;
  FPath.InitStandardPaths;
end;

class destructor TGlobal.Destroy;
begin
  FContext := nil;
  FPath.Free;
end;

class function TGlobal.GetContext: IShellContext;
begin
  // 처음 쓸 때 만든다 — 쓰지 않는 앱은 비용이 없다.
  if not Assigned(FContext) then
  begin
    FContext := TShellContext.Create;
  end;

  Result := FContext;
end;

class procedure TGlobal.SetContext(const AValue: IShellContext);
begin
  FContext := AValue;
end;

class function TGlobal.GetApplicationName: string;
begin
  Result := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
end;

class function TGlobal.GetApplicationPath: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

class function TGlobal.GetFullPath(const APath, AFileName: string): string;
begin
  Result := TPath.Combine(Path[APath], AFileName);
end;

class function TGlobal.GetFullPath(const APath, ASubDir, AFileName: string): string;
begin
  Result := TPath.Combine(TPath.Combine(Path[APath], ASubDir), AFileName);
end;

class function TGlobal.GetIniFileName: string;
begin
  Result := TPath.Combine(Path['config'], ApplicationName + '.ini');
end;

class function TGlobal.GetParam(AName: string): string;
begin
  if not FindCmdLineSwitch(AName, Result, True) then
  begin
    Result := '';
  end;
end;

class function TGlobal.GetParamCount: Integer;
begin
  { 주의: 한정 없이 쓰면 이 클래스의 class property ParamCount 로 풀려 자기 자신을 부른다(무한 재귀). }
  Result := System.ParamCount;
end;

class function TGlobal.GetPath: TPathExt;
begin
  Result := FPath;
end;

class function TGlobal.GetVersion: string;
begin
  Result := GetAppVersion;
end;
{$ENDREGION}


{ the messages in the current language (an rtl unit: registered here, not by a package's Consts unit) }
var
  GlobalResStrings: array[0..2] of TResStringItem;

initialization
  GlobalResStrings[0].Res := @SGlobalPortableBlockedBySystemInstall; GlobalResStrings[0].Name := 'SGlobalPortableBlockedBySystemInstall';
  GlobalResStrings[1].Res := @SGlobalPortableMarkerNote; GlobalResStrings[1].Name := 'SGlobalPortableMarkerNote';
  GlobalResStrings[2].Res := @SGlobalInstalledMarkerNote; GlobalResStrings[2].Name := 'SGlobalInstalledMarkerNote';
  SCRegisterResStrings('System.Global', GlobalResStrings);
  // 크래시 엔진(rtl-only System.CrashReport)의 로그경로·헤드리스 판정 콜백을 System.Global 로 배선한다.
  // System.Global 은 실앱이 경로 때문에 반드시 정적 링크하므로, 이 initialization 은 dead-strip 되지 않는다.
  // 주의: 콜백 자리는 System.CrashHooks 에 있다. System.CrashReport 를 직접 물면 크래시 리포트를 쓰지 않는
  //   앱에도 크래시 엔진이 통째로 링크된다.
  GCrashLogDirProc :=
    function: string
    begin
      Result := TGlobal.Path['logs'];
    end;

  GCrashAutoModeProc :=
    function: Boolean
    begin
      Result := TGlobal.AutoMode;
    end;

finalization
  SCUnregisterResStrings(GlobalResStrings);

end.
