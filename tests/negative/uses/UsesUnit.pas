unit UsesUnit;

{ A unit that forgets a uses entry (TEdit: Vcl.Edit) and keeps one it does
  not need (Win32.Foundation; Vcl.Grids is not reported: it has an
  initialization section). }

interface

uses
  Classes, Vcl.Grids, Win32.Foundation;

procedure MakeEdit;

implementation

procedure MakeEdit;
var
  E: TEdit;
begin
  E := TEdit.Create(nil);
  E.Free;
end;

end.