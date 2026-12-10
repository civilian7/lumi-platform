unit TestHash.Crypto;

{ System.Hash.Crypto 픽스처 — TDigest 겉면, HMAC, PBKDF2, HKDF, 그리고 CPU 경로(SIMD 단계)별 결과 일치.

  벡터 출처:
  - HMAC-SHA-2: RFC 4231 §4.2~4.8(케이스 1·2·3·4·6·7, 5 는 잘린 출력이라 뺀다).
  - HMAC-MD5·HMAC-SHA-1: RFC 2202 §2·§3 케이스 1·2.
  - 모든 알고리즘의 HMAC(키 "key", 메시지 "The quick brown fox jumps over the lazy dog"): CPython 3.14 hmac·hashlib 이 낸 값.
    HMAC 정의(RFC 2104)에 블록 길이만 다르므로, 블록 길이(SHA-3 는 rate, BLAKE2b 128, BLAKE2s 64)를 대조한다.
  - PBKDF2-HMAC-SHA1: RFC 6070 §2(반복 16777216 케이스는 뺀다). PBKDF2-HMAC-SHA256: RFC 7914 §11.
  - HKDF: RFC 5869 부록 A.1·A.2·A.3(SHA-256), A.4·A.7(SHA-1). }

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  THashCryptoTests = class
  public
    procedure Hmac_Rfc4231;
    procedure Hmac_Rfc2202;
    procedure Hmac_AllAlgorithms_MatchPython;
    procedure Hmac_RandomMatchesRtl;
    procedure Hmac_ChunkedEqualsOneShot;
    procedure Hmac_CopyKeepsKeyedState;
    procedure Pbkdf2_Rfc6070;
    procedure Pbkdf2_Rfc7914;
    procedure Pbkdf2_InvalidArgs;
    procedure Hkdf_Rfc5869;
    procedure Hkdf_TooLong_Empty;
    procedure Digest_MatchesTypedRecords;
    procedure Digest_CopyToClonesState;
    procedure Digest_SizesAndBlocks;
    procedure Paths_EveryCpuTierAgrees;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Hash,
  System.Hash.Base,
  System.Hash.Crypto,
  System.Hash.Crypto.MD5,
  System.Hash.Crypto.SHA1,
  System.Hash.Crypto.SHA2,
  System.Hash.Crypto.SHA3,
  System.Hash.Crypto.BLAKE2,
  System.Hash.Crypto.BLAKE3,
  System.Hash.NonCrypto.CRC,
  System.Hash.NonCrypto.Checksum,
  System.Hash.NonCrypto.XXHash;
{$ENDREGION}

function Hex(const ABytes: TBytes): string;
begin
  Result := HashToHex(ABytes);
end;

function Unhex(const AHex: string): TBytes;
begin
  if not HashTryFromHex(AHex, Result) then
  begin
    raise EArgumentException.Create(AHex);
  end;
end;

function Ascii(const AText: string): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes(AText);
end;

function Fill(AValue: Byte; ACount: Integer): TBytes;
begin
  SetLength(Result, ACount);
  FillChar(Result[0], ACount, AValue);
end;

function Range(AFrom, ATo: Integer): TBytes;
var
  I: Integer;
begin
  SetLength(Result, ATo - AFrom + 1);
  for I := AFrom to ATo do
  begin
    Result[I - AFrom] := Byte(I);
  end;
end;

function RandomBytes(ALen: Integer): TBytes;
var
  I: Integer;
begin
  SetLength(Result, ALen);
  for I := 0 to ALen - 1 do
  begin
    Result[I] := Random(256);
  end;
end;

const
  FOX = 'The quick brown fox jumps over the lazy dog';
  TEXT6 = 'Test Using Larger Than Block-Size Key - Hash Key First';
  TEXT7 = 'This is a test using a larger than block-size key and a larger than block-size data. ' +
    'The key needs to be hashed before being used by the HMAC algorithm.';

procedure CheckHmac4231(AKey, AData: TBytes; const A224, A256, A384, A512: string);
begin
  Expect.AreEqual(A224, Hex(THmac.MacBytes(daSHA224, AKey, AData)), 'SHA-224');
  Expect.AreEqual(A256, Hex(THmac.MacBytes(daSHA256, AKey, AData)), 'SHA-256');
  Expect.AreEqual(A384, Hex(THmac.MacBytes(daSHA384, AKey, AData)), 'SHA-384');
  Expect.AreEqual(A512, Hex(THmac.MacBytes(daSHA512, AKey, AData)), 'SHA-512');
end;

{ THashCryptoTests }

procedure THashCryptoTests.Hmac_Rfc4231;
begin
  CheckHmac4231(Fill($0B, 20), Ascii('Hi There'),
    '896fb1128abbdf196832107cd49df33f47b4b1169912ba4f53684b22',
    'b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7',
    'afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59cfaea9ea9076ede7f4af152e8b2fa9cb6',
    '87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854');
  CheckHmac4231(Ascii('Jefe'), Ascii('what do ya want for nothing?'),
    'a30e01098bc6dbbf45690f3a7e9e6d0f8bbea2a39e6148008fd05e44',
    '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843',
    'af45d2e376484031617f78d2b58a6b1b9c7ef464f5a01b47e42ec3736322445e8e2240ca5e69e2c78b3239ecfab21649',
    '164b7a7bfcf819e2e395fbe73b56e0a387bd64222e831fd610270cd7ea2505549758bf75c05a994a6d034f65f8f0e6fdcaeab1a34d4a6b4b636e070a38bce737');
  CheckHmac4231(Fill($AA, 20), Fill($DD, 50),
    '7fb3cb3588c6c1f6ffa9694d7d6ad2649365b0c1f65d69d1ec8333ea',
    '773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe',
    '88062608d3e6ad8a0aa2ace014c8a86f0aa635d947ac9febe83ef4e55966144b2a5ab39dc13814b94e3ab6e101a34f27',
    'fa73b0089d56a284efb0f0756c890be9b1b5dbdd8ee81a3655f83e33b2279d39bf3e848279a722c806b485a47e67c807b946a337bee8942674278859e13292fb');
  CheckHmac4231(Range(1, 25), Fill($CD, 50),
    '6c11506874013cac6a2abc1bb382627cec6a90d86efc012de7afec5a',
    '82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b',
    '3e8a69b7783c25851933ab6290af6ca77a9981480850009cc5577c6e1f573b4e6801dd23c4a7d679ccf8a386c674cffb',
    'b0ba465637458c6990e5a8c5f61d4af7e576d97ff94b872de76f8050361ee3dba91ca5c11aa25eb4d679275cc5788063a5f19741120c4f2de2adebeb10a298dd');
  CheckHmac4231(Fill($AA, 131), Ascii(TEXT6),
    '95e9a0db962095adaebe9b2d6f0dbce2d499f112f2d2b7273fa6870e',
    '60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54',
    '4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c60c2ef6ab4030fe8296248df163f44952',
    '80b24263c7c1a3ebb71493c1dd7be8b49b46d1f41b4aeec1121b013783f8f3526b56d037e05f2598bd0fd2215d6a1e5295e64f73f63f0aec8b915a985d786598');
  CheckHmac4231(Fill($AA, 131), Ascii(TEXT7),
    '3a854166ac5d9f023f54d517d0b39dbd946770db9c2b95c9f6f565d1',
    '9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2',
    '6617178e941f020d351e2f254e8fd32c602420feb0b8fb9adccebb82461e99c5a678cc31e799176d3860e6110c46523e',
    'e37b6a775dc87dbaa4dfa9f96e5e3ffddebd71f8867289865df5a32d20cdc944b6022cac3c4982b10d5eeb55c3e4de15134676fb6de0446065c97440fa8c6a58');
end;

procedure THashCryptoTests.Hmac_Rfc2202;
begin
  Expect.AreEqual('9294727a3638bb1c13f48ef8158bfc9d', Hex(THmac.MacBytes(daMD5, Fill($0B, 16), Ascii('Hi There'))));
  Expect.AreEqual('750c783e6ab0b503eaa86e310a5db738',
    Hex(THmac.MacBytes(daMD5, Ascii('Jefe'), Ascii('what do ya want for nothing?'))));
  Expect.AreEqual('b617318655057264e28bc0b6fb378c8ef146be00', Hex(THmac.MacBytes(daSHA1, Fill($0B, 20), Ascii('Hi There'))));
  Expect.AreEqual('effcdf6ae5eb2fa2d27416d5f184df9c259a7c79',
    Hex(THmac.MacBytes(daSHA1, Ascii('Jefe'), Ascii('what do ya want for nothing?'))));
end;

procedure THashCryptoTests.Hmac_AllAlgorithms_MatchPython;
const
  EXPECTED: array[TDigestAlgo] of string = (
    '80070713463e7749b90c2dc24911e275',
    'de7c9b85b8b78aa6bc8a7a36f70a90701c9db4d9',
    '88ff8b54675d39b8f72322e65ff945c52d96379988ada25639747e69',
    'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
    'd7f4727e2c0b39ae0f1e40cc96f60242d5b7801841cea6fc592c5d3e1ae50700582a96cf35e1e554995fe4e03381c237',
    'b42af09057bac1e2d41708e48a902e09b5ff7f12ab428a4fe86653c73dd248fb82f948a549f7b791a5b41915ee4d1ec3935357e4e2317250d0372afa2ebeeb3a',
    'a1afb4f708cb63570639195121785ada3dc615989cc3c73f38e306a3',
    '7fb65e03577da9151a1016e9c2e514d4d48842857f13927f348588173dca6d89',
    'ff6fa8447ce10fb1efdccfe62caf8b640fe46c4fb1007912bf85100f',
    '8c6e0683409427f8931711b10ca92a506eb1fafa48fadd66d76126f47ac2c333',
    'aa739ad9fcdf9be4a04f06680ade7a1bd1e01a0af64accb04366234cf9f6934a0f8589772f857681fcde8acc256091a2',
    '237a35049c40b3ef5ddd960b3dc893d8284953b9a4756611b1b61bffcf53edd979f93547db714b06ef0a692062c609b70208ab8d4a280ceee40ed8100f293063',
    'bb3e1cd6f38b5df1cb87983ec29d6116587c1b9bf6e5cd167ac7f2bc741d3817',
    '92294f92c0dfb9b00ec9ae8bd94d7e7d8a036b885a499f149dfe2fd2199394aaaf6b8894a1730cccb2cd050f9bcf5062a38b51b0dab33207f8ef35ae2c9df51b',
    'f93215bb90d4af4c3061cd932fb169fb8bb8a91d0b4022baea1271e1323cd9a0',
    '');
var
  LAlgo: TDigestAlgo;
begin
  for LAlgo := Low(TDigestAlgo) to High(TDigestAlgo) do
  begin
    if EXPECTED[LAlgo] <> '' then
    begin
      Expect.AreEqual(EXPECTED[LAlgo], Hex(THmac.MacBytes(LAlgo, Ascii('key'), Ascii(FOX))), IntToStr(Ord(LAlgo)));
    end;
  end;
end;

procedure THashCryptoTests.Hmac_RandomMatchesRtl;
var
  I: Integer;
  LKey: TBytes;
  LData: TBytes;
begin
  RandSeed := 4231;
  for I := 0 to 199 do
  begin
    LKey := RandomBytes(Random(300));
    LData := RandomBytes(Random(700));
    Expect.AreEqual(Hex(THashMD5.GetHMACAsBytes(LData, LKey)), Hex(THmac.MacBytes(daMD5, LKey, LData)), 'MD5');
    Expect.AreEqual(Hex(THashSHA1.GetHMACAsBytes(LData, LKey)), Hex(THmac.MacBytes(daSHA1, LKey, LData)), 'SHA1');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA224)),
      Hex(THmac.MacBytes(daSHA224, LKey, LData)), 'SHA224');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA256)),
      Hex(THmac.MacBytes(daSHA256, LKey, LData)), 'SHA256');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA384)),
      Hex(THmac.MacBytes(daSHA384, LKey, LData)), 'SHA384');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA512)),
      Hex(THmac.MacBytes(daSHA512, LKey, LData)), 'SHA512');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA512_224)),
      Hex(THmac.MacBytes(daSHA512_224, LKey, LData)), 'SHA512_224');
    Expect.AreEqual(Hex(THashSHA2.GetHMACAsBytes(LData, LKey, THashSHA2.TSHA2Version.SHA512_256)),
      Hex(THmac.MacBytes(daSHA512_256, LKey, LData)), 'SHA512_256');
  end;
end;

procedure THashCryptoTests.Hmac_ChunkedEqualsOneShot;
var
  LAlgo: TDigestAlgo;
  LKey: TBytes;
  LData: TBytes;
  LCtx: THmac;
  LPos: Integer;
  LStep: Integer;
begin
  RandSeed := 2104;
  for LAlgo := Low(TDigestAlgo) to High(TDigestAlgo) do
  begin
    LKey := RandomBytes(1 + Random(200));
    LData := RandomBytes(3000 + Random(3000));
    LCtx.InitBytes(LAlgo, LKey);
    LPos := 0;
    while LPos < Length(LData) do
    begin
      LStep := Random(300);
      if LPos + LStep > Length(LData) then
      begin
        LStep := Length(LData) - LPos;
      end;

      LCtx.Update(LData[LPos], LStep);
      Inc(LPos, LStep);
    end;

    Expect.AreEqual(Hex(THmac.MacBytes(LAlgo, LKey, LData)), Hex(LCtx.Final), IntToStr(Ord(LAlgo)));
  end;
end;

procedure THashCryptoTests.Hmac_CopyKeepsKeyedState;
var
  LKeyed: THmac;
  LA: THmac;
  LB: THmac;
begin
  LKeyed.InitBytes(daSHA256, Ascii('key'));
  LKeyed.CopyTo(LA);
  LKeyed.CopyTo(LB);
  LA.UpdateBytes(Ascii(FOX));
  LB.UpdateBytes(Ascii('other'));
  Expect.AreEqual('f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8', Hex(LA.Final));
  Expect.AreEqual(Hex(THmac.MacBytes(daSHA256, Ascii('key'), Ascii('other'))), Hex(LB.Final));
end;

procedure THashCryptoTests.Pbkdf2_Rfc6070;
begin
  Expect.AreEqual('0c60c80f961f0e71f3a9b524af6012062fe037a6', Hex(Pbkdf2Hmac(daSHA1, Ascii('password'), Ascii('salt'), 1, 20)));
  Expect.AreEqual('ea6c014dc72d6f8ccd1ed92ace1d41f0d8de8957', Hex(Pbkdf2Hmac(daSHA1, Ascii('password'), Ascii('salt'), 2, 20)));
  Expect.AreEqual('4b007901b765489abead49d926f721d065a429c1', Hex(Pbkdf2Hmac(daSHA1, Ascii('password'), Ascii('salt'), 4096, 20)));
  Expect.AreEqual('3d2eec4fe41c849b80c8d83662c0e44a8b291a964cf2f07038',
    Hex(Pbkdf2Hmac(daSHA1, Ascii('passwordPASSWORDpassword'), Ascii('saltSALTsaltSALTsaltSALTsaltSALTsalt'), 4096, 25)));
  Expect.AreEqual('56fa6aa75548099dcc37d7f03425e0c3',
    Hex(Pbkdf2Hmac(daSHA1, Ascii('pass'#0'word'), Ascii('sa'#0'lt'), 4096, 16)));
end;

procedure THashCryptoTests.Pbkdf2_Rfc7914;
begin
  Expect.AreEqual('55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc' +
    '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
    Hex(Pbkdf2Hmac(daSHA256, Ascii('passwd'), Ascii('salt'), 1, 64)));
  Expect.AreEqual('4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56' +
    'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d',
    Hex(Pbkdf2Hmac(daSHA256, Ascii('Password'), Ascii('NaCl'), 80000, 64)));
end;

procedure THashCryptoTests.Pbkdf2_InvalidArgs;
var
  LOut: array[0..3] of Byte;
  LPass: Byte;
begin
  Expect.AreEqual(0, Length(Pbkdf2Hmac(daSHA256, Ascii('p'), Ascii('s'), 0, 32)));
  Expect.AreEqual(0, Length(Pbkdf2Hmac(daSHA256, Ascii('p'), Ascii('s'), 1, 0)));
  LPass := 0;
  Expect.IsFalse(Pbkdf2Hmac(daSHA256, LPass, 1, LPass, 1, 0, LOut[0], 4));
  Expect.IsFalse(Pbkdf2Hmac(daSHA256, LPass, 1, LPass, 1, 1, LOut[0], -1));
  Expect.IsTrue(Pbkdf2Hmac(daSHA256, LPass, 1, LPass, 1, 1, LOut[0], 0));
end;

procedure THashCryptoTests.Hkdf_Rfc5869;
begin
  // A.1
  Expect.AreEqual('077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5',
    Hex(HkdfExtract(daSHA256, Range(0, 12), Fill($0B, 22))));
  Expect.AreEqual('3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865',
    Hex(Hkdf(daSHA256, Fill($0B, 22), Range(0, 12), Range($F0, $F9), 42)));
  // A.2
  Expect.AreEqual('06a6b88c5853361a06104c9ceb35b45cef760014904671014a193f40c15fc244',
    Hex(HkdfExtract(daSHA256, Range($60, $AF), Range(0, $4F))));
  Expect.AreEqual('b11e398dc80327a1c8e7f78c596a49344f012eda2d4efad8a050cc4c19afa97c' +
    '59045a99cac7827271cb41c65e590e09da3275600c2f09b8367793a9aca3db71cc30c58179ec3e87c14c01d5c1f3434f1d87',
    Hex(Hkdf(daSHA256, Range(0, $4F), Range($60, $AF), Range($B0, $FF), 82)));
  // A.3 — 솔트·info 없음
  Expect.AreEqual('19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04',
    Hex(HkdfExtract(daSHA256, nil, Fill($0B, 22))));
  Expect.AreEqual('8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d9d201395faa4b61a96c8',
    Hex(Hkdf(daSHA256, Fill($0B, 22), nil, nil, 42)));
  // A.4 — SHA-1
  Expect.AreEqual('9b6c18c432a7bf8f0e71c8eb88f4b30baa2ba243', Hex(HkdfExtract(daSHA1, Range(0, 12), Fill($0B, 11))));
  Expect.AreEqual('085a01ea1b10f36933068b56efa5ad81a4f14b822f5b091568a9cdd4f155fda2c22e422478d305f3f896',
    Hex(Hkdf(daSHA1, Fill($0B, 11), Range(0, 12), Range($F0, $F9), 42)));
  // A.7 — SHA-1, 솔트 없음
  Expect.AreEqual('2c91117204d745f3500d636a62f64f0ab3bae548aa53d423b0d1f27ebba6f5e5673a081d70cce7acfc48',
    Hex(Hkdf(daSHA1, Fill($0C, 22), nil, nil, 42)));
  // Expand 만 — A.1 의 PRK 로
  Expect.AreEqual('3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865',
    Hex(HkdfExpand(daSHA256, Unhex('077709362c2e32df0ddc3f0dc47bba6390b6c73bb50f9c3122ec844ad7c2b3e5'), Range($F0, $F9), 42)));
end;

procedure THashCryptoTests.Hkdf_TooLong_Empty;
begin
  Expect.AreEqual(255 * 32, Length(HkdfExpand(daSHA256, Fill(1, 32), nil, 255 * 32)));
  Expect.AreEqual(0, Length(HkdfExpand(daSHA256, Fill(1, 32), nil, 255 * 32 + 1)));
  Expect.AreEqual(0, Length(HkdfExpand(daSHA256, Fill(1, 32), nil, -1)));
end;

procedure THashCryptoTests.Digest_MatchesTypedRecords;
var
  LData: TBytes;
  LD16: TDigest16;
  LD20: TDigest20;
  LD28: TDigest28;
  LD32: TDigest32;
  LD48: TDigest48;
  LD64: TDigest64;
begin
  LData := Ascii(FOX);
  LD16 := TMD5Value.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD16, 16), Hex(TDigest.HashBytes(daMD5, LData)));
  LD20 := TSHA1.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD20, 20), Hex(TDigest.HashBytes(daSHA1, LData)));
  LD28 := TSHA224.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD28, 28), Hex(TDigest.HashBytes(daSHA224, LData)));
  LD32 := TSHA256.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD32, 32), Hex(TDigest.HashBytes(daSHA256, LData)));
  LD48 := TSHA384.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD48, 48), Hex(TDigest.HashBytes(daSHA384, LData)));
  LD64 := TSHA512.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD64, 64), Hex(TDigest.HashBytes(daSHA512, LData)));
  LD28 := TSHA512_224.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD28, 28), Hex(TDigest.HashBytes(daSHA512_224, LData)));
  LD32 := TSHA512_256.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD32, 32), Hex(TDigest.HashBytes(daSHA512_256, LData)));
  LD28 := TSHA3_224.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD28, 28), Hex(TDigest.HashBytes(daSHA3_224, LData)));
  LD32 := TSHA3_256.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD32, 32), Hex(TDigest.HashBytes(daSHA3_256, LData)));
  LD48 := TSHA3_384.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD48, 48), Hex(TDigest.HashBytes(daSHA3_384, LData)));
  LD64 := TSHA3_512.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD64, 64), Hex(TDigest.HashBytes(daSHA3_512, LData)));
  Expect.AreEqual(Hex(TBLAKE2b.HashBytes(LData, 32)), Hex(TDigest.HashBytes(daBLAKE2b_256, LData)));
  Expect.AreEqual(Hex(TBLAKE2b.HashBytes(LData, 64)), Hex(TDigest.HashBytes(daBLAKE2b_512, LData)));
  Expect.AreEqual(Hex(TBLAKE2s.HashBytes(LData, 32)), Hex(TDigest.HashBytes(daBLAKE2s_256, LData)));
  LD32 := TBLAKE3.HashBytes(LData);
  Expect.AreEqual(HashToHex(LD32, 32), Hex(TDigest.HashBytes(daBLAKE3, LData)));
end;

procedure THashCryptoTests.Digest_CopyToClonesState;
var
  LAlgo: TDigestAlgo;
  LBase: TDigest;
  LCopy: TDigest;
  LData: TBytes;
begin
  LData := RandomBytes(5000);
  for LAlgo := Low(TDigestAlgo) to High(TDigestAlgo) do
  begin
    LBase.Init(LAlgo);
    LBase.Update(LData[0], 2500);
    LBase.CopyTo(LCopy);
    LBase.Update(LData[2500], 2500);
    LCopy.Update(LData[2500], 2500);
    Expect.AreEqual(Hex(TDigest.HashBytes(LAlgo, LData)), Hex(LCopy.Final), 'copy ' + IntToStr(Ord(LAlgo)));
    Expect.AreEqual(Hex(TDigest.HashBytes(LAlgo, LData)), Hex(LBase.Final), 'base ' + IntToStr(Ord(LAlgo)));
  end;
end;

procedure THashCryptoTests.Digest_SizesAndBlocks;
var
  LAlgo: TDigestAlgo;
begin
  for LAlgo := Low(TDigestAlgo) to High(TDigestAlgo) do
  begin
    Expect.AreEqual(TDigest.DigestSize(LAlgo), Length(TDigest.HashBytes(LAlgo, nil)), IntToStr(Ord(LAlgo)));
  end;

  Expect.AreEqual(136, TDigest.BlockSize(daSHA3_256));
  Expect.AreEqual(128, TDigest.BlockSize(daSHA384));
end;

function AllDigests(const AData: TBytes): string;
var
  LAlgo: TDigestAlgo;
  LByte: Byte;
begin
  Result := '';
  for LAlgo := Low(TDigestAlgo) to High(TDigestAlgo) do
  begin
    Result := Result + Hex(TDigest.HashBytes(LAlgo, AData)) + '|';
  end;

  LByte := 0;
  if Length(AData) > 0 then
  begin
    Result := Result + IntToHex(HashCrc32(AData[0], Length(AData)), 8) + IntToHex(HashCrc32C(AData[0], Length(AData)), 8) +
      IntToHex(HashCrc64Xz(AData[0], Length(AData)), 16) + IntToHex(HashAdler32(AData[0], Length(AData)), 8) +
      IntToHex(HashXXH3_64(AData[0], Length(AData)), 16);
  end
  else
  begin
    Result := Result + IntToHex(HashXXH3_64(LByte, 0), 16);
  end;

  Result := Result + Hex(TSHAKE128.HashBytes(AData, 200)) + Hex(TSHAKE256.HashBytes(AData, 200));
end;

procedure THashCryptoTests.Paths_EveryCpuTierAgrees;
const
  // 위에서부터 한 단계씩 기능을 빼 간다 — 각 줄이 어떤 CPU 의 경로를 흉내 낸다.
  TIERS: array[0..5] of THashCpuFeatures = (
    [hcSSE2, hcSSSE3, hcSSE41, hcSSE42, hcAVX2, hcSHANI, hcPCLMUL, hcVPCLMUL],
    [hcSSE2, hcSSSE3, hcSSE41, hcSSE42, hcAVX2, hcPCLMUL],
    [hcSSE2, hcSSSE3, hcSSE41, hcSSE42, hcPCLMUL],
    [hcSSE2, hcSSSE3],
    [hcSSE2],
    []);
  LENGTHS: array[0..13] of Integer = (0, 1, 3, 63, 64, 65, 127, 128, 129, 1023, 1024, 1025, 4097, 70000);
var
  LData: TBytes;
  LRef: array[0..13] of string;
  I: Integer;
  T: Integer;
begin
  RandSeed := 777;
  LData := RandomBytes(70000);
  HashSetCpuFeatureMask([]);
  try
    for I := 0 to High(LENGTHS) do
    begin
      LRef[I] := AllDigests(Copy(LData, 0, LENGTHS[I]));
    end;

    for T := 0 to High(TIERS) - 1 do
    begin
      HashSetCpuFeatureMask(TIERS[T]);
      for I := 0 to High(LENGTHS) do
      begin
        Expect.AreEqual(LRef[I], AllDigests(Copy(LData, 0, LENGTHS[I])), Format('tier %d len %d', [T, LENGTHS[I]]));
      end;
    end;
  finally
    HashSetCpuFeatureMask(HashCpuFeaturesDetected);
  end;
end;

procedure RunTests;
begin
  var LHashCryptoTests := THashCryptoTests.Create;
  try
    RunTest('THashCryptoTests.Hmac_Rfc4231',
      procedure begin LHashCryptoTests.Hmac_Rfc4231; end);
    RunTest('THashCryptoTests.Hmac_Rfc2202',
      procedure begin LHashCryptoTests.Hmac_Rfc2202; end);
    RunTest('THashCryptoTests.Hmac_AllAlgorithms_MatchPython',
      procedure begin LHashCryptoTests.Hmac_AllAlgorithms_MatchPython; end);
    RunTest('THashCryptoTests.Hmac_RandomMatchesRtl',
      procedure begin LHashCryptoTests.Hmac_RandomMatchesRtl; end);
    RunTest('THashCryptoTests.Hmac_ChunkedEqualsOneShot',
      procedure begin LHashCryptoTests.Hmac_ChunkedEqualsOneShot; end);
    RunTest('THashCryptoTests.Hmac_CopyKeepsKeyedState',
      procedure begin LHashCryptoTests.Hmac_CopyKeepsKeyedState; end);
    RunTest('THashCryptoTests.Pbkdf2_Rfc6070',
      procedure begin LHashCryptoTests.Pbkdf2_Rfc6070; end);
    RunTest('THashCryptoTests.Pbkdf2_Rfc7914',
      procedure begin LHashCryptoTests.Pbkdf2_Rfc7914; end);
    RunTest('THashCryptoTests.Pbkdf2_InvalidArgs',
      procedure begin LHashCryptoTests.Pbkdf2_InvalidArgs; end);
    RunTest('THashCryptoTests.Hkdf_Rfc5869',
      procedure begin LHashCryptoTests.Hkdf_Rfc5869; end);
    RunTest('THashCryptoTests.Hkdf_TooLong_Empty',
      procedure begin LHashCryptoTests.Hkdf_TooLong_Empty; end);
    RunTest('THashCryptoTests.Digest_MatchesTypedRecords',
      procedure begin LHashCryptoTests.Digest_MatchesTypedRecords; end);
    RunTest('THashCryptoTests.Digest_CopyToClonesState',
      procedure begin LHashCryptoTests.Digest_CopyToClonesState; end);
    RunTest('THashCryptoTests.Digest_SizesAndBlocks',
      procedure begin LHashCryptoTests.Digest_SizesAndBlocks; end);
    RunTest('THashCryptoTests.Paths_EveryCpuTierAgrees',
      procedure begin LHashCryptoTests.Paths_EveryCpuTierAgrees; end);
  finally
    LHashCryptoTests.Free;
  end;
end;

end.
