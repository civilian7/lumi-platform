unit CheckLamp;

{ The installed package's component: a lamp, on or off. }

interface

uses
  Classes, Vcl.Base.Controls, Vcl.Base.Graphics, Vcl.Styles;

type
  TCheckLamp = class(TControl)
  private
    FLit: Boolean;
    procedure SetLit(AValue: Boolean);
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Lit: Boolean read FLit write SetLit default False;
  end;

{ the design-time part: Delphi's Register (REGPROCS), run as the package is installed }
procedure Register;

var
  { how many times Register ran (the test reads it through the package's export) }
  CheckLampRegistered: Integer;

implementation

uses
  Vcl.FormFile;

constructor TCheckLamp.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SetBounds(0, 0, 24, 24);
end;

procedure TCheckLamp.SetLit(AValue: Boolean);
begin
  FLit := AValue;
  Changed;
end;

procedure TCheckLamp.Paint(ACanvas: TCanvas);
begin
  ACanvas.PaintBox(0, 0, Width, Height, ComputedStyle);
end;

procedure Register;
begin
  Inc(CheckLampRegistered);
end;

initialization
  RegisterFormClasses([TCheckLamp], 'Samples');

end.
