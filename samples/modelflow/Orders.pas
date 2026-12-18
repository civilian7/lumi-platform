unit Orders;

{ Model View sample: a second unit that uses the first; routines for the Flowchart view (View > Flowchart, with the
  caret inside a routine): loops, branches, case, try and the flow of one variable through them. }

interface

uses
  System.SysUtils, System.Generics.Collections, Shapes;

type
  TOrderState = (osNew, osPaid, osShipped, osCancelled);

  TOrderLine = record
    Item: string;
    Quantity: Integer;
    Price: Currency;
  end;

  TOrder = class
  private
    FLines: TList<TOrderLine>;
    FState: TOrderState;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const AItem: string; AQuantity: Integer; APrice: Currency);
    function Total: Currency;
    function Discount(ACustomerYears: Integer): Currency;
    function Ship(AStock: TDictionary<string, Integer>): Boolean;
    function StateText: string;
    property State: TOrderState read FState write FState;
  end;

  { a shape that is sold: the second unit's class that uses the first unit's }
  TShapeOffer = class
  private
    FShape: TShape;
  public
    constructor Create(AShape: TShape);
    function Price(APerSquareUnit: Currency): Currency;
  end;

implementation

constructor TOrder.Create;
begin
  inherited Create;
  FLines := TList<TOrderLine>.Create;
end;

destructor TOrder.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TOrder.Add(const AItem: string; AQuantity: Integer; APrice: Currency);
begin
  var Line: TOrderLine;
  Line.Item := AItem;
  Line.Quantity := AQuantity;
  Line.Price := APrice;
  FLines.Add(Line);
end;

function TOrder.Total: Currency;
begin
  Result := 0;
  for var Line in FLines do
    Result := Result + Line.Quantity * Line.Price;
end;

{ the flow of Rate and Result through branches and a loop }
function TOrder.Discount(ACustomerYears: Integer): Currency;
begin
  var Rate := 0;
  if ACustomerYears >= 10 then
    Rate := 15
  else if ACustomerYears >= 3 then
    Rate := 5;
  Result := 0;
  for var Line in FLines do
  begin
    if Line.Quantity >= 10 then
      Inc(Rate);
    Result := Result + Line.Quantity * Line.Price * Rate / 100;
  end;
  while Result > 500 do
    Result := Result - 50;
  if State = osCancelled then
    Result := 0;
end;

{ a loop with an early exit, a try and a case }
function TOrder.Ship(AStock: TDictionary<string, Integer>): Boolean;
begin
  Result := False;
  var Missing := 0;
  for var Line in FLines do
  begin
    var Available: Integer;
    if not AStock.TryGetValue(Line.Item, Available) then
      Available := 0;
    if Available < Line.Quantity then
    begin
      Inc(Missing);
      Continue;
    end;
    AStock[Line.Item] := Available - Line.Quantity;
  end;
  if Missing > 0 then
    Exit;
  try
    case FState of
      osNew:
        raise Exception.Create('not paid');
      osPaid:
        FState := osShipped;
      osShipped, osCancelled:
        Exit;
    end;
    Result := True;
  except
    on E: Exception do
      WriteLn('ship failed: ', E.Message);
  end;
end;

function TOrder.StateText: string;
begin
  case FState of
    osNew: Result := 'new';
    osPaid: Result := 'paid';
    osShipped: Result := 'shipped';
  else
    Result := 'cancelled';
  end;
end;

constructor TShapeOffer.Create(AShape: TShape);
begin
  inherited Create;
  FShape := AShape;
end;

function TShapeOffer.Price(APerSquareUnit: Currency): Currency;
begin
  Result := FShape.Area * APerSquareUnit;
end;

end.
