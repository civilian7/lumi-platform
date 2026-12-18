unit IdeViewZoom;

{ The zoom bar of the model viewer's views (the class diagram, the flowchart): the floating bar of the graph view
  (zoom in, a slider, zoom out, fit, actual size) in the lower right corner. A view calls Paint at the end of its
  drawing and the mouse methods first in its own; each says whether the bar took the mouse. }

interface

{$REGION 'uses'}
uses
  System.Types, Vcl.Direct2D, Vcl.GraphView;
{$ENDREGION}

type
  { the view's zoom to set, keeping the window point (AX, AY) where it is }
  TViewZoomEvent = procedure(AZoom: Single; AX, AY: Integer) of object;
  TViewFitEvent = procedure of object;
  TViewZoomNow = function: Single of object;

  TViewZoomBar = class
  private
    FBar: TZoomBar;
    FZoom: TViewZoomEvent;
    FFit: TViewFitEvent;
    FZoomNow: TViewZoomNow;
    FClient: TRect;
    FPPI: Integer;
    FFontName: string;
  public
    constructor Create(AMinZoom, AMaxZoom: Single; AZoom: TViewZoomEvent; AFit: TViewFitEvent;
      AZoomNow: TViewZoomNow);
    destructor Destroy; override;
    procedure Paint(ACanvas: TD2DCanvas; const AFontName: string; AZoom: Single; const AClient: TRect; APPI: Integer);
    { True when the bar took the press, the move or the release (the view leaves it alone); ARedraw: the bar's hot
      button changed, the view draws again }
    function MouseDown(AX, AY: Integer): Boolean;
    function MouseMove(AX, AY: Integer; out ARedraw: Boolean): Boolean;
    function MouseUp: Boolean;
    function MouseLeave: Boolean;
    { where the slider's thumb is (view coordinates) at a zoom, as last drawn }
    function ThumbPoint(AZoom: Single): TPoint;
  end;

implementation

const
  ZoomStep = 1.25;

constructor TViewZoomBar.Create(AMinZoom, AMaxZoom: Single; AZoom: TViewZoomEvent; AFit: TViewFitEvent;
  AZoomNow: TViewZoomNow);
begin
  inherited Create;
  FBar := TZoomBar.Create(AMinZoom, AMaxZoom);
  FBar.BottomRight := True;
  FZoom := AZoom;
  FFit := AFit;
  FZoomNow := AZoomNow;
end;

destructor TViewZoomBar.Destroy;
begin
  FBar.Free;
  inherited Destroy;
end;

function TViewZoomBar.ThumbPoint(AZoom: Single): TPoint;
begin
  Result := FBar.ThumbPoint(AZoom, FClient, FPPI);
end;

procedure TViewZoomBar.Paint(ACanvas: TD2DCanvas; const AFontName: string; AZoom: Single; const AClient: TRect;
  APPI: Integer);
begin
  FClient := AClient;
  FPPI := APPI;
  FFontName := AFontName;
  FBar.Paint(ACanvas, AFontName, AZoom, AClient, APPI);
end;

function TViewZoomBar.MouseDown(AX, AY: Integer): Boolean;
begin
  Result := True;
  var CenterX := (FClient.Left + FClient.Right) div 2;
  var CenterY := (FClient.Top + FClient.Bottom) div 2;
  case FBar.HitTest(AX, AY, FClient, FPPI) of
    zbhIn: FZoom(FZoomNow * ZoomStep, CenterX, CenterY);
    zbhOut: FZoom(FZoomNow / ZoomStep, CenterX, CenterY);
    zbhFit: FFit;
    zbhActual: FZoom(1, CenterX, CenterY);
    zbhTrack:
    begin
      FBar.SliderDrag := True;
      FZoom(FBar.ZoomFromSlider(AY, FClient, FPPI), CenterX, CenterY);
    end;
  else
    Result := False;
  end;
end;

function TViewZoomBar.MouseMove(AX, AY: Integer; out ARedraw: Boolean): Boolean;
begin
  ARedraw := False;
  if FBar.SliderDrag then
  begin
    FZoom(FBar.ZoomFromSlider(AY, FClient, FPPI), (FClient.Left + FClient.Right) div 2,
      (FClient.Top + FClient.Bottom) div 2);
    Exit(True);
  end;
  var Hit := FBar.HitTest(AX, AY, FClient, FPPI);
  Result := Hit <> zbhNone;
  if Hit <> FBar.Hover then
  begin
    FBar.Hover := Hit;
    ARedraw := True;
  end;
end;

function TViewZoomBar.MouseUp: Boolean;
begin
  Result := FBar.SliderDrag;
  FBar.SliderDrag := False;
end;

function TViewZoomBar.MouseLeave: Boolean;
begin
  Result := FBar.Hover <> zbhNone;
  FBar.Hover := zbhNone;
end;

end.
