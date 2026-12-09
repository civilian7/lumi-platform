program BadApp;

{$APPTYPE GUI}

uses
  Vcl.Base.Forms, BadForm;

begin
  Application.Initialize;
  Application.CreateForm(TBadForm, BadFormInstance);
  Application.Run;
end.
