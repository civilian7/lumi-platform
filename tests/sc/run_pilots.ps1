param([string[]]$Only, [switch]$KeepOutput)
# Build and run every SC pilot (tests\sc\PilotDemo*.dpr) and lumiStudio's self-check unattended:
# each checks itself (exit code, FAIL lines) and paints its window into a bitmap; a blank bitmap
# (one color) also fails - a pilot can pass its own checks while nothing is drawn. One line per
# program and a summary; exit code 1 when any fails.
$Root = Split-Path (Split-Path $PSScriptRoot)
$shellDll = 'E:\SmartWorks\LIB\dll\sc_shell.dll'
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace PilotImports -Name Native -MemberDefinition @"
[DllImport("kernel32", CharSet=CharSet.Unicode)] public static extern IntPtr LoadLibraryW(string name);
[DllImport("kernel32", CharSet=CharSet.Ansi)] public static extern IntPtr GetProcAddress(IntPtr module, string name);
"@
$toolchain = if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { 'E:\ide\MoonCompiler\toolchain' }
$objdump = (Get-ChildItem (Join-Path $toolchain 'bin') -Recurse -Filter '*objdump*.exe' | Select-Object -First 1).FullName
# the imports of an executable that do not resolve on this machine (DLL!function)
function Test-Imports([string]$Exe) {
  $dll = $null; $module = [IntPtr]::Zero
  foreach ($line in (& $objdump -p $Exe 2>$null)) {
    if ($line -match 'DLL Name:\s*(\S+)') { $dll = $Matches[1]; $module = [PilotImports.Native]::LoadLibraryW($dll); continue }
    if ($dll -and $line -match '^\s+[0-9a-f]+\s+[0-9a-f]+\s+(\w+)\s*$') {
      if ($module -eq [IntPtr]::Zero -or [PilotImports.Native]::GetProcAddress($module, $Matches[1]) -eq [IntPtr]::Zero) { "$dll!$($Matches[1])" }
    }
  }
}
$pilots = @(Get-ChildItem $PSScriptRoot -Filter '*.dpr' | Sort-Object Name) + @(Get-Item (Join-Path $Root 'source\ide\lumiStudio.dpr'))
if ($Only) { $pilots = $pilots | Where-Object { $Only -contains $_.BaseName } }
# the IDE's self-check makes projects in %TEMP%\sc-ide-*: the last run's go
Get-ChildItem $env:TEMP -Directory -Filter 'sc-ide-*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
$failed = 0
foreach ($pilot in $pilots) {
  # only the latest run's output stays (a kept or failed one): the older ones go first
  Get-ChildItem $env:TEMP -Directory -Filter "pilots-$($pilot.BaseName)-*" -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
  # a fresh folder each time: an old ppu of the pinned memory manager crashes the compiler
  $out = Join-Path $env:TEMP "pilots-$($pilot.BaseName)-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
  $build = try { & (Join-Path $Root 'build-studio.ps1') -Program $pilot.FullName -Out $out 2>&1 } catch { "$_" }
  $exe = Join-Path $out "$($pilot.BaseName).exe"
  if (-not (Test-Path $exe)) {
    "FAIL $($pilot.BaseName): build - $(($build | Select-Object -First 2) -join ' | ')"
    $failed++
    continue
  }
  # every import resolves (a declaration naming the wrong DLL fails only at start: 0xC0000139)
  $missing = @(Test-Imports $exe)
  if ($missing) {
    "FAIL $($pilot.BaseName): unresolved imports - $($missing -join ', ')"
    $failed++
    continue
  }
  if (Test-Path $shellDll) { Copy-Item $shellDll $out }
  $bitmap = Join-Path $out 'screen.bmp'
  $gui = (Get-Content $pilot.FullName -Raw) -match '\{\$APPTYPE GUI\}'
  if ($gui) {
    # a GUI pilot writes its checks to <bitmap>.txt
    $process = Start-Process $exe -ArgumentList $bitmap -Wait -PassThru
    $report = Get-Content "$bitmap.txt" -Encoding utf8 -ErrorAction SilentlyContinue
  } else {
    $process = Start-Process $exe -ArgumentList $bitmap -NoNewWindow -Wait -PassThru `
      -RedirectStandardOutput (Join-Path $out 'out.txt') -RedirectStandardError (Join-Path $out 'err.txt')
    $report = Get-Content (Join-Path $out 'out.txt') -Encoding utf8 -ErrorAction SilentlyContinue
  }
  $checkFailures = @($report | Where-Object { $_ -match '^FAIL' })
  $colors = 0
  if (Test-Path $bitmap) {
    $image = [Drawing.Bitmap]::FromFile($bitmap)
    $seen = @{}
    for ($y = 0; $y -lt $image.Height; $y += 5) { for ($x = 0; $x -lt $image.Width; $x += 5) { $seen[$image.GetPixel($x, $y).ToArgb()] = 1 } }
    $image.Dispose()
    $colors = $seen.Count
  }
  # a console check program draws nothing: its lines decide
  $drawn = ($colors -gt 1) -or (-not $gui -and -not (Test-Path $bitmap) -and @($report).Count -gt 0)
  $ok = ($process.ExitCode -eq 0) -and ($checkFailures.Count -eq 0) -and $drawn
  $state = if ($ok) { 'ok  ' } else { $failed++; 'FAIL' }
  "$state $($pilot.BaseName): exit=$($process.ExitCode) checks=$(@($report).Count - $checkFailures.Count)/$(@($report).Count) colors=$colors$(if ($checkFailures) { ' - ' + ($checkFailures -join ' | ') })"
  if (-not $KeepOutput -and $ok) { Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue }
}
"PILOTS $(if ($failed) { 'FAIL' } else { 'OK' }) count=$(@($pilots).Count) failures=$failed"
if ($failed) { exit 1 }
