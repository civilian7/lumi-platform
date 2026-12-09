unit ImageForm;

interface

uses
  Classes, Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.FormFile;

type
  TImageForm = class(TForm)
  published
    Fitted: TImage;
    Stretched: TImage;
  end;

var
  ImageFormInstance: TImageForm;

implementation

{$R *.form}

end.