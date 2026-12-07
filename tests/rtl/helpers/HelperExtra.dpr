program HelperExtra;

{ the helper members beyond Delphi: every check prints ok or FAIL, exit code 1 on a failure }

{$APPTYPE CONSOLE}

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Character;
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

{ a one-character literal is a Char; the string helper needs a string }
function S(const AValue: string): string;
begin
  Result := AValue;
end;

function B(AValue: Boolean): string;
begin
  if AValue then
    Result := 'T'
  else
    Result := 'F';
end;

function Arr(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems) + '#' + IntToStr(Length(AItems));
end;

var
  LInt: Integer;
  LInt64: Int64;
  LDouble: Double;
  LText: string;
  LSettings: TFormatSettings;

begin
  FormatSettings := TFormatSettings.Invariant;

  { 1. round-trip float text }
  Check('single 0.1', Single(0.1).ToString, '0.1');
  Check('double 0.1', Double(0.1).ToString, '0.1');
  Check('double 1/3', Double(1 / 3).ToString, '0.3333333333333333');
  Check('double 0.1+0.2', Double(0.1 + 0.2).ToString, '0.30000000000000004');
  Check('double 1.5', Double(1.5).ToString, '1.5');
  Check('double 1E20', Double(1E20).ToString, '1E20');
  Check('double -0', Double(-0.0).ToString, '0');
  Check('single 3.4E38', Single.MaxValue.ToString, '3.4028235E38');
  Check('double max', Double.MaxValue.ToString, '1.7976931348623157E308');
  Check('double nan', Double.NaN.ToString, 'Nan');
  LDouble := 123456.789;
  Check('class form', Double.ToString(LDouble), '123456.789');
  Check('round trip', B(StrToFloat(Double(1 / 7).ToString) = 1 / 7), 'T');
  Check('small/large', Double(0.0001).ToString + ' ' + Double(0.00001).ToString + ' ' + Double(1E15).ToString + ' ' + Double(1E16).ToString + ' ' +
    Double(-123.456).ToString + ' ' + Double(1.5E-300).ToString + ' ' + Single(16777216).ToString, '0.0001 1E-5 1E15 1E16 -123.456 1.5E-300 16777216');
  LSettings := TFormatSettings.Invariant;
  LSettings.DecimalSeparator := ',';
  Check('separator', Double(1.5).ToString(LSettings), '1,5');

  { 2. defaults on failure }
  Check('ToInteger def', IntToStr('12a'.ToInteger(-1)) + ' ' + IntToStr('42'.ToInteger(-1)), '-1 42');
  Check('ToInt64 def', IntToStr(S('x').ToInt64(7)) + ' ' + IntToStr('9000000000'.ToInt64(7)), '7 9000000000');
  Check('ToDouble def', FloatToStr('abc'.ToDouble(2.5)) + ' ' + FloatToStr('1.25'.ToDouble(0)), '2.5 1.25');
  LText := B('77'.TryToInteger(LInt));
  LText := LText + IntToStr(LInt);
  Check('TryToInteger', LText + B('7x'.TryToInteger(LInt)), 'T77F');
  LText := B('-5'.TryToInt64(LInt64));
  Check('TryToInt64', LText + IntToStr(LInt64), 'T-5');
  LText := B('0.5'.TryToDouble(LDouble));
  LText := LText + FloatToStr(LDouble);
  Check('TryToDouble', LText + B(''.TryToDouble(LDouble)), 'T0.5F');

  { 3. case-insensitive search }
  Check('IndexOf ic', IntToStr('Hello World'.IndexOf('WORLD', True)) + ' ' + IntToStr('Hello World'.IndexOf('WORLD', False)), '6 -1');
  Check('IndexOf ic unicode', IntToStr('Straße ÄÖÜ'.IndexOf('äöü', True)), '7');
  Check('LastIndexOf ic', IntToStr('abcABC'.LastIndexOf('abc', True)) + ' ' + IntToStr('abcABC'.LastIndexOf('abc', False)), '3 0');
  Check('Contains ic', B('Hello'.Contains('ELL', True)) + B('ÄBC'.Contains('äb', True)) + B('ÄBC'.Contains('äb')) + B('abc'.Contains('x', True)), 'TTFF');
  Check('EqualsText', B('Hello'.EqualsText('HELLO')) + B('Äpfel'.EqualsText('äPFEL')) + B(S('a').EqualsText('ab')), 'TTF');

  { 4. convenience }
  Check('Left/Right', 'hello'.Left(2) + '|' + 'hello'.Right(3) + '|' + 'hi'.Left(9) + '|' + 'hi'.Right(9) + '|' + 'hi'.Left(-1) + '|' + 'hi'.Right(0) + '|', 'he|llo|hi|hi|||');
  Check('Replicate', 'ab'.Replicate(3) + '|' + S('x').Replicate(0) + '|' + ''.Replicate(5) + '|', 'ababab|||');
  Check('SplitLines', Arr('a'#13#10'b'#10'c'#13'd'.SplitLines) + ' ' + Arr('a'#10.SplitLines) + ' ' + Arr(''.SplitLines) + ' ' +
    Arr(#10#10.SplitLines) + ' ' + Arr('x'#13#10#13#10'y'.SplitLines), 'a|b|c|d#4 a#1 #0 |#2 x||y#3');
  Check('IsOneOf', B(S('b').IsOneOf(['a', 'b'])) + B(S('B').IsOneOf(['a', 'b'])) + B(S('B').IsOneOf(['a', 'b'], True)) + B(S('z').IsOneOf([])), 'TFTF');
  Check('Truncate', 'Hello world'.Truncate(8) + '|' + 'Hello'.Truncate(5) + '|' + 'Hello world'.Truncate(8, '...') + '|' + 'Hello'.Truncate(1) + '|' + 'Hello'.Truncate(0) + '|',
    'Hello w' + #$2026 + '|Hello|Hello...|H||');
  LText := 'ab' + Char.ConvertFromUtf32($1F600) + 'cd';
  Check('Truncate pair', IntToStr(LText.Truncate(4).Length), '3');
  Check('IsAscii', B('abc'.IsAscii) + B('abç'.IsAscii) + B(''.IsAscii), 'TFT');
  Check('ToUpper unicode', 'straße äöü'.ToUpper, 'STRASSE ÄÖÜ'.Replace('SS', 'ß'));

  { 5. ordinals and floats }
  Check('Clamp', IntToStr(Integer(15).Clamp(0, 10)) + ' ' + IntToStr(Integer(-3).Clamp(0, 10)) + ' ' + IntToStr(Integer(5).Clamp(0, 10)) + ' ' +
    IntToStr(Byte(200).Clamp(10, 100)) + ' ' + IntToStr(Int64(-9).Clamp(-5, 5)), '10 0 5 100 -5');
  Check('InRange', B(Integer(5).InRange(1, 5)) + B(Integer(6).InRange(1, 5)) + B(Word(0).InRange(0, 0)), 'TFT');
  Check('IsEven/IsOdd', B(Integer(4).IsEven) + B(Integer(-3).IsOdd) + B(Int64(7).IsEven) + B(Byte(0).IsEven), 'TTFT');
  Check('IsZero', B(Double(1E-13).IsZero) + B(Double(1E-11).IsZero) + B(Double(0.001).IsZero(0.01)) + B(Single(1E-5).IsZero), 'TFTT');
  Check('SameValue', B(Double(0.1 + 0.2).SameValue(0.3)) + B(Double(1).SameValue(1.1)) + B(Double(1).SameValue(1.05, 0.1)) + B(Double.NaN.SameValue(1)), 'TFTF');
  Check('Round', FloatToStr(Double(1.235).Round(2)) + ' ' + FloatToStr(Double(2.5).Round) + ' ' + FloatToStr(Double(-2.5).Round) + ' ' +
    FloatToStr(Double(1.005).Round(2)) + ' ' + FloatToStr(Double(0.125).Round(2)) + ' ' + FloatToStr(Double(1234.5).Round(-2)) + ' ' +
    FloatToStr(Double(3.14159).Round(3)) + ' ' + Single(2.675).Round(2).ToString + ' ' + FloatToStr(Double(0.5).Round) + ' ' + FloatToStr(Double(9.995).Round(2)) + ' ' + FloatToStr(Double(0.004).Round(2)) + ' ' + FloatToStr(Double(-1.005).Round(2)), '1.24 3 -3 1.01 0.13 1200 3.142 2.68 1 10 0 -1.01');

  { 6. char }
  Check('Char IsAscii', B(Char('a').IsAscii) + B(Char('é').IsAscii) + B(Char(#127).IsAscii), 'TFT');
  Check('Char IsHexDigit', B(Char('0').IsHexDigit) + B(Char('f').IsHexDigit) + B(Char('F').IsHexDigit) + B(Char('g').IsHexDigit) + B(Char('٣').IsHexDigit), 'TTTFF');

  if Failures > 0 then
  begin
    WriteLn(Failures, ' FAILED');
    Halt(1);
  end;
  WriteLn('HELPERS OK');
end.
