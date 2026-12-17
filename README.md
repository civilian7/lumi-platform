# lumi platform

**English** | [한국어](README.ko.md)

A platform for Windows business applications, and its IDE, **lumiStudio**. A screen is a declarative form file plus code in Delphi-compatible Pascal. Data comes from REST services or databases through data components. Everything can be driven from the command line, by people and by AI agents alike.

Version 0.3.0 · Windows 10 or later, x64 · [MIT license](LICENSE)

![lumiStudio: the form designer](docs/images/lumistudio-designer.png)

![lumiStudio: the code editor](docs/images/lumistudio-code.png)

## What is in it

- **lumiStudio**, the IDE: code editor with an incremental parser and language server, form designer, object inspector, project and package manager, debugger, Git panel, API client, and an MCP server that exposes the IDE's commands to AI tools. Menus, messages and the UI are available in Korean and English.
- **`lumi`**, the command line tool: build, check, run and test projects, rebuild the platform packages, and call IDE commands.
- **The component library** (`Vcl.*`): windowless, Direct2D-drawn controls with Windows-standard keyboard and mouse behavior, CSS styling with light and dark themes, UI Automation on every control, data-aware controls, charts, grids, reports and more.
- **Runtime packages** (`.fpl`) that applications load, or that are linked in statically when a project is built without packages.
- **Samples** in `samples/`, among them a Notepad clone built from a form and actions.

## Install

Download `lumi-setup-<version>.exe` from the [Releases](https://github.com/civilian7/lumi-platform/releases) page and run it. It installs for the current user without administrator rights (the dialog also offers all users), with the compiler, the platform library and the samples included, and can add `lumi` to the PATH. Later versions are offered by lumiStudio itself: Help > Check for Updates, and once a day at startup (Tools > Options > IDE Environment turns that off).

To build from source instead, read on.

## Getting started

You need the [MoonCompiler](https://github.com/civilian7/MoonCompiler) toolchain, a Delphi-compatible Pascal compiler based on Free Pascal. By default the build looks for it in `..\MoonCompiler\toolchain`; set `LUMI_TOOLCHAIN` to use another place.

```text
.\build-tools.ps1                 builds lumi, the language server, the platform library and the design host
.\bin\lumi.exe lib                rebuilds the platform packages after you change the sources
.\build-studio.ps1                builds and starts lumiStudio
.\bin\lumi.exe run samples\notepad
python -I tests\run_tests.py      runs the regression suite
```

Run `lumi` without arguments for the list of commands. The reference for the command line, the build layout, packages, styles, the title bar, automation and application services is in [docs/platform-reference.md](docs/platform-reference.md).

## Documentation

- [Platform reference](docs/platform-reference.md)
- [Design notes](docs/design)
- [Known issues](docs/known-issues.md)
- [Open source licenses](docs/open-source-licenses.en.md)
- [Acknowledgements](docs/acknowledgements.en.md)

## License

The platform is released under the [MIT license](LICENSE). The units in `source/net` derive from Delphi-Cross-Socket and stay under LGPL-3.0; see [source/net/LICENSE.md](source/net/LICENSE.md). Third-party components and their licenses are listed in [docs/open-source-licenses.en.md](docs/open-source-licenses.en.md).
