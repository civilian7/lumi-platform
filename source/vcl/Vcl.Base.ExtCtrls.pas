unit Vcl.Base.ExtCtrls;

{ Frame and Data Module (Delphi's Vcl.Forms ones): classes of their own with a .form file. The panel is the
  standard one (Vcl.Panel's TPanel, in the controls package). }

interface

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Graphics, Vcl.Base.Controls;

type
  { Frame: a part of a form made once and placed on many (Delphi's TFrame) - a class of its own with its
    .form file, which is applied as it is created, as a form's is. Placed on a form, its components are
    its own (owned by it), not the form's. CSS: type selector Frame. }
  TFrame = class(TControl)
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure AfterConstruction; override;
    function AcceptsControls: Boolean; override;
    function AutomationKind: TAutomationKind; override;
  end;

  { Data Module: non-visual components (connections, timers, actions) made once, apart from the forms (Delphi's
    TDataModule) - a class of its own with its .form file, applied as it is created; Width and Height are the
    designer's (its surface's size), nothing shows. No controls on it. }
  TDataModule = class(TComponent)
  private
    FWidth, FHeight: Integer;
  public
    constructor Create(AOwner: TComponent); override;
    procedure AfterConstruction; override;
  published
    property Width: Integer read FWidth write FWidth default 320;
    property Height: Integer read FHeight write FHeight default 240;
  end;

implementation

uses
  Vcl.FormFile;

function TFrame.AcceptsControls: Boolean;
begin
  Result := True;
end;

procedure TFrame.Paint(ACanvas: TCanvas);
begin
  ACanvas.PaintBox(0, 0, Width, Height, ComputedStyle);
end;

constructor TFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SetBounds(0, 0, 320, 240);
end;

constructor TDataModule.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWidth := 320;
  FHeight := 240;
end;

procedure TDataModule.AfterConstruction;
begin
  inherited AfterConstruction;
  { its .form file, if one is registered for its class }
  LoadRegisteredForm(Self);
end;

procedure TFrame.AfterConstruction;
begin
  inherited AfterConstruction;
  { its .form file, if one is registered for its class (the constructor's values first, the file over them) }
  LoadRegisteredForm(Self);
end;

function TFrame.AutomationKind: TAutomationKind; begin Result := akPane; end;

initialization
  RegisterFormClasses([TFrame, TDataModule]);

end.
