unit Vcl.Shell.ShellCtrls;

{ Delphi's Vcl.Shell.ShellCtrls names SC uses, for MoonCompiler (FPC):
  TShellFolder, one item of the shell namespace as Delphi models it - its
  item ID relative to the parent and absolute, and the IShellFolder it was
  created with (the parent's: display name and attributes are asked of it).
  The VCL's shell controls themselves are not here; SC has its own. }

interface

uses
  Winapi.Windows, Winapi.ActiveX, Winapi.ShlObj, SysUtils, Classes;

type
  TShellFolder = class
  private
    FParent: TShellFolder;
    FPIDL: PItemIDList;
    FFullPIDL: PItemIDList;
    FShellFolder: IShellFolder;
    function GetParentShellFolder: IShellFolder;
    function GetDisplayName: string;
    function GetPathName: string;
    function GetIsFolder: Boolean;
  public
    { ID is relative to AParent (absolute when AParent is nil); it is copied }
    constructor Create(AParent: TShellFolder; ID: PItemIDList; SF: IShellFolder);
    destructor Destroy; override;
    property AbsoluteID: PItemIDList read FFullPIDL;
    property RelativeID: PItemIDList read FPIDL;
    property Parent: TShellFolder read FParent;
    property ShellFolder: IShellFolder read FShellFolder;
    property ParentShellFolder: IShellFolder read GetParentShellFolder;
    property DisplayName: string read GetDisplayName;
    property PathName: string read GetPathName;
    property IsFolder: Boolean read GetIsFolder;
  end;

implementation

function ILClone(pidl: PItemIDList): PItemIDList; stdcall; external 'shell32.dll' name 'ILClone';
function ILCombine(pidl1, pidl2: PItemIDList): PItemIDList; stdcall; external 'shell32.dll' name 'ILCombine';
procedure ILFree(pidl: PItemIDList); stdcall; external 'shell32.dll' name 'ILFree';
function StrRetToBufW(pstr: Pointer; pidl: PItemIDList; pszBuf: PWideChar; cchBuf: UINT): HRESULT; stdcall;
  external 'shlwapi.dll' name 'StrRetToBufW';

constructor TShellFolder.Create(AParent: TShellFolder; ID: PItemIDList; SF: IShellFolder);
begin
  inherited Create;
  FParent := AParent;
  FShellFolder := SF;
  FPIDL := ILClone(ID);
  if Assigned(AParent) and Assigned(AParent.FFullPIDL) then
    FFullPIDL := ILCombine(AParent.FFullPIDL, ID)
  else
    FFullPIDL := ILClone(ID);
end;

destructor TShellFolder.Destroy;
begin
  if Assigned(FPIDL) then
    ILFree(FPIDL);
  if Assigned(FFullPIDL) then
    ILFree(FFullPIDL);
  inherited Destroy;
end;

function TShellFolder.GetParentShellFolder: IShellFolder;
begin
  if Assigned(FParent) and Assigned(FParent.FShellFolder) then
    Result := FParent.FShellFolder
  else if Assigned(FShellFolder) then
    Result := FShellFolder
  else
    SHGetDesktopFolder(Result);
end;

function NameOf(const AFolder: IShellFolder; APidl: PItemIDList; AFlags: DWORD): string;
var
  Ret: TStrRet;
  Buffer: array[0..MAX_PATH] of WideChar;
begin
  Result := '';
  if Assigned(AFolder) and Succeeded(AFolder.GetDisplayNameOf(APidl, AFlags, Ret)) and
     Succeeded(StrRetToBufW(@Ret, APidl, @Buffer[0], Length(Buffer))) then
    Result := PWideChar(@Buffer[0]);
end;

function TShellFolder.GetDisplayName: string;
begin
  Result := NameOf(GetParentShellFolder, FPIDL, SHGDN_INFOLDER);
end;

function TShellFolder.GetPathName: string;
begin
  Result := NameOf(GetParentShellFolder, FPIDL, SHGDN_FORPARSING);
end;

function TShellFolder.GetIsFolder: Boolean;
var
  Attributes: ULONG;
  Item: PItemIDList;
begin
  Attributes := SFGAO_FOLDER;
  Item := FPIDL;
  Result := Succeeded(GetParentShellFolder.GetAttributesOf(1, @Item, @Attributes)) and
    (Attributes and SFGAO_FOLDER <> 0);
end;

end.
