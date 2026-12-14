r"""2026-12-06, once: lumi lib builds every source\vcl\dcl*.dpk (tools\dcl\gen_dcl.py) and gives the visual
library's packages their line tables (-gw3 -goDWARFLINETABLESONLY -Xg, as rtl.cfg does for the RTL)."""
import os
import sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'screname'))
from merge_lib import edit

edit('tools/lumi/lumi.pas', [
    ("""  { design-time packages: loaded by a design host (IDE, lumidesign), never
    copied next to an application }
  DesignPackages: array[0..0] of string = ('dclvcl');
""", ""),
    # the design packages: every source\vcl\dcl*.dpk
    ("""function BuildControls: Boolean;
type""", r"""{ the design-time packages: one per run-time package with components (source\vcl\dcl*.dpk, written by
  tools\dcl\gen_dcl.py), loaded by a design host (the IDE, lumidesign), never copied next to an application }
function DesignPackages: TStringArray;
var
  SR: TSearchRec;
begin
  Result := nil;
  if FindFirst(PlatformDir + 'source\vcl\dcl*.dpk', faAnyFile, SR) = 0 then
  try
    repeat
      Result := Result + [ChangeFileExt(SR.Name, '')];
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  TArray.Sort<string>(Result);
end;

function BuildControls: Boolean;
type"""),
    # line tables for the visual library's packages
    ("""  var Profile: TStringArray := ['@' + PlatformDir + 'source\\net\\net.cfg'];
  var Lines := TStringList.Create;""",
     """  { line tables only, in a file of its own (as rtl.cfg for the RTL): the error window's file and line. Full DWARF
    does not link a package holding a threadvar (docs\\compiler-backlog.md, FPC_THREADVAR_RELOCATE) }
  var Profile: TStringArray := ['@' + PlatformDir + 'source\\net\\net.cfg', '-gw3', '-goDWARFLINETABLESONLY', '-Xg'];
  var Lines := TStringList.Create;"""),
    ("""  { design time: registration for the IDE's palette }
  if Result then
    Result := Compile(DesignDir + '\\Vcl.Icons.pas', [], LibDir, LibDir, [LibDir, DesignDir], False);
  if Result then
    Result := Compile(DesignDir + '\\Vcl.Reg.pas', [], LibDir, LibDir, [LibDir, DesignDir], False);
  if Result then
    Result := Compile(DesignDir + '\\dclvcl.dpk', ['-WB150000000', '-Xg'], LibDir, LibDir, [LibDir, DesignDir], False);
""", """  { design time: each run-time package's registration for a design host's palette, its units then the package
    (image bases from 180000000 up, 16 MB apart) }
  var DesignBase: Int64 := $180000000;
  for P in DesignPackages do
  begin
    for U in PackageUnits(DesignDir + '\\' + P + '.dpk') do
      if Result then
        Result := Compile(DesignDir + '\\' + U + '.pas', ['-gw3', '-goDWARFLINETABLESONLY'], LibDir, LibDir,
          [LibDir, DesignDir], False);
    if Result then
      Result := Compile(DesignDir + '\\' + P + '.dpk', ['-WB' + IntToHex(DesignBase, 9), '-gw3', '-goDWARFLINETABLESONLY',
        '-Xg'], LibDir, LibDir, [LibDir, DesignDir], False);
    Inc(DesignBase, $1000000);
  end;
"""),
    ("  { the design-time units of the visual library (dclvcl) are with it in source\\vcl }",
     "  { the design-time units of the visual library (dcl*.dpk) are with it in source\\vcl }"),
])
