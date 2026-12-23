@echo off
python "%~dp0luarun\server.py" --measurers 0.0.0.0:8093 --allow 192.168.0.180/30 %*
