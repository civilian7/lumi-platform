param([string]$Unit, [int]$Show = 25)
# Compile the platform's FPC units (or one of them, -Unit sysutils) as lumi lib does, into out\fpcprobe, and
# list the errors: the loop for changing them (tools\rtlimport).
$root = Split-Path (Split-Path $PSScriptRoot)
$out = Join-Path $root 'out\fpcprobe'
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out -Include *.ppu, *.o -Recurse -ErrorAction SilentlyContinue | Remove-Item -Force
$fpc = Join-Path $root 'source\rtl\fpc'
$tcu = 'E:\ide\MoonCompiler\toolchain\units\x86_64-win64'
if ($Unit) { $target = $Unit } else {
  $units = Get-Content (Join-Path $root 'tools\rtlimport\units.txt') | Where-Object { $_ -and -not $_.StartsWith('#') } | ForEach-Object { ($_ -split "`t")[0] }
  Set-Content (Join-Path $out 'fpcrtl_all.pas') "unit fpcrtl_all;`n`ninterface`n`nuses`n$(($units | ForEach-Object { "  $_" }) -join ",`n");`n`nimplementation`n`nend." -Encoding utf8
  $target = Join-Path $out 'fpcrtl_all.pas'
}
$paths = (Get-Content (Join-Path $fpc 'paths.txt') | Where-Object { $_ } | ForEach-Object { "-Fu$fpc\$_"; "-Fi$fpc\$_" }) + @("-Fu$root\source\rtl\win32")
if ($Unit) { $target = (Get-ChildItem $fpc -Recurse -File | Where-Object { $_.BaseName -eq $Unit -and $_.Extension -in '.pp', '.pas' } | Select-Object -First 1).FullName }
$log = & 'E:\ide\MoonCompiler\toolchain\bin\x86_64-win64\ppcx64.exe' -n "@$fpc\fpc.cfg" "-Fu$root\lib\win64\base" "-Fo$tcu\rtl" "-Fl$tcu\libpcre" @paths "-FU$out" "-FE$out" -vq $target 2>&1 | ForEach-Object { "$_" }
$errors = @($log | Select-String -Pattern '\) (Error|Fatal):|^Fatal:')
"errors: $($errors.Count)"
$errors | Select-Object -First $Show | ForEach-Object { $_.Line -replace '^.*\\', '' }
