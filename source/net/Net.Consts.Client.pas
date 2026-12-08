{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Net.Consts.Client;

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
  Net.Http.Fluent,
  Net.Http.Rest,
  Net.Mcp.HttpBridge;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCHttpClientItems: array[0..9] of TResStringItem;
  CSCHttpRestItems: array[0..11] of TResStringItem;
  CSCMcpHttpBridgeItems: array[0..6] of TResStringItem;

procedure FillTables;
begin
  CSCHttpClientItems[0].Res := @SWhenAllCallbackNil; CSCHttpClientItems[0].Name := 'SWhenAllCallbackNil';
  CSCHttpClientItems[1].Res := @SWhenAllRequestNil; CSCHttpClientItems[1].Name := 'SWhenAllRequestNil';
  CSCHttpClientItems[2].Res := @SWhenAllNamedCallbackNil; CSCHttpClientItems[2].Name := 'SWhenAllNamedCallbackNil';
  CSCHttpClientItems[3].Res := @SWhenAllNamedRequestNil; CSCHttpClientItems[3].Name := 'SWhenAllNamedRequestNil';
  CSCHttpClientItems[4].Res := @SUrlEmpty; CSCHttpClientItems[4].Name := 'SUrlEmpty';
  CSCHttpClientItems[5].Res := @SSendAsyncCallbackNil; CSCHttpClientItems[5].Name := 'SSendAsyncCallbackNil';
  CSCHttpClientItems[6].Res := @SSendStreamCallbackNil; CSCHttpClientItems[6].Name := 'SSendStreamCallbackNil';
  CSCHttpClientItems[7].Res := @SConnectWebSocketUrlEmpty; CSCHttpClientItems[7].Name := 'SConnectWebSocketUrlEmpty';
  CSCHttpClientItems[8].Res := @SConnectWebSocketCallbackNil; CSCHttpClientItems[8].Name := 'SConnectWebSocketCallbackNil';
  CSCHttpClientItems[9].Res := @SHttpClientDownloadRenameFailed; CSCHttpClientItems[9].Name := 'SHttpClientDownloadRenameFailed';
  CSCHttpRestItems[0].Res := @STokenFetcherReturnedEmptyToken; CSCHttpRestItems[0].Name := 'STokenFetcherReturnedEmptyToken';
  CSCHttpRestItems[1].Res := @SOAuth2ClientCredentialsFailed; CSCHttpRestItems[1].Name := 'SOAuth2ClientCredentialsFailed';
  CSCHttpRestItems[2].Res := @SOAuth2ResponseNotJsonObject; CSCHttpRestItems[2].Name := 'SOAuth2ResponseNotJsonObject';
  CSCHttpRestItems[3].Res := @SOAuth2PasswordFailed; CSCHttpRestItems[3].Name := 'SOAuth2PasswordFailed';
  CSCHttpRestItems[4].Res := @SPasswordLoginFailed; CSCHttpRestItems[4].Name := 'SPasswordLoginFailed';
  CSCHttpRestItems[5].Res := @SLoginResponseNotJsonObject; CSCHttpRestItems[5].Name := 'SLoginResponseNotJsonObject';
  CSCHttpRestItems[6].Res := @SLoginResponseTokenPathMissing; CSCHttpRestItems[6].Name := 'SLoginResponseTokenPathMissing';
  CSCHttpRestItems[7].Res := @STokenFetcherReturnedEmptyResult; CSCHttpRestItems[7].Name := 'STokenFetcherReturnedEmptyResult';
  CSCHttpRestItems[8].Res := @SSessionLoginFailed; CSCHttpRestItems[8].Name := 'SSessionLoginFailed';
  CSCHttpRestItems[9].Res := @SLoginResponseHeaderMissing; CSCHttpRestItems[9].Name := 'SLoginResponseHeaderMissing';
  CSCHttpRestItems[10].Res := @SSessionResponseNotJsonObject; CSCHttpRestItems[10].Name := 'SSessionResponseNotJsonObject';
  CSCHttpRestItems[11].Res := @SSessionResponsePathMissing; CSCHttpRestItems[11].Name := 'SSessionResponsePathMissing';
  CSCMcpHttpBridgeItems[0].Res := @SMcpBridgeUnreachable; CSCMcpHttpBridgeItems[0].Name := 'SMcpBridgeUnreachable';
  CSCMcpHttpBridgeItems[1].Res := @SMcpBridgeUnreachableAt; CSCMcpHttpBridgeItems[1].Name := 'SMcpBridgeUnreachableAt';
  CSCMcpHttpBridgeItems[2].Res := @SMcpBridgeLaunchFailed; CSCMcpHttpBridgeItems[2].Name := 'SMcpBridgeLaunchFailed';
  CSCMcpHttpBridgeItems[3].Res := @SMcpBridgeLaunchTimeout; CSCMcpHttpBridgeItems[3].Name := 'SMcpBridgeLaunchTimeout';
  CSCMcpHttpBridgeItems[4].Res := @SMcpBridgeNoAnswer; CSCMcpHttpBridgeItems[4].Name := 'SMcpBridgeNoAnswer';
  CSCMcpHttpBridgeItems[5].Res := @SMcpBridgeUnauthorized; CSCMcpHttpBridgeItems[5].Name := 'SMcpBridgeUnauthorized';
  CSCMcpHttpBridgeItems[6].Res := @SMcpBridgeUnauthorizedAt; CSCMcpHttpBridgeItems[6].Name := 'SMcpBridgeUnauthorizedAt';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Net.Http.Fluent', CSCHttpClientItems);
  SCRegisterResStrings('Net.Http.Rest', CSCHttpRestItems);
  SCRegisterResStrings('Net.Mcp.HttpBridge', CSCMcpHttpBridgeItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCHttpClientItems);
  SCUnregisterResStrings(CSCHttpRestItems);
  SCUnregisterResStrings(CSCMcpHttpBridgeItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
