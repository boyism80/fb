@echo off
setlocal
pushd "%~dp0.."

if exist "assets\.git" (
    git -C assets pull --ff-only
) else (
    git clone https://github.com/boyism80/fb-assets assets
)
if errorlevel 1 goto :Failed

xcopy assets\overlay . /E /Y /I /Q
if errorlevel 1 goto :Failed

popd
exit /b 0

:Failed
popd
exit /b 1
