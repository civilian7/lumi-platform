{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit System.Script.Consts;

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
  System.Script.QuickJS.Bridge,
  System.Script.QuickJS.Classes,
  System.Script.QuickJS.Engine;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCQuickJSBridgeItems: array[0..9] of TResStringItem;
  CSCQuickJSClassesItems: array[0..6] of TResStringItem;
  CSCQuickJSEngineItems: array[0..1] of TResStringItem;

procedure FillTables;
begin
  CSCQuickJSBridgeItems[0].Res := @SBridgeWrapObjectAutoRegisterFailed; CSCQuickJSBridgeItems[0].Name := 'SBridgeWrapObjectAutoRegisterFailed';
  CSCQuickJSBridgeItems[1].Res := @SBridgeObjectDestroyed; CSCQuickJSBridgeItems[1].Name := 'SBridgeObjectDestroyed';
  CSCQuickJSBridgeItems[2].Res := @SBridgeUnsupportedDelphiToJSType; CSCQuickJSBridgeItems[2].Name := 'SBridgeUnsupportedDelphiToJSType';
  CSCQuickJSBridgeItems[3].Res := @SBridgeJSToIntegerFailed; CSCQuickJSBridgeItems[3].Name := 'SBridgeJSToIntegerFailed';
  CSCQuickJSBridgeItems[4].Res := @SBridgeJSToInt64Failed; CSCQuickJSBridgeItems[4].Name := 'SBridgeJSToInt64Failed';
  CSCQuickJSBridgeItems[5].Res := @SBridgeJSToFloatFailed; CSCQuickJSBridgeItems[5].Name := 'SBridgeJSToFloatFailed';
  CSCQuickJSBridgeItems[6].Res := @SBridgeJSToStringFailed; CSCQuickJSBridgeItems[6].Name := 'SBridgeJSToStringFailed';
  CSCQuickJSBridgeItems[7].Res := @SBridgeJSToEnumFailed; CSCQuickJSBridgeItems[7].Name := 'SBridgeJSToEnumFailed';
  CSCQuickJSBridgeItems[8].Res := @SBridgeEnumValueOutOfRange; CSCQuickJSBridgeItems[8].Name := 'SBridgeEnumValueOutOfRange';
  CSCQuickJSBridgeItems[9].Res := @SBridgeUnsupportedJSToDelphiType; CSCQuickJSBridgeItems[9].Name := 'SBridgeUnsupportedJSToDelphiType';
  CSCQuickJSClassesItems[0].Res := @SQuickJSAsFloatConvertFailedPrefix; CSCQuickJSClassesItems[0].Name := 'SQuickJSAsFloatConvertFailedPrefix';
  CSCQuickJSClassesItems[1].Res := @SQuickJSAsInt64ConvertFailedPrefix; CSCQuickJSClassesItems[1].Name := 'SQuickJSAsInt64ConvertFailedPrefix';
  CSCQuickJSClassesItems[2].Res := @SQuickJSAsIntegerConvertFailedPrefix; CSCQuickJSClassesItems[2].Name := 'SQuickJSAsIntegerConvertFailedPrefix';
  CSCQuickJSClassesItems[3].Res := @SQuickJSAsStringConvertFailedPrefix; CSCQuickJSClassesItems[3].Name := 'SQuickJSAsStringConvertFailedPrefix';
  CSCQuickJSClassesItems[4].Res := @SQuickJSNewRuntimeFailed; CSCQuickJSClassesItems[4].Name := 'SQuickJSNewRuntimeFailed';
  CSCQuickJSClassesItems[5].Res := @SQuickJSNewContextFailed; CSCQuickJSClassesItems[5].Name := 'SQuickJSNewContextFailed';
  CSCQuickJSClassesItems[6].Res := @SQuickJSJsonStringifyFailed; CSCQuickJSClassesItems[6].Name := 'SQuickJSJsonStringifyFailed';
  CSCQuickJSEngineItems[0].Res := @SQuickJSEngineInstallFailed; CSCQuickJSEngineItems[0].Name := 'SQuickJSEngineInstallFailed';
  CSCQuickJSEngineItems[1].Res := @SQuickJSEngineFileNotFound; CSCQuickJSEngineItems[1].Name := 'SQuickJSEngineFileNotFound';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('System.Script.QuickJS.Bridge', CSCQuickJSBridgeItems);
  SCRegisterResStrings('System.Script.QuickJS.Classes', CSCQuickJSClassesItems);
  SCRegisterResStrings('System.Script.QuickJS.Engine', CSCQuickJSEngineItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCQuickJSBridgeItems);
  SCUnregisterResStrings(CSCQuickJSClassesItems);
  SCUnregisterResStrings(CSCQuickJSEngineItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
