unit MainUnit;

{ The shop's window: a tab for each of customers, orders, products and sales. The data is ShopModule's. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.Base.ExtCtrls,
  Vcl.PageControl,
  Vcl.Panel,
  Vcl.Splitter,
  Vcl.Labels,
  Vcl.Edit,
  Vcl.ComboBox,
  Vcl.DBGrids,
  Vcl.Chart;
{$ENDREGION}

type
  TMainForm = class(TForm)
  published
    Pages: TPageControl;
    CustomerPage: TPageTabSheet;
    CustomerBar: TPanel;
    CustomerSearchLabel: TLabel;
    CustomerSearch: TEdit;
    CustomerOrderGrid: TDbGrid;
    CustomerSplitter: TSplitter;
    CustomerGrid: TDbGrid;
    OrderPage: TPageTabSheet;
    OrderBar: TPanel;
    OrderStatusLabel: TLabel;
    OrderStatus: TComboBox;
    OrderItemGrid: TDbGrid;
    OrderSplitter: TSplitter;
    OrderGrid: TDbGrid;
    ProductPage: TPageTabSheet;
    ProductBar: TPanel;
    ProductSearchLabel: TLabel;
    ProductSearch: TEdit;
    ReviewGrid: TDbGrid;
    ProductSplitter: TSplitter;
    ProductGrid: TDbGrid;
    SalesPage: TPageTabSheet;
    SalesChart: TChart;
    SalesSplitter: TSplitter;
    SalesGrid: TDbGrid;
    procedure CustomerSearchChange(ASender: TObject);
    procedure OrderStatusChange(ASender: TObject);
    procedure ProductSearchChange(ASender: TObject);
  public
    { the database beside the program's folders opened and shown }
    procedure OpenShop;
  end;

var
  MainForm: TMainForm;

implementation

{$REGION 'uses'}
uses
  Vcl.Dialogs,
  ShopData;
{$ENDREGION}

{$R *.form}

{ data\ecommerce-ko.db beside the program or in a folder above it (the project's, when run from out\) }
function FindDatabase: string;
begin
  var Folder := ExtractFilePath(ParamStr(0));
  for var I := 0 to 2 do
  begin
    Result := Folder + 'data\ecommerce-ko.db';
    if FileExists(Result) then
      Exit;
    Folder := ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
  end;
  Result := ExtractFilePath(ParamStr(0)) + 'data\ecommerce-ko.db';
end;

procedure TMainForm.OpenShop;
begin
  var FileName := FindDatabase;
  if not ShopModule.OpenShop(FileName) then
  begin
    ShowMessage('데이터베이스가 없습니다.' + sLineBreak + FileName);
    Exit;
  end;
  SalesChart.FigureJson.Text := ShopModule.SalesFigure;
end;

procedure TMainForm.CustomerSearchChange(ASender: TObject);
begin
  ShopModule.SearchCustomers(CustomerSearch.Text);
end;

procedure TMainForm.OrderStatusChange(ASender: TObject);
begin
  { the first item is every status }
  ShopModule.FilterOrders(if OrderStatus.ItemIndex <= 0 then '' else OrderStatus.Text);
end;

procedure TMainForm.ProductSearchChange(ASender: TObject);
begin
  ShopModule.SearchProducts(ProductSearch.Text);
end;

end.
