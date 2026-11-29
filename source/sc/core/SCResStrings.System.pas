{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.System;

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
  SCFileAssoc,
  SCManifest,
  SCRegistry;
{$ENDREGION}

const
  CSCFileAssocItems: array[0..4] of TSCResStringItem = (
    (Res: @SFileAssocExtProgIdEmpty; Name: 'SFileAssocExtProgIdEmpty'),
    (Res: @SFileAssocRegistryWriteFailedOpenCommand; Name: 'SFileAssocRegistryWriteFailedOpenCommand'),
    (Res: @SFileAssocChangeFailed; Name: 'SFileAssocChangeFailed'),
    (Res: @SFileAssocRegistryWriteFailedFormat; Name: 'SFileAssocRegistryWriteFailedFormat'),
    (Res: @SFileAssocUrlProtocolChangeFailed; Name: 'SFileAssocUrlProtocolChangeFailed')
  );
  CSCManifestItems: array[0..0] of TSCResStringItem = (
    (Res: @SManifestJsonArrayFieldMismatch; Name: 'SManifestJsonArrayFieldMismatch')
  );
  CSCRegistryItems: array[0..0] of TSCResStringItem = (
    (Res: @SRegistryLastErrorFormat; Name: 'SRegistryLastErrorFormat')
  );

procedure Register;
begin
  SCRegisterResStrings('SCFileAssoc', CSCFileAssocItems);
  SCRegisterResStrings('SCManifest', CSCManifestItems);
  SCRegisterResStrings('SCRegistry', CSCRegistryItems);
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
