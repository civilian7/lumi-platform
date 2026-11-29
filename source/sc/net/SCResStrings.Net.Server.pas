{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Net.Server;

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
  SCLang,
  SCMcp.AutoTools,
  SCMcp.Registration,
  SCMcp.Server,
  SCMcp.ToolCatalog,
  SCMcp.ToolRegistry,
  SCMcpAppServerHost;
{$ENDREGION}

const
  CSCMcpAutoToolsItems: array[0..2] of TSCResStringItem = (
    (Res: @SScriptHostGetterNotSet; Name: 'SScriptHostGetterNotSet'),
    (Res: @SToolParamTypeUnknown; Name: 'SToolParamTypeUnknown'),
    (Res: @SToolParamMissing; Name: 'SToolParamMissing')
  );
  CSCMcpRegistrationItems: array[0..0] of TSCResStringItem = (
    (Res: @SMcpRegCodexNote; Name: 'SMcpRegCodexNote')
  );
  CSCMcpServerItems: array[0..2] of TSCResStringItem = (
    (Res: @SServerCannotRegisterToolAfterStart; Name: 'SServerCannotRegisterToolAfterStart'),
    (Res: @SMcpServerAlreadyStarted; Name: 'SMcpServerAlreadyStarted'),
    (Res: @SMcpServerStartFailed; Name: 'SMcpServerStartFailed')
  );
  CSCMcpToolCatalogItems: array[0..1] of TSCResStringItem = (
    (Res: @SToolCatalogAddNameEmpty; Name: 'SToolCatalogAddNameEmpty'),
    (Res: @SToolCatalogAddDuplicateName; Name: 'SToolCatalogAddDuplicateName')
  );
  CSCMcpToolRegistryItems: array[0..2] of TSCResStringItem = (
    (Res: @SToolRegistryParamTypeUnknown; Name: 'SToolRegistryParamTypeUnknown'),
    (Res: @SUnknownTool; Name: 'SUnknownTool'),
    (Res: @SRegisterInstanceNil; Name: 'SRegisterInstanceNil')
  );
  CSCMcpAppServerHostItems: array[0..5] of TSCResStringItem = (
    (Res: @SMcpHostTokenFailed; Name: 'SMcpHostTokenFailed'),
    (Res: @SMcpHostTokenFailedLog; Name: 'SMcpHostTokenFailedLog'),
    (Res: @SMcpHostTokenOff; Name: 'SMcpHostTokenOff'),
    (Res: @SMcpHostTokenEmpty; Name: 'SMcpHostTokenEmpty'),
    (Res: @SMcpHostBadClientId; Name: 'SMcpHostBadClientId'),
    (Res: @SMcpHostLegacyToken; Name: 'SMcpHostLegacyToken')
  );

procedure Register;
begin
  SCRegisterResStrings('SCMcp.AutoTools', CSCMcpAutoToolsItems);
  SCRegisterResStrings('SCMcp.Registration', CSCMcpRegistrationItems);
  SCRegisterResStrings('SCMcp.Server', CSCMcpServerItems);
  SCRegisterResStrings('SCMcp.ToolCatalog', CSCMcpToolCatalogItems);
  SCRegisterResStrings('SCMcp.ToolRegistry', CSCMcpToolRegistryItems);
  SCRegisterResStrings('SCMcpAppServerHost', CSCMcpAppServerHostItems);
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
