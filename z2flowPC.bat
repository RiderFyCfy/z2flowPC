@echo off
chcp 65001 >nul 2>&1
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "PS_SCRIPT=%SCRIPT_DIR%z2flowPC.ps1"

if not exist "%PS_SCRIPT%" (
    echo [ERROR] File not found: "%PS_SCRIPT%"
    pause
    exit /b 1
)

:: Check for Administrator privileges
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator privileges...
    set "Z2_PS=%PS_SCRIPT%"
    set "Z2_ARGS=%*"
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$q=[char]34; $al='-NoProfile -ExecutionPolicy Bypass -File ' + $q + $env:Z2_PS + $q; if ($env:Z2_ARGS) { $al += ' ' + $env:Z2_ARGS }; Start-Process -FilePath 'powershell.exe' -ArgumentList $al -Verb RunAs"
    exit /b %errorlevel%
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
exit /b %errorlevel%
