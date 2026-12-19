@echo off
call "C:\Program Files\Microsoft Visual Studio\2022\Professional\VC\Auxiliary\Build\vcvars64.bat" >nul
cd /d "%~dp0"
cl /nologo /O2 /MT /EHsc /std:c++20 /I ..\..\include /I ..\..\dependency\include luarun.cpp ..\..\server\bot\src\crew\activity.cpp ..\..\server\bot\src\crew\danger.cpp ..\..\server\bot\src\crew\legs.cpp ..\..\server\bot\src\crew\perch.cpp ..\..\server\bot\src\crew\press.cpp ..\..\server\bot\src\crew\sheet.cpp /Fe:luarun.exe /link ..\..\dependency\lib\lua.lib ..\..\dependency\lib\jsoncpp.lib winmm.lib
