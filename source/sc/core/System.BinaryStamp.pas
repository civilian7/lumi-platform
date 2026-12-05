/// <summary>
///   BPL 바이너리 지문 — 화면·확장 BPL 이 <b>지금 실린 라이브러리와 같은 빌드</b>로 지어졌는지 싣기 전에 본다.
/// </summary>
/// <remarks>
///   <para>델파이 패키지는 이진 호환이 깨지기 쉽다. 라이브러리 클래스에 필드나 인터페이스 하나가 늘면 인스턴스 배치가
///   바뀌는데, 옛 라이브러리로 지은 BPL 은 옛 배치대로 필드를 읽고 써 실행 중에 AV 가 난다. 컴파일러도 <c>LoadPackage</c>
///   도 이것을 잡지 못한다.</para>
///   <para>그래서 BPL 을 지을 때 그것이 무는 라이브러리 BPL 마다 지문(SHA-256 앞 16자)을 적어 두고
///   (<c>FBCore=1a2b…;FBControls=3c4d…</c>), 싣는 쪽이 자기가 쓰는 같은 이름의 BPL 지문과 대조한다. 하나라도 다르면
///   싣지 않는다. 지문은 매니페스트의 <c>interfaceHash</c> 칸에 담는다.</para>
///   <para>주의: 구현만 바뀐 라이브러리 빌드에도 지문이 바뀐다 — 라이브러리를 다시 지으면 화면·확장 BPL 도 다시 지어
///   게시한다. 안전한 쪽을 고른 것이다(어디가 바뀌었는지 이진으로는 가릴 수 없다).</para>
/// </remarks>
unit System.BinaryStamp;

interface

/// <summary>
///   지문 문자열을 대조한다. <c>이름=지문</c> 꼴이 아니면(옛 매니페스트·빈 값) 대조하지 않고 True.
/// </summary>
/// <param name="AStamp">빌드가 적은 지문(<c>FBCore=1a2b…;FBControls=3c4d…</c>).</param>
/// <param name="AMismatch">다른 것 또는 찾지 못한 것(<c>FBControls</c> 처럼 이름). 맞으면 빈 문자열.</param>
/// <returns>모두 같으면 True.</returns>
/// <remarks>
///   주의: 대조할 파일은 앱이 실제로 실을 것이다 — 이미 실린 모듈이면 그 파일, 아니면 DLL 검색 경로(실행 파일 폴더·PATH)에서
///   처음 찾은 것. 파일마다 해시는 한 번만 잰다(경로·수정 시각이 같으면 다시 쓴다).
/// </remarks>
function SCBinaryStampCheck(const AStamp: string; out AMismatch: string): Boolean;

/// <summary>파일 하나의 지문(SHA-256 앞 16자, 소문자). 파일이 없으면 빈 문자열.</summary>
function SCBinaryFingerprint(const AFileName: string): string;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.SyncObjs,
  System.Generics.Collections;
{$ENDREGION}

const
  FINGERPRINT_LEN = 16;

type
  TCached = record
    Stamp: TDateTime;
    Fingerprint: string;
  end;

var
  GLock: TCriticalSection = nil;
  GCache: TDictionary<string, TCached> = nil;

function SCBinaryFingerprint(const AFileName: string): string;
begin
  Result := '';
  if (AFileName = '') or not TFile.Exists(AFileName) then
  begin
    Exit;
  end;

  var LKey := AnsiLowerCase(AFileName);
  var LTime := TFile.GetLastWriteTimeUtc(AFileName);
  GLock.Enter;
  try
    var LCached: TCached;
    if GCache.TryGetValue(LKey, LCached) and (LCached.Stamp = LTime) then
    begin
      Exit(LCached.Fingerprint);
    end;
  finally
    GLock.Leave;
  end;

  Result := Copy(THashSHA2.GetHashStringFromFile(AFileName, THashSHA2.TSHA2Version.SHA256).ToLower, 1, FINGERPRINT_LEN);
  GLock.Enter;
  try
    var LEntry: TCached;
    LEntry.Stamp := LTime;
    LEntry.Fingerprint := Result;
    GCache.AddOrSetValue(LKey, LEntry);
  finally
    GLock.Leave;
  end;
end;

{ 그 패키지를 실으면 쓰일 파일 — 이미 실렸으면 그 모듈, 아니면 DLL 검색 경로에서 처음 찾은 것. }
function PackageFile(const AName: string): string;
var
  LPath: array[0..MAX_PATH] of Char;
  LPart: PChar;
begin
  Result := '';
  var LFile := AName;
  if not SameText(ExtractFileExt(LFile), '.bpl') then
  begin
    LFile := LFile + '.bpl';
  end;

  var LModule := GetModuleHandle(PChar(LFile));
  if (LModule <> 0) and (GetModuleFileName(LModule, LPath, Length(LPath)) > 0) then
  begin
    Exit(LPath);
  end;

  if SearchPath(nil, PChar(LFile), nil, Length(LPath), LPath, LPart) > 0 then
  begin
    Result := LPath;
  end;
end;

function SCBinaryStampCheck(const AStamp: string; out AMismatch: string): Boolean;
begin
  AMismatch := '';
  Result := True;
  if Pos('=', AStamp) = 0 then
  begin
    Exit;
  end;

  for var LPair in AStamp.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var LParts := LPair.Trim.Split(['=']);
    if Length(LParts) <> 2 then
    begin
      Continue;
    end;

    var LName := LParts[0].Trim;
    var LWant := LParts[1].Trim.ToLower;
    var LHave := SCBinaryFingerprint(PackageFile(LName));
    if (LHave = '') or not LHave.StartsWith(Copy(LWant, 1, FINGERPRINT_LEN)) then
    begin
      if AMismatch <> '' then
      begin
        AMismatch := AMismatch + ', ';
      end;

      AMismatch := AMismatch + LName;
      Result := False;
    end;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GCache := TDictionary<string, TCached>.Create;

finalization
  FreeAndNil(GCache);
  FreeAndNil(GLock);

end.
