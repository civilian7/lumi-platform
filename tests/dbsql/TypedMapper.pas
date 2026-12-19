// Made from the mapper XML by Data.Sql.MapperGen - do not edit, make it again.
unit TypedMapper;

interface

uses
  System.SysUtils, Data.Sql.Components;

const
  TypedFindId = 'typed.find';
  TypedByIdsId = 'typed.byIds';
  TypedLooseId = 'typed.loose';

type
  TTypedFindParams = record
  private
    FQuery: TQuery;
  public
    procedure SetCity(const AValue: string);
    procedure SetMinId(const AValue: Int64);
  end;

  TTypedFindRow = record
    Id: Int64;
    Name: string;
  end;

  TTypedByIdsParams = record
  private
    FQuery: TQuery;
  public
    procedure SetIds(const AValues: TArray<Int64>);
  end;

  TTypedLooseParams = record
  private
    FQuery: TQuery;
  public
    procedure SetName(const AValue: Variant);
  end;

function TypedFind(AQuery: TQuery): TTypedFindParams;
function TypedFindRow(AQuery: TQuery): TTypedFindRow;
function TypedByIds(AQuery: TQuery): TTypedByIdsParams;
function TypedLoose(AQuery: TQuery): TTypedLooseParams;

implementation

function TypedFind(AQuery: TQuery): TTypedFindParams;
begin
  AQuery.Mapper.Active := True;
  AQuery.Mapper.StatementId := TypedFindId;
  Result.FQuery := AQuery;
end;

procedure TTypedFindParams.SetCity(const AValue: string);
begin
  FQuery.ParamByName('city').AsString := AValue;
end;

procedure TTypedFindParams.SetMinId(const AValue: Int64);
begin
  FQuery.ParamByName('minId').AsLargeInt := AValue;
end;

function TypedFindRow(AQuery: TQuery): TTypedFindRow;
begin
  Result.Id := AQuery.FieldByName('Id').AsLargeInt;
  Result.Name := AQuery.FieldByName('Name').AsString;
end;

function TypedByIds(AQuery: TQuery): TTypedByIdsParams;
begin
  AQuery.Mapper.Active := True;
  AQuery.Mapper.StatementId := TypedByIdsId;
  Result.FQuery := AQuery;
end;

procedure TTypedByIdsParams.SetIds(const AValues: TArray<Int64>);
begin
  FQuery.SetParamList('ids', AValues);
end;

function TypedLoose(AQuery: TQuery): TTypedLooseParams;
begin
  AQuery.Mapper.Active := True;
  AQuery.Mapper.StatementId := TypedLooseId;
  Result.FQuery := AQuery;
end;

procedure TTypedLooseParams.SetName(const AValue: Variant);
begin
  FQuery.ParamByName('name').Value := AValue;
end;

end.
