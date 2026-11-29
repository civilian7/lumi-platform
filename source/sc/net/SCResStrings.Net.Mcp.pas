{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Net.Mcp;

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
  SCMcp.Token;
{$ENDREGION}

const
  CSCMcpTokenItems: array[0..4] of TSCResStringItem = (
    (Res: @SMcpTokenBadSection; Name: 'SMcpTokenBadSection'),
    (Res: @SMcpTokenEmpty; Name: 'SMcpTokenEmpty'),
    (Res: @SMcpTokenUnreadable; Name: 'SMcpTokenUnreadable'),
    (Res: @SMcpTokenIoFailed; Name: 'SMcpTokenIoFailed'),
    (Res: @SMcpTokenBusy; Name: 'SMcpTokenBusy')
  );

procedure Register;
begin
  SCRegisterResStrings('SCMcp.Token', CSCMcpTokenItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCMcpTokenItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
