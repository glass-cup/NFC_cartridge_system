@echo off
setlocal

echo === NFC Cartridge Daemon Installer (Windows, Serial) ===
echo.

:: ── Check Python ──────────────────────────────────────────────────────
where python >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] Python not found.
    echo         Install Python 3 from https://www.python.org/downloads/
    echo         and make sure "Add Python to PATH" is checked.
    pause
    exit /b 1
)

:: ── Install pyserial ──────────────────────────────────────────────────
echo [1/3] Installing Python dependency (pyserial)...
python -m pip install --upgrade pyserial
if %errorlevel% neq 0 (
    echo [ERROR] Failed to install pyserial.
    pause
    exit /b 1
)

:: ── Install daemon script ─────────────────────────────────────────────
echo [2/3] Installing daemon script...
set "INSTALL_DIR=%LOCALAPPDATA%\nfc-cartridge"
if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
copy /Y "%~dp0nfc-cartridge-daemon.py" "%INSTALL_DIR%\nfc-cartridge-daemon.py" >nul
if %errorlevel% neq 0 (
    echo [ERROR] Failed to copy daemon script.
    pause
    exit /b 1
)

:: ── Create startup shortcut ───────────────────────────────────────────
echo [3/3] Adding to user startup...
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "LAUNCHER=%INSTALL_DIR%\run-daemon.vbs"

> "%LAUNCHER%" (
    echo Set WshShell = CreateObject^("WScript.Shell"^)
    echo WshShell.Run "pythonw ""%INSTALL_DIR%\nfc-cartridge-daemon.py""", 0, False
)

copy /Y "%LAUNCHER%" "%STARTUP%\nfc-cartridge-daemon.vbs" >nul

echo.
echo === Done ===
echo.
echo   Installed to: %INSTALL_DIR%
echo   Auto-start:   %STARTUP%\nfc-cartridge-daemon.vbs
echo.
echo   The daemon will start automatically at login.
echo   To start it now, run:
echo     python "%INSTALL_DIR%\nfc-cartridge-daemon.py"
echo.
echo   Logs: %%TEMP%%\nfc-cartridge.log
echo.
pause
