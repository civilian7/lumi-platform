unit MainUnit;

{ The form has no data of its own: everything it shows comes from CustomerModule. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Forms,
  Vcl.Labels,
  Vcl.DBGrids,
  Vcl.DbNavigator,
  Vcl.DataControls;
{$ENDREGION}

type
  TMainForm = class(TForm)
  published
    Navigator: TDbNavigator;
    CustomerGrid: TDbGrid;
    NameLabel: TLabel;
    NameEdit: TDbEdit;
    CityLabel: TLabel;
    CityEdit: TDbEdit;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.form}

end.
