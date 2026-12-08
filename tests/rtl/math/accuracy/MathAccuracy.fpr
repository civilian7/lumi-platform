program MathAccuracy;

{ writes inputs and System.Math's results (hex bits) for check.py, which measures the error against exact or
  high-precision references (Python fractions / decimal):
    MathAccuracy <file> [baseline] [scale]
  baseline: the SSE2 code paths (SetMathCodePath(mcpBaseline)), what CPUs without FMA run
  scale:    multiplies the number of random cases (default 1)
  Each line: name, inputs, result. Random cases plus hand-picked hard ones (near multiples of pi/2, x near 1,
  results near overflow and in the subnormal range, ...). The same inputs go to the Windows CRT (ucrtbase) as
  crt.<name> lines - a second implementation to compare against, not a reference. }

{$APPTYPE CONSOLE}

{$REGION 'uses'}
uses
  System.SysUtils,
{$ifdef CROSS}
  MathCross; { System.Math built again from source at another optimization level (run_math.py) }
{$else}
  System.Math;
{$endif}
{$ENDREGION}

function CrtSin(X: Double): Double; cdecl; external 'ucrtbase.dll' name 'sin';
function CrtCos(X: Double): Double; cdecl; external 'ucrtbase.dll' name 'cos';
function CrtTan(X: Double): Double; cdecl; external 'ucrtbase.dll' name 'tan';
function CrtLog10(X: Double): Double; cdecl; external 'ucrtbase.dll' name 'log10';
function CrtLog2(X: Double): Double; cdecl; external 'ucrtbase.dll' name 'log2';
function CrtHypot(X, Y: Double): Double; cdecl; external 'ucrtbase.dll' name '_hypot';
function CrtPow(X, Y: Double): Double; cdecl; external 'ucrtbase.dll' name 'pow';

var
  Report: TextFile;
  Scale: Integer = 1;

function Hex(AValue: Double): string;
begin
  Result := IntToHex(PUInt64(@AValue)^, 16);
end;

function FromBits(ABits: UInt64): Double;
begin
  Result := PDouble(@ABits)^;
end;

{ the next double up (towards +Inf) or down, ASteps at a time }
function Step(AValue: Double; ASteps: Integer): Double;
begin
  var LBits := PInt64(@AValue)^;
  if AValue >= 0 then
    Inc(LBits, ASteps)
  else
    Dec(LBits, ASteps);
  Result := PDouble(@LBits)^;
end;

function RandomIn(ALow, AHigh: Double): Double;
begin
  Result := ALow + Random * (AHigh - ALow);
end;

{ a double with a random exponent in [ALowExponent, AHighExponent] }
function RandomScaled(ALowExponent, AHighExponent: Integer): Double;
begin
  Result := LdExp(1 + Random, ALowExponent + Random(AHighExponent - ALowExponent + 1));
end;

procedure Line(const AName: string; const AInputs: array of Double; AResult: Double);
begin
  var LText := AName;
  for var LInput in AInputs do
    LText := LText + ' ' + Hex(LInput);
  WriteLn(Report, LText, ' ', Hex(AResult));
end;

{ ---- elementary functions ---- }

procedure Trig(AValue: Double);
begin
  var LSin, LCos: Double;
  SinCos(AValue, LSin, LCos);
  Line('sin', [AValue], LSin);
  Line('cos', [AValue], LCos);
  Line('tan', [AValue], Tan(AValue));
  Line('cot', [AValue], Cotan(AValue));
  Line('crt.sin', [AValue], CrtSin(AValue));
  Line('crt.cos', [AValue], CrtCos(AValue));
  Line('crt.tan', [AValue], CrtTan(AValue));
end;

procedure Logs(AValue: Double);
begin
  Line('log10', [AValue], Log10(AValue));
  Line('log2', [AValue], Log2(AValue));
  Line('crt.log10', [AValue], CrtLog10(AValue));
  Line('crt.log2', [AValue], CrtLog2(AValue));
end;

procedure Hypots(X, Y: Double);
begin
  Line('hypot', [X, Y], Hypot(X, Y));
  Line('crt.hypot', [X, Y], CrtHypot(X, Y));
end;

procedure Pow(X, Y: Double);
begin
  Line('pow', [X, Y], Power(X, Y));
  Line('crt.pow', [X, Y], CrtPow(X, Y));
end;

procedure IntPow(X: Double; N: Integer);
begin
  Line('intpow', [X, N], IntPower(X, N));
  Line('crt.intpow', [X, N], CrtPow(X, N));
end;

procedure WriteRandom;
begin
  for var LIndex := 1 to 20000 * Scale do
  begin
    case LIndex mod 4 of
      0: Trig(RandomIn(-4, 4));
      1: Trig(RandomIn(-100, 100));
      2: Trig(RandomIn(-1E6, 1E6));
    else
      Trig(RandomScaled(-30, 60) * (1 - 2 * Random(2)));
    end;
  end;

  for var LIndex := 1 to 30000 * Scale do
    if LIndex mod 3 = 0 then
      Logs(RandomIn(0.5, 2))
    else
      Logs(RandomScaled(-1074, 1023));

  for var LIndex := 1 to 30000 * Scale do
    if LIndex mod 3 = 0 then
      Hypots(RandomScaled(-1074, 1023), RandomScaled(-1074, 1023))
    else
      Hypots(RandomIn(-1000, 1000), RandomIn(-1000, 1000));

  for var LIndex := 1 to 30000 * Scale do
    case LIndex mod 4 of
      0: Pow(RandomIn(0, 10), RandomIn(-50, 50));
      1: Pow(RandomIn(0.99, 1.01), RandomIn(-50000, 50000));
      2: Pow(RandomScaled(-300, 300), RandomIn(-1, 1));
    else
      Pow(RandomIn(1, 2), RandomIn(-1000, 1000));
    end;

  for var LIndex := 1 to 20000 * Scale do
    case LIndex mod 4 of
      0: IntPow(RandomIn(-10, 10), Random(200) - 100);
      1: IntPow(RandomIn(0.999, 1.001), Random(2000000) - 1000000);
      2: IntPow(RandomIn(1, 1.1), Random(14000) - 7000);
    else
      IntPow(RandomScaled(-60, 60), Random(40) - 20);
    end;
end;

{ ---- hand-picked hard cases ---- }

procedure WriteHard;
const
  HalfPi = 1.5707963267948966;
begin
  { near multiples of pi/2, where the reduction cancels; the range edges of both reductions }
  for var LMultiple := 1 to 3000 do
    for var LSteps := -2 to 2 do
      Trig(Step(LMultiple * HalfPi, LSteps));
  for var LMultiple in TArray<Double>.Create(1E5, 1E6, 6.5E5, 667544, 2 * 667544, 1E9, 6.8E8) do
    for var LSteps := -1 to 1 do
      Trig(Step(Round(LMultiple) * HalfPi, LSteps));
  for var LValue in TArray<Double>.Create(1647099.3291652855, 1647099.3291652858, 1.073741824E9, 0.7853981633974483,
    5E-324, 2.2250738585072014E-308, 1E-300, 1E-20, 1E-9, 1E15, 1E22, 3.0E21, 1.2345678901234567E19) do
    for var LSteps := -3 to 3 do
    begin
      Trig(Step(LValue, LSteps));
      Trig(-Step(LValue, LSteps));
    end;

  { logs: around 1, around powers of ten and two, subnormals, the extremes }
  for var LSteps := -200 to 200 do
    Logs(Step(1.0, LSteps));
  var LPower: Double := 1;
  for var LExponent := 0 to 22 do
  begin
    for var LSteps := -3 to 3 do
      Logs(Step(LPower, LSteps));
    LPower := LPower * 10;
  end;
  for var LExponent := -1074 to 1023 do
    Logs(LdExp(Double(1.5), LExponent));
  for var LValue in TArray<Double>.Create(MaxDouble, 5E-324, 1E-310, 2.2250738585072014E-308, 0.1, 0.3, 0.7071067811865476,
    1.4142135623730951) do
    for var LSteps := -3 to 3 do
      Logs(Step(LValue, LSteps));

  { hypot: one side negligible, equal sides, near overflow, subnormals }
  for var LIndex := 1 to 2000 do
  begin
    var X := RandomScaled(-100, 100);
    Hypots(X, X * LdExp(Double(1), -Random(70)));
    Hypots(X, X);
    Hypots(RandomScaled(1000, 1022), RandomScaled(1000, 1022));
    Hypots(RandomScaled(-1074, -1023), RandomScaled(-1074, -1023));
  end;

  { pow: x within a few ulps of 1 with huge y, results near overflow and underflow (into subnormals), exact cases }
  for var LSteps := -50 to 50 do
    for var Y in TArray<Double>.Create(1E10, -1E10, 1E15, 3.5E12, 0.5, 123.456) do
      Pow(Step(1.0, LSteps), Y);
  for var LIndex := 1 to 3000 do
  begin
    Pow(2, RandomIn(1023, 1024));
    Pow(2, -RandomIn(1022, 1075));
    Pow(10, RandomIn(307, 308.25));
    Pow(10, -RandomIn(307, 323.5));
    Pow(RandomIn(1, 1.0001), RandomIn(1E6, 7E6));
  end;
  for var LBase in TArray<Double>.Create(4, 9, 16, 0.25, 1E10, 2) do
    for var Y in TArray<Double>.Create(0.5, 1.5, -0.5, 2.5, 0.25) do
      Pow(LBase, Y);

  { IntPower: near 1 with huge n, overflow and subnormal edges }
  for var LSteps := -20 to 20 do
    for var N in TArray<Integer>.Create(1000000, -1000000, 100000000, 2147483647, -2147483647) do
      IntPow(Step(1.0, LSteps), N);
  for var N := -330 to 310 do
    IntPow(10, N);
  for var N := -1080 to 1030 do
    IntPow(2, N);
  for var LIndex := 1 to 2000 do
    IntPow(RandomIn(1.5, 2), -Random(1800) - 1);
end;

{ ---- statistics: arrays with their results; check.py computes the exact sums ---- }

procedure WriteStatistics;
begin
  for var LIndex := 1 to 300 * Scale do
  begin
    var LData: TArray<Double>;
    SetLength(LData, 1 + Random(3000));
    var LOffset := 0.0;
    case LIndex mod 4 of
      1: LOffset := 1E9;   { large mean: the naive formulas lose everything }
      2: LOffset := -1E15;
    end;
    for var LItem := 0 to High(LData) do
      if LIndex mod 4 = 3 then
        LData[LItem] := RandomScaled(-60, 60) * (1 - 2 * Random(2)) { wide range, cancelling }
      else
        LData[LItem] := LOffset + RandomIn(-1, 1);

    var LText := 'data';
    for var LItem in LData do
      LText := LText + ' ' + Hex(LItem);
    WriteLn(Report, LText);

    var LMean, LStdDev: Double;
    MeanAndStdDev(LData, LMean, LStdDev);
    WriteLn(Report, 'stats ', Hex(Sum(LData)), ' ', Hex(SumOfSquares(LData)), ' ', Hex(Mean(LData)), ' ',
      Hex(Variance(LData)), ' ', Hex(StdDev(LData)), ' ', Hex(PopnVariance(LData)), ' ', Hex(PopnStdDev(LData)), ' ',
      Hex(LMean), ' ', Hex(LStdDev), ' ', Hex(Norm(LData)));
  end;
end;

{ ---- finance ---- }

function RandomRate: Double;
begin
  case Random(5) of
    0: Result := RandomIn(0.001, 0.25) / 12; { monthly }
    1: Result := RandomIn(0.001, 0.25);      { yearly }
    2: Result := RandomIn(1E-9, 1E-5);       { tiny }
    3: Result := RandomIn(-0.05, -1E-4);     { negative }
  else
    Result := Round(RandomIn(1, 200)) / 1000; { round percentages: 0.1% .. 20% }
  end;
end;

function RandomAmount: Double;
begin
  Result := Round(RandomIn(-1E7, 1E7) * 100) / 100;
end;

procedure WriteFinance;
begin
  for var LIndex := 1 to 6000 * Scale do
  begin
    var LRate := RandomRate;
    var LPeriods := 1 + Random(480);
    var LPresent := RandomAmount;
    var LFuture := 0.0;
    if Random(3) = 0 then
      LFuture := RandomAmount;
    var LPayment := RandomAmount / 100;
    var LTime := TPaymentTime(Random(2));
    var LPeriod := 1 + Random(LPeriods);
    var LInputs := TArray<Double>.Create(LRate, LPeriods, LPresent, LFuture, LPayment, Ord(LTime), LPeriod);
    Line('fv', LInputs, FutureValue(LRate, LPeriods, LPayment, LPresent, LTime));
    Line('pv', LInputs, PresentValue(LRate, LPeriods, LPayment, LFuture, LTime));
    Line('pmt', LInputs, Payment(LRate, LPeriods, LPresent, LFuture, LTime));
    Line('ipmt', LInputs, InterestPayment(LRate, LPeriod, LPeriods, LPresent, LFuture, LTime));
    Line('ppmt', LInputs, PeriodPayment(LRate, LPeriod, LPeriods, LPresent, LFuture, LTime));
  end;

  for var LIndex := 1 to 2000 * Scale do
  begin
    var LCost := Round(RandomIn(100, 1E7));
    var LSalvage := Round(LCost * RandomIn(0, 0.3));
    var LLife := 1 + Random(40);
    var LPeriod := 1 + Random(LLife);
    var LInputs := TArray<Double>.Create(LCost, LSalvage, LLife, LPeriod);
    Line('sln', LInputs, SLNDepreciation(LCost, LSalvage, LLife));
    Line('syd', LInputs, SYDDepreciation(LCost, LSalvage, LLife, LPeriod));
    Line('ddb', LInputs, DoubleDecliningBalance(LCost, LSalvage, LLife, LPeriod));
  end;

  { NPV and IRR: an investment, then returns }
  for var LIndex := 1 to 1000 * Scale do
  begin
    var LFlows: TArray<Double>;
    SetLength(LFlows, 2 + Random(60));
    LFlows[0] := -Round(RandomIn(1000, 1E7));
    for var LItem := 1 to High(LFlows) do
      LFlows[LItem] := Round(-LFlows[0] * RandomIn(-0.05, 0.4)) / Length(LFlows) * 2;
    var LText := 'flows';
    for var LFlow in LFlows do
      LText := LText + ' ' + Hex(LFlow);
    WriteLn(Report, LText);
    var LRate := RandomRate;
    if LRate <= -1 then
      LRate := 0.05;
    WriteLn(Report, 'npv ', Hex(LRate), ' ', Hex(NetPresentValue(LRate, LFlows, ptEndOfPeriod)), ' ',
      Hex(NetPresentValue(LRate, LFlows, ptStartOfPeriod)));
    { the result first: Write puts out each argument as it goes }
    var LIrr: string;
    try
      LIrr := Hex(InternalRateOfReturn(0.1, LFlows));
    except
      on E: EInvalidArgument do
        LIrr := 'none';
    end;
    WriteLn(Report, 'irr ', LIrr);
  end;
end;

begin
  if ParamCount < 1 then
  begin
    WriteLn('MathAccuracy <file> [baseline] [scale]');
    Halt(2);
  end;
  for var LIndex := 2 to ParamCount do
    if ParamStr(LIndex) = 'baseline' then
      SetMathCodePath(mcpBaseline)
    else
      Scale := StrToInt(ParamStr(LIndex));

  RandSeed := 20261208;
  AssignFile(Report, ParamStr(1));
  Rewrite(Report);
  if GetMathCodePath = mcpBaseline then
    WriteLn(Report, '# path baseline')
  else
    WriteLn(Report, '# path best');
  WriteRandom;
  WriteHard;
  WriteStatistics;
  WriteFinance;
  CloseFile(Report);
  WriteLn(ParamStr(1), ' written');
end.
