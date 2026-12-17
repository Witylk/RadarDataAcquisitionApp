@echo off
setlocal
pushd "%~dp0" || exit /b 1
set "src=Firmware\Jupiter.axf"
set "dst=keilV_project\Objects\Jupiter.axf"
if not exist "%src%" goto failed
if not exist "keilV_project\Jupiter.uvprojx" goto failed
if not exist "keilV_project\Objects" mkdir "keilV_project\Objects"
if not exist "%dst%" copy /b /-y "%src%" "%dst%" <nul >nul
fc /b "%src%" "%dst%" >nul
if errorlevel 1 goto failed
echo Ready. Open keilV_project\Jupiter.uvprojx in Keil. No hardware was written.
popd
if /i not "%~1"=="--quiet" pause
exit /b 0
:failed
echo Missing files or a different build already exists. Back up Objects and retry.
echo No existing firmware was replaced. No hardware was written.
popd
if /i not "%~1"=="--quiet" pause
exit /b 1
