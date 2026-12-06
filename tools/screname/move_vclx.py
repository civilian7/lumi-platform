r"""2026-12-06: vclx is shared (an application's too), not the IDE's: its sources back in source\vcl
(they were moved to source\ide\vclx in 57c584a), built by lumi lib with the other platform packages."""
from merge_lib import *

if 'vclx.dpk' not in read(ROOT / 'tools/lumi/lumi.pas')[0]:
  edit('tools/lumi/lumi.pas', [
    (r"(an application's too); vcllottie Lottie (sc_thorvg.dll); the IDE adds vclx (source\ide\vclx) }",
     "(an application's too); vcllottie Lottie (sc_thorvg.dll); vclx docking, the inspector, viewers (an\n"
     "    application's too) }"),
    ("PlatformPackages: array[0..14] of string = ('rtlwin', 'rtl', 'dbrtl', 'vcl', 'vclctrls', 'vclgrid', 'vcldb', 'vcleditor',\n"
     "    'vcleditorcode', 'vcleditordiff', 'vcleditorsql', 'vcleditormd', 'vcleditordb', 'vcllottie', 'testing');",
     "PlatformPackages: array[0..15] of string = ('rtlwin', 'rtl', 'dbrtl', 'vcl', 'vclctrls', 'vclgrid', 'vcldb', 'vcleditor',\n"
     "    'vcleditorcode', 'vcleditordiff', 'vcleditorsql', 'vcleditormd', 'vcleditordb', 'vcllottie', 'vclx', 'testing');"),
    (r"PackageUnits(PlatformDir + 'source\vcl\vcldb.dpk') + PackageUnits(PlatformDir + 'source\vcl\vcllottie.dpk') +" "\n"
     "    EditorUnits;",
     r"PackageUnits(PlatformDir + 'source\vcl\vcldb.dpk') + PackageUnits(PlatformDir + 'source\vcl\vcllottie.dpk') +" "\n"
     r"    PackageUnits(PlatformDir + 'source\vcl\vclx.dpk') + EditorUnits;"),
    (r"    Result := Compile(PlatformDir + 'source\vcl\vcllottie.dpk', ['-WB14C000000'] + Profile, LibDir, LibDir, Paths," "\n"
     "      False);\n  DeleteFile(Driver);",
     r"    Result := Compile(PlatformDir + 'source\vcl\vcllottie.dpk', ['-WB14C000000'] + Profile, LibDir, LibDir, Paths," "\n"
     "      False);\n"
     "  { the rest of the components (docking, the inspector, viewers, dialogs ...): the IDE's and an application's }\n"
     "  if Result then\n"
     r"    Result := Compile(PlatformDir + 'source\vcl\vclx.dpk', ['-WB150000000'] + Profile, LibDir, LibDir, Paths, False);" "\n"
     "  DeleteFile(Driver);"),
    ("Say('  lib: rtlwin, rtl, dbrtl, vcl, vclctrls, vclgrid, vcldb, vcleditor*, vcllottie, testing -> ' + LibDir);",
     "Say('  lib: rtlwin, rtl, dbrtl, vcl, vclctrls, vclgrid, vcldb, vcleditor*, vcllottie, vclx, testing -> ' + LibDir);"),
])

edit('./build-studio.ps1', [
    (r"  # lumiStudio on run-time packages: the IDE's component packages (source\ide\vclx, vcleditor) and idectrls (source\ide\controls) built" "\n"
     r"  # first, the program on them and the platform's (lumi lib: rtlwin, rtl, dbrtl, vcl, vclctrls, vclgrid, vcldb, vcleditor*," "\n",
     r"  # lumiStudio on run-time packages: the IDE's own controls (idectrls, source\ide\controls) built" "\n"
     r"  # first, the program on them and the platform's (lumi lib: rtlwin, rtl, dbrtl, vcl, vclctrls, vclgrid, vcldb, vcleditor*, vclx," "\n"),
    (r"    @{ Name = 'vclx'; File = 'source\ide\vclx\vclx.dpk'; Base = '150000000' }," "\n", ""),
])

edit('source/vcl/vclx.dpk', [
    ("{ The components the IDE adds (see vcl.dpk): docking, the inspector, viewers ... - never an application's. }",
     "{ The rest of the components (see vcl.dpk): docking, the inspector, viewers, dialogs ... - the IDE's and an application's. }")])

edit('tools/splitsc/layers.py', [
    ("  vclx      the rest (docking, the inspector, viewers ...): the IDE's, never an application's.",
     "  vclx      the rest (docking, the inspector, viewers ...): the IDE's and an application's."),
    (r"write source\vcl\*.dpk, source\ide\vclx\vclx.dpk", r"write source\vcl\*.dpk"),
    ("application links; vclx is the IDE's.", "application links; vclx is the rest."),
    ("""    'vclx': \"\"\"{ The components the IDE adds (see vcl.dpk): docking, the inspector, viewers ... - never an application's. }\"\"\",""",
     """    'vclx': \"\"\"{ The rest of the components (see vcl.dpk): docking, the inspector, viewers, dialogs ... - the IDE's and an application's. }\"\"\","""),
    ("    # a package's source: source/vcl, the IDE's (vclx) source/ide/vclx\n"
     "    return os.path.join(SOURCE, 'ide', 'vclx', 'vclx.dpk') if package == 'vclx' else os.path.join(SOURCE, 'vcl', package + '.dpk')",
     "    # a package's source: source/vcl\n"
     "    return os.path.join(SOURCE, 'vcl', package + '.dpk')"),
    ("('vcl', 'system', 'net', 'data', 'rtl', 'ToolsAPI', os.path.join('ide', 'vclx'))",
     "('vcl', 'system', 'net', 'data', 'rtl', 'ToolsAPI')"),
    ("    # by themselves), the rest - the IDE's - vclx", "    # by themselves), the rest - vclx"),
])

edit('tools/win32gen/win32gen.json', [('"source/ide/controls", "source/ide/vclx" ]', '"source/ide/controls" ]')])
