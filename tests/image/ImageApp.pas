program ImageApp;

{ ImageApp <report.txt>: the form's pictures (from file("...") in its form
  file) are painted - checked at the centres of the picture's pixels; one
  line per check, "ok" or "FAIL". }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Forms, Vcl.FormFile, ImageForm;

{ the color ($RRGGBB) at form coordinate X, Y of a screenshot }
function PixelAt(AForm: TForm; X, Y: Single; const AFile: string): Cardinal;
begin
  AForm.SaveScreenshot(AFile);
  var Stream := TFileStream.Create(AFile, fmOpenRead);
  try
    var BitmapWidth, BitmapHeight: Integer;
    Stream.Position := 18;
    Stream.ReadBuffer(BitmapWidth, 4);
    Stream.ReadBuffer(BitmapHeight, 4);
    var PixelX := Round(X * AForm.Scale);
    var PixelY := Round(Y * AForm.Scale);
    Stream.Position := 14 + 40 + ((BitmapHeight - 1 - PixelY) * BitmapWidth + PixelX) * 4;
    var Color: Cardinal;
    Stream.ReadBuffer(Color, 4);
    Result := Color and $FFFFFF;
  finally
    Stream.Free;
  end;
end;

var
  Report: TStringList;
  Failed: Integer;

{ one channel full, the others near nothing: linear filtering at a DPI scale
  blends a little of the neighbours in }
function Near(AColor, AExpected: Cardinal): Boolean;
begin
  Result := True;
  for var Shift in [0, 8, 16] do
    if Abs(Integer((AColor shr Shift) and $FF) - Integer((AExpected shr Shift) and $FF)) > $30 then
      Exit(False);
end;

procedure Check(AOk: Boolean; const AName: string; AColor: Cardinal);
begin
  Report.Add(Format('%s %s: #%.6x', [if AOk then 'ok  ' else 'FAIL', AName, AColor]));
  if not AOk then
    Inc(Failed);
end;

begin
  Application.Initialize;
  if HandleFormCheck then
    Exit;
  Application.Unattended := True;
  Application.CreateForm(TImageForm, ImageFormInstance);
  Report := TStringList.Create;
  Failed := 0;
  var Form := ImageFormInstance;
  Form.Show;
  Application.ProcessMessages;
  var Shot := ChangeFileExt(ParamStr(1), '.bmp');

  { 3x2 picture: red, lime at the top left; blue at the bottom right }
  { fitted in 120x120: 40 per pixel, 20 down }
  var Color := PixelAt(Form, 20, 40, Shot);
  Check(Near(Color, $FF0000), 'fitted: red pixel', Color);
  Color := PixelAt(Form, 60, 40, Shot);
  Check(Near(Color, $00FF00), 'fitted: lime pixel', Color);
  Color := PixelAt(Form, 100, 80, Shot);
  Check(Near(Color, $0000FF), 'fitted: blue pixel', Color);
  Color := PixelAt(Form, 20, 10, Shot);
  Check(not Near(Color, $FF0000), 'fitted: above the picture is not drawn on', Color);
  { stretched to 150x100: 50 per pixel }
  Color := PixelAt(Form, 225, 25, Shot);
  Check(Near(Color, $FF0000), 'stretched: red pixel', Color);
  Color := PixelAt(Form, 325, 75, Shot);
  Check(Near(Color, $0000FF), 'stretched: blue pixel', Color);
  Report.SaveToFile(ParamStr(1), TEncoding.UTF8);
  Report.Free;
  ExitCode := if Failed > 0 then 1 else 0;
end.