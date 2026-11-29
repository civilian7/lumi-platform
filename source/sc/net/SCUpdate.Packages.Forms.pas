/// <summary>
///   업무 화면 패키지 관리자(<c>TSCPackageManager</c>)를 <c>TSCFormManager</c> 에 잇는 어댑터 — 열린 폼 수를 인스턴스로 세고,
///   싣기·내리기를 폼 관리자에 맡긴다.
/// </summary>
/// <remarks>
///   <para>폼 관리자는 패키지마다 자기가 만든 폼과 점유(<c>Hold</c>)를 추적한다. 실행 중 교체는 그 합을 「열린 인스턴스」로 본다.
///   워크스페이스가 생기면 <c>ISCPackageInstanceCounter</c> 를 그쪽 구현으로 바꾼다.</para>
///   <para>주의: 싣기를 폼 관리자에 맡기는 까닭 — 같은 패키지를 두 갈래(<c>LoadPackage</c> 직접·폼 관리자)로 실으면 폼 관리자는
///   자기가 실은 줄 모르고 다시 싣거나, 폼이 남은 채 내려간다. 한 프로세스에서는 한 싣개만 쓴다.</para>
/// </remarks>
unit SCUpdate.Packages.Forms;

interface

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SysUtils,
  SCModuleManager,
  SCUpdate.Packages;
{$ENDREGION}

type
  /// <summary><c>TSCFormManager</c> 위의 인스턴스 계수기·싣개.</summary>
  TSCFormManagerPackageHost = class(TInterfacedObject, ISCPackageInstanceCounter, ISCPackageLoader)
  strict private
    FManager: TSCFormManager;
    function  Manager: TSCFormManager;
  public
    /// <summary>어댑터를 만든다. <c>AManager</c> 가 nil 이면 <c>TSCFormManager.Instance</c>.</summary>
    constructor Create(AManager: TSCFormManager = nil);
    /// <summary>그 패키지가 만든 살아 있는 폼 수 + 점유 수.</summary>
    function  InstanceCount(const APackageId: string): Integer;
    /// <summary>폼 관리자가 실었는가.</summary>
    function  IsLoaded(const APackageId: string): Boolean;
    /// <summary>실린 모듈 핸들.</summary>
    function  ModuleOf(const APackageId: string): HMODULE;
    /// <summary><c>TSCFormManager.LoadFrom</c>.</summary>
    function  Load(const APackageId, AFileName: string; out AError: string): Boolean;
    /// <summary><c>TSCFormManager.UnloadNow</c> — 폼이나 점유가 남았으면 False.</summary>
    function  Unload(const APackageId: string; out AError: string): Boolean;
    /// <summary>
    ///   관리자의 싣개·계수기를 이 어댑터로 바꾸고, 폼 관리자의 <c>OnResolvePath</c> 를 설치본 경로(네트워크 없음)로 건다.
    /// </summary>
    /// <remarks>주의: 관리자를 풀기 전에 <c>Uninstall</c> 을 부른다 — 폼 관리자의 경로 훅이 관리자를 가리킨다.</remarks>
    class procedure Install(APackages: TSCPackageManager; AManager: TSCFormManager = nil); static;
    /// <summary><c>Install</c> 이 건 경로 훅을 푼다.</summary>
    class procedure Uninstall(AManager: TSCFormManager = nil); static;
  end;

resourcestring
  SUpdatePackagesFormsInUse = '%s: 열린 폼이나 점유가 남아 내리지 않았다';

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

constructor TSCFormManagerPackageHost.Create(AManager: TSCFormManager);
begin
  inherited Create;
  FManager := AManager;
end;

function TSCFormManagerPackageHost.Manager: TSCFormManager;
begin
  if FManager <> nil then
    Result := FManager
  else
    Result := TSCFormManager.Instance;
end;

function TSCFormManagerPackageHost.InstanceCount(const APackageId: string): Integer;
begin
  Result := Manager.UseCount(APackageId);
end;

function TSCFormManagerPackageHost.IsLoaded(const APackageId: string): Boolean;
begin
  Result := Manager.IsLoaded(APackageId);
end;

function TSCFormManagerPackageHost.ModuleOf(const APackageId: string): HMODULE;
begin
  var LPkg := Manager.Find(APackageId);
  if LPkg = nil then
    Result := 0
  else
    Result := LPkg.Handle;
end;

function TSCFormManagerPackageHost.Load(const APackageId, AFileName: string; out AError: string): Boolean;
begin
  AError := '';
  try
    Manager.LoadFrom(APackageId, AFileName);
    Result := True;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

function TSCFormManagerPackageHost.Unload(const APackageId: string; out AError: string): Boolean;
begin
  AError := '';
  try
    Result := Manager.UnloadNow(APackageId);
    if not Result then
      AError := Format(SRes(@SUpdatePackagesFormsInUse), [APackageId]);
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

class procedure TSCFormManagerPackageHost.Install(APackages: TSCPackageManager; AManager: TSCFormManager);
var
  LPackages: TSCPackageManager;
begin
  var LHost := TSCFormManagerPackageHost.Create(AManager);
  APackages.Loader := LHost;
  APackages.InstanceCounter := LHost;
  var LTarget := AManager;
  if LTarget = nil then
    LTarget := TSCFormManager.Instance;
  LPackages := APackages;
  LTarget.OnResolvePath :=
    function(APackageName: string): string
    begin
      Result := LPackages.ResolveInstalled(APackageName);
    end;
end;

class procedure TSCFormManagerPackageHost.Uninstall(AManager: TSCFormManager);
begin
  var LTarget := AManager;
  if LTarget = nil then
    LTarget := TSCFormManager.InstanceIfAny;
  if LTarget <> nil then
    LTarget.OnResolvePath := nil;
end;

end.
