unit Winapi.ShellAPI;

{ Delphi's Winapi.ShellAPI for MoonCompiler (FPC): FPC's ShellApi passed on,
  plus Delphi's parameter forms. See Winapi.Windows. }

interface

uses
  Windows, export ShellApi;

function CommandLineToArgvW(lpCmdLine: PWideChar; var pNumArgs: Integer): PPWideChar; overload; stdcall;
  external 'shell32.dll' name 'CommandLineToArgvW';

{ FPC's ShellApi is built without UNICODE, so its unsuffixed names are the
  ANSI ones; Delphi's (and the platform's) are the wide ones. Not overloads:
  these hide FPC's A/W pair, which @Info (an untyped pointer) cannot choose
  between. }
type
  SHELLEXECUTEINFO = SHELLEXECUTEINFOW;
  TShellExecuteInfo = TSHELLEXECUTEINFOW;
  PShellExecuteInfo = LPSHELLEXECUTEINFOW;
  LPSHELLEXECUTEINFO = LPSHELLEXECUTEINFOW;

function ShellExecuteEx(lpExecInfo: LPSHELLEXECUTEINFOW): BOOL; stdcall; external 'shell32.dll' name 'ShellExecuteExW';

{ the notification area icon (Windows Vista and later layout; FPC's record
  is an older one, its title field even ANSI) }
type
  TNotifyIconDataW = record
    cbSize: DWORD;
    Wnd: HWND;
    uID: UINT;
    uFlags: UINT;
    uCallbackMessage: UINT;
    hIcon: HICON;
    szTip: array[0..127] of WideChar;
    dwState: DWORD;
    dwStateMask: DWORD;
    szInfo: array[0..255] of WideChar;
    case Integer of
      0: (uTimeout: UINT);
      1: (uVersion: UINT;
          szInfoTitle: array[0..63] of WideChar;
          dwInfoFlags: DWORD;
          guidItem: TGUID;
          hBalloonIcon: HICON);
  end;
  PNotifyIconDataW = ^TNotifyIconDataW;
  TNotifyIconData = TNotifyIconDataW;
  PNotifyIconData = PNotifyIconDataW;

  TNotifyIconIdentifier = record
    cbSize: DWORD;
    hWnd: HWND;
    uID: UINT;
    guidItem: TGUID;
  end;
  PNotifyIconIdentifier = ^TNotifyIconIdentifier;

const
  NIM_SETFOCUS = $00000003;
  NIM_SETVERSION = $00000004;
  NOTIFYICON_VERSION_4 = 4;
  NIF_GUID = $00000020;
  NIF_REALTIME = $00000040;
  NIF_SHOWTIP = $00000080;
  NIIF_LARGE_ICON = $00000020;
  NIIF_RESPECT_QUIET_TIME = $00000080;

function Shell_NotifyIconW(dwMessage: DWORD; lpData: PNotifyIconDataW): BOOL; stdcall;
  external 'shell32.dll' name 'Shell_NotifyIconW';
function Shell_NotifyIcon(dwMessage: DWORD; lpData: PNotifyIconDataW): BOOL; stdcall;
  external 'shell32.dll' name 'Shell_NotifyIconW';
{ Delphi's form: the app bar data by reference }
function SHAppBarMessage(dwMessage: DWORD; var pData: TAppBarData): UINT_PTR; overload; stdcall;
  external 'shell32.dll' name 'SHAppBarMessage';
{ Delphi: the drop point as a var TPoint (FPC's takes a PPoint) }
function DragQueryPoint(Drop: HDROP; var Point: TPoint): BOOL; overload; stdcall;
  external 'shell32.dll' name 'DragQueryPoint';
function Shell_NotifyIconGetRect(const identifier: TNotifyIconIdentifier; var iconLocation: TRect): HRESULT; stdcall;
  external 'shell32.dll' name 'Shell_NotifyIconGetRect';

implementation

end.