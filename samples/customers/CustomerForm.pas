unit CustomerForm;

{ The customers screen: business rules only. Layout and bindings are in
  CustomerForm.form, its look in CustomerForm.css. }

interface

uses
  SysUtils, Classes, Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Base.StdCtrls, Vcl.Labels, Vcl.Buttons, Vcl.Edit, Vcl.Grid, Vcl.Grids, Vcl.FormFile,
  Vcl.DataWindow;

type
  TCustomerForm = class(TForm)
  published
    TitleBar: TTitleBar;
    Title: TLabel;
    RetrieveButton: TButton;
    AddButton: TButton;
    SaveButton: TButton;
    SearchLabel: TLabel;
    SearchEdit: TEdit;
    ThemeButton: TButton;
    Grid: TGrid;
    Status: TLabel;
    Customers: TDataWindow;
    procedure RetrieveClick(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure ThemeClick(Sender: TObject);
    procedure CustomersRetrieved(Sender: TObject);
    procedure CustomersUpdated(Sender: TObject);
    procedure CustomersError(Sender: TObject);
  end;

var
  CustomerFormInstance: TCustomerForm;

implementation

{$embedstr CustomerFormDef 'CustomerForm.form'}
{$embedstr CustomerFormCss 'CustomerForm.css'}

const
  SchemeNames: array[TColorScheme] of string = ('시스템', '라이트', '다크');

{ system -> light -> dark -> system }
procedure TCustomerForm.ThemeClick(Sender: TObject);
begin
  Application.ColorScheme := if Application.ColorScheme = High(TColorScheme) then Low(TColorScheme)
    else Succ(Application.ColorScheme);
  ThemeButton.Caption := SchemeNames[Application.ColorScheme];
  Status.Caption := $'테마: {SchemeNames[Application.ColorScheme]}' +
    (if DarkScheme then ' (어둡게)' else ' (밝게)');
end;

procedure TCustomerForm.RetrieveClick(Sender: TObject);
begin
  Status.Caption := '조회 중...';
  Customers.Retrieve;
end;

procedure TCustomerForm.AddClick(Sender: TObject);
begin
  Grid.SetFocus;
  Customers.InsertRow;
  Status.Caption := '새 행을 입력한 뒤 저장하세요.';
end;

procedure TCustomerForm.SaveClick(Sender: TObject);
begin
  if Grid.Editing then
    Grid.CommitEdit;
  if Customers.ModifiedCount = 0 then
  begin
    Status.Caption := '바뀐 내용이 없습니다.';
    Exit;
  end;
  Status.Caption := $'{Customers.ModifiedCount}건 저장 중...';
  Customers.Update;
end;

procedure TCustomerForm.SearchChange(Sender: TObject);
var
  Row: Integer;
begin
  if SearchEdit.Text = '' then
    Exit;
  Row := Customers.FindRow('name', SearchEdit.Text);
  if Row >= 0 then
    Status.Caption := $'{SearchEdit.Text}: {Row + 1}번째 행'
  else
    Status.Caption := $'{SearchEdit.Text}: 없음';
end;

procedure TCustomerForm.CustomersRetrieved(Sender: TObject);
begin
  Status.Caption := $'{Customers.RowCount}건 조회했습니다.';
end;

procedure TCustomerForm.CustomersUpdated(Sender: TObject);
begin
  Status.Caption := '저장했습니다.';
end;

procedure TCustomerForm.CustomersError(Sender: TObject);
begin
  Status.Caption := '오류: ' + Customers.LastError;
end;

initialization
  RegisterFormDef(TCustomerForm, CustomerFormDef, 'CustomerForm.form');
  RegisterFormStyle(TCustomerForm, CustomerFormCss, 'CustomerForm.css');

end.
