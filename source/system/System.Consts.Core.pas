{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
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
  Vcl.Lang,
  Vcl.AnimEngine,
  System.ArrayUtils,
  System.Async,
  System.AtomicFile,
  System.Base64,
  System.Buffer,
  System.Cache,
  System.CommonStrings,
  System.Compress,
  System.Concurrent,
  System.ContextRegistry,
  System.Crypt,
  System.Csv,
  System.DateUtilsExt,
  System.Enumerable,
  System.EnumHelper,
  System.EventBus,
  System.Format,
  System.Global,
  System.JsonMapper,
  System.Log,
  System.ObjectPool,
  System.Process,
  System.Random,
  System.RegExExt,
  System.Resilience,
  System.ShellContext,
  System.StringsExt,
  System.SyncObjsExt,
  System.Template,
  System.ThreadPoolExt,
  System.Utils,
  System.Uuid,
  System.Xml,
  System.Yaml;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCAnimEngineItems: array[0..3] of TResStringItem;
  CSCArrayItems: array[0..2] of TResStringItem;
  CSCAsyncItems: array[0..1] of TResStringItem;
  CSCAtomicFileItems: array[0..0] of TResStringItem;
  CSCBase64Items: array[0..0] of TResStringItem;
  CSCBufferItems: array[0..4] of TResStringItem;
  CSCCacheItems: array[0..0] of TResStringItem;
  CSCCommonStringsItems: array[0..19] of TResStringItem;
  CSCCompressItems: array[0..22] of TResStringItem;
  CSCConcurrentItems: array[0..1] of TResStringItem;
  CSCContextRegistryItems: array[0..3] of TResStringItem;
  CSCCryptItems: array[0..18] of TResStringItem;
  CSCCsvItems: array[0..0] of TResStringItem;
  CSCDateUtilsItems: array[0..10] of TResStringItem;
  CSCEnumerableItems: array[0..0] of TResStringItem;
  CSCEnumHelperItems: array[0..3] of TResStringItem;
  CSCEventBusItems: array[0..0] of TResStringItem;
  CSCFormatItems: array[0..0] of TResStringItem;
  CSCGlobalItems: array[0..2] of TResStringItem;
  CSCJsonMapperItems: array[0..3] of TResStringItem;
  CSCLogItems: array[0..1] of TResStringItem;
  CSCObjectPoolItems: array[0..0] of TResStringItem;
  CSCProcessItems: array[0..27] of TResStringItem;
  CSCRandomItems: array[0..0] of TResStringItem;
  CSCRegExItems: array[0..2] of TResStringItem;
  CSCResilienceItems: array[0..1] of TResStringItem;
  CSCShellContextItems: array[0..5] of TResStringItem;
  CSCStringsItems: array[0..0] of TResStringItem;
  CSCSyncObjsItems: array[0..3] of TResStringItem;
  CSCTemplateItems: array[0..2] of TResStringItem;
  CSCThreadPoolItems: array[0..4] of TResStringItem;
  CSCUtilsItems: array[0..6] of TResStringItem;
  CSCUuidItems: array[0..0] of TResStringItem;
  CSCXmlItems: array[0..4] of TResStringItem;
  CSCYamlItems: array[0..2] of TResStringItem;

procedure FillTables;
begin
  CSCAnimEngineItems[0].Res := @SAnimEngineMainThreadOnlyAssert; CSCAnimEngineItems[0].Name := 'SAnimEngineMainThreadOnlyAssert';
  CSCAnimEngineItems[1].Res := @SAnimEngineFinishException; CSCAnimEngineItems[1].Name := 'SAnimEngineFinishException';
  CSCAnimEngineItems[2].Res := @SAnimEngineStepException; CSCAnimEngineItems[2].Name := 'SAnimEngineStepException';
  CSCAnimEngineItems[3].Res := @SAnimEngineInvalidateHookMissing; CSCAnimEngineItems[3].Name := 'SAnimEngineInvalidateHookMissing';
  CSCArrayItems[0].Res := @SSpanCreateRangeExceeded; CSCArrayItems[0].Name := 'SSpanCreateRangeExceeded';
  CSCArrayItems[1].Res := @SSpanIndexOutOfRange; CSCArrayItems[1].Name := 'SSpanIndexOutOfRange';
  CSCArrayItems[2].Res := @SSpanSliceRangeExceeded; CSCArrayItems[2].Name := 'SSpanSliceRangeExceeded';
  CSCAsyncItems[0].Res := @SOperationCancelled; CSCAsyncItems[0].Name := 'SOperationCancelled';
  CSCAsyncItems[1].Res := @SAwaitNotAllowedOnMainThread; CSCAsyncItems[1].Name := 'SAwaitNotAllowedOnMainThread';
  CSCAtomicFileItems[0].Res := @SAtomicFileTempDeleteFailed; CSCAtomicFileItems[0].Name := 'SAtomicFileTempDeleteFailed';
  CSCBase64Items[0].Res := @SInvalidBase64Char; CSCBase64Items[0].Name := 'SInvalidBase64Char';
  CSCBufferItems[0].Res := @SByteBufferSizeLimitExceeded; CSCBufferItems[0].Name := 'SByteBufferSizeLimitExceeded';
  CSCBufferItems[1].Res := @SByteBufferReadBoundsExceeded; CSCBufferItems[1].Name := 'SByteBufferReadBoundsExceeded';
  CSCBufferItems[2].Res := @SByteBufferPositionOutOfRange; CSCBufferItems[2].Name := 'SByteBufferPositionOutOfRange';
  CSCBufferItems[3].Res := @SRingBufferCapacityMustBePositive; CSCBufferItems[3].Name := 'SRingBufferCapacityMustBePositive';
  CSCBufferItems[4].Res := @SRingBufferEmpty; CSCBufferItems[4].Name := 'SRingBufferEmpty';
  CSCCacheItems[0].Res := @SCacheCapacityMustBeNonNegative; CSCCacheItems[0].Name := 'SCacheCapacityMustBeNonNegative';
  CSCCommonStringsItems[0].Res := @SCommonOK; CSCCommonStringsItems[0].Name := 'SCommonOK';
  CSCCommonStringsItems[1].Res := @SCommonCancel; CSCCommonStringsItems[1].Name := 'SCommonCancel';
  CSCCommonStringsItems[2].Res := @SCommonClose; CSCCommonStringsItems[2].Name := 'SCommonClose';
  CSCCommonStringsItems[3].Res := @SCommonYes; CSCCommonStringsItems[3].Name := 'SCommonYes';
  CSCCommonStringsItems[4].Res := @SCommonNo; CSCCommonStringsItems[4].Name := 'SCommonNo';
  CSCCommonStringsItems[5].Res := @SCommonApply; CSCCommonStringsItems[5].Name := 'SCommonApply';
  CSCCommonStringsItems[6].Res := @SCommonHelp; CSCCommonStringsItems[6].Name := 'SCommonHelp';
  CSCCommonStringsItems[7].Res := @SCommonSave; CSCCommonStringsItems[7].Name := 'SCommonSave';
  CSCCommonStringsItems[8].Res := @SCommonOpen; CSCCommonStringsItems[8].Name := 'SCommonOpen';
  CSCCommonStringsItems[9].Res := @SCommonDelete; CSCCommonStringsItems[9].Name := 'SCommonDelete';
  CSCCommonStringsItems[10].Res := @SCommonRename; CSCCommonStringsItems[10].Name := 'SCommonRename';
  CSCCommonStringsItems[11].Res := @SCommonCopy; CSCCommonStringsItems[11].Name := 'SCommonCopy';
  CSCCommonStringsItems[12].Res := @SCommonPaste; CSCCommonStringsItems[12].Name := 'SCommonPaste';
  CSCCommonStringsItems[13].Res := @SCommonCut; CSCCommonStringsItems[13].Name := 'SCommonCut';
  CSCCommonStringsItems[14].Res := @SCommonUndo; CSCCommonStringsItems[14].Name := 'SCommonUndo';
  CSCCommonStringsItems[15].Res := @SCommonRedo; CSCCommonStringsItems[15].Name := 'SCommonRedo';
  CSCCommonStringsItems[16].Res := @SCommonSelectAll; CSCCommonStringsItems[16].Name := 'SCommonSelectAll';
  CSCCommonStringsItems[17].Res := @SCommonFind; CSCCommonStringsItems[17].Name := 'SCommonFind';
  CSCCommonStringsItems[18].Res := @SCommonReplace; CSCCommonStringsItems[18].Name := 'SCommonReplace';
  CSCCommonStringsItems[19].Res := @SCommonSettings; CSCCommonStringsItems[19].Name := 'SCommonSettings';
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
  CSCConcurrentItems[0].Res := @SBlockingQueueEnqueueAfterComplete; CSCConcurrentItems[0].Name := 'SBlockingQueueEnqueueAfterComplete';
  CSCConcurrentItems[1].Res := @SBlockingQueueDequeueAfterCompleteEmpty; CSCConcurrentItems[1].Name := 'SBlockingQueueDequeueAfterCompleteEmpty';
  CSCContextRegistryItems[0].Res := @SContextRegistry_01; CSCContextRegistryItems[0].Name := 'SContextRegistry_01';
  CSCContextRegistryItems[1].Res := @SContextRegistry_02; CSCContextRegistryItems[1].Name := 'SContextRegistry_02';
  CSCContextRegistryItems[2].Res := @SContextRegistry_03; CSCContextRegistryItems[2].Name := 'SContextRegistry_03';
  CSCContextRegistryItems[3].Res := @SContextRegistry_04; CSCContextRegistryItems[3].Name := 'SContextRegistry_04';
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
  CSCDateUtilsItems[0].Res := @SNonExistentDate; CSCDateUtilsItems[0].Name := 'SNonExistentDate';
  CSCDateUtilsItems[1].Res := @SSerialNumberOutOfRange; CSCDateUtilsItems[1].Name := 'SSerialNumberOutOfRange';
  CSCDateUtilsItems[2].Res := @SNonExistentTime; CSCDateUtilsItems[2].Name := 'SNonExistentTime';
  CSCDateUtilsItems[3].Res := @SMillisecondOutOfDayRange; CSCDateUtilsItems[3].Name := 'SMillisecondOutOfDayRange';
  CSCDateUtilsItems[4].Res := @SOffsetOutOfRange; CSCDateUtilsItems[4].Name := 'SOffsetOutOfRange';
  CSCDateUtilsItems[5].Res := @SIso8601ParseFailed; CSCDateUtilsItems[5].Name := 'SIso8601ParseFailed';
  CSCDateUtilsItems[6].Res := @STimeZoneNotFound; CSCDateUtilsItems[6].Name := 'STimeZoneNotFound';
  CSCDateUtilsItems[7].Res := @SLocalTimeZoneReadFailed; CSCDateUtilsItems[7].Name := 'SLocalTimeZoneReadFailed';
  CSCDateUtilsItems[8].Res := @STimeZoneRuleReadFailed; CSCDateUtilsItems[8].Name := 'STimeZoneRuleReadFailed';
  CSCDateUtilsItems[9].Res := @SUtcToLocalConversionFailed; CSCDateUtilsItems[9].Name := 'SUtcToLocalConversionFailed';
  CSCDateUtilsItems[10].Res := @SLocalToUtcConversionFailed; CSCDateUtilsItems[10].Name := 'SLocalToUtcConversionFailed';
  CSCEnumerableItems[0].Res := @SEnumerableFirstNoMatchingElement; CSCEnumerableItems[0].Name := 'SEnumerableFirstNoMatchingElement';
  CSCEnumHelperItems[0].Res := @SEnumHelperNoRtti; CSCEnumHelperItems[0].Name := 'SEnumHelperNoRtti';
  CSCEnumHelperItems[1].Res := @SEnumHelperSetOfEnumOnly; CSCEnumHelperItems[1].Name := 'SEnumHelperSetOfEnumOnly';
  CSCEnumHelperItems[2].Res := @SEnumHelperBadOrdinalFmt; CSCEnumHelperItems[2].Name := 'SEnumHelperBadOrdinalFmt';
  CSCEnumHelperItems[3].Res := @SEnumHelperBadValueFmt; CSCEnumHelperItems[3].Name := 'SEnumHelperBadValueFmt';
  CSCEventBusItems[0].Res := @SEventBusSubscribeHandlerNil; CSCEventBusItems[0].Name := 'SEventBusSubscribeHandlerNil';
  CSCFormatItems[0].Res := @SFormatStrIndexOutOfRange; CSCFormatItems[0].Name := 'SFormatStrIndexOutOfRange';
  CSCGlobalItems[0].Res := @SGlobalPortableBlockedBySystemInstall; CSCGlobalItems[0].Name := 'SGlobalPortableBlockedBySystemInstall';
  CSCGlobalItems[1].Res := @SGlobalPortableMarkerNote; CSCGlobalItems[1].Name := 'SGlobalPortableMarkerNote';
  CSCGlobalItems[2].Res := @SGlobalInstalledMarkerNote; CSCGlobalItems[2].Name := 'SGlobalInstalledMarkerNote';
  CSCJsonMapperItems[0].Res := @SJsonSerializeRecursionDepthExceeded; CSCJsonMapperItems[0].Name := 'SJsonSerializeRecursionDepthExceeded';
  CSCJsonMapperItems[1].Res := @SJsonRequiredFieldMissing; CSCJsonMapperItems[1].Name := 'SJsonRequiredFieldMissing';
  CSCJsonMapperItems[2].Res := @SFromJsonTMustBeRecordOrClass; CSCJsonMapperItems[2].Name := 'SFromJsonTMustBeRecordOrClass';
  CSCJsonMapperItems[3].Res := @SFromJsonRootNotObject; CSCJsonMapperItems[3].Name := 'SFromJsonRootNotObject';
  CSCLogItems[0].Res := @SLogSubscriberException; CSCLogItems[0].Name := 'SLogSubscriberException';
  CSCLogItems[1].Res := @SLogHandlerException; CSCLogItems[1].Name := 'SLogHandlerException';
  CSCObjectPoolItems[0].Res := @SObjectPoolFactoryRequired; CSCObjectPoolItems[0].Name := 'SObjectPoolFactoryRequired';
  CSCProcessItems[0].Res := @SProcessCreateJobObjectFailed; CSCProcessItems[0].Name := 'SProcessCreateJobObjectFailed';
  CSCProcessItems[1].Res := @SProcessUpdateAttrHandleListFailed; CSCProcessItems[1].Name := 'SProcessUpdateAttrHandleListFailed';
  CSCProcessItems[2].Res := @SProcessInitAttrListFailed; CSCProcessItems[2].Name := 'SProcessInitAttrListFailed';
  CSCProcessItems[3].Res := @SProcessInitAttrListNoSize; CSCProcessItems[3].Name := 'SProcessInitAttrListNoSize';
  CSCProcessItems[4].Res := @SProcessCreateProcessFailed; CSCProcessItems[4].Name := 'SProcessCreateProcessFailed';
  CSCProcessItems[5].Res := @SProcessAssignJobObjectFailed; CSCProcessItems[5].Name := 'SProcessAssignJobObjectFailed';
  CSCProcessItems[6].Res := @SProcessResumeThreadFailed; CSCProcessItems[6].Name := 'SProcessResumeThreadFailed';
  CSCProcessItems[7].Res := @SProcessResumeThreadRecover; CSCProcessItems[7].Name := 'SProcessResumeThreadRecover';
  CSCProcessItems[8].Res := @SProcessOutputReadFailedRepeatedly; CSCProcessItems[8].Name := 'SProcessOutputReadFailedRepeatedly';
  CSCProcessItems[9].Res := @SProcessStdinLockTimeout; CSCProcessItems[9].Name := 'SProcessStdinLockTimeout';
  CSCProcessItems[10].Res := @SProcessOutputLineTooLong; CSCProcessItems[10].Name := 'SProcessOutputLineTooLong';
  CSCProcessItems[11].Res := @SProcessStderrOverflowTruncated; CSCProcessItems[11].Name := 'SProcessStderrOverflowTruncated';
  CSCProcessItems[12].Res := @SProcessCreatePipeStdoutFailed; CSCProcessItems[12].Name := 'SProcessCreatePipeStdoutFailed';
  CSCProcessItems[13].Res := @SProcessCreatePipeStderrFailed; CSCProcessItems[13].Name := 'SProcessCreatePipeStderrFailed';
  CSCProcessItems[14].Res := @SProcessOpenNulFailedStdin; CSCProcessItems[14].Name := 'SProcessOpenNulFailedStdin';
  CSCProcessItems[15].Res := @SProcessGetExitCodeFailed; CSCProcessItems[15].Name := 'SProcessGetExitCodeFailed';
  CSCProcessItems[16].Res := @SProcessTimeoutKilledTree; CSCProcessItems[16].Name := 'SProcessTimeoutKilledTree';
  CSCProcessItems[17].Res := @SProcessSnapshotFailed; CSCProcessItems[17].Name := 'SProcessSnapshotFailed';
  CSCProcessItems[18].Res := @SProcessNotStartedRead; CSCProcessItems[18].Name := 'SProcessNotStartedRead';
  CSCProcessItems[19].Res := @SProcessTimedOutRestart; CSCProcessItems[19].Name := 'SProcessTimedOutRestart';
  CSCProcessItems[20].Res := @SProcessUnresponsiveKilled; CSCProcessItems[20].Name := 'SProcessUnresponsiveKilled';
  CSCProcessItems[21].Res := @SProcessOpenNulFailedConsole; CSCProcessItems[21].Name := 'SProcessOpenNulFailedConsole';
  CSCProcessItems[22].Res := @SProcessAlreadyStarted; CSCProcessItems[22].Name := 'SProcessAlreadyStarted';
  CSCProcessItems[23].Res := @SProcessCreatePipeStdinFailed; CSCProcessItems[23].Name := 'SProcessCreatePipeStdinFailed';
  CSCProcessItems[24].Res := @SProcessNotStartedWrite; CSCProcessItems[24].Name := 'SProcessNotStartedWrite';
  CSCProcessItems[25].Res := @SProcessStdinClosed; CSCProcessItems[25].Name := 'SProcessStdinClosed';
  CSCProcessItems[26].Res := @SProcessStdinWriteFailed; CSCProcessItems[26].Name := 'SProcessStdinWriteFailed';
  CSCProcessItems[27].Res := @SProcessStdinWroteZeroBytes; CSCProcessItems[27].Name := 'SProcessStdinWroteZeroBytes';
  CSCRandomItems[0].Res := @SRandomNextIntBoundMustBePositive; CSCRandomItems[0].Name := 'SRandomNextIntBoundMustBePositive';
  CSCRegExItems[0].Res := @SRegExInvalidIndexType; CSCRegExItems[0].Name := 'SRegExInvalidIndexType';
  CSCRegExItems[1].Res := @SRegExIndexOutOfBounds; CSCRegExItems[1].Name := 'SRegExIndexOutOfBounds';
  CSCRegExItems[2].Res := @SRegExInvalidGroupName; CSCRegExItems[2].Name := 'SRegExInvalidGroupName';
  CSCResilienceItems[0].Res := @SRetryUnreachable; CSCResilienceItems[0].Name := 'SRetryUnreachable';
  CSCResilienceItems[1].Res := @SCircuitBreakerOpen; CSCResilienceItems[1].Name := 'SCircuitBreakerOpen';
  CSCShellContextItems[0].Res := @SShellContextThread; CSCShellContextItems[0].Name := 'SShellContextThread';
  CSCShellContextItems[1].Res := @SShellContextWindowKey; CSCShellContextItems[1].Name := 'SShellContextWindowKey';
  CSCShellContextItems[2].Res := @SShellContextHandlerNil; CSCShellContextItems[2].Name := 'SShellContextHandlerNil';
  CSCShellContextItems[3].Res := @SShellContextDepth; CSCShellContextItems[3].Name := 'SShellContextDepth';
  CSCShellContextItems[4].Res := @SShellContextHandlerFailed; CSCShellContextItems[4].Name := 'SShellContextHandlerFailed';
  CSCShellContextItems[5].Res := @SShellContextKeyEmpty; CSCShellContextItems[5].Name := 'SShellContextKeyEmpty';
  CSCStringsItems[0].Res := @SHammingLengthMismatch; CSCStringsItems[0].Name := 'SHammingLengthMismatch';
  CSCSyncObjsItems[0].Res := @SSyncObjsLockReentrantAssert; CSCSyncObjsItems[0].Name := 'SSyncObjsLockReentrantAssert';
  CSCSyncObjsItems[1].Res := @SSyncObjsLockNotOwnedAssert; CSCSyncObjsItems[1].Name := 'SSyncObjsLockNotOwnedAssert';
  CSCSyncObjsItems[2].Res := @SSyncObjsLockReadWhileExclusiveAssert; CSCSyncObjsItems[2].Name := 'SSyncObjsLockReadWhileExclusiveAssert';
  CSCSyncObjsItems[3].Res := @SSyncObjsLockNoCopy; CSCSyncObjsItems[3].Name := 'SSyncObjsLockNoCopy';
  CSCTemplateItems[0].Res := @STemplateRenderRecursionDepthExceeded; CSCTemplateItems[0].Name := 'STemplateRenderRecursionDepthExceeded';
  CSCTemplateItems[1].Res := @STemplateSetDataFromJsonRootNotObject; CSCTemplateItems[1].Name := 'STemplateSetDataFromJsonRootNotObject';
  CSCTemplateItems[2].Res := @STemplateFileNotFound; CSCTemplateItems[2].Name := 'STemplateFileNotFound';
  CSCThreadPoolItems[0].Res := @SCreateThreadpoolFailed; CSCThreadPoolItems[0].Name := 'SCreateThreadpoolFailed';
  CSCThreadPoolItems[1].Res := @STrySubmitThreadpoolCallbackFailed; CSCThreadPoolItems[1].Name := 'STrySubmitThreadpoolCallbackFailed';
  CSCThreadPoolItems[2].Res := @SCreateThreadpoolTimerFailed; CSCThreadPoolItems[2].Name := 'SCreateThreadpoolTimerFailed';
  CSCThreadPoolItems[3].Res := @SCreateThreadpoolWaitFailed; CSCThreadPoolItems[3].Name := 'SCreateThreadpoolWaitFailed';
  CSCThreadPoolItems[4].Res := @SCreateThreadpoolIoFailed; CSCThreadPoolItems[4].Name := 'SCreateThreadpoolIoFailed';
  CSCUtilsItems[0].Res := @SRandomStrCharSetEmpty; CSCUtilsItems[0].Name := 'SRandomStrCharSetEmpty';
  CSCUtilsItems[1].Res := @SRandomStrRngFailed; CSCUtilsItems[1].Name := 'SRandomStrRngFailed';
  CSCUtilsItems[2].Res := @SShellExecOK; CSCUtilsItems[2].Name := 'SShellExecOK';
  CSCUtilsItems[3].Res := @SShellExecEmptyTarget; CSCUtilsItems[3].Name := 'SShellExecEmptyTarget';
  CSCUtilsItems[4].Res := @SShellExecVirtualFolder; CSCUtilsItems[4].Name := 'SShellExecVirtualFolder';
  CSCUtilsItems[5].Res := @SShellExecFailed; CSCUtilsItems[5].Name := 'SShellExecFailed';
  CSCUtilsItems[6].Res := @SUtilsShellExecuteCodeFormat; CSCUtilsItems[6].Name := 'SUtilsShellExecuteCodeFormat';
  CSCUuidItems[0].Res := @SUuidSecureRandomFailed; CSCUuidItems[0].Name := 'SUuidSecureRandomFailed';
  CSCXmlItems[0].Res := @SXmlCreateFailed; CSCXmlItems[0].Name := 'SXmlCreateFailed';
  CSCXmlItems[1].Res := @SXmlDocumentHandleMissing; CSCXmlItems[1].Name := 'SXmlDocumentHandleMissing';
  CSCXmlItems[2].Res := @SXmlParseFailed; CSCXmlItems[2].Name := 'SXmlParseFailed';
  CSCXmlItems[3].Res := @SXmlFileLoadFailed; CSCXmlItems[3].Name := 'SXmlFileLoadFailed';
  CSCXmlItems[4].Res := @SXmlFileSaveFailed; CSCXmlItems[4].Name := 'SXmlFileSaveFailed';
  CSCYamlItems[0].Res := @SYamlNestingDepthExceeded; CSCYamlItems[0].Name := 'SYamlNestingDepthExceeded';
  CSCYamlItems[1].Res := @SYamlNodeBudgetExceeded; CSCYamlItems[1].Name := 'SYamlNodeBudgetExceeded';
  CSCYamlItems[2].Res := @SYamlReadFileFailed; CSCYamlItems[2].Name := 'SYamlReadFileFailed';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('Vcl.AnimEngine', CSCAnimEngineItems);
  SCRegisterResStrings('System.ArrayUtils', CSCArrayItems);
  SCRegisterResStrings('System.Async', CSCAsyncItems);
  SCRegisterResStrings('System.AtomicFile', CSCAtomicFileItems);
  SCRegisterResStrings('System.Base64', CSCBase64Items);
  SCRegisterResStrings('System.Buffer', CSCBufferItems);
  SCRegisterResStrings('System.Cache', CSCCacheItems);
  SCRegisterResStrings('System.CommonStrings', CSCCommonStringsItems);
  SCRegisterResStrings('System.Compress', CSCCompressItems);
  SCRegisterResStrings('System.Concurrent', CSCConcurrentItems);
  SCRegisterResStrings('System.ContextRegistry', CSCContextRegistryItems);
  SCRegisterResStrings('System.Crypt', CSCCryptItems);
  SCRegisterResStrings('System.Csv', CSCCsvItems);
  SCRegisterResStrings('System.DateUtilsExt', CSCDateUtilsItems);
  SCRegisterResStrings('System.Enumerable', CSCEnumerableItems);
  SCRegisterResStrings('System.EnumHelper', CSCEnumHelperItems);
  SCRegisterResStrings('System.EventBus', CSCEventBusItems);
  SCRegisterResStrings('System.Format', CSCFormatItems);
  SCRegisterResStrings('System.Global', CSCGlobalItems);
  SCRegisterResStrings('System.JsonMapper', CSCJsonMapperItems);
  SCRegisterResStrings('System.Log', CSCLogItems);
  SCRegisterResStrings('System.ObjectPool', CSCObjectPoolItems);
  SCRegisterResStrings('System.Process', CSCProcessItems);
  SCRegisterResStrings('System.Random', CSCRandomItems);
  SCRegisterResStrings('System.RegExExt', CSCRegExItems);
  SCRegisterResStrings('System.Resilience', CSCResilienceItems);
  SCRegisterResStrings('System.ShellContext', CSCShellContextItems);
  SCRegisterResStrings('System.StringsExt', CSCStringsItems);
  SCRegisterResStrings('System.SyncObjsExt', CSCSyncObjsItems);
  SCRegisterResStrings('System.Template', CSCTemplateItems);
  SCRegisterResStrings('System.ThreadPoolExt', CSCThreadPoolItems);
  SCRegisterResStrings('System.Utils', CSCUtilsItems);
  SCRegisterResStrings('System.Uuid', CSCUuidItems);
  SCRegisterResStrings('System.Xml', CSCXmlItems);
  SCRegisterResStrings('System.Yaml', CSCYamlItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCAnimEngineItems);
  SCUnregisterResStrings(CSCArrayItems);
  SCUnregisterResStrings(CSCAsyncItems);
  SCUnregisterResStrings(CSCAtomicFileItems);
  SCUnregisterResStrings(CSCBase64Items);
  SCUnregisterResStrings(CSCBufferItems);
  SCUnregisterResStrings(CSCCacheItems);
  SCUnregisterResStrings(CSCCommonStringsItems);
  SCUnregisterResStrings(CSCCompressItems);
  SCUnregisterResStrings(CSCConcurrentItems);
  SCUnregisterResStrings(CSCContextRegistryItems);
  SCUnregisterResStrings(CSCCryptItems);
  SCUnregisterResStrings(CSCCsvItems);
  SCUnregisterResStrings(CSCDateUtilsItems);
  SCUnregisterResStrings(CSCEnumerableItems);
  SCUnregisterResStrings(CSCEnumHelperItems);
  SCUnregisterResStrings(CSCEventBusItems);
  SCUnregisterResStrings(CSCFormatItems);
  SCUnregisterResStrings(CSCGlobalItems);
  SCUnregisterResStrings(CSCJsonMapperItems);
  SCUnregisterResStrings(CSCLogItems);
  SCUnregisterResStrings(CSCObjectPoolItems);
  SCUnregisterResStrings(CSCProcessItems);
  SCUnregisterResStrings(CSCRandomItems);
  SCUnregisterResStrings(CSCRegExItems);
  SCUnregisterResStrings(CSCResilienceItems);
  SCUnregisterResStrings(CSCShellContextItems);
  SCUnregisterResStrings(CSCStringsItems);
  SCUnregisterResStrings(CSCSyncObjsItems);
  SCUnregisterResStrings(CSCTemplateItems);
  SCUnregisterResStrings(CSCThreadPoolItems);
  SCUnregisterResStrings(CSCUtilsItems);
  SCUnregisterResStrings(CSCUuidItems);
  SCUnregisterResStrings(CSCXmlItems);
  SCUnregisterResStrings(CSCYamlItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
