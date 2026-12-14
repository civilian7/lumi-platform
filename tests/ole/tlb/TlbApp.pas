program TlbApp;

{ TlbApp <report.txt>: the control class the importer wrote for the Web Browser control (SHDocVw_TLB, imported from
  ieframe.dll by tests\ole\import): made on a form, its typed interface called, an event received. }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Variants, Win32.Foundation, Win32.UI.WindowsAndMessaging,
  Vcl.Styles, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.OleControl, SHDocVw_TLB;

type
  TCatcher = class
    Completed: Boolean;
    Address: string;
    procedure DocumentComplete(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant);
  end;

procedure TCatcher.DocumentComplete(ASender: TObject; const pDisp: IDispatch; var URL: OleVariant);
begin
  Completed := True;
  Address := URL;
end;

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
  var Catcher := TCatcher.Create;
  var Browser := TWebBrowser.Create(Form);
  Browser.Parent := Form;
  Browser.SetBounds(10, 10, 400, 300);
  Browser.OnDocumentComplete := Catcher.DocumentComplete;
  Form.Show;
  Application.ProcessMessages;
  try
    Check(Browser.CreateControl, 'create', 'made from the class id the wrapper set');
    Browser.DefaultInterface.Navigate('about:blank', EmptyParam, EmptyParam, EmptyParam, EmptyParam);
    var Deadline := GetTickCount64 + 5000;
    while (GetTickCount64 < Deadline) and not Catcher.Completed do
      Application.ProcessMessages;
    Check(Catcher.Completed, 'event', 'OnDocumentComplete: ' + Catcher.Address);
    Check(Browser.DefaultInterface.LocationURL = 'about:blank', 'typed interface', 'LocationURL');
  except
    on E: Exception do
      Check(False, 'control', E.ClassName + ': ' + E.Message);
  end;
  Browser.DestroyControl;
  Browser.Free;
  Form.Free;
  if ParamCount > 0 then
    Report.SaveToFile(ParamStr(1));
  if Failed > 0 then
    Halt(1);
end.
