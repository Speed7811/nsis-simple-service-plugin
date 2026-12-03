@echo off
setlocal

set "PROJECT_NAME=SimpleSC"
set "PACKAGE_NAME=NSIS_Simple_Service_Plugin"
set "REPOSITORY_URL=https://github.com/Speed7811/nsis-simple-service-plugin"
set "SIGN_DESCRIPTION=SimpleSC - NSIS Service Control Plugin"
set "SIGN_DLLS=1"
set "CERTIFICATE_THUMBPRINT="
set "TIMESTAMP_URL=http://timestamp.digicert.com"
set "SIGNTOOL="
set "WINDOWS_KITS_BIN=%ProgramFiles(x86)%\Windows Kits\10\bin"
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

if "%SIGN_DLLS%"=="1" if "%CERTIFICATE_THUMBPRINT%"=="" (
  echo No signing certificate configured.
  echo Set CERTIFICATE_THUMBPRINT at the top of this script, or SIGN_DLLS=0 for an unsigned test release.
  goto failed
)

if "%SIGN_DLLS%"=="1" if "%SIGNTOOL%"=="" (
  for /d %%D in ("%WINDOWS_KITS_BIN%\10.*") do if exist "%%D\x64\signtool.exe" set "SIGNTOOL=%%D\x64\signtool.exe"
)

if "%SIGN_DLLS%"=="1" if not exist "%SIGNTOOL%" (
  echo signtool.exe not found. Install the Windows SDK or set SIGNTOOL at the top of this script.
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

if "%SIGN_DLLS%"=="1" (
  set "CERTIFICATE_THUMBPRINT=%CERTIFICATE_THUMBPRINT: =%"
)

if "%SIGN_DLLS%"=="1" (
  powershell -NoProfile -Command "if ((Test-Path 'Cert:\CurrentUser\My\%CERTIFICATE_THUMBPRINT%') -or (Test-Path 'Cert:\LocalMachine\My\%CERTIFICATE_THUMBPRINT%')) { exit 0 } else { exit 1 }"
  if errorlevel 1 (
    echo The signing certificate %CERTIFICATE_THUMBPRINT% was not found in the certificate store.
    echo Check that the YubiKey is passed through to this VM and that the YubiKey Smart Card Minidriver is installed.
    goto failed
  )
)
echo === Building and testing the ANSI plugin
call "%~dp0build-delphi6.bat" nopause
if errorlevel 1 goto failed

echo.
echo === Building and testing the Unicode plugin
call "%~dp0build-delphi13.bat" nopause
if errorlevel 1 goto failed

if "%SIGN_DLLS%"=="1" (
  echo.
  echo === Signing the DLLs, enter the PIN of the YubiKey when asked
  "%SIGNTOOL%" sign /sha1 %CERTIFICATE_THUMBPRINT% /fd SHA256 /tr "%TIMESTAMP_URL%" /td SHA256 /d "%SIGN_DESCRIPTION%" /du "%REPOSITORY_URL%" "%ANSI_OUTPUT_DIR%\%PROJECT_NAME%.dll" "%UNICODE_OUTPUT_DIR%\%PROJECT_NAME%.dll"
  if errorlevel 1 goto failed
  "%SIGNTOOL%" verify /pa "%ANSI_OUTPUT_DIR%\%PROJECT_NAME%.dll" "%UNICODE_OUTPUT_DIR%\%PROJECT_NAME%.dll"
  if errorlevel 1 goto failed
) else (
  echo.
  echo === SIGN_DLLS=0: the DLLs are NOT signed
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
