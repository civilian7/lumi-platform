# Lay out what the installer carries: out\installer\stage\
#
#   bin\        the IDE, lumi, the language server, the debugger, the packages and native libraries, the data
#   lib\win64   compiled platform units (applications are built against these, never the sources)
#   redist\win64 the run-time and design-time packages
#   toolchain\  the compiler (MoonCompiler's toolchain) with the units it links
#   samples\    the samples as committed (not the working copy: nothing half-edited goes out)
#   docs\       licenses; the README files and LICENSE sit at the top
#
#   .\tools\installer\stage.ps1 [-Out <folder>] [-Toolchain <MoonCompiler toolchain dir>]
param(
  [string]$Out,
  [string]$Toolchain
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path (Split-Path $PSScriptRoot)
if (-not $Out) { $Out = Join-Path $Root 'out\installer\stage' }
if (-not $Toolchain) {
  $Toolchain = if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { Join-Path (Split-Path $Root) 'MoonCompiler\toolchain' }
}
foreach ($Needed in @('bin\lumiStudio.exe', 'bin\lumi.exe', 'lib\win64', 'redist\win64')) {
  if (-not (Test-Path (Join-Path $Root $Needed))) { throw "missing ${Needed}: build first (build-tools.ps1, build-studio.ps1)" }
}
if (-not (Test-Path (Join-Path $Toolchain 'bin\x86_64-win64\fpc.exe'))) { throw "no toolchain at $Toolchain" }

if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
New-Item -ItemType Directory $Out | Out-Null

function Copy-Tree([string]$From, [string]$To, [string[]]$ExcludeFiles = @(), [string[]]$ExcludeDirs = @()) {
  $Arguments = @($From, $To, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:1', '/W:1')
  if ($ExcludeFiles) { $Arguments += '/XF'; $Arguments += $ExcludeFiles }
  if ($ExcludeDirs) { $Arguments += '/XD'; $Arguments += $ExcludeDirs }
  & robocopy @Arguments | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed (${LASTEXITCODE}): ${From}" }
}

# debug symbols stay out: they are as big as the programs
Copy-Tree (Join-Path $Root 'bin') (Join-Path $Out 'bin') @('*.dbg', '*.pdb')
Copy-Tree (Join-Path $Root 'lib\win64') (Join-Path $Out 'lib\win64') @('*.dbg') @('studio')
Copy-Tree (Join-Path $Root 'redist\win64') (Join-Path $Out 'redist\win64') @('*.dbg')

# the compiler: its programs, messages, runtime objects and the units it links; not its IDE, docs or examples
foreach ($Part in @('bin', 'msg', 'runtime', 'share', 'units', 'units-release')) {
  if (Test-Path (Join-Path $Toolchain $Part)) { Copy-Tree (Join-Path $Toolchain $Part) (Join-Path $Out "toolchain\$Part") }
}
foreach ($File in @('profile.txt')) {
  if (Test-Path (Join-Path $Toolchain $File)) { Copy-Item (Join-Path $Toolchain $File) (Join-Path $Out "toolchain\$File") }
}

# what is committed, from git: the samples a user opens first, the license texts, the README files
$Archive = Join-Path $Out '_git.tar'
& git -C $Root archive --format=tar -o $Archive HEAD samples/notepad samples/customers samples/customers-server samples/datamodule samples/mcp samples/plugins docs/licenses docs/open-source-licenses.md docs/open-source-licenses.en.md README.md README.ko.md LICENSE platform.cfg
if ($LASTEXITCODE -ne 0) { throw 'git archive failed' }
& "$env:SystemRoot\System32\tar.exe" -xf $Archive -C $Out
Remove-Item $Archive

$Size = (Get-ChildItem $Out -Recurse -File | Measure-Object Length -Sum).Sum
'staged {0:N0} MB in {1}' -f ($Size / 1MB), $Out
