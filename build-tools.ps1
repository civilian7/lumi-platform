# Build the platform tools (bin\lumi.exe, bin\lumilsp.exe, bin\lumidbg.exe) from source with the
# platform compiler profile, then the platform library (bin\lumi lib):
# lib\win64 (units, package symbols) and redist\win64 (packages).
#
#   .\build-tools.ps1 [-Toolchain <MoonCompiler toolchain dir>]

param(
  [string]$Toolchain = $(if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { 'E:\ide\MoonCompiler\toolchain' })
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Bin = Join-Path $Toolchain 'bin\x86_64-win64'
$Units = Join-Path $Toolchain 'units\x86_64-win64'
$Out = Join-Path $Root 'out\tools'
New-Item -ItemType Directory -Force -Path $Out, (Join-Path $Root 'bin') | Out-Null

# The tools run on the platform's RTL, not the toolchain's: before there is a lumi to build it (lumi lib), the
# RTL is built here from the same inputs - System and the native objects from the toolchain (the compiler's
# contract), the units of tools\rtlimport\units.txt under the platform's names, the Win32.* bindings and
# Winapi.* - with source\rtl\fpc\fpc.cfg, into out\tools\rtl. lumi lib builds the same into lib\win64.
$Base = Join-Path $Out 'base'
$Rtl = Join-Path $Out 'rtl'
Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $Rtl
New-Item -ItemType Directory -Force -Path $Base, $Rtl | Out-Null
foreach ($unit in 'system', 'objpas', 'sysinit', 'sysdelay', 'fpintres') {
  foreach ($file in "$unit.ppu", "$unit.o", "libimp$unit.a") {
    $from = Join-Path $Units "rtl\$file"
    if (Test-Path $from) { Copy-Item $from $Base -Force }
  }
}
Copy-Item (Join-Path $Units 'rtl\moonzlib_*.o'), (Join-Path $Units 'libpcre\libmoonpcre*.a') $Base -Force
$names = @()
foreach ($line in Get-Content (Join-Path $Root 'tools\rtlimport\units.txt')) {
  if ($line.Trim() -eq '' -or $line.StartsWith('#')) { continue }
  $columns = $line.Split("`t")
  $names += $(if ($columns.Count -gt 2) { $columns[2].Trim() } else { $columns[0].Trim() })
}
$names += Get-Content (Join-Path $Root 'source\rtl\win32\units.txt') | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() }
$names += Get-ChildItem (Join-Path $Root 'source\rtl\winapi\*.pas') | ForEach-Object { $_.BaseName }
$driver = Join-Path $Rtl 'toolsrtl_all.pas'
Set-Content $driver -Encoding UTF8 -Value ("unit toolsrtl_all;`n`ninterface`n`nuses`n  " + ($names -join ",`n  ") +
  ";`n`nimplementation`n`nend.")
$fpc = Join-Path $Root 'source\rtl\fpc'
# LUMI_TOOLS: no memory leak report in the tools (source\rtl\fpc\rtl\win\sharedtypes.pp)
$rtlArgs = @('-n', "@$(Join-Path $fpc 'fpc.cfg')", "-Fu$Base", "-Fo$Base", "-Fl$Base", '-FNWinapi', '-FNSystem.Win',
  '-FNSystem', '-FNData', '-dLUMI_TOOLS', "-FU$Rtl", "-FE$Rtl", '-vq')
foreach ($path in Get-Content (Join-Path $fpc 'paths.txt') | Where-Object { $_.Trim() }) {
  $rtlArgs += "-Fu$(Join-Path $fpc $path.Trim())", "-Fi$(Join-Path $fpc $path.Trim())"
}
$rtlArgs += "-Fu$(Join-Path $Root 'source\rtl\win32')", "-Fu$(Join-Path $Root 'source\rtl\winapi')", $driver
$log = & (Join-Path $Bin 'ppcx64.exe') @rtlArgs 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) {
  $log | Select-String 'Error|Fatal' | ForEach-Object { "  $_" }
  throw 'the RTL for the tools did not compile'
}
Write-Host '  [OK] RTL for the tools (out\tools\rtl)'

# the tools' configuration: the toolchain's moon-base.cfg (defines, the pinned memory manager) without its unit
# paths, on that RTL
$toolsCfg = Join-Path $Out 'tools.cfg'
$cfg = @('# build-tools: moon-base.cfg without its unit paths, on the platform''s RTL (out\tools\rtl)')
$cfg += Get-Content (Join-Path $Bin 'moon-base.cfg') | Where-Object { -not $_.Trim().StartsWith('-Fu') }
$cfg += "-Fu$Base", "-Fo$Base", "-Fl$Base", "-Fu$Rtl"
Set-Content $toolsCfg -Encoding ASCII -Value $cfg

foreach ($tool in 'lumi', 'lumilsp', 'lumidbg') {
  $src = Join-Path $Root "tools\$tool\$tool.pas"
  $log = & (Join-Path $Bin 'ppcx64.exe') -n "@$toolsCfg" "@$(Join-Path $Root 'platform.cfg')" `
    -B "-FU$Out" "-FE$(Join-Path $Root 'bin')" "-Fu$(Join-Path $Root 'tools\common')" `
    "-Fu$(Join-Path $Root 'source\net')" $src 2>&1 | ForEach-Object { "$_" }
  if ($LASTEXITCODE -ne 0) {
    $log | Select-String 'Error|Fatal' | ForEach-Object { "  $_" }
    throw "$tool did not compile"
  }
  Write-Host "  [OK] bin\$tool.exe"
}

& (Join-Path $Root 'bin\lumi.exe') lib
if ($LASTEXITCODE -ne 0) { throw 'platform library did not build' }

# The design host runs on the platform's packages, like an application, so it
# is built after the library and gets the run-time packages next to it.
$suffix = (Get-Content (Join-Path $Root 'lib\win64\package.suffix') -Raw).Trim()
$Lib = Join-Path $Root 'lib\win64'
$DesignOut = Join-Path $Out 'lumidesign'
New-Item -ItemType Directory -Force -Path $DesignOut | Out-Null
# on the platform's packages: the platform's compiler configuration (lumi lib's base.cfg: System from the
# toolchain, the RTL above it the platform's own)
$designArgs = @('-n', "@$(Join-Path $Lib 'base.cfg')", "@$(Join-Path $Root 'platform.cfg')",
  "@$(Join-Path $Lib 'packages.cfg')", "-Fi$(Join-Path $Root 'source')", "-Fu$Lib",
  '-FPrtlwin', '-FPrtl', '-FPui', '-FPdata', '-FPsc', '-FPcontrols', "-FU$DesignOut", "-FE$(Join-Path $Root 'bin')",
  (Join-Path $Root 'tools\lumidesign\lumidesign.pas'))
$log = & (Join-Path $Bin 'ppcx64.exe') @designArgs 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) {
  $log | Select-String 'Error|Fatal' | ForEach-Object { "  $_" }
  throw 'lumidesign did not compile'
}
# the packages it runs on (with their debug information) are in bin already: lumi lib puts them there
Write-Host '  [OK] bin\lumidesign.exe'
