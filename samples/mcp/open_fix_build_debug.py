r"""An agent's work in lumiStudio over MCP (the Model Context Protocol), as an example: open a project, find why it
does not build, fix it, build it, then debug it - stop at a line and read a variable. Only MCP's own messages
(initialize, tools/list, tools/call) are used, the same an agent such as the claude CLI sends through `lumi mcp`;
here they go to the IDE's command server over HTTP so the example needs nothing but Python.

  python open_fix_build_debug.py                      a lumiStudio already running: the newest one
  python open_fix_build_debug.py --start <bin>        a lumiStudio of its own (its settings in the work folder)

The project is made in <work> (default: out\mcpexample under the platform): a program whose call names a variable
wrongly (Totl). Exit code 0 when every step went as it should."""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

PROGRAM = '''program Sum;

function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;

var
  Total: Integer;

begin
  Total := 1;
  Total := Twice(Totl);
  Total := Total + 5;
  ExitCode := Total;
end.
'''

parser = argparse.ArgumentParser()
parser.add_argument('--start', metavar='BIN', help="start lumiStudio from this bin folder (else: one running)")
parser.add_argument('--work', help='the folder the project is made in')
options = parser.parse_args()
platform = Path(__file__).resolve().parents[2]
work = Path(options.work) if options.work else platform / 'out' / 'mcpexample'
shutil.rmtree(work, ignore_errors=True)
project = work / 'Sum'
project.mkdir(parents=True)
(project / 'Sum.lumiproj').write_text('{ "main": "Sum.pas", "paths": ["."], "debugInfo": true }\n', encoding='utf-8')
(project / 'Sum.pas').write_text(PROGRAM, encoding='utf-8')
source = str(project / 'Sum.pas')

appdata = Path(os.environ['LOCALAPPDATA'])
process = None
if options.start:
    appdata = work / 'appdata'
    appdata.mkdir()
    env = dict(os.environ, LOCALAPPDATA=str(appdata), PATH=options.start + ';' + os.environ['PATH'])
    process = subprocess.Popen([str(Path(options.start) / 'lumiStudio.exe')], env=env)


def instance():
    """The IDE's command server: its instance file (%LOCALAPPDATA%\\Lumi\\ide\\<pid>.json)."""
    folder = appdata / 'Lumi' / 'ide'
    files = [folder / ('%d.json' % process.pid)] if process else sorted(folder.glob('*.json'), key=os.path.getmtime)
    for info in reversed(files):
        if info.exists():
            found = json.loads(info.read_text(encoding='utf-8'))
            if found.get('http'):
                return found
    return None


request_id = 0


def mcp(method, params=None, timeout=300):
    global request_id
    request_id += 1
    body = json.dumps({'jsonrpc': '2.0', 'id': request_id, 'method': method, 'params': params or {}}).encode('utf-8')
    request = urllib.request.Request('http://127.0.0.1:%d/rpc' % instance()['http'], body,
                                     {'Content-Type': 'application/json'})
    answer = json.loads(urllib.request.urlopen(request, timeout=timeout).read().decode('utf-8'))
    if 'error' in answer:
        raise RuntimeError('%s: %s' % (method, answer['error']))
    return answer['result']


def tool(name, **arguments):
    """A tool's call: its text as JSON (a command's result), or an error."""
    result = mcp('tools/call', {'name': name, 'arguments': arguments})
    text = result['content'][0]['text']
    if result.get('isError'):
        raise RuntimeError('%s: %s' % (name, text))
    try:
        return json.loads(text)
    except ValueError:
        return text


steps = []


def step(name, ok, detail=''):
    steps.append(ok)
    print('ok  ' if ok else 'FAIL', name, '-', detail)


try:
    for _ in range(120):
        if instance():
            break
        time.sleep(0.5)
    if not instance():
        sys.exit('no lumiStudio running (or --start <bin>)')
    time.sleep(3)

    hello = mcp('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {},
                               'clientInfo': {'name': 'mcp-example', 'version': '1'}})
    names = [t['name'] for t in mcp('tools/list')['tools']]
    step('initialize, tools/list', hello['serverInfo']['name'] == 'lumiStudio' and 'debug_start' in names,
         '%d tools' % len(names))

    tool('ide_openFolder', path=str(project))
    first = tool('ide_build')
    errors = [d for d in first['diagnostics'] if d.get('severity', '').lower().startswith('e')] or first['diagnostics']
    step('build: it fails, saying where', not first['ok'] and len(errors) > 0,
         '%s:%s %s' % (Path(errors[0]['file']).name, errors[0]['line'], errors[0]['message']) if errors else '')

    # the fix: the line the error names, Totl made Total
    line = errors[0]['line']
    text = tool('editor_text', path=source)['text'].replace('\r\n', '\n').split('\n')
    wrong = text[line - 1]
    tool('editor_replaceRange', path=source, startLine=line, startColumn=1, endLine=line,
         endColumn=len(wrong) + 1, text=wrong.replace('Totl', 'Total'))
    tool('module_save', path=source)
    on_disk = (project / 'Sum.pas').read_text(encoding='utf-8')
    step('fix: the line replaced and saved', 'Twice(Total)' in on_disk, wrong.strip() + ' -> ' +
         wrong.replace('Totl', 'Total').strip())

    second = tool('ide_build')
    step('build: it builds', second['ok'], '%d diagnostics' % len(second['diagnostics']))

    stop_line = PROGRAM.splitlines().index('  ExitCode := Total;') + 1
    tool('debug_setBreakpoint', path=source, line=stop_line)
    tool('debug_start')
    state = {}
    for _ in range(120):
        state = tool('debug_state')
        if state.get('paused'):
            break
        time.sleep(0.5)
    total = tool('debug_evaluate', expr='Total')['value'] if state.get('paused') else ''
    step('debug: stopped at the breakpoint, Total read', state.get('paused') and state.get('line') == stop_line and
         total.strip() == '7', 'line %s, Total = %s' % (state.get('line'), total))

    tool('debug_stop')
    for _ in range(60):
        if not tool('debug_state').get('running'):
            break
        time.sleep(0.5)
    step('debug: stopped', not tool('debug_state').get('running'))

    print('MCP EXAMPLE OK' if all(steps) else 'MCP EXAMPLE FAILED')
    sys.exit(0 if all(steps) else 1)
finally:
    if process:
        process.kill()
