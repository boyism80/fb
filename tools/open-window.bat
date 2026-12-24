@echo off
setlocal
if not exist "%TEMP%\fb-windows" mkdir "%TEMP%\fb-windows"
if exist "%~dp0..\resources\baram.ico" copy /y "%~dp0..\resources\baram.ico" "%TEMP%\fb-windows\fb.ico" >nul
set "FB_WINDOW_TITLE=%~1"
start "" /D "%~f2" "%~dp0window.lnk"
endlocal
