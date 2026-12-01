unit Winapi.ActiveX;

{ Delphi's Winapi.ActiveX for MoonCompiler (FPC): FPC's ActiveX passed on.
  FPC's declares OLE's POINTF as TPointF / PPointF, a plain record that would
  hide System.Types.TPointF (with its methods) from a unit listing ActiveX
  after Types; Delphi's does not. This unit's own names win over the ones it
  passes on. }

interface

uses
  Windows, Types, export ActiveX;

type
  TPointF = Types.TPointF;
  PPointF = Types.PPointF;

{ Delphi's untyped forms }
function SafeArrayPutElement(psa: PSafeArray; const rgIndices; const pv): HResult; overload; stdcall;
  external 'oleaut32.dll' name 'SafeArrayPutElement';
function SafeArrayGetElement(psa: PSafeArray; const rgIndices; out pv): HResult; overload; stdcall;
  external 'oleaut32.dll' name 'SafeArrayGetElement';

type
  { Delphi's declaration (Longint key state and effect; FPC's has DWORD) -
    the same interface and layout }
  IDropTarget = interface(IUnknown)
    ['{00000122-0000-0000-C000-000000000046}']
    function DragEnter(const dataObj: IDataObject; grfKeyState: Longint; pt: TPoint; var dwEffect: Longint): HResult; stdcall;
    function DragOver(grfKeyState: Longint; pt: TPoint; var dwEffect: Longint): HResult; stdcall;
    function DragLeave: HResult; stdcall;
    function Drop(const dataObj: IDataObject; grfKeyState: Longint; pt: TPoint; var dwEffect: Longint): HResult; stdcall;
  end;

function RegisterDragDrop(wnd: HWND; dropTarget: IDropTarget): HResult; stdcall; external 'ole32.dll' name 'RegisterDragDrop';

implementation

end.
