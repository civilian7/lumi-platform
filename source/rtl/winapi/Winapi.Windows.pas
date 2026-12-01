unit Winapi.Windows;

{ Delphi's Winapi.Windows for MoonCompiler (FPC): FPC's Windows unit passed
  on whole ("uses export"), plus what Delphi's unit has and FPC's lacks or
  declares another way. Only on the FPC search path: Delphi keeps its own.

  Overloads here sit beside FPC's: GetFileSizeEx(H, var Int64) (Delphi)
  and GetFileSizeEx(H, PInt64) (FPC) both resolve. }

interface

{ sharedtypes, not Types: this unit is in the windows package, below the rtl (TRect and TPoint are
  sharedtypes' there, the same types as Types') }
uses
  sharedtypes, export Windows;

{ FPC's Windows declares the types RECT and POINT; Delphi's does not, so
  Delphi code that lists Winapi.Windows after System.Types still calls the
  Rect() and Point() functions. These (this unit's own names win over what it
  passes on) keep that so. }
function Rect(Left, Top, Right, Bottom: Integer): TRect; overload; inline;
function Rect(const TopLeft, BottomRight: TPoint): TRect; overload; inline;
function Point(X, Y: Integer): TPoint; inline;

{ Delphi passes a string where DrawText takes the text (FPC's takes a PChar) }
function DrawText(DC: HDC; const Text: string; Count: Integer; var Rect: TRect; Format: UINT): Integer; overload;

type
  { slim reader/writer locks and condition variables (Vista+) }
  SRWLOCK = record
    Ptr: Pointer;
  end;
  PSRWLOCK = ^SRWLOCK;
  RTL_SRWLOCK = SRWLOCK;
  TRTLSRWLock = SRWLOCK;
  CONDITION_VARIABLE = record
    Ptr: Pointer;
  end;
  PCONDITION_VARIABLE = ^CONDITION_VARIABLE;

procedure InitializeSRWLock(var SRWLock: SRWLOCK); stdcall; external kernel32 name 'InitializeSRWLock';
procedure AcquireSRWLockExclusive(var SRWLock: SRWLOCK); stdcall; external kernel32 name 'AcquireSRWLockExclusive';
procedure ReleaseSRWLockExclusive(var SRWLock: SRWLOCK); stdcall; external kernel32 name 'ReleaseSRWLockExclusive';
procedure AcquireSRWLockShared(var SRWLock: SRWLOCK); stdcall; external kernel32 name 'AcquireSRWLockShared';
procedure ReleaseSRWLockShared(var SRWLock: SRWLOCK); stdcall; external kernel32 name 'ReleaseSRWLockShared';
function TryAcquireSRWLockExclusive(var SRWLock: SRWLOCK): BOOL; stdcall; external kernel32 name 'TryAcquireSRWLockExclusive';
function TryAcquireSRWLockShared(var SRWLock: SRWLOCK): BOOL; stdcall; external kernel32 name 'TryAcquireSRWLockShared';
procedure InitializeConditionVariable(var ConditionVariable: CONDITION_VARIABLE); stdcall; external kernel32 name 'InitializeConditionVariable';
function SleepConditionVariableCS(var ConditionVariable: CONDITION_VARIABLE; var CriticalSection: TRTLCriticalSection;
  dwMilliseconds: DWORD): BOOL; stdcall; external kernel32 name 'SleepConditionVariableCS';
procedure WakeConditionVariable(var ConditionVariable: CONDITION_VARIABLE); stdcall; external kernel32 name 'WakeConditionVariable';
procedure WakeAllConditionVariable(var ConditionVariable: CONDITION_VARIABLE); stdcall; external kernel32 name 'WakeAllConditionVariable';

{ job objects }
type
  JOBOBJECTINFOCLASS = (JobObjectInfoClassPadding0, JobObjectBasicAccountingInformation,
    JobObjectBasicLimitInformation, JobObjectBasicProcessIdList, JobObjectBasicUIRestrictions,
    JobObjectSecurityLimitInformation, JobObjectEndOfJobTimeInformation,
    JobObjectAssociateCompletionPortInformation, JobObjectBasicAndIoAccountingInformation,
    JobObjectExtendedLimitInformation);
  TJobObjectInfoClass = JOBOBJECTINFOCLASS;
  JOBOBJECT_BASIC_ACCOUNTING_INFORMATION = record
    TotalUserTime: LARGE_INTEGER;
    TotalKernelTime: LARGE_INTEGER;
    ThisPeriodTotalUserTime: LARGE_INTEGER;
    ThisPeriodTotalKernelTime: LARGE_INTEGER;
    TotalPageFaultCount: DWORD;
    TotalProcesses: DWORD;
    ActiveProcesses: DWORD;
    TotalTerminatedProcesses: DWORD;
  end;
  JOBOBJECT_BASIC_LIMIT_INFORMATION = record
    PerProcessUserTimeLimit: LARGE_INTEGER;
    PerJobUserTimeLimit: LARGE_INTEGER;
    LimitFlags: DWORD;
    MinimumWorkingSetSize: SIZE_T;
    MaximumWorkingSetSize: SIZE_T;
    ActiveProcessLimit: DWORD;
    Affinity: ULONG_PTR;
    PriorityClass: DWORD;
    SchedulingClass: DWORD;
  end;
  IO_COUNTERS = record
    ReadOperationCount: UInt64;
    WriteOperationCount: UInt64;
    OtherOperationCount: UInt64;
    ReadTransferCount: UInt64;
    WriteTransferCount: UInt64;
    OtherTransferCount: UInt64;
  end;
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION = record
    BasicLimitInformation: JOBOBJECT_BASIC_LIMIT_INFORMATION;
    IoInfo: IO_COUNTERS;
    ProcessMemoryLimit: SIZE_T;
    JobMemoryLimit: SIZE_T;
    PeakProcessMemoryUsed: SIZE_T;
    PeakJobMemoryUsed: SIZE_T;
  end;

const
  JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = $00002000;
  JOB_OBJECT_LIMIT_BREAKAWAY_OK = $00000800;
  JOB_OBJECT_LIMIT_SILENT_BREAKAWAY_OK = $00001000;
  REPLACEFILE_WRITE_THROUGH = $00000001;
  REPLACEFILE_IGNORE_MERGE_ERRORS = $00000002;
  REPLACEFILE_IGNORE_ACL_ERRORS = $00000004;
  PROCESSOR_ARCHITECTURE_INTEL = 0;
  PROCESSOR_ARCHITECTURE_ARM = 5;
  PROCESSOR_ARCHITECTURE_IA64 = 6;
  PROCESSOR_ARCHITECTURE_AMD64 = 9;
  PROCESSOR_ARCHITECTURE_ARM64 = 12;
  PROCESSOR_ARCHITECTURE_UNKNOWN = $FFFF;

function CreateJobObject(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall;
  external kernel32 name 'CreateJobObjectW';
function CreateJobObjectW(lpJobAttributes: PSecurityAttributes; lpName: PWideChar): THandle; stdcall;
  external kernel32 name 'CreateJobObjectW';
function AssignProcessToJobObject(hJob, hProcess: THandle): BOOL; stdcall; external kernel32 name 'AssignProcessToJobObject';
function TerminateJobObject(hJob: THandle; uExitCode: UINT): BOOL; stdcall; external kernel32 name 'TerminateJobObject';
function SetInformationJobObject(hJob: THandle; JobObjectInformationClass: JOBOBJECTINFOCLASS;
  lpJobObjectInformation: Pointer; cbJobObjectInformationLength: DWORD): BOOL; stdcall;
  external kernel32 name 'SetInformationJobObject';
function QueryInformationJobObject(hJob: THandle; JobObjectInformationClass: JOBOBJECTINFOCLASS;
  lpJobObjectInformation: Pointer; cbJobObjectInformationLength: DWORD; lpReturnLength: PDWORD): BOOL; stdcall;
  external kernel32 name 'QueryInformationJobObject';

function ReplaceFileW(lpReplacedFileName, lpReplacementFileName, lpBackupFileName: PWideChar;
  dwReplaceFlags: DWORD; lpExclude, lpReserved: Pointer): BOOL; stdcall; external kernel32 name 'ReplaceFileW';
function ReplaceFile(lpReplacedFileName, lpReplacementFileName, lpBackupFileName: PWideChar;
  dwReplaceFlags: DWORD; lpExclude, lpReserved: Pointer): BOOL; stdcall; external kernel32 name 'ReplaceFileW';


function GetUserDefaultUILanguage: LANGID; stdcall; external kernel32 name 'GetUserDefaultUILanguage';
function GetSystemDefaultUILanguage: LANGID; stdcall; external kernel32 name 'GetSystemDefaultUILanguage';

{ Delphi's parameter forms }
function CreateTimerQueueTimer(var phNewTimer: THandle; TimerQueue: THandle; Callback: Pointer; Parameter: Pointer;
  DueTime, Period: DWORD; Flags: ULONG): BOOL; overload; stdcall; external kernel32 name 'CreateTimerQueueTimer';
function ProcessIdToSessionId(dwProcessId: DWORD; var pSessionId: DWORD): BOOL; stdcall; external kernel32 name 'ProcessIdToSessionId';
function GetFileSizeEx(hFile: THandle; var lpFileSize: Int64): BOOL; overload; stdcall; external kernel32 name 'GetFileSizeEx';
procedure GetNativeSystemInfo(var lpSystemInfo: TSystemInfo); overload; stdcall; external kernel32 name 'GetNativeSystemInfo';
procedure GetSystemInfo(var lpSystemInfo: TSystemInfo); overload; stdcall; external kernel32 name 'GetSystemInfo';
function TzSpecificLocalTimeToSystemTime(lpTimeZoneInformation: PTimeZoneInformation; var lpLocalTime,
  lpUniversalTime: TSystemTime): BOOL; overload; stdcall; external kernel32 name 'TzSpecificLocalTimeToSystemTime';
function GetComputerNameEx(NameType: COMPUTER_NAME_FORMAT; lpBuffer: PWideChar; var nSize: DWORD): BOOL; overload; stdcall;
  external kernel32 name 'GetComputerNameExW';
function GetSystemTimes(var lpIdleTime, lpKernelTime, lpUserTime: TFileTime): BOOL; stdcall; external kernel32 name 'GetSystemTimes';
function GetUserDefaultLocaleName(lpLocaleName: PWideChar; cchLocaleName: Integer): Integer; stdcall;
  external kernel32 name 'GetUserDefaultLocaleName';

{ display devices }
type
  _DISPLAY_DEVICEW = record
    cb: DWORD;
    DeviceName: array[0..31] of WideChar;
    DeviceString: array[0..127] of WideChar;
    StateFlags: DWORD;
    DeviceID: array[0..127] of WideChar;
    DeviceKey: array[0..127] of WideChar;
  end;
  TDisplayDeviceW = _DISPLAY_DEVICEW;
  TDisplayDevice = TDisplayDeviceW;
  PDisplayDevice = ^TDisplayDevice;

const
  DISPLAY_DEVICE_ATTACHED_TO_DESKTOP = $00000001;
  DISPLAY_DEVICE_MULTI_DRIVER = $00000002;
  DISPLAY_DEVICE_PRIMARY_DEVICE = $00000004;
  DISPLAY_DEVICE_MIRRORING_DRIVER = $00000008;
  DISPLAY_DEVICE_VGA_COMPATIBLE = $00000010;
  DISPLAY_DEVICE_REMOVABLE = $00000020;
  DISPLAY_DEVICE_ACTIVE = $00000001;

function EnumDisplayDevices(lpDevice: PWideChar; iDevNum: DWORD; var lpDisplayDevice: TDisplayDevice;
  dwFlags: DWORD): BOOL; stdcall; external user32 name 'EnumDisplayDevicesW';
function EnumDisplayDevicesW(lpDevice: PWideChar; iDevNum: DWORD; var lpDisplayDevice: TDisplayDeviceW;
  dwFlags: DWORD): BOOL; stdcall; external user32 name 'EnumDisplayDevicesW';

{ dynamic time zones (Vista+) }
type
  DYNAMIC_TIME_ZONE_INFORMATION = record
    Bias: Longint;
    StandardName: array[0..31] of WideChar;
    StandardDate: TSystemTime;
    StandardBias: Longint;
    DaylightName: array[0..31] of WideChar;
    DaylightDate: TSystemTime;
    DaylightBias: Longint;
    TimeZoneKeyName: array[0..127] of WideChar;
    DynamicDaylightTimeDisabled: BOOLEAN;
  end;
  TDynamicTimeZoneInformation = DYNAMIC_TIME_ZONE_INFORMATION;
  PDynamicTimeZoneInformation = ^TDynamicTimeZoneInformation;

function GetDynamicTimeZoneInformation(var pTimeZoneInformation: TDynamicTimeZoneInformation): DWORD; stdcall;
  external kernel32 name 'GetDynamicTimeZoneInformation';
function GetTimeZoneInformationForYear(wYear: USHORT; pdtzi: PDynamicTimeZoneInformation;
  var ptzi: TTimeZoneInformation): BOOL; stdcall; external kernel32 name 'GetTimeZoneInformationForYear';

function InterlockedExchangePointer(var Target: Pointer; Value: Pointer): Pointer; inline;

const
  LOCALE_NAME_MAX_LENGTH = 85;

function GetProcessId(Process: THandle): DWORD; stdcall; external kernel32 name 'GetProcessId';
function GetSecurityDescriptorDacl(pSecurityDescriptor: PSECURITY_DESCRIPTOR; var lpbDaclPresent: BOOL;
  var pDacl: PACL; var lpbDaclDefaulted: BOOL): BOOL; overload; stdcall; external advapi32 name 'GetSecurityDescriptorDacl';
function GetSecurityDescriptorOwner(pSecurityDescriptor: PSECURITY_DESCRIPTOR; var pOwner: PSID;
  var lpbOwnerDefaulted: BOOL): BOOL; overload; stdcall; external advapi32 name 'GetSecurityDescriptorOwner';
function GetSecurityDescriptorGroup(pSecurityDescriptor: PSECURITY_DESCRIPTOR; var pGroup: PSID;
  var lpbGroupDefaulted: BOOL): BOOL; overload; stdcall; external advapi32 name 'GetSecurityDescriptorGroup';

const
  PIPE_UNLIMITED_INSTANCES = 255;
  USER_DEFAULT_SCREEN_DPI = 96;
function GetLayeredWindowAttributes(hwnd: HWND; out pcrKey: COLORREF; out pbAlpha: Byte; out pdwFlags: DWORD): BOOL; stdcall;
  external user32 name 'GetLayeredWindowAttributes';
{ a layered window's picture and placement from a memory DC (Delphi's pointer form) }
function UpdateLayeredWindow(Handle: HWND; hdcDest: HDC; pptDst: PPoint; _psize: PSize; hdcSrc: HDC;
  pptSrc: PPoint; crKey: COLORREF; pblend: PBlendFunction; dwFlags: DWORD): BOOL; stdcall;
  external user32 name 'UpdateLayeredWindow';

const
  CURSOR_SHOWING = $00000001;
  CURSOR_SUPPRESSED = $00000002;

type
  { Delphi's spelling of INPUT (the type field is Itype); same layout as FPC's TINPUT }
  TInput = record
    Itype: DWORD;
    case Integer of
      0: (mi: TMouseInput);
      1: (ki: TKeybdInput);
      2: (hi: THardwareInput);
  end;
  PInput = ^TInput;

function SendInput(cInputs: UINT; var pInputs: TInput; cbSize: Integer): UINT; overload; stdcall;
  external user32 name 'SendInput';
function SendInput(cInputs: UINT; pInputs: PInput; cbSize: Integer): UINT; overload; stdcall;
  external user32 name 'SendInput';
function GetDpiForWindow(hwnd: HWND): UINT; stdcall; external user32 name 'GetDpiForWindow';

type
  TLastInputInfo = record
    cbSize: UINT;
    dwTime: DWORD;
  end;
  PLastInputInfo = ^TLastInputInfo;

function GetLastInputInfo(var plii: TLastInputInfo): BOOL; stdcall; external user32 name 'GetLastInputInfo';
{ draw a window into a DC (PW_CLIENTONLY, PW_RENDERFULLCONTENT) }
function PrintWindow(hwnd: HWND; hdcBlt: HDC; nFlags: UINT): BOOL; stdcall; external user32 name 'PrintWindow';
const
  PW_CLIENTONLY = 1;
  PW_RENDERFULLCONTENT = 2;

{ show or hide a window with an animation (AW_ flags) }
function AnimateWindow(hWnd: HWND; dwTime: DWORD; dwFlags: DWORD): BOOL; stdcall; external user32 name 'AnimateWindow';
const
  AW_HOR_POSITIVE = $00000001;
  AW_HOR_NEGATIVE = $00000002;
  AW_VER_POSITIVE = $00000004;
  AW_VER_NEGATIVE = $00000008;
  AW_CENTER = $00000010;
  AW_HIDE = $00010000;
  AW_ACTIVATE = $00020000;
  AW_SLIDE = $00040000;
  AW_BLEND = $00080000;

function GetSystemMetricsForDpi(nIndex: Integer; dpi: UINT): Integer; stdcall;
  external user32 name 'GetSystemMetricsForDpi';

{ touch gestures (winuser.h) }
const
  GID_BEGIN = 1;
  GID_END = 2;
  GID_ZOOM = 3;
  GID_PAN = 4;
  GID_ROTATE = 5;
  GID_TWOFINGERTAP = 6;
  GID_PRESSANDTAP = 7;
  GC_ALLGESTURES = 1;
  GC_ZOOM = 1;
  GC_PAN = 1;
  GC_PAN_WITH_SINGLE_FINGER_VERTICALLY = 2;
  GC_PAN_WITH_SINGLE_FINGER_HORIZONTALLY = 4;
  GC_PAN_WITH_GUTTER = 8;
  GC_PAN_WITH_INERTIA = 16;
  GC_ROTATE = 1;
  GC_TWOFINGERTAP = 1;
  GC_PRESSANDTAP = 1;
  GF_BEGIN = 1;
  GF_INERTIA = 2;
  GF_END = 4;

type
  HGESTUREINFO = THandle;
  GESTURECONFIG = record
    dwID: DWORD;
    dwWant: DWORD;
    dwBlock: DWORD;
  end;
  TGestureConfig = GESTURECONFIG;
  PGestureConfig = ^GESTURECONFIG;
  GESTUREINFO = record
    cbSize: UINT;
    dwFlags: DWORD;
    dwID: DWORD;
    hwndTarget: HWND;
    ptsLocation: POINTS;
    dwInstanceID: DWORD;
    dwSequenceID: DWORD;
    ullArguments: UInt64;
    cbExtraArgs: UINT;
  end;
  TGestureInfo = GESTUREINFO;
  PGestureInfo = ^GESTUREINFO;

function SetGestureConfig(hwnd: HWND; dwReserved: DWORD; cIDs: UINT; pGestureConfig: PGestureConfig;
  cbSize: UINT): BOOL; stdcall; external user32 name 'SetGestureConfig';
function GetGestureInfo(hGestureInfo: HGESTUREINFO; var pGestureInfo: GESTUREINFO): BOOL; stdcall;
  external user32 name 'GetGestureInfo';
function CloseGestureInfoHandle(hGestureInfo: HGESTUREINFO): BOOL; stdcall;
  external user32 name 'CloseGestureInfoHandle';

{ blend a bitmap with per-pixel alpha (msimg32; Delphi's Winapi.Windows.AlphaBlend) }
function AlphaBlend(hdcDest: HDC; xoriginDest, yoriginDest, wDest, hDest: Integer; hdcSrc: HDC;
  xoriginSrc, yoriginSrc, wSrc, hSrc: Integer; ftn: TBlendFunction): BOOL; stdcall;
  external 'msimg32.dll' name 'AlphaBlend';
const
  ISMEX_NOSEND = $00000000;
  ISMEX_SEND = $00000001;
  ISMEX_NOTIFY = $00000002;
  ISMEX_CALLBACK = $00000004;
  ISMEX_REPLIED = $00000008;

function InSendMessageEx(lpReserved: Pointer): DWORD; stdcall; external user32 name 'InSendMessageEx';

implementation

function Rect(Left, Top, Right, Bottom: Integer): TRect;
begin
  Result.Left := Left;
  Result.Top := Top;
  Result.Right := Right;
  Result.Bottom := Bottom;
end;

function Rect(const TopLeft, BottomRight: TPoint): TRect;
begin
  Result.Left := TopLeft.X;
  Result.Top := TopLeft.Y;
  Result.Right := BottomRight.X;
  Result.Bottom := BottomRight.Y;
end;

function Point(X, Y: Integer): TPoint;
begin
  Result.X := X;
  Result.Y := Y;
end;
function InterlockedExchangePointer(var Target: Pointer; Value: Pointer): Pointer;
begin
  Result := InterlockedExchange(Target, Value);
end;

function DrawText(DC: HDC; const Text: string; Count: Integer; var Rect: TRect; Format: UINT): Integer;
begin
  Result := Windows.DrawTextW(DC, PWideChar(UnicodeString(Text)), Count, Rect, Format);
end;

end.