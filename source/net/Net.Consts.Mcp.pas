{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Net.Consts.Mcp;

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
  Net.Mcp.Token;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCMcpTokenItems: array[0..4] of TResStringItem;

procedure FillTables;
begin
  CSCMcpTokenItems[0].Res := @SMcpTokenBadSection; CSCMcpTokenItems[0].Name := 'SMcpTokenBadSection';
  CSCMcpTokenItems[1].Res := @SMcpTokenEmpty; CSCMcpTokenItems[1].Name := 'SMcpTokenEmpty';
  CSCMcpTokenItems[2].Res := @SMcpTokenUnreadable; CSCMcpTokenItems[2].Name := 'SMcpTokenUnreadable';
  CSCMcpTokenItems[3].Res := @SMcpTokenIoFailed; CSCMcpTokenItems[3].Name := 'SMcpTokenIoFailed';
  CSCMcpTokenItems[4].Res := @SMcpTokenBusy; CSCMcpTokenItems[4].Name := 'SMcpTokenBusy';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Net.Mcp.Token', CSCMcpTokenItems);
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
