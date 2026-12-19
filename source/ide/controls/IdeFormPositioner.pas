unit IdeFormPositioner;

{ lumiStudio's form positioner (Delphi's Form Positioner): the screen's work area drawn small, the designed form's
  window on it where it will first appear (its StartPosition: the designed place, the middle, or Windows' choice).
  Dragging it sets the designed place (StartPosition spDesigned, DesignedLeft and DesignedTop). IDE-only (package
  idectrls). }

interface

uses
  SysUtils, Classes, Types, Math, Winapi.Windows, Vcl.Styles, Vcl.Base.Graphics, Vcl.Base.Controls, Vcl.Base.Forms;

type
  TFormPositioner = class(Vcl.Base.Controls.TControl)
  private
    FForm: Vcl.Base.Forms.TForm;
    FDragging: Boolean;
    FGrabX, FGrabY: Single;
    FOnChanged: TNotifyEvent;
    procedure SetForm(AValue: Vcl.Base.Forms.TForm);
  protected
    procedure Paint(ACanvas: Vcl.Base.Graphics.TCanvas); override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure MouseMove(X, Y: Single; AShift: TShiftState); override;
    procedure MouseUp(X, Y: Single; AShift: TShiftState); override;
  public
    { the screen's work area (pixels) }
    function WorkArea: TRect;
    { screen pixels to the control and back: the work area fitted in it, a margin around }
    function ScaleToControl: Single;
    function FormRect: TRectF;
    { the form's window put at the screen place ALeft, ATop (its designed place from now) }
    procedure MoveFormTo(ALeft, ATop: Integer);
    property Form: Vcl.Base.Forms.TForm read FForm write SetForm;
    { the form's place changed (the IDE marks the design modified) }
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;

  public
    function AutomationKind: TAutomationKind; override;
  end;

implementation

const
  PositionerMargin = 8;

procedure TFormPositioner.SetForm(AValue: Vcl.Base.Forms.TForm);
begin
  FForm := AValue;
  Invalidate;
end;

function TFormPositioner.WorkArea: TRect;
begin
  Result := Rect(0, 0, GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
  SystemParametersInfoW(SPI_GETWORKAREA, 0, @Result, 0);
end;

function TFormPositioner.ScaleToControl: Single;
begin
  var Area := WorkArea;
  Result := Min((Width - 2 * PositionerMargin) / Max(1, Area.Width), (Height - 2 * PositionerMargin) / Max(1, Area.Height));
  if Result <= 0 then
    Result := 0.01;
end;

function TFormPositioner.FormRect: TRectF;
begin
  Result := Default(TRectF);
  if FForm = nil then
    Exit;
  var Area := WorkArea;
  var Scale := ScaleToControl;
  { its window's size: the client size and a caption (as the design area draws it) }
  var WindowWidth := FForm.Width + 16;
  var WindowHeight := FForm.Height + 39;
  var ScreenLeft, ScreenTop: Single;
  case FForm.StartPosition of
    spDesigned:
      begin
        ScreenLeft := FForm.DesignedLeft;
        ScreenTop := FForm.DesignedTop;
      end;
    spScreenCenter:
      begin
        ScreenLeft := Area.Left + (Area.Width - WindowWidth) / 2;
        ScreenTop := Area.Top + (Area.Height - WindowHeight) / 2;
      end;
  else
    { Windows' choice: near the top left, as it cascades }
    ScreenLeft := Area.Left + 26;
    ScreenTop := Area.Top + 26;
  end;
  Result := Types.RectF(PositionerMargin + (ScreenLeft - Area.Left) * Scale, PositionerMargin + (ScreenTop - Area.Top) * Scale,
    0, 0);
  Result.Right := Result.Left + WindowWidth * Scale;
  Result.Bottom := Result.Top + WindowHeight * Scale;
end;

procedure TFormPositioner.MoveFormTo(ALeft, ATop: Integer);
begin
  if FForm = nil then
    Exit;
  FForm.StartPosition := spDesigned;
  FForm.DesignedLeft := ALeft;
  FForm.DesignedTop := ATop;
  Invalidate;
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TFormPositioner.Paint(ACanvas: Vcl.Base.Graphics.TCanvas);
const
  Background: TStyleColor = (Rgb: $FFFFFF; A: 1);
  Screen_: TStyleColor = (Rgb: $E8E8E8; A: 1);
  Edge: TStyleColor = (Rgb: $8A8A8A; A: 1);
  Window_: TStyleColor = (Rgb: $FFFFFF; A: 1);
  Caption_: TStyleColor = (Rgb: $0067C0; A: 1);
begin
  ACanvas.FillRect(0, 0, Width, Height, Background);
  var Area := WorkArea;
  var Scale := ScaleToControl;
  ACanvas.FillRect(PositionerMargin, PositionerMargin, Area.Width * Scale, Area.Height * Scale, Screen_);
  ACanvas.FrameRect(PositionerMargin, PositionerMargin, Area.Width * Scale, Area.Height * Scale, Edge);
  if FForm = nil then
    Exit;
  var Shown := FormRect;
  ACanvas.FillRect(Shown.Left, Shown.Top, Shown.Width, Shown.Height, Window_);
  ACanvas.FillRect(Shown.Left, Shown.Top, Shown.Width, Max(3, 31 * Scale), Caption_);
  ACanvas.FrameRect(Shown.Left, Shown.Top, Shown.Width, Shown.Height, Edge);
end;

procedure TFormPositioner.MouseDown(X, Y: Single; AShift: TShiftState);
begin
  var Shown := FormRect;
  if (FForm = nil) or not Shown.Contains(Types.PointF(X, Y)) then
    Exit;
  FDragging := True;
  FGrabX := X - Shown.Left;
  FGrabY := Y - Shown.Top;
end;

procedure TFormPositioner.MouseMove(X, Y: Single; AShift: TShiftState);
begin
  if not FDragging then
    Exit;
  var Area := WorkArea;
  var Scale := ScaleToControl;
  MoveFormTo(Area.Left + Round((X - FGrabX - PositionerMargin) / Scale),
    Area.Top + Round((Y - FGrabY - PositionerMargin) / Scale));
end;

procedure TFormPositioner.MouseUp(X, Y: Single; AShift: TShiftState);
begin
  FDragging := False;
end;

function TFormPositioner.AutomationKind: TAutomationKind;
begin
  Result := akPane;
end;

end.
