[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$SdRoot,
    [switch]$NoEject,
    [string]$OutputRoot,
    [switch]$VerifyAll
)
$ErrorActionPreference = 'Stop'

function Show-DeployBanner {
    $banner = @'
  .--[ VARIABLE GRAVITY ]----------------------------------------------.
  |                                                                    |
  |    ###  ####   ###  #   # ####     ##### ## ## ##### ##### #####   |
  |   ## ## ## ## ## ## ##  # ## ##      ##  ## ## ##    ##      ##    |
  |   ##    ## ## ## ## ### # ## ##      ##  ## ## ##    ##      ##    |
  |   ##  # ####  ##### # # # ## ##      ##  ##### ####  ####    ##    |
  |   ## ## ###   ## ## # ### ## ##      ##  ## ## ##    ##      ##    |
  |   ## ## ## #  ## ## #  ## ## ##      ##  ## ## ##    ##      ##    |
  |    ###  ## ## ## ## #   # ####       ##  ## ## ##### ##      ##    |
  |                                                                    |
  |                   ####  ####   ###  #   # #####                    |
  |                   ## ## ## ## ## ## ##  # ##                       |
  |                   ## ## ## ## ## ## ### # ##                       |
  |                   ## ## ####  ## ## # # # ####                     |
  |                   ## ## ###   ## ## # ### ##                       |
  |                   ## ## ## #  ## ## #  ## ##                       |
  |                   ####  ## ##  ###  #   # #####                    |
  |                                                                    |
  '----[ E D G E T X   D E P L O Y ]-----------------------------------'
'@
    Write-Host ''
    if ([Console]::IsOutputRedirected -or (Test-Path Env:NO_COLOR)) {
        Write-Host $banner
        Write-Host ''
        return
    }

    $palette = @(
        @{ R = 148; G = 80; B = 255; Console = 'DarkMagenta' }
        @{ R = 247; G = 70; B = 204; Console = 'Magenta' }
        @{ R = 255; G = 83; B = 113; Console = 'Red' }
        @{ R = 255; G = 152; B = 78; Console = 'DarkYellow' }
        @{ R = 255; G = 218; B = 116; Console = 'Yellow' }
        @{ R = 70; G = 245; B = 217; Console = 'Cyan' }
        @{ R = 76; G = 154; B = 255; Console = 'Blue' }
    )
    $trueColor = $Host.UI.SupportsVirtualTerminal
    $runWidth = if ($trueColor) { 1 } else { 2 }
    $escape = [char]27
    $rows = $banner -split '\r?\n'
    # Terminal cells are taller than they are wide. Move two columns per row.
    $diagonal = 2
    $last = $rows[0].Length-1+$diagonal*($rows.Count-1)
    $shades = for ($offset = 0; $offset -le $last; $offset++) {
        $position = $offset/$last*($palette.Count-1)
        if ($trueColor) {
            $lower = [int][Math]::Floor($position)
            $from = $palette[$lower]
            $to = $palette[[Math]::Min($lower+1, $palette.Count-1)]
            $mix = $position-$lower
            $red = [int]($from.R+($to.R-$from.R)*$mix)
            $green = [int]($from.G+($to.G-$from.G)*$mix)
            $blue = [int]($from.B+($to.B-$from.B)*$mix)
            "${escape}[38;2;${red};${green};${blue}m"
        } else {
            $palette[[int]$position].Console
        }
    }

    for ($row = 0; $row -lt $rows.Count; $row++) {
        $text = $rows[$row]
        $line = ''
        for ($column = 0; $column -lt $text.Length; $column += $runWidth) {
            $run = $text.Substring($column, [Math]::Min($runWidth, $text.Length-$column))
            $shade = $shades[$column+$diagonal*$row]
            if ($trueColor) {
                $line += "$shade$run"
            } else {
                Write-Host $run -NoNewline -ForegroundColor $shade
            }
        }
        if ($trueColor) {
            Write-Host "$line${escape}[0m"
        } else {
            Write-Host ''
        }
    }
    Write-Host ''
}

Show-DeployBanner

function Get-Sha256([string]$Path) {
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $stream = [System.IO.File]::OpenRead($Path)
        try { [Convert]::ToBase64String($sha256.ComputeHash($stream)) }
        finally { $stream.Dispose() }
    } finally { $sha256.Dispose() }
}

function Read-DeployCache([System.IO.FileStream]$Stream) {
    $records = @{}
    $reader = [System.IO.StreamReader]::new($Stream, [Text.Encoding]::UTF8, $true, 4096, $true)
    try {
        if ($reader.ReadLine() -cne 'GTD-DEPLOY-1') { return $records }
        while ($null -ne ($line = $reader.ReadLine())) {
            $parts = $line -split "`t", 4
            if ($parts.Count -ne 4 -or $records.ContainsKey($parts[0])) { return @{} }
            $records[$parts[0]] = $parts[1..3]
        }
    } finally { $reader.Dispose() }
    return $records
}

function Write-DeployCache([System.IO.FileStream]$Stream, [hashtable]$Records) {
    $Stream.Position = 0
    $Stream.SetLength(0)
    $writer = [System.IO.StreamWriter]::new($Stream, [Text.UTF8Encoding]::new($false), 4096, $true)
    try {
        # Write the header last so an interrupted write cannot validate a partial cache.
        $writer.WriteLine('------------')
        foreach ($path in $Records.Keys) {
            $writer.WriteLine((@($path) + $Records[$path]) -join "`t")
        }
    } finally { $writer.Dispose() }
    $Stream.Flush($true)
    $Stream.Position = 0
    $header = [Text.Encoding]::ASCII.GetBytes('GTD-DEPLOY-1')
    $Stream.Write($header, 0, $header.Length)
    $Stream.Flush($true)
}

function Eject-EdgeTXDrive([string]$Root) {
    $shell = New-Object -ComObject Shell.Application
    $computer = $shell.NameSpace(17)
    $drive = if ($computer) { $computer.ParseName($Root.TrimEnd('\')) }
    if (-not $drive) { throw "Windows Explorer could not find $Root." }
    $drive.InvokeVerb('Eject')

    $timeout = [DateTime]::UtcNow.AddSeconds(12)
    while ([System.IO.DriveInfo]::new($Root).IsReady) {
        if ([DateTime]::UtcNow -ge $timeout) {
            throw "$Root is still mounted. Close any windows using it and eject it from Windows before unplugging."
        }
        Start-Sleep -Milliseconds 250
    }
}

if (-not $SdRoot) {
    $cards = @([System.IO.DriveInfo]::GetDrives() | Where-Object {
        $_.DriveType -in 'Removable','Fixed' -and $_.IsReady -and
        $_.Name.TrimEnd('\') -ine $env:SystemDrive -and
        (Test-Path -LiteralPath (Join-Path $_.Name 'edgetx.sdcard.version') -PathType Leaf)
    })
    if ($cards.Count -ne 1) { throw 'Pass -SdRoot with the EdgeTX storage drive or simulator folder.' }
    $SdRoot = $cards[0].Name
}
if ($SdRoot -match '^[A-Za-z]:$') { $SdRoot += '\' }
if (-not (Test-Path -LiteralPath $SdRoot -PathType Container)) {
    throw "Storage $SdRoot is unavailable. Connect your EdgeTX transmitter in USB storage mode."
}
$sd = (Resolve-Path -LiteralPath $SdRoot).ProviderPath
$volume = $sd.TrimEnd('\')
$isDriveRoot = $volume -match '^[A-Za-z]:$'
$toolsDir = Join-Path $sd 'SCRIPTS/TOOLS'
$dataDir = Join-Path $sd 'SCRIPTS/GTD'
if ($isDriveRoot) {
    $hasSdMarker = Test-Path -LiteralPath (Join-Path $sd 'edgetx.sdcard.version') -PathType Leaf
    $hasRadioFolders = (Test-Path -LiteralPath (Join-Path $sd 'RADIO') -PathType Container) -and
        (Test-Path -LiteralPath (Join-Path $sd 'MODELS') -PathType Container)
    $hasGame = Test-Path -LiteralPath (Join-Path $toolsDir 'GrandTheftDrone.lua') -PathType Leaf
    if ($volume -ieq $env:SystemDrive -or -not ($hasSdMarker -or $hasRadioFolders -or $hasGame)) {
        throw "Select the root of your EdgeTX storage. Could not recognize an EdgeTX card at $sd."
    }
}

if (-not $OutputRoot) {
    $root = Split-Path -Parent $PSScriptRoot
    $marker = Get-ChildItem -LiteralPath (Join-Path $root '.build') -Directory -Filter 'playtest-v*' -ErrorAction SilentlyContinue |
        ForEach-Object {
            Get-Item -LiteralPath (Join-Path $_.FullName '.build/edgetx-verified') -ErrorAction SilentlyContinue
        } | Where-Object { $_ -is [System.IO.FileInfo] } |
        Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    $OutputRoot = if ($marker) { $marker.Directory.Parent.FullName } else { $root }
}
$build = Join-Path $OutputRoot 'dist/EdgeTX/SCRIPTS'
$templatePath = 'TEMPLATES/EdgeTX Games'
$templateBuild = Join-Path $OutputRoot "dist/EdgeTX/$templatePath"
$templateNames = 'EdgeTX Games.yml', 'LICENSE.txt'
$templatePicture = Join-Path $OutputRoot 'dist/EdgeTX/IMAGES/GamePad.png'

$toolNames = 'GrandTheftDrone.lua', 'GrandTheftDrone.luac'
$runtimeNames = 'gtd-runtime.lua', 'gtd-runtime.luac'
$art = Join-Path $build 'GTD'
if (-not (Test-Path -LiteralPath $art -PathType Container)) { throw 'Run tools/build.ps1 -EdgeTXOnly first.' }
foreach ($name in $toolNames) {
    if (-not (Test-Path -LiteralPath (Join-Path $build "TOOLS/$name") -PathType Leaf)) {
        throw "The EdgeTX build is missing $name. Run tools/build.ps1 -EdgeTXOnly first."
    }
}
$assets = @(Get-ChildItem -LiteralPath $art -File | Where-Object {
    $_.Extension -in '.png', '.bmp', '.wav' -or
        $_.Name -cmatch '^gtd-font-[0-9]{2}\.bin$|^gtd-locale-[0-9]{2}\.tsv$|^preview_[A-Za-z0-9_]+\.gtr$|^(?:FONT-LICENSES|LICENSE)\.txt$'
})
if ($assets.Count -eq 0) { throw 'The EdgeTX build has no assets. Run tools/build.ps1 -EdgeTXOnly first.' }
foreach ($name in $runtimeNames) {
    $runtime = Get-Item -LiteralPath (Join-Path $art $name) -ErrorAction SilentlyContinue
    if ($runtime -isnot [System.IO.FileInfo]) { throw "The EdgeTX build is missing $name. Rebuild before installing." }
    $assets += $runtime
}
$cabinetBuild = Join-Path $art 'arcade'
$cabinetFiles = @(Get-ChildItem -LiteralPath $cabinetBuild -File -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -cmatch '^(?:ultra-dot|flappy-drone|bad-reflex)-[0-9a-f]{16}(?:\.lua|\.luac|-LICENSE\.txt)$' -or
        $_.Name -cmatch '^bad-reflex-[0-9a-f]{16}-encore\.luac?$'
})

$groups = @([pscustomobject]@{ Path = 'SCRIPTS/GTD'; Files = $assets })
if ($cabinetFiles.Count) {
    $groups += [pscustomobject]@{ Path = 'SCRIPTS/GTD/arcade'; Files = $cabinetFiles }
}
$groups += [pscustomobject]@{
    Path = 'SCRIPTS/TOOLS'
    Files = @($toolNames | ForEach-Object { Get-Item -LiteralPath (Join-Path $build "TOOLS/$_") })
}
if (Test-Path -LiteralPath $templateBuild -PathType Container) {
    $templateFiles = @($templateNames | ForEach-Object { Get-Item -LiteralPath (Join-Path $templateBuild $_) })
    # Earlier verified builds carry only the model and license.
    foreach ($name in 'about.txt', 'EdgeTX Games.txt') {
        $file = Get-Item -LiteralPath (Join-Path $templateBuild $name) -ErrorAction SilentlyContinue
        if ($file -is [System.IO.FileInfo]) { $templateFiles += $file }
    }
    $groups += [pscustomobject]@{
        Path = $templatePath
        Files = $templateFiles
    }
    if (Test-Path -LiteralPath $templatePicture -PathType Leaf) {
        $groups += [pscustomobject]@{ Path = 'IMAGES'; Files = @(Get-Item -LiteralPath $templatePicture) }
    }
}

Write-Output "Installing EdgeTX build from $build"
$action = if ($isDriveRoot -and -not $NoEject) { 'Install Grand Theft Drone and eject' } else { 'Install Grand Theft Drone' }
if ($PSCmdlet.ShouldProcess($sd, $action)) {
    [System.IO.Directory]::CreateDirectory($dataDir) | Out-Null
    $cachePath = Join-Path $dataDir '.gtd-deploy-cache'
    $cacheStream = [System.IO.File]::Open($cachePath, 'OpenOrCreate', 'ReadWrite', 'None')
    try {
        $cached = Read-DeployCache $cacheStream
        $verified = @{}
        $updates = [Collections.Generic.List[object]]::new()
        $cachedMatches, $checkedMatches = 0, 0
        foreach ($group in $groups) {
            $directory = [System.IO.Directory]::CreateDirectory((Join-Path $sd $group.Path))
            $installedFiles = @{}
            foreach ($installed in $directory.GetFiles()) { $installedFiles[$installed.Name] = $installed }
            foreach ($source in $group.Files) {
                $path = "$($group.Path)/$($source.Name)"
                $destination = Join-Path $directory.FullName $source.Name
                $hash = Get-Sha256 $source.FullName
                $installed = $installedFiles[$source.Name]
                $record = $cached[$path]
                if ($installed -and $installed.Length -eq $source.Length) {
                    if (-not $VerifyAll -and $record -and $record[0] -eq [string]$installed.Length -and
                        $record[1] -eq [string]$installed.LastWriteTimeUtc.Ticks) {
                        if ($record[2] -ceq $hash) {
                            $verified[$path] = $record
                            $cachedMatches++
                            continue
                        }
                    } elseif ((Get-Sha256 $installed.FullName) -ceq $hash) {
                        $verified[$path] = @($installed.Length, $installed.LastWriteTimeUtc.Ticks, $hash)
                        $checkedMatches++
                        continue
                    }
                }
                $updates.Add([pscustomobject]@{
                    Path = $path; Source = $source; Destination = $destination; Existing = $installed; Hash = $hash
                })
            }
        }

        if ($updates.Count) {
            $backupFolder = Join-Path $OutputRoot ('.build/edgetx-deploy-backups/' + [Guid]::NewGuid().ToString('N'))
            foreach ($update in $updates) {
                if ($update.Existing) {
                    $backupFile = Join-Path $backupFolder $update.Path
                    [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($backupFile)) | Out-Null
                    [System.IO.File]::Copy($update.Destination, $backupFile)
                }
            }
            if (Test-Path -LiteralPath $backupFolder) { Write-Output "Backed up replaced files to $backupFolder" }
            # Invalidate the previous receipt before writing any package files.
            $cacheStream.SetLength(0)
            $cacheStream.Flush($true)
            foreach ($update in $updates) {
                Copy-Item -LiteralPath $update.Source.FullName -Destination $update.Destination -Force
                if ((Get-Sha256 $update.Destination) -cne $update.Hash) {
                    throw "Verification failed for $($update.Destination). Run the installer again before ejecting."
                }
                $installed = [System.IO.FileInfo]::new($update.Destination)
                $verified[$update.Path] = @($installed.Length, $installed.LastWriteTimeUtc.Ticks, $update.Hash)
            }
        }

        $launcher = Get-Item -LiteralPath (Join-Path $toolsDir 'GrandTheftDrone.lua')
        $compiled = Get-Item -LiteralPath (Join-Path $toolsDir 'GrandTheftDrone.luac')
        if ($compiled.LastWriteTimeUtc -lt $launcher.LastWriteTimeUtc) {
            $compiled.LastWriteTimeUtc = $launcher.LastWriteTimeUtc
            $compiled.Refresh()
            $verified['SCRIPTS/TOOLS/GrandTheftDrone.luac'][1] = $compiled.LastWriteTimeUtc.Ticks
            $checkedMatches++
        }
        foreach ($name in 'GTD-Diagnostics.lua', 'GTD-Diagnostics.luac') {
            $obsoleteTool = Join-Path $toolsDir $name
            if (Test-Path -LiteralPath $obsoleteTool -PathType Leaf) {
                Remove-Item -LiteralPath $obsoleteTool -Force
            }
        }
        if ($updates.Count -or $checkedMatches -or $verified.Count -ne $cached.Count) {
            Write-DeployCache $cacheStream $verified
        }
    } finally { $cacheStream.Dispose() }
    Write-Output "Installed Grand Theft Drone on $sd. Copied and verified $($updates.Count). Rechecked $checkedMatches existing files. Skipped $cachedMatches previously verified files."
    if ($isDriveRoot -and -not $NoEject) {
        Eject-EdgeTXDrive $sd
        Write-Output "Ejected $sd."
    }
}
