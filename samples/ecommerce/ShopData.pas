unit ShopData;

{ The shop's database and the queries the forms show. A detail query names its master's data source in MasterSource:
  its :id is the master's current record. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Data.DB,
  Data.Sql.Components,
  Vcl.Base.ExtCtrls;
{$ENDREGION}

type
  TShopModule = class(TDataModule)
  published
    Database: TDatabase;
    Customers: TQuery;
    CustomerSource: TDataSource;
    CustomerOrders: TQuery;
    CustomerOrderSource: TDataSource;
    Orders: TQuery;
    OrderSource: TDataSource;
    OrderItems: TQuery;
    OrderItemSource: TDataSource;
    Products: TQuery;
    ProductSource: TDataSource;
    Reviews: TQuery;
    ReviewSource: TDataSource;
    MonthlySales: TQuery;
    MonthlySalesSource: TDataSource;
  public
    { False: AFileName is not there }
    function OpenShop(const AFileName: string): Boolean;
    { '' all: a part of the name or the e-mail }
    procedure SearchCustomers(const AText: string);
    { '' all }
    procedure FilterOrders(const AStatus: string);
    { '' all: a part of the name or the brand }
    procedure SearchProducts(const AText: string);
    { the monthly sales as the chart's figure (ECharts option) }
    function SalesFigure: string;
  end;

var
  ShopModule: TShopModule;

implementation

{$R *.form}

function TShopModule.OpenShop(const AFileName: string): Boolean;
begin
  { SQLite would make an empty database in its place }
  if not FileExists(AFileName) then
    Exit(False);
  Database.DatabaseName := AFileName;
  Database.Connected := True;
  SearchCustomers('');
  CustomerOrders.Open;
  FilterOrders('');
  OrderItems.Open;
  SearchProducts('');
  Reviews.Open;
  MonthlySales.Open;
  Result := True;
end;

procedure TShopModule.SearchCustomers(const AText: string);
begin
  Customers.Close;
  Customers.ParamByName('search').AsString := '%' + AText + '%';
  Customers.Open;
end;

procedure TShopModule.FilterOrders(const AStatus: string);
begin
  Orders.Close;
  Orders.ParamByName('status').AsString := if AStatus = '' then '%' else AStatus;
  Orders.Open;
end;

procedure TShopModule.SearchProducts(const AText: string);
begin
  Products.Close;
  Products.ParamByName('search').AsString := '%' + AText + '%';
  Products.Open;
end;

function TShopModule.SalesFigure: string;
begin
  var Months := '';
  var Amounts := '';
  MonthlySales.DisableControls;
  try
    MonthlySales.First;
    while not MonthlySales.Eof do
    begin
      var Separator := if Months = '' then '' else ',';
      Months := Months + Separator + '"' + MonthlySales.FieldByName('month').AsString + '"';
      { millions of won: the axis stays readable }
      Amounts := Amounts + Separator + IntToStr(MonthlySales.FieldByName('revenue').AsLargeInt div 1000000);
      MonthlySales.Next;
    end;
    MonthlySales.First;
  finally
    MonthlySales.EnableControls;
  end;
  Result := '{"title":{"text":"월별 매출 (백만 원)"},"tooltip":{"trigger":"axis"},' +
    '"xAxis":{"type":"category","data":[' + Months + ']},"yAxis":{"type":"value"},' +
    '"series":[{"name":"매출","type":"bar","data":[' + Amounts + ']}]}';
end;

end.
