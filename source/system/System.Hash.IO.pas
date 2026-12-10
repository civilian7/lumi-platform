/// <summary>
///   System.Hash.* 의 RTL 어댑터 — TBytes·문자열(UTF-8)·스트림·파일을 해시 핵심 유닛에 잇는다.
/// </summary>
/// <remarks>
///   핵심 유닛(<c>System.Hash.Crypto*</c>·<c>System.Hash.NonCrypto.*</c>)은 System 만 쓰고 예외를 던지지 않는다. 이 유닛이
///   System.SysUtils·System.Classes 를 쓰는 유일한 자리이고, 잘못된 인자에는 EArgumentException 을 던진다.
///   문자열은 언제나 UTF-8 바이트로 해시한다(RTL System.Hash 의 string 오버로드와 같다).
/// </remarks>
unit System.Hash.IO;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Hash.Crypto;
{$ENDREGION}

type
  /// <summary>해시를 RTL 값(TBytes·string·TStream·파일)으로 다루는 클래스 메서드 모음. 상태 없음.</summary>
  THashIO = class
  public
    { ── 다이제스트 ── }
    /// <summary>바이트 배열의 다이제스트.</summary>
    class function Digest(AAlgo: TDigestAlgo; const AData: TBytes): TBytes; static;
    /// <summary>문자열(UTF-8)의 다이제스트.</summary>
    class function DigestString(AAlgo: TDigestAlgo; const AText: string): TBytes; static;
    /// <summary>바이트 배열의 다이제스트 — 소문자 16진.</summary>
    class function DigestHex(AAlgo: TDigestAlgo; const AData: TBytes): string; static;
    /// <summary>문자열(UTF-8)의 다이제스트 — 소문자 16진.</summary>
    class function DigestStringHex(AAlgo: TDigestAlgo; const AText: string): string; static;
    /// <summary>스트림의 현재 위치부터 끝까지의 다이제스트. 1MB 씩 읽는다.</summary>
    class function DigestStream(AAlgo: TDigestAlgo; AStream: TStream): TBytes; static;
    /// <summary>파일의 다이제스트. 통째로 올리지 않고 나눠 읽는다.</summary>
    /// <exception cref="EFOpenError">파일을 열 수 없을 때</exception>
    class function DigestFile(AAlgo: TDigestAlgo; const AFileName: string): TBytes; static;
    /// <summary>파일의 다이제스트 — 소문자 16진.</summary>
    /// <exception cref="EFOpenError">파일을 열 수 없을 때</exception>
    class function DigestFileHex(AAlgo: TDigestAlgo; const AFileName: string): string; static;

    { ── HMAC·KDF ── }
    /// <summary>HMAC.</summary>
    class function Hmac(AAlgo: TDigestAlgo; const AKey, AData: TBytes): TBytes; static;
    /// <summary>HMAC — 키와 메시지를 UTF-8 로.</summary>
    class function HmacString(AAlgo: TDigestAlgo; const AKey, AText: string): TBytes; static;
    /// <summary>HMAC — 소문자 16진.</summary>
    class function HmacHex(AAlgo: TDigestAlgo; const AKey, AData: TBytes): string; static;
    /// <summary>PBKDF2-HMAC.</summary>
    /// <exception cref="EArgumentException">반복이 1 미만이거나 길이가 1 미만일 때</exception>
    class function Pbkdf2(AAlgo: TDigestAlgo; const APassword, ASalt: TBytes; AIterations, ADkLen: Integer): TBytes; static;
    /// <summary>HKDF(RFC 5869).</summary>
    /// <exception cref="EArgumentException">길이가 음수이거나 255 × 다이제스트 길이를 넘을 때</exception>
    class function Hkdf(AAlgo: TDigestAlgo; const AIkm, ASalt, AInfo: TBytes; ALen: Integer): TBytes; static;

    { ── 비암호 ── }
    /// <summary>CRC-32(IEEE, zlib 과 같다). AInit 에 직전 결과를 주면 이어 계산한다.</summary>
    class function Crc32(const AData: TBytes; AInit: Cardinal = 0): Cardinal; static;
    /// <summary>스트림 현재 위치부터 끝까지의 CRC-32.</summary>
    class function Crc32Stream(AStream: TStream): Cardinal; static;
    /// <summary>파일의 CRC-32.</summary>
    /// <exception cref="EFOpenError">파일을 열 수 없을 때</exception>
    class function Crc32File(const AFileName: string): Cardinal; static;
    /// <summary>CRC-32C(Castagnoli). AInit 에 직전 결과를 주면 이어 계산한다.</summary>
    class function Crc32C(const AData: TBytes; AInit: Cardinal = 0): Cardinal; static;
    /// <summary>xxHash64.</summary>
    class function XXH64(const AData: TBytes; ASeed: UInt64 = 0): UInt64; static;
    /// <summary>파일의 xxHash64(시드 0).</summary>
    /// <exception cref="EFOpenError">파일을 열 수 없을 때</exception>
    class function XXH64File(const AFileName: string): UInt64; static;

    { ── 변환 ── }
    /// <summary>소문자 16진.</summary>
    class function ToHex(const AData: TBytes): string; static;
    /// <summary>16진(대소문자 무관)을 바이트로.</summary>
    /// <exception cref="EConvertError">홀수 길이이거나 16진이 아닌 문자가 있을 때</exception>
    class function FromHex(const AHex: string): TBytes; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysConst,
  System.RTLConsts,
  System.Hash.Base,
  System.Hash.NonCrypto.CRC,
  System.Hash.NonCrypto.XXHash;
{$ENDREGION}

const
  READ_CHUNK = 1024 * 1024;

{ THashIO }

class function THashIO.Digest(AAlgo: TDigestAlgo; const AData: TBytes): TBytes;
begin
  Result := TDigest.HashBytes(AAlgo, AData);
end;

class function THashIO.DigestString(AAlgo: TDigestAlgo; const AText: string): TBytes;
begin
  Result := TDigest.HashBytes(AAlgo, TEncoding.UTF8.GetBytes(AText));
end;

class function THashIO.DigestHex(AAlgo: TDigestAlgo; const AData: TBytes): string;
begin
  Result := HashToHex(Digest(AAlgo, AData));
end;

class function THashIO.DigestStringHex(AAlgo: TDigestAlgo; const AText: string): string;
begin
  Result := HashToHex(DigestString(AAlgo, AText));
end;

class function THashIO.DigestStream(AAlgo: TDigestAlgo; AStream: TStream): TBytes;
var
  LCtx: TDigest;
  LBuf: TBytes;
  LRead: Integer;
begin
  LCtx.Init(AAlgo);
  SetLength(LBuf, READ_CHUNK);
  repeat
    LRead := AStream.Read(LBuf[0], READ_CHUNK);
    if LRead > 0 then
    begin
      LCtx.Update(LBuf[0], LRead);
    end;
  until LRead <= 0;

  Result := LCtx.Final;
end;

class function THashIO.DigestFile(AAlgo: TDigestAlgo; const AFileName: string): TBytes;
var
  LStream: TFileStream;
begin
  LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := DigestStream(AAlgo, LStream);
  finally
    LStream.Free;
  end;
end;

class function THashIO.DigestFileHex(AAlgo: TDigestAlgo; const AFileName: string): string;
begin
  Result := HashToHex(DigestFile(AAlgo, AFileName));
end;

class function THashIO.Hmac(AAlgo: TDigestAlgo; const AKey, AData: TBytes): TBytes;
begin
  Result := THmac.MacBytes(AAlgo, AKey, AData);
end;

class function THashIO.HmacString(AAlgo: TDigestAlgo; const AKey, AText: string): TBytes;
begin
  Result := THmac.MacBytes(AAlgo, TEncoding.UTF8.GetBytes(AKey), TEncoding.UTF8.GetBytes(AText));
end;

class function THashIO.HmacHex(AAlgo: TDigestAlgo; const AKey, AData: TBytes): string;
begin
  Result := HashToHex(Hmac(AAlgo, AKey, AData));
end;

class function THashIO.Pbkdf2(AAlgo: TDigestAlgo; const APassword, ASalt: TBytes; AIterations, ADkLen: Integer): TBytes;
begin
  if (AIterations < 1) or (ADkLen < 1) then
  begin
    raise EArgumentException.Create(SArgumentOutOfRange);
  end;

  Result := Pbkdf2Hmac(AAlgo, APassword, ASalt, Cardinal(AIterations), ADkLen);
end;

class function THashIO.Hkdf(AAlgo: TDigestAlgo; const AIkm, ASalt, AInfo: TBytes; ALen: Integer): TBytes;
begin
  if (ALen < 0) or (ALen > 255 * TDigest.DigestSize(AAlgo)) then
  begin
    raise EArgumentException.Create(SArgumentOutOfRange);
  end;

  Result := System.Hash.Crypto.Hkdf(AAlgo, AIkm, ASalt, AInfo, ALen);
end;

class function THashIO.Crc32(const AData: TBytes; AInit: Cardinal): Cardinal;
begin
  if Length(AData) = 0 then
  begin
    Result := AInit;
  end
  else
  begin
    Result := HashCrc32(AData[0], Length(AData), AInit);
  end;
end;

class function THashIO.Crc32Stream(AStream: TStream): Cardinal;
var
  LBuf: TBytes;
  LRead: Integer;
begin
  Result := 0;
  SetLength(LBuf, READ_CHUNK);
  repeat
    LRead := AStream.Read(LBuf[0], READ_CHUNK);
    if LRead > 0 then
    begin
      Result := HashCrc32(LBuf[0], LRead, Result);
    end;
  until LRead <= 0;
end;

class function THashIO.Crc32File(const AFileName: string): Cardinal;
var
  LStream: TFileStream;
begin
  LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    Result := Crc32Stream(LStream);
  finally
    LStream.Free;
  end;
end;

class function THashIO.Crc32C(const AData: TBytes; AInit: Cardinal): Cardinal;
begin
  if Length(AData) = 0 then
  begin
    Result := AInit;
  end
  else
  begin
    Result := HashCrc32C(AData[0], Length(AData), AInit);
  end;
end;

class function THashIO.XXH64(const AData: TBytes; ASeed: UInt64): UInt64;
var
  LDummy: Byte;
begin
  if Length(AData) = 0 then
  begin
    LDummy := 0;
    Result := HashXXH64(LDummy, 0, ASeed);
  end
  else
  begin
    Result := HashXXH64(AData[0], Length(AData), ASeed);
  end;
end;

class function THashIO.XXH64File(const AFileName: string): UInt64;
var
  LStream: TFileStream;
  LCtx: TXXH64;
  LBuf: TBytes;
  LRead: Integer;
begin
  LStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    LCtx.Init(0);
    SetLength(LBuf, READ_CHUNK);
    repeat
      LRead := LStream.Read(LBuf[0], READ_CHUNK);
      if LRead > 0 then
      begin
        LCtx.Update(LBuf[0], LRead);
      end;
    until LRead <= 0;

    Result := LCtx.Final;
  finally
    LStream.Free;
  end;
end;

class function THashIO.ToHex(const AData: TBytes): string;
begin
  Result := HashToHex(AData);
end;

class function THashIO.FromHex(const AHex: string): TBytes;
begin
  if not HashTryFromHex(AHex, Result) then
  begin
    raise EConvertError.Create(SInvalidInput);
  end;
end;

end.
