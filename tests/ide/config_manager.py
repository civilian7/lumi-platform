"""Project > Build Configuration > Configuration Manager opened on a copy of a small project and captured from the
screen (no clicks): the IDE's settings its own (LOCALAPPDATA under out), the user's untouched.
  python -I config_manager.py <bin folder> <out folder> [command title,title...]
(another dialog the same way: its command and its window's titles)"""
import ctypes, json, os, shutil, subprocess, sys, time
from ctypes import wintypes

user32 = ctypes.windll.user32
user32.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))
bindir, outdir = sys.argv[1], os.path.abspath(sys.argv[2])
command = sys.argv[3] if len(sys.argv) > 3 else 'project.configuration.manager'
titles = sys.argv[4].split(',') if len(sys.argv) > 4 else ['구성 관리자', 'Configuration Manager']
os.makedirs(outdir, exist_ok=True)
project = os.path.join(outdir, 'hello')
shutil.rmtree(project, ignore_errors=True)
os.makedirs(project)
with open(os.path.join(project, 'Hello.pas'), 'w', encoding='utf-8') as source:
    source.write("program Hello;\n\n{$APPTYPE CONSOLE}\n\nbegin\n  WriteLn('hello');\nend.\n")
with open(os.path.join(project, 'lumi.json'), 'w', encoding='utf-8') as settings:
    json.dump({'main': 'Hello.pas', 'paths': ['.'], 'configuration': 'Debug',
               'configurations': {'Debug': {'debugInfo': True}, 'Release': {'optimization': 2}, 'Staging': {}}},
              settings, indent=2)
env = dict(os.environ)
env['PATH'] = bindir + ';' + env['PATH']
env['LOCALAPPDATA'] = os.path.join(outdir, 'appdata')
shutil.rmtree(env['LOCALAPPDATA'], ignore_errors=True)
os.makedirs(env['LOCALAPPDATA'], exist_ok=True)
proc = subprocess.Popen([os.path.join(bindir, 'lumiStudio.exe')], env=env)


def window(match):
    found = []

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def cb(h, l):
        p = wintypes.DWORD()
        user32.GetWindowThreadProcessId(h, ctypes.byref(p))
        t = ctypes.create_unicode_buffer(128)
        user32.GetWindowTextW(h, t, 128)
        if p.value == proc.pid and match(t.value) and user32.IsWindowVisible(h):
            found.append(h)
        return True
    user32.EnumWindows(cb, 0)
    return found[0] if found else None


def shot(h, name):
    from PIL import ImageGrab
    r = wintypes.RECT()
    user32.GetWindowRect(h, ctypes.byref(r))
    ImageGrab.grab(bbox=(r.left, r.top, r.right, r.bottom), all_screens=True).save(os.path.join(outdir, name + '.png'))


def call(*args, wait=True):
    command = [os.path.join(bindir, 'lumi.exe'), 'ide', 'call'] + list(args)
    if not wait:
        return subprocess.Popen(command, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return subprocess.run(command, env=env, capture_output=True, text=True, encoding='utf-8', timeout=60).stdout


try:
    for _ in range(120):
        time.sleep(0.5)
        if window(lambda t: t.startswith('lumiStudio')):
            break
    time.sleep(6)
    call('ide.openFolder', 'path=' + project)
    time.sleep(2)
    # the dialog is modal: the call waits for it, so it runs on its own
    pending = call(command, wait=False)
    dialog = None
    for _ in range(30):
        time.sleep(0.3)
        dialog = window(lambda t: t in titles)
        if dialog:
            break
    if not dialog:
        print('no dialog')
    else:
        user32.SetForegroundWindow(dialog)
        time.sleep(0.8)
        shot(dialog, command)
        print('dialog shown', dialog)
        user32.PostMessageW(dialog, 0x10, 0, 0)
        time.sleep(1)
    pending.kill()
finally:
    proc.kill()
