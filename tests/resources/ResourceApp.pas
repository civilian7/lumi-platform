program ResourceApp;

{$APPTYPE CONSOLE}

{ the project file's resources in the program: GREETING (data\greeting.txt) read back by name }

uses
  SysUtils, Classes, Windows;

begin
  var Stream := TResourceStream.Create(HInstance, 'GREETING', RT_RCDATA);
  try
    var Text: AnsiString;
    SetLength(Text, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Text[1], Stream.Size);
    WriteLn(Text);
  finally
    Stream.Free;
  end;
end.
