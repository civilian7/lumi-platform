program CustomersApp;

{$APPTYPE GUI}

uses
  Vcl.Styles, Vcl.Base.Forms, Vcl.FormFile, CustomerForm, CustomerSelfTest;

{ the application's look: every form gets it }
{$embedstr AppStyle 'app.css'}

begin
  Application.Initialize;
  RegisterAppStyle(AppStyle, 'app.css');
  if HandleFormCheck then
    Exit;
  Application.CreateForm(TCustomerForm, CustomerFormInstance);
  if not RunSelfTest then
    Application.Run;
end.
