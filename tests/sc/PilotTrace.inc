{ Pilot diagnostics (included by the demos): with PILOT_TRACE set, the first
  language exception and the first OS exception (access violation ...) are
  written to standard error with their call stacks - a destructor run after a
  failed constructor would otherwise hide the cause.
  Needs SysUtils and Windows in the program's uses; call InstallPilotTrace
  first thing. }

procedure PilotReportRaise(Obj: TObject; Addr: CodePointer; Frame: Pointer; FrameCount: Longint;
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
  TPilotOSExceptionConverter = function(Code: Longint; const Rec: TExceptionRecord): Pointer;

var
  PilotPreviousExceptObjProc: Pointer;

function PilotReportOSException(Code: Longint; const Rec: TExceptionRecord): Pointer;
begin
  WriteLn(ErrOutput, 'os exception ', Code, ' at ', BackTraceStrFunc(Rec.ExceptionAddress));
  var Frames: array[0..40] of CodePointer;
  var Count := CaptureBacktrace(0, Length(Frames), @Frames[0]);
  for var Index := 0 to Count - 1 do
    WriteLn(ErrOutput, '  ', BackTraceStrFunc(Frames[Index]));
  ExceptObjProc := PilotPreviousExceptObjProc;
  Result := TPilotOSExceptionConverter(PilotPreviousExceptObjProc)(Code, Rec);
end;

procedure InstallPilotTrace;
begin
  if GetEnvironmentVariable('PILOT_TRACE') = '' then
    Exit;
  ExceptionContextProc := PilotReportRaise;
  PilotPreviousExceptObjProc := ExceptObjProc;
  ExceptObjProc := @PilotReportOSException;
end;
