[CmdletBinding()]
param(
    [string]$Python,
    [string]$ArcadeRoot,
    [switch]$SkipDownload,
    [switch]$PublishWindows = $true,
    [string]$SdRoot,
    [switch]$PassThru,
    [switch]$ReleaseArcade,
    [string]$TemplateZip
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$work = Join-Path $root '.build'
$version = [regex]::Match((Get-Content -LiteralPath (Join-Path $root 'src/config.lua') -Raw),
    '\bversion\s*=\s*"(\d+\.\d+\.\d+)"').Groups[1].Value
if (-not $version) { throw 'Could not read the game version from src/config.lua.' }
$outputRoot = Join-Path $work ('playtest-v' + $version + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
$dist = Join-Path $outputRoot 'dist'
$windowsZipName = 'Grand-Theft-Drone-Windows.zip'

function Publish-WindowsZip {
    $localDist = Join-Path $root 'dist'
    $localZip = Join-Path $localDist $windowsZipName
    $stagedWork = Join-Path $outputRoot '.build'
    $promotion = Join-Path $stagedWork 'promotion'
    $nextZip = Join-Path $promotion 'next.zip'
    $previousZip = Join-Path $promotion 'previous.zip'
    $publishLockPath = Join-Path $work 'windows-publish.lock'
    $prefix = $root.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    foreach ($path in @($work, $publishLockPath, $localDist, $localZip, $outputRoot, $stagedWork, $promotion,
            $nextZip, $previousZip)) {
        if (-not ([IO.Path]::GetFullPath($path).StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase))) {
            throw 'Windows publish path must be inside this repository.'
        }
        $item = Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Windows publish path points outside the staged directory structure: $path"
        }
    }

    $publishLock = [IO.File]::Open($publishLockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        New-Item -ItemType Directory -Path $localDist, $promotion -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $dist $windowsZipName) -Destination $nextZip
        if (Test-Path -LiteralPath $localZip) {
            [IO.File]::Replace($nextZip, $localZip, $previousZip)
        } else {
            [IO.File]::Move($nextZip, $localZip)
        }
    } finally {
        $publishLock.Dispose()
    }
    Write-Output "Verified Windows v$version download: $localZip"
}

$buildOptions = @{ OutputRoot = $outputRoot; SkipDownload = $SkipDownload }
if ($Python) { $buildOptions.Python = $Python }
if ($ArcadeRoot) { $buildOptions.ArcadeRoot = $ArcadeRoot }
if ($ReleaseArcade) { $buildOptions.ReleaseArcade = $true }
if ($TemplateZip) { $buildOptions.TemplateZip = $TemplateZip }
& (Join-Path $PSScriptRoot 'build.ps1') @buildOptions
& (Join-Path $root 'tests/run.ps1') -OutputRoot $outputRoot
$archives = $windowsZipName, 'Grand-Theft-Drone-EdgeTX.zip', 'Grand-Theft-Drone-EdgeTX-Source.zip'
$archives | ForEach-Object {
    $hash = Get-FileHash -LiteralPath (Join-Path $dist $_) -Algorithm SHA256
    '{0}  {1}' -f $hash.Hash.ToLowerInvariant(), $_
} | Set-Content -LiteralPath (Join-Path $dist 'SHA256SUMS.txt') -Encoding Ascii
Set-Content -LiteralPath (Join-Path $outputRoot '.build/edgetx-verified') -Value $version -Encoding Ascii

Write-Output "Verified Windows, EdgeTX, and EdgeTX source ZIPs in $dist"
Write-Output "Test report: $(Join-Path $dist 'test-results.txt')"
if ($PublishWindows) {
    try {
        Publish-WindowsZip
    } catch {
        $stagedZip = Join-Path $dist $windowsZipName
        Write-Warning "Windows ZIP copy failed. $($_.Exception.Message) The verified ZIP is available at $stagedZip."
    }
}
if ($SdRoot) { & (Join-Path $PSScriptRoot 'install-edgetx.ps1') -SdRoot $SdRoot -OutputRoot $outputRoot }
if ($PassThru) { [pscustomobject]@{ PSTypeName = 'GrandTheftDrone.VerifiedPlaytest'; BuildRoot = $outputRoot } }
