@echo off
setlocal

echo === NFC Cartridge Daemon Uninstaller (Windows) ===
echo.

set "INSTALL_DIR=%LOCALAPPDATA%\nfc-cartridge"
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "STARTUP_VBS=%STARTUP%\nfc-cartridge-daemon.vbs"
set "LOG_FILE=%TEMP%\nfc-cartridge.log"

echo [1/3] Removing startup entry...
if exist "%STARTUP_VBS%" (
    del /Q "%STARTUP_VBS%"
    echo       Removed: %STARTUP_VBS%
) else (
    echo       No startup entry found.
)

echo [2/3] Stopping running daemon (if any)...
:: The daemon runs as pythonw.exe; this attempts to stop only our installed copy.
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "Get-CimInstance Win32_Process -Filter \"Name='pythonw.exe' or Name='python.exe'\" | " ^
  "Where-Object { $_.CommandLine -and $_.CommandLine -like '*nfc-cartridge-daemon.py*' } | " ^
  "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue; Write-Host ('      Stopped PID ' + $_.ProcessId) }" 2>nul

echo [3/3] Removing installed files...
if exist "%INSTALL_DIR%" (
    rmdir /S /Q "%INSTALL_DIR%"
    echo       Removed: %INSTALL_DIR%
) else (
    echo       No install directory found.
)

echo.
echo === Done ===
echo.
echo   Note: Python package 'pyserial' was not removed (it may be used by other software).
echo   Note: Log file was not removed: %LOG_FILE%
echo.
pause
