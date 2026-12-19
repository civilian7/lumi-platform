unit IdeFlowView;

{ A routine's flowchart (Insight.Flow) drawn with the IDE's canvas: the statements top down - boxes for actions, a
  diamond for a decision, a loop's way back on its left, a branch's two columns, a try in frames - zoomed
  (Ctrl+wheel) and scrolled, and a double click goes to the statement's line. With a name chosen the boxes that write
  it and read it stand out and a dashed line runs from each definition to the reads it reaches. IDE-only. }

interface

uses
  System.UITypes, System.SysUtils, System.Classes, System.Types, System.Math, System.Generics.Collections,
  Winapi.Windows, Winapi.Messages, Vcl.WinControls, Vcl.Controls, Vcl.Direct2D, Vcl.ScrollControl, Vcl.Themes,
  Insight.Flow, IdeViewZoom;

type
  TFlowNavigateEvent = procedure(ASender: TObject; ALine: Integer) of object;

  TFlowShape = (fsPill, fsBox, fsDiamond, fsJump, fsFrame);

  TFlowItem = record
    Rect: TRect;
    Shape: TFlowShape;
    Text: string;
    { the reads and writes, as words }
    Data: string;
    NodeId: Integer;
    Line: Integer;
  end;

  TFlowLine = record
    Points: TArray<TPoint>;
    Caption: string;
    Arrow: Boolean;
    Dashed: Boolean;
  end;

  TFlowView = class(TScrollControl)
  private
    FChart: TFlowChart;
    FItems: TArray<TFlowItem>;
    FLines: TArray<TFlowLine>;
    FLayoutDirty, FFitPending: Boolean;
    FLogicalWidth, FLogicalHeight: Integer;
    FZoom: Single;
    FZoomBar: TViewZoomBar;
    FSelected: Integer;
    { the statement the caret is at: its line, the box drawn for it, whether it is to be scrolled into view }
    FCurrentLine, FCurrent: Integer;
    FRevealPending: Boolean;
    FVariable: string;
    FShowData: Boolean;
    FOnNavigate: TFlowNavigateEvent;
    FCanvas: TD2DCanvas;
    procedure Layout(ACanvas: TD2DCanvas);
    procedure SetZoom(AValue: Single; AAnchorX, AAnchorY: Integer);
    function CurrentZoom: Single;
    { where the zoom bar floats: inside the scroll bars (which lie over the window's edges) }
    function ZoomBarArea: TRect;
    function Scaled(AValue: Integer): Integer;
    function ToScreen(const APoint: TPoint): TPoint;
    function ItemAt(AX, AY: Integer): Integer;
    function ItemOfNode(ANodeId: Integer): Integer;
    procedure SetVariable(const AValue: string);
    procedure SetCurrentLine(AValue: Integer);
    procedure ResolveCurrent;
    procedure SetShowData(AValue: Boolean);
    procedure DrawRounded(ACanvas: TD2DCanvas; const APoints: TArray<TPoint>; AColor: TColor);
    procedure DrawArrowHead(ACanvas: TD2DCanvas; const ATip, AFrom: TPoint; AColor: TColor);
    procedure DrawItem(ACanvas: TD2DCanvas; const AItem: TFlowItem; AIndex: Integer);
    procedure DrawDataLines(ACanvas: TD2DCanvas);
    function FitText(const AText: string; AMaxWidth: Integer): string;
    function DataText(ANode: TFlowNode): string;
    { layout, in logical pixels: a block's or node's size, then its place }
    function MeasureBlock(ABlock: TFlowBlock): TSize;
    function MeasureNode(ANode: TFlowNode): TSize;
    function PlaceBlock(ABlock: TFlowBlock; ACenterX, ATop: Integer): Boolean;
    function PlaceNode(ANode: TFlowNode; ACenterX, ATop: Integer): Boolean;
    procedure AddItem(const ARect: TRect; AShape: TFlowShape; const AText, AData: string; ANodeId, ALine: Integer);
    procedure AddLine(const APoints: array of TPoint; const ACaption: string; AArrow: Boolean; ADashed: Boolean = False);
    function BoxWidth(ANode: TFlowNode): Integer;
    function BoxHeight(ANode: TFlowNode): Integer;
    function DiamondWidth(ANode: TFlowNode): Integer;
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
    function DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean; override;
    procedure MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the chart shown (this view owns it from here; nil clears) }
    { the routine's chart; AKeepView: the same routine edited, so its zoom and scroll stay }
    procedure SetChart(AChart: TFlowChart; AKeepView: Boolean = False);
    procedure FitToWindow;
    procedure ZoomBy(AFactor: Single);
    { the middle of the box of the statement at a source line (in the control's pixels); (-1, -1) when none }
    function PointOfLine(ALine: Integer): TPoint;
    { the zoom slider's thumb (in the control's pixels) }
    function ZoomThumb: TPoint;
    property Chart: TFlowChart read FChart;
    { the name whose writes and reads are marked ('' none) }
    property Variable: string read FVariable write SetVariable;
    { the source line of the caret: the box of its statement is marked and brought into view }
    property CurrentLine: Integer read FCurrentLine write SetCurrentLine;
    { the reads and writes under each box }
    property ShowData: Boolean read FShowData write SetShowData;
    property Zoom: Single read FZoom;
    property OnNavigate: TFlowNavigateEvent read FOnNavigate write FOnNavigate;

  public
    function AutomationKind: TAutomationKind; override;
  end;

implementation

const
  MinZoom = 0.2;
  MaxZoom = 3.0;
  GapY = 26;
  GapX = 30;
  FrameTitle = 18;
  FramePad = 10;
  DataLineHeight = 16;
  BoxMinWidth = 90;
  BoxMaxWidth = 300;

constructor TFlowView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FZoom := 1;
  { the bars show whenever the diagram is larger than the window (not only on hover) }
  ScrollBarAutoHide := False;
  FZoomBar := TViewZoomBar.Create(MinZoom, MaxZoom, SetZoom, FitToWindow, CurrentZoom);
  FSelected := -1;
  FCurrent := -1;
  FCurrentLine := -1;
  FLayoutDirty := True;
  FShowData := True;
end;

destructor TFlowView.Destroy;
begin
  FZoomBar.Free;
  FChart.Free;
  inherited;
end;

function TFlowView.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

function TFlowView.ToScreen(const APoint: TPoint): TPoint;
begin
  Result := Point(Round(APoint.X * FZoom) - ScrollLeft, Round(APoint.Y * FZoom) - ScrollTop);
end;

procedure TFlowView.SetChart(AChart: TFlowChart; AKeepView: Boolean);
begin
  if AChart <> FChart then
  begin
    FChart.Free;
    FChart := AChart;
  end;
  FSelected := -1;
  FLayoutDirty := True;
  FFitPending := not AKeepView;
  Invalidate;
end;

procedure TFlowView.SetCurrentLine(AValue: Integer);
begin
  if AValue = FCurrentLine then
    Exit;
  FCurrentLine := AValue;
  FRevealPending := True;
  Invalidate;
end;

{ the box of the last statement at or before the caret's line }
procedure TFlowView.ResolveCurrent;
begin
  FCurrent := -1;
  var BestLine := 0;
  for var I := 0 to High(FItems) do
    if (FItems[I].Shape <> fsFrame) and (FItems[I].Line > 0) and (FItems[I].Line <= FCurrentLine) and
      (FItems[I].Line >= BestLine) then
    begin
      BestLine := FItems[I].Line;
      FCurrent := I;
    end;
  if FRevealPending and (FCurrent >= 0) then
  begin
    FRevealPending := False;
    var Box := FItems[FCurrent].Rect;
    var Top := Round(Box.Top * FZoom) - ScrollTop;
    var Bottom := Round(Box.Bottom * FZoom) - ScrollTop;
    if (Top < 0) or (Bottom > ClientHeight) then
      ScrollTop := Max(0, Round((Box.Top + Box.Bottom) / 2 * FZoom) - ClientHeight div 2);
    var Left := Round(Box.Left * FZoom) - ScrollLeft;
    var Right := Round(Box.Right * FZoom) - ScrollLeft;
    if (Left < 0) or (Right > ClientWidth) then
      ScrollLeft := Max(0, Round((Box.Left + Box.Right) / 2 * FZoom) - ClientWidth div 2);
  end;
end;

procedure TFlowView.SetVariable(const AValue: string);
begin
  if FVariable <> AValue then
  begin
    FVariable := AValue;
    Invalidate;
  end;
end;

procedure TFlowView.SetShowData(AValue: Boolean);
begin
  if FShowData <> AValue then
  begin
    FShowData := AValue;
    FLayoutDirty := True;
    Invalidate;
  end;
end;

{ ---- sizes ---- }

function TFlowView.FitText(const AText: string; AMaxWidth: Integer): string;
begin
  Result := AText;
  if (FCanvas = nil) or (FCanvas.TextWidth(Result) <= AMaxWidth) then
    Exit;
  while (Length(Result) > 1) and (FCanvas.TextWidth(Result + '…') > AMaxWidth) do
    SetLength(Result, Length(Result) - 1);
  Result := Result + '…';
end;

function TFlowView.BoxWidth(ANode: TFlowNode): Integer;
begin
  var Wide := if Assigned(FCanvas) then FCanvas.TextWidth(ANode.Text) + 28 else BoxMinWidth;
  if FShowData and Assigned(FCanvas) then
    Wide := Max(Wide, FCanvas.TextWidth(DataText(ANode)) + 28);
  Result := Min(BoxMaxWidth, Max(BoxMinWidth, Wide));
end;

function TFlowView.BoxHeight(ANode: TFlowNode): Integer;
begin
  Result := 34;
  if FShowData and (DataText(ANode) <> '') then
    Inc(Result, DataLineHeight - 2);
end;

function TFlowView.DiamondWidth(ANode: TFlowNode): Integer;
begin
  var Wide := if Assigned(FCanvas) then FCanvas.TextWidth(ANode.Text) + 56 else 120;
  Result := Min(BoxMaxWidth, Max(120, Wide));
end;

{ the reads and writes of a node, in words }
function TFlowView.DataText(ANode: TFlowNode): string;
begin
  Result := '';
  if Length(ANode.Reads) > 0 then
    Result := '← ' + string.Join(', ', ANode.Reads);
  if Length(ANode.Writes) > 0 then
    Result := Result + (if Result <> '' then '   ' else '') + '→ ' + string.Join(', ', ANode.Writes);
end;

function TFlowView.MeasureBlock(ABlock: TFlowBlock): TSize;
begin
  Result := TSize.Create(0, 0);
  for var Index := 0 to ABlock.Items.Count - 1 do
  begin
    var Size := MeasureNode(ABlock.Items[Index]);
    Result.cx := Max(Result.cx, Size.cx);
    Inc(Result.cy, Size.cy);
    if Index > 0 then
      Inc(Result.cy, GapY);
  end;
end;

function TFlowView.MeasureNode(ANode: TFlowNode): TSize;
begin
  case ANode.Kind of
    fkAction, fkJump:
      Result := TSize.Create(BoxWidth(ANode), BoxHeight(ANode));
    fkIf:
      begin
        var DW := DiamondWidth(ANode);
        var Then_ := MeasureBlock(ANode.Blocks[0]);
        var HasElse := ANode.Blocks.Count > 1;
        var Else_ := if HasElse then MeasureBlock(ANode.Blocks[1]) else TSize.Create(0, 0);
        var Branches := Max(Then_.cy, Else_.cy);
        if HasElse then
          Result.cx := Max(DW, Max(Then_.cx, 40) + GapX + Max(Else_.cx, 40))
        else
          Result.cx := Max(DW, Then_.cx) + 2 * 40;
        { the branches join GapY div 2 under the lower one }
        Result.cy := 54 + GapY + Max(Branches, 12) + GapY;
      end;
    fkWhile, fkFor:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        Result.cx := Max(DiamondWidth(ANode), Body.cx) + 2 * 44;
        Result.cy := 54 + GapY + Max(Body.cy, 12) + 30;
      end;
    fkRepeat:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        Result.cx := Max(DiamondWidth(ANode), Body.cx) + 2 * 44;
        Result.cy := 12 + Max(Body.cy, 12) + GapY + 54;
      end;
    fkCase:
      begin
        var Total := 0;
        var Deepest := 0;
        var HasElse := False;
        for var Arm in ANode.Blocks do
        begin
          var Size := MeasureBlock(Arm);
          Total := Total + Max(Size.cx, 60) + GapX;
          Deepest := Max(Deepest, Size.cy);
          if Arm.Caption = 'else' then
            HasElse := True;
        end;
        if not HasElse then
          Total := Total + 40 + GapX;
        Result.cx := Max(DiamondWidth(ANode), Total - GapX);
        Result.cy := 54 + 14 + 22 + Max(Deepest, 12) + GapY div 2;
      end;
    fkTry:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        Result.cx := Body.cx;
        Result.cy := FrameTitle + 2 * FramePad + Max(Body.cy, 12);
        if ANode.Blocks.Count > 1 then
        begin
          var Handler := MeasureBlock(ANode.Blocks[1]);
          Result.cx := Max(Result.cx, Handler.cx);
          Inc(Result.cy, GapY + FrameTitle + 2 * FramePad + Max(Handler.cy, 12));
        end;
        Inc(Result.cx, 2 * FramePad);
      end;
    fkWith:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        Result.cx := Max(Body.cx, 160) + 2 * FramePad;
        Result.cy := FrameTitle + 2 * FramePad + Max(Body.cy, 12);
      end;
  else
    Result := TSize.Create(BoxMinWidth, 34);
  end;
end;

{ ---- the place of things ---- }

procedure TFlowView.AddItem(const ARect: TRect; AShape: TFlowShape; const AText, AData: string; ANodeId, ALine: Integer);
begin
  var Item: TFlowItem;
  Item.Rect := ARect;
  Item.Shape := AShape;
  Item.Text := AText;
  Item.Data := AData;
  Item.NodeId := ANodeId;
  Item.Line := ALine;
  FItems := FItems + [Item];
  FLogicalWidth := Max(FLogicalWidth, ARect.Right + 40);
  FLogicalHeight := Max(FLogicalHeight, ARect.Bottom + 40);
end;

procedure TFlowView.AddLine(const APoints: array of TPoint; const ACaption: string; AArrow: Boolean; ADashed: Boolean);
begin
  var Line: TFlowLine;
  SetLength(Line.Points, Length(APoints));
  for var Index := 0 to High(APoints) do
    Line.Points[Index] := APoints[Index];
  Line.Caption := ACaption;
  Line.Arrow := AArrow;
  Line.Dashed := ADashed;
  FLines := FLines + [Line];
end;

{ a block's statements down from ATop around ACenterX; False when it ends in a jump (nothing flows out of it) }
function TFlowView.PlaceBlock(ABlock: TFlowBlock; ACenterX, ATop: Integer): Boolean;
begin
  Result := True;
  var Y := ATop;
  for var Index := 0 to ABlock.Items.Count - 1 do
  begin
    var Node := ABlock.Items[Index];
    var Size := MeasureNode(Node);
    if Index > 0 then
    begin
      if Result then
        AddLine([Point(ACenterX, Y - GapY), Point(ACenterX, Y)], '', True);
    end;
    Result := PlaceNode(Node, ACenterX, Y);
    if not Result and (Index < ABlock.Items.Count - 1) then
      { what follows a jump is not reached from above: the line is left out, the statements are drawn }
      Result := False;
    Inc(Y, Size.cy + GapY);
  end;
end;

function TFlowView.PlaceNode(ANode: TFlowNode; ACenterX, ATop: Integer): Boolean;
begin
  Result := True;
  var Size := MeasureNode(ANode);
  case ANode.Kind of
    fkAction, fkJump:
      begin
        var W := BoxWidth(ANode);
        AddItem(Rect(ACenterX - W div 2, ATop, ACenterX + (W - W div 2), ATop + Size.cy),
          if ANode.Kind = fkJump then fsJump else fsBox, FitText(ANode.Text, W - 20),
          if FShowData then DataText(ANode) else '', ANode.Id, ANode.Line);
        Result := ANode.Kind <> fkJump;
      end;
    fkIf:
      begin
        var DW := DiamondWidth(ANode);
        var DiamondBottom := ATop + 54;
        AddItem(Rect(ACenterX - DW div 2, ATop, ACenterX + (DW - DW div 2), DiamondBottom), fsDiamond,
          FitText(ANode.Text, DW - 60), '', ANode.Id, ANode.Line);
        var HasElse := ANode.Blocks.Count > 1;
        var Then_ := MeasureBlock(ANode.Blocks[0]);
        var Else_ := if HasElse then MeasureBlock(ANode.Blocks[1]) else TSize.Create(0, 0);
        var BranchTop := DiamondBottom + GapY;
        var JoinY := ATop + Size.cy - GapY div 2;
        var MiddleY := ATop + 27;
        var ThenX, ElseX: Integer;
        if HasElse then
        begin
          var Total := Max(Then_.cx, 40) + GapX + Max(Else_.cx, 40);
          var Left := ACenterX - Total div 2;
          ThenX := Left + Max(Then_.cx, 40) div 2;
          ElseX := Left + Max(Then_.cx, 40) + GapX + Max(Else_.cx, 40) div 2;
        end
        else
        begin
          ThenX := ACenterX;
          ElseX := ACenterX + Max(DW, Then_.cx) div 2 + 24;
        end;
        { yes: out of the left corner, down into the branch }
        var ThenAlive := True;
        if HasElse then
          AddLine([Point(ACenterX - DW div 2, MiddleY), Point(ThenX, MiddleY), Point(ThenX, BranchTop)], 'yes', True)
        else
          AddLine([Point(ACenterX, DiamondBottom), Point(ACenterX, BranchTop)], 'yes', True);
        if ANode.Blocks[0].Items.Count > 0 then
          ThenAlive := PlaceBlock(ANode.Blocks[0], ThenX, BranchTop)
        else
          ThenAlive := True;
        var ThenBottom := BranchTop + Then_.cy;
        if ThenAlive then
        begin
          if ANode.Blocks[0].Items.Count = 0 then
            AddLine([Point(ThenX, BranchTop), Point(ThenX, JoinY), Point(ACenterX, JoinY)], '', False)
          else
            AddLine([Point(ThenX, ThenBottom), Point(ThenX, JoinY), Point(ACenterX, JoinY)], '', False);
        end;
        var ElseAlive := True;
        if HasElse then
        begin
          AddLine([Point(ACenterX + DW div 2, MiddleY), Point(ElseX, MiddleY), Point(ElseX, BranchTop)], 'no', True);
          if ANode.Blocks[1].Items.Count > 0 then
            ElseAlive := PlaceBlock(ANode.Blocks[1], ElseX, BranchTop);
          if ElseAlive then
            AddLine([Point(ElseX, if ANode.Blocks[1].Items.Count > 0 then BranchTop + Else_.cy else BranchTop),
              Point(ElseX, JoinY), Point(ACenterX, JoinY)], '', False);
        end
        else
          AddLine([Point(ACenterX + DW div 2, MiddleY), Point(ElseX, MiddleY), Point(ElseX, JoinY),
            Point(ACenterX, JoinY)], 'no', False);
        Result := ThenAlive or ElseAlive;
      end;
    fkWhile, fkFor:
      begin
        var DW := DiamondWidth(ANode);
        var DiamondBottom := ATop + 54;
        var MiddleY := ATop + 27;
        AddItem(Rect(ACenterX - DW div 2, ATop, ACenterX + (DW - DW div 2), DiamondBottom), fsDiamond,
          FitText(ANode.Text, DW - 60), '', ANode.Id, ANode.Line);
        var Body := MeasureBlock(ANode.Blocks[0]);
        var BodyTop := DiamondBottom + GapY;
        var BodyHeight := Max(Body.cy, 12);
        var HalfWidth := Max(DW, Body.cx) div 2 + 30;
        var LeftLane := ACenterX - HalfWidth + 8;
        var RightLane := ACenterX + HalfWidth - 8;
        var BodyBottom := BodyTop + BodyHeight;
        var JoinY := BodyBottom + 30;
        AddLine([Point(ACenterX, DiamondBottom), Point(ACenterX, BodyTop)], 'yes', True);
        var BodyAlive := True;
        if ANode.Blocks[0].Items.Count > 0 then
          BodyAlive := PlaceBlock(ANode.Blocks[0], ACenterX, BodyTop);
        if BodyAlive then
          AddLine([Point(ACenterX, BodyBottom), Point(ACenterX, BodyBottom + 14), Point(LeftLane, BodyBottom + 14),
            Point(LeftLane, MiddleY), Point(ACenterX - DW div 2, MiddleY)], '', True);
        AddLine([Point(ACenterX + DW div 2, MiddleY), Point(RightLane, MiddleY), Point(RightLane, JoinY),
          Point(ACenterX, JoinY)], 'done', False);
      end;
    fkRepeat:
      begin
        var DW := DiamondWidth(ANode);
        var Body := MeasureBlock(ANode.Blocks[0]);
        var BodyTop := ATop + 12;
        var BodyHeight := Max(Body.cy, 12);
        var DiamondTop := BodyTop + BodyHeight + GapY;
        var MiddleY := DiamondTop + 27;
        var HalfWidth := Max(DW, Body.cx) div 2 + 30;
        var LeftLane := ACenterX - HalfWidth + 8;
        var BodyAlive := True;
        if ANode.Blocks[0].Items.Count > 0 then
          BodyAlive := PlaceBlock(ANode.Blocks[0], ACenterX, BodyTop);
        AddLine([Point(ACenterX, ATop), Point(ACenterX, BodyTop)], '', False);
        AddItem(Rect(ACenterX - DW div 2, DiamondTop, ACenterX + (DW - DW div 2), DiamondTop + 54), fsDiamond,
          FitText('until ' + ANode.Text, DW - 60), '', ANode.Id, ANode.Line);
        if BodyAlive then
          AddLine([Point(ACenterX, BodyTop + BodyHeight), Point(ACenterX, DiamondTop)], '', True);
        AddLine([Point(ACenterX - DW div 2, MiddleY), Point(LeftLane, MiddleY), Point(LeftLane, ATop + 6),
          Point(ACenterX, ATop + 6)], 'no', True);
      end;
    fkCase:
      begin
        var DW := DiamondWidth(ANode);
        var DiamondBottom := ATop + 54;
        AddItem(Rect(ACenterX - DW div 2, ATop, ACenterX + (DW - DW div 2), DiamondBottom), fsDiamond,
          FitText('case ' + ANode.Text, DW - 60), '', ANode.Id, ANode.Line);
        var BusY := DiamondBottom + 14;
        var ArmTop := BusY + 22;
        var JoinY := ATop + Size.cy - GapY div 2;
        var Widths: TArray<Integer> := nil;
        var HasElse := False;
        var Total := 0;
        for var Arm in ANode.Blocks do
        begin
          Widths := Widths + [Max(MeasureBlock(Arm).cx, 60)];
          Total := Total + Widths[High(Widths)] + GapX;
          if Arm.Caption = 'else' then
            HasElse := True;
        end;
        if not HasElse then
        begin
          Widths := Widths + [40];
          Total := Total + 40 + GapX;
        end;
        Dec(Total, GapX);
        var Left := ACenterX - Total div 2;
        var FirstX := 0;
        var LastX := 0;
        Result := not HasElse;
        for var Index := 0 to High(Widths) do
        begin
          var X := Left + Widths[Index] div 2;
          if Index = 0 then
            FirstX := X;
          LastX := X;
          var Empty := (Index > ANode.Blocks.Count - 1) or (ANode.Blocks[Index].Items.Count = 0);
          var Caption := if Index <= ANode.Blocks.Count - 1 then ANode.Blocks[Index].Caption else '';
          if Empty then
            AddLine([Point(X, BusY), Point(X, JoinY)], Caption, False)
          else
          begin
            AddLine([Point(X, BusY), Point(X, ArmTop)], Caption, True);
            var Alive := PlaceBlock(ANode.Blocks[Index], X, ArmTop);
            if Alive then
              AddLine([Point(X, ArmTop + MeasureBlock(ANode.Blocks[Index]).cy), Point(X, JoinY)], '', False);
            if Alive then
              Result := True;
          end;
          Inc(Left, Widths[Index] + GapX);
        end;
        AddLine([Point(ACenterX, DiamondBottom), Point(ACenterX, BusY)], '', False);
        AddLine([Point(FirstX, BusY), Point(LastX, BusY)], '', False);
        AddLine([Point(FirstX, JoinY), Point(LastX, JoinY)], '', False);
        AddLine([Point(ACenterX, JoinY), Point(ACenterX, JoinY)], '', False);
      end;
    fkTry:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        var FrameWidth := Size.cx;
        var FrameLeft := ACenterX - FrameWidth div 2;
        var BodyFrameHeight := FrameTitle + 2 * FramePad + Max(Body.cy, 12);
        AddItem(Rect(FrameLeft, ATop, FrameLeft + FrameWidth, ATop + BodyFrameHeight), fsFrame, 'try', '', 0, ANode.Line);
        var BodyAlive := True;
        if ANode.Blocks[0].Items.Count > 0 then
          BodyAlive := PlaceBlock(ANode.Blocks[0], ACenterX, ATop + FrameTitle + FramePad);
        var Bottom := ATop + BodyFrameHeight;
        Result := BodyAlive;
        if ANode.Blocks.Count > 1 then
        begin
          var Handler := MeasureBlock(ANode.Blocks[1]);
          var HandlerTop := Bottom + GapY;
          var HandlerHeight := FrameTitle + 2 * FramePad + Max(Handler.cy, 12);
          AddLine([Point(ACenterX, Bottom), Point(ACenterX, HandlerTop)], '', True, ANode.Blocks[1].Caption = 'except');
          AddItem(Rect(FrameLeft, HandlerTop, FrameLeft + FrameWidth, HandlerTop + HandlerHeight), fsFrame,
            ANode.Blocks[1].Caption, '', 0, ANode.Line);
          var HandlerAlive := True;
          if ANode.Blocks[1].Items.Count > 0 then
            HandlerAlive := PlaceBlock(ANode.Blocks[1], ACenterX, HandlerTop + FrameTitle + FramePad);
          Result := BodyAlive or HandlerAlive;
        end;
      end;
    fkWith:
      begin
        var Body := MeasureBlock(ANode.Blocks[0]);
        AddItem(Rect(ACenterX - Size.cx div 2, ATop, ACenterX + (Size.cx - Size.cx div 2), ATop + Size.cy), fsFrame,
          FitText(ANode.Text, Size.cx - 20), '', ANode.Id, ANode.Line);
        if ANode.Blocks[0].Items.Count > 0 then
          Result := PlaceBlock(ANode.Blocks[0], ACenterX, ATop + FrameTitle + FramePad);
      end;
  end;
end;

procedure TFlowView.Layout(ACanvas: TD2DCanvas);
begin
  FLayoutDirty := False;
  FItems := nil;
  FLines := nil;
  FLogicalWidth := 0;
  FLogicalHeight := 0;
  FSelected := -1;
  if (FChart = nil) or (FChart.Failed <> '') then
    Exit;
  FCanvas := ACanvas;
  ACanvas.SetFont(Font.Name, Font.Size * 0.95 * 1);
  try
    var Body := MeasureBlock(FChart.Root);
    var StartW := Min(BoxMaxWidth, Max(140, ACanvas.TextWidth(FChart.RoutineName) + 36));
    var Width_ := Max(Max(Body.cx, StartW), 200);
    var CenterX := Width_ div 2 + 40;
    AddItem(Rect(CenterX - StartW div 2, 20, CenterX + (StartW - StartW div 2), 20 + 30), fsPill,
      FitText(FChart.RoutineName, StartW - 20), '', 0, FChart.Line);
    var Top := 20 + 30 + GapY;
    var Alive := True;
    if FChart.Root.Items.Count > 0 then
    begin
      AddLine([Point(CenterX, 50), Point(CenterX, Top)], '', True);
      Alive := PlaceBlock(FChart.Root, CenterX, Top);
    end;
    var EndTop := Top + Body.cy + (if FChart.Root.Items.Count > 0 then GapY else 0);
    if Alive then
    begin
      AddLine([Point(CenterX, if FChart.Root.Items.Count > 0 then Top + Body.cy else 50), Point(CenterX, EndTop)], '', True);
      AddItem(Rect(CenterX - 40, EndTop, CenterX + 40, EndTop + 28), fsPill, 'end', '', -1, FChart.EndLine);
    end;
    FLogicalWidth := FLogicalWidth + 40;
    if FVariable <> '' then
      Inc(FLogicalWidth, 140);
  finally
    FCanvas := nil;
  end;
end;

{ ---- drawing ---- }

function TFlowView.ItemOfNode(ANodeId: Integer): Integer;
begin
  Result := -1;
  for var Index := 0 to High(FItems) do
    if (FItems[Index].NodeId = ANodeId) and (FItems[Index].Shape <> fsFrame) then
      Exit(Index);
end;

{ a line of straight steps whose corners are rounded (a curve cut into the corner, so the line bends instead of turning
  at a right angle) }
procedure TFlowView.DrawRounded(ACanvas: TD2DCanvas; const APoints: TArray<TPoint>; AColor: TColor);
const
  CurveSteps = 8;
begin
  var Radius := Max(4.0, Scaled(9) * FZoom);
  var Start := APoints[0];
  for var I := 1 to High(APoints) do
  begin
    if I = High(APoints) then
    begin
      ACanvas.DrawLine(Start.X, Start.Y, APoints[I].X, APoints[I].Y, AColor);
      Break;
    end;
    var Corner := APoints[I];
    var LenIn := Hypot(Corner.X - Start.X, Corner.Y - Start.Y);
    var LenOut := Hypot(APoints[I + 1].X - Corner.X, APoints[I + 1].Y - Corner.Y);
    var Cut := Min(Radius, Min(LenIn, LenOut) / 2);
    if Cut < 2 then
    begin
      ACanvas.DrawLine(Start.X, Start.Y, Corner.X, Corner.Y, AColor);
      Start := Corner;
      Continue;
    end;
    var Entry := Point(Round(Corner.X - (Corner.X - Start.X) / LenIn * Cut), Round(Corner.Y - (Corner.Y - Start.Y) / LenIn * Cut));
    var Leave := Point(Round(Corner.X + (APoints[I + 1].X - Corner.X) / LenOut * Cut),
      Round(Corner.Y + (APoints[I + 1].Y - Corner.Y) / LenOut * Cut));
    ACanvas.DrawLine(Start.X, Start.Y, Entry.X, Entry.Y, AColor);
    var Previous := Entry;
    for var Step := 1 to CurveSteps do
    begin
      var U := Step / CurveSteps;
      var Next := Point(Round((1 - U) * (1 - U) * Entry.X + 2 * (1 - U) * U * Corner.X + U * U * Leave.X),
        Round((1 - U) * (1 - U) * Entry.Y + 2 * (1 - U) * U * Corner.Y + U * U * Leave.Y));
      ACanvas.DrawLine(Previous.X, Previous.Y, Next.X, Next.Y, AColor);
      Previous := Next;
    end;
    Start := Leave;
  end;
end;

procedure TFlowView.DrawArrowHead(ACanvas: TD2DCanvas; const ATip, AFrom: TPoint; AColor: TColor);
begin
  var DX := ATip.X - AFrom.X;
  var DY := ATip.Y - AFrom.Y;
  var Length_ := Sqrt(DX * DX + DY * DY);
  if Length_ < 0.5 then
    Exit;
  var UX := DX / Length_;
  var UY := DY / Length_;
  var Size := Max(6, Round(Scaled(8) * FZoom));
  var Base := Point(Round(ATip.X - UX * Size), Round(ATip.Y - UY * Size));
  var Left := Point(Round(Base.X - UY * Size / 2.2), Round(Base.Y + UX * Size / 2.2));
  var Right := Point(Round(Base.X + UY * Size / 2.2), Round(Base.Y - UX * Size / 2.2));
  ACanvas.FillPolygon([ATip, Left, Right], AColor);
end;

procedure TFlowView.DrawItem(ACanvas: TD2DCanvas; const AItem: TFlowItem; AIndex: Integer);
begin
  var Area := Rect(Round(AItem.Rect.Left * FZoom) - ScrollLeft, Round(AItem.Rect.Top * FZoom) - ScrollTop,
    Round(AItem.Rect.Right * FZoom) - ScrollLeft, Round(AItem.Rect.Bottom * FZoom) - ScrollTop);
  if (Area.Right < 0) or (Area.Bottom < 0) or (Area.Left > ClientWidth) or (Area.Top > ClientHeight) then
    Exit;
  var Accent := Theme('accent');
  var Node := if (FChart <> nil) and (AItem.NodeId > 0) then FChart.NodeById(AItem.NodeId) else nil;
  var Writes := (FVariable <> '') and Assigned(Node) and Node.WritesName(FVariable);
  var Reads := (FVariable <> '') and Assigned(Node) and Node.ReadsName(FVariable);
  var Marked := (AIndex = FSelected) or (AIndex = FCurrent);
  var Border := if Marked then Accent else Theme('border.strong');
  var Fill := Theme('bg.card');
  var Radius := Max(3, Round(Scaled(6) * FZoom));
  var Width_ := if Marked or Writes or Reads then 2 else 1;
  if Writes then
    Border := Theme('status.warning')
  else if Reads then
    Border := Accent;
  case AItem.Shape of
    fsFrame:
      begin
        ACanvas.DrawDashedRect(Area, Theme('border'), 5);
        if FZoom >= 0.35 then
        begin
          ACanvas.SetFont(Font.Name, Font.Size * 0.85 * FZoom);
          ACanvas.DrawTextRect(Rect(Area.Left + 6, Area.Top + 2, Area.Right, Area.Top + Round(FrameTitle * FZoom)),
            AItem.Text, taLeftJustify, Theme('text.secondary'), 1, 0);
        end;
        Exit;
      end;
    fsPill:
      begin
        ACanvas.FillRoundRect(Area, (Area.Bottom - Area.Top) div 2, Theme('bg.secondary'));
        ACanvas.DrawRoundRectOutline(Area, (Area.Bottom - Area.Top) div 2, Border, 1, Width_);
      end;
    fsJump:
      begin
        ACanvas.FillRoundRect(Area, Radius, Theme('bg.secondary'));
        ACanvas.DrawRoundRectOutline(Area, Radius, if Writes or Reads then Border else Theme('text.secondary'), 1, Width_);
      end;
    fsBox:
      begin
        ACanvas.FillRoundRect(Area, Radius, Fill);
        ACanvas.DrawRoundRectOutline(Area, Radius, Border, 1, Width_);
      end;
    fsDiamond:
      begin
        var MidX := (Area.Left + Area.Right) div 2;
        var MidY := (Area.Top + Area.Bottom) div 2;
        ACanvas.FillPolygon([Point(MidX, Area.Top), Point(Area.Right, MidY), Point(MidX, Area.Bottom), Point(Area.Left, MidY)], Fill);
        ACanvas.DrawPolygon([Point(MidX, Area.Top), Point(Area.Right, MidY), Point(MidX, Area.Bottom), Point(Area.Left, MidY)], Border);
      end;
  end;
  if FZoom < 0.3 then
    Exit;
  ACanvas.SetFont(Font.Name, Font.Size * 0.95 * FZoom);
  var TextColor := Theme('text');
  if (AItem.Data <> '') and (AItem.Shape = fsBox) and (FZoom >= 0.5) then
  begin
    var DataHeight := Round(DataLineHeight * FZoom);
    ACanvas.DrawTextRect(Rect(Area.Left, Area.Top + 2, Area.Right, Area.Bottom - DataHeight), AItem.Text, taCenter,
      TextColor, 1, 4);
    ACanvas.SetFont(Font.Name, Font.Size * 0.8 * FZoom);
    ACanvas.DrawTextRect(Rect(Area.Left, Area.Bottom - DataHeight - 2, Area.Right, Area.Bottom - 2), AItem.Data,
      taCenter, Theme('text.secondary'), 1, 4);
  end
  else
    ACanvas.DrawTextRect(Area, AItem.Text, taCenter, TextColor, 1, if AItem.Shape = fsDiamond then Round(Area.Width * 0.18) else 4);
end;

procedure TFlowView.DrawDataLines(ACanvas: TD2DCanvas);
begin
  if (FVariable = '') or (FChart = nil) then
    Exit;
  var Lane := 0;
  var Right := FLogicalWidth - 120;
  var Color := Theme('accent');
  for var Node in FChart.Nodes do
  begin
    var UseAt := ItemOfNode(Node.Id);
    if UseAt < 0 then
      Continue;
    for var Reach in Node.Reaching do
    begin
      if not SameText(Reach.Name, FVariable) then
        Continue;
      for var Def in Reach.Defs do
      begin
        var DefAt := if Def = FlowEntry then 0 else ItemOfNode(Def);
        if DefAt < 0 then
          Continue;
        { a box chosen: only the lines into it and out of it }
        if (FSelected >= 0) and (FSelected <> UseAt) and (FSelected <> DefAt) then
          Continue;
        var From := FItems[DefAt].Rect;
        var Target := FItems[UseAt].Rect;
        var LaneX := Right + (Lane mod 14) * 8;
        Inc(Lane);
        var A := ToScreen(Point(From.Right, (From.Top + From.Bottom) div 2));
        var B := ToScreen(Point(LaneX, (From.Top + From.Bottom) div 2));
        var C := ToScreen(Point(LaneX, (Target.Top + Target.Bottom) div 2));
        var D := ToScreen(Point(Target.Right, (Target.Top + Target.Bottom) div 2));
        ACanvas.DrawDashedHLine(Min(A.X, B.X), Max(A.X, B.X), A.Y, Color, 4, 3, 0.8);
        ACanvas.DrawDashedVLine(B.X, Min(B.Y, C.Y), Max(B.Y, C.Y), Color, 4, 3, 0.8);
        ACanvas.DrawDashedHLine(Min(C.X, D.X), Max(C.X, D.X), C.Y, Color, 4, 3, 0.8);
        DrawArrowHead(ACanvas, D, C, Color);
      end;
    end;
  end;
end;

procedure TFlowView.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  if FLayoutDirty then
    Layout(ACanvas);
  if FFitPending and (FLogicalWidth > 0) then
  begin
    FFitPending := False;
    FitToWindow;
  end;
  SetContentSize(Round(FLogicalWidth * FZoom), Round(FLogicalHeight * FZoom));
  ResolveCurrent;
  ACanvas.FillRect(ClientRect, Theme('bg'));
  if (FChart = nil) or (FChart.Failed <> '') or (Length(FItems) = 0) then
    Exit;
  var LineColor := Theme('text.secondary');
  { frames under everything }
  for var Index := 0 to High(FItems) do
    if FItems[Index].Shape = fsFrame then
      DrawItem(ACanvas, FItems[Index], Index);
  for var Line in FLines do
  begin
    var Points := Line.Points;
    if not Line.Dashed and (Length(Points) >= 3) then
    begin
      var OnScreen: TArray<TPoint> := nil;
      for var Corner in Points do
        OnScreen := OnScreen + [ToScreen(Corner)];
      DrawRounded(ACanvas, OnScreen, LineColor);
    end
    else
    for var Step := 0 to High(Points) - 1 do
    begin
      var A := ToScreen(Points[Step]);
      var B := ToScreen(Points[Step + 1]);
      if Line.Dashed and (A.X = B.X) then
        ACanvas.DrawDashedVLine(A.X, Min(A.Y, B.Y), Max(A.Y, B.Y), LineColor, 5, 4)
      else if Line.Dashed and (A.Y = B.Y) then
        ACanvas.DrawDashedHLine(Min(A.X, B.X), Max(A.X, B.X), A.Y, LineColor, 5, 4)
      else
        ACanvas.DrawLine(A.X, A.Y, B.X, B.Y, LineColor);
    end;
    if Line.Arrow and (Length(Points) >= 2) then
      DrawArrowHead(ACanvas, ToScreen(Points[High(Points)]), ToScreen(Points[High(Points) - 1]), LineColor);
    if (Line.Caption <> '') and (FZoom >= 0.5) and (Length(Points) >= 2) then
    begin
      { near the line's start, beside it }
      var Origin := ToScreen(Points[0]);
      var Next := ToScreen(Points[1]);
      var Spot := Point((Origin.X + Next.X) div 2, (Origin.Y + Next.Y) div 2);
      ACanvas.SetFont(Font.Name, Font.Size * 0.8 * FZoom);
      if Origin.Y = Next.Y then
        ACanvas.DrawTextRect(Rect(Spot.X - 24, Spot.Y - Round(15 * FZoom), Spot.X + 24, Spot.Y - 1), Line.Caption,
          taCenter, Theme('text.secondary'), 1, 0)
      else
        ACanvas.DrawTextRect(Rect(Spot.X + 4, Spot.Y - Round(8 * FZoom), Spot.X + 70, Spot.Y + Round(8 * FZoom)), Line.Caption,
          taLeftJustify, Theme('text.secondary'), 1, 0);
    end;
  end;
  for var Index := 0 to High(FItems) do
    if FItems[Index].Shape <> fsFrame then
      DrawItem(ACanvas, FItems[Index], Index);
  DrawDataLines(ACanvas);
  PaintScrollBars(ACanvas);
  FZoomBar.Paint(ACanvas, Font.Name, FZoom, ZoomBarArea, CurrentPPI);
end;

{ ---- mouse ---- }

function TFlowView.ItemAt(AX, AY: Integer): Integer;
begin
  Result := -1;
  var X := (AX + ScrollLeft) / FZoom;
  var Y := (AY + ScrollTop) / FZoom;
  for var Index := High(FItems) downto 0 do
    if (FItems[Index].Shape <> fsFrame) and (X >= FItems[Index].Rect.Left) and (X <= FItems[Index].Rect.Right) and
      (Y >= FItems[Index].Rect.Top) and (Y <= FItems[Index].Rect.Bottom) then
      Exit(Index);
end;

procedure TFlowView.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  var Redraw: Boolean;
  var OnBar := FZoomBar.MouseMove(AX, AY, Redraw);
  if Redraw then
    Invalidate;
  if not OnBar then
    inherited;
end;

procedure TFlowView.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FZoomBar.MouseLeave then
    Invalidate;
end;

procedure TFlowView.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  if (AButton = mbLeft) and FZoomBar.MouseDown(AX, AY) then
    Exit;
  inherited;
  if (AButton <> mbLeft) or IsScrollBarHit(AX, AY) then
    Exit;
  var Hit := ItemAt(AX, AY);
  if Hit <> FSelected then
  begin
    FSelected := Hit;
    Invalidate;
  end;
  { a click on a box goes to its statement in the source }
  if (Hit >= 0) and Assigned(FOnNavigate) and (FItems[Hit].Line > 0) then
    FOnNavigate(Self, FItems[Hit].Line);
end;

function TFlowView.PointOfLine(ALine: Integer): TPoint;
begin
  Result := Point(-1, -1);
  for var Item in FItems do
    if (Item.Shape <> fsFrame) and (Item.Line = ALine) then
      Exit(ToScreen(Point((Item.Rect.Left + Item.Rect.Right) div 2, (Item.Rect.Top + Item.Rect.Bottom) div 2)));
end;

function TFlowView.ZoomBarArea: TRect;
begin
  Result := ClientRect;
  Dec(Result.Right, Scaled(14));
  Dec(Result.Bottom, Scaled(14));
end;

function TFlowView.ZoomThumb: TPoint;
begin
  Result := FZoomBar.ThumbPoint(FZoom);
end;

function TFlowView.CurrentZoom: Single;
begin
  Result := FZoom;
end;

procedure TFlowView.MouseUp(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  if FZoomBar.MouseUp then
    Exit;
  inherited;
end;

procedure TFlowView.SetZoom(AValue: Single; AAnchorX, AAnchorY: Integer);
begin
  AValue := Min(MaxZoom, Max(MinZoom, AValue));
  if SameValue(AValue, FZoom, 0.001) then
    Exit;
  var LogicalX := (AAnchorX + ScrollLeft) / FZoom;
  var LogicalY := (AAnchorY + ScrollTop) / FZoom;
  FZoom := AValue;
  SetContentSize(Round(FLogicalWidth * FZoom), Round(FLogicalHeight * FZoom));
  ScrollLeft := Round(LogicalX * FZoom - AAnchorX);
  ScrollTop := Round(LogicalY * FZoom - AAnchorY);
  Invalidate;
end;

procedure TFlowView.ZoomBy(AFactor: Single);
begin
  SetZoom(FZoom * AFactor, ClientWidth div 2, ClientHeight div 2);
end;

procedure TFlowView.FitToWindow;
begin
  if FLayoutDirty or (FLogicalWidth <= 0) then
  begin
    FFitPending := True;
    Invalidate;
    Exit;
  end;
  FZoom := 1;
  { a long routine is read at a legible size: not fitted below 0.5 in height, the width fitted }
  var Fit := Min(ClientWidth / FLogicalWidth, ClientHeight / FLogicalHeight);
  Fit := Max(Fit, Min(0.6, ClientWidth / FLogicalWidth));
  SetZoom(Min(1.0, Fit), 0, 0);
  ScrollLeft := 0;
  ScrollTop := 0;
end;

function TFlowView.DoMouseWheel(AShift: TShiftState; AWheelDelta: Integer; AMousePos: TPoint): Boolean;
begin
  if ssCtrl in AShift then
  begin
    var Local := ScreenToClient(AMousePos);
    SetZoom(FZoom * Power(1.1, AWheelDelta / 120), Local.X, Local.Y);
    Exit(True);
  end;
  Result := inherited DoMouseWheel(AShift, AWheelDelta, AMousePos);
end;

function TFlowView.AutomationKind: TAutomationKind;
begin
  Result := akImage;
end;

end.
