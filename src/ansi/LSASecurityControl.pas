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

The original code is LSASecurityControl.pas, released April 16, 2007.

The initial developer of the original code is Speed7811 (https://github.com/Speed7811).

SimpleSC - NSIS Service Control Plugin is written, published and maintained by Speed7811.
}
unit LSASecurityControl;

interface

uses
  Windows, SysUtils;

  function GrantPrivilege(AccountName: String; PrivilegeName: String): Integer;
  function RemovePrivilege(AccountName: String; PrivilegeName: String): Integer;
  function EnablePrivilege(PrivilegeName: String): Integer;
  function DisablePrivilege(PrivilegeName: String): Integer;

implementation

type
  LSA_HANDLE = Pointer;
  TLSAHandle = LSA_HANDLE;

  LSA_UNICODE_STRING = record
    Length: Word;
    MaximumLength: Word;
    Buffer: PWideChar;
  end;
  TLSAUnicodeString = LSA_UNICODE_STRING;
  PLSAUnicodeString = ^TLSAUnicodeString;

  LSA_OBJECT_ATTRIBUTES = record
    Length: ULONG;
    RootDirectory: THandle;
    ObjectName: PLSAUnicodeString;
    Attributes: ULONG;
    SecurityDescriptor: Pointer;
    SecurityQualityOfService: Pointer;
  end;
  TLsaObjectAttributes = LSA_OBJECT_ATTRIBUTES;
  PLsaObjectAttributes = ^TLsaObjectAttributes;

  function LsaOpenPolicy(SystemName: PLSAUnicodeString; var ObjectAttributes: TLsaObjectAttributes; DesiredAccess: ACCESS_MASK;  var PolicyHandle: LSA_HANDLE): DWORD; stdcall; external 'advapi32.dll';
  function LsaAddAccountRights(PolicyHandle: LSA_HANDLE; AccountSid: PSID; UserRights: PLSAUnicodeString; CountOfRights: ULONG): DWORD; stdcall; external 'advapi32.dll';
  function LsaRemoveAccountRights(PolicyHandle: LSA_HANDLE; AccountSid: PSID; AllRights: Boolean; UserRights: PLSAUnicodeString; CountOfRights: ULONG): DWORD; stdcall; external 'advapi32.dll';
  function LsaClose(ObjectHandle: LSA_HANDLE): DWORD; stdcall; external 'advapi32.dll';
  function LsaNtStatusToWinError(Status: DWORD): ULONG; stdcall; external 'advapi32.dll';

const
  POLICY_CREATE_ACCOUNT = $00000010;
  POLICY_LOOKUP_NAMES = $00000800;
  STATUS_SUCCESS = DWORD($00000000);
  STATUS_OBJECT_NAME_NOT_FOUND = DWORD($C0000034);
  LOCAL_ACCOUNT_PREFIX = '.\';

function NormalizeAccountName(const AccountName: String): String;
begin
  if Copy(AccountName, 1, Length(LOCAL_ACCOUNT_PREFIX)) = LOCAL_ACCOUNT_PREFIX then
    Result := Copy(AccountName, Length(LOCAL_ACCOUNT_PREFIX) + 1, Length(AccountName))
  else
    Result := AccountName;
end;

function GetAccountSid(const AccountName: String; var Sid: PSID): Integer;
var
  DomainSize: DWORD;
  SidSize: DWORD;
  Domain: String;
  Use: SID_NAME_USE;
  LookupName: String;
begin
  Sid := nil;
  SidSize := 0;
  DomainSize := 0;
  LookupName := NormalizeAccountName(AccountName);

  if LookupName = '' then
  begin
    Result := ERROR_INVALID_PARAMETER;
    Exit;
  end;

  if LookupAccountName(nil, PChar(LookupName), nil, SidSize, nil, DomainSize, Use) then
    Result := ERROR_NONE_MAPPED
  else
  begin
    Result := GetLastError;

    if Result = ERROR_INSUFFICIENT_BUFFER then
    begin
      Result := 0;
      SetLength(Domain, DomainSize);
      Sid := AllocMem(SidSize);

      if not LookupAccountName(nil, PChar(LookupName), Sid, SidSize, PChar(Domain), DomainSize, Use) then
      begin
        Result := GetLastError;
        FreeMem(Sid);
        Sid := nil;
      end;
    end;
  end;
end;

function ChangeAccountRight(AccountName: String; PrivilegeName: String; Grant: Boolean): Integer;
var
  Sid: PSID;
  PolicyHandle: TLSAHandle;
  LSAPrivilegeName: TLSAUnicodeString;
  LSAObjectAttributes: TLsaObjectAttributes;
  WidePrivilegeName: WideString;
  Status: DWORD;
begin
  WidePrivilegeName := PrivilegeName;

  if WidePrivilegeName = '' then
  begin
    Result := ERROR_INVALID_PARAMETER;
    Exit;
  end;

  Result := GetAccountSid(AccountName, Sid);

  if Result = 0 then
  try
    LSAPrivilegeName.Length := Length(WidePrivilegeName) * SizeOf(WideChar);
    LSAPrivilegeName.MaximumLength := LSAPrivilegeName.Length + SizeOf(WideChar);
    LSAPrivilegeName.Buffer := PWideChar(WidePrivilegeName);

    ZeroMemory(@LSAObjectAttributes, SizeOf(TLsaObjectAttributes));
    PolicyHandle := nil;

    Status := LsaOpenPolicy(nil, LSAObjectAttributes, POLICY_LOOKUP_NAMES or POLICY_CREATE_ACCOUNT, PolicyHandle);

    if Status = STATUS_SUCCESS then
    try
      if Grant then
        Status := LsaAddAccountRights(PolicyHandle, Sid, @LSAPrivilegeName, 1)
      else
      begin
        Status := LsaRemoveAccountRights(PolicyHandle, Sid, False, @LSAPrivilegeName, 1);

        if Status = STATUS_OBJECT_NAME_NOT_FOUND then
          Status := STATUS_SUCCESS;
      end;
    finally
      LsaClose(PolicyHandle);
    end;

    Result := LsaNtStatusToWinError(Status);
  finally
    FreeMem(Sid);
  end;
end;

function AdjustPrivilege(PrivilegeName: String; Enable: Boolean): Integer;
var
  TokenHandle: THandle;
  TokenPrivileges: TOKEN_PRIVILEGES;
  PreviousState: TOKEN_PRIVILEGES;
  ReturnLength: Cardinal;
begin
  Result := 0;

  if OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES or TOKEN_QUERY, TokenHandle) then
  begin
    try

      if LookupPrivilegeValue(nil, PChar(PrivilegeName), TokenPrivileges.Privileges[0].Luid) then
      begin
        TokenPrivileges.PrivilegeCount := 1;

        if Enable then
          TokenPrivileges.Privileges[0].Attributes := SE_PRIVILEGE_ENABLED
        else
          TokenPrivileges.Privileges[0].Attributes := 0;

        if AdjustTokenPrivileges(TokenHandle, False, TokenPrivileges, SizeOf(TokenPrivileges), PreviousState, ReturnLength) then
        begin
          if GetLastError = ERROR_NOT_ALL_ASSIGNED then
            Result := ERROR_NOT_ALL_ASSIGNED;
        end
        else
          Result := GetLastError;
      end
      else
        Result := GetLastError;

    finally
      CloseHandle(TokenHandle);
    end;
  end
  else
    Result := GetLastError;

end;

function GrantPrivilege(AccountName: String; PrivilegeName: String): Integer;
begin
  Result := ChangeAccountRight(AccountName, PrivilegeName, True);
end;

function RemovePrivilege(AccountName: String; PrivilegeName: String): Integer;
begin
  Result := ChangeAccountRight(AccountName, PrivilegeName, False);
end;

function EnablePrivilege(PrivilegeName: String): Integer;
begin
  Result := AdjustPrivilege(PrivilegeName, True);
end;

function DisablePrivilege(PrivilegeName: String): Integer;
begin
  Result := AdjustPrivilege(PrivilegeName, False);
end;

end.
