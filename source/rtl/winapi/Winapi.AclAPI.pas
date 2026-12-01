unit Winapi.AclAPI;

{ Delphi's Winapi.AclAPI for MoonCompiler (FPC): FPC's AclAPI passed on.
  FPC has two SE_OBJECT_TYPE enumerations: its AclAPI takes the Windows
  unit's, while SE_FILE_OBJECT and the rest come from AccCtrl (as in
  Delphi). These overloads take AccCtrl's. }

interface

uses
  Windows, AccCtrl, export AclAPI;

type
  PPSID = ^PSID;
  PPACL = ^PACL;

function GetNamedSecurityInfoW(pObjectName: LPWSTR; ObjectType: AccCtrl.SE_OBJECT_TYPE;
  SecurityInfo: SECURITY_INFORMATION; ppsidOwner, ppsidGroup: PPSID; ppDacl, ppSacl: PPACL;
  var ppSecurityDescriptor: PSECURITY_DESCRIPTOR): DWORD; overload; stdcall;
  external 'advapi32.dll' name 'GetNamedSecurityInfoW';
function SetNamedSecurityInfoW(pObjectName: LPWSTR; ObjectType: AccCtrl.SE_OBJECT_TYPE;
  SecurityInfo: SECURITY_INFORMATION; psidOwner, psidGroup: PSID; pDacl, pSacl: PACL): DWORD; overload; stdcall;
  external 'advapi32.dll' name 'SetNamedSecurityInfoW';
function GetSecurityInfo(handle: THandle; ObjectType: AccCtrl.SE_OBJECT_TYPE;
  SecurityInfo: SECURITY_INFORMATION; ppsidOwner, ppsidGroup: PPSID; ppDacl, ppSacl: PPACL;
  var ppSecurityDescriptor: PSECURITY_DESCRIPTOR): DWORD; overload; stdcall;
  external 'advapi32.dll' name 'GetSecurityInfo';
function SetSecurityInfo(handle: THandle; ObjectType: AccCtrl.SE_OBJECT_TYPE;
  SecurityInfo: SECURITY_INFORMATION; psidOwner, psidGroup: PSID; pDacl, pSacl: PACL): DWORD; overload; stdcall;
  external 'advapi32.dll' name 'SetSecurityInfo';

implementation

end.
