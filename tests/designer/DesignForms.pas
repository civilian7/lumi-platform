unit DesignForms;

interface

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Labels, Vcl.Buttons, Vcl.Edit, Vcl.FormFile;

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
function BaseDesignDefTextForTest: string;

implementation

{$embedstr BaseDesignDef 'BaseDesign.form'}
{$embedstr DesignFormDefText 'DesignForm.form'}

{ $embedstr gives the file's bytes, one character each: the text is their UTF-8 }
function DecodeEmbedded(const AEmbedded: string): string;
begin
  var Bytes: TBytes;
  SetLength(Bytes, Length(AEmbedded));
  for var Index := 1 to Length(AEmbedded) do
    Bytes[Index - 1] := Byte(Ord(AEmbedded[Index]));
  Result := TEncoding.UTF8.GetString(Bytes);
end;

function DesignFormDefTextForTest: string;
begin
  Result := DecodeEmbedded(DesignFormDefText);
end;

function BaseDesignDefTextForTest: string;
begin
  Result := DecodeEmbedded(BaseDesignDef);
end;

procedure TBaseDesignForm.OkClick(Sender: TObject);
begin
  Inc(Clicks);
end;

initialization
  RegisterFormDef(TBaseDesignForm, BaseDesignDef, 'BaseDesign.form');
  RegisterFormDef(TDesignForm, DesignFormDefText, 'DesignForm.form');

end.