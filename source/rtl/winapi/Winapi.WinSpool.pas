unit Winapi.WinSpool;

{ Delphi's Winapi.WinSpool for MoonCompiler (FPC): FPC's WinSpool passed on,
  plus Delphi's var parameter forms. }

interface

uses
  Windows, export WinSpool;

function EnumPrinters(Flags: DWORD; Name: PWideChar; Level: DWORD; pPrinterEnum: Pointer; cbBuf: DWORD;
  var pcbNeeded, pcReturned: DWORD): BOOL; overload; stdcall; external 'winspool.drv' name 'EnumPrintersW';
function OpenPrinter(pPrinterName: PWideChar; var phPrinter: THandle; pDefault: Pointer): BOOL; overload; stdcall;
  external 'winspool.drv' name 'OpenPrinterW';

implementation

end.
