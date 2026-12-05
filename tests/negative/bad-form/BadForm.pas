unit BadForm;

interface

uses
  Classes, Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Buttons, Vcl.Grid, Vcl.Grids, Vcl.FormFile, Vcl.DataWindow;

type
  TBadForm = class(TForm)
  published
    Ok, Cancel: TButton;
    Grid: TGrid;
    { no component of this name in BadForm.form: LUMI1012 }
    Orphan: TButton;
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
