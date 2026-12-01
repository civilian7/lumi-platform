unit Winapi.DwmApi;

{ Delphi's Winapi.DwmApi for MoonCompiler (FPC): FPC's dwmapi, plus Delphi's
  form of DwmExtendFrameIntoClientArea (the margins by reference; FPC's is a
  procedure variable taking a pointer, so both forms are functions here). }

interface

uses
  Windows, UxTheme, export DwmApi;

function DwmExtendFrameIntoClientArea(hWnd: HWND; const pMarInset: TMargins): HRESULT; overload;
function DwmExtendFrameIntoClientArea(hWnd: HWND; pMarInset: PMARGINS): HRESULT; overload;

implementation

function DwmExtendFrameIntoClientArea(hWnd: HWND; const pMarInset: TMargins): HRESULT;
begin
  Result := DwmExtendFrameIntoClientArea(hWnd, @pMarInset);
end;

function DwmExtendFrameIntoClientArea(hWnd: HWND; pMarInset: PMARGINS): HRESULT;
begin
  if not Assigned(DwmApi.DwmExtendFrameIntoClientArea) then
    Exit(E_NOTIMPL);
  Result := DwmApi.DwmExtendFrameIntoClientArea(hWnd, pMarInset);
end;

end.
