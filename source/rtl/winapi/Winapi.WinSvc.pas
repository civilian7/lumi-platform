unit Winapi.WinSvc;

{ Delphi's Winapi.WinSvc for MoonCompiler (FPC): FPC's WinSvc passed on, plus
  Delphi's var parameter form of StartServiceCtrlDispatcher. }

interface

uses
  Windows, export WinSvc;

function StartServiceCtrlDispatcherW(var lpServiceStartTable: SERVICE_TABLE_ENTRYW): BOOL; overload; stdcall;
  external 'advapi32.dll' name 'StartServiceCtrlDispatcherW';
function StartServiceCtrlDispatcher(var lpServiceStartTable: SERVICE_TABLE_ENTRYW): BOOL; overload; stdcall;
  external 'advapi32.dll' name 'StartServiceCtrlDispatcherW';

implementation

end.
