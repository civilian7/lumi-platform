unit LumiPe;

{ Imports and exports of PE files (executables, .fpl packages), to check at
  build time what Windows would otherwise find only when the program starts
  (0xC0000139, entry point not found). }

interface

uses
  SysUtils, Classes;

type
  TPeImport = record
    Module, Name: string;
  end;
  TPeImports = array of TPeImport;

{ by-name imports (ordinal imports are left out) }
function ReadImports(const AFileName: string): TPeImports;
function ReadExports(const AFileName: string): TStringList;
{ Imports of AFileName from packages (*.fpl) that the package in APackageDir
  does not export: "module: name". }
function MissingPackageImports(const AFileName, APackageDir: string): TStringArray;
{ The units compiled into a package (.fpl), upper case, read from the names it exports (a package exports all its
  symbols: UNIT_$$_NAME, RTTI_$UNIT_$$_NAME, INIT$_$UNIT ...) - the ones it contains and the ones the compiler put in
  without being told (note 13005: used, not in a required package). A unit that exports nothing (types and
  constants only) is not seen. }
function PackageUnitNames(const AFileName: string): TStringList;

implementation

type
  TSection = record
    VirtualAddress, Size, RawOffset: Cardinal;
  end;

  TPeImage = record
    Bytes: TBytes;
    Sections: array of TSection;
    DataDirectory: Integer;  { offset of the first data directory }
    function Offset(ARva: Cardinal): Integer;
    function Text(AOffset: Integer): string;
    function U16(AOffset: Integer): Word;
    function U32(AOffset: Integer): Cardinal;
    function U64(AOffset: Integer): UInt64;
  end;

function TPeImage.U16(AOffset: Integer): Word; begin Move(Bytes[AOffset], Result, 2); end;
function TPeImage.U32(AOffset: Integer): Cardinal; begin Move(Bytes[AOffset], Result, 4); end;
function TPeImage.U64(AOffset: Integer): UInt64; begin Move(Bytes[AOffset], Result, 8); end;

function TPeImage.Offset(ARva: Cardinal): Integer;
begin
  for var Section in Sections do
    if (ARva >= Section.VirtualAddress) and (ARva < Section.VirtualAddress + Section.Size) then
      Exit(ARva - Section.VirtualAddress + Section.RawOffset);
  Result := -1;
end;

function TPeImage.Text(AOffset: Integer): string;
begin
  var Stop := AOffset;
  while (Stop < Length(Bytes)) and (Bytes[Stop] <> 0) do
    Stop += 1;
  Result := TEncoding.ASCII.GetString(Bytes, AOffset, Stop - AOffset);
end;

function LoadImage(const AFileName: string): TPeImage;
begin
  Result := Default(TPeImage);
  begin
    var Stream := autofree TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
    SetLength(Result.Bytes, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Result.Bytes[0], Stream.Size);
  end;
  var Header := Integer(Result.U32($3C));
  var SectionCount := Result.U16(Header + 6);
  var OptionalSize := Result.U16(Header + 20);
  { PE32+: the data directories follow 112 bytes of the optional header }
  Result.DataDirectory := Header + 24 + 112;
  SetLength(Result.Sections, SectionCount);
  for var Index := 0 to SectionCount - 1 do
  begin
    var Entry := Header + 24 + OptionalSize + Index * 40;
    var VirtualSize := Result.U32(Entry + 8);
    var RawSize := Result.U32(Entry + 16);
    Result.Sections[Index].VirtualAddress := Result.U32(Entry + 12);
    Result.Sections[Index].Size := if VirtualSize > RawSize then VirtualSize else RawSize;
    Result.Sections[Index].RawOffset := Result.U32(Entry + 20);
  end;
end;

function ReadImports(const AFileName: string): TPeImports;
begin
  Result := nil;
  var Image := LoadImage(AFileName);
  var Descriptor := Image.Offset(Image.U32(Image.DataDirectory + 8));
  if Descriptor < 0 then
    Exit;
  while Image.U32(Descriptor + 12) <> 0 do
  begin
    var Module := Image.Text(Image.Offset(Image.U32(Descriptor + 12)));
    var Lookup := Image.U32(Descriptor);
    if Lookup = 0 then
      Lookup := Image.U32(Descriptor + 16);
    var Thunk := Image.Offset(Lookup);
    while Image.U64(Thunk) <> 0 do
    begin
      var Value := Image.U64(Thunk);
      if Value shr 63 = 0 then
      begin
        var Import: TPeImport;
        Import.Module := Module;
        Import.Name := Image.Text(Image.Offset(Cardinal(Value and $7FFFFFFF)) + 2);
        Result += [Import];
      end;
      Thunk += 8;
    end;
    Descriptor += 20;
  end;
end;

function ReadExports(const AFileName: string): TStringList;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  Result.CaseSensitive := True;
  var Image := LoadImage(AFileName);
  var Directory := Image.Offset(Image.U32(Image.DataDirectory));
  if Directory < 0 then
    Exit;
  var NameCount := Image.U32(Directory + 24);
  var Names := Image.Offset(Image.U32(Directory + 32));
  for var Index := 0 to Integer(NameCount) - 1 do
    Result.Add(Image.Text(Image.Offset(Image.U32(Names + 4 * Index))));
end;

{ a unit's name as the compiler mangles it: dotted, each part a letter or _ then letters, digits, _ }
function IsMangledUnitName(const AName: string): Boolean;
begin
  Result := False;
  if AName = '' then
    Exit;
  var PartStart := True;
  for var Character in AName do
  begin
    if Character = '.' then
    begin
      if PartStart then
        Exit;
      PartStart := True;
      Continue;
    end;
    if not (CharInSet(Character, ['A'..'Z', '_']) or (not PartStart and CharInSet(Character, ['0'..'9']))) then
      Exit;
    PartStart := False;
  end;
  Result := not PartStart;
end;

function PackageUnitNames(const AFileName: string): TStringList;
const
  UnitTables: array[0..3] of string = ('INIT$_$', 'FINALIZE$_$', 'THREADVARLIST$_$', 'RESSTRLIST$_$');
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  var Exported := autofree ReadExports(AFileName);
  for var Name in Exported do
  begin
    { a specialization's symbols (their unit part is not a unit's name) }
    if Pos('$MGS', Name) > 0 then
      Continue;

    var UnitName := '';
    for var Table in UnitTables do
      if Name.StartsWith(Table) then
        UnitName := Copy(Name, Length(Table) + 1, MaxInt);
    if UnitName = '' then
    begin
      var Separator := Pos('_$$_', Name);
      if Separator = 0 then
        Continue;
      UnitName := Copy(Name, 1, Separator - 1);
      { a kind before the unit: RTTI_$, VMT_$, RESSTR_$, U_$ ... }
      var KindEnd := Pos('_$', UnitName);
      if (KindEnd > 1) and IsMangledUnitName(Copy(UnitName, 1, KindEnd - 1)) and
        (Pos('.', Copy(UnitName, 1, KindEnd - 1)) = 0) then
        UnitName := Copy(UnitName, KindEnd + 2, MaxInt);
    end;
    if IsMangledUnitName(UnitName) then
      Result.Add(UnitName);
  end;
end;

function MissingPackageImports(const AFileName, APackageDir: string): TStringArray;
begin
  Result := nil;
  var Packages := autofree TStringList.Create;
  Packages.OwnsObjects := True;
  for var Import in ReadImports(AFileName) do
  begin
    if not SameText(ExtractFileExt(Import.Module), '.fpl') then
      Continue;
    var Index := Packages.IndexOf(Import.Module);
    if Index < 0 then
    begin
      var PackageFile := IncludeTrailingPathDelimiter(APackageDir) + Import.Module;
      if not FileExists(PackageFile) then
      begin
        Result += [$'{Import.Module}: the package is missing'];
        Index := Packages.AddObject(Import.Module, TStringList.Create);
      end
      else
        Index := Packages.AddObject(Import.Module, ReadExports(PackageFile));
    end;
    var Exported := TStringList(Packages.Objects[Index]);
    if (Exported.Count > 0) and (Exported.IndexOf(Import.Name) < 0) then
      Result += [$'{Import.Module}: {Import.Name}'];
  end;
end;

end.
