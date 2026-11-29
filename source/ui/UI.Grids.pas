unit UI.Grids;

{ Data grid on the windowless foundation, bound to a TGridSource (the data
  window implements it). Editing: F2, Enter or typing starts editing the
  current cell; Enter commits, Escape cancels. Modified rows are marked.

  CSS: Grid, and its parts Grid::header, ::gridline (border-color),
  ::row-selected, ::row-modified, ::indicator, ::indicator-modified,
  ::cell-focus (border-color). }

interface

uses
  SysUtils, Classes, Win32.UI.Input.KeyboardAndMouse, UI.Styles, UI.Graphics, UI.Controls;

type
  { What a grid needs from its data. Any thread may call DataChanged. }
  TGridSource = class(TComponent)
  private
    FListeners: TList;
  protected
    procedure DataChanged;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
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

  TGrid = class(TControl)
  private
    FSource: TGridSource;
    FRow, FCol: Integer;
    FTopRow: Integer;
    FEditing: Boolean;
    FEditText: string;
    FCaretOn: Boolean;
    procedure SetSource(AValue: TGridSource);
    function VisibleRows: Integer;
    procedure MoveTo(ARow, ACol: Integer);
    function ColLeft(ACol: Integer): Single;
    procedure HitTest(X, Y: Single; out ARow, ACol: Integer);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Paint(ACanvas: TCanvas); override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure DoubleClick(X, Y: Single); override;
    procedure MouseWheel(ADelta: Integer); override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure KeyChar(AChar: WideChar); override;
    procedure Tick; override;
  public
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginEdit;
    procedure CommitEdit;
    procedure CancelEdit;
    property Row: Integer read FRow;
    property Col: Integer read FCol;
    property Editing: Boolean read FEditing;
  published
    property DataSource: TGridSource read FSource write SetSource;
  end;

implementation

uses
  UI.FormFile;

const
  RowH = 28;
  HeaderH = 30;
  IndicatorW = 22;

{ TGridSource }

constructor TGridSource.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FListeners := TList.Create;
end;

destructor TGridSource.Destroy;
begin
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

type
  TControlAccess = class(TControl);

procedure TGridSource.DataChanged;
var
  I: Integer;
begin
  UILock;
  try
    for I := 0 to FListeners.Count - 1 do
      TControlAccess(FListeners[I]).Changed;
  finally
    UIUnlock;
  end;
end;

{ TGrid }

constructor TGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  SetBounds(0, 0, 400, 240);
end;

destructor TGrid.Destroy;
begin
  SetSource(nil);
  inherited Destroy;
end;

procedure TGrid.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FSource) then
    FSource := nil;
end;

procedure TGrid.SetSource(AValue: TGridSource);
begin
  if FSource = AValue then
    Exit;
  if Assigned(FSource) then
  begin
    FSource.RemoveListener(Self);
    FSource.RemoveFreeNotification(Self);
  end;
  FSource := AValue;
  if Assigned(FSource) then
  begin
    FSource.AddListener(Self);
    FSource.FreeNotification(Self);
  end;
  FRow := 0;
  FCol := 0;
  FTopRow := 0;
  Changed;
end;

function TGrid.VisibleRows: Integer;
begin
  Result := Trunc((Height - HeaderH) / RowH);
  if Result < 1 then Result := 1;
end;

function TGrid.ColLeft(ACol: Integer): Single;
var
  I: Integer;
begin
  Result := IndicatorW;
  for I := 0 to ACol - 1 do
    Result := Result + FSource.ColWidth(I);
end;

procedure TGrid.MoveTo(ARow, ACol: Integer);
var
  Rows: Integer;
begin
  if not Assigned(FSource) then
    Exit;
  if FEditing then
    CommitEdit;
  Rows := FSource.RowCount;
  if ARow >= Rows then ARow := Rows - 1;
  if ARow < 0 then ARow := 0;
  if ACol >= FSource.ColCount then ACol := FSource.ColCount - 1;
  if ACol < 0 then ACol := 0;
  FRow := ARow;
  FCol := ACol;
  if FRow < FTopRow then FTopRow := FRow;
  if FRow >= FTopRow + VisibleRows then FTopRow := FRow - VisibleRows + 1;
  Changed;
end;

procedure TGrid.HitTest(X, Y: Single; out ARow, ACol: Integer);
var
  I: Integer;
  L: Single;
begin
  ARow := -1;
  ACol := -1;
  if not Assigned(FSource) or (Y < HeaderH) then
    Exit;
  ARow := FTopRow + Trunc((Y - HeaderH) / RowH);
  if ARow >= FSource.RowCount then
    ARow := -1;
  L := IndicatorW;
  for I := 0 to FSource.ColCount - 1 do
  begin
    if (X >= L) and (X < L + FSource.ColWidth(I)) then
    begin
      ACol := I;
      Exit;
    end;
    L := L + FSource.ColWidth(I);
  end;
end;

procedure TGrid.Paint(ACanvas: TCanvas);
var
  R, C, Rows, Cols: Integer;
  Y, X, W: Single;
  S, Head, Line, Sel, Modified, Ind, IndMod, CellFocus, Row: TStyle;
  Text: string;
begin
  S := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, S);
  if not Assigned(FSource) then
    Exit;
  Head := ComputedStyle('header');
  Line := ComputedStyle('gridline');
  Sel := ComputedStyle('row-selected');
  Modified := ComputedStyle('row-modified');
  Ind := ComputedStyle('indicator');
  IndMod := ComputedStyle('indicator-modified');
  CellFocus := ComputedStyle('cell-focus');
  Rows := FSource.RowCount;
  Cols := FSource.ColCount;
  { header }
  ACanvas.FillRect(0, 0, Width, HeaderH, Head.Background);
  for C := 0 to Cols - 1 do
  begin
    X := ColLeft(C);
    W := FSource.ColWidth(C);
    ACanvas.DrawText(FSource.ColTitle(C), X + 6, 0, W - 12, HeaderH, Head);
    ACanvas.FillRect(X + W - 1, 0, 1, HeaderH, Line.BorderColor);
  end;
  ACanvas.FillRect(0, HeaderH - 1, Width, 1, Head.BorderColor);
  { rows }
  for R := FTopRow to Rows - 1 do
  begin
    Y := HeaderH + (R - FTopRow) * RowH;
    if Y > Height then Break;
    Row := S;
    if FSource.RowModified(R) then Row := Modified;
    if R = FRow then Row := Sel;
    if Row.Background.A > 0 then
      ACanvas.FillRect(0, Y, Width, RowH, Row.Background);
    if FSource.RowModified(R) then
      ACanvas.DrawText('*', 0, Y, IndicatorW, RowH, IndMod)
    else if R = FRow then
      ACanvas.DrawText('▸', 0, Y, IndicatorW, RowH, Ind);
    for C := 0 to Cols - 1 do
    begin
      X := ColLeft(C);
      W := FSource.ColWidth(C);
      if (R = FRow) and (C = FCol) and FEditing then
      begin
        ACanvas.FillRect(X, Y, W, RowH, S.Background);
        ACanvas.FrameRect(X, Y, W, RowH, CellFocus.BorderColor, 2);
        ACanvas.DrawText(FEditText, X + 6, Y, W - 12, RowH, Row);
        if FCaretOn then
          ACanvas.FillRect(X + 6 + ACanvas.TextWidth(FEditText, Row), Y + 6, 1, RowH - 12, Row.Color);
      end
      else
      begin
        Text := FSource.Cell(R, C);
        ACanvas.DrawText(Text, X + 6, Y, W - 12, RowH, Row);
        if (R = FRow) and (C = FCol) and Focused then
          ACanvas.FrameRect(X, Y, W, RowH, CellFocus.BorderColor, 1);
      end;
      ACanvas.FillRect(X + W - 1, Y, 1, RowH, Line.BorderColor);
    end;
    ACanvas.FillRect(0, Y + RowH - 1, Width, 1, Line.BorderColor);
  end;
  { the border again, over the rows }
  ACanvas.FrameRect(0, 0, Width, Height, S.BorderColor, S.BorderWidth, S.BorderRadius);
end;

procedure TGrid.MouseDown(X, Y: Single; AShift: TShiftState);
var
  R, C: Integer;
begin
  HitTest(X, Y, R, C);
  if (R >= 0) and (C >= 0) then
    MoveTo(R, C);
end;

procedure TGrid.DoubleClick(X, Y: Single);
begin
  MouseDown(X, Y, []);
  BeginEdit;
end;

procedure TGrid.MouseWheel(ADelta: Integer);
var
  MaxTop: Integer;
begin
  if not Assigned(FSource) then
    Exit;
  FTopRow := FTopRow - ADelta div 40;
  MaxTop := FSource.RowCount - VisibleRows;
  if FTopRow > MaxTop then FTopRow := MaxTop;
  if FTopRow < 0 then FTopRow := 0;
  Changed;
end;

procedure TGrid.BeginEdit;
begin
  if not Assigned(FSource) or (FSource.RowCount = 0) or FSource.ColReadOnly(FCol) then
    Exit;
  FEditText := FSource.Cell(FRow, FCol);
  FEditing := True;
  FCaretOn := True;
  Changed;
end;

procedure TGrid.CommitEdit;
begin
  if not FEditing then
    Exit;
  FEditing := False;
  if FEditText <> FSource.Cell(FRow, FCol) then
    FSource.SetCell(FRow, FCol, FEditText);
  Changed;
end;

procedure TGrid.CancelEdit;
begin
  FEditing := False;
  Changed;
end;

procedure TGrid.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  if FEditing then
  begin
    case AKey of
      VK_RETURN: begin CommitEdit; MoveTo(FRow + 1, FCol); end;
      VK_ESCAPE: CancelEdit;
      VK_BACK:
        if FEditText <> '' then
        begin
          SetLength(FEditText, Length(FEditText) - 1);
          Changed;
        end;
    end;
    Exit;
  end;
  case AKey of
    VK_UP: MoveTo(FRow - 1, FCol);
    VK_DOWN: MoveTo(FRow + 1, FCol);
    VK_LEFT: MoveTo(FRow, FCol - 1);
    VK_RIGHT: MoveTo(FRow, FCol + 1);
    VK_PRIOR: MoveTo(FRow - VisibleRows, FCol);
    VK_NEXT: MoveTo(FRow + VisibleRows, FCol);
    VK_HOME: MoveTo(0, FCol);
    VK_END: if Assigned(FSource) then MoveTo(FSource.RowCount - 1, FCol);
    VK_F2, VK_RETURN: BeginEdit;
  end;
end;

procedure TGrid.KeyChar(AChar: WideChar);
begin
  if not FEditing then
  begin
    BeginEdit;
    if not FEditing then
      Exit;
    FEditText := '';
  end;
  FEditText := FEditText + AChar;
  Changed;
end;

procedure TGrid.Tick;
begin
  if FEditing then
  begin
    FCaretOn := not FCaretOn;
    Changed;
  end;
end;

function TGrid.AutomationKind: TAutomationKind; begin Result := akDataGrid; end;
function TGrid.AutomationName: string; begin Result := ''; end;

initialization
  RegisterFormClasses([TGrid], 'Data Controls');

end.
