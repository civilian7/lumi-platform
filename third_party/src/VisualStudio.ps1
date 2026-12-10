# Find-VisualStudio for the native builds (db\build.ps1, build.ps1): the latest Visual Studio with the C++ x64 tools,
# its CMake generator and bundled CMake.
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
