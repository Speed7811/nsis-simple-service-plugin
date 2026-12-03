!ifndef PLUGIN_DIR
  !error "PLUGIN_DIR must point to the folder that contains SimpleSC.dll"
!endif

!ifndef OUT_FILE
  !error "OUT_FILE must name the test executable to build"
!endif

!ifndef TEST_SERVICE_EXE
  !error "TEST_SERVICE_EXE must point to the compiled SimpleSCTestService.exe"
!endif

!ifndef UNICODE_BUILD
  !define UNICODE_BUILD 0
!endif

!if ${UNICODE_BUILD} == 1
  Unicode true
!else
  Unicode false
!endif

!addplugindir "${PLUGIN_DIR}"
!include "${__FILEDIR__}\include\TestFramework.nsh"

Name "SimpleSC Test"
OutFile "${OUT_FILE}"
RequestExecutionLevel admin
SilentInstall silent
ShowInstDetails nevershow

!define SERVICE_NAME "SimpleSCTest"
!define SERVICE_DISPLAY_NAME "Simple SC Test Service"
!define DEPENDENT_SERVICE_NAME "SimpleSCTestDependent"
!define DEPENDENT_SERVICE_DISPLAY_NAME "Simple SC Test Dependent Service"
!define FAILING_SERVICE_NAME "SimpleSCTestFail"
!define FAILING_SERVICE_DISPLAY_NAME "Simple SC Test Failing Service"
!define MISSING_SERVICE_NAME "SimpleSCTestDoesNotExist"
!define MISSING_ACCOUNT_NAME "SimpleSCNoSuchUser"
!define TEST_DIRECTORY_NAME "Simple SC Test"
!define SERVICE_EXE_NAME "SimpleSCTestService.exe"
!define ARGUMENTS_FILE_NAME "arguments.txt"
!define LONG_TEXT_CHUNK "0123456789"
!define LONG_TEXT_CHUNKS 100
!define LONG_TEXT_LENGTH 1000

!define TIMEOUT 30
!define FAILING_START_TIMEOUT 60
!define FAILING_START_LIMIT_MS 30000
!define CLEANUP_WAIT_MS 2000

!define SERVICE_WIN32_OWN_PROCESS 16
!define SERVICE_AUTO_START 2
!define SERVICE_DEMAND_START 3
!define SERVICE_STOPPED 1
!define SERVICE_RUNNING 4
!define SERVICE_PAUSED 7

!define SC_ACTION_NONE 0
!define SC_ACTION_RESTART 1
!define SC_ACTION_REBOOT 2
!define SC_ACTION_RUN_COMMAND 3
!define INFINITE_RESET_PERIOD 4294967295

!define ERROR_INVALID_PARAMETER 87
!define ERROR_SERVICE_REQUEST_TIMEOUT 1053
!define ERROR_SERVICE_ALREADY_RUNNING 1056
!define ERROR_SERVICE_DOES_NOT_EXIST 1060
!define ERROR_SERVICE_NOT_ACTIVE 1062
!define ERROR_SERVICE_EXISTS 1073
!define ERROR_NONE_MAPPED 1332

Var TestDir
Var ServiceExe
Var ArgumentsFile
Var ServiceCommandLine
Var LongText

Section "Tests"
  ${TestBegin}

  Call TestAdministrator
  Call PrepareEnvironment
  Call TestInvalidInput
  Call TestUnknownService
  Call TestInstall
  Call TestConfiguration
  Call TestDescription
  Call TestLogon
  Call TestFailureActions
  Call TestFailureFlags
  Call TestBinaryPath
  Call TestStartStop
  Call TestPauseContinue
  Call TestFileRelease
  Call TestStartArguments
  Call TestRestart
  Call TestDependencies
  Call TestFailingStart
  Call TestLogonPrivilege
  Call TestErrorMessage
  Call TestRemove
  Call CleanupEnvironment

  ${TestEnd}
SectionEnd

Function TestAdministrator
  ${TestCase} "Environment"

  UserInfo::GetAccountType
  Pop $0
  ${AssertEqualIgnoreCase} $0 "Admin" "test runs with administrator rights"
FunctionEnd

Function RemoveTestServices
  nsExec::Exec 'sc.exe stop ${DEPENDENT_SERVICE_NAME}'
  Pop $0
  nsExec::Exec 'sc.exe stop ${SERVICE_NAME}'
  Pop $0
  nsExec::Exec 'sc.exe stop ${FAILING_SERVICE_NAME}'
  Pop $0
  Sleep ${CLEANUP_WAIT_MS}
  nsExec::Exec 'sc.exe delete ${DEPENDENT_SERVICE_NAME}'
  Pop $0
  nsExec::Exec 'sc.exe delete ${SERVICE_NAME}'
  Pop $0
  nsExec::Exec 'sc.exe delete ${FAILING_SERVICE_NAME}'
  Pop $0
  Sleep ${CLEANUP_WAIT_MS}
FunctionEnd

Function PrepareEnvironment
  SetShellVarContext all
  StrCpy $TestDir "$APPDATA\${TEST_DIRECTORY_NAME}"
  StrCpy $ServiceExe "$TestDir\${SERVICE_EXE_NAME}"
  StrCpy $ArgumentsFile "$TestDir\${ARGUMENTS_FILE_NAME}"
  StrCpy $ServiceCommandLine '"$ServiceExe" --name ${SERVICE_NAME} --arguments-file "$ArgumentsFile"'

  Call RemoveTestServices

  RMDir /r "$TestDir"
  CreateDirectory "$TestDir"
  SetOutPath "$TestDir"
  File "/oname=${SERVICE_EXE_NAME}" "${TEST_SERVICE_EXE}"
  SetOutPath "$TEMP"

  StrCpy $LongText ""
  StrCpy $2 "${LONG_TEXT_CHUNK}"
  ${For} $1 1 ${LONG_TEXT_CHUNKS}
    StrCpy $LongText "$LongText$2"
  ${Next}
FunctionEnd

Function CleanupEnvironment
  Call RemoveTestServices
  RMDir /r "$TestDir"
FunctionEnd

Function ReadArgumentsFile
  StrCpy $8 "<missing>"

  ClearErrors
  FileOpen $9 "$ArgumentsFile" r
  ${IfNot} ${Errors}
    StrCpy $8 ""
    FileRead $9 $8
    FileClose $9
  ${EndIf}
FunctionEnd

Function TestInvalidInput
  ${TestCase} "Invalid input"

  ${StackMarker}
  SimpleSC::InstallService "${SERVICE_NAME}" "${SERVICE_DISPLAY_NAME}" "abc" "${SERVICE_DEMAND_START}" "$ServiceCommandLine" "" "" ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "InstallService rejects a non-numeric service type"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::InstallService "${SERVICE_NAME}" "${SERVICE_DISPLAY_NAME}" "${SERVICE_WIN32_OWN_PROCESS}" "" "$ServiceCommandLine" "" "" ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "InstallService rejects an empty start type"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StartService "${SERVICE_NAME}" "" ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "StartService rejects an empty timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StartService "${SERVICE_NAME}" "" " 30"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "StartService rejects a timeout with a leading space"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StartService "${SERVICE_NAME}" "" "-1"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "StartService rejects a negative timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StopService "${SERVICE_NAME}" "x" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "StopService rejects an invalid wait flag"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StopService "${SERVICE_NAME}" "1" "abc"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "StopService rejects a non-numeric timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::PauseService "${SERVICE_NAME}" "abc"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "PauseService rejects a non-numeric timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::ContinueService "${SERVICE_NAME}" "1.5"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "ContinueService rejects a decimal timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::RestartService "${SERVICE_NAME}" "" "abc"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "RestartService rejects a non-numeric timeout"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceStartType "${SERVICE_NAME}" "auto"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceStartType rejects a non-numeric start type"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "abc" "" "" "1" "60000" "0" "0" "0" "0"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceFailure rejects a non-numeric reset period"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "99999999999" "" "" "1" "60000" "0" "0" "0" "0"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceFailure rejects a reset period above 4294967295"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "0" "" "" "1" "60000" "x" "0" "0" "0"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceFailure rejects a non-numeric action"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailureFlag "${SERVICE_NAME}" "yes"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceFailureFlag rejects a value other than 0 or 1"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceDelayedAutoStartInfo "${SERVICE_NAME}" "2"
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceDelayedAutoStartInfo rejects a value other than 0 or 1"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetErrorMessage "abc"
  Pop $0
  ${AssertEqual} $0 "" "GetErrorMessage returns an empty text for a non-numeric error code"
  ${AssertStackBalanced}
FunctionEnd

Function TestUnknownService
  ${TestCase} "Unknown service"

  ${StackMarker}
  SimpleSC::ExistsService "${MISSING_SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "ExistsService reports a missing service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceStatus "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceStatus reports a missing service"
  ${AssertEqual} $1 "0" "GetServiceStatus returns status 0 on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceDisplayName "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceDisplayName reports a missing service"
  ${AssertEqual} $1 "" "GetServiceDisplayName returns an empty name on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceName "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertNotEqual} $0 "0" "GetServiceName reports an unknown display name"
  ${AssertEqual} $1 "" "GetServiceName returns an empty name on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceStartType "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceStartType reports a missing service"
  ${AssertEqual} $1 "0" "GetServiceStartType returns 0 on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceDescription "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceDescription reports a missing service"
  ${AssertEqual} $1 "" "GetServiceDescription returns an empty text on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceFailure "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceFailure reports a missing service"
  ${AssertEqual} "$1|$2|$3|$4|$5|$6|$7|$8|$9" "0|||0|0|0|0|0|0" "GetServiceFailure returns defined default values on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceFailureFlag "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceFailureFlag reports a missing service"
  ${AssertEqual} $1 "0" "GetServiceFailureFlag returns 0 on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceDelayedAutoStartInfo "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "GetServiceDelayedAutoStartInfo reports a missing service"
  ${AssertEqual} $1 "0" "GetServiceDelayedAutoStartInfo returns 0 on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::ServiceIsRunning "${MISSING_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "ServiceIsRunning reports a missing service"
  ${AssertEqual} $1 "0" "ServiceIsRunning returns 0 on error"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StartService "${MISSING_SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "StartService reports a missing service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::StopService "${MISSING_SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "StopService reports a missing service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::RestartService "${MISSING_SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "RestartService reports a missing service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::RemoveService "${MISSING_SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_DOES_NOT_EXIST}" "RemoveService reports a missing service"
  ${AssertStackBalanced}
FunctionEnd

Function TestInstall
  ${TestCase} "InstallService"

  ${StackMarker}
  SimpleSC::InstallService "${SERVICE_NAME}" "${SERVICE_DISPLAY_NAME}" "${SERVICE_WIN32_OWN_PROCESS}" "${SERVICE_DEMAND_START}" "$ServiceCommandLine" "" "" ""
  Pop $0
  ${AssertEqual} $0 "0" "InstallService installs the test service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::InstallService "${SERVICE_NAME}" "${SERVICE_DISPLAY_NAME}" "${SERVICE_WIN32_OWN_PROCESS}" "${SERVICE_DEMAND_START}" "$ServiceCommandLine" "" "" ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_EXISTS}" "InstallService reports an existing service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::ExistsService "${SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "ExistsService finds the installed service"
  ${AssertStackBalanced}
FunctionEnd

Function TestConfiguration
  ${TestCase} "Configuration"

  ${StackMarker}
  SimpleSC::GetServiceDisplayName "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceDisplayName succeeds"
  ${AssertEqual} $1 "${SERVICE_DISPLAY_NAME}" "GetServiceDisplayName returns the display name"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceName "${SERVICE_DISPLAY_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceName succeeds"
  ${AssertEqualIgnoreCase} $1 "${SERVICE_NAME}" "GetServiceName returns the service name"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceStatus "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceStatus succeeds"
  ${AssertEqual} $1 "${SERVICE_STOPPED}" "GetServiceStatus reports a stopped service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::GetServiceStartType "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceStartType succeeds"
  ${AssertEqual} $1 "${SERVICE_DEMAND_START}" "GetServiceStartType returns demand start"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceStartType "${SERVICE_NAME}" "${SERVICE_AUTO_START}"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceStartType sets auto start"
  ${AssertStackBalanced}

  SimpleSC::GetServiceStartType "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "${SERVICE_AUTO_START}" "GetServiceStartType returns the changed start type"

  SimpleSC::SetServiceStartType "${SERVICE_NAME}" "${SERVICE_DEMAND_START}"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceStartType restores demand start"

  ${StackMarker}
  SimpleSC::ServiceIsStopped "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "ServiceIsStopped succeeds"
  ${AssertEqual} $1 "1" "ServiceIsStopped reports a stopped service"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::ServiceIsRunning "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "ServiceIsRunning succeeds"
  ${AssertEqual} $1 "0" "ServiceIsRunning reports a service that is not running"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::ServiceIsPaused "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "ServiceIsPaused succeeds"
  ${AssertEqual} $1 "0" "ServiceIsPaused reports a service that is not paused"
  ${AssertStackBalanced}
FunctionEnd

Function TestDescription
  ${TestCase} "Description"

  ${StackMarker}
  SimpleSC::GetServiceDescription "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceDescription succeeds without a description"
  ${AssertEqual} $1 "" "GetServiceDescription returns an empty description"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceDescription "${SERVICE_NAME}" "Simple SC test description"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceDescription sets a description"
  ${AssertStackBalanced}

  SimpleSC::GetServiceDescription "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "Simple SC test description" "GetServiceDescription returns the description"

  SimpleSC::SetServiceDescription "${SERVICE_NAME}" "$LongText"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceDescription sets a description with ${LONG_TEXT_LENGTH} characters"

  ${StackMarker}
  SimpleSC::GetServiceDescription "${SERVICE_NAME}"
  Pop $0
  Pop $1
  StrLen $2 $1
  ${AssertEqual} $0 "0" "GetServiceDescription succeeds for a long description"
  ${AssertEqual} $2 "${LONG_TEXT_LENGTH}" "GetServiceDescription returns all ${LONG_TEXT_LENGTH} characters"
  ${AssertEqual} $1 "$LongText" "GetServiceDescription returns the long description unchanged"
  ${AssertStackBalanced}

  SimpleSC::SetServiceDescription "${SERVICE_NAME}" ""
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceDescription accepts an empty description"

  SimpleSC::GetServiceDescription "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "" "SetServiceDescription with an empty text removes the description"
FunctionEnd

Function TestLogon
  ${TestCase} "Logon"

  ${StackMarker}
  SimpleSC::GetServiceLogon "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceLogon succeeds"
  ${AssertEqualIgnoreCase} $1 "LocalSystem" "GetServiceLogon returns LocalSystem"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceLogon "${SERVICE_NAME}" "NT AUTHORITY\LocalService" ""
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceLogon sets the LocalService account"
  ${AssertStackBalanced}

  SimpleSC::GetServiceLogon "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqualIgnoreCase} $1 "NT AUTHORITY\LocalService" "GetServiceLogon returns the LocalService account"

  ${StackMarker}
  SimpleSC::SetServiceLogon "${SERVICE_NAME}" "" ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "SetServiceLogon rejects an empty account"
  ${AssertStackBalanced}

  SimpleSC::GetServiceLogon "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqualIgnoreCase} $1 "NT AUTHORITY\LocalService" "SetServiceLogon with an empty account keeps the account"

  SimpleSC::SetServiceLogon "${SERVICE_NAME}" "LocalSystem" ""
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceLogon switches back to LocalSystem"

  SimpleSC::GetServiceLogon "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqualIgnoreCase} $1 "LocalSystem" "GetServiceLogon returns LocalSystem again"

  SimpleSC::SetServiceLogon "${SERVICE_NAME}" "${MISSING_ACCOUNT_NAME}" "password"
  Pop $0
  ${AssertNotEqual} $0 "0" "SetServiceLogon rejects an unknown account"
FunctionEnd

Function TestFailureActions
  ${TestCase} "Failure actions"

  ${StackMarker}
  SimpleSC::GetServiceFailure "${SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} $0 "0" "GetServiceFailure succeeds for a service without failure actions"
  ${AssertEqual} "$1|$2|$3|$4|$5|$6|$7|$8|$9" "0|||0|0|0|0|0|0" "GetServiceFailure returns zero values when no actions are configured"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "86400" "" "" "${SC_ACTION_RESTART}" "60000" "${SC_ACTION_RESTART}" "120000" "${SC_ACTION_NONE}" "0"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailure sets restart actions"
  ${AssertStackBalanced}

  SimpleSC::GetServiceFailure "${SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} $0 "0" "GetServiceFailure succeeds"
  ${AssertEqual} "$1|$2|$3|$4|$5|$6|$7|$8|$9" "86400|||1|60000|1|120000|0|0" "GetServiceFailure returns the restart actions"

  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "${INFINITE_RESET_PERIOD}" "" "" "${SC_ACTION_RESTART}" "60000" "${SC_ACTION_NONE}" "0" "${SC_ACTION_NONE}" "0"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailure accepts the reset period ${INFINITE_RESET_PERIOD}"

  SimpleSC::GetServiceFailure "${SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} $1 "${INFINITE_RESET_PERIOD}" "GetServiceFailure returns the reset period as unsigned value"

  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "0" "Simple SC reboot message" "" "${SC_ACTION_REBOOT}" "300000" "${SC_ACTION_NONE}" "0" "${SC_ACTION_NONE}" "0"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailure sets a reboot action"

  SimpleSC::GetServiceFailure "${SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} "$2|$4|$5" "Simple SC reboot message|2|300000" "GetServiceFailure returns the reboot action and message"

  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "0" "" "cmd.exe /c exit 0" "${SC_ACTION_RUN_COMMAND}" "1000" "${SC_ACTION_NONE}" "0" "${SC_ACTION_NONE}" "0"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailure sets a run command action"

  SimpleSC::GetServiceFailure "${SERVICE_NAME}"
  Pop $0
  Pop $1
  Pop $2
  Pop $3
  Pop $4
  Pop $5
  Pop $6
  Pop $7
  Pop $8
  Pop $9
  ${AssertEqual} "$2|$3|$4|$5" "|cmd.exe /c exit 0|3|1000" "GetServiceFailure returns the command, an empty reboot message and the action"

  SimpleSC::SetServiceFailure "${SERVICE_NAME}" "0" "" "" "${SC_ACTION_NONE}" "0" "${SC_ACTION_NONE}" "0" "${SC_ACTION_NONE}" "0"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailure resets all actions"
FunctionEnd

Function TestFailureFlags
  ${TestCase} "Failure flag and delayed auto start"

  ${StackMarker}
  SimpleSC::GetServiceFailureFlag "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceFailureFlag succeeds"
  ${AssertEqual} $1 "0" "GetServiceFailureFlag is off by default"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceFailureFlag "${SERVICE_NAME}" "1"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceFailureFlag enables the flag"
  ${AssertStackBalanced}

  SimpleSC::GetServiceFailureFlag "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "GetServiceFailureFlag returns the enabled flag"

  SimpleSC::SetServiceFailureFlag "${SERVICE_NAME}" "0"
  Pop $0
  SimpleSC::GetServiceFailureFlag "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "0" "SetServiceFailureFlag disables the flag again"

  SimpleSC::SetServiceStartType "${SERVICE_NAME}" "${SERVICE_AUTO_START}"
  Pop $0

  ${StackMarker}
  SimpleSC::GetServiceDelayedAutoStartInfo "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceDelayedAutoStartInfo succeeds"
  ${AssertEqual} $1 "0" "GetServiceDelayedAutoStartInfo is off by default"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceDelayedAutoStartInfo "${SERVICE_NAME}" "1"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceDelayedAutoStartInfo enables delayed auto start"
  ${AssertStackBalanced}

  SimpleSC::GetServiceDelayedAutoStartInfo "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "GetServiceDelayedAutoStartInfo returns the enabled setting"

  SimpleSC::SetServiceDelayedAutoStartInfo "${SERVICE_NAME}" "0"
  Pop $0
  SimpleSC::GetServiceDelayedAutoStartInfo "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "0" "SetServiceDelayedAutoStartInfo disables delayed auto start again"

  SimpleSC::SetServiceStartType "${SERVICE_NAME}" "${SERVICE_DEMAND_START}"
  Pop $0
FunctionEnd

Function TestBinaryPath
  ${TestCase} "Binary path"

  ${StackMarker}
  SimpleSC::GetServiceBinaryPath "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $0 "0" "GetServiceBinaryPath succeeds"
  ${AssertEqual} $1 "$ServiceCommandLine" "GetServiceBinaryPath returns the command line"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::SetServiceBinaryPath "${SERVICE_NAME}" "$ServiceCommandLine --changed"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceBinaryPath changes the command line"
  ${AssertStackBalanced}

  SimpleSC::GetServiceBinaryPath "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "$ServiceCommandLine --changed" "GetServiceBinaryPath returns the changed command line"

  SimpleSC::SetServiceBinaryPath "${SERVICE_NAME}" "$ServiceCommandLine"
  Pop $0
  ${AssertEqual} $0 "0" "SetServiceBinaryPath restores the command line"
FunctionEnd

Function TestStartStop
  ${TestCase} "Start and stop"

  ${StackMarker}
  SimpleSC::StartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService starts the service"
  ${AssertStackBalanced}

  SimpleSC::ServiceIsRunning "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "ServiceIsRunning reports the running service"

  SimpleSC::GetServiceStatus "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "${SERVICE_RUNNING}" "GetServiceStatus reports SERVICE_RUNNING"

  SimpleSC::StartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_ALREADY_RUNNING}" "StartService reports an already running service"

  ${StackMarker}
  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StopService stops the service"
  ${AssertStackBalanced}

  SimpleSC::ServiceIsStopped "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "ServiceIsStopped reports the stopped service"

  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_SERVICE_NOT_ACTIVE}" "StopService reports a service that is not running"
FunctionEnd

Function TestPauseContinue
  ${TestCase} "Pause and continue"

  SimpleSC::StartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService starts the service"

  ${StackMarker}
  SimpleSC::PauseService "${SERVICE_NAME}" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "PauseService pauses the service"
  ${AssertStackBalanced}

  SimpleSC::ServiceIsPaused "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "ServiceIsPaused reports the paused service"

  SimpleSC::GetServiceStatus "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "${SERVICE_PAUSED}" "GetServiceStatus reports SERVICE_PAUSED"

  ${StackMarker}
  SimpleSC::ContinueService "${SERVICE_NAME}" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "ContinueService continues the service"
  ${AssertStackBalanced}

  SimpleSC::ServiceIsRunning "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "ServiceIsRunning reports the continued service"

  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StopService stops the service"
FunctionEnd

Function TestFileRelease
  ${TestCase} "Wait for file release"

  SimpleSC::StartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService starts the service from a quoted path with spaces"

  ${StackMarker}
  SimpleSC::StopService "${SERVICE_NAME}" "1" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StopService waits for the file release"
  ${AssertStackBalanced}

  ClearErrors
  FileOpen $9 "$ServiceExe" a
  ${If} ${Errors}
    StrCpy $1 "locked"
  ${Else}
    FileClose $9
    StrCpy $1 "released"
  ${EndIf}
  ${AssertEqual} $1 "released" "the service executable can be opened for writing right after StopService"
FunctionEnd

Function TestStartArguments
  ${TestCase} "Start arguments"

  Delete "$ArgumentsFile"
  SimpleSC::StartService "${SERVICE_NAME}" "/param1=true /param2=1" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService passes two arguments"
  Call ReadArgumentsFile
  ${AssertEqual} $8 "/param1=true|/param2=1" "the service receives both arguments"
  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0

  Delete "$ArgumentsFile"
  SimpleSC::StartService "${SERVICE_NAME}" '"-p param1" -param2' "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService passes a quoted argument"
  Call ReadArgumentsFile
  ${AssertEqual} $8 "-p param1|-param2" "the quoted argument keeps its space"
  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0

  Delete "$ArgumentsFile"
  SimpleSC::StartService "${SERVICE_NAME}" " /leading" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService accepts arguments with a leading space"
  Call ReadArgumentsFile
  ${AssertEqual} $8 "/leading" "a leading space does not create an empty argument"
  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0

  Delete "$ArgumentsFile"
  SimpleSC::StartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  Call ReadArgumentsFile
  ${AssertEqual} $8 "" "the service receives no arguments when none are given"
  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
FunctionEnd

Function TestRestart
  ${TestCase} "RestartService"

  ${StackMarker}
  SimpleSC::RestartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "RestartService starts a stopped service"
  ${AssertStackBalanced}

  SimpleSC::ServiceIsRunning "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "the service runs after RestartService"

  Delete "$ArgumentsFile"
  SimpleSC::RestartService "${SERVICE_NAME}" "/restarted" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "RestartService restarts a running service"
  Call ReadArgumentsFile
  ${AssertEqual} $8 "/restarted" "RestartService passes the arguments"

  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
FunctionEnd

Function TestDependencies
  ${TestCase} "Dependent services"

  SimpleSC::InstallService "${DEPENDENT_SERVICE_NAME}" "${DEPENDENT_SERVICE_DISPLAY_NAME}" "${SERVICE_WIN32_OWN_PROCESS}" "${SERVICE_DEMAND_START}" '"$ServiceExe" --name ${DEPENDENT_SERVICE_NAME}' "${SERVICE_NAME}" "" ""
  Pop $0
  ${AssertEqual} $0 "0" "InstallService installs a dependent service"

  SimpleSC::StartService "${DEPENDENT_SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StartService starts the dependent service"

  SimpleSC::ServiceIsRunning "${SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "the required service was started as well"

  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StopService stops a service with a running dependent"

  SimpleSC::ServiceIsStopped "${DEPENDENT_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "StopService stopped the dependent service first"

  SimpleSC::StartService "${DEPENDENT_SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0

  SimpleSC::RestartService "${SERVICE_NAME}" "" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "RestartService restarts a service with a running dependent"

  SimpleSC::ServiceIsRunning "${DEPENDENT_SERVICE_NAME}"
  Pop $0
  Pop $1
  ${AssertEqual} $1 "1" "RestartService starts the dependent service again"

  SimpleSC::StopService "${SERVICE_NAME}" "0" "${TIMEOUT}"
  Pop $0
  ${AssertEqual} $0 "0" "StopService stops both services"

  SimpleSC::RemoveService "${DEPENDENT_SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "RemoveService removes the dependent service"
FunctionEnd

Function TestFailingStart
  ${TestCase} "Service that fails on start"

  SimpleSC::InstallService "${FAILING_SERVICE_NAME}" "${FAILING_SERVICE_DISPLAY_NAME}" "${SERVICE_WIN32_OWN_PROCESS}" "${SERVICE_DEMAND_START}" '"$ServiceExe" --name ${FAILING_SERVICE_NAME} --fail-on-start' "" "" ""
  Pop $0
  ${AssertEqual} $0 "0" "InstallService installs the failing service"

  System::Call 'kernel32::GetTickCount() i .r5'
  SimpleSC::StartService "${FAILING_SERVICE_NAME}" "" "${FAILING_START_TIMEOUT}"
  Pop $0
  System::Call 'kernel32::GetTickCount() i .r6'
  IntOp $7 $6 - $5

  ${AssertNotEqual} $0 "0" "StartService reports the failed start"
  ${AssertNotEqual} $0 "${ERROR_SERVICE_REQUEST_TIMEOUT}" "StartService reports the real error instead of a timeout"
  ${AssertLess} $7 "${FAILING_START_LIMIT_MS}" "StartService returns without waiting for the full timeout"

  SimpleSC::RemoveService "${FAILING_SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "RemoveService removes the failing service"
FunctionEnd

Function TestLogonPrivilege
  ${TestCase} "Service logon privilege"

  ${StackMarker}
  SimpleSC::GrantServiceLogonPrivilege "NT SERVICE\${SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "GrantServiceLogonPrivilege grants the right to the virtual service account"
  ${AssertStackBalanced}

  ${StackMarker}
  SimpleSC::RemoveServiceLogonPrivilege "NT SERVICE\${SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "RemoveServiceLogonPrivilege removes the right"
  ${AssertStackBalanced}

  SimpleSC::RemoveServiceLogonPrivilege "NT SERVICE\${SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "RemoveServiceLogonPrivilege succeeds when the right is already removed"

  SimpleSC::GrantServiceLogonPrivilege "${MISSING_ACCOUNT_NAME}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_NONE_MAPPED}" "GrantServiceLogonPrivilege returns a Windows error code for an unknown account"

  SimpleSC::GrantServiceLogonPrivilege ".\${MISSING_ACCOUNT_NAME}"
  Pop $0
  ${AssertEqual} $0 "${ERROR_NONE_MAPPED}" "GrantServiceLogonPrivilege resolves the .\ prefix"

  SimpleSC::GrantServiceLogonPrivilege ""
  Pop $0
  ${AssertEqual} $0 "${ERROR_INVALID_PARAMETER}" "GrantServiceLogonPrivilege rejects an empty account"
FunctionEnd

Function TestErrorMessage
  ${TestCase} "GetErrorMessage"

  ${StackMarker}
  SimpleSC::GetErrorMessage "${ERROR_SERVICE_DOES_NOT_EXIST}"
  Pop $0
  ${AssertNotEqual} $0 "" "GetErrorMessage returns a text for a Windows error code"
  ${AssertStackBalanced}
FunctionEnd

Function TestRemove
  ${TestCase} "RemoveService"

  ${StackMarker}
  SimpleSC::RemoveService "${SERVICE_NAME}"
  Pop $0
  ${AssertEqual} $0 "0" "RemoveService removes the test service"
  ${AssertStackBalanced}

  SimpleSC::ExistsService "${SERVICE_NAME}"
  Pop $0
  ${AssertNotEqual} $0 "0" "ExistsService no longer finds the removed service"

  SimpleSC::RemoveService "${SERVICE_NAME}"
  Pop $0
  ${AssertNotEqual} $0 "0" "RemoveService reports a service that is already removed"
FunctionEnd
