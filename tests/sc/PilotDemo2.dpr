program PilotDemo2;

{ Port pilot P2: SC controls bound to an action on a VCL-shaped form (the
  adapter's TForm). A TSCSwitch and a TSCButton share one AutoCheck action; a
  TSCLabel shows its state. The button is clicked in code: the action toggles
  and the switch follows it.

  PilotDemo2            shows the form
  PilotDemo2 <file.bmp> clicks, prints the states, paints the form into the
                        file and quits (exit code 1 if a state is wrong) }

uses
  SysUtils, Classes, Vcl.Forms, Vcl.Controls, Vcl.ActnList,
  SCBase, SCSwitch, SCButtons, SCLabels;

type
  { Click is protected (as in the VCL): reached through a descendant here }
  TClickable = class(TCustomControl);

  TPilot = class(TForm)
  public
    Actions: TActionList;
    Toggle: TAction;
    Switch: TSCSwitch;
    Button: TSCButton;
    State: TSCLabel;
    procedure ToggleExecute(Sender: TObject);
    procedure Build;
  end;

procedure TPilot.ToggleExecute(Sender: TObject);
begin
  State.Caption := if Toggle.Checked then 'Dark mode: on' else 'Dark mode: off';
end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 2';
  SetBounds(100, 100, 420, 220);

  Actions := TActionList.Create(Self);
  Toggle := TAction.Create(Self);
  Toggle.ActionList := Actions;
  Toggle.Caption := 'Dark mode';
  Toggle.AutoCheck := True;
  Toggle.OnExecute := ToggleExecute;

  Switch := TSCSwitch.Create(Self);
  Switch.Parent := Self;
  Switch.SetBounds(24, 24, 200, 32);
  Switch.Action := Toggle;

  Button := TSCButton.Create(Self);
  Button.Parent := Self;
  Button.SetBounds(24, 72, 160, 34);
  Button.Action := Toggle;

  State := TSCLabel.Create(Self);
  State.Parent := Self;
  State.SetBounds(24, 124, 300, 24);
  State.Caption := 'Dark mode: off';
end;

var
  Pilot: TPilot;

begin
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    TClickable(Pilot.Button).Click;
    Application.ProcessMessages;
    var Ok := Pilot.Toggle.Checked and Pilot.Switch.Checked and (Pilot.State.Caption = 'Dark mode: on');
    WriteLn('action=', Pilot.Toggle.Checked, ' switch=', Pilot.Switch.Checked, ' label="', Pilot.State.Caption,
      '" button="', Pilot.Button.Caption, '"');
    Pilot.SaveScreenshot(ParamStr(1));
    if not Ok then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
