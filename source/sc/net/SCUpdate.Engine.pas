/// <summary>
///   업데이트 엔진 — 검증된 매니페스트를 받아 바뀐 구성요소만 내려받고, 버전 폴더에 깔고, 한 번에 전환하고, 되돌린다.
/// </summary>
/// <remarks>
///   설계: lumiworks docs/design/framework-design.md §4.5(작업 런처와 업데이트).
///   로컬 배치(<c>Root</c>):
///   <code>
///   blobs\&lt;sha256&gt;                      내용 주소 캐시 — 같은 파일은 버전이 바뀌어도 다시 받지 않는다
///   versions\&lt;구성요소&gt;\&lt;버전&gt;\…        구성요소 버전마다 완전한 폴더(실행 중인 옛 버전을 건드리지 않는다)
///   versions\&lt;구성요소&gt;\&lt;버전&gt;.component.json   그 판의 매니페스트 항목(청소·싣기 전 검사가 읽는다)
///   current.json                         구성요소 → 지금 판·바로 앞 판·다음 시작에 바꿀 판·격리한 판. 임시 파일에 쓰고 바꿔치기(원자적)
///   </code>
///   <list type="bullet">
///     <item>파일은 받은 뒤 SHA-256·크기를 검증한다. 틀리면 그 파일을 버리고 실패 — 반쯤 깔린 상태로 전환하지 않는다.</item>
///     <item>업무 BPL(<c>kind=biz</c>)의 <c>requiresCore</c> 가 매니페스트의 코어 버전과 다르면 <b>깔지 않는다</b>
///       (F2051·AV 를 클라이언트에서 막는 마지막 방어 — 첫 방어는 배포 서버의 게시·승격 검사).</item>
///     <item>전환은 <c>current.json</c> 한 번 쓰기다. 실행 중인 프로세스는 옛 버전 폴더를 계속 쓴다 — 다음 실행부터 새 버전.
///       실행 중에 바꾸려면 <c>Stage</c> 로 깔아 두고 패키지를 내린 뒤 <c>ApplyLive</c> 로 전환한다.</item>
///     <item>실행 중에 바꿀 수 없는 것(<c>biz-lib</c>·<c>core</c>·열린 화면)은 <c>MarkPending</c> 으로 적어 두고 다음 시작에
///       <c>ApplyPending</c> 이 전환한다.</item>
///     <item>싣다 실패한 판은 <c>Quarantine</c> 으로 격리한다 — 그 판은 다시 계획하지 않고, 새 판이 나와야 다시 시도한다.</item>
///     <item>blob 공급원(<c>ISCBlobSource</c>)은 바꿔 끼운다 — HTTP(배포 서버), 폴더(망분리 반입·파일 노드·시험).</item>
///   </list>
///   주의: 상태(current·previous·pending·격리)는 잠금 안에서 바꾼다 — 받기(<c>Stage</c>)는 워커에서, 전환은 메인 스레드에서 돈다.
/// </remarks>
unit SCUpdate.Engine;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  SCUpdate.Manifest;
{$ENDREGION}

type
  /// <summary>업데이트 엔진 작업 실패 예외(공급원 없음·검증 실패 등).</summary>
  EUpdateEngineError = class(Exception);

  /// <summary>blob(내용 주소 파일) 공급원.</summary>
  ISCBlobSource = interface
    ['{2E4F6A81-9B3C-4D5E-8F70-A1B2C3D4E5F6}']
    /// <summary>그 해시의 파일을 <c>ADestFile</c> 에 내려받는다. 실패면 False(<c>AError</c>).</summary>
    function Fetch(const ASha256: string; const ADestFile: string; out AError: string): Boolean;
  end;

  /// <summary>폴더 공급원 — <c>&lt;폴더&gt;\&lt;sha256&gt;</c>(망분리 반입 묶음·파일 노드·시험).</summary>
  TSCFolderBlobSource = class(TInterfacedObject, ISCBlobSource)
  strict private
    FDir: string;
  public
    constructor Create(const ADir: string);
    /// <summary>폴더에서 <c>ASha256</c> 파일을 <c>ADestFile</c> 로 복사한다. 원본이 없으면 False(<c>AError</c>).</summary>
    function Fetch(const ASha256: string; const ADestFile: string; out AError: string): Boolean;
  end;

  /// <summary>구성요소 하나의 계획.</summary>
  TSCUpdateStep = record
    Component: TSCUpdateComponent;
    FromVersion: string;
    /// <summary>캐시에 없어 내려받을 파일 수.</summary>
    MissingBlobs: Integer;
  end;

  /// <summary>업데이트 계획. 바뀐 구성요소 단계와 거부된 구성요소 목록을 든다.</summary>
  TSCUpdatePlan = record
    Steps: TArray<TSCUpdateStep>;
    /// <summary>깔지 않을 구성요소와 까닭(requiresCore 불일치·격리한 판 등).</summary>
    Rejected: TArray<string>;
    /// <summary>깔 구성요소가 하나도 없으면 True.</summary>
    function IsEmpty: Boolean;
  end;

  /// <summary>받기를 멈출지 묻는다(워커에서 불린다). True 면 멈춘다.</summary>
  TSCUpdateCancelled = reference to function: Boolean;

  /// <summary>받기 진행률(받은 파일 수·전체 파일 수). 워커에서 불린다.</summary>
  TSCUpdateProgress = reference to procedure(ADone, ATotal: Integer);

  /// <summary>업데이트 엔진. 버전 폴더와 current.json 을 관리하며 blob 을 내려받아 깐다.</summary>
  TSCUpdateEngine = class
  strict private
    FRoot: string;
    FSource: ISCBlobSource;
    FLock: TObject;
    FCurrent: TDictionary<string, string>;
    FPrevious: TDictionary<string, string>;
    FPending: TDictionary<string, string>;
    FQuarantine: TDictionary<string, TArray<string>>;
    FIds: TDictionary<string, string>;
    FStaging: TDictionary<string, Integer>;
    procedure LoadCurrent;
    procedure SaveCurrent;
    procedure RememberId(const AId: string);
    function  BlobPath(const ASha256: string): string;
    function  EnsureBlob(const AFile: TSCUpdateFile; out AError: string): Boolean;
    function  StageOne(const AComponent: TSCUpdateComponent): string;
    function  FolderComplete(const AComponent: TSCUpdateComponent; const ADir: string): Boolean;
    procedure SwitchTo(const AId, AVersion: string);
  public
    constructor Create(const ARoot: string; const ASource: ISCBlobSource);
    destructor Destroy; override;

    /// <summary>파일의 SHA-256(소문자 hex).</summary>
    class function FileSha256(const AFile: string): string; static;

    /// <summary>
    ///   지금 버전과 비교해 바뀐 구성요소만 계획한다. <c>requiresCore</c> 불일치·격리한 판은 <c>Rejected</c> 로.
    /// </summary>
    function  Plan(const AManifest: TSCUpdateManifest): TSCUpdatePlan;
    /// <summary>
    ///   계획대로 받고·검증하고·버전 폴더에 깔고, 모두 성공하면 <c>current.json</c> 을 한 번에 바꾼다.
    ///   하나라도 실패하면 아무것도 전환하지 않고 False(<c>AError</c>).
    /// </summary>
    function  Apply(const APlan: TSCUpdatePlan; out AError: string): Boolean;
    /// <summary>
    ///   계획대로 받고·검증하고·버전 폴더에 깐다. <b>전환하지 않는다</b> — 실린 패키지를 내린 뒤 <c>ApplyLive</c> 로 바꾼다.
    ///   이미 온전히 깔린 판의 폴더는 건드리지 않는다(실려 있을 수 있다).
    /// </summary>
    /// <param name="APlan">계획.</param>
    /// <param name="AError">실패 사유.</param>
    /// <param name="ACancelled">파일마다 묻는다. True 면 멈추고 실패(받은 blob 은 남는다).</param>
    /// <param name="AProgress">파일마다 알린다.</param>
    function  Stage(const APlan: TSCUpdatePlan; out AError: string; const ACancelled: TSCUpdateCancelled = nil;
      const AProgress: TSCUpdateProgress = nil): Boolean;
    /// <summary>그 판의 폴더가 온전히 깔려 있는가.</summary>
    function  IsStaged(const AComponentId, AVersion: string): Boolean;
    /// <summary>
    ///   깔려 있는 그 판으로 지금 판을 바꾸고 옛 판을 바로 앞 판으로 남긴다(<c>current.json</c> 한 번 쓰기). 그 판의 대기 표시는 지운다.
    /// </summary>
    /// <returns>그 판의 폴더가 없으면 False.</returns>
    function  ApplyLive(const AComponentId, AVersion: string): Boolean;
    /// <summary>그 판을 다음 시작에 바꾸도록 적어 둔다(판은 먼저 <c>Stage</c> 해 둔다).</summary>
    procedure MarkPending(const AComponentId, AVersion: string);
    /// <summary>다음 시작에 바꿀 판. 없으면 빈 문자열.</summary>
    function  PendingVersion(const AComponentId: string): string;
    /// <summary>대기 표시를 지운다.</summary>
    procedure ClearPending(const AComponentId: string);
    /// <summary>
    ///   시작할 때 부른다 — 대기 중인 판을 모두 전환하고 그 구성요소 ID 를 돌려준다. 폴더가 없는 판은 표시만 지운다.
    /// </summary>
    function  ApplyPending: TArray<string>;
    /// <summary>그 판을 격리한다 — 다시 계획하지 않는다.</summary>
    procedure Quarantine(const AComponentId, AVersion: string);
    /// <summary>그 판이 격리됐는가.</summary>
    function  IsQuarantined(const AComponentId, AVersion: string): Boolean;
    /// <summary>그 구성요소를 바로 앞 버전으로 되돌린다. 앞 버전이 없으면 False.</summary>
    function  Rollback(const AComponentId: string): Boolean;
    /// <summary>구성요소의 지금 버전. 없으면 빈 문자열.</summary>
    function  CurrentVersion(const AComponentId: string): string;
    /// <summary>구성요소의 바로 앞 버전. 없으면 빈 문자열.</summary>
    function  PreviousVersion(const AComponentId: string): string;
    /// <summary>구성요소 지금 버전의 폴더(<c>versions\id\ver</c>). 없으면 빈 문자열.</summary>
    function  ComponentDir(const AComponentId: string): string;
    /// <summary>그 판의 폴더 경로(있는지는 보지 않는다).</summary>
    function  VersionDir(const AComponentId, AVersion: string): string;
    /// <summary>깔 때 적어 둔 그 판의 매니페스트 항목을 읽는다. 없으면 False.</summary>
    function  TryGetStaged(const AComponentId, AVersion: string; out AComponent: TSCUpdateComponent): Boolean;
    /// <summary>
    ///   파일 이름으로 지금 버전의 실제 경로를 찾는다(예: <c>HIS.OR.Order.bpl</c>). 런처·패키지 해석기(<c>TSCPackageResolver</c>)가 쓴다.
    /// </summary>
    function  ResolveFile(const AComponentId, AFileName: string): string;
    /// <summary>
    ///   지금·바로 앞·대기 판만 남기고 나머지 판 폴더를 지우고, 남은 판이 가리키지 않는 blob 을 지운다. 지운 항목 수를 돌려준다.
    /// </summary>
    /// <param name="AInUseDirs">실려 있어 지우면 안 되는 판 폴더(지금 판이 아닐 수 있다 — 바꾸기 전 실린 판).</param>
    /// <remarks>주의: 받는 중인 구성요소는 건너뛴다. 지우지 못한 것(잠긴 파일)은 다음 청소로 미룬다.</remarks>
    function  Cleanup(const AInUseDirs: array of string): Integer;
    /// <summary>엔진 루트 폴더(blobs·versions 가 그 아래에 있다).</summary>
    property Root: string read FRoot;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.IOUtils,
  System.Hash,
  SCJson,
  SCLang;
{$ENDREGION}

resourcestring
  SUpdateEngine_01 = '공급원에 없다: %s';
  SUpdateEngine_02 = 'SCUpdate: blob 공급원이 필요하다';
  SUpdateEngine_03 = '%s %s: 빌드 기준 코어 %s ≠ 매니페스트 코어 %s';
  SUpdateEngine_04 = '검증 실패 %s: 받은 해시 %s, 크기 %d(기대 %d)';
  SUpdateEngine_05 = '%s %s: 격리한 판이다(싣기 실패) — 새 판을 기다린다';
  SUpdateEngine_06 = '받기를 취소했다';

const
  COMPONENT_SUFFIX = '.component.json';

{ TSCUpdatePlan }

function TSCUpdatePlan.IsEmpty: Boolean;
begin
  Result := Length(Steps) = 0;
end;

{ TSCFolderBlobSource }

constructor TSCFolderBlobSource.Create(const ADir: string);
begin
  inherited Create;
  FDir := ADir;
end;

function TSCFolderBlobSource.Fetch(const ASha256, ADestFile: string; out AError: string): Boolean;
begin
  AError := '';
  var LSrc := TPath.Combine(FDir, ASha256);
  if not TFile.Exists(LSrc) then
  begin
    AError := Format(SRes(@SUpdateEngine_01), [ASha256]);
    Exit(False);
  end;
  TFile.Copy(LSrc, ADestFile, True);
  Result := True;
end;

{ TSCUpdateEngine }

constructor TSCUpdateEngine.Create(const ARoot: string; const ASource: ISCBlobSource);
begin
  inherited Create;
  if ASource = nil then
    raise EUpdateEngineError.Create(SRes(@SUpdateEngine_02));
  FRoot := ARoot;
  FSource := ASource;
  FLock := TObject.Create;
  FCurrent := TDictionary<string, string>.Create;
  FPrevious := TDictionary<string, string>.Create;
  FPending := TDictionary<string, string>.Create;
  FQuarantine := TDictionary<string, TArray<string>>.Create;
  FIds := TDictionary<string, string>.Create;
  FStaging := TDictionary<string, Integer>.Create;
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'blobs'));
  TDirectory.CreateDirectory(TPath.Combine(FRoot, 'versions'));
  LoadCurrent;
end;

destructor TSCUpdateEngine.Destroy;
begin
  FStaging.Free;
  FIds.Free;
  FQuarantine.Free;
  FPending.Free;
  FPrevious.Free;
  FCurrent.Free;
  FLock.Free;
  inherited;
end;

class function TSCUpdateEngine.FileSha256(const AFile: string): string;
begin
  Result := THashSHA2.GetHashStringFromFile(AFile, THashSHA2.TSHA2Version.SHA256).ToLower;
end;

function TSCUpdateEngine.BlobPath(const ASha256: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FRoot, 'blobs'), ASha256.ToLower);
end;

function TSCUpdateEngine.VersionDir(const AComponentId, AVersion: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.Combine(FRoot, 'versions'), AComponentId), AVersion);
end;

procedure TSCUpdateEngine.RememberId(const AId: string);
begin
  if not FIds.ContainsKey(AId.ToLower) then
    FIds.Add(AId.ToLower, AId);
end;

procedure TSCUpdateEngine.LoadCurrent;
begin
  FCurrent.Clear;
  FPrevious.Clear;
  FPending.Clear;
  FQuarantine.Clear;
  var LFile := TPath.Combine(FRoot, 'current.json');
  if not TFile.Exists(LFile) then
    Exit;
  var LRoot := TJsonBaseObject.Parse(TFile.ReadAllText(LFile, TEncoding.UTF8));
  try
    if not (LRoot is TJsonObject) then
      Exit;
    var C := TJsonObject(LRoot).O['components'];
    for var I := 0 to C.Count - 1 do
    begin
      var LId := C.Names[I];
      var LKey := LId.ToLower;
      var CO := C.O[LId];
      RememberId(LId);
      if CO.S['version'] <> '' then
        FCurrent.AddOrSetValue(LKey, CO.S['version']);
      if CO.S['previous'] <> '' then
        FPrevious.AddOrSetValue(LKey, CO.S['previous']);
      if CO.S['pending'] <> '' then
        FPending.AddOrSetValue(LKey, CO.S['pending']);
      if CO.Contains('quarantined') then
      begin
        var LList: TArray<string> := nil;
        for var J := 0 to CO.A['quarantined'].Count - 1 do
          LList := LList + [CO.A['quarantined'].S[J]];
        FQuarantine.AddOrSetValue(LKey, LList);
      end;
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TSCUpdateEngine.SaveCurrent;
begin
  var O := TJsonObject.Create;
  try
    O.S['schema'] := 'sc-current/1';
    var C := O.O['components'];
    var LKeys := TList<string>.Create;
    try
      for var K in FCurrent.Keys do
        if not LKeys.Contains(K) then
          LKeys.Add(K);
      for var K in FPending.Keys do
        if not LKeys.Contains(K) then
          LKeys.Add(K);
      for var K in FQuarantine.Keys do
        if not LKeys.Contains(K) then
          LKeys.Add(K);
      LKeys.Sort;
      for var LKey in LKeys do
      begin
        var LName := LKey;
        FIds.TryGetValue(LKey, LName);
        var CO := C.O[LName];
        var LVal: string;
        if FCurrent.TryGetValue(LKey, LVal) then
          CO.S['version'] := LVal;
        if FPrevious.TryGetValue(LKey, LVal) then
          CO.S['previous'] := LVal;
        if FPending.TryGetValue(LKey, LVal) then
          CO.S['pending'] := LVal;
        var LList: TArray<string>;
        if FQuarantine.TryGetValue(LKey, LList) and (Length(LList) > 0) then
        begin
          var A := CO.A['quarantined'];
          for var V in LList do
            A.Add(V);
        end;
      end;
    finally
      LKeys.Free;
    end;
    { 원자적 전환: 임시 파일에 다 쓴 뒤 바꿔치기 — 쓰다 끊겨도 옛 current.json 이 남는다. }
    var LFile := TPath.Combine(FRoot, 'current.json');
    var LTmp := LFile + '.tmp';
    TFile.WriteAllText(LTmp, O.ToJSON(False), TEncoding.UTF8);
    { 같은 볼륨 안 MoveFileEx(덮어쓰기) — TFile.Replace 는 백업 경로를 요구한다. }
    if not MoveFileEx(PChar(LTmp), PChar(LFile), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  finally
    O.Free;
  end;
end;

function TSCUpdateEngine.CurrentVersion(const AComponentId: string): string;
begin
  TMonitor.Enter(FLock);
  try
    if not FCurrent.TryGetValue(AComponentId.ToLower, Result) then
      Result := '';
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.PreviousVersion(const AComponentId: string): string;
begin
  TMonitor.Enter(FLock);
  try
    if not FPrevious.TryGetValue(AComponentId.ToLower, Result) then
      Result := '';
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.ComponentDir(const AComponentId: string): string;
begin
  var LVer := CurrentVersion(AComponentId);
  if LVer = '' then
    Exit('');
  Result := VersionDir(AComponentId, LVer);
end;

function TSCUpdateEngine.ResolveFile(const AComponentId, AFileName: string): string;
begin
  Result := '';
  var LDir := ComponentDir(AComponentId);
  if LDir = '' then
    Exit;
  var LPath := TPath.Combine(LDir, AFileName);
  if TFile.Exists(LPath) then
    Result := LPath;
end;

function TSCUpdateEngine.IsQuarantined(const AComponentId, AVersion: string): Boolean;
var
  LList: TArray<string>;
begin
  TMonitor.Enter(FLock);
  try
    Result := False;
    if FQuarantine.TryGetValue(AComponentId.ToLower, LList) then
      for var V in LList do
        if SameText(V, AVersion) then
          Exit(True);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TSCUpdateEngine.Quarantine(const AComponentId, AVersion: string);
var
  LList: TArray<string>;
begin
  if (AVersion = '') or IsQuarantined(AComponentId, AVersion) then
    Exit;
  TMonitor.Enter(FLock);
  try
    RememberId(AComponentId);
    if not FQuarantine.TryGetValue(AComponentId.ToLower, LList) then
      LList := nil;
    FQuarantine.AddOrSetValue(AComponentId.ToLower, LList + [AVersion]);
    var LPend: string;
    if FPending.TryGetValue(AComponentId.ToLower, LPend) and SameText(LPend, AVersion) then
      FPending.Remove(AComponentId.ToLower);
    SaveCurrent;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.Plan(const AManifest: TSCUpdateManifest): TSCUpdatePlan;
var
  LCore: TSCUpdateComponent;
  LSteps: TList<TSCUpdateStep>;
  LRejected: TList<string>;
begin
  LSteps := TList<TSCUpdateStep>.Create;
  LRejected := TList<string>.Create;
  try
    var LCoreVer := '';
    if AManifest.TryFind('core', LCore) then
      LCoreVer := LCore.Version;

    for var C in AManifest.Components do
    begin
      if SameText(C.Kind, 'biz') and (C.RequiresCore <> '') and (C.RequiresCore <> LCoreVer) then
      begin
        LRejected.Add(Format(SRes(@SUpdateEngine_03), [C.Id, C.Version, C.RequiresCore, LCoreVer]));
        Continue;
      end;
      if CurrentVersion(C.Id) = C.Version then
        Continue;
      if IsQuarantined(C.Id, C.Version) then
      begin
        LRejected.Add(Format(SRes(@SUpdateEngine_05), [C.Id, C.Version]));
        Continue;
      end;
      var S: TSCUpdateStep;
      S.Component := C;
      S.FromVersion := CurrentVersion(C.Id);
      S.MissingBlobs := 0;
      for var F in C.Files do
        if not TFile.Exists(BlobPath(F.Sha256)) then
          Inc(S.MissingBlobs);
      LSteps.Add(S);
    end;
    Result.Steps := LSteps.ToArray;
    Result.Rejected := LRejected.ToArray;
  finally
    LRejected.Free;
    LSteps.Free;
  end;
end;

function TSCUpdateEngine.EnsureBlob(const AFile: TSCUpdateFile; out AError: string): Boolean;
begin
  AError := '';
  var LBlob := BlobPath(AFile.Sha256);
  if TFile.Exists(LBlob) and (FileSha256(LBlob) = AFile.Sha256) then
    Exit(True);

  { 받는 중 임시 파일은 스레드마다 다르게 — 같은 blob 을 두 워커가 동시에 받아도 서로 지우지 않는다. }
  var LTmp := Format('%s.%d.part', [LBlob, TThread.CurrentThread.ThreadID]);
  if not FSource.Fetch(AFile.Sha256, LTmp, AError) then
  begin
    if TFile.Exists(LTmp) then
      TFile.Delete(LTmp);
    Exit(False);
  end;
  var LSize := TFile.GetSize(LTmp);
  var LHash := FileSha256(LTmp);
  if (LHash <> AFile.Sha256) or ((AFile.Size > 0) and (LSize <> AFile.Size)) then
  begin
    TFile.Delete(LTmp);
    AError := Format(SRes(@SUpdateEngine_04), [AFile.Path, LHash, LSize, AFile.Size]);
    Exit(False);
  end;
  if not MoveFileEx(PChar(LTmp), PChar(LBlob), MOVEFILE_REPLACE_EXISTING) then
  begin
    { 다른 워커가 먼저 같은 blob 을 놓았으면 그것을 쓴다. }
    TFile.Delete(LTmp);
    if not TFile.Exists(LBlob) then
      RaiseLastOSError;
  end;
  Result := True;
end;

function TSCUpdateEngine.FolderComplete(const AComponent: TSCUpdateComponent; const ADir: string): Boolean;
begin
  if not TDirectory.Exists(ADir) then
    Exit(False);
  for var F in AComponent.Files do
  begin
    var LPath := TPath.Combine(ADir, F.Path.Replace('/', PathDelim));
    if not TFile.Exists(LPath) or ((F.Size > 0) and (TFile.GetSize(LPath) <> F.Size)) then
      Exit(False);
  end;
  Result := True;
end;

function TSCUpdateEngine.StageOne(const AComponent: TSCUpdateComponent): string;
begin
  var LDir := VersionDir(AComponent.Id, AComponent.Version);
  Result := LDir;
  var LMeta := LDir + COMPONENT_SUFFIX;
  { 이미 온전히 깔린 판은 건드리지 않는다 — 실려 있으면 그 폴더의 파일이 잠겨 있다. }
  if FolderComplete(AComponent, LDir) and TFile.Exists(LMeta) then
    Exit;

  var LStage := LDir + '.staging';
  if TDirectory.Exists(LStage) then
    TDirectory.Delete(LStage, True);
  TDirectory.CreateDirectory(LStage);
  for var F in AComponent.Files do
  begin
    var LDest := TPath.Combine(LStage, F.Path.Replace('/', PathDelim));
    TDirectory.CreateDirectory(TPath.GetDirectoryName(LDest));
    TFile.Copy(BlobPath(F.Sha256), LDest, True);
  end;
  if TDirectory.Exists(LDir) then
    TDirectory.Delete(LDir, True);
  TDirectory.Move(LStage, LDir);

  var M := TSCUpdateManifest.Create;
  try
    M.Add(AComponent);
    var LRoot := TJsonBaseObject.Parse(M.ToJson) as TJsonObject;
    try
      TFile.WriteAllText(LMeta, LRoot.A['components'].O[0].ToJSON(False), TEncoding.UTF8);
    finally
      LRoot.Free;
    end;
  finally
    M.Free;
  end;
end;

function TSCUpdateEngine.Stage(const APlan: TSCUpdatePlan; out AError: string; const ACancelled: TSCUpdateCancelled;
  const AProgress: TSCUpdateProgress): Boolean;
begin
  AError := '';
  var LTotal := 0;
  for var S in APlan.Steps do
    Inc(LTotal, Length(S.Component.Files));

  TMonitor.Enter(FLock);
  try
    for var S in APlan.Steps do
    begin
      var LCount := 0;
      FStaging.TryGetValue(S.Component.Id.ToLower, LCount);
      FStaging.AddOrSetValue(S.Component.Id.ToLower, LCount + 1);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  try
    { 1) 모두 받고 검증한다 — 하나라도 틀리면 아무것도 깔지 않는다. }
    var LDone := 0;
    for var S in APlan.Steps do
      for var F in S.Component.Files do
      begin
        if Assigned(ACancelled) and ACancelled() then
        begin
          AError := SRes(@SUpdateEngine_06);
          Exit(False);
        end;
        if not EnsureBlob(F, AError) then
          Exit(False);
        Inc(LDone);
        if Assigned(AProgress) then
          AProgress(LDone, LTotal);
      end;

    { 2) 버전 폴더에 깐다. 실행 중인 옛 버전 폴더는 건드리지 않는다. }
    for var S in APlan.Steps do
      StageOne(S.Component);
    Result := True;
  finally
    TMonitor.Enter(FLock);
    try
      for var S in APlan.Steps do
      begin
        var LCount := 0;
        FStaging.TryGetValue(S.Component.Id.ToLower, LCount);
        if LCount <= 1 then
          FStaging.Remove(S.Component.Id.ToLower)
        else
          FStaging.AddOrSetValue(S.Component.Id.ToLower, LCount - 1);
      end;
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

function TSCUpdateEngine.IsStaged(const AComponentId, AVersion: string): Boolean;
begin
  Result := (AVersion <> '') and TDirectory.Exists(VersionDir(AComponentId, AVersion));
end;

function TSCUpdateEngine.TryGetStaged(const AComponentId, AVersion: string; out AComponent: TSCUpdateComponent): Boolean;
begin
  AComponent := Default(TSCUpdateComponent);
  var LMeta := VersionDir(AComponentId, AVersion) + COMPONENT_SUFFIX;
  if not TFile.Exists(LMeta) then
    Exit(False);
  try
    var M := TSCUpdateManifest.Parse('{"schema":"sc-manifest/1","components":[' +
      TFile.ReadAllText(LMeta, TEncoding.UTF8) + ']}');
    try
      Result := M.TryFind(AComponentId, AComponent);
    finally
      M.Free;
    end;
  except
    on EUpdateManifestError do
      Result := False;
  end;
end;

procedure TSCUpdateEngine.SwitchTo(const AId, AVersion: string);
begin
  var LKey := AId.ToLower;
  RememberId(AId);
  var LCur: string;
  if FCurrent.TryGetValue(LKey, LCur) and not SameText(LCur, AVersion) then
    FPrevious.AddOrSetValue(LKey, LCur);
  FCurrent.AddOrSetValue(LKey, AVersion);
  var LPend: string;
  if FPending.TryGetValue(LKey, LPend) and SameText(LPend, AVersion) then
    FPending.Remove(LKey);
end;

function TSCUpdateEngine.Apply(const APlan: TSCUpdatePlan; out AError: string): Boolean;
begin
  if not Stage(APlan, AError) then
    Exit(False);
  { 3) 한 번에 전환. }
  TMonitor.Enter(FLock);
  try
    for var S in APlan.Steps do
      SwitchTo(S.Component.Id, S.Component.Version);
    SaveCurrent;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := True;
end;

function TSCUpdateEngine.ApplyLive(const AComponentId, AVersion: string): Boolean;
begin
  if not IsStaged(AComponentId, AVersion) then
    Exit(False);
  TMonitor.Enter(FLock);
  try
    SwitchTo(AComponentId, AVersion);
    SaveCurrent;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := True;
end;

procedure TSCUpdateEngine.MarkPending(const AComponentId, AVersion: string);
begin
  TMonitor.Enter(FLock);
  try
    RememberId(AComponentId);
    FPending.AddOrSetValue(AComponentId.ToLower, AVersion);
    SaveCurrent;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.PendingVersion(const AComponentId: string): string;
begin
  TMonitor.Enter(FLock);
  try
    if not FPending.TryGetValue(AComponentId.ToLower, Result) then
      Result := '';
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TSCUpdateEngine.ClearPending(const AComponentId: string);
begin
  TMonitor.Enter(FLock);
  try
    if FPending.ContainsKey(AComponentId.ToLower) then
    begin
      FPending.Remove(AComponentId.ToLower);
      SaveCurrent;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.ApplyPending: TArray<string>;
begin
  Result := nil;
  TMonitor.Enter(FLock);
  try
    if FPending.Count = 0 then
      Exit;
    for var LPair in FPending.ToArray do
    begin
      var LId := LPair.Key;
      FIds.TryGetValue(LPair.Key, LId);
      if IsStaged(LId, LPair.Value) then
      begin
        SwitchTo(LId, LPair.Value);
        Result := Result + [LId];
      end;
      FPending.Remove(LPair.Key);
    end;
    SaveCurrent;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.Rollback(const AComponentId: string): Boolean;
var
  LPrev: string;
begin
  TMonitor.Enter(FLock);
  try
    var LKey := AComponentId.ToLower;
    if not FPrevious.TryGetValue(LKey, LPrev) then
      Exit(False);
    if not TDirectory.Exists(VersionDir(AComponentId, LPrev)) then
      Exit(False);
    var LCur: string;
    if not FCurrent.TryGetValue(LKey, LCur) then
      LCur := '';
    FCurrent.AddOrSetValue(LKey, LPrev);
    FPrevious.AddOrSetValue(LKey, LCur);
    SaveCurrent;
    Result := True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCUpdateEngine.Cleanup(const AInUseDirs: array of string): Integer;

  function InUse(const ADir: string): Boolean;
  begin
    for var D in AInUseDirs do
      if SameText(ExcludeTrailingPathDelimiter(TPath.GetFullPath(D)), ExcludeTrailingPathDelimiter(TPath.GetFullPath(ADir))) then
        Exit(True);
    Result := False;
  end;

  procedure TryDeleteDir(const ADir: string; var ACount: Integer);
  begin
    try
      TDirectory.Delete(ADir, True);
      Inc(ACount);
    except
      on EInOutError do;
      on EOSError do;
      on EDirectoryNotFoundException do;
    end;
  end;

var
  LKeepBlobs: TDictionary<string, Boolean>;
  LComp: TSCUpdateComponent;
begin
  Result := 0;
  LKeepBlobs := TDictionary<string, Boolean>.Create;
  TMonitor.Enter(FLock);
  try
    var LVersions := TPath.Combine(FRoot, 'versions');
    for var LCompDir in TDirectory.GetDirectories(LVersions) do
    begin
      var LId := TPath.GetFileName(LCompDir);
      var LKey := LId.ToLower;
      var LStaging := FStaging.ContainsKey(LKey);
      var LKeep := TList<string>.Create;
      try
        var V: string;
        if FCurrent.TryGetValue(LKey, V) then
          LKeep.Add(V.ToLower);
        if FPrevious.TryGetValue(LKey, V) then
          LKeep.Add(V.ToLower);
        if FPending.TryGetValue(LKey, V) then
          LKeep.Add(V.ToLower);
        for var LVerDir in TDirectory.GetDirectories(LCompDir) do
        begin
          var LVer := TPath.GetFileName(LVerDir);
          var LKept := LStaging or LKeep.Contains(LVer.ToLower) or InUse(LVerDir);
          if LKept then
          begin
            if TryGetStaged(LId, LVer, LComp) then
              for var F in LComp.Files do
                LKeepBlobs.AddOrSetValue(F.Sha256, True)
            else
              for var LFile in TDirectory.GetFiles(LVerDir, '*', TSearchOption.soAllDirectories) do
                LKeepBlobs.AddOrSetValue(FileSha256(LFile), True);
            Continue;
          end;
          TryDeleteDir(LVerDir, Result);
          if not TDirectory.Exists(LVerDir) and TFile.Exists(LVerDir + COMPONENT_SUFFIX) then
            TFile.Delete(LVerDir + COMPONENT_SUFFIX);
        end;
        { 폴더가 사라진 판의 매니페스트 항목도 걷는다. }
        for var LMeta in TDirectory.GetFiles(LCompDir, '*' + COMPONENT_SUFFIX) do
          if not TDirectory.Exists(LMeta.Substring(0, LMeta.Length - Length(COMPONENT_SUFFIX))) then
            TFile.Delete(LMeta);
      finally
        LKeep.Free;
      end;
    end;

    if FStaging.Count > 0 then
      Exit;   // 받는 중인 blob 은 아직 어느 판에도 묶이지 않았다 — 이번에는 blob 을 지우지 않는다
    for var LBlob in TDirectory.GetFiles(TPath.Combine(FRoot, 'blobs')) do
    begin
      var LName := TPath.GetFileName(LBlob).ToLower;
      if LKeepBlobs.ContainsKey(LName) then
        Continue;
      try
        TFile.Delete(LBlob);
        Inc(Result);
      except
        on EInOutError do;
        on EOSError do;
      end;
    end;
  finally
    TMonitor.Exit(FLock);
    LKeepBlobs.Free;
  end;
end;

end.
