program OleApp;

{ OleApp <report.txt>: the ActiveX host - the Microsoft Web Browser control made on a form, its automation
  interface called, its persisted data kept. One line per check, "ok" or "FAIL". }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Variants, Win32.Foundation, Win32.UI.WindowsAndMessaging,
  Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.OleControl;

const
  WebBrowserClass = '{8856F961-340A-11D0-A96B-00C04FD705A2}';

var
  Report: TStringList;
  Failed: Integer;

procedure Check(AOk: Boolean; const AName, ADetail: string);
begin
  Report.Add((if AOk then 'ok   ' else 'FAIL ') + AName + ': ' + ADetail);
  if not AOk then
    Inc(Failed);
end;

begin
  Report := TStringList.Create;
  Application.Initialize;
  Application.Unattended := True;
  var Form := TForm.Create(nil);
  Form.Width := 600;
  Form.Height := 400;
  var Control := TOleControl.Create(Form);
  Control.Parent := Form;
  Control.SetBounds(10, 10, 400, 300);
  Control.ClassId := WebBrowserClass;
  Form.Show;
  Application.ProcessMessages;

  try
    Check(Control.CreateControl, 'create', 'the control is made and in place');
    Check(Control.Active, 'active', 'active');
    Check(Control.Dispatch <> nil, 'dispatch', 'the automation interface');
    try
      Control.SetOleProperty('Silent', True);
      Check(Control.GetOleProperty('Silent') = True, 'property', 'Silent put and read back');
      Control.CallMethod('Navigate', ['about:blank']);
      var Deadline := GetTickCount64 + 5000;
      while (GetTickCount64 < Deadline) and (Control.GetOleProperty('LocationURL') <> 'about:blank') do
        Application.ProcessMessages;
      Check(Control.GetOleProperty('LocationURL') = 'about:blank', 'method', 'Navigate and LocationURL');
      Check(Control.EventName(259) <> '', 'events', 'DocumentComplete named: ' + Control.EventName(259));
    except
      on E: Exception do
        Check(False, 'automation', E.Message);
    end;
  except
    on E: Exception do
      Check(False, 'create', E.ClassName + ': ' + E.Message);
  end;

  Control.DestroyControl;
  Check(not Control.Active, 'destroy', 'destroyed');
  Control.Free;
  Form.Free;

  if ParamCount > 0 then
    Report.SaveToFile(ParamStr(1));
  if Failed > 0 then
    Halt(1);
end.
