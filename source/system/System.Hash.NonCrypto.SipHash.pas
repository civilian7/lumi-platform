/// <summary>
///   SipHash-2-4(Aumasson·Bernstein) — 해시 테이블 홍수 공격 방어용 키 PRF. <b>MAC·서명 용도 아님</b>
///   (64비트 출력이라 위조 저항이 모자란다 — 메시지 인증은 System.Hash.Crypto 의 HMAC 을 쓴다).
///   외부에서 들어온 키(HTTP 헤더·JSON 키 등)를 테이블에 넣을 때 프로세스마다 무작위 키로 쓴다.
/// </summary>
/// <remarks>
///   참조 구현(github.com/veorq/SipHash)의 vectors.h 64개와 같은 값을 낸다.
///   HashLib4Pascal(MIT, source/system/LICENSE-HashLib4Pascal.txt)의 HlpSipHash 를 다듬은 것이다.
/// </remarks>
unit System.Hash.NonCrypto.SipHash;

{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}
{$POINTERMATH ON}

interface

{$REGION 'uses'}
uses
  System.Hash.Base;
{$ENDREGION}

/// <summary>16바이트 키 AKey 로 AData 의 ALen 바이트를 해시한 SipHash-2-4(64비트, 참조 구현의 리틀엔디언 출력을 정수로 읽은 값).</summary>
function HashSipHash24(const AKey: TDigest16; const AData; ALen: NativeInt): UInt64;

implementation

function HashSipHash24(const AKey: TDigest16; const AData; ALen: NativeInt): UInt64;
var
  V0, V1, V2, V3: UInt64;
  K0, K1: UInt64;
  M: UInt64;
  LP: PByte;
  LBlocks: NativeInt;
  I: NativeInt;
  LTail: array[0..7] of Byte;

begin
  // 주의: 라운드를 풀어 적는다 — var 인자 인라인 절차로 두면 상태가 레지스터에 남지 않아 4배 느리다.
  K0 := PUInt64(@AKey[0])^;
  K1 := PUInt64(@AKey[8])^;
  V0 := K0 xor UInt64($736F6D6570736575);
  V1 := K1 xor UInt64($646F72616E646F6D);
  V2 := K0 xor UInt64($6C7967656E657261);
  V3 := K1 xor UInt64($7465646279746573);
  LP := @AData;
  LBlocks := ALen div 8;
  for I := 0 to LBlocks - 1 do
  begin
    M := PUInt64(LP + I * 8)^;
    V3 := V3 xor M;
    V0 := V0 + V1;
    V1 := (V1 shl 13) or (V1 shr 51);
    V1 := V1 xor V0;
    V0 := (V0 shl 32) or (V0 shr 32);
    V2 := V2 + V3;
    V3 := (V3 shl 16) or (V3 shr 48);
    V3 := V3 xor V2;
    V0 := V0 + V3;
    V3 := (V3 shl 21) or (V3 shr 43);
    V3 := V3 xor V0;
    V2 := V2 + V1;
    V1 := (V1 shl 17) or (V1 shr 47);
    V1 := V1 xor V2;
    V2 := (V2 shl 32) or (V2 shr 32);
    V0 := V0 + V1;
    V1 := (V1 shl 13) or (V1 shr 51);
    V1 := V1 xor V0;
    V0 := (V0 shl 32) or (V0 shr 32);
    V2 := V2 + V3;
    V3 := (V3 shl 16) or (V3 shr 48);
    V3 := V3 xor V2;
    V0 := V0 + V3;
    V3 := (V3 shl 21) or (V3 shr 43);
    V3 := V3 xor V0;
    V2 := V2 + V1;
    V1 := (V1 shl 17) or (V1 shr 47);
    V1 := V1 xor V2;
    V2 := (V2 shl 32) or (V2 shr 32);
    V0 := V0 xor M;
  end;

  // 마지막 블록: 남은 0..7 바이트 + 맨 위 바이트에 길이(mod 256).
  FillChar(LTail, SizeOf(LTail), 0);
  Move((LP + LBlocks * 8)^, LTail[0], ALen and 7);
  LTail[7] := Byte(ALen);
  M := PUInt64(@LTail[0])^;
  V3 := V3 xor M;
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);
  V0 := V0 xor M;
  V2 := V2 xor $FF;
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);
  V0 := V0 + V1;
  V1 := (V1 shl 13) or (V1 shr 51);
  V1 := V1 xor V0;
  V0 := (V0 shl 32) or (V0 shr 32);
  V2 := V2 + V3;
  V3 := (V3 shl 16) or (V3 shr 48);
  V3 := V3 xor V2;
  V0 := V0 + V3;
  V3 := (V3 shl 21) or (V3 shr 43);
  V3 := V3 xor V0;
  V2 := V2 + V1;
  V1 := (V1 shl 17) or (V1 shr 47);
  V1 := V1 xor V2;
  V2 := (V2 shl 32) or (V2 shr 32);

  Result := V0 xor V1 xor V2 xor V3;
end;

end.
