"""The Windows names an imported RTL unit uses that FPC's windows unit declares and the Win32.* bindings do not
(tools\\rtlimport): what moving it to winrtl needs - an alias of FPC's spelling, or a symbol for win32gen.json.

  python tools\\rtlimport\\winnames.py sysutils classes ...
"""
import io, os, re, sys, glob
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
FPC = os.path.join(ROOT, 'source', 'rtl', 'fpc')
WIN32 = os.path.join(ROOT, 'source', 'rtl', 'win32')


def strip(text):
    return re.sub(r'\{[^}]*\}|\(\*.*?\*\)|//[^\n]*|\'[^\']*\'', ' ', text, flags=re.S)


def declared(files):
    names = set()
    for f in files:
        t = strip(io.open(f, encoding='latin-1').read())
        names |= {n.lower() for n in re.findall(r'(?:function|procedure)\s+(\w+)', t, re.I)}
        names |= {n.lower() for n in re.findall(r'^\s*(\w+)\s*(?:=|:\s*\w)', t, re.M)}
    return names


fpc_windows = declared(glob.glob(os.path.join(FPC, 'rtl', 'win', 'wininc', '*.inc')) + [os.path.join(FPC, 'rtl', 'win64', 'windows.pp')])
ours = declared(glob.glob(os.path.join(WIN32, '*.pas')) + [os.path.join(FPC, 'rtl', 'win', 'winrtl.pp'),
                                                          os.path.join(FPC, 'rtl', 'win', 'sharedtypes.pp')])
manifest = {}
for line in io.open(os.path.join(FPC, 'manifest.txt'), encoding='utf-8'):
    if not line.startswith('#'):
        u, _, files = line.rstrip('\n').split('\t')
        manifest[u] = files.split()
for unit in sys.argv[1:]:
    files = [os.path.join(FPC, f) for f in manifest[unit]]
    own = declared(files)
    used = set()
    for f in files:
        used |= {w.lower() for w in re.findall(r'[A-Za-z_]\w*', strip(io.open(f, encoding='latin-1').read()))}
    missing = sorted((used & fpc_windows) - ours - own)
    print('%s: %d' % (unit, len(missing)))
    print('  ' + ' '.join(missing))
