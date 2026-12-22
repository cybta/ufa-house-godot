@echo off
rem Same as run_game.cmd, but draws the 3D view at 67% resolution and sharpens it up: smoother, slightly softer.
rem Takes the same options. Change the number below for another trade-off (0.5 to 1).
setlocal
set "UFA_RENDER_SCALE=0.67"
call "%~dp0run_game.cmd" %*
exit /b %ERRORLEVEL%
