unit Winapi.Wincodec;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's Winapi.Wincodec for MoonCompiler (FPC): the platform's binding of
  WIC (Windows Imaging Component), generated from the Windows metadata
  (Win32.Graphics.Imaging), plus the names and parameter forms Delphi's unit
  has besides. }

interface

uses
  Win32.Core.Shell, export Win32.Graphics.Imaging;

type
  { the encoder options bag of IWICBitmapFrameEncode (Delphi: from ActiveX) }
  IPropertyBag2 = Win32.Core.Shell.IPropertyBag2;
  TPropBag2 = Win32.Core.Shell.PROPBAG2;
  PPropBag2 = ^TPropBag2;

  { Delphi's forms: the vendor GUID by value (the SDK's is an optional
    pointer), and a NULL rectangle (the metadata does not mark it optional) }
  TWICImagingFactoryHelper = type helper for IWICImagingFactory
    function CreateDecoderFromFilename(wzFilename: PWideChar; const pguidVendor: TGUID; dwDesiredAccess: Cardinal;
      metadataOptions: WICDecodeOptions; out ppIDecoder: IWICBitmapDecoder): HRESULT; overload;
    function CreateBitmap(uiWidth, uiHeight: Cardinal; pixelFormat: PGUID; option: WICBitmapCreateCacheOption;
      out ppIBitmap: IWICBitmap): HRESULT; overload;
  end;

  TWICBitmapFrameEncodeHelper = type helper for IWICBitmapFrameEncode
    function WriteSource(pIBitmapSource: IWICBitmapSource; prc: PWICRect): HRESULT; overload;
  end;

const
  IID_IWICImagingFactory: TGUID = '{EC5EC8A9-C395-4314-9C77-54D7A935FF70}';

implementation

function TWICImagingFactoryHelper.CreateDecoderFromFilename(wzFilename: PWideChar; const pguidVendor: TGUID;
  dwDesiredAccess: Cardinal; metadataOptions: WICDecodeOptions; out ppIDecoder: IWICBitmapDecoder): HRESULT;
begin
  Result := Self.CreateDecoderFromFilename(wzFilename, @pguidVendor, dwDesiredAccess, metadataOptions, ppIDecoder);
end;

function TWICImagingFactoryHelper.CreateBitmap(uiWidth, uiHeight: Cardinal; pixelFormat: PGUID;
  option: WICBitmapCreateCacheOption; out ppIBitmap: IWICBitmap): HRESULT;
begin
  Result := Self.CreateBitmap(uiWidth, uiHeight, pixelFormat^, option, ppIBitmap);
end;

function TWICBitmapFrameEncodeHelper.WriteSource(pIBitmapSource: IWICBitmapSource; prc: PWICRect): HRESULT;
begin
  { constref passes the address: nil stays nil (the whole frame), nothing is read here }
  Result := Self.WriteSource(pIBitmapSource, prc^);
end;

end.
