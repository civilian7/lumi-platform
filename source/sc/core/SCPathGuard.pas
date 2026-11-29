/// <summary>경로를 글자로 가르는 규칙 — UNC·장치 경로·「이 폴더 아래인가」를 한 곳에서 판정한다.</summary>
/// <remarks>
///   확장 호스트(진입 파일·모듈 경로)와 앱(문서 열기·링크 풀기)이 같은 자를 쓰게 하려고 둔다.
///   디스크를 보는 것은 IsRemoteDrive 하나뿐이다. 심볼릭 링크·정션·8.3 짧은 이름은 따라가지 않는다 —
///   글자만 본다. 링크로 빠져나가는 것까지 막으려면 부르는 쪽이 실제 경로를 따로 풀어야 한다.
/// </remarks>
unit SCPathGuard;

interface

type
  /// <summary>IsLocalPath 가 경로를 받지 않은 까닭. 화면 문구는 부르는 쪽이 고른다.</summary>
  TSCPathRejectReason = (
    prNone,
    prUnc,
    prDevice,
    prRemoteDrive,
    prRelative,
    prInvalid
  );

  /// <summary>경로 판정 함수 모음. 상태가 없고 어느 스레드에서 불러도 된다.</summary>
  TSCPathGuard = record
  public
    /// <summary>로컬 파일로 다뤄도 되는 경로인가 — 드라이브 절대 경로이고, UNC·장치 경로·예약 장치 이름·
    ///   쓸 수 없는 글자·대체 데이터 스트림이 없고, 연결한 네트워크 드라이브 위가 아니어야 한다.</summary>
    /// <param name="APath">판정할 경로. 정규화하지 않은 채로 받는다(..·/ 섞임 허용).</param>
    /// <param name="AReason">받지 않은 까닭. True 면 prNone.</param>
    /// <returns>로컬 파일로 다뤄도 되면 True.</returns>
    /// <remarks>네트워크 드라이브 판정은 GetDriveType 을 부른다 — 순수 함수가 아니다.</remarks>
    class function IsLocalPath(const APath: string; out AReason: TSCPathRejectReason): Boolean; static;
    /// <summary>연결한 네트워크 드라이브(예: Z:) 위의 경로인가.</summary>
    /// <param name="APath">판정할 경로. 드라이브 문자가 없으면 False.</param>
    /// <returns>그 드라이브가 DRIVE_REMOTE 면 True.</returns>
    class function IsRemoteDrive(const APath: string): Boolean; static;
    /// <summary>UNC(\\서버\공유, //서버)나 장치 경로(\\?\, \\.\, \??\)인가 — 글자만 본다.</summary>
    /// <param name="APath">판정할 경로.</param>
    /// <returns>UNC·장치 경로면 True. 빈 글은 False.</returns>
    class function IsUncOrDevicePath(const APath: string): Boolean; static;
    /// <summary>APath 가 AFolder 의 아래인가 — 둘 다 GetFullPath 로 정규화하고 폴더 끝에 구분자를 붙여 견준다.</summary>
    /// <param name="APath">판정할 경로.</param>
    /// <param name="AFolder">기준 폴더. 끝 구분자는 있어도 없어도 같다.</param>
    /// <returns>아래면 True. 폴더 자신, 대소문자만 다른 같은 폴더, 장치·상대 경로, UNC 와 로컬의 혼합,
    ///   빈 글은 False.</returns>
    /// <remarks>
    ///   C:\docs 가 C:\docs-secret 을 받지 않는다. 상대 경로는 현재 폴더에 기대지 않으려고 받지 않는다 —
    ///   부르는 쪽이 기준 폴더와 합친 뒤 넘긴다.
    ///   둘 다 UNC(\\서버\공유\…, //서버/공유/…)이면 같은 서버·공유 안에서의 포함을 같은 규칙으로 판정한다.
    ///   ..로 공유 밖까지 올라가는 경로는 거절한다 — Windows 가 공유 루트에서 ..를 멈춰 세우므로 정규화만으로는
    ///   밖으로 나간 것이 안으로 보인다. 네트워크에는 접근하지 않는다.
    /// </remarks>
    class function IsUnder(const APath, AFolder: string): Boolean; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows;
{$ENDREGION}

const
  RESERVED_NAMES: array[0..3] of string = (
    'CON',
    'PRN',
    'AUX',
    'NUL'
  );

function IsSep(AChar: Char): Boolean;
begin
  Result := (AChar = '\') or (AChar = '/');
end;

function IsDriveLetter(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z']);
end;

function IsDriveAbsolute(const APath: string): Boolean;
begin
  Result := (APath.Length >= 3) and IsDriveLetter(APath.Chars[0]) and (APath.Chars[1] = ':') and
    IsSep(APath.Chars[2]);
end;

function IsDeviceLead(const APath: string): Boolean;
begin
  Result := (APath.Length >= 4) and IsSep(APath.Chars[0]) and IsSep(APath.Chars[1]) and
    CharInSet(APath.Chars[2], ['?', '.']) and IsSep(APath.Chars[3]);
end;

function HasBadChar(const APath: string): Boolean;
begin
  Result := False;

  for var LChar in APath do
  begin
    if (Ord(LChar) < 32) or CharInSet(LChar, ['<', '>', '"', '|', '?', '*']) then
    begin
      Exit(True);
    end;
  end;
end;

// 구분자 둘로 시작하는 경로 — \\?\·\\.\ 는 장치, 나머지는 UNC.
function UncOrDeviceKind(const APath: string): TSCPathRejectReason;
begin
  if IsDeviceLead(APath) then
  begin
    // \\?\UNC\서버\공유 는 장치 문법으로 쓴 UNC 다 — 망으로 나가는 쪽으로 가른다.
    if (APath.Length >= 8) and SameText(APath.Substring(4, 3), 'UNC') and IsSep(APath.Chars[7]) then
    begin
      Exit(prUnc);
    end;

    Exit(prDevice);
  end;

  Result := prUnc;
end;

// CON·nul.txt·COM1 은 어느 폴더에 있든 장치를 연다. 끝 공백·확장자는 Windows 가 떼고 본다.
function HasReservedName(const APath: string): Boolean;
begin
  Result := False;

  var LParts := APath.Split(['\', '/']);

  for var I := 1 to High(LParts) do
  begin
    var LBase := LParts[I];
    var LDot := LBase.IndexOf('.');

    if LDot >= 0 then
    begin
      LBase := LBase.Substring(0, LDot);
    end;

    LBase := LBase.TrimRight;

    for var LName in RESERVED_NAMES do
    begin
      if SameText(LBase, LName) then
      begin
        Exit(True);
      end;
    end;

    if (LBase.Length = 4) and (LBase.StartsWith('COM', True) or LBase.StartsWith('LPT', True)) and
      CharInSet(LBase.Chars[3], ['1'..'9']) then
    begin
      Exit(True);
    end;
  end;
end;

// 디스크를 보지 않는 판정 — IsLocalPath 에서 원격 드라이브만 뺀 것.
function Classify(const APath: string): TSCPathRejectReason;
begin
  if APath = '' then
  begin
    Exit(prInvalid);
  end;

  if APath.StartsWith('\??\') then
  begin
    Exit(prDevice);
  end;

  if (APath.Length >= 2) and IsSep(APath.Chars[0]) and IsSep(APath.Chars[1]) then
  begin
    Exit(UncOrDeviceKind(APath));
  end;

  if HasBadChar(APath) then
  begin
    Exit(prInvalid);
  end;

  if not IsDriveAbsolute(APath) then
  begin
    Exit(prRelative);
  end;

  // 드라이브 뒤의 ':' 는 대체 데이터 스트림이다 — 같은 파일 이름으로 다른 내용을 가리킨다.
  if APath.IndexOf(':', 2) >= 0 then
  begin
    Exit(prInvalid);
  end;

  if HasReservedName(APath) then
  begin
    Exit(prDevice);
  end;

  Result := prNone;
end;

// 장치 문법이 아닌 \\서버\공유[\…] 이고, 쓸 수 없는 글자가 없고, ..가 공유 밖으로 올라가지 않는가.
function IsPlainUnc(const APath: string): Boolean;
begin
  Result := False;

  if (APath.Length < 3) or not IsSep(APath.Chars[0]) or not IsSep(APath.Chars[1]) or IsSep(APath.Chars[2]) or
    IsDeviceLead(APath) or HasBadChar(APath) then
  begin
    Exit;
  end;

  // 로컬과 같은 규칙 — ':' 는 대체 데이터 스트림이다.
  if APath.Contains(':') then
  begin
    Exit;
  end;

  var LDepth := 0;

  for var LPart in APath.Split(['\', '/']) do
  begin
    if (LPart = '') or (LPart = '.') then
    begin
      Continue;
    end;

    if LPart = '..' then
    begin
      // 주의: 서버와 공유(앞 두 마디)까지 걷어내는 ..는 밖으로 나가는 것이다.
      if LDepth <= 2 then
      begin
        Exit;
      end;

      Dec(LDepth);
    end
    else
    begin
      Inc(LDepth);
    end;
  end;

  Result := LDepth >= 2;
end;

// 풀 수 없는 경로는 「아래가 아니다」로 답한다 — 판정 함수가 예외를 던지면 부르는 곳마다 막아야 한다.
function FullPathOrEmpty(const APath: string): string;
begin
  Result := '';

  try
    Result := TPath.GetFullPath(APath);
  except
    on EArgumentException do
    begin
      Result := '';
    end;
    on EInOutError do
    begin
      Result := '';
    end;
  end;
end;

function IsInside(const AFullPath, AFullFolder: string): Boolean;
begin
  // 주의: 구분자를 붙여 견준다 — 붙이지 않으면 C:\docs 가 C:\docs-secret 을 받는다.
  var LBase := ExcludeTrailingPathDelimiter(AFullFolder) + PathDelim;
  Result := (AFullPath.Length > LBase.Length) and AFullPath.StartsWith(LBase, True);
end;

{$REGION 'TSCPathGuard'}
class function TSCPathGuard.IsLocalPath(const APath: string; out AReason: TSCPathRejectReason): Boolean;
begin
  AReason := Classify(APath);

  if AReason <> prNone then
  begin
    Exit(False);
  end;

  if IsRemoteDrive(APath) then
  begin
    AReason := prRemoteDrive;

    Exit(False);
  end;

  Result := True;
end;

class function TSCPathGuard.IsRemoteDrive(const APath: string): Boolean;
begin
  if (APath.Length < 2) or not IsDriveLetter(APath.Chars[0]) or (APath.Chars[1] <> ':') then
  begin
    Exit(False);
  end;

  var LRoot := APath.Substring(0, 2) + '\';
  Result := GetDriveType(PChar(LRoot)) = DRIVE_REMOTE;
end;

class function TSCPathGuard.IsUncOrDevicePath(const APath: string): Boolean;
begin
  var LKind := Classify(APath);
  Result := (LKind = prUnc) or ((LKind = prDevice) and not IsDriveAbsolute(APath));
end;

class function TSCPathGuard.IsUnder(const APath, AFolder: string): Boolean;
begin
  Result := False;

  var LUnc := IsPlainUnc(APath);

  if LUnc or IsPlainUnc(AFolder) then
  begin
    // UNC 와 로컬을 섞어 견주지 않는다.
    if not (LUnc and IsPlainUnc(AFolder)) then
    begin
      Exit;
    end;
  end
  else
  if (Classify(APath) <> prNone) or (Classify(AFolder) <> prNone) then
  begin
    Exit;
  end;

  var LFull := FullPathOrEmpty(APath);
  var LFolder := FullPathOrEmpty(AFolder);

  if (LFull = '') or (LFolder = '') then
  begin
    Exit;
  end;

  Result := IsInside(LFull, LFolder);
end;
{$ENDREGION}

end.
