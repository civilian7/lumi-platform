program CommandServerApp;

{ A program whose commands other programs run (Vcl.CommandServer): over a
  named pipe, local HTTP and, with --stdio, its standard input and output.
  It says where it is in %LOCALAPPDATA%\Lumi\test\<pid>.json and runs until
  its command test.quit. }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Vcl.Base.Forms, Vcl.Commands, Vcl.CommandServer;

var
  Form: TForm;

begin
  Application.Initialize;
  Application.Unattended := True;
  Application.CreateForm(TForm, Form);
  RegisterCommand('test.add', function: string begin Result := 'Add'; end,
    procedure(ACall: TCommandCall) begin ACall.Result := ACall.ArgInt('a') + ACall.ArgInt('b'); end, 'test', '', '',
    '{"type":"object","properties":{"a":{"type":"integer"},"b":{"type":"integer"}}}');
  RegisterCommand('test.caption', function: string begin Result := 'Caption'; end,
    procedure(ACall: TCommandCall)
    begin
      { on the UI thread: the form is safe to touch }
      Form.Caption := ACall.ArgText('text');
      ACall.Result := Form.Caption;
    end, 'test');
  RegisterCommand('test.fail', function: string begin Result := 'Fail'; end,
    procedure(ACall: TCommandCall) begin raise Exception.Create('on purpose'); end, 'test');
  RegisterCommand('test.quit', function: string begin Result := 'Quit'; end,
    procedure(ACall: TCommandCall) begin Application.Terminate; end, 'test');
  StartCommandPipe(CommandPipeName('lumi-test'));
  StartCommandHttp(0);
  for var Index := 1 to ParamCount do
    if ParamStr(Index) = '--stdio' then
    StartCommandStdio;
  RegisterCommandInstance('test');
  Application.Run;
  StopCommandServers;
end.