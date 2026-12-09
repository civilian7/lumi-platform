{ SC 의 gen-resstrings.ps1 이 만든 것을 이어 받아 여기서 고친다. rtl 유닛은 자기 initialization 에서 등록하므로 여기 없다
  (rtl 만 쓰는 모듈에서도 번역되게, 2026-12-09). }
unit System.Consts.Core;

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
  Vcl.AnimEngine,
  System.Compress,
  System.Crypt,
  System.Csv;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCAnimEngineItems: array[0..3] of TResStringItem;
  CSCCompressItems: array[0..22] of TResStringItem;
  CSCCryptItems: array[0..18] of TResStringItem;
  CSCCsvItems: array[0..0] of TResStringItem;

procedure FillTables;
begin
  CSCAnimEngineItems[0].Res := @SAnimEngineMainThreadOnlyAssert; CSCAnimEngineItems[0].Name := 'SAnimEngineMainThreadOnlyAssert';
  CSCAnimEngineItems[1].Res := @SAnimEngineFinishException; CSCAnimEngineItems[1].Name := 'SAnimEngineFinishException';
  CSCAnimEngineItems[2].Res := @SAnimEngineStepException; CSCAnimEngineItems[2].Name := 'SAnimEngineStepException';
  CSCAnimEngineItems[3].Res := @SAnimEngineInvalidateHookMissing; CSCAnimEngineItems[3].Name := 'SAnimEngineInvalidateHookMissing';
  CSCCompressItems[0].Res := @SCodecNotAvailable; CSCCompressItems[0].Name := 'SCodecNotAvailable';
  CSCCompressItems[1].Res := @SCodecNotBuiltIn; CSCCompressItems[1].Name := 'SCodecNotBuiltIn';
  CSCCompressItems[2].Res := @SCompressBoundFailed; CSCCompressItems[2].Name := 'SCompressBoundFailed';
  CSCCompressItems[3].Res := @SCompressFailed; CSCCompressItems[3].Name := 'SCompressFailed';
  CSCCompressItems[4].Res := @SDllNotAvailableForDecompress; CSCCompressItems[4].Name := 'SDllNotAvailableForDecompress';
  CSCCompressItems[5].Res := @SDecompressOutputLimitExceeded; CSCCompressItems[5].Name := 'SDecompressOutputLimitExceeded';
  CSCCompressItems[6].Res := @SCompressedDataCorruptEmptyPayload; CSCCompressItems[6].Name := 'SCompressedDataCorruptEmptyPayload';
  CSCCompressItems[7].Res := @SDecompressFailed; CSCCompressItems[7].Name := 'SDecompressFailed';
  CSCCompressItems[8].Res := @SInvalidHeaderNotSCZ1; CSCCompressItems[8].Name := 'SInvalidHeaderNotSCZ1';
  CSCCompressItems[9].Res := @SDecompressRawOutputLimitExceeded; CSCCompressItems[9].Name := 'SDecompressRawOutputLimitExceeded';
  CSCCompressItems[10].Res := @SDllNotAvailable; CSCCompressItems[10].Name := 'SDllNotAvailable';
  CSCCompressItems[11].Res := @SDecompressRawOutputLimitExceededRange; CSCCompressItems[11].Name := 'SDecompressRawOutputLimitExceededRange';
  CSCCompressItems[12].Res := @SDecompressRawFailed; CSCCompressItems[12].Name := 'SDecompressRawFailed';
  CSCCompressItems[13].Res := @SDecompressRawOutputLimitExceededStore; CSCCompressItems[13].Name := 'SDecompressRawOutputLimitExceededStore';
  CSCCompressItems[14].Res := @SArchiveCreateFailed; CSCCompressItems[14].Name := 'SArchiveCreateFailed';
  CSCCompressItems[15].Res := @SArchiveEntryAddFailed; CSCCompressItems[15].Name := 'SArchiveEntryAddFailed';
  CSCCompressItems[16].Res := @SArchiveFileAddFailed; CSCCompressItems[16].Name := 'SArchiveFileAddFailed';
  CSCCompressItems[17].Res := @SArchiveFinalizeFailed; CSCCompressItems[17].Name := 'SArchiveFinalizeFailed';
  CSCCompressItems[18].Res := @SArchiveOpenFailed; CSCCompressItems[18].Name := 'SArchiveOpenFailed';
  CSCCompressItems[19].Res := @SEmptyBuffer; CSCCompressItems[19].Name := 'SEmptyBuffer';
  CSCCompressItems[20].Res := @SArchiveMemoryOpenFailed; CSCCompressItems[20].Name := 'SArchiveMemoryOpenFailed';
  CSCCompressItems[21].Res := @SArchiveEntryReadError; CSCCompressItems[21].Name := 'SArchiveEntryReadError';
  CSCCompressItems[22].Res := @SArchiveDataReadError; CSCCompressItems[22].Name := 'SArchiveDataReadError';
  CSCCryptItems[0].Res := @SNtStatusFailed; CSCCryptItems[0].Name := 'SNtStatusFailed';
  CSCCryptItems[1].Res := @SLibsodiumNotAvailable; CSCCryptItems[1].Name := 'SLibsodiumNotAvailable';
  CSCCryptItems[2].Res := @SAes256KeyMustBe32Bytes; CSCCryptItems[2].Name := 'SAes256KeyMustBe32Bytes';
  CSCCryptItems[3].Res := @SAesGcmNonceMustBe12Bytes; CSCCryptItems[3].Name := 'SAesGcmNonceMustBe12Bytes';
  CSCCryptItems[4].Res := @SDecryptFailedWrongPasswordOrTampered; CSCCryptItems[4].Name := 'SDecryptFailedWrongPasswordOrTampered';
  CSCCryptItems[5].Res := @SInvalidCiphertextHeaderNotSCC1; CSCCryptItems[5].Name := 'SInvalidCiphertextHeaderNotSCC1';
  CSCCryptItems[6].Res := @SAesGcmTagMustBe16Bytes; CSCCryptItems[6].Name := 'SAesGcmTagMustBe16Bytes';
  CSCCryptItems[7].Res := @SHexDecodeOddLength; CSCCryptItems[7].Name := 'SHexDecodeOddLength';
  CSCCryptItems[8].Res := @SHexDecodeInvalidChar; CSCCryptItems[8].Name := 'SHexDecodeInvalidChar';
  CSCCryptItems[9].Res := @SDpapiProtectFailed; CSCCryptItems[9].Name := 'SDpapiProtectFailed';
  CSCCryptItems[10].Res := @SDpapiUnprotectFailed; CSCCryptItems[10].Name := 'SDpapiUnprotectFailed';
  CSCCryptItems[11].Res := @SArgon2idHashFailed; CSCCryptItems[11].Name := 'SArgon2idHashFailed';
  CSCCryptItems[12].Res := @SEd25519KeyPairGenFailed; CSCCryptItems[12].Name := 'SEd25519KeyPairGenFailed';
  CSCCryptItems[13].Res := @SEd25519PrivateKeyMustBe64Bytes; CSCCryptItems[13].Name := 'SEd25519PrivateKeyMustBe64Bytes';
  CSCCryptItems[14].Res := @SSignFailed; CSCCryptItems[14].Name := 'SSignFailed';
  CSCCryptItems[15].Res := @SSecretboxKeyNonceSizeRequired; CSCCryptItems[15].Name := 'SSecretboxKeyNonceSizeRequired';
  CSCCryptItems[16].Res := @SSecretboxFailed; CSCCryptItems[16].Name := 'SSecretboxFailed';
  CSCCryptItems[17].Res := @SArgumentError; CSCCryptItems[17].Name := 'SArgumentError';
  CSCCryptItems[18].Res := @SSecretboxDecryptFailedAuthFailed; CSCCryptItems[18].Name := 'SSecretboxDecryptFailedAuthFailed';
  CSCCsvItems[0].Res := @SCsvColumnNotFound; CSCCsvItems[0].Name := 'SCsvColumnNotFound';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.AnimEngine', CSCAnimEngineItems);
  SCRegisterResStrings('System.Compress', CSCCompressItems);
  SCRegisterResStrings('System.Crypt', CSCCryptItems);
  SCRegisterResStrings('System.Csv', CSCCsvItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCAnimEngineItems);
  SCUnregisterResStrings(CSCCompressItems);
  SCUnregisterResStrings(CSCCryptItems);
  SCUnregisterResStrings(CSCCsvItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
