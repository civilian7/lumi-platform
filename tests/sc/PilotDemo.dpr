program PilotDemo;

{ Port pilot P1: SC controls (TBevel, TShape) on a platform form next to a
  platform TButton. Built with the SC port profile (Vcl.WinControls / Vcl.WinForms
  aliased to the SC adapters).

  PilotDemo            shows the form
  PilotDemo <file.bmp> shows it, paints it into the file and quits }

uses
  SysUtils, Classes, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Buttons, Vcl.Base.Controls, Vcl.Graphics,
  Vcl.Controls, Vcl.Bevel, Vcl.Shape;

var
  Form: TWinForm;

procedure Build;
begin
  Form := TWinForm.Create(Application);
  Form.Caption := 'SC port pilot';
  Form.SetBounds(100, 100, 420, 260);

  var Bevel := TBevel.Create(Form);
  Bevel.Parent := Form;
  Bevel.SetBounds(16, 16, 380, 180);

  var Shapes: array[0..2] of TShapeKind := [sckRoundRect, sckEllipse, sckTriangle];
  for var Index := 0 to High(Shapes) do
  begin
    var Shape := TShape.Create(Form);
    Shape.Parent := Form;
    Shape.Shape := Shapes[Index];
    Shape.SetBounds(40 + Index * 120, 40, 90, 90);
  end;

  var Button := TButton.Create(Form);
  Button.Parent := Form;
  Button.Caption := 'Platform button';
  Button.SetBounds(16, 206, 160, 30);
end;

begin
  Application.Initialize;
  Build;
  if ParamCount >= 1 then
  begin
    Form.Show;
    Application.ProcessMessages;
    Form.SaveScreenshot(ParamStr(1));
    Exit;
  end;
  Form.Show;
  Application.Run;
end.
