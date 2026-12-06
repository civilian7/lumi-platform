unit IdePaletteBar;

{ d7studio's palette bar: a bar above the form in the design view - the category's name (a click drops the list of
  the categories, the favourites first), then the category's components as icons: a click picks one (the next click
  on the form places it), a double click adds it to the form, a drag drops it where it is let go; the wheel and the
  arrows at its ends scroll it. It shows the tool palette's own lists (its favourites, hidden ones, usage), so the
  two never differ. IDE-only (package idectrls). }

interface

{$REGION 'uses'}
uses
  System.UITypes, System.SysUtils, System.StrUtils, System.Classes, System.Types, System.Math, Winapi.Windows, Winapi.Messages,
  Vcl.WinControls, Vcl.Controls, Vcl.Direct2D, Vcl.Themes, Vcl.Svg, IdeToolPalette;
{$ENDREGION}

type
  TIdePaletteBar = class(TCustomControl)
  private
    FPalette: TIdeToolPalette;
    FPage: string;
    FClasses: TArray<TClass>;
    { how far the icons are scrolled (pixels) }
    FScroll: Integer;
    { the item under the pointer and the one picked (indexes of FClasses; -1 none) }
    FHot, FPicked: Integer;
    { a press on an icon: where, and whether it moved far enough to be a drag }
    FPressed: Integer;
    FPressX, FPressY: Integer;
    FDragging: Boolean;
    FOnPick, FOnPlace: TIdePaletteClassEvent;
    FOnDrop: TIdePaletteDropEvent;
    FOnMenu: TIdePaletteMenuEvent;
    FOnPages: TIdePaletteMenuEvent;
    procedure SetPage(const AValue: string);
    function Button: Integer;
    function Pad: Integer;
    function NameWidth: Integer;
    function ArrowWidth: Integer;
    function ContentWidth: Integer;
    function Overflows: Boolean;
    function MaxScroll: Integer;
    function ItemLeft(AIndex: Integer): Integer;
    { -1 nothing, -2 the category's name, -3 the left arrow, -4 the right arrow, else an item }
    function HitAt(AX, AY: Integer): Integer;
    procedure ScrollTo(AValue: Integer);
    procedure CMMouseLeave(var AMsg: TMessage); message CM_MOUSELEAVE;
    procedure CMHintShow(var AMsg: TCMHintShow); message CM_HINTSHOW;
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    { the category's components again (the palette's favourites, hidden ones or classes changed) }
    procedure Refresh;
    { the bar's height at its DPI }
    function BarHeight: Integer;
    { the components shown, by class name (tests) }
    function ItemNames: TArray<string>;
    { the component a right click was on (nil: none) }
    function ItemAtClient(AX, AY: Integer): TClass;
    { the picked one forgotten (it was placed, or Esc) }
    procedure ClearPick;
    property Palette: TIdeToolPalette read FPalette write FPalette;
    { the category shown ('' the palette's first) }
    property Page: string read FPage write SetPage;
    property OnPick: TIdePaletteClassEvent read FOnPick write FOnPick;
    property OnPlace: TIdePaletteClassEvent read FOnPlace write FOnPlace;
    property OnDrop: TIdePaletteDropEvent read FOnDrop write FOnDrop;
    { a right click, at the click in screen coordinates }
    property OnMenu: TIdePaletteMenuEvent read FOnMenu write FOnMenu;
    { the category's name clicked: the categories' list, below the name in screen coordinates }
    property OnPages: TIdePaletteMenuEvent read FOnPages write FOnPages;
  end;

implementation

constructor TIdePaletteBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHot := -1;
  FPicked := -1;
  FPressed := -1;
  ShowHint := True;
end;

function TIdePaletteBar.Button: Integer;
begin
  Result := MulDiv(26, CurrentPPI, 96);
end;

function TIdePaletteBar.Pad: Integer;
begin
  Result := MulDiv(4, CurrentPPI, 96);
end;

function TIdePaletteBar.BarHeight: Integer;
begin
  Result := Button + 2 * Pad;
end;

function TIdePaletteBar.NameWidth: Integer;
begin
  Result := MulDiv(150, CurrentPPI, 96);
end;

function TIdePaletteBar.ArrowWidth: Integer;
begin
  Result := if Overflows then MulDiv(18, CurrentPPI, 96) else 0;
end;

function TIdePaletteBar.ContentWidth: Integer;
begin
  Result := Length(FClasses) * (Button + Pad);
end;

function TIdePaletteBar.Overflows: Boolean;
begin
  Result := NameWidth + ContentWidth + Pad > ClientWidth;
end;

function TIdePaletteBar.MaxScroll: Integer;
begin
  Result := Max(0, ContentWidth - (ClientWidth - NameWidth - 2 * MulDiv(18, CurrentPPI, 96)));
end;

function TIdePaletteBar.ItemLeft(AIndex: Integer): Integer;
begin
  Result := NameWidth + ArrowWidth + AIndex * (Button + Pad) - FScroll;
end;

function TIdePaletteBar.HitAt(AX, AY: Integer): Integer;
begin
  Result := -1;
  if (AY < 0) or (AY >= ClientHeight) or (AX < 0) or (AX >= ClientWidth) then
    Exit;
  if AX < NameWidth then
    Exit(-2);
  if Overflows then
  begin
    if AX < NameWidth + ArrowWidth then
      Exit(-3);
    if AX >= ClientWidth - ArrowWidth then
      Exit(-4);
  end;
  for var Index := 0 to High(FClasses) do
  begin
    var Left := ItemLeft(Index);
    if (AX >= Left) and (AX < Left + Button) then
      Exit(Index);
  end;
end;

function TIdePaletteBar.ItemAtClient(AX, AY: Integer): TClass;
begin
  var Hit := HitAt(AX, AY);
  Result := if Hit >= 0 then FClasses[Hit] else nil;
end;

procedure TIdePaletteBar.ScrollTo(AValue: Integer);
begin
  var Value := EnsureRange(AValue, 0, MaxScroll);
  if Value <> FScroll then
  begin
    FScroll := Value;
    Invalidate;
  end;
end;

procedure TIdePaletteBar.SetPage(const AValue: string);
begin
  FPage := AValue;
  FScroll := 0;
  FPicked := -1;
  Refresh;
end;

procedure TIdePaletteBar.Refresh;
begin
  var Picked: TClass := if (FPicked >= 0) and (FPicked <= High(FClasses)) then FClasses[FPicked] else nil;
  FClasses := nil;
  FPicked := -1;
  if Assigned(FPalette) then
  begin
    var Pages := FPalette.PageNames;
    { the category gone (its last favourite taken away): the first one }
    if (FPage = '') or (IndexStr(FPage, Pages) < 0) then
      FPage := if Length(Pages) > 0 then Pages[0] else '';
    FClasses := FPalette.PageClasses(FPage);
  end;
  for var Index := 0 to High(FClasses) do
    if FClasses[Index] = Picked then
      FPicked := Index;
  FScroll := Min(FScroll, MaxScroll);
  Invalidate;
end;

function TIdePaletteBar.ItemNames: TArray<string>;
begin
  Result := nil;
  for var ItemClass in FClasses do
    Result := Result + [ItemClass.ClassName];
end;

procedure TIdePaletteBar.ClearPick;
begin
  if FPicked >= 0 then
  begin
    FPicked := -1;
    Invalidate;
  end;
end;

procedure TIdePaletteBar.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  ACanvas.FillRect(ClientRect, Theme('bg'));
  ACanvas.DrawLine(0, ClientHeight - 1, ClientWidth, ClientHeight - 1, Theme('border'));
  var TextColor := Theme('text');
  var Muted := Theme('text.secondary');
  var Accent := Theme('accent');
  var FontName := Font.Name;
  var FontSize := Font.Size;
  var Size := Button;
  var Top := Pad;
  { the icons, clipped to their lane }
  var LaneLeft := NameWidth + ArrowWidth;
  var LaneRight := ClientWidth - ArrowWidth;
  var Tile := MulDiv(18, CurrentPPI, 96);
  for var Index := 0 to High(FClasses) do
  begin
    var Left := ItemLeft(Index);
    if (Left + Size <= LaneLeft) or (Left >= LaneRight) then
      Continue;
    var ItemRect := Rect(Left, Top, Left + Size, Top + Size);
    if Index = FPicked then
      ACanvas.FillRoundRect(ItemRect, MulDiv(4, CurrentPPI, 96), Accent, 0.22)
    else if Index = FHot then
      ACanvas.FillRoundRect(ItemRect, MulDiv(4, CurrentPPI, 96), TextColor, 0.08);
    var TileLeft := Left + (Size - Tile) div 2;
    var TileTop := Top + (Size - Tile) div 2;
    var Icon := FPalette.IconFor(FClasses[Index]);
    if Assigned(Icon) then
      Icon.Draw(ACanvas, TileLeft, TileTop, Tile, TextColor)
    else
    begin
      { no icon: the name's first letter after the T, on a tile }
      var Name := FClasses[Index].ClassName;
      var Letter := if (Length(Name) > 1) and (Name[1] = 'T') then Name[2] else Name[1];
      ACanvas.FillRoundRect(Rect(TileLeft, TileTop, TileLeft + Tile, TileTop + Tile), MulDiv(3, CurrentPPI, 96), Accent, 0.16);
      ACanvas.SetFont(FontName, FontSize * 0.85, True);
      ACanvas.DrawTextRect(Rect(TileLeft, TileTop, TileLeft + Tile, TileTop + Tile), Letter, taCenter, Accent, 1, 0);
    end;
  end;
  { the category's name and its drop mark over the scrolled icons }
  var NameRect := Rect(0, 0, NameWidth, ClientHeight - 1);
  ACanvas.FillRect(NameRect, Theme('bg'));
  if FHot = -2 then
    ACanvas.FillRoundRect(Rect(Pad, Top, NameWidth - Pad, Top + Size), MulDiv(4, CurrentPPI, 96), TextColor, 0.08);
  ACanvas.SetFont(FontName, FontSize, True);
  ACanvas.DrawTextRect(Rect(Pad * 3, 0, NameWidth - Pad - Tile, ClientHeight), FPage, taLeftJustify, TextColor);
  ACanvas.SetFont('Segoe Fluent Icons', FontSize * 0.7);
  ACanvas.DrawTextRect(Rect(NameWidth - Pad - Tile, 0, NameWidth - Pad, ClientHeight), #$E70D, taCenter, Muted, 1, 0);
  ACanvas.DrawLine(NameWidth - 1, Top, NameWidth - 1, Top + Size, Theme('border'));
  { the arrows when the icons go past the bar }
  if Overflows then
  begin
    var Arrow := ArrowWidth;
    ACanvas.FillRect(Rect(NameWidth, 0, NameWidth + Arrow, ClientHeight - 1), Theme('bg'));
    ACanvas.FillRect(Rect(ClientWidth - Arrow, 0, ClientWidth, ClientHeight - 1), Theme('bg'));
    ACanvas.DrawTextRect(Rect(NameWidth, 0, NameWidth + Arrow, ClientHeight), #$E76B, taCenter,
      if FScroll > 0 then TextColor else Muted, 1, 0);
    ACanvas.DrawTextRect(Rect(ClientWidth - Arrow, 0, ClientWidth, ClientHeight), #$E76C, taCenter,
      if FScroll < MaxScroll then TextColor else Muted, 1, 0);
  end;
end;

procedure TIdePaletteBar.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if AButton <> mbLeft then
    Exit;
  var Hit := HitAt(AX, AY);
  FPressed := -1;
  FDragging := False;
  case Hit of
    -2:
      if Assigned(FOnPages) then
      begin
        var Below := ClientToScreen(Point(0, ClientHeight));
        FOnPages(Self, Below.X, Below.Y);
      end;
    -3:
      ScrollTo(FScroll - 3 * (Button + Pad));
    -4:
      ScrollTo(FScroll + 3 * (Button + Pad));
  else
    if Hit >= 0 then
    begin
      FPressed := Hit;
      FPressX := AX;
      FPressY := AY;
      FPicked := Hit;
      Invalidate;
      if Assigned(FOnPick) then
        FOnPick(Self, FClasses[Hit]);
    end;
  end;
end;

procedure TIdePaletteBar.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  var Hit := HitAt(AX, AY);
  if Hit <> FHot then
  begin
    FHot := Hit;
    Invalidate;
  end;
  { a few pixels with the button down: a drag (the pointer says so) }
  if (FPressed >= 0) and (ssLeft in AShift) and not FDragging and ((Abs(AX - FPressX) > 4) or (Abs(AY - FPressY) > 4)) then
  begin
    FDragging := True;
    Cursor := crDrag;
  end;
end;

procedure TIdePaletteBar.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if AButton = mbRight then
  begin
    if Assigned(FOnMenu) then
    begin
      var At := ClientToScreen(Point(AX, AY));
      FOnMenu(Self, At.X, At.Y);
    end;
    Exit;
  end;
  var Dropped := FDragging and (FPressed >= 0) and (FPressed <= High(FClasses));
  var DroppedClass := if Dropped then FClasses[FPressed] else nil;
  FDragging := False;
  FPressed := -1;
  Cursor := crDefault;
  { let go outside the bar (on the form): the component goes there }
  if Dropped and ((AX < 0) or (AY < 0) or (AX >= Width) or (AY >= Height)) and Assigned(FOnDrop) then
  begin
    FPicked := -1;
    Invalidate;
    FPalette.Used(DroppedClass);
    FOnDrop(Self, DroppedClass, ClientToScreen(Point(AX, AY)));
  end;
end;

procedure TIdePaletteBar.DblClick;
begin
  inherited;
  if (FPicked >= 0) and (FPicked <= High(FClasses)) and Assigned(FOnPlace) then
  begin
    var Placed := FClasses[FPicked];
    FPicked := -1;
    Invalidate;
    FPalette.Used(Placed);
    FOnPlace(Self, Placed);
  end;
end;

function TIdePaletteBar.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  ScrollTo(FScroll - Round(AWheelDelta / 120 * 2 * (Button + Pad)));
  Result := True;
end;

procedure TIdePaletteBar.CMMouseLeave(var AMsg: TMessage);
begin
  inherited;
  if FHot <> -1 then
  begin
    FHot := -1;
    Invalidate;
  end;
end;

procedure TIdePaletteBar.CMHintShow(var AMsg: TCMHintShow);
begin
  var Hit := HitAt(AMsg.HintInfo.CursorPos.X, AMsg.HintInfo.CursorPos.Y);
  if Hit < 0 then
  begin
    inherited;
    Exit;
  end;
  var Description := if Assigned(FPalette.DescriptionOf) then FPalette.DescriptionOf(FClasses[Hit]) else '';
  AMsg.HintInfo.HintStr := FClasses[Hit].ClassName + (if Description <> '' then sLineBreak + Description else '');
  { the icon's rectangle: the next icon asks again }
  var Left := ItemLeft(Hit);
  AMsg.HintInfo.CursorRect := Rect(Left, Pad, Left + Button, Pad + Button);
  AMsg.HintInfo.ReshowTimeout := 0;
  AMsg.Result := 0;
end;

end.
