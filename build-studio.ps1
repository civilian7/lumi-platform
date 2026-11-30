param(
  # the program to build: lumiStudio by default, or an SC pilot (tests\sc\PilotDemo*.dpr)
  [string]$Program,
  # where the units and the program go (lumiStudio: lib\win64\studio, then bin\lumiStudio.exe)
  [string]$Out
)
# Build lumiStudio (codename seoul) - or another program on the SC components - statically:
# the compiler profile source\vclcompat\vclcompat.cfg (the Vcl.* aliases), the platform's sources
# (source\ui, data, rtl, ToolsAPI), the compatibility layer and the SC packages (source\sc).
# A program built into bin gets its run-time data next to it: data\lang (SC's text merged from
# source\sc\lang, the IDE's own from source\ide\data\lang) and Highlighters.
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Toolchain = if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { 'E:\ide\MoonCompiler\toolchain' }
$Fpc = Join-Path $Toolchain 'bin\x86_64-win64\fpc.exe'
$Studio = -not $Program
if ($Studio) { $Program = Join-Path $Root 'source\ide\lumiStudio.dpr' }
if (-not $Out) { $Out = if ($Studio) { Join-Path $Root 'lib\win64\studio' } else { Join-Path $env:TEMP ('studio-' + [IO.Path]::GetFileNameWithoutExtension($Program)) } }

$roots = @('vclcompat', 'net', 'ui', 'data', 'rtl', 'ToolsAPI', 'design', 'idectrls', 'insight', 'ide') | ForEach-Object { Join-Path $Root "source\$_" }
$roots += Get-ChildItem (Join-Path $Root 'source\sc') -Directory | Where-Object { $_.Name -notin 'lang' } | ForEach-Object FullName
$dirs = foreach ($r in $roots) {
  $r
  Get-ChildItem $r -Recurse -Directory | Where-Object { $_.FullName -notmatch '\\(Highlighters|res|lang|data|tools)(\\|$)' } | ForEach-Object FullName
}
# a fresh folder each time: an old ppu of the pinned memory manager crashes the compiler
if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
New-Item -ItemType Directory -Force $Out | Out-Null
$paths = $dirs | ForEach-Object { "-Fu$_"; "-Fi$_" }
$profile = Get-Content (Join-Path $Root 'source\vclcompat\vclcompat.cfg') | Where-Object { $_ -and -not $_.StartsWith('#') }
$log = & $Fpc @profile @paths "-Fi$(Join-Path $Root 'source')" "-FU$Out" "-FE$Out" $Program 2>&1 | ForEach-Object { "$_" }
$errors = $log | Select-String -Pattern '(Error|Fatal):' | Select-Object -First 30 | ForEach-Object { $_.Line }
$exe = Join-Path $Out ([IO.Path]::GetFileNameWithoutExtension($Program) + '.exe')
if (-not (Test-Path $exe) -or $errors) {
  $errors
  throw "$([IO.Path]::GetFileName($Program)) did not build"
}

# the run-time data beside a program: SC's text (lang\<code>.lang + lang\ui\<code>.lang), the IDE's,
# the editor's syntax definitions
function Install-RuntimeData([string]$Dir) {
  $langOut = Join-Path $Dir 'data\lang'
  New-Item -ItemType Directory -Force $langOut | Out-Null
  $scLang = Join-Path $Root 'source\sc\lang'
  foreach ($langFile in Get-ChildItem $scLang -Filter '*.lang') {
    $uiFile = Join-Path $scLang "ui\$($langFile.Name)"
    $merged = @(Get-Content $langFile.FullName -Encoding utf8) + $(if (Test-Path $uiFile) { Get-Content $uiFile -Encoding utf8 })
    [IO.File]::WriteAllLines((Join-Path $langOut $langFile.Name), [string[]]$merged, (New-Object Text.UTF8Encoding($false)))
  }
  Copy-Item (Join-Path $Root 'source\ide\data\lang\*') $langOut -Recurse -Force
  Copy-Item (Join-Path $Root 'source\ide\data\welcome.json') (Join-Path $Dir 'data\welcome.json') -Force
  Copy-Item (Join-Path $Root 'source\ide\data\templates.json') (Join-Path $Dir 'data\templates.json') -Force
  # the native libraries the SC packages load
  Copy-Item (Join-Path $Root 'third_party\win64\*.dll') $Dir -Force
  $highlighters = Join-Path $Dir 'Highlighters'
  if (-not (Test-Path $highlighters)) { Copy-Item (Join-Path $Root 'source\sc\TextEditor\Highlighters') $highlighters -Recurse }
}

if ($Studio) {
  $Bin = Join-Path $Root 'bin'
  New-Item -ItemType Directory -Force $Bin | Out-Null
  Copy-Item $exe (Join-Path $Bin 'lumiStudio.exe') -Force
  Install-RuntimeData $Bin
  "built: $(Join-Path $Bin 'lumiStudio.exe')"
} else {
  Install-RuntimeData $Out
  "built: $exe"
}
