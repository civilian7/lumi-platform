unit TestHash.NonCrypto;

{ 비암호 해시(xxHash·FNV-1a·MurmurHash3·SipHash-2-4·lookup3) — 공식 벡터, 스트리밍 조각 분할, SIMD 켬/끔, 기존 System.HashExt·RTL 대조. }

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  TNonCryptoHashTests = class
  public
    procedure XXH32_SanityVectors;
    procedure XXH64_SanityVectors;
    procedure XXH3_SanityVectors;
    procedure XXH3_SanityVectors_Scalar;
    procedure XXH_Streaming_RandomChunks_MatchOneShot;
    procedure XXH3_SimdOnOff_Same;
    procedure XXH64_MatchesSCHash;
    procedure Fnv1a_OfficialValues;
    procedure Fnv1a_MatchesRtlAndSCHash;
    procedure Fnv1a_ChainedInit_EqualsConcatenation;
    procedure Murmur3_SMHasherVerification;
    procedure Murmur3_32_KnownValues;
    procedure SipHash24_ReferenceVectors;
    procedure Jenkins3_MatchesRtlBobJenkins;
    procedure Jenkins3_StringOverload_IsUtf16Bytes;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Hash,
  System.HashExt,
  System.Hash.Base,
  System.Hash.NonCrypto.XXHash,
  System.Hash.NonCrypto.FNV,
  System.Hash.NonCrypto.Murmur,
  System.Hash.NonCrypto.SipHash,
  System.Hash.NonCrypto.Jenkins;
{$ENDREGION}

{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}

type
  TV32 = record
    Len: Integer;
    Seed: UInt32;
    Hash: UInt32;
  end;

  TV64 = record
    Len: Integer;
    Seed: UInt64;
    Hash: UInt64;
  end;

const
  // xxHash tests/sanity_test_vectors.h XSUM_XXH32_testdata 중 길이 갈래 경계(82개)
  XXH32_VECTORS: array[0..81] of TV32 = (
    (Len: 0; Seed: $00000000; Hash: $02CC5D05),
    (Len: 0; Seed: $9E3779B1; Hash: $36B78AE7),
    (Len: 1; Seed: $00000000; Hash: $CF65B03E),
    (Len: 1; Seed: $9E3779B1; Hash: $B4545AA4),
    (Len: 2; Seed: $00000000; Hash: $1151BEE4),
    (Len: 2; Seed: $9E3779B1; Hash: $1EDB879A),
    (Len: 3; Seed: $00000000; Hash: $C23884F5),
    (Len: 3; Seed: $9E3779B1; Hash: $1A269947),
    (Len: 4; Seed: $00000000; Hash: $A9DE7CE9),
    (Len: 4; Seed: $9E3779B1; Hash: $2BAAFE83),
    (Len: 5; Seed: $00000000; Hash: $EB1734BB),
    (Len: 5; Seed: $9E3779B1; Hash: $5874DAB0),
    (Len: 7; Seed: $00000000; Hash: $5E1056CD),
    (Len: 7; Seed: $9E3779B1; Hash: $3ED9D3FC),
    (Len: 8; Seed: $00000000; Hash: $A3F6F44B),
    (Len: 8; Seed: $9E3779B1; Hash: $C2A8E239),
    (Len: 9; Seed: $00000000; Hash: $FFB82A24),
    (Len: 9; Seed: $9E3779B1; Hash: $D35632C6),
    (Len: 12; Seed: $00000000; Hash: $E89B5F9B),
    (Len: 12; Seed: $9E3779B1; Hash: $05A6C4B5),
    (Len: 15; Seed: $00000000; Hash: $6B859E14),
    (Len: 15; Seed: $9E3779B1; Hash: $AD53090D),
    (Len: 16; Seed: $00000000; Hash: $93BA3759),
    (Len: 16; Seed: $9E3779B1; Hash: $A94FC1E1),
    (Len: 17; Seed: $00000000; Hash: $89FDC23E),
    (Len: 17; Seed: $9E3779B1; Hash: $C9910739),
    (Len: 31; Seed: $00000000; Hash: $5F40E562),
    (Len: 31; Seed: $9E3779B1; Hash: $5C0C3350),
    (Len: 32; Seed: $00000000; Hash: $D89829EC),
    (Len: 32; Seed: $9E3779B1; Hash: $A5C44467),
    (Len: 33; Seed: $00000000; Hash: $31A427E5),
    (Len: 33; Seed: $9E3779B1; Hash: $0DE5B1F9),
    (Len: 63; Seed: $00000000; Hash: $F1D48FDB),
    (Len: 63; Seed: $9E3779B1; Hash: $956B3D77),
    (Len: 64; Seed: $00000000; Hash: $02E95DBB),
    (Len: 64; Seed: $9E3779B1; Hash: $CF82F830),
    (Len: 65; Seed: $00000000; Hash: $16992B3D),
    (Len: 65; Seed: $9E3779B1; Hash: $428EEC5F),
    (Len: 96; Seed: $00000000; Hash: $4CCF41E0),
    (Len: 96; Seed: $9E3779B1; Hash: $CFA0AAEC),
    (Len: 97; Seed: $00000000; Hash: $914082D0),
    (Len: 97; Seed: $9E3779B1; Hash: $9FCA3CB0),
    (Len: 127; Seed: $00000000; Hash: $1E49F7FC),
    (Len: 127; Seed: $9E3779B1; Hash: $C926CE8F),
    (Len: 128; Seed: $00000000; Hash: $0FD07B71),
    (Len: 128; Seed: $9E3779B1; Hash: $3BD1140E),
    (Len: 129; Seed: $00000000; Hash: $68C9EC37),
    (Len: 129; Seed: $9E3779B1; Hash: $2A9476A5),
    (Len: 200; Seed: $00000000; Hash: $21B47598),
    (Len: 200; Seed: $9E3779B1; Hash: $A2CD69ED),
    (Len: 239; Seed: $00000000; Hash: $7B84D789),
    (Len: 239; Seed: $9E3779B1; Hash: $6B6ACD8D),
    (Len: 240; Seed: $00000000; Hash: $FA6B6557),
    (Len: 240; Seed: $9E3779B1; Hash: $55DF41D9),
    (Len: 241; Seed: $00000000; Hash: $E5F7C54D),
    (Len: 241; Seed: $9E3779B1; Hash: $13B52081),
    (Len: 255; Seed: $00000000; Hash: $E048E445),
    (Len: 255; Seed: $9E3779B1; Hash: $9A92B749),
    (Len: 256; Seed: $00000000; Hash: $520CB910),
    (Len: 256; Seed: $9E3779B1; Hash: $734E8A8D),
    (Len: 257; Seed: $00000000; Hash: $9566588E),
    (Len: 257; Seed: $9E3779B1; Hash: $4A06AC3F),
    (Len: 511; Seed: $00000000; Hash: $C79D6F2E),
    (Len: 511; Seed: $9E3779B1; Hash: $4486B549),
    (Len: 512; Seed: $00000000; Hash: $D485C30A),
    (Len: 512; Seed: $9E3779B1; Hash: $6CCF94A9),
    (Len: 1023; Seed: $00000000; Hash: $57AA590F),
    (Len: 1023; Seed: $9E3779B1; Hash: $40CF6B0A),
    (Len: 1024; Seed: $00000000; Hash: $C08E0A35),
    (Len: 1024; Seed: $9E3779B1; Hash: $1D62EA25),
    (Len: 1025; Seed: $00000000; Hash: $75B3B8A1),
    (Len: 1025; Seed: $9E3779B1; Hash: $E3FB365A),
    (Len: 2048; Seed: $00000000; Hash: $7C535464),
    (Len: 2048; Seed: $9E3779B1; Hash: $89688D5E),
    (Len: 2367; Seed: $00000000; Hash: $4C8A9773),
    (Len: 2367; Seed: $9E3779B1; Hash: $6D5366F6),
    (Len: 4096; Seed: $00000000; Hash: $20FC444F),
    (Len: 4096; Seed: $9E3779B1; Hash: $102AD417),
    (Len: 4159; Seed: $00000000; Hash: $58A67826),
    (Len: 4159; Seed: $9E3779B1; Hash: $1C86EDD0),
    (Len: 4160; Seed: $00000000; Hash: $DB0D9141),
    (Len: 4160; Seed: $9E3779B1; Hash: $CCA10DF5));

  // xxHash tests/sanity_test_vectors.h XSUM_XXH64_testdata 중 길이 갈래 경계(82개)
  XXH64_VECTORS: array[0..81] of TV64 = (
    (Len: 0; Seed: $0000000000000000; Hash: $EF46DB3751D8E999),
    (Len: 0; Seed: $000000009E3779B1; Hash: $AC75FDA2929B17EF),
    (Len: 1; Seed: $0000000000000000; Hash: $E934A84ADB052768),
    (Len: 1; Seed: $000000009E3779B1; Hash: $5014607643A9B4C3),
    (Len: 2; Seed: $0000000000000000; Hash: $5D48CD60A77E23FF),
    (Len: 2; Seed: $000000009E3779B1; Hash: $9E93152232D54A39),
    (Len: 3; Seed: $0000000000000000; Hash: $FF7E1959CB50794A),
    (Len: 3; Seed: $000000009E3779B1; Hash: $AA8584E83660F7D1),
    (Len: 4; Seed: $0000000000000000; Hash: $9136A0DCA57457EE),
    (Len: 4; Seed: $000000009E3779B1; Hash: $CAAB286BD8E9FDB5),
    (Len: 5; Seed: $0000000000000000; Hash: $9B046FB1397F09A5),
    (Len: 5; Seed: $000000009E3779B1; Hash: $2AF5249930F984EC),
    (Len: 7; Seed: $0000000000000000; Hash: $6C83909A9F01ED25),
    (Len: 7; Seed: $000000009E3779B1; Hash: $F98D03B1AD6F9293),
    (Len: 8; Seed: $0000000000000000; Hash: $CDBCF538E71D1348),
    (Len: 8; Seed: $000000009E3779B1; Hash: $FE0C047A5353CDAC),
    (Len: 9; Seed: $0000000000000000; Hash: $554B1AE991EDA6B6),
    (Len: 9; Seed: $000000009E3779B1; Hash: $7908265248F6D73F),
    (Len: 12; Seed: $0000000000000000; Hash: $0723BF50086EAD9A),
    (Len: 12; Seed: $000000009E3779B1; Hash: $8252819F4E506951),
    (Len: 15; Seed: $0000000000000000; Hash: $180719316D622D84),
    (Len: 15; Seed: $000000009E3779B1; Hash: $D61105C20E91F99F),
    (Len: 16; Seed: $0000000000000000; Hash: $98C90B57FDFCB55C),
    (Len: 16; Seed: $000000009E3779B1; Hash: $C900AD2D536B607E),
    (Len: 17; Seed: $0000000000000000; Hash: $0D39A2D051A30C2C),
    (Len: 17; Seed: $000000009E3779B1; Hash: $495CD68A647C7A22),
    (Len: 31; Seed: $0000000000000000; Hash: $299B39A290E6D783),
    (Len: 31; Seed: $000000009E3779B1; Hash: $DA673D5FEB5C1D79),
    (Len: 32; Seed: $0000000000000000; Hash: $18B216492BB44B70),
    (Len: 32; Seed: $000000009E3779B1; Hash: $B3F33BDF93ADE409),
    (Len: 33; Seed: $0000000000000000; Hash: $55C8DC3E578F5B59),
    (Len: 33; Seed: $000000009E3779B1; Hash: $E92C292F64BC3071),
    (Len: 63; Seed: $0000000000000000; Hash: $A9EFBE0FA0F3F4E7),
    (Len: 63; Seed: $000000009E3779B1; Hash: $6C911FADB05B6FC2),
    (Len: 64; Seed: $0000000000000000; Hash: $EF558F8ACAC2B5CD),
    (Len: 64; Seed: $000000009E3779B1; Hash: $B5EEBA99264CC44F),
    (Len: 65; Seed: $0000000000000000; Hash: $DE0F20DC2631AF7A),
    (Len: 65; Seed: $000000009E3779B1; Hash: $D3F6FF3941E310CA),
    (Len: 96; Seed: $0000000000000000; Hash: $105064E743EDD1D9),
    (Len: 96; Seed: $000000009E3779B1; Hash: $8FF0B4ABEE6F03CC),
    (Len: 97; Seed: $0000000000000000; Hash: $097B16E4E9B0A2E3),
    (Len: 97; Seed: $000000009E3779B1; Hash: $9704E5147FDCC4F4),
    (Len: 127; Seed: $0000000000000000; Hash: $3C7A21119AA662B0),
    (Len: 127; Seed: $000000009E3779B1; Hash: $B0D6DC189C06CEED),
    (Len: 128; Seed: $0000000000000000; Hash: $90CA021457D96DC5),
    (Len: 128; Seed: $000000009E3779B1; Hash: $ED9340A202BCD1CF),
    (Len: 129; Seed: $0000000000000000; Hash: $41C280132D697ABA),
    (Len: 129; Seed: $000000009E3779B1; Hash: $1668B87489935FF5),
    (Len: 200; Seed: $0000000000000000; Hash: $4D863378A2052D65),
    (Len: 200; Seed: $000000009E3779B1; Hash: $254AF7CA5C98A77E),
    (Len: 239; Seed: $0000000000000000; Hash: $B93713464372DA03),
    (Len: 239; Seed: $000000009E3779B1; Hash: $4BFC609CBFAEED9B),
    (Len: 240; Seed: $0000000000000000; Hash: $B81838D483BAEE53),
    (Len: 240; Seed: $000000009E3779B1; Hash: $A4B3F965B6FE67F8),
    (Len: 241; Seed: $0000000000000000; Hash: $95D76C8B4D8FC4D6),
    (Len: 241; Seed: $000000009E3779B1; Hash: $19D5AD5F4BD6CB9F),
    (Len: 255; Seed: $0000000000000000; Hash: $A80F35BB0DC8E3A7),
    (Len: 255; Seed: $000000009E3779B1; Hash: $8E7A59762640754F),
    (Len: 256; Seed: $0000000000000000; Hash: $5E3F5BF94D574981),
    (Len: 256; Seed: $000000009E3779B1; Hash: $34733CBD9CC1B0D5),
    (Len: 257; Seed: $0000000000000000; Hash: $D36CF327DCF12221),
    (Len: 257; Seed: $000000009E3779B1; Hash: $0E59955420F8807B),
    (Len: 511; Seed: $0000000000000000; Hash: $C049A218675DC378),
    (Len: 511; Seed: $000000009E3779B1; Hash: $127FF202F0810F95),
    (Len: 512; Seed: $0000000000000000; Hash: $4358D2FDD62B58A7),
    (Len: 512; Seed: $000000009E3779B1; Hash: $0DED69C4804C47BA),
    (Len: 1023; Seed: $0000000000000000; Hash: $AAC72718B7620924),
    (Len: 1023; Seed: $000000009E3779B1; Hash: $E0935AF8C59B7E98),
    (Len: 1024; Seed: $0000000000000000; Hash: $4775BF7CACE4D177),
    (Len: 1024; Seed: $000000009E3779B1; Hash: $238CF9296898B465),
    (Len: 1025; Seed: $0000000000000000; Hash: $847FA6006D7C2AC0),
    (Len: 1025; Seed: $000000009E3779B1; Hash: $B2A65F21FB8D0F5E),
    (Len: 2048; Seed: $0000000000000000; Hash: $5940F2752BC04387),
    (Len: 2048; Seed: $000000009E3779B1; Hash: $AA26F33C2898013B),
    (Len: 2367; Seed: $0000000000000000; Hash: $A82418DDEC0EA581),
    (Len: 2367; Seed: $000000009E3779B1; Hash: $A36A93C18052673A),
    (Len: 4096; Seed: $0000000000000000; Hash: $AB77F4AF85F4E70B),
    (Len: 4096; Seed: $000000009E3779B1; Hash: $CB8B60CBA513125D),
    (Len: 4159; Seed: $0000000000000000; Hash: $B291C2E614CF5684),
    (Len: 4159; Seed: $000000009E3779B1; Hash: $3A9BF57DFF788781),
    (Len: 4160; Seed: $0000000000000000; Hash: $EEE6A4E2AC952A5E),
    (Len: 4160; Seed: $000000009E3779B1; Hash: $A4CB59E19D6A35F9));

  // xxHash tests/sanity_test_vectors.h XSUM_XXH3_testdata 중 길이 갈래 경계(82개)
  XXH3_VECTORS: array[0..81] of TV64 = (
    (Len: 0; Seed: $0000000000000000; Hash: $2D06800538D394C2),
    (Len: 0; Seed: $9E3779B185EBCA8D; Hash: $A8A6B918B2F0364A),
    (Len: 1; Seed: $0000000000000000; Hash: $C44BDFF4074EECDB),
    (Len: 1; Seed: $9E3779B185EBCA8D; Hash: $032BE332DD766EF8),
    (Len: 2; Seed: $0000000000000000; Hash: $7A9978044CB8A8BB),
    (Len: 2; Seed: $9E3779B185EBCA8D; Hash: $764B35C90519AD88),
    (Len: 3; Seed: $0000000000000000; Hash: $54247382A8D6B94D),
    (Len: 3; Seed: $9E3779B185EBCA8D; Hash: $634B8990B4976373),
    (Len: 4; Seed: $0000000000000000; Hash: $E5DC74BC51848A51),
    (Len: 4; Seed: $9E3779B185EBCA8D; Hash: $AA2E7ECCB0C8F747),
    (Len: 5; Seed: $0000000000000000; Hash: $E4243F00720306BB),
    (Len: 5; Seed: $9E3779B185EBCA8D; Hash: $5A67C87E50ED80ED),
    (Len: 7; Seed: $0000000000000000; Hash: $9941E0007F555E50),
    (Len: 7; Seed: $9E3779B185EBCA8D; Hash: $75BDAB43463F0151),
    (Len: 8; Seed: $0000000000000000; Hash: $24CCC9ACAA9F65E4),
    (Len: 8; Seed: $9E3779B185EBCA8D; Hash: $8F973410999B8F6B),
    (Len: 9; Seed: $0000000000000000; Hash: $14D5001C15DD3F2B),
    (Len: 9; Seed: $9E3779B185EBCA8D; Hash: $B3AE7333D9013F60),
    (Len: 12; Seed: $0000000000000000; Hash: $A713DAF0DFBB77E7),
    (Len: 12; Seed: $9E3779B185EBCA8D; Hash: $E7303E1B2336DE0E),
    (Len: 15; Seed: $0000000000000000; Hash: $45556D4D6E1798BC),
    (Len: 15; Seed: $9E3779B185EBCA8D; Hash: $710DD5318F6F16D5),
    (Len: 16; Seed: $0000000000000000; Hash: $981B17D36C7498C9),
    (Len: 16; Seed: $9E3779B185EBCA8D; Hash: $663F29333B4DB6B1),
    (Len: 17; Seed: $0000000000000000; Hash: $796F5ACD3A60F862),
    (Len: 17; Seed: $9E3779B185EBCA8D; Hash: $F3EC5067F4306DB3),
    (Len: 31; Seed: $0000000000000000; Hash: $5D516692CA764C50),
    (Len: 31; Seed: $9E3779B185EBCA8D; Hash: $9B37274259C549C6),
    (Len: 32; Seed: $0000000000000000; Hash: $9FEADDBDBF57EED3),
    (Len: 32; Seed: $9E3779B185EBCA8D; Hash: $2199FAB1534893D9),
    (Len: 33; Seed: $0000000000000000; Hash: $ABFB2D081B400A10),
    (Len: 33; Seed: $9E3779B185EBCA8D; Hash: $AD56348DA574BB6D),
    (Len: 63; Seed: $0000000000000000; Hash: $83D74A75F2C2577A),
    (Len: 63; Seed: $9E3779B185EBCA8D; Hash: $C3AB9C8B53960DC7),
    (Len: 64; Seed: $0000000000000000; Hash: $9CB48487720EC49D),
    (Len: 64; Seed: $9E3779B185EBCA8D; Hash: $4FE8895DB9B8C077),
    (Len: 65; Seed: $0000000000000000; Hash: $FD81AAC4BEBC3883),
    (Len: 65; Seed: $9E3779B185EBCA8D; Hash: $AD80AEEC1FC9E0A7),
    (Len: 96; Seed: $0000000000000000; Hash: $935A769A7F94776F),
    (Len: 96; Seed: $9E3779B185EBCA8D; Hash: $70CF51937E500540),
    (Len: 97; Seed: $0000000000000000; Hash: $CA4CA268FD3C3A6C),
    (Len: 97; Seed: $9E3779B185EBCA8D; Hash: $EE461D3ADD7EE6C9),
    (Len: 127; Seed: $0000000000000000; Hash: $2408ED71323D6096),
    (Len: 127; Seed: $9E3779B185EBCA8D; Hash: $41D2F0C3F483208F),
    (Len: 128; Seed: $0000000000000000; Hash: $FCFF24126754D861),
    (Len: 128; Seed: $9E3779B185EBCA8D; Hash: $73FDE75280646649),
    (Len: 129; Seed: $0000000000000000; Hash: $98F1B0A679A2CA29),
    (Len: 129; Seed: $9E3779B185EBCA8D; Hash: $21FFFDBCA099C844),
    (Len: 200; Seed: $0000000000000000; Hash: $BDDCA58935D7C038),
    (Len: 200; Seed: $9E3779B185EBCA8D; Hash: $5B899E984B88DB8D),
    (Len: 239; Seed: $0000000000000000; Hash: $16CE2B9D3B28805D),
    (Len: 239; Seed: $9E3779B185EBCA8D; Hash: $F59F5C23FCEBD3B7),
    (Len: 240; Seed: $0000000000000000; Hash: $81C3C2B67F568CCF),
    (Len: 240; Seed: $9E3779B185EBCA8D; Hash: $CC0F58C27EF3D8EE),
    (Len: 241; Seed: $0000000000000000; Hash: $C5A639ECD2030E5E),
    (Len: 241; Seed: $9E3779B185EBCA8D; Hash: $DDA9B0A161D4829A),
    (Len: 255; Seed: $0000000000000000; Hash: $E98F979F4ED8A197),
    (Len: 255; Seed: $9E3779B185EBCA8D; Hash: $2ACA7901D9538C75),
    (Len: 256; Seed: $0000000000000000; Hash: $55DE574AD89D0AC5),
    (Len: 256; Seed: $9E3779B185EBCA8D; Hash: $4D30234B7A3AA61C),
    (Len: 257; Seed: $0000000000000000; Hash: $B17FD5A8AE75BB0B),
    (Len: 257; Seed: $9E3779B185EBCA8D; Hash: $802A6FBF3CACD97C),
    (Len: 511; Seed: $0000000000000000; Hash: $8089715B163E7FC0),
    (Len: 511; Seed: $9E3779B185EBCA8D; Hash: $90EC0377BA8D6002),
    (Len: 512; Seed: $0000000000000000; Hash: $617E49599013CB6B),
    (Len: 512; Seed: $9E3779B185EBCA8D; Hash: $3CE457DE14C27708),
    (Len: 1023; Seed: $0000000000000000; Hash: $87A8F7B2F2E22496),
    (Len: 1023; Seed: $9E3779B185EBCA8D; Hash: $0F0F02DE8590E1B5),
    (Len: 1024; Seed: $0000000000000000; Hash: $DD85C9B5C1109C5C),
    (Len: 1024; Seed: $9E3779B185EBCA8D; Hash: $EF368A8A2EBABAEF),
    (Len: 1025; Seed: $0000000000000000; Hash: $D870C0FA13211C6A),
    (Len: 1025; Seed: $9E3779B185EBCA8D; Hash: $96792BCF9AF88519),
    (Len: 2048; Seed: $0000000000000000; Hash: $DD59E2C3A5F038E0),
    (Len: 2048; Seed: $9E3779B185EBCA8D; Hash: $66F81670669ABABC),
    (Len: 2367; Seed: $0000000000000000; Hash: $CB37AEB9E5D361ED),
    (Len: 2367; Seed: $9E3779B185EBCA8D; Hash: $D2DB3415B942B42A),
    (Len: 4096; Seed: $0000000000000000; Hash: $E91206429D1F48F9),
    (Len: 4096; Seed: $9E3779B185EBCA8D; Hash: $2A3BBB20A5439DCD),
    (Len: 4159; Seed: $0000000000000000; Hash: $4414D090B4A6043F),
    (Len: 4159; Seed: $9E3779B185EBCA8D; Hash: $19BC48EE50380E4D),
    (Len: 4160; Seed: $0000000000000000; Hash: $4F323B15321E94E1),
    (Len: 4160; Seed: $9E3779B185EBCA8D; Hash: $1BF6F5FAF9EECABD));

  // github.com/veorq/SipHash vectors.h vectors_sip64 - 키 00..0F, 메시지 00,01,..(길이 i)
  SIPHASH24_VECTORS: array[0..63] of UInt64 = (
    UInt64($726FDB47DD0E0E31), UInt64($74F839C593DC67FD), UInt64($0D6C8009D9A94F5A), UInt64($85676696D7FB7E2D),
    UInt64($CF2794E0277187B7), UInt64($18765564CD99A68D), UInt64($CBC9466E58FEE3CE), UInt64($AB0200F58B01D137),
    UInt64($93F5F5799A932462), UInt64($9E0082DF0BA9E4B0), UInt64($7A5DBBC594DDB9F3), UInt64($F4B32F46226BADA7),
    UInt64($751E8FBC860EE5FB), UInt64($14EA5627C0843D90), UInt64($F723CA908E7AF2EE), UInt64($A129CA6149BE45E5),
    UInt64($3F2ACC7F57C29BDB), UInt64($699AE9F52CBE4794), UInt64($4BC1B3F0968DD39C), UInt64($BB6DC91DA77961BD),
    UInt64($BED65CF21AA2EE98), UInt64($D0F2CBB02E3B67C7), UInt64($93536795E3A33E88), UInt64($A80C038CCD5CCEC8),
    UInt64($B8AD50C6F649AF94), UInt64($BCE192DE8A85B8EA), UInt64($17D835B85BBB15F3), UInt64($2F2E6163076BCFAD),
    UInt64($DE4DAAACA71DC9A5), UInt64($A6A2506687956571), UInt64($AD87A3535C49EF28), UInt64($32D892FAD841C342),
    UInt64($7127512F72F27CCE), UInt64($A7F32346F95978E3), UInt64($12E0B01ABB051238), UInt64($15E034D40FA197AE),
    UInt64($314DFFBE0815A3B4), UInt64($027990F029623981), UInt64($CADCD4E59EF40C4D), UInt64($9ABFD8766A33735C),
    UInt64($0E3EA96B5304A7D0), UInt64($AD0C42D6FC585992), UInt64($187306C89BC215A9), UInt64($D4A60ABCF3792B95),
    UInt64($F935451DE4F21DF2), UInt64($A9538F0419755787), UInt64($DB9ACDDFF56CA510), UInt64($D06C98CD5C0975EB),
    UInt64($E612A3CB9ECBA951), UInt64($C766E62CFCADAF96), UInt64($EE64435A9752FE72), UInt64($A192D576B245165A),
    UInt64($0A8787BF8ECB74B2), UInt64($81B3E73D20B49B6F), UInt64($7FA8220BA3B2ECEA), UInt64($245731C13CA42499),
    UInt64($B78DBFAF3A8D83BD), UInt64($EA1AD565322A1A0B), UInt64($60E61C23A3795013), UInt64($6606D7E446282B93),
    UInt64($6CA4ECB15C5F91E1), UInt64($9F626DA15C9625F3), UInt64($E51B38608EF25F57), UInt64($958A324CEB064572));

var
  GSanity: TBytes;

// xxHash cli/xsum_sanity_check.c 의 XSUM_fillTestBuffer — 벡터는 이 버퍼의 앞 Len 바이트에 대한 값이다.
function SanityBuffer: TBytes;
var
  LGen: UInt64;
  I: Integer;
begin
  if GSanity = nil then
  begin
    SetLength(GSanity, 4200);
    LGen := 2654435761;
    for I := 0 to High(GSanity) do
    begin
      GSanity[I] := Byte(LGen shr 56);
      LGen := LGen * UInt64(11400714785074694797);
    end;
  end;

  Result := GSanity;
end;

function RandomBytes(ALen: Integer): TBytes;
var
  I: Integer;
begin
  SetLength(Result, ALen);
  for I := 0 to ALen - 1 do
  begin
    Result[I] := Random(256);
  end;
end;

procedure TNonCryptoHashTests.XXH32_SanityVectors;
var
  LBuf: TBytes;
  V: TV32;
  LCtx: TXXH32;
begin
  LBuf := SanityBuffer;
  for V in XXH32_VECTORS do
  begin
    Expect.AreEqual(V.Hash, HashXXH32(LBuf[0], V.Len, V.Seed), Format('len=%d seed=%x', [V.Len, V.Seed]));
    LCtx.Init(V.Seed);
    LCtx.Update(LBuf[0], V.Len);
    Expect.AreEqual(V.Hash, LCtx.Final, Format('stream len=%d', [V.Len]));
  end;
end;

procedure TNonCryptoHashTests.XXH64_SanityVectors;
var
  LBuf: TBytes;
  V: TV64;
  LCtx: TXXH64;
begin
  LBuf := SanityBuffer;
  for V in XXH64_VECTORS do
  begin
    Expect.AreEqual(V.Hash, HashXXH64(LBuf[0], V.Len, V.Seed), Format('len=%d seed=%x', [V.Len, V.Seed]));
    LCtx.Init(V.Seed);
    LCtx.Update(LBuf[0], V.Len);
    Expect.AreEqual(V.Hash, LCtx.Final, Format('stream len=%d', [V.Len]));
  end;
end;

procedure TNonCryptoHashTests.XXH3_SanityVectors;
var
  LBuf: TBytes;
  V: TV64;
  LCtx: TXXH3_64;
begin
  LBuf := SanityBuffer;
  for V in XXH3_VECTORS do
  begin
    Expect.AreEqual(V.Hash, HashXXH3_64(LBuf[0], V.Len, V.Seed), Format('len=%d seed=%x', [V.Len, V.Seed]));
    LCtx.Init(V.Seed);
    LCtx.Update(LBuf[0], V.Len);
    Expect.AreEqual(V.Hash, LCtx.Final, Format('stream len=%d', [V.Len]));
  end;
end;

procedure TNonCryptoHashTests.XXH3_SanityVectors_Scalar;
begin
  HashSetSimdEnabled(False);
  try
    XXH3_SanityVectors;
  finally
    HashSetSimdEnabled(True);
  end;
end;

procedure TNonCryptoHashTests.XXH_Streaming_RandomChunks_MatchOneShot;
var
  LData: TBytes;
  LLen: Integer;
  LPos: Integer;
  LChunk: Integer;
  LRound: Integer;
  L32: TXXH32;
  L64: TXXH64;
  L3: TXXH3_64;
  LSeed: UInt64;
begin
  RandSeed := 20261210;
  for LRound := 0 to 299 do
  begin
    LLen := Random(5000);
    if LRound < 40 then
    begin
      LLen := LRound * 13;
    end;

    LData := RandomBytes(LLen + 1);
    LSeed := UInt64(Random(MaxInt)) * UInt64(Random(MaxInt));
    if Odd(LRound) then
    begin
      LSeed := 0;
    end;

    L32.Init(UInt32(LSeed));
    L64.Init(LSeed);
    L3.Init(LSeed);
    LPos := 0;
    while LPos < LLen do
    begin
      // 조각 크기를 0~600 바이트로 흔들어 버퍼 경계(16·32·64·256)를 모두 지나가게 한다.
      LChunk := Random(601);
      if LChunk > LLen - LPos then
      begin
        LChunk := LLen - LPos;
      end;

      L32.Update(LData[LPos], LChunk);
      L64.Update(LData[LPos], LChunk);
      L3.Update(LData[LPos], LChunk);
      Inc(LPos, LChunk);
    end;

    Expect.AreEqual(HashXXH32(LData[0], LLen, UInt32(LSeed)), L32.Final, Format('xxh32 len=%d', [LLen]));
    Expect.AreEqual(HashXXH64(LData[0], LLen, LSeed), L64.Final, Format('xxh64 len=%d', [LLen]));
    Expect.AreEqual(HashXXH3_64(LData[0], LLen, LSeed), L3.Final, Format('xxh3 len=%d', [LLen]));
  end;
end;

procedure TNonCryptoHashTests.XXH3_SimdOnOff_Same;
var
  LData: TBytes;
  LLen: Integer;
  LSimd: UInt64;
  LScalar: UInt64;
  I: Integer;
begin
  RandSeed := 7;
  LData := RandomBytes(70000);
  for I := 0 to 199 do
  begin
    LLen := 241 + Random(Length(LData) - 241);
    LSimd := HashXXH3_64(LData[0], LLen, UInt64(I) * 977);
    HashSetSimdEnabled(False);
    try
      LScalar := HashXXH3_64(LData[0], LLen, UInt64(I) * 977);
    finally
      HashSetSimdEnabled(True);
    end;

    Expect.AreEqual(LScalar, LSimd, Format('len=%d', [LLen]));
  end;
end;

procedure TNonCryptoHashTests.XXH64_MatchesSCHash;
var
  LData: TBytes;
  I: Integer;
  LSeed: UInt64;
begin
  RandSeed := 11;
  for I := 0 to 499 do
  begin
    LData := RandomBytes(Random(300) + 1);
    LSeed := UInt64(Random(MaxInt));
    Expect.AreEqual(THashExt.XXHash64(LData[0], Length(LData), LSeed), HashXXH64(LData[0], Length(LData), LSeed));
  end;
end;

procedure TNonCryptoHashTests.Fnv1a_OfficialValues;
const
  // isthe.com/chongo/tech/comp/fnv 의 FNV-1a 시험 값(빈 입력·"a"·"foobar")
  S_A: AnsiString = 'a';
  S_FOOBAR: AnsiString = 'foobar';
var
  LDummy: Byte;
begin
  LDummy := 0;
  Expect.AreEqual(UInt32($811C9DC5), HashFnv1a32(LDummy, 0));
  Expect.AreEqual(UInt32($E40C292C), HashFnv1a32(S_A[1], 1));
  Expect.AreEqual(UInt32($BF9CF968), HashFnv1a32(S_FOOBAR[1], 6));
  Expect.AreEqual(UInt64($CBF29CE484222325), HashFnv1a64(LDummy, 0));
  Expect.AreEqual(UInt64($AF63DC4C8601EC8C), HashFnv1a64(S_A[1], 1));
  Expect.AreEqual(UInt64($85944171F73967E8), HashFnv1a64(S_FOOBAR[1], 6));
end;

procedure TNonCryptoHashTests.Fnv1a_MatchesRtlAndSCHash;
var
  LData: TBytes;
  I: Integer;
  LStr: string;
begin
  RandSeed := 13;
  for I := 0 to 499 do
  begin
    LData := RandomBytes(Random(200) + 1);
    Expect.AreEqual(UInt32(THashFNV1a32.GetHashValue(LData[0], Length(LData))), HashFnv1a32(LData[0], Length(LData)));
    // the platform's System.Hash has no THashFNV1a64 (Delphi's has): Fnv1a_KnownVectors holds the 64-bit one
    Expect.AreEqual(THashExt.Fnv1a32(LData[0], Length(LData)), HashFnv1a32(LData[0], Length(LData)));
    Expect.AreEqual(THashExt.Fnv1a64(LData[0], Length(LData)), HashFnv1a64(LData[0], Length(LData)));
  end;

  // RTL 의 string 판은 UTF-16 바이트를 해시한다.
  LStr := 'Hangul ' + #$D55C#$AE00;
  Expect.AreEqual(UInt32(THashFNV1a32.GetHashValue(LStr)), HashFnv1a32(LStr[1], Length(LStr) * SizeOf(Char)));
end;

procedure TNonCryptoHashTests.Fnv1a_ChainedInit_EqualsConcatenation;
var
  LData: TBytes;
begin
  LData := RandomBytes(100);
  Expect.AreEqual(HashFnv1a32(LData[0], 100), HashFnv1a32(LData[40], 60, HashFnv1a32(LData[0], 40)));
  Expect.AreEqual(HashFnv1a64(LData[0], 100), HashFnv1a64(LData[40], 60, HashFnv1a64(LData[0], 40)));
end;

procedure TNonCryptoHashTests.Murmur3_SMHasherVerification;
var
  LKey: array[0..255] of Byte;
  LHashes32: array[0..255] of UInt32;
  LHashes128: array[0..255] of TDigest16;
  LFinal: TDigest16;
  I: Integer;
begin
  // SMHasher KeysetTest.cpp VerificationTest: 키 {}, {0}, {0,1}, … 를 시드 256-i 로 해시해 이어 붙이고 시드 0 으로
  //   다시 해시한 결과의 앞 4바이트(리틀엔디언).
  for I := 0 to 255 do
  begin
    LKey[I] := I;
  end;

  for I := 0 to 255 do
  begin
    LHashes32[I] := HashMurmur3_32(LKey[0], I, 256 - I);
    LHashes128[I] := HashMurmur3_128(LKey[0], I, 256 - I);
  end;

  Expect.AreEqual(UInt32($B0F57EE3), HashMurmur3_32(LHashes32[0], SizeOf(LHashes32), 0));
  LFinal := HashMurmur3_128(LHashes128[0], SizeOf(LHashes128), 0);
  Expect.AreEqual(UInt32($6384BA69), PUInt32(@LFinal[0])^);
end;

procedure TNonCryptoHashTests.Murmur3_32_KnownValues;
const
  S_HELLO: AnsiString = 'Hello, world!';
  S_FOX: AnsiString = 'The quick brown fox jumps over the lazy dog';
var
  LDummy: Byte;
begin
  LDummy := 0;
  Expect.AreEqual(UInt32(0), HashMurmur3_32(LDummy, 0, 0));
  Expect.AreEqual(UInt32($514E28B7), HashMurmur3_32(LDummy, 0, 1));
  Expect.AreEqual(UInt32($FAF6CDB3), HashMurmur3_32(S_HELLO[1], Length(S_HELLO), 1234));
  Expect.AreEqual(UInt32($2E4FF723), HashMurmur3_32(S_FOX[1], Length(S_FOX), 0));
end;

procedure TNonCryptoHashTests.SipHash24_ReferenceVectors;
var
  LKey: TDigest16;
  LMsg: array[0..63] of Byte;
  I: Integer;
begin
  for I := 0 to 15 do
  begin
    LKey[I] := I;
  end;

  for I := 0 to 63 do
  begin
    LMsg[I] := I;
  end;

  for I := 0 to 63 do
  begin
    Expect.AreEqual(SIPHASH24_VECTORS[I], HashSipHash24(LKey, LMsg[0], I), Format('len=%d', [I]));
  end;
end;

procedure TNonCryptoHashTests.Jenkins3_MatchesRtlBobJenkins;
var
  LBuf: TBytes;
  LLen: Integer;
  LOff: Integer;
  LInit: Integer;
  I: Integer;
begin
  RandSeed := 17;
  LBuf := RandomBytes(400);
  for I := 0 to 1999 do
  begin
    // 정렬된 시작(RTL 의 4바이트 읽기 경로)과 어긋난 시작(바이트 경로)을 모두 지난다.
    LOff := Random(8);
    LLen := Random(300);
    if I < 64 then
    begin
      LLen := I;
    end;

    LInit := Random(MaxInt) - Random(MaxInt);
    Expect.AreEqual(UInt32(THashBobJenkins.GetHashValue(LBuf[LOff], LLen, LInit)),
      HashJenkins3(LBuf[LOff], LLen, UInt32(LInit)), Format('len=%d off=%d', [LLen, LOff]));
  end;
end;

procedure TNonCryptoHashTests.Jenkins3_StringOverload_IsUtf16Bytes;
var
  LStr: string;
begin
  LStr := 'Delphi ' + #$BB38#$C790#$C5F4;
  Expect.AreEqual(UInt32(THashBobJenkins.GetHashValue(LStr)), HashJenkins3(LStr[1], Length(LStr) * SizeOf(Char), 0));
end;

procedure RunTests;
begin
  var LNonCryptoHashTests := TNonCryptoHashTests.Create;
  try
    RunTest('TNonCryptoHashTests.XXH32_SanityVectors',
      procedure begin LNonCryptoHashTests.XXH32_SanityVectors; end);
    RunTest('TNonCryptoHashTests.XXH64_SanityVectors',
      procedure begin LNonCryptoHashTests.XXH64_SanityVectors; end);
    RunTest('TNonCryptoHashTests.XXH3_SanityVectors',
      procedure begin LNonCryptoHashTests.XXH3_SanityVectors; end);
    RunTest('TNonCryptoHashTests.XXH3_SanityVectors_Scalar',
      procedure begin LNonCryptoHashTests.XXH3_SanityVectors_Scalar; end);
    RunTest('TNonCryptoHashTests.XXH_Streaming_RandomChunks_MatchOneShot',
      procedure begin LNonCryptoHashTests.XXH_Streaming_RandomChunks_MatchOneShot; end);
    RunTest('TNonCryptoHashTests.XXH3_SimdOnOff_Same',
      procedure begin LNonCryptoHashTests.XXH3_SimdOnOff_Same; end);
    RunTest('TNonCryptoHashTests.XXH64_MatchesSCHash',
      procedure begin LNonCryptoHashTests.XXH64_MatchesSCHash; end);
    RunTest('TNonCryptoHashTests.Fnv1a_OfficialValues',
      procedure begin LNonCryptoHashTests.Fnv1a_OfficialValues; end);
    RunTest('TNonCryptoHashTests.Fnv1a_MatchesRtlAndSCHash',
      procedure begin LNonCryptoHashTests.Fnv1a_MatchesRtlAndSCHash; end);
    RunTest('TNonCryptoHashTests.Fnv1a_ChainedInit_EqualsConcatenation',
      procedure begin LNonCryptoHashTests.Fnv1a_ChainedInit_EqualsConcatenation; end);
    RunTest('TNonCryptoHashTests.Murmur3_SMHasherVerification',
      procedure begin LNonCryptoHashTests.Murmur3_SMHasherVerification; end);
    RunTest('TNonCryptoHashTests.Murmur3_32_KnownValues',
      procedure begin LNonCryptoHashTests.Murmur3_32_KnownValues; end);
    RunTest('TNonCryptoHashTests.SipHash24_ReferenceVectors',
      procedure begin LNonCryptoHashTests.SipHash24_ReferenceVectors; end);
    RunTest('TNonCryptoHashTests.Jenkins3_MatchesRtlBobJenkins',
      procedure begin LNonCryptoHashTests.Jenkins3_MatchesRtlBobJenkins; end);
    RunTest('TNonCryptoHashTests.Jenkins3_StringOverload_IsUtf16Bytes',
      procedure begin LNonCryptoHashTests.Jenkins3_StringOverload_IsUtf16Bytes; end);
  finally
    LNonCryptoHashTests.Free;
  end;
end;

end.
