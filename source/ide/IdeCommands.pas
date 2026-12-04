unit IdeCommands;

{ The IDE's command router: a menu command's id and what it does, put in place by the shell's Bind* routines -
  one entry each, found by its id (no chain of ifs) }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Generics.Collections, IdeMenus;
{$ENDREGION}

type
  { a handler serving several commands: it is told which one runs }
  TCommandRoute = reference to procedure(const AId: string);

  TCommandRouter = class
  private
    FActions: TDictionary<string, TCommandAction>;
  public
    constructor Create;
    destructor Destroy; override;

    { AId runs AAction; an id routed twice is a mistake (raises) }
    procedure Route(const AId: string; const AAction: TCommandAction); overload;
    { each of AIds runs ARoute with its own id }
    procedure Route(const AIds: array of string; const ARoute: TCommandRoute); overload;

    { what AId runs; nil: nothing routed }
    function ActionFor(const AId: string): TCommandAction;
    { the ids routed, sorted }
    function Ids: TArray<string>;
  end;

implementation

{$REGION 'uses'}
uses
  System.Classes;
{$ENDREGION}

constructor TCommandRouter.Create;
begin
  inherited Create;
  FActions := TDictionary<string, TCommandAction>.Create;
end;

destructor TCommandRouter.Destroy;
begin
  FActions.Free;
  inherited;
end;

procedure TCommandRouter.Route(const AId: string; const AAction: TCommandAction);
begin
  if FActions.ContainsKey(AId) then
    raise EArgumentException.Create($'command routed twice: {AId}');

  FActions.Add(AId, AAction);
end;

{ the closure made here, not in Route's loop: one made in a loop body shares the loop's variables (the last id) }
function BoundRoute(const ARoute: TCommandRoute; const AId: string): TCommandAction;
begin
  Result := procedure begin ARoute(AId); end;
end;

procedure TCommandRouter.Route(const AIds: array of string; const ARoute: TCommandRoute);
begin
  for var Id in AIds do
    Route(Id, BoundRoute(ARoute, Id));
end;

function TCommandRouter.ActionFor(const AId: string): TCommandAction;
begin
  if not FActions.TryGetValue(AId, Result) then
    Result := nil;
end;

function TCommandRouter.Ids: TArray<string>;
begin
  var Sorted := autofree TStringList.Create;
  for var Id in FActions.Keys do
    Sorted.Add(Id);
  Sorted.Sort;

  Result := Sorted.ToStringArray;
end;

end.
