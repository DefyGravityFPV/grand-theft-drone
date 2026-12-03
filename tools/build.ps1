[CmdletBinding()]
param(
    [string]$Python,
    [switch]$EdgeTXOnly,
    [switch]$SourceOnly,
    [switch]$SkipDownload,
    [string]$OutputRoot,
    [string]$ArcadeRoot,
    [switch]$ReleaseArcade,
    [string]$TemplateZip
)
$ErrorActionPreference = 'Stop'
if ($ReleaseArcade -and $ArcadeRoot) { throw 'Choose -ReleaseArcade or -ArcadeRoot.' }
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutputRoot) { $OutputRoot = $root }
$OutputRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputRoot)
$cache = Join-Path $root '.build'
$work = Join-Path $OutputRoot '.build'
$dist = Join-Path $OutputRoot 'dist'
$windows = Join-Path $dist 'Windows'
if ($SourceOnly) { $EdgeTXOnly = $true }
New-Item -ItemType Directory -Path $work -Force | Out-Null

if (-not $Python) {
    $Python = & (Join-Path $PSScriptRoot 'find-python.ps1') -MinimumMinor 9
}
$pythonArgs = if ((Split-Path -Leaf $Python) -in 'py', 'py.exe') { @('-3') } else { @() }

$luaVersion = '5.3.6'
$luaLibrary = Join-Path $cache 'lua53.dll'

function Initialize-RadioFonts([string]$Directory) {
    New-Item -ItemType Directory -Path $Directory -Force | Out-Null
    $manifest = Import-Csv -LiteralPath (Join-Path $PSScriptRoot 'radio-fonts.tsv') -Delimiter '|'
    foreach ($font in $manifest) {
        $fontPath = Join-Path $Directory $font.File
        if (Test-Path -LiteralPath $fontPath -PathType Leaf) {
            if ((Get-FileHash -LiteralPath $fontPath).Hash -ne $font.Sha256) {
                throw "Radio font cache checksum failed. Remove $fontPath and rebuild."
            }
            continue
        }
        if ($SkipDownload) { throw "Cache the open font $($font.File) first. Run without -SkipDownload or see tools/radio-fonts.tsv." }
        $download = $fontPath + '.' + [Guid]::NewGuid().ToString('N') + '.download'
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $font.Url -OutFile $download -TimeoutSec 60
            if ((Get-FileHash -LiteralPath $download).Hash -ne $font.Sha256) {
                throw "Downloaded radio font checksum failed for $($font.File)."
            }
            try { [IO.File]::Move($download, $fontPath) }
            catch [IO.IOException] {
                if (-not (Test-Path -LiteralPath $fontPath -PathType Leaf) -or
                    (Get-FileHash -LiteralPath $fontPath).Hash -ne $font.Sha256) { throw }
            }
        } finally {
            if (Test-Path -LiteralPath $download -PathType Leaf) { Remove-Item -LiteralPath $download -Force }
        }
    }
}

function Invoke-LuaCompile([string]$Directory, [string]$Script, [string]$VcVars, [string]$Failure) {
    $previousVcVars = $env:GTD_LUA_VCVARS
    Push-Location -LiteralPath $Directory
    try {
        $env:GTD_LUA_VCVARS = $VcVars
        & cmd.exe /d /c $Script
        if ($LASTEXITCODE -ne 0) { throw $Failure }
    } finally {
        $env:GTD_LUA_VCVARS = $previousVcVars
        Pop-Location
    }
}

function Initialize-LuaToolchain {
    param([string]$Cache, [string]$LuaVersion, [string]$LuaLibrary, [switch]$RadioOnly, [switch]$SkipDownload)

    $radioLua = Join-Path $Cache "edgetx-lua-$LuaVersion"
    $radioCompiler = Join-Path $radioLua 'luac.exe'
    $radioRunner = Join-Path $radioLua 'lua.exe'
    $manifestStamp = Join-Path $radioLua 'host-manifest.sha256'
    $manifestHash = (Get-FileHash -LiteralPath (Join-Path $root 'desktop/utf8.manifest')).Hash
    $needRadioLua = -not ((Test-Path -LiteralPath $radioCompiler -PathType Leaf) -and
        (Test-Path -LiteralPath $radioRunner -PathType Leaf) -and
        (Test-Path -LiteralPath $manifestStamp -PathType Leaf) -and
        (Get-Content -LiteralPath $manifestStamp) -eq $manifestHash)
    $needWindowsLua = -not $RadioOnly -and -not (Test-Path -LiteralPath $LuaLibrary -PathType Leaf)
    if (-not ($needRadioLua -or $needWindowsLua)) { return }

    $archive = Join-Path $cache "lua-$luaVersion.tar.gz"
    $sha256 = 'FC5FD69BB8736323F026672B1B7235DA613D7177E72558893A0BDCD320466D60'
    $verifiedArchive = $archive
    $download = $null
    try {
        if (-not (Test-Path -LiteralPath $archive -PathType Leaf)) {
            if ($SkipDownload) { throw "Place the official Lua archive at $archive." }
            $download = "$archive.download"
            Invoke-WebRequest -Uri "https://www.lua.org/ftp/lua-$luaVersion.tar.gz" -OutFile $download
            $verifiedArchive = $download
        }
        if ((Get-FileHash -LiteralPath $verifiedArchive -Algorithm SHA256).Hash -ne $sha256) {
            throw 'The Lua source archive checksum did not match.'
        }
        if ($download) { Move-Item -LiteralPath $download -Destination $archive }
    } finally {
        if ($download -and (Test-Path -LiteralPath $download)) {
            Remove-Item -LiteralPath $download -Force
        }
    }
    & tar.exe -xf $archive -C $cache
    if ($LASTEXITCODE -ne 0) { throw 'Lua extraction failed.' }
    $where = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Microsoft Visual Studio/Installer/vswhere.exe'
    $vs = if (Test-Path -LiteralPath $where) {
        & $where -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    }
    if (-not $vs) { throw 'Visual Studio Build Tools with the C++ x86 and x64 toolchain are required to build Lua.' }
    $sourceFolder = "lua-$LuaVersion\src"
    $src = Join-Path $cache $sourceFolder
    $sources = Get-ChildItem -LiteralPath $src -Filter '*.c'
    $librarySources = $sources | Where-Object { $_.Name -notin 'lua.c','luac.c' }

    if ($needRadioLua) {
        # The 32-bit build matches the Lua integer, number, and size_t fields on EdgeTX radios.
        New-Item -ItemType Directory -Path $radioLua -Force | Out-Null
        # Keep the generated MSVC files independent of the checkout path and code page.
        $sources | ForEach-Object { '"..\' + $sourceFolder + '\' + $_.Name + '"' } |
            Set-Content -LiteralPath (Join-Path $radioLua 'sources.rsp') -Encoding Ascii
        $librarySources | ForEach-Object { $_.BaseName + '.obj' } |
            Set-Content -LiteralPath (Join-Path $radioLua 'objects.rsp') -Encoding Ascii
        $vcvars = Join-Path $vs 'VC/Auxiliary/Build/vcvarsamd64_x86.bat'
        $compile = Join-Path $radioLua 'compile.cmd'
        @'
@echo off
call "%GTD_LUA_VCVARS%" >nul
if errorlevel 1 exit /b 1
cl /nologo /c /O2 /MT /DLUA_32BITS @sources.rsp
if errorlevel 1 exit /b 1
link /nologo /MANIFEST:EMBED /MANIFESTINPUT:..\..\desktop\utf8.manifest /out:luac.staged.exe @objects.rsp luac.obj
if errorlevel 1 exit /b 1
link /nologo /MANIFEST:EMBED /MANIFESTINPUT:..\..\desktop\utf8.manifest /out:lua.staged.exe @objects.rsp lua.obj
exit /b %errorlevel%
'@ | Set-Content -LiteralPath $compile -Encoding Ascii
        Invoke-LuaCompile $radioLua 'compile.cmd' $vcvars '32-bit Lua compiler build failed.'
        Move-Item -LiteralPath (Join-Path $radioLua 'luac.staged.exe') -Destination $radioCompiler -Force
        Move-Item -LiteralPath (Join-Path $radioLua 'lua.staged.exe') -Destination $radioRunner -Force
        Set-Content -LiteralPath $manifestStamp -Value $manifestHash -Encoding Ascii
    }

    if ($needWindowsLua) {
        $vcvars = Join-Path $vs 'VC/Auxiliary/Build/vcvars64.bat'
        $response = Join-Path $cache 'lua-sources.rsp'
        $librarySources | ForEach-Object { '"' + $sourceFolder + '\' + $_.Name + '"' } |
            Set-Content -LiteralPath $response -Encoding Ascii
        $compile = Join-Path $cache 'compile-lua.cmd'
        @'
@echo off
call "%GTD_LUA_VCVARS%" >nul
if errorlevel 1 exit /b 1
cl /nologo /O2 /LD /MT /DLUA_BUILD_AS_DLL /Fe:lua53.staged.dll @lua-sources.rsp
exit /b %errorlevel%
'@ | Set-Content -LiteralPath $compile -Encoding Ascii
        Invoke-LuaCompile $cache 'compile-lua.cmd' $vcvars 'Lua build failed.'
        Move-Item -LiteralPath (Join-Path $cache 'lua53.staged.dll') -Destination $luaLibrary -Force
    }
}

$radioFonts = Join-Path $cache 'radio-fonts'
Initialize-RadioFonts $radioFonts
if (-not $SourceOnly) {
    New-Item -ItemType Directory -Path $cache -Force | Out-Null
    $lockPath = Join-Path $cache 'lua-toolchain.lock'
    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    $cacheLock = $null
    while (-not $cacheLock) {
        try {
            $cacheLock = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        } catch [IO.IOException] {
            if (($_.Exception.HResult -band 0xffff) -notin 32, 33) { throw }
            if ([DateTime]::UtcNow -ge $deadline) { throw 'The Lua toolchain cache is in use. Retry after the other build completes.' }
            Start-Sleep -Milliseconds 200
        }
    }
    try {
        Initialize-LuaToolchain -Cache $cache -LuaVersion $luaVersion -LuaLibrary $luaLibrary -RadioOnly:$EdgeTXOnly -SkipDownload:$SkipDownload
    } finally {
        $cacheLock.Dispose()
    }
}

if (-not $EdgeTXOnly) {
    New-Item -ItemType Directory -Path $windows -Force | Out-Null
    $csc = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    $hostSources = (Get-ChildItem -LiteralPath (Join-Path $root 'desktop') -Filter '*.cs').FullName
    $gameConfig = Get-Content -LiteralPath (Join-Path $root 'src/config.lua') -Raw
    $buildVersion = [regex]::Match($gameConfig, '\bversion\s*=\s*"(\d{1,4}\.\d{1,4}\.\d{1,4})"').Groups[1].Value
    if (-not $buildVersion) { throw 'Windows support report needs a numeric game version.' }
    $assemblyVersionSource = Join-Path $work 'WindowsBuildVersion.cs'
    Set-Content -LiteralPath $assemblyVersionSource -Encoding Ascii -Value "[assembly: System.Reflection.AssemblyVersion(`"$buildVersion.0`")]"
    $hostSources += $assemblyVersionSource
    $portable = Join-Path $windows 'GrandTheftDrone.exe'
    $headless = Join-Path $work 'gtd-tool.exe'
    $icon = Join-Path $root 'assets/title/grand-theft-drone.ico'
    $manifest = Join-Path $root 'desktop/utf8.manifest'
    $options = @('/nologo', '/optimize+', '/platform:x64', '/reference:System.Drawing.dll',
        '/reference:System.Windows.Forms.dll', "/win32manifest:$manifest")
    & $csc @options /target:winexe "/out:$portable" "/win32icon:$icon" "/resource:$icon,GrandTheftDrone.ico" @hostSources
    if ($LASTEXITCODE -ne 0) { throw 'Windows build failed.' }
    & $csc @options /target:exe "/out:$headless" @hostSources
    if ($LASTEXITCODE -ne 0) { throw 'Headless runner build failed.' }
    if ($work -ine $cache) { Copy-Item -LiteralPath $luaLibrary -Destination $work -Force }
    Copy-Item -LiteralPath $luaLibrary -Destination $windows -Force
    Copy-Item -LiteralPath (Join-Path $root 'desktop/LUA-LICENSE.txt') -Destination $windows -Force
}

$buildArgs = @((Join-Path $PSScriptRoot 'build.py'), '--output-root', $OutputRoot, '--radio-fonts', $radioFonts)
if ($ArcadeRoot) { $buildArgs += @('--arcade-root', $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ArcadeRoot)) }
if ($ReleaseArcade) { $buildArgs += '--release-arcade' }
if ($SkipDownload) { $buildArgs += '--skip-arcade-download', '--skip-template-download' }
if ($TemplateZip) {
    $buildArgs += @('--template-zip', (Resolve-Path -LiteralPath $TemplateZip -ErrorAction Stop).ProviderPath)
}
if ($SourceOnly) { $buildArgs += '--source-only' }
elseif ($EdgeTXOnly) { $buildArgs += '--edgetx-only' }
& $Python @pythonArgs @buildArgs
if ($LASTEXITCODE -ne 0) { throw 'Asset generation or packaging failed.' }
Write-Output "Source-only EdgeTX SD package: $(Join-Path $dist 'Grand-Theft-Drone-EdgeTX-Source.zip')"
if (-not $SourceOnly) { Write-Output "EdgeTX SD package: $(Join-Path $dist 'Grand-Theft-Drone-EdgeTX.zip')" }
if (-not $EdgeTXOnly) { Write-Output "Windows player ZIP: $(Join-Path $dist 'Grand-Theft-Drone-Windows.zip')" }
