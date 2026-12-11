unit ExitOrderProbe;

{ A unit with state of its own, freed in its finalization, and a component that needs it when destroyed (as a database
  component needs its connection pool). What the application owns must be destroyed before the units end. }

interface

{$REGION 'uses'}
uses
  SysUtils,
  Classes;
{$ENDREGION}

type
  TExitProbe = class(TComponent)
  public
    { written when destroyed }
    ReportFile: string;
    destructor Destroy; override;
  end;

implementation

var
  GUnitState: TStringList;

destructor TExitProbe.Destroy;
begin
  var Report := TStringList.Create;
  try
    Report.Add(if GUnitState <> nil then 'state=alive' else 'state=gone');
    Report.SaveToFile(ReportFile, TEncoding.UTF8);
  finally
    Report.Free;
  end;
  inherited Destroy;
end;

initialization
  GUnitState := TStringList.Create;

finalization
  FreeAndNil(GUnitState);

end.
