{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       엔디안 변환 — byte-swap + host↔BE/LE + 버퍼 read/write 헬퍼           }
{                                                                              }
{******************************************************************************}
unit Net.Endian;

{
  의존성 없는 엔디안 유틸. 프로토콜별로 흩어진 손코딩(MQTT/DNS/Packet)을 한 곳으로 수렴.
  - Swap16/32/64: 단순 바이트 반전.
  - HostToBE/BEToHost: 호스트↔네트워크(빅엔디안). 현재 타깃(x64=LE)에선 스왑.
  - HostToLE/LEToHost: 호스트↔리틀엔디안. x64 에선 항등이나 의도를 명시(이식/가독, 향후 크로스플랫폼).
  - 버퍼 Write*/Read* : TBytes 끝에 추가 / 오프셋 전진하며 읽기(범위 밖이면 0 + 오프셋 보정).

  주의: 현재 빌드 타깃은 Win64(리틀엔디안)이므로 HostToLE 계열은 무변환. 빅엔디안 CPU 로
  확장될 경우 host-endianness 분기(컴파일러 IFDEF)는 'host <-> BE/LE' 리전에 추가한다.
}

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

// ── byte swap ──────────────────────────────────────────────────────────────
/// <summary>16비트 값의 바이트 순서 반전</summary>
function Swap16(const AValue: UInt16): UInt16; inline;
/// <summary>32비트 값의 바이트 순서 반전</summary>
function Swap32(const AValue: UInt32): UInt32; inline;
/// <summary>64비트 값의 바이트 순서 반전</summary>
function Swap64(const AValue: UInt64): UInt64; inline;

// ── host ↔ big-endian(network) ──────────────────────────────────────────────
/// <summary>호스트 → 빅엔디안(네트워크 순서) 16비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function HostToBE16(const AValue: UInt16): UInt16; inline;
/// <summary>호스트 → 빅엔디안(네트워크 순서) 32비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function HostToBE32(const AValue: UInt32): UInt32; inline;
/// <summary>호스트 → 빅엔디안(네트워크 순서) 64비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function HostToBE64(const AValue: UInt64): UInt64; inline;
/// <summary>빅엔디안(네트워크 순서) → 호스트 16비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function BEToHost16(const AValue: UInt16): UInt16; inline;
/// <summary>빅엔디안(네트워크 순서) → 호스트 32비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function BEToHost32(const AValue: UInt32): UInt32; inline;
/// <summary>빅엔디안(네트워크 순서) → 호스트 64비트 변환. 리틀엔디안 호스트에선 바이트 반전</summary>
function BEToHost64(const AValue: UInt64): UInt64; inline;

// ── host ↔ little-endian ────────────────────────────────────────────────────
/// <summary>호스트 → 리틀엔디안 16비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function HostToLE16(const AValue: UInt16): UInt16; inline;
/// <summary>호스트 → 리틀엔디안 32비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function HostToLE32(const AValue: UInt32): UInt32; inline;
/// <summary>호스트 → 리틀엔디안 64비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function HostToLE64(const AValue: UInt64): UInt64; inline;
/// <summary>리틀엔디안 → 호스트 16비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function LEToHost16(const AValue: UInt16): UInt16; inline;
/// <summary>리틀엔디안 → 호스트 32비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function LEToHost32(const AValue: UInt32): UInt32; inline;
/// <summary>리틀엔디안 → 호스트 64비트 변환. 리틀엔디안 호스트에선 값 그대로</summary>
function LEToHost64(const AValue: UInt64): UInt64; inline;

// ── 버퍼 write(TBytes 끝에 추가) ─────────────────────────────────────────────
/// <summary>1바이트를 버퍼 끝에 추가</summary>
procedure WriteU8(var ABuf: TBytes; const AValue: Byte);
/// <summary>바이트 배열을 버퍼 끝에 추가. 빈 배열이면 아무것도 하지 않는다</summary>
procedure WriteBytes(var ABuf: TBytes; const AData: TBytes);
/// <summary>16비트 값을 빅엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU16BE(var ABuf: TBytes; const AValue: UInt16);
/// <summary>32비트 값을 빅엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU32BE(var ABuf: TBytes; const AValue: UInt32);
/// <summary>64비트 값을 빅엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU64BE(var ABuf: TBytes; const AValue: UInt64);
/// <summary>16비트 값을 리틀엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU16LE(var ABuf: TBytes; const AValue: UInt16);
/// <summary>32비트 값을 리틀엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU32LE(var ABuf: TBytes; const AValue: UInt32);
/// <summary>64비트 값을 리틀엔디안으로 버퍼 끝에 추가</summary>
procedure WriteU64LE(var ABuf: TBytes; const AValue: UInt64);

// ── 버퍼 read(AOffset 전진; 범위 밖이면 0 반환) ──────────────────────────────
/// <summary>버퍼의 AOffset 위치 1바이트를 읽고 AOffset 을 1 전진한다. 주의: 범위 밖이면 0 을 돌려주되 AOffset 은 그대로 전진하므로, 오프셋만 보고는 실패를 알 수 없다</summary>
function ReadU8(const ABuf: TBytes; var AOffset: Integer): Byte;
/// <summary>버퍼의 AOffset 위치에서 빅엔디안 16비트 값을 읽고 AOffset 을 2 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU16BE(const ABuf: TBytes; var AOffset: Integer): UInt16;
/// <summary>버퍼의 AOffset 위치에서 빅엔디안 32비트 값을 읽고 AOffset 을 4 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU32BE(const ABuf: TBytes; var AOffset: Integer): UInt32;
/// <summary>버퍼의 AOffset 위치에서 빅엔디안 64비트 값을 읽고 AOffset 을 8 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU64BE(const ABuf: TBytes; var AOffset: Integer): UInt64;
/// <summary>버퍼의 AOffset 위치에서 리틀엔디안 16비트 값을 읽고 AOffset 을 2 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU16LE(const ABuf: TBytes; var AOffset: Integer): UInt16;
/// <summary>버퍼의 AOffset 위치에서 리틀엔디안 32비트 값을 읽고 AOffset 을 4 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU32LE(const ABuf: TBytes; var AOffset: Integer): UInt32;
/// <summary>버퍼의 AOffset 위치에서 리틀엔디안 64비트 값을 읽고 AOffset 을 8 전진한다. 범위 밖 바이트는 0 으로 읽는다</summary>
function ReadU64LE(const ABuf: TBytes; var AOffset: Integer): UInt64;

implementation

{$REGION 'byte swap'}
function Swap16(const AValue: UInt16): UInt16;
begin
  Result := UInt16((AValue shr 8) or (AValue shl 8));
end;

function Swap32(const AValue: UInt32): UInt32;
begin
  Result := (AValue shr 24)
    or ((AValue shr 8) and $0000FF00)
    or ((AValue shl 8) and $00FF0000)
    or (AValue shl 24);
end;

function Swap64(const AValue: UInt64): UInt64;
begin
  Result := (UInt64(Swap32(UInt32(AValue))) shl 32) or Swap32(UInt32(AValue shr 32));
end;
{$ENDREGION}

{$REGION 'host <-> BE/LE (host = little-endian, Win64)'}
function HostToBE16(const AValue: UInt16): UInt16; begin Result := Swap16(AValue); end;
function HostToBE32(const AValue: UInt32): UInt32; begin Result := Swap32(AValue); end;
function HostToBE64(const AValue: UInt64): UInt64; begin Result := Swap64(AValue); end;
function BEToHost16(const AValue: UInt16): UInt16; begin Result := Swap16(AValue); end;
function BEToHost32(const AValue: UInt32): UInt32; begin Result := Swap32(AValue); end;
function BEToHost64(const AValue: UInt64): UInt64; begin Result := Swap64(AValue); end;

function HostToLE16(const AValue: UInt16): UInt16; begin Result := AValue; end;
function HostToLE32(const AValue: UInt32): UInt32; begin Result := AValue; end;
function HostToLE64(const AValue: UInt64): UInt64; begin Result := AValue; end;
function LEToHost16(const AValue: UInt16): UInt16; begin Result := AValue; end;
function LEToHost32(const AValue: UInt32): UInt32; begin Result := AValue; end;
function LEToHost64(const AValue: UInt64): UInt64; begin Result := AValue; end;
{$ENDREGION}

{$REGION 'buffer write'}
procedure WriteU8(var ABuf: TBytes; const AValue: Byte);
begin
  SetLength(ABuf, Length(ABuf) + 1);
  ABuf[High(ABuf)] := AValue;
end;

procedure WriteBytes(var ABuf: TBytes; const AData: TBytes);
var
  LOld: Integer;
begin
  if (Length(AData) = 0) then Exit;
  LOld := Length(ABuf);
  SetLength(ABuf, LOld + Length(AData));
  Move(AData[0], ABuf[LOld], Length(AData));
end;

procedure WriteU16BE(var ABuf: TBytes; const AValue: UInt16);
begin
  WriteU8(ABuf, Byte(AValue shr 8));
  WriteU8(ABuf, Byte(AValue));
end;

procedure WriteU32BE(var ABuf: TBytes; const AValue: UInt32);
begin
  WriteU8(ABuf, Byte(AValue shr 24));
  WriteU8(ABuf, Byte(AValue shr 16));
  WriteU8(ABuf, Byte(AValue shr 8));
  WriteU8(ABuf, Byte(AValue));
end;

procedure WriteU64BE(var ABuf: TBytes; const AValue: UInt64);
begin
  WriteU32BE(ABuf, UInt32(AValue shr 32));
  WriteU32BE(ABuf, UInt32(AValue));
end;

procedure WriteU16LE(var ABuf: TBytes; const AValue: UInt16);
begin
  WriteU8(ABuf, Byte(AValue));
  WriteU8(ABuf, Byte(AValue shr 8));
end;

procedure WriteU32LE(var ABuf: TBytes; const AValue: UInt32);
begin
  WriteU8(ABuf, Byte(AValue));
  WriteU8(ABuf, Byte(AValue shr 8));
  WriteU8(ABuf, Byte(AValue shr 16));
  WriteU8(ABuf, Byte(AValue shr 24));
end;

procedure WriteU64LE(var ABuf: TBytes; const AValue: UInt64);
begin
  WriteU32LE(ABuf, UInt32(AValue));
  WriteU32LE(ABuf, UInt32(AValue shr 32));
end;
{$ENDREGION}

{$REGION 'buffer read'}
function ReadU8(const ABuf: TBytes; var AOffset: Integer): Byte;
begin
  if (AOffset >= 0) and (AOffset < Length(ABuf)) then Result := ABuf[AOffset] else Result := 0;
  Inc(AOffset);
end;

function ReadU16BE(const ABuf: TBytes; var AOffset: Integer): UInt16;
begin
  Result := UInt16(ReadU8(ABuf, AOffset)) shl 8;
  Result := Result or ReadU8(ABuf, AOffset);
end;

function ReadU32BE(const ABuf: TBytes; var AOffset: Integer): UInt32;
begin
  Result := UInt32(ReadU8(ABuf, AOffset)) shl 24;
  Result := Result or (UInt32(ReadU8(ABuf, AOffset)) shl 16);
  Result := Result or (UInt32(ReadU8(ABuf, AOffset)) shl 8);
  Result := Result or ReadU8(ABuf, AOffset);
end;

function ReadU64BE(const ABuf: TBytes; var AOffset: Integer): UInt64;
begin
  Result := UInt64(ReadU32BE(ABuf, AOffset)) shl 32;
  Result := Result or ReadU32BE(ABuf, AOffset);
end;

function ReadU16LE(const ABuf: TBytes; var AOffset: Integer): UInt16;
begin
  Result := ReadU8(ABuf, AOffset);
  Result := Result or (UInt16(ReadU8(ABuf, AOffset)) shl 8);
end;

function ReadU32LE(const ABuf: TBytes; var AOffset: Integer): UInt32;
begin
  Result := ReadU8(ABuf, AOffset);
  Result := Result or (UInt32(ReadU8(ABuf, AOffset)) shl 8);
  Result := Result or (UInt32(ReadU8(ABuf, AOffset)) shl 16);
  Result := Result or (UInt32(ReadU8(ABuf, AOffset)) shl 24);
end;

function ReadU64LE(const ABuf: TBytes; var AOffset: Integer): UInt64;
begin
  Result := ReadU32LE(ABuf, AOffset);
  Result := Result or (UInt64(ReadU32LE(ABuf, AOffset)) shl 32);
end;
{$ENDREGION}

end.
