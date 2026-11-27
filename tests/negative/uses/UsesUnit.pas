unit UsesUnit;

{ A unit that forgets a uses entry (TEdit: UI.StdCtrls) and keeps one it does
  not need (Win32.Foundation; UI.Grids is not reported: it has an
  initialization section). }

interface

uses
  Classes, UI.Grids, Win32.Foundation;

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