{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Terminal;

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
  Vcl.Terminal;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCTerminalItems: array[0..2] of TResStringItem;

procedure FillTables;
begin
  CSCTerminalItems[0].Res := @STerminalShellDllLoadFailed; CSCTerminalItems[0].Name := 'STerminalShellDllLoadFailed';
  CSCTerminalItems[1].Res := @STerminalSessionCreateFailed; CSCTerminalItems[1].Name := 'STerminalSessionCreateFailed';
  CSCTerminalItems[2].Res := @STerminalSessionStartFailed; CSCTerminalItems[2].Name := 'STerminalSessionStartFailed';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Terminal', CSCTerminalItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCTerminalItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
