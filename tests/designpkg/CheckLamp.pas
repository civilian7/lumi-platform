unit CheckLamp;

{ The installed package's component: a lamp, on or off. }

interface

uses
  Classes, Vcl.Base.Controls, Vcl.Base.Graphics, Vcl.Styles;

type
  TCheckLamp = class(TControl)
  private
    FLit: Boolean;
    procedure SetLit(AValue: Boolean);
  protected
    procedure Paint(ACanvas: TCanvas); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Lit: Boolean read FLit write SetLit default False;
  end;

{ the design-time part: Delphi's Register (REGPROCS), run as the package is installed }
procedure Register;

var
  { how many times Register ran (the test reads it through the package's export) }
  CheckLampRegistered: Integer;

implementation

uses
  TypInfo, Vcl.FormFile, Vcl.Designer, Vcl.Timers, Vcl.Inspector.Editors;

type
  { a verb with PrepareItem's check and sub items; a double click stays the default event's (TDefaultEditor) }
  TCheckLampEditor = class(TDefaultEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    procedure PrepareItem(AIndex: Integer; AItem: TVerbItem); override;
  end;

  { for a class of the platform's: with the package gone, it must be forgotten }
  TCheckTimerEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
  end;

  TCheckIntervalEditor = class(TTextInspectorEditor);

function TCheckLampEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TCheckLampEditor.GetVerb(AIndex: Integer): string;
begin
  Result := 'Lamp';
end;

procedure TCheckLampEditor.PrepareItem(AIndex: Integer; AItem: TVerbItem);
begin
  var Lamp := Component as TCheckLamp;
  AItem.Checked := Lamp.Lit;
  AItem.Add('On', procedure begin Lamp.Lit := True; end);
  AItem.Add('Off', procedure begin Lamp.Lit := False; end);
end;

function TCheckTimerEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TCheckTimerEditor.GetVerb(AIndex: Integer): string;
begin
  Result := 'Check timer';
end;

constructor TCheckLamp.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  SetBounds(0, 0, 24, 24);
end;

procedure TCheckLamp.SetLit(AValue: Boolean);
begin
  FLit := AValue;
  Changed;
end;

procedure TCheckLamp.Paint(ACanvas: TCanvas);
begin
  ACanvas.PaintBox(0, 0, Width, Height, ComputedStyle);
end;

procedure Register;
begin
  Inc(CheckLampRegistered);
  RegisterComponentEditor(TCheckLamp, TCheckLampEditor);
  RegisterComponentEditor(TTimer, TCheckTimerEditor);
  RegisterPropertyEditor(GetPropInfo(TTimer, 'Interval')^.PropType, TTimer, 'Interval', TCheckIntervalEditor);
end;

initialization
  RegisterFormClasses([TCheckLamp], 'Samples');

end.
