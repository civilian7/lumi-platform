unit Winapi.ShlObj;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.ShlObj: the generated Win32.* units passed on (tools\win32gen); Delphi's names and
  parameter forms come from Win32.Delphi. The shell namespace: item ID lists, IShellFolder, SHGetImageList. }

interface

uses
  Winapi.Windows,
  Winapi.ActiveX,
  export Win32.UI.Shell,
  export Win32.UI.Shell.Common,
  export Win32.Delphi;

const
  { Delphi's IID constants (the metadata gives the GUID on the interface: IShellFolder as a TGUID works too) }
  IID_IShellFolder: TGUID = '{000214E6-0000-0000-C000-000000000046}';
  IID_IShellFolder2: TGUID = '{93F2F68C-1D1B-11D3-A30E-00C04F79ABD1}';
  IID_IContextMenu: TGUID = '{000214E4-0000-0000-C000-000000000046}';
  IID_IExtractIconW: TGUID = '{000214FA-0000-0000-C000-000000000046}';

{ the item ID list is empty (the desktop) }
function ILIsEmpty(APidl: PItemIDList): Boolean; inline;

implementation

function ILIsEmpty(APidl: PItemIDList): Boolean;
begin
  Result := (APidl = nil) or (APidl^.mkid.cb = 0);
end;

end.
