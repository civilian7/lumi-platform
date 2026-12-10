unit TestHash.CRC;

{ System.Hash.NonCrypto.CRC·Checksum 픽스처.
  출처: check 값은 reveng CRC 카탈로그(https://reveng.sourceforge.io/crc-catalogue/)의 "123456789" 값,
  대조 기준은 ①카탈로그 정의를 비트 단위로 그대로 옮긴 참조 구현 ②zlib(System.ZLib) crc32·adler32. }

interface

{$REGION 'uses'}
uses
  HashTestKit,
  System.Hash.NonCrypto.CRC;
{$ENDREGION}

type
  TCrcTests = class
  strict private
    procedure CheckAllParams(const ATag: string);
    procedure CompareWithReference(const AParams: TCrcModel; const ATag: string);
  public
    procedure TearDown;

    procedure CatalogCheckValues_Scalar;
    procedure CatalogCheckValues_Simd;
    procedure CatalogCheckValues_Pclmul;
    procedure NarrowWidths_CheckValues;
    procedure RefInDiffersFromRefOut_Crc12Umts;
    procedure RandomInput_MatchesBitwiseReference_AllPaths;
    procedure Crc32_MatchesZlib_WithChaining;
    procedure Crc32_KnownVector;
    procedure Crc32C_KnownVectors;
    procedure FixedFunctions_MatchGenericEngine;
    procedure ChunkedUpdate_EqualsOneShot;
    procedure LongUnalignedInput_SimdEqualsScalar;
    procedure EmptyInput_ReturnsInit;
    procedure WidthOutOfRange_Raises;
    procedure Catalog_EveryNameResolvesAndMatchesCheck;
    procedure Catalog_ContainsSerialNames;
    procedure ModelByName_UnknownReturnsFalse;
  end;

  TAdler32Tests = class
  public
    procedure TearDown;

    procedure KnownVectors;
    procedure MatchesZlib_RandomAndChained;
    procedure LongInput_SimdEqualsScalar;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.ZLib,
  System.Hash.Base,
  System.Hash.NonCrypto.Checksum;
{$ENDREGION}

const
  CHECK_INPUT: AnsiString = '123456789';
  // 카탈로그의 좁은 폭 변형 — 폭 8 미만 비반사(왼쪽 정렬 경로)와 반사 경로를 본다.
  CRC3_GSM: TCrcModel = (Width: 3; Poly: $3; Init: $0; XorOut: $7; Check: $4; RefIn: False; RefOut: False);
  CRC5_USB: TCrcModel = (Width: 5; Poly: $05; Init: $1F; XorOut: $1F; Check: $19; RefIn: True; RefOut: True);
  CRC7_MMC: TCrcModel = (Width: 7; Poly: $09; Init: $00; XorOut: $00; Check: $75; RefIn: False; RefOut: False);
  CRC12_UMTS: TCrcModel = (Width: 12; Poly: $80F; Init: $000; XorOut: $000; Check: $DAF; RefIn: False; RefOut: True);

function AllParams: TArray<TCrcModel>;
begin
  Result := [CRC8_SMBUS, CRC8_MAXIM_DOW, CRC8_I_CODE, CRC8_ROHC, CRC8_I_432_1, CRC16_ARC, CRC16_IBM_3740, CRC16_XMODEM, CRC16_KERMIT, CRC16_MODBUS,
    CRC16_IBM_SDLC, CRC16_USB, CRC16_GENIBUS, CRC16_MAXIM_DOW, CRC16_DNP, CRC16_MCRF4XX, CRC16_SPI_FUJITSU,
    CRC16_UMTS, CRC24_OPENPGP, CRC32_ISO_HDLC, CRC32_ISCSI, CRC32_BZIP2, CRC32_MPEG2, CRC32_CKSUM, CRC32_JAMCRC,
    CRC32_AIXM, CRC32_AUTOSAR, CRC64_ECMA_182, CRC64_XZ, CRC64_GO_ISO, CRC64_WE, CRC64_NVME, CRC3_GSM, CRC5_USB,
    CRC7_MMC, CRC12_UMTS];
end;

function Mask(AWidth: Integer): UInt64;
begin
  Result := (((UInt64(1) shl (AWidth - 1)) - 1) shl 1) or 1;
end;

function Reflect(AValue: UInt64; ABits: Integer): UInt64;
begin
  Result := 0;
  for var I := 0 to ABits - 1 do
  begin
    if (AValue and (UInt64(1) shl I)) <> 0 then
    begin
      Result := Result or (UInt64(1) shl (ABits - 1 - I));
    end;
  end;
end;

// 카탈로그 정의 그대로의 비트 단위 CRC — 엔진과 무관한 기준.
function ReferenceCrc(const AParams: TCrcModel; AData: PByte; ALen: Integer): UInt64;
begin
  var LTop := UInt64(1) shl (AParams.Width - 1);
  var LMask := Mask(AParams.Width);
  var LReg := AParams.Init and LMask;
  for var I := 0 to ALen - 1 do
  begin
    var LByte := AData[I];
    if AParams.RefIn then
    begin
      LByte := Byte(Reflect(LByte, 8));
    end;

    for var LBit := 7 downto 0 do
    begin
      var LIn := ((LByte shr LBit) and 1) <> 0;
      var LOut := (LReg and LTop) <> 0;
      LReg := (LReg shl 1) and LMask;
      if LIn xor LOut then
      begin
        LReg := LReg xor (AParams.Poly and LMask);
      end;
    end;
  end;

  if AParams.RefOut then
  begin
    LReg := Reflect(LReg, AParams.Width);
  end;

  Result := (LReg xor AParams.XorOut) and LMask;
end;

function RandomBytes(ALen: Integer): TBytes;
begin
  SetLength(Result, ALen);
  for var I := 0 to ALen - 1 do
  begin
    Result[I] := Random(256);
  end;
end;

{ TCrcTests }

procedure TCrcTests.TearDown;
begin
  HashCrcPreferPclmul(False);
  HashSetSimdEnabled(True);
end;

procedure TCrcTests.CheckAllParams(const ATag: string);
begin
  for var LParams in AllParams do
  begin
    var LValue := TCrcEngine.Compute(LParams, CHECK_INPUT[1], Length(CHECK_INPUT));
    Expect.AreEqual(LParams.Check, LValue, Format('%s 폭 %d 다항식 %x', [ATag, LParams.Width, LParams.Poly]));
  end;
end;

procedure TCrcTests.CatalogCheckValues_Scalar;
begin
  HashSetSimdEnabled(False);
  CheckAllParams('스칼라');
end;

procedure TCrcTests.CatalogCheckValues_Simd;
begin
  CheckAllParams('SIMD');
end;

procedure TCrcTests.CatalogCheckValues_Pclmul;
begin
  HashCrcPreferPclmul(True);
  CheckAllParams('PCLMUL');
end;

procedure TCrcTests.NarrowWidths_CheckValues;
begin
  Expect.AreEqual(UInt64($4), TCrcEngine.Compute(CRC3_GSM, CHECK_INPUT[1], 9));
  Expect.AreEqual(UInt64($19), TCrcEngine.Compute(CRC5_USB, CHECK_INPUT[1], 9));
  Expect.AreEqual(UInt64($75), TCrcEngine.Compute(CRC7_MMC, CHECK_INPUT[1], 9));
end;

procedure TCrcTests.RefInDiffersFromRefOut_Crc12Umts;
begin
  Expect.AreEqual(UInt64($DAF), TCrcEngine.Compute(CRC12_UMTS, CHECK_INPUT[1], 9));
end;

procedure TCrcTests.CompareWithReference(const AParams: TCrcModel; const ATag: string);
begin
  var LData := RandomBytes(3000);
  for var LRound := 1 to 40 do
  begin
    var LOffset := Random(32);
    var LLen := Random(Length(LData) - LOffset);
    Expect.AreEqual(ReferenceCrc(AParams, @LData[LOffset], LLen), TCrcEngine.Compute(AParams, LData[LOffset], LLen),
      Format('%s 폭 %d 다항식 %x 길이 %d', [ATag, AParams.Width, AParams.Poly, LLen]));
  end;
end;

procedure TCrcTests.RandomInput_MatchesBitwiseReference_AllPaths;
begin
  RandSeed := 1201;
  for var LParams in AllParams do
  begin
    HashSetSimdEnabled(False);
    CompareWithReference(LParams, '스칼라');
    HashSetSimdEnabled(True);
    CompareWithReference(LParams, 'SIMD');
    HashCrcPreferPclmul(True);
    CompareWithReference(LParams, 'PCLMUL');
    HashCrcPreferPclmul(False);
  end;
end;

procedure TCrcTests.Crc32_MatchesZlib_WithChaining;
begin
  RandSeed := 77;
  var LData := RandomBytes(20000);
  for var LRound := 1 to 500 do
  begin
    var LOffset := Random(64);
    var LLen := Random(Length(LData) - LOffset);
    var LSplit := Random(LLen + 1);
    var LExpected := System.ZLib.crc32(0, @LData[LOffset], LLen);
    var LChained := HashCrc32(LData[LOffset], LSplit, 0);
    LChained := HashCrc32(LData[LOffset + LSplit], LLen - LSplit, LChained);
    Expect.AreEqual(Cardinal(LExpected), HashCrc32(LData[LOffset], LLen), Format('길이 %d', [LLen]));
    Expect.AreEqual(Cardinal(LExpected), LChained, Format('이어 계산 길이 %d 분할 %d', [LLen, LSplit]));
  end;
end;

procedure TCrcTests.Crc32_KnownVector;
const
  FOX: AnsiString = 'The quick brown fox jumps over the lazy dog';
begin
  Expect.AreEqual(Cardinal($414FA339), HashCrc32(FOX[1], Length(FOX)));
  Expect.AreEqual(Cardinal($CBF43926), HashCrc32(CHECK_INPUT[1], 9));
end;

procedure TCrcTests.Crc32C_KnownVectors;
var
  LZeros: array[0..31] of Byte;
  LOnes: array[0..31] of Byte;
  LInc: array[0..31] of Byte;
begin
  // RFC 3720 B.4 의 CRC-32C 예(32바이트 0·FF·0..31).
  FillChar(LZeros, SizeOf(LZeros), 0);
  FillChar(LOnes, SizeOf(LOnes), $FF);
  for var I := 0 to 31 do
  begin
    LInc[I] := I;
  end;

  Expect.AreEqual(Cardinal($8A9136AA), HashCrc32C(LZeros, 32));
  Expect.AreEqual(Cardinal($62A8AB43), HashCrc32C(LOnes, 32));
  Expect.AreEqual(Cardinal($46DD794E), HashCrc32C(LInc, 32));
  Expect.AreEqual(Cardinal($E3069283), HashCrc32C(CHECK_INPUT[1], 9));
end;

procedure TCrcTests.FixedFunctions_MatchGenericEngine;
begin
  RandSeed := 5;
  var LData := RandomBytes(5000);
  for var LRound := 1 to 200 do
  begin
    var LLen := Random(Length(LData));
    var LSplit := Random(LLen + 1);
    Expect.AreEqual(UInt64(TCrcEngine.Compute(CRC32_ISCSI, LData[0], LLen)), UInt64(HashCrc32C(LData[0], LLen)));
    Expect.AreEqual(TCrcEngine.Compute(CRC64_XZ, LData[0], LLen), HashCrc64Xz(LData[0], LLen));
    Expect.AreEqual(TCrcEngine.Compute(CRC64_ECMA_182, LData[0], LLen), HashCrc64Ecma(LData[0], LLen));
    Expect.AreEqual(HashCrc64Xz(LData[0], LLen), HashCrc64Xz(LData[LSplit], LLen - LSplit, HashCrc64Xz(LData[0], LSplit)));
    Expect.AreEqual(HashCrc64Ecma(LData[0], LLen),
      HashCrc64Ecma(LData[LSplit], LLen - LSplit, HashCrc64Ecma(LData[0], LSplit)));
  end;
end;

procedure TCrcTests.ChunkedUpdate_EqualsOneShot;
begin
  RandSeed := 31;
  var LData := RandomBytes(10000);
  for var LParams in AllParams do
  begin
    var LExpected := TCrcEngine.Compute(LParams, LData[0], Length(LData));
    var LCrc: TCrcEngine;
    LCrc.Init(LParams);
    var LPos := 0;
    while LPos < Length(LData) do
    begin
      var LPiece := Random(300);
      if LPos + LPiece > Length(LData) then
      begin
        LPiece := Length(LData) - LPos;
      end;

      LCrc.Update(LData[LPos], LPiece);
      Inc(LPos, LPiece);
    end;

    Expect.AreEqual(LExpected, LCrc.Final, Format('폭 %d 다항식 %x', [LParams.Width, LParams.Poly]));
  end;
end;

procedure TCrcTests.LongUnalignedInput_SimdEqualsScalar;
begin
  RandSeed := 9;
  // 접기 커널의 fold-by-8(128바이트)·256비트 경로와 꼬리가 모두 도는 크기, 시작은 정렬을 어긋낸다.
  var LData := RandomBytes(3 * 1024 * 1024 + 77);
  for var LParams in [CRC16_IBM_3740, CRC16_ARC, CRC24_OPENPGP, CRC32_ISO_HDLC, CRC32_BZIP2, CRC64_ECMA_182, CRC64_XZ] do
  begin
    var LLen := Length(LData) - 3;
    HashSetSimdEnabled(False);
    var LScalar := TCrcEngine.Compute(LParams, LData[3], LLen);
    HashSetSimdEnabled(True);
    var LSimd := TCrcEngine.Compute(LParams, LData[3], LLen);
    HashCrcPreferPclmul(True);
    var LPclmul := TCrcEngine.Compute(LParams, LData[3], LLen);
    HashCrcPreferPclmul(False);
    Expect.AreEqual(LScalar, LSimd, Format('SIMD 폭 %d 다항식 %x', [LParams.Width, LParams.Poly]));
    Expect.AreEqual(LScalar, LPclmul, Format('PCLMUL 폭 %d 다항식 %x', [LParams.Width, LParams.Poly]));
  end;

  Expect.AreEqual(Cardinal(System.ZLib.crc32(0, @LData[1], Length(LData) - 1)), HashCrc32(LData[1], Length(LData) - 1));
end;

procedure TCrcTests.EmptyInput_ReturnsInit;
var
  LDummy: Byte;
begin
  LDummy := 0;
  Expect.AreEqual(Cardinal(0), HashCrc32(LDummy, 0));
  Expect.AreEqual(Cardinal($1234), HashCrc32C(LDummy, 0, $1234));
  // 빈 입력의 CRC 는 init 을 그대로 처리한 값 — CRC-16/IBM-3740 은 init FFFF, xorout 0.
  Expect.AreEqual(UInt64($FFFF), TCrcEngine.Compute(CRC16_IBM_3740, LDummy, 0));
end;

procedure TCrcTests.WidthOutOfRange_Raises;
begin
  var LParams := CRC16_ARC;
  LParams.Width := 2;
  Expect.WillRaise(
    procedure
    var
      LCrc: TCrcEngine;
    begin
      LCrc.Init(LParams);
    end, ERangeError);
end;

procedure TCrcTests.Catalog_EveryNameResolvesAndMatchesCheck;
begin
  for var LName in HashCrcCatalog do
  begin
    var LModel: TCrcModel;
    Expect.IsTrue(HashCrcModelByName(LowerCase(LName), LModel), LName);
    Expect.AreEqual(LModel.Check, TCrcEngine.Compute(LModel, CHECK_INPUT[1], 9), LName);
    Expect.AreEqual(LModel.Check, ReferenceCrc(LModel, @CHECK_INPUT[1], 9), '참조 ' + LName);
  end;
end;

procedure TCrcTests.Catalog_ContainsSerialNames;
const
  // SCSerial.Crc 의 카탈로그가 쓰는 이름 — 그 유닛을 이 엔진 위에 얹으려면 모두 찾아져야 한다.
  SERIAL_NAMES: array[0..18] of string = ('CRC-8/SMBUS', 'CRC-8/MAXIM-DOW', 'CRC-8/I-CODE', 'CRC-8/ROHC', 'CRC-8/CCITT',
    'CRC-16/ARC', 'CRC-16/MODBUS', 'CRC-16/XMODEM', 'CRC-16/CCITT-FALSE', 'CRC-16/KERMIT', 'CRC-16/X-25',
    'CRC-16/USB', 'CRC-16/MCRF4XX', 'CRC-32/ISO-HDLC', 'CRC-32/ISCSI', 'CRC-32/BZIP2', 'CRC-32/MPEG-2',
    'CRC-32/POSIX', 'CRC-32/JAMCRC');
begin
  for var LName in SERIAL_NAMES do
  begin
    var LModel: TCrcModel;
    Expect.IsTrue(HashCrcModelByName(LName, LModel), LName);
  end;
end;

procedure TCrcTests.ModelByName_UnknownReturnsFalse;
begin
  var LModel: TCrcModel;
  Expect.IsFalse(HashCrcModelByName('CRC-99/NONE', LModel));
  Expect.AreEqual(0, LModel.Width);
end;

{ TAdler32Tests }

procedure TAdler32Tests.TearDown;
begin
  HashSetSimdEnabled(True);
end;

procedure TAdler32Tests.KnownVectors;
const
  WIKI: AnsiString = 'Wikipedia';
var
  LDummy: Byte;
begin
  LDummy := 0;
  Expect.AreEqual(Cardinal($11E60398), HashAdler32(WIKI[1], Length(WIKI)));
  Expect.AreEqual(Cardinal($091E01DE), HashAdler32(CHECK_INPUT[1], 9));
  Expect.AreEqual(Cardinal(1), HashAdler32(LDummy, 0));
end;

procedure TAdler32Tests.MatchesZlib_RandomAndChained;
begin
  RandSeed := 404;
  var LData := RandomBytes(40000);
  for var LRound := 1 to 500 do
  begin
    var LOffset := Random(64);
    var LLen := Random(Length(LData) - LOffset);
    var LSplit := Random(LLen + 1);
    var LExpected := Cardinal(System.ZLib.adler32(1, @LData[LOffset], LLen));
    Expect.AreEqual(LExpected, HashAdler32(LData[LOffset], LLen), Format('길이 %d', [LLen]));
    Expect.AreEqual(LExpected, HashAdler32(LData[LOffset + LSplit], LLen - LSplit, HashAdler32(LData[LOffset], LSplit)),
      Format('이어 계산 길이 %d 분할 %d', [LLen, LSplit]));
  end;
end;

procedure TAdler32Tests.LongInput_SimdEqualsScalar;
begin
  RandSeed := 12;
  // 0xFF 만 이어지면 합이 가장 빨리 커진다 — mod 를 미루는 상한(NMAX)이 맞는지 본다.
  var LData: TBytes;
  SetLength(LData, 2 * 1024 * 1024 + 5);
  FillChar(LData[0], Length(LData), $FF);
  HashSetSimdEnabled(False);
  var LScalar := HashAdler32(LData[1], Length(LData) - 1);
  HashSetSimdEnabled(True);
  Expect.AreEqual(LScalar, HashAdler32(LData[1], Length(LData) - 1));
  Expect.AreEqual(Cardinal(System.ZLib.adler32(1, @LData[1], Length(LData) - 1)), LScalar);

  LData := RandomBytes(5 * 1024 * 1024 + 3);
  HashSetSimdEnabled(False);
  LScalar := HashAdler32(LData[3], Length(LData) - 3);
  HashSetSimdEnabled(True);
  Expect.AreEqual(LScalar, HashAdler32(LData[3], Length(LData) - 3));
end;

procedure RunTests;
begin
  var LCrcTests := TCrcTests.Create;
  try
    RunTest('TCrcTests.CatalogCheckValues_Scalar',
      procedure begin LCrcTests.CatalogCheckValues_Scalar; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.CatalogCheckValues_Simd',
      procedure begin LCrcTests.CatalogCheckValues_Simd; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.CatalogCheckValues_Pclmul',
      procedure begin LCrcTests.CatalogCheckValues_Pclmul; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.NarrowWidths_CheckValues',
      procedure begin LCrcTests.NarrowWidths_CheckValues; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.RefInDiffersFromRefOut_Crc12Umts',
      procedure begin LCrcTests.RefInDiffersFromRefOut_Crc12Umts; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.RandomInput_MatchesBitwiseReference_AllPaths',
      procedure begin LCrcTests.RandomInput_MatchesBitwiseReference_AllPaths; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.Crc32_MatchesZlib_WithChaining',
      procedure begin LCrcTests.Crc32_MatchesZlib_WithChaining; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.Crc32_KnownVector',
      procedure begin LCrcTests.Crc32_KnownVector; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.Crc32C_KnownVectors',
      procedure begin LCrcTests.Crc32C_KnownVectors; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.FixedFunctions_MatchGenericEngine',
      procedure begin LCrcTests.FixedFunctions_MatchGenericEngine; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.ChunkedUpdate_EqualsOneShot',
      procedure begin LCrcTests.ChunkedUpdate_EqualsOneShot; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.LongUnalignedInput_SimdEqualsScalar',
      procedure begin LCrcTests.LongUnalignedInput_SimdEqualsScalar; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.EmptyInput_ReturnsInit',
      procedure begin LCrcTests.EmptyInput_ReturnsInit; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.WidthOutOfRange_Raises',
      procedure begin LCrcTests.WidthOutOfRange_Raises; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.Catalog_EveryNameResolvesAndMatchesCheck',
      procedure begin LCrcTests.Catalog_EveryNameResolvesAndMatchesCheck; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.Catalog_ContainsSerialNames',
      procedure begin LCrcTests.Catalog_ContainsSerialNames; end,
      procedure begin LCrcTests.TearDown; end);
    RunTest('TCrcTests.ModelByName_UnknownReturnsFalse',
      procedure begin LCrcTests.ModelByName_UnknownReturnsFalse; end,
      procedure begin LCrcTests.TearDown; end);
  finally
    LCrcTests.Free;
  end;

  var LAdler32Tests := TAdler32Tests.Create;
  try
    RunTest('TAdler32Tests.KnownVectors',
      procedure begin LAdler32Tests.KnownVectors; end,
      procedure begin LAdler32Tests.TearDown; end);
    RunTest('TAdler32Tests.MatchesZlib_RandomAndChained',
      procedure begin LAdler32Tests.MatchesZlib_RandomAndChained; end,
      procedure begin LAdler32Tests.TearDown; end);
    RunTest('TAdler32Tests.LongInput_SimdEqualsScalar',
      procedure begin LAdler32Tests.LongInput_SimdEqualsScalar; end,
      procedure begin LAdler32Tests.TearDown; end);
  finally
    LAdler32Tests.Free;
  end;
end;

end.
