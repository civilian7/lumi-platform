program MapperApp;

{$APPTYPE GUI}

uses
  Vcl.Base.Forms, MapperForm;

begin
  Application.Initialize;
  Application.CreateForm(TMapperForm, MapperFormInstance);
  Application.Run;
end.
