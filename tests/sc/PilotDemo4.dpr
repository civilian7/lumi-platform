program PilotDemo4;

{ Port pilot P4: the IDE's editor. A TCodeEditor fills a VCL-shaped form
  with Object Pascal source and its syntax highlighting (the language file
  from Highlighters\ beside the program), takes typed characters at the caret
  and undoes them.

  PilotDemo4            shows the form
  PilotDemo4 <file.bmp> types, undoes, prints each step, paints the form into
                        the file and quits (exit code 1 if a step fails) }

uses
  SysUtils, Classes, Windows, Messages, Vcl.WinForms, Vcl.WinControls,
  Vcl.TextEditor.CodeEditor;

const
  Source =
    'unit Greeting;' + sLineBreak +
    '' + sLineBreak +
    'interface' + sLineBreak +
    '' + sLineBreak +
    '{ 인사말을 만든다 }' + sLineBreak +
    'function Hello(const AName: string): string;' + sLineBreak +
    '' + sLineBreak +
    'implementation' + sLineBreak +
    '' + sLineBreak +
    'function Hello(const AName: string): string;' + sLineBreak +
    'begin' + sLineBreak +
    '  Result := ''안녕하세요, '' + AName;' + sLineBreak +
    'end;' + sLineBreak +
    '' + sLineBreak +
    'end.';

type
  TPilot = class(TWinForm)
  public
    Editor: TCodeEditor;
    procedure Build;
  end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 4';
  SetBounds(100, 100, 640, 400);

  Editor := TCodeEditor.Create(Self);
  Editor.Parent := Self;
  Editor.Align := alClient;
  Editor.SetLanguage('Object Pascal');
  Editor.Text := Source;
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

procedure Check(const AStep: string; AOk: Boolean; const ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AStep, ': ', ADetail);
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
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    var Editor := Pilot.Editor;
    Check('load', Editor.Lines.Count = 15, 'lines=' + IntToStr(Editor.Lines.Count));

    Editor.SetFocus;
    Application.ProcessMessages;
    Check('focus', Editor.Focused, 'editor focused=' + BoolToStr(Editor.Focused, True));

    var Original := Editor.Text;
    for var Ch in '// 끝' do
    begin
      SendMessage(Pilot.Handle, WM_CHAR, WPARAM(Ord(Ch)), 1);
      Application.ProcessMessages;
    end;
    var Typed := Editor.Lines[0];
    Check('type', Typed.StartsWith('// 끝'), 'line 1="' + Typed + '" anywhere=' + BoolToStr(Pos('// 끝', Editor.Text) > 0, True) + ' length ' + IntToStr(Length(Original)) + '->' + IntToStr(Length(Editor.Text)));

    while Editor.CanUndo do
      Editor.DoUndo;
    Application.ProcessMessages;
    Check('undo', Editor.Text = Original, 'line 1="' + Editor.Lines[0] + '"');

    { keys as the keyboard sends them: the caret moves down a line, the character goes there }
    var Before := Editor.TextPosition;
    SendMessage(Pilot.Handle, WM_KEYDOWN, VK_DOWN, 1);
    SendMessage(Pilot.Handle, WM_KEYUP, VK_DOWN, LPARAM($C0000001));
    SendMessage(Pilot.Handle, WM_KEYDOWN, Ord('Z'), 1);
    SendMessage(Pilot.Handle, WM_CHAR, WPARAM(Ord('Z')), 1);
    SendMessage(Pilot.Handle, WM_KEYUP, Ord('Z'), LPARAM($C0000001));
    Application.ProcessMessages;
    var After := Editor.TextPosition;
    Check('arrow key', (After.Line = Before.Line + 1) and Editor.Lines[1].StartsWith('Z'),
      Format('caret line %d -> %d, line 2="%s"', [Before.Line, After.Line, Editor.Lines[1]]));

    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
