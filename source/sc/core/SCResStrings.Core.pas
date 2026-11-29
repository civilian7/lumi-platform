{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Core;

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
  SCAnimEngine,
  SCArray,
  SCAsync,
  SCAtomicFile,
  SCBase64,
  SCBuffer,
  SCCache,
  SCCommonStrings,
  SCCompress,
  SCConcurrent,
  SCContextRegistry,
  SCCrypt,
  SCCsv,
  SCDateUtils,
  SCEnumerable,
  SCEnumHelper,
  SCEventBus,
  SCFormat,
  SCGlobal,
  SCJsonMapper,
  SCLog,
  SCObjectPool,
  SCProcess,
  SCRandom,
  SCRegEx,
  SCResilience,
  SCShellContext,
  SCStrings,
  SCSyncObjs,
  SCTemplate,
  SCThreadPool,
  SCUtils,
  SCUuid,
  SCXml,
  SCYaml;
{$ENDREGION}

const
  CSCAnimEngineItems: array[0..3] of TSCResStringItem = (
    (Res: @SAnimEngineMainThreadOnlyAssert; Name: 'SAnimEngineMainThreadOnlyAssert'),
    (Res: @SAnimEngineFinishException; Name: 'SAnimEngineFinishException'),
    (Res: @SAnimEngineStepException; Name: 'SAnimEngineStepException'),
    (Res: @SAnimEngineInvalidateHookMissing; Name: 'SAnimEngineInvalidateHookMissing')
  );
  CSCArrayItems: array[0..2] of TSCResStringItem = (
    (Res: @SSpanCreateRangeExceeded; Name: 'SSpanCreateRangeExceeded'),
    (Res: @SSpanIndexOutOfRange; Name: 'SSpanIndexOutOfRange'),
    (Res: @SSpanSliceRangeExceeded; Name: 'SSpanSliceRangeExceeded')
  );
  CSCAsyncItems: array[0..1] of TSCResStringItem = (
    (Res: @SOperationCancelled; Name: 'SOperationCancelled'),
    (Res: @SAwaitNotAllowedOnMainThread; Name: 'SAwaitNotAllowedOnMainThread')
  );
  CSCAtomicFileItems: array[0..0] of TSCResStringItem = (
    (Res: @SAtomicFileTempDeleteFailed; Name: 'SAtomicFileTempDeleteFailed')
  );
  CSCBase64Items: array[0..0] of TSCResStringItem = (
    (Res: @SInvalidBase64Char; Name: 'SInvalidBase64Char')
  );
  CSCBufferItems: array[0..4] of TSCResStringItem = (
    (Res: @SByteBufferSizeLimitExceeded; Name: 'SByteBufferSizeLimitExceeded'),
    (Res: @SByteBufferReadBoundsExceeded; Name: 'SByteBufferReadBoundsExceeded'),
    (Res: @SByteBufferPositionOutOfRange; Name: 'SByteBufferPositionOutOfRange'),
    (Res: @SRingBufferCapacityMustBePositive; Name: 'SRingBufferCapacityMustBePositive'),
    (Res: @SRingBufferEmpty; Name: 'SRingBufferEmpty')
  );
  CSCCacheItems: array[0..0] of TSCResStringItem = (
    (Res: @SCacheCapacityMustBeNonNegative; Name: 'SCacheCapacityMustBeNonNegative')
  );
  CSCCommonStringsItems: array[0..19] of TSCResStringItem = (
    (Res: @SCommonOK; Name: 'SCommonOK'),
    (Res: @SCommonCancel; Name: 'SCommonCancel'),
    (Res: @SCommonClose; Name: 'SCommonClose'),
    (Res: @SCommonYes; Name: 'SCommonYes'),
    (Res: @SCommonNo; Name: 'SCommonNo'),
    (Res: @SCommonApply; Name: 'SCommonApply'),
    (Res: @SCommonHelp; Name: 'SCommonHelp'),
    (Res: @SCommonSave; Name: 'SCommonSave'),
    (Res: @SCommonOpen; Name: 'SCommonOpen'),
    (Res: @SCommonDelete; Name: 'SCommonDelete'),
    (Res: @SCommonRename; Name: 'SCommonRename'),
    (Res: @SCommonCopy; Name: 'SCommonCopy'),
    (Res: @SCommonPaste; Name: 'SCommonPaste'),
    (Res: @SCommonCut; Name: 'SCommonCut'),
    (Res: @SCommonUndo; Name: 'SCommonUndo'),
    (Res: @SCommonRedo; Name: 'SCommonRedo'),
    (Res: @SCommonSelectAll; Name: 'SCommonSelectAll'),
    (Res: @SCommonFind; Name: 'SCommonFind'),
    (Res: @SCommonReplace; Name: 'SCommonReplace'),
    (Res: @SCommonSettings; Name: 'SCommonSettings')
  );
  CSCCompressItems: array[0..22] of TSCResStringItem = (
    (Res: @SCodecNotAvailable; Name: 'SCodecNotAvailable'),
    (Res: @SCodecNotBuiltIn; Name: 'SCodecNotBuiltIn'),
    (Res: @SCompressBoundFailed; Name: 'SCompressBoundFailed'),
    (Res: @SCompressFailed; Name: 'SCompressFailed'),
    (Res: @SDllNotAvailableForDecompress; Name: 'SDllNotAvailableForDecompress'),
    (Res: @SDecompressOutputLimitExceeded; Name: 'SDecompressOutputLimitExceeded'),
    (Res: @SCompressedDataCorruptEmptyPayload; Name: 'SCompressedDataCorruptEmptyPayload'),
    (Res: @SDecompressFailed; Name: 'SDecompressFailed'),
    (Res: @SInvalidHeaderNotSCZ1; Name: 'SInvalidHeaderNotSCZ1'),
    (Res: @SDecompressRawOutputLimitExceeded; Name: 'SDecompressRawOutputLimitExceeded'),
    (Res: @SDllNotAvailable; Name: 'SDllNotAvailable'),
    (Res: @SDecompressRawOutputLimitExceededRange; Name: 'SDecompressRawOutputLimitExceededRange'),
    (Res: @SDecompressRawFailed; Name: 'SDecompressRawFailed'),
    (Res: @SDecompressRawOutputLimitExceededStore; Name: 'SDecompressRawOutputLimitExceededStore'),
    (Res: @SArchiveCreateFailed; Name: 'SArchiveCreateFailed'),
    (Res: @SArchiveEntryAddFailed; Name: 'SArchiveEntryAddFailed'),
    (Res: @SArchiveFileAddFailed; Name: 'SArchiveFileAddFailed'),
    (Res: @SArchiveFinalizeFailed; Name: 'SArchiveFinalizeFailed'),
    (Res: @SArchiveOpenFailed; Name: 'SArchiveOpenFailed'),
    (Res: @SEmptyBuffer; Name: 'SEmptyBuffer'),
    (Res: @SArchiveMemoryOpenFailed; Name: 'SArchiveMemoryOpenFailed'),
    (Res: @SArchiveEntryReadError; Name: 'SArchiveEntryReadError'),
    (Res: @SArchiveDataReadError; Name: 'SArchiveDataReadError')
  );
  CSCConcurrentItems: array[0..1] of TSCResStringItem = (
    (Res: @SBlockingQueueEnqueueAfterComplete; Name: 'SBlockingQueueEnqueueAfterComplete'),
    (Res: @SBlockingQueueDequeueAfterCompleteEmpty; Name: 'SBlockingQueueDequeueAfterCompleteEmpty')
  );
  CSCContextRegistryItems: array[0..3] of TSCResStringItem = (
    (Res: @SContextRegistry_01; Name: 'SContextRegistry_01'),
    (Res: @SContextRegistry_02; Name: 'SContextRegistry_02'),
    (Res: @SContextRegistry_03; Name: 'SContextRegistry_03'),
    (Res: @SContextRegistry_04; Name: 'SContextRegistry_04')
  );
  CSCCryptItems: array[0..18] of TSCResStringItem = (
    (Res: @SNtStatusFailed; Name: 'SNtStatusFailed'),
    (Res: @SLibsodiumNotAvailable; Name: 'SLibsodiumNotAvailable'),
    (Res: @SAes256KeyMustBe32Bytes; Name: 'SAes256KeyMustBe32Bytes'),
    (Res: @SAesGcmNonceMustBe12Bytes; Name: 'SAesGcmNonceMustBe12Bytes'),
    (Res: @SDecryptFailedWrongPasswordOrTampered; Name: 'SDecryptFailedWrongPasswordOrTampered'),
    (Res: @SInvalidCiphertextHeaderNotSCC1; Name: 'SInvalidCiphertextHeaderNotSCC1'),
    (Res: @SAesGcmTagMustBe16Bytes; Name: 'SAesGcmTagMustBe16Bytes'),
    (Res: @SHexDecodeOddLength; Name: 'SHexDecodeOddLength'),
    (Res: @SHexDecodeInvalidChar; Name: 'SHexDecodeInvalidChar'),
    (Res: @SDpapiProtectFailed; Name: 'SDpapiProtectFailed'),
    (Res: @SDpapiUnprotectFailed; Name: 'SDpapiUnprotectFailed'),
    (Res: @SArgon2idHashFailed; Name: 'SArgon2idHashFailed'),
    (Res: @SEd25519KeyPairGenFailed; Name: 'SEd25519KeyPairGenFailed'),
    (Res: @SEd25519PrivateKeyMustBe64Bytes; Name: 'SEd25519PrivateKeyMustBe64Bytes'),
    (Res: @SSignFailed; Name: 'SSignFailed'),
    (Res: @SSecretboxKeyNonceSizeRequired; Name: 'SSecretboxKeyNonceSizeRequired'),
    (Res: @SSecretboxFailed; Name: 'SSecretboxFailed'),
    (Res: @SArgumentError; Name: 'SArgumentError'),
    (Res: @SSecretboxDecryptFailedAuthFailed; Name: 'SSecretboxDecryptFailedAuthFailed')
  );
  CSCCsvItems: array[0..0] of TSCResStringItem = (
    (Res: @SCsvColumnNotFound; Name: 'SCsvColumnNotFound')
  );
  CSCDateUtilsItems: array[0..10] of TSCResStringItem = (
    (Res: @SNonExistentDate; Name: 'SNonExistentDate'),
    (Res: @SSerialNumberOutOfRange; Name: 'SSerialNumberOutOfRange'),
    (Res: @SNonExistentTime; Name: 'SNonExistentTime'),
    (Res: @SMillisecondOutOfDayRange; Name: 'SMillisecondOutOfDayRange'),
    (Res: @SOffsetOutOfRange; Name: 'SOffsetOutOfRange'),
    (Res: @SIso8601ParseFailed; Name: 'SIso8601ParseFailed'),
    (Res: @STimeZoneNotFound; Name: 'STimeZoneNotFound'),
    (Res: @SLocalTimeZoneReadFailed; Name: 'SLocalTimeZoneReadFailed'),
    (Res: @STimeZoneRuleReadFailed; Name: 'STimeZoneRuleReadFailed'),
    (Res: @SUtcToLocalConversionFailed; Name: 'SUtcToLocalConversionFailed'),
    (Res: @SLocalToUtcConversionFailed; Name: 'SLocalToUtcConversionFailed')
  );
  CSCEnumerableItems: array[0..0] of TSCResStringItem = (
    (Res: @SEnumerableFirstNoMatchingElement; Name: 'SEnumerableFirstNoMatchingElement')
  );
  CSCEnumHelperItems: array[0..3] of TSCResStringItem = (
    (Res: @SEnumHelperNoRtti; Name: 'SEnumHelperNoRtti'),
    (Res: @SEnumHelperSetOfEnumOnly; Name: 'SEnumHelperSetOfEnumOnly'),
    (Res: @SEnumHelperBadOrdinalFmt; Name: 'SEnumHelperBadOrdinalFmt'),
    (Res: @SEnumHelperBadValueFmt; Name: 'SEnumHelperBadValueFmt')
  );
  CSCEventBusItems: array[0..0] of TSCResStringItem = (
    (Res: @SEventBusSubscribeHandlerNil; Name: 'SEventBusSubscribeHandlerNil')
  );
  CSCFormatItems: array[0..0] of TSCResStringItem = (
    (Res: @SFormatStrIndexOutOfRange; Name: 'SFormatStrIndexOutOfRange')
  );
  CSCGlobalItems: array[0..2] of TSCResStringItem = (
    (Res: @SGlobalPortableBlockedBySystemInstall; Name: 'SGlobalPortableBlockedBySystemInstall'),
    (Res: @SGlobalPortableMarkerNote; Name: 'SGlobalPortableMarkerNote'),
    (Res: @SGlobalInstalledMarkerNote; Name: 'SGlobalInstalledMarkerNote')
  );
  CSCJsonMapperItems: array[0..3] of TSCResStringItem = (
    (Res: @SJsonSerializeRecursionDepthExceeded; Name: 'SJsonSerializeRecursionDepthExceeded'),
    (Res: @SJsonRequiredFieldMissing; Name: 'SJsonRequiredFieldMissing'),
    (Res: @SFromJsonTMustBeRecordOrClass; Name: 'SFromJsonTMustBeRecordOrClass'),
    (Res: @SFromJsonRootNotObject; Name: 'SFromJsonRootNotObject')
  );
  CSCLogItems: array[0..1] of TSCResStringItem = (
    (Res: @SLogSubscriberException; Name: 'SLogSubscriberException'),
    (Res: @SLogHandlerException; Name: 'SLogHandlerException')
  );
  CSCObjectPoolItems: array[0..0] of TSCResStringItem = (
    (Res: @SObjectPoolFactoryRequired; Name: 'SObjectPoolFactoryRequired')
  );
  CSCProcessItems: array[0..27] of TSCResStringItem = (
    (Res: @SProcessCreateJobObjectFailed; Name: 'SProcessCreateJobObjectFailed'),
    (Res: @SProcessUpdateAttrHandleListFailed; Name: 'SProcessUpdateAttrHandleListFailed'),
    (Res: @SProcessInitAttrListFailed; Name: 'SProcessInitAttrListFailed'),
    (Res: @SProcessInitAttrListNoSize; Name: 'SProcessInitAttrListNoSize'),
    (Res: @SProcessCreateProcessFailed; Name: 'SProcessCreateProcessFailed'),
    (Res: @SProcessAssignJobObjectFailed; Name: 'SProcessAssignJobObjectFailed'),
    (Res: @SProcessResumeThreadFailed; Name: 'SProcessResumeThreadFailed'),
    (Res: @SProcessResumeThreadRecover; Name: 'SProcessResumeThreadRecover'),
    (Res: @SProcessOutputReadFailedRepeatedly; Name: 'SProcessOutputReadFailedRepeatedly'),
    (Res: @SProcessStdinLockTimeout; Name: 'SProcessStdinLockTimeout'),
    (Res: @SProcessOutputLineTooLong; Name: 'SProcessOutputLineTooLong'),
    (Res: @SProcessStderrOverflowTruncated; Name: 'SProcessStderrOverflowTruncated'),
    (Res: @SProcessCreatePipeStdoutFailed; Name: 'SProcessCreatePipeStdoutFailed'),
    (Res: @SProcessCreatePipeStderrFailed; Name: 'SProcessCreatePipeStderrFailed'),
    (Res: @SProcessOpenNulFailedStdin; Name: 'SProcessOpenNulFailedStdin'),
    (Res: @SProcessGetExitCodeFailed; Name: 'SProcessGetExitCodeFailed'),
    (Res: @SProcessTimeoutKilledTree; Name: 'SProcessTimeoutKilledTree'),
    (Res: @SProcessSnapshotFailed; Name: 'SProcessSnapshotFailed'),
    (Res: @SProcessNotStartedRead; Name: 'SProcessNotStartedRead'),
    (Res: @SProcessTimedOutRestart; Name: 'SProcessTimedOutRestart'),
    (Res: @SProcessUnresponsiveKilled; Name: 'SProcessUnresponsiveKilled'),
    (Res: @SProcessOpenNulFailedConsole; Name: 'SProcessOpenNulFailedConsole'),
    (Res: @SProcessAlreadyStarted; Name: 'SProcessAlreadyStarted'),
    (Res: @SProcessCreatePipeStdinFailed; Name: 'SProcessCreatePipeStdinFailed'),
    (Res: @SProcessNotStartedWrite; Name: 'SProcessNotStartedWrite'),
    (Res: @SProcessStdinClosed; Name: 'SProcessStdinClosed'),
    (Res: @SProcessStdinWriteFailed; Name: 'SProcessStdinWriteFailed'),
    (Res: @SProcessStdinWroteZeroBytes; Name: 'SProcessStdinWroteZeroBytes')
  );
  CSCRandomItems: array[0..0] of TSCResStringItem = (
    (Res: @SRandomNextIntBoundMustBePositive; Name: 'SRandomNextIntBoundMustBePositive')
  );
  CSCRegExItems: array[0..2] of TSCResStringItem = (
    (Res: @SRegExInvalidIndexType; Name: 'SRegExInvalidIndexType'),
    (Res: @SRegExIndexOutOfBounds; Name: 'SRegExIndexOutOfBounds'),
    (Res: @SRegExInvalidGroupName; Name: 'SRegExInvalidGroupName')
  );
  CSCResilienceItems: array[0..1] of TSCResStringItem = (
    (Res: @SRetryUnreachable; Name: 'SRetryUnreachable'),
    (Res: @SCircuitBreakerOpen; Name: 'SCircuitBreakerOpen')
  );
  CSCShellContextItems: array[0..5] of TSCResStringItem = (
    (Res: @SShellContextThread; Name: 'SShellContextThread'),
    (Res: @SShellContextWindowKey; Name: 'SShellContextWindowKey'),
    (Res: @SShellContextHandlerNil; Name: 'SShellContextHandlerNil'),
    (Res: @SShellContextDepth; Name: 'SShellContextDepth'),
    (Res: @SShellContextHandlerFailed; Name: 'SShellContextHandlerFailed'),
    (Res: @SShellContextKeyEmpty; Name: 'SShellContextKeyEmpty')
  );
  CSCStringsItems: array[0..0] of TSCResStringItem = (
    (Res: @SHammingLengthMismatch; Name: 'SHammingLengthMismatch')
  );
  CSCSyncObjsItems: array[0..3] of TSCResStringItem = (
    (Res: @SSyncObjsLockReentrantAssert; Name: 'SSyncObjsLockReentrantAssert'),
    (Res: @SSyncObjsLockNotOwnedAssert; Name: 'SSyncObjsLockNotOwnedAssert'),
    (Res: @SSyncObjsLockReadWhileExclusiveAssert; Name: 'SSyncObjsLockReadWhileExclusiveAssert'),
    (Res: @SSyncObjsLockNoCopy; Name: 'SSyncObjsLockNoCopy')
  );
  CSCTemplateItems: array[0..2] of TSCResStringItem = (
    (Res: @STemplateRenderRecursionDepthExceeded; Name: 'STemplateRenderRecursionDepthExceeded'),
    (Res: @STemplateSetDataFromJsonRootNotObject; Name: 'STemplateSetDataFromJsonRootNotObject'),
    (Res: @STemplateFileNotFound; Name: 'STemplateFileNotFound')
  );
  CSCThreadPoolItems: array[0..4] of TSCResStringItem = (
    (Res: @SCreateThreadpoolFailed; Name: 'SCreateThreadpoolFailed'),
    (Res: @STrySubmitThreadpoolCallbackFailed; Name: 'STrySubmitThreadpoolCallbackFailed'),
    (Res: @SCreateThreadpoolTimerFailed; Name: 'SCreateThreadpoolTimerFailed'),
    (Res: @SCreateThreadpoolWaitFailed; Name: 'SCreateThreadpoolWaitFailed'),
    (Res: @SCreateThreadpoolIoFailed; Name: 'SCreateThreadpoolIoFailed')
  );
  CSCUtilsItems: array[0..6] of TSCResStringItem = (
    (Res: @SRandomStrCharSetEmpty; Name: 'SRandomStrCharSetEmpty'),
    (Res: @SRandomStrRngFailed; Name: 'SRandomStrRngFailed'),
    (Res: @SShellExecOK; Name: 'SShellExecOK'),
    (Res: @SShellExecEmptyTarget; Name: 'SShellExecEmptyTarget'),
    (Res: @SShellExecVirtualFolder; Name: 'SShellExecVirtualFolder'),
    (Res: @SShellExecFailed; Name: 'SShellExecFailed'),
    (Res: @SUtilsShellExecuteCodeFormat; Name: 'SUtilsShellExecuteCodeFormat')
  );
  CSCUuidItems: array[0..0] of TSCResStringItem = (
    (Res: @SUuidSecureRandomFailed; Name: 'SUuidSecureRandomFailed')
  );
  CSCXmlItems: array[0..4] of TSCResStringItem = (
    (Res: @SXmlCreateFailed; Name: 'SXmlCreateFailed'),
    (Res: @SXmlDocumentHandleMissing; Name: 'SXmlDocumentHandleMissing'),
    (Res: @SXmlParseFailed; Name: 'SXmlParseFailed'),
    (Res: @SXmlFileLoadFailed; Name: 'SXmlFileLoadFailed'),
    (Res: @SXmlFileSaveFailed; Name: 'SXmlFileSaveFailed')
  );
  CSCYamlItems: array[0..2] of TSCResStringItem = (
    (Res: @SYamlNestingDepthExceeded; Name: 'SYamlNestingDepthExceeded'),
    (Res: @SYamlNodeBudgetExceeded; Name: 'SYamlNodeBudgetExceeded'),
    (Res: @SYamlReadFileFailed; Name: 'SYamlReadFileFailed')
  );

procedure Register;
begin
  SCRegisterResStrings('SCAnimEngine', CSCAnimEngineItems);
  SCRegisterResStrings('SCArray', CSCArrayItems);
  SCRegisterResStrings('SCAsync', CSCAsyncItems);
  SCRegisterResStrings('SCAtomicFile', CSCAtomicFileItems);
  SCRegisterResStrings('SCBase64', CSCBase64Items);
  SCRegisterResStrings('SCBuffer', CSCBufferItems);
  SCRegisterResStrings('SCCache', CSCCacheItems);
  SCRegisterResStrings('SCCommonStrings', CSCCommonStringsItems);
  SCRegisterResStrings('SCCompress', CSCCompressItems);
  SCRegisterResStrings('SCConcurrent', CSCConcurrentItems);
  SCRegisterResStrings('SCContextRegistry', CSCContextRegistryItems);
  SCRegisterResStrings('SCCrypt', CSCCryptItems);
  SCRegisterResStrings('SCCsv', CSCCsvItems);
  SCRegisterResStrings('SCDateUtils', CSCDateUtilsItems);
  SCRegisterResStrings('SCEnumerable', CSCEnumerableItems);
  SCRegisterResStrings('SCEnumHelper', CSCEnumHelperItems);
  SCRegisterResStrings('SCEventBus', CSCEventBusItems);
  SCRegisterResStrings('SCFormat', CSCFormatItems);
  SCRegisterResStrings('SCGlobal', CSCGlobalItems);
  SCRegisterResStrings('SCJsonMapper', CSCJsonMapperItems);
  SCRegisterResStrings('SCLog', CSCLogItems);
  SCRegisterResStrings('SCObjectPool', CSCObjectPoolItems);
  SCRegisterResStrings('SCProcess', CSCProcessItems);
  SCRegisterResStrings('SCRandom', CSCRandomItems);
  SCRegisterResStrings('SCRegEx', CSCRegExItems);
  SCRegisterResStrings('SCResilience', CSCResilienceItems);
  SCRegisterResStrings('SCShellContext', CSCShellContextItems);
  SCRegisterResStrings('SCStrings', CSCStringsItems);
  SCRegisterResStrings('SCSyncObjs', CSCSyncObjsItems);
  SCRegisterResStrings('SCTemplate', CSCTemplateItems);
  SCRegisterResStrings('SCThreadPool', CSCThreadPoolItems);
  SCRegisterResStrings('SCUtils', CSCUtilsItems);
  SCRegisterResStrings('SCUuid', CSCUuidItems);
  SCRegisterResStrings('SCXml', CSCXmlItems);
  SCRegisterResStrings('SCYaml', CSCYamlItems);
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
