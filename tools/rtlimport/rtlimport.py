"""Bring the FPC RTL units the platform uses (everything above System) into the platform as sources:
source\\rtl\\fpc\\<path in the MoonCompiler tree>, with their include files, so lumi lib builds them into the
platform's packages. The toolchain then gives System (and ObjPas, sysinit, sysdelay, fpintres) only.

  python tools\\rtlimport\\rtlimport.py scan      which toolchain units the platform's built units reach
                                                 -> tools\\rtlimport\\units.txt (unit, toolchain package)
  python tools\\rtlimport\\rtlimport.py import    copy their sources -> source\\rtl\\fpc, manifest.txt

The units come over as they are (the FPC sources, license headers and all); changes to them are made in the
platform afterwards, as edits of these copies. scan reads the ppus of lib\\win64 (lumi lib) and
lib\\win64\\studio (build-studio): run it after a full build.
"""
import os, re, subprocess, sys, shutil
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
PLATFORM = os.path.normpath(os.path.join(HERE, '..', '..'))
MOON = os.environ.get('MOONCOMPILER', r'E:\ide\MoonCompiler')
BIN = os.path.join(MOON, 'toolchain', 'bin', 'x86_64-win64')
UNITS = os.path.join(MOON, 'toolchain', 'units', 'x86_64-win64')
TARGET = os.path.join(PLATFORM, 'source', 'rtl', 'fpc')
LIST = os.path.join(HERE, 'units.txt')
# what the toolchain keeps: the compiler's own contract (and what it adds to every module by itself)
SYSTEM_LEVEL = {'system', 'objpas', 'sysinit', 'sysdelay', 'fpintres', 'mormot.core.fpcx64mm'}
# FPC's Windows units the platform replaced with its own Winapi.* (source\rtl\winapi, on the generated Win32.*
# bindings): its copies of FPC's units use those, though the toolchain's ppus (read here) still name these
REPLACED = {'windows', 'messages', 'activex', 'commctrl', 'commdlg', 'dwmapi', 'multimon', 'ole2', 'shellapi',
            'shlobj', 'tlhelp32', 'uxtheme', 'winspool'}


def ppudump(path, flags='-Vhim'):
    return subprocess.run([os.path.join(BIN, 'ppudump.exe'), flags, path], capture_output=True, text=True,
                          errors='replace').stdout


def toolchain_ppus():
    found = {}
    for d, _, fs in os.walk(UNITS):
        for f in fs:
            if f.endswith('.ppu'):
                found.setdefault(f[:-4].lower(), os.path.join(d, f))
    return found


def scan():
    tc = toolchain_ppus()
    libs = [os.path.join(PLATFORM, 'lib', 'win64'), os.path.join(PLATFORM, 'lib', 'win64', 'studio')]
    mine = {}
    for lib in libs:
        if os.path.isdir(lib):
            for f in os.listdir(lib):
                if f.endswith('.ppu'):
                    mine.setdefault(f[:-4].lower(), os.path.join(lib, f))
    seen = {}
    # what the compiler adds to every Win64 program by itself (pmodules: the product runtime units) besides
    # the System-level ones: TMonitor's Windows implementation
    todo = list(mine) + ['fpwinmonitor']
    # and what the platform's packages contain (rtl.dpk names FPC units: exeinfo, lnfodwrf, ...), and what its
    # programs use (a program has no ppu: lumiStudio.dpr's Process, RegExpr, ...)
    for d, _, fs in os.walk(os.path.join(PLATFORM, 'source')):
        for f in fs:
            if f.lower().endswith('.dpr'):
                text = open(os.path.join(d, f), encoding='utf-8', errors='replace').read()
                text = re.sub(r'\{[^}]*\}|//[^\n]*', ' ', text)
                m = re.search(r'\buses\b(.*?);', text, re.S | re.I)
                if m:
                    todo += [w.lower() for w in re.findall(r'[\w.]+', m.group(1)) if w.lower() != 'in']
            if f.lower().endswith('.dpk'):
                text = open(os.path.join(d, f), encoding='utf-8', errors='replace').read()
                text = re.sub(r'\{[^}]*\}|//[^\n]*', ' ', text)
                m = re.search(r'contains(.*?);', text, re.S | re.I)
                if m:
                    todo += [w.lower() for w in re.findall(r'[\w.]+', m.group(1)) if w.lower() != 'in']
    with ThreadPoolExecutor(16) as pool:
        while todo:
            batch = [u for u in dict.fromkeys(todo) if u not in seen]
            todo = []
            # a name the unit scopes complete (-FNSystem: Masks is System.Masks)
            batch = [u if (u in tc or u in mine or 'system.' + u not in tc) else 'system.' + u for u in batch]
            batch = [u for u in batch if u not in seen]
            # a toolchain unit is read from the toolchain: lib\win64 may hold the platform's copy by now
            paths = [tc.get(u) or mine.get(u) for u in batch]
            outs = list(pool.map(lambda p: ppudump(p) if p else '', paths))
            for u, p, out in zip(batch, paths, outs):
                seen[u] = p
                todo += [x.lower() for x in re.findall(r'^Uses unit: (\S+)', out, re.M)]
    # the platform's own units: a source of that name in source\ (not \rtl\fpc, which this tool writes)
    own = set()
    for d, _, fs in os.walk(os.path.join(PLATFORM, 'source')):
        if os.path.normcase(d).startswith(os.path.normcase(TARGET)):
            continue
        own |= {os.path.splitext(f)[0].lower() for f in fs if f.lower().endswith(('.pas', '.pp'))}
    units = sorted(u for u, p in seen.items() if u in tc and u not in own and u not in SYSTEM_LEVEL
                   and u not in REPLACED)
    with open(LIST, 'w', encoding='utf-8', newline='\n') as f:
        f.write('# the toolchain units the platform uses (rtlimport scan): unit<TAB>toolchain package\n')
        for u in units:
            f.write('%s\t%s\n' % (u, os.path.basename(os.path.dirname(tc[u]))))
    print(len(units), 'units ->', LIST)


# where a package's sources are in the MoonCompiler tree, most specific first (FPC's Windows x86-64 build
# finds a name there first)
def roots(package):
    if package == 'rtl':
        return ['rtl/win64', 'rtl/win', 'rtl/win/wininc', 'rtl/x86_64', 'rtl/objpas/sysutils', 'rtl/objpas/classes',
                'rtl/objpas', 'rtl/inc', 'rtl/charmaps', 'rtl/unicode']
    base = 'packages/' + package
    dirs = []
    for d, _, _ in os.walk(os.path.join(MOON, base)):
        rel = os.path.relpath(d, MOON).replace('\\', '/')
        if any(x in rel.split('/') for x in ('examples', 'tests', 'test', 'namespaced', 'fpmake', 'units', 'lib')):
            continue
        dirs.append(rel)
    # Windows-specific folders before the generic ones
    dirs.sort(key=lambda r: (0 if re.search(r'/(win64|win|windows|x86_64)(/|$)', r) else 1, len(r)))
    return dirs


def import_units():
    tc = toolchain_ppus()
    units = [l.split('\t') for l in open(LIST, encoding='utf-8').read().splitlines() if l and not l.startswith('#')]
    # a file already here is the platform's (it may have been changed since: git has its history) and stays;
    # import only adds what is missing. --fresh starts over from the toolchain's sources.
    if '--fresh' in sys.argv and os.path.isdir(TARGET):
        shutil.rmtree(TARGET)
    head =subprocess.run(['git', '-C', MOON, 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
    manifest = ['# FPC units brought into the platform by tools\\rtlimport (do not edit this list by hand)',
                '# from MoonCompiler %s' % head]
    problems = []
    copied = set()
    for unit, package in units:
        out = ppudump(tc[unit])
        names = re.findall(r'^Source file \d+ : (\S+)', out, re.M)
        files = []
        for name in names:
            hits = [r + '/' + name for r in roots(package) if os.path.isfile(os.path.join(MOON, r, name))]
            if not hits:
                problems.append('%s: %s not found' % (unit, name))
                continue
            files.append(hits[0])
        for rel in files:
            if rel not in copied:
                dst = os.path.join(TARGET, rel)
                if not os.path.exists(dst):
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    shutil.copy2(os.path.join(MOON, rel), dst)
                copied.add(rel)
        manifest.append('%s\t%s\t%s' % (unit, package, ' '.join(files)))
    with open(os.path.join(TARGET, 'manifest.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(manifest) + '\n')
    # the folders to search, in FPC's order (a name in several folders: the Windows x86-64 one first)
    order = []
    for unit, package in units:
        for r in roots(package):
            if any(c.startswith(r + '/') and '/' not in c[len(r) + 1:] for c in copied) and r not in order:
                order.append(r)
    with open(os.path.join(TARGET, 'paths.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(o.replace('/', '\\') for o in order) + '\n')
    shutil.copy2(os.path.join(HERE, 'fpc.cfg'), os.path.join(TARGET, 'fpc.cfg'))
    print(len(units), 'units,', len(copied), 'files ->', TARGET)
    for p in problems:
        print('  ', p)


if __name__ == '__main__':
    {'scan': scan, 'import': import_units}[sys.argv[1]]()
