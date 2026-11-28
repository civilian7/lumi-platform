unit DesignForms;

interface

uses
  Classes, UI.Styles, UI.Controls, UI.Forms, UI.StdCtrls, UI.FormFile;

type
  TBaseDesignForm = class(TForm)
  published
    OkButton: TButton;
    procedure OkClick(Sender: TObject);
  public
    Clicks: Integer;
  end;

  TDesignForm = class(TBaseDesignForm)
  published
    NameLabel: TLabel;
    NameEdit: TEdit;
  end;

var
  DesignFormInstance: TDesignForm;

{ DesignForm.form as embedded: the text the designer keeps comments from }
function DesignFormDefTextForTest: string;

implementation

{$embedstr BaseDesignDef 'BaseDesign.form'}
{$embedstr DesignFormDefText 'DesignForm.form'}

function DesignFormDefTextForTest: string;
begin
  Result := DesignFormDefText;
end;

procedure TBaseDesignForm.OkClick(Sender: TObject);
begin
  Inc(Clicks);
end;

initialization
  RegisterFormDef(TBaseDesignForm, BaseDesignDef, 'BaseDesign.form');
  RegisterFormDef(TDesignForm, DesignFormDefText, 'DesignForm.form');

end.