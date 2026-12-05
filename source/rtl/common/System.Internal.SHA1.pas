{
    This file is part of the Free Pascal packages.
    Copyright (c) 2009-2014 by the Free Pascal development team

    Implements a SHA-1 digest algorithm (RFC 3174)

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}

// Normally, if an optimized version is available for OS/CPU, that will be used
// Define to use existing unoptimized implementation
{$ifdef OLD_ASSEMBLER}
  {$DEFINE SHA1PASCAL}
{$endif OLD_ASSEMBLER}

unit System.Internal.SHA1;
{$mode objfpc}{$h+}{$macro+}

interface

type
  TSHA1Digest = array[0..19] of Byte;

  TSHA1Context = record
    State: array[0..4] of Cardinal;
    Buffer: array[0..63] of Byte;
    BufCnt: PtrUInt;   { in current block, i.e. in range of 0..63 }
    Length: QWord;     { total count of bytes processed }
  end;

{ core }
procedure SHA1Init(out ctx: TSHA1Context);
procedure SHA1Update(var ctx: TSHA1Context; const Buf; BufLen: PtrUInt);
procedure SHA1Final(var ctx: TSHA1Context; out Digest: TSHA1Digest);

{ auxiliary }
function SHA1String(const S: RawByteString): TSHA1Digest;
function SHA1Buffer(const Buf; BufLen: PtrUInt): TSHA1Digest;
function SHA1File(const Filename: String; const Bufsize: PtrUInt = 1024): TSHA1Digest;

{ helpers }
function SHA1Print(const Digest: TSHA1Digest): String;
function SHA1Match(const Digest1, Digest2: TSHA1Digest): Boolean;

implementation

uses sysutils,sysconst
,System.Internal.Cpu;

procedure SHA1Init(out ctx: TSHA1Context);
begin
  FillChar(ctx, sizeof(TSHA1Context), 0);
  ctx.State[0] := $67452301;
  ctx.State[1] := $efcdab89;
  ctx.State[2] := $98badcfe;
  ctx.State[3] := $10325476;
  ctx.State[4] := $c3d2e1f0;
end;

const
  { typecast to Longint to prevent assembler errors }
  K20 = LongInt($5A827999);
  K40 = LongInt($6ED9EBA1);
  K60 = LongInt($8F1BBCDC);
  K80 = LongInt($CA62C1D6);

// Use assembler version if we have a suitable CPU as well
// Define SHA1PASCAL to force use of original reference code
{$ifndef SHA1PASCAL}
      // Microsoft Windows uses a different calling convention to the System V ABI
      procedure SHA1Transform_Plain(var ctx: TSHA1Context; const Buf: Pointer); assembler; nostackframe;
{$asmmode intel}
{
  RCX - pointer to ctx
  RDX - Buf
}
asm
  // Every unwind directive follows its instruction: the unwinder takes a push for done from
  // the address behind it (a directive in front put each one an instruction early).
  PUSH  RSI
.seh_pushreg RSI
  PUSH  RDI
.seh_pushreg RDI
  PUSH  RBX
.seh_pushreg RBX
  PUSH  RBP
.seh_pushreg RBP
  // Allocaste 128 bytes on the stack.
  LEA   RSP, [RSP-128]
.seh_stackalloc 128
.seh_endprologue

  // EAX = A, R8D = B, R9D = C, R10D = D, R11D = E.
  MOV   EAX, TSHA1Context.State[RCX] // A, B, C, D, E := *ctx.State[0 .. 4].
  MOV   R8D, TSHA1Context.State[RCX + 4 * 1]
  MOV   R9D, TSHA1Context.State[RCX + 4 * 2]
  MOV   R10D,TSHA1Context.State[RCX + 4 * 3]
  MOV   R11D,TSHA1Context.State[RCX + 4 * 4] // RDX is still required for rounds 0..15 to read buf parts.

  // Round 0. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 0]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 0]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R11D,ESI // Z := Z + Blkv;
  MOV   [RSP],ESI // Data[I and 15 = 0] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R9D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R10D
  AND   ESI, R8D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K20]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 1. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 1] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 1]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 1] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 1]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R10D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4], ESI // Data[I and 15 = 1] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, R8D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R9D
  AND   ESI, EAX
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K20]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 2. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 2] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 2]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 2] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 2]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R9D, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 2], ESI // Data[I and 15 = 2] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, EAX // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R8D
  AND   ESI, R11D
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K20]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 3. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 3] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 3]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 3] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 3]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R8D, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 3], ESI // Data[I and 15 = 3] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R11D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, EAX
  AND   ESI, R10D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K20]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 4. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 4] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 4]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 4] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 4]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   EAX, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 4], ESI // Data[I and 15 = 4] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R10D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R11D
  AND   ESI, R9D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K20]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 5. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 5] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 5]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 5] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 5]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R11D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 5], ESI // Data[I and 15 = 5] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R9D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R10D
  AND   ESI, R8D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K20]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 6. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 6] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 6]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 6] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 6]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R10D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 6], ESI // Data[I and 15 = 6] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, R8D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R9D
  AND   ESI, EAX
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K20]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 7. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 7] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 7]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 7] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 7]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R9D, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 7], ESI // Data[I and 15 = 7] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, EAX // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R8D
  AND   ESI, R11D
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K20]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 8. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 8] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 8]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 8] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 8]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R8D, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 8], ESI // Data[I and 15 = 8] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R11D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, EAX
  AND   ESI, R10D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K20]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 9. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 9] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 9]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 9] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 9]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   EAX, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 9], ESI // Data[I and 15 = 9] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R10D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R11D
  AND   ESI, R9D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K20]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 10. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 10] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 10]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 10] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 10]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R11D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 10], ESI // Data[I and 15 = 10] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R9D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R10D
  AND   ESI, R8D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K20]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 11. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 11] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 11]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 11] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 11]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R10D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 11], ESI // Data[I and 15 = 11] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, R8D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R9D
  AND   ESI, EAX
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K20]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 12. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE ESI, [RDX + 4 * 12] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 12]));
{$else CPUX86_HAS_MOVBE}
  MOV   ESI, [RDX + 4 * 12] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 12]));
  BSWAP ESI
{$endif CPUX86_HAS_MOVBE}
  ADD   R9D, ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 12], ESI // Data[I and 15 = 12] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, EAX // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R8D
  AND   ESI, R11D
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K20]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 13. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE EBP, [RDX + 4 * 13] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 13]));
{$else CPUX86_HAS_MOVBE}
  MOV   EBP, [RDX + 4 * 13] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 13]));
  BSWAP EBP
{$endif CPUX86_HAS_MOVBE}
  ADD   R8D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 13], EBP // Data[I and 15 = 13] := Blkv; Keep in EBX for Round 16.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R11D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, EAX
  AND   ESI, R10D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K20]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 14. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE EBX, [RDX + 4 * 14] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 14]));
{$else CPUX86_HAS_MOVBE}
  MOV   EBX, [RDX + 4 * 14] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 14]));
  BSWAP EBX
{$endif CPUX86_HAS_MOVBE}
  ADD   EAX, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 14], EBX // Data[I and 15 = 14] := Blkv; Keep in EBX for Round 17.
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R10D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R11D
  AND   ESI, R9D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K20]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 15. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
{$ifdef CPUX86_HAS_MOVBE}
  MOVBE EDX, [RDX + 4 * 15] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 15]));
{$else CPUX86_HAS_MOVBE}
  MOV   EDX, [RDX + 4 * 15] // Blkv := BEtoN(Unaligned(PCardinal(Buf)[I = 15]));
  BSWAP EDX
{$endif CPUX86_HAS_MOVBE}
  ADD   R11D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 15], EDX // Data[I and 15 = 15] := Blkv; Keep in EDX for Round 18.
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R9D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R10D
  AND   ESI, R8D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K20]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 16. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBP already contains [RSP + 4 * 13]
  XOR   EBP, [RSP + 4 * 8]
  XOR   EBP, [RSP + 4 * 2]
  XOR   EBP, [RSP]
  ROL   EBP, 1
  ADD   R10D,EBP // Z := Z + Blkv;
  MOV   [RSP], EBP // Data[I and 15 = 0] := Blkv; Keep in EBP for Round 19.
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, R8D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R9D
  AND   ESI, EAX
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K20]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 17. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBX already contains [RSP + 4 * 14]
  XOR   EBX, [RSP + 4 * 9]
  XOR   EBX, [RSP + 4 * 3]
  XOR   EBX, [RSP + 4 * 1]
  ROL   EBX, 1
  ADD   R9D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 1], EBX // Data[I and 15 = 1] := Blkv; Keep in EBX for Round 20.
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, EAX // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R8D
  AND   ESI, R11D
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K20]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 18. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EDX already contains [RSP + 4 * 15]
  XOR   EDX, [RSP + 4 * 10]
  XOR   EDX, [RSP + 4 * 4]
  XOR   EDX, [RSP + 4 * 2]
  ROL   EDX, 1
  ADD   R8D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 2], EDX // Data[I and 15 = 2] := Blkv; Keep in EDX for Round 21.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R11D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, EAX
  AND   ESI, R10D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K20]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 19. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBP already contains [RSP]
  XOR   EBP, [RSP + 4 * 11]
  XOR   EBP, [RSP + 4 * 5]
  XOR   EBP, [RSP + 4 * 3]
  ROL   EBP, 1
  ADD   EAX, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 3], EBP // Data[I and 15 = 3] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5)
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R10D // ... + ((W and (X xor Y)) xor Y);
  XOR   ESI, R11D
  AND   ESI, R9D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K20]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 20. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBX already contains [RSP + 4 * 1]
  XOR   EBX, [RSP + 4 * 12]
  XOR   EBX, [RSP + 4 * 6]
  XOR   EBX, [RSP + 4 * 4]
  ROL   EBX, 1
  ADD   R11D,EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 4], EBX // Data[I and 15 = 4] := Blkv; Keep in EBX for Round 23.
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K40]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 21. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EDX already contains [RSP + 4 * 2]
  XOR   EDX, [RSP + 4 * 13]
  XOR   EDX, [RSP + 4 * 7]
  XOR   EDX, [RSP + 4 * 5]
  ROL   EDX, 1
  ADD   R10D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 5], EDX // Data[I and 15 = 5] := Blkv; Keep in EDX for Round 24.
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K40;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K40]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 22. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBP already contains [RSP + 4 * 3]
  XOR   EBP, [RSP + 4 * 14]
  XOR   EBP, [RSP + 4 * 8]
  XOR   EBP, [RSP + 4 * 6]
  ROL   EBP, 1
  ADD   R9D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 6], EBP // Data[I and 15 = 6] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K40;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K40]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 23. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBX already contains [RSP + 4 * 4]
  XOR   EBX, [RSP + 4 * 15]
  XOR   EBX, [RSP + 4 * 9]
  XOR   EBX, [RSP + 4 * 7]
  ROL   EBX, 1
  ADD   R8D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 7], EBX // Data[I and 15 = 7] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K40]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 24. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EDX already contains [RSP + 4 * 5]
  XOR   EDX, [RSP]
  XOR   EDX, [RSP + 4 * 10]
  XOR   EDX, [RSP + 4 * 8]
  ROL   EDX, 1
  ADD   EAX, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 8], EDX // Data[I and 15 = 8] := Blkv; Keep in EDX for Round 27.
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K40]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 25. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBP already contains [RSP + 4 * 6]
  XOR   EBP, [RSP + 4 * 1]
  XOR   EBP, [RSP + 4 * 11]
  XOR   EBP, [RSP + 4 * 9]
  ROL   EBP, 1
  ADD   R11D,EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 9], EBP // Data[I and 15 = 9] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K40]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 26. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBX already contains [RSP + 4 * 7]
  XOR   EBX, [RSP + 4 * 2]
  XOR   EBX, [RSP + 4 * 12]
  XOR   EBX, [RSP + 4 * 10]
  ROL   EBX, 1
  ADD   R10D,EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 10], EBX // Data[I and 15 = 10] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K40;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K40]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 27. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EDX already contains [RSP + 4 * 8]
  XOR   EDX, [RSP + 4 * 3]
  XOR   EDX, [RSP + 4 * 13]
  XOR   EDX, [RSP + 4 * 11]
  ROL   EDX, 1
  ADD   R9D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 11], EDX // Data[I and 15 = 11] := Blkv; Keep in EDX for Round 30.
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K40;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K40]
  ROR   R11D, 2 // W := RorDWord(W, 2);

  // Round 28. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBP already contains [RSP + 4 * 9]
  XOR   EBP, [RSP + 4 * 4]
  XOR   EBP, [RSP + 4 * 14]
  XOR   EBP, [RSP + 4 * 12]
  ROL   EBP, 1
  ADD   R8D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 12], EBP // Data[I and 15 = 12] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K40]
  ROR   R10D, 2 // W := RorDWord(W, 2);

  // Round 29. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBX already contains [RSP + 4 * 10]
  XOR   EBX, [RSP + 4 * 5]
  XOR   EBX, [RSP + 4 * 15]
  XOR   EBX, [RSP + 4 * 13]
  ROL   EBX, 1
  ADD   EAX, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 13], EBX // Data[I and 15 = 13] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K40]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 30. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EDX already contains [RSP + 4 * 11]
  XOR   EDX, [RSP + 4 * 6]
  XOR   EDX, [RSP]
  XOR   EDX, [RSP + 4 * 14]
  ROL   EDX, 1
  ADD   R11D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 14], EDX // Data[I and 15 = 14] := Blkv; Keep in EDX for Round 33.
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K40]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 31. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBP already contains [RSP + 4 * 12]
  XOR   EBP, [RSP + 4 * 7]
  XOR   EBP, [RSP + 4 * 1]
  XOR   EBP, [RSP + 4 * 15]
  ROL   EBP, 1
  ADD   R10D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 15], EBP // Data[I and 15 = 15] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K40;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K40]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 32. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBX already contains [RSP + 4 * 13]
  XOR   EBX, [RSP + 4 * 8]
  XOR   EBX, [RSP + 4 * 2]
  XOR   EBX, [RSP]
  ROL   EBX, 1
  ADD   R9D, EBX // Z := Z + Blkv;
  MOV   [RSP], EBX // Data[I and 15 = 0] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K40;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K40]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 33. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EDX already contains [RSP + 4 * 14]
  XOR   EDX, [RSP + 4 * 9]
  XOR   EDX, [RSP + 4 * 3]
  XOR   EDX, [RSP + 4 * 1]
  ROL   EDX, 1
  ADD   R8D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 1], EDX // Data[I and 15 = 1] := Blkv; Keep in EDX for Round 36.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K40]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 34. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBP already contains [RSP + 4 * 15]
  XOR   EBP, [RSP + 4 * 10]
  XOR   EBP, [RSP + 4 * 4]
  XOR   EBP, [RSP + 4 * 2]
  ROL   EBP, 1
  ADD   EAX, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 2], EBP // Data[I and 15 = 2] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K40]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 35. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBX already contains [RSP]
  XOR   EBX, [RSP + 4 * 11]
  XOR   EBX, [RSP + 4 * 5]
  XOR   EBX, [RSP + 4 * 3]
  ROL   EBX, 1
  ADD   R11D,EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 3], EBX // Data[I and 15 = 3] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K40]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 36. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EDX already contains [RSP + 4 * 1]
  XOR   EDX, [RSP + 4 * 12]
  XOR   EDX, [RSP + 4 * 6]
  XOR   EDX, [RSP + 4 * 4]
  ROL   EDX, 1
  ADD   R10D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 4], EDX // Data[I and 15 = 4] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K40;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K40]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 37. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBP already contains [RSP + 4 * 2]
  XOR   EBP, [RSP + 4 * 13]
  XOR   EBP, [RSP + 4 * 7]
  XOR   EBP, [RSP + 4 * 5]
  ROL   EBP, 1
  ADD   R9D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 5], EBP // Data[I and 15 = 5] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K40;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K40]
  ROR   R11D, 2 // W := RorDWord(W, 2);

  // Round 38. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBX already contains [RSP + 4 * 3]
  XOR   EBX, [RSP + 4 * 14]
  XOR   EBX, [RSP + 4 * 8]
  XOR   EBX, [RSP + 4 * 6]
  ROL   EBX, 1
  ADD   R8D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 6], EBX // Data[I and 15 = 6] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K40]
  ROR   R10D, 2 // W := RorDWord(W, 2);

  // Round 39. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EDX already contains [RSP + 4 * 4]
  XOR   EDX, [RSP + 4 * 15]
  XOR   EDX, [RSP + 4 * 9]
  XOR   EDX, [RSP + 4 * 7]
  ROL   EDX, 1
  ADD   EAX, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 7], EDX // Data[I and 15 = 7] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K40;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K40]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 40. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBP already contains [RSP + 4 * 5]
  XOR   EBP, [RSP]
  XOR   EBP, [RSP + 4 * 10]
  XOR   EBP, [RSP + 4 * 8]
  ROL   EBP, 1
  ADD   R11D,EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 8], EBP // Data[I and 15 = 8] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R9D
  AND   ESI, R10D
  MOV   EDI, R8D
  AND   EDI, R9D
  OR    ESI, EDI
  LEA   R11D,[R11D + ESI + K60]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 41. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBX already contains [RSP + 4 * 6]
  XOR   EBX, [RSP + 4 * 1]
  XOR   EBX, [RSP + 4 * 11]
  XOR   EBX, [RSP + 4 * 9]
  ROL   EBX, 1
  ADD   R10D,EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 9], EBX // Data[I and 15 = 9] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R8D
  AND   ESI, R9D
  MOV   EDI, EAX
  AND   EDI, R8D
  OR    ESI, EDI
  LEA   R10D,[R10D + ESI + K60]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 42. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EDX already contains [RSP + 4 * 7]
  XOR   EDX, [RSP + 4 * 2]
  XOR   EDX, [RSP + 4 * 12]
  XOR   EDX, [RSP + 4 * 10]
  ROL   EDX, 1
  ADD   R9D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 10], EDX // Data[I and 15 = 10] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, EAX
  AND   ESI, R8D
  MOV   EDI, R11D
  AND   EDI, EAX
  OR    ESI, EDI
  LEA   R9D, [R9D + ESI + K60]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 43. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBP already contains [RSP + 4 * 8]
  XOR   EBP, [RSP + 4 * 3]
  XOR   EBP, [RSP + 4 * 13]
  XOR   EBP, [RSP + 4 * 11]
  ROL   EBP, 1
  ADD   R8D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 11], EBP // Data[I and 15 = 11] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R11D
  AND   ESI, EAX
  MOV   EDI, R10D
  AND   EDI, R11D
  OR    ESI, EDI
  LEA   R8D, [R8D + ESI + K60]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 44. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBX already contains [RSP + 4 * 9]
  XOR   EBX, [RSP + 4 * 4]
  XOR   EBX, [RSP + 4 * 14]
  XOR   EBX, [RSP + 4 * 12]
  ROL   EBX, 1
  ADD   EAX, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 12], EBX // Data[I and 15 = 12] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R10D
  AND   ESI, R11D
  MOV   EDI, R9D
  AND   EDI, R10D
  OR    ESI, EDI
  LEA   EAX, [EAX + ESI + K60]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 45. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EDX already contains [RSP + 4 * 10]
  XOR   EDX, [RSP + 4 * 5]
  XOR   EDX, [RSP + 4 * 15]
  XOR   EDX, [RSP + 4 * 13]
  ROL   EDX, 1
  ADD   R11D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 13], EDX // Data[I and 15 = 13] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R9D
  AND   ESI, R10D
  MOV   EDI, R8D
  AND   EDI, R9D
  OR    ESI, EDI
  LEA   R11D,[R11D + ESI + K60]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 46. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBP already contains [RSP + 4 * 11]
  XOR   EBP, [RSP + 4 * 6]
  XOR   EBP, [RSP]
  XOR   EBP, [RSP + 4 * 14]
  ROL   EBP, 1
  ADD   R10D,EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 14], EBP // Data[I and 15 = 14] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R8D
  AND   ESI, R9D
  MOV   EDI, EAX
  AND   EDI, R8D
  OR    ESI, EDI
  LEA   R10D,[R10D + ESI + K60]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 47. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBX already contains [RSP + 4 * 12]
  XOR   EBX, [RSP + 4 * 7]
  XOR   EBX, [RSP + 4 * 1]
  XOR   EBX, [RSP + 4 * 15]
  ROL   EBX, 1
  ADD   R9D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 15], EBX // Data[I and 15 = 15] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, EAX
  AND   ESI, R8D
  MOV   EDI, R11D
  AND   EDI, EAX
  OR    ESI, EDI
  LEA   R9D, [R9D + ESI + K60]
  ROR   R11D, 2 // W := RorDWord(W, 2);

  // Round 48. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EDX already contains [RSP + 4 * 13]
  XOR   EDX, [RSP + 4 * 8]
  XOR   EDX, [RSP + 4 * 2]
  XOR   EDX, [RSP]
  ROL   EDX, 1
  ADD   R8D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 16], EDX // Data[I and 31 = 16] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R11D
  AND   ESI, EAX
  MOV   EDI, R10D
  AND   EDI, R11D
  OR    ESI, EDI
  LEA   R8D, [R8D + ESI + K60]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 49. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBP already contains [RSP + 4 * 14]
  XOR   EBP, [RSP + 4 * 9]
  XOR   EBP, [RSP + 4 * 3]
  XOR   EBP, [RSP + 4 * 1]
  ROL   EBP, 1
  ADD   EAX, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 17], EBP // Data[I and 31 = 17] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R10D
  AND   ESI, R11D
  MOV   EDI, R9D
  AND   EDI, R10D
  OR    ESI, EDI
  LEA   EAX, [EAX + ESI + K60]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 50. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBX already contains [RSP + 4 * 15]
  XOR   EBX, [RSP + 4 * 10]
  XOR   EBX, [RSP + 4 * 4]
  XOR   EBX, [RSP + 4 * 2]
  ROL   EBX, 1
  ADD   R11D,EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 18], EBX // Data[I and 31 = 18] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R9D
  AND   ESI, R10D
  MOV   EDI, R8D
  AND   EDI, R9D
  OR    ESI, EDI
  LEA   R11D,[R11D + ESI + K60]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 51. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EDX already contains [RSP + 4 * 16]
  XOR   EDX, [RSP + 4 * 11]
  XOR   EDX, [RSP + 4 * 5]
  XOR   EDX, [RSP + 4 * 3]
  ROL   EDX, 1
  ADD   R10D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 19], EDX // Data[I and 31 = 19] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R8D
  AND   ESI, R9D
  MOV   EDI, EAX
  AND   EDI, R8D
  OR    ESI, EDI
  LEA   R10D,[R10D + ESI + K60]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 52. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBP already contains [RSP + 4 * 17]
  XOR   EBP, [RSP + 4 * 12]
  XOR   EBP, [RSP + 4 * 6]
  XOR   EBP, [RSP + 4 * 4]
  ROL   EBP, 1
  ADD   R9D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 20], EBP // Data[I and 31 = 20] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, EAX
  AND   ESI, R8D
  MOV   EDI, R11D
  AND   EDI, EAX
  OR    ESI, EDI
  LEA   R9D, [R9D + ESI + K60]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 53. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBX already contains [RSP + 4 * 18]
  XOR   EBX, [RSP + 4 * 13]
  XOR   EBX, [RSP + 4 * 7]
  XOR   EBX, [RSP + 4 * 5]
  ROL   EBX, 1
  ADD   R8D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 21], EBX // Data[I and 31 = 21] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R11D
  AND   ESI, EAX
  MOV   EDI, R10D
  AND   EDI, R11D
  OR    ESI, EDI
  LEA   R8D, [R8D + ESI + K60]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 54. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EDX already contains [RSP + 4 * 19]
  XOR   EDX, [RSP + 4 * 14]
  XOR   EDX, [RSP + 4 * 8]
  XOR   EDX, [RSP + 4 * 6]
  ROL   EDX, 1
  ADD   EAX, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 22], EDX // Data[I and 31 = 22] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R10D
  AND   ESI, R11D
  MOV   EDI, R9D
  AND   EDI, R10D
  OR    ESI, EDI
  LEA   EAX, [EAX + ESI + K60]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 55. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EBP already contains [RSP + 4 * 20]
  XOR   EBP, [RSP + 4 * 15]
  XOR   EBP, [RSP + 4 * 9]
  XOR   EBP, [RSP + 4 * 7]
  ROL   EBP, 1
  ADD   R11D,EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 23], EBP // Data[I and 31 = 23] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R9D
  AND   ESI, R10D
  MOV   EDI, R8D
  AND   EDI, R9D
  OR    ESI, EDI
  LEA   R11D,[R11D + ESI + K60]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 56. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBX already contains [RSP + 4 * 21]
  XOR   EBX, [RSP + 4 * 16]
  XOR   EBX, [RSP + 4 * 10]
  XOR   EBX, [RSP + 4 * 8]
  ROL   EBX, 1
  ADD   R10D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 24], EBX // Data[I and 31 = 24] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R8D
  AND   ESI, R9D
  MOV   EDI, EAX
  AND   EDI, R8D
  OR    ESI, EDI
  LEA   R10D,[R10D + ESI + K60]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 57. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EDX already contains [RSP + 4 * 22]
  XOR   EDX, [RSP + 4 * 17]
  XOR   EDX, [RSP + 4 * 11]
  XOR   EDX, [RSP + 4 * 9]
  ROL   EDX, 1
  ADD   R9D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 25], EDX // Data[I and 31 = 25] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, EAX
  AND   ESI, R8D
  MOV   EDI, R11D
  AND   EDI, EAX
  OR    ESI, EDI
  LEA   R9D, [R9D + ESI + K60]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 58. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBP already contains [RSP + 4 * 23]
  XOR   EBP, [RSP + 4 * 18]
  XOR   EBP, [RSP + 4 * 12]
  XOR   EBP, [RSP + 4 * 10]
  ROL   EBP, 1
  ADD   R8D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 26], EBP // Data[I and 31 = 26] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R11D
  AND   ESI, EAX
  MOV   EDI, R10D
  AND   EDI, R11D
  OR    ESI, EDI
  LEA   R8D, [R8D + ESI + K60]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 59. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EBX already contains [RSP + 4 * 24]
  XOR   EBX, [RSP + 4 * 19]
  XOR   EBX, [RSP + 4 * 13]
  XOR   EBX, [RSP + 4 * 11]
  ROL   EBX, 1
  ADD   EAX, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 27], EBX // Data[I and 31 = 27] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (((W or X) and Y) or (W and X)) + K60;
  OR    ESI, R10D
  AND   ESI, R11D
  MOV   EDI, R9D
  AND   EDI, R10D
  OR    ESI, EDI
  LEA   EAX, [EAX + ESI + K60]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 60. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  // EDX already contains [RSP + 4 * 25]
  XOR   EDX, [RSP + 4 * 20]
  XOR   EDX, [RSP + 4 * 14]
  XOR   EDX, [RSP + 4 * 12]
  ROL   EDX, 1
  ADD   R11D,EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 28], EDX // Data[I and 31 = 28] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K80]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 61. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // EBP already contains [RSP + 4 * 26]
  XOR   EBP, [RSP + 4 * 21]
  XOR   EBP, [RSP + 4 * 15]
  XOR   EBP, [RSP + 4 * 13]
  ROL   EBP, 1
  ADD   R10D,EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 29], EBP // Data[I and 31 = 29] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K80;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K80]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 62. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBX already contains [RSP + 4 * 27]
  XOR   EBX, [RSP + 4 * 22]
  XOR   EBX, [RSP + 4 * 16]
  XOR   EBX, [RSP + 4 * 14]
  ROL   EBX, 1
  ADD   R9D, EBX // Z := Z + Blkv;
  MOV   [RSP + 4 * 30], EBX // Data[I and 31 = 30] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K80;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K80]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 63. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EDX already contains [RSP + 4 * 28]
  XOR   EDX, [RSP + 4 * 23]
  XOR   EDX, [RSP + 4 * 17]
  XOR   EDX, [RSP + 4 * 15]
  ROL   EDX, 1
  ADD   R8D, EDX // Z := Z + Blkv;
  MOV   [RSP + 4 * 31], EDX // Data[I and 31 = 31] := Blkv;
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K80]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 64. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  MOV   ESI, [RSP + 4 * 26]
  XOR   ESI, [RSP + 4 * 16]
  XOR   ESI, [RSP + 4 * 4]
  XOR   ESI, [RSP]
  ROL   ESI, 2
  ADD   EAX, ESI // Z := Z + Blkv;
  MOV   [RSP], ESI // Data[I and 31 = 0] := Blkv;
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K80]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 65. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  MOV   ESI, [RSP + 4 * 27]
  XOR   ESI, [RSP + 4 * 17]
  XOR   ESI, [RSP + 4 * 5]
  XOR   ESI, [RSP + 4 * 1]
  ROL   ESI, 2
  ADD   R11D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 1], ESI // Data[I and 31 = 1] := Blkv;
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K80]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 66. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  MOV   ESI, [RSP + 4 * 28]
  XOR   ESI, [RSP + 4 * 18]
  XOR   ESI, [RSP + 4 * 6]
  XOR   ESI, [RSP + 4 * 2]
  ROL   ESI, 2
  ADD   R10D,ESI // Z := Z + Blkv;
  MOV   [RSP + 4 * 2], ESI // Data[I and 31 = 2] := Blkv;
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K80;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K80]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 67. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  // EBP already contains [RSP + 4 * 29]
  XOR   EBP, [RSP + 4 * 19]
  XOR   EBP, [RSP + 4 * 7]
  XOR   EBP, [RSP + 4 * 3]
  ROL   EBP, 2
  ADD   R9D, EBP // Z := Z + Blkv;
  MOV   [RSP + 4 * 3], EBP // Data[I and 31 = 3] := Blkv;
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K80;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K80]
  ROR   R11D, 2 // W := RorDWord(W, 2);

  // Round 68. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBX already contains [RSP + 4 * 30]
  XOR   EBX, [RSP + 4 * 20]
  XOR   EBX, [RSP + 4 * 8]
  XOR   EBX, [RSP + 4 * 4]
  ROL   EBX, 2
  ADD   R8D, EBX // Z := Z + Blkv;
  // Data[I and 31 = 4] := Blkv; Don't actually write it to the stack, but preserve it in EBX to merge with RDX below.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K80]
  ROR   R10D, 2 // W := RorDWord(W, 2);

  // Round 69. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // EDX already contains [RSP + 4 * 31]
  XOR   EDX, [RSP + 4 * 21]
  XOR   EDX, [RSP + 4 * 9]
  XOR   EDX, [RSP + 4 * 5]
  ROL   EDX, 2
  ADD   EAX, EDX // Z := Z + Blkv;
  SHL   RDX, 32 // Data[I and 31 = 5] := Blkv; - merge with Data[I and 31 = 4] above.
  OR    RDX, RBX
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K80]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 70. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  MOV   EDI, [RSP]
  XOR   EDI, [RSP + 4 * 22]
  XOR   EDI, [RSP + 4 * 10]
  XOR   EDI, [RSP + 4 * 6]
  ROL   EDI, 2
  ADD   R11D,EDI // Z := Z + Blkv;
  // Data[I and 31 = 6] := Blkv; Don't actually write it to the stack, but preserve it in EDI to merge with RSI below.
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D,ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D,[R11D + ESI + K80]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 71. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  MOV   ESI, [RSP + 4 * 1]
  XOR   ESI, [RSP + 4 * 23]
  XOR   ESI, [RSP + 4 * 11]
  XOR   ESI, [RSP + 4 * 7]
  ROL   ESI, 2
  ADD   R10D,ESI // Z := Z + Blkv;
  SHL   RSI, 32
  OR    RDI, RSI // Data[I and 31 = 7] := Blkv; - merge with Data[I and 31 = 6] above.
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K80;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K80]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 72. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  MOV   EBX, [RSP + 4 * 2]
  XOR   EBX, [RSP + 4 * 24]
  XOR   EBX, [RSP + 4 * 12]
  XOR   EBX, [RSP + 4 * 8]
  ROL   EBX, 2
  ADD   R9D, EBX // Z := Z + Blkv;
  // Data[I and 31 = 8] := Blkv; Don't actually write it to the stack, but preserve it in EBX to merge with RBP below.
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K80;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K80]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 73. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // EBP already contains [RSP + 4 * 3]
  XOR   EBP, [RSP + 4 * 25]
  XOR   EBP, [RSP + 4 * 13]
  XOR   EBP, [RSP + 4 * 9]
  ROL   EBP, 2
  ADD   R8D, EBP // Z := Z + Blkv;
  SHL   RBP, 32
  OR    RBX, RBP // Data[I and 31 = 9] := Blkv; - merge with Data[I and 31 = 8] above.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K80]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 74. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  // RDX already contains [RSP + 4 * 4] and [RSP + 4 * 5]
  XOR   RDX, [RSP + 4 * 26]
  XOR   RDX, [RSP + 4 * 14]
  XOR   RDX, [RSP + 4 * 10]
  MOV   ESI, EDX
  ROL   ESI, 2
  ADD   EAX, ESI // Z := Z + Blkv;
  // Data[I and 31 = 10] := Blkv; - not required.
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K80]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  // Round 75. V = EAX, W = R8D, X = R9D, Y = R10D, Z = R11D
  SHR   RDX, 32
  ROL   EDX, 2
  ADD   R11D, EDX // Z := Z + Blkv;
  // Data[I and 31 = 11] := Blkv; - not required.
  MOV   ESI, EAX // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R11D, ESI
  MOV   ESI, R8D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R9D
  XOR   ESI, R10D
  LEA   R11D, [R11D + ESI + K80]
  ROR   R8D, 2 // W := RorDWord(W, 2);

  // Round 76. V = R11D, W = EAX, X = R8D, Y = R9D, Z = R10D
  // RDI already contains [RSP + 4 * 6] and [RSP + 4 * 7]
  XOR   RDI, [RSP + 4 * 28]
  XOR   RDI, [RSP + 4 * 16]
  XOR   RDI, [RSP + 4 * 12]
  MOV   ESI, EDI
  ROL   ESI, 2
  ADD   R10D,ESI // Z := Z + Blkv;
  // Data[I and 31 = 12] := Blkv; - not required.
  MOV   ESI, R11D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R10D,ESI
  MOV   ESI, EAX // ... + (W xor X xor Y) + K80;
  XOR   ESI, R8D
  XOR   ESI, R9D
  LEA   R10D,[R10D + ESI + K80]
  ROR   EAX, 2 // W := RorDWord(W, 2);

  // Round 77. V = R10D, W = R11D, X = EAX, Y = R8D, Z = R9D
  SHR   RDI, 32
  ROL   EDI, 2
  ADD   R9D, EDI // Z := Z + Blkv;
  // Data[I and 31 = 13] := Blkv; - not required.
  MOV   ESI, R10D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R9D, ESI
  MOV   ESI, R11D // ... + (W xor X xor Y) + K80;
  XOR   ESI, EAX
  XOR   ESI, R8D
  LEA   R9D, [R9D + ESI + K80]
  ROR   R11D,2 // W := RorDWord(W, 2);

  // Round 78. V = R9D, W = R10D, X = R11D, Y = EAX, Z = R8D
  // RBX already contains [RSP + 4 * 8] and [RSP + 4 * 9]
  XOR   RBX, [RSP + 4 * 30]
  XOR   RBX, [RSP + 4 * 18]
  XOR   RBX, [RSP + 4 * 14]
  MOV   ESI, EBX
  ROL   ESI, 2
  ADD   R8D, ESI // Z := Z + Blkv;
  // Data[I and 31 = 14] := Blkv; - not required.
  MOV   ESI, R9D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   R8D, ESI
  MOV   ESI, R10D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R11D
  XOR   ESI, EAX
  LEA   R8D, [R8D + ESI + K80]
  ROR   R10D,2 // W := RorDWord(W, 2);

  // Round 79. V = R8D, W = R9D, X = R10D, Y = R11D, Z = EAX
  SHR   RBX, 32
  ROL   EBX, 2
  ADD   EAX, EBX // Z := Z + Blkv;
  // Data[I and 31 = 15] := Blkv; - not required.
  MOV   ESI, R8D // Z := Z + RolDWord(V, 5);
  ROL   ESI, 5
  ADD   EAX, ESI
  MOV   ESI, R9D // ... + (W xor X xor Y) + K80;
  XOR   ESI, R10D
  XOR   ESI, R11D
  LEA   EAX, [EAX + ESI + K80]
  ROR   R9D, 2 // W := RorDWord(W, 2);

  ADD   TSHA1Context.State[RCX], EAX // ctx.State[0 .. 4] += A, B, C, D, E
  ADD   TSHA1Context.State[RCX + 4 * 1], R8D
  ADD   TSHA1Context.State[RCX + 4 * 2], R9D
  ADD   TSHA1Context.State[RCX + 4 * 3], R10D
  ADD   TSHA1Context.State[RCX + 4 * 4], R11D
  ADD	QWORD PTR TSHA1Context.Length[RCX], 64 // ctx.Length += 64

  // Restore stack
  LEA   RSP, [RSP+128]
  POP   RBP
  POP   RBX
  POP   RDI
  POP   RSI
end;

{$push}
{$asmmode intel}

{$define DO_DISPATCH}

{$if defined( CPUX86_HAS_SSE4_2)}
{ $if defined}
{$endif}

procedure {$ifdef DO_DISPATCH}SHA1Transform_Sha1Asm{$else}SHA1Transform{$endif}
      (var Ctx: TSHA1Context; const Data: Pointer); assembler;
{$if defined(x86_64) and defined(windows)}
var sav6,sav7,sav8,sav9 : record a,b:qword end; {abi for win64 requires to save and restore xmm6-xmm15}
{$endif}
{   Registers used  }
{  E0        = xmm0 }
{  E1        = xmm1 }
{  ABCD      = xmm2 }
{  SHUF_MASK = xmm3 }
{  MSG0      = xmm4 }
{  MSG1      = xmm5 }
{  MSG2      = xmm6 }
{  MSG3      = xmm7 }
{  ABCD_SAVE = xmm8  (only on x86_64) }
{  E0_SAVE   = xmm9  (only on x86_64) }
asm
{$if defined(x86_64) and defined(windows)}
   movdqu sav6,xmm6
   movdqu sav7,xmm7
   movdqu sav8,xmm8
   movdqu sav9,xmm9
{$endif}

    //* Load initial values */
    pxor   xmm0,xmm0   {important, we later write register bits[127..96]  }
    movdqu xmm2,[Ctx]
    pshufd xmm2,xmm2,$1b
    pinsrd xmm0,dword ptr [Ctx+16],$03      { instruction set SSE4.2 }
    mov rax,$0001020304050607;
    pinsrq xmm3,rax,$01
    mov rax,$08090a0b0c0d0e0f;
    pinsrq xmm3,rax,$00

    //while (length >= 64) do
    //begin

        //* Save current state  */
        movdqu xmm8,xmm2         {ABCD_SAVE = ABCD;}
        movdqu xmm9,xmm0         {E0_SAVE = E0;}

        //* Rounds 0-3 */
        movdqu xmm4,oword ptr[Data] {MSG0 = [Data+00]}
        pshufb xmm4,xmm3      {MSG0 = shuffle(MSG0, MASK);}
        paddd  xmm0,xmm4      {E0 = add (E0, MSG0);}
        movdqa xmm1,xmm2      {E1 = ABCD;}
        sha1rnds4 xmm2,xmm0,0 {ABCD = sha1rnds4(ABCD, E0, 0);}

        //* Rounds 4-7 */
        movdqu xmm5,oword ptr[Data+16] {MSG1 = [Data+16]}
        pshufb xmm5,xmm3      {MSG1 = shuffle(MSG1, MASK);}
        sha1nexte xmm1,xmm5   {E1 = sha1nexte(E1, MSG1);}
        movdqa xmm0,xmm2      {E0 = ABCD;}
        sha1rnds4 xmm2,xmm1,0 {ABCD = sha1rnds4(ABCD, E1, 0);}
        sha1msg1 xmm4,xmm5    {MSG0 = sha1msg1(MSG0, MSG1);}

        //* Rounds 8-11 */
        movdqu xmm6,oword ptr[Data+32] {MSG2 = [Data+32]}
        pshufb xmm6,xmm3      {MSG2 = shuffle(MSG2, MASK);}
        sha1nexte xmm0,xmm6   {E0 = sha1nexte(E0, MSG2);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1rnds4 xmm2,xmm0,0 {ABCD = sha1rnds4(ABCD, E0, 0);}
        sha1msg1 xmm5,xmm6    {MSG1 = sha1msg1(MSG1, MSG2);}
        pxor xmm4,xmm6        {MSG0 = xor(MSG0, MSG2);}

        //* Rounds 12-15 */
        movdqu xmm7,oword ptr[Data+48] {MSG3 = [Data+48]}
        pshufb xmm7,xmm3      {MSG3 = shuffle(MSG3, MASK);}
        sha1nexte xmm1,xmm7   {E1 = sha1nexte(E1, MSG3);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm4,xmm7    {MSG0 = sha1msg2(MSG0, MSG3);}
        sha1rnds4 xmm2,xmm1,0 {ABCD = sha1rnds4(ABCD, E1, 0);}
        sha1msg1 xmm6,xmm7    {MSG2 = sha1msg1(MSG2, MSG3);}
        pxor xmm5,xmm7        {MSG1 = xor(MSG1, MSG3);}

        //* Rounds 16-19 */
        sha1nexte xmm0,xmm4   {E0 = sha1nexte(E0, MSG0);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm5,xmm4    {MSG1 = sha1msg2(MSG1, MSG0);}
        sha1rnds4 xmm2,xmm0,0 {ABCD = sha1rnds4(ABCD, E0, 0);}
        sha1msg1 xmm7,xmm4    {MSG3 = sha1msg1(MSG3, MSG0);}
        pxor xmm6,xmm4        {MSG2 = xor(MSG2, MSG0);}

        //* Rounds 20-23 */
        sha1nexte xmm1,xmm5   {E1 = sha1nexte(E1, MSG1);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm6,xmm5    {MSG2 = sha1msg2(MSG2, MSG1);}
        sha1rnds4 xmm2,xmm1,1 {ABCD = sha1rnds4(ABCD, E1, 1);}
        sha1msg1 xmm4,xmm5    {MSG0 = sha1msg1(MSG0, MSG1);}
        pxor xmm7,xmm5        {MSG3 = xor(MSG3, MSG1);}

        //* Rounds 24-27 */
        sha1nexte xmm0,xmm6   {E0 = sha1nexte(E0, MSG2);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm7,xmm6    {MSG3 = sha1msg2(MSG3, MSG2);}
        sha1rnds4 xmm2,xmm0,1 {ABCD = sha1rnds4(ABCD, E0, 1);}
        sha1msg1 xmm5,xmm6    {MSG1 = sha1msg1(MSG1, MSG2);}
        pxor xmm4,xmm6        {MSG0 = xor(MSG0, MSG2);}

        //* Rounds 28-31 */
        sha1nexte xmm1,xmm7   {E1 = sha1nexte(E1, MSG3);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm4,xmm7    {MSG0 = sha1msg2(MSG0, MSG3);}
        sha1rnds4 xmm2,xmm1,1 {ABCD = sha1rnds4(ABCD, E1, 1);}
        sha1msg1 xmm6,xmm7    {MSG2 = sha1msg1(MSG2, MSG3);}
        pxor xmm5,xmm7        {MSG1 = xor(MSG1, MSG3);}

        //* Rounds 32-35 */
        sha1nexte xmm0,xmm4   {E0 = sha1nexte(E0, MSG0);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm5,xmm4    {MSG1 = sha1msg2(MSG1, MSG0);}
        sha1rnds4 xmm2,xmm0,1 {ABCD = sha1rnds4(ABCD, E0, 1);}
        sha1msg1 xmm7,xmm4    {MSG3 = sha1msg1(MSG3, MSG0);}
        pxor xmm6,xmm4        {MSG2 = xor(MSG2, MSG0);}

        //* Rounds 36-39 */
        sha1nexte xmm1,xmm5   {E1 = sha1nexte(E1, MSG1);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm6,xmm5    {MSG2 = sha1msg2(MSG2, MSG1);}
        sha1rnds4 xmm2,xmm1,1 {ABCD = sha1rnds4(ABCD, E1, 1);}
        sha1msg1 xmm4,xmm5    {MSG0 = sha1msg1(MSG0, MSG1);}
        pxor xmm7,xmm5        {MSG3 = xor(MSG3, MSG1);}

        //* Rounds 40-43 */
        sha1nexte xmm0,xmm6   {E0 = sha1nexte(E0, MSG2);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm7,xmm6    {MSG3 = sha1msg2(MSG3, MSG2);}
        sha1rnds4 xmm2,xmm0,2 {ABCD = sha1rnds4(ABCD, E0, 2);}
        sha1msg1 xmm5,xmm6    {MSG1 = sha1msg1(MSG1, MSG2);}
        pxor xmm4,xmm6        {MSG0 = xor(MSG0, MSG2);}

        //* Rounds 44-47 */
        sha1nexte xmm1,xmm7   {E1 = sha1nexte(E1, MSG3);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm4,xmm7    {MSG0 = sha1msg2(MSG0, MSG3);}
        sha1rnds4 xmm2,xmm1,2 {ABCD = sha1rnds4(ABCD, E1, 2);}
        sha1msg1 xmm6,xmm7    {MSG2 = sha1msg1(MSG2, MSG3);}
        pxor xmm5,xmm7        {MSG1 = xor(MSG1, MSG3);}

        //* Rounds 48-51 */
        sha1nexte xmm0,xmm4   {E0 = sha1nexte(E0, MSG0);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm5,xmm4    {MSG1 = sha1msg2(MSG1, MSG0);}
        sha1rnds4 xmm2,xmm0,2 {ABCD = sha1rnds4(ABCD, E0, 2);}
        sha1msg1 xmm7,xmm4    {MSG3 = sha1msg1(MSG3, MSG0);}
        pxor xmm6,xmm4        {MSG2 = xor(MSG2, MSG0);}

        //* Rounds 52-55 */
        sha1nexte xmm1,xmm5   {E1 = sha1nexte(E1, MSG1);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm6,xmm5    {MSG2 = sha1msg2(MSG2, MSG1);}
        sha1rnds4 xmm2,xmm1,2 {ABCD = sha1rnds4(ABCD, E1, 2);}
        sha1msg1 xmm4,xmm5    {MSG0 = sha1msg1(MSG0, MSG1);}
        pxor xmm7,xmm5        {MSG3 = xor(MSG3, MSG1);}

        //* Rounds 56-59 */
        sha1nexte xmm0,xmm6   {E0 = sha1nexte(E0, MSG2);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm7,xmm6    {MSG3 = sha1msg2(MSG3, MSG2);}
        sha1rnds4 xmm2,xmm0,2 {ABCD = sha1rnds4(ABCD, E0, 2);}
        sha1msg1 xmm5,xmm6    {MSG1 = sha1msg1(MSG1, MSG2);}
        pxor xmm4,xmm6        {MSG0 = xor(MSG0, MSG2);}

        //* Rounds 60-63 */
        sha1nexte xmm1,xmm7   {E1 = sha1nexte(E1, MSG3);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm4,xmm7    {MSG0 = sha1msg2(MSG0, MSG3);}
        sha1rnds4 xmm2,xmm1,3 {ABCD = sha1rnds4(ABCD, E1, 3);}
        sha1msg1 xmm6,xmm7    {MSG2 = sha1msg1(MSG2, MSG3);}
        pxor xmm5,xmm7        {MSG1 = xor(MSG1, MSG3);}

        //* Rounds 64-67 */
        sha1nexte xmm0,xmm4   {E0 = sha1nexte(E0, MSG0);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm5,xmm4    {MSG1 = sha1msg2(MSG1, MSG0);}
        sha1rnds4 xmm2,xmm0,3 {ABCD = sha1rnds4(ABCD, E0, 3);}
        sha1msg1 xmm7,xmm4    {MSG3 = sha1msg1(MSG3, MSG0);}
        pxor xmm6,xmm4        {MSG2 = xor(MSG2, MSG0);}

        //* Rounds 68-71 */
        sha1nexte xmm1,xmm5   {E1 = sha1nexte(E1, MSG1);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1msg2 xmm6,xmm5    {MSG2 = sha1msg2(MSG2, MSG1);}
        sha1rnds4 xmm2,xmm1,3 {ABCD = sha1rnds4(ABCD, E1, 3);}
        pxor xmm7,xmm5        {MSG3 = xor(MSG3, MSG1);}

        //* Rounds 72-75 */
        sha1nexte xmm0,xmm6   {E0 = sha1nexte(E0, MSG2);}
        movdqu xmm1,xmm2      {E1 = ABCD;}
        sha1msg2 xmm7,xmm6    {MSG3 = sha1msg2(MSG3, MSG2);}
        sha1rnds4 xmm2,xmm0,3 {ABCD = sha1rnds4(ABCD, E0, 3);}

        //* Rounds 76-79 */
        sha1nexte xmm1,xmm7   {E1 = sha1nexte(E1, MSG3);}
        movdqu xmm0,xmm2      {E0 = ABCD;}
        sha1rnds4 xmm2,xmm1,3 {ABCD = sha1rnds4(ABCD, E1, 3);}

        //* Combine state */
        sha1nexte xmm0,xmm9
        paddd xmm2,xmm8

        //data += 64;
        //length -= 64;
    //end;

    //* Save state */
    pshufd xmm2,xmm2,$1b  {ABCD = shuffle(ABCD, 0x1B);}
    pextrd dword ptr [Ctx+16],xmm0,$03 {Ctx.State[4] = E0 }
    movdqu [Ctx],xmm2     {Ctx.State[0..3] = ABCD;}
    ADD   QWORD PTR [ctx.Length], 64 { ctx.Length += 64 }
{$if defined(x86_64) and defined(windows)}
   movdqu xmm6,sav6
   movdqu xmm7,sav7
   movdqu xmm8,sav8
   movdqu xmm9,sav9
{$endif}
end;

{$pop}


{$ifdef DO_DISPATCH}
procedure SHA1Transform_Dispatch(var Ctx: TSHA1Context; const Data: Pointer); forward;

var
  SHA1Transform_Impl: procedure (var Ctx: TSHA1Context; const Data: Pointer) = @SHA1Transform_Dispatch;

procedure SHA1Transform_Dispatch(var Ctx: TSHA1Context; const Data: Pointer);
begin
  if SSE42Support and SHASupport then
    SHA1Transform_Impl:=@SHA1Transform_Sha1Asm
  else
    SHA1Transform_Impl:=@SHA1Transform_Plain;
  SHA1Transform_Impl(Ctx,Data);
end;

procedure SHA1Transform(var Ctx: TSHA1Context; const Data: Pointer);
begin
  SHA1Transform_Impl(Ctx,Data);
end;
{$endif DO_DISPATCH}
      {$define SHA1ASM}
{$endif not SHA1PASCAL}

{$if not defined(SHA1ASM)}
// Use original version if asked for, or when we have no optimized assembler version
procedure SHA1Transform(var ctx: TSHA1Context; Buf: Pointer);
var
  A, B, C, D, E, Blkv: Cardinal;
  Data: array[0..15] of Cardinal;
begin
  A := ctx.State[0];
  B := ctx.State[1];
  C := ctx.State[2];
  D := ctx.State[3];
  E := ctx.State[4];
{$push}
{$r-,q-}

// I is round index (0..79).
{$define Sha1Round :=

// (V, W, X, Y, Z) map to (A, B, C, D, E) rotated right by I mod 5.
{$if I mod 5 = 0}     {$define V := A} {$define W := B} {$define X := C} {$define Y := D} {$define Z := E}
{$elseif I mod 5 = 1} {$define V := E} {$define W := A} {$define X := B} {$define Y := C} {$define Z := D}
{$elseif I mod 5 = 2} {$define V := D} {$define W := E} {$define X := A} {$define Y := B} {$define Z := C}
{$elseif I mod 5 = 3} {$define V := C} {$define W := D} {$define X := E} {$define Y := A} {$define Z := B}
{$else}               {$define V := B} {$define W := C} {$define X := D} {$define Y := E} {$define Z := A}
{$endif}

{$if I < 16}
  Blkv := BEtoN(Unaligned(PCardinal(Buf)[I]));
{$else}
  Blkv := RolDWord(Data[(I + 13) and 15] xor Data[(I + 8) and 15] xor Data[(I + 2) and 15] xor Data[I and 15], 1);
{$endif}

  Z := Z + Blkv; // Handling Blkv first gives a chance to free its register for the following complex expressions added to Z as well.
{$if I < 77} // for rounds 77 .. 79 this is a dead store
  Data[I and 15] := Blkv;
{$endif}
  Z := Z + RolDWord(V, 5) +
{$if I < 20}     ((W and (X xor Y)) xor Y) + K20
{$elseif I < 40} (W xor X xor Y) + K40
{$elseif I < 60} (((W or X) and Y) or (W and X)) + K60
{$else}          (W xor X xor Y) + K80
{$endif};
  W := RorDWord(W, 2);

  {$undef V} {$undef W} {$undef X} {$undef Y} {$undef Z}

  {$undef I}}

{$define I := 0} Sha1Round {$define I := 1} Sha1Round {$define I := 2} Sha1Round {$define I := 3} Sha1Round {$define I := 4} Sha1Round
{$define I := 5} Sha1Round {$define I := 6} Sha1Round {$define I := 7} Sha1Round {$define I := 8} Sha1Round {$define I := 9} Sha1Round
{$define I := 10} Sha1Round {$define I := 11} Sha1Round {$define I := 12} Sha1Round {$define I := 13} Sha1Round {$define I := 14} Sha1Round
{$define I := 15} Sha1Round {$define I := 16} Sha1Round {$define I := 17} Sha1Round {$define I := 18} Sha1Round {$define I := 19} Sha1Round
{$define I := 20} Sha1Round {$define I := 21} Sha1Round {$define I := 22} Sha1Round {$define I := 23} Sha1Round {$define I := 24} Sha1Round
{$define I := 25} Sha1Round {$define I := 26} Sha1Round {$define I := 27} Sha1Round {$define I := 28} Sha1Round {$define I := 29} Sha1Round
{$define I := 30} Sha1Round {$define I := 31} Sha1Round {$define I := 32} Sha1Round {$define I := 33} Sha1Round {$define I := 34} Sha1Round
{$define I := 35} Sha1Round {$define I := 36} Sha1Round {$define I := 37} Sha1Round {$define I := 38} Sha1Round {$define I := 39} Sha1Round
{$define I := 40} Sha1Round {$define I := 41} Sha1Round {$define I := 42} Sha1Round {$define I := 43} Sha1Round {$define I := 44} Sha1Round
{$define I := 45} Sha1Round {$define I := 46} Sha1Round {$define I := 47} Sha1Round {$define I := 48} Sha1Round {$define I := 49} Sha1Round
{$define I := 50} Sha1Round {$define I := 51} Sha1Round {$define I := 52} Sha1Round {$define I := 53} Sha1Round {$define I := 54} Sha1Round
{$define I := 55} Sha1Round {$define I := 56} Sha1Round {$define I := 57} Sha1Round {$define I := 58} Sha1Round {$define I := 59} Sha1Round
{$define I := 60} Sha1Round {$define I := 61} Sha1Round {$define I := 62} Sha1Round {$define I := 63} Sha1Round {$define I := 64} Sha1Round
{$define I := 65} Sha1Round {$define I := 66} Sha1Round {$define I := 67} Sha1Round {$define I := 68} Sha1Round {$define I := 69} Sha1Round
{$define I := 70} Sha1Round {$define I := 71} Sha1Round {$define I := 72} Sha1Round {$define I := 73} Sha1Round {$define I := 74} Sha1Round
{$define I := 75} Sha1Round {$define I := 76} Sha1Round {$define I := 77} Sha1Round {$define I := 78} Sha1Round {$define I := 79} Sha1Round

{$undef Sha1Round}

  Inc(ctx.State[0], A);
  Inc(ctx.State[1], B);
  Inc(ctx.State[2], C);
  Inc(ctx.State[3], D);
  Inc(ctx.State[4], E);
{$pop}
  Inc(ctx.Length,64);
end;
{$endif not defined(SHA1ASM)}

procedure SHA1Update(var ctx: TSHA1Context; const Buf; BufLen: PtrUInt);
var
  Src: PByte;
  Num: PtrUInt;
begin
  if BufLen = 0 then
    Exit;

  Src := @Buf;
  Num := 0;

  // 1. Transform existing data in buffer
  if ctx.BufCnt > 0 then
  begin
    // 1.1 Try to fill buffer up to block size
    Num := 64 - ctx.BufCnt;
    if Num > BufLen then
      Num := BufLen;

    Move(Src^, ctx.Buffer[ctx.BufCnt], Num);
    Inc(ctx.BufCnt, Num);
    Inc(Src, Num);

    // 1.2 If buffer is filled, transform it
    if ctx.BufCnt = 64 then
    begin
      SHA1Transform(ctx, @ctx.Buffer);
      ctx.BufCnt := 0;
    end;
  end;

  // 2. Transform input data in 64-byte blocks
  Num := BufLen - Num;
  while Num >= 64 do
  begin
    SHA1Transform(ctx, Src);
    Inc(Src, 64);
    Dec(Num, 64);
  end;

  // 3. If there's less than 64 bytes left, add it to buffer
  if Num > 0 then
  begin
    ctx.BufCnt := Num;
    Move(Src^, ctx.Buffer, Num);
  end;
end;

const
  PADDING: array[0..63] of Byte =
    ($80,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
       0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
       0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
       0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    );

procedure SHA1Final(var ctx: TSHA1Context; out Digest: TSHA1Digest);
var
  Length: QWord;
  Pads, I: SizeUint;
begin
  // 1. Compute length of the whole stream in bits
  Length := 8 * (ctx.Length + ctx.BufCnt);

  // 2. Append padding bits
  if ctx.BufCnt >= 56 then
    Pads := 120 - ctx.BufCnt
  else
    Pads := 56 - ctx.BufCnt;
  SHA1Update(ctx, PADDING, Pads);

  // 3. Append length of the stream (8 bytes)
  Length := NtoBE(Length);
  SHA1Update(ctx, Length, 8);

  // 4. Invert state to digest
  for I := 0 to High(ctx.State) do
    Unaligned(PUint32(PByte(Digest))[I]) := NtoBE(ctx.State[I]);
  FillChar(ctx, sizeof(TSHA1Context), 0);
end;

function SHA1String(const S: RawByteString): TSHA1Digest;
var
  Context: TSHA1Context;
begin
  SHA1Init(Context);
  SHA1Update(Context, PAnsiChar(S)^, length(S));
  SHA1Final(Context, Result);
end;

function SHA1Buffer(const Buf; BufLen: PtrUInt): TSHA1Digest;
var
  Context: TSHA1Context;
begin
  SHA1Init(Context);
  SHA1Update(Context, buf, buflen);
  SHA1Final(Context, Result);
end;

procedure RaiseFileNotFoundException(const fn : String);
begin
  raise EFileNotFoundException.Create(SFileNotFound);
end;

function SHA1File(const Filename: String; const Bufsize: PtrUInt): TSHA1Digest;
var
  F: File;
  Buf: PAnsiChar;
  Context: TSHA1Context;
  Count: Cardinal;
  ofm: Longint;
begin
  SHA1Init(Context);

  Assign(F, Filename);
  {$push}{$i-}
  ofm := FileMode;
  FileMode := 0;
  Reset(F, 1);
  {$pop}

  if IOResult = 0 then
  begin
    GetMem(Buf, BufSize);
    repeat
      BlockRead(F, Buf^, Bufsize, Count);
      if Count > 0 then
        SHA1Update(Context, Buf^, Count);
    until Count < BufSize;
    FreeMem(Buf, BufSize);
    Close(F);
  end
  else
    RaiseFileNotFoundException(FileName);

  SHA1Final(Context, Result);
  FileMode := ofm;
end;

const
  HexTbl: array[0..15] of AnsiChar='0123456789abcdef';     // lowercase

function SHA1Print(const Digest: TSHA1Digest): String;
var
  I: Integer;
  P: PChar;
begin
  SetLength(Result, 40);
  P := Pointer(Result);
  for I := 0 to 19 do
  begin
    P[0] := HexTbl[(Digest[i] shr 4) and 15];
    P[1] := HexTbl[Digest[i] and 15];
    Inc(P,2);
  end;
end;

function SHA1Match(const Digest1, Digest2: TSHA1Digest): Boolean;
var
  A: array[0..4] of Cardinal absolute Digest1;
  B: array[0..4] of Cardinal absolute Digest2;
begin
{$push}
{$B+}
  Result := (A[0] = B[0]) and (A[1] = B[1]) and (A[2] = B[2]) and (A[3] = B[3]) and (A[4] = B[4]);
{$pop}
end;

end.
