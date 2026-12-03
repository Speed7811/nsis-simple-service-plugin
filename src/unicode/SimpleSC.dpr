library SimpleSC;

uses
  Winapi.Windows,
  System.SysUtils,
  NSIS in 'NSIS.pas',
  ServiceControl in 'ServiceControl.pas',
  LSASecurityControl in 'LSASecurityControl.pas';

const
  PLUGIN_EXCEPTION_ERROR = 1359;
  SE_SHUTDOWN_PRIVILEGE = 'SeShutdownPrivilege';
  SE_SERVICE_LOGON_RIGHT = 'SeServiceLogonRight';
  SC_ACTION_REBOOT = 2;

function BoolToStr(Value: Boolean): String;
begin
  if Value then
    Result := '1'
  else
    Result := '0';
end;

function DWordToStr(Value: DWORD): String;
begin
  Result := IntToStr(Int64(Value));
end;

function ParseBool(const Value: String; var Flag: Boolean): Boolean;
begin
  Result := (Value = '0') or (Value = '1');
  Flag := Value = '1';
end;

function ParseInt64(const Value: String; var Number: Int64): Boolean;
var
  Code: Integer;
begin
  Number := 0;
  Result := (Value <> '') and (Value = Trim(Value));

  if Result then
  begin
    Val(Value, Number, Code);
    Result := Code = 0;

    if not Result then
      Number := 0;
  end;
end;

function ParseInteger(const Value: String; var Number: Integer): Boolean;
var
  Number64: Int64;
begin
  Result := ParseInt64(Value, Number64) and (Number64 >= Low(Integer)) and (Number64 <= High(Integer));

  if Result then
    Number := Number64
  else
    Number := 0;
end;

function ParseDWord(const Value: String; var Number: DWORD): Boolean;
var
  Number64: Int64;
begin
  Result := ParseInt64(Value, Number64) and (Number64 >= -1) and (Number64 <= High(DWORD));

  if Result then
    Number := DWORD(Number64)
  else
    Number := 0;
end;

function ParseTimeout(const Value: String; var Timeout: Integer): Boolean;
begin
  Result := ParseInteger(Value, Timeout) and (Timeout >= 0);
end;

function ExceptionErrorCode: Integer;
begin
  if ExceptObject is EOSError then
    Result := EOSError(ExceptObject).ErrorCode
  else if ExceptObject is EOutOfMemory then
    Result := ERROR_NOT_ENOUGH_MEMORY
  else
    Result := PLUGIN_EXCEPTION_ERROR;
end;

procedure InstallService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  DisplayName: String;
  ServiceTypeValue: String;
  StartTypeValue: String;
  BinaryPath: String;
  Dependencies: String;
  Username: String;
  Password: String;
  ServiceType: DWORD;
  StartType: DWORD;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  DisplayName := PopString;
  ServiceTypeValue := PopString;
  StartTypeValue := PopString;
  BinaryPath := PopString;
  Dependencies := PopString;
  Username := PopString;
  Password := PopString;

  try
    if ParseDWord(ServiceTypeValue, ServiceType) and ParseDWord(StartTypeValue, StartType) then
      ServiceResult := ServiceControl.InstallService(ServiceName, DisplayName, ServiceType, StartType, BinaryPath, Dependencies, Username, Password)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure RemoveService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;

  try
    ServiceResult := ServiceControl.RemoveService(ServiceName);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure StartService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ServiceArguments: String;
  TimeoutValue: String;
  Timeout: Integer;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  ServiceArguments := PopString;
  TimeoutValue := PopString;

  try
    if ParseTimeout(TimeoutValue, Timeout) then
      ServiceResult := ServiceControl.StartService(ServiceName, ServiceArguments, Timeout)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure StopService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  WaitForFileReleaseValue: String;
  TimeoutValue: String;
  WaitForFileRelease: Boolean;
  Timeout: Integer;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  WaitForFileReleaseValue := PopString;
  TimeoutValue := PopString;

  try
    if ParseBool(WaitForFileReleaseValue, WaitForFileRelease) and ParseTimeout(TimeoutValue, Timeout) then
      ServiceResult := ServiceControl.StopService(ServiceName, WaitForFileRelease, Timeout)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure PauseService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  TimeoutValue: String;
  Timeout: Integer;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  TimeoutValue := PopString;

  try
    if ParseTimeout(TimeoutValue, Timeout) then
      ServiceResult := ServiceControl.PauseService(ServiceName, Timeout)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure ContinueService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  TimeoutValue: String;
  Timeout: Integer;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  TimeoutValue := PopString;

  try
    if ParseTimeout(TimeoutValue, Timeout) then
      ServiceResult := ServiceControl.ContinueService(ServiceName, Timeout)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceName(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  DisplayName: String;
  ServiceName: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  DisplayName := PopString;
  ServiceName := '';

  try
    ServiceResult := ServiceControl.GetServiceName(DisplayName, ServiceName);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(ServiceName);
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceDisplayName(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  DisplayName: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  DisplayName := '';

  try
    ServiceResult := ServiceControl.GetServiceDisplayName(ServiceName, DisplayName);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(DisplayName);
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceStatus(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  Status: DWORD;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  Status := 0;

  try
    ServiceResult := ServiceControl.GetServiceStatus(ServiceName, Status);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(DWordToStr(Status));
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceBinaryPath(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  BinaryPath: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  BinaryPath := '';

  try
    ServiceResult := ServiceControl.GetServiceBinaryPath(ServiceName, BinaryPath);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BinaryPath);
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceDescription(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  Description: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  Description := '';

  try
    ServiceResult := ServiceControl.GetServiceDescription(ServiceName, Description);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(Description);
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceStartType(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  StartType: DWORD;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  StartType := 0;

  try
    ServiceResult := ServiceControl.GetServiceStartType(ServiceName, StartType);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(DWordToStr(StartType));
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceLogon(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  Username: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  Username := '';

  try
    ServiceResult := ServiceControl.GetServiceLogon(ServiceName, Username);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(Username);
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceFailure(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ResetPeriod: DWORD;
  RebootMessage: String;
  Command: String;
  Action1: Integer;
  ActionDelay1: DWORD;
  Action2: Integer;
  ActionDelay2: DWORD;
  Action3: Integer;
  ActionDelay3: DWORD;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;

  ResetPeriod := 0;
  RebootMessage := '';
  Command := '';
  Action1 := 0;
  ActionDelay1 := 0;
  Action2 := 0;
  ActionDelay2 := 0;
  Action3 := 0;
  ActionDelay3 := 0;

  try
    ServiceResult := ServiceControl.GetServiceFailure(ServiceName, ResetPeriod, RebootMessage, Command, Action1, ActionDelay1, Action2, ActionDelay2, Action3, ActionDelay3);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(DWordToStr(ActionDelay3));
  PushString(IntToStr(Action3));
  PushString(DWordToStr(ActionDelay2));
  PushString(IntToStr(Action2));
  PushString(DWordToStr(ActionDelay1));
  PushString(IntToStr(Action1));
  PushString(Command);
  PushString(RebootMessage);
  PushString(DWordToStr(ResetPeriod));
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceFailureFlag(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  FailureActionsOnNonCrashFailures: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  FailureActionsOnNonCrashFailures := False;

  try
    ServiceResult := ServiceControl.GetServiceFailureFlag(ServiceName, FailureActionsOnNonCrashFailures);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BoolToStr(FailureActionsOnNonCrashFailures));
  PushString(IntToStr(ServiceResult));
end;

procedure GetServiceDelayedAutoStartInfo(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  DelayedAutostart: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  DelayedAutostart := False;

  try
    ServiceResult := ServiceControl.GetServiceDelayedAutoStartInfo(ServiceName, DelayedAutostart);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BoolToStr(DelayedAutostart));
  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceDescription(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  Description: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  Description := PopString;

  try
    ServiceResult := ServiceControl.SetServiceDescription(ServiceName, Description);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceStartType(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  StartTypeValue: String;
  ServiceStartType: DWORD;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  StartTypeValue := PopString;

  try
    if ParseDWord(StartTypeValue, ServiceStartType) then
      ServiceResult := ServiceControl.SetServiceStartType(ServiceName, ServiceStartType)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceLogon(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  Username: String;
  Password: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  Username := PopString;
  Password := PopString;

  try
    ServiceResult := ServiceControl.SetServiceLogon(ServiceName, Username, Password);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceBinaryPath(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  BinaryPath: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  BinaryPath := PopString;

  try
    ServiceResult := ServiceControl.SetServiceBinaryPath(ServiceName, BinaryPath);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceFailure(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ResetPeriodValue: String;
  RebootMessage: String;
  Command: String;
  Action1Value: String;
  ActionDelay1Value: String;
  Action2Value: String;
  ActionDelay2Value: String;
  Action3Value: String;
  ActionDelay3Value: String;
  ResetPeriod: DWORD;
  Action1: Integer;
  ActionDelay1: DWORD;
  Action2: Integer;
  ActionDelay2: DWORD;
  Action3: Integer;
  ActionDelay3: DWORD;
  RebootRequested: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  ResetPeriodValue := PopString;
  RebootMessage := PopString;
  Command := PopString;
  Action1Value := PopString;
  ActionDelay1Value := PopString;
  Action2Value := PopString;
  ActionDelay2Value := PopString;
  Action3Value := PopString;
  ActionDelay3Value := PopString;

  try
    if ParseDWord(ResetPeriodValue, ResetPeriod) and
       ParseInteger(Action1Value, Action1) and ParseDWord(ActionDelay1Value, ActionDelay1) and
       ParseInteger(Action2Value, Action2) and ParseDWord(ActionDelay2Value, ActionDelay2) and
       ParseInteger(Action3Value, Action3) and ParseDWord(ActionDelay3Value, ActionDelay3) then
    begin
      RebootRequested := (Action1 = SC_ACTION_REBOOT) or (Action2 = SC_ACTION_REBOOT) or (Action3 = SC_ACTION_REBOOT);

      if RebootRequested then
        ServiceResult := LSASecurityControl.EnablePrivilege(SE_SHUTDOWN_PRIVILEGE)
      else
        ServiceResult := 0;

      if ServiceResult = 0 then
      begin
        ServiceResult := ServiceControl.SetServiceFailure(ServiceName, ResetPeriod, RebootMessage, Command, Action1, ActionDelay1,
                                                          Action2, ActionDelay2, Action3, ActionDelay3);

        if RebootRequested then
          LSASecurityControl.DisablePrivilege(SE_SHUTDOWN_PRIVILEGE);
      end;
    end
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceFailureFlag(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  FailureActionsOnNonCrashFailuresValue: String;
  FailureActionsOnNonCrashFailures: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  FailureActionsOnNonCrashFailuresValue := PopString;

  try
    if ParseBool(FailureActionsOnNonCrashFailuresValue, FailureActionsOnNonCrashFailures) then
      ServiceResult := ServiceControl.SetServiceFailureFlag(ServiceName, FailureActionsOnNonCrashFailures)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure SetServiceDelayedAutoStartInfo(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  DelayedAutostartValue: String;
  DelayedAutostart: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  DelayedAutostartValue := PopString;

  try
    if ParseBool(DelayedAutostartValue, DelayedAutostart) then
      ServiceResult := ServiceControl.SetServiceDelayedAutoStartInfo(ServiceName, DelayedAutostart)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure ServiceIsRunning(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  IsRunning: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  IsRunning := False;

  try
    ServiceResult := ServiceControl.ServiceIsRunning(ServiceName, IsRunning);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BoolToStr(IsRunning));
  PushString(IntToStr(ServiceResult));
end;

procedure ServiceIsStopped(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  IsStopped: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  IsStopped := False;

  try
    ServiceResult := ServiceControl.ServiceIsStopped(ServiceName, IsStopped);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BoolToStr(IsStopped));
  PushString(IntToStr(ServiceResult));
end;

procedure ServiceIsPaused(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  IsPaused: Boolean;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  IsPaused := False;

  try
    ServiceResult := ServiceControl.ServiceIsPaused(ServiceName, IsPaused);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(BoolToStr(IsPaused));
  PushString(IntToStr(ServiceResult));
end;

procedure RestartService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ServiceArguments: String;
  TimeoutValue: String;
  Timeout: Integer;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;
  ServiceArguments := PopString;
  TimeoutValue := PopString;

  try
    if ParseTimeout(TimeoutValue, Timeout) then
      ServiceResult := ServiceControl.RestartService(ServiceName, ServiceArguments, Timeout)
    else
      ServiceResult := ERROR_INVALID_PARAMETER;
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure ExistsService(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ServiceName: String;
  ServiceResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ServiceName := PopString;

  try
    ServiceResult := ServiceControl.ExistsService(ServiceName);
  except
    ServiceResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(ServiceResult));
end;

procedure GrantServiceLogonPrivilege(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  AccountName: String;
  LSAResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  AccountName := PopString;

  try
    LSAResult := LSASecurityControl.GrantPrivilege(AccountName, SE_SERVICE_LOGON_RIGHT);
  except
    LSAResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(LSAResult));
end;

procedure RemoveServiceLogonPrivilege(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  AccountName: String;
  LSAResult: Integer;
begin
  Init(hwndParent, string_size, variables, stacktop);

  AccountName := PopString;

  try
    LSAResult := LSASecurityControl.RemovePrivilege(AccountName, SE_SERVICE_LOGON_RIGHT);
  except
    LSAResult := ExceptionErrorCode;
  end;

  PushString(IntToStr(LSAResult));
end;

procedure GetErrorMessage(const hwndParent: HWND; const string_size: integer;
  const variables: PChar; const stacktop: pointer); cdecl;
var
  ErrorCodeValue: String;
  ErrorCode: Int64;
  ErrorMessage: String;
begin
  Init(hwndParent, string_size, variables, stacktop);

  ErrorCodeValue := PopString;
  ErrorMessage := '';

  try
    if ParseInt64(ErrorCodeValue, ErrorCode) and (ErrorCode >= Low(Integer)) and (ErrorCode <= High(DWORD)) then
      ErrorMessage := ServiceControl.GetErrorMessage(Integer(ErrorCode));
  except
    ErrorMessage := '';
  end;

  PushString(ErrorMessage);
end;

exports InstallService;
exports RemoveService;
exports StartService;
exports StopService;
exports PauseService;
exports ContinueService;
exports GetServiceName;
exports GetServiceDisplayName;
exports GetServiceStatus;
exports GetServiceBinaryPath;
exports GetServiceDescription;
exports GetServiceStartType;
exports GetServiceLogon;
exports GetServiceFailure;
exports GetServiceFailureFlag;
exports GetServiceDelayedAutoStartInfo;
exports SetServiceDescription;
exports SetServiceStartType;
exports SetServiceLogon;
exports SetServiceBinaryPath;
exports SetServiceFailure;
exports SetServiceFailureFlag;
exports SetServiceDelayedAutoStartInfo;
exports ServiceIsRunning;
exports ServiceIsStopped;
exports ServiceIsPaused;
exports RestartService;
exports ExistsService;
exports GrantServiceLogonPrivilege;
exports RemoveServiceLogonPrivilege;
exports GetErrorMessage;

end.
