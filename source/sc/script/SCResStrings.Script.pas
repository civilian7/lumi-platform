{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Script;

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
  SCQuickJS.Bridge,
  SCQuickJS.Classes,
  SCQuickJS.Engine;
{$ENDREGION}

const
  CSCQuickJSBridgeItems: array[0..9] of TSCResStringItem = (
    (Res: @SBridgeWrapObjectAutoRegisterFailed; Name: 'SBridgeWrapObjectAutoRegisterFailed'),
    (Res: @SBridgeObjectDestroyed; Name: 'SBridgeObjectDestroyed'),
    (Res: @SBridgeUnsupportedDelphiToJSType; Name: 'SBridgeUnsupportedDelphiToJSType'),
    (Res: @SBridgeJSToIntegerFailed; Name: 'SBridgeJSToIntegerFailed'),
    (Res: @SBridgeJSToInt64Failed; Name: 'SBridgeJSToInt64Failed'),
    (Res: @SBridgeJSToFloatFailed; Name: 'SBridgeJSToFloatFailed'),
    (Res: @SBridgeJSToStringFailed; Name: 'SBridgeJSToStringFailed'),
    (Res: @SBridgeJSToEnumFailed; Name: 'SBridgeJSToEnumFailed'),
    (Res: @SBridgeEnumValueOutOfRange; Name: 'SBridgeEnumValueOutOfRange'),
    (Res: @SBridgeUnsupportedJSToDelphiType; Name: 'SBridgeUnsupportedJSToDelphiType')
  );
  CSCQuickJSClassesItems: array[0..6] of TSCResStringItem = (
    (Res: @SQuickJSAsFloatConvertFailedPrefix; Name: 'SQuickJSAsFloatConvertFailedPrefix'),
    (Res: @SQuickJSAsInt64ConvertFailedPrefix; Name: 'SQuickJSAsInt64ConvertFailedPrefix'),
    (Res: @SQuickJSAsIntegerConvertFailedPrefix; Name: 'SQuickJSAsIntegerConvertFailedPrefix'),
    (Res: @SQuickJSAsStringConvertFailedPrefix; Name: 'SQuickJSAsStringConvertFailedPrefix'),
    (Res: @SQuickJSNewRuntimeFailed; Name: 'SQuickJSNewRuntimeFailed'),
    (Res: @SQuickJSNewContextFailed; Name: 'SQuickJSNewContextFailed'),
    (Res: @SQuickJSJsonStringifyFailed; Name: 'SQuickJSJsonStringifyFailed')
  );
  CSCQuickJSEngineItems: array[0..1] of TSCResStringItem = (
    (Res: @SQuickJSEngineInstallFailed; Name: 'SQuickJSEngineInstallFailed'),
    (Res: @SQuickJSEngineFileNotFound; Name: 'SQuickJSEngineFileNotFound')
  );

procedure Register;
begin
  SCRegisterResStrings('SCQuickJS.Bridge', CSCQuickJSBridgeItems);
  SCRegisterResStrings('SCQuickJS.Classes', CSCQuickJSClassesItems);
  SCRegisterResStrings('SCQuickJS.Engine', CSCQuickJSEngineItems);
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
