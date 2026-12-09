@echo off
setlocal

set "PROJECT_NAME=SimpleSC"
set "PACKAGE_NAME=NSIS_Simple_Service_Plugin"
set "DIST_DIR=%~dp0dist"
set "ANSI_OUTPUT_DIR=%~dp0output\ansi"
set "UNICODE_OUTPUT_DIR=%~dp0output\unicode"

set "VERSION=%~1"
set "ANSI_PACKAGE=%DIST_DIR%\%PACKAGE_NAME%_%VERSION%_ANSI.zip"
set "UNICODE_PACKAGE=%DIST_DIR%\%PACKAGE_NAME%_%VERSION%_Unicode.zip"
set "RELEASE_NOTES=%DIST_DIR%\release-notes-%VERSION%.md"

if "%VERSION%"=="" (
  echo Usage: release.bat version, for example: release.bat 1.31
  goto failed
)

if not "%~2"=="elevated" (
  net session >nul 2>&1
  if errorlevel 1 (
    echo The tests need administrator rights. Restarting this script elevated...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "try { $process = Start-Process -FilePath '%~f0' -ArgumentList '%VERSION% elevated' -Verb RunAs -Wait -PassThru; exit $process.ExitCode } catch { Write-Host $_.Exception.Message; exit 1223 }"
    if errorlevel 2 goto failed
    exit /b
  )
)

echo === Building and testing the ANSI plugin
call "%~dp0build-delphi6.bat" nopause
if errorlevel 1 goto failed

echo.
echo === Building and testing the Unicode plugin
call "%~dp0build-delphi13.bat" nopause
if errorlevel 1 goto failed

echo.
echo === Checking the signatures of the DLLs
powershell -NoProfile -Command "$notValid = Get-AuthenticodeSignature -LiteralPath '%ANSI_OUTPUT_DIR%\%PROJECT_NAME%.dll', '%UNICODE_OUTPUT_DIR%\%PROJECT_NAME%.dll' | Where-Object Status -ne 'Valid'; if ($notValid) { $notValid | Format-Table -AutoSize Path, Status, StatusMessage; exit 1 }"
if errorlevel 1 (
  echo The DLLs are not validly signed. Set CODE_SIGNING=1 in the build scripts.
  goto failed
)

echo.
echo === Creating the release packages
if not exist "%DIST_DIR%" mkdir "%DIST_DIR%"
if exist "%ANSI_PACKAGE%" del "%ANSI_PACKAGE%"
if exist "%UNICODE_PACKAGE%" del "%UNICODE_PACKAGE%"

tar -a -c -f "%ANSI_PACKAGE%" -C "%ANSI_OUTPUT_DIR%" %PROJECT_NAME%.dll -C "%~dp0." License.txt README.md
if errorlevel 1 goto failed
tar -a -c -f "%UNICODE_PACKAGE%" -C "%UNICODE_OUTPUT_DIR%" %PROJECT_NAME%.dll -C "%~dp0." License.txt README.md
if errorlevel 1 goto failed

tar -t -f "%ANSI_PACKAGE%"
tar -t -f "%UNICODE_PACKAGE%"

echo.
echo Created "%ANSI_PACKAGE%"
echo Created "%UNICODE_PACKAGE%"
if not exist "%RELEASE_NOTES%" echo Release notes missing: "%RELEASE_NOTES%"

if "%~2"=="elevated" pause
exit /b 0

:failed
pause
exit /b 1
