# Records a tour to a 1080p video, frame by frame, so it is smooth on any computer.
#   .\tools\record_tour.ps1                      whole house
#   .\tools\record_tour.ps1 -Tour guest -Fps 60  one room
#   .\tools\record_tour.ps1 -HomeName Bikhanov -Tour open-space
# Tours: house, entrance, open-space, utility, guest, bathroom, office, bedroom-a, bedroom-b, bedroom-c
# Uses your saved floor, entrance and wall choices. Needs ffmpeg for MP4; without it the AVI is kept.
param(
    [ValidateSet('house', 'entrance', 'open-space', 'utility', 'guest', 'bathroom', 'office', 'bedroom-a', 'bedroom-b', 'bedroom-c', 'dining')]
    [string]$Tour = 'house',
    [int]$Fps = 30,
    [string]$Godot = "$env:USERPROFILE\Downloads\godot\Godot_v4.8-stable_win64_console.exe",
    [ValidateSet('Saad', 'Bikhanov')]
    [string]$HomeName = 'Saad'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$folder = Join-Path $project 'captures'
New-Item -ItemType Directory -Force $folder | Out-Null
New-Item -ItemType File -Force (Join-Path $folder '.gdignore') | Out-Null
$scene = 'res://scenes/main.tscn'
$name = $Tour
if ($HomeName -eq 'Bikhanov') {
    $scene = 'res://scenes/douna_house.tscn'
    $name = "bikhanov-$Tour"
}
$avi = Join-Path $folder "$name.avi"
$mp4 = Join-Path $folder "$name.mp4"

& $Godot --path $project --resolution 1920x1080 --fixed-fps $Fps --write-movie $avi $scene -- "--tour=$Tour"
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $avi)) { throw "Godot did not finish the recording." }

if (Get-Command ffmpeg -ErrorAction SilentlyContinue) {
    & ffmpeg -y -loglevel error -i $avi -an -c:v libx264 -crf 17 -preset medium -pix_fmt yuv420p -movflags +faststart $mp4
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg could not make the MP4. The recording is in $avi" }
    Remove-Item $avi
    Write-Output "Saved $mp4"
} else {
    Write-Output "Saved $avi (install ffmpeg to get an MP4)"
}
