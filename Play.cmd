@echo off
setlocal
set "GODOT="
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v*_win64.exe") do set "GODOT=%%F"
if not defined GODOT (
	echo Silent Partner needs Godot 4.8. Install it with:
	echo     winget install GodotEngine.GodotEngine
	pause
	exit /b 1
)
rem New sounds, pictures, models and scripts have to be prepared once before the game can use them: after a fresh
rem download, and after an update. So list what is here now and compare it with the list from the last time.
set "NOW=%TEMP%\silent-partner-%RANDOM%.txt"
set "READY=%~dp0.godot\prepared.txt"
(
	for /r "%~dp0audio" %%F in (*) do if /i not "%%~xF"==".import" echo %%~zF %%~tF %%F
	for /r "%~dp0models" %%F in (*) do if /i not "%%~xF"==".import" echo %%~zF %%~tF %%F
	for /r "%~dp0ui" %%F in (*) do if /i not "%%~xF"==".import" echo %%~zF %%~tF %%F
	for /r "%~dp0scripts" %%F in (*.gd) do echo %%F
	for /r "%~dp0shaders" %%F in (*.glsl) do echo %%F
) > "%NOW%"
fc /b "%NOW%" "%READY%" >nul 2>&1
if errorlevel 1 (
	echo Getting the game ready. This takes about a minute the first time, and less after an update.
	"%GODOT:_win64.exe=_win64_console.exe%" --headless --path "%~dp0." --import >nul 2>&1
	if not errorlevel 1 copy /y "%NOW%" "%READY%" >nul
)
del "%NOW%" >nul 2>&1
start "" "%GODOT%" --path "%~dp0."
