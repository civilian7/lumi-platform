unit ImageForm;

interface

uses
  Classes, UI.Styles, UI.Controls, UI.Forms, UI.StdCtrls, Vcl.FormFile;

type
  TImageForm = class(TForm)
  published
    Fitted: TImage;
    Stretched: TImage;
  end;

var
  ImageFormInstance: TImageForm;

implementation

{$embedstr ImageFormDef 'ImageForm.form'}

initialization
  RegisterFormDef(TImageForm, ImageFormDef, 'ImageForm.form');

end.