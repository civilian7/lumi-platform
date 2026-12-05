# Example IDE plugins

Each is a library on `Ide.ToolsApi` (source\ToolsAPI, generated from source\ide\api\*.json); its first comment says
what it shows.

| Plugin | What it adds |
| --- | --- |
| `TodoPanel` | a docked panel of the TODO comments in the file in front, an editor context menu item, a notifier |
| `WordCheck` | a diagnostics provider for .md and .txt, its page in Tools > Options and the setting it keeps |
| `ClassWizard` | a new item wizard (File > New > Other), a help topic, a line in Help > About |

Build one (from the platform folder):

    fpc @platform.cfg -Fusource\vcl -Fusource\ToolsAPI -FEout\plugins samples\plugins\TodoPanel\TodoPanel.pas

Load it with the command `plugin.load {"path": "...\TodoPanel.dll"}` (the command server, MCP's `call` tool), or
put the DLL in bin\plugins. `tests\ide\api_examples.py` builds and loads all three.

An agent's side of the API is in `samples\mcp\open_fix_build_debug.py`: open a project, fix what stops the build,
build it, debug it - MCP's messages only.
