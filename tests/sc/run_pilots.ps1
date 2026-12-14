param([string[]]$Only, [switch]$KeepOutput)
# Build and run every SC pilot (tests\sc\PilotDemo*.fpr) and lumiStudio's self-check unattended:
# each checks itself (exit code, FAIL lines) and paints its window into a bitmap; a blank bitmap
# (one color) also fails - a pilot can pass its own checks while nothing is drawn. One line per
# program and a summary; exit code 1 when any fails.
$Root = Split-Path (Split-Path $PSScriptRoot)
$shellDll = Join-Path $Root 'third_party\win64\lumishell.dll'
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace PilotImports -Name Native -MemberDefinition @"
[DllImport("kernel32", CharSet=CharSet.Unicode)] public static extern IntPtr LoadLibraryExW(string name, IntPtr file, uint flags);
[DllImport("kernel32", CharSet=CharSet.Ansi)] public static extern IntPtr GetProcAddress(IntPtr module, string name);
[DllImport("kernel32", CharSet=CharSet.Unicode)] public static extern bool SetDllDirectoryW(string path);
"@
$toolchain = if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { Join-Path (Split-Path $Root) 'MoonCompiler\toolchain' }
$objdump = (Get-ChildItem (Join-Path $toolchain 'bin') -Recurse -Filter '*objdump*.exe' | Select-Object -First 1).FullName
# the imports of an executable that do not resolve on this machine (DLL!function)
# a module the program loads: beside it, else in bin (this process searches neither: .NET sets the default
# DLL directories), else the system's
function Find-Module([string]$Name, [string]$Dir) {
  foreach ($d in $Dir, (Join-Path $Root 'bin')) { $f = Join-Path $d $Name; if (Test-Path $f) { return $f } }
  $Name
}
function Test-Imports([string]$Exe) {
  $dll = $null; $module = [IntPtr]::Zero
  # a program's own packages sit beside it, the platform's in bin (on the path); loaded only for their
  # export tables (DONT_RESOLVE_DLL_REFERENCES): a package's initialization does not run in this process
  [void][PilotImports.Native]::SetDllDirectoryW((Split-Path $Exe))
  foreach ($line in (& $objdump -p $Exe 2>$null)) {
    if ($line -match 'DLL Name:\s*(\S+)') { $dll = $Matches[1]; $module = [PilotImports.Native]::LoadLibraryExW((Find-Module $dll (Split-Path $Exe)), [IntPtr]::Zero, 1); continue }
    if ($dll -and $line -match '^\s+[0-9a-f]+\s+[0-9a-f]+\s+(\S+)\s*$') {
      if ($module -eq [IntPtr]::Zero -or [PilotImports.Native]::GetProcAddress($module, $Matches[1]) -eq [IntPtr]::Zero) { "$dll!$($Matches[1])" }
    }
  }
}
$pilots = @(Get-ChildItem $PSScriptRoot -Filter '*.fpr' | Sort-Object Name) + @(Get-Item (Join-Path $Root 'source\ide\lumiStudio.fpr'))
if ($Only) { $pilots = $pilots | Where-Object { $Only -contains $_.BaseName } }
# every run's output (builds, the IDE self-check's projects) in the project's out\pilots, not %TEMP%
$PilotsOut = Join-Path $Root 'out\pilots'
New-Item -ItemType Directory -Force $PilotsOut | Out-Null
# the programs run on bin's packages and native libraries (as lumi runs them): nothing is copied beside them
$env:PATH = (Join-Path $Root 'bin') + ';' + $env:PATH
$failed = 0
foreach ($pilot in $pilots) {
  # only the latest run's output stays (a kept or failed one): the older ones go first
  Get-ChildItem $PilotsOut -Directory -Filter "$($pilot.BaseName)-*" -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
  # a fresh folder each time: an old ppu of the pinned memory manager crashes the compiler
  $out = Join-Path $PilotsOut "$($pilot.BaseName)-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
  # lumiStudio on its run-time packages, as it ships; the pilots statically
  $onPackages = $pilot.BaseName -eq 'lumiStudio'
  $build = try { & (Join-Path $Root 'build-studio.ps1') -Program $pilot.FullName -Out $out -Packages:$onPackages 2>&1 } catch { "$_" }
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
  # SC's shell library (not in third_party): into bin with the others, once
  if ((Test-Path $shellDll) -and -not (Test-Path (Join-Path $Root 'bin\lumishell.dll'))) { Copy-Item $shellDll (Join-Path $Root 'bin') }
  $bitmap = Join-Path $out 'screen.bmp'
  # the IDE finds the platform's sources beside the lumi.exe it names (LUMI): the copy run from here sits in out\, where
  # ..\source is none - Ctrl-click on a platform class found nothing there
  $env:LUMI = Join-Path $Root 'bin\lumi.exe'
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
