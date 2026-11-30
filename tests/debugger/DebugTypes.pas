unit DebugTypes;

{ variables of each kind for the debugger's locals and evaluation (tests\debugger\session.py) }

interface

type
  TColorKind = (ckRed, ckGreen, ckBlue);
  TPoint2 = record
    X, Y: Integer;
  end;
  TBox = class
    Width: Integer;
    Title: string;
  end;

var
  Counter: Integer = 41;

procedure ShowTypes;

implementation

procedure ShowTypes;
var
  Count: Integer;
  Ratio: Double;
  Flag: Boolean;
  Name: string;
  Kind: TColorKind;
  Point: TPoint2;
  Box: TBox;
  Numbers: array[0..2] of Integer;
  Letter: Char;
begin
  Count := 3;
  Ratio := 1.5;
  Flag := True;
  Name := 'Seoul';
  Kind := ckGreen;
  Point.X := 10;
  Point.Y := 20;
  Box := TBox.Create;
  Box.Width := 7;
  Box.Title := 'box';
  Numbers[0] := 1;
  Numbers[1] := 2;
  Numbers[2] := 3;
  Letter := 'L';
  Inc(Counter);
  Box.Free;
end;

end.
