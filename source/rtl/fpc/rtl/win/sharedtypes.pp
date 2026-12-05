{
    The platform's addition to the FPC run time library (not an FPC unit).

    The types the Types unit, the windows unit and the generated Win32.*
    bindings share: TPoint, TRect, TSize, TSmallPoint (with their methods,
    inc\typshrdh.inc and typshrd.inc, FPC's), FILETIME, and the COM stream
    interfaces with what they take.

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

 **********************************************************************}
unit sharedtypes;

{ FPC's Types took these from the windows unit on Windows. In the platform the
  Windows API is the windows package below the RTL (System, this unit and the
  Win32.* bindings, source\rtl\win32\windows.dpk), and the rtl package above it
  holds what does not depend on the system: so these depend on System alone,
  and Types, windows and Win32.* alias them - a TRect is one type wherever it
  comes from, as Delphi's System.Types.TRect is the one Winapi.Windows takes. }

{$mode objfpc}
{$modeswitch advancedrecords}
{$modeswitch class}
{$H+}

interface

type
  {$i typshrdh.inc}

  _FILETIME =
{$ifndef FPC_REQUIRES_PROPER_ALIGNMENT}
  packed
{$endif FPC_REQUIRES_PROPER_ALIGNMENT}
  record
     dwLowDateTime : DWORD;
     dwHighDateTime : DWORD;
  end;
  TFileTime = _FILETIME;
  FILETIME = _FILETIME;
  PFileTime = ^TFileTime;
  LPFILETIME = PFileTime;

  { the SDK's names (wYear, ...) and FPC's (Year, ...) at the same places: the Win32.* bindings take it,
    the RTL's FPC code reads it by FPC's names }
  SYSTEMTIME = record
    case Integer of
      0: (wYear, wMonth, wDayOfWeek, wDay, wHour, wMinute, wSecond, wMilliseconds: Word);
      1: (Year, Month, DayOfWeek, Day, Hour, Minute, Second, MilliSecond: Word);
  end;
  _SYSTEMTIME = SYSTEMTIME;
  TSystemTime = SYSTEMTIME;
  PSystemTime = ^SYSTEMTIME;
  LPSYSTEMTIME = PSystemTime;

  { a window message as Delphi's TMessage has it (FPC's windows unit had it; classes takes it): fields of
    the Windows types' sizes - UINT, WPARAM, LPARAM, LRESULT are Cardinal, NativeUInt, NativeInt, NativeInt }
  TDWordFiller = record
{$ifdef CPU64}
    filler : array[0..3] of byte;
{$endif}
  end;
  PMessage = ^TMessage;
  TMessage = record
    msg : Cardinal;
    case longint of
      0: (
          wParam : NativeUInt;
          lParam : NativeInt;
          Result : NativeInt;
         );
      1: (
          wParamlo,
          wParamhi : Word;
          wParamFiller : TDWordFiller;
          lParamlo,
          lParamhi : Word;
          lParamFiller : TDWordFiller;
          Resultlo,
          Resulthi : Word;
          ResultFiller : TDWordFiller;
         );
  end;

  LargeInt = Int64;
  LargeUInt = QWord;
  Large_Int = LargeInt;
  Large_UInt = LargeUInt;

  TOleChar = WideChar;
  POleStr = PWideChar;
  PPOleStr = ^POleStr;

  PCLSID = PGUID;
  TCLSID = TGUID;

  tagSTATSTG = record
     pwcsName      : POleStr;
     dwType        : DWord;
     cbSize        : Large_uint;
     mtime         : TFileTime;
     ctime         : TFileTime;
     atime         : TFileTime;
     grfMode       : DWord;
     grfLocksSupported : DWord;
     clsid         : TCLSID;
     grfStateBits  : DWord;
     reserved      : DWord;
  end;
  TStatStg = tagSTATSTG;
  STATSTG = TStatStg;
  PStatStg = ^TStatStg;

  ISequentialStream = interface(IUnknown)
     ['{0c733a30-2a1c-11ce-ade5-00aa0044773d}']
     function Read(pv : Pointer;cb : DWORD;pcbRead : PDWORD) : HRESULT;stdcall;
     function Write(pv : Pointer;cb : DWORD;pcbWritten : PDWORD): HRESULT;stdcall;
  end;

  IStream = interface(ISequentialStream) ['{0000000C-0000-0000-C000-000000000046}']
     function Seek(dlibMove : LargeInt; dwOrigin : DWORD; out libNewPosition : LargeUInt) : HResult;stdcall;
     function SetSize(libNewSize : LargeUInt) : HRESULT;stdcall;
     function CopyTo(stm: IStream;cb : LargeUInt;out cbRead : LargeUInt; out cbWritten : LargeUInt) : HRESULT;stdcall;
     function Commit(grfCommitFlags : DWORD) : HRESULT;stdcall;
     function Revert : HRESULT;stdcall;
     function LockRegion(libOffset : LargeUInt;cb : LargeUInt; dwLockType : DWORD) : HRESULT;stdcall;
     function UnlockRegion(libOffset : LargeUInt;cb : LargeUInt; dwLockType : DWORD) : HRESULT;stdcall;
     Function Stat(out statstg : TStatStg;grfStatFlag : DWORD) : HRESULT;stdcall;
     function Clone(out stm : IStream) : HRESULT;stdcall;
  end;

{ what typshrd.inc's methods call (Types declares the same, public; Windows has them as API functions) }
function InflateRect(var Rect: TRect; dx: Integer; dy: Integer): Boolean;
function IntersectRect(var Rect : TRect; const R1,R2 : TRect) : Boolean;
function OffsetRect(var Rect : TRect; DX : Integer; DY : Integer) : Boolean;
function UnionRect(var Rect : TRect; const R1,R2 : TRect) : Boolean;
function IsRectEmpty(const Rect : TRect) : Boolean;

implementation

{ the memory leak report: started by the first unit the RTL rests on (a package's unit starts only when one uses
  it), so before the rest of the RTL, and ended after it. Not in the platform's own tools (build-tools.ps1 builds
  their RTL with LUMI_TOOLS): they run with the environment the IDE set for the program it starts (LUMI_LEAKS),
  and lumidbg would write the program's report itself. }
{$IFNDEF LUMI_TOOLS}
uses
  leaktrack;
{$ENDIF}

function IsRectEmpty(const Rect : TRect) : Boolean;
begin
  IsRectEmpty:=(Rect.Right<=Rect.Left) or (Rect.Bottom<=Rect.Top);
end;

function OffsetRect(var Rect : TRect; DX : Integer; DY : Integer) : Boolean;
begin
  Result:=assigned(@Rect);
  if Result then
    with Rect do
      begin
        inc(Left,dx);
        inc(Top,dy);
        inc(Right,dx);
        inc(Bottom,dy);
      end;
end;

function InflateRect(var Rect: TRect; dx: Integer; dy: Integer): Boolean;
begin
  Result:=assigned(@Rect);
  if Result then
    with Rect do
      begin
        dec(Left, dx);
        dec(Top, dy);
        inc(Right, dx);
        inc(Bottom, dy);
      end;
end;

function IntersectRect(var Rect : TRect; const R1,R2 : TRect) : Boolean;
var
  lRect: TRect;
begin
  lRect := R1;
  if R2.Left > R1.Left then
    lRect.Left := R2.Left;
  if R2.Top > R1.Top then
    lRect.Top := R2.Top;
  if R2.Right < R1.Right then
    lRect.Right := R2.Right;
  if R2.Bottom < R1.Bottom then
    lRect.Bottom := R2.Bottom;
  Result := not IsRectEmpty(lRect);
  if Result then
    Rect := lRect
  else
    FillChar(Rect,SizeOf(Rect),0);
end;

function UnionRect(var Rect : TRect; const R1,R2 : TRect) : Boolean;
var
  lRect: TRect;
begin
  lRect:=R1;
  if R2.Left<R1.Left then
    lRect.Left:=R2.Left;
  if R2.Top<R1.Top then
    lRect.Top:=R2.Top;
  if R2.Right>R1.Right then
    lRect.Right:=R2.Right;
  if R2.Bottom>R1.Bottom then
    lRect.Bottom:=R2.Bottom;
  Result:=not IsRectEmpty(lRect);
  if Result then
    Rect := lRect
  else
    FillChar(Rect,SizeOf(Rect),0);
end;

  {$i typshrd.inc}

end.
