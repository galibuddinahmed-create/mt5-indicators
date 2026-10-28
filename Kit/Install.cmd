@echo off
rem Double-click to install this kit into every MT5 terminal on this PC.
rem Arguments pass through, e.g. Install.cmd -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
pause
