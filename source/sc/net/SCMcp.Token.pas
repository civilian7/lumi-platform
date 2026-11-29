/// <summary>로컬 MCP 서버의 접근 토큰 — 한 번 만들어 파일에 두고 계속 쓴다.</summary>
/// <remarks>
///   파일은 &lt;config&gt;\mcp\&lt;section&gt;.token 이고 내용은 DPAPI(사용자 범위)+엔트로피로 싼 바이트다.
///   앱(서버)과 다리(stdio 클라이언트)가 같은 사용자로 돌므로 둘 다 풀 수 있다. 다리는 TSCGlobal 의 경로
///   규칙을 몰라도 되게 ReadFile 에 경로를 받는다.
///   core 에 두는 까닭: 서버(FBNet.Server)와 다리(FBNet.Client)가 함께 쓰는데 두 패키지는 서로를 requires 하지 않는다.
///   토큰 값은 로그·예외 메시지 어디에도 싣지 않는다.
/// </remarks>
unit SCMcp.Token;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

resourcestring
  SMcpTokenBadSection = 'MCP 토큰 섹션 이름으로 쓸 수 없습니다: "%s"';
  SMcpTokenEmpty = '빈 MCP 토큰은 저장하지 않습니다: %s';
  SMcpTokenUnreadable = 'MCP 토큰 파일을 풀지 못해 새로 만듭니다 — 이미 등록한 AI 앱은 다시 등록해야 합니다: %s';

  SMcpTokenIoFailed = 'MCP 토큰 파일을 읽지 못했습니다 — 다른 프로그램이 쓰는 중일 수 있어 덮어쓰지 않습니다: %s';
  SMcpTokenBusy = 'MCP 토큰 파일을 다른 프로세스가 만들거나 고치는 중입니다: %s';

type
  /// <summary>토큰 파일을 읽거나 쓰는 동안 기다려도 풀리지 않는 입출력 문제. 메시지에 경로만 담고 토큰은 담지 않는다.</summary>
  EMcpTokenFileError = class(Exception);

  /// <summary>MCP 토큰 파일을 읽고 쓰는 함수 모음.</summary>
  TSCMcpToken = record
  public
    /// <summary>섹션의 토큰을 돌려준다. 파일이 없거나 풀리지 않으면 새로 만들어 저장한다.</summary>
    /// <param name="ASection">설정 섹션 이름(파일 이름이 된다).</param>
    /// <returns>토큰(새로 만든 것은 소문자 16진 64자).</returns>
    /// <exception cref="EArgumentException">섹션 이름을 파일 이름으로 쓸 수 없는 경우</exception>
    /// <exception cref="ESCCryptError">DPAPI 로 감싸지 못한 경우</exception>
    class function  Ensure(const ASection: string): string; static;
    /// <summary>파일 경로를 받아 Ensure 와 같은 일을 한다.</summary>
    /// <param name="AFileName">토큰 파일 경로. 상위 폴더가 없으면 만든다.</param>
    /// <returns>토큰.</returns>
    /// <remarks>풀리지 않는 파일을 덮을 때 경고 로그를 남긴다(경로만, 토큰은 싣지 않는다).
    ///   덮는 경우는 읽었지만 해독할 수 없거나 형식이 틀린 때뿐이다. 읽기 자체가 실패하면(잠금 등) 짧게 재시도하고,
    ///   그래도 안 되면 덮지 않고 예외로 올린다. 읽고 쓰는 구간은 경로별 이름 있는 뮤텍스로 직렬화한다.</remarks>
    /// <exception cref="EMcpTokenFileError">읽기 실패가 재시도 뒤에도 계속되거나, 뮤텍스를 5초 안에 얻지 못한 경우</exception>
    class function  EnsureFile(const AFileName: string): string; static;
    /// <summary>섹션의 토큰 파일 경로 — &lt;config&gt;\mcp\&lt;section&gt;.token. 다리 등록(--token-file)에 쓴다.</summary>
    /// <param name="ASection">설정 섹션 이름.</param>
    /// <returns>전체 경로. 파일이 있는지는 보지 않는다.</returns>
    /// <exception cref="EArgumentException">비었거나 점으로 시작하거나 파일 이름으로 쓸 수 없는 글자가 든 경우</exception>
    class function  FilePath(const ASection: string): string; static;
    /// <summary>새 토큰 — BCryptGenRandom 32바이트를 소문자 16진 64자로.</summary>
    /// <returns>토큰.</returns>
    class function  NewToken: string; static;
    /// <summary>토큰 파일을 풀기만 한다. 다리가 요청마다 부른다.</summary>
    /// <param name="AFileName">토큰 파일 경로.</param>
    /// <param name="AToken">읽은 토큰. 실패하면 빈 글.</param>
    /// <returns>읽혔으면 True. 없음·잠김·다른 사용자의 파일·깨진 파일·빈 값이면 False — 예외를 던지지 않는다.</returns>
    class function  ReadFile(const AFileName: string; out AToken: string): Boolean; static;
    /// <summary>새 토큰을 만들어 덮는다. HTTP 로 등록한 AI 앱은 다시 등록해야 한다(다리는 그대로).</summary>
    /// <param name="ASection">설정 섹션 이름.</param>
    /// <returns>새 토큰.</returns>
    class function  Regenerate(const ASection: string): string; static;
    /// <summary>두 토큰이 같은가 — 걸리는 시간이 어디서 다른지에 따라 달라지지 않게 견준다.</summary>
    /// <param name="A">한쪽.</param>
    /// <param name="B">다른 쪽.</param>
    /// <returns>같고 비어 있지 않으면 True. 대소문자를 가린다.</returns>
    class function  SameToken(const A, B: string): Boolean; static;
    /// <summary>토큰을 감싸 원자적으로 쓴다. 옛 설정의 토큰을 다리가 읽는 자리에 비출 때도 쓴다.</summary>
    /// <param name="AFileName">토큰 파일 경로. 상위 폴더가 없으면 만든다.</param>
    /// <param name="AToken">쓸 토큰. 빈 글이면 EArgumentException.</param>
    /// <exception cref="EArgumentException">빈 토큰</exception>
    /// <exception cref="ESCCryptError">DPAPI 로 감싸지 못한 경우</exception>
    class procedure WriteFile(const AFileName, AToken: string); static;
  end;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  SCAtomicFile,
  SCCrypt,
  SCGlobal,
  SCLang,
  SCLog;
{$ENDREGION}

const
  TOKEN_ENTROPY = 'SCMcp.Token/v1';
  TOKEN_BYTES = 32;
  TOKEN_DIR = 'mcp';
  TOKEN_EXT = '.token';

  IO_RETRY_COUNT = 5;
  IO_RETRY_DELAY_MS = 50;
  MUTEX_WAIT_MS = 5000;
  MUTEX_PREFIX = 'Local\SCMcp.Token.';

type
  TFileState = (
    fsMissing,
    fsOk,
    fsUndecodable,
    fsIoFailed
  );

function EntropyBytes: TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(TOKEN_ENTROPY);
end;

// 읽기 결과를 넷으로 가른다 — 「없음」「읽음」「해독 불가」「IO 실패」.
// 주의: 해독 불가와 IO 실패를 섞으면 안 된다. 일시적 잠금(백신·백업)을 손상으로 오해해 멀쩡한 토큰을 덮으면
//   이미 등록한 AI 앱이 조용히 끊긴다.
function InspectFile(const AFileName: string; out AToken: string): TFileState;
begin
  AToken := '';

  if (AFileName = '') or not TFile.Exists(AFileName) then
  begin
    Exit(fsMissing);
  end;

  var LBytes: TBytes;

  try
    LBytes := TFile.ReadAllBytes(AFileName);
  except
    // 열기·읽기 단계의 실패는 종류가 많다(공유 위반·구간 잠금·권한·경로). 전부 「읽지 못함」이다.
    on Exception do
    begin
      Exit(fsIoFailed);
    end;
  end;

  try
    AToken := TEncoding.UTF8.GetString(TSCCrypt.UnprotectDataWithEntropy(LBytes, EntropyBytes)).Trim;
  except
    on ESCCryptError do
    begin
      AToken := '';
    end;
    on EEncodingError do
    begin
      AToken := '';
    end;
  end;

  if AToken = '' then
  begin
    Exit(fsUndecodable);
  end;

  Result := fsOk;
end;

function MutexNameFor(const AFileName: string): string;
begin
  Result := MUTEX_PREFIX + Copy(LowerCase(TSCCrypt.HashString(LowerCase(TPath.GetFullPath(AFileName)))), 1, 32);
end;

{$REGION 'TSCMcpToken'}
class function TSCMcpToken.Ensure(const ASection: string): string;
begin
  Result := EnsureFile(FilePath(ASection));
end;

class function TSCMcpToken.EnsureFile(const AFileName: string): string;
begin
  var LMutex := CreateMutex(nil, False, PChar(MutexNameFor(AFileName)));

  if LMutex = 0 then
  begin
    raise EMcpTokenFileError.Create(SRes(@SMcpTokenBusy, [AFileName]));
  end;

  try
    var LWait := WaitForSingleObject(LMutex, MUTEX_WAIT_MS);

    // 버려진 뮤텍스(쥔 프로세스가 죽음)도 얻은 것이다.
    if (LWait <> WAIT_OBJECT_0) and (LWait <> WAIT_ABANDONED) then
    begin
      raise EMcpTokenFileError.Create(SRes(@SMcpTokenBusy, [AFileName]));
    end;

    try
      var LAttempt := 0;
      var LState := InspectFile(AFileName, Result);

      while (LState = fsIoFailed) and (LAttempt < IO_RETRY_COUNT) do
      begin
        Inc(LAttempt);
        Sleep(IO_RETRY_DELAY_MS);
        LState := InspectFile(AFileName, Result);
      end;

      if LState = fsOk then
      begin
        Exit;
      end;

      if LState = fsIoFailed then
      begin
        raise EMcpTokenFileError.Create(SRes(@SMcpTokenIoFailed, [AFileName]));
      end;

      if LState = fsUndecodable then
      begin
        TSCLog.Instance.Warn(SRes(@SMcpTokenUnreadable, [AFileName]), 'MCP');
      end;

      Result := NewToken;
      WriteFile(AFileName, Result);
    finally
      ReleaseMutex(LMutex);
    end;
  finally
    CloseHandle(LMutex);
  end;
end;

class function TSCMcpToken.FilePath(const ASection: string): string;
begin
  if (ASection = '') or ASection.StartsWith('.') or not TPath.HasValidFileNameChars(ASection, False) then
  begin
    raise EArgumentException.Create(SRes(@SMcpTokenBadSection, [ASection]));
  end;

  Result := TPath.Combine(TPath.Combine(TSCGlobal.Path['config'], TOKEN_DIR), ASection + TOKEN_EXT);
end;

class function TSCMcpToken.NewToken: string;
begin
  Result := TSCCrypt.HexEncode(TSCCrypt.RandomBytes(TOKEN_BYTES));
end;

class function TSCMcpToken.ReadFile(const AFileName: string; out AToken: string): Boolean;
begin
  try
    Result := InspectFile(AFileName, AToken) = fsOk;
  except
    // 주의: 다리가 요청마다 부르는 「예외 없음」 계약이라 종류를 가리지 않고 넓게 잡는다. 풀지 못하는 파일은 정상 경로다 —
    //   다른 사용자·PC 에서 옮겨 온 것, 쓰다 잘린 것, 잠긴 것, 경로가 잘못된 것. 부르는 쪽이 False 를 보고
    //   토큰 없이 보내 401 안내를 받는다. 예외를 올리면 다리가 죽는다.
    on Exception do
    begin
      AToken := '';
      Result := False;
    end;
  end;

  if not Result then
  begin
    AToken := '';
  end;
end;

class function TSCMcpToken.Regenerate(const ASection: string): string;
begin
  Result := NewToken;
  WriteFile(FilePath(ASection), Result);
end;

class function TSCMcpToken.SameToken(const A, B: string): Boolean;
begin
  var LA := TEncoding.UTF8.GetBytes(A);
  var LB := TEncoding.UTF8.GetBytes(B);
  var LDiff := Length(LA) xor Length(LB);

  // 주의: 첫 다른 바이트에서 멈추지 않는다 — 멈추면 응답 시간으로 앞머리를 한 글자씩 맞혀 갈 수 있다.
  for var I := 0 to High(LA) do
  begin
    var LOther: Byte := 0;

    if I < Length(LB) then
    begin
      LOther := LB[I];
    end;

    LDiff := LDiff or (LA[I] xor LOther);
  end;

  Result := (LDiff = 0) and (Length(LA) > 0);
end;

class procedure TSCMcpToken.WriteFile(const AFileName, AToken: string);
begin
  if AToken = '' then
  begin
    raise EArgumentException.Create(SRes(@SMcpTokenEmpty, [AFileName]));
  end;

  var LBlob := TSCCrypt.ProtectDataWithEntropy(TEncoding.UTF8.GetBytes(AToken), EntropyBytes, dsUser);
  TSCAtomicFile.WriteAllBytes(AFileName, LBlob);
end;
{$ENDREGION}

end.
