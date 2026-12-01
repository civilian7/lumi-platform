program TinyHost;
{$APPTYPE CONSOLE}
uses SysUtils, Windows;
type
  TAnswer = function: Integer; stdcall;
begin
  WriteLn('loading'); Flush(Output);
  var Module := LoadLibraryW(PWideChar(UnicodeString(ParamStr(1))));
  WriteLn('module=', Module <> 0, ' error=', GetLastError); Flush(Output);
  var Answer := TAnswer(GetProcAddress(Module, 'Answer'));
  WriteLn('answer=', Answer()); Flush(Output);
end.
