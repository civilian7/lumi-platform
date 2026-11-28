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

implementation

uses
  UI.FormFile;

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

initialization
  RegisterFormClasses([TLabel, TButton, TEdit, TImage]);

end.
