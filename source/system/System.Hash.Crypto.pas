/// <summary>
///   암호용 해시를 알고리즘 값 하나로 고르는 겉면 — 다이제스트(TDigest), HMAC(THmac, RFC 2104),
///   PBKDF2-HMAC(RFC 8018), HKDF(RFC 5869).
/// </summary>
/// <remarks>
///   비암호용 해시(CRC·Adler·xxHash·FNV·Murmur·SipHash·lookup3)는 이 유닛에 없다 — <c>System.Hash.NonCrypto.*</c> 에 있다.
///   주의: MD5·SHA-1 은 충돌 저항이 깨졌다. 새 설계의 서명·무결성에는 SHA-256 이상을 쓴다. 옛 프로토콜
///   호환(HTTP Digest·NTLM·TOTP·WebSocket 핸드셰이크 등)과 HMAC 안에서는 아직 쓸 수 있다.
///   이 유닛은 예외를 던지지 않는다(System 밖 RTL 을 쓰지 않으므로) — 인자가 잘못되면 빈 배열을 낸다.
/// </remarks>
unit System.Hash.Crypto;

{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}
{$POINTERMATH ON}

interface

{$REGION 'uses'}
uses
  System.Hash.Base,
  System.Hash.Crypto.MD5,
  System.Hash.Crypto.SHA1,
  System.Hash.Crypto.SHA2,
  System.Hash.Crypto.SHA3,
  System.Hash.Crypto.BLAKE2,
  System.Hash.Crypto.BLAKE3;
{$ENDREGION}

type
  /// <summary>다이제스트 알고리즘.</summary>
  TDigestAlgo = (
    daMD5, daSHA1,
    daSHA224, daSHA256, daSHA384, daSHA512, daSHA512_224, daSHA512_256,
    daSHA3_224, daSHA3_256, daSHA3_384, daSHA3_512,
    daBLAKE2b_256, daBLAKE2b_512, daBLAKE2s_256, daBLAKE3);

  /// <summary>
  ///   알고리즘을 실행 시간에 고르는 스트리밍 다이제스트. Init → Update(여러 번) → Final.
  /// </summary>
  /// <remarks>관리형 필드가 없는 값 타입이라 대입으로 상태를 복제할 수 있다(같은 접두를 여러 번 이어 쓸 때).
  ///   큰 레코드(약 2KB)이므로 자주 복제할 때는 <see cref="CopyTo"/> 가 쓰는 부분만 옮겨 빠르다.</remarks>
  TDigest = record
  strict private
    FAlgo: TDigestAlgo;
    FCtx: record
      case Integer of
        0: (MD5: TMD5Value);
        1: (SHA1: TSHA1);
        2: (SHA224: TSHA224);
        3: (SHA256: TSHA256);
        4: (SHA384: TSHA384);
        5: (SHA512: TSHA512);
        6: (SHA512_224: TSHA512_224);
        7: (SHA512_256: TSHA512_256);
        8: (SHA3_224: TSHA3_224);
        9: (SHA3_256: TSHA3_256);
        10: (SHA3_384: TSHA3_384);
        11: (SHA3_512: TSHA3_512);
        12: (BLAKE2b: TBLAKE2b);
        13: (BLAKE2s: TBLAKE2s);
        14: (BLAKE3: TBLAKE3);
    end;
    function ActiveSize: NativeInt;
  public
    /// <summary>AAlgo 로 새 계산을 시작한다.</summary>
    procedure Init(AAlgo: TDigestAlgo);
    /// <summary>ALen 바이트를 더한다.</summary>
    procedure Update(const AData; ALen: NativeInt);
    /// <summary>바이트 배열 전체를 더한다.</summary>
    procedure UpdateBytes(const AData: TArray<Byte>);
    /// <summary>다이제스트를 ADigest 에 DigestSize 바이트 쓴다. 그 뒤에는 Init 해야 다시 쓸 수 있다.</summary>
    procedure FinalTo(var ADigest);
    /// <summary>다이제스트를 새 배열로 낸다.</summary>
    function Final: TArray<Byte>;
    /// <summary>지금 상태를 ADest 로 복제한다 — 쓰는 부분만 옮긴다.</summary>
    procedure CopyTo(var ADest: TDigest);
    /// <summary>Init 에 준 알고리즘.</summary>
    function Algo: TDigestAlgo;
    /// <summary>알고리즘의 다이제스트 길이(바이트).</summary>
    class function DigestSize(AAlgo: TDigestAlgo): Integer; static;
    /// <summary>알고리즘의 블록 길이(바이트) — HMAC 이 키를 채우는 길이다. SHA-3 은 rate.</summary>
    class function BlockSize(AAlgo: TDigestAlgo): Integer; static;
    /// <summary>메모리 블록의 다이제스트.</summary>
    class function Hash(AAlgo: TDigestAlgo; const AData; ALen: NativeInt): TArray<Byte>; static;
    /// <summary>바이트 배열의 다이제스트.</summary>
    class function HashBytes(AAlgo: TDigestAlgo; const AData: TArray<Byte>): TArray<Byte>; static;
  end;

  /// <summary>
  ///   HMAC(RFC 2104) — 모든 <see cref="TDigestAlgo"/> 에 쓴다. Init(키) → Update → Final.
  /// </summary>
  /// <remarks>키를 넣은 직후의 안·밖 상태를 들고 있으므로, 같은 키로 여러 메시지를 MAC 하려면 Init 한 값을
  ///   대입으로 복제해 쓰면 키 처리를 되풀이하지 않는다.</remarks>
  THmac = record
  strict private
    FInner: TDigest;
    FOuter: TDigest;
  public
    /// <summary>AAlgo 와 키로 시작한다. 키가 블록보다 길면 먼저 해시한다(RFC 2104).</summary>
    procedure Init(AAlgo: TDigestAlgo; const AKey; AKeyLen: NativeInt);
    /// <summary>바이트 배열 키로 시작한다.</summary>
    procedure InitBytes(AAlgo: TDigestAlgo; const AKey: TArray<Byte>);
    /// <summary>메시지 ALen 바이트를 더한다.</summary>
    procedure Update(const AData; ALen: NativeInt);
    /// <summary>메시지 바이트 배열을 더한다.</summary>
    procedure UpdateBytes(const AData: TArray<Byte>);
    /// <summary>MAC 을 AMac 에 DigestSize 바이트 쓴다.</summary>
    procedure FinalTo(var AMac);
    /// <summary>MAC 을 새 배열로 낸다.</summary>
    function Final: TArray<Byte>;
    /// <summary>지금 상태를 ADest 로 복제한다 — 대입보다 빠르다(쓰는 부분만 옮긴다).</summary>
    procedure CopyTo(var ADest: THmac);
    /// <summary>한 번에 계산한다.</summary>
    class function Mac(AAlgo: TDigestAlgo; const AKey: TArray<Byte>; const AData; ALen: NativeInt): TArray<Byte>; static;
    /// <summary>한 번에 계산한다(바이트 배열).</summary>
    class function MacBytes(AAlgo: TDigestAlgo; const AKey, AData: TArray<Byte>): TArray<Byte>; static;
  end;

/// <summary>
///   PBKDF2-HMAC(RFC 8018 §5.2) — AOutLen 바이트를 AOut 에 쓴다.
/// </summary>
/// <returns>AIterations 가 0 이거나 AOutLen 이 음수면 False(아무것도 쓰지 않는다).</returns>
function Pbkdf2Hmac(AAlgo: TDigestAlgo; const APassword; APasswordLen: NativeInt; const ASalt; ASaltLen: NativeInt;
  AIterations: Cardinal; var AOut; AOutLen: NativeInt): Boolean; overload;
/// <summary>PBKDF2-HMAC(바이트 배열). 인자가 잘못되면 빈 배열.</summary>
function Pbkdf2Hmac(AAlgo: TDigestAlgo; const APassword, ASalt: TArray<Byte>; AIterations: Cardinal;
  AOutLen: Integer): TArray<Byte>; overload;

/// <summary>HKDF-Extract(RFC 5869 §2.2). 솔트가 비면 다이제스트 길이만큼의 0 을 쓴다.</summary>
function HkdfExtract(AAlgo: TDigestAlgo; const ASalt, AIkm: TArray<Byte>): TArray<Byte>;
/// <summary>HKDF-Expand(RFC 5869 §2.3). ALen 이 255 × 다이제스트 길이를 넘거나 음수면 빈 배열.</summary>
function HkdfExpand(AAlgo: TDigestAlgo; const APrk, AInfo: TArray<Byte>; ALen: Integer): TArray<Byte>;
/// <summary>HKDF(Extract 후 Expand).</summary>
function Hkdf(AAlgo: TDigestAlgo; const AIkm, ASalt, AInfo: TArray<Byte>; ALen: Integer): TArray<Byte>;

implementation

const
  DIGEST_SIZES: array[TDigestAlgo] of Integer = (
    16, 20,
    28, 32, 48, 64, 28, 32,
    28, 32, 48, 64,
    32, 64, 32, 32);

  BLOCK_SIZES: array[TDigestAlgo] of Integer = (
    64, 64,
    64, 64, 128, 128, 128, 128,
    144, 136, 104, 72,
    128, 128, 64, 64);

  MAX_DIGEST = 64;
  MAX_BLOCK = 144;

{ TDigest }

function TDigest.ActiveSize: NativeInt;
var
  LCtx: NativeInt;
begin
  case FAlgo of
    daMD5:
      LCtx := SizeOf(TMD5Value);
    daSHA1:
      LCtx := SizeOf(TSHA1);
    daSHA224:
      LCtx := SizeOf(TSHA224);
    daSHA256:
      LCtx := SizeOf(TSHA256);
    daSHA384:
      LCtx := SizeOf(TSHA384);
    daSHA512:
      LCtx := SizeOf(TSHA512);
    daSHA512_224:
      LCtx := SizeOf(TSHA512_224);
    daSHA512_256:
      LCtx := SizeOf(TSHA512_256);
    daSHA3_224:
      LCtx := SizeOf(TSHA3_224);
    daSHA3_256:
      LCtx := SizeOf(TSHA3_256);
    daSHA3_384:
      LCtx := SizeOf(TSHA3_384);
    daSHA3_512:
      LCtx := SizeOf(TSHA3_512);
    daBLAKE2b_256, daBLAKE2b_512:
      LCtx := SizeOf(TBLAKE2b);
    daBLAKE2s_256:
      LCtx := SizeOf(TBLAKE2s);
  else
    LCtx := SizeOf(TBLAKE3);
  end;

  Result := (PByte(@FCtx) - PByte(@Self)) + LCtx;
end;

procedure TDigest.Init(AAlgo: TDigestAlgo);
begin
  FAlgo := AAlgo;
  case AAlgo of
    daMD5:
      FCtx.MD5.Init;
    daSHA1:
      FCtx.SHA1.Init;
    daSHA224:
      FCtx.SHA224.Init;
    daSHA256:
      FCtx.SHA256.Init;
    daSHA384:
      FCtx.SHA384.Init;
    daSHA512:
      FCtx.SHA512.Init;
    daSHA512_224:
      FCtx.SHA512_224.Init;
    daSHA512_256:
      FCtx.SHA512_256.Init;
    daSHA3_224:
      FCtx.SHA3_224.Init;
    daSHA3_256:
      FCtx.SHA3_256.Init;
    daSHA3_384:
      FCtx.SHA3_384.Init;
    daSHA3_512:
      FCtx.SHA3_512.Init;
    daBLAKE2b_256:
      FCtx.BLAKE2b.Init(32);
    daBLAKE2b_512:
      FCtx.BLAKE2b.Init(64);
    daBLAKE2s_256:
      FCtx.BLAKE2s.Init(32);
    daBLAKE3:
      FCtx.BLAKE3.Init;
  end;
end;

procedure TDigest.Update(const AData; ALen: NativeInt);
begin
  case FAlgo of
    daMD5:
      FCtx.MD5.Update(AData, ALen);
    daSHA1:
      FCtx.SHA1.Update(AData, ALen);
    daSHA224:
      FCtx.SHA224.Update(AData, ALen);
    daSHA256:
      FCtx.SHA256.Update(AData, ALen);
    daSHA384:
      FCtx.SHA384.Update(AData, ALen);
    daSHA512:
      FCtx.SHA512.Update(AData, ALen);
    daSHA512_224:
      FCtx.SHA512_224.Update(AData, ALen);
    daSHA512_256:
      FCtx.SHA512_256.Update(AData, ALen);
    daSHA3_224:
      FCtx.SHA3_224.Update(AData, ALen);
    daSHA3_256:
      FCtx.SHA3_256.Update(AData, ALen);
    daSHA3_384:
      FCtx.SHA3_384.Update(AData, ALen);
    daSHA3_512:
      FCtx.SHA3_512.Update(AData, ALen);
    daBLAKE2b_256, daBLAKE2b_512:
      FCtx.BLAKE2b.Update(AData, ALen);
    daBLAKE2s_256:
      FCtx.BLAKE2s.Update(AData, ALen);
    daBLAKE3:
      FCtx.BLAKE3.Update(AData, ALen);
  end;
end;

procedure TDigest.UpdateBytes(const AData: TArray<Byte>);
begin
  if Length(AData) > 0 then
  begin
    Update(AData[0], Length(AData));
  end;
end;

procedure TDigest.FinalTo(var ADigest);
begin
  case FAlgo of
    daMD5:
      TDigest16(ADigest) := FCtx.MD5.Final;
    daSHA1:
      TDigest20(ADigest) := FCtx.SHA1.Final;
    daSHA224:
      TDigest28(ADigest) := FCtx.SHA224.Final;
    daSHA256:
      TDigest32(ADigest) := FCtx.SHA256.Final;
    daSHA384:
      TDigest48(ADigest) := FCtx.SHA384.Final;
    daSHA512:
      TDigest64(ADigest) := FCtx.SHA512.Final;
    daSHA512_224:
      TDigest28(ADigest) := FCtx.SHA512_224.Final;
    daSHA512_256:
      TDigest32(ADigest) := FCtx.SHA512_256.Final;
    daSHA3_224:
      TDigest28(ADigest) := FCtx.SHA3_224.Final;
    daSHA3_256:
      TDigest32(ADigest) := FCtx.SHA3_256.Final;
    daSHA3_384:
      TDigest48(ADigest) := FCtx.SHA3_384.Final;
    daSHA3_512:
      TDigest64(ADigest) := FCtx.SHA3_512.Final;
    daBLAKE2b_256, daBLAKE2b_512:
      FCtx.BLAKE2b.FinalTo(ADigest);
    daBLAKE2s_256:
      FCtx.BLAKE2s.FinalTo(ADigest);
    daBLAKE3:
      TDigest32(ADigest) := FCtx.BLAKE3.Final;
  end;
end;

function TDigest.Final: TArray<Byte>;
begin
  SetLength(Result, DIGEST_SIZES[FAlgo]);
  FinalTo(Result[0]);
end;

procedure TDigest.CopyTo(var ADest: TDigest);
begin
  Move(Self, ADest, ActiveSize);
end;

function TDigest.Algo: TDigestAlgo;
begin
  Result := FAlgo;
end;

class function TDigest.DigestSize(AAlgo: TDigestAlgo): Integer;
begin
  Result := DIGEST_SIZES[AAlgo];
end;

class function TDigest.BlockSize(AAlgo: TDigestAlgo): Integer;
begin
  Result := BLOCK_SIZES[AAlgo];
end;

class function TDigest.Hash(AAlgo: TDigestAlgo; const AData; ALen: NativeInt): TArray<Byte>;
var
  LCtx: TDigest;
begin
  LCtx.Init(AAlgo);
  LCtx.Update(AData, ALen);
  Result := LCtx.Final;
end;

class function TDigest.HashBytes(AAlgo: TDigestAlgo; const AData: TArray<Byte>): TArray<Byte>;
var
  LCtx: TDigest;
begin
  LCtx.Init(AAlgo);
  LCtx.UpdateBytes(AData);
  Result := LCtx.Final;
end;

{ THmac }

procedure THmac.Init(AAlgo: TDigestAlgo; const AKey; AKeyLen: NativeInt);
var
  LBlock: array[0..MAX_BLOCK - 1] of Byte;
  LPad: array[0..MAX_BLOCK - 1] of Byte;
  LBlockSize: Integer;
  I: Integer;
begin
  LBlockSize := BLOCK_SIZES[AAlgo];
  FillChar(LBlock, SizeOf(LBlock), 0);
  if AKeyLen > LBlockSize then
  begin
    FInner.Init(AAlgo);
    FInner.Update(AKey, AKeyLen);
    FInner.FinalTo(LBlock[0]);
  end
  else
  begin
    if AKeyLen > 0 then
    begin
      Move(AKey, LBlock[0], AKeyLen);
    end;
  end;

  for I := 0 to LBlockSize - 1 do
  begin
    LPad[I] := LBlock[I] xor $36;
  end;

  FInner.Init(AAlgo);
  FInner.Update(LPad[0], LBlockSize);
  for I := 0 to LBlockSize - 1 do
  begin
    LPad[I] := LBlock[I] xor $5C;
  end;

  FOuter.Init(AAlgo);
  FOuter.Update(LPad[0], LBlockSize);
  HashWipe(LBlock, SizeOf(LBlock));
  HashWipe(LPad, SizeOf(LPad));
end;

procedure THmac.InitBytes(AAlgo: TDigestAlgo; const AKey: TArray<Byte>);
var
  LDummy: Byte;
begin
  if Length(AKey) = 0 then
  begin
    LDummy := 0;
    Init(AAlgo, LDummy, 0);
  end
  else
  begin
    Init(AAlgo, AKey[0], Length(AKey));
  end;
end;

procedure THmac.Update(const AData; ALen: NativeInt);
begin
  FInner.Update(AData, ALen);
end;

procedure THmac.UpdateBytes(const AData: TArray<Byte>);
begin
  FInner.UpdateBytes(AData);
end;

procedure THmac.FinalTo(var AMac);
var
  LInner: array[0..MAX_DIGEST - 1] of Byte;
begin
  FInner.FinalTo(LInner[0]);
  FOuter.Update(LInner[0], TDigest.DigestSize(FOuter.Algo));
  FOuter.FinalTo(AMac);
  HashWipe(LInner, SizeOf(LInner));
end;

function THmac.Final: TArray<Byte>;
begin
  SetLength(Result, TDigest.DigestSize(FOuter.Algo));
  FinalTo(Result[0]);
end;

procedure THmac.CopyTo(var ADest: THmac);
begin
  FInner.CopyTo(ADest.FInner);
  FOuter.CopyTo(ADest.FOuter);
end;

class function THmac.Mac(AAlgo: TDigestAlgo; const AKey: TArray<Byte>; const AData; ALen: NativeInt): TArray<Byte>;
var
  LCtx: THmac;
begin
  LCtx.InitBytes(AAlgo, AKey);
  LCtx.Update(AData, ALen);
  Result := LCtx.Final;
end;

class function THmac.MacBytes(AAlgo: TDigestAlgo; const AKey, AData: TArray<Byte>): TArray<Byte>;
var
  LCtx: THmac;
begin
  LCtx.InitBytes(AAlgo, AKey);
  LCtx.UpdateBytes(AData);
  Result := LCtx.Final;
end;

{ PBKDF2 }

function Pbkdf2Hmac(AAlgo: TDigestAlgo; const APassword; APasswordLen: NativeInt; const ASalt; ASaltLen: NativeInt;
  AIterations: Cardinal; var AOut; AOutLen: NativeInt): Boolean;
var
  LKeyed: THmac;
  LWork: THmac;
  LU: array[0..MAX_DIGEST - 1] of Byte;
  LT: array[0..MAX_DIGEST - 1] of Byte;
  LCounter: array[0..3] of Byte;
  LHashLen: Integer;
  LBlock: Cardinal;
  LDone: NativeInt;
  LTake: NativeInt;
  LIter: Cardinal;
  I: Integer;
  LOut: PByte;
begin
  if (AIterations = 0) or (AOutLen < 0) then
  begin
    Exit(False);
  end;

  Result := True;
  if AOutLen = 0 then
  begin
    Exit;
  end;

  LHashLen := TDigest.DigestSize(AAlgo);
  LKeyed.Init(AAlgo, APassword, APasswordLen);
  LOut := @AOut;
  LDone := 0;
  LBlock := 1;
  while LDone < AOutLen do
  begin
    // U1 = PRF(P, S || INT(i)) — 키를 넣은 상태를 복제해 키 처리를 블록·반복마다 되풀이하지 않는다.
    LKeyed.CopyTo(LWork);
    LWork.Update(ASalt, ASaltLen);
    HashStoreBE32(@LCounter[0], LBlock);
    LWork.Update(LCounter[0], 4);
    LWork.FinalTo(LU[0]);
    Move(LU[0], LT[0], LHashLen);
    LIter := 1;
    while LIter < AIterations do
    begin
      LKeyed.CopyTo(LWork);
      LWork.Update(LU[0], LHashLen);
      LWork.FinalTo(LU[0]);
      for I := 0 to LHashLen - 1 do
      begin
        LT[I] := LT[I] xor LU[I];
      end;

      Inc(LIter);
    end;

    LTake := AOutLen - LDone;
    if LTake > LHashLen then
    begin
      LTake := LHashLen;
    end;

    Move(LT[0], LOut[LDone], LTake);
    Inc(LDone, LTake);
    Inc(LBlock);
  end;

  HashWipe(LKeyed, SizeOf(LKeyed));
  HashWipe(LWork, SizeOf(LWork));
  HashWipe(LU, SizeOf(LU));
  HashWipe(LT, SizeOf(LT));
end;

function Pbkdf2Hmac(AAlgo: TDigestAlgo; const APassword, ASalt: TArray<Byte>; AIterations: Cardinal;
  AOutLen: Integer): TArray<Byte>;
var
  LDummy: Byte;
  LPass: PByte;
  LSalt: PByte;
begin
  Result := nil;
  if (AIterations = 0) or (AOutLen <= 0) then
  begin
    Exit;
  end;

  LDummy := 0;
  LPass := @LDummy;
  LSalt := @LDummy;
  if Length(APassword) > 0 then
  begin
    LPass := @APassword[0];
  end;

  if Length(ASalt) > 0 then
  begin
    LSalt := @ASalt[0];
  end;

  SetLength(Result, AOutLen);
  Pbkdf2Hmac(AAlgo, LPass^, Length(APassword), LSalt^, Length(ASalt), AIterations, Result[0], AOutLen);
end;

{ HKDF }

function HkdfExtract(AAlgo: TDigestAlgo; const ASalt, AIkm: TArray<Byte>): TArray<Byte>;
var
  LSalt: TArray<Byte>;
begin
  LSalt := ASalt;
  if Length(LSalt) = 0 then
  begin
    SetLength(LSalt, TDigest.DigestSize(AAlgo));
    FillChar(LSalt[0], Length(LSalt), 0);
  end;

  Result := THmac.MacBytes(AAlgo, LSalt, AIkm);
end;

function HkdfExpand(AAlgo: TDigestAlgo; const APrk, AInfo: TArray<Byte>; ALen: Integer): TArray<Byte>;
var
  LKeyed: THmac;
  LWork: THmac;
  LT: array[0..MAX_DIGEST - 1] of Byte;
  LHashLen: Integer;
  LCounter: Byte;
  LDone: Integer;
  LTake: Integer;
begin
  Result := nil;
  LHashLen := TDigest.DigestSize(AAlgo);
  if (ALen < 0) or (ALen > 255 * LHashLen) then
  begin
    Exit;
  end;

  if ALen = 0 then
  begin
    Exit;
  end;

  SetLength(Result, ALen);
  LKeyed.InitBytes(AAlgo, APrk);
  LDone := 0;
  LCounter := 1;
  while LDone < ALen do
  begin
    // T(i) = HMAC(PRK, T(i-1) || info || i), T(0) 은 빈 문자열
    LKeyed.CopyTo(LWork);
    if LCounter > 1 then
    begin
      LWork.Update(LT[0], LHashLen);
    end;

    LWork.UpdateBytes(AInfo);
    LWork.Update(LCounter, 1);
    LWork.FinalTo(LT[0]);
    LTake := ALen - LDone;
    if LTake > LHashLen then
    begin
      LTake := LHashLen;
    end;

    Move(LT[0], Result[LDone], LTake);
    Inc(LDone, LTake);
    Inc(LCounter);
  end;

  HashWipe(LKeyed, SizeOf(LKeyed));
  HashWipe(LWork, SizeOf(LWork));
  HashWipe(LT, SizeOf(LT));
end;

function Hkdf(AAlgo: TDigestAlgo; const AIkm, ASalt, AInfo: TArray<Byte>; ALen: Integer): TArray<Byte>;
var
  LPrk: TArray<Byte>;
begin
  LPrk := HkdfExtract(AAlgo, ASalt, AIkm);
  Result := HkdfExpand(AAlgo, LPrk, AInfo, ALen);
  if Length(LPrk) > 0 then
  begin
    HashWipe(LPrk[0], Length(LPrk));
  end;
end;

end.
