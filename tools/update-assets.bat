@echo off
setlocal
pushd "%~dp0.."

if exist "assets\.git" (
    git -C assets pull --ff-only
) else (
    git clone https://github.com/boyism80/fb-assets assets
)
if errorlevel 1 goto :Failed

call tools\place-assets.bat
if errorlevel 1 goto :Failed

popd
exit /b 0

:Failed
popd
exit /b 1
