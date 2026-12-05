unit Winapi.Imm;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.Imm for MoonCompiler (FPC): the platform's binding of the
  Input Method Manager (Win32.UI.Input.Ime), plus Delphi's parameter forms -
  pointers where the metadata has constref/out records, var DWORDs for the
  conversion status - and its type names. }

interface

uses
  Winapi.Windows, export Win32.UI.Input.Ime;

type
  TCompositionForm = COMPOSITIONFORM;
  PCompositionForm = ^TCompositionForm;
  TCandidateForm = CANDIDATEFORM;
  PCandidateForm = ^TCandidateForm;

function ImmGetConversionStatus(hImc: HIMC; var Conversion, Sentence: DWORD): BOOL; overload;
function ImmSetConversionStatus(hImc: HIMC; Conversion, Sentence: DWORD): BOOL; overload;
function ImmSetCompositionWindow(hImc: HIMC; lpCompForm: PCompositionForm): BOOL; overload;
function ImmSetCandidateWindow(hImc: HIMC; lpCandidate: PCandidateForm): BOOL; overload;
function ImmGetCompositionFontW(hImc: HIMC; lplf: PLogFontW): BOOL; overload;
function ImmSetCompositionFontW(hImc: HIMC; lplf: PLogFontW): BOOL; overload;
function ImmGetCompositionStringW(hImc: HIMC; dwIndex: DWORD; lpBuf: Pointer; dwBufLen: DWORD): Longint; overload;
function ImmNotifyIME(hImc: HIMC; dwAction, dwIndex, dwValue: DWORD): BOOL; overload;

implementation

uses
  Win32.Graphics.Gdi;

function ImmGetConversionStatus(hImc: HIMC; var Conversion, Sentence: DWORD): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmGetConversionStatus(hImc, PIME_CONVERSION_MODE(@Conversion),
    PIME_SENTENCE_MODE(@Sentence));
end;

function ImmSetConversionStatus(hImc: HIMC; Conversion, Sentence: DWORD): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmSetConversionStatus(hImc, IME_CONVERSION_MODE(Conversion),
    IME_SENTENCE_MODE(Sentence));
end;

function ImmSetCompositionWindow(hImc: HIMC; lpCompForm: PCompositionForm): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmSetCompositionWindow(hImc, lpCompForm^);
end;

function ImmSetCandidateWindow(hImc: HIMC; lpCandidate: PCandidateForm): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmSetCandidateWindow(hImc, lpCandidate^);
end;

function ImmGetCompositionFontW(hImc: HIMC; lplf: Winapi.Windows.PLogFontW): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmGetCompositionFontW(hImc, Win32.Graphics.Gdi.LOGFONTW(Pointer(lplf)^));
end;

function ImmSetCompositionFontW(hImc: HIMC; lplf: Winapi.Windows.PLogFontW): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmSetCompositionFontW(hImc, Win32.Graphics.Gdi.LOGFONTW(Pointer(lplf)^));
end;

function ImmGetCompositionStringW(hImc: HIMC; dwIndex: DWORD; lpBuf: Pointer; dwBufLen: DWORD): Longint;
begin
  Result := Win32.UI.Input.Ime.ImmGetCompositionStringW(hImc, IME_COMPOSITION_STRING(dwIndex), lpBuf, dwBufLen);
end;

function ImmNotifyIME(hImc: HIMC; dwAction, dwIndex, dwValue: DWORD): BOOL;
begin
  Result := Win32.UI.Input.Ime.ImmNotifyIME(hImc, NOTIFY_IME_ACTION(dwAction), NOTIFY_IME_INDEX(dwIndex), dwValue);
end;

end.
