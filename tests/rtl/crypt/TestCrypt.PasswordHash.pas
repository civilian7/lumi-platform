unit TestCrypt.PasswordHash;

// TCrypt.PasswordVerify 의 PBKDF2-SHA256(PHC 형식) 경로를 알려진 값으로 잰다 — 새 해시는 Argon2id 지만
// PBKDF2 로 저장된 해시도 확인돼야 한다.

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  TPasswordHashTests = class
  public
    procedure Pbkdf2_KnownVector_Verifies;
    procedure Pbkdf2_WrongPassword_False;
    procedure Pbkdf2_Utf8PasswordAndIterations_Verifies;
    procedure Pbkdf2_Malformed_FalseNoRaise;
    procedure Hash_RoundTrips;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Crypt;
{$ENDREGION}

const
  // PBKDF2-HMAC-SHA256("password", "salt", 1, 32) — RFC 7914 의 시험 값과 같은 계열.
  VECTOR_1 = '$pbkdf2-sha256$i=1$c2FsdA$Eg+2z/z4syxD5yJSVsT4N6hlSMkszDVICAWYfLcL4Xs';
  // PBKDF2-HMAC-SHA256(UTF-8 "비번1234", "0123456789abcdef", 1000, 32)
  VECTOR_2 = '$pbkdf2-sha256$i=1000$MDEyMzQ1Njc4OWFiY2RlZg$Y4TF0hGKOXvYt59eVYUPytj+BsZCI/+3eYjQOUo5kfE';

procedure TPasswordHashTests.Pbkdf2_KnownVector_Verifies;
begin
  Expect.IsTrue(TCrypt.PasswordVerify(VECTOR_1, 'password'));
end;

procedure TPasswordHashTests.Pbkdf2_WrongPassword_False;
begin
  Expect.IsFalse(TCrypt.PasswordVerify(VECTOR_1, 'Password'));
  Expect.IsFalse(TCrypt.PasswordVerify(VECTOR_1, ''));
end;

procedure TPasswordHashTests.Pbkdf2_Utf8PasswordAndIterations_Verifies;
begin
  Expect.IsTrue(TCrypt.PasswordVerify(VECTOR_2, '비번1234'));
  Expect.IsFalse(TCrypt.PasswordVerify(VECTOR_2.Replace('i=1000', 'i=999'), '비번1234'), '반복 횟수를 읽어야 한다');
end;

procedure TPasswordHashTests.Pbkdf2_Malformed_FalseNoRaise;
begin
  Expect.IsFalse(TCrypt.PasswordVerify('$pbkdf2-sha256$i=x$c2FsdA$Eg', 'password'));
  Expect.IsFalse(TCrypt.PasswordVerify('$pbkdf2-sha256$i=1$c2FsdA', 'password'));
  Expect.IsFalse(TCrypt.PasswordVerify('$pbkdf2-sha256$', 'password'));
end;

procedure TPasswordHashTests.Hash_RoundTrips;
begin
  var LHash := TCrypt.PasswordHash('1234');
  Expect.IsTrue(TCrypt.PasswordVerify(LHash, '1234'));
  Expect.IsFalse(TCrypt.PasswordVerify(LHash, '1235'));
  Expect.AreNotEqual(LHash, TCrypt.PasswordHash('1234'), '솔트가 달라야 한다');
end;

procedure RunTests;
begin
  var LPasswordHashTests := TPasswordHashTests.Create;
  try
    RunTest('TPasswordHashTests.Pbkdf2_KnownVector_Verifies',
      procedure begin LPasswordHashTests.Pbkdf2_KnownVector_Verifies; end);
    RunTest('TPasswordHashTests.Pbkdf2_WrongPassword_False',
      procedure begin LPasswordHashTests.Pbkdf2_WrongPassword_False; end);
    RunTest('TPasswordHashTests.Pbkdf2_Utf8PasswordAndIterations_Verifies',
      procedure begin LPasswordHashTests.Pbkdf2_Utf8PasswordAndIterations_Verifies; end);
    RunTest('TPasswordHashTests.Pbkdf2_Malformed_FalseNoRaise',
      procedure begin LPasswordHashTests.Pbkdf2_Malformed_FalseNoRaise; end);
    RunTest('TPasswordHashTests.Hash_RoundTrips',
      procedure begin LPasswordHashTests.Hash_RoundTrips; end);
  finally
    LPasswordHashTests.Free;
  end;
end;

end.
