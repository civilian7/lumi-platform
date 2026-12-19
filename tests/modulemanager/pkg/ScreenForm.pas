unit ScreenForm;

interface

uses
  Classes,
  Vcl.Forms,
  Vcl.Buttons,
  Vcl.ModuleManager;

type
  { a screen of a business package: closes itself when shown if its Tag says so (a modal test needs no mouse) }
  TOrderScreen = class(TForm, IScreen)
  published
    Save: TButton;
  public
    function CanClose: Boolean;
    function GetCaption: string;
    procedure ScreenActivated;
    procedure AfterConstruction; override;
    procedure DoShow; override;
  end;

implementation

{$R *.form}

function TOrderScreen.CanClose: Boolean;
begin
  Result := True;
end;

function TOrderScreen.GetCaption: string;
begin
  Result := 'screen:' + Caption;
end;

procedure TOrderScreen.ScreenActivated;
begin
  Caption := Caption + '*';
end;

procedure TOrderScreen.AfterConstruction;
begin
  inherited AfterConstruction;
end;

procedure TOrderScreen.DoShow;
begin
  inherited DoShow;
  if Tag = 1 then
    ModalResult := mrOk;
end;

end.
