unit IdeSplash;

{ lumiStudio's splash (Delphi's): the product's name and codename on a dark field, Seoul at the right -
  Namsan with its tower over the city at dusk, for the codename - the version and build under the name,
  and a status line at the bottom that says what the start is doing. Painted, no images: sharp at any
  DPI. }

interface

uses
  System.UITypes, System.SysUtils, System.Classes, System.Types, System.Math, Winapi.Windows, Winapi.Messages,
  Vcl.Controls, SCBase, SCDirect2D;

type
  TIdeSplash = class(TSCCustomControl)
  private
    FTitle: string;
    FCodename: string;
    FDetail: string;
    FStatus: string;
    procedure SetStatus(const AValue: string);
    { Namsan, its tower and the city, in the 560 x 320 frame scaled by AUnit }
    procedure PaintSeoul(ACanvas: TSCD2DCanvas; AUnit: Single);
  protected
    procedure DoPaintD2D(ACanvas: TSCD2DCanvas); override;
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

implementation

const
  { the field: deep blue-grey, lighter toward the bottom; the accent stroke and the codename in blue }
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

procedure TIdeSplash.PaintSeoul(ACanvas: TSCD2DCanvas; AUnit: Single);

  function At(AX, AY: Single): TPoint;
  begin
    Result := Point(Round(AX * AUnit), Round(AY * AUnit));
  end;

  function Box(ALeft, ATop, ARight, ABottom: Single): TRect;
  begin
    Result := Rect(Round(ALeft * AUnit), Round(ATop * AUnit), Round(ARight * AUnit), Round(ABottom * AUnit));
  end;

const
  { the city's blocks: left, width, height }
  Blocks: array[0..15, 0..2] of Single = ((300, 14, 18), (316, 10, 30), (328, 16, 22), (346, 12, 38), (360, 18, 26),
    (380, 10, 44), (392, 14, 30), (408, 20, 20), (430, 12, 34), (470, 16, 28), (488, 10, 40), (500, 18, 24),
    (520, 12, 36), (534, 14, 22), (548, 12, 30), (452, 16, 16));
begin
  { Namsan: a long ridge, its top under the tower }
  ACanvas.FillPolygon([At(318, Ground), At(360, 236), At(398, 214), At(430, 203), At(450, 199), At(470, 203),
    At(502, 216), At(536, 230), At(560, 236), At(560, Ground)], HillColor, 0.75);
  { the tower: a base, the tapering shaft, the two decks, the mast and its light }
  ACanvas.FillPolygon([At(443, 201), At(457, 201), At(454, 188), At(446, 188)], TowerColor, 0.9);
  ACanvas.FillPolygon([At(447, 188), At(453, 188), At(451.6, 124), At(448.4, 124)], TowerColor, 0.9);
  ACanvas.FillRoundRect(Box(439, 115, 461, 124), Round(3 * AUnit), TowerColor, 0.95);
  ACanvas.FillRoundRect(Box(442, 106, 458, 115), Round(3 * AUnit), TowerColor, 0.95);
  ACanvas.FillRect(Box(447.5, 92, 452.5, 106), TowerColor, 0.9);
  ACanvas.FillRect(Box(449.3, 58, 450.7, 92), TowerColor, 0.9);
  { the decks' windows lit }
  ACanvas.FillRect(Box(441, 118.5, 459, 120.5), WarmLight, 0.85);
  ACanvas.FillRect(Box(444, 109.5, 456, 111), WarmLight, 0.7);
  ACanvas.FillGlow(Round(450 * AUnit), Round(58 * AUnit), Round(7 * AUnit), TColor($5050FF), 0.9);
  { the city in front, a few windows lit }
  for var Index := 0 to High(Blocks) do
  begin
    var Left := Blocks[Index, 0];
    var Width := Blocks[Index, 1];
    var Height := Blocks[Index, 2];
    ACanvas.FillRect(Box(Left, Ground - Height, Left + Width, Ground), CityColor, 0.92);
    if Index mod 3 = 0 then
      ACanvas.FillRect(Box(Left + 3, Ground - Height + 5, Left + 6, Ground - Height + 8), WarmLight, 0.7);
    if Index mod 4 = 1 then
      ACanvas.FillRect(Box(Left + Width - 6, Ground - Height + 11, Left + Width - 3, Ground - Height + 14), WarmLight, 0.55);
  end;
end;

procedure TIdeSplash.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var Unit_ := CurrentPPI / 96;
  var Margin := Round(40 * Unit_);
  var FontName := Font.Name;
  ACanvas.FillGradientRect(ClientRect, FieldTop, FieldBottom, True);
  { the accent stroke at the left }
  ACanvas.FillRect(Rect(0, 0, Round(6 * Unit_), ClientHeight), AccentBlue);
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

end.
