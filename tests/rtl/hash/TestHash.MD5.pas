unit TestHash.MD5;

{ MD5(System.Hash.Crypto.MD5) 픽스처.

  벡터 출처: RFC 1321 부록 A.5 테스트 모음 일곱 개 전부. 그 밖에 임의 조각 Update 와 RTL THashMD5 무작위 대조. }

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  TMD5Tests = class
  public
    procedure Rfc1321_Suite(const AText, AExpected: string);
    procedure ChunkedUpdate_MatchesOneShot;
    procedure RandomInput_MatchesRtl;
    procedure CopiedContext_ContinuesIndependently;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Hash,
  System.Hash.Base,
  System.Hash.Crypto.MD5;
{$ENDREGION}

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

function Md5Hex(const AData: TBytes): string;
var
  LDigest: TMD5Digest;
begin
  LDigest := TMD5Value.HashBytes(AData);
  Result := HashToHex(LDigest, SizeOf(LDigest));
end;

{ TMD5Tests }

procedure TMD5Tests.Rfc1321_Suite(const AText, AExpected: string);
begin
  Expect.AreEqual(AExpected, Md5Hex(TEncoding.ASCII.GetBytes(AText)));
end;

procedure TMD5Tests.ChunkedUpdate_MatchesOneShot;
var
  LData: TBytes;
  LCtx: TMD5Value;
  LDigest: TMD5Digest;
  LPos: Integer;
  LLen: Integer;
  LRound: Integer;
begin
  RandSeed := 1321;
  for LRound := 0 to 199 do
  begin
    LData := RandomBytes(Random(1500));
    LCtx.Init;
    LPos := 0;
    while LPos < Length(LData) do
    begin
      LLen := 1 + Random(130);
      if LLen > Length(LData) - LPos then
      begin
        LLen := Length(LData) - LPos;
      end;

      LCtx.Update(LData[LPos], LLen);
      Inc(LPos, LLen);
    end;

    LDigest := LCtx.Final;
    Expect.AreEqual(Md5Hex(LData), HashToHex(LDigest, SizeOf(LDigest)), Format('round %d', [LRound]));
  end;
end;

procedure TMD5Tests.RandomInput_MatchesRtl;
var
  LData: TBytes;
  LRtl: THashMD5;
  LRound: Integer;
begin
  RandSeed := 5;
  for LRound := 0 to 299 do
  begin
    LData := RandomBytes(Random(4000));
    LRtl := THashMD5.Create;
    LRtl.Update(LData);
    Expect.AreEqual(HashToHex(LRtl.HashAsBytes), Md5Hex(LData), Format('round %d', [LRound]));
  end;
end;

procedure TMD5Tests.CopiedContext_ContinuesIndependently;
var
  LA: TMD5Value;
  LB: TMD5Value;
  LDa: TMD5Digest;
  LDb: TMD5Digest;
  LPrefix: TBytes;
begin
  LPrefix := RandomBytes(70);
  LA.Init;
  LA.UpdateBytes(LPrefix);
  LB := LA;
  LA.UpdateBytes(LPrefix);
  LDa := LA.Final;
  LB.UpdateBytes(LPrefix);
  LDb := LB.Final;
  Expect.AreEqual(HashToHex(LDa, 16), HashToHex(LDb, 16));
  Expect.AreEqual(Md5Hex(LPrefix + LPrefix), HashToHex(LDa, 16));
end;

procedure RunTests;
begin
  var LMD5Tests := TMD5Tests.Create;
  try
    RunTest('TMD5Tests.Rfc1321_Suite(empty)',
      procedure begin LMD5Tests.Rfc1321_Suite('', 'd41d8cd98f00b204e9800998ecf8427e'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(a)',
      procedure begin LMD5Tests.Rfc1321_Suite('a', '0cc175b9c0f1b6a831c399e269772661'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(abc)',
      procedure begin LMD5Tests.Rfc1321_Suite('abc', '900150983cd24fb0d6963f7d28e17f72'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(message digest)',
      procedure begin LMD5Tests.Rfc1321_Suite('message digest', 'f96b697d7cb7938d525a2f31aaf161d0'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(alphabet)',
      procedure begin LMD5Tests.Rfc1321_Suite('abcdefghijklmnopqrstuvwxyz', 'c3fcd3d76192e4007dfb496cca67e13b'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(alnum)',
      procedure begin LMD5Tests.Rfc1321_Suite('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789', 'd174ab98d277d9f5a5611c2c9f419d9f'); end);
    RunTest('TMD5Tests.Rfc1321_Suite(digits)',
      procedure begin LMD5Tests.Rfc1321_Suite('12345678901234567890123456789012345678901234567890123456789012345678901234567890', '57edf4a22be3c955ac49da2e2107b67a'); end);
    RunTest('TMD5Tests.ChunkedUpdate_MatchesOneShot',
      procedure begin LMD5Tests.ChunkedUpdate_MatchesOneShot; end);
    RunTest('TMD5Tests.RandomInput_MatchesRtl',
      procedure begin LMD5Tests.RandomInput_MatchesRtl; end);
    RunTest('TMD5Tests.CopiedContext_ContinuesIndependently',
      procedure begin LMD5Tests.CopiedContext_ContinuesIndependently; end);
  finally
    LMD5Tests.Free;
  end;
end;

end.
