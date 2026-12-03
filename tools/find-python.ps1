[CmdletBinding()]
param([ValidateRange(0, 99)][int]$MinimumMinor = 0)

$versionProbe = 'import sys; sys.exit(sys.version_info[0] != 3 or sys.version_info[1] < {0})' -f $MinimumMinor
$candidates = Get-Command py, python, python3 -CommandType Application -All -ErrorAction SilentlyContinue
foreach ($candidate in $candidates) {
    $candidatePath = $candidate.Source
    $isLauncher = $candidate.Name -in 'py', 'py.exe'
    $candidateArgs = if ($isLauncher) { @('-3') } else { @() }
    try {
        if ((Split-Path -Parent $candidatePath) -match '[/\\]Microsoft[/\\]WindowsApps(?:[/\\]PythonSoftwareFoundation\.PythonManager_[^/\\]+)?$') {
            if (-not $isLauncher) { continue }
            # Python Install Manager can install on launch. Query existing runtimes only.
            $installed = @(& $candidatePath list --one --format=exe 3 2>$null)
            if ($LASTEXITCODE -ne 0 -or $installed.Count -ne 1 -or
                -not (Test-Path -LiteralPath $installed[0] -PathType Leaf)) { continue }
            $candidatePath = $installed[0]
            $candidateArgs = @()
        }
        & $candidatePath @candidateArgs -c $versionProbe 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $candidatePath }
    } catch { continue }
}

$localRoots = @($env:LOCALAPPDATA, (Join-Path $env:USERPROFILE 'AppData\Local')) | Select-Object -Unique
foreach ($localRoot in $localRoots) {
    if (-not $localRoot) { continue }
    $thonny = Join-Path $localRoot 'Programs\Thonny\python.exe'
    if (-not (Test-Path -LiteralPath $thonny -PathType Leaf)) { continue }
    try {
        & $thonny -c $versionProbe 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return $thonny }
    } catch { continue }
}
throw "Install Python 3.$MinimumMinor or later, or pass -Python with the path to the interpreter."
