unit System.WideStrUtils;

{ Delphi's System.WideStrUtils for MoonCompiler (FPC): FPC's widestrutils
  under the namespaced name (the toolchain builds only the plain one), plus
  Delphi's PWideChar routines it lacks (WStrScan, WStrCopy ...). }

interface

uses
  SysUtils, export WideStrUtils;

{ the first C in the null-terminated Str (nil: none) }
function WStrScan(const Str: PWideChar; Chr: WideChar): PWideChar; inline;
{ Source with its terminator to Dest; Dest }
function WStrCopy(Dest: PWideChar; const Source: PWideChar): PWideChar; inline;
{ at most MaxLen characters of Source and a terminator to Dest; Dest }
function WStrLCopy(Dest: PWideChar; const Source: PWideChar; MaxLen: Cardinal): PWideChar; inline;
{ the characters before the terminator }
function WStrLen(const Str: PWideChar): Cardinal; inline;
{ Source after Dest's text; Dest }
function WStrCat(Dest: PWideChar; const Source: PWideChar): PWideChar; inline;
{ a new null-terminated copy (free with WStrDispose) }
function WStrNew(const Str: PWideChar): PWideChar; inline;
procedure WStrDispose(Str: PWideChar); inline;

implementation

function WStrScan(const Str: PWideChar; Chr: WideChar): PWideChar;
begin
  Result := StrScan(Str, Chr);
end;

function WStrCopy(Dest: PWideChar; const Source: PWideChar): PWideChar;
begin
  Result := StrCopy(Dest, Source);
end;

function WStrLCopy(Dest: PWideChar; const Source: PWideChar; MaxLen: Cardinal): PWideChar;
begin
  Result := StrLCopy(Dest, Source, MaxLen);
end;

function WStrLen(const Str: PWideChar): Cardinal;
begin
  Result := StrLen(Str);
end;

function WStrCat(Dest: PWideChar; const Source: PWideChar): PWideChar;
begin
  Result := StrCat(Dest, Source);
end;

function WStrNew(const Str: PWideChar): PWideChar;
begin
  Result := StrNew(Str);
end;

procedure WStrDispose(Str: PWideChar);
begin
  StrDispose(Str);
end;

end.
