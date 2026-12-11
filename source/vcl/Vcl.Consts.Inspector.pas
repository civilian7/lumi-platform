{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit Vcl.Consts.Inspector;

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
  Vcl.Inspector,
  Vcl.Inspector.Rtti,
  Vcl.Inspector.Dialogs;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCInspectorItems: array[0..3] of TResStringItem;
  CSCInspectorRttiItems: array[0..1] of TResStringItem;
  CSCInspectorDialogsItems: array[0..11] of TResStringItem;

procedure FillTables;
begin
  CSCInspectorItems[0].Res := @SInspectorTabProperties; CSCInspectorItems[0].Name := 'SInspectorTabProperties';
  CSCInspectorItems[1].Res := @SInspectorTabEvents; CSCInspectorItems[1].Name := 'SInspectorTabEvents';
  CSCInspectorItems[2].Res := @SInspectorHeaderPropText; CSCInspectorItems[2].Name := 'SInspectorHeaderPropText';
  CSCInspectorItems[3].Res := @SInspectorHeaderValueText; CSCInspectorItems[3].Name := 'SInspectorHeaderValueText';
  CSCInspectorRttiItems[0].Res := @SInspectorValueUnreadable; CSCInspectorRttiItems[0].Name := 'SInspectorValueUnreadable';
  CSCInspectorRttiItems[1].Res := @SInspectorValueNone; CSCInspectorRttiItems[1].Name := 'SInspectorValueNone';
  CSCInspectorDialogsItems[0].Res := @SInspectorStringsTitle; CSCInspectorDialogsItems[0].Name := 'SInspectorStringsTitle';
  CSCInspectorDialogsItems[1].Res := @SInspectorGraphicTitle; CSCInspectorDialogsItems[1].Name := 'SInspectorGraphicTitle';
  CSCInspectorDialogsItems[2].Res := @SInspectorGraphicLoad; CSCInspectorDialogsItems[2].Name := 'SInspectorGraphicLoad';
  CSCInspectorDialogsItems[3].Res := @SInspectorGraphicSave; CSCInspectorDialogsItems[3].Name := 'SInspectorGraphicSave';
  CSCInspectorDialogsItems[4].Res := @SInspectorGraphicClear; CSCInspectorDialogsItems[4].Name := 'SInspectorGraphicClear';
  CSCInspectorDialogsItems[5].Res := @SInspectorCollectionTitle; CSCInspectorDialogsItems[5].Name := 'SInspectorCollectionTitle';
  CSCInspectorDialogsItems[6].Res := @SInspectorCollectionAdd; CSCInspectorDialogsItems[6].Name := 'SInspectorCollectionAdd';
  CSCInspectorDialogsItems[7].Res := @SInspectorCollectionDelete; CSCInspectorDialogsItems[7].Name := 'SInspectorCollectionDelete';
  CSCInspectorDialogsItems[8].Res := @SInspectorCollectionUp; CSCInspectorDialogsItems[8].Name := 'SInspectorCollectionUp';
  CSCInspectorDialogsItems[9].Res := @SInspectorCollectionDown; CSCInspectorDialogsItems[9].Name := 'SInspectorCollectionDown';
  CSCInspectorDialogsItems[10].Res := @SInspectorTreeTitle; CSCInspectorDialogsItems[10].Name := 'SInspectorTreeTitle';
  CSCInspectorDialogsItems[11].Res := @SInspectorTreeAddChild; CSCInspectorDialogsItems[11].Name := 'SInspectorTreeAddChild';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.Inspector', CSCInspectorItems);
  SCRegisterResStrings('Vcl.Inspector.Rtti', CSCInspectorRttiItems);
  SCRegisterResStrings('Vcl.Inspector.Dialogs', CSCInspectorDialogsItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCInspectorItems);
  SCUnregisterResStrings(CSCInspectorRttiItems);
  SCUnregisterResStrings(CSCInspectorDialogsItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
