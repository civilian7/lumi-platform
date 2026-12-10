/// <summary>
///   Bob Jenkins lookup3(hashlittle) 32비트 — <b>비암호용</b> 해시 테이블 해시.
///   RTL System.Hash 의 THashBobJenkins 와 같은 값을 낸다 — RTL 에서 옮겨 온 코드가 저장해 둔 값을 그대로 쓰게.
/// </summary>
/// <remarks>
///   RTL 대응: <c>THashBobJenkins.GetHashValue(const AData; ALength; AInitialValue)</c> =
///   <c>Integer(HashJenkins3(AData, ALength, UInt32(AInitialValue)))</c>, <c>GetHashValue(string)</c> = 문자열의
///   <b>UTF-16 바이트</b>(<c>Length * SizeOf(Char)</c>)를 AInit 0 으로.
///   주의: RTL 의 <c>Update</c> 를 이어 부르면 직전 해시를 <b>다음 조각의 초기값</b>으로 넘긴다 — 이어 붙인 입력의 해시와
///   <b>다르다</b>. 그 값을 재현하려면 조각마다 <c>HashJenkins3(조각, 길이, 직전값)</c> 을 부른다.
///   주의: RTL 의 GetHashBytes·HashAsBytes 는 값을 <b>빅엔디언</b> 4바이트로, GetHashString 은 대문자 16진 8자리로 낸다.
///   Bob Jenkins 의 lookup3.c(공개 도메인) hashlittle 을 따라 쓴 것이다.
/// </remarks>
unit System.Hash.NonCrypto.Jenkins;

{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}
{$POINTERMATH ON}

interface

/// <summary>AData 의 ALen 바이트를 초기값 AInit 으로 해시한 lookup3 hashlittle 값.</summary>
/// <remarks>길이 0 이면 마무리 혼합 없이 <c>$DEADBEEF + AInit</c> 를 낸다(lookup3 원본 그대로).</remarks>
function HashJenkins3(const AData; ALen: NativeInt; AInit: UInt32 = 0): UInt32;

implementation

{$REGION 'uses'}
uses
  System.Hash.Base;
{$ENDREGION}

function HashJenkins3(const AData; ALen: NativeInt; AInit: UInt32): UInt32;
var
  LP: PByte;
  A, B, C: UInt32;
  LTail: array[0..11] of Byte;
begin
  A := UInt32($DEADBEEF) + UInt32(ALen) + AInit;
  B := A;
  C := A;
  LP := @AData;
  if ALen = 0 then
  begin
    Exit(C);
  end;

  while ALen > 12 do
  begin
    Inc(A, PUInt32(LP)^);
    Inc(B, PUInt32(LP + 4)^);
    Inc(C, PUInt32(LP + 8)^);
    Dec(A, C);
    A := A xor HashRotL32(C, 4);
    Inc(C, B);
    Dec(B, A);
    B := B xor HashRotL32(A, 6);
    Inc(A, C);
    Dec(C, B);
    C := C xor HashRotL32(B, 8);
    Inc(B, A);
    Dec(A, C);
    A := A xor HashRotL32(C, 16);
    Inc(C, B);
    Dec(B, A);
    B := B xor HashRotL32(A, 19);
    Inc(A, C);
    Dec(C, B);
    C := C xor HashRotL32(B, 4);
    Inc(B, A);
    Inc(LP, 12);
    Dec(ALen, 12);
  end;

  // 남은 1..12 바이트를 0 으로 채운 12바이트로 읽는다 — 원본의 길이별 분기와 같은 값이고 입력 밖을 읽지 않는다.
  FillChar(LTail, SizeOf(LTail), 0);
  Move(LP^, LTail[0], ALen);
  Inc(A, PUInt32(@LTail[0])^);
  Inc(B, PUInt32(@LTail[4])^);
  Inc(C, PUInt32(@LTail[8])^);

  C := C xor B;
  Dec(C, HashRotL32(B, 14));
  A := A xor C;
  Dec(A, HashRotL32(C, 11));
  B := B xor A;
  Dec(B, HashRotL32(A, 25));
  C := C xor B;
  Dec(C, HashRotL32(B, 16));
  A := A xor C;
  Dec(A, HashRotL32(C, 4));
  B := B xor A;
  Dec(B, HashRotL32(A, 14));
  C := C xor B;
  Dec(C, HashRotL32(B, 24));
  Result := C;
end;

end.
