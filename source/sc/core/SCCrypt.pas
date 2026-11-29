/// <summary>
///   암호 facade (1단계: Windows CNG + RTL + DPAPI, 무-의존).
///     해시/HMAC/Base64/Hex = RTL, AES-256-GCM(비번)·PBKDF2·보안RNG = CNG(bcrypt.dll, 시스템),
///     DPAPI = crypt32.dll. 모던 알고리즘(Argon2/Ed25519/XChaCha20)은 2단계 sc_crypt.dll(libsodium).
///     모든 메서드 thread-safe(공유 가변상태 없음, 호출별 핸들).
/// </summary>
unit SCCrypt;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

resourcestring
  SNtStatusFailed = '%s 실패 (NTSTATUS=0x%.8x)';
  SLibsodiumNotAvailable = 'sc_crypt.dll(libsodium) 미탑재 — 모던 암호 불가';
  SAes256KeyMustBe32Bytes = 'AES-256 키는 32바이트';
  SAesGcmNonceMustBe12Bytes = 'AES-GCM nonce 는 12바이트';
  SDecryptFailedWrongPasswordOrTampered = '복호 실패(비번 오류 또는 변조)';
  SInvalidCiphertextHeaderNotSCC1 = '잘못된 암호문 헤더(SCC1 아님)';
  SAesGcmTagMustBe16Bytes = 'AES-GCM 인증 태그는 16바이트';
  SHexDecodeOddLength = 'HexDecode: 입력 길이가 홀수입니다(유효한 hex 아님)';
  SHexDecodeInvalidChar = 'HexDecode: 유효하지 않은 hex 문자(위치 %d)';
  SDpapiProtectFailed = 'DPAPI Protect 실패';
  SDpapiUnprotectFailed = 'DPAPI Unprotect 실패';
  SArgon2idHashFailed = 'Argon2id 해시 실패';
  SEd25519KeyPairGenFailed = 'Ed25519 키쌍 생성 실패';
  SEd25519PrivateKeyMustBe64Bytes = 'Ed25519 개인키는 64바이트';
  SSignFailed = '서명 실패';
  SSecretboxKeyNonceSizeRequired = 'key=32B, nonce=24B 필요';
  SSecretboxFailed = 'secretbox 실패';
  SArgumentError = '인자 오류';
  SSecretboxDecryptFailedAuthFailed = 'secretbox 복호 실패(인증 실패)';

type
  /// <summary>
  ///   해시 알고리즘.
  /// </summary>
  TSCHashAlgo = (haMD5, haSHA1, haSHA256, haSHA384, haSHA512);

  /// <summary>
  ///   DPAPI 보호 범위.
  /// </summary>
  TSCDPAPIScope = (dsUser, dsMachine);

  /// <summary>암호화·복호화 실패나 잘못된 암호문·16진수 입력 등을 보고하는 예외.</summary>
  ESCCryptError = class(Exception);

  /// <summary>
  ///   암호 프리미티브(클래스 메서드 전용).
  /// </summary>
  TSCCrypt = class
  public
    { ── 해시/HMAC (RTL) ── }
    /// <summary>
    ///   해시 바이트.
    /// </summary>
    class function  Hash(const AData: TBytes; AAlgo: TSCHashAlgo = haSHA256): TBytes; static;
    /// <summary>
    ///   해시 소문자 hex.
    /// </summary>
    class function  HashHex(const AData: TBytes; AAlgo: TSCHashAlgo = haSHA256): string; static;
    /// <summary>
    ///   UTF-8 문자열 해시 hex.
    /// </summary>
    class function  HashString(const AText: string; AAlgo: TSCHashAlgo = haSHA256): string; static;
    /// <summary>
    ///   HMAC 바이트.
    /// </summary>
    class function  HMAC(const AData, AKey: TBytes; AAlgo: TSCHashAlgo = haSHA256): TBytes; static;

    { ── 난수/KDF (CNG) ── }
    /// <summary>
    ///   보안 난수 바이트(BCryptGenRandom).
    /// </summary>
    class function  RandomBytes(ALen: Integer): TBytes; static;
    /// <summary>
    ///   PBKDF2 키 유도(CNG).
    /// </summary>
    class function  PBKDF2(const APassword, ASalt: TBytes; AIterations, ADkLen: Integer; AAlgo: TSCHashAlgo = haSHA256): TBytes; static;

    { ── 대칭 암호(비번 기반, AES-256-GCM, 인증) ── }
    /// <summary>
    ///   비번으로 암호화. 출력=자기기술(SCC1|iters|salt|nonce|tag|cipher). 무결성 보장.
    /// </summary>
    class function  Encrypt(const APlain: TBytes; const APassword: string; AIterations: Integer = 200000): TBytes; static;
    /// <summary>
    ///   Encrypt 결과 복호. 비번 오류/변조 시 예외.
    /// </summary>
    class function  Decrypt(const ABlob: TBytes; const APassword: string): TBytes; static;
    /// <summary>
    ///   UTF-8 문자열 암호화.
    /// </summary>
    class function  EncryptString(const AText, APassword: string): TBytes; static;
    /// <summary>
    ///   문자열 복호.
    /// </summary>
    class function  DecryptString(const ABlob: TBytes; const APassword: string): string; static;

    { ── 원시 AES-256-GCM (key 32B, nonce 12B) ── }
    /// <summary>
    ///   AES-256-GCM 암호화. 반환=ciphertext, ATag(16B) out.
    /// </summary>
    class function  EncryptGCM(const APlain, AKey, ANonce: TBytes; out ATag: TBytes): TBytes; static;
    /// <summary>
    ///   AES-256-GCM 복호. 태그 불일치 시 예외.
    /// </summary>
    class function  DecryptGCM(const ACipher, AKey, ANonce, ATag: TBytes): TBytes; static;

    { ── 인코딩 (RTL) ── }
    /// <summary>바이트 배열을 줄바꿈 없이 표준 Base64 문자열로 인코딩. 필요한 경우 = 패딩 추가.</summary>
    class function  Base64Encode(const AData: TBytes): string; static;
    /// <summary>표준 또는 URL-safe Base64 문자열을 바이트 배열로 변환. 공백과 줄바꿈은 무시.</summary>
    /// <remarks>주의: 첫 = 뒤의 문자는 검사 없이 무시한다.</remarks>
    class function  Base64Decode(const AText: string): TBytes; static;
    /// <summary>각 바이트를 두 자리 소문자 16진수로 이어 붙인 문자열.</summary>
    class function  HexEncode(const AData: TBytes): string; static;
    /// <summary>대소문자 구분 없이 16진수 두 자리씩 바이트로 변환. 홀수 길이 또는 변환 실패 시 ESCCryptError.</summary>
    /// <remarks>주의: 16진수 한 자리 뒤에 널 문자(#0)가 오면 한 자리 값으로 변환된다.</remarks>
    class function  HexDecode(const AText: string): TBytes; static;

    { ── DPAPI (crypt32, 비번 불요 — 사용자/머신 종속) ── }
    /// <summary>
    ///   DPAPI 보호.
    /// </summary>
    class function  ProtectData(const AData: TBytes; AScope: TSCDPAPIScope = dsUser): TBytes; static;
    /// <summary>
    ///   DPAPI 해제.
    /// </summary>
    class function  UnprotectData(const AData: TBytes): TBytes; static;
    /// <summary>
    ///   DPAPI 보호 — 추가 엔트로피를 함께 건다.
    /// </summary>
    /// <param name="AData">감쌀 바이트.</param>
    /// <param name="AEntropy">추가 엔트로피. 풀 때 같은 값을 줘야 한다.</param>
    /// <param name="AScope">보호 범위. 기본 사용자.</param>
    /// <returns>감싼 바이트.</returns>
    /// <exception cref="ESCCryptError">CryptProtectData 가 실패한 경우</exception>
    /// <remarks>같은 사용자의 다른 프로그램이 파일을 읽어도 엔트로피를 모르면 CryptUnprotectData 한 번으로는
    ///   풀리지 않는다 — 막는 것은 「아무 DPAPI 블롭이나 풀어 보는」 범용 도구까지다.</remarks>
    class function  ProtectDataWithEntropy(const AData, AEntropy: TBytes; AScope: TSCDPAPIScope = dsUser): TBytes; static;
    /// <summary>
    ///   ProtectDataWithEntropy 로 감싼 바이트를 푼다.
    /// </summary>
    /// <param name="AData">감싼 바이트.</param>
    /// <param name="AEntropy">감쌀 때 준 엔트로피.</param>
    /// <returns>원래 바이트.</returns>
    /// <exception cref="ESCCryptError">엔트로피가 다르거나, 다른 사용자·PC 의 블롭이거나, 깨진 경우</exception>
    class function  UnprotectDataWithEntropy(const AData, AEntropy: TBytes): TBytes; static;

    { ── 모던(libsodium, sc_crypt.dll — 없으면 미가용) ── }
    /// <summary>
    ///   sc_crypt.dll(libsodium) 사용 가능 여부.
    /// </summary>
    class function  ModernAvailable: Boolean; static;
    /// <summary>
    ///   Argon2id 비밀번호 해시(저장용 self-contained 문자열). 비번 저장에 PBKDF2 보다 강함.
    /// </summary>
    class function  PasswordHash(const APassword: string): string; static;
    /// <summary>
    ///   Argon2id 해시 검증.
    /// </summary>
    class function  PasswordVerify(const AHash, APassword: string): Boolean; static;
    /// <summary>
    ///   Ed25519 키쌍 생성(APublicKey 32B, APrivateKey 64B).
    /// </summary>
    class procedure SignKeypair(out APublicKey, APrivateKey: TBytes); static;
    /// <summary>
    ///   Ed25519 서명(64B).
    /// </summary>
    class function  Sign(const AMsg, APrivateKey: TBytes): TBytes; static;
    /// <summary>
    ///   Ed25519 검증.
    /// </summary>
    class function  Verify(const AMsg, ASignature, APublicKey: TBytes): Boolean; static;
    /// <summary>
    ///   secretbox(XSalsa20-Poly1305) 암호화. AKey32(32B)+ANonce24(24B). 출력=cipher+MAC.
    /// </summary>
    class function  SecretBox(const APlain, AKey32, ANonce24: TBytes): TBytes; static;
    /// <summary>
    ///   secretbox 복호. 인증 실패 시 예외.
    /// </summary>
    class function  SecretBoxOpen(const ABox, AKey32, ANonce24: TBytes): TBytes; static;

    { ── API 키 보호 (DPAPI 래퍼) ── }
    /// <summary>
    ///   API 키를 DPAPI(dsUser)로 암호화하여 Base64 문자열로 반환합니다.
    ///   빈 입력이면 빈 문자열을 반환합니다.
    /// </summary>
    class function  EncryptAPIKey(const AKey: string): string; static;
    /// <summary>
    ///   Base64 인코딩된 DPAPI 암호문을 복호화합니다. DPAPI 복호화 실패 시 빈 문자열을
    ///   반환하고(마이그레이션 호환), Base64 가 아니면 평문 레거시 값으로 간주해 그대로 반환합니다.
    /// </summary>
    class function  DecryptAPIKey(const AEncrypted: string): string; static;
    /// <summary>
    ///   가장 최근 DecryptAPIKey 호출 이후 최소 1건 복호화 실패가 있었는지 반환하고
    ///   플래그를 리셋합니다(사용자 프로필/머신 변경으로 전체 키 손실 시 1회성 안내용).
    /// </summary>
    class function  ConsumeDecryptFailureFlag: Boolean; static;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  System.Hash,
  SCBase64,
  SCCrashReport,
  SCDllLoader,
  SCHash,
  SCLang,
  SCUtils;
{$ENDREGION}

{$REGION 'CNG (bcrypt.dll) 바인딩'}
const
  bcrypt = 'bcrypt.dll';
  BCRYPT_AES_ALGORITHM    = 'AES';
  BCRYPT_SHA256_ALGORITHM = 'SHA256';
  BCRYPT_SHA1_ALGORITHM   = 'SHA1';
  BCRYPT_SHA512_ALGORITHM = 'SHA512';
  BCRYPT_CHAINING_MODE    = 'ChainingMode';
  BCRYPT_CHAIN_MODE_GCM   = 'ChainingModeGCM';
  BCRYPT_OBJECT_LENGTH    = 'ObjectLength';
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;
  BCRYPT_AUTH_MODE_CHAIN_CALLS_FLAG = $00000001;
  BCRYPT_INIT_AUTH_MODE_INFO_VERSION = 1;

type
  BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO = record
    cbSize: ULONG;
    dwInfoVersion: ULONG;
    pbNonce: PByte;     cbNonce: ULONG;
    pbAuthData: PByte;  cbAuthData: ULONG;
    pbTag: PByte;       cbTag: ULONG;
    pbMacContext: PByte; cbMacContext: ULONG;
    cbAAD: ULONG;
    cbData: UInt64;
    dwFlags: ULONG;
  end;

function BCryptOpenAlgorithmProvider(out phAlgorithm: THandle; pszAlgId, pszImplementation: PWideChar; dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptCloseAlgorithmProvider(hAlgorithm: THandle; dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptGenRandom(hAlgorithm: THandle; pbBuffer: PByte; cbBuffer, dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptSetProperty(hObject: THandle; pszProperty: PWideChar; pbInput: PByte; cbInput, dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptGetProperty(hObject: THandle; pszProperty: PWideChar; pbOutput: PByte; cbOutput: ULONG; out pcbResult: ULONG; dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptGenerateSymmetricKey(hAlgorithm: THandle; out phKey: THandle; pbKeyObject: PByte; cbKeyObject: ULONG; pbSecret: PByte; cbSecret, dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptDestroyKey(hKey: THandle): Integer; stdcall; external bcrypt;
function BCryptEncrypt(hKey: THandle; pbInput: PByte; cbInput: ULONG; pPaddingInfo: Pointer; pbIV: PByte; cbIV: ULONG; pbOutput: PByte; cbOutput: ULONG; out pcbResult: ULONG; dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptDecrypt(hKey: THandle; pbInput: PByte; cbInput: ULONG; pPaddingInfo: Pointer; pbIV: PByte; cbIV: ULONG; pbOutput: PByte; cbOutput: ULONG; out pcbResult: ULONG; dwFlags: ULONG): Integer; stdcall; external bcrypt;
function BCryptDeriveKeyPBKDF2(hPrf: THandle; pbPassword: PByte; cbPassword: ULONG; pbSalt: PByte; cbSalt: ULONG; cIterations: UInt64; pbDerivedKey: PByte; cbDerivedKey, dwFlags: ULONG): Integer; stdcall; external bcrypt;

{ crypt32 DPAPI }
type
  DATA_BLOB = record
    cbData: DWORD;
    pbData: PByte;
  end;

const
  crypt32 = 'crypt32.dll';
  CRYPTPROTECT_UI_FORBIDDEN  = $1;
  CRYPTPROTECT_LOCAL_MACHINE = $4;

function CryptProtectData(pDataIn: Pointer; szDescr: PWideChar; pOptionalEntropy: Pointer; pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: Pointer): BOOL; stdcall; external crypt32;
function CryptUnprotectData(pDataIn: Pointer; ppszDescr: Pointer; pOptionalEntropy: Pointer; pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: Pointer): BOOL; stdcall; external crypt32;

procedure CheckNT(AStatus: Integer; const AWhat: string);
begin
  if AStatus <> 0 then
    raise ESCCryptError.Create(SRes(@SNtStatusFailed, [AWhat, AStatus]));
end;
{$ENDREGION}

{$REGION 'libsodium (sc_crypt.dll) 동적 바인딩'}
const
  SC7CryptDll = 'sc_crypt.dll';
type
  TSodInit       = function: Integer; stdcall;
  TSodPwHashStr  = function(APassword, AOut: PAnsiChar; AOutCap: Integer): Integer; stdcall;
  TSodPwVerify   = function(AHash, APassword: PAnsiChar): Integer; stdcall;
  TSodSignKeypair= function(APk, ASk: PByte): Integer; stdcall;
  TSodSign       = function(AMsg: Pointer; AMsgLen: Int64; ASk, ASig: PByte): Integer; stdcall;
  TSodVerify     = function(AMsg: Pointer; AMsgLen: Int64; ASig, APk: PByte): Integer; stdcall;
  TSodSecretBox  = function(AMsg: Pointer; AMsgLen: Int64; ANonce, AKey, AOut: PByte): Integer; stdcall;
  TSodBoxOpen    = function(ABox: Pointer; ABoxLen: Int64; ANonce, AKey, AOut: PByte): Int64; stdcall;
var
  GSodInit: TSodInit = nil;
  GSodPwHashStr: TSodPwHashStr = nil;
  GSodPwVerify: TSodPwVerify = nil;
  GSodSignKeypair: TSodSignKeypair = nil;
  GSodSign: TSodSign = nil;
  GSodVerify: TSodVerify = nil;
  GSodSecretBox: TSodSecretBox = nil;
  GSodBoxOpen: TSodBoxOpen = nil;

procedure LoadSodium;
begin
  var LDll := TSCDllLoader.Load(SC7CryptDll);
  if LDll = 0 then
    Exit;

  @GSodInit        := GetProcAddress(LDll, 'Sod_Init');
  @GSodPwHashStr   := GetProcAddress(LDll, 'Sod_PwHashStr');
  @GSodPwVerify    := GetProcAddress(LDll, 'Sod_PwVerify');
  @GSodSignKeypair := GetProcAddress(LDll, 'Sod_SignKeypair');
  @GSodSign        := GetProcAddress(LDll, 'Sod_Sign');
  @GSodVerify      := GetProcAddress(LDll, 'Sod_Verify');
  @GSodSecretBox   := GetProcAddress(LDll, 'Sod_SecretBox');
  @GSodBoxOpen     := GetProcAddress(LDll, 'Sod_SecretBoxOpen');
  if Assigned(GSodInit) then
    GSodInit;
end;

procedure NeedSodium;
begin
  if not Assigned(GSodInit) then
    raise ESCCryptError.Create(SRes(@SLibsodiumNotAvailable));
end;
{$ENDREGION}

{$REGION 'CNG AES-256-GCM 내부'}
function PtrOf(const B: TBytes): PByte; inline;
begin
  if Length(B) > 0 then
    Result := @B[0]
  else
    Result := nil;
end;

procedure GcmCore(AEncrypt: Boolean; const AKey, ANonce, AIn: TBytes; var AOut: TBytes; var ATag: TBytes);
var
  hAlg, hKey: THandle;
  LObjLen, LResult: ULONG;
  LKeyObj: TBytes;
  LInfo: BCRYPT_AUTHENTICATED_CIPHER_MODE_INFO;
begin
  if Length(AKey) <> 32 then
    raise ESCCryptError.Create(SRes(@SAes256KeyMustBe32Bytes));

  // GCM nonce 는 12바이트 고정 (암호화 경로와 일치)
  if Length(ANonce) <> 12 then
    raise ESCCryptError.Create(SRes(@SAesGcmNonceMustBe12Bytes));

  CheckNT(BCryptOpenAlgorithmProvider(hAlg, BCRYPT_AES_ALGORITHM, nil, 0), 'OpenAlg');
  try
    CheckNT(BCryptSetProperty(hAlg, BCRYPT_CHAINING_MODE,
      PByte(PWideChar(BCRYPT_CHAIN_MODE_GCM)),
      (Length(BCRYPT_CHAIN_MODE_GCM) + 1) * SizeOf(WideChar), 0), 'SetGCM');

    CheckNT(BCryptGetProperty(hAlg, BCRYPT_OBJECT_LENGTH, @LObjLen, SizeOf(LObjLen), LResult, 0), 'ObjLen');
    SetLength(LKeyObj, LObjLen);

    CheckNT(BCryptGenerateSymmetricKey(hAlg, hKey, PtrOf(LKeyObj), LObjLen, PtrOf(AKey), Length(AKey), 0), 'GenKey');
    try
      FillChar(LInfo, SizeOf(LInfo), 0);
      LInfo.cbSize := SizeOf(LInfo);
      LInfo.dwInfoVersion := BCRYPT_INIT_AUTH_MODE_INFO_VERSION;
      LInfo.pbNonce := PtrOf(ANonce);
      LInfo.cbNonce := Length(ANonce);

      if AEncrypt then
      begin
        SetLength(ATag, 16);
        LInfo.pbTag := PtrOf(ATag);
        LInfo.cbTag := Length(ATag);
        SetLength(AOut, Length(AIn));
        CheckNT(BCryptEncrypt(hKey, PtrOf(AIn), Length(AIn), @LInfo, nil, 0, PtrOf(AOut), Length(AOut), LResult, 0), 'Encrypt');
        SetLength(AOut, LResult);
      end
      else
      begin
        LInfo.pbTag := PtrOf(ATag);
        LInfo.cbTag := Length(ATag);
        SetLength(AOut, Length(AIn));
        var LStatus := BCryptDecrypt(hKey, PtrOf(AIn), Length(AIn), @LInfo, nil, 0, PtrOf(AOut), Length(AOut), LResult, 0);
        if LStatus <> 0 then
          raise ESCCryptError.Create(SRes(@SDecryptFailedWrongPasswordOrTampered));

        SetLength(AOut, LResult);
      end;
    finally
      BCryptDestroyKey(hKey);
    end;
  finally
    BCryptCloseAlgorithmProvider(hAlg, 0);
    // CNG 키 오브젝트는 확장된 키 스케줄(비밀)을 보유 — 0으로 소거
    if Length(LKeyObj) > 0 then
      FillChar(LKeyObj[0], Length(LKeyObj), 0);
  end;
end;
{$ENDREGION}

{$REGION 'TSCCrypt'}
const
  CMagic: array[0..3] of Byte = (Ord('S'), Ord('C'), Ord('C'), Ord('1'));

class function TSCCrypt.Hash(const AData: TBytes; AAlgo: TSCHashAlgo): TBytes;
var
  LH2: THashSHA2;
  LH1: THashSHA1;
begin
  case AAlgo of
    haMD5:
      begin
        { MD5 구현은 SCHash 로 단일화 — SCCrypt 는 이를 참조한다. }
        var LDigest := TMD5.HashBytes(AData);
        SetLength(Result, SizeOf(LDigest));
        Move(LDigest[0], Result[0], SizeOf(LDigest));
      end;
    haSHA1:
      begin LH1 := THashSHA1.Create; LH1.Update(AData); Result := LH1.HashAsBytes; end;
    haSHA384:
      begin LH2 := THashSHA2.Create(THashSHA2.TSHA2Version.SHA384); LH2.Update(AData); Result := LH2.HashAsBytes; end;
    haSHA512:
      begin LH2 := THashSHA2.Create(THashSHA2.TSHA2Version.SHA512); LH2.Update(AData); Result := LH2.HashAsBytes; end;
  else
    LH2 := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256); LH2.Update(AData); Result := LH2.HashAsBytes;
  end;
end;

class function TSCCrypt.HashHex(const AData: TBytes; AAlgo: TSCHashAlgo): string;
begin
  Result := HexEncode(Hash(AData, AAlgo));
end;

class function TSCCrypt.HashString(const AText: string; AAlgo: TSCHashAlgo): string;
begin
  Result := HashHex(TEncoding.UTF8.GetBytes(AText), AAlgo);
end;

class function TSCCrypt.HMAC(const AData, AKey: TBytes; AAlgo: TSCHashAlgo): TBytes;
begin
  case AAlgo of
    haMD5:    Result := THashMD5.GetHMACAsBytes(AData, AKey);
    haSHA1:   Result := THashSHA1.GetHMACAsBytes(AData, AKey);
    haSHA384: Result := THashSHA2.GetHMACAsBytes(AData, AKey, THashSHA2.TSHA2Version.SHA384);
    haSHA512: Result := THashSHA2.GetHMACAsBytes(AData, AKey, THashSHA2.TSHA2Version.SHA512);
  else
    Result := THashSHA2.GetHMACAsBytes(AData, AKey, THashSHA2.TSHA2Version.SHA256);
  end;
end;

class function TSCCrypt.RandomBytes(ALen: Integer): TBytes;
begin
  SetLength(Result, ALen);
  if ALen > 0 then
    CheckNT(BCryptGenRandom(0, @Result[0], ALen, BCRYPT_USE_SYSTEM_PREFERRED_RNG), 'GenRandom');
end;

class function TSCCrypt.PBKDF2(const APassword, ASalt: TBytes; AIterations, ADkLen: Integer; AAlgo: TSCHashAlgo): TBytes;
var
  hAlg: THandle;
  LAlgId: PWideChar;
begin
  case AAlgo of
    haSHA1:   LAlgId := BCRYPT_SHA1_ALGORITHM;
    haSHA512: LAlgId := BCRYPT_SHA512_ALGORITHM;
  else
    LAlgId := BCRYPT_SHA256_ALGORITHM;
  end;

  CheckNT(BCryptOpenAlgorithmProvider(hAlg, LAlgId, nil, $00000008 { BCRYPT_ALG_HANDLE_HMAC_FLAG }), 'OpenPRF');
  try
    SetLength(Result, ADkLen);
    CheckNT(BCryptDeriveKeyPBKDF2(hAlg, PtrOf(APassword), Length(APassword), PtrOf(ASalt), Length(ASalt), AIterations, PtrOf(Result), ADkLen, 0), 'PBKDF2');
  finally
    BCryptCloseAlgorithmProvider(hAlg, 0);
  end;
end;

class function TSCCrypt.Encrypt(const APlain: TBytes; const APassword: string; AIterations: Integer): TBytes;
var
  LSalt, LNonce, LTag, LCipher, LKey: TBytes;
  LPos: Integer;
begin
  LSalt := RandomBytes(16);
  LNonce := RandomBytes(12);
  LKey := PBKDF2(TEncoding.UTF8.GetBytes(APassword), LSalt, AIterations, 32, haSHA256);
  try
    LCipher := EncryptGCM(APlain, LKey, LNonce, LTag);

    { SCC1(4) | iters(4) | salt(16) | nonce(12) | tag(16) | cipher }
    SetLength(Result, 4 + 4 + 16 + 12 + 16 + Length(LCipher));
    Move(CMagic[0], Result[0], 4);
    var LIt: UInt32 := AIterations;
    Move(LIt, Result[4], 4);
    Move(LSalt[0], Result[8], 16);
    Move(LNonce[0], Result[24], 12);
    Move(LTag[0], Result[36], 16);
    LPos := 52;
    if Length(LCipher) > 0 then
      Move(LCipher[0], Result[LPos], Length(LCipher));
  finally
    // 유도된 대칭키는 비밀 — 스코프 이탈 전 0으로 소거
    if Length(LKey) > 0 then
      FillChar(LKey[0], Length(LKey), 0);
  end;
end;

class function TSCCrypt.Decrypt(const ABlob: TBytes; const APassword: string): TBytes;
var
  LSalt, LNonce, LTag, LCipher, LKey: TBytes;
  LIt: UInt32;
begin
  if (Length(ABlob) < 52) or (ABlob[0] <> CMagic[0]) or (ABlob[1] <> CMagic[1]) or (ABlob[2] <> CMagic[2]) or (ABlob[3] <> CMagic[3]) then
    raise ESCCryptError.Create(SRes(@SInvalidCiphertextHeaderNotSCC1));

  Move(ABlob[4], LIt, 4);
  SetLength(LSalt, 16);  Move(ABlob[8], LSalt[0], 16);
  SetLength(LNonce, 12); Move(ABlob[24], LNonce[0], 12);
  SetLength(LTag, 16);   Move(ABlob[36], LTag[0], 16);
  SetLength(LCipher, Length(ABlob) - 52);
  if Length(LCipher) > 0 then
    Move(ABlob[52], LCipher[0], Length(LCipher));

  LKey := PBKDF2(TEncoding.UTF8.GetBytes(APassword), LSalt, LIt, 32, haSHA256);
  try
    Result := DecryptGCM(LCipher, LKey, LNonce, LTag);
  finally
    // 유도된 대칭키는 비밀 — 스코프 이탈 전 0으로 소거
    if Length(LKey) > 0 then
      FillChar(LKey[0], Length(LKey), 0);
  end;
end;

class function TSCCrypt.EncryptString(const AText, APassword: string): TBytes;
begin
  Result := Encrypt(TEncoding.UTF8.GetBytes(AText), APassword);
end;

class function TSCCrypt.DecryptString(const ABlob: TBytes; const APassword: string): string;
begin
  Result := TEncoding.UTF8.GetString(Decrypt(ABlob, APassword));
end;

class function TSCCrypt.EncryptGCM(const APlain, AKey, ANonce: TBytes; out ATag: TBytes): TBytes;
begin
  GcmCore(True, AKey, ANonce, APlain, Result, ATag);
end;

class function TSCCrypt.DecryptGCM(const ACipher, AKey, ANonce, ATag: TBytes): TBytes;
var
  LTag: TBytes;
begin
  // 변조/위조 저항을 위해 전체 길이(16B) 태그만 허용 (절단 태그 거부)
  if Length(ATag) <> 16 then
    raise ESCCryptError.Create(SRes(@SAesGcmTagMustBe16Bytes));

  LTag := Copy(ATag);
  GcmCore(False, AKey, ANonce, ACipher, Result, LTag);
end;

class function TSCCrypt.Base64Encode(const AData: TBytes): string;
begin
  Result := TBase64.Encode(AData);
end;

class function TSCCrypt.Base64Decode(const AText: string): TBytes;
begin
  Result := TBase64.Decode(AText);
end;

class function TSCCrypt.HexEncode(const AData: TBytes): string;
begin
  Result := LowerCase(THash.DigestAsString(AData));
end;

class function TSCCrypt.HexDecode(const AText: string): TBytes;
begin
  { 홀수 길이는 조용히 절단하지 않고, 비-hex 문자는 raw EConvertError 대신 명확한 도메인 예외로. }
  if Odd(Length(AText)) then
    raise ESCCryptError.Create(SRes(@SHexDecodeOddLength));

  SetLength(Result, Length(AText) div 2);
  for var I := 0 to Length(Result) - 1 do
  begin
    var LByte: Integer;
    if not TryStrToInt('$' + Copy(AText, I * 2 + 1, 2), LByte) then
      raise ESCCryptError.Create(SRes(@SHexDecodeInvalidChar, [I * 2 + 1]));

    Result[I] := Byte(LByte);
  end;
end;

class function TSCCrypt.ProtectData(const AData: TBytes; AScope: TSCDPAPIScope): TBytes;
var
  LIn, LOut: DATA_BLOB;
  LFlags: DWORD;
begin
  LIn.cbData := Length(AData);
  LIn.pbData := PtrOf(AData);
  LFlags := CRYPTPROTECT_UI_FORBIDDEN;   { 비대화형(UI 프롬프트 금지) }
  if AScope = dsMachine then
  begin
    LFlags := LFlags or CRYPTPROTECT_LOCAL_MACHINE;
  end;

  if not CryptProtectData(@LIn, nil, nil, nil, nil, LFlags, @LOut) then
    raise ESCCryptError.Create(SRes(@SDpapiProtectFailed));

  try
    SetLength(Result, LOut.cbData);
    if LOut.cbData > 0 then
      Move(LOut.pbData^, Result[0], LOut.cbData);
  finally
    LocalFree(HLOCAL(LOut.pbData));
  end;
end;

class function TSCCrypt.UnprotectData(const AData: TBytes): TBytes;
var
  LIn, LOut: DATA_BLOB;
begin
  LIn.cbData := Length(AData);
  LIn.pbData := PtrOf(AData);
  if not CryptUnprotectData(@LIn, nil, nil, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @LOut) then
    raise ESCCryptError.Create(SRes(@SDpapiUnprotectFailed));

  try
    SetLength(Result, LOut.cbData);
    if LOut.cbData > 0 then
      Move(LOut.pbData^, Result[0], LOut.cbData);
  finally
    LocalFree(HLOCAL(LOut.pbData));
  end;
end;

class function TSCCrypt.ProtectDataWithEntropy(const AData, AEntropy: TBytes; AScope: TSCDPAPIScope): TBytes;
begin
  var LIn: DATA_BLOB;
  LIn.cbData := Length(AData);
  LIn.pbData := PtrOf(AData);

  var LEntropy: DATA_BLOB;
  LEntropy.cbData := Length(AEntropy);
  LEntropy.pbData := PtrOf(AEntropy);

  var LFlags: DWORD := CRYPTPROTECT_UI_FORBIDDEN;

  if AScope = dsMachine then
  begin
    LFlags := LFlags or CRYPTPROTECT_LOCAL_MACHINE;
  end;

  var LOut: DATA_BLOB;

  if not CryptProtectData(@LIn, nil, @LEntropy, nil, nil, LFlags, @LOut) then
  begin
    raise ESCCryptError.Create(SRes(@SDpapiProtectFailed));
  end;

  try
    SetLength(Result, LOut.cbData);

    if LOut.cbData > 0 then
    begin
      Move(LOut.pbData^, Result[0], LOut.cbData);
    end;
  finally
    LocalFree(HLOCAL(LOut.pbData));
  end;
end;

class function TSCCrypt.UnprotectDataWithEntropy(const AData, AEntropy: TBytes): TBytes;
begin
  var LIn: DATA_BLOB;
  LIn.cbData := Length(AData);
  LIn.pbData := PtrOf(AData);

  var LEntropy: DATA_BLOB;
  LEntropy.cbData := Length(AEntropy);
  LEntropy.pbData := PtrOf(AEntropy);

  var LOut: DATA_BLOB;

  if not CryptUnprotectData(@LIn, nil, @LEntropy, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @LOut) then
  begin
    raise ESCCryptError.Create(SRes(@SDpapiUnprotectFailed));
  end;

  try
    SetLength(Result, LOut.cbData);

    if LOut.cbData > 0 then
    begin
      Move(LOut.pbData^, Result[0], LOut.cbData);
    end;
  finally
    LocalFree(HLOCAL(LOut.pbData));
  end;
end;

{ ── API 키 보호 (구 SCAICrypto 통합) ── }
var
  GDecryptFailed: Boolean = False;

class function TSCCrypt.ConsumeDecryptFailureFlag: Boolean;
begin
  Result := GDecryptFailed;
  GDecryptFailed := False;
end;

class function TSCCrypt.DecryptAPIKey(const AEncrypted: string): string;
begin
  if AEncrypted = '' then
  begin
    Exit('');
  end;

  var LBytes: TBytes;
  try
    LBytes := Base64Decode(AEncrypted);
  except
    on E: Exception do
    begin
      { Base64 가 아니면 평문 저장된 레거시 값으로 간주하고 그대로 반환. }
      ODS('[Crypto] Base64 decode error: %s — fallback plaintext', [E.Message]);
      TSCCrashReport.Breadcrumb('[Crypto] dpapi_fallback_plaintext len=' + IntToStr(Length(AEncrypted)));
      Exit(AEncrypted);
    end;
  end;

  if Length(LBytes) = 0 then
  begin
    TSCCrashReport.Breadcrumb('[Crypto] dpapi_fallback_plaintext empty_bytes');
    Exit(AEncrypted);
  end;

  try
    Result := TEncoding.UTF8.GetString(UnprotectData(LBytes));
  except
    on E: Exception do
    begin
      { DPAPI 복호화 실패 — 사용자 프로필/머신 변경 시 모든 키가 동시에 실패.
        플래그를 세워 UI 가 시작 시 1회 안내. 원본 base64 노출 방지. }
      GDecryptFailed := True;
      TSCCrashReport.Breadcrumb(Format(
        '[Crypto] DPAPI decrypt failed len=%d — user/machine migration?',
        [Length(AEncrypted)]));
      ODS('[Crypto] DPAPI decrypt failed (len=%d) — returning empty', [Length(AEncrypted)]);
      Exit('');
    end;
  end;
end;

class function TSCCrypt.EncryptAPIKey(const AKey: string): string;
begin
  if AKey = '' then
  begin
    Exit('');
  end;

  Result := Base64Encode(ProtectData(TEncoding.UTF8.GetBytes(AKey), dsUser));
end;

class function TSCCrypt.ModernAvailable: Boolean;
begin
  Result := Assigned(GSodInit) and Assigned(GSodPwHashStr) and Assigned(GSodSign);
end;

class function TSCCrypt.PasswordHash(const APassword: string): string;
var
  LBuf: TBytes;
begin
  NeedSodium;
  var LP := UTF8Encode(APassword);   // UTF-8, null-종단
  SetLength(LBuf, 256);
  try
    if GSodPwHashStr(PAnsiChar(LP), PAnsiChar(@LBuf[0]), Length(LBuf)) <> 0 then
      raise ESCCryptError.Create(SRes(@SArgon2idHashFailed));

    Result := string(PAnsiChar(@LBuf[0]));
  finally
    // 해시 출력 버퍼는 비밀에 준함 — 스코프 이탈 전 0으로 소거
    if Length(LBuf) > 0 then
      FillChar(LBuf[0], Length(LBuf), 0);
  end;
end;

class function TSCCrypt.PasswordVerify(const AHash, APassword: string): Boolean;
begin
  NeedSodium;
  Result := GSodPwVerify(PAnsiChar(UTF8Encode(AHash)), PAnsiChar(UTF8Encode(APassword))) = 1;
end;

class procedure TSCCrypt.SignKeypair(out APublicKey, APrivateKey: TBytes);
begin
  NeedSodium;
  SetLength(APublicKey, 32);
  SetLength(APrivateKey, 64);
  if GSodSignKeypair(@APublicKey[0], @APrivateKey[0]) <> 0 then
    raise ESCCryptError.Create(SRes(@SEd25519KeyPairGenFailed));
end;

class function TSCCrypt.Sign(const AMsg, APrivateKey: TBytes): TBytes;
begin
  NeedSodium;
  if Length(APrivateKey) <> 64 then
    raise ESCCryptError.Create(SRes(@SEd25519PrivateKeyMustBe64Bytes));

  SetLength(Result, 64);
  if GSodSign(PtrOf(AMsg), Length(AMsg), @APrivateKey[0], @Result[0]) <> 0 then
    raise ESCCryptError.Create(SRes(@SSignFailed));
end;

class function TSCCrypt.Verify(const AMsg, ASignature, APublicKey: TBytes): Boolean;
begin
  NeedSodium;
  if (Length(ASignature) <> 64) or (Length(APublicKey) <> 32) then
    Exit(False);
  Result := GSodVerify(PtrOf(AMsg), Length(AMsg), @ASignature[0], @APublicKey[0]) = 1;
end;

class function TSCCrypt.SecretBox(const APlain, AKey32, ANonce24: TBytes): TBytes;
begin
  NeedSodium;
  if (Length(AKey32) <> 32) or (Length(ANonce24) <> 24) then
    raise ESCCryptError.Create(SRes(@SSecretboxKeyNonceSizeRequired));

  SetLength(Result, Length(APlain) + 16);
  if GSodSecretBox(PtrOf(APlain), Length(APlain), @ANonce24[0], @AKey32[0], @Result[0]) <> 0 then
    raise ESCCryptError.Create(SRes(@SSecretboxFailed));
end;

class function TSCCrypt.SecretBoxOpen(const ABox, AKey32, ANonce24: TBytes): TBytes;
begin
  NeedSodium;
  if (Length(AKey32) <> 32) or (Length(ANonce24) <> 24) or (Length(ABox) < 16) then
    raise ESCCryptError.Create(SRes(@SArgumentError));

  SetLength(Result, Length(ABox) - 16);
  var LN := GSodBoxOpen(PtrOf(ABox), Length(ABox), @ANonce24[0], @AKey32[0], PtrOf(Result));
  if LN < 0 then
    raise ESCCryptError.Create(SRes(@SSecretboxDecryptFailedAuthFailed));

  SetLength(Result, LN);
end;
{$ENDREGION}

initialization
  LoadSodium;

end.
