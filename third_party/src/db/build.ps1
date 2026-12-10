# Builds the native database drivers (lumisqlite, lumipgsql, lumimysql, lumioracle, lumiodbc) from the sources beside
# this script, x64 Release, into out\dbdrivers\<name>, and copies each driver's DLL (lumi<name>.dll, SQLite's lumisqlite.dll) and the client DLLs it needs at
# run time into third_party\win64 (build-studio.ps1 copies those into bin).
#
#   powershell -File third_party\src\db\build.ps1                    all five
#   powershell -File third_party\src\db\build.ps1 -Only pgsql        one
#   ... -VcpkgRoot D:\vcpkg                                          where vcpkg is (for pgsql's libpq)
#
# Needs: Visual Studio 2022 or later with "Desktop development with C++" (its bundled CMake is used), and for pgsql
# vcpkg with libpq installed (classic mode): vcpkg install libpq --triplet x64-windows.
param(
    [ValidateSet('sqlite3', 'pgsql', 'mysql', 'oracle', 'odbc')]
    [string[]]$Only,
    [string]$VcpkgRoot
)
$ErrorActionPreference = 'Stop'

$Here = $PSScriptRoot
$Root = [IO.Path]::GetFullPath((Join-Path $Here '..\..\..'))
$OutRoot = Join-Path $Root 'out\dbdrivers'
$Win64 = Join-Path $Root 'third_party\win64'
$Drivers = 'sqlite3', 'pgsql', 'mysql', 'oracle', 'odbc'
if ($Only) { $Drivers = $Drivers | Where-Object { $Only -contains $_ } }

function Find-VisualStudio {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) {
        throw "vswhere.exe not found ($vswhere): install Visual Studio 2022 or later with 'Desktop development with C++'."
    }
    $found = & $vswhere -latest -prerelease -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
        -format json | ConvertFrom-Json
    if (-not $found) {
        throw "No Visual Studio with the C++ x64 tools found: install the 'Desktop development with C++' workload."
    }
    $install = $found[0].installationPath
    $major = [int]($found[0].installationVersion.Split('.')[0])
    $generator = switch ($major) {
        18 { 'Visual Studio 18 2026' }
        17 { 'Visual Studio 17 2022' }
        default { throw "Visual Studio $($found[0].installationVersion) is not supported here (2022 or 2026)." }
    }
    $cmake = Join-Path $install 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
    if (-not (Test-Path $cmake)) {
        throw "CMake not found in Visual Studio ($cmake): add the component 'C++ CMake tools for Windows'."
    }
    $dumpbin = Get-ChildItem (Join-Path $install 'VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe') |
        Sort-Object FullName | Select-Object -Last 1
    [pscustomobject]@{ Path = $install; Generator = $generator; CMake = $cmake; Dumpbin = $dumpbin.FullName }
}

function Find-Libpq {
    # vcpkg's VCPKG_ROOT inside Visual Studio (the copy VS bundles, set by its developer prompt) has no classic-mode
    # packages: skip it
    $candidates = @($VcpkgRoot, $env:VCPKG_ROOT, 'C:\tools\vcpkg', 'E:\tools\vcpkg') |
        Where-Object { $_ -and $_ -notmatch '\\Microsoft Visual Studio\\' }
    $vcpkgs = $candidates | Where-Object { Test-Path (Join-Path $_ 'vcpkg.exe') }
    foreach ($vcpkg in $vcpkgs) {
        $installed = Join-Path $vcpkg 'installed\x64-windows'
        if ((Test-Path (Join-Path $installed 'lib\libpq.lib')) -and (Test-Path (Join-Path $installed 'include\libpq-fe.h'))) {
            return $installed
        }
    }
    if ($vcpkgs) {
        $first = @($vcpkgs)[0]
        throw "libpq is not installed in vcpkg ($($vcpkgs -join ', ')). Install it, then run again:`n" +
            "  & '$(Join-Path $first 'vcpkg.exe')' install libpq --triplet x64-windows"
    }
    throw "vcpkg not found (looked at -VcpkgRoot, VCPKG_ROOT, C:\tools\vcpkg, E:\tools\vcpkg). pgsql needs libpq from it:`n" +
        "  git clone https://github.com/microsoft/vcpkg C:\tools\vcpkg`n" +
        "  C:\tools\vcpkg\bootstrap-vcpkg.bat`n" +
        "  C:\tools\vcpkg\vcpkg.exe install libpq --triplet x64-windows`n" +
        "then run this again (or pass -VcpkgRoot <folder>)."
}

# the client DLLs a driver needs beside it at run time (redistributable ones only; Oracle's oci.dll is not:
# the machine's Instant Client provides it)
function Get-RuntimeDlls($name, $libpqRoot) {
    switch ($name) {
        'pgsql' {
            # libpq.dll imports libssl and libcrypto only (dumpbin /dependents); OpenSSL's legacy.dll provider and
            # lz4/zlib are not loaded
            'libpq.dll', 'libssl-3-x64.dll', 'libcrypto-3-x64.dll' | ForEach-Object { Join-Path $libpqRoot "bin\$_" }
        }
        'mysql' {
            $lib = Join-Path $Here 'mysql\third_party\mariadb-connector-c\x64\lib'
            Join-Path $lib 'libmariadb.dll'
            # authentication plugins: beside libmariadb.dll (lumimysql gives that folder as MYSQL_PLUGIN_DIR)
            # only MySQL 8.0+'s default one: sha256_password, client_ed25519 (MariaDB ed25519) and parsec are left out
            'caching_sha2_password.dll' |
                ForEach-Object { Join-Path $lib "plugin\$_" }
        }
        default { @() }
    }
}

$vs = Find-VisualStudio
Write-Host "Visual Studio: $($vs.Path) ($($vs.Generator))"
Write-Host "CMake: $($vs.CMake)"
New-Item -ItemType Directory -Force $OutRoot, $Win64 | Out-Null

$built = @()
foreach ($name in $Drivers) {
    $source = Join-Path $Here $name
    $out = Join-Path $OutRoot $name
    $extra = @()
    $libpqRoot = $null
    if ($name -eq 'pgsql') {
        $libpqRoot = Find-Libpq
        Write-Host "libpq: $libpqRoot"
        $extra += "-DLIBPQ_ROOT=$($libpqRoot -replace '\\', '/')"
    }

    Write-Host "=== ${name}: configure ===" -ForegroundColor Cyan
    & $vs.CMake -S $source -B $out -G $vs.Generator -A x64 @extra
    if ($LASTEXITCODE -ne 0) { throw "${name}: cmake configure failed (exit $LASTEXITCODE)" }

    Write-Host "=== ${name}: build ===" -ForegroundColor Cyan
    # the folder is the library's (sqlite3), the target the platform's DLL name (lumisqlite)
    $target = if ($name -eq 'sqlite3') { 'lumisqlite' } else { "lumi$name" }
    & $vs.CMake --build $out --config Release --target $target -- /nologo /verbosity:minimal
    if ($LASTEXITCODE -ne 0) { throw "${name}: build failed (exit $LASTEXITCODE)" }

    $dll = Join-Path $out "Release\$target.dll"
    if (-not (Test-Path $dll)) { throw "${name}: the build reported success but $dll is missing" }

    $copies = @($dll) + @(Get-RuntimeDlls $name $libpqRoot)
    foreach ($file in $copies) {
        if (-not (Test-Path $file)) { throw "${name}: runtime DLL missing: $file" }
        Copy-Item $file $Win64 -Force
        $item = Get-Item $file
        Write-Host ("  -> third_party\win64\{0}  ({1:N0} bytes)" -f $item.Name, $item.Length) -ForegroundColor Green
    }
    $built += $name
}
Write-Host "built: $($built -join ', ')" -ForegroundColor Green
