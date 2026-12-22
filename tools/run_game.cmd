@echo off
rem Runs the game full screen from a terminal. Script errors and prints show up here.
rem   tools\run_game.cmd                     play (Alt+F4 quits)
rem   tools\run_game.cmd --windowed          play in a window; any other Godot option works too
rem   tools\run_game.cmd --editor            open the project in the editor
rem   tools\run_game.cmd -- --tour=guest     options for the game go after --
rem To use another Godot, set GODOT to the full path of its .exe first.
setlocal
if defined GODOT goto check
set "GODOT=%USERPROFILE%\Downloads\godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64_console.exe"

:check
if exist "%GODOT%" goto run
echo Godot was not found at "%GODOT%"
echo Set GODOT to the full path of the Godot 4.8 .exe and try again.
exit /b 1

:run
set "SCREEN=--fullscreen"
for %%A in (%*) do (
    if /i "%%~A"=="--windowed" set "SCREEN="
    if /i "%%~A"=="-w" set "SCREEN="
    if /i "%%~A"=="--editor" set "SCREEN="
    if /i "%%~A"=="-e" set "SCREEN="
)
"%GODOT%" --path "%~dp0.." %SCREEN% %*
exit /b %ERRORLEVEL%
