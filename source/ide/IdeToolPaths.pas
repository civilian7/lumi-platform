unit IdeToolPaths;

{ Where lumiStudio finds the tools it starts: lumi.exe (beside the IDE's own, or LUMI) and the compiler toolchain
  (LUMI_TOOLCHAIN, or the MoonCompiler checkout beside the platform's). }

interface

{ lumi.exe: the environment variable LUMI, else the one in the IDE's own folder }
function LumiExePath: string;

{ the compiler toolchain folder: the environment variable LUMI_TOOLCHAIN, else MoonCompiler\toolchain beside the
  platform's folder }
function ToolchainFolder: string;

implementation

uses
  System.SysUtils;

function LumiExePath: string;
begin
  Result := GetEnvironmentVariable('LUMI');
  if Result = '' then
    Result := ExtractFilePath(ParamStr(0)) + 'lumi.exe';
end;

function ToolchainFolder: string;
begin
  Result := GetEnvironmentVariable('LUMI_TOOLCHAIN');
  if Result = '' then
    Result := ExpandFileName(ExtractFilePath(LumiExePath) + '..\..\MoonCompiler\toolchain');
end;

end.
