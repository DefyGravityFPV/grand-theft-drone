param(
    [Parameter(Mandatory=$true)][string]$OutputRoot,
    [Parameter(Mandatory=$true)][string]$Destination
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $OutputRoot 'dist'
$windows = Join-Path $Destination 'Windows'
$radio = Join-Path $Destination 'EdgeTX'
$source = Join-Path $Destination 'SourceRadio'
$configPattern = '(?m)^[ \t]*version\s*=\s*"(\d+\.\d+\.\d+)"'
$launcherPattern = '(?m)^local version = "(\d+\.\d+\.\d+)"'

function Read-Field([string]$Path, [string]$Pattern, [string]$Label) {
    $match = [regex]::Match([IO.File]::ReadAllText($Path), $Pattern)
    if (-not $match.Success) { throw "Missing version or part count in $Label." }
    return $match.Groups[1].Value
}

function Expand-VerifiedPackage([string]$Name, [string]$Directory, [string]$Allowed) {
    $archive = [IO.Compression.ZipFile]::OpenRead((Join-Path $dist $Name))
    try {
        $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName -cnotmatch $Allowed -or -not $names.Add($entry.FullName)) {
                throw "Invalid or duplicate file in ${Name}: $($entry.FullName)"
            }
        }
        [IO.Compression.ZipFileExtensions]::ExtractToDirectory($archive, $Directory)
    } finally {
        $archive.Dispose()
    }
}

function Require-SameFile([string]$Name, [string]$Packaged, [string]$Loose) {
    $actual = Join-Path $Packaged $Name
    $expected = Join-Path $Loose $Name
    if (-not (Test-Path -LiteralPath $actual -PathType Leaf) -or -not (Test-Path -LiteralPath $expected -PathType Leaf)) {
        throw "Required package or build file is missing: $Name."
    }
    if ((Get-FileHash -LiteralPath $actual).Hash -ne (Get-FileHash -LiteralPath $expected).Hash) {
        throw "Package file differs from the loose build: $Name."
    }
}

function Require-SameMedia([string]$Loose, [string[]]$Packaged, [string[]]$Extensions) {
    $files = @(Get-ChildItem -LiteralPath $Loose -File | Where-Object { $_.Extension -in $Extensions })
    foreach ($folder in $Packaged) {
        $shipped = @(Get-ChildItem -LiteralPath $folder -File | Where-Object { $_.Extension -in $Extensions })
        if ($files.Count -ne $shipped.Count) { throw 'Shipped media does not match the loose build file list.' }
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        foreach ($file in $files) {
            $expected = [Convert]::ToBase64String($sha.ComputeHash([IO.File]::ReadAllBytes($file.FullName)))
            foreach ($folder in $Packaged) {
                $path = [IO.Path]::Combine($folder, $file.Name)
                if (-not [IO.File]::Exists($path)) { throw "Required media is missing: $($file.Name)." }
                $actual = [Convert]::ToBase64String($sha.ComputeHash([IO.File]::ReadAllBytes($path)))
                if ($actual -cne $expected) { throw "Shipped media differs from the loose build: $($file.Name)." }
            }
        }
    } finally {
        $sha.Dispose()
    }
}

function Require-ArtDimensions([string]$Path, [int]$Width, [int]$Height) {
    $image = [Drawing.Bitmap]::new($Path)
    try {
        if ($image.Width -ne $Width -or $image.Height -ne $Height) {
            throw "Artwork at $Path must be $Width x $Height pixels."
        }
    } finally { $image.Dispose() }
}

$version = Read-Field (Join-Path $root 'src/config.lua') $configPattern 'src/config.lua'
$desktopFiles = 'GrandTheftDrone.exe', 'lua53.dll', 'game.lua', 'LUA-LICENSE.txt', 'LICENSE.txt'
$standardFiles = 'SCRIPTS/TOOLS/GrandTheftDrone.lua', 'SCRIPTS/TOOLS/GrandTheftDrone.luac',
    'SCRIPTS/GTD/gtd-runtime.lua', 'SCRIPTS/GTD/gtd-runtime.luac'
$sourceLauncher = 'SCRIPTS/TOOLS/GrandTheftDroneSource.lua'
$sourceParts = "SCRIPTS/GTD/source-$version"
$desktopNames = ($desktopFiles | ForEach-Object { [regex]::Escape($_) }) -join '|'
$standardNames = ($standardFiles | ForEach-Object { [regex]::Escape($_) }) -join '|'
$radioMedia = 'SCRIPTS/GTD/(?:[A-Za-z0-9_.-]+\.(?:png|bmp|wav)|gtd-font-[0-9]{2}\.bin|gtd-locale-[0-9]{2}\.tsv|preview_[A-Za-z0-9_]+\.gtr|(?:FONT-LICENSES|LICENSE)\.txt)'
$templateFolder = 'TEMPLATES/EdgeTX Games'
$templateModel = 'EdgeTX Games.yml'
$templateNames = $templateModel, 'LICENSE.txt', 'about.txt', 'EdgeTX Games.txt'
$templateFiles = @($templateNames | ForEach-Object { "$templateFolder/$_" }) + 'IMAGES/GamePad.png'
$templatePattern = ($templateFiles | ForEach-Object { [regex]::Escape($_) }) -join '|'
$sourceNames = [regex]::Escape($sourceLauncher)
$sourcePartsPattern = [regex]::Escape($sourceParts) + '/part[0-9]{2,}\.lua'
$arcade = 'arcade/(?:ultra-dot|flappy-drone|bad-reflex)-[0-9a-f]{16}'
$cabinetSource = "$arcade(?:\.lua|-LICENSE\.txt)"
$cabinetBytecode = "$arcade\.luac"
$cabinetBitmap = 'assets/arcade_(?:ultra-dot|flappy-drone|bad-reflex)_[0-9a-f]{16}_[a-z0-9_-]+\.bmp'
Expand-VerifiedPackage 'Grand-Theft-Drone-Windows.zip' $windows "\A(?:$desktopNames|assets/[A-Za-z0-9_.-]+\.(?:png|wav)|$templatePattern|$cabinetSource|$cabinetBitmap)\z"
Expand-VerifiedPackage 'Grand-Theft-Drone-EdgeTX.zip' $radio "\A(?:$standardNames|$radioMedia|$templatePattern|SCRIPTS/GTD/(?:$cabinetSource|$cabinetBytecode))\z"
Expand-VerifiedPackage 'Grand-Theft-Drone-EdgeTX-Source.zip' $source "\A(?:$sourceNames|$sourcePartsPattern|$radioMedia|$templatePattern|SCRIPTS/GTD/$cabinetSource)\z"

$opening = 'opening_city', 'opening_street', 'opening_pilots', 'opening_drones'
$venues = @(Get-ChildItem -LiteralPath (Join-Path $root 'assets/venues') -File -Filter 'venue_*.png' |
    ForEach-Object { $_.BaseName })
foreach ($required in 'venue_beer', 'venue_jb', 'venue_alley', 'venue_reddit',
        'venue_faa', 'venue_harbor', 'venue_bash_break', 'venue_crosswind',
        'venue_copper_canyon', 'venue_switchyard', 'venue_djx', 'venue_academy',
        'venue_red_tag', 'venue_records', 'venue_stormline', 'venue_red_tag_service', 'venue_blue_beast',
        'venue_food_court', 'venue_meadow', 'venue_propstock', 'venue_thunderdome',
        'venue_orchard_listing', 'venue_fairway_survey', 'venue_south_quay', 'venue_breakwater_watch', 'venue_skate') {
    if ($required -notin $venues) { throw "The location card artwork is missing: $required." }
}
$shortcuts = 'mission_board', 'shortcut_map', 'shortcut_backpack', 'shortcut_missions'
$controllers = 'controls_radioking', 'controls_radioking_mk3', 'controls_jumpshark', 'controls_xbox'
$cabinetArt = @(Get-ChildItem -LiteralPath (Join-Path $root 'assets/arcade') -File -Filter '*.png' -ErrorAction SilentlyContinue |
    Where-Object { $_.BaseName -cmatch '^arcade_(?:ultra_dot|flappy_drone)_(?:hero|top_score)$' } |
    ForEach-Object { $_.BaseName })
$illustrated = $opening + $venues + $shortcuts + $controllers + $cabinetArt + @('faa_intercept', 'faa_interview', 'faa_certificate', 'campaign_complete', 'result_receipt', 'pause_header', 'slot_header')
foreach ($name in $desktopFiles + @('assets/boot.png', 'assets/menu.png') + ($illustrated | ForEach-Object { "assets/$_.png" })) {
    Require-SameFile $name $windows (Join-Path $dist 'Windows')
}
$radioIntro = @('SCRIPTS/GTD/boot.png', 'SCRIPTS/GTD/menu.png', 'SCRIPTS/GTD/preview_boot.gtr',
    'SCRIPTS/GTD/preview_rooftop_menu.gtr', 'SCRIPTS/GTD/preview_i_bot.gtr', 'SCRIPTS/GTD/preview_v_ebike.gtr',
    'SCRIPTS/GTD/preview_i_ollie.gtr', 'SCRIPTS/GTD/i_ollie_band_0.bmp', 'SCRIPTS/GTD/i_ollie_band_160.bmp')
$radioIntro += $illustrated | ForEach-Object {
    "SCRIPTS/GTD/preview_$_.gtr"
    "SCRIPTS/GTD/${_}_band_0.bmp"
    "SCRIPTS/GTD/${_}_sd_band_0.bmp"
}
foreach ($name in $standardFiles + $radioIntro) {
    Require-SameFile $name $radio (Join-Path $dist 'EdgeTX')
}
foreach ($name in $radioIntro) {
    Require-SameFile $name $source $radio
}
$windowsArt = Join-Path $windows 'assets'
foreach ($file in Get-ChildItem -LiteralPath $windowsArt -File -Filter '*.png') {
    if ($file.BaseName -cmatch '^i_[A-Za-z0-9_]+$') { Require-ArtDimensions $file.FullName 156 162 }
    elseif ($file.BaseName -cmatch '^p_[A-Za-z0-9_]+0$') { Require-ArtDimensions $file.FullName 64 66 }
    else { continue }
    Require-SameFile $file.Name (Join-Path $radio 'SCRIPTS/GTD') $windowsArt
}
$radioArt = Join-Path $radio 'SCRIPTS/GTD'
Require-ArtDimensions (Join-Path $radioArt 'i_ollie_band_0.bmp') 156 18
Require-ArtDimensions (Join-Path $radioArt 'i_ollie_band_160.bmp') 156 2
$olliePreview = [IO.File]::ReadAllBytes((Join-Path $radioArt 'preview_i_ollie.gtr'))
if ([Text.Encoding]::ASCII.GetString($olliePreview, 0, 4) -cne 'GTR1' -or
    $olliePreview[4] -ne 154 -or $olliePreview[5] -ne 160) {
    throw "Ollie's recovery artwork must preserve the contact portrait aspect ratio."
}
Write-Output 'PASS contact and dialogue portrait sizes, including Ollie radio bands and recovery art'
foreach ($name in $cabinetArt) {
    if ((Test-Path -LiteralPath (Join-Path $radio "SCRIPTS/GTD/$name.png")) -or
        (Test-Path -LiteralPath (Join-Path $source "SCRIPTS/GTD/$name.png"))) {
        throw "EdgeTX must use bands and recovery art for $name."
    }
}
foreach ($name in $templateFiles) {
    Require-SameFile $name $windows (Join-Path $dist 'Windows')
    Require-SameFile $name $windows $radio
    Require-SameFile $name $radio (Join-Path $dist 'EdgeTX')
    Require-SameFile $name $source $radio
}
$templateArchive = [IO.Compression.ZipFile]::OpenRead((Join-Path $OutputRoot '.build/EdgeTX-Games-Template.zip'))
try {
    foreach ($name in $templateFiles) {
        $entry = $templateArchive.GetEntry($name)
        if (-not $entry) { throw "The template ZIP used by the build is missing $name." }
        $bytes = $entry.Open()
        try { $expected = (Get-FileHash -InputStream $bytes -Algorithm SHA256).Hash }
        finally { $bytes.Dispose() }
        if ((Get-FileHash -LiteralPath (Join-Path $radio $name) -Algorithm SHA256).Hash -cne $expected) {
            throw "The packaged file differs from the portfolio template ZIP used by the build: $name."
        }
    }
} finally {
    $templateArchive.Dispose()
}
$templateLicense = Get-Content -LiteralPath (Join-Path $radio "$templateFolder/LICENSE.txt") -TotalCount 1
if ($templateLicense -cne 'EdgeTX Games Template Free Distribution License 1.0') {
    throw 'The EdgeTX Games template must carry its shared template license.'
}
$template = Get-Content -LiteralPath (Join-Path $radio "$templateFolder/$templateModel") -Raw
if ($template -cnotmatch '(?m)^   name: "EdgeTX Games"\r?$' -or
    $template -cnotmatch '(?m)^moduleData:\r?\n   0:\r?\n      type: TYPE_NONE\r?\n   1:\r?\n      type: TYPE_NONE\r?$') {
    throw 'The EdgeTX Games template must have the shared name and explicitly disable both RF modules.'
}
if ($template -cnotmatch '(?m)^usbJoystickExtMode: 0\r?$') {
    throw 'The EdgeTX Games template must select Classic USB Joystick mode.'
}
$installed = Join-Path $Destination 'InstalledRadio'
$installedTools = Join-Path $installed 'SCRIPTS/TOOLS'
$installedModels = Join-Path $installed 'MODELS'
New-Item -ItemType Directory -Path $installedTools, $installedModels -Force | Out-Null
$existingModel = Join-Path $installedModels 'model1.yml'
Set-Content -LiteralPath $existingModel -Value "header:`n   name: Existing Simulator" -Encoding Ascii
$existingModelHash = (Get-FileHash -LiteralPath $existingModel).Hash
$obsoleteApps = @('GTD-Diagnostics.lua', 'GTD-Diagnostics.luac' | ForEach-Object { Join-Path $installedTools $_ })
foreach ($path in $obsoleteApps) {
    Set-Content -LiteralPath $path -Value '-- obsolete diagnostics app' -Encoding Ascii
}
& (Join-Path $root 'tools/install-edgetx.ps1') -SdRoot $installed -OutputRoot $OutputRoot -NoEject 6>$null | Out-Null
foreach ($path in $obsoleteApps) {
    if (Test-Path -LiteralPath $path) { throw 'The installer left the obsolete diagnostics app on the card.' }
}
Write-Output 'PASS the EdgeTX installer retires the old diagnostics app and its bytecode cache'
foreach ($name in $templateFiles) {
    Require-SameFile $name $installed $radio
}
$installedTemplates = @(Get-ChildItem -LiteralPath (Join-Path $installed 'TEMPLATES') -Recurse -File)
if ($installedTemplates.Count -ne $templateNames.Count) {
    throw 'A fresh install should contain only the shared EdgeTX Games template files.'
}
if ((Get-FileHash -LiteralPath $existingModel).Hash -ne $existingModelHash -or
    @(Get-ChildItem -LiteralPath $installedModels -File).Count -ne 1) {
    throw 'The template installer changed the existing saved models.'
}
Write-Output 'PASS all three ZIPs and a fresh EdgeTX install include the same RF-off Classic USB model and its license'
$looseSource = Join-Path $OutputRoot '.build/radio-source'
Require-SameFile $sourceLauncher $source $looseSource

$exe = Join-Path $windows 'GrandTheftDrone.exe'
$exeVersion = [Reflection.AssemblyName]::GetAssemblyName($exe).Version
if ($exeVersion -ne [version]"$version.0") { throw "Windows executable version $exeVersion differs from $version." }
if ((Read-Field (Join-Path $windows 'game.lua') $configPattern 'Windows game.lua') -ne $version -or
    (Read-Field (Join-Path $radio 'SCRIPTS/GTD/gtd-runtime.lua') $configPattern 'EdgeTX runtime') -ne $version -or
    (Read-Field (Join-Path $radio $standardFiles[0]) $launcherPattern 'EdgeTX launcher') -ne $version -or
    (Read-Field (Join-Path $source $sourceLauncher) $launcherPattern 'EdgeTX source launcher') -ne $version) {
    throw "A packaged launcher or game version differs from $version."
}

$partCount = [int](Read-Field (Join-Path $source $sourceLauncher) 'local sourceParts = tonumber\("([0-9]+)"\)' 'EdgeTX source launcher')
$parts = @(Get-ChildItem -LiteralPath (Join-Path $source $sourceParts) -File)
if ($partCount -lt 1 -or $parts.Count -ne $partCount) { throw 'Wrong number of EdgeTX source parts.' }
$sourceVersion = @()
for ($i = 1; $i -le $partCount; $i++) {
    $name = "$sourceParts/part{0:00}.lua" -f $i
    Require-SameFile $name $source $looseSource
    $match = [regex]::Match([IO.File]::ReadAllText((Join-Path $source $name)), $configPattern)
    if ($match.Success) { $sourceVersion += $match.Groups[1].Value }
}
if ($sourceVersion.Count -ne 1 -or $sourceVersion[0] -ne $version) {
    throw "Packaged EdgeTX source game version differs from $version."
}
Require-SameMedia (Join-Path $dist 'Windows/assets') @((Join-Path $windows 'assets')) @('.png', '.wav', '.bmp')
Require-SameMedia (Join-Path $dist 'EdgeTX/SCRIPTS/GTD') @((Join-Path $radio 'SCRIPTS/GTD'),
    (Join-Path $source 'SCRIPTS/GTD')) @('.png', '.bmp', '.wav', '.bin', '.gtr', '.tsv')
$arcadePath = Join-Path $dist 'Windows/arcade'
$arcadeFiles = @(Get-ChildItem -LiteralPath $arcadePath -Filter '*.lua' -File -ErrorAction SilentlyContinue)
if ($arcadeFiles.Count) {
    Require-SameMedia $arcadePath @((Join-Path $windows 'arcade'), (Join-Path $radio 'SCRIPTS/GTD/arcade'),
        (Join-Path $source 'SCRIPTS/GTD/arcade')) @('.lua', '.txt')
    foreach ($module in $arcadeFiles) {
        Require-SameFile "SCRIPTS/GTD/arcade/$($module.BaseName).luac" $radio (Join-Path $dist 'EdgeTX')
    }
    Require-SameMedia (Join-Path $radio 'SCRIPTS/GTD/arcade') @((Join-Path $installed 'SCRIPTS/GTD/arcade')) @('.lua', '.luac', '.txt')
    $radioAssets = Join-Path $radio 'SCRIPTS/GTD'
    $backdrops = @(Get-ChildItem -LiteralPath (Join-Path $windows 'assets') -File -Filter '*.bmp' |
        Where-Object { $_.BaseName -cmatch '^arcade_bad-reflex_[0-9a-f]{16}_backdrop-[a-z0-9-]+$' })
    if ($arcadeFiles.Name -cmatch '^bad-reflex-[0-9a-f]{16}\.lua$') {
        $laterMedia = '^arcade_bad-reflex_[0-9a-f]{16}_(?:chapter-menu|(?:backdrop-)?encore-[a-z0-9_-]+|backdrop-(?:finish-bell|finish-dawn|signal-hall|undertone-lock)(?:_sd)?(?:_[0-9]{3})?)\.bmp$'
        foreach ($directory in @((Join-Path $windows 'assets'), $radioAssets, (Join-Path $source 'SCRIPTS/GTD'))) {
            if ((Get-ChildItem -LiteralPath $directory -File -Filter '*.bmp').Name -cmatch $laterMedia) {
                throw 'A later-chapter Bad Reflex bitmap was included in the Chapter 1 cabinet.'
            }
        }
        if (Select-String -LiteralPath (Join-Path $windows 'game.lua') -Pattern '^\["encore-[a-z0-9-]+"\]="arc_sfx_' -Quiet) {
            throw 'A later-chapter Bad Reflex cue was included in the Chapter 1 cabinet.'
        }
        foreach ($card in 'cabinet-last-fuse', 'cabinet-standalone') {
            if (-not ($backdrops.BaseName -cmatch "^arcade_bad-reflex_[0-9a-f]{16}_backdrop-$card$")) {
                throw "Bad Reflex ending artwork is missing from the package: $card."
            }
        }
        Write-Output 'PASS all three ZIPs ship Chapter 1 of Bad Reflex with its two ending cards'
    }
    foreach ($scene in $backdrops) {
        if (Test-Path -LiteralPath (Join-Path $radioAssets $scene.Name)) {
            throw "A full Windows backdrop was included in the radio package: $($scene.Name)."
        }
        foreach ($height in 320, 160) {
            $suffix = if ($height -eq 160) { '_sd' } else { '' }
            for ($top = 0; $top -lt $height; $top += 16) {
                $band = '{0}{1}_{2:000}.bmp' -f $scene.BaseName, $suffix, $top
                if (Test-Path -LiteralPath (Join-Path $windows "assets/$band")) {
                    throw "A radio backdrop band was included in the Windows package: $band."
                }
                Require-SameFile $band (Join-Path $installed 'SCRIPTS/GTD') $radioAssets
            }
        }
    }
    if ($backdrops.Count) {
        Write-Output 'PASS Bad Reflex backdrops ship as full images on Windows and full and compact bands on EdgeTX'
    }
    $cabinetSounds = @(Get-ChildItem -LiteralPath $radioAssets -File -Filter '*.wav' |
        Where-Object { $_.Name -cmatch '^arc(?:_sfx_|ade_)' })
    foreach ($cue in $cabinetSounds) {
        if ($cue.Name -cnotmatch '^arc_sfx_[0-9a-f]{16}\.wav$' -or "/SCRIPTS/GTD/$($cue.Name)".Length -gt 42) {
            throw "Arcade sound path exceeds the EdgeTX Lua audio budget: $($cue.Name)."
        }
        Require-SameFile $cue.Name (Join-Path $windows 'assets') $radioAssets
        Require-SameFile $cue.Name (Join-Path $installed 'SCRIPTS/GTD') $radioAssets
    }
    if ($cabinetSounds.Count) {
        Write-Output 'PASS cabinet cues share identical WAV bytes and fit the EdgeTX Lua audio path budget'
    }
    Write-Output 'PASS the EdgeTX installer copies and verifies every cabinet module, bytecode file, and license'
}
Require-SameFile 'SCRIPTS/GTD/FONT-LICENSES.txt' $radio (Join-Path $dist 'EdgeTX')
Require-SameFile 'SCRIPTS/GTD/FONT-LICENSES.txt' $source $radio
Require-SameFile 'SCRIPTS/GTD/LICENSE.txt' $radio (Join-Path $dist 'EdgeTX')
Require-SameFile 'SCRIPTS/GTD/LICENSE.txt' $source $radio
if ((Get-FileHash -LiteralPath (Join-Path $root 'LICENSE')).Hash -ne
    (Get-FileHash -LiteralPath (Join-Path $windows 'LICENSE.txt')).Hash -or
    (Get-FileHash -LiteralPath (Join-Path $windows 'LICENSE.txt')).Hash -ne
    (Get-FileHash -LiteralPath (Join-Path $radio 'SCRIPTS/GTD/LICENSE.txt')).Hash) {
    throw 'Project license differs across packages.'
}
$languageCount = @(Import-Csv -LiteralPath (Join-Path $root 'tools/languages.tsv') -Delimiter '|').Count
for ($index = 0; $index -lt $languageCount; $index++) {
    $name = 'SCRIPTS/GTD/gtd-font-{0:00}.bin' -f $index
    Require-SameFile $name $radio (Join-Path $dist 'EdgeTX')
    Require-SameFile $name $source $radio
    if ($index -gt 0) {
        $catalog = 'SCRIPTS/GTD/gtd-locale-{0:00}.tsv' -f $index
        Require-SameFile $catalog $radio (Join-Path $dist 'EdgeTX')
        Require-SameFile $catalog $source $radio
    }
}
Write-Output "PASS version $version in the Windows, standard EdgeTX and source EdgeTX ZIPs"
Write-Output 'PASS packaged game files, launchers, bytecode and all shipped media match the loose build'

if (-not ('Gtd.PackageIcons' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Gtd
{
    public static class PackageIcons
    {
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        private static extern uint ExtractIconExW(string file, int index, [Out] IntPtr[] large, [Out] IntPtr[] small, uint count);
        [DllImport("user32.dll")]
        private static extern bool DestroyIcon(IntPtr icon);

        public static bool CanExtract(string file)
        {
            if (ExtractIconExW(file, -1, null, null, 0) != 1) return false;
            var large = new IntPtr[1];
            var small = new IntPtr[1];
            try
            {
                ExtractIconExW(file, 0, large, small, 1);
                return large[0] != IntPtr.Zero && small[0] != IntPtr.Zero;
            }
            finally
            {
                if (large[0] != IntPtr.Zero) DestroyIcon(large[0]);
                if (small[0] != IntPtr.Zero) DestroyIcon(small[0]);
            }
        }
    }
}
'@
}
if (-not [Gtd.PackageIcons]::CanExtract($exe)) { throw 'Windows could not extract the small and large application icons.' }
$icon = [Reflection.Assembly]::LoadFile($exe).GetManifestResourceStream('GrandTheftDrone.ico')
if (-not $icon) { throw 'The Windows executable is missing its embedded form icon.' }
try {
    $iconPath = Join-Path $root 'assets/title/grand-theft-drone.ico'
    if ((Get-FileHash -InputStream $icon).Hash -ne (Get-FileHash -LiteralPath $iconPath).Hash) {
        throw 'The embedded Windows form icon differs from the source artwork.'
    }
} finally {
    $icon.Dispose()
}
Write-Output 'PASS Windows shell icon extraction and embedded form icon'
