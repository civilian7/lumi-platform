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
{ the debugger's calls: a fifth argument on the stack; a call that raises }
function WeightedSum(A, B, C, D, E: Integer): Integer;
function Failing(ACode: Integer): Integer;
{ a call that takes long (the call's time limit) }
function Slow(AMilliseconds: Integer): Integer;

implementation

uses
  Classes, Variants, SysUtils;

function WeightedSum(A, B, C, D, E: Integer): Integer;
begin
  Result := A + 2 * B + 3 * C + 4 * D + 5 * E;
end;

function Failing(ACode: Integer): Integer;
begin
  if ACode <> 0 then
    raise EConvertError.CreateFmt('code %d', [ACode]);
  Result := 0;
end;

function Slow(AMilliseconds: Integer): Integer;
begin
  Sleep(AMilliseconds);
  Result := AMilliseconds;
end;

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
  List: array of Integer;
  When: TDateTime;
  { the visualizers' }
  Strings: TStringList;
  Items: TList;
  Owner: TComponent;
  Value, Text, Nothing_: Variant;
begin
  TThread.NameThreadForDebugging('types');
  Strings := TStringList.Create;
  Strings.Add('alpha');
  Strings.Add('beta');
  Items := TList.Create;
  Items.Add(nil);
  Owner := TComponent.Create(nil);
  Owner.Name := 'Main';
  Value := 42;
  Text := 'hi';
  Nothing_ := Null;
  When := 45351.5;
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
  SetLength(List, 2);
  List[0] := 5;
  List[1] := 6;
  Inc(Counter);
  Counter := Counter + Failing(0) + Slow(0) + WeightedSum(0, 0, 0, 0, 0);
  Box.Free;
  Strings.Free;
  Items.Free;
  Owner.Free;
end;

end.
