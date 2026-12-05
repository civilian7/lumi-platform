unit Vcl.Menus;

{ Delphi's Vcl.Menus for MoonCompiler (FPC): the menu model SC builds and
  reads (TMenuItem trees, TPopupMenu / TMainMenu), the shortcut values and
  their text ("Ctrl+S"), and TPopupMenu.Popup as a native Windows popup menu
  (SC draws its own menus from the same items).

  A menu item may be bound to an action (Vcl.ActnList): its caption, checked,
  enabled, visible, hint, image and shortcut follow the action, and a click
  runs it. }

interface

uses
  Winapi.Windows, Winapi.Messages, SysUtils, Classes, Vcl.ActnList;

type
  TShortCut = Classes.TShortCut;

const
  scShift = $2000;
  scCtrl = $4000;
  scAlt = $8000;
  scNone = 0;
  cHotkeyPrefix = '&';
  cLineCaption = '-';

type
  TMenuItem = class;
  TMenuBreak = (mbNone, mbBreak, mbBarBreak);
  TPopupAlignment = (paLeft, paRight, paCenter);
  TTrackButton = (tbRightButton, tbLeftButton);
  TMenuItemAutoFlag = (maAutomatic, maManual, maParent);
  TMenuAutoFlag = maAutomatic..maManual;

  TMenuActionLink = class(TActionLink)
  protected
    FClient: TMenuItem;
    procedure AssignClient(AClient: TObject); override;
    function IsCaptionLinked: Boolean; override;
    function IsCheckedLinked: Boolean; override;
    function IsEnabledLinked: Boolean; override;
    function IsHintLinked: Boolean; override;
    function IsImageIndexLinked: Boolean; override;
    function IsShortCutLinked: Boolean; override;
    function IsVisibleLinked: Boolean; override;
    function IsOnExecuteLinked: Boolean; override;
    procedure SetCaption(const Value: string); override;
    procedure SetChecked(Value: Boolean); override;
    procedure SetEnabled(Value: Boolean); override;
    procedure SetHint(const Value: string); override;
    procedure SetImageIndex(Value: Integer); override;
    procedure SetShortCut(Value: TShortCut); override;
    procedure SetVisible(Value: Boolean); override;
    procedure SetOnExecute(Value: TNotifyEvent); override;
  end;
  TMenuActionLinkClass = class of TMenuActionLink;

  TMenuItem = class(TComponent)
  private
    FItems: TList;
    FParent: TMenuItem;
    FCaption: string;
    FChecked: Boolean;
    FEnabled: Boolean;
    FVisible: Boolean;
    FDefault: Boolean;
    FRadioItem: Boolean;
    FAutoCheck: Boolean;
    FGroupIndex: Byte;
    FShortCut: TShortCut;
    FHint: string;
    FImageIndex: Integer;
    FBreak: TMenuBreak;
    FHelpContext: Integer;
    FActionLink: TMenuActionLink;
    FOnClick: TNotifyEvent;
    FOnChange: TNotifyEvent;
    function GetItem(AIndex: Integer): TMenuItem;
    function GetCount: Integer;
    function GetMenuIndex: Integer;
    procedure SetMenuIndex(AValue: Integer);
    function GetAction: TBasicAction;
    procedure SetAction(AValue: TBasicAction);
    procedure SetChecked(AValue: Boolean);
    procedure DoActionChange(Sender: TObject);
  protected
    procedure ActionChange(Sender: TObject; CheckDefaults: Boolean); virtual;
    function GetActionLinkClass: TMenuActionLinkClass; virtual;
    procedure Changed; virtual;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    procedure SetParentComponent(AValue: TComponent); override;
    property ActionLink: TMenuActionLink read FActionLink;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Add(AItem: TMenuItem); overload;
    procedure Add(const AItems: array of TMenuItem); overload;
    procedure Insert(AIndex: Integer; AItem: TMenuItem);
    procedure Delete(AIndex: Integer);
    procedure Remove(AItem: TMenuItem);
    procedure Clear;
    function IndexOf(AItem: TMenuItem): Integer;
    { the child with this caption (hotkey marks ignored), or nil }
    function Find(const ACaption: string): TMenuItem;
    function IsLine: Boolean;
    function HasParent: Boolean; override;
    function GetParentComponent: TComponent; override;
    { the menu (TMenu) the item belongs to, or nil }
    function GetParentMenu: TComponent;
    procedure Click; virtual;
    procedure InitiateAction; virtual;
    function GetEnumerator: TListEnumerator;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TMenuItem read GetItem; default;
    property MenuIndex: Integer read GetMenuIndex write SetMenuIndex;
    property Parent: TMenuItem read FParent;
  published
    property Action: TBasicAction read GetAction write SetAction;
    property AutoCheck: Boolean read FAutoCheck write FAutoCheck default False;
    property Break: TMenuBreak read FBreak write FBreak default mbNone;
    property Caption: string read FCaption write FCaption;
    property Checked: Boolean read FChecked write SetChecked default False;
    property Default: Boolean read FDefault write FDefault default False;
    property Enabled: Boolean read FEnabled write FEnabled default True;
    property GroupIndex: Byte read FGroupIndex write FGroupIndex default 0;
    property HelpContext: Integer read FHelpContext write FHelpContext default 0;
    property Hint: string read FHint write FHint;
    property ImageIndex: Integer read FImageIndex write FImageIndex default -1;
    property RadioItem: Boolean read FRadioItem write FRadioItem default False;
    property ShortCut: TShortCut read FShortCut write FShortCut default 0;
    property Visible: Boolean read FVisible write FVisible default True;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;
  TMenuItemClass = class of TMenuItem;

  TMenu = class(TComponent)
  private
    FItems: TMenuItem;
    FImages: TComponent;
    procedure SetImages(AValue: TComponent);
  protected
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { the item (at any depth) a shortcut belongs to, clicked; True if one did }
    function IsShortCut(var Message: TWMKey): Boolean; virtual;
    function FindItem(AValue: NativeInt; AKind: Integer): TMenuItem;
    property Images: TComponent read FImages write SetImages;
  published
    property Items: TMenuItem read FItems;
  end;

  TMainMenu = class(TMenu);

  TPopupMenu = class(TMenu)
  private
    FPopupComponent: TComponent;
    FPopupPoint: TPoint;
    FAlignment: TPopupAlignment;
    FAutoPopup: Boolean;
    FTrackButton: TTrackButton;
    FOnPopup: TNotifyEvent;
    FOnClose: TNotifyEvent;
  protected
    procedure DoPopup(Sender: TObject); virtual;
    procedure DoClose; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    { show the items at the screen point and run the chosen one }
    procedure Popup(X, Y: Integer); virtual;
    property PopupComponent: TComponent read FPopupComponent write FPopupComponent;
    property PopupPoint: TPoint read FPopupPoint;
  published
    property Alignment: TPopupAlignment read FAlignment write FAlignment default paLeft;
    property AutoPopup: Boolean read FAutoPopup write FAutoPopup default True;
    property TrackButton: TTrackButton read FTrackButton write FTrackButton default tbRightButton;
    property OnPopup: TNotifyEvent read FOnPopup write FOnPopup;
    property OnClose: TNotifyEvent read FOnClose write FOnClose;
  end;

function ShortCut(Key: Word; Shift: TShiftState): TShortCut;
procedure ShortCutToKey(ShortCut: TShortCut; var Key: Word; var Shift: TShiftState);
function ShortCutToText(ShortCut: TShortCut): string;
function TextToShortCut(Text: string): TShortCut;
function StripHotkey(const Text: string): string;
function GetHotkey(const Text: string): string;

function NewMenu(Owner: TComponent; const AName: string; const Items: array of TMenuItem): TMainMenu;
function NewPopupMenu(Owner: TComponent; const AName: string; Alignment: TPopupAlignment; AutoPopup: Boolean;
  const Items: array of TMenuItem): TPopupMenu;
function NewSubMenu(const ACaption: string; hCtx: Word; const AName: string; const Items: array of TMenuItem;
  AEnabled: Boolean = True): TMenuItem;
function NewItem(const ACaption: string; AShortCut: TShortCut; AChecked, AEnabled: Boolean; AOnClick: TNotifyEvent;
  hCtx: Word; const AName: string): TMenuItem;
function NewLine: TMenuItem;

implementation

{ ---- shortcuts ---- }

function ShortCut(Key: Word; Shift: TShiftState): TShortCut;
begin
  Result := 0;
  if Hi(Key) <> 0 then
    Exit;
  Result := Key;
  if ssShift in Shift then Inc(Result, scShift);
  if ssCtrl in Shift then Inc(Result, scCtrl);
  if ssAlt in Shift then Inc(Result, scAlt);
end;

procedure ShortCutToKey(ShortCut: TShortCut; var Key: Word; var Shift: TShiftState);
begin
  Key := ShortCut and not (scShift + scCtrl + scAlt);
  Shift := [];
  if ShortCut and scShift <> 0 then Include(Shift, ssShift);
  if ShortCut and scCtrl <> 0 then Include(Shift, ssCtrl);
  if ShortCut and scAlt <> 0 then Include(Shift, ssAlt);
end;

type
  TKeyName = record
    Key: Word;
    Name: string;
  end;

const
  { the English names Delphi writes (its unlocalized resource strings) }
  KeyNames: array[0..24] of TKeyName = (
    (Key: VK_BACK; Name: 'BkSp'), (Key: VK_TAB; Name: 'Tab'), (Key: VK_RETURN; Name: 'Enter'),
    (Key: VK_ESCAPE; Name: 'Esc'), (Key: VK_SPACE; Name: 'Space'), (Key: VK_PRIOR; Name: 'PgUp'),
    (Key: VK_NEXT; Name: 'PgDn'), (Key: VK_END; Name: 'End'), (Key: VK_HOME; Name: 'Home'),
    (Key: VK_LEFT; Name: 'Left'), (Key: VK_UP; Name: 'Up'), (Key: VK_RIGHT; Name: 'Right'),
    (Key: VK_DOWN; Name: 'Down'), (Key: VK_INSERT; Name: 'Ins'), (Key: VK_DELETE; Name: 'Del'),
    (Key: VK_ADD; Name: 'Num +'), (Key: VK_SUBTRACT; Name: 'Num -'), (Key: VK_MULTIPLY; Name: 'Num *'),
    (Key: VK_DIVIDE; Name: 'Num /'), (Key: VK_OEM_PLUS; Name: '+'), (Key: VK_OEM_MINUS; Name: '-'),
    (Key: VK_OEM_COMMA; Name: ','), (Key: VK_OEM_PERIOD; Name: '.'), (Key: VK_OEM_2; Name: '/'),
    (Key: VK_OEM_1; Name: ';'));

function KeyText(AKey: Word): string;
begin
  for var Entry in KeyNames do
    if Entry.Key = AKey then
      Exit(Entry.Name);
  case AKey of
    Ord('0')..Ord('9'), Ord('A')..Ord('Z'): Result := Char(AKey);
    VK_F1..VK_F24: Result := 'F' + IntToStr(AKey - VK_F1 + 1);
    VK_NUMPAD0..VK_NUMPAD9: Result := 'Num ' + IntToStr(AKey - VK_NUMPAD0);
  else
    Result := '';
  end;
end;

function ShortCutToText(ShortCut: TShortCut): string;
begin
  var Name := KeyText(ShortCut and $FF);
  if Name = '' then
    Exit('');
  Result := '';
  if ShortCut and scShift <> 0 then Result := Result + 'Shift+';
  if ShortCut and scCtrl <> 0 then Result := Result + 'Ctrl+';
  if ShortCut and scAlt <> 0 then Result := Result + 'Alt+';
  Result := Result + Name;
end;

function TextToShortCut(Text: string): TShortCut;

  function TakePrefix(const APrefix: string): Boolean;
  begin
    Result := SameText(Copy(Text, 1, Length(APrefix)), APrefix);
    if Result then
      System.Delete(Text, 1, Length(APrefix));
  end;

begin
  Result := 0;
  var Modifiers: TShortCut := 0;
  Text := Trim(Text);
  while True do
    if TakePrefix('Shift+') then Modifiers := Modifiers or scShift
    else if TakePrefix('Ctrl+') then Modifiers := Modifiers or scCtrl
    else if TakePrefix('Alt+') then Modifiers := Modifiers or scAlt
    else Break;
  if Text = '' then
    Exit;
  for var Key: Word := 1 to 255 do
    if SameText(KeyText(Key), Text) then
      Exit(Key or Modifiers);
end;

function StripHotkey(const Text: string): string;
begin
  Result := '';
  var Index := 1;
  while Index <= Length(Text) do
  begin
    if (Text[Index] = cHotkeyPrefix) and (Index < Length(Text)) then
      Inc(Index);
    Result := Result + Text[Index];
    Inc(Index);
  end;
end;

function GetHotkey(const Text: string): string;
begin
  Result := '';
  for var Index := 1 to Length(Text) - 1 do
    if (Text[Index] = cHotkeyPrefix) and (Text[Index + 1] <> cHotkeyPrefix) then
      Exit(AnsiUpperCase(Text[Index + 1]));
end;

{ ---- TMenuActionLink ---- }

procedure TMenuActionLink.AssignClient(AClient: TObject);
begin
  FClient := AClient as TMenuItem;
end;

function TMenuActionLink.IsCaptionLinked: Boolean;
begin
  Result := inherited IsCaptionLinked and (Action is TCustomAction) and (FClient.Caption = TCustomAction(Action).Caption);
end;

function TMenuActionLink.IsCheckedLinked: Boolean;
begin
  Result := inherited IsCheckedLinked and (Action is TCustomAction) and (FClient.Checked = TCustomAction(Action).Checked);
end;

function TMenuActionLink.IsEnabledLinked: Boolean;
begin
  Result := inherited IsEnabledLinked and (Action is TCustomAction) and (FClient.Enabled = TCustomAction(Action).Enabled);
end;

function TMenuActionLink.IsHintLinked: Boolean;
begin
  Result := inherited IsHintLinked and (Action is TCustomAction) and (FClient.Hint = TCustomAction(Action).Hint);
end;

function TMenuActionLink.IsImageIndexLinked: Boolean;
begin
  Result := inherited IsImageIndexLinked and (Action is TCustomAction) and
    (FClient.ImageIndex = TCustomAction(Action).ImageIndex);
end;

function TMenuActionLink.IsShortCutLinked: Boolean;
begin
  Result := inherited IsShortCutLinked and (Action is TCustomAction) and
    (FClient.ShortCut = TCustomAction(Action).ShortCut);
end;

function TMenuActionLink.IsVisibleLinked: Boolean;
begin
  Result := inherited IsVisibleLinked and (Action is TCustomAction) and (FClient.Visible = TCustomAction(Action).Visible);
end;

function TMenuActionLink.IsOnExecuteLinked: Boolean;
begin
  Result := inherited IsOnExecuteLinked and (TMethod(FClient.OnClick).Code = TMethod(Action.OnExecute).Code) and
    (TMethod(FClient.OnClick).Data = TMethod(Action.OnExecute).Data);
end;

procedure TMenuActionLink.SetCaption(const Value: string);
begin
  if IsCaptionLinked then FClient.Caption := Value;
end;

procedure TMenuActionLink.SetChecked(Value: Boolean);
begin
  if IsCheckedLinked then FClient.Checked := Value;
end;

procedure TMenuActionLink.SetEnabled(Value: Boolean);
begin
  if IsEnabledLinked then FClient.Enabled := Value;
end;

procedure TMenuActionLink.SetHint(const Value: string);
begin
  if IsHintLinked then FClient.Hint := Value;
end;

procedure TMenuActionLink.SetImageIndex(Value: Integer);
begin
  if IsImageIndexLinked then FClient.ImageIndex := Value;
end;

procedure TMenuActionLink.SetShortCut(Value: TShortCut);
begin
  if IsShortCutLinked then FClient.ShortCut := Value;
end;

procedure TMenuActionLink.SetVisible(Value: Boolean);
begin
  if IsVisibleLinked then FClient.Visible := Value;
end;

procedure TMenuActionLink.SetOnExecute(Value: TNotifyEvent);
begin
  if IsOnExecuteLinked then FClient.OnClick := Value;
end;

{ ---- TMenuItem ---- }

constructor TMenuItem.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FEnabled := True;
  FVisible := True;
  FImageIndex := -1;
end;

destructor TMenuItem.Destroy;
begin
  if Assigned(FParent) then
    FParent.Remove(Self);
  if Assigned(FItems) then
  begin
    while FItems.Count > 0 do
      TMenuItem(FItems.Last).Free;
    FreeAndNil(FItems);
  end;
  FreeAndNil(FActionLink);
  inherited Destroy;
end;

function TMenuItem.GetItem(AIndex: Integer): TMenuItem;
begin
  if not Assigned(FItems) then
    raise EListError.CreateFmt('Menu index %d out of range', [AIndex]);
  Result := TMenuItem(FItems[AIndex]);
end;

function TMenuItem.GetCount: Integer;
begin
  Result := if Assigned(FItems) then FItems.Count else 0;
end;

function TMenuItem.GetEnumerator: TListEnumerator;
begin
  if not Assigned(FItems) then
    FItems := TList.Create;
  Result := FItems.GetEnumerator;
end;

procedure TMenuItem.Add(AItem: TMenuItem);
begin
  Insert(GetCount, AItem);
end;

procedure TMenuItem.Add(const AItems: array of TMenuItem);
begin
  for var Item in AItems do
    Add(Item);
end;

procedure TMenuItem.Insert(AIndex: Integer; AItem: TMenuItem);
begin
  if Assigned(AItem.FParent) then
    raise EInvalidOperation.Create('Menu item already has a parent');
  if not Assigned(FItems) then
    FItems := TList.Create;
  FItems.Insert(AIndex, AItem);
  AItem.FParent := Self;
  Changed;
end;

procedure TMenuItem.Delete(AIndex: Integer);
begin
  var Item := GetItem(AIndex);
  FItems.Delete(AIndex);
  Item.FParent := nil;
  Changed;
end;

procedure TMenuItem.Remove(AItem: TMenuItem);
begin
  var Index := IndexOf(AItem);
  if Index >= 0 then
    Delete(Index);
end;

procedure TMenuItem.Clear;
begin
  while GetCount > 0 do
    GetItem(GetCount - 1).Free;
end;

function TMenuItem.IndexOf(AItem: TMenuItem): Integer;
begin
  Result := if Assigned(FItems) then FItems.IndexOf(AItem) else -1;
end;

function TMenuItem.Find(const ACaption: string): TMenuItem;
begin
  var Wanted := StripHotkey(ACaption);
  for var Index := 0 to GetCount - 1 do
    if AnsiSameText(StripHotkey(GetItem(Index).Caption), Wanted) then
      Exit(GetItem(Index));
  Result := nil;
end;

function TMenuItem.IsLine: Boolean;
begin
  Result := FCaption = cLineCaption;
end;

function TMenuItem.GetMenuIndex: Integer;
begin
  Result := if Assigned(FParent) then FParent.IndexOf(Self) else -1;
end;

procedure TMenuItem.SetMenuIndex(AValue: Integer);
begin
  if not Assigned(FParent) then
    Exit;
  var Current := GetMenuIndex;
  if AValue >= FParent.Count then
    AValue := FParent.Count - 1;
  if AValue < 0 then
    AValue := 0;
  if AValue <> Current then
  begin
    FParent.FItems.Move(Current, AValue);
    FParent.Changed;
  end;
end;

function TMenuItem.HasParent: Boolean;
begin
  Result := True;
end;

function TMenuItem.GetParentComponent: TComponent;
begin
  if Assigned(FParent) and Assigned(FParent.FParent) then
    Result := FParent
  else
    Result := GetParentMenu;
end;

procedure TMenuItem.SetParentComponent(AValue: TComponent);
begin
  if Assigned(FParent) then
    FParent.Remove(Self);
  if AValue is TMenu then
    TMenu(AValue).Items.Add(Self)
  else if AValue is TMenuItem then
    TMenuItem(AValue).Add(Self);
end;

function TMenuItem.GetParentMenu: TComponent;
begin
  var Item := Self;
  while Assigned(Item.FParent) do
    Item := Item.FParent;
  Result := if Item.Owner is TMenu then Item.Owner else nil;
end;

procedure TMenuItem.GetChildren(Proc: TGetChildProc; Root: TComponent);
begin
  for var Index := 0 to GetCount - 1 do
    Proc(GetItem(Index));
end;

procedure TMenuItem.Changed;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TMenuItem.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then
    Exit;
  FChecked := AValue;
  { a radio group: one checked at a time among the siblings }
  if AValue and FRadioItem and Assigned(FParent) then
    for var Index := 0 to FParent.Count - 1 do
    begin
      var Sibling := FParent[Index];
      if (Sibling <> Self) and Sibling.FRadioItem and (Sibling.FGroupIndex = FGroupIndex) then
        Sibling.FChecked := False;
    end;
  Changed;
end;

procedure TMenuItem.Click;
begin
  if not FEnabled then
    Exit;
  if FAutoCheck and not (Assigned(FActionLink) and (FActionLink.Action is TCustomAction) and
    TCustomAction(FActionLink.Action).AutoCheck) then
    Checked := not Checked;
  if Assigned(FActionLink) and FActionLink.IsOnExecuteLinked then
    FActionLink.Execute(Self)
  else if Assigned(FOnClick) then
    FOnClick(Self)
  else if Assigned(FActionLink) then
    FActionLink.Execute(Self);
end;

procedure TMenuItem.InitiateAction;
begin
  if Assigned(FActionLink) then
    FActionLink.Update;
end;

function TMenuItem.GetAction: TBasicAction;
begin
  Result := if Assigned(FActionLink) then FActionLink.Action else nil;
end;

procedure TMenuItem.SetAction(AValue: TBasicAction);
begin
  if AValue = nil then
    FreeAndNil(FActionLink)
  else
  begin
    if not Assigned(FActionLink) then
      FActionLink := GetActionLinkClass.Create(Self);
    FActionLink.Action := AValue;
    FActionLink.OnChange := DoActionChange;
    ActionChange(AValue, csLoading in AValue.ComponentState);
    AValue.FreeNotification(Self);
  end;
end;

procedure TMenuItem.DoActionChange(Sender: TObject);
begin
  if Sender = GetAction then
    ActionChange(Sender, False);
end;

procedure TMenuItem.ActionChange(Sender: TObject; CheckDefaults: Boolean);
begin
  if not (Sender is TCustomAction) then
    Exit;
  var Source := TCustomAction(Sender);
  if not CheckDefaults or (FCaption = '') then FCaption := Source.Caption;
  if not CheckDefaults or not FChecked then Checked := Source.Checked;
  if not CheckDefaults or FEnabled then FEnabled := Source.Enabled;
  if not CheckDefaults or (FHint = '') then FHint := Source.Hint;
  if not CheckDefaults or (FImageIndex = -1) then FImageIndex := Source.ImageIndex;
  if not CheckDefaults or (FShortCut = 0) then FShortCut := Source.ShortCut;
  if not CheckDefaults or FVisible then FVisible := Source.Visible;
  if not CheckDefaults or not FAutoCheck then FAutoCheck := Source.AutoCheck;
  if not CheckDefaults or (FGroupIndex = 0) then FGroupIndex := Source.GroupIndex;
  if not CheckDefaults or not Assigned(FOnClick) then FOnClick := Source.OnExecute;
  Changed;
end;

function TMenuItem.GetActionLinkClass: TMenuActionLinkClass;
begin
  Result := TMenuActionLink;
end;

procedure TMenuItem.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and Assigned(FActionLink) and (AComponent = FActionLink.Action) then
    FreeAndNil(FActionLink);
end;

{ ---- TMenu ---- }

constructor TMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TMenuItem.Create(Self);
end;

destructor TMenu.Destroy;
begin
  FreeAndNil(FItems);
  inherited Destroy;
end;

procedure TMenu.SetImages(AValue: TComponent);
begin
  if Assigned(FImages) then
    FImages.RemoveFreeNotification(Self);
  FImages := AValue;
  if Assigned(FImages) then
    FImages.FreeNotification(Self);
end;

procedure TMenu.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (AComponent = FImages) then
    FImages := nil;
end;

procedure TMenu.GetChildren(Proc: TGetChildProc; Root: TComponent);
begin
  FItems.GetChildren(Proc, Root);
end;

function FindShortCut(AItem: TMenuItem; AShortCut: TShortCut): TMenuItem;
begin
  for var Index := 0 to AItem.Count - 1 do
  begin
    var Child := AItem[Index];
    Child.InitiateAction;
    if Child.Visible and Child.Enabled then
    begin
      if Child.ShortCut = AShortCut then
        Exit(Child);
      Result := FindShortCut(Child, AShortCut);
      if Assigned(Result) then
        Exit;
    end;
  end;
  Result := nil;
end;

function TMenu.IsShortCut(var Message: TWMKey): Boolean;
begin
  var Shift: TShiftState := [];
  if GetKeyState(VK_SHIFT) < 0 then Include(Shift, ssShift);
  if GetKeyState(VK_CONTROL) < 0 then Include(Shift, ssCtrl);
  if Message.KeyData and $20000000 <> 0 then Include(Shift, ssAlt);
  var Item := FindShortCut(FItems, Vcl.Menus.ShortCut(Message.CharCode, Shift));
  Result := Assigned(Item);
  if Result then
    Item.Click;
end;

{ AKind 0: by command id (the popup's), 1: by shortcut }
function TMenu.FindItem(AValue: NativeInt; AKind: Integer): TMenuItem;
begin
  if AKind = 1 then
    Result := FindShortCut(FItems, TShortCut(AValue))
  else
    Result := nil;
end;

{ ---- TPopupMenu ---- }

constructor TPopupMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FAutoPopup := True;
end;

procedure TPopupMenu.DoPopup(Sender: TObject);
begin
  if Assigned(FOnPopup) then
    FOnPopup(Sender);
end;

procedure TPopupMenu.DoClose;
begin
  if Assigned(FOnClose) then
    FOnClose(Self);
end;

{ the items as a native menu; Commands[id - 1] is the item of command id }
procedure BuildNativeMenu(AMenu: HMENU; AItem: TMenuItem; var ACommands: TArray<TMenuItem>);
begin
  for var Index := 0 to AItem.Count - 1 do
  begin
    var Child := AItem[Index];
    Child.InitiateAction;
    if not Child.Visible then
      Continue;
    if Child.IsLine then
    begin
      AppendMenuW(AMenu, MF_SEPARATOR, 0, nil);
      Continue;
    end;
    var Text := Child.Caption;
    if Child.ShortCut <> 0 then
      Text := Text + #9 + ShortCutToText(Child.ShortCut);
    var Flags: UINT := MF_STRING;
    if not Child.Enabled then Flags := Flags or MF_GRAYED;
    if Child.Checked then Flags := Flags or MF_CHECKED;
    case Child.Break of
      mbBreak: Flags := Flags or MF_MENUBREAK;
      mbBarBreak: Flags := Flags or MF_MENUBARBREAK;
    end;
    if Child.Count > 0 then
    begin
      var SubMenu := CreatePopupMenu;
      BuildNativeMenu(SubMenu, Child, ACommands);
      AppendMenuW(AMenu, Flags or MF_POPUP, UINT_PTR(SubMenu), PWideChar(Text));
    end
    else
    begin
      ACommands := ACommands + [Child];
      AppendMenuW(AMenu, Flags, Length(ACommands), PWideChar(Text));
    end;
    if Child.Default then
      SetMenuDefaultItem(AMenu, GetMenuItemCount(AMenu) - 1, 1);
  end;
end;

procedure TPopupMenu.Popup(X, Y: Integer);
const
  AlignFlags: array[TPopupAlignment] of UINT = (TPM_LEFTALIGN, TPM_RIGHTALIGN, TPM_CENTERALIGN);
  ButtonFlags: array[TTrackButton] of UINT = (TPM_RIGHTBUTTON, TPM_LEFTBUTTON);
var
  Commands: TArray<TMenuItem>;
begin
  FPopupPoint := Point(X, Y);
  DoPopup(Self);
  var Menu := CreatePopupMenu;
  try
    Commands := nil;
    BuildNativeMenu(Menu, Items, Commands);
    { the menu needs a window of this thread to report to }
    var Owner := GetActiveWindow;
    if Owner = 0 then
      Owner := GetForegroundWindow;
    var Command := Integer(TrackPopupMenuEx(Menu, AlignFlags[FAlignment] or ButtonFlags[FTrackButton] or
      TPM_RETURNCMD or TPM_NONOTIFY, X, Y, Owner, nil));
    DoClose;
    if (Command > 0) and (Command <= Length(Commands)) then
      Commands[Command - 1].Click;
  finally
    DestroyMenu(Menu);
  end;
end;

{ ---- builders ---- }

function NewMenu(Owner: TComponent; const AName: string; const Items: array of TMenuItem): TMainMenu;
begin
  Result := TMainMenu.Create(Owner);
  Result.Name := AName;
  Result.Items.Add(Items);
end;

function NewPopupMenu(Owner: TComponent; const AName: string; Alignment: TPopupAlignment; AutoPopup: Boolean;
  const Items: array of TMenuItem): TPopupMenu;
begin
  Result := TPopupMenu.Create(Owner);
  Result.Name := AName;
  Result.Alignment := Alignment;
  Result.AutoPopup := AutoPopup;
  Result.Items.Add(Items);
end;

function NewSubMenu(const ACaption: string; hCtx: Word; const AName: string; const Items: array of TMenuItem;
  AEnabled: Boolean): TMenuItem;
begin
  Result := TMenuItem.Create(nil);
  Result.Caption := ACaption;
  Result.HelpContext := hCtx;
  Result.Name := AName;
  Result.Enabled := AEnabled;
  Result.Add(Items);
end;

function NewItem(const ACaption: string; AShortCut: TShortCut; AChecked, AEnabled: Boolean; AOnClick: TNotifyEvent;
  hCtx: Word; const AName: string): TMenuItem;
begin
  Result := TMenuItem.Create(nil);
  Result.Caption := ACaption;
  Result.ShortCut := AShortCut;
  Result.Checked := AChecked;
  Result.Enabled := AEnabled;
  Result.OnClick := AOnClick;
  Result.HelpContext := hCtx;
  Result.Name := AName;
end;

function NewLine: TMenuItem;
begin
  Result := TMenuItem.Create(nil);
  Result.Caption := cLineCaption;
end;

end.
