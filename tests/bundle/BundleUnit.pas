unit BundleUnit;

{ No uses clause: lumi.json "uses": ["Lumi"] gives it the platform. }

interface

function Describe: string;

implementation

function Describe: string;
begin
  var Button := autofree TButton.Create(nil);
  Button.Caption := 'ok';
  var Window := autofree TDataWindow.Create(nil);
  var Red := CssColor('red');
  Result := $'{Button.Caption} {Window.ClassName} {Ord(Red.A > 0)}';
end;

end.