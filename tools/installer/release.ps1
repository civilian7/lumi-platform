# A GitHub release of the installer: tag v<version>, lumi-setup-<version>.exe as its asset.
#
#   .\tools\installer\release.ps1 [-Notes <file.md>] [-Publish] [-Build]
#
# By default the release is a DRAFT (only the repository's collaborators see it; nothing is tagged yet): look at it on
# GitHub, then publish it there, or run this again with -Publish. -Build makes the installer first
# (build-installer.ps1). The version is IdeVersion in source\ide\IdeShell.pas; Help > Check for Updates compares the
# release's tag with it, and checks the asset's sha256 that GitHub lists.
param(
  [string]$Notes,
  [switch]$Publish,
  [switch]$Build
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path (Split-Path $PSScriptRoot)
$Version = [regex]::Match((Get-Content (Join-Path $Root 'source\ide\IdeShell.pas') -Raw), "IdeVersion = '([^']+)'").Groups[1].Value
if (-not $Version) { throw 'no IdeVersion in IdeShell.pas' }
$Tag = "v$Version"
if ($Build) { & (Join-Path $PSScriptRoot 'build-installer.ps1') }
$Setup = Join-Path $Root "out\installer\lumi-setup-$Version.exe"
if (-not (Test-Path $Setup)) { throw "no ${Setup}: run with -Build" }
# the installer must be of the committed state: a release of half-edited work is not reproducible
$Dirty = & git -C $Root status --porcelain -- source tools platform.cfg
if ($Dirty) { throw "uncommitted changes in source or tools:`n$Dirty" }
if (-not $Notes) {
  $Notes = Join-Path $Root "out\installer\notes-$Version.md"
  $Hash = (Get-FileHash $Setup -Algorithm SHA256).Hash.ToLower()
  @("# lumi platform $Version", '', "Install: run ``lumi-setup-$Version.exe`` (per user, no administrator rights).", '',
    "SHA-256: ``$Hash``", '', "Compiler: $((Get-Content (Join-Path $Root 'toolchain.lock') | Where-Object { $_ -like 'commit=*' }) -replace 'commit=', '')") | Set-Content $Notes -Encoding UTF8
}
$Arguments = @('release', 'create', $Tag, $Setup, '--title', "lumi platform $Version", '--notes-file', $Notes, '--target', (& git -C $Root rev-parse HEAD))
if (-not $Publish) { $Arguments += '--draft' }
& gh @Arguments
if ($LASTEXITCODE -ne 0) { throw 'gh release create failed' }
