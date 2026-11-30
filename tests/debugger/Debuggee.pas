program Debuggee;

{$APPTYPE CONSOLE}

uses
  SysUtils;

function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;

var
  Total: Integer;

begin
  Total := 1;
  Total := Twice(Total);
  Total := Total + 5;
  WriteLn(Total);
  ExitCode := Total;
end.
