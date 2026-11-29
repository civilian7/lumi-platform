/// <summary>
///   배포 서버(sc-deploy)의 저장소와 규칙 — 게시·채널 승격·되돌리기·이진 호환 검사·서명 매니페스트·감사(S8a).
/// </summary>
/// <remarks>
///   설계: lumiworks docs/design/framework-design.md §4.5.1(버전·배포 서버). HTTP·UI 를 모른다 — 서버 exe 와
///   관리 CLI 가 이것을 쓴다. 파일 기반(병원마다 서버 한 대, 백업은 폴더 복사):
///   <code>
///   blobs\&lt;sha256&gt;                       내용 주소 파일
///   releases\&lt;구성요소&gt;\&lt;버전&gt;.json       게시된 릴리스(파일 목록·kind·requiresCore·interfaceHash·게시자·시각) — 불변
///   channels\&lt;채널&gt;.json                  채널의 구성요소 → 버전, 바로 앞 상태(되돌리기용)
///   audit.jsonl                          게시·승격·되돌리기 기록(한 줄 한 건)
///   </code>
///   주의: 이진 호환 검사(서버가 F2051·AV 를 클라이언트 대신 막는다): 채널의 <b>결과 상태</b>에서 모든 업무 BPL(<c>kind=biz</c>)의
///   <c>requiresCore</c> 가 그 채널 코어 버전과 같아야 한다. 코어를 월 버전으로 올릴 때는 재빌드한 업무 BPL 을
///   <b>같은 묶음</b>으로 승격해야 통과한다(<c>Promote</c> 는 묶음 단위로 원자적).
///   주의: 릴리스는 불변이다 — 같은 구성요소·버전을 다시 게시하면 거부한다(고치려면 새 버전).
///   주의: 화면 코드는 구성요소 하나만 내놓는다 — 다른 구성요소의 <b>최신 릴리스</b>가 같은 코드를 내놓으면 게시를 거부하고,
///   채널 결과 상태에서 두 구성요소가 같은 코드를 내놓아도 승격을 거부한다. 화면을 다른 구성요소로 옮길 때는 옛 쪽에서 뺀
///   새 판을 먼저 게시한다.
/// </remarks>
unit SCDeploy.Store;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections,
  SCUpdate.Manifest;
{$ENDREGION}

type
  /// <summary>배포 저장소 작업 실패 예외(중복 게시·규칙 위반·앞 상태 없음 등).</summary>
  EDeployError = class(Exception);

  /// <summary>채널 승격 한 항목.</summary>
  TSCPromoteItem = record
    ComponentId: string;
    Version: string;
    class function Create(const AId, AVersion: string): TSCPromoteItem; static;
  end;

  /// <summary>배포 파일 저장소. blob(SHA-256 이름 파일)·릴리스·채널 상태를 루트 폴더 아래에 둔다.</summary>
  TSCDeployStore = class
  strict private
    FRoot: string;
    FLock: TObject;
    function  ReleaseFile(const AId, AVersion: string): string;
    function  ChannelFile(const AChannel: string): string;
    function  LoadChannel(const AChannel: string; out APrevious: TDictionary<string, string>): TDictionary<string, string>;
    procedure SaveChannel(const AChannel: string; ACurrent, APrevious: TDictionary<string, string>);
    procedure Audit(const AAction, AChannel, ADetail, ABy: string);
    procedure CheckConsistency(const AChannel: string; AState: TDictionary<string, string>);
    procedure CheckScreenClaims(const AComponent: TSCUpdateComponent);
    function  LatestVersion(const AId: string): string;
    class procedure CheckName(const AKind, AValue: string); static;
  public
    constructor Create(const ARoot: string);
    destructor Destroy; override;

    /// <summary>파일을 blob 으로 넣고 SHA-256 을 돌려준다(이미 있으면 그대로).</summary>
    function  PutBlob(const AFile: string): string;
    /// <summary>SHA-256(소문자)에 해당하는 blob 파일 경로. 파일 존재는 확인하지 않는다.</summary>
    function  BlobPath(const ASha256: string): string;
    /// <summary>해시 길이가 64 이고 해당 blob 파일이 있으면 True.</summary>
    function  HasBlob(const ASha256: string): Boolean;

    /// <summary>
    ///   릴리스를 게시한다(모든 파일의 blob 이 이미 있어야 한다). 같은 구성요소·버전이 있으면 <c>EDeployError</c>.
    /// </summary>
    procedure Publish(const AComponent: TSCUpdateComponent; const ABy: string);
    /// <summary>구성요소·버전의 게시된 릴리스를 읽는다. 없으면 False.</summary>
    function  TryGetRelease(const AId, AVersion: string; out AComponent: TSCUpdateComponent): Boolean;

    /// <summary>
    ///   채널에 묶음을 승격한다. 결과 상태가 이진 호환 규칙을 어기면 아무것도 바꾸지 않고 <c>EDeployError</c>.
    /// </summary>
    procedure Promote(const AChannel: string; const AItems: array of TSCPromoteItem; const ABy: string);
    /// <summary>채널을 바로 앞 상태로 되돌린다(그 상태도 규칙을 지켜야 한다). 앞 상태가 없으면 <c>EDeployError</c>.</summary>
    procedure Rollback(const AChannel: string; const ABy: string);
    /// <summary>채널의 구성요소 → 버전.</summary>
    function  ChannelState(const AChannel: string): TArray<TPair<string, string>>;

    /// <summary>채널의 매니페스트(sc-manifest/1 JSON). 사이트는 기록만 한다(단계 배포 규칙은 다음 단계).</summary>
    function  BuildManifestJson(const AChannel, ASite: string): string;
    /// <summary>서명한 매니페스트 봉투.</summary>
    function  BuildSignedManifest(const AChannel, ASite: string; const APrivateKey: TBytes; const AKeyId: string): string;

    /// <summary>저장소 루트 폴더.</summary>
    property Root: string read FRoot;
  end;

resourcestring
  SDeployStoreText1 = '이미 게시된 릴리스다(릴리스는 불변 — 새 버전으로 올린다): %s %s';
  SDeployStoreText2 = '채널 %s 에 되돌릴 앞 상태가 없다';

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.Generics.Defaults,
  System.IOUtils,
  System.Hash,
  System.DateUtils,
  SCJson,
  SCLang;
{$ENDREGION}

resourcestring
  SDeployStore_01 = '%s 이름이 올바르지 않다: "%s"';
  SDeployStore_02 = '구성요소';
  SDeployStore_03 = '버전';
  SDeployStore_04 = '안전하지 않은 파일 경로: %s';
  SDeployStore_05 = 'blob 이 없다(먼저 올린다): %s %s';
  SDeployStore_06 = '게시되지 않은 릴리스: %s %s';
  SDeployStore_07 = '이진 호환 위반(%s): %s %s 은(는) 코어 %s 로 빌드됐는데 채널 코어는 %s 다 — 재빌드한 업무 BPL 을 같은 묶음으로 승격한다';
  SDeployStore_08 = '채널';
  SDeployStore_09 = '승격할 항목이 없다';
  SDeployStore_10 = '화면 코드 %s 는 이미 %s %s 가 내놓는다 — %s 로 옮기려면 그쪽에서 뺀 판을 먼저 게시한다';
  SDeployStore_11 = '화면 코드 중복(%s): %s 를 %s 와 %s 가 함께 내놓는다';

class function TSCPromoteItem.Create(const AId, AVersion: string): TSCPromoteItem;
begin
  Result.ComponentId := AId;
  Result.Version := AVersion;
end;

function NowIso: string;
begin
  Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
end;

procedure WriteAtomic(const AFile, AText: string);
begin
  var LTmp := AFile + '.tmp';
  TFile.WriteAllText(LTmp, AText, TEncoding.UTF8);
  if not MoveFileEx(PChar(LTmp), PChar(AFile), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    RaiseLastOSError;
end;

{ TSCDeployStore }

constructor TSCDeployStore.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
  FLock := TObject.Create;
  for var D in ['blobs', 'releases', 'channels'] do
    TDirectory.CreateDirectory(TPath.Combine(FRoot, D));
end;

destructor TSCDeployStore.Destroy;
begin
  FLock.Free;
  inherited;
end;

class procedure TSCDeployStore.CheckName(const AKind, AValue: string);
begin
  if (AValue = '') or (AValue.IndexOfAny(['\', '/', ':', '*', '?', '"', '<', '>', '|']) >= 0) or AValue.Contains('..') then
    raise EDeployError.CreateFmt(SRes(@SDeployStore_01), [AKind, AValue]);
end;

function TSCDeployStore.BlobPath(const ASha256: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FRoot, 'blobs'), ASha256.ToLower);
end;

function TSCDeployStore.HasBlob(const ASha256: string): Boolean;
begin
  Result := (Length(ASha256) = 64) and TFile.Exists(BlobPath(ASha256));
end;

function TSCDeployStore.PutBlob(const AFile: string): string;
begin
  Result := THashSHA2.GetHashStringFromFile(AFile, THashSHA2.TSHA2Version.SHA256).ToLower;
  var LDest := BlobPath(Result);
  if not TFile.Exists(LDest) then
  begin
    TFile.Copy(AFile, LDest + '.part', True);
    if not MoveFileEx(PChar(LDest + '.part'), PChar(LDest), MOVEFILE_REPLACE_EXISTING) then
      RaiseLastOSError;
  end;
end;

function TSCDeployStore.ReleaseFile(const AId, AVersion: string): string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.Combine(FRoot, 'releases'), AId), AVersion + '.json');
end;

function TSCDeployStore.ChannelFile(const AChannel: string): string;
begin
  Result := TPath.Combine(TPath.Combine(FRoot, 'channels'), AChannel.ToLower + '.json');
end;

procedure TSCDeployStore.Audit(const AAction, AChannel, ADetail, ABy: string);
begin
  var O := TJsonObject.Create;
  try
    O.S['at'] := NowIso;
    O.S['action'] := AAction;
    O.S['channel'] := AChannel;
    O.S['detail'] := ADetail;
    O.S['by'] := ABy;
    TFile.AppendAllText(TPath.Combine(FRoot, 'audit.jsonl'), O.ToJSON(True) + sLineBreak, TEncoding.UTF8);
  finally
    O.Free;
  end;
end;

procedure TSCDeployStore.Publish(const AComponent: TSCUpdateComponent; const ABy: string);
begin
  CheckName(SRes(@SDeployStore_02), AComponent.Id);
  CheckName(SRes(@SDeployStore_03), AComponent.Version);
  for var F in AComponent.Files do
  begin
    if not SCUpdateSafeRelPath(F.Path) then
      raise EDeployError.CreateFmt(SRes(@SDeployStore_04), [F.Path]);
    if not HasBlob(F.Sha256) then
      raise EDeployError.CreateFmt(SRes(@SDeployStore_05), [F.Path, F.Sha256]);
  end;

  TMonitor.Enter(FLock);
  try
    var LFile := ReleaseFile(AComponent.Id, AComponent.Version);
    if TFile.Exists(LFile) then
      raise EDeployError.CreateFmt(SRes(@SDeployStoreText1),
        [AComponent.Id, AComponent.Version]);
    CheckScreenClaims(AComponent);
    var M := TSCUpdateManifest.Create;
    try
      M.Add(AComponent);
      var LRoot := TJsonBaseObject.Parse(M.ToJson) as TJsonObject;
      try
        var R := LRoot.A['components'].O[0].Clone as TJsonObject;
        try
          R.S['publishedAt'] := NowIso;
          R.S['publishedBy'] := ABy;
          TDirectory.CreateDirectory(TPath.GetDirectoryName(LFile));
          WriteAtomic(LFile, R.ToJSON(False));
        finally
          R.Free;
        end;
      finally
        LRoot.Free;
      end;
    finally
      M.Free;
    end;
    Audit('publish', '', AComponent.Id + ' ' + AComponent.Version, ABy);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCDeployStore.LatestVersion(const AId: string): string;
begin
  Result := '';
  var LDir := TPath.Combine(TPath.Combine(FRoot, 'releases'), AId);
  if not TDirectory.Exists(LDir) then
    Exit;
  for var LFile in TDirectory.GetFiles(LDir, '*.json') do
  begin
    var LVer := TPath.GetFileNameWithoutExtension(LFile);
    if (Result = '') or (SCCompareVersions(LVer, Result) > 0) then
      Result := LVer;
  end;
end;

procedure TSCDeployStore.CheckScreenClaims(const AComponent: TSCUpdateComponent);
var
  LOther: TSCUpdateComponent;
begin
  if Length(AComponent.Screens) = 0 then
    Exit;
  for var LDir in TDirectory.GetDirectories(TPath.Combine(FRoot, 'releases')) do
  begin
    var LId := TPath.GetFileName(LDir);
    if SameText(LId, AComponent.Id) then
      Continue;
    var LVer := LatestVersion(LId);
    if (LVer = '') or not TryGetRelease(LId, LVer, LOther) then
      Continue;
    for var S in AComponent.Screens do
      if LOther.HasScreen(S.Code) then
        raise EDeployError.CreateFmt(SRes(@SDeployStore_10), [S.Code, LOther.Id, LOther.Version, AComponent.Id]);
  end;
end;

function TSCDeployStore.TryGetRelease(const AId, AVersion: string; out AComponent: TSCUpdateComponent): Boolean;
begin
  var LFile := ReleaseFile(AId, AVersion);
  if not TFile.Exists(LFile) then
    Exit(False);
  { 릴리스 파일은 구성요소 객체 하나 — 매니페스트로 감싸 같은 파서로 읽는다(검사도 같이). }
  var LWrap := '{"schema":"sc-manifest/1","components":[' + TFile.ReadAllText(LFile, TEncoding.UTF8) + ']}';
  var M := TSCUpdateManifest.Parse(LWrap);
  try
    Result := M.TryFind(AId, AComponent);
  finally
    M.Free;
  end;
end;

function TSCDeployStore.LoadChannel(const AChannel: string; out APrevious: TDictionary<string, string>): TDictionary<string, string>;
begin
  Result := TDictionary<string, string>.Create;
  APrevious := TDictionary<string, string>.Create;
  var LFile := ChannelFile(AChannel);
  if not TFile.Exists(LFile) then
    Exit;
  var LRoot := TJsonBaseObject.Parse(TFile.ReadAllText(LFile, TEncoding.UTF8)) as TJsonObject;
  try
    for var LPair in [TPair<string, TDictionary<string, string>>.Create('current', Result),
                      TPair<string, TDictionary<string, string>>.Create('previous', APrevious)] do
    begin
      if not LRoot.Contains(LPair.Key) then
        Continue;
      var O := LRoot.O[LPair.Key];
      for var I := 0 to O.Count - 1 do
        LPair.Value.AddOrSetValue(O.Names[I], O.S[O.Names[I]]);
    end;
  finally
    LRoot.Free;
  end;
end;

procedure TSCDeployStore.SaveChannel(const AChannel: string; ACurrent, APrevious: TDictionary<string, string>);
begin
  var O := TJsonObject.Create;
  try
    O.S['channel'] := AChannel;
    O.S['updatedAt'] := NowIso;
    var C := O.O['current'];
    for var LPair in ACurrent do
      C.S[LPair.Key] := LPair.Value;
    var P := O.O['previous'];
    if APrevious <> nil then
      for var LPair in APrevious do
        P.S[LPair.Key] := LPair.Value;
    WriteAtomic(ChannelFile(AChannel), O.ToJSON(False));
  finally
    O.Free;
  end;
end;

procedure TSCDeployStore.CheckConsistency(const AChannel: string; AState: TDictionary<string, string>);
var
  C: TSCUpdateComponent;
begin
  var LCore := '';
  AState.TryGetValue('core', LCore);
  var LCodes := TDictionary<string, string>.Create;
  try
    for var LPair in AState do
    begin
      if not TryGetRelease(LPair.Key, LPair.Value, C) then
        Continue;
      for var S in C.Screens do
      begin
        var LOwner: string;
        if LCodes.TryGetValue(S.Code, LOwner) then
          raise EDeployError.CreateFmt(SRes(@SDeployStore_11), [AChannel, S.Code, LOwner, C.Id]);
        LCodes.Add(S.Code, C.Id);
      end;
    end;
  finally
    LCodes.Free;
  end;
  for var LPair in AState do
  begin
    if not TryGetRelease(LPair.Key, LPair.Value, C) then
      raise EDeployError.CreateFmt(SRes(@SDeployStore_06), [LPair.Key, LPair.Value]);
    if SameText(C.Kind, 'biz') and (C.RequiresCore <> '') and (C.RequiresCore <> LCore) then
      raise EDeployError.CreateFmt(
        SRes(@SDeployStore_07),
        [AChannel, C.Id, C.Version, C.RequiresCore, LCore]);
  end;
end;

procedure TSCDeployStore.Promote(const AChannel: string; const AItems: array of TSCPromoteItem; const ABy: string);
var
  LPrev: TDictionary<string, string>;
begin
  CheckName(SRes(@SDeployStore_08), AChannel);
  if Length(AItems) = 0 then
    raise EDeployError.Create(SRes(@SDeployStore_09));
  TMonitor.Enter(FLock);
  try
    var LCur := LoadChannel(AChannel, LPrev);
    try
      var LNew := TDictionary<string, string>.Create(LCur);
      try
        var LDetail := '';
        for var It in AItems do
        begin
          LNew.AddOrSetValue(It.ComponentId, It.Version);
          LDetail := LDetail + Format('%s %s; ', [It.ComponentId, It.Version]);
        end;
        CheckConsistency(AChannel, LNew);   // 결과 상태 전체를 본다 — 통과하지 못하면 아무것도 바꾸지 않는다
        SaveChannel(AChannel, LNew, LCur);
        Audit('promote', AChannel, LDetail.Trim, ABy);
      finally
        LNew.Free;
      end;
    finally
      LCur.Free;
      LPrev.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TSCDeployStore.Rollback(const AChannel: string; const ABy: string);
var
  LPrev: TDictionary<string, string>;
begin
  TMonitor.Enter(FLock);
  try
    var LCur := LoadChannel(AChannel, LPrev);
    try
      if LPrev.Count = 0 then
        raise EDeployError.CreateFmt(SRes(@SDeployStoreText2), [AChannel]);
      CheckConsistency(AChannel, LPrev);
      SaveChannel(AChannel, LPrev, LCur);
      Audit('rollback', AChannel, '', ABy);
    finally
      LCur.Free;
      LPrev.Free;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TSCDeployStore.ChannelState(const AChannel: string): TArray<TPair<string, string>>;
var
  LPrev: TDictionary<string, string>;
begin
  var LCur := LoadChannel(AChannel, LPrev);
  try
    Result := LCur.ToArray;
  finally
    LCur.Free;
    LPrev.Free;
  end;
end;

function TSCDeployStore.BuildManifestJson(const AChannel, ASite: string): string;
var
  C: TSCUpdateComponent;
begin
  var M := TSCUpdateManifest.Create;
  try
    M.Channel := AChannel;
    M.Site := ASite;
    { 주의: issuedAt 은 「지금」이 아니라 채널이 마지막으로 바뀐 시각 — 바뀐 것이 없으면 매니페스트가 바이트 단위로 같아야
      ETag·304 가 듣는다(아침 로그인 집중 대응). }
    var LChFile := ChannelFile(AChannel);
    if TFile.Exists(LChFile) then
      M.IssuedAt := DateToISO8601(TFile.GetLastWriteTimeUtc(LChFile), True)
    else
      M.IssuedAt := '';
    var LState := ChannelState(AChannel);
    TArray.Sort<TPair<string, string>>(LState, TComparer<TPair<string, string>>.Construct(
      function(const A, B: TPair<string, string>): Integer
      begin
        Result := CompareText(A.Key, B.Key);
      end));
    for var LPair in LState do
      if TryGetRelease(LPair.Key, LPair.Value, C) then
        M.Add(C);
    Result := M.ToJson;
  finally
    M.Free;
  end;
end;

function TSCDeployStore.BuildSignedManifest(const AChannel, ASite: string; const APrivateKey: TBytes;
  const AKeyId: string): string;
begin
  Result := TSCManifestSigner.Sign(BuildManifestJson(AChannel, ASite), APrivateKey, AKeyId);
end;

end.
