unit CustomerData;

{ The data and the menu the forms share: a table in memory (its rows are in the form file), its data source and a
  popup menu. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Data.DB,
  Vcl.MemTable,
  Vcl.Bar,
  Vcl.Base.ExtCtrls;
{$ENDREGION}

type
  TCustomerModule = class(TDataModule)
  published
    Customers: TMemTable;
    CustomerSource: TDataSource;
    GridMenu: TPopupMenu;
    procedure FirstItemClick(ASender: TObject);
    procedure LastItemClick(ASender: TObject);
  end;

var
  CustomerModule: TCustomerModule;

implementation

{$R *.form}

procedure TCustomerModule.FirstItemClick(ASender: TObject);
begin
  Customers.First;
end;

procedure TCustomerModule.LastItemClick(ASender: TObject);
begin
  Customers.Last;
end;

end.
