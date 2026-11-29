unit UI.Designer;

{ The form designer: what an IDE puts on a form open in design mode
  (Form.Designer := TFormDesigner.Create(Form, its form file text)).

  - a click selects the component under it (the one the form owns: a
    control's inner parts select the control); a drag moves it, the square
    at its bottom right resizes it, both on a grid (Grid, 4 by default)
  - the arrow keys move the selection by one unit (Shift: resize), Delete
    removes it
  - AddControl puts a new component on the form, named after its class
    (Button1, Button2, ...)
  - a component the form's base forms (or its constructor) make is
    inherited: it is marked, and it cannot be deleted
  - Save gives the form file as the platform writes it (UI.FormFile:
    only what differs, deterministic, the original's comments kept): move one
    control and one line changes
  - the controls get no input in design mode: their event handlers do not
    run (UI.Controls routes it to the designer)

  Colors are the designer's own marks, not the application's CSS. }

interface

uses
  SysUtils, Classes, TypInfo, Win32.Foundation, Win32.UI.WindowsAndMessaging, Win32.UI.Input.KeyboardAndMouse,
  Win32.Graphics.Gdi, Win32.Macros, UI.Styles, UI.Graphics, UI.Controls, UI.FormFile, UI.Commands;

type
  TDesignDrag = (ddNone, ddMove, ddResize, ddPlace, ddBand);
  { Edit | Align: to the first selected one (Delphi) }
  TDesignAlign = (daLefts, daCenters, daRights, daTops, daMiddles, daBottoms);
  { Edit | Size: the selection's widths or heights to the smallest or the largest }
  TDesignSize = (dsWidthSmallest, dsWidthLargest, dsHeightSmallest, dsHeightLargest);

  TFormDesigner = class(TDesigner)
  private
    FForm: TWinControl;
    FOriginal: string;
    FSelected: TControl;
    FDrag: TDesignDrag;
    FDragMoved: Boolean;
    FDragX, FDragY: Single;
    FPlaceX, FPlaceY: Single;
    FStartLeft, FStartTop, FStartWidth, FStartHeight: Single;
    FInherited: TStringList;
    FGrid: Single;
    FOnChange: TNotifyEvent;
    FDesigned: TDesignedForm;
    FOnSelect: TNotifyEvent;
    FOnDefaultAction: TNotifyEvent;
    FPlaceClass: TControlClass;
    { the selection beyond FSelected (Shift+click, a band): moved and deleted with it }
    FExtra: TList;
    FExtraStarts: TArray<Single>;
    function GetSelectionCount: Integer;
    function GetSelection(AIndex: Integer): TControl;
    function Snap(AValue: Single): Single;
    { the component the form owns that holds AControl (the form itself at last) }
    function DesignedControl(AControl: TControl): TControl;
    function OnHandle(X, Y: Single): Boolean;
    procedure NotifyChange;
  public
    { AOriginal: the form file text the form was loaded from (its comments are kept) }
    constructor Create(AForm: TWinControl; const AOriginal: string = '');
    { a form a design host opened without its class (UI.FormFile.TDesignedForm:
      an IDE): its inherited components and its Save }
    constructor CreateDesigned(ADesigned: TDesignedForm);
    destructor Destroy; override;
    function IsDesignMsg(AForm: TWinControl; AMsg: Cardinal; AWParam: WPARAM; ALParam: LPARAM): Boolean; override;
    procedure PaintOverlay(AForm: TWinControl; ACanvas: TCanvas); override;
    procedure Modified; override;
    procedure Select(AControl: TControl);
    { Shift+click: in or out of the selection (the form itself never joins one) }
    procedure ToggleSelection(AControl: TControl);
    function IsSelected(AControl: TControl): Boolean;
    property SelectionCount: Integer read GetSelectionCount;
    property Selection[AIndex: Integer]: TControl read GetSelection;
    { a new component of AClass on AParent (the form when nil), at X, Y }
    function AddControl(AClass: TControlClass; AParent: TControl; X, Y: Single): TControl;
    { False when nothing is selected or it is inherited }
    function DeleteSelected: Boolean;
    function IsInherited(AComponent: TComponent): Boolean;
    procedure MoveSelected(ADeltaX, ADeltaY: Single);
    procedure AlignSelection(AHow: TDesignAlign);
    procedure SizeSelection(AHow: TDesignSize);
    { Edit | Align to Grid, Bring to Front, Send to Back: the whole selection }
    procedure AlignSelectionToGrid;
    procedure BringSelectionToFront;
    procedure SendSelectionToBack;
    procedure ResizeSelected(ADeltaX, ADeltaY: Single);
    { the form file now }
    function Save: string;
    property Form: TWinControl read FForm;
    property Selected: TControl read FSelected;
    property Grid: Single read FGrid write FGrid;
    { the form changed (moved, resized, added, deleted) }
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    { the selection changed (an object inspector follows it) }
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
    { a double click on a component: the host's default action (Delphi: its default event's handler) }
    property OnDefaultAction: TNotifyEvent read FOnDefaultAction write FOnDefaultAction;
    { a class picked in a palette: the next click on the form places one there (and clears it) }
    property PlaceClass: TControlClass read FPlaceClass write FPlaceClass;
  end;

implementation

const
  SelectionColor: TStyleColor = (Rgb: $0067C0; A: 1);
  InheritedColor: TStyleColor = (Rgb: $8A63D2; A: 1);
  HandleSize = 7;
  { MK_SHIFT in a mouse message's wParam }
  ShiftKeyFlag = $0004;

constructor TFormDesigner.Create(AForm: TWinControl; const AOriginal: string);
begin
  inherited Create;
  FForm := AForm;
  FOriginal := AOriginal;
  FGrid := 4;
  FExtra := TList.Create;
  FInherited := TStringList.Create;
  FInherited.CaseSensitive := False;
  FInherited.Sorted := True;
  for var Name in BaseFormComponentNames(AForm.ClassType) do
    FInherited.Add(Name);
end;

constructor TFormDesigner.CreateDesigned(ADesigned: TDesignedForm);
begin
  inherited Create;
  FForm := ADesigned.Root as TWinControl;
  FDesigned := ADesigned;
  FGrid := 4;
  FExtra := TList.Create;
  FInherited := TStringList.Create;
  FInherited.CaseSensitive := False;
  FInherited.Sorted := True;
  for var Name in ADesigned.InheritedNames do
    FInherited.Add(Name);
end;

destructor TFormDesigner.Destroy;
begin
  FInherited.Free;
  FExtra.Free;
  inherited Destroy;
end;

function TFormDesigner.Snap(AValue: Single): Single;
begin
  Result := if FGrid > 0 then Round(AValue / FGrid) * FGrid else AValue;
end;

function TFormDesigner.DesignedControl(AControl: TControl): TControl;
begin
  Result := AControl;
  while Assigned(Result) and (Result <> FForm) and (Result.Owner <> FForm) do
    Result := Result.Parent;
  if Result = nil then
    Result := FForm;
end;

function TFormDesigner.IsInherited(AComponent: TComponent): Boolean;
begin
  Result := (AComponent <> nil) and (AComponent.Name <> '') and (FInherited.IndexOf(AComponent.Name) >= 0);
end;

function TFormDesigner.OnHandle(X, Y: Single): Boolean;
begin
  if (FSelected = nil) or (FSelected = FForm) then
    Exit(False);
  var Left, Top: Single;
  FSelected.FormOrigin(Left, Top);
  var Right := Left + FSelected.Width;
  var Bottom := Top + FSelected.Height;
  Result := (X >= Right - HandleSize) and (X <= Right + HandleSize) and (Y >= Bottom - HandleSize) and
    (Y <= Bottom + HandleSize);
end;

procedure TFormDesigner.NotifyChange;
begin
  FForm.RequestPaint;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TFormDesigner.Modified;
begin
  NotifyChange;
end;

function TFormDesigner.GetSelectionCount: Integer;
begin
  Result := if (FSelected = nil) or (FSelected = FForm) then 0 else 1 + FExtra.Count;
end;

function TFormDesigner.GetSelection(AIndex: Integer): TControl;
begin
  Result := if AIndex = 0 then FSelected else TControl(FExtra[AIndex - 1]);
end;

function TFormDesigner.IsSelected(AControl: TControl): Boolean;
begin
  Result := Assigned(AControl) and ((AControl = FSelected) or (FExtra.IndexOf(AControl) >= 0));
end;

procedure TFormDesigner.ToggleSelection(AControl: TControl);
begin
  if (AControl = nil) or (AControl = FForm) then
    Exit;
  if (FSelected = nil) or (FSelected = FForm) then
    Select(AControl)
  else if AControl = FSelected then
  begin
    { the first one out: the next becomes the one an inspector shows }
    if FExtra.Count = 0 then
      Select(FForm)
    else
    begin
      FSelected := TControl(FExtra[0]);
      FExtra.Delete(0);
      FForm.RequestPaint;
      if Assigned(FOnSelect) then
        FOnSelect(Self);
    end;
  end
  else if FExtra.IndexOf(AControl) >= 0 then
  begin
    FExtra.Remove(AControl);
    FForm.RequestPaint;
  end
  else
  begin
    FExtra.Add(AControl);
    FForm.RequestPaint;
  end;
end;

procedure TFormDesigner.Select(AControl: TControl);
begin
  FExtra.Clear;
  var Changed := FSelected <> AControl;
  FSelected := AControl;
  FForm.RequestPaint;
  if Changed and Assigned(FOnSelect) then
    FOnSelect(Self);
end;

function TFormDesigner.IsDesignMsg(AForm: TWinControl; AMsg: Cardinal; AWParam: WPARAM; ALParam: LPARAM): Boolean;
begin
  Result := True;
  var X := GET_X_LPARAM(ALParam) / AForm.Scale;
  var Y := GET_Y_LPARAM(ALParam) / AForm.Scale;
  case AMsg of
    WM_LBUTTONDOWN:
      if Assigned(FPlaceClass) then
      begin
        { the palette's class: a click places it there at its own size, a drag gives it the
          dragged rectangle (Delphi) }
        FDrag := ddPlace;
        FDragX := X;
        FDragY := Y;
        FPlaceX := X;
        FPlaceY := Y;
        if AForm.Handle <> 0 then
          SetCapture(AForm.Handle);
      end
      else
      begin
        var Hit := DesignedControl(AForm.ControlAt(X, Y));
        if (FExtra.Count = 0) and OnHandle(X, Y) then
          FDrag := ddResize
        else if (AWParam and ShiftKeyFlag) <> 0 then
        begin
          ToggleSelection(Hit);
          FDrag := ddNone;
        end
        else if Hit = FForm then
        begin
          { the empty form: a band selects what it touches }
          Select(FForm);
          FDrag := ddBand;
          FDragX := X;
          FDragY := Y;
          FPlaceX := X;
          FPlaceY := Y;
          if AForm.Handle <> 0 then
            SetCapture(AForm.Handle);
        end
        else
        begin
          { on a selected one, the whole selection moves }
          if not IsSelected(Hit) then
            Select(Hit);
          FDrag := ddMove;
        end;
        if FDrag in [ddMove, ddResize] then
        begin
          SetLength(FExtraStarts, FExtra.Count * 2);
          for var Index := 0 to FExtra.Count - 1 do
          begin
            FExtraStarts[Index * 2] := TControl(FExtra[Index]).Left;
            FExtraStarts[Index * 2 + 1] := TControl(FExtra[Index]).Top;
          end;
          FDragX := X;
          FDragY := Y;
          FStartLeft := FSelected.Left;
          FStartTop := FSelected.Top;
          FStartWidth := FSelected.Width;
          FStartHeight := FSelected.Height;
          FDragMoved := False;
          if AForm.Handle <> 0 then
            SetCapture(AForm.Handle);
        end;
      end;
    WM_LBUTTONDBLCLK:
      begin
        Select(DesignedControl(AForm.ControlAt(X, Y)));
        FDrag := ddNone;
        if Assigned(FSelected) and Assigned(FOnDefaultAction) then
          FOnDefaultAction(Self);
      end;
    WM_SETCURSOR:
      begin
        { placing: a cross; over the selection's size handle: the size arrows }
        var Point: TPoint;
        GetCursorPos(Point);
        ScreenToClient(AForm.Handle, Point);
        if Assigned(FPlaceClass) or (FDrag = ddPlace) then
          SetCursor(LoadCursorW(0, PWideChar(IDC_CROSS)))
        else if (FDrag = ddResize) or OnHandle(Point.X / AForm.Scale, Point.Y / AForm.Scale) then
          SetCursor(LoadCursorW(0, PWideChar(IDC_SIZENWSE)))
        else
          Result := False;
      end;
    WM_MOUSEMOVE:
      if FDrag in [ddPlace, ddBand] then
      begin
        FPlaceX := X;
        FPlaceY := Y;
        AForm.RequestPaint;
      end
      else if (FDrag <> ddNone) and Assigned(FSelected) then
      begin
        var DeltaX := X - FDragX;
        var DeltaY := Y - FDragY;
        if FDrag = ddMove then
        begin
          FSelected.SetBounds(Snap(FStartLeft + DeltaX), Snap(FStartTop + DeltaY), FStartWidth, FStartHeight);
          { the others by the same distance as the first one went }
          for var Index := 0 to FExtra.Count - 1 do
            if Index * 2 + 1 < Length(FExtraStarts) then
            begin
              var Other := TControl(FExtra[Index]);
              Other.SetBounds(FExtraStarts[Index * 2] + FSelected.Left - FStartLeft,
                FExtraStarts[Index * 2 + 1] + FSelected.Top - FStartTop, Other.Width, Other.Height);
            end;
        end
        else
          FSelected.SetBounds(FStartLeft, FStartTop, Snap(FStartWidth + DeltaX), Snap(FStartHeight + DeltaY));
        if (FSelected.Width < FGrid) or (FSelected.Height < FGrid) then
          FSelected.SetBounds(FSelected.Left, FSelected.Top, if FSelected.Width < FGrid then FGrid else FSelected.Width,
            if FSelected.Height < FGrid then FGrid else FSelected.Height);
        FDragMoved := FDragMoved or (FSelected.Left <> FStartLeft) or (FSelected.Top <> FStartTop) or
          (FSelected.Width <> FStartWidth) or (FSelected.Height <> FStartHeight);
        AForm.RequestPaint;
      end;
    WM_LBUTTONUP:
      if FDrag = ddPlace then
      begin
        FDrag := ddNone;
        ReleaseCapture;
        var Placed := FPlaceClass;
        FPlaceClass := nil;
        var Left := if X < FDragX then X else FDragX;
        var Top := if Y < FDragY then Y else FDragY;
        var Added := AddControl(Placed, nil, Left, Top);
        if (Abs(X - FDragX) >= FGrid) and (Abs(Y - FDragY) >= FGrid) then
        begin
          Added.SetBounds(Added.Left, Added.Top, Snap(Abs(X - FDragX)), Snap(Abs(Y - FDragY)));
          NotifyChange;
        end;
      end
      else if FDrag = ddBand then
      begin
        FDrag := ddNone;
        ReleaseCapture;
        { the form's own controls the band touches }
        var BandLeft := if X < FDragX then X else FDragX;
        var BandTop := if Y < FDragY then Y else FDragY;
        var BandRight := if X > FDragX then X else FDragX;
        var BandBottom := if Y > FDragY then Y else FDragY;
        for var Index := 0 to FForm.ChildCount - 1 do
        begin
          var Child := FForm.Children[Index];
          if (Child.Owner = FForm) and (Child.Left < BandRight) and (Child.Left + Child.Width > BandLeft) and
            (Child.Top < BandBottom) and (Child.Top + Child.Height > BandTop) then
            ToggleSelection(Child);
        end;
        AForm.RequestPaint;
      end
      else if FDrag <> ddNone then
      begin
        FDrag := ddNone;
        ReleaseCapture;
        if FDragMoved then
          NotifyChange;
      end;
    WM_SYSKEYDOWN:
      { Alt+key: a shortcut }
      RunKeyShortcut(Word(AWParam), GetKeyState(VK_SHIFT) < 0, GetKeyState(VK_CONTROL) < 0, True);
    WM_KEYDOWN:
      begin
        var Shift := GetKeyState(VK_SHIFT) < 0;
        case AWParam of
          VK_LEFT: if Shift then ResizeSelected(-1, 0) else MoveSelected(-1, 0);
          VK_RIGHT: if Shift then ResizeSelected(1, 0) else MoveSelected(1, 0);
          VK_UP: if Shift then ResizeSelected(0, -1) else MoveSelected(0, -1);
          VK_DOWN: if Shift then ResizeSelected(0, 1) else MoveSelected(0, 1);
          VK_DELETE: DeleteSelected;
        else
          { the application's (the IDE's) commands work in the design window too }
          RunKeyShortcut(Word(AWParam), Shift, GetKeyState(VK_CONTROL) < 0, GetKeyState(VK_MENU) < 0);
        end;
      end;
  end;
end;

procedure TFormDesigner.MoveSelected(ADeltaX, ADeltaY: Single);
begin
  if (FSelected = nil) or (FSelected = FForm) then
    Exit;
  for var Index := 0 to SelectionCount - 1 do
  begin
    var Control := Selection[Index];
    Control.SetBounds(Control.Left + ADeltaX, Control.Top + ADeltaY, Control.Width, Control.Height);
  end;
  NotifyChange;
end;

procedure TFormDesigner.AlignSelection(AHow: TDesignAlign);
begin
  if SelectionCount < 2 then
    Exit;
  for var Index := 1 to SelectionCount - 1 do
  begin
    var Control := Selection[Index];
    var Left := Control.Left;
    var Top := Control.Top;
    case AHow of
      daLefts: Left := FSelected.Left;
      daCenters: Left := FSelected.Left + (FSelected.Width - Control.Width) / 2;
      daRights: Left := FSelected.Left + FSelected.Width - Control.Width;
      daTops: Top := FSelected.Top;
      daMiddles: Top := FSelected.Top + (FSelected.Height - Control.Height) / 2;
      daBottoms: Top := FSelected.Top + FSelected.Height - Control.Height;
    end;
    Control.SetBounds(Left, Top, Control.Width, Control.Height);
  end;
  NotifyChange;
end;

procedure TFormDesigner.SizeSelection(AHow: TDesignSize);
begin
  if SelectionCount < 2 then
    Exit;
  var Target := if AHow in [dsWidthSmallest, dsWidthLargest] then FSelected.Width else FSelected.Height;
  for var Index := 1 to SelectionCount - 1 do
  begin
    var Control := Selection[Index];
    var Value := if AHow in [dsWidthSmallest, dsWidthLargest] then Control.Width else Control.Height;
    if ((AHow in [dsWidthSmallest, dsHeightSmallest]) and (Value < Target)) or
      ((AHow in [dsWidthLargest, dsHeightLargest]) and (Value > Target)) then
      Target := Value;
  end;
  for var Index := 0 to SelectionCount - 1 do
  begin
    var Control := Selection[Index];
    if AHow in [dsWidthSmallest, dsWidthLargest] then
      Control.SetBounds(Control.Left, Control.Top, Target, Control.Height)
    else
      Control.SetBounds(Control.Left, Control.Top, Control.Width, Target);
  end;
  NotifyChange;
end;

procedure TFormDesigner.AlignSelectionToGrid;
begin
  for var Index := 0 to SelectionCount - 1 do
  begin
    var Control := Selection[Index];
    Control.SetBounds(Snap(Control.Left), Snap(Control.Top), Control.Width, Control.Height);
  end;
  if SelectionCount > 0 then
    NotifyChange;
end;

procedure TFormDesigner.BringSelectionToFront;
begin
  for var Index := 0 to SelectionCount - 1 do
    Selection[Index].BringToFront;
  if SelectionCount > 0 then
    NotifyChange;
end;

procedure TFormDesigner.SendSelectionToBack;
begin
  for var Index := SelectionCount - 1 downto 0 do
    Selection[Index].SendToBack;
  if SelectionCount > 0 then
    NotifyChange;
end;

procedure TFormDesigner.ResizeSelected(ADeltaX, ADeltaY: Single);
begin
  if (FSelected = nil) or (FSelected = FForm) then
    Exit;
  var NewWidth := FSelected.Width + ADeltaX;
  var NewHeight := FSelected.Height + ADeltaY;
  if (NewWidth < 1) or (NewHeight < 1) then
    Exit;
  FSelected.SetBounds(FSelected.Left, FSelected.Top, NewWidth, NewHeight);
  NotifyChange;
end;

function TFormDesigner.AddControl(AClass: TControlClass; AParent: TControl; X, Y: Single): TControl;
begin
  { Button1, Button2, ...: the first free number }
  var Base := AClass.ClassName;
  if Base.StartsWith('T') then
    Base := Base.Substring(1);
  var Number := 1;
  while FForm.FindComponent(Base + IntToStr(Number)) <> nil do
    Inc(Number);
  Result := AClass.Create(FForm);
  Result.Name := Base + IntToStr(Number);
  { as Delphi: a new control's Caption (or Text) is its name - an empty label draws nothing }
  for var TextProperty in ['Caption', 'Text'] do
  begin
    var Info := GetPropInfo(Result, TextProperty);
    if Assigned(Info) and (Info^.PropType^.Kind in [tkUString, tkAString, tkLString, tkWString]) and
      (GetStrProp(Result, Info) = '') then
    begin
      SetStrProp(Result, Info, Result.Name);
      Break;
    end;
  end;
  Result.Parent := if Assigned(AParent) then AParent else FForm;
  Result.SetBounds(Snap(X), Snap(Y), Result.Width, Result.Height);
  Select(Result);
  NotifyChange;
end;

function TFormDesigner.DeleteSelected: Boolean;
begin
  if (FSelected = nil) or (FSelected = FForm) then
    Exit(False);
  { an inherited component in the selection or inside it stays: then nothing goes }
  var Doomed := TList.Create;
  try
    var Pending := TList.Create;
    try
      for var Index := 0 to SelectionCount - 1 do
        Pending.Add(Selection[Index]);
      while Pending.Count > 0 do
      begin
        var Current := TControl(Pending[Pending.Count - 1]);
        Pending.Delete(Pending.Count - 1);
        if (Current.Owner = FForm) and (Doomed.IndexOf(Current) < 0) then
        begin
          if IsInherited(Current) then
            Exit(False);
          Doomed.Add(Current);
        end;
        for var Index := 0 to Current.ChildCount - 1 do
          Pending.Add(Current.Children[Index]);
      end;
    finally
      Pending.Free;
    end;
    { nothing selected before it goes: an inspector lets go of it }
    Select(nil);
    { the innermost first: a parent never outlives the children it frees }
    for var Index := Doomed.Count - 1 downto 0 do
      TControl(Doomed[Index]).Free;
  finally
    Doomed.Free;
  end;
  NotifyChange;
  Result := True;
end;

function TFormDesigner.Save: string;
begin
  Result := if Assigned(FDesigned) then FDesigned.Save else SaveFormFile(FForm, FOriginal);
end;

procedure TFormDesigner.PaintOverlay(AForm: TWinControl; ACanvas: TCanvas);
begin
  { the rest of a selection: framed, no handle }
  for var Index := 0 to FExtra.Count - 1 do
  begin
    var Other := TControl(FExtra[Index]);
    var OtherLeft, OtherTop: Single;
    Other.FormOrigin(OtherLeft, OtherTop);
    ACanvas.FrameRect(OtherLeft - 2, OtherTop - 2, Other.Width + 4, Other.Height + 4, SelectionColor, 2);
  end;
  { placing by a drag: the rectangle it will get; a band: what it selects }
  if FDrag in [ddPlace, ddBand] then
  begin
    var Left := if FPlaceX < FDragX then FPlaceX else FDragX;
    var Top := if FPlaceY < FDragY then FPlaceY else FDragY;
    ACanvas.FrameRect(Left, Top, Abs(FPlaceX - FDragX), Abs(FPlaceY - FDragY), SelectionColor);
  end;
  { the inherited components, marked }
  for var Index := 0 to FForm.ComponentCount - 1 do
    if (FForm.Components[Index] is TControl) and IsInherited(FForm.Components[Index]) and
      (FForm.Components[Index] <> FSelected) then
    begin
      var Control := TControl(FForm.Components[Index]);
      var Left, Top: Single;
      Control.FormOrigin(Left, Top);
      ACanvas.FrameRect(Left - 1, Top - 1, Control.Width + 2, Control.Height + 2, InheritedColor);
    end;
  if (FSelected = nil) or (FSelected = FForm) then
    Exit;
  var Left, Top: Single;
  FSelected.FormOrigin(Left, Top);
  var Color := if IsInherited(FSelected) then InheritedColor else SelectionColor;
  ACanvas.FrameRect(Left - 2, Top - 2, FSelected.Width + 4, FSelected.Height + 4, Color, 2);
  ACanvas.FillRect(Left + FSelected.Width - HandleSize / 2, Top + FSelected.Height - HandleSize / 2, HandleSize,
    HandleSize, Color);
end;

end.
