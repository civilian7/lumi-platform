{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Net.Client;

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
  SCHttp.Client,
  SCHttp.Rest,
  SCMcp.HttpBridge;
{$ENDREGION}

const
  CSCHttpClientItems: array[0..9] of TSCResStringItem = (
    (Res: @SWhenAllCallbackNil; Name: 'SWhenAllCallbackNil'),
    (Res: @SWhenAllRequestNil; Name: 'SWhenAllRequestNil'),
    (Res: @SWhenAllNamedCallbackNil; Name: 'SWhenAllNamedCallbackNil'),
    (Res: @SWhenAllNamedRequestNil; Name: 'SWhenAllNamedRequestNil'),
    (Res: @SUrlEmpty; Name: 'SUrlEmpty'),
    (Res: @SSendAsyncCallbackNil; Name: 'SSendAsyncCallbackNil'),
    (Res: @SSendStreamCallbackNil; Name: 'SSendStreamCallbackNil'),
    (Res: @SConnectWebSocketUrlEmpty; Name: 'SConnectWebSocketUrlEmpty'),
    (Res: @SConnectWebSocketCallbackNil; Name: 'SConnectWebSocketCallbackNil'),
    (Res: @SHttpClientDownloadRenameFailed; Name: 'SHttpClientDownloadRenameFailed')
  );
  CSCHttpRestItems: array[0..11] of TSCResStringItem = (
    (Res: @STokenFetcherReturnedEmptyToken; Name: 'STokenFetcherReturnedEmptyToken'),
    (Res: @SOAuth2ClientCredentialsFailed; Name: 'SOAuth2ClientCredentialsFailed'),
    (Res: @SOAuth2ResponseNotJsonObject; Name: 'SOAuth2ResponseNotJsonObject'),
    (Res: @SOAuth2PasswordFailed; Name: 'SOAuth2PasswordFailed'),
    (Res: @SPasswordLoginFailed; Name: 'SPasswordLoginFailed'),
    (Res: @SLoginResponseNotJsonObject; Name: 'SLoginResponseNotJsonObject'),
    (Res: @SLoginResponseTokenPathMissing; Name: 'SLoginResponseTokenPathMissing'),
    (Res: @STokenFetcherReturnedEmptyResult; Name: 'STokenFetcherReturnedEmptyResult'),
    (Res: @SSessionLoginFailed; Name: 'SSessionLoginFailed'),
    (Res: @SLoginResponseHeaderMissing; Name: 'SLoginResponseHeaderMissing'),
    (Res: @SSessionResponseNotJsonObject; Name: 'SSessionResponseNotJsonObject'),
    (Res: @SSessionResponsePathMissing; Name: 'SSessionResponsePathMissing')
  );
  CSCMcpHttpBridgeItems: array[0..6] of TSCResStringItem = (
    (Res: @SMcpBridgeUnreachable; Name: 'SMcpBridgeUnreachable'),
    (Res: @SMcpBridgeUnreachableAt; Name: 'SMcpBridgeUnreachableAt'),
    (Res: @SMcpBridgeLaunchFailed; Name: 'SMcpBridgeLaunchFailed'),
    (Res: @SMcpBridgeLaunchTimeout; Name: 'SMcpBridgeLaunchTimeout'),
    (Res: @SMcpBridgeNoAnswer; Name: 'SMcpBridgeNoAnswer'),
    (Res: @SMcpBridgeUnauthorized; Name: 'SMcpBridgeUnauthorized'),
    (Res: @SMcpBridgeUnauthorizedAt; Name: 'SMcpBridgeUnauthorizedAt')
  );

procedure Register;
begin
  SCRegisterResStrings('SCHttp.Client', CSCHttpClientItems);
  SCRegisterResStrings('SCHttp.Rest', CSCHttpRestItems);
  SCRegisterResStrings('SCMcp.HttpBridge', CSCMcpHttpBridgeItems);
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
