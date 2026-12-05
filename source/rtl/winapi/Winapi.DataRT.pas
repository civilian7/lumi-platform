unit Winapi.DataRT;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ The part of Delphi's Winapi.DataRT that SC uses, for MoonCompiler (FPC):
  Windows.Data.Xml.Dom's document, declared up to the methods SC calls. }

interface

uses
  Winapi.WinRT;

type
  { only passed on and queried for; methods left out }
  Xml_Dom_IXmlDocument = interface(IInspectable)
    ['{F7F3A506-1E87-42D6-BCFB-B8C809FA5494}']
  end;

  Xml_Dom_IXmlDocumentIO = interface(IInspectable)
    ['{6CD0E74E-EE65-4489-9EBF-CA43E87BA637}']
    procedure LoadXml(xml: HSTRING); safecall;
  end;

implementation

end.
