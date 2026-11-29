/// <summary>
///   업무 BPL 을 <b>열기 직전</b>에 최신 버전으로 맞추고 그 경로를 돌려주는 해석기 — <c>TSCFormManager.OnResolvePath</c> 에 꽂는다.
/// </summary>
/// <remarks>
///   설계: lumiworks docs/design/framework-design.md §4.5(「.bpl 을 열기 직전 업데이트 여부를 확인해서 필요시 다운로드 — 개발자용은 생략」).
///   <list type="bullet">
///     <item>매니페스트는 ETag 로 묻는다 — 바뀐 것이 없으면 304 로 끝나 화면 열기가 느려지지 않는다. 너무 자주 묻지 않게
///       최소 간격(<c>CheckIntervalSec</c>)을 둔다.</item>
///     <item>바뀌었으면 고정 키로 검증하고 <b>그 구성요소만</b> 계획·설치한다(코어는 런처가 시작 때 맞춘다 — 실행 중에 코어를
///       바꾸지 않는다). requiresCore 가 지금 코어와 다르면 깔지 않고 지금 버전을 쓴다.</item>
///     <item>서버에 닿지 못하면 로컬에 깔린 버전으로 연다(진료를 멈추지 않는다).</item>
///     <item>개발자 빌드(환경 변수 <c>SC_DEV=1</c>)는 해석하지 않는다(빈 문자열 → ModulePath 규칙). 주의: <c>DEBUG</c> 로 지은 것에서만
///       듣는다(<c>SCUpdateDeveloperMode</c>) — 배포본에서 환경 변수 하나로 업데이트를 끌 수 없게.</item>
///     <item>열기를 기다리게 하지 않는 비동기 판은 <c>SCUpdate.Packages</c> 의 <c>TSCPackageManager</c> 다.</item>
///   </list>
///   구성요소 ID 는 기본으로 패키지 이름과 같다(<c>HIS.OR.Order</c> → 구성요소 <c>HIS.OR.Order</c>, 파일 <c>HIS.OR.Order.bpl</c>).
///   주의: 메인 스레드에서 불린다(화면 열기). 받는 동안 그 화면 열기는 기다린다 — 보통은 304 라 짧다.
/// </remarks>
unit SCUpdate.Resolver;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  SCUpdate.Manifest,
  SCUpdate.Engine;
{$ENDREGION}

type
  /// <summary>패키지 이름을 깔린 .bpl 경로로 해석한다. 매니페스트는 간격을 두고 서버에서 받아 갱신한다.</summary>
  TSCPackageResolver = class
  strict private
    FBaseUrl: string;
    FChannel: string;
    FSite: string;
    FKeys: TDictionary<string, TBytes>;
    FEngine: TSCUpdateEngine;
    FETag: string;
    FVerified: string;   // 마지막으로 검증한 매니페스트 JSON — 간격 안에서도 다른 구성요소를 이것으로 맞춘다
    FLastCheck: UInt64;
    FCheckIntervalSec: Integer;
    FLastError: string;
    FDeveloper: Boolean;
    procedure RefreshComponent(const AComponentId: string);
  public
    /// <summary><c>ARoot</c> 는 런처와 같은 설치 뿌리(versions·blobs·current.json).</summary>
    constructor Create(const ARoot, ABaseUrl, AChannel, ASite: string; const ATrustedKeys: TDictionary<string, TBytes>);
    destructor Destroy; override;
    /// <summary>패키지 이름 → .bpl 경로. 개발자 빌드이거나 깔린 것이 없으면 빈 문자열.</summary>
    function  Resolve(const APackageName: string): string;
    /// <summary>서버 재확인 최소 간격(초). 기본 30.</summary>
    property CheckIntervalSec: Integer read FCheckIntervalSec write FCheckIntervalSec;
    /// <summary>마지막 확인에서 난 문제(서버 불통·검증 실패). 로그용 — 해석은 로컬 버전으로 계속한다.</summary>
    property LastError: string read FLastError;
    /// <summary>이 해석기가 쓰는 업데이트 엔진.</summary>
    property Engine: TSCUpdateEngine read FEngine;
  end;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  SCUpdate.Http,
  SCLang;
{$ENDREGION}

resourcestring
  SUpdateResolver_01 = '매니페스트 검증 실패(로컬 버전 사용): ';
  SUpdateResolver_02 = '서버 확인 실패(로컬 버전 사용): ';
  SUpdateResolver_03 = '%s %s 은(는) 코어 %s 용이라 지금 코어(%s)에서 열지 않는다 — 런처 재시작 때 함께 갱신';
  SUpdateResolver_04 = '확인 중 예외(로컬 버전 사용): ';

constructor TSCPackageResolver.Create(const ARoot, ABaseUrl, AChannel, ASite: string;
  const ATrustedKeys: TDictionary<string, TBytes>);
begin
  inherited Create;
  FBaseUrl := ABaseUrl;
  FChannel := AChannel;
  FSite := ASite;
  FKeys := TDictionary<string, TBytes>.Create(ATrustedKeys);
  FEngine := TSCUpdateEngine.Create(ARoot, TSCHttpBlobSource.Create(ABaseUrl));
  FCheckIntervalSec := 30;
  FDeveloper := SCUpdateDeveloperMode;
end;

destructor TSCPackageResolver.Destroy;
begin
  FEngine.Free;
  FKeys.Free;
  inherited;
end;

procedure TSCPackageResolver.RefreshComponent(const AComponentId: string);
var
  LEnv, LErr, LJson: string;
  LComp: TSCUpdateComponent;
begin
  { 1) 네트워크 확인은 최소 간격마다 — 바뀐 것이 없으면 304. 바뀌었으면 검증해 보관한다. }
  var LNow := TThread.GetTickCount64;
  if (FLastCheck = 0) or (LNow - FLastCheck >= UInt64(FCheckIntervalSec) * 1000) then
  begin
    FLastCheck := LNow;
    case TSCDeployClient.FetchManifest(FBaseUrl, FChannel, FSite, FETag, LEnv, LErr) of
      mfChanged:
        if TSCManifestSigner.Verify(LEnv, FKeys, LJson, LErr) then
          FVerified := LJson
        else
        begin
          FLastError := SRes(@SUpdateResolver_01) + LErr;
          FETag := '';   // 다음에 다시 받는다
        end;
      mfFailed:
        FLastError := SRes(@SUpdateResolver_02) + LErr;
    end;
  end;
  if FVerified = '' then
    Exit;

  { 2) 보관한 검증본으로 이 구성요소만 맞춘다 — 코어는 실행 중에 바꾸지 않는다. }
  var M := TSCUpdateManifest.Parse(FVerified);
  try
    if not M.TryFind(AComponentId, LComp) then
      Exit;
    if SameText(LComp.Kind, 'biz') and (LComp.RequiresCore <> '') and
       (LComp.RequiresCore <> FEngine.CurrentVersion('core')) then
    begin
      FLastError := Format(SRes(@SUpdateResolver_03),
        [LComp.Id, LComp.Version, LComp.RequiresCore, FEngine.CurrentVersion('core')]);
      Exit;
    end;
    var LOnly := TSCUpdateManifest.Create;
    try
      LOnly.Add(LComp);
      var P := FEngine.Plan(LOnly);
      if not P.IsEmpty and not FEngine.Apply(P, LErr) then
        FLastError := '업데이트 실패(로컬 버전 사용): ' + LErr;
    finally
      LOnly.Free;
    end;
  finally
    M.Free;
  end;
end;

function TSCPackageResolver.Resolve(const APackageName: string): string;
begin
  if FDeveloper then
    Exit('');
  FLastError := '';
  try
    RefreshComponent(APackageName);
  except
    on E: Exception do
      FLastError := SRes(@SUpdateResolver_04) + E.Message;
  end;
  Result := FEngine.ResolveFile(APackageName, APackageName + '.bpl');
end;

end.
