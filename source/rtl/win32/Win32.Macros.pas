unit Win32.Macros;

{ The Windows SDK macros that the metadata cannot carry (they are C
  preprocessor macros, not declarations). Hand-written; win32gen copies this
  file next to the generated units and puts it in the win32 package. Names and
  results follow the SDK headers (minwindef.h, winerror.h, windowsx.h). }

{ part of the windows package, below the RTL: compiled with the RTL's options, so it says its mode }
{$mode objfpc}{$H+}

interface

uses
  Win32.Foundation;

const
  { timezoneapi.h: GetTimeZoneInformation's failure }
  TIME_ZONE_ID_INVALID = Cardinal($FFFFFFFF);

function SUCCEEDED(hr: HRESULT): Boolean; inline;
function FAILED(hr: HRESULT): Boolean; inline;
function HRESULT_FROM_WIN32(x: Cardinal): HRESULT; inline;

function LOWORD(l: NativeUInt): Word; inline;
function HIWORD(l: NativeUInt): Word; inline;
function LOBYTE(w: NativeUInt): Byte; inline;
function HIBYTE(w: NativeUInt): Byte; inline;
function MAKEWORD(a, b: Byte): Word; inline;
function MAKELONG(a, b: Word): Cardinal; inline;
function MAKEWPARAM(l, h: Word): WPARAM; inline;
function MAKELPARAM(l, h: Word): LPARAM; inline;
function MAKELRESULT(l, h: Word): LRESULT; inline;

{ windowsx.h: signed coordinates from a mouse message }
function GET_X_LPARAM(lp: LPARAM): Integer; inline;
function GET_Y_LPARAM(lp: LPARAM): Integer; inline;
function GET_WHEEL_DELTA_WPARAM(wp: WPARAM): SmallInt; inline;
function GET_KEYSTATE_WPARAM(wp: WPARAM): Word; inline;

{ winuser.h: an integer resource identifier where a name is expected }
function MAKEINTRESOURCEW(i: Word): PWideChar; inline;
function IS_INTRESOURCE(p: Pointer): Boolean; inline;

implementation

function SUCCEEDED(hr: HRESULT): Boolean;
begin
  Result := hr >= 0;
end;

function FAILED(hr: HRESULT): Boolean;
begin
  Result := hr < 0;
end;

function HRESULT_FROM_WIN32(x: Cardinal): HRESULT;
begin
  if HRESULT(x) <= 0 then
    Result := HRESULT(x)
  else
    Result := HRESULT((x and $0000FFFF) or (7 shl 16) or $80000000);
end;

function LOWORD(l: NativeUInt): Word;
begin
  Result := Word(l and $FFFF);
end;

function HIWORD(l: NativeUInt): Word;
begin
  Result := Word((l shr 16) and $FFFF);
end;

function LOBYTE(w: NativeUInt): Byte;
begin
  Result := Byte(w and $FF);
end;

function HIBYTE(w: NativeUInt): Byte;
begin
  Result := Byte((w shr 8) and $FF);
end;

function MAKEWORD(a, b: Byte): Word;
begin
  Result := Word(a) or (Word(b) shl 8);
end;

function MAKELONG(a, b: Word): Cardinal;
begin
  Result := Cardinal(a) or (Cardinal(b) shl 16);
end;

function MAKEWPARAM(l, h: Word): WPARAM;
begin
  Result := WPARAM(MAKELONG(l, h));
end;

function MAKELPARAM(l, h: Word): LPARAM;
begin
  Result := LPARAM(MAKELONG(l, h));
end;

function MAKELRESULT(l, h: Word): LRESULT;
begin
  Result := LRESULT(MAKELONG(l, h));
end;

function GET_X_LPARAM(lp: LPARAM): Integer;
begin
  Result := SmallInt(LOWORD(NativeUInt(lp)));
end;

function GET_Y_LPARAM(lp: LPARAM): Integer;
begin
  Result := SmallInt(HIWORD(NativeUInt(lp)));
end;

function GET_WHEEL_DELTA_WPARAM(wp: WPARAM): SmallInt;
begin
  Result := SmallInt(HIWORD(wp));
end;

function GET_KEYSTATE_WPARAM(wp: WPARAM): Word;
begin
  Result := LOWORD(wp);
end;

function MAKEINTRESOURCEW(i: Word): PWideChar;
begin
  Result := PWideChar(NativeUInt(i));
end;

function IS_INTRESOURCE(p: Pointer): Boolean;
begin
  Result := (NativeUInt(p) shr 16) = 0;
end;

end.
