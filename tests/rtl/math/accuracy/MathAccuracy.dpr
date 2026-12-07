program MathAccuracy;

{ writes random inputs and System.Math's results (hex bits) to accuracy.txt; check.py measures the error in ulps
  against decimal references:
    MathAccuracy && python check.py accuracy.txt }

{$APPTYPE CONSOLE}

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Math;
{$ENDREGION}

var
  Report: TextFile;

function Hex(AValue: Double): string;
begin
  Result := IntToHex(PUInt64(@AValue)^, 16);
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

procedure Line(const AName: string; A, AResult: Double); overload;
begin
  WriteLn(Report, AName, ' ', Hex(A), ' ', Hex(AResult));
end;

procedure Line(const AName: string; A, B, AResult: Double); overload;
begin
  WriteLn(Report, AName, ' ', Hex(A), ' ', Hex(B), ' ', Hex(AResult));
end;

procedure WriteTrig;
begin
  for var LIndex := 1 to 20000 do
  begin
    var LValue: Double;
    case LIndex mod 4 of
      0: LValue := RandomIn(-4, 4);
      1: LValue := RandomIn(-100, 100);
      2: LValue := RandomIn(-1E6, 1E6);
    else
      LValue := RandomScaled(-30, 60) * (1 - 2 * Random(2));
    end;

    var LSin, LCos: Double;
    SinCos(LValue, LSin, LCos);
    Line('sin', LValue, LSin);
    Line('cos', LValue, LCos);
    Line('tan', LValue, Tan(LValue));
    Line('cot', LValue, Cotan(LValue));
  end;
end;

procedure WriteLogs;
begin
  for var LIndex := 1 to 30000 do
  begin
    var LValue: Double;
    if LIndex mod 3 = 0 then
      LValue := RandomIn(0.5, 2)
    else
      LValue := RandomScaled(-1074, 1023);
    Line('log10', LValue, Log10(LValue));
    Line('log2', LValue, Log2(LValue));
  end;
end;

procedure WriteHypot;
begin
  for var LIndex := 1 to 30000 do
  begin
    var X, Y: Double;
    if LIndex mod 3 = 0 then
    begin
      X := RandomScaled(-1074, 1023);
      Y := RandomScaled(-1074, 1023);
    end
    else
    begin
      X := RandomIn(-1000, 1000);
      Y := RandomIn(-1000, 1000);
    end;
    Line('hypot', X, Y, Hypot(X, Y));
  end;
end;

procedure WritePower;
begin
  for var LIndex := 1 to 30000 do
  begin
    var X, Y: Double;
    case LIndex mod 4 of
      0:
        begin
          X := RandomIn(0, 10);
          Y := RandomIn(-50, 50);
        end;
      1:
        begin
          X := RandomIn(0.99, 1.01);
          Y := RandomIn(-50000, 50000);
        end;
      2:
        begin
          X := RandomScaled(-300, 300);
          Y := RandomIn(-1, 1);
        end;
    else
      X := RandomIn(1, 2);
      Y := RandomIn(-1000, 1000);
    end;
    Line('pow', X, Y, Power(X, Y));
  end;
end;

begin
  RandSeed := 20261208;
  AssignFile(Report, 'accuracy.txt');
  Rewrite(Report);
  WriteTrig;
  WriteLogs;
  WriteHypot;
  WritePower;
  CloseFile(Report);
  WriteLn('accuracy.txt written');
end.
