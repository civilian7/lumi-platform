# Check every structure generated in source\rtl\win32 against the Windows SDK:
# SizeOf in Pascal (MoonCompiler, platform profile) must equal sizeof in C++
# (MSVC with the SDK headers). Structures the headers do not declare under
# that name (anonymous unions, documentation-only types) are skipped.
#
#   tests\win32\sizecheck.ps1 [-Toolchain <dir>]
#
# Prints SIZE_CHECK OK|FAIL compared=<n> skipped=<n>; exit code 0 = OK,
# 1 = mismatch, 2 = no MSVC/SDK found.

param(
  [string]$Toolchain = $(if ($env:LUMI_TOOLCHAIN) { $env:LUMI_TOOLCHAIN } else { Join-Path (Split-Path (Split-Path (Split-Path $PSScriptRoot))) 'MoonCompiler\toolchain' })
)

$ErrorActionPreference = 'Stop'
$Root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$Src = Join-Path $Root 'source\rtl\win32'
$Work = Join-Path $Root 'out\sizecheck'
Remove-Item $Work -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $Work | Out-Null

# --- MSVC and the SDK ---
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = if (Test-Path $vswhere) { & $vswhere -latest -products * -property installationPath } else { $null }
if (-not $vs) { $vs = Get-ChildItem "$env:ProgramFiles\Microsoft Visual Studio\*\*" -Directory -ErrorAction SilentlyContinue | Select-Object -Last 1 -ExpandProperty FullName }
$msvc = Get-ChildItem "$vs\VC\Tools\MSVC" -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1 -ExpandProperty FullName
$kit = "${env:ProgramFiles(x86)}\Windows Kits\10"
$kv = Get-ChildItem "$kit\Include" -Directory -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1 -ExpandProperty Name
if (-not $msvc -or -not $kv) { Write-Host 'SIZE_CHECK SKIP: MSVC or the Windows SDK not found'; exit 2 }
$env:INCLUDE = "$msvc\include;$kit\Include\$kv\ucrt;$kit\Include\$kv\um;$kit\Include\$kv\shared;$kit\Include\$kv\winrt"
$env:LIB = "$msvc\lib\x64;$kit\Lib\$kv\ucrt\x64;$kit\Lib\$kv\um\x64"
$cl = "$msvc\bin\Hostx64\x64\cl.exe"

# --- the structures ---
$items = foreach ($f in Get-ChildItem "$Src\Win32.*.pas") {
  Select-String -Path $f.FullName -Pattern '^  ([A-Za-z_]\w*) = record' | ForEach-Object {
    $n = $_.Matches[0].Groups[1].Value
    # nested anonymous types have no C name; renamed types (INPUT_) are checked under the C name
    if ($n -notmatch '_e__') { [pscustomobject]@{ Unit = $f.BaseName; Name = $n; C = $n.TrimEnd('_') } }
  }
}

# Structures whose C size is not the binding's, by C's own rules:
#   IMAGE_POLICY_METADATA, PACKEDEVENTINFO,  end in a C99 flexible array (x[]), which
#   EVENTSFORLOGFILE, MINIDUMP_STRING and    sizeof leaves out; Pascal declares one element
#   the MINIDUMP_*_LIST ones
#   userSTGMEDIUM, userFLAG_STGMEDIUM        RPC wire types with an unnamed struct member,
#                                            which C++ (this check compiles as C++) drops
#   XSTATE_CONFIGURATION                     the metadata is newer than SDK 10.0.26100's winnt.h
#                                            (its later fields: the SVE and SME union, Spare)
$knownDifferent = @('IMAGE_POLICY_METADATA', 'PACKEDEVENTINFO', 'EVENTSFORLOGFILE', 'MINIDUMP_STRING',
  'MINIDUMP_MEMORY_LIST', 'MINIDUMP_MEMORY64_LIST', 'MINIDUMP_MODULE_LIST', 'MINIDUMP_THREAD_LIST',
  'MINIDUMP_THREAD_EX_LIST', 'MINIDUMP_THREAD_NAME_LIST', 'userSTGMEDIUM', 'userFLAG_STGMEDIUM', 'XSTATE_CONFIGURATION')
$items = @($items | Where-Object { $knownDifferent -notcontains $_.C })

# --- Pascal sizes ---
$Bin = Join-Path $Toolchain 'bin\x86_64-win64'
$units = ($items.Unit | Sort-Object -Unique) -join ', '
# in procedures of 400 lines: one main block of thousands is too complex for the compiler
$lines = @($items | ForEach-Object { "  WriteLn('$($_.C) ', SizeOf($($_.Unit).$($_.Name)));" })
$pas = @('program pasizes;', '{$APPTYPE CONSOLE}', "uses $units;")
$parts = [math]::Ceiling($lines.Count / 400)
for ($i = 0; $i -lt $parts; $i++) {
  $pas += @("procedure Part$i;", 'begin') + $lines[($i * 400)..([math]::Min($lines.Count, ($i + 1) * 400) - 1)] + @('end;')
}
$pas += @('begin') + (0..($parts - 1) | ForEach-Object { "  Part$_;" }) + @('end.')
Set-Content "$Work\pasizes.pas" $pas
$log = & "$Bin\ppcx64.exe" -n "@$Root\lib\win64\base.cfg" "@$Root\platform.cfg" "-FU$Work" "-FE$Work" -vq "$Work\pasizes.pas" 2>&1 | ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0) { $log | Select-String 'Error|Fatal' | Select-Object -First 10; Write-Host 'SIZE_CHECK FAIL: Pascal side does not compile'; exit 1 }
$pasSize = @{}
& "$Work\pasizes.exe" | ForEach-Object { $a = $_ -split ' '; $pasSize[$a[0]] = [int]$a[1] }

# --- C++ sizes: drop the names the headers do not know, until it compiles ---
$hdr = @('#include <winsock2.h>', '#include <ws2tcpip.h>', '#include <windows.h>', '#include <shlobj.h>', '#include <shobjidl.h>', '#include <shlwapi.h>', '#include <propvarutil.h>', '#include <oledlg.h>', '#include <oleacc.h>', '#include <uiautomation.h>', '#include <imm.h>', '#include <winspool.h>', '#include <d3d11_4.h>', '#include <dcomp.h>', '#include <msxml6.h>', '#include <dbghelp.h>', '#include <winioctl.h>', '#include <iphlpapi.h>', '#include <winnetwk.h>', '#include <icu.h>', '#include <powrprof.h>', '#include <msopc.h>', '#include <xpsobjectmodel_2.h>', '#include <structuredquery.h>', '#include <searchapi.h>', '#include <richedit.h>', '#include <tom.h>', '#include <ntsecapi.h>', '#include <wincrypt.h>', '#include <algorithm>', 'using std::min; using std::max;', '#include <gdiplus.h>', '#include <commctrl.h>', '#include <shellapi.h>', '#include <dwmapi.h>',
  '#include <d2d1_3.h>', '#include <d2d1effects_2.h>', '#include <dwrite_3.h>', '#include <wincodec.h>',
  '#include <dxgi1_6.h>', '#include <d3dcommon.h>', '#include <xpsprint.h>', '#include <documenttarget.h>',
  '#include <prntvpt.h>', '#include <stdio.h>', 'int main(void) {')
$live = [System.Collections.Generic.List[string]]::new()
$items | ForEach-Object { $live.Add($_.C) }
$skipped = 0
Push-Location $Work
try {
  for ($round = 1; $round -le 40; $round++) {   # cl reports 100 errors a run
    Set-Content "$Work\csizes.cpp" ($hdr + ($live | ForEach-Object { "  printf(""$_ %zu\n"", sizeof($_));" }) + @('  return 0; }'))
    $out = & $cl /nologo /W0 /EHsc csizes.cpp /Fe:csizes.exe 2>&1 | ForEach-Object { "$_" }
    $bad = $out | Select-String 'csizes\.cpp\((\d+)\).*error' | ForEach-Object { [int]$_.Matches[0].Groups[1].Value } | Sort-Object -Unique
    if (-not $bad) { break }
    $drop = @($bad | ForEach-Object { $_ - $hdr.Count - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $live.Count } | ForEach-Object { $live[$_] })
    if ($drop.Count -eq 0) { $out | Select-String ' error ' | Select-Object -First 5; Write-Host 'SIZE_CHECK FAIL: C++ side does not compile'; exit 1 }
    foreach ($d in $drop) { [void]$live.Remove($d) }
    $skipped += $drop.Count
  }
} finally { Pop-Location }
$fails = 0
& "$Work\csizes.exe" | ForEach-Object {
  $a = $_ -split ' '
  if ($pasSize[$a[0]] -ne [int]$a[1]) { $fails++; Write-Host "size differs: $($a[0]) Pascal=$($pasSize[$a[0]]) C=$($a[1])" }
}
$state = if ($fails -eq 0) { 'OK' } else { 'FAIL' }
Write-Host "SIZE_CHECK $state compared=$($live.Count) skipped=$skipped failures=$fails"
if ($fails -ne 0) { exit 1 }
exit 0
