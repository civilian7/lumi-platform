unit BadForm;

interface

uses
  Classes, UI.Styles, UI.Controls, UI.Forms, UI.StdCtrls, UI.Grids, UI.FormFile, Data.Window;

type
  TBadForm = class(TForm)
  published
    procedure OkClick(Sender: TObject);
  end;

var
  BadFormInstance: TBadForm;

implementation

{$embedstr BadFormDef 'BadForm.form'}
{$embedstr BadFormCss 'BadForm.css'}

procedure TBadForm.OkClick(Sender: TObject);
begin
end;

initialization
  RegisterFormDef(TBadForm, BadFormDef, 'BadForm.form');
  RegisterFormStyle(TBadForm, BadFormCss, 'BadForm.css');

end.
