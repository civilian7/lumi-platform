{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Net.Consts.Server;

interface

/// <summary>이 유닛의 resourcestring 을 번역 등록표에 올린다. initialization 이 스스로 부르며, 다시 불러도 안전하다.</summary>
procedure Register;
/// <summary>등록표에서 이 유닛의 항목을 내린다. finalization 이 스스로 부른다.</summary>
/// <remarks>주의: 등록표의 키가 주소 자체라, 이 유닛이 담긴 BPL 이 언로드된 뒤에도 항목이 남으면
/// 같은 주소를 쓰는 다른 모듈의 문자열이 엉뚱한 키로 해석된다.</remarks>
procedure Unregister;

implementation

{$REGION 'uses'}
uses
  System.Lang,
  Net.Mcp.AutoTools,
  Net.Mcp.Registration,
  Net.Mcp.Server,
  Net.Mcp.ToolCatalog,
  Net.Mcp.ToolRegistry,
  Net.McpAppServerHost;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCMcpAutoToolsItems: array[0..2] of TResStringItem;
  CSCMcpRegistrationItems: array[0..0] of TResStringItem;
  CSCMcpServerItems: array[0..2] of TResStringItem;
  CSCMcpToolCatalogItems: array[0..1] of TResStringItem;
  CSCMcpToolRegistryItems: array[0..2] of TResStringItem;
  CSCMcpAppServerHostItems: array[0..5] of TResStringItem;

procedure FillTables;
begin
  CSCMcpAutoToolsItems[0].Res := @SScriptHostGetterNotSet; CSCMcpAutoToolsItems[0].Name := 'SScriptHostGetterNotSet';
  CSCMcpAutoToolsItems[1].Res := @SToolParamTypeUnknown; CSCMcpAutoToolsItems[1].Name := 'SToolParamTypeUnknown';
  CSCMcpAutoToolsItems[2].Res := @SToolParamMissing; CSCMcpAutoToolsItems[2].Name := 'SToolParamMissing';
  CSCMcpRegistrationItems[0].Res := @SMcpRegCodexNote; CSCMcpRegistrationItems[0].Name := 'SMcpRegCodexNote';
  CSCMcpServerItems[0].Res := @SServerCannotRegisterToolAfterStart; CSCMcpServerItems[0].Name := 'SServerCannotRegisterToolAfterStart';
  CSCMcpServerItems[1].Res := @SMcpServerAlreadyStarted; CSCMcpServerItems[1].Name := 'SMcpServerAlreadyStarted';
  CSCMcpServerItems[2].Res := @SMcpServerStartFailed; CSCMcpServerItems[2].Name := 'SMcpServerStartFailed';
  CSCMcpToolCatalogItems[0].Res := @SToolCatalogAddNameEmpty; CSCMcpToolCatalogItems[0].Name := 'SToolCatalogAddNameEmpty';
  CSCMcpToolCatalogItems[1].Res := @SToolCatalogAddDuplicateName; CSCMcpToolCatalogItems[1].Name := 'SToolCatalogAddDuplicateName';
  CSCMcpToolRegistryItems[0].Res := @SToolRegistryParamTypeUnknown; CSCMcpToolRegistryItems[0].Name := 'SToolRegistryParamTypeUnknown';
  CSCMcpToolRegistryItems[1].Res := @SUnknownTool; CSCMcpToolRegistryItems[1].Name := 'SUnknownTool';
  CSCMcpToolRegistryItems[2].Res := @SRegisterInstanceNil; CSCMcpToolRegistryItems[2].Name := 'SRegisterInstanceNil';
  CSCMcpAppServerHostItems[0].Res := @SMcpHostTokenFailed; CSCMcpAppServerHostItems[0].Name := 'SMcpHostTokenFailed';
  CSCMcpAppServerHostItems[1].Res := @SMcpHostTokenFailedLog; CSCMcpAppServerHostItems[1].Name := 'SMcpHostTokenFailedLog';
  CSCMcpAppServerHostItems[2].Res := @SMcpHostTokenOff; CSCMcpAppServerHostItems[2].Name := 'SMcpHostTokenOff';
  CSCMcpAppServerHostItems[3].Res := @SMcpHostTokenEmpty; CSCMcpAppServerHostItems[3].Name := 'SMcpHostTokenEmpty';
  CSCMcpAppServerHostItems[4].Res := @SMcpHostBadClientId; CSCMcpAppServerHostItems[4].Name := 'SMcpHostBadClientId';
  CSCMcpAppServerHostItems[5].Res := @SMcpHostLegacyToken; CSCMcpAppServerHostItems[5].Name := 'SMcpHostLegacyToken';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Net.Mcp.AutoTools', CSCMcpAutoToolsItems);
  SCRegisterResStrings('Net.Mcp.Registration', CSCMcpRegistrationItems);
  SCRegisterResStrings('Net.Mcp.Server', CSCMcpServerItems);
  SCRegisterResStrings('Net.Mcp.ToolCatalog', CSCMcpToolCatalogItems);
  SCRegisterResStrings('Net.Mcp.ToolRegistry', CSCMcpToolRegistryItems);
  SCRegisterResStrings('Net.McpAppServerHost', CSCMcpAppServerHostItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCMcpAutoToolsItems);
  SCUnregisterResStrings(CSCMcpRegistrationItems);
  SCUnregisterResStrings(CSCMcpServerItems);
  SCUnregisterResStrings(CSCMcpToolCatalogItems);
  SCUnregisterResStrings(CSCMcpToolRegistryItems);
  SCUnregisterResStrings(CSCMcpAppServerHostItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
