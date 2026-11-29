unit Winapi.ShlObj;

{ Delphi's Winapi.ShlObj for MoonCompiler (FPC): FPC's ShlObj, plus the
  names Delphi's unit has besides (system image list sizes, ILIsEmpty). }

interface

uses
  Windows, ActiveX, export ShlObj;

const
  { SHGetImageList sizes }
  SHIL_LARGE = 0;
  SHIL_SMALL = 1;
  SHIL_EXTRALARGE = 2;
  SHIL_SYSSMALL = 3;
  SHIL_JUMBO = 4;
  SHIL_LAST = SHIL_JUMBO;

{ the item ID list is empty (the desktop) }
function ILIsEmpty(APidl: PItemIDList): Boolean; inline;

implementation

function ILIsEmpty(APidl: PItemIDList): Boolean;
begin
  Result := (APidl = nil) or (APidl^.mkid.cb = 0);
end;

end.
