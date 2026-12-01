"""Point an imported RTL unit at winrtl instead of FPC's windows unit (tools\\rtlimport): its uses clause and the
places that name the windows unit (Windows.X, windows.X) - nothing else of the FPC source changes.

  python tools\\rtlimport\\to_rtlwin.py rtl\\win64\\classes.pp ...   (paths under source\\rtl\\fpc)
"""
import io, os, re, sys
FPC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'source', 'rtl', 'fpc')
NOTE = " { the platform: the Windows API from its Win32.* bindings, not FPC's windows unit }"
for rel in sys.argv[1:]:
    path = os.path.join(FPC, rel)
    raw = io.open(path, encoding='latin-1', newline='').read()
    t = raw
    before = t
    # uses: the non-dotted spelling (the dotted build is not the platform's)
    t, n1 = re.subn(r'(?im)^(\s*)windows(\s*[,;])', lambda m: m.group(1) + 'winrtl' + m.group(2), t, count=1)
    t, n2 = re.subn(r'\{\$IFDEF FPC_DOTTEDUNITS\}WinApi\.\{\$ENDIF\}[Ww]indows\.', 'winrtl.', t)
    t, n3 = re.subn(r'(?<![\w.])[Ww]indows\.(?=[A-Za-z_])', 'winrtl.', t)
    if t != before:
        io.open(path, 'w', encoding='latin-1', newline='').write(t)
    print('%s: uses %d, qualified %d' % (rel, n1, n2 + n3))
