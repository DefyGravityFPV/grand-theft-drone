[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 8760)][int]$OlderThanHours = 24,
    [string]$KeepBuildRoot
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
if ($KeepBuildRoot) { $KeepBuildRoot = (Resolve-Path -LiteralPath $KeepBuildRoot).ProviderPath }
$cutoff = [DateTime]::UtcNow.AddHours(-$OlderThanHours)
$reparsePoint = [IO.FileAttributes]::ReparsePoint

function Get-LocalBuildFolders([string]$Parent) {
    $folder = Get-Item -LiteralPath $Parent -Force -ErrorAction SilentlyContinue
    if (-not $folder -or -not $folder.PSIsContainer -or ($folder.Attributes -band $reparsePoint)) { return }
    Get-ChildItem -LiteralPath $folder.FullName -Directory -Force |
        Where-Object { -not ($_.Attributes -band $reparsePoint) }
}

function Get-DisposableFolderSize([IO.DirectoryInfo]$Folder) {
    $pending = [System.Collections.Generic.Stack[IO.DirectoryInfo]]::new()
    $pending.Push($Folder)
    $bytes = 0L
    while ($pending.Count) {
        foreach ($item in $pending.Pop().EnumerateFileSystemInfos()) {
            if ($item.Attributes -band $reparsePoint) { return }
            if ($item -is [IO.DirectoryInfo]) { $pending.Push($item) }
            else { $bytes += $item.Length }
        }
    }
    return $bytes
}

function Test-GameInFolder([string]$Folder) {
    $prefix = $Folder.TrimEnd('\') + '\'
    foreach ($process in Get-Process -Name GrandTheftDrone,gtd-tool -ErrorAction SilentlyContinue) {
        if (-not $process.Path -or $process.Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

$buildRoot = Join-Path $repo '.build'
$buildFolders = @(Get-LocalBuildFolders $buildRoot)
$playtests = @($buildFolders | Where-Object { $_.Name -match '^playtest-v\d+\.\d+\.\d+-[0-9a-f]{8}$' })
$recentVerified = @($playtests | ForEach-Object {
    $marker = Get-Item -LiteralPath (Join-Path $_.FullName '.build\edgetx-verified') -ErrorAction SilentlyContinue
    if ($marker) { [pscustomobject]@{ Folder = $_.FullName; Verified = $marker.LastWriteTimeUtc } }
} | Sort-Object Verified -Descending | Select-Object -First 2 -ExpandProperty Folder)

$candidates = $playtests + @($buildFolders | Where-Object { $_.Name -match '^qa-[0-9a-f]{32}$' })
$candidates += @($buildFolders + @(Get-LocalBuildFolders $PSScriptRoot) |
    Where-Object { $_.Name -eq '__pycache__' })

$eligible = 0
$removed = 0
$reclaimed = 0L
foreach ($folder in $candidates) {
    if ($folder.LastWriteTimeUtc -ge $cutoff -or $folder.FullName -in $recentVerified -or
        $folder.FullName -ieq $KeepBuildRoot) { continue }
    $resolved = (Resolve-Path -LiteralPath $folder.FullName).ProviderPath
    $parent = Split-Path -Parent $resolved
    if (($parent -notin $buildRoot, $PSScriptRoot) -or $resolved -ine $folder.FullName) {
        throw "Cleanup target is outside a project build or tools folder: $resolved"
    }
    $size = Get-DisposableFolderSize $folder
    if ($null -eq $size -or (Test-GameInFolder $resolved)) { continue }
    $eligible++
    if ($PSCmdlet.ShouldProcess($resolved, 'Remove generated files')) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
        $removed++
        $reclaimed += $size
    }
}

'{0} eligible folders, {1} removed, {2:N2} GiB reclaimed.' -f $eligible, $removed, ($reclaimed / 1GB)
