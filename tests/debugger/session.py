"""A lumidbg session on tests\\debugger\\Debuggee: a breakpoint, a step into, the stack, steps over, the end.
Prints one line a check ("ok <name>" / "FAIL <name>: <detail>"); exit code = failures."""
import json, subprocess, sys, threading, queue
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXE = ROOT / 'tests' / 'debugger' / 'out' / 'Debuggee.exe'
failures = 0


def check(ok, name, detail=''):
    global failures
    print(('ok   ' if ok else 'FAIL ') + name + ('' if ok else ': ' + str(detail)), flush=True)
    if not ok:
        failures += 1


debugger = subprocess.Popen([str(ROOT / 'bin' / 'lumidbg.exe'), 'run', str(EXE)], stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, text=True, encoding='utf-8', bufsize=1)
events = queue.Queue()
def read_events():
    try:
        for line in debugger.stdout:
            if line.strip():
                try:
                    events.put(json.loads(line))
                except ValueError:
                    events.put(line)
    except (OSError, ValueError):
        pass


threading.Thread(target=read_events, daemon=True).start()


def send(command):
    debugger.stdin.write(json.dumps(command) + '\n')
    debugger.stdin.flush()


def wait(kind, timeout=20):
    """the next event of this kind (others on the way are kept in the log)"""
    while True:
        try:
            event = events.get(timeout=timeout)
        except queue.Empty:
            return None
        log.append(event)
        if not isinstance(event, dict):
            continue
        if event.get('event') == kind or event.get('event') == 'exited' and kind != 'exited':
            return event


log = []
ready = wait('ready')
check(ready is not None and ready.get('event') == 'ready', 'debugger: the program waits at its start', log[-3:])
send({'cmd': 'break', 'file': 'Debuggee.pas', 'line': 18})
bp = wait('breakpoint')
check(bp and bp.get('verified') and bp.get('line') == 18, 'debugger: a breakpoint on a line', bp)
send({'cmd': 'continue'})
stop = wait('stopped')
check(stop and stop.get('reason') == 'breakpoint' and stop.get('line') == 18 and stop.get('file', '').endswith('Debuggee.pas'),
      'debugger: stops at the breakpoint', stop)
send({'cmd': 'step'})
into = wait('stopped')
check(into and into.get('reason') == 'step' and into.get('line') in (9, 10, 11), 'debugger: step into the function', into)
send({'cmd': 'stack'})
stack = wait('stack')
lines = [f.get('line') for f in (stack or {}).get('frames', []) if f.get('known')]
check(stack and len(lines) >= 2 and lines[0] in (9, 10, 11) and 18 in lines, 'debugger: the call stack', lines)
steps = []
for _ in range(6):
    send({'cmd': 'next'})
    landed = wait('stopped')
    steps.append(landed and landed.get('line'))
    if not landed or landed.get('line') in (18, 19):
        break
check(steps and steps[-1] in (18, 19), 'debugger: steps over, back into the caller', steps)
send({'cmd': 'next'})
over_call = wait('stopped')
check(over_call and over_call.get('line') in (19, 20), 'debugger: a step over a line', over_call and over_call.get('line'))
send({'cmd': 'continue'})
end = wait('exited')
check(end and end.get('code') == 7, 'debugger: the program runs to its end', end)
output = ''.join(e.get('text', '') for e in log if isinstance(e, dict) and e.get('event') == 'output')
check('7' in output, "debugger: the program's output as events", output)
try:
    debugger.wait(timeout=10)
except subprocess.TimeoutExpired:
    debugger.kill()
sys.exit(failures)
