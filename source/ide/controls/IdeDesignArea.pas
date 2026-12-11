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
  TDesignBackdrop = class;

  { a scroll bar of the design area, over the form (a child after it: pressed and drawn before it): its thumb
    dragged, a press beside the thumb a page }
  TDesignScrollBar = class(Vcl.Base.Controls.TControl)
  public
    Backdrop: TDesignBackdrop;
    Vertical: Boolean;
    { the thumb's place and length along the bar }
    function ThumbStart: Single;
    function ThumbLength: Single;
  protected
    Dragging, Hot: Boolean;
    DragFrom, DragScroll: Single;
    function Track: Single;
    function Viewport: Single;
    function Content: Single;
    function Scroll: Single;
    function MaxScroll: Single;
    procedure Paint(ACanvas: Vcl.Base.Graphics.TCanvas); override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure MouseMove(X, Y: Single; AShift: TShiftState); override;
    procedure MouseUp(X, Y: Single; AShift: TShiftState); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure MouseWheel(ADelta: Integer); override;
  end;

  { Delphi's design area behind the form: the workspace, and the form's frame and title bar drawn
    around it (the form itself is the surface window, at its own size) }
  TDesignBackdrop = class(Vcl.Base.Controls.TControl)
  public
    Surface: Vcl.Base.Forms.TForm;
    Designer: TFormDesigner;
    { the form's size handle being dragged: 0 none, 1 right edge, 2 bottom edge, 3 the corner }
    Sizing: Integer;
    { a data module has no window: its frame is drawn without a title bar }
    NoCaption: Boolean;
    { how far the design area is scrolled (a form larger than the tab) }
    ScrollX, ScrollY: Single;
    { the handle at X, Y (0: none) }
    function CaptionHeight: Single;
    function GripAt(X, Y: Single): Integer;
    { the frame's corner in the backdrop (scrolled) }
    function FrameLeft: Single;
    function FrameTop: Single;
    { scroll by pixels (kept inside the area), the surface placed to match }
    procedure ScrollBy(ADeltaX, ADeltaY: Single);
    procedure PlaceSurface;
    { the surface's rectangle at X, Y (form units) brought into view }
    procedure ShowSurfacePlace(X, Y, AWidth, AHeight: Single);
    { draw again (the form's caption, size or selection changed) }
    procedure Redraw;
    { the area's size with the form in it, and how far it scrolls }
    function ContentWidth: Single;
    function ContentHeight: Single;
    function MaxScrollX: Single;
    function MaxScrollY: Single;
    { the scroll bars shown when the form is larger than the area, placed on its right and bottom edges }
    procedure PlaceScrollBars;
    { the designer's wheel (on the form): the area scrolls; Shift: across }
    procedure DesignerWheel(ADelta: Integer; AShift: Boolean);
    { the form's size as shown: its size at its zoom (the designer's Ctrl+wheel) }
    function ShownWidth: Single;
    function ShownHeight: Single;
  protected
    VerticalBar, HorizontalBar: TDesignScrollBar;
    procedure Paint(ACanvas: Vcl.Base.Graphics.TCanvas); override;
    procedure Resize; override;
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
  ScrollBarThickness = 12;
  MinThumb = 24;

{$REGION 'TDesignScrollBar'}

function TDesignScrollBar.Track: Single;
begin
  Result := if Vertical then Height else Width;
end;

function TDesignScrollBar.Viewport: Single;
begin
  Result := if Vertical then Backdrop.Height else Backdrop.Width;
end;

function TDesignScrollBar.Content: Single;
begin
  Result := if Vertical then Backdrop.ContentHeight else Backdrop.ContentWidth;
end;

function TDesignScrollBar.Scroll: Single;
begin
  Result := if Vertical then Backdrop.ScrollY else Backdrop.ScrollX;
end;

function TDesignScrollBar.MaxScroll: Single;
begin
  Result := if Vertical then Backdrop.MaxScrollY else Backdrop.MaxScrollX;
end;

function TDesignScrollBar.ThumbLength: Single;
begin
  Result := Min(Track, Max(MinThumb, Track * Viewport / Max(1, Content)));
end;

function TDesignScrollBar.ThumbStart: Single;
begin
  Result := if MaxScroll > 0 then (Track - ThumbLength) * Scroll / MaxScroll else 0;
end;

procedure TDesignScrollBar.Paint(ACanvas: Vcl.Base.Graphics.TCanvas);
const
  TrackColor: TStyleColor = (Rgb: $F3F3F3; A: 0.9);
  ThumbColor: TStyleColor = (Rgb: $000000; A: 0.32);
  ThumbHotColor: TStyleColor = (Rgb: $000000; A: 0.5);
begin
  ACanvas.FillRect(0, 0, Width, Height, TrackColor);
  var Color := if Hot or Dragging then ThumbHotColor else ThumbColor;
  if Vertical then
    ACanvas.FillRect(3, ThumbStart + 2, Width - 6, ThumbLength - 4, Color, 3)
  else
    ACanvas.FillRect(ThumbStart + 2, 3, ThumbLength - 4, Height - 6, Color, 3);
end;

procedure TDesignScrollBar.MouseDown(X, Y: Single; AShift: TShiftState);
begin
  var Along := if Vertical then Y else X;
  if (Along >= ThumbStart) and (Along < ThumbStart + ThumbLength) then
  begin
    Dragging := True;
    DragFrom := Along;
    DragScroll := Scroll;
    Changed;
  end
  { beside the thumb: a page towards the press }
  else
  begin
    var Page := Viewport * 0.9 * (if Along < ThumbStart then -1 else 1);
    if Vertical then
      Backdrop.ScrollBy(0, Page)
    else
      Backdrop.ScrollBy(Page, 0);
  end;
end;

procedure TDesignScrollBar.MouseMove(X, Y: Single; AShift: TShiftState);
begin
  if not Dragging then
    Exit;
  var Free := Track - ThumbLength;
  if Free <= 0 then
    Exit;
  var Wanted := DragScroll + ((if Vertical then Y else X) - DragFrom) * MaxScroll / Free;
  if Vertical then
    Backdrop.ScrollBy(0, Wanted - Backdrop.ScrollY)
  else
    Backdrop.ScrollBy(Wanted - Backdrop.ScrollX, 0);
end;

procedure TDesignScrollBar.MouseUp(X, Y: Single; AShift: TShiftState);
begin
  Dragging := False;
  Changed;
end;

procedure TDesignScrollBar.MouseEnter;
begin
  Hot := True;
  Changed;
end;

procedure TDesignScrollBar.MouseLeave;
begin
  Hot := False;
  Changed;
end;

procedure TDesignScrollBar.MouseWheel(ADelta: Integer);
begin
  Backdrop.DesignerWheel(ADelta, not Vertical);
end;

{$ENDREGION}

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
  PlaceScrollBars;
  Changed;
end;

procedure TDesignBackdrop.ShowSurfacePlace(X, Y, AWidth, AHeight: Single);
const
  { room left around it }
  Gap = 24;
begin
  if Surface = nil then
    Exit;
  var Left := FrameLeft + 1 + X * Surface.Zoom;
  var Top := FrameTop + CaptionHeight + 1 + Y * Surface.Zoom;
  var Right := Left + AWidth * Surface.Zoom;
  var Bottom := Top + AHeight * Surface.Zoom;
  var DeltaX: Single := 0;
  var DeltaY: Single := 0;
  if Left < Gap then
    DeltaX := Left - Gap
  else if Right > Width - Gap then
    DeltaX := Right - Width + Gap;
  if Top < Gap then
    DeltaY := Top - Gap
  else if Bottom > Height - Gap then
    DeltaY := Bottom - Height + Gap;
  if (DeltaX <> 0) or (DeltaY <> 0) then
    ScrollBy(DeltaX, DeltaY);
end;

procedure TDesignBackdrop.PlaceSurface;
begin
  if Surface = nil then
    Exit;
  { where it is drawn; its Left and Top stay the typed ones }
  Surface.PlaceInDesign(FrameLeft + 1, FrameTop + CaptionHeight + 1);
  PlaceScrollBars;
end;

{ the area: the frame and a margin on every side }
function TDesignBackdrop.ContentWidth: Single;
begin
  Result := 2 * DesignMargin + ShownWidth + 2;
end;

function TDesignBackdrop.ContentHeight: Single;
begin
  Result := 2 * DesignMargin + CaptionHeight + ShownHeight + 2;
end;

function TDesignBackdrop.MaxScrollX: Single;
begin
  Result := if Surface = nil then 0 else Max(0, ContentWidth - Width);
end;

function TDesignBackdrop.MaxScrollY: Single;
begin
  Result := if Surface = nil then 0 else Max(0, ContentHeight - Height);
end;

procedure TDesignBackdrop.Resize;
begin
  inherited;
  PlaceScrollBars;
end;

procedure TDesignBackdrop.PlaceScrollBars;
begin
  if Surface = nil then
    Exit;
  { made once the form is in the area: children after it, over it }
  if VerticalBar = nil then
  begin
    if Surface.Parent <> Self then
      Exit;
    VerticalBar := TDesignScrollBar.Create(Self);
    VerticalBar.Backdrop := Self;
    VerticalBar.Vertical := True;
    VerticalBar.Parent := Self;
    HorizontalBar := TDesignScrollBar.Create(Self);
    HorizontalBar.Backdrop := Self;
    HorizontalBar.Parent := Self;
  end;
  var ShowVertical := MaxScrollY > 0;
  var ShowHorizontal := MaxScrollX > 0;
  var Corner := if ShowVertical and ShowHorizontal then ScrollBarThickness else 0;
  VerticalBar.Visible := ShowVertical;
  HorizontalBar.Visible := ShowHorizontal;
  if ShowVertical then
    VerticalBar.SetBounds(Width - ScrollBarThickness, 0, ScrollBarThickness, Height - Corner);
  if ShowHorizontal then
    HorizontalBar.SetBounds(0, Height - ScrollBarThickness, Width - Corner, ScrollBarThickness);
  VerticalBar.Changed;
  HorizontalBar.Changed;
end;

procedure TDesignBackdrop.ScrollBy(ADeltaX, ADeltaY: Single);
begin
  if Surface = nil then
    Exit;
  var NewX := EnsureRange(ScrollX + ADeltaX, 0, MaxScrollX);
  var NewY := EnsureRange(ScrollY + ADeltaY, 0, MaxScrollY);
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

function TDesignBackdrop.CaptionHeight: Single;
begin
  Result := if NoCaption then 0 else DesignCaption;
end;

function TDesignBackdrop.GripAt(X, Y: Single): Integer;
begin
  Result := 0;
  if Surface = nil then
    Exit;
  { the form's right edge, bottom edge and corner, as Delphi's handles on a designed form }
  var Right := FrameLeft + 1 + ShownWidth;
  var Bottom := FrameTop + CaptionHeight + 1 + ShownHeight;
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
    NewHeight := Round((Y - FrameTop - CaptionHeight - 1) / Surface.Zoom);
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
    Surface.Width := NewWidth;
    Surface.Height := NewHeight;
    PlaceScrollBars;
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
  ACanvas.FrameRect(Left, Top, FormWidth + 2, FormHeight + CaptionHeight + 2, Frame);
  if not NoCaption then
    ACanvas.FillRect(Left + 1, Top + 1, FormWidth, CaptionHeight, TitleBar);
  var Style := ComputedStyle;
  Style.TextAlign := txStart;
  Style.Color := TitleText;
  Style.FontFamily := 'Segoe UI';
  Style.FontSize := 12;
  if not NoCaption then
  begin
    ACanvas.DrawText(Surface.Caption, Left + 12, Top + 1, FormWidth - 150, CaptionHeight, Style);
    var Icons := Style;
    Icons.FontFamily := 'Segoe Fluent Icons, Segoe MDL2 Assets';
    Icons.FontSize := 10;
    Icons.TextAlign := txCenter;
    var ButtonLeft := Left + 1 + FormWidth - 3 * 46;
    for var Glyph in [#$E921, #$E922, #$E8BB] do
    begin
      ACanvas.DrawText(Glyph, ButtonLeft, Top + 1, 46, CaptionHeight, Icons);
      ButtonLeft := ButtonLeft + 46;
    end;
  end;
  { the form selected: its size handles on the right edge, the bottom edge and the corner }
  if Assigned(Designer) and ((Designer.Selected = nil) or (Designer.Selected = Surface)) then
  begin
    var Right := Left + 1 + FormWidth;
    var Bottom := Top + CaptionHeight + 1 + FormHeight;
    var MiddleY := Top + (CaptionHeight + 2 + FormHeight) / 2;
    var MiddleX := Left + 1 + FormWidth / 2;
    ACanvas.FillRect(Right - 3, MiddleY - 3, FormGripSize, FormGripSize, GripColor);
    ACanvas.FillRect(MiddleX - 3, Bottom - 3, FormGripSize, FormGripSize, GripColor);
    ACanvas.FillRect(Right - 3, Bottom - 3, FormGripSize, FormGripSize, GripColor);
  end;
end;

end.
