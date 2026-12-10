{******************************************************************************}
{                                                                              }
{       Delphi network library                                                 }
{                                                                              }
{       네트워크 바이트열의 UTF-8 해독 — 예외를 내지 않는 엄격/관대 해독         }
{                                                                              }
{******************************************************************************}
unit Net.TextDecode;

{
  주의: TEncoding.UTF8.GetString 은 잘못된 바이트열에서 EEncodingError 를 낸다. 상대가 보낸
  데이터(데이터그램·헤더·레코드)를 그것으로 풀면 바이트 하나로 수신 스레드가 죽거나 파서가
  예외를 낸다. 네트워크에서 온 바이트는 이 유닛으로 푼다.

  - TryUtf8Decode : 엄격. 잘못된 열이면 False(예외 없음). 값이 정확해야 하는 자리(인증 이름 등).
  - Utf8Lenient   : 관대. 잘못된 열은 U+FFFD 로 바꾼다(WHATWG 의 「최대 부분열」 규칙). 표시·로그·
                    헤더 파싱처럼 계속 진행해야 하는 자리.

  주의: 서로게이트(ED A0..BF)·과잉 길이(C0/C1, E0 80..9F, F0 80..8F)·U+10FFFF 초과는 잘못된 열이다.
}

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

/// <summary>UTF-8 바이트열을 엄격하게 푼다. 잘못된 열이면 False 를 돌려주고 예외를 내지 않는다.</summary>
/// <param name="ABuf">원본 버퍼</param>
/// <param name="AOffset">시작 위치</param>
/// <param name="ALen">길이. 범위가 버퍼를 벗어나면 False</param>
/// <param name="AText">풀린 문자열(실패하면 빈 문자열)</param>
function TryUtf8Decode(const ABuf: TBytes; const AOffset, ALen: Integer; out AText: string): Boolean; overload;
/// <summary>버퍼 전체를 엄격하게 푼다. 잘못된 열이면 False.</summary>
function TryUtf8Decode(const ABuf: TBytes; out AText: string): Boolean; overload;

/// <summary>UTF-8 바이트열을 관대하게 푼다. 잘못된 열은 U+FFFD 로 바꾸고 예외를 내지 않는다.</summary>
/// <remarks>범위가 버퍼를 벗어나면 버퍼 안쪽만 푼다.</remarks>
function Utf8Lenient(const ABuf: TBytes; const AOffset, ALen: Integer): string; overload;
/// <summary>버퍼 전체를 관대하게 푼다.</summary>
function Utf8Lenient(const ABuf: TBytes): string; overload;

implementation

const
  REPLACEMENT_CHAR = #$FFFD;

// AStrict 이면 첫 잘못된 열에서 False 로 끝낸다. 아니면 U+FFFD 를 넣고 계속한다.
function _Decode(const ABuf: TBytes; AOffset, ALen: Integer; const AStrict: Boolean; out AText: string): Boolean;
var
  LSB: TStringBuilder;
  LPos: Integer;
  LEnd: Integer;
  B: Byte;
  LNeed: Integer;
  LLower: Byte;
  LUpper: Byte;
  LCode: Cardinal;
  LOk: Boolean;
begin
  AText := '';
  Result := True;

  if (AOffset < 0) or (ALen <= 0) or (AOffset >= Length(ABuf)) then
  begin
    Result := (ALen = 0) or (not AStrict);
    Exit;
  end;

  if (ALen > Length(ABuf) - AOffset) then
  begin
    if AStrict then
    begin
      Exit(False);
    end;
    ALen := Length(ABuf) - AOffset;
  end;

  LSB := TStringBuilder.Create(ALen);
  try
    LPos := AOffset;
    LEnd := AOffset + ALen;

    while (LPos < LEnd) do
    begin
      B := ABuf[LPos];
      Inc(LPos);

      if (B < $80) then
      begin
        LSB.Append(Char(B));
        Continue;
      end;

      LLower := $80;
      LUpper := $BF;

      case B of
        $C2..$DF:
          begin
            LNeed := 1;
            LCode := B and $1F;
          end;
        $E0..$EF:
          begin
            LNeed := 2;
            LCode := B and $0F;
            if (B = $E0) then
            begin
              LLower := $A0;
            end
            else if (B = $ED) then
            begin
              LUpper := $9F;
            end;
          end;
        $F0..$F4:
          begin
            LNeed := 3;
            LCode := B and $07;
            if (B = $F0) then
            begin
              LLower := $90;
            end
            else if (B = $F4) then
            begin
              LUpper := $8F;
            end;
          end;
      else
        begin
          if AStrict then
          begin
            Exit(False);
          end;
          LSB.Append(REPLACEMENT_CHAR);
          Continue;
        end;
      end;

      LOk := True;
      while (LNeed > 0) do
      begin
        // 주의: 맞지 않는 이음 바이트는 소비하지 않는다 — 다음 글자의 첫 바이트일 수 있다.
        if (LPos >= LEnd) or (ABuf[LPos] < LLower) or (ABuf[LPos] > LUpper) then
        begin
          LOk := False;
          Break;
        end;
        LCode := (LCode shl 6) or (ABuf[LPos] and $3F);
        Inc(LPos);
        Dec(LNeed);
        LLower := $80;
        LUpper := $BF;
      end;

      if not LOk then
      begin
        if AStrict then
        begin
          Exit(False);
        end;
        LSB.Append(REPLACEMENT_CHAR);
        Continue;
      end;

      if (LCode >= $10000) then
      begin
        Dec(LCode, $10000);
        LSB.Append(Char($D800 + (LCode shr 10)));
        LSB.Append(Char($DC00 + (LCode and $3FF)));
      end
      else
      begin
        LSB.Append(Char(LCode));
      end;
    end;

    AText := LSB.ToString;
  finally
    LSB.Free;
  end;
end;

function TryUtf8Decode(const ABuf: TBytes; const AOffset, ALen: Integer; out AText: string): Boolean;
begin
  Result := _Decode(ABuf, AOffset, ALen, True, AText);
  if not Result then
  begin
    AText := '';
  end;
end;

function TryUtf8Decode(const ABuf: TBytes; out AText: string): Boolean;
begin
  Result := TryUtf8Decode(ABuf, 0, Length(ABuf), AText);
end;

function Utf8Lenient(const ABuf: TBytes; const AOffset, ALen: Integer): string;
begin
  _Decode(ABuf, AOffset, ALen, False, Result);
end;

function Utf8Lenient(const ABuf: TBytes): string;
begin
  Result := Utf8Lenient(ABuf, 0, Length(ABuf));
end;

end.
