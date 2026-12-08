program PilotDemo3;

{ Port pilot P3: text input in a windowless SC control. A TEdit on a
  VCL-shaped form takes characters the form's window receives (WM_CHAR, as the
  keyboard sends them, and WM_IME_CHAR, as an IME sends a finished character),
  then copies and pastes through the clipboard. The user's clipboard text is
  put back afterwards.

  PilotDemo3            shows the form
  PilotDemo3 <file.bmp> types, copies, pastes, prints each step, paints the
                        form into the file and quits (exit code 1 if a step fails) }

uses
  SysUtils, Classes, Windows, Messages, Vcl.WinForms, Vcl.WinControls, Vcl.Clipbrd,
  Vcl.Controls, Vcl.Edit, Vcl.Labels;

type
  TPilot = class(TWinForm)
  public
    Edit: TEdit;
    Note: TLabel;
    procedure Build;
  end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 3';
  SetBounds(100, 100, 420, 180);

  Note := TLabel.Create(Self);
  Note.Parent := Self;
  Note.SetBounds(24, 20, 360, 24);
  Note.Caption := '이름';

  Edit := TEdit.Create(Self);
  Edit.Parent := Self;
  Edit.SetBounds(24, 52, 360, 30);
end;

var
  Pilot: TPilot;
  Failures: Integer = 0;

procedure Check(const AStep: string; AOk: Boolean; const ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AStep, ': ', ADetail);
  if not AOk then
    Inc(Failures);
end;

procedure SendChars(AMessage: Cardinal; const AText: string);
begin
  for var Ch in AText do
  begin
    SendMessage(Pilot.Handle, AMessage, WPARAM(Ord(Ch)), 1);
    Application.ProcessMessages;
  end;
end;

begin
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    Pilot.Edit.SetFocus;
    Application.ProcessMessages;
    Check('focus', Pilot.Edit.Focused, 'edit focused=' + BoolToStr(Pilot.Edit.Focused, True));

    SendChars(WM_CHAR, 'ab한');
    Check('WM_CHAR', Pilot.Edit.Text = 'ab한', 'text="' + Pilot.Edit.Text + '"');

    SendChars(WM_IME_CHAR, '글');
    Check('WM_IME_CHAR', Pilot.Edit.Text = 'ab한글', 'text="' + Pilot.Edit.Text + '"');

    var SavedClipboard := '';
    var HadText := Clipboard.HasFormat(CF_UNICODETEXT);
    if HadText then
      SavedClipboard := Clipboard.AsText;
    try
      Pilot.Edit.SelectAll;
      Pilot.Edit.CopyToClipboard;
      Check('copy', Clipboard.AsText = 'ab한글', 'clipboard="' + Clipboard.AsText + '"');
      Pilot.Edit.Clear;
      Check('clear', Pilot.Edit.Text = '', 'text="' + Pilot.Edit.Text + '"');
      Pilot.Edit.PasteFromClipboard;
      Check('paste', Pilot.Edit.Text = 'ab한글', 'text="' + Pilot.Edit.Text + '"');
    finally
      if HadText then
        Clipboard.AsText := SavedClipboard
      else
        Clipboard.Clear;
    end;

    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
