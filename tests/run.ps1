[CmdletBinding()]
param(
    [string]$OutputRoot,
    [string]$EdgeTXGamesTrace,
    [ValidateSet('all', 'packages', 'gameplay', 'clips', 'encounters', 'underground', 'expansion',
        'rc', 'airspace', 'county', 'campaign', 'presentation', 'story', 'mavix', 'arcade',
        'bad_reflex_cabinet', 'edgetx_models', 'native', 'windows_input', 'season')]
    [string[]]$Suite = @('all')
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutputRoot) { $OutputRoot = $root }
$OutputRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputRoot)
$dist = Join-Path $OutputRoot 'dist'
$build = Join-Path $OutputRoot '.build'
$qa = Join-Path $build ('qa-' + [guid]::NewGuid().ToString('N'))
$runner = Join-Path $build 'gtd-tool.exe'
$radioLua = Join-Path $root '.build/edgetx-lua-5.3.6/lua.exe'
$desktop = 'gameplay', 'clips', 'encounters', 'underground', 'expansion', 'rc', 'airspace', 'county',
    'campaign', 'presentation', 'story', 'mavix', 'arcade', 'bad_reflex_cabinet'
if ('all' -in $Suite) { $Suite = @('packages') + $desktop + @('edgetx_models', 'season', 'native', 'windows_input') }
if ($EdgeTXGamesTrace) {
    if ('windows_input' -notin $Suite) { throw '-EdgeTXGamesTrace requires the windows_input suite.' }
    $EdgeTXGamesTrace = (Resolve-Path -LiteralPath $EdgeTXGamesTrace).ProviderPath
    $template = Join-Path $dist 'Windows/TEMPLATES/EdgeTX Games/EdgeTX Games.yml'
    $templateHash = (Get-FileHash -LiteralPath $template -Algorithm SHA256).Hash
    $traceHeaders = @(Select-String -LiteralPath $EdgeTXGamesTrace -Pattern '^TEMPLATE\b')
    if ($traceHeaders.Count -ne 1 -or $traceHeaders[0].Line -ine "TEMPLATE $templateHash") {
        throw 'The observed mixer trace must identify the current EdgeTX Games template by SHA-256.'
    }
}
$playSuites = @($desktop | Where-Object { $_ -in $Suite })
if ($playSuites.Count -and -not (Test-Path -LiteralPath $runner -PathType Leaf)) {
    throw 'Build the Windows runtime with tools/build.ps1 using the same -OutputRoot.'
}
if (('edgetx_models' -in $Suite -or 'native' -in $Suite -or 'season' -in $Suite) -and
    -not (Test-Path -LiteralPath $radioLua -PathType Leaf)) {
    throw 'Build the EdgeTX Lua toolchain with tools/build.ps1 before running native tests.'
}
New-Item -ItemType Directory -Path $qa, $dist -Force | Out-Null
$results = Join-Path $dist 'test-results.txt'
"Test suites: " + ($Suite -join ', ') | Out-File -LiteralPath $results

function Invoke-Test([string]$Name, [string]$Program, [string[]]$Arguments) {
    & $Program @Arguments | Tee-Object -FilePath $results -Append
    if ($LASTEXITCODE -ne 0) { throw "$Name failed. Test artifacts are in $qa." }
}

$verifyPackages = 'packages' -in $Suite -or 'native' -in $Suite
$windows = Join-Path $dist 'Windows'
if ($verifyPackages) {
    & (Join-Path $PSScriptRoot 'verify-packages.ps1') -OutputRoot $OutputRoot -Destination $qa |
        Tee-Object -FilePath $results -Append
    $windows = Join-Path $qa 'Windows'
}
foreach ($name in $playSuites) {
    Invoke-Test $name $runner @('--root', $windows, '--saves', $qa, '--script', (Join-Path $PSScriptRoot "$name.lua"))
}
if ('edgetx_models' -in $Suite) {
    Invoke-Test 'RF model suggestion tests' $radioLua @((Join-Path $PSScriptRoot 'edgetx_models.lua'),
        (Join-Path $root 'src/platform/edgetx_models.lua'))
}
if ('season' -in $Suite) {
    Invoke-Test 'Seasonal park dates' $radioLua @((Join-Path $PSScriptRoot 'season.lua'),
        (Join-Path $root 'src/world/season.lua'))
}
if ('native' -in $Suite) {
    $desktopBundle = (Join-Path $windows 'game.lua').Replace('\', '/')
    $source = (Join-Path $qa 'SourceRadio').Replace('\', '/')
    Invoke-Test 'Packaged native tool tests' $radioLua @((Join-Path $PSScriptRoot 'native.lua'), $desktopBundle, $source)
}
if ('windows_input' -in $Suite) {
    if (-not (Test-Path -LiteralPath (Join-Path $windows 'game.lua') -PathType Leaf) -or
        -not (Test-Path -LiteralPath (Join-Path $windows 'lua53.dll') -PathType Leaf)) {
        throw 'Build the Windows runtime with tools/build.ps1 before replaying controller input.'
    }
    $csc = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    $inputTest = Join-Path $qa 'gtd-input-test.exe'
    $hostSources = (Get-ChildItem -LiteralPath (Join-Path $root 'desktop') -File -Filter '*.cs').FullName
    $manifest = Join-Path $root 'desktop/utf8.manifest'
    $arguments = @('/nologo', '/platform:x64', '/main:WindowsInputTest', '/reference:System.Windows.Forms.dll',
        '/reference:System.Drawing.dll', "/win32manifest:$manifest", "/out:$inputTest",
        (Join-Path $PSScriptRoot 'windows_input.cs')) + $hostSources
    Invoke-Test 'Windows controller test build' $csc $arguments
    Copy-Item -LiteralPath (Join-Path $windows 'lua53.dll') -Destination $qa
    $replayArgs = @($qa, $windows, (Join-Path $PSScriptRoot 'windows_input_replay.lua'))
    if ($EdgeTXGamesTrace) { $replayArgs += $EdgeTXGamesTrace }
    Invoke-Test 'Windows controller binding and replay tests' $inputTest $replayArgs
}
$captures = Join-Path $qa 'Screenshots'
if (Test-Path -LiteralPath $captures -PathType Container) {
    $out = Join-Path $dist 'Screenshots'
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    Get-ChildItem -LiteralPath $captures -File -Filter '*.png' | Copy-Item -Destination $out -Force
}
