Class Function TFLOATHELPER.IsNan(const AValue: FLOATTYPE): Boolean; overload; inline; static;

begin
  Result:=TFloatRec(AValue).SpecialType=fsNan;
end;

Class Function TFLOATHELPER.IsInfinity(const AValue: FLOATTYPE): Boolean; overload; inline; static;

begin
  Result:=TFloatRec(AValue).SpecialType in [fsInf,fsNinf];
end;

Class Function TFLOATHELPER.IsNegativeInfinity(const AValue: FLOATTYPE): Boolean; overload; inline; static;

begin
  Result:=TFloatRec(AValue).SpecialType=fsNinf;
end;

Class Function TFLOATHELPER.IsPositiveInfinity(const AValue: FLOATTYPE): Boolean; overload; inline; static;

begin
  Result:=TFloatRec(AValue).SpecialType=fsInf;
end;

Class Function TFLOATHELPER.Parse(const AString: string): FLOATTYPE; overload; inline; static;

begin
  Result:=StrToFloat(AString,DefaultFormatSettings);
end;

Class Function TFLOATHELPER.Parse(const AString: string; const AFormatSettings: TFormatSettings): FLOATTYPE; overload; inline; static;

begin
  Result:=StrToFloat(AString,AFormatSettings);
end;

Class Function TFLOATHELPER.Size: Integer; inline; static;

begin
  Result:=SizeOf(FLOATTYPE);
end;

Class Function TFLOATHELPER.ToString(const AValue: FLOATTYPE): string; overload; inline; static;

begin
  Result:=RoundTripText(AValue,DefaultFormatSettings);
end;

Class Function TFLOATHELPER.ToString(const AValue: FLOATTYPE; const AFormatSettings: TFormatSettings): string; overload; inline; static;

begin
  Result:=RoundTripText(AValue,AFormatSettings);
end;

Class Function TFLOATHELPER.ToString(const AValue: FLOATTYPE; const AFormat: TFloatFormat; const APrecision, ADigits: Integer): string; overload; inline; static;

begin
  Result:=FloatToStrF(AValue,AFormat,APrecision,ADigits,DefaultFormatSettings);
end;

Class Function TFLOATHELPER.ToString(const AValue: FLOATTYPE; const AFormat: TFloatFormat; const APrecision, ADigits: Integer;  const AFormatSettings: TFormatSettings): string;
overload; inline; static;

begin
  Result:=FloatToStrF(AValue,AFormat,APrecision,ADigits,AFormatSettings);
end;

Class Function TFLOATHELPER.TryParse(const AString: string; out AValue: FLOATTYPE): Boolean; overload; inline; static;

begin
  Result:=TryStrToFloat(AString,AValue,DefaultFormatSettings);
end;

Class Function TFLOATHELPER.TryParse(const AString: string; out AValue: FLOATTYPE; const AFormatSettings: TFormatSettings): Boolean; overload; inline;
static;

begin
  Result:=TryStrToFloat(AString,AValue,AFormatSettings);
end;


Function TFLOATHELPER.GetB(AIndex: Cardinal): Byte;

begin
  if (AIndex>=SizeOf(FLOATTYPE)) then
    system.Error(reRangeError);
  Result:=PByte(@Self)[AIndex];
end;

Function TFLOATHELPER.GetW(AIndex: Cardinal): Word;

begin
  if (AIndex>=(SizeOf(FLOATTYPE) div SizeOf(Word))) then
    system.Error(reRangeError);
  Result:=PWord(@Self)[AIndex];
end;

Function TFLOATHELPER.GetE: QWord; inline;

begin
  Result:=TFloatRec(Self).Exp;
end;

Function TFLOATHELPER.GetF: QWord; inline;

begin
  Result:=TFloatRec(Self).Frac;
end;

Function TFLOATHELPER.GetS: Boolean; inline;

begin
  Result:=TFloatRec(Self).Sign;
end;

procedure TFLOATHELPER.SetB(AIndex: Cardinal; const AValue: Byte);

begin
  if (AIndex>=SizeOf(FLOATTYPE)) then
    system.Error(reRangeError);
  PByte(@Self)[AIndex]:=AValue;
end;

procedure TFLOATHELPER.SetW(AIndex: Cardinal; const AValue: Word);

begin
  if (AIndex>=(SizeOf(FLOATTYPE) div SizeOf(Word))) then
    system.Error(reRangeError);
  PWord(@Self)[AIndex]:=AValue;
end;

procedure TFLOATHELPER.SetE(AValue: QWord);

begin
  TFloatRec(Self).Exp:=AValue;
end;

procedure TFLOATHELPER.SetF(AValue: QWord);

begin
  TFloatRec(Self).Frac:=AValue;
end;

procedure TFLOATHELPER.SetS(AValue: Boolean);

begin
  TFloatRec(Self).Sign:=AValue;
end;


Procedure TFLOATHELPER.BuildUp(const ASignFlag: Boolean; const AMantissa: QWord; const AExponent: Integer);

begin
  TFloatRec(Self).BuildUp(ASignFlag, AMantissa, AExponent);
end;

Function TFLOATHELPER.Exponent: Integer;

begin
  Result:=TFloatRec(Self).Exponent;
end;

{ the significand with its leading bit, as Delphi: 6.5 = 1.625 * 2^2 (TFloatRec.Fraction is the bits after it) }
Function TFLOATHELPER.Fraction: Extended;

var
  LExp, LFrac, LMaxExp: QWord;
  LScale: Extended;

begin
  LExp:=Self.Exp;
  LFrac:=Self.Frac;
  case SizeOf(Self) of
    4: begin LMaxExp:=$FF; LScale:=8388608.0; end;
    8: begin LMaxExp:=$7FF; LScale:=4503599627370496.0; end;
  else
    LMaxExp:=$7FFF;
    LScale:=9223372036854775808.0;
  end;

  if LExp=LMaxExp then
    begin
    if (LFrac=0) or ((SizeOf(Self)>8) and (LFrac=QWord($8000000000000000))) then
      Result:=Extended.PositiveInfinity
    else
      Result:=Extended.NaN;
    end
  else if (LExp=0) or (SizeOf(Self)>8) then
    Result:=LFrac/LScale
  else
    Result:=1.0+LFrac/LScale;
end;

Function TFLOATHELPER.IsInfinity: Boolean; overload; inline;

begin
  Result:=TFloatRec(Self).SpecialType in [fsInf,fsNinf];
end;

Function TFLOATHELPER.IsNan: Boolean; overload; inline;

begin
  Result:=TFloatRec(Self).SpecialType=fsNan;
end;

Function TFLOATHELPER.IsNegativeInfinity: Boolean; overload; inline;

begin
  Result:=TFloatRec(Self).SpecialType=fsNinf;
end;

Function TFLOATHELPER.IsPositiveInfinity: Boolean; overload; inline;

begin
  Result:=TFloatRec(Self).SpecialType=fsInf;
end;

Function TFLOATHELPER.Mantissa: QWord;

begin
  Result:=TFLoatRec(Self).Mantissa(True);
end;

Function TFLOATHELPER.SpecialType: TFloatSpecial;

begin
  Result:=TFLoatRec(Self).SpecialType;
end;

Function TFLOATHELPER.ToString(const AFormat: TFloatFormat; const APrecision, ADigits: Integer): string; overload; inline;

begin
  Result:=FloatToStrF(Self,AFormat,APrecision,ADigits,DefaultFormatSettings);
end;

Function TFLOATHELPER.ToString(const AFormat: TFloatFormat; const APrecision, ADigits: Integer; const AFormatSettings: TFormatSettings): string; overload; inline;

begin
  Result:=FloatToStrF(Self,AFormat,APrecision,ADigits,AFormatSettings);
end;

Function TFLOATHELPER.ToString(const AFormatSettings: TFormatSettings): string; overload; inline;

begin
  Result:=RoundTripText(Self,AFormatSettings);
end;

Function TFLOATHELPER.ToString: string; overload; inline;

begin
  Result:=RoundTripText(Self,DefaultFormatSettings);
end;

{ the fewest significant digits that read back as the same value, from the Grisu core (FloatToStrF stops at
  15 digits on Win64); when a shorter form reads back, rounding to the type's guaranteed digits already gives
  it, so at most four tries. ADigits has no trailing zeros, the value is 0.ADigits * 10^ADecimalPoint; False
  for NaN and the infinities }
Class Function TFLOATHELPER.ShortestDigits(const AValue: FLOATTYPE; out ADigits: ShortString; out ADecimalPoint: Integer): Boolean;

var
  LDigits: TSysFloatDigits;
  LCount, LExponent, LClass, LTry, LMaxTry, I, LCode: Integer;
  LNegative: Boolean;
  LText: ShortString;
  LBack: FLOATTYPE;
  LBackDouble: Double;
  LMantissa: Int64;
  LScale: Integer;

const
  PowersOfTen: array[0..22] of Double = (1E0, 1E1, 1E2, 1E3, 1E4, 1E5, 1E6, 1E7, 1E8, 1E9, 1E10, 1E11, 1E12,
    1E13, 1E14, 1E15, 1E16, 1E17, 1E18, 1E19, 1E20, 1E21, 1E22);

begin
  ADigits:='';
  ADecimalPoint:=0;
  if IsNan(AValue) or IsInfinity(AValue) then
    Exit(False);
  Result:=True;
  if AValue=0 then
    begin
    ADigits:='0';
    ADecimalPoint:=1;
    Exit;
    end;
  case SizeOf(FLOATTYPE) of
    4: begin LTry:=6; LMaxTry:=9; end;
  else
    LTry:=15;
    LMaxTry:=17;
  end;
  repeat
    SysFloatDigits(AValue,LTry,LDigits,LCount,LExponent,LNegative,LClass);
    while (LCount>1) and (LDigits[LCount-1]=0) do
      Dec(LCount);
    SetLength(ADigits,LCount);
    LMantissa:=0;
    for I:=0 to LCount-1 do
      begin
      ADigits[I+1]:=AnsiChar(Ord('0')+LDigits[I]);
      LMantissa:=LMantissa*10+LDigits[I];
      end;
    ADecimalPoint:=LExponent;
    { a mantissa up to 2^53 and a power of ten up to 22 are both exact doubles, so one multiply or divide is the
      correctly rounded reading (Clinger's fast path); otherwise read the text }
    LScale:=LExponent-LCount;
    if (LCount<=16) and (LMantissa<=9007199254740992) and (LScale>=-22) and (LScale<=22) then
      begin
      if LScale>=0 then
        LBackDouble:=LMantissa*PowersOfTen[LScale]
      else
        LBackDouble:=LMantissa/PowersOfTen[-LScale];
      if LNegative then
        LBackDouble:=-LBackDouble;
      LBack:=LBackDouble;
      LCode:=0;
      end
    else
      begin
      LText:='0.'+ADigits+'E'+ShortString(IntToStr(LExponent));
      if LNegative then
        LText:='-'+LText;
      Val(LText,LBack,LCode);
      end;
    if (LCode=0) and (LBack=AValue) then
      Exit;
    Inc(LTry);
  until LTry>LMaxTry;
end;

{ the shortest text that reads back as the same value: Single(0.1) is '0.1' (Delphi: 0.100000001490116),
  0.1+0.2 is '0.30000000000000004' (Delphi: 0.3, which reads back as another number); plain digits for
  1E-4 .. 1E15, 'E' form outside, as FloatToStr }
Class Function TFLOATHELPER.RoundTripText(const AValue: FLOATTYPE; const AFormatSettings: TFormatSettings): string;

var
  LDigits: ShortString;
  LPoint, LExp: Integer;
  LText: string;

begin
  if not ShortestDigits(AValue,LDigits,LPoint) then
    Exit(FloatToStr(AValue,AFormatSettings));
  LText:=string(LDigits);
  if LDigits='0' then
    Exit('0');
  if (LPoint>15) or (LPoint<-3) then
    begin
    LExp:=LPoint-1;
    Result:=LText[1];
    if Length(LText)>1 then
      Result:=Result+AFormatSettings.DecimalSeparator+Copy(LText,2,MaxInt);
    Result:=Result+'E'+IntToStr(LExp);
    end
  else if LPoint<=0 then
    Result:='0'+AFormatSettings.DecimalSeparator+StringOfChar('0',-LPoint)+LText
  else if LPoint>=Length(LText) then
    Result:=LText+StringOfChar('0',LPoint-Length(LText))
  else
    Result:=Copy(LText,1,LPoint)+AFormatSettings.DecimalSeparator+Copy(LText,LPoint+1,MaxInt);
  if AValue<0 then
    Result:='-'+Result;
end;

{ beyond Delphi: Math's IsZero / SameValue (the same default tolerances) without the unit }
Function TFLOATHELPER.IsZero(const AEpsilon: FLOATTYPE): Boolean;

var
  LEpsilon: FLOATTYPE;

begin
  LEpsilon:=AEpsilon;
  if LEpsilon=0 then
    case SizeOf(FLOATTYPE) of
      4: LEpsilon:=1E-4;
      8: LEpsilon:=1E-12;
    else
      LEpsilon:=1E-16;
    end;
  Result:=Abs(Self)<=LEpsilon;
end;

Function TFLOATHELPER.SameValue(const AValue: FLOATTYPE; const AEpsilon: FLOATTYPE): Boolean;

var
  LEpsilon, LResolution, LSmaller: FLOATTYPE;

begin
  LEpsilon:=AEpsilon;
  if LEpsilon=0 then
    begin
    case SizeOf(FLOATTYPE) of
      4: LResolution:=1E-4;
      8: LResolution:=1E-12;
    else
      LResolution:=1E-16;
    end;
    LSmaller:=Abs(Self);
    if Abs(AValue)<LSmaller then
      LSmaller:=Abs(AValue);
    LEpsilon:=LSmaller*LResolution;
    if LEpsilon<LResolution then
      LEpsilon:=LResolution;
    end;
  if Self>AValue then
    Result:=(Self-AValue)<=LEpsilon
  else
    Result:=(AValue-Self)<=LEpsilon;
end;

{ ADecimals places, halves away from zero on the decimal value shown (the shortest text that reads back, so
  1.005 is 1.01 as a person and Excel's ROUND expect, not 1.0 from its binary 1.00499..); 2.5 is 3, -2.5 is -3;
  a negative ADecimals rounds to tens, hundreds.. }
Function TFLOATHELPER.Round(ADecimals: Integer): FLOATTYPE;

var
  LDigits: ShortString;
  LPoint, LKeep, I, LCode: Integer;
  LUp: Boolean;
  LText: ShortString;

begin
  if not ShortestDigits(Self,LDigits,LPoint) then
    Exit(Self);
  LKeep:=LPoint+ADecimals;
  if LKeep>=Length(LDigits) then
    Exit(Self);
  if LKeep<0 then
    Exit(0);
  LUp:=LDigits[LKeep+1]>='5';
  SetLength(LDigits,LKeep);
  if LUp then
    begin
    I:=LKeep;
    while (I>0) and (LDigits[I]='9') do
      begin
      LDigits[I]:='0';
      Dec(I);
      end;
    if I>0 then
      Inc(LDigits[I])
    else
      begin
      LDigits:='1'+LDigits;
      Inc(LPoint);
      end;
    end;
  if LDigits='' then
    Exit(0);
  LText:='0.'+LDigits+'E'+ShortString(IntToStr(LPoint));
  if Self<0 then
    LText:='-'+LText;
  Val(LText,Result,LCode);
end;
