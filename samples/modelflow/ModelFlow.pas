program ModelFlow;

{ Model View and Flowchart sample (a console program): open it in lumiStudio, then
  - View > Model View: the classes, or the units and what they use; unit / project / group in the tool bar
  - a unit's Model tab (under the editor): that unit's classes
  - View > Flowchart with the caret inside a routine (Orders.pas: TOrder.Discount, TOrder.Ship) }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Generics.Collections, Shapes, Orders;

begin
  var Origin: TPoint2D;
  Origin.X := 0;
  Origin.Y := 0;
  var List := TShapeList.Create;
  try
    List.Add(TCircle.Create(Origin, 2));
    List.Add(TRectangle.Create(Origin, 3, 4));
    List.Add(TSquare.Create(Origin, 5));
    for var Shape in List do
      Shape.Draw;
    WriteLn('total area ', List.TotalArea:0:2, ', largest ', List.Largest.Name);
    var Offer := TShapeOffer.Create(List.Largest);
    try
      WriteLn('offer ', CurrToStr(Offer.Price(2)));
    finally
      Offer.Free;
    end;
  finally
    List.Free;
  end;

  var Order := TOrder.Create;
  var Stock := TDictionary<string, Integer>.Create;
  try
    Order.Add('bolt', 12, 0.5);
    Order.Add('nut', 4, 0.25);
    Stock.Add('bolt', 20);
    Stock.Add('nut', 2);
    Order.State := osPaid;
    WriteLn('total ', CurrToStr(Order.Total), ', discount ', CurrToStr(Order.Discount(4)));
    WriteLn('shipped: ', Order.Ship(Stock), ' (', Order.StateText, ')');
  finally
    Stock.Free;
    Order.Free;
  end;
end.
