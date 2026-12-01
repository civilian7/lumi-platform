"""Open lumiStudio's File menu with the real mouse, rest on an item (its highlight) and on one with a submenu
(it opens by itself, as Windows' menus do); capture each.  python menu_hover.py <bin folder> <out folder>
It moves the user's mouse for a few seconds - say so before running it."""
import ctypes, sys, time, subprocess, os
from ctypes import wintypes
user32 = ctypes.windll.user32
bindir, outdir = sys.argv[1], sys.argv[2]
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


def screen(hwnd, x, y):
    pt = wintypes.POINT(x, y)
    user32.ClientToScreen(hwnd, ctypes.byref(pt))
    return pt


def move(hwnd, x, y, steps=6):
    """glide there, as a hand does (menus follow real movement, not jumps)"""
    cur = wintypes.POINT()
    user32.GetCursorPos(ctypes.byref(cur))
    to = screen(hwnd, x, y)
    for i in range(1, steps + 1):
        user32.SetCursorPos(cur.x + (to.x - cur.x) * i // steps, cur.y + (to.y - cur.y) * i // steps)
        time.sleep(0.03)


def capture(hwnd, name):
    r = wintypes.RECT()
    user32.GetWindowRect(hwnd, ctypes.byref(r))
    cmd = ("Add-Type -AssemblyName System.Drawing; $b=New-Object Drawing.Bitmap %d,%d; $g=[Drawing.Graphics]::FromImage($b); "
           "$g.CopyFromScreen(%d,%d,0,0,$b.Size); $b.Save('%s'); $g.Dispose(); $b.Dispose()") % (
        r.right - r.left, r.bottom - r.top, r.left, r.top, os.path.join(outdir, name))
    subprocess.run(['powershell', '-NoProfile', '-Command', cmd])


hwnd = None
for _ in range(80):
    time.sleep(0.5)
    hwnd = find()
    if hwnd:
        break
time.sleep(6)
old = wintypes.POINT()
user32.GetCursorPos(ctypes.byref(old))
move(hwnd, 30, 12)
time.sleep(0.3)
user32.mouse_event(0x2, 0, 0, 0, 0)
time.sleep(0.05)
user32.mouse_event(0x4, 0, 0, 0, 0)
time.sleep(0.6)
# the second item (Open...) - its highlight
move(hwnd, 90, 60)
time.sleep(0.8)
capture(hwnd, 'hover-item.png')
# the first item (New, with a submenu) - opens by itself after a moment
move(hwnd, 90, 33)
time.sleep(1.2)
capture(hwnd, 'hover-submenu.png')
user32.keybd_event(0x1B, 0, 0, 0); user32.keybd_event(0x1B, 0, 2, 0)
time.sleep(0.2)
user32.keybd_event(0x1B, 0, 0, 0); user32.keybd_event(0x1B, 0, 2, 0)
user32.SetCursorPos(old.x, old.y)
time.sleep(0.3)
proc.kill()
print('done')
