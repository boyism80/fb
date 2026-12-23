@echo off
setlocal
pushd "%~dp0.."

robocopy assets\overlay\resources\maps resources\maps /MIR /MT /NFL /NDL /NJH /NP
if errorlevel 8 goto :Failed

robocopy assets\overlay . /E /NFL /NDL /NJH /NP
if errorlevel 8 goto :Failed

robocopy resources\meta server\game Meta.dat SObj.tbl /NFL /NDL /NJH /NP
if errorlevel 8 goto :Failed

robocopy resources\meta server\login Meta.dat /NFL /NDL /NJH /NP
if errorlevel 8 goto :Failed

popd
exit /b 0

:Failed
popd
exit /b 1
