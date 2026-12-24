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
rem A fresh download has to be prepared once before it can start.
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
	echo Getting ready for the first launch. This takes about a minute.
	"%GODOT:_win64.exe=_win64_console.exe%" --headless --path "%~dp0." --import >nul 2>&1
)
start "" "%GODOT%" --path "%~dp0."
