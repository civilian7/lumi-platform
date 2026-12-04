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
$Out = Join-Path $Root 'out\tools'
New-Item -ItemType Directory -Force -Path $Out, (Join-Path $Root 'bin') | Out-Null

foreach ($tool in 'lumi', 'lumilsp', 'lumidbg') {
  $src = Join-Path $Root "tools\$tool\$tool.pas"
  $log = & (Join-Path $Bin 'ppcx64.exe') -n "@$(Join-Path $Bin 'moon-base.cfg')" "@$(Join-Path $Root 'platform.cfg')" `
    -B "-FU$Out" "-FE$(Join-Path $Root 'bin')" "-Fu$(Join-Path $Root 'tools\common')" $src 2>&1 | ForEach-Object { "$_" }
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
