unit Vcl.Grids;

{ What a grid shows: a TGridSource (the data window implements it). The grid itself is the standard one
  (Vcl.Grid's TGrid, in the controls package): its DataSource takes a source, reads and writes the cells
  through it and is told when the data changed. }

interface

uses
  SysUtils, Classes, Vcl.Base.Controls;

type
  { A control that shows a grid source: told on the UI thread when the data changed (rows, columns, values). }
  IGridSourceListener = interface
    ['{6F1C2B7E-3D0A-4E57-9B8C-2A41D5E9F013}']
    procedure GridSourceChanged;
  end;

  { What a grid needs from its data. Any thread may call DataChanged. }
  TGridSource = class(TComponent)
  private
    FListeners: TList;
    FPending: Boolean;
  protected
    procedure DataChanged;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { a control (an IGridSourceListener) told of the changes }
    procedure AddListener(AControl: TControl);
    procedure RemoveListener(AControl: TControl);
    function ColCount: Integer; virtual; abstract;
    function ColTitle(ACol: Integer): string; virtual; abstract;
    function ColWidth(ACol: Integer): Single; virtual; abstract;
    function ColReadOnly(ACol: Integer): Boolean; virtual; abstract;
    function RowCount: Integer; virtual; abstract;
    function Cell(ARow, ACol: Integer): string; virtual; abstract;
    procedure SetCell(ARow, ACol: Integer; const AValue: string); virtual; abstract;
    function RowModified(ARow: Integer): Boolean; virtual; abstract;
  end;

implementation

{$REGION 'uses'}
uses
  Vcl.Base.Forms;
{$ENDREGION}

var
  { the sources not yet freed: a change told later finds whether its source is still there }
  LiveSources: TList;

constructor TGridSource.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FListeners := TList.Create;
  UILock;
  try
    LiveSources.Add(Self);
  finally
    UIUnlock;
  end;
end;

destructor TGridSource.Destroy;
begin
  UILock;
  try
    LiveSources.Remove(Self);
  finally
    UIUnlock;
  end;
  FreeAndNil(FListeners);
  inherited Destroy;
end;

procedure TGridSource.AddListener(AControl: TControl);
begin
  UILock;
  try
    if FListeners.IndexOf(AControl) < 0 then
      FListeners.Add(AControl);
  finally
    UIUnlock;
  end;
end;

procedure TGridSource.RemoveListener(AControl: TControl);
begin
  UILock;
  try
    if Assigned(FListeners) then
      FListeners.Remove(AControl);
  finally
    UIUnlock;
  end;
end;

{ the listeners told once on the UI thread, however many changes came before it ran }
procedure TGridSource.DataChanged;
begin
  UILock;
  try
    if FPending then
      Exit;
    FPending := True;
  finally
    UIUnlock;
  end;

  var Source := Self;
  Vcl.Base.Forms.Queue(
    procedure
    begin
      var Listeners: TArray<TControl> := nil;
      UILock;
      try
        if LiveSources.IndexOf(Source) < 0 then
          Exit;
        Source.FPending := False;
        for var Index := 0 to Source.FListeners.Count - 1 do
          Listeners := Listeners + [TControl(Source.FListeners[Index])];
      finally
        UIUnlock;
      end;

      for var Listener in Listeners do
      begin
        var Shown: IGridSourceListener;
        if Supports(Listener, IGridSourceListener, Shown) then
          Shown.GridSourceChanged;
      end;
    end);
end;

initialization
  LiveSources := TList.Create;

finalization
  FreeAndNil(LiveSources);

end.
