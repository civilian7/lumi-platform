unit IdeDesignArea;

{ lumiStudio's design area (Delphi's form designer page): the workspace behind the designed form,
  the form's frame and title bar drawn around it (the form itself is a child window at its own
  size), its size handles, scrolling when the form is larger than the page, and a press beside
  the form selecting the form. IDE-only (package idectrls). }

interface

uses
  SysUtils, Classes, Math, Winapi.Windows, Vcl.Styles, Vcl.Base.Graphics, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Designer;

const
  { the frame's distance from the area's corner, and the title bar's height }
  DesignMargin = 16;
  DesignCaption = 31;

type
  { Delphi's design area behind the form: the workspace, and the form's frame and title bar drawn
    around it (the form itself is the surface window, at its own size) }
  TDesignBackdrop = class(Vcl.Base.Controls.TControl)
  public
    Surface: Vcl.Base.Forms.TForm;
    Designer: TFormDesigner;
    { the form's size handle being dragged: 0 none, 1 right edge, 2 bottom edge, 3 the corner }
    Sizing: Integer;
    { how far the design area is scrolled (a form larger than the tab) }
    ScrollX, ScrollY: Single;
    { the handle at X, Y (0: none) }
    function GripAt(X, Y: Single): Integer;
    { the frame's corner in the backdrop (scrolled) }
    function FrameLeft: Single;
    function FrameTop: Single;
    { scroll by pixels (kept inside the area), the surface placed to match }
    procedure ScrollBy(ADeltaX, ADeltaY: Single);
    procedure PlaceSurface;
    { draw again (the form's caption, size or selection changed) }
    procedure Redraw;
    { the designer's wheel (on the form): the area scrolls; Shift: across }
    procedure DesignerWheel(ADelta: Integer; AShift: Boolean);
    { the form's size as shown: its size at its zoom (the designer's Ctrl+wheel) }
    function ShownWidth: Single;
    function ShownHeight: Single;
  protected
    procedure Paint(ACanvas: Vcl.Base.Graphics.TCanvas); override;
    procedure PaintOver(ACanvas: Vcl.Base.Graphics.TCanvas); override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure MouseMove(X, Y: Single; AShift: TShiftState); override;
    procedure MouseUp(X, Y: Single; AShift: TShiftState); override;
    procedure MouseWheel(ADelta: Integer); override;
  public
    function CursorAt(X, Y: Single): TCursor; override;
  end;

implementation

const
  FormGripSize = 6;

function TDesignBackdrop.FrameLeft: Single;
begin
  Result := DesignMargin - ScrollX;
end;

function TDesignBackdrop.FrameTop: Single;
begin
  Result := DesignMargin - ScrollY;
end;

function TDesignBackdrop.ShownWidth: Single;
begin
  Result := Surface.Width * Surface.Zoom;
end;

function TDesignBackdrop.ShownHeight: Single;
begin
  Result := Surface.Height * Surface.Zoom;
end;

procedure TDesignBackdrop.Redraw;
begin
  Changed;
end;

procedure TDesignBackdrop.PlaceSurface;
begin
  if Assigned(Surface) then
    Surface.SetBounds(FrameLeft + 1, FrameTop + DesignCaption + 1, Surface.Width, Surface.Height);
end;

procedure TDesignBackdrop.ScrollBy(ADeltaX, ADeltaY: Single);
begin
  if Surface = nil then
    Exit;
  { the area: the frame and a margin on every side }
  var MaxX := Max(0, 2 * DesignMargin + ShownWidth + 2 - Width);
  var MaxY := Max(0, 2 * DesignMargin + DesignCaption + ShownHeight + 2 - Height);
  var NewX := EnsureRange(ScrollX + ADeltaX, 0, MaxX);
  var NewY := EnsureRange(ScrollY + ADeltaY, 0, MaxY);
  if (NewX = ScrollX) and (NewY = ScrollY) then
    Exit;
  ScrollX := NewX;
  ScrollY := NewY;
  PlaceSurface;
  Changed;
end;

procedure TDesignBackdrop.DesignerWheel(ADelta: Integer; AShift: Boolean);
begin
  var Step := -ADelta / 120 * 48;
  if AShift then
    ScrollBy(Step, 0)
  else
    ScrollBy(0, Step);
end;

procedure TDesignBackdrop.MouseWheel(ADelta: Integer);
begin
  DesignerWheel(ADelta, GetKeyState(VK_SHIFT) < 0);
end;

function TDesignBackdrop.GripAt(X, Y: Single): Integer;
begin
  Result := 0;
  if Surface = nil then
    Exit;
  { the form's right edge, bottom edge and corner, as Delphi's handles on a designed form }
  var Right := FrameLeft + 1 + ShownWidth;
  var Bottom := FrameTop + DesignCaption + 1 + ShownHeight;
  var NearRight := Abs(X - Right) <= FormGripSize;
  var NearBottom := Abs(Y - Bottom) <= FormGripSize;
  if NearRight and NearBottom then
    Result := 3
  else if NearRight and (Y >= FrameTop) and (Y <= Bottom) then
    Result := 1
  else if NearBottom and (X >= FrameLeft) and (X <= Right) then
    Result := 2;
end;

function TDesignBackdrop.CursorAt(X, Y: Single): TCursor;
begin
  var Grip := if Sizing > 0 then Sizing else GripAt(X, Y);
  Result := case Grip of 1: crSizeWE; 2: crSizeNS; 3: crSizeNWSE; else inherited CursorAt(X, Y);
end;

procedure TDesignBackdrop.MouseDown(X, Y: Single; AShift: TShiftState);
begin
  Sizing := GripAt(X, Y);
  { a press on a handle or anywhere beside the form: the form itself selected (Delphi) }
  if Assigned(Designer) then
    Designer.Select(Surface);
end;

procedure TDesignBackdrop.MouseMove(X, Y: Single; AShift: TShiftState);
begin
  if (Sizing = 0) or (Surface = nil) then
    Exit;
  var NewWidth := Surface.Width;
  var NewHeight := Surface.Height;
  { the mouse is on the shown (zoomed) form; the form's own size is that over its zoom }
  if Sizing in [1, 3] then
    NewWidth := Round((X - FrameLeft - 1) / Surface.Zoom);
  if Sizing in [2, 3] then
    NewHeight := Round((Y - FrameTop - DesignCaption - 1) / Surface.Zoom);
  { on the designer's grid, never smaller than a little form }
  if Assigned(Designer) and (Designer.Grid > 0) then
  begin
    NewWidth := Round(Round(NewWidth / Designer.Grid) * Designer.Grid);
    NewHeight := Round(Round(NewHeight / Designer.Grid) * Designer.Grid);
  end;
  if NewWidth < 120 then
    NewWidth := 120;
  if NewHeight < 60 then
    NewHeight := 60;
  if (NewWidth <> Surface.Width) or (NewHeight <> Surface.Height) then
  begin
    Surface.SetBounds(Surface.Left, Surface.Top, NewWidth, NewHeight);
    Changed;
  end;
end;

procedure TDesignBackdrop.MouseUp(X, Y: Single; AShift: TShiftState);
begin
  if Sizing = 0 then
    Exit;
  Sizing := 0;
  { the form file gets the new size; the IDE marks the design modified }
  if Assigned(Designer) then
    Designer.Modified;
  Changed;
end;

procedure TDesignBackdrop.Paint(ACanvas: Vcl.Base.Graphics.TCanvas);
const
  Workspace: TStyleColor = (Rgb: $FFFFFF; A: 1);
  Frame: TStyleColor = (Rgb: $8A8A8A; A: 1);
  TitleBar: TStyleColor = (Rgb: $F3F3F3; A: 1);
  TitleText: TStyleColor = (Rgb: $202020; A: 1);
  GripColor: TStyleColor = (Rgb: $000000; A: 1);
begin
  ACanvas.FillRect(0, 0, Width, Height, Workspace);
  if Surface = nil then
    Exit;
  var FormWidth := ShownWidth;
  var FormHeight := ShownHeight;
  var Left := FrameLeft;
  var Top := FrameTop;
  { the frame, the title bar with the form's caption and its buttons }
  ACanvas.FrameRect(Left, Top, FormWidth + 2, FormHeight + DesignCaption + 2, Frame);
  ACanvas.FillRect(Left + 1, Top + 1, FormWidth, DesignCaption, TitleBar);
  var Style := ComputedStyle;
  Style.TextAlign := txStart;
  Style.Color := TitleText;
  Style.FontFamily := 'Segoe UI';
  Style.FontSize := 12;
  ACanvas.DrawText(Surface.Caption, Left + 12, Top + 1, FormWidth - 150, DesignCaption, Style);
  var Icons := Style;
  Icons.FontFamily := 'Segoe Fluent Icons, Segoe MDL2 Assets';
  Icons.FontSize := 10;
  Icons.TextAlign := txCenter;
  var ButtonLeft := Left + 1 + FormWidth - 3 * 46;
  for var Glyph in [#$E921, #$E922, #$E8BB] do
  begin
    ACanvas.DrawText(Glyph, ButtonLeft, Top + 1, 46, DesignCaption, Icons);
    ButtonLeft := ButtonLeft + 46;
  end;
  { the form selected: its size handles on the right edge, the bottom edge and the corner }
  if Assigned(Designer) and ((Designer.Selected = nil) or (Designer.Selected = Surface)) then
  begin
    var Right := Left + 1 + FormWidth;
    var Bottom := Top + DesignCaption + 1 + FormHeight;
    var MiddleY := Top + (DesignCaption + 2 + FormHeight) / 2;
    var MiddleX := Left + 1 + FormWidth / 2;
    ACanvas.FillRect(Right - 3, MiddleY - 3, FormGripSize, FormGripSize, GripColor);
    ACanvas.FillRect(MiddleX - 3, Bottom - 3, FormGripSize, FormGripSize, GripColor);
    ACanvas.FillRect(Right - 3, Bottom - 3, FormGripSize, FormGripSize, GripColor);
  end;
end;

{ a larger form than the area: thin bars that show where the view is - over the form (drawn after it), which
  covers the area's edges then }
procedure TDesignBackdrop.PaintOver(ACanvas: Vcl.Base.Graphics.TCanvas);
const
  ScrollColor: TStyleColor = (Rgb: $000000; A: 0.25);
begin
  if Surface = nil then
    Exit;
  var ContentWidth := 2 * DesignMargin + ShownWidth + 2;
  var ContentHeight := 2 * DesignMargin + DesignCaption + ShownHeight + 2;
  if ContentHeight > Height then
    ACanvas.FillRect(Width - 5, Height * ScrollY / ContentHeight, 3, Height * Height / ContentHeight, ScrollColor, 1.5);
  if ContentWidth > Width then
    ACanvas.FillRect(Width * ScrollX / ContentWidth, Height - 5, Width * Width / ContentWidth, 3, ScrollColor, 1.5);
end;

end.
