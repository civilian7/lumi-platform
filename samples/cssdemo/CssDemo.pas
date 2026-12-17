program CssDemo;

{$APPTYPE GUI}

uses
  Vcl.Styles, Vcl.Base.Forms, DemoForm;

{ the application's look: every form gets it }
{$embedstr AppStyle 'app.css'}

begin
  Application.Initialize;
  RegisterAppStyle(AppStyle, 'app.css');
  Application.CreateForm(TDemoForm, DemoFormInstance);
  DemoFormInstance.Fill;
  Application.Run;
end.
