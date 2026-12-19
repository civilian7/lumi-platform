unit ScreenForm;

interface

uses
  Classes,
  Vcl.Forms,
  Vcl.Buttons,
  Vcl.ModuleManager,
  Vcl.MenuManager,
  Vcl.MenuForms;

type
  { a screen of a business package: closes itself when shown if its Tag says so (a modal test needs no mouse) }
  TOrderScreen = class(TForm, IScreen, IMenuTarget)
  published
    Save: TButton;
  public
    function CanClose: Boolean;
    function GetCaption: string;
    procedure ScreenActivated;
    procedure MenuOpened(const AInfo: TMenuInfo);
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

{ what a menu item hands over: its free keys (level shows in the caption, autoclose lets a modal test end itself) }
procedure TOrderScreen.MenuOpened(const AInfo: TMenuInfo);
begin
  Caption := Caption + '#' + AInfo.Str('level');
  if AInfo.Bool('autoclose') then
    Tag := 1;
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
