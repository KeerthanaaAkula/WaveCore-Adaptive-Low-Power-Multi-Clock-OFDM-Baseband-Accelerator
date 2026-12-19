@echo off
setlocal
cd /d "%~dp0"
if not defined VIVADO_BIN if exist D:\2025.2\Vivado\bin\vivado.bat set "VIVADO_BIN=D:\2025.2\Vivado\bin"
set "PATH=%SystemRoot%\System32;%PATH%"
python scripts\run_vivado.py %*
exit /b %ERRORLEVEL%
