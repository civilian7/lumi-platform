{-----------------------------------------------------------------------------
 Unit Name: Winapi.D2DMissing
 Author:    Based on https://github.com/FactoryXCode/MfPack
            with many fixes by PyScripter
 Purpose:   Missing parts of D2D
 History:
-----------------------------------------------------------------------------}

unit SCD2DMissing;
{
  Missing parts of D2D
}
interface

// MoonCompiler: the platform's bindings (generated from the Windows metadata) have all of
// Direct2D 1.1-1.3 that this unit declares for Delphi's RTL.
uses export
  Winapi.D2D1, Winapi.DXGI, Winapi.DxgiFormat, Winapi.Wincodec;
implementation

end.
