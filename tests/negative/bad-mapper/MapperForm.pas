unit MapperForm;

interface

uses
  Classes, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.FormFile, Data.Sql.Components;

type
  TMapperForm = class(TForm)
  published
    Good, Twice, Broken, NoId: TQuery;
  end;

var
  MapperFormInstance: TMapperForm;

implementation

{$R *.form}

end.
