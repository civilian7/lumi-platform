unit IdeSplash;

{ lumiStudio's splash (Delphi's): the product's name and codename on a dark field, Seoul at the right -
  Namsan with its tower over the city at dusk, for the codename - the version and build under the name,
  and a status line at the bottom that says what the start is doing. Painted, no images: sharp at any
  DPI. }

interface

uses
  System.UITypes, System.SysUtils, System.Classes, System.Types, System.Math, Winapi.Windows, Winapi.Messages,
  Vcl.WinControls, Vcl.Controls, Vcl.Direct2D;

type
  TIdeSplash = class(TCustomControl)
  private
    FTitle: string;
    FCodename: string;
    FDetail: string;
    FStatus: string;
    procedure SetStatus(const AValue: string);
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Title: string read FTitle write FTitle;
    property Codename: string read FCodename write FCodename;
    { the version and the build, under the name }
    property Detail: string read FDetail write FDetail;
    { what the start does now: drawn at once (the start does not pump messages between its steps) }
    property Status: string read FStatus write SetStatus;
    { a click on it: the IDE hides it then (it stays until clicked) }
    property OnClick;
  end;

  { About's badge (Delphi's helmet): the program's icon - Blaise Pascal's portrait - as large as the control }
  TIdeEmblem = class(TCustomControl)
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  end;

  { About's backdrop: the splash's Namsan, its tower and the city, faint in one grey at the bottom right, under the
    text }
  TIdeSeoulBackdrop = class(TCustomControl)
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  end;

implementation

const
  { the field: deep blue-grey, lighter toward the bottom; the codename in blue }
  FieldTop = TColor($3A2A1E);
  FieldBottom = TColor($5A4330);
  AccentBlue = TColor($E0A040);
  TextWhite = TColor($FFFFFF);
  TextMuted = TColor($D8C8B8);
  { the hill a shade over the sky, the city darker in front, the lit tower pale, its lights warm }
  HillColor = TColor($6A5240);
  CityColor = TColor($24190F);
  TowerColor = TColor($E8DDD2);
  WarmLight = TColor($60C8FF);
  { the ground line: just over the status rule }
  Ground = 262;

constructor TIdeSplash.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTitle := 'lumiStudio';
end;

procedure TIdeSplash.SetStatus(const AValue: string);
begin
  FStatus := AValue;
  Invalidate;
  { painted now: the start is busy and the message loop has not begun }
  if HandleAllocated then
    UpdateWindow(Handle);
end;

{ Namsan, its tower and the city, in the 560 x 320 frame scaled by AUnit, its corner at AOriginX, AOriginY; AFade
  times each part's opacity, AMono (not clNone) every part in that one colour }
procedure PaintSeoul(ACanvas: TD2DCanvas; AUnit: Single; AOriginX: Single = 0; AOriginY: Single = 0; AFade: Single = 1;
  AMono: TColor = clNone);

  function At(AX, AY: Single): TPoint;
  begin
    Result := Point(Round(AOriginX + AX * AUnit), Round(AOriginY + AY * AUnit));
  end;

  function Box(ALeft, ATop, ARight, ABottom: Single): TRect;
  begin
    Result := Rect(Round(AOriginX + ALeft * AUnit), Round(AOriginY + ATop * AUnit), Round(AOriginX + ARight * AUnit),
      Round(AOriginY + ABottom * AUnit));
  end;

  function Tint(AColor: TColor): TColor;
  begin
    Result := if AMono <> clNone then AMono else AColor;
  end;

const
  { the city's blocks: left, width, height }
  Blocks: array[0..15, 0..2] of Single = ((300, 14, 18), (316, 10, 30), (328, 16, 22), (346, 12, 38), (360, 18, 26),
    (380, 10, 44), (392, 14, 30), (408, 20, 20), (430, 12, 34), (470, 16, 28), (488, 10, 40), (500, 18, 24),
    (520, 12, 36), (534, 14, 22), (548, 12, 30), (452, 16, 16));
begin
  { Namsan: a long ridge, its top under the tower }
  ACanvas.FillPolygon([At(318, Ground), At(360, 236), At(398, 214), At(430, 203), At(450, 199), At(470, 203),
    At(502, 216), At(536, 230), At(560, 236), At(560, Ground)], Tint(HillColor), 0.75 * AFade);
  { the tower: a base, the tapering shaft, the two decks, the mast and its light }
  ACanvas.FillPolygon([At(443, 201), At(457, 201), At(454, 188), At(446, 188)], Tint(TowerColor), 0.9 * AFade);
  ACanvas.FillPolygon([At(447, 188), At(453, 188), At(451.6, 124), At(448.4, 124)], Tint(TowerColor), 0.9 * AFade);
  ACanvas.FillRoundRect(Box(439, 115, 461, 124), Round(3 * AUnit), Tint(TowerColor), 0.95 * AFade);
  ACanvas.FillRoundRect(Box(442, 106, 458, 115), Round(3 * AUnit), Tint(TowerColor), 0.95 * AFade);
  ACanvas.FillRect(Box(447.5, 92, 452.5, 106), Tint(TowerColor), 0.9 * AFade);
  ACanvas.FillRect(Box(449.3, 58, 450.7, 92), Tint(TowerColor), 0.9 * AFade);
  { the decks' windows lit }
  ACanvas.FillRect(Box(441, 118.5, 459, 120.5), Tint(WarmLight), 0.85 * AFade);
  ACanvas.FillRect(Box(444, 109.5, 456, 111), Tint(WarmLight), 0.7 * AFade);
  ACanvas.FillGlow(At(450, 58).X, At(450, 58).Y, Round(7 * AUnit), Tint(TColor($5050FF)), 0.9 * AFade);
  { the city in front, a few windows lit }
  for var Index := 0 to High(Blocks) do
  begin
    var Left := Blocks[Index, 0];
    var Width := Blocks[Index, 1];
    var Height := Blocks[Index, 2];
    ACanvas.FillRect(Box(Left, Ground - Height, Left + Width, Ground), Tint(CityColor), 0.92 * AFade);
    if Index mod 3 = 0 then
      ACanvas.FillRect(Box(Left + 3, Ground - Height + 5, Left + 6, Ground - Height + 8), Tint(WarmLight), 0.7 * AFade);
    if Index mod 4 = 1 then
      ACanvas.FillRect(Box(Left + Width - 6, Ground - Height + 11, Left + Width - 3, Ground - Height + 14), Tint(WarmLight), 0.55 * AFade);
  end;
end;

procedure TIdeSplash.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  var Unit_ := CurrentPPI / 96;
  var Margin := Round(40 * Unit_);
  var FontName := Font.Name;
  ACanvas.FillGradientRect(ClientRect, FieldTop, FieldBottom, True);
  PaintSeoul(ACanvas, Unit_);
  { the name, the codename }
  ACanvas.SetFont(FontName, 34, True);
  ACanvas.DrawTextRect(Rect(Margin, Round(64 * Unit_), ClientWidth - Margin, Round(124 * Unit_)), FTitle,
    taLeftJustify, TextWhite, 1, 0);
  ACanvas.SetFont(FontName, 15);
  ACanvas.DrawTextRect(Rect(Margin + Round(3 * Unit_), Round(124 * Unit_), ClientWidth - Margin, Round(152 * Unit_)), FCodename,
    taLeftJustify, AccentBlue, 1, 0);
  { the version and the build }
  ACanvas.SetFont(FontName, 9.5);
  ACanvas.DrawTextRect(Rect(Margin, ClientHeight - Round(84 * Unit_), ClientWidth - Margin, ClientHeight - Round(62 * Unit_)),
    FDetail, taLeftJustify, TextMuted, 1, 0);
  { the status line, over a thin rule }
  ACanvas.DrawLine(Margin, ClientHeight - Round(50 * Unit_), ClientWidth - Margin, ClientHeight - Round(50 * Unit_), TextMuted, 0.35);
  ACanvas.SetFont(FontName, 9);
  ACanvas.DrawTextRect(Rect(Margin, ClientHeight - Round(44 * Unit_), ClientWidth - Margin, ClientHeight - Round(20 * Unit_)),
    FStatus, taLeftJustify, TextWhite, 0.9, 0);
end;

procedure TIdeEmblem.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  { the icon's image nearest the size (the file has 128 and 256), scaled to it }
  var Side := Min(ClientWidth, ClientHeight);
  var Icon := LoadImage(HInstance, 'MAINICON', IMAGE_ICON, Side, Side, LR_DEFAULTCOLOR);
  if Icon = 0 then
    Exit;
  try
    var Picture := ACanvas.CreateBitmapFromHIcon(Icon);
    if Picture <> nil then
      ACanvas.DrawBitmap(Picture, Rect((ClientWidth - Side) div 2, (ClientHeight - Side) div 2, (ClientWidth + Side) div 2,
        (ClientHeight + Side) div 2), 1, bqHighCubic);
  finally
    DestroyIcon(Icon);
  end;
end;

procedure TIdeSeoulBackdrop.DoPaintD2D(ACanvas: TD2DCanvas);
const
  { one grey, in layers: the far ridge palest, Namsan, the tower, the city in front darkest }
  Grey = TColor($6E6E6E);
  Fade = 0.2;
  { the city's blocks over the width (0..1): left, width, height (of the control's height) }
  Blocks: array[0..21, 0..2] of Single = ((0.00, 0.05, 0.07), (0.05, 0.04, 0.11), (0.09, 0.06, 0.08), (0.15, 0.03, 0.14),
    (0.18, 0.05, 0.09), (0.23, 0.04, 0.12), (0.27, 0.06, 0.06), (0.33, 0.04, 0.10), (0.37, 0.05, 0.15), (0.42, 0.04, 0.08),
    (0.46, 0.06, 0.11), (0.52, 0.03, 0.07), (0.55, 0.05, 0.13), (0.60, 0.04, 0.09), (0.64, 0.06, 0.06), (0.70, 0.04, 0.10),
    (0.74, 0.05, 0.08), (0.79, 0.03, 0.12), (0.82, 0.06, 0.07), (0.88, 0.04, 0.10), (0.92, 0.05, 0.13), (0.97, 0.03, 0.08));
var
  Wide, Tall, TowerX, Peak, Scale, Top: Single;

  { a point of the splash's tower drawing (x 439..461, y 58..201): its foot (450, 201) on Namsan's top }
  function At(AX, AY: Single): TPoint;
  begin
    Result := Point(Round(TowerX + (AX - 450) * Scale), Round(Top + AY * Scale));
  end;

  function Box(ALeft, ATop, ARight, ABottom: Single): TRect;
  begin
    var TopLeft := At(ALeft, ATop);
    var BottomRight := At(ARight, ABottom);
    Result := Rect(TopLeft.X, TopLeft.Y, BottomRight.X, BottomRight.Y);
  end;

  { a smooth hill from ALeft to ARight (of the width), its top AHeight over ABase (of the height), at ACrest; closed
    along the bottom }
  function Hill(ALeft, ARight, ACrest, ABase, AHeight: Single): TArray<TPoint>;
  begin
    Result := [Point(Round(ALeft * Wide), Round(Tall))];
    for var Step := 0 to 40 do
    begin
      var X := ALeft + (ARight - ALeft) * Step / 40;
      { the side toward each end its own width: the crest need not be in the middle }
      var Span := if X < ACrest then ACrest - ALeft else ARight - ACrest;
      var Along := Min(1, Abs(X - ACrest) / Span);
      Result := Result + [Point(Round(X * Wide), Round((ABase - AHeight * (0.5 + 0.5 * Cos(Pi * Along))) * Tall))];
    end;
    Result := Result + [Point(Round(ARight * Wide), Round(Tall))];
  end;

begin
  Wide := ClientWidth;
  Tall := ClientHeight;

  { the far ridges, palest }
  ACanvas.FillPolygon(Hill(-0.1, 0.55, 0.2, 0.86, 0.12), Grey, Fade * 0.35);
  ACanvas.FillPolygon(Hill(0.3, 1.1, 0.95, 0.86, 0.1), Grey, Fade * 0.35);

  { Namsan: its long ridge to the right of the text's column, the crest under the tower }
  TowerX := 0.74 * Wide;
  Peak := 0.62;
  ACanvas.FillPolygon(Hill(0.38, 1.12, 0.74, 0.9, 0.9 - Peak), Grey, Fade * 0.6);

  { the tower, half the height: a base, the tapering shaft, the two decks, the mast }
  Scale := Tall * 0.5 / 143;
  Top := Peak * Tall - 201 * Scale + 2;
  ACanvas.FillPolygon([At(442, 201), At(458, 201), At(454.5, 186), At(445.5, 186)], Grey, Fade * 0.9);
  ACanvas.FillPolygon([At(447, 186), At(453, 186), At(451.4, 124), At(448.6, 124)], Grey, Fade * 0.9);
  ACanvas.FillRoundRect(Box(439, 114, 461, 124), Max(1, Round(3 * Scale)), Grey, Fade * 0.95);
  ACanvas.FillRoundRect(Box(442.5, 105, 457.5, 114), Max(1, Round(3 * Scale)), Grey, Fade * 0.95);
  ACanvas.FillRect(Box(447.5, 92, 452.5, 105), Grey, Fade * 0.9);
  ACanvas.FillRect(Box(449.4, 58, 450.6, 92), Grey, Fade * 0.9);

  { the city in front, darkest, along the bottom }
  for var Index := 0 to High(Blocks) do
    ACanvas.FillRect(Rect(Round(Blocks[Index, 0] * Wide), Round(Tall * (1 - Blocks[Index, 2])),
      Round((Blocks[Index, 0] + Blocks[Index, 1]) * Wide) - 2, Round(Tall)), Grey, Fade * 0.75);
end;

end.
