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

  { Frame: a part of a form made once and placed on many (Delphi's TFrame) - a class of its own with its
    .form file, which is applied as it is created, as a form's is. Placed on a form, its components are
    its own (owned by it), not the form's. CSS: type selector Frame. }
  TFrame = class(TPanel)
  public
    constructor Create(AOwner: TComponent); override;
    procedure AfterConstruction; override;
  published
    property ShowCaption default False;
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

constructor TFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ShowCaption := False;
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

function TPanel.AutomationKind: TAutomationKind; begin Result := akPane; end;
function TPanel.AutomationName: string; begin Result := Caption; end;

initialization
  RegisterFormClasses([TPanel], 'Standard');
  RegisterFormClasses([TFrame, TDataModule]);

end.
