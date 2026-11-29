unit IdeSplash;

{ lumiStudio's splash (Delphi's): the product's name and codename on a dark field, the version and build
  under them, and a status line at the bottom that says what the start is doing. Painted, no images:
  sharp at any DPI. }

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
  end;

implementation

const
  { the field: deep blue-grey, lighter toward the bottom; the accent stroke and the codename in blue }
  FieldTop = TColor($3A2A1E);
  FieldBottom = TColor($5A4330);
  AccentBlue = TColor($E0A040);
  TextWhite = TColor($FFFFFF);
  TextMuted = TColor($D8C8B8);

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

procedure TIdeSplash.DoPaintD2D(ACanvas: TSCD2DCanvas);
begin
  var Unit_ := CurrentPPI / 96;
  var Margin := Round(40 * Unit_);
  var FontName := Font.Name;
  ACanvas.FillGradientRect(ClientRect, FieldTop, FieldBottom, True);
  { the accent stroke at the left }
  ACanvas.FillRect(Rect(0, 0, Round(6 * Unit_), ClientHeight), AccentBlue);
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
