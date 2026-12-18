@echo off
setlocal
set "SCRIPT=%~dp0install.ps1"
if exist "%SCRIPT%" goto :run
set "SCRIPT=%TEMP%\wsl-print3d-install.ps1"
echo Downloading the installer...
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/viicslen-nix/wsl-print3d/releases/latest/download/install.ps1' -OutFile $env:SCRIPT"
if errorlevel 1 goto :fail
:run
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %*
if errorlevel 1 goto :fail
echo.
pause
exit /b 0
:fail
echo.
echo Installation failed. Read the message above.
pause
exit /b 1
