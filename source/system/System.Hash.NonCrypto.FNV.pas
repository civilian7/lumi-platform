/// <summary>
///   FNV-1a 32/64비트 — <b>비암호용</b>. 짧은 키(식별자·경로·열 이름)를 해시 테이블에 넣을 때 쓴다.
///   구현이 단순하고 짧은 키에서 빠르지만 긴 입력은 바이트 단위라 느리다 — 긴 입력은 XXH3 를 쓴다.
/// </summary>
/// <remarks>
///   RTL System.Hash 의 THashFNV1a32/THashFNV1a64 와 같은 알고리즘·같은 초기값이다. RTL 의
///   <c>GetHashValue(const AData; ALength; AInitialValue)</c> 는 <c>HashFnv1a32(AData, ALength, AInitialValue)</c> 와 같고,
///   <c>GetHashValue(string)</c> 는 문자열의 <b>UTF-16 바이트</b>(<c>Length * SizeOf(Char)</c>)를,
///   <c>GetHashValue(RawByteString)</c> 는 원 바이트를 해시한다. RTL 의 <c>Update</c> 를 이어 부르는 것은 직전 값을
///   AInit 으로 넘기는 것과 같다(이어 붙인 입력의 해시와 같다).
///   주의: RTL 의 GetHashString 은 <b>대문자</b> 16진 8자리, GetHashBytes·HashAsBytes 는 값을 <b>리틀엔디언</b>으로 낸다.
/// </remarks>
unit System.Hash.NonCrypto.FNV;

{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}
{$POINTERMATH ON}

interface

const
  /// <summary>FNV-1a 32비트 오프셋 기준값.</summary>
  FNV1A32_OFFSET = UInt32(2166136261);
  /// <summary>FNV-1a 64비트 오프셋 기준값.</summary>
  FNV1A64_OFFSET = UInt64(14695981039346656037);

/// <summary>AData 의 ALen 바이트를 해시한 32비트 FNV-1a. AInit 에 직전 값을 주면 이어서 계산한다.</summary>
function HashFnv1a32(const AData; ALen: NativeInt; AInit: UInt32 = FNV1A32_OFFSET): UInt32;
/// <summary>AData 의 ALen 바이트를 해시한 64비트 FNV-1a. AInit 에 직전 값을 주면 이어서 계산한다.</summary>
function HashFnv1a64(const AData; ALen: NativeInt; AInit: UInt64 = FNV1A64_OFFSET): UInt64;

implementation

const
  FNV32_PRIME = UInt32(16777619);
  FNV64_PRIME = UInt64(1099511628211);

function HashFnv1a32(const AData; ALen: NativeInt; AInit: UInt32): UInt32;
var
  LP: PByte;
  LEnd: PByte;
begin
  Result := AInit;
  LP := @AData;
  LEnd := LP + ALen;
  while LP < LEnd do
  begin
    Result := (Result xor LP^) * FNV32_PRIME;
    Inc(LP);
  end;
end;

function HashFnv1a64(const AData; ALen: NativeInt; AInit: UInt64): UInt64;
var
  LP: PByte;
  LEnd: PByte;
begin
  Result := AInit;
  LP := @AData;
  LEnd := LP + ALen;
  while LP < LEnd do
  begin
    Result := (Result xor LP^) * FNV64_PRIME;
    Inc(LP);
  end;
end;

end.
