unit UI.StdCtrls;

{ Label, Button and single-line Edit on the windowless foundation. How they
  look - colors, borders, radius, font, alignment, padding - is CSS
  (UI.Styles): type selectors Label, Button, Edit. }

interface

uses
  SysUtils, Classes, Win32.UI.Input.KeyboardAndMouse, UI.Styles, UI.Graphics, UI.Controls;

type
  TLabel = class(TControl)
  private
    FCaption: string;
    function GetCaption: string;
    procedure SetCaption(const AValue: string);
  protected
    procedure Paint(ACanvas: TCanvas); override;
    function TextBaseline: Single; override;
  public
    constructor Create(AOwner: TComponent); override;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
  published
    property Caption: string read GetCaption write SetCaption;
  end;

  { A picture: fitted inside the control keeping its shape (Proportional,
    the default) or stretched to it. Its box (background, border) is CSS,
    type selector Image. }
  TImage = class(TControl)
  private
    FPicture: TPicture;
    FProportional: Boolean;
    procedure SetPicture(AValue: TPicture);
    procedure SetProportional(AValue: Boolean);
    procedure PictureChanged(Sender: TObject);
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Picture: TPicture read FPicture write SetPicture;
    property Proportional: Boolean read FProportional write SetProportional default True;
  end;

  TButton = class(TControl)
  private
    FCaption: string;
    FHot, FPressed: Boolean;
    FElevationRequired: Boolean;
    FOnClick: TNotifyEvent;
    procedure SetElevationRequired(AValue: Boolean);
    function GetCaption: string;
    procedure SetCaption(const AValue: string);
  protected
    procedure Paint(ACanvas: TCanvas); override;
    function TextBaseline: Single; override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure MouseUp(X, Y: Single; AShift: TShiftState); override;
    procedure MouseMove(X, Y: Single; AShift: TShiftState); override;
    procedure MouseLeave; override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure FocusChanged(AFocused: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    function StyleStates: TStyleStates; override;
    { Same as a user click: runs OnClick on the calling thread. }
    procedure Click;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
    function AutomationCanInvoke: Boolean; override;
    procedure AutomationInvoke; override;
  published
    { the action needs administrator rights (Application.RunElevated): the
      button shows the shield, as Windows' own buttons do (CSS Button::icon) }
    property ElevationRequired: Boolean read FElevationRequired write SetElevationRequired default False;
    property Caption: string read GetCaption write SetCaption;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
  end;

  TEdit = class(TControl)
  private
    FText: string;
    FCaret: Integer;
    FCaretOn: Boolean;
    FScroll: Single;
    FOnChange: TNotifyEvent;
    function GetText: string;
    procedure SetText(const AValue: string);
    procedure Edited(const ANewText: string; ANewCaret: Integer);
  protected
    procedure Paint(ACanvas: TCanvas); override;
    function TextBaseline: Single; override;
    procedure MouseDown(X, Y: Single; AShift: TShiftState); override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure KeyChar(AChar: WideChar); override;
    procedure FocusChanged(AFocused: Boolean); override;
    procedure Tick; override;
  public
    constructor Create(AOwner: TComponent); override;
    property CaretPos: Integer read FCaret;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
    function AutomationValue(out AValue: string): Boolean; override;
    function AutomationReadOnly: Boolean; override;
    procedure SetAutomationValue(const AValue: string); override;
  published
    property Text: string read GetText write SetText;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  { a box with a check mark and a caption beside it; a click, Space toggles it (CSS: CheckBox, its
    parts ::box and ::mark, :checked) }
  TCheckBox = class(TControl)
  private
    FCaption: string;
    FChecked: Boolean;
    FOnClick: TNotifyEvent;
    function GetCaption: string;
    procedure SetCaption(const AValue: string);
  protected
    procedure SetChecked(AValue: Boolean); virtual;
    procedure Paint(ACanvas: TCanvas); override;
    function TextBaseline: Single; override;
    procedure MouseUp(X, Y: Single; AShift: TShiftState); override;
    procedure KeyDown(var AKey: Word; AShift: TShiftState); override;
    procedure FocusChanged(AFocused: Boolean); override;
    { a click or Space: a check box toggles, a radio button is checked }
    procedure Toggle; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    function StyleStates: TStyleStates; override;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
    function AutomationCanInvoke: Boolean; override;
    procedure AutomationInvoke; override;
  published
    property Caption: string read GetCaption write SetCaption;
    property Checked: Boolean read FChecked write SetChecked default False;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
  end;

  { one of a group: checking it unchecks the other radio buttons on the same parent (CSS: RadioButton) }
  TRadioButton = class(TCheckBox)
  protected
    procedure SetChecked(AValue: Boolean); override;
    procedure Paint(ACanvas: TCanvas); override;
    procedure Toggle; override;
  end;

  { a frame with a caption on its top edge that holds other controls (CSS: GroupBox, ::caption) }
  TGroupBox = class(TControl)
  private
    FCaption: string;
    function GetCaption: string;
    procedure SetCaption(const AValue: string);
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
    function AcceptsControls: Boolean; override;
    function AutomationKind: TAutomationKind; override;
    function AutomationName: string; override;
  published
    property Caption: string read GetCaption write SetCaption;
  end;

implementation

uses
  UI.FormFile;

{ the controls whose one text line sits centred in their height }
function TLabel.TextBaseline: Single;
begin
  Result := TextBaselineIn(ComputedStyle, Height);
end;

function TButton.TextBaseline: Single;
begin
  Result := TextBaselineIn(ComputedStyle, Height);
end;

function TEdit.TextBaseline: Single;
begin
  Result := TextBaselineIn(ComputedStyle, Height);
end;

function TCheckBox.TextBaseline: Single;
begin
  Result := TextBaselineIn(ComputedStyle, Height);
end;

{ TLabel }

{ TImage }

constructor TImage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FProportional := True;
  FPicture := TPicture.Create;
  FPicture.OnChange := PictureChanged;
end;

destructor TImage.Destroy;
begin
  FPicture.Free;
  inherited Destroy;
end;

procedure TImage.SetPicture(AValue: TPicture);
begin
  FPicture.Assign(AValue);
end;

procedure TImage.SetProportional(AValue: Boolean);
begin
  if FProportional = AValue then
    Exit;
  FProportional := AValue;
  Changed;
end;

procedure TImage.PictureChanged(Sender: TObject);
begin
  Changed;
end;

procedure TImage.Paint(ACanvas: TCanvas);
begin
  var Style := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, Style);
  if FPicture.Empty then
    Exit;
  var BoxWidth: Single := Width - 2 * Style.Padding;
  var BoxHeight: Single := Height - 2 * Style.Padding;
  if (BoxWidth <= 0) or (BoxHeight <= 0) or (FPicture.Width = 0) or (FPicture.Height = 0) then
    Exit;
  var DrawWidth := BoxWidth;
  var DrawHeight := BoxHeight;
  if FProportional then
  begin
    var Scale := BoxWidth / FPicture.Width;
    if FPicture.Height * Scale > BoxHeight then
      Scale := BoxHeight / FPicture.Height;
    DrawWidth := FPicture.Width * Scale;
    DrawHeight := FPicture.Height * Scale;
  end;
  ACanvas.DrawPicture(FPicture, Style.Padding + (BoxWidth - DrawWidth) / 2, Style.Padding + (BoxHeight - DrawHeight) / 2,
    DrawWidth, DrawHeight);
end;

constructor TLabel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
end;

function TLabel.GetCaption: string;
begin
  UILock; try Result := FCaption; finally UIUnlock; end;
end;

procedure TLabel.SetCaption(const AValue: string);
begin
  UILock; try FCaption := AValue; finally UIUnlock; end;
  Changed;
end;

procedure TLabel.Paint(ACanvas: TCanvas);
var
  S: TStyle;
begin
  S := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, S);
  ACanvas.DrawText(FCaption, S.Padding, 0, Width - 2 * S.Padding, Height, S);
end;

{ TButton }

constructor TButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  SetBounds(0, 0, 88, 30);
end;

function TButton.GetCaption: string;
begin
  UILock; try Result := FCaption; finally UIUnlock; end;
end;

procedure TButton.SetCaption(const AValue: string);
begin
  UILock; try FCaption := AValue; finally UIUnlock; end;
  Changed;
end;

procedure TButton.Click;
begin
  if Assigned(FOnClick) and Enabled then
    FOnClick(Self);
end;

function TButton.StyleStates: TStyleStates;
begin
  Result := inherited StyleStates;
  if FHot then Include(Result, ssHover);
  if FPressed then Include(Result, ssActive);
end;

procedure TButton.SetElevationRequired(AValue: Boolean);
begin
  FElevationRequired := AValue;
  Changed;
end;

const
  GlyphShield = #$EA18;

procedure TButton.Paint(ACanvas: TCanvas);
const
  Gap = 6;
begin
  var Style := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, Style);
  if not FElevationRequired then
  begin
    ACanvas.DrawText(FCaption, Style.Padding, 0, Width - 2 * Style.Padding, Height, Style);
    Exit;
  end;
  { shield and caption, centered together }
  var IconStyle := ComputedStyle('icon');
  var ShieldWidth := ACanvas.TextWidth(GlyphShield, IconStyle);
  var CaptionWidth := ACanvas.TextWidth(FCaption, Style);
  var Left: Single := (Width - ShieldWidth - Gap - CaptionWidth) / 2;
  if Left < Style.Padding then
    Left := Style.Padding;
  ACanvas.DrawText(GlyphShield, Left, 0, ShieldWidth + 1, Height, IconStyle);
  ACanvas.DrawText(FCaption, Left + ShieldWidth + Gap, 0, Width - Left - ShieldWidth - Gap - Style.Padding, Height, Style);
end;

procedure TButton.MouseDown(X, Y: Single; AShift: TShiftState);
begin
  FPressed := True;
  Changed;
end;

procedure TButton.MouseUp(X, Y: Single; AShift: TShiftState);
var
  Inside: Boolean;
begin
  Inside := (X >= 0) and (Y >= 0) and (X < Width) and (Y < Height);
  FPressed := False;
  Changed;
  if Inside then
    Click;
end;

procedure TButton.MouseMove(X, Y: Single; AShift: TShiftState);
begin
  if not FHot then
  begin
    FHot := True;
    Changed;
  end;
end;

procedure TButton.MouseLeave;
begin
  FHot := False;
  Changed;
end;

procedure TButton.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  if AKey in [VK_RETURN, VK_SPACE] then
    Click;
end;

procedure TButton.FocusChanged(AFocused: Boolean);
begin
  Changed;
end;

{ TEdit }

constructor TEdit.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  SetBounds(0, 0, 160, 28);
end;

function TEdit.GetText: string;
begin
  UILock; try Result := FText; finally UIUnlock; end;
end;

procedure TEdit.SetText(const AValue: string);
begin
  UILock;
  try
    FText := AValue;
    if FCaret > Length(FText) then FCaret := Length(FText);
  finally
    UIUnlock;
  end;
  Changed;
end;

procedure TEdit.Edited(const ANewText: string; ANewCaret: Integer);
begin
  UILock;
  try
    FText := ANewText;
    FCaret := ANewCaret;
    FCaretOn := True;
  finally
    UIUnlock;
  end;
  Changed;
  AutomationValueChanged;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TEdit.Paint(ACanvas: TCanvas);
var
  S, T: TStyle;
  CX, Pad, B: Single;
  Caret: TStyleColor;
begin
  S := ComputedStyle;
  ACanvas.PaintBox(0, 0, Width, Height, S);
  B := S.BorderWidth;
  Pad := S.Padding + B;
  { the text scrolls: always start-aligned }
  T := S;
  T.TextAlign := txStart;
  ACanvas.PushClip(B, B, Width - 2 * B, Height - 2 * B);
  try
    CX := ACanvas.CaretX(FText, FCaret, T);
    if CX - FScroll > Width - 2 * Pad then FScroll := CX - (Width - 2 * Pad);
    if CX - FScroll < 0 then FScroll := CX;
    ACanvas.DrawText(FText, Pad - FScroll, 0, 100000, Height, T);
    if Focused and FCaretOn then
    begin
      Caret := S.CaretColor;
      if Caret.A <= 0 then Caret := S.Color;
      ACanvas.FillRect(Pad - FScroll + CX, 5, 1, Height - 10, Caret);
    end;
  finally
    ACanvas.PopClip;
  end;
end;

procedure TEdit.MouseDown(X, Y: Single; AShift: TShiftState);
begin
  { MVP: clicking puts the caret at the end }
  UILock; try FCaret := Length(FText); FCaretOn := True; finally UIUnlock; end;
  Changed;
end;

procedure TEdit.KeyDown(var AKey: Word; AShift: TShiftState);
var
  T: string;
  C: Integer;
begin
  T := GetText;
  C := FCaret;
  case AKey of
    VK_LEFT: if C > 0 then Dec(C);
    VK_RIGHT: if C < Length(T) then Inc(C);
    VK_HOME: C := 0;
    VK_END: C := Length(T);
    VK_BACK:
      if C > 0 then
      begin
        Delete(T, C, 1);
        Edited(T, C - 1);
        Exit;
      end;
    VK_DELETE:
      if C < Length(T) then
      begin
        Delete(T, C + 1, 1);
        Edited(T, C);
        Exit;
      end;
  else
    Exit;
  end;
  UILock; try FCaret := C; FCaretOn := True; finally UIUnlock; end;
  Changed;
end;

procedure TEdit.KeyChar(AChar: WideChar);
var
  T: string;
begin
  T := GetText;
  Insert(AChar, T, FCaret + 1);
  Edited(T, FCaret + 1);
end;

procedure TEdit.FocusChanged(AFocused: Boolean);
begin
  FCaretOn := AFocused;
  if AFocused then FCaret := Length(FText);
  Changed;
end;

procedure TEdit.Tick;
begin
  FCaretOn := not FCaretOn;
  Changed;
end;

{ ---- UI Automation ---- }

function TLabel.AutomationKind: TAutomationKind; begin Result := akText; end;
function TLabel.AutomationName: string; begin Result := Caption; end;

function TButton.AutomationKind: TAutomationKind; begin Result := akButton; end;
function TButton.AutomationName: string; begin Result := Caption; end;
function TButton.AutomationCanInvoke: Boolean; begin Result := True; end;

procedure TButton.AutomationInvoke;
begin
  Click;
end;

function TEdit.AutomationKind: TAutomationKind; begin Result := akEdit; end;
{ the hint describes the field; a label next to it is not linked (yet) }
function TEdit.AutomationName: string; begin Result := Hint; end;
function TEdit.AutomationReadOnly: Boolean; begin Result := False; end;

function TEdit.AutomationValue(out AValue: string): Boolean;
begin
  AValue := Text;
  Result := True;
end;

{ as if typed: OnChange runs, the caret goes to the end }
procedure TEdit.SetAutomationValue(const AValue: string);
begin
  Edited(AValue, Length(AValue));
end;

{ TCheckBox }

const
  GlyphCheckMark = #$E73E;
  CheckBoxSize = 16;
  CheckBoxGap = 8;

constructor TCheckBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  SetBounds(0, 0, 120, 24);
end;

function TCheckBox.GetCaption: string;
begin
  UILock; try Result := FCaption; finally UIUnlock; end;
end;

procedure TCheckBox.SetCaption(const AValue: string);
begin
  UILock; try FCaption := AValue; finally UIUnlock; end;
  Changed;
end;

procedure TCheckBox.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then
    Exit;
  FChecked := AValue;
  Changed;
end;

procedure TCheckBox.Toggle;
begin
  Checked := not Checked;
end;

procedure TCheckBox.Paint(ACanvas: TCanvas);
begin
  var Style := ComputedStyle;
  var BoxTop := (Height - CheckBoxSize) / 2;
  ACanvas.PaintBox(0, BoxTop, CheckBoxSize, CheckBoxSize, ComputedStyle('box'));
  if FChecked then
    ACanvas.DrawText(GlyphCheckMark, 0, BoxTop, CheckBoxSize, CheckBoxSize, ComputedStyle('mark'));
  ACanvas.DrawText(FCaption, CheckBoxSize + CheckBoxGap, 0, Width - CheckBoxSize - CheckBoxGap, Height, Style);
end;

procedure TCheckBox.MouseUp(X, Y: Single; AShift: TShiftState);
begin
  if (X >= 0) and (Y >= 0) and (X < Width) and (Y < Height) and Enabled then
  begin
    Toggle;
    if Assigned(FOnClick) then
      FOnClick(Self);
  end;
end;

procedure TCheckBox.KeyDown(var AKey: Word; AShift: TShiftState);
begin
  if AKey = VK_SPACE then
  begin
    Toggle;
    if Assigned(FOnClick) then
      FOnClick(Self);
  end;
end;

procedure TCheckBox.FocusChanged(AFocused: Boolean);
begin
  Changed;
end;

function TCheckBox.StyleStates: TStyleStates;
begin
  Result := inherited StyleStates;
  if FChecked then Include(Result, ssChecked);
end;

function TCheckBox.AutomationKind: TAutomationKind; begin Result := akButton; end;
function TCheckBox.AutomationName: string; begin Result := Caption; end;
function TCheckBox.AutomationCanInvoke: Boolean; begin Result := Enabled; end;

procedure TCheckBox.AutomationInvoke;
begin
  Toggle;
  if Assigned(FOnClick) then
    FOnClick(Self);
end;

{ TRadioButton }

procedure TRadioButton.SetChecked(AValue: Boolean);
begin
  inherited SetChecked(AValue);
  { one of the group: the others on the same parent let go }
  if AValue and Assigned(Parent) then
    for var Index := 0 to Parent.ChildCount - 1 do
      if (Parent.Children[Index] is TRadioButton) and (Parent.Children[Index] <> Self) then
        TRadioButton(Parent.Children[Index]).Checked := False;
end;

procedure TRadioButton.Toggle;
begin
  Checked := True;
end;

procedure TRadioButton.Paint(ACanvas: TCanvas);
begin
  var Style := ComputedStyle;
  var BoxTop := (Height - CheckBoxSize) / 2;
  ACanvas.PaintBox(0, BoxTop, CheckBoxSize, CheckBoxSize, ComputedStyle('box'));
  if Checked then
  begin
    var Dot := ComputedStyle('mark');
    ACanvas.FillRect(CheckBoxSize / 2 - 4, BoxTop + CheckBoxSize / 2 - 4, 8, 8, Dot.Color, 4);
  end;
  ACanvas.DrawText(Caption, CheckBoxSize + CheckBoxGap, 0, Width - CheckBoxSize - CheckBoxGap, Height, Style);
end;

{ TGroupBox }

constructor TGroupBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SetBounds(0, 0, 185, 105);
end;

function TGroupBox.GetCaption: string;
begin
  UILock; try Result := FCaption; finally UIUnlock; end;
end;

procedure TGroupBox.SetCaption(const AValue: string);
begin
  UILock; try FCaption := AValue; finally UIUnlock; end;
  Changed;
end;

function TGroupBox.AcceptsControls: Boolean;
begin
  Result := True;
end;

procedure TGroupBox.Paint(ACanvas: TCanvas);
begin
  var Style := ComputedStyle;
  var CaptionStyle := ComputedStyle('caption');
  var CaptionHeight := CaptionStyle.FontSize * 1.5;
  { the frame from the caption's middle down; the caption over its top edge }
  ACanvas.PaintBox(0, CaptionHeight / 2, Width, Height - CaptionHeight / 2, Style);
  if FCaption <> '' then
  begin
    var CaptionWidth := ACanvas.TextWidth(FCaption, CaptionStyle) + 2 * CaptionStyle.Padding;
    ACanvas.PaintBox(8, 0, CaptionWidth, CaptionHeight, CaptionStyle);
    ACanvas.DrawText(FCaption, 8 + CaptionStyle.Padding, 0, CaptionWidth, CaptionHeight, CaptionStyle);
  end;
end;

function TGroupBox.AutomationKind: TAutomationKind; begin Result := akPane; end;
function TGroupBox.AutomationName: string; begin Result := Caption; end;

initialization
  RegisterFormClasses([TLabel, TEdit, TButton, TCheckBox, TRadioButton, TGroupBox], 'Standard');
  RegisterFormClasses([TImage], 'Additional');

end.
