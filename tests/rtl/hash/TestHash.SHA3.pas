unit TestHash.SHA3;

{ SHA-3·SHAKE(FIPS 202) 시험.
  벡터 출처: NIST CAVP 「SHA-3 byte-oriented test vectors」(sha-3bytetestvectors.zip — SHA3_*ShortMsg·LongMsg·Monte.rsp)와
  「SHAKE byte-oriented test vectors」(shakebytetestvectors.zip — SHAKE*ShortMsg·LongMsg·VariableOut·Monte.rsp).
  짧은 메시지는 길이 0·1·17번째·가운데·마지막, 긴 메시지는 앞 둘, 몬테카를로는 앞 체크포인트 셋(SHAKE 는 둘). }

interface

{$REGION 'uses'}
uses
  HashTestKit;
{$ENDREGION}

type
  TSHA3Tests = class
  public
    procedure Nist_SHA3_224;
    procedure Nist_SHA3_256;
    procedure Nist_SHA3_384;
    procedure Nist_SHA3_512;
    procedure NistMonte_SHA3;
    procedure Nist_SHAKE128;
    procedure Nist_SHAKE256;
    procedure NistMonte_SHAKE;
    procedure Chunked_EqualsOneShot;
    procedure Squeeze_InPieces_EqualsOneShot;
    procedure Update_AfterSqueeze_Ignored;
    procedure RateBoundaries_SimdEqualsScalar;
    procedure Copy_ContinuesIndependently;
  end;

/// <summary>Runs every test of this unit (ok/FAIL a line).</summary>
procedure RunTests;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Hash.Base,
  System.Hash.Crypto.SHA3;
{$ENDREGION}

type
  TSha3Vector = record
    Msg: string;
    Md: string;
  end;

const
  SHA3_224_VECTORS: array[0..6] of TSha3Vector = (
    (Msg: '';
     Md: '6b4e03423667dbb73b6e15454f0eb1abd4597f9a1b078e3f5b5a6bc7'),
    (Msg: '01';
     Md: '488286d9d32716e5881ea1ee51f36d3660d70f0db03b3f612ce9eda4'),
    (Msg: '2254e100bde9295093565a94877c21d05a';
     Md: '6965256463276dbb26ad34a378c4bacaeae79d700283b188d44d73eb'),
    (Msg: '37b14f04233dfb4da5e5bd1852f77c41e25c4926936fe414c8108200f6f3cd78c03e2dd9615446c14bebc2c70d65506a7a5dec4808806291769e0dbab200e576f9fdb9e240c8b8ff';
     Md: '2d36af0dd95619a96c5664d8987bbb82d183466ff44151034fed687b'),
    (Msg: 'e65de91fdcb7606f14dbcfc94c9c94a57240a6b2c31ed410346c4dc011526559e44296fc988cc589de2dc713d0e82492d4991bd8c4c5e6c74c753fc09345225e1db8d565f0ce26f5f5d9f404a28cf00bd655a5fe04edb682942d675b86235f235965ad42' +
      '2ba5081a21865b8209ae81763e1c4c0cccbccdaad539cf773413a50f5ff1267b9238f5602adc06764f775d3c';
     Md: '26ec9df54d9afe11710772bfbeccc83d9d0439d3530777c81b8ae6a3'),
    (Msg: '31c82d71785b7ca6b651cb6c8c9ad5e2aceb0b0633c088d33aa247ada7a594ff4936c023251319820a9b19fc6c48de8a6f7ada214176ccdaadaeef51ed43714ac0c8269bbd497e46e78bb5e58196494b2471b1680e2d4c6dbd249831bd83a4d3be06c8a2' +
      'e903933974aa05ee748bfe6ef359f7a143edf0d4918da916bd6f15e26a790cff514b40a5da7f72e1ed2fe63a05b8149587bea05653718cc8980eadbfeca85b7c9c286dd040936585938be7f98219700c83a9443c2856a80ff46852b26d1b1edf72a30203' +
      'cf6c44a10fa6eaf1920173cedfb5c4cf3ac665b37a86ed02155bbbf17dc2e786af9478fe0889d86c5bfa85a242eb0854b1482b7bd16f67f80bef9c7a628f05a107936a64273a97b0088b0e515451f916b5656230a12ba6dc78';
     Md: 'aab23c9e7fb9d7dacefdfd0b1ae85ab1374abff7c4e3f7556ecae412'),
    (Msg: 'ab4f9d765085ccb474be6e2369568292532f6fa4dd9c50d02a7d8fab0fabb56a7f9680a2462c3753fafd3a252f9dddf1eb4a76835acfb59fc2a83441b8674f2995573697245e40549d2883f1d781a153b903e470f2f28e53e9646a66f7a5a7f0d5d9e6dd' +
      '50e392be44867010c7ca77c1a5a2e1f00dcb82f589f759a1332b65c62766b9fa3483d399d7602a0969400642976e948d13243a8b89aa287ad5c230b47344d7783606aced3dfed86424abf7de77b026ce6cc35d20d1c500794332b0c1a1bc67dfc033c4c3' +
      '60a8a3aa5fd2f19d2db1bf3b807094b949900827e6438ef5991692b539d3c42227a6b362847e9d88a1b6855db7f58760d953690b26bd7258439a7f8409ae53137a3f2f14fa77a2a6bc0aa3bb7a19dd1c69554aae6c6703f3879057d3978c1a9d41bd3f49' +
      '2985aa0064f43fde2fa33ff6e1dfd4961e0aeacd4e3f412b4d35c0c864660d8779705a9c82bb824c405c54f429392e4da66ecfee7ef066139270ee9ccc83be5952ff5c84ffa8938f130cc52129ab825b6a5b585f01ebed13ce074c225f5b7d441cfc58c0' +
      'c1039a2f127b3982ca7df546d4993027bd78ffb36ac08161063870d23f2df556b214';
     Md: 'd61f04985026eee29d0f9700f8c5aea32ec2c23b1a9357edeb2be20c'));

  SHA3_224_MONTE_SEED = '3a9415d401aeb8567e6f0ecee311f4f716b39e86045c8a51383db2b6';
  SHA3_224_MONTE: array[0..2] of string = (
    '90080c037bda5fafcada98e8afda62b10ffb5781b97f6e7aa3ded6e6',
    'b56de7b4b405b0bdf23ed9c4593956cb4231846f278cd8d8699ab7c0',
    '7bb3d3e02bb77351e26efad816936727495cde19d398c6432944d4d1');

  SHA3_256_VECTORS: array[0..6] of TSha3Vector = (
    (Msg: '';
     Md: 'a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a'),
    (Msg: 'e9';
     Md: 'f0d04dd1e6cfc29a4460d521796852f25d9ef8d28b44ee91ff5b759d72c1e6d6'),
    (Msg: '266e8cbd3e73d80df2a49cfdaf0dc39cd1';
     Md: '6c2de3c95900a1bcec6bd4ca780056af4acf3aa36ee640474b6e870187f59361'),
    (Msg: '8cd71434c00663f3bda0205508a4a266548dc69e00ca91fde06d165b40279af92674f75bd8133e5a9eb9a075c9068f68f4b820008a1fb42d89d1d759859e68f8efc6fb60';
     Md: '085b343b08516f320a9b90fe50440a8bc51ae0850fa38d88724a4d6bd3df1ad4'),
    (Msg: '56ea14d7fcb0db748ff649aaa5d0afdc2357528a9aad6076d73b2805b53d89e73681abfad26bee6c0f3d20215295f354f538ae80990d2281be6de0f6919aa9eb048c26b524f4d91ca87b54c0c54aa9b54ad02171e8bf31e8d158a9f586e92ffce994ecce' +
      '9a5185cc80364d50a6f7b94849a914242fcb73f33a86ecc83c3403630d20650ddb8cd9c4';
     Md: '4beae3515ba35ec8cbd1d94567e22b0d7809c466abfbafe9610349597ba15b45'),
    (Msg: 'b1caa396771a09a1db9bc20543e988e359d47c2a616417bbca1b62cb02796a888fc6eeff5c0b5c3d5062fcb4256f6ae1782f492c1cf03610b4a1fb7b814c057878e1190b9835425c7a4a0e182ad1f91535ed2a35033a5d8c670e21c575ff43c194a58a82' +
      'd4a1a44881dd61f9f8161fc6b998860cbe4975780be93b6f87980bad0a99aa2cb7556b478ca35d1f3746c33e2bb7c47af426641cc7bbb3425e2144820345e1d0ea5b7da2c3236a52906acdc3b4d34e474dd714c0c40bf006a3a1d889a632983814bbc4a1' +
      '4fe5f159aa89249e7c738b3b73666bac2a615a83fd21ae0a1ce7352ade7b278b587158fd2fabb217aa1fe31d0bda53272045598015a8ae4d8cec226fefa58daa05500906c4d85e7567';
     Md: 'cb5648a1d61c6c5bdacd96f81c9591debc3950dcf658145b8d996570ba881a05'),
    (Msg: '712b03d9ebe78d3a032a612939c518a6166ca9a161183a7596aa35b294d19d1f962da3ff64b57494cb5656e24adcf3b50e16f4e52135d2d9de76e94aa801cf49db10e384035329c54c9455bb3a9725fd9a44f44cb9078d18d3783d46ce372c31281aecef' +
      '2f8b53d5702b863d71bc5786a33dd15d9256103b5ff7572f703d5cde6695e6c84f239acd1d6512ef581330590f4ab2a114ea064a693d5f8df5d908587bc7f998cde4a8b43d8821595566597dc8b3bf9ea78b154bd8907ee6c5d4d8a851f94be510962292' +
      'b7ddda04d17b79fab4c022deb400e5489639dbc448f573d5cf72073a8001b36f73ac6677351b39d9bdb900e9a1121f488a7fa0aee60682e7dc7c531c85ec0154593ded3ae70e4121cae58445d8896b549cacf22d07cdace7625d57158721b44851d796d6' +
      '511c38dac28dd37cbf2d7073b407fbc813149adc485e3dacee66755443c389d2d90dc70d8ff91816c0c5d7adbad7e30772a1f3ce76c72a6a2284ec7f174aefb6e9a895c118717999421b470a9665d2728c3c60c6d3e048d58b43c0d1b5b2f00be8b64bfe' +
      '453d1e8fadf5699331f9';
     Md: '095dcd0bc55206d2e1e715fb7173fc16a81979f278495dfc69a6d8f3174eba5a'));

  SHA3_256_MONTE_SEED = 'aa64f7245e2177c654eb4de360da8761a516fdc7578c3498c5e582e096b8730c';
  SHA3_256_MONTE: array[0..2] of string = (
    '225cbac2be6f329d94228c5360a1c177bc495a761c442a1771b1d18555c309a5',
    '96d364a1b1ced3dbbce6380093fb1ac77221abcee30faf16546ffad8fe1eef8c',
    '8d81a67598ff73e2305ed53b1e6d58c799a1d1908abf81a15eab4bfd35b96e51');

  SHA3_384_VECTORS: array[0..6] of TSha3Vector = (
    (Msg: '';
     Md: '0c63a75b845e4f7d01107d852e4c2485c51a50aaaa94fc61995e71bbee983a2ac3713831264adb47fb6bd1e058d5f004'),
    (Msg: '80';
     Md: '7541384852e10ff10d5fb6a7213a4a6c15ccc86d8bc1068ac04f69277142944f4ee50d91fdc56553db06b2f5039c8ab7'),
    (Msg: 'a74847930a03abeea473e1f3dc30b88815';
     Md: 'dba6f929fe55f9d66c5f67c0af3b82f17bcf58b36752f3165c16083fea8fd478ee6903f27f820ad2dd9950afb48c6700'),
    (Msg: 'da14b6d0b2ec4cf1e7c790e7f8f4212b8f4d05f50e75e2a56a5d70623c0d2e0115a15428129109b3b136d756e38a5c8463304290';
     Md: 'aae7ad977e17ac0e560c0e0186433420f9fddcd191b9e91567cee05df88f1e1aee50424a313998a873f7a9c289a02217'),
    (Msg: '92c41d34bd249c182ad4e18e3b856770766f1757209675020d4c1cf7b6f7686c8c1472678c7c412514e63eb9f5aee9f5c9d5cb8d8748ab7a5465059d9cbbb8a56211ff32d4aaa23a23c86ead916fe254cc6b2bff7a9553df1551b531f95bb41cbbc4acdd' +
      'bd372921';
     Md: '71307eec1355f73e5b726ed9efa1129086af81364e30a291f684dfade693cc4bc3d6ffcb7f3b4012a21976ff9edcab61'),
    (Msg: '5fe35923b4e0af7dd24971812a58425519850a506dfa9b0d254795be785786c319a2567cbaa5e35bcf8fe83d943e23fa5169b73adc1fcf8b607084b15e6a013df147e46256e4e803ab75c110f77848136be7d806e8b2f868c16c3a90c14463407038cb7d' +
      '9285079ef162c6a45cedf9c9f066375c969b5fcbcda37f02aacff4f31cded3767570885426bebd9eca877e44674e9ae2f0c24cdd0e7e1aaf1ff2fe7f80a1c4f5078eb34cd4f06fa94a2d1eab5806ca43fd0f06c60b63d5402b95c70c21ea65a151c5cfaf' +
      '8262a46be3c722264b';
     Md: '3054d249f916a6039b2a9c3ebec1418791a0608a170e6d36486035e5f92635eaba98072a85373cb54e2ae3f982ce132b'),
    (Msg: '035adcb639e5f28bb5c88658f45c1ce0be16e7dafe083b98d0ab45e8dcdbfa38e3234dfd973ba555b0cf8eea3c82ae1a3633fc565b7f2cc839876d3989f35731be371f60de140e3c916231ec780e5165bf5f25d3f67dc73a1c33655dfdf439dfbf1cbba8' +
      'b779158a810ad7244f06ec078120cd18760af436a238941ce1e687880b5c879dc971a285a74ee85c6a746749a30159ee842e9b03f31d613dddd22975cd7fed06bd049d772cb6cc5a705faa734e87321dc8f2a4ea366a368a98bf06ee2b0b54ac3a3aeea6' +
      '37caebe70ad09ccda93cc06de95df73394a87ac9bbb5083a4d8a2458e91c7d5bf113aecae0ce279fdda76ba690787d26345e94c3edbc16a35c83c4d071b132dd81187bcd9961323011509c8f644a1c0a3f14ee40d7dd186f807f9edc7c02f6761061bbb6' +
      'dd91a6c96ec0b9f10edbbd29dc52';
     Md: '02535d86cc7518484a2a238c921b739b1704a50370a2924abf39958c5976e658dc5e87440063112459bddb40308b1c70'));

  SHA3_384_MONTE_SEED = '7a00791f6f65c21f1c97c58fa3c0520cfc85cd7e3d398cf01950819fa717195065a363e77d07753647cb0c130e9972ad';
  SHA3_384_MONTE: array[0..2] of string = (
    'b2d4e10214bd7991e3a3e4772f5c7b390178e20c3ff882648a891e44b9d309d91bf5fab74c0bc155a7fac972a9b128a2',
    '608db3176176effb7b7cceb8962bffc67584cc9e9860752f6644c7810cc83f4fdefa108bcf308d4137265fbb1ecf10fb',
    'c6c0d9c39fbd7cab9b96085f65420d53c0e1ca4f8b79edda3177a20d7a605ee4bc4f1e2589979867507736c39280901f');

  SHA3_512_VECTORS: array[0..6] of TSha3Vector = (
    (Msg: '';
     Md: 'a69f73cca23a9ac5c8b567dc185a756e97c982164fe25859e0d1dcc1475c80a615b2123af1f5f94c11e3e9402c3ac558f500199d95b6d3e301758586281dcd26'),
    (Msg: 'e5';
     Md: '150240baf95fb36f8ccb87a19a41767e7aed95125075a2b2dbba6e565e1ce8575f2b042b62e29a04e9440314a821c6224182964d8b557b16a492b3806f4c39c1'),
    (Msg: '5b1ec1c4e920f5b995b6a788b6e989ac29';
     Md: '135eea17ca4785482c19cd668b8dd2913216903311fa21f6b670b9b573264f8875b5d3c071d92d63556549e523b2af1f1a508bd1f105d29a436f455cd2ca1604'),
    (Msg: 'd30fa4b40c9f84ac9bcbb535e86989ec6d1bec9b1b22e9b0f97370ed0f0d566082899d96';
     Md: '39f104c1da4af314d6bceb34eca1dfe4e67484519eb76ba38e4701e113e6cbc0200df86e4439d674b0f42c72233360478ba5244384d28e388c87aaa817007c69'),
    (Msg: '0ce9f8c3a990c268f34efd9befdb0f7c4ef8466cfdb01171f8de70dc5fefa92acbe93d29e2ac1a5c2979129f1ab08c0e77de7924ddf68a209cdfa0adc62f85c18637d9c6b33f4ff8';
     Md: 'b018a20fcf831dde290e4fb18c56342efe138472cbe142da6b77eea4fce52588c04c808eb32912faa345245a850346faec46c3a16d39bd2e1ddb1816bc57d2da'),
    (Msg: '664ef2e3a7059daf1c58caf52008c5227e85cdcb83b4c59457f02c508d4f4f69f826bd82c0cffc5cb6a97af6e561c6f96970005285e58f21ef6511d26e709889a7e513c434c90a3cf7448f0caeec7114c747b2a0758a3b4503a7cf0c69873ed31d94dbef' +
      '2b7b2f168830ef7da3322c3d3e10cafb7c2c33c83bbf4c46a31da90cff3bfd4ccc6ed4b310758491eeba603a76';
     Md: 'e5825ff1a3c070d5a52fbbe711854a440554295ffb7a7969a17908d10163bfbe8f1d52a676e8a0137b56a11cdf0ffbb456bc899fc727d14bd8882232549d914e'),
    (Msg: '991c4e7402c7da689dd5525af76fcc58fe9cc1451308c0c4600363586ccc83c9ec10a8c9ddaec3d7cfbd206484d09634b9780108440bf27a5fa4a428446b3214fa17084b6eb197c5c59a4e8df1cfc521826c3b1cbf6f4212f6bfb9bc106dfb5568395643' +
      'de58bffa2774c31e67f5c1e7017f57caadbb1a56cc5b8a5cf9584552e17e7af9542ba13e9c54695e0dc8f24eddb93d5a3678e10c8a80ff4f27b677d40bef5cb5f9b3a659cc4127970cd2c11ebf22d514812dfefdd73600dfc10efba38e93e5bff4773612' +
      '6043e50f8b9b941e4ec3083fb762dbf15c86';
     Md: 'cd0f2a48e9aa8cc700d3f64efb013f3600ebdbb524930c682d21025eab990eb6d7c52e611f884031fafd9360e5225ab7e4ec24cbe97f3af6dbe4a86a4f068ba7'));

  SHA3_512_MONTE_SEED = '764a5511f00dbb0eaef2eb27ad58d35f74f563b88f789ff53f6cf3a47060c75ceb455444cd17b6d438c042e0483919d249f2fd372774647d2545cbfad20b4d31';
  SHA3_512_MONTE: array[0..2] of string = (
    '83dd81285c36d86dde72631a1a1e0d9c12b0e2842d499a63b00de87f11839565b21d9416f154b72034b7fcd41d2f1d9eac184eec823547772826ed90c53d856e',
    '5c37bb6fe060007ce3fca1e6d01ed1bdd6e737f043a2929548cf1b08224a193e03c7314be44a496c8ecaf8a7458770f59cd27336a38ffa40588539572ecb946f',
    '1866d500dffa85d4bb2b466317b9f60290b6840a75788fab44c6b58225f4a9d77ab0238443190cf275435ffe896c207f34ea8c99327b5628d00cf32955ae7c90');

  SHAKE128_VECTORS: array[0..7] of TSha3Vector = (
    (Msg: '';
     Md: '7f9c2ba4e88f827d616045507605853e'),
    (Msg: '0e';
     Md: 'fa996dafaa208d72287c23bc4ed4bfd5'),
    (Msg: '5d9ff9fe63c328ddbe0c865ac6ba605c52a14ee8e4870ba320ce849283532f2551959e74cf1a54c8b30ed75dd92e076637e4ad5213b3574e73d6640bd6245bc121378174dccdaa769e6e4f2dc650e1166c775d0a982021c0b160fe9438098e86b6cdc786' +
      'f2a6d1ef68751551f7e99773daa28598d9961002c0b47ab511c8707df69f9b32796b723bf7685251d2c0d08567ad4e8540ddcc1b8a1a01f6c92aaaadcaf42301d9e53463';
     Md: 'f50af2684408915871948779a14c147c'),
    (Msg: 'a6fe00064257aa318b621c5eb311d32bb8004c2fa1a969d205d71762cc5d2e633907992629d1b69d9557ff6d5e8deb454ab00f6e497c89a4fea09e257a6fa2074bd818ceb5981b3e3faefd6e720f2d1edd9c5e4a5c51e5009abf636ed5bca53fe159c828' +
      '7014a1bd904f5c8a7501625f79ac81eb618f478ce21cae6664acffb30572f059e1ad0fc2912264e8f1ca52af26c8bf78e09d75f3dd9fc734afa8770abe0bd78c90cc2ff448105fb16dd2c5b7edd8611a62e537db9331f5023e16d6ec150cc6e706d7c7fc' +
      'bfff930c7281831fd5c4aff86ece57ed0db882f59a5fe403105d0592ca38a081fed84922873f538ee774f13b8cc09bd0521db4374aec69f4bae6dcb66455822c0b84c91a3474ffac2ad06f0a4423cd2c6a49d4f0d6242d6a1890937b5d9835a5f0ea5b1d' +
      '01884d22a6c1718e1f60b3ab5e232947c76ef70b344171083c688093b5f1475377e3069863';
     Md: '3109d9472ca436e805c6b3db2251a9bc'),
    (Msg: '84e950051876050dc851fbd99e6247b8';
     Md: '8599bd89f63a848c49ca593ec37a12c6'),
    (Msg: '9a335790abf769877c9e6cd3d5199e8c';
     Md: '2ece1768a6ef6568a2dff699613f49d0'),
    (Msg: '8da1ddaedfd313edbcad743db2512b6d';
     Md: 'efea6ea03a1035a6d49fd2b07d0112a5ca46efb3d921bec8d49c79d46761b658f813f9e6a4e7696e978e3041f46c67a8915e343bf594f895d4b2df6e38cd60264da3ad58c2757a7c8f9b79825425'),
    (Msg: '0a13ad2c7a239b4ba73ea6592ae84ea9';
     Md: '5feaf99c15f48851943ff9baa6e5055d8377f0dd347aa4dbece51ad3a6d9ce0c01aee9fe2260b80a4673a909b532adcdd1e421c32d6460535b5fe392a58d2634979a5a104d6c470aa3306c400b061db91c463b2848297bca2bc26d1864ba49d7ff949ebc' +
      'a50fbf79a5e63716dc82b600bd52ca7437ed774d169f6bf02e46487956fba2230f34cd2a0485484d'));

  SHAKE128_MONTE_SEED = 'c8b310cb97efa3855434998fa81c7674';
  SHAKE128_MONTE_MIN_BITS = 128;
  SHAKE128_MONTE_MAX_BITS = 1120;
  SHAKE128_MONTE: array[0..1] of string = (
    'fe8c476993b47b10c98303a04c6212dfb341426d748d3926140aee0a151fc80fa1',
    '0ed1e47c5a33592d182ccb6a28cac9b11d23d8038ddebbdd4ae6c584d7ec14269810b082a27655d073ac9bfda81650e18d972e5e96cf1b4279af91cf0bf61156ebf6f042fb70ba6f25be976880c257405e759e71790c5218d05985f5ffff05f9eb2da240' +
      '53cb7df667');

  SHAKE256_VECTORS: array[0..7] of TSha3Vector = (
    (Msg: '';
     Md: '46b9dd2b0ba88d13233b3feb743eeb243fcd52ea62b81b82b50c27646ed5762f'),
    (Msg: '0f';
     Md: 'aabb07488ff9edd05d6a603b7791b60a16d45093608f1badc0c9cc9a9154f215'),
    (Msg: 'd8f12b97f81d47aebbfb7314ff04172cf2be71c3778e238bcccdeecb691fbd542b00e5b7b1a0abb507f107f781fea700ea7e375fdea9e029754a0ea62216774bda3c59e8783d022360fe9625621c0d93e27f7bc03632942150716f019d048a752ccc0f93' +
      '139c55df0f4aaa066a0550cf22e8c54e47d0475ba56b9842a392ffbc6bd98f1e4b64abd1';
     Md: 'e2e1c432dd07c2ee89a78f31211c92eeb5306c4fa4db93c4e5cd43080d6079e4'),
    (Msg: 'dc5a100fa16df1583c79722a0d72833d3bf22c109b8889dbd35213c6bfce205813edae3242695cfd9f59b9a1c203c1b72ef1a5423147cb990b5316a85266675894e2644c3f9578cebe451a09e58c53788fe77a9e850943f8a275f830354b0593a762bac5' +
      '5e984db3e0661eca3cb83f67a6fb348e6177f7dee2df40c4322602f094953905681be3954fe44c4c902c8f6bba565a788b38f13411ba76ce0f9f6756a2a2687424c5435a51e62df7a8934b6e141f74c6ccf539e3782d22b5955d3baf1ab2cf7b5c3f74ec' +
      '2f9447344e937957fd7f0bdfec56d5d25f61cde18c0986e244ecf780d6307e313117256948d4230ebb9ea62bb302cfe80d7dfebabc4a51d7687967ed5b416a139e974c005fff507a96';
     Md: '2bac5716803a9cda8f9e84365ab0a681327b5ba34fdedfb1c12e6e807f45284b'),
    (Msg: 'c61a9188812ae73994bc0d6d4021e31bf124dc72669749111232da7ac29e61c4';
     Md: '23ce'),
    (Msg: '74d7980949c1dc759a4a10acc3ab994b771ae6d8b5ef0005f8046233af610c36';
     Md: '77cd'),
    (Msg: '445b17ce13727ae842b877c4750611a9eb79823bc5752da0a5e9d4e27bd40b94';
     Md: 'e7708cdc22f03b0bfaca03e5d11d46cac118fded60b64bf4acffb35b0b474fbe85d270e625b95d54157d6597eb4fbdfa482e636d4a44c9de13c71387654c1a254a85063dd7720ffd5c6fc50ab97914c67ce6f0da5ae14ec0f2c5cdad79c4d85415279d21' +
      'e236519dc1422c5b6dd156ffe432c14f40eb458f21e20527b23c'),
    (Msg: '8d8001e2c096f1b88e7c9224a086efd4797fbf74a8033a2d422a2b6b8f6747e4';
     Md: '2e975f6a8a14f0704d51b13667d8195c219f71e6345696c49fa4b9d08e9225d3d39393425152c97e71dd24601c11abcfa0f12f53c680bd3ae757b8134a9c10d429615869217fdd5885c4db174985703a6d6de94a667eac3023443a8337ae1bc601b76d7d' +
      '38ec3c34463105f0d3949d78e562a039e4469548b609395de5a4fd43c46ca9fd6ee29ada5efc07d84d553249450dab4a49c483ded250c9338f85cd937ae66bb436f3b4026e859fda1ca571432f3bfc09e7c03ca4d183b741111ca0483d0edabc03feb23b' +
      '17ee48e844ba2408d9dcfd0139d2e8c7310125aee801c61ab7900d1efc47c078281766f361c5e6111346235e1dc38325666c'));

  SHAKE256_MONTE_SEED = '48a0321b3653e4e86446d00f6a036efd';
  SHAKE256_MONTE_MIN_BITS = 16;
  SHAKE256_MONTE_MAX_BITS = 2000;
  SHAKE256_MONTE: array[0..1] of string = (
    '5410fae0cd08b96ac832890a2f4caa8b3d404e9f71e5ced4f3ef34f15c5aeb7b4c69ab3526dbe59118d5db5eb90f11a0e7f0aa5e10f648dace0e043732f6e948c8cf02af090107e3f9e8e07be835d0cdce6343248df67c669a36c6d3d0dcbbbb7b135e17' +
      '51f0ed01f275840e0c20309d77ac802bbb0bf991373e7560ceb7d332bfad7ae827c97233fb79b66f01619759e2c7dab42a2ef3dfdda8a18fe4a4047de51279f513b318e7765b52f71575df51e6720936f68d9e4cd8342a8aafdd82d47a2f08de05956a5d' +
      '97c6e72d2c77b74f5a3cc6d68c3549206c8485fc87b408e19ebbb7f9c0027a492120bc',
    'c5e5196c3ab04ecc27892a');


function Hex2Bytes(const AHex: string): TArray<Byte>;
begin
  if not HashTryFromHex(AHex, Result) then
  begin
    raise Exception.Create('bad hex');
  end;
end;

function DigestHex(ABits: Integer; const AData: TArray<Byte>): string;
var
  L28: TDigest28;
  L32: TDigest32;
  L48: TDigest48;
  L64: TDigest64;
begin
  case ABits of
    224:
      begin
        L28 := TSHA3_224.HashBytes(AData);
        Result := HashToHex(L28, SizeOf(L28));
      end;
    256:
      begin
        L32 := TSHA3_256.HashBytes(AData);
        Result := HashToHex(L32, SizeOf(L32));
      end;
    384:
      begin
        L48 := TSHA3_384.HashBytes(AData);
        Result := HashToHex(L48, SizeOf(L48));
      end;
  else
    L64 := TSHA3_512.HashBytes(AData);
    Result := HashToHex(L64, SizeOf(L64));
  end;
end;

function ShakeHex(AVariant: Integer; const AData: TArray<Byte>; AOutLen: Integer): string;
begin
  if AVariant = 128 then
  begin
    Result := HashToHex(TSHAKE128.HashBytes(AData, AOutLen));
  end
  else
  begin
    Result := HashToHex(TSHAKE256.HashBytes(AData, AOutLen));
  end;
end;

procedure CheckVectors(ABits: Integer; const AVectors: array of TSha3Vector);
var
  I: Integer;
begin
  for I := 0 to High(AVectors) do
  begin
    Expect.AreEqual(AVectors[I].Md, DigestHex(ABits, Hex2Bytes(AVectors[I].Msg)), Format('SHA3-%d #%d', [ABits, I]));
  end;
end;

procedure CheckShake(AVariant: Integer; const AVectors: array of TSha3Vector);
var
  I: Integer;
begin
  for I := 0 to High(AVectors) do
  begin
    Expect.AreEqual(AVectors[I].Md, ShakeHex(AVariant, Hex2Bytes(AVectors[I].Msg), Length(AVectors[I].Md) div 2),
      Format('SHAKE%d #%d', [AVariant, I]));
  end;
end;

procedure TSHA3Tests.Nist_SHA3_224;
begin
  CheckVectors(224, SHA3_224_VECTORS);
end;

procedure TSHA3Tests.Nist_SHA3_256;
begin
  CheckVectors(256, SHA3_256_VECTORS);
end;

procedure TSHA3Tests.Nist_SHA3_384;
begin
  CheckVectors(384, SHA3_384_VECTORS);
end;

procedure TSHA3Tests.Nist_SHA3_512;
begin
  CheckVectors(512, SHA3_512_VECTORS);
end;

procedure CheckMonte(ABits: Integer; const ASeed: string; const AExpected: array of string);
var
  LMd: TArray<Byte>;
  I: Integer;
  J: Integer;
begin
  // SHA-3 몬테카를로(FIPS 202 byte-oriented): MD_i = SHA3(MD_{i-1}), 1000번마다 체크포인트.
  LMd := Hex2Bytes(ASeed);
  for J := 0 to High(AExpected) do
  begin
    for I := 1 to 1000 do
    begin
      LMd := Hex2Bytes(DigestHex(ABits, LMd));
    end;

    Expect.AreEqual(AExpected[J], HashToHex(LMd), Format('SHA3-%d Monte #%d', [ABits, J]));
  end;
end;

procedure TSHA3Tests.NistMonte_SHA3;
begin
  CheckMonte(224, SHA3_224_MONTE_SEED, SHA3_224_MONTE);
  CheckMonte(256, SHA3_256_MONTE_SEED, SHA3_256_MONTE);
  CheckMonte(384, SHA3_384_MONTE_SEED, SHA3_384_MONTE);
  CheckMonte(512, SHA3_512_MONTE_SEED, SHA3_512_MONTE);
end;

procedure TSHA3Tests.Nist_SHAKE128;
begin
  CheckShake(128, SHAKE128_VECTORS);
end;

procedure TSHA3Tests.Nist_SHAKE256;
begin
  CheckShake(256, SHAKE256_VECTORS);
end;

procedure CheckShakeMonte(AVariant: Integer; const ASeed: string; AMinBits, AMaxBits: Integer;
  const AExpected: array of string);
var
  LOut: TArray<Byte>;
  LMsg: TArray<Byte>;
  LOutLen: Integer;
  LRange: Integer;
  LRight: Integer;
  I: Integer;
  J: Integer;
begin
  // SHAKE 몬테카를로: M_i = Output_{i-1} 의 앞 16바이트(모자라면 0), 다음 출력 길이 = 최소 + (끝 2바이트 mod 범위) 바이트.
  LOut := Hex2Bytes(ASeed);
  LOutLen := AMaxBits div 8;
  LRange := AMaxBits div 8 - AMinBits div 8 + 1;
  for J := 0 to High(AExpected) do
  begin
    for I := 1 to 1000 do
    begin
      SetLength(LMsg, 16);
      FillChar(LMsg[0], 16, 0);
      if Length(LOut) >= 16 then
      begin
        Move(LOut[0], LMsg[0], 16);
      end
      else
      begin
        Move(LOut[0], LMsg[0], Length(LOut));
      end;

      LOut := Hex2Bytes(ShakeHex(AVariant, LMsg, LOutLen));
      LRight := (LOut[High(LOut) - 1] shl 8) or LOut[High(LOut)];
      LOutLen := AMinBits div 8 + LRight mod LRange;
    end;

    Expect.AreEqual(AExpected[J], HashToHex(LOut), Format('SHAKE%d Monte #%d', [AVariant, J]));
  end;
end;

procedure TSHA3Tests.NistMonte_SHAKE;
begin
  CheckShakeMonte(128, SHAKE128_MONTE_SEED, SHAKE128_MONTE_MIN_BITS, SHAKE128_MONTE_MAX_BITS, SHAKE128_MONTE);
  CheckShakeMonte(256, SHAKE256_MONTE_SEED, SHAKE256_MONTE_MIN_BITS, SHAKE256_MONTE_MAX_BITS, SHAKE256_MONTE);
end;

function RandomBytes(ALen: Integer): TArray<Byte>;
var
  I: Integer;
begin
  SetLength(Result, ALen);
  for I := 0 to ALen - 1 do
  begin
    Result[I] := Random(256);
  end;
end;

procedure TSHA3Tests.Chunked_EqualsOneShot;
var
  LData: TArray<Byte>;
  LCtx: TSHA3_256;
  L512: TSHA3_512;
  LShake: TSHAKE256;
  LOne32: TDigest32;
  LGot32: TDigest32;
  LOne64: TDigest64;
  LGot64: TDigest64;
  LOut: TArray<Byte>;
  LPos: Integer;
  LStep: Integer;
  LRound: Integer;
begin
  RandSeed := 20261210;
  for LRound := 0 to 199 do
  begin
    LData := RandomBytes(Random(2000));
    LOne32 := TSHA3_256.HashBytes(LData);
    LOne64 := TSHA3_512.HashBytes(LData);
    LCtx.Init;
    L512.Init;
    LShake.Init;
    LPos := 0;
    while LPos < Length(LData) do
    begin
      LStep := 1 + Random(300);
      if LPos + LStep > Length(LData) then
      begin
        LStep := Length(LData) - LPos;
      end;

      LCtx.Update(LData[LPos], LStep);
      L512.Update(LData[LPos], LStep);
      LShake.Update(LData[LPos], LStep);
      Inc(LPos, LStep);
    end;

    LGot32 := LCtx.Final;
    LGot64 := L512.Final;
    SetLength(LOut, 77);
    LShake.Squeeze(LOut[0], 77);
    Expect.AreEqual(HashToHex(LOne32, 32), HashToHex(LGot32, 32), 'SHA3-256 조각');
    Expect.AreEqual(HashToHex(LOne64, 64), HashToHex(LGot64, 64), 'SHA3-512 조각');
    Expect.AreEqual(HashToHex(TSHAKE256.HashBytes(LData, 77)), HashToHex(LOut), 'SHAKE256 조각');
  end;
end;

procedure TSHA3Tests.Squeeze_InPieces_EqualsOneShot;
var
  LData: TArray<Byte>;
  LCtx: TSHAKE128;
  LWhole: TArray<Byte>;
  LPieces: TArray<Byte>;
  LPos: Integer;
  LStep: Integer;
begin
  // 출력을 rate(168) 경계를 넘나드는 조각으로 짜내도 한 번에 짠 것과 같아야 한다.
  RandSeed := 7;
  LData := RandomBytes(500);
  LWhole := TSHAKE128.HashBytes(LData, 1000);
  SetLength(LPieces, 1000);
  LCtx.Init;
  LCtx.UpdateBytes(LData);
  LPos := 0;
  while LPos < 1000 do
  begin
    LStep := 1 + Random(200);
    if LPos + LStep > 1000 then
    begin
      LStep := 1000 - LPos;
    end;

    LCtx.Squeeze(LPieces[LPos], LStep);
    Inc(LPos, LStep);
  end;

  Expect.AreEqual(HashToHex(LWhole), HashToHex(LPieces));
end;

procedure TSHA3Tests.Update_AfterSqueeze_Ignored;
var
  LCtx: TSHAKE256;
  LData: TArray<Byte>;
  LOut: TArray<Byte>;
  LExpected: TArray<Byte>;
begin
  LData := TEncoding.ASCII.GetBytes('abc');
  LExpected := TSHAKE256.HashBytes(LData, 64);
  SetLength(LOut, 64);
  LCtx.Init;
  LCtx.UpdateBytes(LData);
  LCtx.Squeeze(LOut[0], 32);
  LCtx.UpdateBytes(LData);
  LCtx.Squeeze(LOut[32], 32);
  Expect.AreEqual(HashToHex(LExpected), HashToHex(LOut));
end;

function Hex512(const AData: TArray<Byte>; ALen: Integer): string;
var
  L64: TDigest64;
begin
  L64 := TSHA3_512.Hash(AData[0], ALen);
  Result := HashToHex(L64, 64);
end;

procedure TSHA3Tests.RateBoundaries_SimdEqualsScalar;
var
  LLens: array[0..13] of Integer;
  LData: TArray<Byte>;
  LSimd: array[0..13] of string;
  I: Integer;
  L32: TDigest32;
begin
  // 블록 경계(72·104·136·144·168 의 앞뒤)와 큰 입력에서 asm 경로와 Pascal 경로가 같은지.
  LLens[0] := 0;
  LLens[1] := 71;
  LLens[2] := 72;
  LLens[3] := 73;
  LLens[4] := 135;
  LLens[5] := 136;
  LLens[6] := 137;
  LLens[7] := 143;
  LLens[8] := 144;
  LLens[9] := 167;
  LLens[10] := 168;
  LLens[11] := 169;
  LLens[12] := 4096;
  LLens[13] := 100003;
  RandSeed := 99;
  LData := RandomBytes(100003);
  for I := 0 to High(LLens) do
  begin
    L32 := TSHA3_256.Hash(LData[0], LLens[I]);
    LSimd[I] := HashToHex(L32, 32) + Hex512(LData, LLens[I]) +
      HashToHex(TSHAKE128.Hash(LData[0], LLens[I], 400));
  end;

  HashSetSimdEnabled(False);
  try
    for I := 0 to High(LLens) do
    begin
      L32 := TSHA3_256.Hash(LData[0], LLens[I]);
      Expect.AreEqual(LSimd[I], HashToHex(L32, 32) + Hex512(LData, LLens[I]) +
        HashToHex(TSHAKE128.Hash(LData[0], LLens[I], 400)), Format('len %d', [LLens[I]]));
    end;
  finally
    HashSetSimdEnabled(True);
  end;
end;

procedure TSHA3Tests.Copy_ContinuesIndependently;
var
  LA: TSHA3_384;
  LB: TSHA3_384;
  LData: TArray<Byte>;
  LGotA: TDigest48;
  LGotB: TDigest48;
  LWant: TDigest48;
begin
  // 상태는 값 타입이라 대입으로 복제된다(HMAC 이 이렇게 쓴다).
  LData := TEncoding.ASCII.GetBytes('The quick brown fox jumps over the lazy dog');
  LA.Init;
  LA.Update(LData[0], 10);
  LB := LA;
  LA.Update(LData[10], Length(LData) - 10);
  LB.Update(LData[10], Length(LData) - 10);
  LGotA := LA.Final;
  LGotB := LB.Final;
  LWant := TSHA3_384.HashBytes(LData);
  Expect.AreEqual(HashToHex(LWant, 48), HashToHex(LGotA, 48));
  Expect.AreEqual(HashToHex(LWant, 48), HashToHex(LGotB, 48));
end;

procedure RunTests;
begin
  var LSHA3Tests := TSHA3Tests.Create;
  try
    RunTest('TSHA3Tests.Nist_SHA3_224',
      procedure begin LSHA3Tests.Nist_SHA3_224; end);
    RunTest('TSHA3Tests.Nist_SHA3_256',
      procedure begin LSHA3Tests.Nist_SHA3_256; end);
    RunTest('TSHA3Tests.Nist_SHA3_384',
      procedure begin LSHA3Tests.Nist_SHA3_384; end);
    RunTest('TSHA3Tests.Nist_SHA3_512',
      procedure begin LSHA3Tests.Nist_SHA3_512; end);
    RunTest('TSHA3Tests.NistMonte_SHA3',
      procedure begin LSHA3Tests.NistMonte_SHA3; end);
    RunTest('TSHA3Tests.Nist_SHAKE128',
      procedure begin LSHA3Tests.Nist_SHAKE128; end);
    RunTest('TSHA3Tests.Nist_SHAKE256',
      procedure begin LSHA3Tests.Nist_SHAKE256; end);
    RunTest('TSHA3Tests.NistMonte_SHAKE',
      procedure begin LSHA3Tests.NistMonte_SHAKE; end);
    RunTest('TSHA3Tests.Chunked_EqualsOneShot',
      procedure begin LSHA3Tests.Chunked_EqualsOneShot; end);
    RunTest('TSHA3Tests.Squeeze_InPieces_EqualsOneShot',
      procedure begin LSHA3Tests.Squeeze_InPieces_EqualsOneShot; end);
    RunTest('TSHA3Tests.Update_AfterSqueeze_Ignored',
      procedure begin LSHA3Tests.Update_AfterSqueeze_Ignored; end);
    RunTest('TSHA3Tests.RateBoundaries_SimdEqualsScalar',
      procedure begin LSHA3Tests.RateBoundaries_SimdEqualsScalar; end);
    RunTest('TSHA3Tests.Copy_ContinuesIndependently',
      procedure begin LSHA3Tests.Copy_ContinuesIndependently; end);
  finally
    LSHA3Tests.Free;
  end;
end;

end.
