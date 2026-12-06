@echo off
rem Double-click to run Akasha with Godot 4.7.
cd /d "%~dp0"
set "GODOT="
for %%G in (godot.exe godot Godot_v4.7.2-stable_win64.exe) do if not defined GODOT for %%P in (%%G) do if not "%%~$PATH:P"=="" set "GODOT=%%~$PATH:P"
if not defined GODOT for %%F in ("%~dp0Godot*.exe") do set "GODOT=%%~fF"
if not defined GODOT (
  echo Godot 4.7 not found. Install it from https://godotengine.org/download, add it to PATH,
  echo or put the Godot .exe in this folder, then run again.
  pause
  exit /b 1
)
rem A fresh clone has no .godot\ (imported fonts, script class cache): import once first.
if not exist ".godot\global_script_class_cache.cfg" (
  echo First run: importing resources...
  start "" /wait "%GODOT%" --headless --path . --import
)
start "" "%GODOT%" --path .
