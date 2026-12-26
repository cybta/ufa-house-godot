param([ValidatePattern('^[0-9]+\.[0-9]+\.[0-9]+$')][string]$Version = '0.0.1')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (!$godot) {
    $godot = @(
        "$env:USERPROFILE\Downloads\godot\Godot_v4.8-stable_win64_console.exe"
        "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.8-stable_win64_console.exe"
    ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
$compiler = @(
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
    "$([Environment]::GetFolderPath('ProgramFilesX86'))\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (!$godot) { throw 'Set GODOT to the Godot 4.8 console executable.' }
if (!$compiler) { throw 'Install Inno Setup 6 first.' }
$build = Join-Path $PSScriptRoot 'build'
New-Item -ItemType Directory -Force -Path $build | Out-Null
$start = Get-Date
Write-Host "Exporting theHouses $Version for Windows x64"
& $godot --headless --path $root --log-file "$build\export.log" --export-release 'Windows Desktop' "$build\theHouses.exe"
if ($LASTEXITCODE -ne 0) { throw "Godot export failed. See $build\export.log" }
foreach ($file in 'theHouses.exe','theHouses.pck') {
    $item = Get-Item -LiteralPath "$build\$file"
    if (!$item.Length -or $item.LastWriteTime -lt $start) { throw "Missing fresh export of $file" }
}
& $compiler /Q "/DAppVersion=$Version" "$PSScriptRoot\theHouses.iss"
if ($LASTEXITCODE -ne 0) { throw 'Inno Setup failed.' }
Write-Host "Created $PSScriptRoot\Output\theHousesSetup-$Version.exe"
