unit DemoForm;

{ The CSS demo screen: the look is in app.css (the application); the layout is in DemoForm.form. }

interface

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Labels, Vcl.Buttons, Vcl.Edit,
  Vcl.Grid, Vcl.Grids, Vcl.ListBox, Vcl.FormFile, Vcl.DataWindow;

type
  TDemoForm = class(TForm)
  published
    Title: TLabel;
    Link: TLabel;
    Note: TLabel;
    NameLabel: TLabel;
    NameEdit: TEdit;
    AmountLabel: TLabel;
    AmountEdit: TEdit;
    SaveButton: TButton;
    CancelButton: TButton;
    Grid: TGrid;
    Picks: TListBox;
    Orders: TDataWindow;
  public
    { sample rows for the grid and the list }
    procedure Fill;
  end;

var
  DemoFormInstance: TDemoForm;

implementation

{$R *.form}

procedure AddOrder(ASource: TDataWindow; const ACustomer, ATotal: string);
begin
  var LRow := ASource.InsertRow;
  ASource.SetCell(LRow, 0, IntToStr(LRow + 1));
  ASource.SetCell(LRow, 1, ACustomer);
  ASource.SetCell(LRow, 2, ATotal);
end;

procedure TDemoForm.Fill;
begin
  AddOrder(Orders, 'Hanbit Trading', '12,400');
  AddOrder(Orders, 'Mirae Foods', '8,150');
  AddOrder(Orders, 'Daon Logistics', '23,990');
  AddOrder(Orders, 'Sori Audio', '5,300');
  Picks.Items.Add('Seoul');
  Picks.Items.Add('Busan');
  Picks.Items.Add('Daegu');
  Picks.Items.Add('Gwangju');
end;

end.
