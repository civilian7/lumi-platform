unit TestCrypt.Modern;

// Argon2·BLAKE2b·Ed25519·secretbox 델파이 구현을 표준 시험 값(RFC 7693·8032·9106)과 libsodium 이 만든 값으로 잰다.
// libsodium 값은 그것이 낸 해시 문자열·봉인을 그대로 옮겨 둔 것이라, 형식이 어긋나면 기존 저장값을 못 읽게 된다.

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  TCryptModernTests = class
  public
    procedure Blake2b_KnownVector;
    procedure Argon2_Rfc9106;
    procedure PasswordVerify_ReadsLibsodiumHash;
    procedure PasswordVerify_MalformedOrOutOfRange_False;
    procedure PasswordHash_IsArgon2idInteractive;
    procedure Ed25519_Rfc8032;
    procedure Ed25519_KeypairRoundTrip;
    procedure Ed25519_RejectsForgeries;
    procedure SecretBox_MatchesLibsodium;
    procedure SecretBox_TamperedRaises;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Crypt,
  System.Crypt.Argon2;
{$ENDREGION}

function Hex(const AText: string): TBytes;
begin
  SetLength(Result, Length(AText) div 2);
  for var I := 0 to High(Result) do
  begin
    Result[I] := StrToInt('$' + Copy(AText, 2 * I + 1, 2));
  end;
end;

function ToHex(const ABytes: TBytes): string;
begin
  Result := '';
  for var B in ABytes do
  begin
    Result := Result + IntToHex(B, 2).ToLower;
  end;
end;

function Filled(ACount: Integer; AValue: Byte): TBytes;
begin
  SetLength(Result, ACount);
  FillChar(Result[0], ACount, AValue);
end;

function Range(ACount: Integer; AFirst: Byte): TBytes;
begin
  SetLength(Result, ACount);
  for var I := 0 to ACount - 1 do
  begin
    Result[I] := AFirst + I;
  end;
end;

const
  // libsodium crypto_pwhash_str(UTF-8 "비번 1234")
  SODIUM_HASH = '$argon2id$v=19$m=65536,t=2,p=1$Dsbr9ltG8Qvt5A+yCUIF0g$tNDwb6cerFDPDhccn9TeyFSWwlIz4/hC9JiXQh3Db8E';
  // libsodium crypto_secretbox_easy(키 00..1f, nonce 20..37, 아래 평문)
  BOX_PLAIN = 'secretbox 시험 — 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  SODIUM_BOX = '59cebcd309739546bd10befdb1d86920823c2ed7285338f97115b9e590a5206c99503d1fd12912468f4206a4f523959cd568' +
    'b4a69d9948fd905a66bdc2e54733d1b5ceac6e06c5cd9a6f4aadae217560ca2c7ba430a2c51428a0524d36ec18dc26e927def9';

procedure TCryptModernTests.Blake2b_KnownVector;
begin
  Expect.AreEqual('ba80a53f981c4d0d6a2797b69f12f6e94c212f14685ac4b74b12bb6fdbffa2d17d87c5392aab792dc252d5de4533cc95' +
    '18d38aa8dbf1925ab92386edd4009923', ToHex(Blake2b(TEncoding.ASCII.GetBytes('abc'), 64)));
end;

procedure TCryptModernTests.Argon2_Rfc9106;
begin
  var LPw := Filled(32, 1);
  var LSalt := Filled(16, 2);
  var LSecret := Filled(8, 3);
  var LData := Filled(12, 4);
  Expect.AreEqual('512b391b6f1162975371d30919734294f868e3be3984f3c1a13a4db9fabe4acb',
    ToHex(Argon2(atArgon2d, 3, 32, 4, LPw, LSalt, 32, LSecret, LData)), 'argon2d');
  Expect.AreEqual('c814d9d1dc7f37aa13f0d77f2494bda1c8de6b016dd388d29952a4c4672b6ce8',
    ToHex(Argon2(atArgon2i, 3, 32, 4, LPw, LSalt, 32, LSecret, LData)), 'argon2i');
  Expect.AreEqual('0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659',
    ToHex(Argon2(atArgon2id, 3, 32, 4, LPw, LSalt, 32, LSecret, LData)), 'argon2id');
end;

procedure TCryptModernTests.PasswordVerify_ReadsLibsodiumHash;
begin
  Expect.IsTrue(TCrypt.PasswordVerify(SODIUM_HASH, '비번 1234'));
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH, '비번 1235'));
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH, ''));
end;

procedure TCryptModernTests.PasswordVerify_MalformedOrOutOfRange_False;
begin
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH.Replace('v=19', 'v=16'), '비번 1234'), '버전');
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH.Replace('m=65536', 'm=999999999'), '비번 1234'), '메모리 상한');
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH.Replace('t=2', 't=0'), '비번 1234'), '반복 0');
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH.Replace('argon2id', 'argon2x'), '비번 1234'), '종류');
  Expect.IsFalse(TCrypt.PasswordVerify(SODIUM_HASH.Replace('$Dsbr', '$!sbr'), '비번 1234'), 'Base64');
  Expect.IsFalse(TCrypt.PasswordVerify('$argon2id$v=19$m=65536,t=2,p=1$Dsbr9ltG8Qvt5A+yCUIF0g', '비번 1234'), '조각 수');
  Expect.IsFalse(TCrypt.PasswordVerify('', '비번 1234'));
  Expect.IsFalse(TCrypt.PasswordVerify('평문', '평문'));
end;

procedure TCryptModernTests.PasswordHash_IsArgon2idInteractive;
begin
  var LHash := TCrypt.PasswordHash('가나다');
  Expect.StartsWith('$argon2id$v=19$m=65536,t=2,p=1$', LHash, 'libsodium 기본값과 같은 형식');
  Expect.IsTrue(TCrypt.PasswordVerify(LHash, '가나다'));
end;

procedure TCryptModernTests.Ed25519_Rfc8032;
begin
  // RFC 8032 7.1 TEST 1·2 — 개인키는 libsodium 처럼 시드 + 공개키
  var LPk := Hex('d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a');
  var LSk := Hex('9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60') + LPk;
  var LSig := TCrypt.Sign(nil, LSk);
  Expect.AreEqual('e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46b' +
    'd25bf5f0595bbe24655141438e7a100b', ToHex(LSig));
  Expect.IsTrue(TCrypt.Verify(nil, LSig, LPk));

  LPk := Hex('3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c');
  LSk := Hex('4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb') + LPk;
  LSig := TCrypt.Sign(Hex('72'), LSk);
  Expect.AreEqual('92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c' +
    '387b2eaeb4302aeeb00d291612bb0c00', ToHex(LSig));
  Expect.IsTrue(TCrypt.Verify(Hex('72'), LSig, LPk));
  Expect.IsFalse(TCrypt.Verify(Hex('73'), LSig, LPk), '다른 메시지');
end;

procedure TCryptModernTests.Ed25519_KeypairRoundTrip;
begin
  var LPk, LSk: TBytes;
  TCrypt.SignKeypair(LPk, LSk);
  Expect.AreEqual(32, Integer(Length(LPk)));
  Expect.AreEqual(64, Integer(Length(LSk)));
  Expect.AreEqual(ToHex(LPk), ToHex(Copy(LSk, 32, 32)), '개인키 뒤 32바이트가 공개키');
  var LMsg := TEncoding.UTF8.GetBytes('업데이트 목록');
  Expect.IsTrue(TCrypt.Verify(LMsg, TCrypt.Sign(LMsg, LSk), LPk));
  Expect.WillRaise(
    procedure
    begin
      TCrypt.Sign(LMsg, Copy(LSk, 0, 32));
    end, ECryptError);
end;

procedure TCryptModernTests.Ed25519_RejectsForgeries;
const
  L = 'edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010';
begin
  var LPk := Hex('3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c');
  var LMsg := Hex('72');
  var LSig := Hex('92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da085ac1e43e15996e458f3613d0f11d8c' +
    '387b2eaeb4302aeeb00d291612bb0c00');

  for var I := 0 to 63 do
  begin
    var LBad := Copy(LSig);
    LBad[I] := LBad[I] xor 1;
    Expect.IsFalse(TCrypt.Verify(LMsg, LBad, LPk), '서명 바이트 ' + IntToStr(I));
  end;

  // S 에 L 을 더하면 같은 점을 가리키지만 정규형이 아니다 — libsodium 처럼 거부(서명 가변성 차단)
  var LMalleable := Copy(LSig);
  var LL := Hex(L);
  var LCarry := 0;
  for var I := 0 to 31 do
  begin
    LCarry := LCarry + LMalleable[32 + I] + LL[I];
    LMalleable[32 + I] := Byte(LCarry);
    LCarry := LCarry shr 8;
  end;

  Expect.IsFalse(TCrypt.Verify(LMsg, LMalleable, LPk), 'S + L');

  // 작은 위수 점 — 아래 둘은 서명 등식([S]B = R + hA)이 성립한다. 작은 위수 검사만이 막는다(libsodium 도 거부).
  // 공개키 = 항등원, R = 기준점, S = 1 — 어떤 메시지에도 맞는 「만능 서명」이 된다
  Expect.IsFalse(TCrypt.Verify(LMsg,
    Hex('58666666666666666666666666666666666666666666666666666666666666660100000000000000000000000000000000000000000000000000000000000000'),
    Hex('0100000000000000000000000000000000000000000000000000000000000000')), '작은 위수 공개키');
  // R = 항등원, 공개키 = 1234567·B, S = h·a
  Expect.IsFalse(TCrypt.Verify(LMsg,
    Hex('0100000000000000000000000000000000000000000000000000000000000000fd12fbf71b1c66560a11e21eb336c2cc0c98360de971db300a06edc4a3e6120f'),
    Hex('62244e218f4deae680de9a6832ab808cbda6da6451c5caae6be7eca4d466b5d9')), '작은 위수 R');

  Expect.IsFalse(TCrypt.Verify(LMsg, Copy(LSig, 0, 63), LPk), '서명 길이');
  Expect.IsFalse(TCrypt.Verify(LMsg, LSig, Copy(LPk, 0, 31)), '공개키 길이');
  Expect.IsFalse(TCrypt.Verify(LMsg, LSig, Filled(32, $ff)), '정규형이 아닌 공개키');
end;

procedure TCryptModernTests.SecretBox_MatchesLibsodium;
begin
  var LKey := Range(32, 0);
  var LNonce := Range(24, $20);
  var LPlain := TEncoding.UTF8.GetBytes(BOX_PLAIN);
  Expect.AreEqual(SODIUM_BOX, ToHex(TCrypt.SecretBox(LPlain, LKey, LNonce)));
  Expect.AreEqual(BOX_PLAIN, TEncoding.UTF8.GetString(TCrypt.SecretBoxOpen(Hex(SODIUM_BOX), LKey, LNonce)));
  Expect.AreEqual(16, Integer(Length(TCrypt.SecretBox(nil, LKey, LNonce))), '빈 평문은 MAC 만');
  Expect.AreEqual(0, Integer(Length(TCrypt.SecretBoxOpen(TCrypt.SecretBox(nil, LKey, LNonce), LKey, LNonce))));
end;

procedure TCryptModernTests.SecretBox_TamperedRaises;
begin
  var LKey := Range(32, 0);
  var LNonce := Range(24, $20);
  for var I in [0, 15, 16, 50] do
  begin
    var LBox := Hex(SODIUM_BOX);
    LBox[I] := LBox[I] xor $80;
    Expect.WillRaise(
      procedure
      begin
        TCrypt.SecretBoxOpen(LBox, LKey, LNonce);
      end, ECryptError, '바이트 ' + IntToStr(I));
  end;

  Expect.WillRaise(
    procedure
    begin
      TCrypt.SecretBoxOpen(Hex(SODIUM_BOX), Range(32, 1), LNonce);
    end, ECryptError, '다른 키');
end;

procedure RunTests;
begin
  var LCryptModernTests := TCryptModernTests.Create;
  try
    RunTest('TCryptModernTests.Blake2b_KnownVector',
      procedure begin LCryptModernTests.Blake2b_KnownVector; end);
    RunTest('TCryptModernTests.Argon2_Rfc9106',
      procedure begin LCryptModernTests.Argon2_Rfc9106; end);
    RunTest('TCryptModernTests.PasswordVerify_ReadsLibsodiumHash',
      procedure begin LCryptModernTests.PasswordVerify_ReadsLibsodiumHash; end);
    RunTest('TCryptModernTests.PasswordVerify_MalformedOrOutOfRange_False',
      procedure begin LCryptModernTests.PasswordVerify_MalformedOrOutOfRange_False; end);
    RunTest('TCryptModernTests.PasswordHash_IsArgon2idInteractive',
      procedure begin LCryptModernTests.PasswordHash_IsArgon2idInteractive; end);
    RunTest('TCryptModernTests.Ed25519_Rfc8032',
      procedure begin LCryptModernTests.Ed25519_Rfc8032; end);
    RunTest('TCryptModernTests.Ed25519_KeypairRoundTrip',
      procedure begin LCryptModernTests.Ed25519_KeypairRoundTrip; end);
    RunTest('TCryptModernTests.Ed25519_RejectsForgeries',
      procedure begin LCryptModernTests.Ed25519_RejectsForgeries; end);
    RunTest('TCryptModernTests.SecretBox_MatchesLibsodium',
      procedure begin LCryptModernTests.SecretBox_MatchesLibsodium; end);
    RunTest('TCryptModernTests.SecretBox_TamperedRaises',
      procedure begin LCryptModernTests.SecretBox_TamperedRaises; end);
  finally
    LCryptModernTests.Free;
  end;
end;

end.
