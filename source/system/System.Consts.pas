{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit System.Consts;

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
  System.FileAssoc,
  System.Manifest,
  System.Win.RegistryExt;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCFileAssocItems: array[0..4] of TResStringItem;
  CSCManifestItems: array[0..0] of TResStringItem;
  CSCRegistryItems: array[0..0] of TResStringItem;

procedure FillTables;
begin
  CSCFileAssocItems[0].Res := @SFileAssocExtProgIdEmpty; CSCFileAssocItems[0].Name := 'SFileAssocExtProgIdEmpty';
  CSCFileAssocItems[1].Res := @SFileAssocRegistryWriteFailedOpenCommand; CSCFileAssocItems[1].Name := 'SFileAssocRegistryWriteFailedOpenCommand';
  CSCFileAssocItems[2].Res := @SFileAssocChangeFailed; CSCFileAssocItems[2].Name := 'SFileAssocChangeFailed';
  CSCFileAssocItems[3].Res := @SFileAssocRegistryWriteFailedFormat; CSCFileAssocItems[3].Name := 'SFileAssocRegistryWriteFailedFormat';
  CSCFileAssocItems[4].Res := @SFileAssocUrlProtocolChangeFailed; CSCFileAssocItems[4].Name := 'SFileAssocUrlProtocolChangeFailed';
  CSCManifestItems[0].Res := @SManifestJsonArrayFieldMismatch; CSCManifestItems[0].Name := 'SManifestJsonArrayFieldMismatch';
  CSCRegistryItems[0].Res := @SRegistryLastErrorFormat; CSCRegistryItems[0].Name := 'SRegistryLastErrorFormat';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('System.FileAssoc', CSCFileAssocItems);
  SCRegisterResStrings('System.Manifest', CSCManifestItems);
  SCRegisterResStrings('System.Win.RegistryExt', CSCRegistryItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCFileAssocItems);
  SCUnregisterResStrings(CSCManifestItems);
  SCUnregisterResStrings(CSCRegistryItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
