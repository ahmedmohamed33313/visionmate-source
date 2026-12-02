@echo off
title VisionMate Backend
cd /d "%~dp0"
echo ==============================================
echo   VisionMate backend - one click setup and run
echo ==============================================
echo.

set "PY="
where py >nul 2>nul && set "PY=py -3"
if not defined PY (
  where python >nul 2>nul && set "PY=python"
)
if defined PY (
  %PY% --version >nul 2>nul || set "PY="
)
if not defined PY goto nopython

if exist "venv\Scripts\python.exe" goto havevenv
echo [1/4] Creating a private Python environment (one time)...
%PY% -m venv venv
if errorlevel 1 goto fail
:havevenv

if exist "venv\deps_ok.txt" goto havedeps
echo [2/4] Installing the packages (one time, needs internet, about 1-2 minutes)...
"venv\Scripts\python.exe" -m pip install --upgrade pip >nul 2>nul
"venv\Scripts\python.exe" -m pip install -r requirements-run.txt
if errorlevel 1 goto fail
>"venv\deps_ok.txt" echo ok
:havedeps

if not exist ".env" copy ".env.example" ".env" >nul
findstr /R /C:"^GEMINI_API_KEY=." ".env" >nul 2>nul
if not errorlevel 1 goto havekey
echo.
echo [3/4] AI key (free). Get one at https://aistudio.google.com/apikey
echo       Type or paste it here on THIS PC. Do not send it to anyone.
echo       Press Enter to skip (the app will then say the AI is not configured).
set "GKEY="
set /p "GKEY=Gemini key: "
if defined GKEY (
  >> ".env" echo.
  >> ".env" echo GEMINI_API_KEY=%GKEY%
  echo Saved to .env on this PC only.
)
:havekey

echo.
echo [4/4] Preparing the database...
"venv\Scripts\python.exe" manage.py migrate --noinput
if errorlevel 1 goto fail

echo.
echo ==============================================
echo   Backend is starting. In the VisionMate app:
echo   Login screen -^> "Server" -^> type ONE of:
echo.
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { '       http://' + $_.IPAddress + ':8000' }"`) do echo %%i
echo.
echo   (use the one that starts like 192.168...; phone and PC on the same Wi-Fi)
echo   If Windows asks about the firewall, click "Allow access".
echo   Keep this window open while you use the app. Close it to stop.
echo ==============================================
echo.
"venv\Scripts\python.exe" manage.py runserver 0.0.0.0:8000
goto end

:nopython
echo Python was not found on this PC.
echo Trying to install it automatically (free)...
where winget >nul 2>nul
if errorlevel 1 goto manualpython
winget install -e --id Python.Python.3.12 --accept-source-agreements --accept-package-agreements
echo.
echo If the install finished, CLOSE this window and double-click run_backend.bat again.
goto end

:manualpython
echo Please install Python 3.12 from https://www.python.org/downloads/
echo IMPORTANT: tick "Add python.exe to PATH" on the first screen.
echo Then double-click run_backend.bat again.
goto end

:fail
echo.
echo Something failed. Take a photo of this window and send it.

:end
echo.
pause
