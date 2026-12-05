program BundleApp;

{$APPTYPE CONSOLE}

{ `uses Lumi` and the project's "uses" together: no duplicate; Lumi's
  units by their qualified names too. }

uses
  Lumi, BundleUnit;

begin
  WriteLn(Describe, ' ', Vcl.Base.Forms.TForm.ClassName);
end.