unit UI.Reg;

{ Design-time registration of the platform's components, like Delphi's
  Vcl.Reg. Lives in the design-time package dclui, never in an application:
  a design host (the IDE, lumidesign) loads the package and calls Register
  through the package's REGPROCS table. }

interface

procedure Register;

implementation

uses
  Classes, UI.Forms, SCLabels, SCEdit, SCButtons, SCGrid, Data.Window;

procedure Register;
begin
  RegisterComponents('Standard', [TLabel, TButton, TEdit, TTitleBar]);
  RegisterComponents('Data', [TGrid, TDataWindow]);
end;

end.
