/// <summary>
///   GitHub Releases 최신 버전 조회 + 현재 버전 비교.
///   `help.check_update` 명령과 (추후) 시작 시 자동 체크에서 사용.
///   엔드포인트: `https://api.github.com/repos/OWNER/REPO/releases/latest` (GET)
///   User-Agent 헤더 필수 (GitHub 정책).
/// </summary>
unit SCUpdateCheck;

interface

type
  /// <summary>릴리스에 붙은 다운로드 자산 하나.</summary>
  TSCUpdateAsset = record
    Name: string;       { 파일 이름 (예: DataChat-Pro-0.55-setup.exe) }
    DownloadUrl: string;{ Browser download URL }
    Size: Int64;        { 바이트 }
    ContentType: string;
  end;

  /// <summary>업데이트 확인 결과. 실패해도 예외 없이 Ok=False 로 돌아온다.</summary>
  TSCUpdateInfo = record
    Ok: Boolean;             { API 호출 성공? }
    HasUpdate: Boolean;      { 최신 > 현재? }
    Current: string;         { 1.2.3 형식 — GetAppVersion에서 뒤 4번째 자리 제거 }
    Latest: string;          { 1.2.4 형식 — tag_name에서 v 접두어 제거 }
    ReleaseUrl: string;      { GitHub html_url }
    ReleaseNotes: string;    { body (요약) }
    ErrorMsg: string;        { Ok=False일 때 원인 }
    Assets: TArray<TSCUpdateAsset>; { 다운로드 가능 자산 목록 (Phase 1) }
  end;

  TSCDownloadProgress = reference to procedure(ABytesReceived, ATotalBytes: Int64);

  /// <summary>GitHub 릴리스로 업데이트 여부를 확인하고 자산을 내려받는다.</summary>
  TSCUpdateCheck = class
  strict private
    class function NormalizeVersion(const AVer: string): string; static;
    class function CompareSemver(const ALeft, ARight: string): Integer; static;
  public
    /// <summary>
    ///   GitHub Releases API 호출 + 현재 버전 비교.
    ///   네트워크 실패/파싱 실패는 `Ok=False`로 돌아감 — 예외 안 던짐.
    /// </summary>
    /// <param name="AOwner">저장소 소유자.</param>
    /// <param name="ARepo">저장소 이름. <b>비우면 <c>TSCGlobal.Path.AppName</c> 의 소문자</b>.</param>
    /// <remarks>
    ///   주의: 기본 저장소는 앱 이름에서 딴다(한 앱의 저장소를 박지 않는다) —
    ///   <c>AppName</c> 이 'DataChat' 인 앱은 같은 저장소를 본다. 저장소 이름이 앱 이름과
    ///   다르면 <b>명시해서 넘긴다</b>.
    /// </remarks>
    class function CheckLatest(const AOwner: string = 'civilian7'; const ARepo: string = ''): TSCUpdateInfo; static;

    /// <summary>
    ///   버전 비교만 필요할 때 (단위 테스트용).
    ///   반환: &lt;0 (Left가 낮음), 0 (동일), &gt;0 (Left가 높음)
    /// </summary>
    class function Compare(const ALeft, ARight: string): Integer; static;

    /// <summary>
    ///   특정 태그의 릴리즈를 조회(에셋 목록 포함). 버전 비교는 하지 않는다.
    ///   대용량 에셋(모델 등) 고정 태그 호스팅에 사용. 실패 시 Ok=False.
    /// </summary>
    class function CheckLatestByTag(const AOwner, ARepo, ATag: string): TSCUpdateInfo; static;

    /// <summary>
    ///   한 저장소에 <b>여러 제품의 릴리스</b>가 섞여 있을 때, 태그가 <c>ATagPrefix</c> 로 시작하는
    ///   릴리스 중 판번호가 가장 높은 것을 찾아 현재 판과 비교한다.
    /// </summary>
    /// <param name="AOwner">저장소 소유자.</param>
    /// <param name="ARepo">저장소 이름.</param>
    /// <param name="ATagPrefix">제품 태그 접두어(예: <c>markdown-editor-v</c>). 판번호는 그 뒤에서 읽는다.</param>
    /// <param name="ACurrentVersion">비교 기준. 비면 현재 실행 파일의 판번호를 쓴다.</param>
    /// <returns>조회 결과. 네트워크·파싱 실패는 <c>Ok=False</c> 로 돌아오고 예외를 던지지 않는다.</returns>
    /// <remarks>
    ///   주의: <c>releases/latest</c> 를 쓰지 않는다 — 그것은 저장소 <b>전체</b>의 마지막 릴리스라, 다른 제품을
    ///   내는 순간 이 제품의 「최신」이 그 제품의 판번호가 된다.
    ///   <para>주의: 초안(draft)·시험판(prerelease)은 고르지 않는다. 최근 100개만 본다(API 한 쪽).</para>
    ///   <para>주의: 맞는 태그가 하나도 없으면 <c>Ok=False</c> — 「최신입니다」라고 말하면 거짓이 된다.</para>
    /// </remarks>
    class function CheckLatestTagged(const AOwner, ARepo, ATagPrefix: string;
      const ACurrentVersion: string = ''): TSCUpdateInfo; static;

    /// <summary>
    ///   <b>우리 서버</b>의 매니페스트(JSON)로 최신 버전을 확인한다. GitHub 을 쓰지 않는다.
    /// </summary>
    /// <param name="AUrl">매니페스트 주소. <b>비면 아무것도 하지 않고</b> <c>Ok=False</c>.</param>
    /// <param name="ACurrentVersion">비교 기준. 비면 현재 실행 파일의 판번호를 쓴다.</param>
    /// <returns>조회 결과. 네트워크·파싱 실패는 <c>Ok=False</c> 로 돌아오고 예외를 던지지 않는다.</returns>
    /// <remarks>
    ///   주의: <b>공개 GitHub 릴리스로는 유료 제품을 배포할 수 없다</b> — 받는 주소가 곧 공개다.
    ///   그래서 자기 서버에 둔 매니페스트를 읽는 길을 따로 둔다.
    ///   <para>매니페스트는 평평한 객체 하나다. <c>version</c> 만 필수:</para>
    ///   <code>
    ///   { "version": "1.2.4",
    ///     "url":     "https://example.com/download",
    ///     "notes":   "무엇이 바뀌었는지",
    ///     "assets":  [ { "name": "setup.exe", "url": "...", "size": 123, "sha256": "..." } ] }
    ///   </code>
    ///   주의: <c>assets</c> 의 열쇠 이름이 GitHub 판과 <b>다르다</b>(<c>browser_download_url</c> 이
    ///   아니라 <c>url</c>) — 우리 형식이라 굳이 남의 이름을 따를 이유가 없고, 섞여 들어오면
    ///   <b>조용히 빈 주소</b>가 되는 편이 낫다(엉뚱한 것을 받는 것보다).
    /// </remarks>
    class function CheckManifest(const AUrl: string; const ACurrentVersion: string = ''): TSCUpdateInfo; static;

    /// <summary>
    ///   주어진 URL 본문에서 첫 hex64 SHA256 을 추출(소문자). 실패 시 빈 문자열.
    /// </summary>
    class function FetchSha256Text(const AUrl: string): string; static;

    /// <summary>
    ///   릴리즈 자산을 임시 디렉토리로 다운로드.
    ///   AAsset.DownloadUrl 에서 받아 ADestPath 에 저장. AOnProgress 가 nil 이 아니면
    ///   진행률 콜백 호출. 완료 시 True, 실패 시 False + AErrorMsg.
    /// </summary>
    class function DownloadAsset(const AAsset: TSCUpdateAsset; const ADestPath: string; AOnProgress: TSCDownloadProgress; out AErrorMsg: string): Boolean; static;

    /// <summary>
    ///   다운로드 받은 파일의 SHA256 hex digest 를 계산.
    /// </summary>
    class function ComputeFileSha256(const AFilePath: string): string; static;
    /// <summary>
    ///   릴리즈 노트(body) 또는 별도 .sha256 자산에서 기대 해시를 추출 후 비교.
    ///   1) AAssets 에서 'AInstaller.sha256' 또는 'SHA256SUMS' 자산 본문 다운로드 시도.
    ///   2) 실패 시 ANotes 본문에서 'AInstaller.Name' 와 같은 라인의 hex64 추출.
    ///   둘 다 못 찾으면 빈 문자열 — 호출자가 검증 skip 또는 경고 표시.
    /// </summary>
    class function FindExpectedSha256(const AInstaller: TSCUpdateAsset; const AAssets: TArray<TSCUpdateAsset>; const ANotes: string): string; static;
    /// <summary>
    ///   다운로드 + SHA256 비교 + (성공 시) silent 설치. 한 번에 처리.
    ///   AExpectedSha256 가 빈 문자열이면 검증 skip.
    /// </summary>
    class function DownloadVerifyAndLaunch(const AAsset: TSCUpdateAsset; const AExpectedSha256, ADestPath: string; AOnProgress: TSCDownloadProgress; out AErrorMsg: string): Boolean; static;

    /// <summary>
    ///   다운로드 받은 인스톨러를 silent 모드로 실행 후 현재 프로세스 종료.
    ///   Inno Setup: /SILENT /SUPPRESSMSGBOXES /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS.
    ///   호출자는 호출 직전에 워크스페이스 저장 등 마무리 필요. AExitCode 0 = 성공.
    /// </summary>
    class function LaunchInstallerAndExit(const AInstallerPath: string; out AErrorMsg: string): Boolean; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Hash,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  Winapi.Windows,
  SCHttp.Client,
  {$IFDEF FPC}UI.Forms{$ELSE}Vcl.Forms{$ENDIF},
  SCHttp.Api,
  SCJson,
  SCGlobal,
  SCJsonHelpers,
  SCUtils;
{$ENDREGION}

const
  ACCEPT_HEADER = 'Accept: application/vnd.github+json';

  // 멈춘 CDN 연결이 무한 대기하지 않도록 상한 — 연결 15초, 응답 60초.
  CONNECT_TIMEOUT_MS = 15000;
  RECV_TIMEOUT_MS = 60000;

// 주의: <b>RTL 의 System.Net.HttpClient 를 쓰지 않는다</b> — 우리 SCHttp 로 받는다.
//
// 그것을 uses 하면 RTL 의 Winapi.WinHTTP 가 딸려 오는데, 그 C++ 헤더가
// Winapi.WinInet(거의 모든 패키지가 문다)과 함께 실리면 URL_COMPONENTS ·
// HTTP_VERSION_INFO · INTERNET_SCHEME 이 서로 다른 타입으로 두 번 정의되어
// FBNet.Client 패키지의 C++ 헤더 전체가 컴파일되지 않았다.

/// <summary>URL 하나를 본문 문자열로 받아 온다. 실패하거나 200 이 아니면 빈 문자열.</summary>
/// <remarks>
///   주의: <b>예외를 삼킨다</b> — 해시 목록을 못 받아도 업데이트 확인 자체는 계속되어야 하고,
///   빈 문자열이 "없음"을 뜻하도록 호출부가 짜여 있다.
/// </remarks>
function FetchBodyText(const AUrl: string): string;
begin
  Result := '';

  try
    var LClient := TSCHttpClient.New;
    LClient.SetUserAgent('SCUpdateCheck');
    LClient.SetTimeouts(CONNECT_TIMEOUT_MS, 0, RECV_TIMEOUT_MS);

    var LResp := LClient.Get(AUrl);
    if (LResp <> nil) and (LResp.StatusCode = 200) then
    begin
      Result := LResp.Body;
    end;
  except
    // 위 remarks 참조 — 못 받은 것은 빈 문자열로 알린다.
  end;
end;

/// <summary>GitHub API 가 요구하는 User-Agent 헤더 줄. 앱 이름에서 딴다.</summary>
/// <remarks>
///   주의: 한 앱의 이름을 박지 않고 앱 이름에서 딴다. 헤더 값에 공백이
///   있으면 토큰이 끊기므로 걷어낸다.
/// </remarks>
function UserAgentHeader: string;
begin
  var LName := StringReplace(TSCGlobal.Path.AppName, ' ', '', [rfReplaceAll]);
  if LName = '' then
  begin
    LName := SC_FALLBACK_APP_NAME;
  end;

  Result := 'User-Agent: ' + LName + '-update-check';
end;

{ ---- 버전 비교 ---- }

{$REGION 'TSCUpdateCheck'}
class function TSCUpdateCheck.NormalizeVersion(const AVer: string): string;
var
  LParts: TArray<string>;
begin
  Result := Trim(AVer);

  { `v0.20.5`, `V 0.20.5` 등 접두어 제거 }
  if (Length(Result) > 1) and ((Result[1] = 'v') or (Result[1] = 'V')) then
    Result := Trim(Copy(Result, 2, MaxInt));

  { 안전상 4 자리까지 허용 (`0.20.5.0`)은 그대로 — CompareSemver가 처리 }
  if Result = '' then
  begin
    Exit;
  end;

  { 앞쪽 숫자 부분만 추출 — `-beta`, `+build` suffix 제거 }
  var LBase := '';
  for var I := 1 to Length(Result) do
  begin
    if (Result[I] = '.') or (Result[I] >= '0') and (Result[I] <= '9') then
      LBase := LBase + Result[I]
    else
      Break;
  end;
  Result := LBase;

  { 꼬리 `.0` 제거는 하지 않음 — CompareSemver가 길이 다름을 허용 }

  { 빈 조각 보정 예: `1..2` → `1.0.2` }
  LParts := Result.Split(['.']);
  for var I := 0 to High(LParts) do
    if LParts[I] = '' then
    begin
      LParts[I] := '0';
    end;

  Result := string.Join('.', LParts);
end;

class function TSCUpdateCheck.CompareSemver(const ALeft, ARight: string): Integer;
var
  LL: TArray<string>;
  LR: TArray<string>;
  LMax: Integer;
  LLVal: Integer;
  LRVal: Integer;
begin
  LL := NormalizeVersion(ALeft).Split(['.']);
  LR := NormalizeVersion(ARight).Split(['.']);

  LMax := Length(LL);
  if Length(LR) > LMax then
  begin
    LMax := Length(LR);
  end;

  for var I := 0 to LMax - 1 do
  begin
    LLVal := 0;
    LRVal := 0;
    if I < Length(LL) then
    begin
      LLVal := StrToIntDef(LL[I], 0);
    end;

    if I < Length(LR) then
    begin
      LRVal := StrToIntDef(LR[I], 0);
    end;

    if LLVal <> LRVal then
    begin
      Exit(LLVal - LRVal);
    end;

  end;
  Result := 0;
end;

class function TSCUpdateCheck.Compare(const ALeft, ARight: string): Integer;
begin
  Result := CompareSemver(ALeft, ARight);
end;

{ ---- GitHub API 호출 ---- }

class function TSCUpdateCheck.CheckLatest(const AOwner, ARepo: string): TSCUpdateInfo;
var
  LUrl: string;
  LHeaders: string;
  LStatus: Integer;
  LOutBody: PWideChar;
  LOutHeaders: PWideChar;
  LOutLen: Integer;
  LJson: TJsonObject;
  LResponse: string;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Current := GetAppVersion;

  var LRepo := ARepo;
  if LRepo = '' then
  begin
    LRepo := LowerCase(TSCGlobal.Path.AppName);
  end;

  LUrl := Format('https://api.github.com/repos/%s/%s/releases/latest',
    [AOwner, LRepo]);
  LHeaders := UserAgentHeader + #13#10 + ACCEPT_HEADER;

  LOutBody := nil;
  LOutHeaders := nil;
  LOutLen := 0;

  try
    LStatus := SCHTTP_RequestSync('GET', PWideChar(LUrl),
      PWideChar(LHeaders), nil,
      @LOutBody, @LOutLen, @LOutHeaders);
  except
    on E: Exception do
    begin
      Result.ErrorMsg := 'Network: ' + E.Message;
      Exit;
    end;
  end;

  try
    if (LStatus = 0) or (LOutBody = nil) then
    begin
      Result.ErrorMsg := Format('HTTP request failed (status=%d)', [LStatus]);
      Exit;
    end;

    if LStatus = 404 then
    begin
      Result.ErrorMsg := 'No releases published yet (404)';
      Exit;
    end;

    if (LStatus < 200) or (LStatus >= 300) then
    begin
      Result.ErrorMsg := Format('HTTP %d', [LStatus]);
      Exit;
    end;

    LResponse := string(LOutBody);
  finally
    if LOutBody <> nil then
    begin
      SCHTTP_Free(LOutBody);
    end;

    if LOutHeaders <> nil then
    begin
      SCHTTP_Free(LOutHeaders);
    end;

  end;

  try
    LJson := TJsonObject.Parse(LResponse) as TJsonObject;
    try
      Result.Latest := NormalizeVersion(LJson.S['tag_name']);
      Result.ReleaseUrl := LJson.S['html_url'];
      Result.ReleaseNotes := LJson.S['body'];
      Result.Ok := Result.Latest <> '';
      if Result.Ok then
        Result.HasUpdate := CompareSemver(Result.Latest, Result.Current) > 0;

      { assets 배열 파싱 }
      if LJson.Contains('assets') then
      begin
        var LAssets := LJson.A['assets'];
        SetLength(Result.Assets, LAssets.Count);
        for var I := 0 to LAssets.Count - 1 do
        begin
          var LA := LAssets.O[I];
          Result.Assets[I].Name := LA.S['name'];
          Result.Assets[I].DownloadUrl := LA.S['browser_download_url'];
          Result.Assets[I].Size := LA.L['size'];
          Result.Assets[I].ContentType := LA.S['content_type'];
        end;
      end;
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
    begin
      Result.Ok := False;
      Result.ErrorMsg := 'JSON parse: ' + E.Message;
    end;
  end;
end;

class function TSCUpdateCheck.CheckLatestByTag(const AOwner, ARepo, ATag: string): TSCUpdateInfo;
var
  LUrl: string;
  LHeaders: string;
  LStatus: Integer;
  LOutBody: PWideChar;
  LOutHeaders: PWideChar;
  LOutLen: Integer;
  LJson: TJsonObject;
  LResponse: string;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Current := GetAppVersion;

  LUrl := Format('https://api.github.com/repos/%s/%s/releases/tags/%s',
    [AOwner, ARepo, ATag]);
  LHeaders := UserAgentHeader + #13#10 + ACCEPT_HEADER;

  LOutBody := nil;
  LOutHeaders := nil;
  LOutLen := 0;

  try
    LStatus := SCHTTP_RequestSync('GET', PWideChar(LUrl),
      PWideChar(LHeaders), nil,
      @LOutBody, @LOutLen, @LOutHeaders);
  except
    on E: Exception do
    begin
      Result.ErrorMsg := 'Network: ' + E.Message;
      Exit;
    end;
  end;

  try
    if (LStatus < 200) or (LStatus >= 300) or (LOutBody = nil) then
    begin
      Result.ErrorMsg := Format('HTTP %d', [LStatus]);
      Exit;
    end;

    LResponse := string(LOutBody);
  finally
    if LOutBody <> nil then
    begin
      SCHTTP_Free(LOutBody);
    end;

    if LOutHeaders <> nil then
    begin
      SCHTTP_Free(LOutHeaders);
    end;

  end;

  try
    LJson := TJsonObject.Parse(LResponse) as TJsonObject;
    try
      Result.Ok := True;
      Result.ReleaseUrl := LJson.S['html_url'];
      Result.ReleaseNotes := LJson.S['body'];

      if LJson.Contains('assets') then
      begin
        var LAssets := LJson.A['assets'];
        SetLength(Result.Assets, LAssets.Count);
        for var I := 0 to LAssets.Count - 1 do
        begin
          var LA := LAssets.O[I];
          Result.Assets[I].Name := LA.S['name'];
          Result.Assets[I].DownloadUrl := LA.S['browser_download_url'];
          Result.Assets[I].Size := LA.L['size'];
          Result.Assets[I].ContentType := LA.S['content_type'];
        end;
      end;
    finally
      LJson.Free;
    end;
  except
    on E: Exception do
    begin
      Result.Ok := False;
      Result.ErrorMsg := 'JSON parse: ' + E.Message;
    end;
  end;
end;

class function TSCUpdateCheck.CheckLatestTagged(const AOwner, ARepo, ATagPrefix: string;
  const ACurrentVersion: string): TSCUpdateInfo;
begin
  FillChar(Result, SizeOf(Result), 0);

  if ACurrentVersion <> '' then
  begin
    Result.Current := NormalizeVersion(ACurrentVersion);
  end
  else
  begin
    Result.Current := GetAppVersion;
  end;

  var LBody := FetchBodyText(Format('https://api.github.com/repos/%s/%s/releases?per_page=100',
    [AOwner, ARepo]));
  if LBody = '' then
  begin
    Result.ErrorMsg := 'Release list not received';

    Exit;
  end;

  { 주의: 밖에서 온 문자열이다 — 프록시가 로그인 페이지를 돌려주면 배열이 아니다. 예외 아닌 정상 경로. }
  var LReleases := TSCJsonHelper.TryParseArr(LBody);
  if not Assigned(LReleases) then
  begin
    Result.ErrorMsg := 'Release list is not a JSON array';

    Exit;
  end;

  try
    var LBest: TJsonObject := nil;
    var LBestVersion := '';

    for var I := 0 to LReleases.Count - 1 do
    begin
      var LRel := LReleases.O[I];
      var LTag := LRel.S['tag_name'];

      if LRel.B['draft'] or LRel.B['prerelease'] or not StartsText(ATagPrefix, LTag) then
      begin
        Continue;
      end;

      var LVersion := NormalizeVersion(Copy(LTag, Length(ATagPrefix) + 1, MaxInt));
      if LVersion = '' then
      begin
        Continue;
      end;

      if (LBest = nil) or (CompareSemver(LVersion, LBestVersion) > 0) then
      begin
        LBest := LRel;
        LBestVersion := LVersion;
      end;
    end;

    if LBest = nil then
    begin
      Result.ErrorMsg := Format('No release tagged "%s*"', [ATagPrefix]);

      Exit;
    end;

    Result.Ok := True;
    Result.Latest := LBestVersion;
    Result.HasUpdate := CompareSemver(Result.Latest, Result.Current) > 0;
    Result.ReleaseUrl := LBest.S['html_url'];
    Result.ReleaseNotes := LBest.S['body'];

    if LBest.Contains('assets') then
    begin
      var LAssets := LBest.A['assets'];
      SetLength(Result.Assets, LAssets.Count);

      for var I := 0 to LAssets.Count - 1 do
      begin
        var LA := LAssets.O[I];
        Result.Assets[I].Name := LA.S['name'];
        Result.Assets[I].DownloadUrl := LA.S['browser_download_url'];
        Result.Assets[I].Size := LA.L['size'];
        Result.Assets[I].ContentType := LA.S['content_type'];
      end;
    end;
  finally
    LReleases.Free;
  end;
end;

class function TSCUpdateCheck.CheckManifest(const AUrl: string;
  const ACurrentVersion: string): TSCUpdateInfo;
begin
  FillChar(Result, SizeOf(Result), 0);

  if ACurrentVersion <> '' then
  begin
    Result.Current := NormalizeVersion(ACurrentVersion);
  end
  else
  begin
    Result.Current := GetAppVersion;
  end;

  { 주의: 주소가 비면 <b>소켓을 열지 않는다</b>. 망분리 배포는 이 값을 비워 두고, 보안 심사에서
    「업데이트 확인이 통신하지 않음」을 이 한 줄로 보인다. }
  if AUrl = '' then
  begin
    Result.ErrorMsg := '업데이트 확인 주소가 지정되지 않았습니다.';

    Exit;
  end;

  var LBody := FetchBodyText(AUrl);
  if LBody = '' then
  begin
    Result.ErrorMsg := '업데이트 정보를 받지 못했습니다.';

    Exit;
  end;

  { 주의: 파싱 실패는 예외가 아니라 정상 경로다 — 밖에서 온 문자열이고, 프록시가 로그인
    페이지를 대신 돌려주는 일이 흔하다. }
  var LJson := TSCJsonHelper.TryParseObj(LBody);
  if not Assigned(LJson) then
  begin
    Result.ErrorMsg := '업데이트 정보를 읽을 수 없습니다.';

    Exit;
  end;

  try
    Result.Latest := NormalizeVersion(LJson.Str('version', ''));
    Result.ReleaseUrl := LJson.Str('url', '');
    Result.ReleaseNotes := LJson.Str('notes', '');

    if Result.Latest = '' then
    begin
      Result.ErrorMsg := '업데이트 정보에 버전이 없습니다.';

      Exit;
    end;

    Result.Ok := True;
    Result.HasUpdate := CompareSemver(Result.Latest, Result.Current) > 0;

    { 주의: <c>Contains</c> 로 먼저 묻는다 — <c>A[]</c> 는 없는 키를 <b>만들어 붙인다</b>. }
    if LJson.Contains('assets') then
    begin
      var LAssets := LJson.A['assets'];
      SetLength(Result.Assets, LAssets.Count);
      for var I := 0 to LAssets.Count - 1 do
      begin
        var LItem := LAssets.O[I];
        Result.Assets[I].Name := LItem.Str('name', '');
        Result.Assets[I].DownloadUrl := LItem.Str('url', '');
        Result.Assets[I].Size := LItem.Int('size', 0);
        Result.Assets[I].ContentType := LItem.Str('contentType', '');
      end;
    end;
  finally
    LJson.Free;
  end;
end;

class function TSCUpdateCheck.FetchSha256Text(const AUrl: string): string;
var
  LBody: string;
  LMatch: TMatch;
begin
  Result := '';
  LBody := FetchBodyText(AUrl);

  LMatch := TRegEx.&Match(LBody, '[A-Fa-f0-9]{64}');
  if LMatch.Success then
    Result := LowerCase(LMatch.Value);
end;

{ ---- 다운로드 ---- }

{$ENDREGION}

{$REGION 'TSCUpdateCheck'}
class function TSCUpdateCheck.DownloadAsset(const AAsset: TSCUpdateAsset;
  const ADestPath: string; AOnProgress: TSCDownloadProgress;
  out AErrorMsg: string): Boolean;
var
  LProgress: TSCDownloadProgress;   // 클로저가 캡처하므로 var 블록에 둔다
begin
  LProgress := AOnProgress;
  Result := False;
  AErrorMsg := '';
  if AAsset.DownloadUrl = '' then
  begin
    AErrorMsg := 'Asset has no download URL';
    Exit;
  end;
  try
    ForceDirectories(ExtractFilePath(ADestPath));
  except
    on E: Exception do
    begin
      AErrorMsg := 'Cannot create directory: ' + E.Message;
      Exit;
    end;
  end;

  try
    var LClient := TSCHttpClient.New;
    LClient.SetUserAgent('SCUpdateCheck');
    LClient.SetTimeouts(CONNECT_TIMEOUT_MS, 0, RECV_TIMEOUT_MS);

    Result := LClient.Download(AAsset.DownloadUrl, ADestPath,
      procedure (AReceived, ATotal: Int64)
      begin
        if Assigned(LProgress) then
        begin
          LProgress(AReceived, ATotal);
        end;
      end);

    if not Result then
    begin
      { 주의: HTTP 상태 코드는 더 이상 실을 수 없다 — SCHttp 의 Download 는 성공 여부만
        돌려준다. 사유에 URL 을 넣어 어느 자산이 실패했는지는 알 수 있게 한다. }
      AErrorMsg := 'Download failed: ' + AAsset.DownloadUrl;
    end;
  except
    on E: Exception do
    begin
      AErrorMsg := 'Download failed: ' + E.Message;
    end;
  end;

  if not Result then
  begin
    try
      if TFile.Exists(ADestPath) then
      begin
        TFile.Delete(ADestPath);
      end;

    except
    end;
  end;
end;

class function TSCUpdateCheck.ComputeFileSha256(const AFilePath: string): string;
var
  LStream: TFileStream;
  LHash: THashSHA2;
  LBuf: TBytes;
  LRead: Integer;
begin
  Result := '';
  if not TFile.Exists(AFilePath) then
  begin
    Exit;
  end;

  LStream := TFileStream.Create(AFilePath, fmOpenRead or fmShareDenyNone);
  try
    LHash := THashSHA2.Create(SHA256);
    SetLength(LBuf, 64 * 1024);
    repeat
      LRead := LStream.Read(LBuf[0], Length(LBuf));
      if LRead > 0 then
        LHash.Update(LBuf, LRead);
    until LRead <= 0;
    Result := LowerCase(LHash.HashAsString);
  finally
    LStream.Free;
  end;
end;

class function TSCUpdateCheck.FindExpectedSha256(const AInstaller: TSCUpdateAsset;
  const AAssets: TArray<TSCUpdateAsset>; const ANotes: string): string;
var
  LBody: string;
  LRegex: TRegEx;
  LMatch: TMatch;
begin
  Result := '';

  { 1) <name>.sha256 또는 SHA256SUMS 자산 다운로드 후 hex64 hash 추출. }
  for var LA in AAssets do
  begin
    if SameText(LA.Name, AInstaller.Name + '.sha256') or
       SameText(LA.Name, 'SHA256SUMS') or SameText(LA.Name, 'sha256sums.txt') then
    begin
      LBody := FetchBodyText(LA.DownloadUrl);
      LRegex := TRegEx.Create('([A-Fa-f0-9]{64})');
      LMatch := LRegex.&Match(LBody);
      while LMatch.Success do
      begin
        { SHA256SUMS 형식 — 한 줄에 hash + 공백 + 파일명. 파일명 매칭으로 한정. }
        if (Pos(AInstaller.Name, LBody) = 0) or
           (Pos(LMatch.Value + ' ', LBody) > 0) and
           (Pos(AInstaller.Name, Copy(LBody, Pos(LMatch.Value, LBody), 200)) > 0) then
        begin
          Exit(LowerCase(LMatch.Value));
        end;
        LMatch := LMatch.NextMatch;
      end;
      if LBody <> '' then
      begin
        { 단일 파일 .sha256 — 첫 64자 hex 만 사용. }
        LMatch := TRegEx.&Match(LBody, '[A-Fa-f0-9]{64}');
        if LMatch.Success then
          Exit(LowerCase(LMatch.Value));
      end;
    end;
  end;

  { 2) 릴리즈 노트 본문에서 파일명과 동반된 hex64 검색. }
  if ANotes <> '' then
  begin
    LRegex := TRegEx.Create('([A-Fa-f0-9]{64})');
    LMatch := LRegex.&Match(ANotes);
    while LMatch.Success do
    begin
      if Pos(AInstaller.Name, ANotes) > 0 then
        Exit(LowerCase(LMatch.Value));
      LMatch := LMatch.NextMatch;
    end;
  end;
end;

class function TSCUpdateCheck.DownloadVerifyAndLaunch(
  const AAsset: TSCUpdateAsset;
  const AExpectedSha256, ADestPath: string;
  AOnProgress: TSCDownloadProgress;
  out AErrorMsg: string): Boolean;
var
  LActual: string;
begin
  Result := DownloadAsset(AAsset, ADestPath, AOnProgress, AErrorMsg);
  if not Result then
  begin
    Exit;
  end;

  if AExpectedSha256 <> '' then
  begin
    LActual := ComputeFileSha256(ADestPath);
    if not SameText(LActual, AExpectedSha256) then
    begin
      AErrorMsg := Format(
        'SHA256 mismatch — expected %s, got %s. Downloaded file deleted.',
        [AExpectedSha256, LActual]);
      try
        if TFile.Exists(ADestPath) then
        begin
          TFile.Delete(ADestPath);
        end;

      except
      end;
      Exit(False);
    end;
  end;

  Result := LaunchInstallerAndExit(ADestPath, AErrorMsg);
end;

class function TSCUpdateCheck.LaunchInstallerAndExit(
  const AInstallerPath: string; out AErrorMsg: string): Boolean;
var
  LExec: TSCShellExecuteResult;
begin
  Result := False;
  AErrorMsg := '';
  if not TFile.Exists(AInstallerPath) then
  begin
    AErrorMsg := 'Installer not found: ' + AInstallerPath;
    Exit;
  end;
  { Inno Setup silent flags. /CLOSEAPPLICATIONS 가 자식 DataChat 종료를 처리.
    /RESTARTAPPLICATIONS 로 설치 후 재실행. }
  if not SCUtils.SCShellExecute(AInstallerPath, LExec,
    '/SILENT /SUPPRESSMSGBOXES /CLOSEAPPLICATIONS /RESTARTAPPLICATIONS') then
  begin
    AErrorMsg := Format('ShellExecute failed (code=%d)', [LExec.Code]);
    Exit;
  end;
  Result := True;
  { 자식 인스톨러가 부모 종료를 처리하지만 명시적으로 Application.Terminate. }
  if Application <> nil then
    Application.Terminate;
end;

{$ENDREGION}

end.
