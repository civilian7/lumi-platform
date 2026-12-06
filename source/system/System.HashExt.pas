/// <summary>
///   비암호용 고속 해시(순수 Delphi).
///     해시테이블·체크섬·중복제거·캐시 키 용도. 암호용이 아님(역상/충돌 저항 보장 X — 암호는 [[System.Crypt]]).
///     xxHash64(기본)·FNV-1a 64/32·CRC32(IEEE)·CRC32C(Castagnoli) + 해시 결합.
///     MD5(TMD5/TMD5Value)도 포함 — 단 체크섬·파일 지문·변경 감지용(보안 금지). 멀티코어 파일 해싱 지원.
///     MD5 블록 변환은 x64/x86 완전 언롤 어셈블러로 가속(타 플랫폼은 순수 Pascal 폴백) — RTL THashMD5 대비 약 4배.
/// </summary>
unit System.HashExt;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>
  ///   비암호 고속 해시(클래스 메서드 전용).
  /// </summary>
  THashExt = class
  public
    // ===== xxHash64 (기본 64비트, 고속·고품질) =====
    /// <summary>AData에서 ALen 바이트를 읽어 시드 ASeed로 계산한 xxHash64.</summary>
    class function XXHash64(const AData; ALen: NativeInt; ASeed: UInt64 = 0): UInt64; overload; static;
    /// <summary>바이트 배열 전체의 xxHash64(시드 ASeed).</summary>
    class function XXHash64(const ABytes: TBytes; ASeed: UInt64 = 0): UInt64; overload; static;
    /// <summary>문자열의 UTF-16 코드 단위 바이트를 시드 ASeed로 해시한 xxHash64.</summary>
    class function XXHash64(const AStr: string; ASeed: UInt64 = 0): UInt64; overload; static;

    // ===== FNV-1a (작은 키에 단순·빠름) =====
    /// <summary>AData에서 ALen 바이트를 읽어 계산한 64비트 FNV-1a 해시.</summary>
    class function Fnv1a64(const AData; ALen: NativeInt): UInt64; overload; static;
    /// <summary>문자열의 UTF-16 코드 단위 바이트를 해시한 64비트 FNV-1a 값. 빈 문자열이면 오프셋 기준값.</summary>
    class function Fnv1a64(const AStr: string): UInt64; overload; static;
    /// <summary>AData에서 ALen 바이트를 읽어 계산한 32비트 FNV-1a 해시.</summary>
    class function Fnv1a32(const AData; ALen: NativeInt): Cardinal; overload; static;
    /// <summary>문자열의 UTF-16 코드 단위 바이트를 해시한 32비트 FNV-1a 값. 빈 문자열이면 오프셋 기준값.</summary>
    class function Fnv1a32(const AStr: string): Cardinal; overload; static;

    // ===== CRC (체크섬·무결성) =====
    /// <summary>
    ///   CRC32(IEEE 802.3, zlib 호환). AInit=이어쓰기용 직전값.
    /// </summary>
    class function Crc32(const AData; ALen: NativeInt; AInit: Cardinal = 0): Cardinal; overload; static;
    /// <summary>바이트 배열의 IEEE CRC32. 직전 체크섬을 AInit으로 넘겨 이어서 계산할 수 있다. 빈 배열이면 AInit을 반환한다.</summary>
    class function Crc32(const ABytes: TBytes; AInit: Cardinal = 0): Cardinal; overload; static;
    /// <summary>
    ///   CRC32C(Castagnoli, iSCSI/네트워크).
    /// </summary>
    class function Crc32C(const AData; ALen: NativeInt; AInit: Cardinal = 0): Cardinal; overload; static;
    /// <summary>바이트 배열의 Castagnoli CRC32C. 직전 체크섬을 AInit으로 넘겨 이어서 계산할 수 있다. 빈 배열이면 AInit을 반환한다.</summary>
    class function Crc32C(const ABytes: TBytes; AInit: Cardinal = 0): Cardinal; overload; static;

    // ===== 편의 / 결합 =====
    /// <summary>
    ///   기본 64비트 해시(string → xxHash64).
    /// </summary>
    class function Hash64(const AStr: string): UInt64; overload; static;
    /// <summary>바이트 배열 전체를 시드 0으로 해시한 xxHash64.</summary>
    class function Hash64(const ABytes: TBytes): UInt64; overload; static;
    /// <summary>
    ///   해시 결합(여러 필드를 하나의 해시로, boost::hash_combine 식).
    /// </summary>
    class function Combine(ASeed, AValue: UInt64): UInt64; static;
  end;

  /// <summary>16바이트 MD5 다이제스트.</summary>
  TMD5Digest = array[0..15] of Byte;
  PMD5Digest = ^TMD5Digest;

  /// <summary>
  /// 스트리밍 MD5 계산기(값 타입). Init → Update(여러 번) → Final 순으로 사용한다.
  /// 파일을 통째로 메모리에 올리지 않고 청크 단위로 Update 할 수 있다.
  /// ※ 보안용 아님(충돌 공격 취약) — 변경 감지·중복 제거·체크섬 등 비보안 용도로만.
  /// </summary>
  TMD5Value = record
  strict private
    FState: array[0..3] of Cardinal;
    FBuffer: array[0..63] of Byte;
    FBufLen: Integer;
    FTotalLen: UInt64;
    procedure Transform(ABlock: PByte; ABlocks: NativeInt);
  public
    /// <summary>내부 상태를 MD5 초기값으로 설정한다. 사용 시작 전 반드시 호출.</summary>
    procedure Init;
    /// <summary>ASize 바이트를 해시에 누적한다. 여러 번 호출 가능.</summary>
    procedure Update(const AData; ASize: NativeInt);
    /// <summary>패딩을 적용하고 최종 16바이트 다이제스트를 반환한다.</summary>
    function Final: TMD5Digest;
  end;

  /// <summary>MD5 해시 헬퍼(클래스 메서드 모음). 상태 없음.</summary>
  TMD5 = class
  public
    /// <summary>메모리 블록의 MD5 다이제스트.</summary>
    class function HashData(const AData; ASize: NativeInt): TMD5Digest; static;
    /// <summary>바이트 배열의 MD5 다이제스트.</summary>
    class function HashBytes(const ABytes: TBytes): TMD5Digest; static;
    /// <summary>문자열(UTF-8 인코딩)의 MD5 다이제스트.</summary>
    class function HashString(const AStr: string): TMD5Digest; static;
    /// <summary>스트림(현재 위치~끝)의 MD5 다이제스트. 청크 단위로 읽는다.</summary>
    class function HashStream(const AStream: TStream): TMD5Digest; static;
    /// <summary>파일의 MD5 다이제스트. 메모리에 통째로 올리지 않고 청크로 읽는다.</summary>
    /// <exception cref="EFOpenError">파일을 열 수 없으면 발생</exception>
    class function HashFile(const AFileName: string): TMD5Digest; static;

    /// <summary>다이제스트를 소문자 16진 문자열(32자)로 변환한다.</summary>
    class function ToHex(const ADigest: TMD5Digest): string; static;
    /// <summary>파일의 MD5 를 소문자 16진 문자열로 반환한다(버전관리 변경 감지에 편리).</summary>
    class function HashFileHex(const AFileName: string): string; static;

    /// <summary>
    ///   여러 파일을 멀티코어로 동시에 해시한다(버전관리 변경 감지 핫패스).
    ///   각 파일은 워커 스레드에서 독립적으로 처리되며, 결과 순서는 입력과 동일하다.
    /// </summary>
    /// <param name="AFileNames">해시할 파일 경로 목록</param>
    /// <param name="AWorkers">워커 수(0 이면 CPU 코어 수). 파일이 1개면 단일 처리</param>
    /// <returns>입력과 같은 순서의 다이제스트 배열</returns>
    /// <exception cref="EFOpenError">어느 파일이든 열 수 없으면 발생(병합 예외로 전파)</exception>
    class function HashFiles(const AFileNames: TArray<string>; AWorkers: Integer = 0): TArray<TMD5Digest>; static;
    /// <summary>HashFiles 의 16진 문자열 버전.</summary>
    class function HashFilesHex(const AFileNames: TArray<string>; AWorkers: Integer = 0): TArray<string>; static;
  end;

implementation

{ 주의: 해시·난수는 정수 넘침(감아 돌기)이 곧 알고리즘이다 — 넘침 검사가 켜진 구성(FBCore Debug 등)에서 짓으면
  첫 호출부터 EIntOverflow 였다. 유닛 전체에서 끈다. }
{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}

{$REGION 'uses'}
uses
  System.Threading;
{$ENDREGION}

const
  XXH_PRIME64_1 = UInt64(11400714785074694791);
  XXH_PRIME64_2 = UInt64(14029467366897019727);
  XXH_PRIME64_3 = UInt64(1609587929392839161);
  XXH_PRIME64_4 = UInt64(9650029242287828579);
  XXH_PRIME64_5 = UInt64(2870177450012600261);
  FNV64_OFFSET  = UInt64(14695981039346656037);
  FNV64_PRIME   = UInt64(1099511628211);
  FNV32_OFFSET  = Cardinal(2166136261);
  FNV32_PRIME   = Cardinal(16777619);

var
  GCrc32Table: array[0..255] of Cardinal;
  GCrc32CTable: array[0..255] of Cardinal;
  GCrcReady: Boolean = False;

{$REGION '내부'}
function RotL64(AValue: UInt64; ABits: Integer): UInt64; inline;
begin
  Result := (AValue shl ABits) or (AValue shr (64 - ABits));
end;

function XXH64Round(AAcc, AInput: UInt64): UInt64; inline;
begin
  AAcc := AAcc + AInput * XXH_PRIME64_2;
  AAcc := RotL64(AAcc, 31);
  Result := AAcc * XXH_PRIME64_1;
end;

function XXH64MergeRound(AAcc, AVal: UInt64): UInt64; inline;
begin
  AVal := XXH64Round(0, AVal);
  AAcc := AAcc xor AVal;
  Result := AAcc * XXH_PRIME64_1 + XXH_PRIME64_4;
end;

procedure BuildCrcTables;
var
  I: Integer;
  J: Integer;
  CrcIeee: Cardinal;
  CrcC: Cardinal;
begin
  for I := 0 to 255 do
  begin
    CrcIeee := I;
    CrcC := I;
    for J := 0 to 7 do
    begin
      if (CrcIeee and 1) <> 0 then
        CrcIeee := (CrcIeee shr 1) xor $EDB88320
      else
        CrcIeee := CrcIeee shr 1;

      if (CrcC and 1) <> 0 then
        CrcC := (CrcC shr 1) xor $82F63B78
      else
        CrcC := CrcC shr 1;
    end;

    GCrc32Table[I] := CrcIeee;
    GCrc32CTable[I] := CrcC;
  end;

  GCrcReady := True;
end;
{$ENDREGION}

{$REGION 'xxHash64'}
class function THashExt.XXHash64(const AData; ALen: NativeInt; ASeed: UInt64): UInt64;
var
  LP: PByte;
  LEnd: PByte;
  LLimit: PByte;
  LV1, LV2, LV3, LV4: UInt64;
  LHash: UInt64;
begin
  LP := PByte(@AData);
  LEnd := LP;
  Inc(LEnd, ALen);

  if ALen >= 32 then
  begin
    LV1 := ASeed + XXH_PRIME64_1 + XXH_PRIME64_2;
    LV2 := ASeed + XXH_PRIME64_2;
    LV3 := ASeed + 0;
    LV4 := ASeed - XXH_PRIME64_1;

    LLimit := LEnd;
    Dec(LLimit, 32);
    repeat
      LV1 := XXH64Round(LV1, PUInt64(LP)^); Inc(LP, 8);
      LV2 := XXH64Round(LV2, PUInt64(LP)^); Inc(LP, 8);
      LV3 := XXH64Round(LV3, PUInt64(LP)^); Inc(LP, 8);
      LV4 := XXH64Round(LV4, PUInt64(LP)^); Inc(LP, 8);
    until NativeUInt(LP) > NativeUInt(LLimit);

    LHash := RotL64(LV1, 1) + RotL64(LV2, 7) + RotL64(LV3, 12) + RotL64(LV4, 18);
    LHash := XXH64MergeRound(LHash, LV1);
    LHash := XXH64MergeRound(LHash, LV2);
    LHash := XXH64MergeRound(LHash, LV3);
    LHash := XXH64MergeRound(LHash, LV4);
  end
  else
    LHash := ASeed + XXH_PRIME64_5;

  LHash := LHash + UInt64(ALen);

  // 8바이트 단위 잔여
  while NativeUInt(LP) + 8 <= NativeUInt(LEnd) do
  begin
    LHash := LHash xor XXH64Round(0, PUInt64(LP)^);
    LHash := RotL64(LHash, 27) * XXH_PRIME64_1 + XXH_PRIME64_4;
    Inc(LP, 8);
  end;

  // 4바이트
  if NativeUInt(LP) + 4 <= NativeUInt(LEnd) then
  begin
    LHash := LHash xor (UInt64(PCardinal(LP)^) * XXH_PRIME64_1);
    LHash := RotL64(LHash, 23) * XXH_PRIME64_2 + XXH_PRIME64_3;
    Inc(LP, 4);
  end;

  // 1바이트
  while NativeUInt(LP) < NativeUInt(LEnd) do
  begin
    LHash := LHash xor (UInt64(LP^) * XXH_PRIME64_5);
    LHash := RotL64(LHash, 11) * XXH_PRIME64_1;
    Inc(LP);
  end;

  // 최종 혼합(avalanche)
  LHash := LHash xor (LHash shr 33);
  LHash := LHash * XXH_PRIME64_2;
  LHash := LHash xor (LHash shr 29);
  LHash := LHash * XXH_PRIME64_3;
  LHash := LHash xor (LHash shr 32);
  Result := LHash;
end;

class function THashExt.XXHash64(const ABytes: TBytes; ASeed: UInt64): UInt64;
begin
  if Length(ABytes) = 0 then
    Result := XXHash64(Pointer(nil)^, 0, ASeed)
  else
    Result := XXHash64(ABytes[0], Length(ABytes), ASeed);
end;

class function THashExt.XXHash64(const AStr: string; ASeed: UInt64): UInt64;
begin
  if AStr = '' then
    Result := XXHash64(Pointer(nil)^, 0, ASeed)
  else
    Result := XXHash64(AStr[1], Length(AStr) * SizeOf(Char), ASeed);
end;
{$ENDREGION}

{$REGION 'FNV-1a'}
class function THashExt.Fnv1a64(const AData; ALen: NativeInt): UInt64;
var
  LP: PByte;
  I: NativeInt;
begin
  Result := FNV64_OFFSET;
  LP := PByte(@AData);
  for I := 0 to ALen - 1 do
  begin
    Result := Result xor LP^;
    Result := Result * FNV64_PRIME;
    Inc(LP);
  end;
end;

class function THashExt.Fnv1a64(const AStr: string): UInt64;
begin
  if AStr = '' then
    Result := FNV64_OFFSET
  else
    Result := Fnv1a64(AStr[1], Length(AStr) * SizeOf(Char));
end;

class function THashExt.Fnv1a32(const AData; ALen: NativeInt): Cardinal;
var
  LP: PByte;
  I: NativeInt;
begin
  Result := FNV32_OFFSET;
  LP := PByte(@AData);
  for I := 0 to ALen - 1 do
  begin
    Result := Result xor LP^;
    Result := Result * FNV32_PRIME;
    Inc(LP);
  end;
end;

class function THashExt.Fnv1a32(const AStr: string): Cardinal;
begin
  if AStr = '' then
    Result := FNV32_OFFSET
  else
    Result := Fnv1a32(AStr[1], Length(AStr) * SizeOf(Char));
end;
{$ENDREGION}

{$REGION 'CRC'}
class function THashExt.Crc32(const AData; ALen: NativeInt; AInit: Cardinal): Cardinal;
var
  LP: PByte;
  LCrc: Cardinal;
  I: NativeInt;
begin
  if not GCrcReady then
    BuildCrcTables;

  LCrc := AInit xor $FFFFFFFF;
  LP := PByte(@AData);
  for I := 0 to ALen - 1 do
  begin
    LCrc := GCrc32Table[(LCrc xor LP^) and $FF] xor (LCrc shr 8);
    Inc(LP);
  end;

  Result := LCrc xor $FFFFFFFF;
end;

class function THashExt.Crc32(const ABytes: TBytes; AInit: Cardinal): Cardinal;
begin
  if Length(ABytes) = 0 then
    Result := AInit
  else
    Result := Crc32(ABytes[0], Length(ABytes), AInit);
end;

class function THashExt.Crc32C(const AData; ALen: NativeInt; AInit: Cardinal): Cardinal;
var
  LP: PByte;
  LCrc: Cardinal;
  I: NativeInt;
begin
  if not GCrcReady then
    BuildCrcTables;

  LCrc := AInit xor $FFFFFFFF;
  LP := PByte(@AData);
  for I := 0 to ALen - 1 do
  begin
    LCrc := GCrc32CTable[(LCrc xor LP^) and $FF] xor (LCrc shr 8);
    Inc(LP);
  end;

  Result := LCrc xor $FFFFFFFF;
end;

class function THashExt.Crc32C(const ABytes: TBytes; AInit: Cardinal): Cardinal;
begin
  if Length(ABytes) = 0 then
    Result := AInit
  else
    Result := Crc32C(ABytes[0], Length(ABytes), AInit);
end;
{$ENDREGION}

{$REGION '편의/결합'}
class function THashExt.Hash64(const AStr: string): UInt64;
begin
  Result := XXHash64(AStr);
end;

class function THashExt.Hash64(const ABytes: TBytes): UInt64;
begin
  Result := XXHash64(ABytes);
end;

class function THashExt.Combine(ASeed, AValue: UInt64): UInt64;
begin
  // boost::hash_combine 64비트 변형(golden ratio 상수)
  Result := ASeed xor (AValue + UInt64($9E3779B97F4A7C15) + (ASeed shl 12) + (ASeed shr 4));
end;
{$ENDREGION}

{$REGION 'MD5 (구 SCMD5 통합)'}
{$POINTERMATH ON}
// MD5 는 32비트 모듈러 산술에 의존 — 오버플로/범위 검사 비활성(이 영역).
{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}

const
  // 파일/스트림 읽기 청크 크기(L1/L2 친화 + syscall 횟수 절충)
  MD5_READ_CHUNK = 1024 * 1024;

  // MD5 상수 K[i] = floor(2^32 * abs(sin(i+1)))
  MD5_K: array[0..63] of Cardinal = (
    $d76aa478, $e8c7b756, $242070db, $c1bdceee, $f57c0faf, $4787c62a, $a8304613, $fd469501,
    $698098d8, $8b44f7af, $ffff5bb1, $895cd7be, $6b901122, $fd987193, $a679438e, $49b40821,
    $f61e2562, $c040b340, $265e5a51, $e9b6c7aa, $d62f105d, $02441453, $d8a1e681, $e7d3fbc8,
    $21e1cde6, $c33707d6, $f4d50d87, $455a14ed, $a9e3e905, $fcefa3f8, $676f02d9, $8d2a4c8a,
    $fffa3942, $8771f681, $6d9d6122, $fde5380c, $a4beea44, $4bdecfa9, $f6bb4b60, $bebfbc70,
    $289b7ec6, $eaa127fa, $d4ef3085, $04881d05, $d9d4d039, $e6db99e5, $1fa27cf8, $c4ac5665,
    $f4292244, $432aff97, $ab9423a7, $fc93a039, $655b59c3, $8f0ccc92, $ffeff47d, $85845dd1,
    $6fa87e4f, $fe2ce6e0, $a3014314, $4e0811a1, $f7537e82, $bd3af235, $2ad7d2bb, $eb86d391);

  // 라운드별 회전량(4개씩 순환)
  MD5_S1: array[0..3] of Integer = (7, 12, 17, 22);
  MD5_S2: array[0..3] of Integer = (5, 9, 14, 20);
  MD5_S3: array[0..3] of Integer = (4, 11, 16, 23);
  MD5_S4: array[0..3] of Integer = (6, 10, 15, 21);

function MD5RolDW(AValue: Cardinal; AShift: Integer): Cardinal; inline;
begin
  Result := (AValue shl AShift) or (AValue shr (32 - AShift));
end;

// 한 개 이상의 64바이트 블록을 처리해 4워드 MD5 상태(AState[0..3])를 갱신한다.
// CPUX64/CPUX86 은 완전 언롤 어셈블러(즉시 시프트 + 상수 테이블 직접 참조), 그 외는 Pascal 폴백.
// 입력 블록은 리틀엔디언 워드로 해석한다(x86/x64 LE 라 직접 로드).
procedure MD5TransformBlocks(AState: PCardinal; ABlock: PByte; ABlocks: NativeInt);
{$IF Defined(CPUX64)}
asm
  // Win64: RCX=AState, RDX=ABlock, R8=ABlocks
  // a=r8d b=r10d c=r11d d=ebx tmp=eax msg=rsi cnt=r9 state=rcx
  push rbx
  push rsi
  test r8, r8
  jz   @@done
  mov  rsi, rdx
  mov  r9,  r8
@@blk:
  mov  r8d,  [rcx]
  mov  r10d, [rcx+4]
  mov  r11d, [rcx+8]
  mov  ebx,  [rcx+12]

  // ── Round 1: F = D xor (B and (C xor D)) ──
  mov eax,r11d; xor eax,ebx;  and eax,r10d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi];     add r8d,dword ptr [MD5_K];     rol r8d,7;  add r8d,r10d
  mov eax,r10d; xor eax,r11d; and eax,r8d;  xor eax,r11d
  add ebx,eax;  add ebx,[rsi+4];   add ebx,dword ptr [MD5_K+4];   rol ebx,12; add ebx,r8d
  mov eax,r8d;  xor eax,r10d; and eax,ebx;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+8];  add r11d,dword ptr [MD5_K+8];  rol r11d,17; add r11d,ebx
  mov eax,ebx;  xor eax,r8d;  and eax,r11d; xor eax,r8d
  add r10d,eax; add r10d,[rsi+12]; add r10d,dword ptr [MD5_K+12]; rol r10d,22; add r10d,r11d
  mov eax,r11d; xor eax,ebx;  and eax,r10d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+16];  add r8d,dword ptr [MD5_K+16];  rol r8d,7;  add r8d,r10d
  mov eax,r10d; xor eax,r11d; and eax,r8d;  xor eax,r11d
  add ebx,eax;  add ebx,[rsi+20];  add ebx,dword ptr [MD5_K+20];  rol ebx,12; add ebx,r8d
  mov eax,r8d;  xor eax,r10d; and eax,ebx;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+24]; add r11d,dword ptr [MD5_K+24]; rol r11d,17; add r11d,ebx
  mov eax,ebx;  xor eax,r8d;  and eax,r11d; xor eax,r8d
  add r10d,eax; add r10d,[rsi+28]; add r10d,dword ptr [MD5_K+28]; rol r10d,22; add r10d,r11d
  mov eax,r11d; xor eax,ebx;  and eax,r10d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+32];  add r8d,dword ptr [MD5_K+32];  rol r8d,7;  add r8d,r10d
  mov eax,r10d; xor eax,r11d; and eax,r8d;  xor eax,r11d
  add ebx,eax;  add ebx,[rsi+36];  add ebx,dword ptr [MD5_K+36];  rol ebx,12; add ebx,r8d
  mov eax,r8d;  xor eax,r10d; and eax,ebx;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+40]; add r11d,dword ptr [MD5_K+40]; rol r11d,17; add r11d,ebx
  mov eax,ebx;  xor eax,r8d;  and eax,r11d; xor eax,r8d
  add r10d,eax; add r10d,[rsi+44]; add r10d,dword ptr [MD5_K+44]; rol r10d,22; add r10d,r11d
  mov eax,r11d; xor eax,ebx;  and eax,r10d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+48];  add r8d,dword ptr [MD5_K+48];  rol r8d,7;  add r8d,r10d
  mov eax,r10d; xor eax,r11d; and eax,r8d;  xor eax,r11d
  add ebx,eax;  add ebx,[rsi+52];  add ebx,dword ptr [MD5_K+52];  rol ebx,12; add ebx,r8d
  mov eax,r8d;  xor eax,r10d; and eax,ebx;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+56]; add r11d,dword ptr [MD5_K+56]; rol r11d,17; add r11d,ebx
  mov eax,ebx;  xor eax,r8d;  and eax,r11d; xor eax,r8d
  add r10d,eax; add r10d,[rsi+60]; add r10d,dword ptr [MD5_K+60]; rol r10d,22; add r10d,r11d

  // ── Round 2: F = C xor (D and (B xor C)) ──
  mov eax,r10d; xor eax,r11d; and eax,ebx;  xor eax,r11d
  add r8d,eax;  add r8d,[rsi+4];   add r8d,dword ptr [MD5_K+64];  rol r8d,5;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; and eax,r11d; xor eax,r10d
  add ebx,eax;  add ebx,[rsi+24];  add ebx,dword ptr [MD5_K+68];  rol ebx,9;  add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  and eax,r10d; xor eax,r8d
  add r11d,eax; add r11d,[rsi+44]; add r11d,dword ptr [MD5_K+72]; rol r11d,14; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  and eax,r8d;  xor eax,ebx
  add r10d,eax; add r10d,[rsi];     add r10d,dword ptr [MD5_K+76]; rol r10d,20; add r10d,r11d
  mov eax,r10d; xor eax,r11d; and eax,ebx;  xor eax,r11d
  add r8d,eax;  add r8d,[rsi+20];  add r8d,dword ptr [MD5_K+80];  rol r8d,5;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; and eax,r11d; xor eax,r10d
  add ebx,eax;  add ebx,[rsi+40];  add ebx,dword ptr [MD5_K+84];  rol ebx,9;  add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  and eax,r10d; xor eax,r8d
  add r11d,eax; add r11d,[rsi+60]; add r11d,dword ptr [MD5_K+88]; rol r11d,14; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  and eax,r8d;  xor eax,ebx
  add r10d,eax; add r10d,[rsi+16]; add r10d,dword ptr [MD5_K+92]; rol r10d,20; add r10d,r11d
  mov eax,r10d; xor eax,r11d; and eax,ebx;  xor eax,r11d
  add r8d,eax;  add r8d,[rsi+36];  add r8d,dword ptr [MD5_K+96];  rol r8d,5;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; and eax,r11d; xor eax,r10d
  add ebx,eax;  add ebx,[rsi+56];  add ebx,dword ptr [MD5_K+100]; rol ebx,9;  add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  and eax,r10d; xor eax,r8d
  add r11d,eax; add r11d,[rsi+12]; add r11d,dword ptr [MD5_K+104]; rol r11d,14; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  and eax,r8d;  xor eax,ebx
  add r10d,eax; add r10d,[rsi+32]; add r10d,dword ptr [MD5_K+108]; rol r10d,20; add r10d,r11d
  mov eax,r10d; xor eax,r11d; and eax,ebx;  xor eax,r11d
  add r8d,eax;  add r8d,[rsi+52];  add r8d,dword ptr [MD5_K+112]; rol r8d,5;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; and eax,r11d; xor eax,r10d
  add ebx,eax;  add ebx,[rsi+8];   add ebx,dword ptr [MD5_K+116]; rol ebx,9;  add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  and eax,r10d; xor eax,r8d
  add r11d,eax; add r11d,[rsi+28]; add r11d,dword ptr [MD5_K+120]; rol r11d,14; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  and eax,r8d;  xor eax,ebx
  add r10d,eax; add r10d,[rsi+48]; add r10d,dword ptr [MD5_K+124]; rol r10d,20; add r10d,r11d

  // ── Round 3: F = B xor C xor D ──
  mov eax,r10d; xor eax,r11d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+20];  add r8d,dword ptr [MD5_K+128]; rol r8d,4;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; xor eax,r11d
  add ebx,eax;  add ebx,[rsi+32];  add ebx,dword ptr [MD5_K+132]; rol ebx,11; add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+44]; add r11d,dword ptr [MD5_K+136]; rol r11d,16; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  xor eax,r8d
  add r10d,eax; add r10d,[rsi+56]; add r10d,dword ptr [MD5_K+140]; rol r10d,23; add r10d,r11d
  mov eax,r10d; xor eax,r11d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+4];   add r8d,dword ptr [MD5_K+144]; rol r8d,4;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; xor eax,r11d
  add ebx,eax;  add ebx,[rsi+16];  add ebx,dword ptr [MD5_K+148]; rol ebx,11; add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+28]; add r11d,dword ptr [MD5_K+152]; rol r11d,16; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  xor eax,r8d
  add r10d,eax; add r10d,[rsi+40]; add r10d,dword ptr [MD5_K+156]; rol r10d,23; add r10d,r11d
  mov eax,r10d; xor eax,r11d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+52];  add r8d,dword ptr [MD5_K+160]; rol r8d,4;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; xor eax,r11d
  add ebx,eax;  add ebx,[rsi];     add ebx,dword ptr [MD5_K+164]; rol ebx,11; add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+12]; add r11d,dword ptr [MD5_K+168]; rol r11d,16; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  xor eax,r8d
  add r10d,eax; add r10d,[rsi+24]; add r10d,dword ptr [MD5_K+172]; rol r10d,23; add r10d,r11d
  mov eax,r10d; xor eax,r11d; xor eax,ebx
  add r8d,eax;  add r8d,[rsi+36];  add r8d,dword ptr [MD5_K+176]; rol r8d,4;  add r8d,r10d
  mov eax,r8d;  xor eax,r10d; xor eax,r11d
  add ebx,eax;  add ebx,[rsi+48];  add ebx,dword ptr [MD5_K+180]; rol ebx,11; add ebx,r8d
  mov eax,ebx;  xor eax,r8d;  xor eax,r10d
  add r11d,eax; add r11d,[rsi+60]; add r11d,dword ptr [MD5_K+184]; rol r11d,16; add r11d,ebx
  mov eax,r11d; xor eax,ebx;  xor eax,r8d
  add r10d,eax; add r10d,[rsi+8];  add r10d,dword ptr [MD5_K+188]; rol r10d,23; add r10d,r11d

  // ── Round 4: F = C xor (B or (not D)) ──
  mov eax,ebx;  not eax; or eax,r10d; xor eax,r11d
  add r8d,eax;  add r8d,[rsi];     add r8d,dword ptr [MD5_K+192]; rol r8d,6;  add r8d,r10d
  mov eax,r11d; not eax; or eax,r8d;  xor eax,r10d
  add ebx,eax;  add ebx,[rsi+28];  add ebx,dword ptr [MD5_K+196]; rol ebx,10; add ebx,r8d
  mov eax,r10d; not eax; or eax,ebx;  xor eax,r8d
  add r11d,eax; add r11d,[rsi+56]; add r11d,dword ptr [MD5_K+200]; rol r11d,15; add r11d,ebx
  mov eax,r8d;  not eax; or eax,r11d; xor eax,ebx
  add r10d,eax; add r10d,[rsi+20]; add r10d,dword ptr [MD5_K+204]; rol r10d,21; add r10d,r11d
  mov eax,ebx;  not eax; or eax,r10d; xor eax,r11d
  add r8d,eax;  add r8d,[rsi+48];  add r8d,dword ptr [MD5_K+208]; rol r8d,6;  add r8d,r10d
  mov eax,r11d; not eax; or eax,r8d;  xor eax,r10d
  add ebx,eax;  add ebx,[rsi+12];  add ebx,dword ptr [MD5_K+212]; rol ebx,10; add ebx,r8d
  mov eax,r10d; not eax; or eax,ebx;  xor eax,r8d
  add r11d,eax; add r11d,[rsi+40]; add r11d,dword ptr [MD5_K+216]; rol r11d,15; add r11d,ebx
  mov eax,r8d;  not eax; or eax,r11d; xor eax,ebx
  add r10d,eax; add r10d,[rsi+4];  add r10d,dword ptr [MD5_K+220]; rol r10d,21; add r10d,r11d
  mov eax,ebx;  not eax; or eax,r10d; xor eax,r11d
  add r8d,eax;  add r8d,[rsi+32];  add r8d,dword ptr [MD5_K+224]; rol r8d,6;  add r8d,r10d
  mov eax,r11d; not eax; or eax,r8d;  xor eax,r10d
  add ebx,eax;  add ebx,[rsi+60];  add ebx,dword ptr [MD5_K+228]; rol ebx,10; add ebx,r8d
  mov eax,r10d; not eax; or eax,ebx;  xor eax,r8d
  add r11d,eax; add r11d,[rsi+24]; add r11d,dword ptr [MD5_K+232]; rol r11d,15; add r11d,ebx
  mov eax,r8d;  not eax; or eax,r11d; xor eax,ebx
  add r10d,eax; add r10d,[rsi+52]; add r10d,dword ptr [MD5_K+236]; rol r10d,21; add r10d,r11d
  mov eax,ebx;  not eax; or eax,r10d; xor eax,r11d
  add r8d,eax;  add r8d,[rsi+16];  add r8d,dword ptr [MD5_K+240]; rol r8d,6;  add r8d,r10d
  mov eax,r11d; not eax; or eax,r8d;  xor eax,r10d
  add ebx,eax;  add ebx,[rsi+44];  add ebx,dword ptr [MD5_K+244]; rol ebx,10; add ebx,r8d
  mov eax,r10d; not eax; or eax,ebx;  xor eax,r8d
  add r11d,eax; add r11d,[rsi+8];  add r11d,dword ptr [MD5_K+248]; rol r11d,15; add r11d,ebx
  mov eax,r8d;  not eax; or eax,r11d; xor eax,ebx
  add r10d,eax; add r10d,[rsi+36]; add r10d,dword ptr [MD5_K+252]; rol r10d,21; add r10d,r11d

  add [rcx],    r8d
  add [rcx+4],  r10d
  add [rcx+8],  r11d
  add [rcx+12], ebx
  add rsi, 64
  dec r9
  jnz @@blk
@@done:
  pop rsi
  pop rbx
end;
{$ELSEIF Defined(CPUX86)}
asm
  // Win32 register conv: EAX=AState, EDX=ABlock, ECX=ABlocks
  // a=eax b=ebx c=ecx d=edx tmp=esi msg=edi state=ebp cnt=[esp]
  push ebx
  push esi
  push edi
  push ebp
  test ecx, ecx
  jz   @@done
  push ecx
  mov  ebp, eax
  mov  edi, edx
@@blk:
  mov  eax, [ebp]
  mov  ebx, [ebp+4]
  mov  ecx, [ebp+8]
  mov  edx, [ebp+12]

  // ── Round 1: F = D xor (B and (C xor D)) ──
  mov esi,ecx; xor esi,edx; and esi,ebx; xor esi,edx
  add eax,esi; add eax,[edi];     add eax,dword ptr [MD5_K];     rol eax,7;  add eax,ebx
  mov esi,ebx; xor esi,ecx; and esi,eax; xor esi,ecx
  add edx,esi; add edx,[edi+4];   add edx,dword ptr [MD5_K+4];   rol edx,12; add edx,eax
  mov esi,eax; xor esi,ebx; and esi,edx; xor esi,ebx
  add ecx,esi; add ecx,[edi+8];   add ecx,dword ptr [MD5_K+8];   rol ecx,17; add ecx,edx
  mov esi,edx; xor esi,eax; and esi,ecx; xor esi,eax
  add ebx,esi; add ebx,[edi+12];  add ebx,dword ptr [MD5_K+12];  rol ebx,22; add ebx,ecx
  mov esi,ecx; xor esi,edx; and esi,ebx; xor esi,edx
  add eax,esi; add eax,[edi+16];  add eax,dword ptr [MD5_K+16];  rol eax,7;  add eax,ebx
  mov esi,ebx; xor esi,ecx; and esi,eax; xor esi,ecx
  add edx,esi; add edx,[edi+20];  add edx,dword ptr [MD5_K+20];  rol edx,12; add edx,eax
  mov esi,eax; xor esi,ebx; and esi,edx; xor esi,ebx
  add ecx,esi; add ecx,[edi+24];  add ecx,dword ptr [MD5_K+24];  rol ecx,17; add ecx,edx
  mov esi,edx; xor esi,eax; and esi,ecx; xor esi,eax
  add ebx,esi; add ebx,[edi+28];  add ebx,dword ptr [MD5_K+28];  rol ebx,22; add ebx,ecx
  mov esi,ecx; xor esi,edx; and esi,ebx; xor esi,edx
  add eax,esi; add eax,[edi+32];  add eax,dword ptr [MD5_K+32];  rol eax,7;  add eax,ebx
  mov esi,ebx; xor esi,ecx; and esi,eax; xor esi,ecx
  add edx,esi; add edx,[edi+36];  add edx,dword ptr [MD5_K+36];  rol edx,12; add edx,eax
  mov esi,eax; xor esi,ebx; and esi,edx; xor esi,ebx
  add ecx,esi; add ecx,[edi+40];  add ecx,dword ptr [MD5_K+40];  rol ecx,17; add ecx,edx
  mov esi,edx; xor esi,eax; and esi,ecx; xor esi,eax
  add ebx,esi; add ebx,[edi+44];  add ebx,dword ptr [MD5_K+44];  rol ebx,22; add ebx,ecx
  mov esi,ecx; xor esi,edx; and esi,ebx; xor esi,edx
  add eax,esi; add eax,[edi+48];  add eax,dword ptr [MD5_K+48];  rol eax,7;  add eax,ebx
  mov esi,ebx; xor esi,ecx; and esi,eax; xor esi,ecx
  add edx,esi; add edx,[edi+52];  add edx,dword ptr [MD5_K+52];  rol edx,12; add edx,eax
  mov esi,eax; xor esi,ebx; and esi,edx; xor esi,ebx
  add ecx,esi; add ecx,[edi+56];  add ecx,dword ptr [MD5_K+56];  rol ecx,17; add ecx,edx
  mov esi,edx; xor esi,eax; and esi,ecx; xor esi,eax
  add ebx,esi; add ebx,[edi+60];  add ebx,dword ptr [MD5_K+60];  rol ebx,22; add ebx,ecx

  // ── Round 2: F = C xor (D and (B xor C)) ──
  mov esi,ebx; xor esi,ecx; and esi,edx; xor esi,ecx
  add eax,esi; add eax,[edi+4];   add eax,dword ptr [MD5_K+64];  rol eax,5;  add eax,ebx
  mov esi,eax; xor esi,ebx; and esi,ecx; xor esi,ebx
  add edx,esi; add edx,[edi+24];  add edx,dword ptr [MD5_K+68];  rol edx,9;  add edx,eax
  mov esi,edx; xor esi,eax; and esi,ebx; xor esi,eax
  add ecx,esi; add ecx,[edi+44];  add ecx,dword ptr [MD5_K+72];  rol ecx,14; add ecx,edx
  mov esi,ecx; xor esi,edx; and esi,eax; xor esi,edx
  add ebx,esi; add ebx,[edi];     add ebx,dword ptr [MD5_K+76];  rol ebx,20; add ebx,ecx
  mov esi,ebx; xor esi,ecx; and esi,edx; xor esi,ecx
  add eax,esi; add eax,[edi+20];  add eax,dword ptr [MD5_K+80];  rol eax,5;  add eax,ebx
  mov esi,eax; xor esi,ebx; and esi,ecx; xor esi,ebx
  add edx,esi; add edx,[edi+40];  add edx,dword ptr [MD5_K+84];  rol edx,9;  add edx,eax
  mov esi,edx; xor esi,eax; and esi,ebx; xor esi,eax
  add ecx,esi; add ecx,[edi+60];  add ecx,dword ptr [MD5_K+88];  rol ecx,14; add ecx,edx
  mov esi,ecx; xor esi,edx; and esi,eax; xor esi,edx
  add ebx,esi; add ebx,[edi+16];  add ebx,dword ptr [MD5_K+92];  rol ebx,20; add ebx,ecx
  mov esi,ebx; xor esi,ecx; and esi,edx; xor esi,ecx
  add eax,esi; add eax,[edi+36];  add eax,dword ptr [MD5_K+96];  rol eax,5;  add eax,ebx
  mov esi,eax; xor esi,ebx; and esi,ecx; xor esi,ebx
  add edx,esi; add edx,[edi+56];  add edx,dword ptr [MD5_K+100]; rol edx,9;  add edx,eax
  mov esi,edx; xor esi,eax; and esi,ebx; xor esi,eax
  add ecx,esi; add ecx,[edi+12];  add ecx,dword ptr [MD5_K+104]; rol ecx,14; add ecx,edx
  mov esi,ecx; xor esi,edx; and esi,eax; xor esi,edx
  add ebx,esi; add ebx,[edi+32];  add ebx,dword ptr [MD5_K+108]; rol ebx,20; add ebx,ecx
  mov esi,ebx; xor esi,ecx; and esi,edx; xor esi,ecx
  add eax,esi; add eax,[edi+52];  add eax,dword ptr [MD5_K+112]; rol eax,5;  add eax,ebx
  mov esi,eax; xor esi,ebx; and esi,ecx; xor esi,ebx
  add edx,esi; add edx,[edi+8];   add edx,dword ptr [MD5_K+116]; rol edx,9;  add edx,eax
  mov esi,edx; xor esi,eax; and esi,ebx; xor esi,eax
  add ecx,esi; add ecx,[edi+28];  add ecx,dword ptr [MD5_K+120]; rol ecx,14; add ecx,edx
  mov esi,ecx; xor esi,edx; and esi,eax; xor esi,edx
  add ebx,esi; add ebx,[edi+48];  add ebx,dword ptr [MD5_K+124]; rol ebx,20; add ebx,ecx

  // ── Round 3: F = B xor C xor D ──
  mov esi,ebx; xor esi,ecx; xor esi,edx
  add eax,esi; add eax,[edi+20];  add eax,dword ptr [MD5_K+128]; rol eax,4;  add eax,ebx
  mov esi,eax; xor esi,ebx; xor esi,ecx
  add edx,esi; add edx,[edi+32];  add edx,dword ptr [MD5_K+132]; rol edx,11; add edx,eax
  mov esi,edx; xor esi,eax; xor esi,ebx
  add ecx,esi; add ecx,[edi+44];  add ecx,dword ptr [MD5_K+136]; rol ecx,16; add ecx,edx
  mov esi,ecx; xor esi,edx; xor esi,eax
  add ebx,esi; add ebx,[edi+56];  add ebx,dword ptr [MD5_K+140]; rol ebx,23; add ebx,ecx
  mov esi,ebx; xor esi,ecx; xor esi,edx
  add eax,esi; add eax,[edi+4];   add eax,dword ptr [MD5_K+144]; rol eax,4;  add eax,ebx
  mov esi,eax; xor esi,ebx; xor esi,ecx
  add edx,esi; add edx,[edi+16];  add edx,dword ptr [MD5_K+148]; rol edx,11; add edx,eax
  mov esi,edx; xor esi,eax; xor esi,ebx
  add ecx,esi; add ecx,[edi+28];  add ecx,dword ptr [MD5_K+152]; rol ecx,16; add ecx,edx
  mov esi,ecx; xor esi,edx; xor esi,eax
  add ebx,esi; add ebx,[edi+40];  add ebx,dword ptr [MD5_K+156]; rol ebx,23; add ebx,ecx
  mov esi,ebx; xor esi,ecx; xor esi,edx
  add eax,esi; add eax,[edi+52];  add eax,dword ptr [MD5_K+160]; rol eax,4;  add eax,ebx
  mov esi,eax; xor esi,ebx; xor esi,ecx
  add edx,esi; add edx,[edi];     add edx,dword ptr [MD5_K+164]; rol edx,11; add edx,eax
  mov esi,edx; xor esi,eax; xor esi,ebx
  add ecx,esi; add ecx,[edi+12];  add ecx,dword ptr [MD5_K+168]; rol ecx,16; add ecx,edx
  mov esi,ecx; xor esi,edx; xor esi,eax
  add ebx,esi; add ebx,[edi+24];  add ebx,dword ptr [MD5_K+172]; rol ebx,23; add ebx,ecx
  mov esi,ebx; xor esi,ecx; xor esi,edx
  add eax,esi; add eax,[edi+36];  add eax,dword ptr [MD5_K+176]; rol eax,4;  add eax,ebx
  mov esi,eax; xor esi,ebx; xor esi,ecx
  add edx,esi; add edx,[edi+48];  add edx,dword ptr [MD5_K+180]; rol edx,11; add edx,eax
  mov esi,edx; xor esi,eax; xor esi,ebx
  add ecx,esi; add ecx,[edi+60];  add ecx,dword ptr [MD5_K+184]; rol ecx,16; add ecx,edx
  mov esi,ecx; xor esi,edx; xor esi,eax
  add ebx,esi; add ebx,[edi+8];   add ebx,dword ptr [MD5_K+188]; rol ebx,23; add ebx,ecx

  // ── Round 4: F = C xor (B or (not D)) ──
  mov esi,edx; not esi; or esi,ebx; xor esi,ecx
  add eax,esi; add eax,[edi];     add eax,dword ptr [MD5_K+192]; rol eax,6;  add eax,ebx
  mov esi,ecx; not esi; or esi,eax; xor esi,ebx
  add edx,esi; add edx,[edi+28];  add edx,dword ptr [MD5_K+196]; rol edx,10; add edx,eax
  mov esi,ebx; not esi; or esi,edx; xor esi,eax
  add ecx,esi; add ecx,[edi+56];  add ecx,dword ptr [MD5_K+200]; rol ecx,15; add ecx,edx
  mov esi,eax; not esi; or esi,ecx; xor esi,edx
  add ebx,esi; add ebx,[edi+20];  add ebx,dword ptr [MD5_K+204]; rol ebx,21; add ebx,ecx
  mov esi,edx; not esi; or esi,ebx; xor esi,ecx
  add eax,esi; add eax,[edi+48];  add eax,dword ptr [MD5_K+208]; rol eax,6;  add eax,ebx
  mov esi,ecx; not esi; or esi,eax; xor esi,ebx
  add edx,esi; add edx,[edi+12];  add edx,dword ptr [MD5_K+212]; rol edx,10; add edx,eax
  mov esi,ebx; not esi; or esi,edx; xor esi,eax
  add ecx,esi; add ecx,[edi+40];  add ecx,dword ptr [MD5_K+216]; rol ecx,15; add ecx,edx
  mov esi,eax; not esi; or esi,ecx; xor esi,edx
  add ebx,esi; add ebx,[edi+4];   add ebx,dword ptr [MD5_K+220]; rol ebx,21; add ebx,ecx
  mov esi,edx; not esi; or esi,ebx; xor esi,ecx
  add eax,esi; add eax,[edi+32];  add eax,dword ptr [MD5_K+224]; rol eax,6;  add eax,ebx
  mov esi,ecx; not esi; or esi,eax; xor esi,ebx
  add edx,esi; add edx,[edi+60];  add edx,dword ptr [MD5_K+228]; rol edx,10; add edx,eax
  mov esi,ebx; not esi; or esi,edx; xor esi,eax
  add ecx,esi; add ecx,[edi+24];  add ecx,dword ptr [MD5_K+232]; rol ecx,15; add ecx,edx
  mov esi,eax; not esi; or esi,ecx; xor esi,edx
  add ebx,esi; add ebx,[edi+52];  add ebx,dword ptr [MD5_K+236]; rol ebx,21; add ebx,ecx
  mov esi,edx; not esi; or esi,ebx; xor esi,ecx
  add eax,esi; add eax,[edi+16];  add eax,dword ptr [MD5_K+240]; rol eax,6;  add eax,ebx
  mov esi,ecx; not esi; or esi,eax; xor esi,ebx
  add edx,esi; add edx,[edi+44];  add edx,dword ptr [MD5_K+244]; rol edx,10; add edx,eax
  mov esi,ebx; not esi; or esi,edx; xor esi,eax
  add ecx,esi; add ecx,[edi+8];   add ecx,dword ptr [MD5_K+248]; rol ecx,15; add ecx,edx
  mov esi,eax; not esi; or esi,ecx; xor esi,edx
  add ebx,esi; add ebx,[edi+36];  add ebx,dword ptr [MD5_K+252]; rol ebx,21; add ebx,ecx

  add [ebp],    eax
  add [ebp+4],  ebx
  add [ebp+8],  ecx
  add [ebp+12], edx
  add edi, 64
  dec dword ptr [esp]
  jnz @@blk
  pop ecx
@@done:
  pop ebp
  pop edi
  pop esi
  pop ebx
end;
{$ELSE}
begin
  // Pascal 폴백 (CPUX64/CPUX86 외 플랫폼)
  var LM := PCardinal(ABlock);

  for var LBlk := 0 to ABlocks - 1 do
  begin
    var A := AState[0];
    var B := AState[1];
    var C := AState[2];
    var D := AState[3];

    for var I := 0 to 15 do
    begin
      var LF := (B and C) or ((not B) and D);
      var LTmp := D;
      D := C;
      C := B;
      B := B + MD5RolDW(A + LF + LM[I] + MD5_K[I], MD5_S1[I and 3]);
      A := LTmp;
    end;

    for var I := 0 to 15 do
    begin
      var LG := (5 * I + 1) and 15;
      var LF := (B and D) or (C and (not D));
      var LTmp := D;
      D := C;
      C := B;
      B := B + MD5RolDW(A + LF + LM[LG] + MD5_K[16 + I], MD5_S2[I and 3]);
      A := LTmp;
    end;

    for var I := 0 to 15 do
    begin
      var LG := (3 * I + 5) and 15;
      var LF := B xor C xor D;
      var LTmp := D;
      D := C;
      C := B;
      B := B + MD5RolDW(A + LF + LM[LG] + MD5_K[32 + I], MD5_S3[I and 3]);
      A := LTmp;
    end;

    for var I := 0 to 15 do
    begin
      var LG := (7 * I) and 15;
      var LF := C xor (B or (not D));
      var LTmp := D;
      D := C;
      C := B;
      B := B + MD5RolDW(A + LF + LM[LG] + MD5_K[48 + I], MD5_S4[I and 3]);
      A := LTmp;
    end;

    Inc(AState[0], A);
    Inc(AState[1], B);
    Inc(AState[2], C);
    Inc(AState[3], D);

    Inc(LM, 16);
  end;
end;
{$IFEND}

{$REGION 'TMD5Value'}
procedure TMD5Value.Init;
begin
  FState[0] := $67452301;
  FState[1] := $efcdab89;
  FState[2] := $98badcfe;
  FState[3] := $10325476;
  FBufLen := 0;
  FTotalLen := 0;
end;

procedure TMD5Value.Transform(ABlock: PByte; ABlocks: NativeInt);
begin
  MD5TransformBlocks(@FState[0], ABlock, ABlocks);
end;

procedure TMD5Value.Update(const AData; ASize: NativeInt);
begin
  if ASize <= 0 then
  begin
    Exit;
  end;

  var LSrc := PByte(@AData);
  Inc(FTotalLen, UInt64(ASize));

  // 1) 직전 잔여 버퍼가 있으면 한 블록을 채워 처리
  if FBufLen > 0 then
  begin
    var LNeed := 64 - FBufLen;
    if ASize < LNeed then
    begin
      Move(LSrc^, FBuffer[FBufLen], ASize);
      Inc(FBufLen, ASize);
      Exit;
    end;

    Move(LSrc^, FBuffer[FBufLen], LNeed);
    Transform(@FBuffer[0], 1);
    Inc(LSrc, LNeed);
    Dec(ASize, LNeed);
    FBufLen := 0;
  end;

  // 2) 소스에서 꽉 찬 블록들을 직접 처리(복사 없이)
  if ASize >= 64 then
  begin
    var LBlocks := ASize div 64;
    Transform(LSrc, LBlocks);
    var LDone := LBlocks * 64;
    Inc(LSrc, LDone);
    Dec(ASize, LDone);
  end;

  // 3) 남은 1..63 바이트는 버퍼에 보관
  if ASize > 0 then
  begin
    Move(LSrc^, FBuffer[0], ASize);
    FBufLen := ASize;
  end;
end;

function TMD5Value.Final: TMD5Digest;
begin
  // 비트 길이를 패딩 전에 확정
  var LBitLen := FTotalLen * 8;

  // 0x80 + 0 패딩으로 56 mod 64 까지 채운 뒤 8바이트 길이 추가
  var LPad: array[0..71] of Byte;
  FillChar(LPad, SizeOf(LPad), 0);
  LPad[0] := $80;

  var LPadLen: Integer;
  if FBufLen < 56 then
  begin
    LPadLen := 56 - FBufLen;
  end
  else
  begin
    LPadLen := 120 - FBufLen;
  end;

  Update(LPad[0], LPadLen);

  // 길이(비트, 리틀엔디언 8바이트)
  var LLenBytes: array[0..7] of Byte;
  PUInt64(@LLenBytes[0])^ := LBitLen;
  Update(LLenBytes[0], 8);

  // 이 시점에 블록 정렬(FBufLen=0). 상태를 LE 바이트로 그대로 출력 = MD5 다이제스트.
  Move(FState[0], Result[0], 16);
end;
{$ENDREGION}

{$REGION 'TMD5'}
class function TMD5.HashData(const AData; ASize: NativeInt): TMD5Digest;
begin
  var LCtx: TMD5Value;
  LCtx.Init;
  LCtx.Update(AData, ASize);
  Result := LCtx.Final;
end;

class function TMD5.HashBytes(const ABytes: TBytes): TMD5Digest;
begin
  if Length(ABytes) = 0 then
  begin
    Result := HashData(Pointer(nil)^, 0);
    Exit;
  end;

  Result := HashData(ABytes[0], Length(ABytes));
end;

class function TMD5.HashString(const AStr: string): TMD5Digest;
begin
  var LUtf8 := TEncoding.UTF8.GetBytes(AStr);
  Result := HashBytes(LUtf8);
end;

class function TMD5.HashStream(const AStream: TStream): TMD5Digest;
var
  LRead: NativeInt;
begin
  var LCtx: TMD5Value;
  LCtx.Init;

  var LBuf: TBytes;
  SetLength(LBuf, MD5_READ_CHUNK);
  repeat
    LRead := AStream.Read(LBuf[0], MD5_READ_CHUNK);
    if LRead > 0 then
    begin
      LCtx.Update(LBuf[0], LRead);
    end;
  until LRead <= 0;

  Result := LCtx.Final;
end;

class function TMD5.HashFile(const AFileName: string): TMD5Digest;
begin
  var LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := HashStream(LStream);
  finally
    LStream.Free;
  end;
end;

class function TMD5.ToHex(const ADigest: TMD5Digest): string;
const
  HEX: array[0..15] of Char = ('0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'a', 'b', 'c', 'd', 'e', 'f');
begin
  SetLength(Result, 32);
  for var I := 0 to 15 do
  begin
    Result[I * 2 + 1] := HEX[ADigest[I] shr 4];
    Result[I * 2 + 2] := HEX[ADigest[I] and 15];
  end;
end;

class function TMD5.HashFileHex(const AFileName: string): string;
begin
  Result := ToHex(HashFile(AFileName));
end;

class function TMD5.HashFiles(const AFileNames: TArray<string>; AWorkers: Integer): TArray<TMD5Digest>;
begin
  var LCount := Length(AFileNames);
  SetLength(Result, LCount);
  if LCount = 0 then
  begin
    Exit;
  end;

  if AWorkers <= 0 then
  begin
    AWorkers := TThread.ProcessorCount;
  end;

  // 단일 파일/워커 1개면 순차 처리
  if (AWorkers <= 1) or (LCount = 1) then
  begin
    for var I := 0 to LCount - 1 do
    begin
      Result[I] := HashFile(AFileNames[I]);
    end;

    Exit;
  end;

  // 클로저 캡처를 위해 var 블록 지역으로 복사(동일 배열 참조 — 스레드는 disjoint 인덱스만 기록)
  var LFiles := AFileNames;
  var LRes := Result;
  TParallel.&For(0, LCount - 1,
    procedure(I: Integer)
    begin
      LRes[I] := HashFile(LFiles[I]);
    end);
end;

class function TMD5.HashFilesHex(const AFileNames: TArray<string>; AWorkers: Integer): TArray<string>;
begin
  var LDigests := HashFiles(AFileNames, AWorkers);
  SetLength(Result, Length(LDigests));
  for var I := 0 to High(LDigests) do
  begin
    Result[I] := ToHex(LDigests[I]);
  end;
end;
{$ENDREGION}
{$ENDREGION}

initialization
  BuildCrcTables;

end.
