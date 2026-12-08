program MathCheck;

{ System.Math against reference values (Python math, Excel's examples): every check prints ok or FAIL, exit
  code 1 on a failure }

{$APPTYPE CONSOLE}

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math;
{$ENDREGION}

var
  Failures: Integer = 0;

procedure Check(const ALabel, AActual, AExpected: string);
begin
  if AActual = AExpected then
    WriteLn('ok   ', ALabel)
  else
  begin
    WriteLn('FAIL ', ALabel, ': got [', AActual, '] expected [', AExpected, ']');
    Inc(Failures);
  end;
end;

function F(AValue: Double): string;
begin
  Result := AValue.ToString(TFormatSettings.Invariant);
end;

function Bits(AValue: Double): string;
begin
  Result := IntToHex(PInt64(@AValue)^, 16);
end;

function Money(AValue: Double): string;
begin
  Result := FormatFloat('0.00', AValue, TFormatSettings.Invariant);
end;

function Raises(AProc: TProc): string;
begin
  try
    AProc();
    Result := 'none';
  except
    on E: Exception do
      Result := E.ClassName;
  end;
end;

var
  LWord, LRemainder: Word;
  LQuotient64, LRemainder64: Int64;
  LMask: TArithmeticExceptionMask;
  LZero, LValue: Double;
  I, LRandom: Integer;
  LInRange: Boolean;

begin
  FormatSettings := TFormatSettings.Invariant;

  { ArcTan2: C99 rules }
  LZero := 0;
  LZero := -LZero;
  Check('negative zero', Bits(LZero), '8000000000000000');
  Check('atan2 -0,-1', F(ArcTan2(LZero, -1)) + ' ' + F(ArcTan2(-0.0, -1)), '-3.141592653589793 -3.141592653589793');
  Check('atan2 +0,-1', F(ArcTan2(0.0, -1)), '3.141592653589793');
  Check('atan2 -0,+1', Bits(ArcTan2(LZero, 1)) + ' ' + Bits(ArcTan2(-0.0, 1)) + ' ' + Bits(ArcTan2(0.0, 1)), '8000000000000000 8000000000000000 0000000000000000');
  Check('atan2 inf', F(ArcTan2(Infinity, Infinity)) + ' ' + F(ArcTan2(NegInfinity, NegInfinity)) + ' ' + F(ArcTan2(1, NegInfinity)) + ' ' + F(ArcTan2(NegInfinity, 5)),
    '0.7853981633974483 -2.356194490192345 3.141592653589793 -1.5707963267948966');
  Check('atan2 plain', F(ArcTan2(1, 1)) + ' ' + F(ArcTan2(1, 0)) + ' ' + F(ArcTan2(-1, -1)) + ' ' + BoolToStr(IsNan(ArcTan2(NaN, 1)), True),
    '0.7853981633974483 1.5707963267948966 -2.356194490192345 True');

  { Floor / Ceil past Integer: ERangeError }
  Check('floor', IntToStr(Floor(-2.5)) + ' ' + IntToStr(Ceil(-2.5)) + ' ' + IntToStr(Floor(2.0)) + ' ' + IntToStr(Ceil(2.0000001)) + ' ' + IntToStr(Floor64(3E9)) + ' ' + IntToStr(Ceil64(-3E9 - 0.5)),
    '-3 -2 2 3 3000000000 -3000000000');
  Check('floor range', Raises(procedure begin Floor(3E9); end) + ' ' + Raises(procedure begin Ceil(-3E9); end) + ' ' + Raises(procedure begin Floor(NaN); end) + ' ' +
    Raises(procedure begin Floor64(1E19); end), 'ERangeError ERangeError ERangeError ERangeError');

  { IntPower / Power }
  Check('intpower exact', BoolToStr(IntPower(10, -2) = 0.01, True) + ' ' + BoolToStr(IntPower(10, -3) = 0.001, True) + ' ' + F(IntPower(2, 10)) + ' ' + F(IntPower(-2, 3)), 'True True 1024 -8');
  Check('compound', F(IntPower(1.0045, 360)) + ' ' + F(Power(1.0045, 360)) + ' ' + F(IntPower(1.01, 120)), '5.034760199013601 5.034760199013601 3.3003868945736685');
  { subnormals by their bits: ToString of a subnormal waits for the toolchain's Val (docs\compiler-backlog.md) }
  Check('intpower range', Bits(IntPower(2, -1074)) + ' ' + F(IntPower(10, 400)) + ' ' + F(IntPower(10, -400)) + ' ' + Bits(IntPower(0.5, 1023)) + ' ' + Bits(IntPower(2, -1023)),
    '0000000000000001 +Inf 0 0008000000000000 0008000000000000');
  Check('power negative', BoolToStr(IsNan(Power(-8, 1 / 3)), True) + ' ' + F(Power(-2, 3)) + ' ' + F(Power(4, 0.5)), 'True -8 2');

  { DivMod }
  DivMod(Cardinal(70000), 3, LWord, LRemainder);
  Check('divmod word', IntToStr(LWord) + ' ' + IntToStr(LRemainder) + ' ' + Raises(procedure var Q, R: Word; begin DivMod(Cardinal(300000), 2, Q, R); end), '23333 1 EIntOverflow');
  DivMod(Int64(-7), 2, LQuotient64, LRemainder64);
  Check('divmod int64', IntToStr(LQuotient64) + ' ' + IntToStr(LRemainder64), '-3 -1');

  { Min / Max: Delphi's NaN and -0 }
  Check('min nan', BoolToStr(IsNan(Min(NaN, 1.0)), True) + BoolToStr(IsNan(Min(1.0, NaN)), True) + BoolToStr(IsNan(Max(NaN, 1.0)), True), 'TrueTrueTrue');
  LValue := Min(0.0, -0.0);
  Check('min -0', BoolToStr(PInt64(@LValue)^ < 0, True), 'True');
  LValue := Max(-0.0, 0.0);
  Check('max +0', BoolToStr(PInt64(@LValue)^ = 0, True), 'True');

  { CompareValue: SameValue's tolerance }
  Check('comparevalue', IntToStr(CompareValue(0.1 + 0.2, 0.3)) + ' ' + IntToStr(CompareValue(1.0, 2.0)) + ' ' + IntToStr(CompareValue(1.0, 1.5, 0.6)), '0 -1 0');

  { RandomRange past MaxInt }
  LInRange := True;
  for I := 1 to 10000 do
  begin
    LRandom := RandomRange(-2000000000, 2000000000);
    if (LRandom < -2000000000) or (LRandom >= 2000000000) then
      LInRange := False;
  end;
  Check('randomrange wide', BoolToStr(LInRange, True), 'True');

  { RoundTo on the shown decimal value }
  Check('roundto', F(RoundTo(1.005, -2)) + ' ' + F(RoundTo(2.675, -2)) + ' ' + F(RoundTo(2.5, 0)) + ' ' + F(RoundTo(2.5, 0, drHalfEven)) + ' ' + F(RoundTo(1234.5, 2)) + ' ' +
    F(SimpleRoundTo(-1.005)) + ' ' + F(RoundToExact(1.005, -2)), '1.01 2.68 3 2 1200 -1.01 1');

  { Hypot, Poly }
  Check('hypot3', F(Hypot(3, 4, 12)) + ' ' + F(Hypot(1E300, 1E300, 1E300)) + ' ' + F(Hypot(Infinity, NaN, 1)), '13 1.7320508075688774E300 +Inf');
  Check('poly', F(Poly(2, [1.0, 2, 3])) + ' ' + F(Poly(0.5, [Double(1)])) + ' ' + F(Poly(3, [])), '17 1 0');

  { stage 2 kernels: SSE SinCos/Tan, exact Log10/Log2 at powers, Hypot scaling, fdlibm Power }
  Check('log exact', F(Log10(1000)) + ' ' + F(Log10(1E15)) + ' ' + F(Log10(1E22)) + ' ' + F(Log2(1024)) + ' ' + F(Log2(0.125)) + ' ' +
    F(Log10(2)) + ' ' + F(Log2(10)), '3 15 22 10 -3 0.3010299956639812 3.321928094887362');
  Check('log edges', F(Log10(0)) + ' ' + BoolToStr(IsNan(Log10(-1)), True) + ' ' + F(Log2(Infinity)) + ' ' + F(Log2(5E-324)), '-Inf True +Inf -1074');
  Check('hypot', F(Hypot(3, 4)) + ' ' + F(Hypot(1E300, 1E300)) + ' ' + F(Hypot(Infinity, NaN)) + ' ' + F(Hypot(NaN, Infinity)) + ' ' +
    BoolToStr(IsNan(Hypot(NaN, 1)), True) + ' ' + F(Hypot(0, 0)), '5 1.4142135623730952E300 +Inf +Inf True 0');
  Check('tan', F(Tan(Pi / 4)) + ' ' + F(Cotan(1)) + ' ' + F(Tan(1E6)) + ' ' + Bits(Tan(-0.0)), '0.9999999999999999 0.6420926159343308 -0.373624453987599 8000000000000000');
  var LSame := True;
  for var LArgument in TArray<Double>.Create(0.5, 2, -3, 100, 1E6, 1E9, 1E15, 1E22) do
  begin
    var LSin, LCos: Double;
    SinCos(LArgument, LSin, LCos);
    LSame := LSame and (LSin = Sin(LArgument)) and (LCos = Cos(LArgument));
  end;
  Check('sincos = sin, cos', BoolToStr(LSame, True), 'True');
  Check('power', F(Power(2, 0.5)) + ' ' + F(Power(1.0045, 360.5)) + ' ' + F(Power(10, 400.5)) + ' ' + F(Power(10, -400.5)) + ' ' + F(Power(0, -1.5)),
    '1.4142135623730951 5.046075693818766 +Inf 0 +Inf');
  Check('bit tests', BoolToStr(IsNan(NaN), True) + BoolToStr(IsInfinite(NegInfinity), True) + BoolToStr(IsNan(Infinity), True) +
    BoolToStr(SameValue(0.1 + 0.2, 0.3), True) + BoolToStr(SameValue(1.0, 1.0001), True) + BoolToStr(IsZero(1E-13), True), 'TrueTrueFalseTrueFalseTrue');

  { finance: Excel's documented examples }
  Check('SLN SYD', Money(SLNDepreciation(30000, 7500, 10)) + ' ' + Money(SYDDepreciation(30000, 7500, 10, 1)) + ' ' + Money(SYDDepreciation(30000, 7500, 10, 10)), '2250.00 4090.91 409.09');
  Check('DDB', Money(DoubleDecliningBalance(2400, 300, 10, 1)) + ' ' + Money(DoubleDecliningBalance(2400, 300, 10, 2)) + ' ' + Money(DoubleDecliningBalance(2400, 300, 10, 10)),
    '480.00 384.00 22.12');
  Check('NPV', Money(NetPresentValue(0.1, [-10000, 3000, 4200, 6800], ptEndOfPeriod)), '1188.44');
  Check('IRR', FormatFloat('0.000000', InternalRateOfReturn(0.1, [-70000, 12000, 15000, 18000, 21000, 26000])) + ' ' +
    FormatFloat('0.000000', InternalRateOfReturn(0.1, [-70000, 12000, 15000, 18000, 21000])), '0.086631 -0.021245');
  Check('IPMT PPMT', Money(InterestPayment(0.1 / 12, 1, 36, 8000, 0, ptEndOfPeriod)) + ' ' + Money(InterestPayment(0.1, 3, 3, 8000, 0, ptEndOfPeriod)) + ' ' +
    Money(PeriodPayment(0.1 / 12, 1, 24, 2000, 0, ptEndOfPeriod)) + ' ' + Money(PeriodPayment(0.08, 10, 10, 200000, 0, ptEndOfPeriod)), '-66.67 -292.45 -75.62 -27598.05');
  Check('PMT', Money(Payment(0.08 / 12, 10, 10000, 0, ptEndOfPeriod)) + ' ' + Money(Payment(0.08 / 12, 10, 10000, 0, ptStartOfPeriod)), '-1037.03 -1030.16');
  Check('rate check', Raises(procedure begin NetPresentValue(-1, [1.0], ptEndOfPeriod); end) + ' ' + Raises(procedure begin InternalRateOfReturn(0.1, [100.0, 100]); end),
    'EInvalidArgument EInvalidArgument');

  { SSE exception flags: ClearExceptions clears MXCSR }
  LMask := SetSSEExceptionMask(exAllArithmeticExceptions);
  ClearSSEExceptions(False);
  LZero := 0;
  LValue := 1 / LZero;
  Check('sse flag set', BoolToStr(exZeroDivide in GetSSEExceptions, True), 'True');
  ClearExceptions(False);
  Check('sse flag cleared', BoolToStr(GetSSEExceptions = [], True), 'True');
  SetSSEExceptionMask(LMask);

  if Failures > 0 then
  begin
    WriteLn(Failures, ' FAILED');
    Halt(1);
  end;
  WriteLn('MATH OK');
end.
