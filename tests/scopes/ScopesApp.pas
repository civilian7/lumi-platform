program ScopesApp;

{ .lumiproj "unitScopes": ["Vcl", "Data"] - short unit names resolve to the
  platform's (Forms is Vcl.WinForms, DataWindow is Vcl.DataWindow). }

uses
  Forms, StdCtrls, Styles, DataWindow;

var
  B: TImage;
  D: TDataWindow;
begin
  B := nil;
  D := nil;
  if (B = nil) and (D = nil) and (CssColor('oklch(0.6 0.1 250)').A = 1) then
    ExitCode := 0;
end.