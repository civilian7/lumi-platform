"""Start lumiStudio and drag with the real mouse from (x1, y1) to (x2, y2) (client pixels of its window), capturing
the window before and after.  python drag.py <bin folder> x1 y1 x2 y2 <out folder>
It moves the user's mouse for a few seconds - say so before running it."""
import ctypes, sys, time, subprocess, os
from ctypes import wintypes
user32 = ctypes.windll.user32
bindir = sys.argv[1]
x1, y1, x2, y2 = (int(v) for v in sys.argv[2:6])
outdir = sys.argv[6]
env = dict(os.environ)
env['PATH'] = bindir + ';' + env['PATH']
proc = subprocess.Popen([os.path.join(bindir, 'lumiStudio.exe')], cwd=os.path.dirname(bindir), env=env)


def find():
    found = []

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def cb(h, l):
        p = wintypes.DWORD()
        user32.GetWindowThreadProcessId(h, ctypes.byref(p))
        t = ctypes.create_unicode_buffer(64)
        user32.GetWindowTextW(h, t, 64)
        if p.value == proc.pid and t.value == 'lumiStudio' and user32.IsWindowVisible(h):
            found.append(h)
        return True
    user32.EnumWindows(cb, 0)
    return found[0] if found else None


def capture(hwnd, name):
    r = wintypes.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(r))
    cmd = ("Add-Type -AssemblyName System.Drawing; $b=New-Object Drawing.Bitmap %d,%d; $g=[Drawing.Graphics]::FromImage($b); "
           "$g.CopyFromScreen(%d,%d,0,0,$b.Size); $b.Save('%s'); $g.Dispose(); $b.Dispose()") % (
        r.right - r.left, r.bottom - r.top, r.left, r.top, os.path.join(outdir, name))
    subprocess.run(['powershell', '-NoProfile', '-Command', cmd])


def at(hwnd, x, y):
    pt = wintypes.POINT(x, y)
    user32.ClientToScreen(hwnd, ctypes.byref(pt))
    return pt


hwnd = None
for _ in range(80):
    time.sleep(0.5)
    hwnd = find()
    if hwnd:
        break
time.sleep(6)
capture(hwnd, 'drag-before.png')
old = wintypes.POINT()
user32.GetCursorPos(ctypes.byref(old))
a, b = at(hwnd, x1, y1), at(hwnd, x2, y2)
user32.SetCursorPos(a.x, a.y)
time.sleep(0.4)
user32.mouse_event(0x2, 0, 0, 0, 0)
time.sleep(0.1)
for i in range(1, 21):
    user32.SetCursorPos(a.x + (b.x - a.x) * i // 20, a.y + (b.y - a.y) * i // 20)
    time.sleep(0.03)
time.sleep(0.2)
user32.mouse_event(0x4, 0, 0, 0, 0)
time.sleep(0.8)
capture(hwnd, 'drag-after.png')
user32.SetCursorPos(old.x, old.y)
proc.kill()
print('done')
