program LineInfo;

{$APPTYPE CONSOLE}

{ the error window's file and line: an exception raised in the RTL package (StrToInt) - its frames as text.
  The package's line information is in rtl100.dbg beside it (-Xg); the program's own in itself. }

uses
  SysUtils;

procedure Convert;
begin
  WriteLn(StrToInt('not a number'));
end;

begin
  try
    Convert;
  except
    on E: Exception do
    begin
      WriteLn(BackTraceStrFunc(ExceptAddr));
      for var Index := 0 to ExceptFrameCount - 1 do
        WriteLn(BackTraceStrFunc(ExceptFrames[Index]));
    end;
  end;
end.
