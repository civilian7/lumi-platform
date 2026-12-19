unit IdeWelcomePage;

{ lumiStudio's welcome page (Delphi's Welcome Page): the product's name, then sections of links -
  create something new, open something, the recent projects - in a column in the middle. A link is a
  command (its id, run through the command registry) or a recent project's folder.
  IDE-only (package idectrls). }

interface

uses
  System.UITypes, System.SysUtils, System.Classes, System.Types, System.Math, Winapi.Windows, Winapi.Messages,
  Vcl.WinControls, Vcl.Controls, Vcl.Direct2D, Vcl.ScrollControl, Vcl.Themes;

type
  TIdeWelcomeItem = record
    { a section's heading (no link) }
    IsHeading: Boolean;
    Caption: string;
    { what it does: a command to run, a folder to open (its path shown under the name), a file to
      open in the editor, a web address to open in the browser }
    CommandId: string;
    Path: string;
    FileName: string;
    Url: string;
  end;

  TIdeWelcomeItemEvent = procedure(ASender: TObject; const AItem: TIdeWelcomeItem) of object;

  TIdeWelcomePage = class(TScrollControl)
  private
    FTitle: string;
    FItems: TArray<TIdeWelcomeItem>;
    FHot: Integer;
    FOnItem: TIdeWelcomeItemEvent;
    function ItemHeight(const AItem: TIdeWelcomeItem): Integer;
    function TitleHeight: Integer;
    function ColumnRect: TRect;
    function ItemAt(AX, AY: Integer): Integer;
    function ItemTop(AIndex: Integer): Integer;
    procedure SetTitle(const AValue: string);
  protected
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
    procedure MouseMove(AShift: TShiftState; AX, AY: Integer); override;
    procedure MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer); override;
    procedure CMMouseLeave(var AMessage: TMessage); message CM_MOUSELEAVE;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetItems(const AItems: TArray<TIdeWelcomeItem>);
    { run an item as a click would (tests, the open API) }
    procedure Activate(AIndex: Integer);
    property Items: TArray<TIdeWelcomeItem> read FItems;
    property Title: string read FTitle write SetTitle;
    property OnItem: TIdeWelcomeItemEvent read FOnItem write FOnItem;

  public
    function AutomationKind: TAutomationKind; override;
  end;

implementation

constructor TIdeWelcomePage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHot := -1;
end;

procedure TIdeWelcomePage.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Invalidate;
end;

procedure TIdeWelcomePage.SetItems(const AItems: TArray<TIdeWelcomeItem>);
begin
  FItems := AItems;
  FHot := -1;
  Invalidate;
end;

function TIdeWelcomePage.TitleHeight: Integer;
begin
  Result := MulDiv(96, CurrentPPI, 96);
end;

function TIdeWelcomePage.ItemHeight(const AItem: TIdeWelcomeItem): Integer;
begin
  if AItem.IsHeading then
    Result := MulDiv(44, CurrentPPI, 96)
  else if AItem.Path <> '' then
    Result := MulDiv(44, CurrentPPI, 96)
  else
    Result := MulDiv(28, CurrentPPI, 96);
end;

{ the column the page's text stands in: at most 640 wide, in the middle }
function TIdeWelcomePage.ColumnRect: TRect;
begin
  var Width := Min(ClientWidth - MulDiv(48, CurrentPPI, 96), MulDiv(640, CurrentPPI, 96));
  var Left := (ClientWidth - Width) div 2;
  Result := Rect(Left, MulDiv(32, CurrentPPI, 96) - ScrollTop, Left + Width, ClientHeight);
end;

function TIdeWelcomePage.ItemTop(AIndex: Integer): Integer;
begin
  Result := ColumnRect.Top + TitleHeight;
  for var Index := 0 to AIndex - 1 do
    Inc(Result, ItemHeight(FItems[Index]));
end;

function TIdeWelcomePage.ItemAt(AX, AY: Integer): Integer;
begin
  Result := -1;
  var Column := ColumnRect;
  if (AX < Column.Left) or (AX >= Column.Right) then
    Exit;
  var Top := Column.Top + TitleHeight;
  for var Index := 0 to High(FItems) do
  begin
    var Height := ItemHeight(FItems[Index]);
    if (AY >= Top) and (AY < Top + Height) then
      Exit(if FItems[Index].IsHeading then -1 else Index);
    Inc(Top, Height);
  end;
end;

procedure TIdeWelcomePage.MouseMove(AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  var Hot := ItemAt(AX, AY);
  if Hot <> FHot then
  begin
    FHot := Hot;
    Cursor := if Hot >= 0 then crHandPoint else crDefault;
    Invalidate;
  end;
end;

procedure TIdeWelcomePage.CMMouseLeave(var AMessage: TMessage);
begin
  inherited;
  if FHot >= 0 then
  begin
    FHot := -1;
    Invalidate;
  end;
end;

procedure TIdeWelcomePage.MouseDown(AButton: TMouseButton; AShift: TShiftState; AX, AY: Integer);
begin
  inherited;
  if (AButton = mbLeft) and not IsScrollBarHit(AX, AY) then
    Activate(ItemAt(AX, AY));
end;

procedure TIdeWelcomePage.Activate(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(FItems)) and not FItems[AIndex].IsHeading and Assigned(FOnItem) then
    FOnItem(Self, FItems[AIndex]);
end;

procedure TIdeWelcomePage.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  var Total := TitleHeight + MulDiv(64, CurrentPPI, 96);
  for var Item in FItems do
    Inc(Total, ItemHeight(Item));
  SetContentSize(ClientWidth, Total);
  ACanvas.FillRect(ClientRect, Theme('bg'));
  var Column := ColumnRect;
  var FontName := Font.Name;
  var FontSize := Font.Size;
  var TextColor := Theme('text');
  var Muted := Theme('text.secondary');
  var Accent := Theme('accent');
  { the product's name }
  ACanvas.SetFont(FontName, FontSize * 2.2, True);
  ACanvas.DrawTextRect(Rect(Column.Left, Column.Top, Column.Right, Column.Top + TitleHeight - MulDiv(24, CurrentPPI, 96)),
    FTitle, taLeftJustify, TextColor, 1, 0);
  var Top := Column.Top + TitleHeight;
  for var Index := 0 to High(FItems) do
  begin
    var Item := FItems[Index];
    var Height := ItemHeight(Item);
    if Item.IsHeading then
    begin
      { a section: its name on a line, a rule under it }
      ACanvas.SetFont(FontName, FontSize * 1.15, True);
      ACanvas.DrawTextRect(Rect(Column.Left, Top + Height - MulDiv(30, CurrentPPI, 96), Column.Right, Top + Height - MulDiv(6, CurrentPPI, 96)),
        Item.Caption, taLeftJustify, TextColor, 1, 0);
      ACanvas.DrawLine(Column.Left, Top + Height - 2, Column.Right, Top + Height - 2, Theme('border'));
    end
    else
    begin
      if Index = FHot then
        ACanvas.FillRect(Rect(Column.Left - MulDiv(8, CurrentPPI, 96), Top, Column.Right, Top + Height), Accent, 0.08);
      ACanvas.SetFont(FontName, FontSize);
      if Item.Path = '' then
        ACanvas.DrawTextRect(Rect(Column.Left, Top, Column.Right, Top + Height), Item.Caption, taLeftJustify, Accent, 1, 0)
      else
      begin
        { a recent project: its name, the folder under it }
        var Half := Height div 2;
        ACanvas.DrawTextRect(Rect(Column.Left, Top + MulDiv(3, CurrentPPI, 96), Column.Right, Top + Half + MulDiv(3, CurrentPPI, 96)),
          Item.Caption, taLeftJustify, Accent, 1, 0);
        ACanvas.SetFont(FontName, FontSize * 0.9);
        ACanvas.DrawTextRect(Rect(Column.Left, Top + Half, Column.Right, Top + Height - MulDiv(3, CurrentPPI, 96)),
          Item.Path, taLeftJustify, Muted, 1, 0);
      end;
    end;
    Inc(Top, Height);
  end;
  PaintScrollBars(ACanvas);
end;

function TIdeWelcomePage.AutomationKind: TAutomationKind;
begin
  Result := akDocument;
end;

end.
