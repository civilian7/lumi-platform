r'''gen-tools-api: the IDE's open API (ToolsAPI, 2nd edition) from its one source, api\*.json.

  python -I gen-tools-api.py [out folder]     (default: out\toolsapi of the platform folder)
  python -I gen-tools-api.py --check          only the checks and the coverage report

Writes:
  Ide.ToolsApi.pas    the interfaces a plugin uses (COM's rules: WideString, Integer, WordBool, safecall)
  commands.json       the outside commands (ide/call, lumi ide): id, title, arguments' JSON schema, result
  mcp-tools.json      the same as MCP tools (name, description, inputSchema)
  events.json         every event: name, arguments
  README.md           the services, methods, commands and events (Korean and English)
  coverage.txt        which of the main menu's commands the API covers, by menu

A service file (api\<area>.json):
  {"doc": {en, ko}, "callbacks": [interface], "services": [
     {"name": "Editor", "stage": 1, "doc": {en, ko},
      "methods": [{"name", "doc", "args": [{"name", "type", "optional"}], "result": {"type"},
                   "command": "editor.text"   the outside id (none: inside only, "inside": true),
                   "job": true                long work: outside, it gives a job at once}],
      "events": [{"name", "doc", "args"}]}]}

Types: string, integer, boolean, json (a JSON value as text), strings (a list of strings: JSON array text),
file (a path; '' the one in front), line, column (from 1), and an interface name (callbacks; inside only).

No numbered interfaces (IFooServices2): an interface changes in place and IdeApiVersion goes up; a plugin
built for another version is not loaded (design ide-tools-api-v2.md, 12). Every interface's GUID comes from
its name and its methods' signatures: a change of either is a new GUID.
'''

import json
import re
import sys
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
API = HERE / 'api'
MENUS = HERE.parent / 'ide' / 'tools' / 'gen-ide-menus.py'
EXEMPT = API / 'coverage-exempt.json'
NAMESPACE = uuid.UUID('6f1d0b52-3c1e-4a7a-9d2e-1b7c2f0e9a40')
API_VERSION = 4   # 1st edition ended at 3

PASCAL = {'string': 'WideString', 'integer': 'Integer', 'boolean': 'WordBool', 'json': 'WideString',
          'strings': 'WideString', 'file': 'WideString', 'line': 'Integer', 'column': 'Integer'}
SCHEMA = {'string': {'type': 'string'}, 'integer': {'type': 'integer'}, 'boolean': {'type': 'boolean'},
          'json': {}, 'strings': {'type': 'array', 'items': {'type': 'string'}},
          'file': {'type': 'string', 'description': "a path; '' : the one in front"},
          'line': {'type': 'integer', 'minimum': 1}, 'column': {'type': 'integer', 'minimum': 1}}


def load():
    files = sorted(API.glob('*.json'))
    callbacks, services, problems = [], [], []
    for path in files:
        if path.name == EXEMPT.name:
            continue
        data = json.loads(path.read_text(encoding='utf-8'))
        for item in data.get('callbacks', []):
            item['file'] = path.name
            callbacks.append(item)
        for item in data.get('services', []):
            item['file'] = path.name
            services.append(item)
    return callbacks, services, problems


RESERVED = set('''and array as asm begin case class const constructor destructor div do downto else end except exports
file finalization finally for function goto if implementation in inherited initialization inline interface is label
library mod nil not object of on operator or out packed procedure program property raise record repeat resourcestring
set shl shr string then threadvar to try type unit until uses var while with xor
exit halt break continue'''.split())   # and System's routines a method must not hide


def check(callbacks, services):
    problems = []
    for item in callbacks + services:
        for method in item['methods']:
            for name in [method['name']] + ['A' + pascal_name(a['name']) for a in method.get('args', [])]:
                if name.lower() in RESERVED:
                    problems.append(f'{item["file"]}: {item["name"]}.{method["name"]}: {name} is a reserved word')
    known_types = set(PASCAL) | {c['name'] for c in callbacks}
    names, commands, events = set(), {}, {}
    for service in services:
        if service['name'] in names:
            problems.append(f'{service["file"]}: service {service["name"]} twice')
        names.add(service['name'])
        for key in ('en', 'ko'):
            if not service.get('doc', {}).get(key):
                problems.append(f'{service["file"]}: {service["name"]} has no {key} doc')
        seen = set()
        for method in service['methods']:
            where = f'{service["file"]}: {service["name"]}.{method["name"]}'
            if method['name'] in seen:
                problems.append(where + ' twice')
            seen.add(method['name'])
            for key in ('en', 'ko'):
                if not method.get('doc', {}).get(key):
                    problems.append(f'{where} has no {key} doc')
            for arg in method.get('args', []):
                if arg['type'] not in known_types:
                    problems.append(f'{where}: type {arg["type"]} of {arg["name"]} unknown')
                if arg['type'] not in PASCAL and 'command' in method:
                    problems.append(f'{where}: an interface argument ({arg["name"]}) cannot be outside')
            result = method.get('result', {}).get('type')
            if result and result not in known_types:
                problems.append(f'{where}: result type {result} unknown')
            command = method.get('command')
            if command:
                if command in commands:
                    problems.append(f'{where}: command {command} also {commands[command]}')
                commands[command] = where
            elif not method.get('inside'):
                problems.append(f'{where}: no command (outside id) and not marked inside')
        for event in service.get('events', []):
            if event['name'] in events:
                problems.append(f'{service["file"]}: event {event["name"]} twice')
            events[event['name']] = service['name']
    return problems


def pascal_name(name):
    return name[:1].upper() + name[1:]


def param_list(args):
    """(const AId, ATitle: WideString; const AHandler: ICommandHandler): neighbours of a type together"""
    if not args:
        return []
    groups = []
    for arg in args:
        type_ = PASCAL.get(arg['type'], arg['type'])
        name = 'A' + pascal_name(arg['name'])
        if groups and groups[-1][1] == type_:
            groups[-1][0].append(name)
        else:
            groups.append(([name], type_))
    return [f'const {", ".join(names)}: {type_}' for names, type_ in groups]


def signature(method, indent=''):
    """one line, or wrapped at 120 columns (the next lines indented two more)"""
    parts = param_list(method.get('args', []))
    result = method.get('result', {}).get('type')
    kind = 'function' if result else 'procedure'
    tail = (f': {PASCAL.get(result, result)}' if result else '') + '; safecall;'
    head = f'{kind} {method["name"]}'
    line = head + (f'({"; ".join(parts)})' if parts else '') + tail
    if len(indent + line) <= 120 or len(parts) < 2:
        return line
    lines, current = [], head + '('
    for index, part in enumerate(parts):
        piece = part + (')' + tail if index == len(parts) - 1 else ';')
        if len(indent + current + piece) > 120 and current.strip() not in ('', head + '('):
            lines.append(current.rstrip())
            current = '  ' + piece + ' '
        else:
            current += piece + ' '
    lines.append(current.rstrip())
    return ('\n' + indent).join(lines)


def guid(name, methods):
    text = name + '|' + '|'.join(signature(m) for m in methods)
    return '{' + str(uuid.uuid5(NAMESPACE, text)).upper() + '}'


def comment(doc, indent):
    words = doc['en'].split()
    lines, line = [], ''
    for word in words:
        if line and len(indent + '{ ' + line + ' ' + word) > 116:
            lines.append(line)
            line = word
        else:
            line = (line + ' ' + word).strip()
    lines.append(line)
    if len(lines) == 1:
        return [f'{indent}{{ {lines[0]} }}']
    return [f'{indent}{{ {lines[0]}'] + [f'{indent}  {text}' for text in lines[1:-1]] + [f'{indent}  {lines[-1]} }}']


def interface(name, doc, methods):
    out = comment(doc, '  ') if doc else []
    out += [f'  {name} = interface', f"    ['{guid(name, methods)}']"]
    for index, method in enumerate(methods):
        if index and (method.get('doc') or methods[index - 1].get('doc')):
            out.append('')
        if method.get('doc'):
            out += comment(method['doc'], '    ')
        out.append('    ' + signature(method, '    '))
    out.append('  end;')
    return out


def pascal_unit(callbacks, services):
    out = ['unit Ide.ToolsApi;', '', "(* Generated by source\\ToolsAPI\\gen-tools-api.py from api\\*.json: change those and run it. *)",
           '', 'interface', '', 'type']
    for callback in callbacks:
        out += interface(callback['name'], callback.get('doc'), callback['methods']) + ['']
    for service in services:
        out += interface(f'I{service["name"]}Services', service['doc'], service['methods']) + ['']
    root = [{'name': 'Version', 'doc': {'en': 'IdeApiVersion of the IDE.'}, 'result': {'type': 'integer'}},
            {'name': 'Language', 'doc': {'en': "The screen's language: 'ko', 'en'."}, 'result': {'type': 'string'}}]
    root += [{'name': s.get('accessor', s['name'] + 's'), 'result': {'type': f'I{s["name"]}Services'}} for s in services]
    out += interface('IIdeServices', {'en': 'What the IDE hands a plugin: every service.'}, root) + ['']
    out += ['  TIdePluginRegister = procedure(const AServices: IIdeServices); stdcall;',
            '  TIdePluginUnregister = procedure; stdcall;', '', 'const',
            '  { a plugin built for another version is not loaded }',
            f'  IdeApiVersion = {API_VERSION};', "  IdePluginRegisterName = 'IdePluginRegister';",
            "  IdePluginUnregisterName = 'IdePluginUnregister';", '', 'implementation', '', 'end.', '']
    return '\r\n'.join(out)


def schema_of(args):
    properties, required = {}, []
    for arg in args:
        entry = dict(SCHEMA[arg['type']])
        if arg.get('doc'):
            entry['description'] = arg['doc'].get('en', '')
        properties[arg['name']] = entry
        if not arg.get('optional') and arg['type'] != 'file':
            required.append(arg['name'])
    schema = {'type': 'object', 'properties': properties}
    if required:
        schema['required'] = required
    return schema


def outside(services):
    commands = []
    for service in services:
        for method in service['methods']:
            if 'command' not in method:
                continue
            commands.append({'id': method['command'], 'service': service['name'], 'method': method['name'],
                             'stage': service.get('stage'), 'job': bool(method.get('job')),
                             'doc': method['doc'], 'schema': schema_of(method.get('args', [])),
                             'result': method.get('result', {}).get('type')})
    return commands


def mcp_tools(commands):
    return [{'name': c['id'].replace('.', '_'), 'description': c['doc']['en'] + (' (long work: waits for the job)' if c['job'] else ''),
             'inputSchema': c['schema']} for c in commands]


def all_events(services):
    return [{'name': e['name'], 'service': s['name'], 'doc': e.get('doc', {}), 'args': e.get('args', [])}
            for s in services for e in s.get('events', [])]


def menu_commands():
    """the main menu's commands (leaves) by top menu, from gen-ide-menus.py's table"""
    spec = {}
    exec(compile(MENUS.read_text(encoding='utf-8-sig').split('\ndef main', 1)[0], str(MENUS), 'exec'), spec)
    entries = spec['parse']()
    by_menu, top = {}, ''
    for index, (level, command_id, *_rest) in enumerate(entries):
        if command_id == '-':
            continue
        if level == 0:
            top = command_id
            continue
        has_children = index + 1 < len(entries) and entries[index + 1][0] > level
        if not has_children:
            by_menu.setdefault(top, []).append(command_id)
    return by_menu


def coverage(commands):
    exempt = json.loads(EXEMPT.read_text(encoding='utf-8')) if EXEMPT.exists() else {}
    covered = {c['id'] for c in commands}
    lines, total, done = [], 0, 0
    for menu, ids in menu_commands().items():
        hits = [i for i in ids if i in covered or i in exempt]
        total += len(ids)
        done += len(hits)
        lines.append(f'{menu:10} {len(hits):4}/{len(ids):<4} {100 * len(hits) // max(1, len(ids)):3}%')
    # defined, not done: which of these the IDE carries out is the self-test's to say (the commands it registers
    # with a handler of the service's)
    lines.insert(0, f'main menu  {done:4}/{total:<4} {100 * done // max(1, total):3}%  defined in api/*.json (target 90%)')
    missing = [i for ids in menu_commands().values() for i in ids if i not in covered and i not in exempt]
    return '\n'.join(lines) + '\n\nnot covered:\n' + '\n'.join('  ' + m for m in missing) + '\n'


def readme(services, commands, events):
    out = ['# IDE 개방 API (ToolsAPI 2판) / IDE open API', '',
           f'Generated from `source\\ToolsAPI\\api\\*.json` by `gen-tools-api.py`. IdeApiVersion {API_VERSION}.', '']
    for service in services:
        out += [f'## I{service["name"]}Services', '', service['doc']['ko'], '', service['doc']['en'], '',
                '| 메서드 | 명령 | 설명 |', '|---|---|---|']
        for method in service['methods']:
            out.append(f'| `{method["name"]}` | `{method.get("command", "(안쪽만)")}` | {method["doc"]["ko"]} |')
        if service.get('events'):
            out += ['', '| 알림 | 설명 |', '|---|---|']
            out += [f'| `{e["name"]}` | {e.get("doc", {}).get("ko", "")} |' for e in service['events']]
        out.append('')
    return '\n'.join(out)


def main():
    callbacks, services, _ = load()
    problems = check(callbacks, services)
    commands = outside(services)
    events = all_events(services)
    report = coverage(commands)
    for problem in problems:
        print('LUMI3001', problem)
    print(report.split('\n', 1)[0])
    if problems:
        sys.exit(1)
    if '--check' in sys.argv:
        return
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    out = Path(args[0]) if args else Path(__file__).resolve().parents[2] / 'out' / 'toolsapi'
    out.mkdir(parents=True, exist_ok=True)
    (out / 'Ide.ToolsApi.pas').write_bytes(b'\xef\xbb\xbf' + pascal_unit(callbacks, services).encode('utf-8'))
    (out / 'commands.json').write_text(json.dumps(commands, ensure_ascii=False, indent=1), encoding='utf-8')
    (out / 'mcp-tools.json').write_text(json.dumps(mcp_tools(commands), ensure_ascii=False, indent=1), encoding='utf-8')
    (out / 'events.json').write_text(json.dumps(events, ensure_ascii=False, indent=1), encoding='utf-8')
    (out / 'README.md').write_text(readme(services, commands, events), encoding='utf-8')
    (out / 'coverage.txt').write_text(report, encoding='utf-8')
    print(f'{out}: {len(services)} services, {len(commands)} commands, {len(events)} events')


if __name__ == '__main__':
    main()
