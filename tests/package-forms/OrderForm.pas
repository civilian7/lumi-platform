unit OrderForm;

interface

uses
  Classes,
  Vcl.Base.Forms,
  Vcl.Buttons;

type
  TOrderForm = class(TForm)
  published
    Save: TButton;
    procedure SaveClick(Sender: TObject);
  end;

implementation

{$R *.form}

procedure TOrderForm.SaveClick(Sender: TObject);
begin
  Close;
end;

end.
