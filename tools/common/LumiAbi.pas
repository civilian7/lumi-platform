unit LumiAbi;

{ A package's binary interface, stamped into it (2026-12-06): package files carry no version number (rtl.fpl), so
  the IDE tells a package built against other packages than the ones it would load before it loads it, instead of
  a crash or a missing entry point.

  The stamp is an RCDATA resource LUMIABI in the .fpl, lines of text:
    abi=<the package's own: its units' interface and indirect checksums (the ppus' headers), hashed>
    <required package>=<that package's abi when this one was built>
  lumi writes it after it builds a package (the platform's in lumi lib, a project's in lumi build); the IDE reads
  it with the file opened as data (nothing of it runs) and compares each required package's with the abi of the
  one beside it. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes;
{$ENDREGION}

type
  TPackageAbi = record
    { the package's own }
    Own: string;
    { the required packages' names and the abi each had when this one was built }
    Names, Abis: TArray<string>;
  end;

{ the abi of the units AUnits, their ppus looked for in ADirs (in order); '' when one is missing }
function UnitsAbi(const AUnits, ADirs: array of string): string;
{ the stamp in AFpl; False when it has none (built before stamps, or not by lumi) }
function ReadPackageAbi(const AFpl: string; out AAbi: TPackageAbi): Boolean;
function WritePackageAbi(const AFpl: string; const AAbi: TPackageAbi): Boolean;
{ the packages AFpl was built against, each compared with the one in ADirs (the first found): '' when they all
  match, or when AFpl has no stamp; otherwise what does not ("vcl" or "vcl (not found)"), ', ' between them }
function MismatchedPackages(const AFpl: string; const ADirs: array of string): string;

implementation

const
  ResourceName = 'LUMIABI';
  RT_RCDATA = PWideChar(10);
  LOAD_LIBRARY_AS_DATAFILE = 2;
  LOAD_LIBRARY_AS_IMAGE_RESOURCE = $20;

function LoadLibraryExW(AFileName: PWideChar; AFile: THandle; AFlags: Cardinal): THandle; stdcall;
  external 'kernel32.dll';
function FreeLibrary(AModule: THandle): LongBool; stdcall; external 'kernel32.dll';
function FindResourceW(AModule: THandle; AName, AType: PWideChar): THandle; stdcall; external 'kernel32.dll';
function LoadResource(AModule, AResource: THandle): THandle; stdcall; external 'kernel32.dll';
function LockResource(AData: THandle): Pointer; stdcall; external 'kernel32.dll';
function SizeofResource(AModule, AResource: THandle): Cardinal; stdcall; external 'kernel32.dll';
function BeginUpdateResourceW(AFileName: PWideChar; ADeleteExisting: LongBool): THandle; stdcall;
  external 'kernel32.dll';
function UpdateResourceW(AUpdate: THandle; AType, AName: PWideChar; ALanguage: Word; AData: Pointer;
  ASize: Cardinal): LongBool; stdcall; external 'kernel32.dll';
function EndUpdateResourceW(AUpdate: THandle; ADiscard: LongBool): LongBool; stdcall; external 'kernel32.dll';

{ FNV-1a, 64 bits }
function Hash(const AText: string): UInt64;
begin
  Result := UInt64($CBF29CE484222325);
  for var Character in UTF8Encode(AText) do
  begin
    Result := Result xor Byte(Character);
    Result := Result * UInt64($100000001B3);
  end;
end;

function UnitsAbi(const AUnits, ADirs: array of string): string;
begin
  Result := '';
  var Text := '';
  for var UnitName in AUnits do
  begin
    var Found := '';
    for var Dir in ADirs do
      if FileExists(IncludeTrailingPathDelimiter(Dir) + UnitName + '.ppu') then
      begin
        Found := IncludeTrailingPathDelimiter(Dir) + UnitName + '.ppu';
        Break;
      end;
    if Found = '' then
      Exit;
    { the header: the interface checksum at 24, the indirect one (the types of other units it depends on) at 36 }
    var Header: array[0..39] of Byte;
    var Stream := TFileStream.Create(Found, fmOpenRead or fmShareDenyWrite);
    try
      if Stream.Read(Header, SizeOf(Header)) <> SizeOf(Header) then
        Exit;
    finally
      Stream.Free;
    end;
    var InterfaceSum := PCardinal(@Header[24])^;
    var IndirectSum := PCardinal(@Header[36])^;
    Text := Text + LowerCase(UnitName) + ':' + IntToHex(InterfaceSum, 8) + IntToHex(IndirectSum, 8) + ';';
  end;
  Result := IntToHex(Hash(Text), 16);
end;

function ReadPackageAbi(const AFpl: string; out AAbi: TPackageAbi): Boolean;
begin
  Result := False;
  AAbi := Default(TPackageAbi);
  var Module := LoadLibraryExW(PWideChar(AFpl), 0, LOAD_LIBRARY_AS_DATAFILE or LOAD_LIBRARY_AS_IMAGE_RESOURCE);
  if Module = 0 then
    Exit;
  try
    var Resource := FindResourceW(Module, ResourceName, RT_RCDATA);
    if Resource = 0 then
      Exit;
    var Size := SizeofResource(Module, Resource);
    var Data := LockResource(LoadResource(Module, Resource));
    if (Data = nil) or (Size = 0) then
      Exit;
    var Bytes: TBytes;
    SetLength(Bytes, Size);
    Move(Data^, Bytes[0], Size);
    for var Line in TEncoding.UTF8.GetString(Bytes).Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Name := Trim(Copy(Line, 1, Pos('=', Line) - 1));
      var Value := Trim(Copy(Line, Pos('=', Line) + 1, MaxInt));
      if Name = '' then
        Continue;
      if SameText(Name, 'abi') then
        AAbi.Own := Value
      else
      begin
        AAbi.Names := AAbi.Names + [Name];
        AAbi.Abis := AAbi.Abis + [Value];
      end;
    end;
    Result := AAbi.Own <> '';
  finally
    FreeLibrary(Module);
  end;
end;

function WritePackageAbi(const AFpl: string; const AAbi: TPackageAbi): Boolean;
begin
  var Text := 'abi=' + AAbi.Own + #13#10;
  for var Index := 0 to High(AAbi.Names) do
    Text := Text + AAbi.Names[Index] + '=' + AAbi.Abis[Index] + #13#10;
  var Bytes := TEncoding.UTF8.GetBytes(Text);
  var Update := BeginUpdateResourceW(PWideChar(AFpl), False);
  if Update = 0 then
    Exit(False);
  if not UpdateResourceW(Update, RT_RCDATA, ResourceName, 0, @Bytes[0], Length(Bytes)) then
  begin
    EndUpdateResourceW(Update, True);
    Exit(False);
  end;
  Result := EndUpdateResourceW(Update, False);
end;

function MismatchedPackages(const AFpl: string; const ADirs: array of string): string;
begin
  Result := '';
  var Abi: TPackageAbi;
  if not ReadPackageAbi(AFpl, Abi) then
    Exit;
  for var Index := 0 to High(Abi.Names) do
  begin
    var Found := '';
    for var Dir in ADirs do
      if FileExists(IncludeTrailingPathDelimiter(Dir) + Abi.Names[Index] + '.fpl') then
      begin
        Found := IncludeTrailingPathDelimiter(Dir) + Abi.Names[Index] + '.fpl';
        Break;
      end;
    var Problem := '';
    var Required: TPackageAbi;
    if Found = '' then
      Problem := Abi.Names[Index] + ' (not found)'
    else if ReadPackageAbi(Found, Required) and not SameText(Required.Own, Abi.Abis[Index]) then
      Problem := Abi.Names[Index];
    if Problem <> '' then
      Result := Result + (if Result <> '' then ', ' else '') + Problem;
  end;
end;

end.
