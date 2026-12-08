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
    FOnRun: TCommandRoute;
  public
    constructor Create;
    destructor Destroy; override;

    { AId runs AAction; an id routed twice is a mistake (raises) }
    procedure Route(const AId: string; const AAction: TCommandAction); overload;
    { each of AIds runs ARoute with its own id }
    procedure Route(const AIds: array of string; const ARoute: TCommandRoute); overload;

    { what AId runs (OnRun told first); nil: nothing routed }
    function ActionFor(const AId: string): TCommandAction;
    { the ids routed, sorted }
    function Ids: TArray<string>;

    { told each command's id as it runs, from a menu, a key, a tool button or the open API (the action.executed
      event) }
    property OnRun: TCommandRoute read FOnRun write FOnRun;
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

{ the action with the router's OnRun in front (OnRun read when it runs: set after the menus are bound) }
function TellingAction(ARouter: TCommandRouter; const AId: string; const AAction: TCommandAction): TCommandAction;
begin
  Result :=
    procedure
    begin
      if Assigned(ARouter.OnRun) then
        ARouter.OnRun(AId);

      AAction();
    end;
end;

function TCommandRouter.ActionFor(const AId: string): TCommandAction;
begin
  if not FActions.TryGetValue(AId, Result) then
    Exit(nil);

  Result := TellingAction(Self, AId, Result);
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
