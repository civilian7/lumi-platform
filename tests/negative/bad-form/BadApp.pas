program BadApp;

{$APPTYPE GUI}

uses
  UI.Forms, UI.FormFile, BadForm;

begin
  Application.Initialize;
  if HandleFormCheck then
    Exit;
  Application.CreateForm(TBadForm, BadFormInstance);
  Application.Run;
end.
