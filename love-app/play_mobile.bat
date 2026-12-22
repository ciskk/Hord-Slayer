@echo off
set "LOVE_EXE=%~dp0packaging\build\dev-runtime\love.exe"
if not exist "%LOVE_EXE%" set "LOVE_EXE=C:\src\love\love.exe"
start "" "%LOVE_EXE%" "%~dp0." --res=390x844
