program PilotDemo7;

{ a GUI program, as the IDE: a console one hands its console to the shell,
  which then writes there instead of into the terminal }
{$APPTYPE GUI}

{ Port pilot P7: the IDE's terminal. A TSCTerminal starts cmd.exe through
  sc_shell.dll (ConPTY + alacritty, beside the program), the command prints
  and exits with a code of its own; the terminal reports the start, the exit
  and the code.

  PilotDemo7            shows the form with an interactive cmd.exe
  PilotDemo7 <file.bmp> runs the command, prints each check, paints the form
                        into the file and quits (exit code 1 if a check fails) }

uses
  SysUtils, Classes, Windows, Messages, Vcl.Forms, Vcl.Controls,
  Vcl.ControlBase, Vcl.Terminal;

type
  TPilot = class(TForm)
  public
    Terminal: TSCTerminal;
    Started: Boolean;
    Exited: Boolean;
    ExitedWith: Integer;
    procedure TerminalStarted(Sender: TObject);
    procedure TerminalExit(Sender: TObject; AExitCode: Integer);
    procedure Build(const AArgs: string);
  end;

procedure TPilot.TerminalStarted(Sender: TObject);
begin
  Started := True;
end;

procedure TPilot.TerminalExit(Sender: TObject; AExitCode: Integer);
begin
  Exited := True;
  ExitedWith := AExitCode;
end;

procedure TPilot.Build(const AArgs: string);
begin
  Caption := 'SC port pilot 7';
  SetBounds(80, 80, 720, 360);

  Terminal := TSCTerminal.Create(Self);
  Terminal.Parent := Self;
  Terminal.Align := alClient;
  Terminal.ShellPath := GetEnvironmentVariable('ComSpec');
  Terminal.ShellArgs := AArgs;
  Terminal.OnStarted := TerminalStarted;
  Terminal.OnExit := TerminalExit;
end;

{ the first exception raised, with where (diagnostics: a destructor after a
  failed constructor would otherwise hide it) }
procedure ReportRaise(Obj: TObject; Addr: CodePointer; Frame: Pointer; FrameCount: Longint;
  Frames: PCodePointer; Context: Pointer; Hardware: Boolean);
begin
  if Obj is Exception then
    WriteLn(ErrOutput, 'raised ', Obj.ClassName, ': ', Exception(Obj).Message, ' at ', BackTraceStrFunc(Addr));
  var Captured: array[0..40] of CodePointer;
  var Count := CaptureBacktrace(0, Length(Captured), @Captured[0]);
  for var Index := 0 to Count - 1 do
    WriteLn(ErrOutput, '  ', BackTraceStrFunc(Captured[Index]));
  ExceptionContextProc := nil;
end;

type
  TOSExceptionConverter = function(Code: Longint; const Rec: TExceptionRecord): Pointer;

var
  PreviousExceptObjProc: Pointer;

{ the same for an OS exception (access violation ...): its address, once }
function ReportOSException(Code: Longint; const Rec: TExceptionRecord): Pointer;
begin
  WriteLn(ErrOutput, 'os exception ', Code, ' at ', BackTraceStrFunc(Rec.ExceptionAddress));
  var Frames: array[0..40] of CodePointer;
  var Count := CaptureBacktrace(0, Length(Frames), @Frames[0]);
  for var Index := 0 to Count - 1 do
    WriteLn(ErrOutput, '  ', BackTraceStrFunc(Frames[Index]));
  ExceptObjProc := PreviousExceptObjProc;
  Result := TOSExceptionConverter(PreviousExceptObjProc)(Code, Rec);
end;

var
  Pilot: TPilot;
  Failures: Integer = 0;

{ the checks go to <file.bmp>.txt: the program runs without standard handles
  (a console child would write into inherited ones instead of its terminal) }
procedure Check(const AStep: string; AOk: Boolean; const ADetail: string);
begin
  var Line := (if AOk then 'ok   ' else 'FAIL ') + AStep + ': ' + ADetail;
  var Report := TStringList.Create;
  try
    if FileExists(ParamStr(1) + '.txt') then
      Report.LoadFromFile(ParamStr(1) + '.txt', TEncoding.UTF8);
    Report.Add(Line);
    Report.SaveToFile(ParamStr(1) + '.txt', TEncoding.UTF8);
  finally
    Report.Free;
  end;
  if not AOk then
    Inc(Failures);
end;

begin
  if GetEnvironmentVariable('PILOT_TRACE') <> '' then
  begin
    ExceptionContextProc := ReportRaise;
    PreviousExceptObjProc := ExceptObjProc;
    ExceptObjProc := @ReportOSException;
  end;
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  if ParamCount >= 1 then
  begin
    { PILOT_ARGS: the shell's arguments (default: print and exit 7) }
    var ShellArgs := GetEnvironmentVariable('PILOT_ARGS');
    if ShellArgs = '' then
      ShellArgs := '/c echo 안녕 터미널 & exit 7';
    Pilot.Build(ShellArgs);
    Pilot.Show;
    Application.ProcessMessages;
    Pilot.Terminal.Start;
    { PILOT_TYPE: typed into the shell as the keyboard would, Enter after it }
    var Typed := GetEnvironmentVariable('PILOT_TYPE');
    if Typed <> '' then
    begin
      Pilot.Terminal.SetFocus;
      var Ready := GetTickCount64 + 1500;
      while GetTickCount64 < Ready do
      begin
        Application.ProcessMessages;
        Sleep(20);
      end;
      for var Ch in Typed do
        SendMessage(Pilot.Handle, WM_CHAR, WPARAM(Ord(Ch)), 1);
      SendMessage(Pilot.Handle, WM_KEYDOWN, VK_RETURN, 1);
      SendMessage(Pilot.Handle, WM_CHAR, 13, 1);
      SendMessage(Pilot.Handle, WM_KEYUP, VK_RETURN, LPARAM($C0000001));
    end;
    { the command runs in its own process: wait for it, the UI still turning }
    var Deadline := GetTickCount64 + 10000;
    while not Pilot.Exited and (GetTickCount64 < Deadline) do
    begin
      Application.ProcessMessages;
      Sleep(20);
    end;
    { the last frames come after the exit notice: let them in }
    var Settle := GetTickCount64 + 1000;
    while GetTickCount64 < Settle do
    begin
      Application.ProcessMessages;
      Sleep(20);
    end;
    if GetEnvironmentVariable('PILOT_TRACE') <> '' then
      WriteLn(ErrOutput, Format('terminal cols=%d rows=%d size=%dx%d alive=%s',
        [Pilot.Terminal.GetCols, Pilot.Terminal.GetRows, Pilot.Terminal.Width, Pilot.Terminal.Height,
         BoolToStr(Pilot.Terminal.IsAlive, True)]));
    Check('started', Pilot.Started, 'OnStarted=' + BoolToStr(Pilot.Started, True));
    Check('exited', Pilot.Exited, 'OnExit=' + BoolToStr(Pilot.Exited, True));
    var Expected := StrToIntDef(GetEnvironmentVariable('PILOT_EXIT'), 7);
    Check('exit code', Pilot.ExitedWith = Expected, 'code=' + IntToStr(Pilot.ExitedWith));
    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Build('');
  Pilot.Show;
  Pilot.Terminal.Start;
  Application.Run;
end.
