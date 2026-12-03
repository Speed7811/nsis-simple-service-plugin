{
License Agreement

This content is subject to the Mozilla Public License Version 1.1 (the "License");
you may not use this plugin except in compliance with the License. You may
obtain a copy of the License at http://www.mozilla.org/MPL.

Alternatively, you may redistribute this library, use and/or modify it
under the terms of the GNU Lesser General Public License as published
by the Free Software Foundation; either version 2.1 of the License,
or (at your option) any later version. You may obtain a copy
of the LGPL at www.gnu.org/copyleft.

Software distributed under the License is distributed on an "AS IS" basis,
WITHOUT WARRANTY OF ANY KIND, either express or implied. See the License
for the specific language governing rights and limitations under the License.

The original code is ServiceControl.pas, released April 16, 2007.

The initial developer of the original code is Speed7811 (https://github.com/Speed7811).

SimpleSC - NSIS Service Control Plugin is written, published and maintained by Speed7811.
}
unit ServiceControl;

interface

uses
  Winapi.Windows, Winapi.WinSvc, System.SysUtils;

  function InstallService(ServiceName, DisplayName: String; ServiceType: DWORD; StartType: DWORD; BinaryPathName: String; Dependencies: String; Username: String; Password: String): Integer;
  function RemoveService(ServiceName: String): Integer;
  function GetServiceName(DisplayName: String; var Name: String): Integer;
  function GetServiceDisplayName(ServiceName: String; var Name: String): Integer;
  function GetServiceStatus(ServiceName: String; var Status: DWORD): Integer;
  function GetServiceBinaryPath(ServiceName: String; var BinaryPath: String): Integer;
  function GetServiceStartType(ServiceName: String; var StartType: DWORD): Integer;
  function GetServiceDescription(ServiceName: String; var Description: String): Integer;
  function GetServiceLogon(ServiceName: String; var Username: String): Integer;
  function GetServiceFailure(ServiceName: String; var ResetPeriod: DWORD; var RebootMessage: String; var Command: String; var Action1: Integer; var ActionDelay1: DWORD; var Action2: Integer; var ActionDelay2: DWORD; var Action3: Integer; var ActionDelay3: DWORD): Integer;
  function GetServiceFailureFlag(ServiceName: String; var FailureActionsOnNonCrashFailures: Boolean): Integer;
  function GetServiceDelayedAutoStartInfo(ServiceName: String; var DelayedAutostart: Boolean): Integer;
  function SetServiceStartType(ServiceName: String; StartType: DWORD): Integer;
  function SetServiceDescription(ServiceName: String; Description: String): Integer;
  function SetServiceLogon(ServiceName: String; Username: String; Password: String): Integer;
  function SetServiceBinaryPath(ServiceName: String; BinaryPath: String): Integer;
  function SetServiceFailure(ServiceName: String; ResetPeriod: DWORD; RebootMessage: String; Command: String; Action1: Integer; ActionDelay1: DWORD; Action2: Integer; ActionDelay2: DWORD; Action3: Integer; ActionDelay3: DWORD): Integer;
  function SetServiceFailureFlag(ServiceName: String; FailureActionsOnNonCrashFailures: Boolean): Integer;
  function SetServiceDelayedAutoStartInfo(ServiceName: String; DelayedAutostart: Boolean): Integer;
  function ServiceIsRunning(ServiceName: String; var IsRunning: Boolean): Integer;
  function ServiceIsStopped(ServiceName: String; var IsStopped: Boolean): Integer;
  function ServiceIsPaused(ServiceName: String; var IsPaused: Boolean): Integer;
  function StartService(ServiceName: String; ServiceArguments: String; Timeout: Integer): Integer;
  function StopService(ServiceName: String; WaitForFileRelease: Boolean; Timeout: Integer): Integer;
  function PauseService(ServiceName: String; Timeout: Integer): Integer;
  function ContinueService(ServiceName: String; Timeout: Integer): Integer;
  function RestartService(ServiceName: String; ServiceArguments: String; Timeout: Integer): Integer;
  function ExistsService(ServiceName: String): Integer;
  function GetErrorMessage(ErrorCode: Integer): String;
  function WaitForFileRelease(ServiceName: String; Timeout: Integer): Integer;
  function WaitForStatus(ServiceName: String; Status: DWORD; Timeout: Integer): Integer;

implementation

const
  ADVAPI32_DLL = 'advapi32.dll';

  SERVICE_CONFIG_DESCRIPTION = 1;
  SERVICE_CONFIG_FAILURE_ACTIONS = 2;
  SERVICE_CONFIG_DELAYED_AUTO_START_INFO = 3;
  SERVICE_CONFIG_FAILURE_ACTIONS_FLAG = 4;

  SC_ACTION_RESTART = 1;
  FAILURE_ACTION_COUNT = 3;

  STATUS_POLL_INTERVAL = 250;
  FILE_RELEASE_POLL_INTERVAL = 250;
  MILLISECONDS_PER_SECOND = 1000;

  SERVICE_NAME_BUFFER_LENGTH = 256;
  SERVICE_NAME_BUFFER_ATTEMPTS = 4;

  LOCAL_ACCOUNT_PREFIX = '.\';
  LOCAL_SYSTEM_ACCOUNT = 'LocalSystem';
  NT_PATH_PREFIX = '\??\';
  EXECUTABLE_EXTENSION = '.exe';

  EmptyWideText: WideChar = #0;

type
  TServiceDescriptionW = record
    lpDescription: PWideChar;
  end;
  PServiceDescriptionW = ^TServiceDescriptionW;

  TServiceAction = record
    aType: DWORD;
    Delay: DWORD;
  end;
  TServiceActions = array[0..FAILURE_ACTION_COUNT - 1] of TServiceAction;
  PServiceActions = ^TServiceActions;

  TServiceFailureActionsW = record
    dwResetPeriod: DWORD;
    lpRebootMsg: PWideChar;
    lpCommand: PWideChar;
    cActions: DWORD;
    lpsaActions: PServiceActions;
  end;
  PServiceFailureActionsW = ^TServiceFailureActionsW;

  TServiceConfigFlag = record
    Enabled: DWORD;
  end;
  PServiceConfigFlag = ^TServiceConfigFlag;

  TServiceNames = array of String;

  TServiceConfigInfo = record
    BinaryPath: String;
    StartType: DWORD;
    ServiceStartName: String;
  end;

  TQueryServiceConfig2W = function(hService: SC_HANDLE; dwInfoLevel: DWORD; lpBuffer: Pointer; cbBufSize: DWORD; var pcbBytesNeeded: DWORD): BOOL; stdcall;
  TChangeServiceConfig2W = function(hService: SC_HANDLE; dwInfoLevel: DWORD; lpInfo: Pointer): BOOL; stdcall;

function SvcStartService(hService: SC_HANDLE; dwNumServiceArgs: DWORD; lpServiceArgVectors: Pointer): BOOL; stdcall; external ADVAPI32_DLL name 'StartServiceW';
function SvcEnumDependentServices(hService: SC_HANDLE; dwServiceState: DWORD; lpServices: Pointer; cbBufSize: DWORD; var pcbBytesNeeded: DWORD; var lpServicesReturned: DWORD): BOOL; stdcall; external ADVAPI32_DLL name 'EnumDependentServicesW';

function SvcQueryConfig2W(hService: SC_HANDLE; dwInfoLevel: DWORD; lpBuffer: Pointer; cbBufSize: DWORD; var pcbBytesNeeded: DWORD): BOOL;
var
  QueryConfig2: TQueryServiceConfig2W;
begin
  @QueryConfig2 := GetProcAddress(GetModuleHandle(ADVAPI32_DLL), 'QueryServiceConfig2W');

  if Assigned(QueryConfig2) then
    Result := QueryConfig2(hService, dwInfoLevel, lpBuffer, cbBufSize, pcbBytesNeeded)
  else
  begin
    SetLastError(ERROR_CALL_NOT_IMPLEMENTED);
    Result := False;
  end;
end;

function SvcChangeConfig2W(hService: SC_HANDLE; dwInfoLevel: DWORD; lpInfo: Pointer): BOOL;
var
  ChangeConfig2: TChangeServiceConfig2W;
begin
  @ChangeConfig2 := GetProcAddress(GetModuleHandle(ADVAPI32_DLL), 'ChangeServiceConfig2W');

  if Assigned(ChangeConfig2) then
    Result := ChangeConfig2(hService, dwInfoLevel, lpInfo)
  else
  begin
    SetLastError(ERROR_CALL_NOT_IMPLEMENTED);
    Result := False;
  end;
end;

function WideTextPointer(const Value: WideString): PWideChar;
begin
  if Value = '' then
    Result := @EmptyWideText
  else
    Result := PWideChar(Value);
end;

function TickDifference(StartTick: DWORD): DWORD;
var
  CurrentTick: DWORD;
begin
  CurrentTick := GetTickCount;

  if CurrentTick >= StartTick then
    Result := CurrentTick - StartTick
  else
    Result := High(DWORD) - StartTick + CurrentTick + 1;
end;

function TimeoutReached(StartTick: DWORD; Timeout: Integer): Boolean;
begin
  Result := Int64(TickDifference(StartTick)) >= Int64(Timeout) * MILLISECONDS_PER_SECOND;
end;

function NormalizeAccountName(const Username: String): String;
begin
  if (Username = '') or (Pos('\', Username) <> 0) or (Pos('@', Username) <> 0) or SameText(Username, LOCAL_SYSTEM_ACCOUNT) then
    Result := Username
  else
    Result := LOCAL_ACCOUNT_PREFIX + Username;
end;

function ExpandEnvironment(const Value: String): String;
var
  Size: DWORD;
  Expanded: String;
begin
  Result := Value;
  Size := ExpandEnvironmentStrings(PChar(Value), nil, 0);

  if Size > 0 then
  begin
    SetLength(Expanded, Size + 1);

    if ExpandEnvironmentStrings(PChar(Value), PChar(Expanded), Size + 1) > 0 then
      Result := PChar(Expanded);
  end;
end;

function ExtractExecutablePath(const BinaryPath: String): String;
var
  CommandLine: String;
  ClosingQuote: Integer;
  Position: Integer;
  Candidate: String;
begin
  Result := '';
  CommandLine := Trim(ExpandEnvironment(BinaryPath));

  if Copy(CommandLine, 1, Length(NT_PATH_PREFIX)) = NT_PATH_PREFIX then
    Delete(CommandLine, 1, Length(NT_PATH_PREFIX));

  if CommandLine = '' then
    Exit;

  if CommandLine[1] = '"' then
  begin
    Delete(CommandLine, 1, 1);
    ClosingQuote := Pos('"', CommandLine);

    if ClosingQuote > 0 then
      Result := Copy(CommandLine, 1, ClosingQuote - 1)
    else
      Result := CommandLine;
  end
  else
  begin
    Position := 1;

    while (Result = '') and (Position <= Length(CommandLine) + 1) do
    begin
      if (Position > Length(CommandLine)) or (CommandLine[Position] = ' ') then
      begin
        Candidate := Copy(CommandLine, 1, Position - 1);

        if FileExists(Candidate) then
          Result := Candidate
        else if FileExists(Candidate + EXECUTABLE_EXTENSION) then
          Result := Candidate + EXECUTABLE_EXTENSION;
      end;

      Inc(Position);
    end;
  end;
end;

function QueryStatus(ServiceName: String; var ServiceStatus: TServiceStatus): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
begin
  Result := 0;
  FillChar(ServiceStatus, SizeOf(ServiceStatus), 0);

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_QUERY_STATUS);

    if ServiceHandle <> 0 then
    begin
      if not QueryServiceStatus(ServiceHandle, ServiceStatus) then
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function StoppedServiceErrorCode(const ServiceStatus: TServiceStatus): Integer;
begin
  if ServiceStatus.dwWin32ExitCode <> NO_ERROR then
    Result := ServiceStatus.dwWin32ExitCode
  else
    Result := ERROR_SERVICE_NOT_ACTIVE;
end;

function QueryConfigInfo(ServiceName: String; var ConfigInfo: TServiceConfigInfo): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  BytesNeeded: DWORD;
  ServiceConfig: LPQUERY_SERVICE_CONFIG;
begin
  ConfigInfo.BinaryPath := '';
  ConfigInfo.StartType := 0;
  ConfigInfo.ServiceStartName := '';

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_QUERY_CONFIG);

    if ServiceHandle <> 0 then
    begin
      ServiceConfig := nil;
      BytesNeeded := 0;

      if QueryServiceConfig(ServiceHandle, ServiceConfig, 0, BytesNeeded) then
        Result := ERROR_INVALID_DATA
      else
      begin
        Result := GetLastError;

        if Result = ERROR_INSUFFICIENT_BUFFER then
        begin
          GetMem(ServiceConfig, BytesNeeded);
          try
            if QueryServiceConfig(ServiceHandle, ServiceConfig, BytesNeeded, BytesNeeded) then
            begin
              ConfigInfo.BinaryPath := ServiceConfig^.lpBinaryPathName;
              ConfigInfo.StartType := ServiceConfig^.dwStartType;
              ConfigInfo.ServiceStartName := ServiceConfig^.lpServiceStartName;
              Result := 0;
            end
            else
              Result := GetLastError;
          finally
            FreeMem(ServiceConfig);
          end;
        end;
      end;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function QueryConfig2(ServiceName: String; InfoLevel: DWORD; var Buffer: Pointer): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  BytesNeeded: DWORD;
begin
  Buffer := nil;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_QUERY_CONFIG);

    if ServiceHandle <> 0 then
    begin
      BytesNeeded := 0;

      if SvcQueryConfig2W(ServiceHandle, InfoLevel, nil, 0, BytesNeeded) then
        Result := ERROR_INVALID_DATA
      else
      begin
        Result := GetLastError;

        if Result = ERROR_INSUFFICIENT_BUFFER then
        begin
          GetMem(Buffer, BytesNeeded);

          if SvcQueryConfig2W(ServiceHandle, InfoLevel, Buffer, BytesNeeded, BytesNeeded) then
            Result := 0
          else
          begin
            Result := GetLastError;
            FreeMem(Buffer);
            Buffer := nil;
          end;
        end;
      end;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function ChangeConfig(ServiceName: String; StartType: DWORD; BinaryPath: PChar; Username: PChar; Password: PChar): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  LockHandle: SC_LOCK;
begin
  Result := 0;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT or SC_MANAGER_LOCK);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_CHANGE_CONFIG);

    if ServiceHandle <> 0 then
    begin
      LockHandle := LockServiceDatabase(ManagerHandle);

      if LockHandle <> nil then
      begin
        if not ChangeServiceConfig(ServiceHandle, SERVICE_NO_CHANGE, StartType, SERVICE_NO_CHANGE, BinaryPath, nil, nil, nil, Username, Password, nil) then
          Result := GetLastError;

        UnlockServiceDatabase(LockHandle);
      end
      else
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function ChangeConfig2(ServiceName: String; InfoLevel: DWORD; Info: Pointer; DesiredAccess: DWORD): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  LockHandle: SC_LOCK;
begin
  Result := 0;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT or SC_MANAGER_LOCK);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), DesiredAccess);

    if ServiceHandle <> 0 then
    begin
      LockHandle := LockServiceDatabase(ManagerHandle);

      if LockHandle <> nil then
      begin
        if not SvcChangeConfig2W(ServiceHandle, InfoLevel, Info) then
          Result := GetLastError;

        UnlockServiceDatabase(LockHandle);
      end
      else
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function EnumerateActiveDependents(ServiceHandle: SC_HANDLE; var ServiceNames: TServiceNames): Integer;
var
  Dependencies: PEnumServiceStatus;
  CurrentDependency: PEnumServiceStatus;
  BytesNeeded: DWORD;
  ServicesReturned: DWORD;
  i: Integer;
begin
  Result := 0;
  ServiceNames := nil;

  Dependencies := nil;
  BytesNeeded := 0;
  ServicesReturned := 0;

  if not SvcEnumDependentServices(ServiceHandle, SERVICE_ACTIVE, Dependencies, 0, BytesNeeded, ServicesReturned) then
  begin
    Result := GetLastError;

    if Result = ERROR_MORE_DATA then
    begin
      Result := 0;
      GetMem(Dependencies, BytesNeeded);
      try
        if SvcEnumDependentServices(ServiceHandle, SERVICE_ACTIVE, Dependencies, BytesNeeded, BytesNeeded, ServicesReturned) then
        begin
          SetLength(ServiceNames, ServicesReturned);
          CurrentDependency := Dependencies;

          for i := 0 to Integer(ServicesReturned) - 1 do
          begin
            ServiceNames[i] := CurrentDependency^.lpServiceName;
            Inc(CurrentDependency);
          end;
        end
        else
          Result := GetLastError;
      finally
        FreeMem(Dependencies);
      end;
    end;
  end;
end;

function GetActiveDependents(ServiceName: String; var ServiceNames: TServiceNames): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
begin
  ServiceNames := nil;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_ENUMERATE_DEPENDENTS);

    if ServiceHandle <> 0 then
    begin
      Result := EnumerateActiveDependents(ServiceHandle, ServiceNames);
      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function WaitForFileRelease(ServiceName: String; Timeout: Integer): Integer;
var
  BinaryPath: String;
  FileName: String;
  FileHandle: THandle;
  LastError: DWORD;
  StartTick: DWORD;
  Finished: Boolean;
begin
  Result := GetServiceBinaryPath(ServiceName, BinaryPath);

  if Result = 0 then
  begin
    FileName := ExtractExecutablePath(BinaryPath);

    if (FileName <> '') and FileExists(FileName) then
    begin
      StartTick := GetTickCount;
      Finished := False;

      while not Finished do
      begin
        FileHandle := CreateFile(PChar(FileName), GENERIC_READ or GENERIC_WRITE, 0,
                                 nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);

        if FileHandle <> INVALID_HANDLE_VALUE then
        begin
          CloseHandle(FileHandle);
          Finished := True;
        end
        else
        begin
          LastError := GetLastError;

          if (LastError = ERROR_FILE_NOT_FOUND) or (LastError = ERROR_PATH_NOT_FOUND) then
            Finished := True
          else if (LastError <> ERROR_SHARING_VIOLATION) and (LastError <> ERROR_LOCK_VIOLATION) then
          begin
            Result := LastError;
            Finished := True;
          end
          else if TimeoutReached(StartTick, Timeout) then
          begin
            Result := WAIT_TIMEOUT;
            Finished := True;
          end
          else
            Sleep(FILE_RELEASE_POLL_INTERVAL);
        end;
      end;
    end;
  end;
end;

function WaitForStatus(ServiceName: String; Status: DWORD; Timeout: Integer): Integer;
var
  ServiceStatus: TServiceStatus;
  StartTick: DWORD;
  Finished: Boolean;
begin
  Result := 0;
  StartTick := GetTickCount;
  Finished := False;

  while not Finished do
  begin
    Result := QueryStatus(ServiceName, ServiceStatus);

    if Result <> 0 then
      Finished := True
    else if ServiceStatus.dwCurrentState = Status then
      Finished := True
    else if (Status <> SERVICE_STOPPED) and (ServiceStatus.dwCurrentState = SERVICE_STOPPED) then
    begin
      Result := StoppedServiceErrorCode(ServiceStatus);
      Finished := True;
    end
    else if TimeoutReached(StartTick, Timeout) then
    begin
      Result := ERROR_SERVICE_REQUEST_TIMEOUT;
      Finished := True;
    end
    else
      Sleep(STATUS_POLL_INTERVAL);
  end;
end;

function ExistsService(ServiceName: String): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
begin
  Result := 0;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_QUERY_CONFIG);

    if ServiceHandle <> 0 then
      CloseServiceHandle(ServiceHandle)
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function StartService(ServiceName: String; ServiceArguments: String; Timeout: Integer): Integer;
type
  TArguments = Array of PChar;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  ServiceArgVectors: TArguments;
  NumServiceArgs: DWORD;

  procedure GetServiceArguments(ServiceArguments: String; var NumServiceArgs: DWORD; var ServiceArgVectors: TArguments);
  var
    Param: String;
    Split: Boolean;
    Quoted: Boolean;
    CharIsDelimiter: Boolean;
  begin
    ServiceArgVectors := nil;
    NumServiceArgs := 0;

    Param := '';
    Quoted := False;
    ServiceArguments := Trim(ServiceArguments);

    while Length(ServiceArguments) > 0 do
    begin
      Split := False;
      CharIsDelimiter := False;

      if ServiceArguments[1] = ' ' then
        if not Quoted then
        begin
          CharIsDelimiter := True;
          Split := True;
        end;

      if ServiceArguments[1] = '"' then
      begin
        Quoted := not Quoted;
        CharIsDelimiter := True;

        if not Quoted then
          Split := True;
      end;

      if not CharIsDelimiter then
        Param := Param + ServiceArguments[1];

      if Split or (Length(ServiceArguments) = 1) then
      begin
        SetLength(ServiceArgVectors, Length(ServiceArgVectors) + 1);
        GetMem(ServiceArgVectors[Length(ServiceArgVectors) -1], (Length(Param) + 1) * SizeOf(Char));
        StrPCopy(ServiceArgVectors[Length(ServiceArgVectors) -1], Param);

        Param := '';

        Delete(ServiceArguments, 1, 1);
        ServiceArguments := Trim(ServiceArguments);
      end
      else
        Delete(ServiceArguments, 1, 1);

    end;

    NumServiceArgs := Length(ServiceArgVectors);
  end;

  procedure FreeServiceArguments(ServiceArgVectors: TArguments);
  var
    i: Integer;
  begin
    for i := 0 to Length(ServiceArgVectors) -1 do
      FreeMem(ServiceArgVectors[i]);
  end;

begin
  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_START);

    if ServiceHandle <> 0 then
    begin
      GetServiceArguments(ServiceArguments, NumServiceArgs, ServiceArgVectors);
      try
        if SvcStartService(ServiceHandle, NumServiceArgs, Pointer(ServiceArgVectors)) then
          Result := WaitForStatus(ServiceName, SERVICE_RUNNING, Timeout)
        else
          Result := GetLastError;
      finally
        FreeServiceArguments(ServiceArgVectors);
      end;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function StopService(ServiceName: String; WaitForFileRelease: Boolean; Timeout: Integer): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  ServiceStatus: TServiceStatus;
  DependentServices: TServiceNames;
  i: Integer;
begin
  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_STOP or SERVICE_ENUMERATE_DEPENDENTS);

    if ServiceHandle <> 0 then
    begin
      Result := EnumerateActiveDependents(ServiceHandle, DependentServices);

      i := 0;

      while (Result = 0) and (i < Length(DependentServices)) do
      begin
        Result := StopService(DependentServices[i], False, Timeout);

        if Result = ERROR_SERVICE_NOT_ACTIVE then
          Result := 0;

        Inc(i);
      end;

      if Result = 0 then
      begin
        if ControlService(ServiceHandle, SERVICE_CONTROL_STOP, ServiceStatus) then
          Result := WaitForStatus(ServiceName, SERVICE_STOPPED, Timeout)
        else
          Result := GetLastError;
      end;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;

  if (Result = 0) and WaitForFileRelease then
    Result := ServiceControl.WaitForFileRelease(ServiceName, Timeout);
end;

function PauseService(ServiceName: String; Timeout: Integer): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  ServiceStatus: TServiceStatus;
begin
  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_PAUSE_CONTINUE);

    if ServiceHandle <> 0 then
    begin

      if ControlService(ServiceHandle, SERVICE_CONTROL_PAUSE, ServiceStatus) then
        Result := WaitForStatus(ServiceName, SERVICE_PAUSED, Timeout)
      else
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function ContinueService(ServiceName: String; Timeout: Integer): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  ServiceStatus: TServiceStatus;
begin
  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), SERVICE_PAUSE_CONTINUE);

    if ServiceHandle <> 0 then
    begin

      if ControlService(ServiceHandle, SERVICE_CONTROL_CONTINUE, ServiceStatus) then
        Result := WaitForStatus(ServiceName, SERVICE_RUNNING, Timeout)
      else
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function GetServiceName(DisplayName: String; var Name: String): Integer;
var
  ManagerHandle: SC_HANDLE;
  Buffer: String;
  BufferLength: DWORD;
  RequiredLength: DWORD;
  Attempt: Integer;
begin
  Name := '';

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    BufferLength := SERVICE_NAME_BUFFER_LENGTH;
    Result := ERROR_INSUFFICIENT_BUFFER;
    Attempt := 0;

    while (Result = ERROR_INSUFFICIENT_BUFFER) and (Attempt < SERVICE_NAME_BUFFER_ATTEMPTS) do
    begin
      SetLength(Buffer, BufferLength);
      RequiredLength := BufferLength;

      if Winapi.WinSvc.GetServiceKeyName(ManagerHandle, PChar(DisplayName), PChar(Buffer), RequiredLength) then
      begin
        Name := PChar(Buffer);
        Result := 0;
      end
      else
      begin
        Result := GetLastError;

        if RequiredLength >= BufferLength then
          BufferLength := RequiredLength + 1
        else
          BufferLength := BufferLength * 2;
      end;

      Inc(Attempt);
    end;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function GetServiceDisplayName(ServiceName: String; var Name: String): Integer;
var
  ManagerHandle: SC_HANDLE;
  Buffer: String;
  BufferLength: DWORD;
  RequiredLength: DWORD;
  Attempt: Integer;
begin
  Name := '';

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT);

  if ManagerHandle <> 0 then
  begin
    BufferLength := SERVICE_NAME_BUFFER_LENGTH;
    Result := ERROR_INSUFFICIENT_BUFFER;
    Attempt := 0;

    while (Result = ERROR_INSUFFICIENT_BUFFER) and (Attempt < SERVICE_NAME_BUFFER_ATTEMPTS) do
    begin
      SetLength(Buffer, BufferLength);
      RequiredLength := BufferLength;

      if Winapi.WinSvc.GetServiceDisplayName(ManagerHandle, PChar(ServiceName), PChar(Buffer), RequiredLength) then
      begin
        Name := PChar(Buffer);
        Result := 0;
      end
      else
      begin
        Result := GetLastError;

        if RequiredLength >= BufferLength then
          BufferLength := RequiredLength + 1
        else
          BufferLength := BufferLength * 2;
      end;

      Inc(Attempt);
    end;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function GetServiceStatus(ServiceName: String; var Status: DWORD): Integer;
var
  ServiceStatus: TServiceStatus;
begin
  Result := QueryStatus(ServiceName, ServiceStatus);

  if Result = 0 then
    Status := ServiceStatus.dwCurrentState
  else
    Status := 0;
end;

function GetServiceBinaryPath(ServiceName: String; var BinaryPath: String): Integer;
var
  ConfigInfo: TServiceConfigInfo;
begin
  Result := QueryConfigInfo(ServiceName, ConfigInfo);
  BinaryPath := ConfigInfo.BinaryPath;
end;

function GetServiceStartType(ServiceName: String; var StartType: DWORD): Integer;
var
  ConfigInfo: TServiceConfigInfo;
begin
  Result := QueryConfigInfo(ServiceName, ConfigInfo);
  StartType := ConfigInfo.StartType;
end;

function GetServiceLogon(ServiceName: String; var Username: String): Integer;
var
  ConfigInfo: TServiceConfigInfo;
begin
  Result := QueryConfigInfo(ServiceName, ConfigInfo);
  Username := ConfigInfo.ServiceStartName;
end;

function GetServiceDescription(ServiceName: String; var Description: String): Integer;
var
  Buffer: Pointer;
begin
  Description := '';

  Result := QueryConfig2(ServiceName, SERVICE_CONFIG_DESCRIPTION, Buffer);

  if Buffer <> nil then
  begin
    Description := PServiceDescriptionW(Buffer)^.lpDescription;
    FreeMem(Buffer);
  end;
end;

function GetServiceFailure(ServiceName: String; var ResetPeriod: DWORD;
  var RebootMessage: String; var Command: String; var Action1: Integer; var ActionDelay1: DWORD;
  var Action2: Integer; var ActionDelay2: DWORD; var Action3: Integer; var ActionDelay3: DWORD): Integer;
var
  Buffer: Pointer;
  FailureActions: PServiceFailureActionsW;
begin
  ResetPeriod := 0;
  RebootMessage := '';
  Command := '';
  Action1 := 0;
  ActionDelay1 := 0;
  Action2 := 0;
  ActionDelay2 := 0;
  Action3 := 0;
  ActionDelay3 := 0;

  Result := QueryConfig2(ServiceName, SERVICE_CONFIG_FAILURE_ACTIONS, Buffer);

  if Buffer <> nil then
  begin
    FailureActions := PServiceFailureActionsW(Buffer);

    ResetPeriod := FailureActions^.dwResetPeriod;
    RebootMessage := FailureActions^.lpRebootMsg;
    Command := FailureActions^.lpCommand;

    if (FailureActions^.cActions >= 1) and (FailureActions^.lpsaActions <> nil) then
    begin
      Action1 := FailureActions^.lpsaActions^[0].aType;
      ActionDelay1 := FailureActions^.lpsaActions^[0].Delay;
    end;

    if (FailureActions^.cActions >= 2) and (FailureActions^.lpsaActions <> nil) then
    begin
      Action2 := FailureActions^.lpsaActions^[1].aType;
      ActionDelay2 := FailureActions^.lpsaActions^[1].Delay;
    end;

    if (FailureActions^.cActions >= 3) and (FailureActions^.lpsaActions <> nil) then
    begin
      Action3 := FailureActions^.lpsaActions^[2].aType;
      ActionDelay3 := FailureActions^.lpsaActions^[2].Delay;
    end;

    FreeMem(Buffer);
  end;
end;

function GetServiceFailureFlag(ServiceName: String; var FailureActionsOnNonCrashFailures: Boolean): Integer;
var
  Buffer: Pointer;
begin
  FailureActionsOnNonCrashFailures := False;

  Result := QueryConfig2(ServiceName, SERVICE_CONFIG_FAILURE_ACTIONS_FLAG, Buffer);

  if Buffer <> nil then
  begin
    FailureActionsOnNonCrashFailures := PServiceConfigFlag(Buffer)^.Enabled <> 0;
    FreeMem(Buffer);
  end;
end;

function GetServiceDelayedAutoStartInfo(ServiceName: String; var DelayedAutostart: Boolean): Integer;
var
  Buffer: Pointer;
begin
  DelayedAutostart := False;

  Result := QueryConfig2(ServiceName, SERVICE_CONFIG_DELAYED_AUTO_START_INFO, Buffer);

  if Buffer <> nil then
  begin
    DelayedAutostart := PServiceConfigFlag(Buffer)^.Enabled <> 0;
    FreeMem(Buffer);
  end;
end;

function SetServiceDescription(ServiceName: String; Description: String): Integer;
var
  WideDescription: WideString;
  ServiceDescription: TServiceDescriptionW;
begin
  WideDescription := Description;
  ServiceDescription.lpDescription := WideTextPointer(WideDescription);

  Result := ChangeConfig2(ServiceName, SERVICE_CONFIG_DESCRIPTION, @ServiceDescription, SERVICE_CHANGE_CONFIG);
end;

function SetServiceStartType(ServiceName: String; StartType: DWORD): Integer;
begin
  Result := ChangeConfig(ServiceName, StartType, nil, nil, nil);
end;

function SetServiceLogon(ServiceName: String; Username: String; Password: String): Integer;
begin
  if Username = '' then
    Result := ERROR_INVALID_PARAMETER
  else
    Result := ChangeConfig(ServiceName, SERVICE_NO_CHANGE, nil, PChar(NormalizeAccountName(Username)), PChar(Password));
end;

function SetServiceBinaryPath(ServiceName: String; BinaryPath: String): Integer;
begin
  Result := ChangeConfig(ServiceName, SERVICE_NO_CHANGE, PChar(BinaryPath), nil, nil);
end;

function SetServiceFailure(ServiceName: String; ResetPeriod: DWORD;
  RebootMessage: String; Command: String; Action1: Integer; ActionDelay1: DWORD;
  Action2: Integer; ActionDelay2: DWORD; Action3: Integer; ActionDelay3: DWORD): Integer;
var
  FailureActions: TServiceFailureActionsW;
  ServiceActions: TServiceActions;
  WideRebootMessage: WideString;
  WideCommand: WideString;
  ServiceAccessType: DWORD;
begin
  if (Action1 = SC_ACTION_RESTART) or (Action2 = SC_ACTION_RESTART) or (Action3 = SC_ACTION_RESTART) then
    ServiceAccessType := SERVICE_CHANGE_CONFIG or SERVICE_START
  else
    ServiceAccessType := SERVICE_CHANGE_CONFIG;

  ServiceActions[0].aType := DWORD(Action1);
  ServiceActions[0].Delay := ActionDelay1;
  ServiceActions[1].aType := DWORD(Action2);
  ServiceActions[1].Delay := ActionDelay2;
  ServiceActions[2].aType := DWORD(Action3);
  ServiceActions[2].Delay := ActionDelay3;

  WideRebootMessage := RebootMessage;
  WideCommand := Command;

  FailureActions.dwResetPeriod := ResetPeriod;
  FailureActions.lpRebootMsg := WideTextPointer(WideRebootMessage);
  FailureActions.lpCommand := WideTextPointer(WideCommand);
  FailureActions.cActions := FAILURE_ACTION_COUNT;
  FailureActions.lpsaActions := @ServiceActions;

  Result := ChangeConfig2(ServiceName, SERVICE_CONFIG_FAILURE_ACTIONS, @FailureActions, ServiceAccessType);
end;

function SetServiceFailureFlag(ServiceName: String; FailureActionsOnNonCrashFailures: Boolean): Integer;
var
  ServiceConfigFlag: TServiceConfigFlag;
begin
  ServiceConfigFlag.Enabled := Ord(FailureActionsOnNonCrashFailures);

  Result := ChangeConfig2(ServiceName, SERVICE_CONFIG_FAILURE_ACTIONS_FLAG, @ServiceConfigFlag, SERVICE_CHANGE_CONFIG);
end;

function SetServiceDelayedAutoStartInfo(ServiceName: String; DelayedAutostart: Boolean): Integer;
var
  ServiceConfigFlag: TServiceConfigFlag;
begin
  ServiceConfigFlag.Enabled := Ord(DelayedAutostart);

  Result := ChangeConfig2(ServiceName, SERVICE_CONFIG_DELAYED_AUTO_START_INFO, @ServiceConfigFlag, SERVICE_CHANGE_CONFIG);
end;

function ServiceIsRunning(ServiceName: String; var IsRunning: Boolean): Integer;
var
  Status: DWORD;
begin
  Result := GetServiceStatus(ServiceName, Status);

  if Result = 0 then
    IsRunning := Status = SERVICE_RUNNING
  else
    IsRunning := False;
end;

function ServiceIsStopped(ServiceName: String; var IsStopped: Boolean): Integer;
var
  Status: DWORD;
begin
  Result := GetServiceStatus(ServiceName, Status);

  if Result = 0 then
    IsStopped := Status = SERVICE_STOPPED
  else
    IsStopped := False;
end;

function ServiceIsPaused(ServiceName: String; var IsPaused: Boolean): Integer;
var
  Status: DWORD;
begin
  Result := GetServiceStatus(ServiceName, Status);

  if Result = 0 then
    IsPaused := Status = SERVICE_PAUSED
  else
    IsPaused := False;
end;

function RestartService(ServiceName: String; ServiceArguments: String; Timeout: Integer): Integer;
var
  DependentServices: TServiceNames;
  i: Integer;
begin
  Result := GetActiveDependents(ServiceName, DependentServices);

  if Result = 0 then
  begin
    Result := StopService(ServiceName, False, Timeout);

    if Result = ERROR_SERVICE_NOT_ACTIVE then
      Result := 0;
  end;

  if Result = 0 then
    Result := StartService(ServiceName, ServiceArguments, Timeout);

  i := Length(DependentServices) - 1;

  while (Result = 0) and (i >= 0) do
  begin
    Result := StartService(DependentServices[i], '', Timeout);

    if Result = ERROR_SERVICE_ALREADY_RUNNING then
      Result := 0;

    Dec(i);
  end;
end;

function InstallService(ServiceName, DisplayName: String; ServiceType: DWORD;
  StartType: DWORD; BinaryPathName: String; Dependencies: String;
  Username: String; Password: String): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  DependencyList: String;
  PDependencies: PChar;
  PUsername: PChar;
  PPassword: PChar;
const
  ReplaceDelimiter: String = '/';

  function Replace(Value: String): String;
  begin
    Result := '';

    while Pos(ReplaceDelimiter, Value) <> 0 do
    begin
      Result := Result + Copy(Value, 1, Pos(ReplaceDelimiter, Value) -1) + Chr(0);
      Delete(Value, 1, Pos(ReplaceDelimiter, Value));
    end;

    Result := Result + Value + Chr(0) + Chr(0);
  end;

begin
  Result := 0;

  if Dependencies = '' then
    PDependencies := nil
  else
  begin
    DependencyList := Replace(Dependencies);
    PDependencies := PChar(DependencyList);
  end;

  Username := NormalizeAccountName(Username);

  if Username = '' then
    PUsername := nil
  else
    PUsername := PChar(Username);

  if Password = '' then
    PPassword := nil
  else
    PPassword := PChar(Password);

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT or SC_MANAGER_CREATE_SERVICE);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := CreateService(ManagerHandle,
                                   PChar(ServiceName),
                                   PChar(DisplayName),
                                   SERVICE_QUERY_STATUS,
                                   ServiceType,
                                   StartType,
                                   SERVICE_ERROR_NORMAL,
                                   PChar(BinaryPathName),
                                   nil,
                                   nil,
                                   PDependencies,
                                   PUsername,
                                   PPassword);

    if ServiceHandle <> 0 then
      CloseServiceHandle(ServiceHandle)
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function RemoveService(ServiceName: String): Integer;
var
  ManagerHandle: SC_HANDLE;
  ServiceHandle: SC_HANDLE;
  LockHandle: SC_LOCK;
begin
  Result := 0;

  ManagerHandle := OpenSCManager('', nil, SC_MANAGER_CONNECT or SC_MANAGER_LOCK);

  if ManagerHandle <> 0 then
  begin
    ServiceHandle := OpenService(ManagerHandle, PChar(ServiceName), _DELETE);

    if ServiceHandle <> 0 then
    begin
      LockHandle := LockServiceDatabase(ManagerHandle);

      if LockHandle <> nil then
      begin
        if not DeleteService(ServiceHandle) then
          Result := GetLastError;

        UnlockServiceDatabase(LockHandle);
      end
      else
        Result := GetLastError;

      CloseServiceHandle(ServiceHandle);
    end
    else
      Result := GetLastError;

    CloseServiceHandle(ManagerHandle);
  end
  else
    Result := GetLastError;
end;

function GetErrorMessage(ErrorCode: Integer): String;
begin
  Result := SysErrorMessage(ErrorCode);
end;

end.
