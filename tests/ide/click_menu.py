"""Start a lumiStudio (its bin), click its File menu with the real mouse, capture its window to a png.
  python click_menu.py <bin folder> <out.png>"""
import ctypes, sys, time, subprocess, os
from ctypes import wintypes
user32 = ctypes.windll.user32
bindir, out = sys.argv[1], sys.argv[2]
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


hwnd = None
for _ in range(80):
    time.sleep(0.5)
    hwnd = find()
    if hwnd:
        break
time.sleep(6)
# splash (an older build keeps it until clicked): click it away first if it is there
old = wintypes.POINT()
user32.GetCursorPos(ctypes.byref(old))
pt = wintypes.POINT(30, 12)
user32.ClientToScreen(hwnd, ctypes.byref(pt))
user32.SetCursorPos(pt.x, pt.y)
time.sleep(0.4)
print('under the cursor is it', user32.WindowFromPoint(pt) == hwnd)
user32.mouse_event(0x2, 0, 0, 0, 0)
time.sleep(0.06)
user32.mouse_event(0x4, 0, 0, 0, 0)
time.sleep(1.5)
r = wintypes.RECT()
user32.GetWindowRect(hwnd, ctypes.byref(r))
w, h = r.right - r.left, r.bottom - r.top
cmd = ("Add-Type -AssemblyName System.Drawing; $b=New-Object Drawing.Bitmap %d,%d; $g=[Drawing.Graphics]::FromImage($b); "
       "$g.CopyFromScreen(%d,%d,0,0,$b.Size); $b.Save('%s'); $g.Dispose(); $b.Dispose()") % (w, h, r.left, r.top, out)
subprocess.run(['powershell', '-NoProfile', '-Command', cmd])
user32.keybd_event(0x1B, 0, 0, 0)
user32.keybd_event(0x1B, 0, 2, 0)
user32.SetCursorPos(old.x, old.y)
time.sleep(0.5)
proc.kill()
print('saved', out, w, h)
