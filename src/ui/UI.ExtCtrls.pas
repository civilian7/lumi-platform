unit UI.ExtCtrls;

{ Panel: a box that holds other controls, its caption in the middle (Delphi's Vcl.ExtCtrls).
  How it looks is CSS: type selector Panel. }

interface

uses
  SysUtils, Classes, UI.Styles, UI.Graphics, UI.Controls;

type
  TPanel = class(TControl)
  private
    FCaption: string;
    FShowCaption: Boolean;
    function GetCaption: string;
    procedure SetCaption(const AValue: string);
    procedure SetShowCaption(AValue: Boolean);
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    function AcceptsControls: Boolean; override;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
  published
    property Caption: string read GetCaption write SetCaption;
    property ShowCaption: Boolean read FShowCaption write SetShowCaption default True;
  end;

implementation

uses
  UI.FormFile;

constructor TPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FShowCaption := True;
  SetBounds(0, 0, 185, 41);
end;

function TPanel.GetCaption: string;
begin
  UILock; try Result := FCaption; finally UIUnlock; end;
end;

procedure TPanel.SetCaption(const AValue: string);
begin
  UILock; try FCaption := AValue; finally UIUnlock; end;
  Changed;
end;

procedure TPanel.SetShowCaption(AValue: Boolean);
begin
  FShowCaption := AValue;
  Changed;
end;

function TPanel.AcceptsControls: Boolean;
begin
  Result := True;
end;

procedure TPanel.Paint(ACanvas: TCanvas);
begin
  var Style := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, Style);
  if FShowCaption then
    ACanvas.DrawText(FCaption, Style.Padding, 0, Width - 2 * Style.Padding, Height, Style);
end;

function TPanel.AutomationKind: TAutomationKind; begin Result := akPane; end;
function TPanel.AutomationName: string; begin Result := Caption; end;

initialization
  RegisterFormClasses([TPanel], 'Standard');

end.
