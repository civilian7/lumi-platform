unit Winapi.WinSpool;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.WinSpool: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. Printers (winspool.drv) and the GDI print jobs. }

interface

uses
  Winapi.Windows,
  export Win32.Graphics.Printing,
  export Win32.Storage.Xps,
  export Win32.Delphi;

implementation

end.
