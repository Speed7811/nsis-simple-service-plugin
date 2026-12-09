@echo off
setlocal

set "PROJECT_NAME=SimpleSC"
set "DELPHI13_DIR=C:\Program Files (x86)\Embarcadero\Studio\37.0"
set "IDE_PERSONALITY=Delphi"
set "SOURCE_DIR=%~dp0src\unicode"
set "OUTPUT_DIR=%~dp0output\unicode"
set "DCU_DIR=%~dp0output\unicode\dcu"
set "RUN_TESTS=1"
set "TEST_VARIANT=Unicode"
set "MAKENSIS_PATH="
set "TEST_SCRIPT=%~dp0tests\run-tests.ps1"
set "CODE_SIGNING=1"
set "SIGN_SCRIPT=%~dp0signing\Sign.ps1"
set "SIGN_JSIGN_JAR=%~dp0signing\jsign-7.6.jar"
set "SIGN_OPTIONS=-WithSha1"

if "%RUN_TESTS%"=="1" if not "%~1"=="elevated" (
  net session >nul 2>&1
  if errorlevel 1 (
    echo The tests need administrator rights. Restarting this script elevated...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "try { $process = Start-Process -FilePath '%~f0' -ArgumentList 'elevated' -Verb RunAs -Wait -PassThru; exit $process.ExitCode } catch { Write-Host $_.Exception.Message; exit 1223 }"
    if errorlevel 2 goto failed
    exit /b
  )
)

set "IDE=%DELPHI13_DIR%\bin\bds.exe"
set "PROJECT_FILE=%SOURCE_DIR%\%PROJECT_NAME%.dproj"
set "BUILD_LOG=%OUTPUT_DIR%\%PROJECT_NAME%-build.log"

if not exist "%IDE%" (
  echo Delphi 13 IDE not found: "%IDE%"
  echo Adjust DELPHI13_DIR at the top of this script.
  goto failed
)

if not exist "%DCU_DIR%" mkdir "%DCU_DIR%"
if exist "%OUTPUT_DIR%\%PROJECT_NAME%.dll" del "%OUTPUT_DIR%\%PROJECT_NAME%.dll"
if exist "%BUILD_LOG%" del "%BUILD_LOG%"

echo Building "%PROJECT_FILE%" with the Delphi 13 IDE...
start "" /wait "%IDE%" -p%IDE_PERSONALITY% -ns -b "%PROJECT_FILE%" -o"%BUILD_LOG%"

if exist "%BUILD_LOG%" type "%BUILD_LOG%"

if not exist "%OUTPUT_DIR%\%PROJECT_NAME%.dll" (
  echo Build failed: %PROJECT_NAME%.dll was not created in "%OUTPUT_DIR%".
  goto failed
)

echo Built "%OUTPUT_DIR%\%PROJECT_NAME%.dll"

if "%CODE_SIGNING%"=="1" (
  echo.
  echo Signing "%OUTPUT_DIR%\%PROJECT_NAME%.dll", enter the PIN of the YubiKey when asked...
  powershell -NoProfile -ExecutionPolicy Bypass -File "%SIGN_SCRIPT%" -JsignJar "%SIGN_JSIGN_JAR%" %SIGN_OPTIONS% "%OUTPUT_DIR%\%PROJECT_NAME%.dll"
  if errorlevel 1 (
    echo Signing failed.
    goto failed
  )
)

if not "%RUN_TESTS%"=="1" exit /b 0

echo.
echo Running the %TEST_VARIANT% tests...
if "%MAKENSIS_PATH%"=="" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%TEST_SCRIPT%" -Variants %TEST_VARIANT%
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%TEST_SCRIPT%" -Variants %TEST_VARIANT% -MakeNsisPath "%MAKENSIS_PATH%"
)

if errorlevel 1 (
  echo Tests failed.
  goto failed
)

if "%~1"=="elevated" pause
exit /b 0

:failed
if not "%~1"=="nopause" pause
exit /b 1
