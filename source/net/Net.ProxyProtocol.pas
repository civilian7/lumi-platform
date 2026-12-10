{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       HAProxy PROXY protocol v1/v2 — 클라 빌더 + 서버 파서                   }
{                                                                              }
{******************************************************************************}
unit Net.ProxyProtocol;

(*
  HAProxy PROXY protocol (https://www.haproxy.org/download/3.0/doc/proxy-protocol.txt):
    v1 — ASCII 한 줄, '\r\n' 종결. 예:
         "PROXY TCP4 1.2.3.4 5.6.7.8 1234 5678\r\n"
    v2 — 16B 시그니처+헤더 + 가변 주소. 시그니처:
         0D 0A 0D 0A 00 0D 0A 51 55 49 54 0A
         이후 1B(ver|cmd) 1B(family|transport) 2B(length BE) + 페이로드.

  사용 시나리오:
    - 리버스 프록시(HAProxy 등) 뒤에서 TCP 서버가 진짜 클라 IP 를 받음(수신 파서)
    - 우리 클라가 업스트림으로 PROXY 헤더 송신(빌더)
*)

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes;
{$ENDREGION}

type
  /// <summary>PROXY 헤더가 나타내는 주소 체계와 전송 계층 조합.</summary>
  TProxyFamily = (pfUnknown, pfTcp4, pfTcp6, pfUdp4, pfUdp6);

  /// <summary>PROXY 헤더 파싱 결과.</summary>
  TProxyHeader = record
    Version: Byte;          // 1 또는 2
    Family: TProxyFamily;
    SrcIP: string;
    DstIP: string;
    SrcPort: Word;
    DstPort: Word;
    /// <summary>헤더가 점유한 총 바이트 수(소비량).</summary>
    Consumed: Integer;
    /// <summary>v2 LOCAL 명령(프록시 자신의 상태 검사 등). True 면 주소는 비어 있고 연결의 실제 상대 주소를 그대로 쓴다.</summary>
    Local: Boolean;
  end;

  /// <summary>PROXY protocol 파서/빌더. 모두 static 메서드.</summary>
  TProxyProtocol = class
    /// <summary>v1 텍스트 헤더 생성(라인 마지막 CRLF 포함).</summary>
    class function BuildV1(const AFamily: TProxyFamily; const ASrcIP, ADstIP: string;
      const ASrcPort, ADstPort: Word): TBytes; static;
    /// <summary>v2 바이너리 헤더 생성. AFamily 에 따라 IPv4(12B 페이로드) 또는 IPv6(36B 페이로드).</summary>
    class function BuildV2(const AFamily: TProxyFamily; const ASrcIP, ADstIP: string;
      const ASrcPort, ADstPort: Word): TBytes; static;

    /// <summary>버퍼의 시작이 v1/v2 PROXY 헤더인지 자동 감지하여 파싱.
    ///   불완전(아직 더 받아야 함)=False+AOut.Consumed=0,
    ///   PROXY 헤더 아님=raise EProxyProtocol,
    ///   파싱 성공=True+AOut 채움.</summary>
    /// <remarks>주의: PROXY 헤더는 누구나 보낼 수 있다. 믿는 프록시에서 온 연결에만 읽어야 한다 —
    ///   <c>IsTrustedSource</c> 로 연결의 실제 상대 주소를 먼저 확인하지 않으면 아무나 출발지 IP 를 꾸민다.</remarks>
    class function TryParse(const ABuf: TBytes; out AOut: TProxyHeader): Boolean; static;
    /// <summary>연결의 실제 상대 주소가 믿는 프록시 목록에 드는지.</summary>
    /// <param name="APeerIP">accept 한 소켓의 상대 주소(IPv4·IPv6, <c>::ffff:a.b.c.d</c> 도 받는다)</param>
    /// <param name="ATrusted">믿는 주소 또는 CIDR(<c>10.0.0.0/8</c>, <c>::1</c>). 읽을 수 없는 항목은 건너뛴다</param>
    /// <returns>목록이 비었거나 주소를 읽을 수 없으면 False</returns>
    class function IsTrustedSource(const APeerIP: string; const ATrusted: array of string): Boolean; static;
  end;

  /// <summary>PROXY 헤더가 아니거나 형식이 잘못되었을 때 발생한다.</summary>
  EProxyProtocol = class(Exception);

implementation

uses
  Net.IpUtils;

const
  V2_SIG: array[0..11] of Byte =
    ($0D, $0A, $0D, $0A, $00, $0D, $0A, $51, $55, $49, $54, $0A);
  V1_PREFIX = 'PROXY ';
  V1_MAX_LINE = 107;   // RFC: v1 최대 107B 포함 CRLF

function _FamilyName(const AFamily: TProxyFamily): string;
begin
  case AFamily of
    pfTcp4: Result := 'TCP4';
    pfTcp6: Result := 'TCP6';
    pfUdp4: Result := 'UDP4';   // 실제로는 v1 에서 UDP 없음, 단순화
    pfUdp6: Result := 'UDP6';
  else
    Result := 'UNKNOWN';
  end;
end;

function _ParseIPv4(const AStr: string; out AOctets: array of Byte): Boolean;
var
  LParts: TArray<string>;
  I, V: Integer;
begin
  Result := False;
  if (Length(AOctets) <> 4) then Exit;
  LParts := AStr.Split(['.']);
  if (Length(LParts) <> 4) then Exit;
  for I := 0 to 3 do
  begin
    // 10진 숫자만 — StrToIntDef 는 「$1F」「+1」 도 받는다.
    if (LParts[I] = '') or (Length(LParts[I]) > 3) then Exit;
    for var C in LParts[I] do
    begin
      if not CharInSet(C, ['0'..'9']) then Exit;
    end;
    V := StrToIntDef(LParts[I], -1);
    if (V < 0) or (V > 255) then Exit;
    AOctets[I] := Byte(V);
  end;
  Result := True;
end;

function _ParseIPv6(const AStr: string; out ABytes: array of Byte): Boolean;
var
  LAddr: TIpAddress;
  LBytes: TBytes;
begin
  Result := False;
  if (Length(ABytes) <> 16) then Exit;
  if not TIpAddress.TryParse(AStr, LAddr) then Exit;
  if (LAddr.Family <> ipv6) then Exit;
  LBytes := LAddr.ToBytes;
  Move(LBytes[0], ABytes[0], 16);
  Result := True;
end;

/// <summary>v1 포트 — 0..65535 의 10진 숫자만.</summary>
function _ParsePort(const AStr: string): Word;
var
  LValue: Integer;
begin
  if (AStr = '') or (Length(AStr) > 5) then
    raise EProxyProtocol.Create('PROXY v1: bad port');
  LValue := 0;
  for var C in AStr do
  begin
    if not CharInSet(C, ['0'..'9']) then
      raise EProxyProtocol.Create('PROXY v1: bad port');
    LValue := LValue * 10 + Ord(C) - Ord('0');
  end;
  if (LValue > 65535) then
    raise EProxyProtocol.Create('PROXY v1: bad port');
  Result := Word(LValue);
end;

function _IPv4ToStr(const AOctets: array of Byte): string;
begin
  if (Length(AOctets) <> 4) then Exit('');
  Result := Format('%d.%d.%d.%d', [AOctets[0], AOctets[1], AOctets[2], AOctets[3]]);
end;

function _IPv6ToStr(const ABytes: array of Byte): string;
var
  LBytes: TBytes;
  LAddr: TIpAddress;
begin
  if (Length(ABytes) <> 16) then Exit('');
  SetLength(LBytes, 16);
  Move(ABytes[0], LBytes[0], 16);
  LAddr := TIpAddress.FromBytes(LBytes);
  Result := LAddr.ToString;
end;

{$REGION 'TProxyProtocol'}
class function TProxyProtocol.BuildV1(const AFamily: TProxyFamily;
  const ASrcIP, ADstIP: string; const ASrcPort, ADstPort: Word): TBytes;
var
  LLine: string;
begin
  if (AFamily = pfUnknown) then
    LLine := 'PROXY UNKNOWN'#13#10
  else
    LLine := Format('PROXY %s %s %s %d %d'#13#10,
      [_FamilyName(AFamily), ASrcIP, ADstIP, ASrcPort, ADstPort]);
  Result := TEncoding.ASCII.GetBytes(LLine);
end;

class function TProxyProtocol.BuildV2(const AFamily: TProxyFamily;
  const ASrcIP, ADstIP: string; const ASrcPort, ADstPort: Word): TBytes;
var
  LPayload: TBytes;
  LFamByte: Byte;
  LPL: Word;
  LSrc, LDst: array[0..3] of Byte;
  LSrc6, LDst6: array[0..15] of Byte;
begin
  // signature(12) + ver|cmd(1) + fam|proto(1) + len(2) + payload
  case AFamily of
    pfTcp4:
      begin
        LFamByte := $11;   // INET=1, STREAM=1 → 0x11
        SetLength(LPayload, 12);
        if not _ParseIPv4(ASrcIP, LSrc) then raise EProxyProtocol.Create('bad src IPv4');
        if not _ParseIPv4(ADstIP, LDst) then raise EProxyProtocol.Create('bad dst IPv4');
        Move(LSrc[0], LPayload[0], 4);
        Move(LDst[0], LPayload[4], 4);
        LPayload[8] := Byte(ASrcPort shr 8);  LPayload[9] := Byte(ASrcPort);
        LPayload[10] := Byte(ADstPort shr 8); LPayload[11] := Byte(ADstPort);
      end;
    pfTcp6:
      begin
        LFamByte := $21;   // INET6=2, STREAM=1 → 0x21
        SetLength(LPayload, 36);
        if not _ParseIPv6(ASrcIP, LSrc6) then raise EProxyProtocol.Create('bad src IPv6');
        if not _ParseIPv6(ADstIP, LDst6) then raise EProxyProtocol.Create('bad dst IPv6');
        Move(LSrc6[0], LPayload[0], 16);
        Move(LDst6[0], LPayload[16], 16);
        LPayload[32] := Byte(ASrcPort shr 8); LPayload[33] := Byte(ASrcPort);
        LPayload[34] := Byte(ADstPort shr 8); LPayload[35] := Byte(ADstPort);
      end;
  else
    LFamByte := $00;   // AF_UNSPEC, UNSPEC
    LPayload := nil;
  end;

  SetLength(Result, 16 + Length(LPayload));
  Move(V2_SIG[0], Result[0], 12);
  Result[12] := $21;   // ver=2, cmd=PROXY(1)
  Result[13] := LFamByte;
  LPL := Word(Length(LPayload));
  Result[14] := Byte(LPL shr 8);
  Result[15] := Byte(LPL);
  if (Length(LPayload) > 0) then
    Move(LPayload[0], Result[16], Length(LPayload));
end;

class function TProxyProtocol.TryParse(const ABuf: TBytes; out AOut: TProxyHeader): Boolean;
var
  I, LLen: Integer;
  LLine: string;
  LParts: TArray<string>;
  LPL: Integer;
  LFB, LVerCmd: Byte;
  LAddr4: array[0..3] of Byte;
  LAddr6: array[0..15] of Byte;
begin
  Result := False;
  FillChar(AOut, SizeOf(AOut), 0);

  // 주의: 헤더가 여러 번에 나뉘어 올 수 있다. 받은 바이트가 v2 시그니처·「PROXY 」의 앞부분이면 더 기다린다 —
  //   첫 조각만 보고 판정하면 정상 헤더를 「PROXY 헤더 아님」으로 끊는다.
  if (Length(ABuf) < 12) and (Length(ABuf) > 0) and CompareMem(@ABuf[0], @V2_SIG[0], Length(ABuf)) then
    Exit;

  // v2?
  if (Length(ABuf) >= 12) and (CompareMem(@ABuf[0], @V2_SIG[0], 12)) then
  begin
    if (Length(ABuf) < 16) then Exit;   // 더 필요
    LVerCmd := ABuf[12];
    if ((LVerCmd shr 4) <> 2) then
      raise EProxyProtocol.Create('PROXY v2: invalid version');
    if ((LVerCmd and $0F) > 1) then
      raise EProxyProtocol.Create('PROXY v2: invalid command');
    LFB := ABuf[13];
    LPL := (Integer(ABuf[14]) shl 8) or ABuf[15];
    if (Length(ABuf) < 16 + LPL) then Exit;   // payload 더 필요
    AOut.Version := 2;
    AOut.Consumed := 16 + LPL;

    // LOCAL(0): 프록시가 스스로 연 연결 — 주소 블록은 있어도 무시하고 실제 상대 주소를 쓴다(명세 2.2).
    if ((LVerCmd and $0F) = 0) then
    begin
      AOut.Local := True;
      AOut.Family := pfUnknown;
      Exit(True);
    end;

    // family|transport. 0x11=TCP4, 0x21=TCP6, 0x12=UDP4, 0x22=UDP6
    case LFB of
      $11: AOut.Family := pfTcp4;
      $12: AOut.Family := pfUdp4;
      $21: AOut.Family := pfTcp6;
      $22: AOut.Family := pfUdp6;
    else
      AOut.Family := pfUnknown;
    end;

    case AOut.Family of
      pfTcp4, pfUdp4:
        begin
          if (LPL < 12) then raise EProxyProtocol.Create('PROXY v2: short v4 payload');
          Move(ABuf[16], LAddr4[0], 4); AOut.SrcIP := _IPv4ToStr(LAddr4);
          Move(ABuf[20], LAddr4[0], 4); AOut.DstIP := _IPv4ToStr(LAddr4);
          AOut.SrcPort := (Word(ABuf[24]) shl 8) or ABuf[25];
          AOut.DstPort := (Word(ABuf[26]) shl 8) or ABuf[27];
        end;
      pfTcp6, pfUdp6:
        begin
          if (LPL < 36) then raise EProxyProtocol.Create('PROXY v2: short v6 payload');
          Move(ABuf[16], LAddr6[0], 16); AOut.SrcIP := _IPv6ToStr(LAddr6);
          Move(ABuf[32], LAddr6[0], 16); AOut.DstIP := _IPv6ToStr(LAddr6);
          AOut.SrcPort := (Word(ABuf[48]) shl 8) or ABuf[49];
          AOut.DstPort := (Word(ABuf[50]) shl 8) or ABuf[51];
        end;
    end;
    Exit(True);
  end;

  // v1? 'PROXY '
  for I := 1 to Length(V1_PREFIX) do
  begin
    if (I > Length(ABuf)) then
      Exit;   // 앞부분은 맞다 — 더 필요
    if (ABuf[I - 1] <> Byte(V1_PREFIX[I])) then
      raise EProxyProtocol.Create('not a PROXY header');
  end;

  // CRLF 찾기(최대 107B 까지).
  LLen := -1;
  for I := 0 to High(ABuf) do
  begin
    if (I + 1 > High(ABuf)) then Break;
    if (ABuf[I] = $0D) and (ABuf[I + 1] = $0A) then
    begin
      LLen := I + 2;
      Break;
    end;
    if (I + 1 >= V1_MAX_LINE) then
      raise EProxyProtocol.Create('PROXY v1: line too long');
  end;
  if (LLen < 0) then Exit;   // 더 필요

  LLine := TEncoding.ASCII.GetString(ABuf, 0, LLen - 2);
  AOut.Version := 1;
  AOut.Consumed := LLen;
  LParts := LLine.Split([' ']);
  if (Length(LParts) < 2) then raise EProxyProtocol.Create('PROXY v1: malformed');
  if SameStr(LParts[1], 'UNKNOWN') then
  begin
    AOut.Family := pfUnknown;
    Exit(True);
  end;
  if (Length(LParts) <> 6) then raise EProxyProtocol.Create('PROXY v1: bad field count');
  if SameStr(LParts[1], 'TCP4') then AOut.Family := pfTcp4
  else if SameStr(LParts[1], 'TCP6') then AOut.Family := pfTcp6
  else raise EProxyProtocol.Create('PROXY v1: unknown family');
  // 주소·포트는 꼴을 검사한다 — 검사하지 않으면 「1.2.3.4 evil」 같은 값이 로그·ACL 로 그대로 간다.
  if (AOut.Family = pfTcp4) then
  begin
    if not _ParseIPv4(LParts[2], LAddr4) or not _ParseIPv4(LParts[3], LAddr4) then
      raise EProxyProtocol.Create('PROXY v1: bad IPv4 address');
  end
  else
  begin
    if not _ParseIPv6(LParts[2], LAddr6) or not _ParseIPv6(LParts[3], LAddr6) then
      raise EProxyProtocol.Create('PROXY v1: bad IPv6 address');
  end;
  AOut.SrcIP := LParts[2];
  AOut.DstIP := LParts[3];
  AOut.SrcPort := _ParsePort(LParts[4]);
  AOut.DstPort := _ParsePort(LParts[5]);
  Result := True;
end;

class function TProxyProtocol.IsTrustedSource(const APeerIP: string; const ATrusted: array of string): Boolean;
var
  LAddr: TIpAddress;
  LRange: TIpRange;
begin
  Result := False;
  var LPeer := APeerIP.Trim;
  if LPeer.StartsWith('[') and LPeer.EndsWith(']') then
    LPeer := Copy(LPeer, 2, Length(LPeer) - 2);
  if LPeer.ToLower.StartsWith('::ffff:') and LPeer.Contains('.') then
    LPeer := Copy(LPeer, 8, MaxInt);
  if not TIpAddress.TryParse(LPeer, LAddr) then
    Exit;
  for var LItem in ATrusted do
  begin
    if TIpRange.TryParse(LItem, LRange) and LRange.Contains(LAddr) then
      Exit(True);
  end;
end;
{$ENDREGION}

end.
