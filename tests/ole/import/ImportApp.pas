program ImportApp;

{ ImportApp <library file> <unit folder>: the type library imported as a unit (the importer's text, as the IDE writes it). }

{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, System.IOUtils, Winapi.ActiveX, IdeTypeLibImport;

begin
  CoInitialize(nil);
  var UnitName: string;
  var Text := ImportTypeLibrary(ParamStr(1), UnitName);
  TFile.WriteAllText(IncludeTrailingPathDelimiter(ParamStr(2)) + UnitName + '.pas', Text, TEncoding.UTF8);
  WriteLn(UnitName);
end.
