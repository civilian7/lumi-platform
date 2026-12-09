program CustomersApp;

{$APPTYPE GUI}

uses
  Vcl.Styles, Vcl.Base.Forms, CustomerForm, CustomerSelfTest;

{ the application's look: every form gets it }
{$embedstr AppStyle 'app.css'}

begin
  Application.Initialize;
  RegisterAppStyle(AppStyle, 'app.css');
  Application.CreateForm(TCustomerForm, CustomerFormInstance);
  if not RunSelfTest then
    Application.Run;
end.
