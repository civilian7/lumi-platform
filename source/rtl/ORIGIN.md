# The RTL's sources and where they came from

The units of `sys`, `common`, `win` and `data` are the platform's RTL above System: SysUtils, Classes, the
generic collections, IOUtils, Data.DB and the rest. lumi lib builds them into the rtl, rtlwin and dbrtl packages
(`units.txt`: the list, `paths.txt`: the folders, `rtl.cfg`: the options they are compiled with).

They started as copies of Free Pascal's RTL and packages, from MoonCompiler commit
f0ae2c7e64546b2c119a930cfca90da282370296 (FPC's license headers are kept in the files). Since 2026-12-05 they are
the platform's own sources: they no longer follow FPC.

- Laid out as Delphi's RTL: `sys` (System.SysUtils, Types, TypInfo, Variants, Character ...), `common`
  (System.Classes, Math, StrUtils, IOUtils, Generics.*, RegularExpressions ...), `win` (System.Win.*, and the
  platform's own leaktrack, sharedtypes, winrtl), `data` (Data.DB, FmtBcd, memds). Units Delphi has under a name
  carry it (System.IOUtils.pas), with `.pas` files.
- The conditional branches for other targets were taken out: what the compiler defines for Win64 (x86-64) was
  resolved in the sources (`tools\unifdef`), so `{$IFDEF FPC_DOTTEDUNITS}`, `{$IFDEF UNIX}`, `{$IFDEF CPUI386}`
  and the like are gone; a condition that depends on a unit's own settings stays.
- Left out: FPC's Windows units (the platform's are `winapi` over the generated `win32` bindings), its XML,
  process and RegExpr units (the tools have `tools\common\LumiXml` and `LumiRun`; the platform's regular
  expressions are System.RegularExpressions).

What the toolchain still gives: the compiler, System and the units it adds to every module (objpas, sysinit,
sysdelay, fpintres), fpcres and the native objects some units link (zlib, PCRE2).
