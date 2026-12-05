{   Unicode tables unit.

    Copyright (c) 2013 by Inoussa OUEDRAOGO

    The source code is distributed under the Library GNU
    General Public License with the following modification:

        - object files and libraries linked into an application may be
          distributed without source code.

    If you didn't receive a copy of the file COPYING, contact:
          Free Software Foundation
          675 Mass Ave
          Cambridge, MA  02139
          USA

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

-------------------------------------------------------------------------------

  Overview of the Unicode Collation Algorithm(UCA) data layout :
  ============================================================

    The UCA data(see “TUCA_DataBook”) are organized into index data
    (see the “TUCA_DataBook” fields “BMP_Table1”, “BMP_Table2”,
    “OBMP_Table1” and “OBMP_Table2”) and actual properties data(see
    the “Props” field of  “TUCA_DataBook”). The index is a 3 level
    tables designed to minimize the overhaul data size. The
    properties’ data contain the actual (used) UCA’s properties
    for the customized code points(or sequence of code points)
    data (see TUCA_PropItemRec).
    To get the properties’ record of a code point, one goes
    through the index data to get its offset into the “Props”
    serialized data, see the “GetPropUCA” procedure.
    The “TUCA_PropItemRec” record, that represents the actual
    properties, contains a fixed part and a variable part. The
    fixed part is directly expressed as fields of the record :
      “WeightLength”, “ChildCount”, “Size”, “Flags”. The
    variable part depends on some values of the fixed part; For
    example “WeightLength” specify the number of weight[1] item,
    it can be zero or not null; The “Flags” fields does contains
    some bit states to indicate for example if the record’s owner,
    that is the target code point, is present(it is not always
    necessary to store the code point as you are required to have
    this information in the first place in order to get the
    “TUCA_PropItemRec” record).

    The data, as it is organized now, is as follow for each code point :
      * the fixed part is serialized,
      * if there are weight item array, they are serialized
          (see the "WeigthLength")
      * the code point is serialized (if needed)
      * the context[2] array is serialized
      * The children[3] record are serialized.

    The “Size” represent the size of the whole record, including its
    children records(see [3]). The “GetSelfOnlySize” returns the size
    of the queried record, excluding the size of its children.


    Notes :

    [1] : A weight item is an array of 3 words. A code point/sequence of code
          point may have zero or multiple items.

    [2] :  There are characters(mostly japanese ones) that do not have their
           own weighs; There inherit the weights of the preceding character
           in the string that you will be evaluating.
    [3] :  Some unicode characters are expressed using more than one code point.
           In that case the properties records are serialized as a trie. The
           trie data structure is useful when many characters’ expression have
           the same starting code point(s).

    [4] TUCA_PropItemRec serialization :
            TUCA_PropItemRec :
              WeightLength, ChildCount, Size, Flags [weight item array]
    [Code Point] [Context data]
              [Child 0] [Child 1] .. [Child n]

        each [Child k] is a TUCA_PropItemRec.
}

unit System.Internal.UnicodeData;
  {$mode delphi}
  {$H+}
  {$PACKENUM 1}
  {$warn 4056 off}  //Conversion between ordinals and pointers is not portable
  {$DEFINE HAS_PUSH}
  {$DEFINE HAS_COMPARE_BYTE}
  {$DEFINE INLINE_SUPPORT_PRIVATE_VARS}
  {$DEFINE HAS_UNALIGNED}


{$SCOPEDENUMS ON}
{$pointermath on}
{$define USE_INLINE}
{ $define uni_debug}

interface

{$IF not Declared(reCodesetConversion)}
  const reCodesetConversion = reRangeError;
{$IFEND reCodesetConversion}

{$IF not Declared(DirectorySeparator)}
    const DirectorySeparator = '\';

{$IFEND DirectorySeparator}

const
  MAX_WORD = High(Word);
  LOW_SURROGATE_BEGIN  = Word($DC00);
  LOW_SURROGATE_END    = Word($DFFF);

  HIGH_SURROGATE_BEGIN = Word($D800);
  HIGH_SURROGATE_END   = Word($DBFF);
  HIGH_SURROGATE_COUNT = HIGH_SURROGATE_END - HIGH_SURROGATE_BEGIN + 1;
  UCS4_HALF_BASE       = LongWord($10000);
  UCS4_HALF_MASK       = Word($3FF);
  MAX_LEGAL_UTF32      = $10FFFF;

const
    // Unicode General Category
    UGC_UppercaseLetter         = 0;
    UGC_LowercaseLetter         = 1;
    UGC_TitlecaseLetter         = 2;
    UGC_ModifierLetter          = 3;
    UGC_OtherLetter             = 4;

    UGC_NonSpacingMark          = 5;
    UGC_CombiningMark           = 6;
    UGC_EnclosingMark           = 7;

    UGC_DecimalNumber           = 8;
    UGC_LetterNumber            = 9;
    UGC_OtherNumber             = 10;

    UGC_ConnectPunctuation      = 11;
    UGC_DashPunctuation         = 12;
    UGC_OpenPunctuation         = 13;
    UGC_ClosePunctuation        = 14;
    UGC_InitialPunctuation      = 15;
    UGC_FinalPunctuation        = 16;
    UGC_OtherPunctuation        = 17;

    UGC_MathSymbol              = 18;
    UGC_CurrencySymbol          = 19;
    UGC_ModifierSymbol          = 20;
    UGC_OtherSymbol             = 21;

    UGC_SpaceSeparator          = 22;
    UGC_LineSeparator           = 23;
    UGC_ParagraphSeparator      = 24;

    UGC_Control                 = 25;
    UGC_Format                  = 26;
    UGC_Surrogate               = 27;
    UGC_PrivateUse              = 28;
    UGC_Unassigned              = 29;

// Names

  UnicodeCategoryNames: array[0..29] of string[2] = (
    'Lu',
    'Ll',
    'Lt',
    'Lm',
    'Lo',
    'Mn',
    'Mc',
    'Me',
    'Nd',
    'Nl',
    'No',
    'Pc',
    'Pd',
    'Ps',
    'Pe',
    'Pi',
    'Pf',
    'Po',
    'Sm',
    'Sc',
    'Sk',
    'So',
    'Zs',
    'Zl',
    'Zp',
    'Cc',
    'Cf',
    'Cs',
    'Co',
    'Cn'
    );

type

  TUInt24Rec = packed record
  public
    a, b, c : Byte;
  public
    property byte0 : Byte read a write a;
    property byte1 : Byte read b write b;
    property byte2 : Byte read c write c;
  public
    class operator Implicit(a : TUInt24Rec) : Cardinal;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Implicit(a : TUInt24Rec) : LongInt;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Implicit(a : TUInt24Rec) : Word;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Implicit(a : TUInt24Rec) : Byte;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Implicit(a : Cardinal) : TUInt24Rec;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Equal(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}

    class operator Equal(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Equal(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}

    class operator Equal(a : TUInt24Rec; b : LongInt): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Equal(a : LongInt; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}

    class operator Equal(a : TUInt24Rec; b : Word): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Equal(a : Word; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}

    class operator Equal(a : TUInt24Rec; b : Byte): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator Equal(a : Byte; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}

    class operator NotEqual(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator NotEqual(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator NotEqual(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThan(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThan(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThan(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThanOrEqual(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThanOrEqual(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator GreaterThanOrEqual(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThan(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThan(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThan(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThanOrEqual(a, b: TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThanOrEqual(a : TUInt24Rec; b : Cardinal): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
    class operator LessThanOrEqual(a : Cardinal; b : TUInt24Rec): Boolean;{$ifdef USE_INLINE}inline;{$ENDIF}
  end;

  UInt24 = TUInt24Rec;
  PUInt24 = ^UInt24;

const
  ZERO_UINT24 : UInt24 =
    (a : 0; b : 0; c : 0;);

type
  PUC_Prop = ^TUC_Prop;

  { TUC_Prop }

  { On alignment-sensitive targets, at least some of them, assembler uses to forcibly align data >1 byte.
    This breaks intended layout of initialized constants/variables.
    A proper solution is to patch compiler to emit always unaligned directives for words/dwords/etc,
    but for now just declare this record as "unpacked". This causes bloat, but it's better than having
    entire unit not working at all. }
  TUC_Prop = {$ifndef FPC_REQUIRES_PROPER_ALIGNMENT}packed{$endif} record
  private
    function GetCategory : Byte;inline;
    procedure SetCategory(AValue : Byte);
    function GetWhiteSpace : Boolean;inline;
    procedure SetWhiteSpace(AValue : Boolean);
    function GetHangulSyllable : Boolean;inline;
    procedure SetHangulSyllable(AValue : Boolean);
    function GetNumericValue: Double;inline;
    function GetUnifiedIdeograph : Boolean;inline;
  public //Shortned names
    C  : Byte;      //CategoryData
    C3 : Byte;      //Canonical Combining Class
    N  : Byte;      //NumericIndex
    UC : UInt24;    //SimpleUpperCase
    LC : UInt24;    //SimpleLowerCase
    D  : SmallInt;  //DecompositionID
  public
    property CategoryData : Byte read C write C;
    property NumericIndex    : Byte read N write N;
    property SimpleUpperCase : UInt24 read UC write UC;
    property SimpleLowerCase : UInt24 read LC write LC;
    property DecompositionID : SmallInt read D write D;
  public
    property Category : Byte read GetCategory write SetCategory;
    property WhiteSpace : Boolean read GetWhiteSpace write SetWhiteSpace;
    property HangulSyllable : Boolean read GetHangulSyllable write SetHangulSyllable;
    property UnifiedIdeograph : Boolean read GetUnifiedIdeograph;
    property NumericValue : Double read GetNumericValue;
  end;

type
  TUCA_PropWeights = packed record
    Weights  : array[0..2] of Word;
  end;
  PUCA_PropWeights = ^TUCA_PropWeights;


  TUCA_PropItemContextRec = packed record
  public
    CodePointCount : Byte;
    WeightCount    : Byte;
  public
    function GetCodePoints() : PUInt24;inline;
    function GetWeights() : PUCA_PropWeights;inline;
  end;
  PUCA_PropItemContextRec = ^TUCA_PropItemContextRec;

  PUCA_PropItemContextTreeNodeRec = ^TUCA_PropItemContextTreeNodeRec;
  TUCA_PropItemContextTreeNodeRec = packed record
  public
    Left    : Word;
    Right   : Word;
    Data    : TUCA_PropItemContextRec;
  public
    function GetLeftNode() : PUCA_PropItemContextTreeNodeRec;inline;
    function GetRightNode() : PUCA_PropItemContextTreeNodeRec;inline;
  end;


  { TUCA_PropItemContextTreeRec }

  TUCA_PropItemContextTreeRec = packed record
  public
    Size : UInt24;
  public
    function GetData:PUCA_PropItemContextTreeNodeRec;inline;
    property Data : PUCA_PropItemContextTreeNodeRec read GetData;

    function Find(
      const AChars     : PUInt24;
      const ACharCount : Integer;
      out   ANode      : PUCA_PropItemContextTreeNodeRec
    ) : Boolean;
  end;
  PUCA_PropItemContextTreeRec = ^TUCA_PropItemContextTreeRec;

  { TUCA_PropItemRec }

  TUCA_PropItemRec = packed record
  private
    const FLAG_VALID      = 0;
    const FLAG_CODEPOINT  = 1;
    const FLAG_CONTEXTUAL = 2;
    const FLAG_DELETION   = 3;
    const FLAG_COMPRESS_WEIGHT_1 = 6;
    const FLAG_COMPRESS_WEIGHT_2 = 7;
  private
    function GetCodePoint() : UInt24;inline;
  public
    WeightLength : Byte;
    ChildCount   : Byte;
    Size         : Word;
    Flags        : Byte;
  public
    function HasCodePoint() : Boolean;inline;
    property CodePoint : UInt24 read GetCodePoint;
    //Weights    : array[0..WeightLength] of TUCA_PropWeights;

    function IsValid() : Boolean;inline;
    //function GetWeightArray() : PUCA_PropWeights;inline;
    procedure GetWeightArray(ADest : PUCA_PropWeights);
    function GetSelfOnlySize() : Cardinal;inline;

    function GetContextual() : Boolean;inline;
    property Contextual : Boolean read GetContextual;
    function GetContext() : PUCA_PropItemContextTreeRec;

    function IsDeleted() : Boolean;inline;
    function IsWeightCompress_1() : Boolean;inline;
    function IsWeightCompress_2() : Boolean;inline;
  end;
  PUCA_PropItemRec = ^TUCA_PropItemRec;

  TUCA_VariableKind = (
    ucaShifted, ucaNonIgnorable, ucaBlanked, ucaShiftedTrimmed,
    ucaIgnoreSP // This one is not implemented !
  );

  TCollationName = array[0..(128-1)] of Byte;
  TCollationVersion = TCollationName;

  PUCA_DataBook = ^TUCA_DataBook;
  TUCA_DataBook = record
  public
    Base               : PUCA_DataBook;
    Version            : TCollationVersion;
    CollationName      : TCollationName;
    VariableWeight     : TUCA_VariableKind;
    Backwards          : array[0..3] of Boolean;
    BMP_Table1         : PByte;
    BMP_Table2         : PUInt24;
    OBMP_Table1        : PWord;
    OBMP_Table2        : PUInt24;
    PropCount          : Integer;
    Props              : PUCA_PropItemRec;
    VariableLowLimit   : Word;
    VariableHighLimit  : Word;
    NoNormalization    : Boolean;
    ComparisonStrength : Byte;
    Dynamic            : Boolean;
  public
    function IsVariable(const AWeight : PUCA_PropWeights) : Boolean; inline;
  end;

  TUnicodeStringArray = array of UnicodeString;
  TCollationTableItem = record
    Collation : PUCA_DataBook;
    Aliases   : TUnicodeStringArray;
  end;
  PCollationTableItem = ^TCollationTableItem;

  TCollationTableItemArray = array of TCollationTableItem;

  { TCollationTable }

  TCollationTable = record
  private
    FItems : TCollationTableItemArray;
    FCount : Integer;
  private
    function GetCapacity : Integer;
    function GetCount : Integer;
    function GetItem(const AIndex : Integer) : PCollationTableItem;
    procedure Grow();
    procedure ClearItem(AItem : PCollationTableItem);
    procedure AddAlias(
      AItem  : PCollationTableItem;
      AAlias : UnicodeString
    );overload;
  public
    class function NormalizeName(AName : UnicodeString) : UnicodeString;static;
    procedure Clear();
    function IndexOf(AName : UnicodeString) : Integer;overload;
    function IndexOf(ACollation : PUCA_DataBook) : Integer;overload;
    function Find(AName : UnicodeString) : PCollationTableItem;overload;
    function Find(ACollation : PUCA_DataBook) : PCollationTableItem;overload;
    function Add(ACollation : PUCA_DataBook) : Integer;
    function AddAlias(AName, AAlias : UnicodeString) : Boolean;overload;
    function Remove(AIndex : Integer) : PUCA_DataBook;
    property Item[const AIndex : Integer] : PCollationTableItem read GetItem;default;
    property Count : Integer read GetCount;
    property Capacity : Integer read GetCapacity;
  end;

  TCollationField = (
    BackWard, VariableLowLimit, VariableHighLimit, Alternate, Normalization,
    Strength
  );
  TCollationFields = set of TCollationField;

const
  ROOT_COLLATION_NAME = 'DUCET';
  ERROR_INVALID_CODEPOINT_SEQUENCE = 1;

  procedure FromUCS4(const AValue : UCS4Char; out AHighS, ALowS : UnicodeChar);
  function ToUCS4(const AHighS, ALowS : UnicodeChar) : UCS4Char;inline;
  function UnicodeIsSurrogatePair(
    const AHighSurrogate,
          ALowSurrogate   : UnicodeChar
  ) : Boolean;inline;
  function UnicodeIsHighSurrogate(const AValue : UnicodeChar) : Boolean;inline;
  function UnicodeIsLowSurrogate(const AValue : UnicodeChar) : Boolean;inline;
  function UnicodeToUpper(
    const AString                : UnicodeString;
    const AIgnoreInvalidSequence : Boolean;
    out   AResultString          : UnicodeString
  ) : Integer;
  function UnicodeToLower(
    const AString                : UnicodeString;
    const AIgnoreInvalidSequence : Boolean;
    out   AResultString          : UnicodeString
  ) : Integer;

  function GetProps(const ACodePoint : Word) : PUC_Prop;overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  function GetProps(const AHighS, ALowS : UnicodeChar): PUC_Prop;overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  function GetProps(const ACodePoint : Cardinal) : PUC_Prop;overload;inline;
  function GetPropUCA(const AHighS, ALowS : UnicodeChar; const ABook : PUCA_DataBook): PUCA_PropItemRec; overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  function GetPropUCA(const AChar : UnicodeChar; const ABook : PUCA_DataBook) : PUCA_PropItemRec; overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}


  function NormalizeNFD(const AString : UnicodeString) : UnicodeString;inline;overload;
  function NormalizeNFD(const AStr : PUnicodeChar; ALength : SizeInt) : UnicodeString;overload;
  procedure CanonicalOrder(var AString : UnicodeString);inline;overload;
  procedure CanonicalOrder(AStr : PUnicodeChar; const ALength : SizeInt);overload;

type
  TUCASortKeyItem = Word;
  TUCASortKey = array of TUCASortKeyItem;
  TCategoryMask = set of 0..31;
const
  DEFAULT_UCA_COMPARISON_STRENGTH = 3;

  function ComputeSortKey(
    const AString    : UnicodeString;
    const ACollation : PUCA_DataBook
  ) : TUCASortKey;inline;overload;
  function ComputeSortKey(
    const AStr       : PUnicodeChar;
    const ALength    : SizeInt;
    const ACollation : PUCA_DataBook
  ) : TUCASortKey;overload;
  function CompareSortKey(const A, B : TUCASortKey) : Integer;overload;
  function CompareSortKey(const A : TUCASortKey; const B : array of Word) : Integer;overload;
  function IncrementalCompareString(
    const AStrA      : PUnicodeChar;
    const ALengthA   : SizeInt;
    const AStrB      : PUnicodeChar;
    const ALengthB   : SizeInt;
    const ACollation : PUCA_DataBook
  ) : Integer;overload;
  function IncrementalCompareString(
    const AStrA,
          AStrB      : UnicodeString;
    const ACollation : PUCA_DataBook
  ) : Integer;inline;overload;
  function FilterString(
    const AStr          : PUnicodeChar;
    const ALength       : SizeInt;
    const AExcludedMask : TCategoryMask
  ) : UnicodeString;overload;
  function FilterString(
    const AStr          : UnicodeString;
    const AExcludedMask : TCategoryMask
  ) : UnicodeString;overload;inline;

  function RegisterCollation(const ACollation : PUCA_DataBook) : Boolean;overload;
  function RegisterCollation(
    const ACollation : PUCA_DataBook;
    const AAliasList : array of UnicodeString
  ) : Boolean;overload;
  function RegisterCollation(
     ADirectory, ALanguage : UnicodeString
  ) : Boolean;overload;
  function AddAliasCollation(
    ACollation : PUCA_DataBook;
    AALias     : UnicodeString
  ) : Boolean;
  function UnregisterCollation(AName : UnicodeString): Boolean;
  procedure UnregisterCollations(const AFreeDynamicCollations : Boolean);
  function FindCollation(AName : UnicodeString): PUCA_DataBook;overload;
  function FindCollation(const AIndex : Integer): PUCA_DataBook;overload;
  function GetCollationCount() : Integer;
  procedure PrepareCollation(
          ACollation     : PUCA_DataBook;
    const ABaseName      : UnicodeString;
    const AChangedFields : TCollationFields
  );
  function LoadCollation(
    const AData       : Pointer;
    const ADataLength : Integer;
    var   AAliases    : TUnicodeStringArray
  ) : PUCA_DataBook;overload;
  function LoadCollation(
    const AData       : Pointer;
    const ADataLength : Integer
  ) : PUCA_DataBook;overload;
  function LoadCollation(
    const AFileName : UnicodeString;
    var   AAliases  : TUnicodeStringArray
  ) : PUCA_DataBook;overload;
  function LoadCollation(
    const AFileName : UnicodeString
  ) : PUCA_DataBook;overload;
  function LoadCollation(
    const ADirectory,
          ALanguage : UnicodeString;
    var   AAliases  : TUnicodeStringArray
  ) : PUCA_DataBook;overload;
  function LoadCollation(
    const ADirectory,
          ALanguage : UnicodeString
  ) : PUCA_DataBook;overload;
  procedure FreeCollation(AItem : PUCA_DataBook);

type
  TSetOfByte = set of Byte;

  function BytesToString(
    const ABytes       : array of Byte;
    const AValideChars : TSetOfByte
  ) : UnicodeString;
  function BytesToName(
    const ABytes : array of Byte
  ) : UnicodeString;

type
  TEndianKind = (Little, Big);
const
  ENDIAN_SUFFIX : array[TEndianKind] of UnicodeString = ('le','be');
  ENDIAN_NATIVE     = TEndianKind.Little;
  ENDIAN_NON_NATIVE = TEndianKind.Big;

resourcestring
  SCollationNotFound = 'Collation not found : "%s".';

implementation

type

  TCardinalRec = packed record
    byte0, byte1, byte2, byte3 : Byte;
  end;

  TWordRec = packed record
    byte0, byte1 : Byte;
  end;

const
  BYTES_OF_VALID_NAME_CHARS : set of Byte = [
    Ord('a')..Ord('z'), Ord('A')..Ord('Z'), Ord('-'),Ord('_')
  ];

function BytesToString(
  const ABytes       : array of Byte;
  const AValideChars : TSetOfByte
) : UnicodeString;
var
  c, i, rl : Integer;
  pr : PWord;
begin
  rl := 0;
  c := Length(ABytes);
  if (c > 0) then begin
    for i := 0 to c-1 do begin
      if not(ABytes[i] in AValideChars) then
        break;
      rl := rl+1;
    end;
  end;
  SetLength(Result,rl);
  if (rl > 0) then begin
    pr := PWord(@Result[1]);
    for i := 0 to rl-1 do begin
      pr^ := ABytes[i];
      Inc(pr);
    end;
  end;
end;

function BytesToName(
  const ABytes : array of Byte
) : UnicodeString;
begin
  Result := BytesToString(ABytes,BYTES_OF_VALID_NAME_CHARS);
end;

{ TCollationTable }

function TCollationTable.GetCapacity : Integer;
begin
  Result := Length(FItems);
end;

function TCollationTable.GetCount : Integer;
begin
  if (FCount < 0) or (Length(FItems) < 1) or (FCount > Length(FItems)) then
    FCount := 0;
  Result := FCount;
end;

function TCollationTable.GetItem(const AIndex : Integer) : PCollationTableItem;
begin
  if (AIndex < 0) or (AIndex >= Count) then
    Error(reRangeError);
  Result := @FItems[AIndex];
end;

procedure TCollationTable.Grow();
var
  c0, c1 : Integer;
begin
  c0 := Length(FItems);
  if (c0 < 1) then begin
    c0 := 1;
    if (FCount < 0) then
      FCount := 0;
  end;
  c1 := 2*c0;
  c0 := Length(FItems);
  SetLength(FItems,c1);
  FillChar(FItems[c0],((c1-c0)*SizeOf(TCollationTableItem)),#0);
end;

procedure TCollationTable.ClearItem(AItem : PCollationTableItem);
begin
  if (AItem = nil) then
    exit;
  AItem^.Collation := nil;
  SetLength(AItem^.Aliases,0);
end;

procedure TCollationTable.AddAlias(
  AItem  : PCollationTableItem;
  AAlias : UnicodeString
);
var
  n : UnicodeString;
  c, i : Integer;
begin
  n := NormalizeName(AAlias);
  if (n = '') then
    exit;
  c := Length(AItem^.Aliases);
  if (c > 0) then begin
    for i := 0 to c-1 do begin
      if (AItem^.Aliases[i] = n) then
        exit;
    end;
  end;
  SetLength(AItem^.Aliases,(c+1));
  AItem^.Aliases[c] := n;
end;

class function TCollationTable.NormalizeName(
  AName : UnicodeString
) : UnicodeString;
var
  r : UnicodeString;
  c, i, rl : Integer;
  cx : Word;
begin
  c := Length(AName);
  rl := 0;
  SetLength(r,c);
  for i := 1 to c do begin
    case Ord(AName[i]) of
      Ord('a')..Ord('z') : cx := Ord(AName[i]);
      Ord('A')..Ord('Z') : cx := Ord(AName[i])+(Ord('a')-Ord('A'));
      Ord('0')..Ord('9'),
      Ord('-'), Ord('_') : cx := Ord(AName[i]);
      else
        cx := 0;
    end;
    if (cx > 0) then begin
      rl := rl+1;
      r[rl] := UnicodeChar(cx);
    end;
  end;
  SetLength(r,rl);
  Result := r;
end;

procedure TCollationTable.Clear();
var
  p : PCollationTableItem;
  i : Integer;
begin
  if (Count < 1) then
    exit;
  p := @FItems[0];
  for i := 0 to Count-1 do begin;
    ClearItem(p);
    Inc(p);
  end;
  FCount := 0;
end;

function TCollationTable.IndexOf(AName : UnicodeString) : Integer;
var
  c, i, k : Integer;
  p : PCollationTableItem;
  n : UnicodeString;
begin
  c := Count;
  if (c > 0) then begin
    // Names
    n := NormalizeName(AName);
    p := @FItems[0];
    for i := 0 to c-1 do begin
      if (Length(p^.Aliases) > 0) and (p^.Aliases[0] = n) then
        exit(i);
      Inc(p);
    end;
    // Aliases
    p := @FItems[0];
    for i := 0 to c-1 do begin
      if (Length(p^.Aliases) > 1) then begin
        for k := 1 to Length(p^.Aliases)-1 do begin
          if (p^.Aliases[k] = n) then
            exit(i);
        end;
      end;
      Inc(p);
    end;
  end;
  Result := -1;
end;

function TCollationTable.IndexOf(ACollation : PUCA_DataBook) : Integer;
var
  c, i : Integer;
  p : PCollationTableItem;
begin
  c := Count;
  if (c > 0) then begin
    p := @FItems[0];
    for i := 0 to c-1 do begin
      if (p^.Collation = ACollation) then
        exit(i);
      Inc(p);
    end;
  end;
  Result := -1;
end;

function TCollationTable.Find(AName : UnicodeString) : PCollationTableItem;
var
  i : Integer;
begin
  i := IndexOf(AName);
  if (i >= 0) then
    Result := @FItems[i]
  else
    Result := nil;
end;

function TCollationTable.Find(ACollation : PUCA_DataBook) : PCollationTableItem;
var
  i : Integer;
begin
  i := IndexOf(ACollation);
  if (i >= 0) then
    Result := @FItems[i]
  else
    Result := nil;
end;

function TCollationTable.Add(ACollation : PUCA_DataBook) : Integer;
var
  c : Integer;
  p : PCollationTableItem;
begin
  Result := IndexOf(ACollation);
  if (Result < 0) then begin
    c := Count;
    if (c >= Capacity) then
      Grow();
    p := @FItems[c];
    p^.Collation := ACollation;
    SetLength(p^.Aliases,1);
    p^.Aliases[0] := NormalizeName(BytesToName(ACollation^.CollationName));
    FCount := FCount+1;
    Result := c;
  end;
end;

function TCollationTable.AddAlias(AName, AAlias : UnicodeString) : Boolean;
var
  p : PCollationTableItem;
begin
  p := Find(AName);
  Result := (p <> nil);
  if Result then
    AddAlias(p,AAlias);
end;

function TCollationTable.Remove(AIndex : Integer) : PUCA_DataBook;
var
  p, q : PCollationTableItem;
  c, i : Integer;
begin
  if (AIndex < 0) or (AIndex >= Count) then
    Error(reRangeError);
  p := @FItems[AIndex];
  Result := p^.Collation;
  ClearItem(p);
  c := Count;
  if (AIndex < (c-1)) then begin
    for i := AIndex+1 to c-1 do begin
      q := p;
      Inc(p);
      Move(p^,q^,SizeOf(TCollationTableItem));
    end;
    FillChar(p^,SizeOf(TCollationTableItem),#0);
  end;
  FCount := FCount-1;
end;

{ TUInt24Rec }

class operator TUInt24Rec.Implicit(a : TUInt24Rec) : Cardinal;
begin
  TCardinalRec(Result).byte0 := a.byte0;
  TCardinalRec(Result).byte1 := a.byte1;
  TCardinalRec(Result).byte2 := a.byte2;
  TCardinalRec(Result).byte3 := 0;
end;

class operator TUInt24Rec.Implicit(a : TUInt24Rec) : LongInt;
begin
  Result := Cardinal(a);
end;

class operator TUInt24Rec.Implicit(a : TUInt24Rec) : Word;
begin
{$IFOPT R+}
  if (a > $FFFF) then
    Error(reIntOverflow);
{$ENDIF R+}
  TWordRec(Result).byte0 := a.byte0;
  TWordRec(Result).byte1 := a.byte1;
end;

class operator TUInt24Rec.Implicit(a : TUInt24Rec) : Byte;
begin
{$IFOPT R+}
  if (a > $FF) then
    Error(reIntOverflow);
{$ENDIF R+}
  Result := a.byte0;
end;

class operator TUInt24Rec.Implicit(a : Cardinal) : TUInt24Rec;
begin
{$IFOPT R+}
  if (a > $FFFFFF) then
    Error(reIntOverflow);
{$ENDIF R+}
  Result.byte0 := TCardinalRec(a).byte0;
  Result.byte1 := TCardinalRec(a).byte1;
  Result.byte2 := TCardinalRec(a).byte2;
end;

class operator TUInt24Rec.Equal(a, b : TUInt24Rec) : Boolean;
begin
  Result := (a.byte0 = b.byte0) and (a.byte1 = b.byte1) and (a.byte2 = b.byte2);
end;

class operator TUInt24Rec.Equal(a : TUInt24Rec; b : Cardinal) : Boolean;
begin
  Result := (TCardinalRec(b).byte3 = 0) and
            (a.byte0 = TCardinalRec(b).byte0) and
            (a.byte1 = TCardinalRec(b).byte1) and
            (a.byte2 = TCardinalRec(b).byte2);
end;

class operator TUInt24Rec.Equal(a : Cardinal; b : TUInt24Rec) : Boolean;
begin
  Result := (b = a);
end;

class operator TUInt24Rec.Equal(a : TUInt24Rec; b : LongInt) : Boolean;
begin
  Result := (LongInt(a) = b);
end;

class operator TUInt24Rec.Equal(a : LongInt; b : TUInt24Rec) : Boolean;
begin
  Result := (b = a);
end;

class operator TUInt24Rec.Equal(a : TUInt24Rec; b : Word) : Boolean;
begin
  Result := (a.byte2 = 0) and
            (a.byte0 = TWordRec(b).byte0) and
            (a.byte1 = TWordRec(b).byte1);
end;

class operator TUInt24Rec.Equal(a : Word; b : TUInt24Rec) : Boolean;
begin
  Result := (b = a);
end;

class operator TUInt24Rec.Equal(a : TUInt24Rec; b : Byte) : Boolean;
begin
  Result := (a.byte2 = 0) and
            (a.byte1 = 0) and
            (a.byte0 = b);
end;

class operator TUInt24Rec.Equal(a : Byte; b : TUInt24Rec) : Boolean;
begin
  Result := (b = a);
end;

class operator TUInt24Rec.NotEqual(a, b : TUInt24Rec) : Boolean;
begin
  Result := (a.byte0 <> b.byte0) or (a.byte1 <> b.byte1) or (a.byte2 <> b.byte2);
end;

class operator TUInt24Rec.NotEqual(a : TUInt24Rec; b : Cardinal) : Boolean;
begin
  Result := (TCardinalRec(b).byte3 <> 0) or
            (a.byte0 <> TCardinalRec(b).byte0) or
            (a.byte1 <> TCardinalRec(b).byte1) or
            (a.byte2 <> TCardinalRec(b).byte2);
end;

class operator TUInt24Rec.NotEqual(a : Cardinal; b : TUInt24Rec) : Boolean;
begin
  Result := (b <> a);
end;

class operator TUInt24Rec.GreaterThan(a, b: TUInt24Rec): Boolean;
begin
  Result := (a.byte2 > b.byte2) or
            ((a.byte2 = b.byte2) and (a.byte1 > b.byte1)) or
            ((a.byte2 = b.byte2) and (a.byte1 = b.byte1) and (a.byte0 > b.byte0));
end;

class operator TUInt24Rec.GreaterThan(a: TUInt24Rec; b: Cardinal): Boolean;
begin
  Result := Cardinal(a) > b;
end;

class operator TUInt24Rec.GreaterThan(a: Cardinal; b: TUInt24Rec): Boolean;
begin
  Result := a > Cardinal(b);
end;

class operator TUInt24Rec.GreaterThanOrEqual(a, b: TUInt24Rec): Boolean;
begin
  Result := (a.byte2 > b.byte2) or
            ((a.byte2 = b.byte2) and (a.byte1 > b.byte1)) or
            ((a.byte2 = b.byte2) and (a.byte1 = b.byte1) and (a.byte0 >= b.byte0));
end;

class operator TUInt24Rec.GreaterThanOrEqual(a: TUInt24Rec; b: Cardinal): Boolean;
begin
  Result := Cardinal(a) >= b;
end;

class operator TUInt24Rec.GreaterThanOrEqual(a: Cardinal; b: TUInt24Rec): Boolean;
begin
  Result := a >= Cardinal(b);
end;

class operator TUInt24Rec.LessThan(a, b: TUInt24Rec): Boolean;
begin
  Result := (b > a);
end;

class operator TUInt24Rec.LessThan(a: TUInt24Rec; b: Cardinal): Boolean;
begin
  Result := Cardinal(a) < b;
end;

class operator TUInt24Rec.LessThan(a: Cardinal; b: TUInt24Rec): Boolean;
begin
  Result := a < Cardinal(b);
end;

class operator TUInt24Rec.LessThanOrEqual(a, b: TUInt24Rec): Boolean;
begin
  Result := (b >= a);
end;

class operator TUInt24Rec.LessThanOrEqual(a: TUInt24Rec; b: Cardinal): Boolean;
begin
  Result := Cardinal(a) <= b;
end;

class operator TUInt24Rec.LessThanOrEqual(a: Cardinal; b: TUInt24Rec): Boolean;
begin
  Result := a <= Cardinal(b);
end;

type
  TBitOrder = 0..7;
function IsBitON(const AData : Byte; const ABit : TBitOrder) : Boolean ;inline;
begin
  Result := ( ( AData and ( 1 shl ABit ) ) <> 0 );
end;

procedure SetBit(var AData : Byte; const ABit : TBitOrder; const AValue : Boolean);inline;
begin
  if AValue then
    AData := AData or (1 shl (ABit mod 8))
  else
    AData := AData and ( not ( 1 shl ( ABit mod 8 ) ) );
end;

{$IFNDEF HAS_COMPARE_BYTE}
function  CompareByte(const A, B; ALength : SizeInt):SizeInt;
var
  pa, pb : PByte;
  i : Integer;
begin
  if (ALength < 1) then
    exit(0);
  pa := PByte(@A);
  pb := PByte(@B);
  if (pa = pb) then
    exit(0);
  for i := 1 to ALength do begin
    if (pa^ <> pb^) then
      exit(i);
    pa := pa+1;
    pb := pb+1;
  end;
  Result := 0;
end;
{$ENDIF HAS_COMPARE_BYTE}

function IndexInArrayDWord(const ABuffer : array of DWord; AItem : DWord) : SizeInt;
var
  c, i : Integer;
  p : PDWord;
begin
  Result := -1;
  c := Length(ABuffer);
  if (c < 1) then
    exit;
  p := @ABuffer[Low(ABuffer)];
  for i := 1 to c do begin
    if (p^ = AItem) then begin
      Result := i-1;
      break;
    end;
    p := p+1;
  end;
end;

var
  CollationTable : TCollationTable;
function IndexOfCollation(AName : UnicodeString) : Integer;
begin
  Result := CollationTable.IndexOf(AName);
end;

function RegisterCollation(const ACollation : PUCA_DataBook) : Boolean;
begin
  Result := RegisterCollation(ACollation,[]);
end;

function RegisterCollation(
  const ACollation : PUCA_DataBook;
  const AAliasList : array of UnicodeString
) : Boolean;
var
  i : Integer;
  p : PCollationTableItem;
begin
  Result := (CollationTable.IndexOf(BytesToName(ACollation^.CollationName)) = -1);
  if Result then begin
    i := CollationTable.Add(ACollation);
    if (Length(AAliasList) > 0) then begin
      p := CollationTable[i];
      for i := Low(AAliasList) to High(AAliasList) do
        CollationTable.AddAlias(p,AAliasList[i]);
    end;
  end;
end;

function RegisterCollation(ADirectory, ALanguage : UnicodeString) : Boolean;
var
  cl : PUCA_DataBook;
  al : TUnicodeStringArray;
begin
  al := nil;
  cl := LoadCollation(ADirectory,ALanguage,al);
  if (cl = nil) then
    exit(False);
  try
    Result := RegisterCollation(cl,al);
  except
    FreeCollation(cl);
    raise;
  end;
  if not Result then
    FreeCollation(cl);
end;

function AddAliasCollation(
  ACollation : PUCA_DataBook;
  AALias     : UnicodeString
) : Boolean;
var
  p : PCollationTableItem;
begin
  Result := False;
  if (ACollation <> nil) then begin
    p := CollationTable.Find(ACollation);
    if (p <> nil) then begin
      CollationTable.AddAlias(p,AALias);
      Result := True;
    end;
  end;
end;

function UnregisterCollation(AName : UnicodeString): Boolean;
var
  i : Integer;
begin
  i := CollationTable.IndexOf(AName);
  Result := (i >= 0);
  if Result then
    CollationTable.Remove(i);
end;

procedure UnregisterCollations(const AFreeDynamicCollations : Boolean);
var
  i : Integer;
  p : PCollationTableItem;
begin
  if AFreeDynamicCollations then begin
    for i := 0 to CollationTable.Count-1 do begin
      p := CollationTable[i];
      if p^.Collation.Dynamic then begin
        FreeCollation(p^.Collation);
        p^.Collation := nil;
      end;
    end;
  end;
  CollationTable.Clear();
end;

function FindCollation(AName : UnicodeString): PUCA_DataBook;overload;
var
  p : PCollationTableItem;
begin
  p := CollationTable.Find(AName);
  if (p <> nil) then
    Result := p^.Collation
  else
    Result := nil;
end;

function GetCollationCount() : Integer;
begin
  Result := CollationTable.Count;
end;

function FindCollation(const AIndex : Integer): PUCA_DataBook;overload;
var
  p : PCollationTableItem;
begin
  p := CollationTable[AIndex];
  if (p <> nil) then
    Result := p^.Collation
  else
    Result := nil;
end;


procedure PrepareCollation(
        ACollation     : PUCA_DataBook;
  const ABaseName      : UnicodeString;
  const AChangedFields : TCollationFields
);
var
  s : UnicodeString;
  p, base : PUCA_DataBook;
begin
  if (ABaseName <> '') then
    s := ABaseName
  else
    s := ROOT_COLLATION_NAME;
  p := ACollation;
  base := FindCollation(s);
  if (base = nil) then
    Error(reCodesetConversion);
  p^.Base := base;
  if not(TCollationField.BackWard in AChangedFields) then
    p^.Backwards := base^.Backwards;
  if not(TCollationField.VariableLowLimit in AChangedFields) then
    p^.VariableLowLimit := base^.VariableLowLimit;
  if not(TCollationField.VariableHighLimit in AChangedFields) then
    p^.VariableLowLimit := base^.VariableHighLimit;
  if not(TCollationField.Alternate in AChangedFields) then
    p^.VariableWeight := base^.VariableWeight;
  if not(TCollationField.Normalization in AChangedFields) then
    p^.NoNormalization := base^.NoNormalization;
  if not(TCollationField.Strength in AChangedFields) then
    p^.ComparisonStrength := base^.ComparisonStrength;
end;

type
  TSerializedCollationHeader = packed record
    Base               : TCollationName;
    Version            : TCollationVersion;
    CollationName      : TCollationName;
    CollationAliases   : TCollationName; // ";" separated
    VariableWeight     : Byte;
    Backwards          : Byte;
    BMP_Table1Length   : DWord;
    BMP_Table2Length   : DWord;
    OBMP_Table1Length  : DWord;
    OBMP_Table2Length  : DWord;
    PropCount          : DWord;
    VariableLowLimit   : Word;
    VariableHighLimit  : Word;
    NoNormalization    : Byte;
    Strength           : Byte;
    ChangedFields      : Byte;
  end;
  PSerializedCollationHeader = ^TSerializedCollationHeader;

procedure FreeCollation(AItem : PUCA_DataBook);
var
  h : PSerializedCollationHeader;
begin
  if (AItem = nil) or not(AItem^.Dynamic) then
    exit;
  h := PSerializedCollationHeader(PtrUInt(AItem) + SizeOf(TUCA_DataBook));
  if (AItem^.BMP_Table1 <> nil) then
    FreeMem(AItem^.BMP_Table1,h^.BMP_Table1Length);
  if (AItem^.BMP_Table2 <> nil) then
    FreeMem(AItem^.BMP_Table2,h^.BMP_Table2Length);
  if (AItem^.OBMP_Table1 <> nil) then
    FreeMem(AItem^.OBMP_Table1,h^.OBMP_Table1Length);
  if (AItem^.OBMP_Table2 <> nil) then
    FreeMem(AItem^.OBMP_Table2,h^.OBMP_Table2Length);
  if (AItem^.Props <> nil) then
    FreeMem(AItem^.Props,h^.PropCount);
  FreeMem(AItem,(SizeOf(TUCA_DataBook)+SizeOf(TSerializedCollationHeader)));
end;

function ParseAliases(AStr : UnicodeString) : TUnicodeStringArray;
var
  r : TUnicodeStringArray;
  c, k, i : Integer;
  s : UnicodeString;
begin
  SetLength(r,0);
  c := Length(AStr);
  k := 1;
  for i := 1 to c do begin
    if (AStr[i] <> ';') then begin
      k := i;
      break;
    end;
  end;

  s := '';
  for i := 1 to c do begin
    if (AStr[i] = ';') then begin
      s := Copy(AStr,k,(i-k));
    end else if (i = c) then begin
      s := Copy(AStr,k,(i+1-k));
    end;
    if (s <> '') then begin
      SetLength(r,(Length(r)+1));
      r[High(r)] := s;
      s := '';
      k := i+1;
    end;
  end;
  Result := r;
end;

function LoadCollation(
  const AData       : Pointer;
  const ADataLength : Integer;
  var   AAliases    : TUnicodeStringArray
) : PUCA_DataBook;
var
  dataPointer : PByte;
  readedLength : LongInt;

  function ReadBuffer(ADest : Pointer; ALength : LongInt) : Boolean;
  begin
    Result := (readedLength + ALength) <= ADataLength;
    if not result then
      exit;
    Move(dataPointer^,ADest^,ALength);
    Inc(dataPointer,ALength);
    readedLength := readedLength + ALength;
  end;

var
  r : PUCA_DataBook;
  h : PSerializedCollationHeader;
  cfs : TCollationFields;
  i : Integer;
  baseName, s : UnicodeString;
begin
  Result := nil;
  readedLength := 0;
  AAliases := nil;
  dataPointer := AData;
  r := AllocMem((SizeOf(TUCA_DataBook)+SizeOf(TSerializedCollationHeader)));
  try
    h := PSerializedCollationHeader(PtrUInt(r) + SizeOf(TUCA_DataBook));
    if not ReadBuffer(h,SizeOf(TSerializedCollationHeader)) then
      exit;
    r^.Version := h^.Version;
    r^.CollationName := h^.CollationName;
    r^.VariableWeight := TUCA_VariableKind(h^.VariableWeight);
    r^.Backwards[0] := IsBitON(h^.Backwards,0);
    r^.Backwards[1] := IsBitON(h^.Backwards,1);
    r^.Backwards[2] := IsBitON(h^.Backwards,2);
    r^.Backwards[3] := IsBitON(h^.Backwards,3);
    if (h^.BMP_Table1Length > 0) then begin
      r^.BMP_Table1 := GetMemory(h^.BMP_Table1Length);
        if not ReadBuffer(r^.BMP_Table1,h^.BMP_Table1Length) then
          exit;
    end;
    if (h^.BMP_Table2Length > 0) then begin
      r^.BMP_Table2 := GetMemory(h^.BMP_Table2Length);
        if not ReadBuffer(r^.BMP_Table2,h^.BMP_Table2Length) then
          exit;
    end;
    if (h^.OBMP_Table1Length > 0) then begin
      r^.OBMP_Table1 := GetMemory(h^.OBMP_Table1Length);
        if not ReadBuffer(r^.OBMP_Table1,h^.OBMP_Table1Length) then
          exit;
    end;
    if (h^.OBMP_Table2Length > 0) then begin
      r^.OBMP_Table2 := GetMemory(h^.OBMP_Table2Length);
        if not ReadBuffer(r^.OBMP_Table2,h^.OBMP_Table2Length) then
          exit;
    end;
    r^.PropCount := h^.PropCount;
    if (h^.PropCount > 0) then begin
      r^.Props := GetMemory(h^.PropCount);
        if not ReadBuffer(r^.Props,h^.PropCount) then
          exit;
    end;
    r^.VariableLowLimit := h^.VariableLowLimit;
    r^.VariableHighLimit := h^.VariableHighLimit;
    r^.NoNormalization := (h^.NoNormalization <> 0);
    r^.ComparisonStrength := h^.Strength;

    cfs := [];
    for i := Ord(Low(TCollationField)) to Ord(High(TCollationField)) do begin
      if IsBitON(h^.ChangedFields,i) then
        cfs := cfs + [TCollationField(i)];
    end;
    baseName := BytesToName(h^.Base);
    if (baseName = '') then begin
      if (BytesToName(h^.CollationName) <> ROOT_COLLATION_NAME) then
        baseName := ROOT_COLLATION_NAME
      else
        baseName := '';
    end;
    if (baseName <> '') then
      PrepareCollation(r,baseName,cfs);
    s := BytesToString(h^.CollationAliases,(BYTES_OF_VALID_NAME_CHARS+[Ord(';')]));
    if (s <> '') then
      AAliases := ParseAliases(s);
    r^.Dynamic := True;
    Result := r;
  except
    FreeCollation(r);
    raise;
  end;
end;

function LoadCollation(
  const AData       : Pointer;
  const ADataLength : Integer
) : PUCA_DataBook;
var
  al : TUnicodeStringArray;
begin
  al := nil;
  Result := LoadCollation(AData,ADataLength,al);
end;

{$IFDEF HAS_PUSH}
  {$PUSH}
{$ENDIF HAS_PUSH}

{$IFNDEF HAS_PUSH}
  {$IFOPT I+}
    {$DEFINE I_PLUS}
  {$ELSE}
    {$UNDEF I_PLUS}
  {$ENDIF}
{$ENDIF HAS_PUSH}
function LoadCollation(
  const AFileName : UnicodeString;
  var   AAliases  : TUnicodeStringArray
) : PUCA_DataBook;
const
  BLOCK_SIZE = 16*1024;
var
  f : File of Byte;
  locSize, locReaded, c : LongInt;
  locBuffer : PByte;
  locBlockSize : LongInt;
begin
  Result := nil;
{$I-}
  if (AFileName = '') then
    exit;
  Assign(f,AFileName);
  Reset(f);
  try
    if (IOResult <> 0) then
      exit;
    locSize := FileSize(f);
    if (locSize < SizeOf(TSerializedCollationHeader)) then
      exit;
    locBuffer := GetMemory(locSize);
    try
      locBlockSize := BLOCK_SIZE;
      locReaded := 0;
      while (locReaded < locSize) do begin
        if (locBlockSize > (locSize-locReaded)) then
          locBlockSize := locSize-locReaded;
        BlockRead(f,locBuffer[locReaded],locBlockSize,c);
        if (IOResult <> 0) or (c <= 0) then
          exit;
        locReaded := locReaded + c;
      end;
      Result := LoadCollation(locBuffer,locSize,AAliases);
    finally
      FreeMemory(locBuffer);
    end;
  finally
    Close(f);
  end;
end;

function LoadCollation(
  const AFileName : UnicodeString
) : PUCA_DataBook;
var
  al : TUnicodeStringArray;
begin
  al := nil;
  Result := LoadCollation(AFileName,al);
end;

{$IFDEF HAS_PUSH}
  {$POP}
{$ELSE}
  {$IFDEF I_PLUS}
    {$I+}
  {$ELSE}
    {$I-}
  {$ENDIF}
{$ENDIF HAS_PUSH}
function LoadCollation(
  const ADirectory,
        ALanguage : UnicodeString;
  var   AAliases  : TUnicodeStringArray
) : PUCA_DataBook;
var
  fileName : UnicodeString;
begin
  fileName := ADirectory;
  if (fileName <> '') then begin
    if (fileName[Length(fileName)] <> DirectorySeparator) then
      fileName := fileName + DirectorySeparator;
  end;
  fileName := fileName + 'collation_' + ALanguage + '_' + ENDIAN_SUFFIX[ENDIAN_NATIVE] + '.bco';
  Result := LoadCollation(fileName,AAliases);
end;

function LoadCollation(
  const ADirectory,
        ALanguage : UnicodeString
) : PUCA_DataBook;
var
  al : TUnicodeStringArray;
begin
  al := nil;
  Result := LoadCollation(ADirectory,ALanguage,al);
end;

    {   Unicode implementation tables.

        Copyright (c) 2013 - 2017 by Inoussa OUEDRAOGO

        Permission is hereby granted, free of charge, to any person
        obtaining a copy of the Unicode data files and any associated
        documentation (the "Data Files") or Unicode software and any
        associated documentation (the "Software") to deal in the Data
        Files or Software without restriction, including without
        limitation the rights to use, copy, modify, merge, publish,
        distribute, and/or sell copies of the Data Files or Software,
        and to permit persons to whom the Data Files or Software are
        furnished to do so, provided that (a) the above copyright
        notice(s) and this permission notice appear with all copies
        of the Data Files or Software, (b) both the above copyright
        notice(s) and this permission notice appear in associated
        documentation, and (c) there is clear notice in each modified
        Data File or in the Software as well as in the documentation
        associated with the Data File(s) or Software that the data or
        software has been modified.


        This program is distributed in the hope that it will be useful,
        but WITHOUT ANY WARRANTY; without even the implied warranty of
        MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. }


const
  UC_NUMERIC_COUNT = 142;
  UC_NUMERIC_ARRAY : array[0..(UC_NUMERIC_COUNT-1)] of Double = (
    0 ,1 ,2 ,3 ,4 ,5 ,6 ,7 ,8 ,
    9 ,0.25 ,0.5 ,0.75 ,0.0625 ,0.125 ,0.1875 ,16 ,
    10 ,100 ,1000 ,0.00625 ,0.025 ,0.0375 ,0.05 ,0.1 ,
    0.15 ,0.2 ,1.5 ,2.5 ,3.5 ,4.5 ,5.5 ,6.5 ,
    7.5 ,8.5 ,-0.5 ,20 ,30 ,40 ,50 ,60 ,
    70 ,80 ,90 ,10000 ,17 ,18 ,19 ,0.142857142857143 ,
    0.111111111111111 ,0.333333333333333 ,0.666666666666667 ,0.4 ,0.6 ,0.8 ,0.166666666666667 ,0.833333333333333 ,
    0.375 ,0.625 ,0.875 ,11 ,12 ,500 ,5000 ,50000 ,
    100000 ,13 ,14 ,15 ,21 ,22 ,23 ,24 ,
    25 ,26 ,27 ,28 ,29 ,31 ,32 ,33 ,
    34 ,35 ,36 ,37 ,38 ,39 ,41 ,42 ,
    43 ,44 ,45 ,46 ,47 ,48 ,49 ,200 ,
    300 ,400 ,600 ,700 ,800 ,900 ,2000 ,3000 ,
    4000 ,6000 ,7000 ,8000 ,9000 ,20000 ,30000 ,40000 ,
    60000 ,70000 ,80000 ,90000 ,0.916666666666667 ,200000 ,300000 ,400000 ,
    500000 ,600000 ,700000 ,800000 ,900000 ,0.0833333333333333 ,0.416666666666667 ,0.583333333333333 ,
    0.003125 ,0.0125 ,0.015625 ,0.03125 ,0.046875 ,216000 ,432000 ,1000000 ,
    100000000 ,10000000000 ,1000000000000 ,10000000 ,20000000
  );

const
  UC_TABLE_1 : array[0..255] of Byte = (
    0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,
    16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,
    32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,
    48,49,50,40,51,51,51,51,51,51,51,51,51,51,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,52,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,
    51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,51,
    53,21,21,21,54,21,55,56,57,58,59,60,17,17,17,17,
    17,17,17,17,17,17,17,17,17,17,17,17,17,17,17,17,
    17,17,17,17,17,17,17,17,17,17,17,17,17,17,17,17,
    17,17,17,17,17,17,17,61,62,62,62,62,62,62,62,62,
    63,63,63,63,63,63,63,63,63,63,63,63,63,63,63,63,
    63,63,63,63,63,63,63,63,63,64,65,66,21,67,68,69
  );

  UC_TABLE_2 : array[0..69] of array[0..15] of Word = (
    (0,1,2,3,4,5,6,7,8,1,9,10,11,12,13,14),
    (15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30),
    (31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46),
    (47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62),
    (63,64,65,66,67,68,69,70,71,72,73,74,75,76,77,78),
    (79,80,81,82,83,84,85,86,87,88,89,90,91,92,93,94),
    (95,96,97,92,98,99,100,101,92,92,92,92,102,103,104,105),
    (106,107,92,108,109,92,92,92,92,92,110,111,112,92,113,114),
    (92,115,116,117,92,118,119,92,120,121,92,92,122,123,124,125),
    (126,92,127,128,129,130,131,132,133,134,135,136,137,138,139,140),
    (141,134,135,142,143,144,145,146,147,148,135,149,150,151,139,152),
    (153,134,135,154,155,156,139,157,158,159,160,161,162,163,145,164),
    (165,166,135,167,168,169,139,170,171,166,135,172,173,174,139,175),
    (176,166,92,177,178,179,139,180,181,182,92,183,184,185,145,186),
    (187,92,92,188,189,190,191,191,192,92,193,194,195,196,191,191),
    (197,198,199,200,201,202,203,204,205,206,207,208,209,210,191,191),
    (92,92,211,212,213,214,215,216,217,218,219,220,221,222,223,224),
    (225,225,225,225,225,225,225,225,225,225,225,225,225,225,225,225),
    (92,92,92,92,226,227,92,92,226,92,92,228,229,230,92,92),
    (92,229,92,92,92,231,232,233,92,234,235,236,237,238,239,240),
    (241,92,92,92,92,92,92,92,92,92,92,92,92,92,92,92),
    (92,92,92,92,92,92,92,92,92,92,92,92,92,92,92,92),
    (92,92,92,92,92,92,242,92,243,244,92,92,92,92,245,246),
    (92,247,92,248,92,249,250,251,92,92,92,252,253,254,255,256),
    (257,255,92,92,258,92,92,259,260,92,261,92,92,92,92,262),
    (92,263,264,265,266,92,267,268,92,92,269,92,270,271,272,272),
    (92,273,92,92,92,274,275,276,255,255,277,278,279,280,281,191),
    (282,283,92,284,285,213,286,287,288,92,289,112,92,92,290,291),
    (92,92,292,293,294,112,92,295,296,297,298,299,300,301,302,303),
    (41,41,304,42,42,42,305,306,307,308,42,42,309,310,47,311),
    (312,313,314,315,316,317,318,319,320,321,322,323,324,325,326,327),
    (328,329,330,331,332,333,334,335,336,337,338,339,340,341,342,343),
    (344,345,346,347,348,349,350,351,352,353,354,354,355,356,357,358),
    (359,360,361,362,363,364,365,366,367,368,369,272,370,371,272,372),
    (373,374,375,374,376,374,377,378,379,374,380,374,374,374,381,374),
    (382,272,383,272,272,272,272,384,272,385,374,386,272,387,388,272),
    (272,272,234,191,389,191,390,391,392,393,272,394,395,396,397,398),
    (272,272,272,272,272,272,272,272,272,272,272,399,400,272,272,401),
    (272,272,272,272,272,272,402,272,272,272,272,272,272,272,272,272),
    (272,272,272,272,272,272,403,404,405,406,272,272,407,374,408,374),
    (272,272,272,272,272,272,272,272,272,272,272,272,272,272,272,272),
    (374,374,374,374,374,374,374,374,409,410,374,374,374,411,374,412),
    (374,374,374,374,374,374,374,374,374,374,374,374,374,413,374,374),
    (272,272,272,374,414,272,272,415,272,272,272,272,272,272,272,272),
    (416,417,418,419,420,421,422,423,424,425,426,427,428,429,430,431),
    (432,433,434,92,92,92,435,436,92,437,438,438,438,438,47,47),
    (439,440,441,442,443,444,191,191,272,445,272,272,272,272,272,446),
    (272,272,272,272,272,272,272,272,272,272,272,272,272,447,191,272),
    (448,449,450,451,452,453,454,455,92,456,457,458,459,460,92,461),
    (462,92,92,187,92,92,92,92,263,463,92,92,272,272,464,92),
    (272,465,466,272,467,468,272,272,466,272,272,469,272,272,272,272),
    (470,470,470,470,470,470,470,470,470,470,470,470,470,470,470,470),
    (470,470,470,470,470,470,470,470,470,470,470,470,272,272,272,272),
    (92,471,92,92,92,92,92,92,92,92,92,92,92,92,92,92),
    (92,92,92,92,92,92,92,92,472,272,272,272,473,92,92,295),
    (474,92,475,191,476,477,478,479,480,481,92,92,92,92,482,483),
    (46,484,485,486,487,488,489,490,491,492,493,494,495,496,191,497),
    (498,92,499,500,92,92,92,501,502,92,92,503,504,255,47,505),
    (112,92,506,92,507,508,225,509,126,92,92,510,511,512,513,514),
    (92,92,515,516,517,518,92,519,92,92,92,520,521,522,523,524),
    (525,526,438,41,41,527,528,529,530,531,532,533,92,92,534,255),
    (225,225,225,225,225,225,225,225,225,225,535,225,536,225,225,537),
    (538,538,538,538,538,538,538,538,538,538,538,538,538,538,538,538),
    (539,539,539,539,539,539,539,539,539,539,539,539,539,539,539,539),
    (540,541,542,543,544,545,546,547,548,549,550,551,552,553,554,555),
    (556,557,558,559,560,561,562,563,564,565,566,567,568,569,191,191),
    (570,571,572,573,574,92,92,92,92,92,92,575,576,577,92,92),
    (92,92,92,578,272,92,92,92,92,579,92,92,580,191,191,581),
    (582,583,584,585,586,587,588,589,92,92,92,92,92,92,92,590),
    (591,3,592,593,594,595,596,597,92,598,92,263,599,600,601,602)
  );

  UC_TABLE_3 : array[0..602] of array[0..15] of Word = (
    (1,1,1,1,1,1,1,1,1,2,2,2,2,2,1,1),
    (1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1),
    (3,4,4,4,5,4,4,4,6,7,4,8,4,9,4,4),
    (10,11,12,13,14,15,16,17,18,19,4,4,8,8,8,4),
    (4,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34),
    (35,36,37,38,39,40,41,42,43,44,45,6,4,7,46,47),
    (46,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62),
    (63,64,65,66,67,68,69,70,71,72,73,6,8,7,8,1),
    (1,1,1,1,1,2,1,1,1,1,1,1,1,1,1,1),
    (3,4,5,5,5,5,74,4,46,74,75,76,8,77,74,46),
    (74,8,78,79,46,80,4,4,46,81,75,82,83,84,85,4),
    (86,87,88,89,90,91,92,93,94,95,96,97,98,99,100,101),
    (102,103,104,105,106,107,108,8,109,110,111,112,113,114,115,116),
    (117,118,119,120,121,122,123,124,125,126,127,128,129,130,131,132),
    (133,134,135,136,137,138,139,8,140,141,142,143,144,145,146,147),
    (148,149,150,151,152,153,154,155,156,157,158,159,160,161,162,163),
    (164,165,166,167,168,169,170,171,172,173,174,175,176,177,178,179),
    (180,181,182,183,184,185,186,187,188,189,190,191,192,193,194,195),
    (196,56,197,198,199,200,201,202,116,203,204,205,206,207,208,209),
    (210,211,212,213,214,215,216,217,218,116,219,220,221,222,223,224),
    (225,226,227,228,229,230,231,232,233,234,235,236,237,238,239,240),
    (241,242,243,244,245,246,247,248,249,250,251,252,253,254,255,256),
    (257,258,259,260,261,262,263,264,265,266,267,268,269,270,271,66),
    (272,273,274,275,276,277,278,279,280,281,282,283,284,116,285,286),
    (287,288,289,290,291,292,293,294,295,296,297,298,299,300,301,302),
    (303,304,305,306,307,308,309,310,311,312,116,116,313,314,315,316),
    (317,318,319,320,321,322,323,324,325,326,116,75,327,328,116,329),
    (75,75,75,75,330,331,332,333,334,335,336,337,338,339,340,341),
    (342,343,344,345,346,347,348,349,350,351,352,353,354,355,356,357),
    (358,359,360,361,362,363,364,365,366,367,368,369,370,371,372,373),
    (374,375,376,377,378,379,380,381,382,383,384,385,386,387,388,389),
    (390,391,392,393,394,395,396,397,398,399,400,401,402,403,404,405),
    (406,407,408,409,410,411,412,413,414,415,416,417,418,419,420,421),
    (422,116,423,424,425,426,427,428,429,430,431,432,433,434,435,436),
    (437,438,439,440,116,116,116,116,116,116,441,442,443,444,445,446),
    (447,448,449,450,451,452,453,454,455,456,457,458,459,460,461,462),
    (463,464,465,466,467,116,468,469,116,470,116,471,472,116,116,116),
    (473,474,116,475,476,477,478,116,479,480,481,482,483,116,116,484),
    (116,485,486,116,116,487,116,116,116,116,116,116,116,488,116,116),
    (489,116,490,491,116,116,116,492,493,494,495,496,497,116,116,116),
    (116,116,498,116,75,75,116,116,116,116,116,116,116,499,500,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501),
    (501,501,46,46,46,46,501,501,501,501,501,501,501,501,501,501),
    (501,501,46,46,46,46,46,46,46,46,46,46,46,46,46,46),
    (501,501,501,501,501,46,46,46,46,46,46,46,501,46,501,46),
    (46,46,46,46,46,46,46,46,46,46,46,46,46,46,46,46),
    (502,502,502,502,502,502,502,502,502,502,502,502,502,502,502,502),
    (502,502,502,502,502,503,504,504,504,504,503,505,504,504,504,504),
    (504,506,506,504,504,504,504,506,506,504,504,504,504,504,504,504),
    (504,504,504,504,507,507,507,507,507,504,504,504,504,502,502,502),
    (508,509,502,510,511,512,502,504,504,504,502,502,502,504,504,513),
    (502,502,502,504,504,504,504,502,503,504,504,502,514,515,515,514),
    (515,515,514,502,502,502,502,502,502,502,502,502,502,502,502,502),
    (516,517,518,519,520,46,521,522,0,0,501,523,524,525,526,527),
    (0,0,0,0,46,528,529,530,531,532,533,0,534,0,535,536),
    (537,538,539,540,541,542,543,544,545,546,547,548,549,550,551,552),
    (553,554,0,555,556,557,558,559,560,561,562,563,564,565,566,567),
    (568,569,570,571,572,573,574,575,576,577,578,579,80,580,581,582),
    (583,584,585,585,586,587,588,589,590,591,592,593,594,595,596,597),
    (570,576,598,599,600,588,583,601,602,603,604,605,606,607,608,609),
    (610,611,612,613,614,615,616,617,618,619,620,621,622,623,624,625),
    (578,584,626,627,545,573,8,628,629,630,631,632,116,633,634,635),
    (636,637,638,639,640,641,642,643,644,645,646,647,648,649,650,651),
    (652,653,654,655,656,657,658,659,660,661,662,663,664,665,666,667),
    (668,669,670,671,672,673,674,675,676,677,678,679,680,681,682,683),
    (684,685,686,687,688,689,690,691,692,693,694,695,696,697,698,699),
    (700,701,702,703,704,705,706,707,708,709,710,711,712,713,714,715),
    (716,717,718,719,720,721,722,723,724,725,726,727,728,729,730,731),
    (732,733,734,735,736,737,738,739,740,741,742,743,744,745,746,747),
    (748,749,750,751,752,753,754,755,756,757,758,759,760,761,762,763),
    (764,765,74,502,502,502,502,502,766,766,767,768,769,770,771,772),
    (773,774,775,776,777,778,779,780,781,782,783,784,785,786,787,788),
    (789,790,791,792,793,794,795,796,797,798,799,800,801,802,803,804),
    (805,806,807,808,809,810,811,812,813,814,815,816,817,818,819,820),
    (821,822,823,824,825,826,827,828,829,830,831,832,833,834,835,836),
    (837,838,839,840,841,842,843,844,845,846,847,848,849,850,851,852),
    (853,854,855,856,857,858,859,860,861,862,863,864,865,866,867,868),
    (869,870,871,872,873,874,875,876,877,878,879,880,881,882,883,884),
    (885,886,887,888,889,890,891,892,893,894,895,896,897,898,899,900),
    (901,902,903,904,905,906,907,908,909,910,911,912,913,914,915,916),
    (917,918,919,920,921,922,923,924,925,926,927,928,929,930,931,932),
    (0,933,934,935,936,937,938,939,940,941,942,943,944,945,946,947),
    (948,949,950,951,952,953,954,955,956,957,958,959,960,961,962,963),
    (964,965,966,967,968,969,970,0,0,501,4,4,4,4,4,4),
    (116,971,972,973,974,975,976,977,978,979,980,981,982,983,984,985),
    (986,987,988,989,990,991,992,993,994,995,996,997,998,999,1000,1001),
    (1002,1003,1004,1005,1006,1007,1008,116,116,4,9,0,0,74,74,5),
    (0,504,502,502,502,502,504,502,502,502,1009,504,502,502,502,502),
    (502,502,504,504,504,504,504,504,502,502,504,502,502,1009,1010,502),
    (1011,1012,1013,1014,1015,1016,1017,1018,1019,1020,1020,1021,1022,1023,9,1024),
    (4,1025,1026,4,502,504,4,1019,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,75),
    (75,75,75,4,4,0,0,0,0,0,0,0,0,0,0,0),
    (77,77,77,77,77,77,8,8,8,4,4,5,4,4,74,74),
    (502,502,502,502,502,502,502,502,1027,1028,1029,4,77,4,4,4),
    (75,75,1030,1031,1032,1033,1034,75,75,75,75,75,75,75,75,75),
    (501,75,75,75,75,75,75,75,75,75,75,1035,1036,1037,1027,1028),
    (1029,1038,1039,502,502,504,504,502,502,502,502,502,504,502,502,504),
    (10,11,12,13,14,15,16,17,18,19,4,4,4,4,75,75),
    (1040,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (1041,75,1042,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,1043,4,75,502,502,502,502,502,502,502,77,74,502),
    (502,502,502,504,502,501,501,502,502,74,504,502,502,504,75,75),
    (10,11,12,13,14,15,16,17,18,19,75,75,75,74,74,75),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,0,77),
    (75,1044,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (502,504,502,502,504,502,502,504,504,504,502,504,504,502,504,502),
    (502,502,504,502,504,502,504,502,504,502,502,0,0,75,75,75),
    (75,75,75,75,75,75,513,513,513,513,513,513,513,513,513,513),
    (513,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,502,502,502,502,502),
    (502,502,504,502,501,501,74,4,4,4,501,0,0,504,5,5),
    (75,75,75,75,75,75,502,502,502,502,501,502,502,502,502,502),
    (502,502,502,502,501,502,502,502,501,502,502,502,502,502,0,0),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,0),
    (75,75,75,75,75,75,75,75,75,504,504,504,0,0,4,0),
    (75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,46,75,75,75,75,75,75,75),
    (77,77,0,0,0,0,0,502,502,504,504,504,502,502,502,502),
    (75,75,75,75,75,75,75,75,75,501,502,502,502,502,502,504),
    (504,504,504,504,502,502,502,502,502,502,502,502,502,502,502,502),
    (502,502,77,504,502,502,504,502,502,504,502,502,502,504,504,504),
    (1035,1036,1037,502,502,502,504,502,502,504,504,502,502,502,502,502),
    (513,513,513,1045,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,1046,75,75,75,75,75,75),
    (75,1047,75,75,1048,75,75,75,75,75,513,1045,1049,75,1045,1045),
    (1045,513,513,513,513,513,513,513,513,1045,1045,1045,1045,1050,1045,1045),
    (75,502,504,502,502,513,513,513,1051,1052,1053,1054,1055,1056,1057,1058),
    (75,75,513,513,4,4,10,11,12,13,14,15,16,17,18,19),
    (4,501,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,513,1045,1045,0,75,75,75,75,75,75,75,75,0,0,75),
    (75,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75),
    (75,0,75,0,0,0,75,75,75,75,0,0,1049,75,1045,1045),
    (1045,513,513,513,513,0,0,1045,1045,0,0,1059,1060,1050,75,0),
    (0,0,0,0,0,0,0,1045,0,0,0,0,1061,1062,0,1063),
    (75,75,513,513,0,0,10,11,12,13,14,15,16,17,18,19),
    (75,75,5,5,1064,1065,1066,83,85,1067,74,5,75,4,502,0),
    (0,513,513,1045,0,75,75,75,75,75,75,0,0,0,0,75),
    (75,0,75,1068,0,75,1069,0,75,75,0,0,1049,0,1045,1045),
    (1045,513,513,0,0,0,0,513,513,0,0,513,513,1050,0,0),
    (0,513,0,0,0,0,0,0,0,1070,1071,1072,75,0,1073,0),
    (0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19),
    (513,513,75,75,75,513,4,0,0,0,0,0,0,0,0,0),
    (0,513,513,1045,0,75,75,75,75,75,75,75,75,75,0,75),
    (75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,0,75,75,0,75,75,75,75,75,0,0,1049,75,1045,1045),
    (1045,513,513,513,513,513,0,513,513,1045,0,1045,1045,1050,0,0),
    (75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (4,5,0,0,0,0,0,0,0,75,513,513,513,513,513,513),
    (0,513,1045,1045,0,75,75,75,75,75,75,75,75,0,0,75),
    (75,0,75,75,0,75,75,75,75,75,0,0,1049,75,1045,513),
    (1045,513,513,513,513,0,0,1045,1074,0,0,1075,1076,1050,0,0),
    (0,0,0,0,0,513,513,1045,0,0,0,0,1077,1078,0,75),
    (74,75,83,84,85,1064,1065,1066,0,0,0,0,0,0,0,0),
    (0,0,513,75,0,75,75,75,75,75,75,0,0,0,75,75),
    (75,0,75,75,1079,75,0,0,0,75,75,0,75,0,75,75),
    (0,0,0,75,75,0,0,0,75,75,75,0,0,0,75,75),
    (75,75,75,75,75,75,75,75,75,75,0,0,0,0,1045,1045),
    (513,1045,1045,0,0,0,1045,1045,1045,0,1080,1081,1082,1050,0,0),
    (75,0,0,0,0,0,0,1045,0,0,0,0,0,0,0,0),
    (1083,1084,1085,74,74,74,74,74,74,5,74,0,0,0,0,0),
    (513,1045,1045,1045,513,75,75,75,75,75,75,75,75,0,75,75),
    (75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,0,0,1049,75,513,513),
    (513,1045,1045,1045,1045,0,513,513,1086,0,513,513,513,1050,0,0),
    (0,0,0,0,0,1087,1088,0,75,75,75,0,75,75,0,0),
    (0,0,0,0,0,0,0,4,1089,81,78,79,81,78,79,74),
    (75,513,1045,1045,4,75,75,75,75,75,75,75,75,0,75,75),
    (75,75,75,75,0,75,75,75,75,75,0,0,1049,75,1045,513),
    (1090,1045,1045,1045,1045,0,513,1091,1092,0,1093,1094,513,1050,0,0),
    (0,0,0,0,0,1045,1045,0,0,0,0,0,75,75,75,0),
    (0,75,75,1045,0,0,0,0,0,0,0,0,0,0,0,0),
    (513,513,1045,1045,75,75,75,75,75,75,75,75,75,0,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,1050,1050,75,1045,1045),
    (1045,513,513,513,513,0,1045,1045,1045,0,1095,1096,1097,1050,75,74),
    (0,0,0,0,75,75,75,1045,1098,1099,1100,1101,1102,1103,1104,75),
    (1083,1084,1085,83,84,85,1064,1065,1066,74,75,75,75,75,75,75),
    (0,513,1045,1045,0,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,0,0,0,75,75,75,75,75,75),
    (75,75,0,75,75,75,75,75,75,75,75,75,0,75,0,0),
    (75,75,75,75,75,75,75,0,0,0,1050,0,0,0,0,1045),
    (1045,1045,513,513,513,0,513,0,1045,1045,1105,1045,1106,1107,1108,1045),
    (0,0,1045,1045,4,0,0,0,0,0,0,0,0,0,0,0),
    (0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,513,75,75,513,513,513,513,1109,1109,1050,0,0,0,0,5),
    (75,75,75,75,75,75,501,513,1110,1110,1110,1110,513,513,513,4),
    (10,11,12,13,14,15,16,17,18,19,4,4,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,75,75,0,75,0,75,75,75,75,75,0,75,75,75,75),
    (75,75,75,75,0,75,0,75,75,75,75,75,75,75,75,75),
    (75,513,75,75,513,513,513,513,1111,1111,1050,513,513,75,0,0),
    (75,75,75,75,75,0,501,0,1112,1112,1112,1112,513,513,513,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,75,75,75,75),
    (75,74,74,74,4,4,4,4,4,4,4,4,4,4,4,4),
    (4,4,4,74,4,74,74,74,504,504,74,74,74,74,74,74),
    (10,11,12,13,14,15,16,17,18,19,84,1113,1114,1115,1116,1117),
    (1118,1119,1120,1121,74,504,74,504,74,505,6,7,6,7,1045,1045),
    (75,75,75,1122,75,75,75,75,0,75,75,75,75,1123,75,75),
    (75,75,1124,75,75,75,75,1125,75,75,75,75,1126,75,75,75),
    (75,75,75,75,75,75,75,75,75,1127,75,75,75,0,0,0),
    (0,1128,1129,1130,1131,1132,1133,513,1134,513,1129,1129,1129,1129,513,1045),
    (1129,1135,502,502,1050,4,502,502,75,75,75,75,75,513,513,513),
    (513,513,513,1136,513,513,513,513,0,513,513,513,513,1137,513,513),
    (513,513,1138,513,513,513,513,1139,513,513,513,513,1140,513,513,513),
    (513,513,513,513,513,513,513,513,513,1141,513,513,513,0,74,74),
    (74,74,74,74,74,74,504,74,74,74,74,74,74,0,74,74),
    (4,4,4,4,4,74,74,74,74,4,4,0,0,0,0,0),
    (75,75,75,75,75,75,1142,75,75,75,75,1045,1045,513,513,513),
    (513,1045,513,513,513,513,513,1049,1045,1050,1050,1045,1045,513,513,75),
    (10,11,12,13,14,15,16,17,18,19,4,4,4,4,4,4),
    (75,75,75,75,75,75,1045,1045,513,513,75,75,75,75,513,513),
    (513,75,1045,1045,1045,75,75,1045,1045,1045,1045,1045,1045,1045,75,75),
    (75,513,513,513,513,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,513,1045,1045,513,513,1045,1045,1045,1045,1045,1045,504,75,1045),
    (10,11,12,13,14,15,16,17,18,19,1045,1045,1045,513,74,74),
    (1143,1144,1145,1146,1147,1148,1149,1150,1151,1152,1153,1154,1155,1156,1157,1158),
    (1159,1160,1161,1162,1163,1164,1165,1166,1167,1168,1169,1170,1171,1172,1173,1174),
    (1175,1176,1177,1178,1179,1180,0,1181,0,0,0,0,0,1182,0,0),
    (1183,1184,1185,1186,1187,1188,1189,1190,1191,1192,1193,1194,1195,1196,1197,1198),
    (1199,1200,1201,1202,1203,1204,1205,1206,1207,1208,1209,1210,1211,1212,1213,1214),
    (1215,1216,1217,1218,1219,1220,1221,1222,1223,1224,1225,4,501,1226,1227,1228),
    (1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229),
    (75,75,75,75,75,75,75,75,75,0,75,75,75,75,0,0),
    (75,75,75,75,75,75,75,0,75,0,75,75,75,75,0,0),
    (75,0,75,75,75,75,0,0,75,75,75,75,75,75,75,0),
    (75,0,75,75,75,75,0,0,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,0,0,502,502,502),
    (4,4,4,4,4,4,4,4,4,81,78,79,1230,1231,1232,1233),
    (1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,1244,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0),
    (1245,1246,1247,1248,1249,1250,1251,1252,1253,1254,1255,1256,1257,1258,1259,1260),
    (1261,1262,1263,1264,1265,1266,1267,1268,1269,1270,1271,1272,1273,1274,1275,1276),
    (1277,1278,1279,1280,1281,1282,1283,1284,1285,1286,1287,1288,1289,1290,1291,1292),
    (1293,1294,1295,1296,1297,1298,1299,1300,1301,1302,1303,1304,1305,1306,1307,1308),
    (1309,1310,1311,1312,1313,1314,1315,1316,1317,1318,1319,1320,1321,1322,1323,1324),
    (1325,1326,1327,1328,1329,1330,0,0,1331,1332,1333,1334,1335,1336,0,0),
    (9,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,74,4,75),
    (3,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,6,7,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,4,4,4,1337,1338),
    (1339,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0),
    (75,75,513,513,1050,1340,0,0,0,0,0,0,0,0,0,75),
    (75,75,513,513,1340,4,4,0,0,0,0,0,0,0,0,0),
    (75,75,513,513,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75),
    (75,0,513,513,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,513,513,1045,513,513,513,513,513,513,513,1045,1045),
    (1045,1045,1045,1045,1045,1045,513,1045,1045,513,513,513,513,513,513,513),
    (513,513,1050,513,4,4,4,501,4,4,4,5,75,502,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (1089,81,78,79,1230,1231,1232,1233,1234,1235,0,0,0,0,0,0),
    (4,4,4,4,4,4,9,4,4,4,4,513,513,513,77,513),
    (75,75,75,501,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0),
    (75,75,75,75,75,513,513,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,1010,75,0,0,0,0,0),
    (75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0),
    (513,513,513,1045,1045,1045,1045,513,513,1045,1045,1045,0,0,0,0),
    (1045,1045,513,1045,1045,1045,1045,1045,1045,1009,502,504,0,0,0,0),
    (74,0,0,0,4,4,10,11,12,13,14,15,16,17,18,19),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0),
    (75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,81,0,0,0,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (75,75,75,75,75,75,75,502,504,1045,1045,513,0,0,4,4),
    (75,75,75,75,75,1045,513,1045,513,513,513,513,513,513,513,0),
    (1050,1045,513,1045,1045,513,513,513,513,513,513,513,513,1045,1045,1045),
    (1045,1045,1045,513,513,502,502,502,502,502,502,502,502,0,0,504),
    (4,4,4,4,4,4,4,501,4,4,4,4,4,4,0,0),
    (502,502,502,502,502,504,504,504,504,504,504,502,502,504,766,504),
    (504,502,502,504,504,502,502,502,502,502,504,502,502,502,502,502),
    (502,502,502,502,502,502,502,502,502,502,502,502,502,504,0,0),
    (502,502,502,502,502,502,504,502,502,502,502,515,0,0,0,0),
    (513,513,513,513,1045,75,1341,75,1342,75,1343,75,1344,75,1345,75),
    (75,75,1346,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,1049,1045,513,513,513,513,513,1347,513,1348,1045,1045),
    (1349,1350,513,1351,1340,75,75,75,75,75,75,75,75,0,4,4),
    (4,74,74,74,74,74,74,74,74,74,74,502,504,502,502,502),
    (502,502,502,502,74,74,74,74,74,74,74,74,74,4,4,4),
    (513,513,1045,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,1045,513,513,513,513,1045,1045,513,513,1340,1050,513,513,75,75),
    (75,75,75,75,75,75,1049,1045,513,513,1045,1045,1045,513,1045,513),
    (513,513,1340,1340,0,0,0,0,0,0,0,0,4,4,4,4),
    (75,75,75,75,1045,1045,1045,1045,1045,1045,1045,1045,513,513,513,513),
    (513,513,513,513,1045,1045,513,1049,0,0,0,4,4,4,4,4),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,75,75,75),
    (75,75,75,75,75,75,75,75,501,501,501,501,501,501,4,4),
    (686,688,698,701,702,702,710,735,1352,1353,1354,0,0,0,0,0),
    (1355,1356,1357,1358,1359,1360,1361,1362,1363,1364,1365,1366,1367,1368,1369,1370),
    (1371,1372,1373,1374,1375,1376,1377,1378,1379,1380,1381,1382,1383,1384,1385,1386),
    (1387,1388,1389,1390,1391,1392,1393,1394,1395,1396,1397,0,0,1398,1399,1400),
    (4,4,4,4,4,4,4,4,0,0,0,0,0,0,0,0),
    (502,502,502,4,507,504,504,504,504,504,502,502,504,504,504,504),
    (502,1045,507,507,507,507,507,507,507,75,75,75,75,504,75,75),
    (75,75,75,75,502,75,75,1045,502,502,75,0,0,0,0,0),
    (116,116,116,116,116,116,116,116,116,116,116,116,501,501,501,501),
    (501,501,501,501,501,501,501,501,501,501,501,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,501,1401,116,116,116,1402,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,1403,116),
    (116,116,116,116,116,116,116,116,116,116,116,501,501,501,501,501),
    (502,502,504,502,502,502,502,502,502,502,504,502,502,515,1404,504),
    (506,502,502,502,502,502,502,502,502,502,502,502,502,502,502,502),
    (502,502,502,502,502,502,503,1010,1010,504,1405,502,514,504,502,504),
    (1406,1407,1408,1409,1410,1411,1412,1413,1414,1415,1416,1417,1418,1419,1420,1421),
    (1422,1423,1424,1425,1426,1427,1428,1429,1430,1431,1432,1433,1434,1435,1436,1437),
    (1438,1439,1440,1441,1442,1443,1444,1445,1446,1447,1448,1449,1450,1451,1452,1453),
    (1454,1455,1456,1457,1458,1459,1460,1461,1462,1463,1464,1465,1466,1467,1468,1469),
    (1470,1471,1472,1473,1474,1475,1476,1477,1478,1479,1480,1481,1482,1483,1484,1485),
    (1486,1487,1488,1489,1490,1491,1492,1493,1494,1495,1496,1497,1498,1499,1500,1501),
    (1502,1503,1504,1505,1506,1507,1508,1509,1510,1511,1512,1513,1514,1515,1516,1517),
    (1518,1519,1520,1521,1522,1523,1524,1525,1526,1527,1528,1529,1530,1531,1532,1533),
    (1534,1535,1536,1537,1538,1539,1540,1541,1542,1543,1544,1545,1546,1547,1548,1549),
    (1550,1551,1552,1553,1554,1555,1556,1557,1558,1559,116,1560,116,116,1561,116),
    (1562,1563,1564,1565,1566,1567,1568,1569,1570,1571,1572,1573,1574,1575,1576,1577),
    (1578,1579,1580,1581,1582,1583,1584,1585,1586,1587,1588,1589,1590,1591,1592,1593),
    (1594,1595,1596,1597,1598,1599,1600,1601,1602,1603,1604,1605,1606,1607,1608,1609),
    (1610,1611,1612,1613,1614,1615,1616,1617,1618,1619,1620,1621,1622,1623,1624,1625),
    (1626,1627,1628,1629,1630,1631,1632,1633,1634,1635,1636,1637,1638,1639,1640,1641),
    (1642,1643,1644,1645,1646,1647,1648,1649,1650,1651,1652,1653,1654,1655,1656,1657),
    (1658,1659,1660,1661,1662,1663,1664,1665,1666,1667,1668,1669,1670,1671,1672,1673),
    (1674,1675,1676,1677,1678,1679,0,0,1680,1681,1682,1683,1684,1685,0,0),
    (1686,1687,1688,1689,1690,1691,1692,1693,1694,1695,1696,1697,1698,1699,1700,1701),
    (1702,1703,1704,1705,1706,1707,1708,1709,1710,1711,1712,1713,1714,1715,1716,1717),
    (1718,1719,1720,1721,1722,1723,0,0,1724,1725,1726,1727,1728,1729,0,0),
    (1730,1731,1732,1733,1734,1735,1736,1737,0,1738,0,1739,0,1740,0,1741),
    (1742,1743,1744,1745,1746,1747,1748,1749,1750,1751,1752,1753,1754,1755,1756,1757),
    (1758,1759,1760,1761,1762,1763,1764,1765,1766,1767,1768,1769,1770,1771,0,0),
    (1772,1773,1774,1775,1776,1777,1778,1779,1780,1781,1782,1783,1784,1785,1786,1787),
    (1788,1789,1790,1791,1792,1793,1794,1795,1796,1797,1798,1799,1800,1801,1802,1803),
    (1804,1805,1806,1807,1808,1809,1810,1811,1812,1813,1814,1815,1816,1817,1818,1819),
    (1820,1821,1822,1823,1824,0,1825,1826,1827,1828,1829,1830,1831,46,1832,46),
    (46,1833,1834,1835,1836,0,1837,1838,1839,1840,1841,1842,1843,1844,1845,1846),
    (1847,1848,1849,1850,0,0,1851,1852,1853,1854,1855,1856,0,1857,1858,1859),
    (1860,1861,1862,1863,1864,1865,1866,1867,1868,1869,1870,1871,1872,1873,1874,1875),
    (0,0,1876,1877,1878,0,1879,1880,1881,1882,1883,1884,1885,1886,46,0),
    (1887,1888,3,3,3,3,3,3,3,3,3,77,77,77,77,77),
    (9,9,9,9,9,9,4,4,76,82,6,76,76,82,6,76),
    (4,4,4,4,4,4,4,4,1889,1890,77,77,77,77,77,3),
    (4,4,4,4,4,4,4,4,4,76,82,4,4,4,4,47),
    (47,4,4,4,8,6,7,4,4,4,4,4,4,4,4,4),
    (4,4,8,4,47,4,4,4,4,4,4,4,4,4,4,3),
    (77,77,77,77,77,0,77,77,77,77,77,77,77,77,77,77),
    (1089,501,0,0,1230,1231,1232,1233,1234,1235,8,8,8,6,7,501),
    (1089,81,78,79,1230,1231,1232,1233,1234,1235,8,8,8,6,7,0),
    (501,501,501,501,501,501,501,501,501,501,501,501,501,0,0,0),
    (5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5),
    (5,5,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (502,502,507,507,502,502,502,502,507,507,507,502,502,766,766,766),
    (766,502,766,766,766,507,507,502,504,502,507,507,504,504,504,504),
    (502,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,598,74,74,74,74,598,74,74,116,598,598,598,116,116),
    (598,598,598,116,74,598,74,74,8,598,598,598,598,598,74,74),
    (74,74,74,74,598,74,1891,74,598,74,1892,1893,598,598,74,116),
    (598,598,1894,598,116,75,75,75,75,116,74,74,116,116,598,598),
    (8,8,8,8,8,598,116,116,116,116,74,8,74,74,1895,74),
    (1896,1897,1102,1898,1899,1104,1900,1901,1902,1903,1904,1065,1905,1906,1907,81),
    (1908,1909,1910,1911,1912,1913,1914,1915,1916,1917,1918,1919,1920,1921,1922,1923),
    (1924,1925,1926,1927,1928,1929,1930,1931,1932,1933,1934,1935,1936,1937,1938,1939),
    (1940,1941,1942,1943,1944,1945,1946,1947,1948,1089,74,74,0,0,0,0),
    (8,8,8,8,8,74,74,74,74,74,1949,1950,74,74,74,74),
    (8,74,74,8,74,74,8,74,74,74,74,74,74,74,1951,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,1952,1953,1954),
    (74,74,8,74,8,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,8,8,8,8,8,8,8,8,8,8,8,8),
    (8,8,8,8,1955,8,8,8,8,1956,8,8,1957,8,8,8),
    (8,8,8,8,8,8,8,8,8,8,8,8,8,8,8,8),
    (8,8,8,8,1958,8,1959,8,8,8,8,8,8,8,8,8),
    (8,1960,8,8,1961,8,8,1962,8,1963,8,8,8,8,8,8),
    (1964,8,1965,8,8,8,8,8,8,8,8,8,8,1966,1967,1968),
    (1969,1970,8,8,1971,1972,8,8,1973,1974,8,8,8,8,8,8),
    (1975,1976,8,8,1977,1978,8,8,1979,1980,8,8,8,8,8,8),
    (8,8,8,8,8,8,8,8,8,8,8,8,1981,1982,1983,1984),
    (1985,1986,1987,1988,8,8,8,8,8,8,1989,1990,1991,1992,8,8),
    (74,74,74,74,74,74,74,74,6,7,6,7,74,74,74,74),
    (8,8,74,74,74,74,74,74,74,1993,1994,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,8,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,8,8,8,8,8),
    (8,8,8,8,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,8,8,8,8),
    (8,8,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,1995,1996,1997,1998,1999,1067),
    (2000,2001,2002,1236,81,78,79,1230,1231,1232,1233,1234,1235,1083,1995,1996),
    (1997,1998,1999,1067,2000,2001,2002,1236,81,78,79,1230,1231,1232,1233,1234),
    (1235,1083,1995,1996,1997,1998,1999,1067,2000,2001,2002,1236,74,74,74,74),
    (74,74,74,74,74,74,2003,2004,2005,2006,2007,2008,2009,2010,2011,2012),
    (2013,2014,2015,2016,2017,2018,2019,2020,2021,2022,2023,2024,2025,2026,2027,2028),
    (2029,2030,2031,2032,2033,2034,2035,2036,2037,2038,2039,2040,2041,2042,2043,2044),
    (2045,2046,2047,2048,2049,2050,2051,2052,2053,2054,1089,1995,1996,1997,1998,1999),
    (1067,2000,2001,2002,1236,81,78,79,1230,1231,1232,1233,1234,1235,1083,1089),
    (74,74,74,74,74,74,74,8,74,74,74,74,74,74,74,74),
    (74,8,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,8,8,8,8,8,8,8,8),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,8),
    (74,74,74,74,74,74,74,74,6,7,6,7,6,7,6,7),
    (6,7,6,7,6,7,81,78,79,1230,1231,1232,1233,1234,1235,1083),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,81,78,79,1230,1231,1232),
    (1233,1234,1235,1083,74,74,74,74,74,74,74,74,74,74,74,74),
    (8,8,8,8,8,6,7,8,8,8,8,8,8,8,8,8),
    (8,8,8,8,8,8,6,7,6,7,6,7,6,7,6,7),
    (8,8,8,6,7,6,7,6,7,6,7,6,7,6,7,6),
    (7,6,7,6,7,6,7,6,7,8,8,8,8,8,8,8),
    (8,8,8,8,8,8,8,8,6,7,6,7,8,8,8,8),
    (8,8,8,8,8,8,8,8,8,8,8,8,6,7,8,8),
    (8,8,8,8,8,8,8,8,8,8,8,8,2055,8,8,8),
    (8,8,8,8,8,74,74,8,8,8,8,8,8,74,74,74),
    (74,74,74,74,0,0,74,74,74,74,74,74,74,74,74,74),
    (2056,2057,2058,2059,2060,2061,2062,2063,2064,2065,2066,2067,2068,2069,2070,2071),
    (2072,2073,2074,2075,2076,2077,2078,2079,2080,2081,2082,2083,2084,2085,2086,2087),
    (2088,2089,2090,2091,2092,2093,2094,2095,2096,2097,2098,2099,2100,2101,2102,2103),
    (2104,2105,2106,2107,2108,2109,2110,2111,2112,2113,2114,2115,2116,2117,2118,2119),
    (2120,2121,2122,2123,2124,2125,2126,2127,2128,2129,2130,2131,2132,2133,2134,2135),
    (2136,2137,2138,2139,2140,2141,2142,2143,2144,2145,2146,2147,2148,2149,2150,2151),
    (2152,2153,2154,2155,2156,2157,2158,2159,2160,2161,2162,2163,2164,2165,2166,2167),
    (2168,116,2169,2170,116,2171,2172,116,116,116,116,116,501,501,2173,2174),
    (2175,2176,2177,2178,2179,2180,2181,2182,2183,2184,2185,2186,2187,2188,2189,2190),
    (2191,2192,2193,2194,2195,2196,2197,2198,2199,2200,2201,2202,2203,2204,2205,2206),
    (2207,2208,2209,2210,2211,2212,2213,2214,2215,2216,2217,2218,2219,2220,2221,2222),
    (2223,2224,2225,2226,2227,2228,2229,2230,2231,2232,2233,2234,2235,2236,2237,2238),
    (2239,2240,2241,2242,2243,2244,2245,2246,2247,2248,2249,2250,2251,2252,2253,2254),
    (2255,2256,2257,2258,2259,2260,2261,2262,2263,2264,2265,2266,2267,2268,2269,2270),
    (2271,2272,2273,2274,116,74,74,74,74,74,74,2275,2276,2277,2278,502),
    (502,502,2279,2280,0,0,0,0,0,4,4,4,4,84,4,4),
    (2281,2282,2283,2284,2285,2286,2287,2288,2289,2290,2291,2292,2293,2294,2295,2296),
    (2297,2298,2299,2300,2301,2302,2303,2304,2305,2306,2307,2308,2309,2310,2311,2312),
    (2313,2314,2315,2316,2317,2318,0,2319,0,0,0,0,0,2320,0,0),
    (75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,501),
    (4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1050),
    (75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,0),
    (4,4,76,82,76,82,4,4,4,76,82,4,76,82,4,4),
    (4,4,4,4,4,4,4,9,4,4,9,4,76,82,4,4),
    (76,82,6,7,6,7,6,7,6,7,4,4,4,4,4,501),
    (4,4,4,4,4,4,4,4,4,4,9,9,4,4,4,4),
    (9,4,6,4,4,4,4,4,4,4,4,4,4,4,4,4),
    (74,74,4,4,4,6,7,6,7,6,7,6,7,9,0,0),
    (74,74,74,74,74,74,74,74,74,74,0,74,74,74,74,74),
    (74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0),
    (3,4,4,4,74,501,75,2321,6,7,6,7,6,7,6,7),
    (6,7,74,74,6,7,6,7,6,7,6,7,9,6,7,7),
    (74,2322,2323,2324,2325,2326,1945,2327,2328,2329,1405,1010,503,1009,2330,2330),
    (9,501,501,501,501,501,74,74,2331,2332,2333,501,75,4,74,74),
    (0,75,75,75,75,75,75,75,75,75,75,75,2334,75,2335,75),
    (2336,75,2337,75,2338,75,2339,75,2340,75,2341,75,2342,75,2343,75),
    (2344,75,2345,75,75,2346,75,2347,75,2348,75,75,75,75,75,75),
    (2349,2350,75,2351,2352,75,2353,2354,75,2355,2356,75,2357,2358,75,75),
    (75,75,75,75,2359,75,75,0,0,2360,2360,46,46,501,2361,75),
    (9,75,75,75,75,75,75,75,75,75,75,75,2362,75,2363,75),
    (2364,75,2365,75,2366,75,2367,75,2368,75,2369,75,2370,75,2371,75),
    (2372,75,2373,75,75,2374,75,2375,75,2376,75,75,75,75,75,75),
    (2377,2378,75,2379,2380,75,2381,2382,75,2383,2384,75,2385,2386,75,75),
    (75,75,75,75,2387,75,75,2388,2389,2390,2391,4,501,501,2392,75),
    (0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75),
    (74,74,81,78,79,1230,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,1083,1236,1237,1238,1239,1240,1241,1242),
    (74,2393,2394,2395,2396,2397,2398,2399,2400,2401,1237,2402,2403,2404,2405,2406),
    (74,2407,2408,2409,2410,1238,2411,2412,2413,2414,2415,2416,2417,2418,2419,1239),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420),
    (75,75,75,75,75,501,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0),
    (74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,501,4,4,4),
    (10,11,12,13,14,15,16,17,18,19,75,75,0,0,0,0),
    (2421,2422,2423,2424,2425,2426,2427,2428,2429,2430,2431,1352,2432,2433,2434,2435),
    (2436,2437,2438,2439,2440,2441,2442,2443,2444,2445,2446,2447,2448,2449,2450,2451),
    (2452,2453,2454,2455,2456,2457,2458,2459,2460,2461,2462,2463,2464,2465,75,502),
    (766,766,766,4,502,502,502,502,502,502,502,502,502,502,4,501),
    (2466,2467,2468,2469,2470,2471,2472,2473,2474,2475,2476,2477,2478,2479,2480,2481),
    (2482,2483,2484,2485,2486,2487,2488,2489,2490,2491,2492,2493,501,501,502,502),
    (75,75,75,75,75,75,2322,2323,2324,2325,2326,1945,2327,2328,2329,2321),
    (502,502,4,4,4,4,4,4,0,0,0,0,0,0,0,0),
    (46,46,46,46,46,46,46,501,501,501,501,501,501,501,501,501),
    (46,46,2494,2495,2496,2497,2498,2499,2500,2501,2502,2503,2504,2505,2506,2507),
    (116,116,2508,2509,2510,2511,2512,2513,2514,2515,2516,2517,2518,2519,2520,2521),
    (2522,2523,2524,2525,2526,2527,2528,2529,2530,2531,2532,2533,2534,2535,2536,2537),
    (2538,2539,2540,2541,2542,2543,2544,2545,2546,2547,2548,2549,2550,2551,2552,2553),
    (2554,2555,2556,2557,2558,2559,2560,2561,2562,2563,2564,2565,2566,2567,2568,2569),
    (501,116,116,116,116,116,116,116,116,2570,2571,2572,2573,2574,2575,2576),
    (2577,2578,2579,2580,2581,2582,2583,2584,501,46,46,2585,2586,2587,116,75),
    (2588,2589,2590,2591,2592,116,2593,2594,2595,2596,2597,2598,2599,2600,2601,2602),
    (2603,2604,2605,2606,2607,2608,2609,2610,2611,2612,2613,2614,2615,2616,2617,116),
    (2618,2619,2620,2621,2622,2623,2624,2625,2626,2627,2628,2629,2630,2631,2632,2633),
    (2634,2635,2636,2637,2638,2639,2640,2641,2642,2643,2644,2645,2646,2647,2648,2649),
    (2650,2651,2652,2653,2654,2655,2656,2657,2658,2659,2660,2661,2662,0,0,0),
    (0,501,501,501,501,2663,2664,75,501,501,116,75,75,75,75,75),
    (75,75,513,75,75,75,1050,75,75,75,75,513,75,75,75,75),
    (75,75,75,1045,1045,513,513,1045,74,74,74,74,1050,0,0,0),
    (83,84,85,1064,1065,1066,74,74,5,74,0,0,0,0,0,0),
    (75,75,75,75,4,4,4,4,0,0,0,0,0,0,0,0),
    (1045,1045,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045),
    (1045,1045,1045,1045,1050,513,0,0,0,0,0,0,0,0,4,4),
    (502,502,75,75,75,75,75,75,4,4,4,75,4,75,75,513),
    (75,75,75,75,75,75,513,513,513,513,513,504,504,504,4,4),
    (75,75,75,75,75,75,75,513,513,513,513,513,513,513,513,513),
    (513,513,1045,1340,0,0,0,0,0,0,0,0,0,0,0,4),
    (1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,0,0,0),
    (75,75,75,1049,1045,1045,513,513,513,513,1045,1045,513,513,1045,1045),
    (1340,4,4,4,4,4,4,4,4,4,4,4,4,4,0,501),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,4,4),
    (75,75,75,75,75,513,501,75,75,75,75,75,75,75,75,75),
    (10,11,12,13,14,15,16,17,18,19,75,75,75,75,75,0),
    (75,75,75,75,75,75,75,75,75,513,513,513,513,513,513,1045),
    (1045,513,513,1045,1045,513,513,0,0,0,0,0,0,0,0,0),
    (75,75,75,513,75,75,75,75,75,75,75,75,513,1045,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,4,4,4,4),
    (501,75,75,75,75,75,75,74,74,74,75,1045,513,1045,75,75),
    (502,75,502,502,504,75,75,502,502,75,75,75,75,75,502,502),
    (75,502,75,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,75,75,501,4,4),
    (75,75,75,75,75,75,75,75,75,75,75,1045,513,513,1045,1045),
    (4,4,75,501,501,1045,1050,0,0,0,0,0,0,0,0,0),
    (0,75,75,75,75,75,75,0,0,75,75,75,75,75,75,0),
    (0,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0),
    (116,116,116,2665,116,116,116,116,116,116,116,46,501,501,501,501),
    (116,116,116,116,116,116,116,116,116,501,46,46,0,0,0,0),
    (2666,2667,2668,2669,2670,2671,2672,2673,2674,2675,2676,2677,2678,2679,2680,2681),
    (2682,2683,2684,2685,2686,2687,2688,2689,2690,2691,2692,2693,2694,2695,2696,2697),
    (2698,2699,2700,2701,2702,2703,2704,2705,2706,2707,2708,2709,2710,2711,2712,2713),
    (2714,2715,2716,2717,2718,2719,2720,2721,2722,2723,2724,2725,2726,2727,2728,2729),
    (2730,2731,2732,2733,2734,2735,2736,2737,2738,2739,2740,2741,2742,2743,2744,2745),
    (75,75,75,1045,1045,513,1045,1045,513,1045,1045,4,1045,1050,0,0),
    (1229,1229,1229,1229,0,0,0,0,0,0,0,0,0,0,0,0),
    (1229,1229,1229,1229,1229,1229,1229,0,0,0,0,1229,1229,1229,1229,1229),
    (1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,1229,0,0,0,0),
    (2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746,2746),
    (2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747),
    (2748,2749,2750,2751,2752,2753,2754,2755,2755,2756,2757,2758,2759,2760,2761,2762),
    (2763,2764,2765,2766,2767,2768,2769,2770,2771,2772,2773,2774,2775,2776,2777,2778),
    (2779,2780,2781,2782,2783,2784,2785,2786,2787,2788,2789,2790,2791,2792,2793,2794),
    (2795,2796,2797,2798,2799,2800,2801,2802,2803,2804,2805,2806,2807,2808,2809,2810),
    (2811,2812,2813,2814,2815,2816,2817,2818,2819,2820,2821,2822,2823,2824,2825,2826),
    (2827,2828,2829,2830,2831,2832,2833,2834,2835,2836,2837,2838,2767,2839,2840,2841),
    (2842,2843,2844,2845,2846,2847,2848,2849,2850,2851,2852,2853,2854,2855,2856,2857),
    (2858,2859,2860,2861,2862,2863,2864,2865,2866,2867,2868,2869,2870,2871,2872,2873),
    (2874,2875,2876,2877,2878,2879,2880,2881,2882,2883,2884,2885,2886,2887,2888,2889),
    (2890,2891,2892,2893,2894,2895,2896,2897,2898,2899,2900,2901,2902,2903,2904,2905),
    (2906,2857,2907,2908,2909,2910,2911,2912,2913,2914,2841,2915,2916,2917,2918,2919),
    (2920,2921,2922,2923,2924,2925,2926,2927,2928,2929,2930,2931,2932,2933,2934,2767),
    (2935,2936,2937,2938,2939,2940,2941,2942,2943,2944,2945,2946,2947,2948,2949,2950),
    (2951,2952,2953,2954,2955,2956,2957,2958,2959,2960,2961,2843,2962,2963,2964,2965),
    (2966,2967,2968,2969,2970,2971,2972,2973,2974,2975,2976,2977,2978,2979,2980,2981),
    (2982,2983,2984,2985,2986,2987,2988,2989,2990,2991,2992,2993,2994,2995,2996,2997),
    (2998,2999,3000,3001,3002,3003,3004,3005,3006,3007,3008,3009,3010,3011,2420,2420),
    (3012,2420,3013,2420,2420,3014,3015,3016,3017,3018,3019,3020,3021,3022,3023,2420),
    (3024,2420,3025,2420,2420,3026,3027,2420,2420,2420,3028,3029,3030,3031,3032,3033),
    (3034,3035,3036,3037,3038,3039,3040,3041,3042,3043,3044,3045,3046,3047,3048,3049),
    (3050,3051,3052,3053,3054,3055,3056,3057,3058,3059,3060,3061,3062,3063,3064,3065),
    (3066,3067,3068,3069,3070,3071,3072,2896,3073,3074,3075,3076,3077,3078,3078,3079),
    (3080,3081,3082,3083,3084,3085,3086,3026,3087,3088,3089,3090,3091,3092,0,0),
    (3093,3094,3095,3096,3097,3098,3099,3100,3040,3101,3102,3103,3012,3104,3105,3106),
    (3107,3108,3109,3110,3111,3112,3113,3114,3115,3049,3116,3050,3117,3118,3119,3120),
    (3121,3013,2788,3122,3123,3124,2858,2945,3125,3126,3057,3127,3058,3128,3129,3130),
    (3015,3131,3132,3133,3134,3135,3016,3136,3137,3138,3139,3140,3141,3072,3142,3143),
    (2896,3144,3076,3145,3146,3147,3148,3149,3081,3150,3025,3151,3082,2839,3152,3083),
    (3153,3085,3154,3155,3156,3157,3158,3087,3021,3159,3088,3160,3089,3161,2755,3162),
    (3163,3164,3165,3166,3167,3168,3169,3170,3171,3172,0,0,0,0,0,0),
    (116,116,116,116,116,116,116,0,0,0,0,0,0,0,0,0),
    (0,0,0,116,116,116,116,116,0,0,0,0,0,3173,3174,3175),
    (75,75,75,75,75,75,75,75,75,8,3176,3177,3178,3179,3180,3181),
    (3182,3183,3184,3185,3186,3187,3188,0,3189,3190,3191,3192,3193,0,3194,0),
    (3195,3196,0,3197,3198,0,3199,3200,3201,3202,3203,3204,3205,3206,3207,75),
    (75,75,46,46,46,46,46,46,46,46,46,46,46,46,46,46),
    (46,46,46,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,7,6),
    (74,74,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,74,74,74,74,74,74,74,74),
    (75,75,75,75,75,75,75,75,75,75,75,75,5,74,74,74),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513),
    (4,4,4,4,4,4,4,6,7,4,0,0,0,0,0,0),
    (502,502,502,502,502,502,502,504,504,504,504,504,504,504,502,502),
    (4,9,9,47,47,6,7,6,7,6,7,6,7,6,7,6),
    (7,6,7,6,7,4,4,6,7,4,4,4,4,47,47,47),
    (4,4,4,0,4,4,4,4,9,6,7,6,7,6,7,4),
    (4,4,8,9,8,8,8,0,4,5,4,4,0,0,0,0),
    (75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,77),
    (0,4,4,4,5,4,4,4,6,7,4,8,4,9,4,4),
    (4,3208,3209,3210,3211,3212,3213,3214,3215,3216,3217,3218,3219,3220,3221,3222),
    (3223,3224,3225,3226,3227,3228,3229,3230,3231,3232,3233,6,4,7,46,47),
    (46,3234,3235,3236,3237,3238,3239,3240,3241,3242,3243,3244,3245,3246,3247,3248),
    (3249,3250,3251,3252,3253,3254,3255,3256,3257,3258,3259,6,8,7,8,6),
    (7,4,6,7,4,4,75,75,75,75,75,75,75,75,75,75),
    (501,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,501,501),
    (0,0,75,75,75,75,75,75,0,0,75,75,75,75,75,75),
    (0,0,75,75,75,75,75,75,0,0,75,75,75,0,0,0),
    (5,5,8,46,74,5,5,0,74,8,8,8,8,74,74,0),
    (0,0,0,0,0,0,0,0,0,77,77,77,74,74,0,0)
  );

const
  UCO_TABLE_1 : array[0..1023] of Word = (
    0,1,2,3,4,5,6,7,8,9,10,11,12,13,12,12,14,15,10,10,
    10,10,10,10,16,10,17,18,12,12,12,12,12,12,12,19,10,10,10,10,
    10,10,10,20,21,10,10,22,10,10,10,23,24,25,26,27,28,29,30,31,
    32,33,34,10,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,
    35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,35,
    35,35,35,35,35,36,35,35,35,35,37,35,35,35,35,38,35,35,35,35,
    35,35,39,40,10,10,41,10,35,35,35,35,42,35,35,35,35,35,35,35,
    35,43,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,44,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,
    10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,10,45,45,45,45,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,46,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,
    45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,45,
    45,45,45,46
  );

  UCO_TABLE_2 : array[0..46] of array[0..31] of Word = (
    (0,1,2,3,4,4,4,5,6,7,8,9,10,11,12,13,3,3,3,3,14,4,15,16,4,17,18,19,20,4,21,3),
    (22,23,24,4,25,26,27,28,4,29,4,30,31,32,33,34,4,4,4,4,4,4,4,4,4,35,36,37,38,39,3,3),
    (40,41,42,43,44,45,3,46,47,48,49,3,4,50,51,52,53,54,55,56,57,3,58,59,4,60,61,62,63,64,3,3),
    (4,4,65,3,66,67,68,69,4,70,71,72,73,3,3,3,3,3,3,74,4,75,76,77,78,79,80,81,82,81,83,35),
    (84,85,86,87,88,89,90,91,92,93,94,95,96,97,98,99,100,101,102,3,103,104,105,106,107,108,109,110,111,112,113,114),
    (4,115,116,117,4,118,119,3,3,3,3,3,4,120,121,3,4,122,123,124,4,125,126,127,128,129,130,3,3,3,3,3),
    (4,131,3,3,3,132,133,134,135,136,137,3,3,138,139,140,141,142,143,4,144,145,4,146,147,3,3,148,3,3,4,149),
    (150,151,152,153,154,155,3,3,156,157,158,159,160,161,162,163,3,3,3,3,3,3,3,164,165,166,167,3,3,168,169,170),
    (4,171,4,172,4,4,4,4,4,4,4,4,4,4,4,4,4,173,4,4,4,4,4,4,174,4,4,4,175,3,3,3),
    (176,177,178,179,4,4,4,4,4,4,180,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,81,4,4,181),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4),
    (4,182,183,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,5),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,130,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,3,3,184,185,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,146,44,186,4,44,161,187,4,188,189,190,191,3,3,3),
    (3,3,3,3,3,3,3,3,3,3,192,193,3,3,3,3,3,3,194,195,196,197,198,3,4,4,199,200,201,3,3,202),
    (4,4,4,4,4,4,36,203,44,3,3,3,4,4,4,204,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,205),
    (4,4,4,4,4,4,4,4,4,206,207,208,4,4,4,4,4,4,4,4,4,4,4,209,3,3,3,3,3,3,3,3),
    (4,4,4,210,211,212,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (213,213,213,213,213,213,213,214,213,213,213,213,213,213,213,213,213,213,213,213,213,215,216,217,218,219,220,213,213,213,221,3),
    (213,213,213,213,213,213,213,222,213,223,224,225,226,227,228,229,213,213,230,3,3,3,231,231,213,213,232,233,3,3,3,3),
    (234,235,236,237,238,239,240,241,242,243,244,245,246,234,235,247,237,248,249,250,241,251,252,253,254,255,256,257,258,259,260,261),
    (213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,218,262,218,263,264,265,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,266,267,3,3,3,3,3,3),
    (268,269,270,271,272,3,3,3,4,273,274,3,3,3,3,3,3,3,3,3,81,275,4,276,3,3,3,3,3,3,3,3),
    (3,3,3,3,3,3,81,277,3,3,3,3,3,3,81,278,3,3,3,3,3,3,44,279,3,3,3,3,3,3,3,280),
    (4,4,4,4,4,4,281,3,282,283,284,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (3,3,3,285,286,287,3,3,288,289,3,3,3,3,3,3,290,291,292,293,294,295,3,296,3,3,3,3,3,3,3,3),
    (213,297,213,213,298,299,300,222,301,213,213,213,213,302,3,303,304,305,306,307,3,3,3,3,213,213,213,213,213,213,213,308),
    (213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,213,309,310,213,213,213,213,213,213,311,312),
    (297,213,313,213,314,315,316,3,213,213,213,213,213,213,213,213,213,213,317,318,319,213,320,321,213,213,213,213,322,213,213,323),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,3,324,324,324,324,324,324,324,324),
    (325,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,326,324,324,324,324,324,324,324,324,324,324),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,327),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,325,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (328,329,330,331,332,333,334,335,336,337,338,339,340,341,342,343,344,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,324,345,324,324,324,324,324),
    (324,324,324,346,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (347,348,348,348,3,3,3,3,218,218,218,218,218,218,218,349,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3),
    (350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350),
    (350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,350,351)
  );

  UCO_TABLE_3 : array[0..351] of array[0..31] of Word = (
    (75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,0,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0),
    (4,4,4,0,0,0,0,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,3260,3261,3262,3263,3264,3265),
    (3266,3267,1085,3268,3269,3270,3271,3272,3273,3274,3275,1244,3276,3277,3278,3279,3280,3281,3282,3283,0,0,0,74,74,74,74,74,74,74,74,74),
    (3284,3285,2322,2326,1946,3286,1941,1947,2326,2331,1946,3287,3286,1940,1941,2326,2331,1946,3287,3286,1940,1942,1947,2331,2322,2322,2322,2323,2323,2323,2323,2326),
    (2331,2331,2331,2331,2331,2333,1946,1946,1946,1946,3287,3288,3286,3286,3286,3286,3286,1940,1941,2326,1946,84,84,1899,85,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,1089,83,74,74,74,0,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0),
    (74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,504,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (504,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,3260,3261,3262,3263,3264,3265,3266,3267,0,0,0,0),
    (81,1231,1083,1239,0,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,3289,75,75,75,75,75,75,75,75,3290,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,502,502,502,502,502,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,4),
    (75,75,75,75,0,0,0,0,75,75,75,75,75,75,75,75,4,2322,2323,2331,2332,3287,0,0,0,0,0,0,0,0,0,0),
    (3291,3292,3293,3294,3295,3296,3297,3298,3299,3300,3301,3302,3303,3304,3305,3306,3307,3308,3309,3310,3311,3312,3313,3314,3315,3316,3317,3318,3319,3320,3321,3322),
    (3323,3324,3325,3326,3327,3328,3329,3330,3331,3332,3333,3334,3335,3336,3337,3338,3339,3340,3341,3342,3343,3344,3345,3346,3347,3348,3349,3350,3351,3352,3353,3354),
    (3355,3356,3357,3358,3359,3360,3361,3362,3363,3364,3365,3366,3367,3368,3369,3370,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0,3371,3372,3373,3374,3375,3376,3377,3378,3379,3380,3381,3382,3383,3384,3385,3386),
    (3387,3388,3389,3390,3391,3392,3393,3394,3395,3396,3397,3398,3399,3400,3401,3402,3403,3404,3405,3406,0,0,0,0,3407,3408,3409,3410,3411,3412,3413,3414),
    (3415,3416,3417,3418,3419,3420,3421,3422,3423,3424,3425,3426,3427,3428,3429,3430,3431,3432,3433,3434,3435,3436,3437,3438,3439,3440,3441,3442,0,0,0,0),
    (75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,4,3443,3444,3445,3446,3447,3448,3449,3450,3451,3452,3453,0,3454,3455,3456,3457),
    (3458,3459,3460,3461,3462,3463,3464,3465,3466,3467,3468,0,3469,3470,3471,3472,3473,3474,3475,0,3476,3477,0,3478,3479,3480,3481,3482,3483,3484,3485,3486),
    (3487,3488,0,3489,3490,3491,3492,3493,3494,3495,3496,3497,3498,3499,3500,3501,3502,3503,0,3504,3505,3506,3507,3508,3509,3510,0,3511,3512,0,0,0),
    (75,75,75,75,75,75,75,75,75,3513,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,3514,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (501,501,501,501,501,501,0,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501),
    (501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,0,501,501,501,501,501,501,501,501,501,0,0,0,0,0),
    (75,75,75,75,75,75,0,0,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,0,0,0,75,0,0,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,4,81,78,79,1083,1236,1084,1085,1244),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,74,74,81,78,79,1230,1231,1083,1236),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0),
    (0,0,0,0,0,0,0,81,78,79,1230,1230,1231,1083,1236,1084,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,0,0,0,0,0,81,1231,1083,1236,1084),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,81,1083,1236,1084,78,79,0,0,0,4),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,4),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,3515,84,75,75),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,0,0,1084,3260,3261,3262,3263,3264,3265,3266,3267,1085,3268,3269,3270,3271),
    (3272,3273,3274,3275,1244,3276,3277,3278,3279,3280,3281,3282,3283,3516,3517,3518,3519,3520,3521,3522,3523,3524,3525,1903,83,1898,3526,84,3527,1899,85,1904),
    (75,513,513,513,0,513,513,0,0,0,0,0,513,504,513,502,75,75,75,75,0,75,75,75,0,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,502,507,504,0,0,0,0,1050),
    (81,78,79,1230,1083,1236,1084,1085,84,0,0,0,0,0,0,0,4,4,4,4,4,4,4,4,4,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,81,1239,4),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,81,1083,1236),
    (75,75,75,75,75,75,75,75,74,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,502,504,0,0,0,0,81,1231,1083,1236,1084,4,4,4,4,4,4,4,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,4,4,4,4,4,4,4),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,81,78,79,1230,1083,1236,1084,1085),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,81,78,79,1230,1083,1236,1084,1085),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,4,4,4,4,0,0,0),
    (0,0,0,0,0,0,0,0,0,81,78,79,1230,1083,1236,1084,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (3528,3529,3530,3531,3532,3533,3534,3535,3536,3537,3538,3539,3540,3541,3542,3543,3544,3545,3546,3547,3548,3549,3550,3551,3552,3553,3554,3555,3556,3557,3558,3559),
    (3560,3561,3562,3563,3564,3565,3566,3567,3568,3569,3570,3571,3572,3573,3574,3575,3576,3577,3578,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (3579,3580,3581,3582,3583,3584,3585,3586,3587,3588,3589,3590,3591,3592,3593,3594,3595,3596,3597,3598,3599,3600,3601,3602,3603,3604,3605,3606,3607,3608,3609,3610),
    (3611,3612,3613,3614,3615,3616,3617,3618,3619,3620,3621,3622,3623,3624,3625,3626,3627,3628,3629,0,0,0,0,0,0,0,81,1231,1083,1239,1084,1085),
    (75,75,75,75,502,502,502,502,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,75,75,75,75,501,75,3630,3631,3632,3633,3634,3635,3636,3637,3638,3639,3640,3641,3642,3643,3644,3645),
    (3646,3647,3648,3649,3650,3651,0,0,0,502,502,502,502,502,9,501,3652,3653,3654,3655,3656,3657,3658,3659,3660,3661,3662,3663,3664,3665,3666,3667),
    (3668,3669,3670,3671,3672,3673,0,0,0,0,0,0,0,0,8,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,3260,3261,3262,3263,3264,3265,3266,3267,84,83,1898,1899,0),
    (75,75,75,75,75,75,75,75,75,75,0,502,502,9,0,0,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,75,75,75,501,75,75,0,0,0,0,0,0,0,0,4,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,504,504,513,504,504,504),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,81,78,79),
    (1230,1231,1083,1236,1237,1084,84,75,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,504,504,502,502,502,504,502,504,504,504,504,81,1083,1236,1084,4,4,4,4,4,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,502,504,502,504,4,4,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,81,78,79,1230,1083,1236,1084,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (1045,513,1045,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513,513,513,513,513,513,513,513),
    (513,513,513,513,513,513,1050,4,4,4,4,4,4,4,0,0,0,0,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239),
    (1240,1241,1242,1243,1084,1085,10,11,12,13,14,15,16,17,18,19,1050,75,75,513,513,75,0,0,0,0,0,0,0,0,0,1050),
    (513,513,1045,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,3674,75,3675,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,3676,75,75,75,75,1045,1045,1045,513,513,513,513,1045,1045,1050,1049,4,4,77,4,4),
    (4,4,513,0,0,0,0,0,0,0,0,0,0,77,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (502,502,502,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,513,513,513,513,513,1045,513,3677,3678,513,513,513,1050,1050,0,10,11,12,13,14,15,16,17,18,19),
    (4,4,4,4,75,1045,1045,75,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1049,4,4,75,0,0,0,0,0,0,0,0,0),
    (513,513,1045,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,513,513,513,513,513,1045),
    (1340,75,75,75,75,4,4,4,4,513,1049,513,513,4,1045,513,10,11,12,13,14,15,16,17,18,19,75,4,75,4,4,4),
    (0,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,1085,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,1045,1045,513,1340,1049,513,4,4,4,4,4,4,513,75),
    (75,513,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,0,75,0,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75),
    (75,75,75,75,75,75,75,75,75,4,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513),
    (1045,1045,1045,513,513,513,513,513,513,1049,1050,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (513,513,1045,1045,0,75,75,75,75,75,75,75,75,0,0,75,75,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,0,75,75,0,75,75,75,75,75,0,1049,1049,75,1045,1045),
    (513,1045,1045,1045,1045,0,0,1045,1045,0,0,3679,3680,1340,0,0,75,0,0,0,0,0,0,1045,0,0,0,0,0,75,75,75),
    (75,75,1045,1045,0,0,502,502,502,502,502,502,502,0,0,0,502,502,502,502,502,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,3681,75,3682,75,75,75,75,0,75,0,0,3683,0,75,3684,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,1045,1045,1045,513,513,513,513,513),
    (513,0,1045,0,0,3685,0,3686,3687,1045,1045,0,1045,1045,1050,1340,1050,75,513,75,4,4,0,4,4,0,0,0,0,0,0,0),
    (0,513,513,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,513,513,513,513),
    (1045,1045,1050,513,513,1045,1049,75,75,75,75,4,4,4,4,4,10,11,12,13,14,15,16,17,18,19,4,4,0,4,502,75),
    (75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,513,513,1045,513,3688,3689,1045,3690,513),
    (513,1045,1050,1049,75,75,4,75,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,0,0,1045,1045,3691,3692,513,513,1045,1050),
    (1049,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,75,75,75,75,513,513,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,513,513,513,513,1045,1045,513,1045,1050),
    (513,4,4,4,75,0,0,0,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (4,4,4,4,4,4,4,4,4,4,4,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,513,1045,513,1045,1045,513,513,513,513,513,513,1340,1049,75,4,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,10,11,12,13,14,15),
    (16,17,18,19,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,513,1045,513),
    (1045,1045,513,513,513,513,1045,513,513,513,513,1050,0,0,0,0,10,11,12,13,14,15,16,17,18,19,1083,1236,4,4,4,74),
    (75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,513,513,513,513,513,1045,1050,1049,4,0,0,0,0),
    (3693,3694,3695,3696,3697,3698,3699,3700,3701,3702,3703,3704,3705,3706,3707,3708,3709,3710,3711,3712,3713,3714,3715,3716,3717,3718,3719,3720,3721,3722,3723,3724),
    (3725,3726,3727,3728,3729,3730,3731,3732,3733,3734,3735,3736,3737,3738,3739,3740,3741,3742,3743,3744,3745,3746,3747,3748,3749,3750,3751,3752,3753,3754,3755,3756),
    (10,11,12,13,14,15,16,17,18,19,1083,1236,1237,1238,1239,1240,1241,1242,1243,0,0,0,0,0,0,0,0,0,0,0,0,75),
    (75,75,75,75,75,75,75,0,0,75,0,0,75,75,75,75,75,75,75,75,0,75,75,0,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,1045,1045,1045,0,1045,3757,0,0,513,513,1340,1050,75),
    (1045,75,1045,1049,4,4,4,0,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,1045,513,513,513,513,0,0,513,513,1045,1045,1045,1045),
    (1050,75,4,75,1045,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,513,513,513,513,513,513,513,513,513,513,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513,1050,513,513,513,513,1045,75,513,513,513,513,4),
    (4,4,4,4,4,4,4,1050,0,0,0,0,0,0,0,0,75,513,513,513,513,513,513,1045,1045,513,513,513,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,513,513,513,513,513,513,513,513,513,513,513,513,513,1045,513,1050,4,4,4,75,4,4),
    (4,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0),
    (4,4,4,4,4,4,4,4,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (513,1045,513,513,513,1045,513,1045,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,513,513,513,513,513,513,513,0,513,513,513,513,513,513,1045,1050),
    (75,4,4,4,4,4,0,0,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,81,78,79,1230,1231,1232),
    (1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,0,0,0,4,4,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,513,513,513,513,513,513,513,513,513,513,513,513,513,513),
    (513,513,513,513,513,513,513,513,0,1045,513,513,513,513,513,513,513,1045,513,513,1045,513,513,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,0,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513,513,513,513,513,513,0,0,0,513,0,513,513,0,513),
    (513,513,1049,513,1050,1050,75,513,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (75,75,75,75,75,75,0,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,1045,1045,1045,1045,1045,0,513,513,0,1045,1045,513,1045,1050,75,0,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,501,75,75,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513,513,1045,1045,4,4,0,0,0,0,0,0,0),
    (513,513,75,1045,75,75,75,75,75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,1045,1045,513,513,513,513,513,0,0,0,1045,1045),
    (513,1340,1050,4,4,4,4,4,4,4,4,4,4,4,4,4,10,11,12,13,14,15,16,17,18,19,513,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (3758,1098,3759,3760,1099,3761,1100,3762,1101,1064,1064,1102,1065,1103,1066,1104,83,84,84,85,3758,74,74,74,74,74,74,74,74,5,5,5),
    (5,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,4),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,3763,3763,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,3763,75,75,75,75,75,75),
    (75,75,75,75,75,75,3764,75,75,75,75,3765,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,3763,75,3766,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,3765,0,0,0,0,0,0),
    (2323,2324,2325,2326,1945,2327,2328,2329,2324,2325,2326,1945,2327,2328,2329,2325,2326,1945,2327,2328,2329,2322,2323,2324,2325,2326,1945,2327,2328,2329,2322,2323),
    (2324,2325,2326,2323,2324,2324,2325,2326,1945,2327,2328,2329,2322,2323,2324,2324,2325,2326,3767,3768,2322,2323,2324,2324,2325,2326,2324,2324,2325,2325,2325,2325),
    (1945,2327,2327,2327,2328,2328,2329,2329,2329,2329,2323,2324,2325,2326,1945,2322,2323,2324,2325,2325,2326,2326,2323,2324,2322,2323,3769,3770,3771,3769,3770,3772),
    (3284,3773,3284,3284,3285,3769,3770,3774,1946,2325,2326,1945,2327,2328,2329,0,4,4,4,4,4,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77),
    (513,75,75,75,75,75,75,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,513,513),
    (513,3775,3776,3777,3778,3779,3780,3781,3782,513,1045,1045,1045,513,513,1050,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,4,4,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,507,507,507,507,507,4,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,502,502,502,502,502,502,502,4,4,4,4,4,74,74,74,74),
    (501,501,501,501,4,74,0,0,0,0,0,0,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,1083,1084,1244,3783,3784),
    (3785,3786,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (501,501,501,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,3787,3788,3789,501,501,4,4,4,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (3790,3791,3792,3793,3794,3795,3796,3797,3798,3799,3800,3801,3802,3803,3804,3805,3806,3807,3808,3809,3810,3811,3812,3813,3814,3815,3816,3817,3818,3819,3820,3821),
    (3822,3823,3824,3825,3826,3827,3828,3829,3830,3831,3832,3833,3834,3835,3836,3837,3838,3839,3840,3841,3842,3843,3844,3845,3846,3847,3848,3849,3850,3851,3852,3853),
    (1089,81,78,79,1230,1231,1232,1233,1234,1235,1083,1995,1996,1997,1998,1999,1067,2000,2001,2002,81,78,79,4,4,4,4,0,0,0,0,0),
    (3854,3855,3856,3857,3858,3859,3860,3861,3862,3863,3864,3865,3866,3867,3868,3869,3870,3871,3872,3873,3874,3875,3876,3877,3878,0,0,3879,3880,3881,3882,3883),
    (3884,3885,3886,3887,3888,3889,3890,3891,3892,3893,3894,3895,3896,3897,3898,3899,3900,3901,3902,3903,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,513,75,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045),
    (1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045,1045),
    (1045,1045,1045,1045,1045,1045,1045,1045,0,0,0,0,0,0,0,513,513,513,513,501,501,501,501,501,501,501,501,501,501,501,501,501),
    (501,501,4,501,513,0,0,0,0,0,0,0,0,0,0,0,3904,3904,501,501,2322,3905,2323,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,501,501,501,501,0,501,501,501,501,501,501,501,0,501,501,0),
    (75,75,75,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,75,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,75,75,75,0,0,75,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,75,75,75,75,0,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0),
    (75,75,75,75,75,75,75,75,75,0,0,0,0,0,0,0,75,75,75,75,75,75,75,75,75,75,0,0,74,513,507,4),
    (77,77,77,77,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,10,11,12,13,14,15,16,17,18,19,74,74,74,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,513,0,0,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513),
    (513,513,513,513,513,513,513,0,0,0,0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,3906,3907),
    (3908,3909,3910,3911,3912,3913,3913,507,507,507,74,74,74,3914,3913,3913,3913,3913,3913,77,77,77,77,77,77,77,77,504,504,504,504,504),
    (504,504,504,74,74,502,502,502,502,502,504,504,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,502,502,502,502,74,74,74,74,74,74,74,74,74,74,74,74,74,3915,3916,3917,3918,3919),
    (3920,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,502,502,502,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (1089,81,78,79,1230,1231,1232,1233,1234,1235,1083,1995,1996,1997,1998,1999,1067,2000,2001,2002,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0),
    (81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,81,78,79,1230,1231,81,1231,0,0,0,0,0,0,0),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,116,116,116,116,116,116,116,0,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,598,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,598,0,598,598),
    (0,0,598,0,0,598,598,0,0,598,598,598,598,0,598,598,598,598,598,598,598,598,116,116,116,116,0,116,0,116,116,116),
    (116,116,116,116,0,116,116,116,116,116,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,598,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,598,598,0,598,598,598,598,0,0,598,598,598,598,598,598,598,598,0,598,598,598,598,598,598,598,0,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,598,598,0,598,598,598,598,0),
    (598,598,598,598,598,0,598,0,0,0,598,598,598,598,598,598,598,0,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,598,598,598,598,598,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (598,598,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (116,116,116,116,116,116,0,0,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,8,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,8,116,116,116,116),
    (116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,8,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,8,116,116,116,116,116,116,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,8,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,8,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,8,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,116,116,116,116,116,116,8,116,116,116,116,116,116,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598,598),
    (598,598,598,598,598,598,598,598,598,8,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116),
    (116,116,116,8,116,116,116,116,116,116,598,116,0,0,10,11,12,13,14,15,16,17,18,19,10,11,12,13,14,15,16,17),
    (18,19,10,11,12,13,14,15,16,17,18,19,10,11,12,13,14,15,16,17,18,19,10,11,12,13,14,15,16,17,18,19),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,74,74,74,74,513,513,513,513,513),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,74,74,74,74,74,74,74,74,513,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,513,74,74,4,4,4,4,4,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,513,513,513,513,513),
    (0,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (116,116,116,116,116,116,116,116,116,116,75,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,116,0),
    (0,0,0,0,0,116,116,116,116,116,116,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (502,502,502,502,502,502,502,0,502,502,502,502,502,502,502,502,502,502,502,502,502,502,502,502,502,0,0,502,502,502,502,502),
    (502,502,0,502,502,0,502,502,502,502,502,0,0,0,0,0,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501),
    (501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501,501),
    (501,501,501,501,501,501,501,501,501,501,501,501,501,501,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,502,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,502,502,502,502,502,502,502,501,501,501,501,501,501,501,0,0),
    (10,11,12,13,14,15,16,17,18,19,0,0,0,0,75,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,502,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,502,502,502,502,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,5),
    (75,75,75,75,75,75,75,75,75,75,75,501,503,503,504,502,10,11,12,13,14,15,16,17,18,19,0,0,0,0,0,0),
    (75,75,75,75,75,75,75,75,75,75,75,75,75,75,502,504,75,10,11,12,13,14,15,16,17,18,19,0,0,0,0,4),
    (75,75,75,502,75,75,502,75,75,75,75,75,75,75,502,502,75,75,75,75,75,502,0,0,0,0,0,0,0,0,75,501),
    (75,75,75,75,75,75,75,0,75,75,75,75,0,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0),
    (75,75,75,75,75,0,0,81,78,79,1230,1231,1232,1233,1234,1235,504,504,504,504,504,504,504,0,0,0,0,0,0,0,0,0),
    (3921,3922,3923,3924,3925,3926,3927,3928,3929,3930,3931,3932,3933,3934,3935,3936,3937,3938,3939,3940,3941,3942,3943,3944,3945,3946,3947,3948,3949,3950,3951,3952),
    (3953,3954,3955,3956,3957,3958,3959,3960,3961,3962,3963,3964,3965,3966,3967,3968,3969,3970,3971,3972,3973,3974,3975,3976,3977,3978,3979,3980,3981,3982,3983,3984),
    (3985,3986,3987,3988,502,502,502,502,502,502,1049,501,0,0,0,0,10,11,12,13,14,15,16,17,18,19,0,0,0,0,4,4),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240),
    (1241,1242,1243,1084,3260,3261,3262,3263,3264,3265,3266,3267,1085,3268,3269,3270,3271,3272,3273,3274,3275,1244,3276,3277,3278,3279,3280,3281,3282,3283,3516,3517),
    (3516,3989,3990,81,78,79,1230,1231,1232,1233,1234,1235,74,83,84,85,5,81,78,1244,3516,0,0,0,0,0,0,0,0,0,0,0),
    (0,81,78,79,1230,1231,1232,1233,1234,1235,1083,1236,1237,1238,1239,1240,1241,1242,1243,1084,3260,3261,3262,3263,3264,3265,3266,3267,1085,3268,3269,3270),
    (3271,3272,3273,3274,3275,1244,3276,3277,3278,3279,3280,3281,3282,3283,74,78,79,1230,1231,1232,1233,1234,1235,1083,3262,3264,3268,1244,84,1903,0,0),
    (75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75),
    (0,75,75,0,75,0,0,75,0,75,75,75,75,75,75,75,75,75,75,0,75,75,75,75,0,75,0,75,0,0,0,0),
    (0,0,75,0,0,0,0,75,0,75,0,75,0,75,75,75,0,75,75,0,75,0,0,75,0,75,0,75,0,75,0,75),
    (0,75,75,0,75,0,0,75,75,75,75,0,75,75,75,75,75,75,75,0,75,75,75,75,0,75,75,75,75,0,75,0),
    (75,75,75,75,75,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0),
    (0,75,75,75,0,75,75,75,75,75,0,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,75,0,0,0,0),
    (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (1089,1089,81,78,79,1230,1231,1232,1233,1234,1235,1089,1089,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,46,46,46,46,46),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0),
    (74,74,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,8,8,8,8,8,8,8,8,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,0,74,0,0,0,0,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,0,74),
    (74,74,74,74,74,74,74,74,74,74,74,0,0,0,0,74,74,74,74,74,74,74,74,74,74,0,0,0,0,0,0,0),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,0,74,74,74,74,74,74,74,74,74,74,74,74),
    (74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,74,10,11,12,13,14,15,16,17,18,19,74,0,0,0,0,0),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,0,0),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,0,0,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420),
    (2420,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420),
    (3991,3992,3993,3994,3995,3034,3996,3997,3998,3999,3035,4000,4001,4002,3036,4003,4004,4005,4006,4007,4008,4009,4010,4011,4012,4013,4014,3094,4015,4016,4017,4018),
    (4019,4020,4021,4022,4023,3099,3037,3038,3100,4024,4025,2845,4026,3039,4027,4028,4029,4030,4030,4030,4031,4032,4033,4034,4035,4036,4037,4038,4039,4040,4041,4042),
    (4043,4044,4045,4046,4047,4048,4048,3102,4049,4050,4051,4052,3041,4053,4054,4055,2998,4056,4057,4058,4059,4060,4061,4062,4063,4064,4065,4066,4067,4068,4069,4070),
    (4071,4072,4073,4074,4075,4076,4077,4078,4079,4080,4081,4081,4082,4083,4084,2841,4085,4086,4087,4088,4089,4090,4091,4092,3046,4093,4094,4095,4096,4097,4098,4099),
    (4100,4101,4102,4103,4104,4105,4106,4107,4108,4109,4110,4111,4112,4113,2787,4114,4115,4116,4116,4117,4118,4118,4119,4120,4121,4122,4123,4124,4125,4126,4127,4128),
    (4129,4130,4131,3047,4132,4133,4134,4135,3114,4135,4136,3049,4137,4138,4139,4140,3050,2760,4141,4142,4143,4144,4145,4146,4147,4148,4149,4150,4151,4152,4153,4154),
    (4155,4156,4157,4158,4159,4160,4161,4162,3051,4163,4164,4165,4166,4167,4168,3053,4169,4170,4171,4172,4173,4174,4175,4176,2788,3122,4177,4178,4179,4180,4181,4182),
    (4183,4184,3054,4185,4186,4187,4188,3165,4189,4190,4191,4192,4193,4194,4195,4196,4197,4198,4199,4200,4201,2858,4202,4203,4204,4205,4206,4207,4208,4209,4210,4211),
    (4212,3055,2945,4213,4214,4215,4216,4217,4218,4219,4220,3126,4221,4222,4223,4224,4225,4226,4227,4228,3127,4229,4230,4231,4232,4233,4234,4235,4236,4237,4238,4239),
    (4240,3129,4241,4242,4243,4244,4245,4246,4247,4248,4249,4250,4251,4251,4252,4253,3131,4254,4255,4256,4257,4258,4259,4260,2844,4261,4262,4263,4264,4265,4266,4267),
    (3137,4268,4269,4270,4271,4272,4273,4273,3138,3167,4274,4275,4276,4277,4278,2806,3140,4279,4280,3066,4281,4282,3020,4283,4284,3070,4285,4286,4287,4288,4288,4289),
    (4290,4291,4292,4293,4294,4295,4296,4297,4298,4299,4300,4301,4302,4303,4304,4305,4306,4307,4308,4309,4310,4311,4312,4313,4314,4315,3076,4316,4317,4318,4319,4320),
    (4321,4322,4323,4324,4325,4326,4327,4328,4329,4330,4331,4117,4332,4333,4334,4335,4336,4337,4338,4339,4340,4341,4342,4343,2862,4344,4345,4346,4347,4348,4349,3079),
    (4350,4351,4352,4353,4354,4355,4356,4357,4358,4359,4360,4361,4362,4363,4364,4365,4366,4367,4368,4369,2801,4370,4371,4372,4373,4374,4375,3147,4376,4377,4378,4379),
    (4380,4381,4382,4383,4384,4385,4386,4387,4388,4389,4390,4391,4392,4393,4394,4395,3152,3153,4396,4397,4398,4399,4400,4401,4402,4403,4404,4405,4406,4407,4408,3154),
    (4409,4410,4411,4412,4413,4414,4415,4416,4417,4418,4419,4420,4421,4422,4423,4424,4425,4426,4427,4428,4429,4430,4431,4432,4433,4434,4435,4436,4437,4438,3160,3160),
    (4439,4440,4441,4442,4443,4444,4445,4446,4447,4448,3161,4449,4450,4451,4452,4453,4454,4455,4456,4457,4458,4459,4460,4461,4462,4463,4464,4465,4466,4467,0,0),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,0,0,0,0,0,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420),
    (2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,2420,0,0,0,0,0,0),
    (0,77,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77,77),
    (513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,513,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0),
    (2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747),
    (2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,2747,0,0)
  );
  
const
  UC_PROP_REC_COUNT = 4468;
  UC_PROP_ARRAY : array[0..(UC_PROP_REC_COUNT-1)] of TUC_Prop = (
    (C:232;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:200;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:201;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:177;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:136;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:152;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:104;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:112;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:96;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:64;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:64;C3:0;N:1;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:64;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:64;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:64;C3:0;N:4;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:64;C3:0;N:5;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:64;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:64;C3:0;N:7;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:64;C3:0;N:8;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:64;C3:0;N:9;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$62;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$64;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$68;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6A;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6C;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6E;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$0;c:$0;);D:-1),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:88;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$41;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$42;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$43;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$44;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$45;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$46;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$47;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$48;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$49;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4A;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4B;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4C;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4D;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4E;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4F;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$50;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$51;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$52;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$53;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$54;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$55;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$56;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$57;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$58;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$59;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5A;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:120;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:208;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:1;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:128;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:10;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:11;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:12;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$0;c:$0;);D:0),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$0;c:$0;);D:1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E2;b:$0;c:$0;);D:2),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$0;c:$0;);D:3),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E4;b:$0;c:$0;);D:4),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$0;c:$0;);D:5),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E6;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$0;c:$0;);D:6),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E8;b:$0;c:$0;);D:7),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$0;c:$0;);D:8),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EA;b:$0;c:$0;);D:9),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$0;c:$0;);D:10),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EC;b:$0;c:$0;);D:11),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$0;c:$0;);D:12),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EE;b:$0;c:$0;);D:13),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$0;c:$0;);D:14),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$0;c:$0;);D:15),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F2;b:$0;c:$0;);D:16),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$0;c:$0;);D:17),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F4;b:$0;c:$0;);D:18),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$0;c:$0;);D:19),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F6;b:$0;c:$0;);D:20),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F8;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$0;c:$0;);D:21),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FA;b:$0;c:$0;);D:22),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$0;c:$0;);D:23),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FC;b:$0;c:$0;);D:24),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$0;c:$0;);D:25),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FE;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:26),
    (C:8;C3:0;N:0;UC:(a:$C1;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:27),(C:8;C3:0;N:0;UC:(a:$C2;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:28),
    (C:8;C3:0;N:0;UC:(a:$C3;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:29),(C:8;C3:0;N:0;UC:(a:$C4;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:30),
    (C:8;C3:0;N:0;UC:(a:$C5;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:31),(C:8;C3:0;N:0;UC:(a:$C6;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C7;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:32),(C:8;C3:0;N:0;UC:(a:$C8;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:33),
    (C:8;C3:0;N:0;UC:(a:$C9;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:34),(C:8;C3:0;N:0;UC:(a:$CA;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:35),
    (C:8;C3:0;N:0;UC:(a:$CB;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:36),(C:8;C3:0;N:0;UC:(a:$CC;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:37),
    (C:8;C3:0;N:0;UC:(a:$CD;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:38),(C:8;C3:0;N:0;UC:(a:$CE;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:39),
    (C:8;C3:0;N:0;UC:(a:$CF;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:40),(C:8;C3:0;N:0;UC:(a:$D0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D1;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:41),(C:8;C3:0;N:0;UC:(a:$D2;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:42),
    (C:8;C3:0;N:0;UC:(a:$D3;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:43),(C:8;C3:0;N:0;UC:(a:$D4;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:44),
    (C:8;C3:0;N:0;UC:(a:$D5;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:45),(C:8;C3:0;N:0;UC:(a:$D6;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:46),
    (C:8;C3:0;N:0;UC:(a:$D8;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D9;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:47),
    (C:8;C3:0;N:0;UC:(a:$DA;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:48),(C:8;C3:0;N:0;UC:(a:$DB;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:49),
    (C:8;C3:0;N:0;UC:(a:$DC;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:50),(C:8;C3:0;N:0;UC:(a:$DD;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:51),
    (C:8;C3:0;N:0;UC:(a:$DE;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$78;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:52),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$1;c:$0;);D:53),(C:8;C3:0;N:0;UC:(a:$0;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:54),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$1;c:$0;);D:55),(C:8;C3:0;N:0;UC:(a:$2;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:56),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$1;c:$0;);D:57),(C:8;C3:0;N:0;UC:(a:$4;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:58),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$1;c:$0;);D:59),(C:8;C3:0;N:0;UC:(a:$6;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:60),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9;b:$1;c:$0;);D:61),(C:8;C3:0;N:0;UC:(a:$8;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:62),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B;b:$1;c:$0;);D:63),(C:8;C3:0;N:0;UC:(a:$A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:64),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D;b:$1;c:$0;);D:65),(C:8;C3:0;N:0;UC:(a:$C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:66),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F;b:$1;c:$0;);D:67),(C:8;C3:0;N:0;UC:(a:$E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:68),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$10;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$1;c:$0;);D:69),(C:8;C3:0;N:0;UC:(a:$12;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:70),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$1;c:$0;);D:71),(C:8;C3:0;N:0;UC:(a:$14;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:72),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$17;b:$1;c:$0;);D:73),(C:8;C3:0;N:0;UC:(a:$16;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:74),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$19;b:$1;c:$0;);D:75),(C:8;C3:0;N:0;UC:(a:$18;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:76),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1B;b:$1;c:$0;);D:77),(C:8;C3:0;N:0;UC:(a:$1A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:78),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1D;b:$1;c:$0;);D:79),(C:8;C3:0;N:0;UC:(a:$1C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:80),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1F;b:$1;c:$0;);D:81),(C:8;C3:0;N:0;UC:(a:$1E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:82),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$21;b:$1;c:$0;);D:83),(C:8;C3:0;N:0;UC:(a:$20;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:84),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$1;c:$0;);D:85),(C:8;C3:0;N:0;UC:(a:$22;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:86),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$1;c:$0;);D:87),(C:8;C3:0;N:0;UC:(a:$24;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:88),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$26;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$1;c:$0;);D:89),(C:8;C3:0;N:0;UC:(a:$28;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:90),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$1;c:$0;);D:91),(C:8;C3:0;N:0;UC:(a:$2A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:92),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$1;c:$0;);D:93),(C:8;C3:0;N:0;UC:(a:$2C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:94),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$1;c:$0;);D:95),(C:8;C3:0;N:0;UC:(a:$2E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:96),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$0;c:$0;);D:97),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$32;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$1;c:$0;);D:98),
    (C:8;C3:0;N:0;UC:(a:$34;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:99),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$1;c:$0;);D:100),
    (C:8;C3:0;N:0;UC:(a:$36;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:101),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3A;b:$1;c:$0;);D:102),
    (C:8;C3:0;N:0;UC:(a:$39;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:103),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$1;c:$0;);D:104),
    (C:8;C3:0;N:0;UC:(a:$3B;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:105),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3E;b:$1;c:$0;);D:106),
    (C:8;C3:0;N:0;UC:(a:$3D;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:107),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3F;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$41;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$1;c:$0;);D:108),
    (C:8;C3:0;N:0;UC:(a:$43;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:109),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$46;b:$1;c:$0;);D:110),
    (C:8;C3:0;N:0;UC:(a:$45;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:111),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$48;b:$1;c:$0;);D:112),
    (C:8;C3:0;N:0;UC:(a:$47;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:113),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$1;c:$0;);D:114),
    (C:8;C3:0;N:0;UC:(a:$4C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:115),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$1;c:$0;);D:116),
    (C:8;C3:0;N:0;UC:(a:$4E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:117),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$1;c:$0;);D:118),
    (C:8;C3:0;N:0;UC:(a:$50;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:119),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$52;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$1;c:$0;);D:120),
    (C:8;C3:0;N:0;UC:(a:$54;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:121),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$1;c:$0;);D:122),
    (C:8;C3:0;N:0;UC:(a:$56;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:123),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$1;c:$0;);D:124),
    (C:8;C3:0;N:0;UC:(a:$58;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:125),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$1;c:$0;);D:126),
    (C:8;C3:0;N:0;UC:(a:$5A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:127),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$1;c:$0;);D:128),
    (C:8;C3:0;N:0;UC:(a:$5C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:129),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$1;c:$0;);D:130),
    (C:8;C3:0;N:0;UC:(a:$5E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:131),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$1;c:$0;);D:132),
    (C:8;C3:0;N:0;UC:(a:$60;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:133),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$1;c:$0;);D:134),
    (C:8;C3:0;N:0;UC:(a:$62;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:135),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$1;c:$0;);D:136),
    (C:8;C3:0;N:0;UC:(a:$64;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:137),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$66;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$1;c:$0;);D:138),
    (C:8;C3:0;N:0;UC:(a:$68;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:139),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$1;c:$0;);D:140),
    (C:8;C3:0;N:0;UC:(a:$6A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:141),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$1;c:$0;);D:142),
    (C:8;C3:0;N:0;UC:(a:$6C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:143),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$1;c:$0;);D:144),
    (C:8;C3:0;N:0;UC:(a:$6E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:145),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$1;c:$0;);D:146),
    (C:8;C3:0;N:0;UC:(a:$70;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:147),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$1;c:$0;);D:148),
    (C:8;C3:0;N:0;UC:(a:$72;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:149),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$1;c:$0;);D:150),
    (C:8;C3:0;N:0;UC:(a:$74;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:151),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$1;c:$0;);D:152),
    (C:8;C3:0;N:0;UC:(a:$76;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:153),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FF;b:$0;c:$0;);D:154),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$1;c:$0;);D:155),(C:8;C3:0;N:0;UC:(a:$79;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:156),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$1;c:$0;);D:157),(C:8;C3:0;N:0;UC:(a:$7B;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:158),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$1;c:$0;);D:159),(C:8;C3:0;N:0;UC:(a:$7D;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:160),
    (C:8;C3:0;N:0;UC:(a:$43;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$82;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$84;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$54;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$88;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$87;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$56;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8C;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8B;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$1;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$92;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$91;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$60;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F6;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$68;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$98;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3D;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DC;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$2;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$20;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$1;c:$0;);D:161),
    (C:8;C3:0;N:0;UC:(a:$A0;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:162),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A2;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A8;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A7;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$88;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B0;b:$1;c:$0;);D:163),(C:8;C3:0;N:0;UC:(a:$AF;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:164),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8A;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B4;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B3;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B6;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B5;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$92;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B8;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BC;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F7;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$1;c:$0;);D:-1),(C:16;C3:0;N:0;UC:(a:$C4;b:$1;c:$0;);LC:(a:$C6;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C4;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$1;c:$0;);D:-1),
    (C:16;C3:0;N:0;UC:(a:$C7;b:$1;c:$0;);LC:(a:$C9;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C7;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$1;c:$0;);D:-1),(C:16;C3:0;N:0;UC:(a:$CA;b:$1;c:$0;);LC:(a:$CC;b:$1;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CA;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$1;c:$0;);D:165),
    (C:8;C3:0;N:0;UC:(a:$CD;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:166),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$1;c:$0;);D:167),
    (C:8;C3:0;N:0;UC:(a:$CF;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:168),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$1;c:$0;);D:169),
    (C:8;C3:0;N:0;UC:(a:$D1;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:170),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D4;b:$1;c:$0;);D:171),
    (C:8;C3:0;N:0;UC:(a:$D3;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:172),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D6;b:$1;c:$0;);D:173),
    (C:8;C3:0;N:0;UC:(a:$D5;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:174),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$1;c:$0;);D:175),
    (C:8;C3:0;N:0;UC:(a:$D7;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:176),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$1;c:$0;);D:177),
    (C:8;C3:0;N:0;UC:(a:$D9;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:178),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$1;c:$0;);D:179),
    (C:8;C3:0;N:0;UC:(a:$DB;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:180),(C:8;C3:0;N:0;UC:(a:$8E;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$1;c:$0;);D:181),(C:8;C3:0;N:0;UC:(a:$DE;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:182),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$1;c:$0;);D:183),(C:8;C3:0;N:0;UC:(a:$E0;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:184),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$1;c:$0;);D:185),(C:8;C3:0;N:0;UC:(a:$E2;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:186),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E4;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$1;c:$0;);D:187),(C:8;C3:0;N:0;UC:(a:$E6;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:188),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$1;c:$0;);D:189),(C:8;C3:0;N:0;UC:(a:$E8;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:190),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$1;c:$0;);D:191),(C:8;C3:0;N:0;UC:(a:$EA;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:192),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$1;c:$0;);D:193),(C:8;C3:0;N:0;UC:(a:$EC;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:194),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$1;c:$0;);D:195),(C:8;C3:0;N:0;UC:(a:$EE;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:196),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:197),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$1;c:$0;);D:-1),
    (C:16;C3:0;N:0;UC:(a:$F1;b:$1;c:$0;);LC:(a:$F3;b:$1;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F1;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$1;c:$0;);D:198),(C:8;C3:0;N:0;UC:(a:$F4;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:199),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$1;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$1;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$1;c:$0;);D:200),(C:8;C3:0;N:0;UC:(a:$F8;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:201),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$1;c:$0;);D:202),(C:8;C3:0;N:0;UC:(a:$FA;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:203),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$1;c:$0;);D:204),(C:8;C3:0;N:0;UC:(a:$FC;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:205),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FF;b:$1;c:$0;);D:206),(C:8;C3:0;N:0;UC:(a:$FE;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:207),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$2;c:$0;);D:208),(C:8;C3:0;N:0;UC:(a:$0;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:209),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$2;c:$0;);D:210),(C:8;C3:0;N:0;UC:(a:$2;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:211),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$2;c:$0;);D:212),(C:8;C3:0;N:0;UC:(a:$4;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:213),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$2;c:$0;);D:214),(C:8;C3:0;N:0;UC:(a:$6;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:215),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9;b:$2;c:$0;);D:216),(C:8;C3:0;N:0;UC:(a:$8;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:217),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B;b:$2;c:$0;);D:218),(C:8;C3:0;N:0;UC:(a:$A;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:219),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D;b:$2;c:$0;);D:220),(C:8;C3:0;N:0;UC:(a:$C;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:221),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F;b:$2;c:$0;);D:222),(C:8;C3:0;N:0;UC:(a:$E;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:223),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$2;c:$0;);D:224),(C:8;C3:0;N:0;UC:(a:$10;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:225),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$2;c:$0;);D:226),(C:8;C3:0;N:0;UC:(a:$12;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:227),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$2;c:$0;);D:228),(C:8;C3:0;N:0;UC:(a:$14;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:229),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$17;b:$2;c:$0;);D:230),(C:8;C3:0;N:0;UC:(a:$16;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:231),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$19;b:$2;c:$0;);D:232),(C:8;C3:0;N:0;UC:(a:$18;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:233),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1B;b:$2;c:$0;);D:234),(C:8;C3:0;N:0;UC:(a:$1A;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:235),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1D;b:$2;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1C;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1F;b:$2;c:$0;);D:236),(C:8;C3:0;N:0;UC:(a:$1E;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:237),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9E;b:$1;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$22;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$24;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$2;c:$0;);D:238),
    (C:8;C3:0;N:0;UC:(a:$26;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:239),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$2;c:$0;);D:240),
    (C:8;C3:0;N:0;UC:(a:$28;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:241),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$2;c:$0;);D:242),
    (C:8;C3:0;N:0;UC:(a:$2A;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:243),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$2;c:$0;);D:244),
    (C:8;C3:0;N:0;UC:(a:$2C;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:245),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$2;c:$0;);D:246),
    (C:8;C3:0;N:0;UC:(a:$2E;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:247),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$2;c:$0;);D:248),
    (C:8;C3:0;N:0;UC:(a:$30;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:249),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$2;c:$0;);D:250),
    (C:8;C3:0;N:0;UC:(a:$32;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:251),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$2;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3B;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9A;b:$1;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7F;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$2;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$41;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$1;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$89;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8C;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$46;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$48;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4C;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$2;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4E;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6F;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$6D;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$70;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$81;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$86;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$89;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8A;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8F;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$90;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$93;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$94;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CB;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8D;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$97;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$96;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$62;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AD;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9D;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9F;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$64;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C5;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A9;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$44;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B1;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B2;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$45;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$1;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B0;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:24;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:230;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:232;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:220;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:216;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:202;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:1;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:230;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:252),(C:40;C3:230;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:253),
    (C:40;C3:230;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:254),(C:40;C3:230;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:255),
    (C:40;C3:240;N:0;UC:(a:$99;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:233;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:234;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$70;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$72;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:24;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:256),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$3;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$76;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$FD;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$FE;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$FF;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:136;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:257),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$3;c:$0;);D:-1),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:258),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AC;b:$3;c:$0;);D:259),
    (C:136;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:260),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$3;c:$0;);D:261),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AE;b:$3;c:$0;);D:262),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$3;c:$0;);D:263),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$3;c:$0;);D:264),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$3;c:$0;);D:265),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$3;c:$0;);D:266),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:267),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B2;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B4;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B6;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B8;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BA;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BC;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BE;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C0;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C4;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$3;c:$0;);D:268),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$3;c:$0;);D:269),
    (C:8;C3:0;N:0;UC:(a:$86;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:270),(C:8;C3:0;N:0;UC:(a:$88;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:271),
    (C:8;C3:0;N:0;UC:(a:$89;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:272),(C:8;C3:0;N:0;UC:(a:$8A;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:273),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:274),(C:8;C3:0;N:0;UC:(a:$91;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$92;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$93;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$94;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$95;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$96;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$97;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$98;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$99;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9A;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9B;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9D;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9E;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9F;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A3;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A5;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A6;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A7;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A9;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:275),(C:8;C3:0;N:0;UC:(a:$AB;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:276),
    (C:8;C3:0;N:0;UC:(a:$8C;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:277),(C:8;C3:0;N:0;UC:(a:$8E;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:278),
    (C:8;C3:0;N:0;UC:(a:$8F;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:279),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:280),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:281),(C:8;C3:0;N:0;UC:(a:$CF;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D8;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DA;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DC;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DE;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E0;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E2;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E4;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E6;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E8;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$EA;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$EC;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$EE;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F9;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7F;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F8;b:$3;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F7;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F2;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$3;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$FA;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$3;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$3;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$50;b:$4;c:$0;);D:282),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$4;c:$0;);D:283),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$52;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$4;c:$0;);D:284),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$54;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$56;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$4;c:$0;);D:285),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$58;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5A;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5C;b:$4;c:$0;);D:286),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$4;c:$0;);D:287),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5E;b:$4;c:$0;);D:288),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$30;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$32;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$34;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$36;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$38;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$4;c:$0;);D:289),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3A;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3E;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$46;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$48;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4A;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4C;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4E;b:$4;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$10;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$11;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$12;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$13;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$14;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$15;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$16;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$17;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$18;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$19;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:290),
    (C:8;C3:0;N:0;UC:(a:$1A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1B;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1D;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1F;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$20;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$21;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$22;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$23;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$24;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$25;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$26;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$27;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$28;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$29;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2B;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2D;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2F;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:291),(C:8;C3:0;N:0;UC:(a:$1;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:292),
    (C:8;C3:0;N:0;UC:(a:$2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:293),
    (C:8;C3:0;N:0;UC:(a:$4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:294),
    (C:8;C3:0;N:0;UC:(a:$8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:295),(C:8;C3:0;N:0;UC:(a:$D;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:296),
    (C:8;C3:0;N:0;UC:(a:$E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:297),(C:8;C3:0;N:0;UC:(a:$F;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$60;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$62;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$64;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$66;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$68;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$70;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$72;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$74;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$4;c:$0;);D:298),(C:8;C3:0;N:0;UC:(a:$76;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:299),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$78;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$80;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:56;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8D;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8F;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$90;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$92;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$94;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$96;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$98;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9A;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9F;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9E;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AB;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AE;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BA;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BC;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BE;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$4;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C2;b:$4;c:$0;);D:300),(C:8;C3:0;N:0;UC:(a:$C1;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:301),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C4;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C3;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C5;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C7;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C9;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CB;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$4;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CD;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$4;c:$0;);D:302),
    (C:8;C3:0;N:0;UC:(a:$D0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:303),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$4;c:$0;);D:304),
    (C:8;C3:0;N:0;UC:(a:$D2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:305),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$4;c:$0;);D:306),
    (C:8;C3:0;N:0;UC:(a:$D6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:307),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$4;c:$0;);D:308),
    (C:8;C3:0;N:0;UC:(a:$DA;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:309),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$4;c:$0;);D:310),
    (C:8;C3:0;N:0;UC:(a:$DC;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:311),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$4;c:$0;);D:312),
    (C:8;C3:0;N:0;UC:(a:$DE;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:313),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$4;c:$0;);D:314),
    (C:8;C3:0;N:0;UC:(a:$E2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:315),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$4;c:$0;);D:316),
    (C:8;C3:0;N:0;UC:(a:$E4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:317),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$4;c:$0;);D:318),
    (C:8;C3:0;N:0;UC:(a:$E6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:319),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$4;c:$0;);D:320),
    (C:8;C3:0;N:0;UC:(a:$EA;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:321),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$4;c:$0;);D:322),
    (C:8;C3:0;N:0;UC:(a:$EC;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:323),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$4;c:$0;);D:324),
    (C:8;C3:0;N:0;UC:(a:$EE;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:325),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$4;c:$0;);D:326),
    (C:8;C3:0;N:0;UC:(a:$F0;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:327),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$4;c:$0;);D:328),
    (C:8;C3:0;N:0;UC:(a:$F2;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:329),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$4;c:$0;);D:330),
    (C:8;C3:0;N:0;UC:(a:$F4;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:331),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F7;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F6;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$4;c:$0;);D:332),
    (C:8;C3:0;N:0;UC:(a:$F8;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:333),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$FA;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$FC;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FF;b:$4;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$FE;b:$4;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$0;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$6;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$10;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$12;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$14;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$17;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$16;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$19;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$18;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1B;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1A;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1D;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1C;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1F;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1E;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$21;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$20;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$22;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$24;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$26;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$28;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2A;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2C;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$5;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2E;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$62;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$64;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$68;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6A;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6C;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6E;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$82;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$84;b:$5;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$5;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$86;b:$5;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$31;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$32;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$33;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$34;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$35;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$36;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$37;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$38;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$39;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3A;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3B;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3C;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3D;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3E;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3F;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$40;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$41;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$42;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$43;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$44;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$45;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$46;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$47;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$48;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$49;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4B;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4C;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4D;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4E;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4F;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$50;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$51;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$52;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$53;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$54;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$55;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$56;b:$5;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:222;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:228;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:10;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:11;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:12;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:13;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:14;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:15;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:16;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:17;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:18;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:19;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:20;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:21;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:22;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:23;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:24;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:25;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:30;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:31;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:32;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:334),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:335),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:336),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:337),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:338),(C:40;C3:27;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:28;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:29;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:33;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:34;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:35;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:339),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:340),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:341),
    (C:40;C3:36;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:342),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:343),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:344),(C:40;C3:7;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:9;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:345),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:346),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:347),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:348),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:349),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:350),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:351),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:352),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:353),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:354),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:355),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:356),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:357),
    (C:80;C3:0;N:13;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:14;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:15;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:16;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:358),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:359),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:360),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:361),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:362),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:363),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:364),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:365),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:366),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:367),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:368),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:369),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:370),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:371),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:372),(C:80;C3:0;N:17;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:18;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:19;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:373),(C:40;C3:84;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:91;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:374),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:375),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:376),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:377),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:378),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:379),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:380),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:381),
    (C:80;C3:0;N:20;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:21;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:22;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:23;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:24;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:25;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:26;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:382),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:383),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:384),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:385),(C:40;C3:103;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:107;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:118;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:122;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:27;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:28;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:29;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:30;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:31;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:32;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:33;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:34;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:35;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:386),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:387),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:388),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:389),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:390),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:391),
    (C:40;C3:129;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:130;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:392),(C:40;C3:132;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:393),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:394),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:395),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:396),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:397),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:398),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:399),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:400),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:401),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:402),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:403),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$10;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$12;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$14;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$16;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$17;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$18;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$19;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1A;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1B;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1C;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1D;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1E;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1F;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$20;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$21;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$22;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$24;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$2D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$2D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$2D;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$90;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$91;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$92;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$93;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$94;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$95;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$96;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$97;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$98;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$99;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9A;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9B;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9C;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9D;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9E;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9F;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A2;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A3;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A4;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A5;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A7;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A8;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A9;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AA;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AC;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AD;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AF;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B3;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B5;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B9;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BA;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BD;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BE;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BF;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:34;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:4;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:5;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:7;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:8;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:9;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:36;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:37;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:38;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:39;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:40;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:41;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:42;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:43;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:44;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$82;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$84;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$86;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$88;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$89;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8A;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8C;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8D;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8E;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8F;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$90;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$92;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$94;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$96;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$98;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9A;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9C;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9E;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9F;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A0;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A2;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A4;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A6;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A8;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AA;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AB;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AC;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AE;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B0;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B2;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B4;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B6;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B8;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BA;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BC;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BE;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$AB;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F8;b:$13;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$13;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FA;b:$13;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$13;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FC;b:$13;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$13;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:45;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:46;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:47;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:48;C3:9;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:404),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:405),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:406),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:407),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:408),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:409),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:410),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:411),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:412),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:413),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:414),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8A;b:$1C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$89;b:$1C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D4;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D6;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DE;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E2;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E4;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E6;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E8;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EA;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EC;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EE;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F0;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F2;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F4;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F6;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F7;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F8;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FA;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$10;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FE;b:$10;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FF;b:$10;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7D;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$63;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C6;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:40;C3:214;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:218;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$1E;c:$0;);D:415),(C:8;C3:0;N:0;UC:(a:$0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:416),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$1E;c:$0;);D:417),(C:8;C3:0;N:0;UC:(a:$2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:418),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$1E;c:$0;);D:419),(C:8;C3:0;N:0;UC:(a:$4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:420),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$1E;c:$0;);D:421),(C:8;C3:0;N:0;UC:(a:$6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:422),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9;b:$1E;c:$0;);D:423),(C:8;C3:0;N:0;UC:(a:$8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:424),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B;b:$1E;c:$0;);D:425),(C:8;C3:0;N:0;UC:(a:$A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:426),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D;b:$1E;c:$0;);D:427),(C:8;C3:0;N:0;UC:(a:$C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:428),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F;b:$1E;c:$0;);D:429),(C:8;C3:0;N:0;UC:(a:$E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:430),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$1E;c:$0;);D:431),(C:8;C3:0;N:0;UC:(a:$10;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:432),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$1E;c:$0;);D:433),(C:8;C3:0;N:0;UC:(a:$12;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:434),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$1E;c:$0;);D:435),(C:8;C3:0;N:0;UC:(a:$14;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:436),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$17;b:$1E;c:$0;);D:437),(C:8;C3:0;N:0;UC:(a:$16;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:438),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$19;b:$1E;c:$0;);D:439),(C:8;C3:0;N:0;UC:(a:$18;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:440),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1B;b:$1E;c:$0;);D:441),(C:8;C3:0;N:0;UC:(a:$1A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:442),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1D;b:$1E;c:$0;);D:443),(C:8;C3:0;N:0;UC:(a:$1C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:444),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1F;b:$1E;c:$0;);D:445),(C:8;C3:0;N:0;UC:(a:$1E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:446),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$21;b:$1E;c:$0;);D:447),(C:8;C3:0;N:0;UC:(a:$20;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:448),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$1E;c:$0;);D:449),(C:8;C3:0;N:0;UC:(a:$22;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:450),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$1E;c:$0;);D:451),(C:8;C3:0;N:0;UC:(a:$24;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:452),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$1E;c:$0;);D:453),(C:8;C3:0;N:0;UC:(a:$26;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:454),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$1E;c:$0;);D:455),(C:8;C3:0;N:0;UC:(a:$28;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:456),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$1E;c:$0;);D:457),(C:8;C3:0;N:0;UC:(a:$2A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:458),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$1E;c:$0;);D:459),(C:8;C3:0;N:0;UC:(a:$2C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:460),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$1E;c:$0;);D:461),(C:8;C3:0;N:0;UC:(a:$2E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:462),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$1E;c:$0;);D:463),(C:8;C3:0;N:0;UC:(a:$30;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:464),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$1E;c:$0;);D:465),(C:8;C3:0;N:0;UC:(a:$32;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:466),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$1E;c:$0;);D:467),(C:8;C3:0;N:0;UC:(a:$34;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:468),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$1E;c:$0;);D:469),(C:8;C3:0;N:0;UC:(a:$36;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:470),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$1E;c:$0;);D:471),(C:8;C3:0;N:0;UC:(a:$38;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:472),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$1E;c:$0;);D:473),(C:8;C3:0;N:0;UC:(a:$3A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:474),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$1E;c:$0;);D:475),(C:8;C3:0;N:0;UC:(a:$3C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:476),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$1E;c:$0;);D:477),(C:8;C3:0;N:0;UC:(a:$3E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:478),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$1E;c:$0;);D:479),(C:8;C3:0;N:0;UC:(a:$40;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:480),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$1E;c:$0;);D:481),(C:8;C3:0;N:0;UC:(a:$42;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:482),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$1E;c:$0;);D:483),(C:8;C3:0;N:0;UC:(a:$44;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:484),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$1E;c:$0;);D:485),(C:8;C3:0;N:0;UC:(a:$46;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:486),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$1E;c:$0;);D:487),(C:8;C3:0;N:0;UC:(a:$48;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:488),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$1E;c:$0;);D:489),(C:8;C3:0;N:0;UC:(a:$4A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:490),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$1E;c:$0;);D:491),(C:8;C3:0;N:0;UC:(a:$4C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:492),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$1E;c:$0;);D:493),(C:8;C3:0;N:0;UC:(a:$4E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:494),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$1E;c:$0;);D:495),(C:8;C3:0;N:0;UC:(a:$50;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:496),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$1E;c:$0;);D:497),(C:8;C3:0;N:0;UC:(a:$52;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:498),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$1E;c:$0;);D:499),(C:8;C3:0;N:0;UC:(a:$54;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:500),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$1E;c:$0;);D:501),(C:8;C3:0;N:0;UC:(a:$56;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:502),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$1E;c:$0;);D:503),(C:8;C3:0;N:0;UC:(a:$58;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:504),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$1E;c:$0;);D:505),(C:8;C3:0;N:0;UC:(a:$5A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:506),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$1E;c:$0;);D:507),(C:8;C3:0;N:0;UC:(a:$5C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:508),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$1E;c:$0;);D:509),(C:8;C3:0;N:0;UC:(a:$5E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:510),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$1E;c:$0;);D:511),(C:8;C3:0;N:0;UC:(a:$60;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:512),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$1E;c:$0;);D:513),(C:8;C3:0;N:0;UC:(a:$62;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:514),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$1E;c:$0;);D:515),(C:8;C3:0;N:0;UC:(a:$64;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:516),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$1E;c:$0;);D:517),(C:8;C3:0;N:0;UC:(a:$66;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:518),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$1E;c:$0;);D:519),(C:8;C3:0;N:0;UC:(a:$68;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:520),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$1E;c:$0;);D:521),(C:8;C3:0;N:0;UC:(a:$6A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:522),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$1E;c:$0;);D:523),(C:8;C3:0;N:0;UC:(a:$6C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:524),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$1E;c:$0;);D:525),(C:8;C3:0;N:0;UC:(a:$6E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:526),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$1E;c:$0;);D:527),(C:8;C3:0;N:0;UC:(a:$70;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:528),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$1E;c:$0;);D:529),(C:8;C3:0;N:0;UC:(a:$72;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:530),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$1E;c:$0;);D:531),(C:8;C3:0;N:0;UC:(a:$74;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:532),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$1E;c:$0;);D:533),(C:8;C3:0;N:0;UC:(a:$76;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:534),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$1E;c:$0;);D:535),(C:8;C3:0;N:0;UC:(a:$78;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:536),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$1E;c:$0;);D:537),(C:8;C3:0;N:0;UC:(a:$7A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:538),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$1E;c:$0;);D:539),(C:8;C3:0;N:0;UC:(a:$7C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:540),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$1E;c:$0;);D:541),(C:8;C3:0;N:0;UC:(a:$7E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:542),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$1E;c:$0;);D:543),(C:8;C3:0;N:0;UC:(a:$80;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:544),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$1E;c:$0;);D:545),(C:8;C3:0;N:0;UC:(a:$82;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:546),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$1E;c:$0;);D:547),(C:8;C3:0;N:0;UC:(a:$84;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:548),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$1E;c:$0;);D:549),(C:8;C3:0;N:0;UC:(a:$86;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:550),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$89;b:$1E;c:$0;);D:551),(C:8;C3:0;N:0;UC:(a:$88;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:552),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$1E;c:$0;);D:553),(C:8;C3:0;N:0;UC:(a:$8A;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:554),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8D;b:$1E;c:$0;);D:555),(C:8;C3:0;N:0;UC:(a:$8C;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:556),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8F;b:$1E;c:$0;);D:557),(C:8;C3:0;N:0;UC:(a:$8E;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:558),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$1E;c:$0;);D:559),(C:8;C3:0;N:0;UC:(a:$90;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:560),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$1E;c:$0;);D:561),(C:8;C3:0;N:0;UC:(a:$92;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:562),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$1E;c:$0;);D:563),(C:8;C3:0;N:0;UC:(a:$94;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:564),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:565),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:566),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:567),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:568),
    (C:8;C3:0;N:0;UC:(a:$60;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:569),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$1E;c:$0;);D:570),(C:8;C3:0;N:0;UC:(a:$A0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:571),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$1E;c:$0;);D:572),(C:8;C3:0;N:0;UC:(a:$A2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:573),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$1E;c:$0;);D:574),(C:8;C3:0;N:0;UC:(a:$A4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:575),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$1E;c:$0;);D:576),(C:8;C3:0;N:0;UC:(a:$A6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:577),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$1E;c:$0;);D:578),(C:8;C3:0;N:0;UC:(a:$A8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:579),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AB;b:$1E;c:$0;);D:580),(C:8;C3:0;N:0;UC:(a:$AA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:581),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$1E;c:$0;);D:582),(C:8;C3:0;N:0;UC:(a:$AC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:583),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$1E;c:$0;);D:584),(C:8;C3:0;N:0;UC:(a:$AE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:585),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$1E;c:$0;);D:586),(C:8;C3:0;N:0;UC:(a:$B0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:587),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$1E;c:$0;);D:588),(C:8;C3:0;N:0;UC:(a:$B2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:589),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$1E;c:$0;);D:590),(C:8;C3:0;N:0;UC:(a:$B4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:591),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$1E;c:$0;);D:592),(C:8;C3:0;N:0;UC:(a:$B6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:593),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$1E;c:$0;);D:594),(C:8;C3:0;N:0;UC:(a:$B8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:595),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$1E;c:$0;);D:596),(C:8;C3:0;N:0;UC:(a:$BA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:597),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$1E;c:$0;);D:598),(C:8;C3:0;N:0;UC:(a:$BC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:599),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$1E;c:$0;);D:600),(C:8;C3:0;N:0;UC:(a:$BE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:601),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$1E;c:$0;);D:602),(C:8;C3:0;N:0;UC:(a:$C0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:603),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$1E;c:$0;);D:604),(C:8;C3:0;N:0;UC:(a:$C2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:605),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$1E;c:$0;);D:606),(C:8;C3:0;N:0;UC:(a:$C4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:607),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$1E;c:$0;);D:608),(C:8;C3:0;N:0;UC:(a:$C6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:609),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$1E;c:$0;);D:610),(C:8;C3:0;N:0;UC:(a:$C8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:611),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$1E;c:$0;);D:612),(C:8;C3:0;N:0;UC:(a:$CA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:613),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$1E;c:$0;);D:614),(C:8;C3:0;N:0;UC:(a:$CC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:615),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$1E;c:$0;);D:616),(C:8;C3:0;N:0;UC:(a:$CE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:617),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$1E;c:$0;);D:618),(C:8;C3:0;N:0;UC:(a:$D0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:619),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$1E;c:$0;);D:620),(C:8;C3:0;N:0;UC:(a:$D2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:621),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$1E;c:$0;);D:622),(C:8;C3:0;N:0;UC:(a:$D4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:623),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$1E;c:$0;);D:624),(C:8;C3:0;N:0;UC:(a:$D6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:625),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$1E;c:$0;);D:626),(C:8;C3:0;N:0;UC:(a:$D8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:627),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$1E;c:$0;);D:628),(C:8;C3:0;N:0;UC:(a:$DA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:629),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$1E;c:$0;);D:630),(C:8;C3:0;N:0;UC:(a:$DC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:631),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$1E;c:$0;);D:632),(C:8;C3:0;N:0;UC:(a:$DE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:633),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$1E;c:$0;);D:634),(C:8;C3:0;N:0;UC:(a:$E0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:635),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$1E;c:$0;);D:636),(C:8;C3:0;N:0;UC:(a:$E2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:637),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$1E;c:$0;);D:638),(C:8;C3:0;N:0;UC:(a:$E4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:639),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$1E;c:$0;);D:640),(C:8;C3:0;N:0;UC:(a:$E6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:641),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$1E;c:$0;);D:642),(C:8;C3:0;N:0;UC:(a:$E8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:643),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$1E;c:$0;);D:644),(C:8;C3:0;N:0;UC:(a:$EA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:645),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$1E;c:$0;);D:646),(C:8;C3:0;N:0;UC:(a:$EC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:647),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$1E;c:$0;);D:648),(C:8;C3:0;N:0;UC:(a:$EE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:649),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$1E;c:$0;);D:650),(C:8;C3:0;N:0;UC:(a:$F0;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:651),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$1E;c:$0;);D:652),(C:8;C3:0;N:0;UC:(a:$F2;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:653),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$1E;c:$0;);D:654),(C:8;C3:0;N:0;UC:(a:$F4;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:655),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F7;b:$1E;c:$0;);D:656),(C:8;C3:0;N:0;UC:(a:$F6;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:657),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$1E;c:$0;);D:658),(C:8;C3:0;N:0;UC:(a:$F8;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:659),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$1E;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$FA;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FD;b:$1E;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$FC;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FF;b:$1E;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$FE;b:$1E;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:660),(C:8;C3:0;N:0;UC:(a:$9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:661),
    (C:8;C3:0;N:0;UC:(a:$A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:662),(C:8;C3:0;N:0;UC:(a:$B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:663),
    (C:8;C3:0;N:0;UC:(a:$C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:664),(C:8;C3:0;N:0;UC:(a:$D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:665),
    (C:8;C3:0;N:0;UC:(a:$E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:666),(C:8;C3:0;N:0;UC:(a:$F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:667),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$1F;c:$0;);D:668),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$1;b:$1F;c:$0;);D:669),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2;b:$1F;c:$0;);D:670),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3;b:$1F;c:$0;);D:671),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4;b:$1F;c:$0;);D:672),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5;b:$1F;c:$0;);D:673),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6;b:$1F;c:$0;);D:674),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7;b:$1F;c:$0;);D:675),
    (C:8;C3:0;N:0;UC:(a:$18;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:676),(C:8;C3:0;N:0;UC:(a:$19;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:677),
    (C:8;C3:0;N:0;UC:(a:$1A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:678),(C:8;C3:0;N:0;UC:(a:$1B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:679),
    (C:8;C3:0;N:0;UC:(a:$1C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:680),(C:8;C3:0;N:0;UC:(a:$1D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:681),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$10;b:$1F;c:$0;);D:682),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$11;b:$1F;c:$0;);D:683),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$12;b:$1F;c:$0;);D:684),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$13;b:$1F;c:$0;);D:685),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$14;b:$1F;c:$0;);D:686),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$15;b:$1F;c:$0;);D:687),
    (C:8;C3:0;N:0;UC:(a:$28;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:688),(C:8;C3:0;N:0;UC:(a:$29;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:689),
    (C:8;C3:0;N:0;UC:(a:$2A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:690),(C:8;C3:0;N:0;UC:(a:$2B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:691),
    (C:8;C3:0;N:0;UC:(a:$2C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:692),(C:8;C3:0;N:0;UC:(a:$2D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:693),
    (C:8;C3:0;N:0;UC:(a:$2E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:694),(C:8;C3:0;N:0;UC:(a:$2F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:695),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$20;b:$1F;c:$0;);D:696),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$21;b:$1F;c:$0;);D:697),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$22;b:$1F;c:$0;);D:698),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$1F;c:$0;);D:699),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$24;b:$1F;c:$0;);D:700),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$1F;c:$0;);D:701),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$26;b:$1F;c:$0;);D:702),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$1F;c:$0;);D:703),
    (C:8;C3:0;N:0;UC:(a:$38;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:704),(C:8;C3:0;N:0;UC:(a:$39;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:705),
    (C:8;C3:0;N:0;UC:(a:$3A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:706),(C:8;C3:0;N:0;UC:(a:$3B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:707),
    (C:8;C3:0;N:0;UC:(a:$3C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:708),(C:8;C3:0;N:0;UC:(a:$3D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:709),
    (C:8;C3:0;N:0;UC:(a:$3E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:710),(C:8;C3:0;N:0;UC:(a:$3F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:711),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$30;b:$1F;c:$0;);D:712),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$1F;c:$0;);D:713),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$32;b:$1F;c:$0;);D:714),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$1F;c:$0;);D:715),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$34;b:$1F;c:$0;);D:716),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$1F;c:$0;);D:717),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$36;b:$1F;c:$0;);D:718),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$1F;c:$0;);D:719),
    (C:8;C3:0;N:0;UC:(a:$48;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:720),(C:8;C3:0;N:0;UC:(a:$49;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:721),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:722),(C:8;C3:0;N:0;UC:(a:$4B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:723),
    (C:8;C3:0;N:0;UC:(a:$4C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:724),(C:8;C3:0;N:0;UC:(a:$4D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:725),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$1F;c:$0;);D:726),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$1F;c:$0;);D:727),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$1F;c:$0;);D:728),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$1F;c:$0;);D:729),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$1F;c:$0;);D:730),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$1F;c:$0;);D:731),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:732),(C:8;C3:0;N:0;UC:(a:$59;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:733),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:734),(C:8;C3:0;N:0;UC:(a:$5B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:735),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:736),(C:8;C3:0;N:0;UC:(a:$5D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:737),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:738),(C:8;C3:0;N:0;UC:(a:$5F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:739),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$1F;c:$0;);D:740),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$1F;c:$0;);D:741),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$1F;c:$0;);D:742),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$1F;c:$0;);D:743),
    (C:8;C3:0;N:0;UC:(a:$68;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:744),(C:8;C3:0;N:0;UC:(a:$69;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:745),
    (C:8;C3:0;N:0;UC:(a:$6A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:746),(C:8;C3:0;N:0;UC:(a:$6B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:747),
    (C:8;C3:0;N:0;UC:(a:$6C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:748),(C:8;C3:0;N:0;UC:(a:$6D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:749),
    (C:8;C3:0;N:0;UC:(a:$6E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:750),(C:8;C3:0;N:0;UC:(a:$6F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:751),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$60;b:$1F;c:$0;);D:752),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$1F;c:$0;);D:753),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$62;b:$1F;c:$0;);D:754),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$1F;c:$0;);D:755),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$64;b:$1F;c:$0;);D:756),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$1F;c:$0;);D:757),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$1F;c:$0;);D:758),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$1F;c:$0;);D:759),
    (C:8;C3:0;N:0;UC:(a:$BA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:760),(C:8;C3:0;N:0;UC:(a:$BB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:761),
    (C:8;C3:0;N:0;UC:(a:$C8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:762),(C:8;C3:0;N:0;UC:(a:$C9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:763),
    (C:8;C3:0;N:0;UC:(a:$CA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:764),(C:8;C3:0;N:0;UC:(a:$CB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:765),
    (C:8;C3:0;N:0;UC:(a:$DA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:766),(C:8;C3:0;N:0;UC:(a:$DB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:767),
    (C:8;C3:0;N:0;UC:(a:$F8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:768),(C:8;C3:0;N:0;UC:(a:$F9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:769),
    (C:8;C3:0;N:0;UC:(a:$EA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:770),(C:8;C3:0;N:0;UC:(a:$EB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:771),
    (C:8;C3:0;N:0;UC:(a:$FA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:772),(C:8;C3:0;N:0;UC:(a:$FB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:773),
    (C:8;C3:0;N:0;UC:(a:$88;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:774),(C:8;C3:0;N:0;UC:(a:$89;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:775),
    (C:8;C3:0;N:0;UC:(a:$8A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:776),(C:8;C3:0;N:0;UC:(a:$8B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:777),
    (C:8;C3:0;N:0;UC:(a:$8C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:778),(C:8;C3:0;N:0;UC:(a:$8D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:779),
    (C:8;C3:0;N:0;UC:(a:$8E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:780),(C:8;C3:0;N:0;UC:(a:$8F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:781),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$1F;c:$0;);D:782),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$1F;c:$0;);D:783),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$82;b:$1F;c:$0;);D:784),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$1F;c:$0;);D:785),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$84;b:$1F;c:$0;);D:786),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$1F;c:$0;);D:787),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$86;b:$1F;c:$0;);D:788),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$1F;c:$0;);D:789),
    (C:8;C3:0;N:0;UC:(a:$98;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:790),(C:8;C3:0;N:0;UC:(a:$99;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:791),
    (C:8;C3:0;N:0;UC:(a:$9A;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:792),(C:8;C3:0;N:0;UC:(a:$9B;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:793),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:794),(C:8;C3:0;N:0;UC:(a:$9D;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:795),
    (C:8;C3:0;N:0;UC:(a:$9E;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:796),(C:8;C3:0;N:0;UC:(a:$9F;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:797),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$90;b:$1F;c:$0;);D:798),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$1F;c:$0;);D:799),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$92;b:$1F;c:$0;);D:800),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$1F;c:$0;);D:801),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$94;b:$1F;c:$0;);D:802),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$1F;c:$0;);D:803),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$96;b:$1F;c:$0;);D:804),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$1F;c:$0;);D:805),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:806),(C:8;C3:0;N:0;UC:(a:$A9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:807),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:808),(C:8;C3:0;N:0;UC:(a:$AB;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:809),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:810),(C:8;C3:0;N:0;UC:(a:$AD;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:811),
    (C:8;C3:0;N:0;UC:(a:$AE;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:812),(C:8;C3:0;N:0;UC:(a:$AF;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:813),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A0;b:$1F;c:$0;);D:814),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$1F;c:$0;);D:815),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A2;b:$1F;c:$0;);D:816),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$1F;c:$0;);D:817),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A4;b:$1F;c:$0;);D:818),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$1F;c:$0;);D:819),
    (C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A6;b:$1F;c:$0;);D:820),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$1F;c:$0;);D:821),
    (C:8;C3:0;N:0;UC:(a:$B8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:822),(C:8;C3:0;N:0;UC:(a:$B9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:823),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:824),(C:8;C3:0;N:0;UC:(a:$BC;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:825),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:826),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:827),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:828),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B0;b:$1F;c:$0;);D:829),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$1F;c:$0;);D:830),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$1F;c:$0;);D:831),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$1F;c:$0;);D:832),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$1F;c:$0;);D:833),
    (C:8;C3:0;N:0;UC:(a:$99;b:$3;c:$0;);LC:(a:$0;b:$0;c:$0;);D:834),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:835),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:836),(C:8;C3:0;N:0;UC:(a:$CC;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:837),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:838),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:839),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:840),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$1F;c:$0;);D:841),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$1F;c:$0;);D:842),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$1F;c:$0;);D:843),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$1F;c:$0;);D:844),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$1F;c:$0;);D:845),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:846),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:847),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:848),(C:8;C3:0;N:0;UC:(a:$D8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:849),
    (C:8;C3:0;N:0;UC:(a:$D9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:850),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:851),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:852),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:853),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:854),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$1F;c:$0;);D:855),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$1F;c:$0;);D:856),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$1F;c:$0;);D:857),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$1F;c:$0;);D:858),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:859),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:860),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:861),
    (C:8;C3:0;N:0;UC:(a:$E8;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:862),(C:8;C3:0;N:0;UC:(a:$E9;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:863),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:864),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:865),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:866),(C:8;C3:0;N:0;UC:(a:$EC;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:867),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:868),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:869),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$1F;c:$0;);D:870),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$1F;c:$0;);D:871),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$1F;c:$0;);D:872),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$1F;c:$0;);D:873),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$1F;c:$0;);D:874),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:875),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:876),(C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:877),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:878),(C:8;C3:0;N:0;UC:(a:$FC;b:$1F;c:$0;);LC:(a:$0;b:$0;c:$0;);D:879),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:880),(C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:881),
    (C:8;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:882),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$1F;c:$0;);D:883),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$1F;c:$0;);D:884),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$1F;c:$0;);D:885),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$1F;c:$0;);D:886),(C:16;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$1F;c:$0;);D:887),
    (C:160;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:888),(C:177;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:889),
    (C:177;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:890),(C:185;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:193;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$3;c:$0;);D:891),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$0;c:$0;);D:892),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$0;c:$0;);D:893),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4E;b:$21;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$32;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:48;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:49;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:50;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:51;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:52;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:53;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:54;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:55;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:56;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:57;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:58;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:59;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:1;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$21;c:$0;);D:-1),(C:72;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$21;c:$0;);D:-1),(C:72;C3:0;N:4;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:5;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$21;c:$0;);D:-1),(C:72;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:7;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$21;c:$0;);D:-1),(C:72;C3:0;N:8;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:9;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$21;c:$0;);D:-1),(C:72;C3:0;N:17;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:60;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$21;c:$0;);D:-1),(C:72;C3:0;N:61;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:39;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$21;c:$0;);D:-1),(C:72;C3:0;N:18;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:62;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$21;c:$0;);D:-1),(C:72;C3:0;N:19;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$21;c:$0;);D:-1),
    (C:72;C3:0;N:1;UC:(a:$60;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:2;UC:(a:$61;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:3;UC:(a:$62;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:4;UC:(a:$63;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:5;UC:(a:$64;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:6;UC:(a:$65;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:7;UC:(a:$66;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:8;UC:(a:$67;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:9;UC:(a:$68;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:17;UC:(a:$69;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:60;UC:(a:$6A;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:61;UC:(a:$6B;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:39;UC:(a:$6C;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:18;UC:(a:$6D;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:62;UC:(a:$6E;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:19;UC:(a:$6F;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:19;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:63;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:44;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$84;b:$21;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$83;b:$21;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:39;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:64;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:65;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:894),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:895),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:896),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:897),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:898),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:899),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:900),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:901),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:902),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:903),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:904),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:905),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:906),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:907),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:908),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:909),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:910),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:911),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:912),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:913),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:914),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:915),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:916),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:917),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:918),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:919),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:920),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:921),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:922),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:923),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:924),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:925),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:926),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:927),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:928),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:929),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:930),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:931),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:932),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:933),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:934),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:935),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:936),
    (C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:937),(C:104;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:938),
    (C:112;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:939),(C:80;C3:0;N:60;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:61;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:66;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:67;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:68;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:45;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:46;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:47;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D4;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D6;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DE;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E2;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E4;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E6;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E8;b:$24;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$24;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$B6;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$B7;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$B8;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$B9;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$BA;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$BB;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$BC;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$BD;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$BE;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$BF;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$C0;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$C1;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$C2;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$C3;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$C4;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$C5;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$C6;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$C7;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$C8;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$C9;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$CA;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$CB;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$CC;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$CD;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$CE;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$CF;b:$24;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:144;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:940),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$30;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$32;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$34;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$36;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$38;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3A;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3E;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$46;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$48;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4A;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4C;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4E;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$50;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$52;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$54;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$56;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$58;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5A;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5C;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$2C;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5E;b:$2C;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$6;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$F;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$10;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$11;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$12;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$13;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$14;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$15;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$16;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$17;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$18;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$19;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1A;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1B;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1C;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1D;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1F;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$20;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$21;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$22;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$23;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$24;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$25;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$26;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$27;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$28;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$29;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2A;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2B;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2C;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2D;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2F;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$2C;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$60;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$1D;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$2;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3A;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3E;b:$2;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$68;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$67;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6A;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$69;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6C;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$6B;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$50;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$52;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$72;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$75;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$80;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$82;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$84;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$86;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$89;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$88;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8A;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8D;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8C;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8F;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$90;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$92;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$94;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$96;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$98;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9A;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9F;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9E;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A6;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AB;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AE;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B4;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B6;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B8;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BA;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BC;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BE;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C4;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C6;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C8;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CA;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CC;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CE;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D4;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D6;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D8;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DA;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DC;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DE;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E0;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EC;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$EB;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EE;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$ED;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$2C;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F2;b:$2C;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A2;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A3;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A4;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A5;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A7;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A8;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A9;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AA;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AC;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AD;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AF;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B3;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B5;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B9;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BA;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BB;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BC;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BD;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BE;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BF;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C0;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C1;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C2;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C3;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C4;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C5;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C7;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CD;b:$10;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:1;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:4;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:5;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:7;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:8;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:9;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:48;C3:224;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:17;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:36;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:37;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:941),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:942),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:943),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:944),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:945),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:946),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:947),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:948),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:949),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:950),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:951),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:952),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:953),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:954),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:955),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:956),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:957),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:958),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:959),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:960),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:961),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:962),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:963),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:964),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:965),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:966),
    (C:40;C3:8;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:24;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:967),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:968),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:969),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:970),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:971),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:972),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:973),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:974),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:975),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:976),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:977),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:978),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:979),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:980),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:981),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:982),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:983),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:984),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:985),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:986),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:987),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:988),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:989),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:990),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:991),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:992),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:993),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:994),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:995),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:996),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:997),
    (C:24;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:998),(C:80;C3:0;N:69;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:70;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:71;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:72;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:73;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:74;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:75;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:76;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:77;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:78;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:79;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:80;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:81;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:82;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:83;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:84;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:85;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:86;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:87;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:88;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:89;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:90;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:91;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:92;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:93;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:94;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:95;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:36;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$A6;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$40;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$A6;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$42;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$A6;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$44;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$A6;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$46;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$A6;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$48;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$A6;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4C;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4E;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$50;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$52;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$54;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$56;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$58;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5A;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5C;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5E;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$60;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$62;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$64;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$66;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$68;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6A;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6C;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$80;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$82;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$84;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$86;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$89;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$88;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8B;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8A;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8D;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8C;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8F;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8E;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$90;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$92;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$95;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$94;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$96;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$98;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$A6;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9A;b:$A6;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$22;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$24;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$26;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$28;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$32;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$34;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$36;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$38;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$40;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$42;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$44;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$46;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$48;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$50;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$52;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$54;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$56;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$58;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5B;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5D;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5F;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$60;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$62;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$64;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$66;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$68;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$79;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7B;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$1D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$80;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$82;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$84;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$86;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8C;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8B;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$91;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$90;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$93;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$92;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C4;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$96;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$98;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9A;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9C;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9F;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9E;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A0;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A2;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A6;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5C;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6C;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6A;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9E;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$87;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$2;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$AB;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BA;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BC;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BE;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C0;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C2;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$94;b:$A7;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$82;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$8E;b:$1D;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C7;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C9;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$64;b:$2;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CC;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CE;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D0;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D2;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D4;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D6;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D8;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$A7;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DA;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$1;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F6;b:$A7;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F5;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B3;b:$A7;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A6;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A7;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A8;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A9;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AA;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AB;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AC;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AD;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AE;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AF;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B6;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B7;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B8;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B9;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BA;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BB;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BC;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BD;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BE;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BF;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C6;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C7;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C8;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C9;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CA;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CB;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CC;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CD;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CE;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CF;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D6;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D7;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D8;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D9;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DA;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DB;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DC;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DD;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$DE;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$DF;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E0;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E1;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E2;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E3;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E4;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E5;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E6;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E7;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$E8;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E9;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$EA;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$EB;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$EC;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$ED;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$EE;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$EF;b:$13;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:216;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:224;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:999),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1000),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1001),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1002),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1003),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1004),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1005),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1006),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1007),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1008),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1009),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1010),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1011),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1012),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1013),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1014),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1015),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1016),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1017),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1018),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1019),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1020),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1021),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1022),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1023),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1024),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1025),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1026),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1027),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1028),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1029),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1030),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1031),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1032),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1033),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1034),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1035),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1036),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1037),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1038),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1039),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1040),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1041),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1042),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1043),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1044),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1045),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1046),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1047),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1048),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1049),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1050),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1051),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1052),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1053),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1054),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1055),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1056),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1057),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1058),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1059),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1060),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1061),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1062),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1063),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1064),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1065),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1066),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1067),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1068),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1069),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1070),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1071),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1072),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1073),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1074),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1075),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1076),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1077),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1078),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1079),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1080),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1081),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1082),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1083),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1084),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1085),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1086),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1087),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1088),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1089),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1090),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1091),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1092),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1093),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1094),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1095),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1096),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1097),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1098),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1099),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1100),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1101),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1102),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1103),(C:32;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1104),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1105),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1106),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1107),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1108),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1109),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1110),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1111),(C:32;C3:0;N:17;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1112),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1113),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1114),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1115),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1116),
    (C:32;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1117),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1118),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1119),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1120),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1121),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1122),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1123),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1124),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1125),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1126),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1127),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1128),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1129),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1130),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1131),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1132),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1133),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1134),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1135),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1136),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1137),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1138),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1139),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1140),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1141),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1142),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1143),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1144),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1145),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1146),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1147),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1148),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1149),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1150),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1151),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1152),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1153),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1154),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1155),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1156),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1157),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1158),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1159),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1160),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1161),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1162),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1163),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1164),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1165),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1166),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1167),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1168),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1169),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1170),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1171),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1172),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1173),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1174),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1175),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1176),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1177),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1178),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1179),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1180),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1181),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1182),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1183),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1184),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1185),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1186),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1187),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1188),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1189),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1190),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1191),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1192),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1193),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1194),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1195),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1196),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1197),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1198),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1199),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1200),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1201),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1202),
    (C:32;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1203),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1204),
    (C:32;C3:0;N:6;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1205),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1206),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1207),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1208),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1209),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1210),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1211),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1212),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1213),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1214),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1215),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1216),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1217),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1218),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1219),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1220),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1221),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1222),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1223),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1224),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1225),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1226),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1227),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1228),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1229),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1230),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1231),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1232),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1233),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1234),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1235),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1236),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1237),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1238),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1239),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1240),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1241),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1242),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1243),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1244),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1245),(C:32;C3:0;N:17;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1246),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1247),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1248),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1249),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1250),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1251),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1252),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1253),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1254),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1255),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1256),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1257),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1258),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1259),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1260),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1261),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1262),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1263),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1264),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1265),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1266),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1267),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1268),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1269),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1270),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1271),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1272),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1273),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1274),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1275),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1276),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1277),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1278),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1279),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1280),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1281),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1282),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1283),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1284),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1285),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1286),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1287),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1288),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1289),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1290),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1291),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1292),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1293),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1294),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1295),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1296),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1297),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1298),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1299),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1300),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1301),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1302),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1303),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1304),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1305),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1306),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1307),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1308),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1309),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1310),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1311),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1312),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1313),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1314),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1315),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1316),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1317),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1318),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1319),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1320),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1321),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1322),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1323),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1324),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1325),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1326),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1327),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1328),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1329),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1330),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1331),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1332),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1333),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1334),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1335),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1336),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1337),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1338),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1339),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1340),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1341),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1342),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1343),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1344),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1345),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1346),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1347),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1348),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1349),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1350),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1351),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1352),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1353),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1354),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1355),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1356),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1357),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1358),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1359),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1360),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1361),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1362),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1363),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1364),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1365),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1366),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1367),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1368),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1369),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1370),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1371),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1372),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1373),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1374),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1375),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1376),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1377),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1378),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1379),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1380),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1381),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1382),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1383),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1384),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1385),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1386),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1387),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1388),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1389),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1390),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1391),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1392),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1393),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1394),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1395),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1396),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1397),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1398),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1399),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1400),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1401),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1402),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1403),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1404),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1405),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1406),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1407),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1408),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1409),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1410),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1411),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1412),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1413),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1414),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1415),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1416),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1417),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1418),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1419),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1420),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1421),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1422),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1423),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1424),
    (C:40;C3:26;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1425),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1426),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1427),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1428),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1429),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1430),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1431),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1432),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1433),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1434),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1435),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1436),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1437),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1438),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1439),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1440),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1441),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1442),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1443),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1444),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1445),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1446),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1447),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1448),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1449),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1450),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1451),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1452),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1453),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1454),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1455),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1456),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1457),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$46;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$48;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4A;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4C;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4E;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$50;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$51;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$52;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$53;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$54;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$55;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$56;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$57;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$58;b:$FF;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$59;b:$FF;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$5A;b:$FF;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$21;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$22;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$23;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$24;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$25;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$26;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$27;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$28;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$29;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2A;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2B;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2C;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2D;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2E;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$2F;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$30;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$31;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$32;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$33;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$34;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$35;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$36;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$37;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$38;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$39;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$3A;b:$FF;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:96;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:97;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:98;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:62;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:99;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:100;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:101;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:102;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:103;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:104;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:105;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:63;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:106;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:107;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:108;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:109;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:110;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:111;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:112;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:64;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:113;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:114;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:115;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:116;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:10;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:11;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:62;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:18;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:97;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:43;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:102;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$28;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2A;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2C;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2E;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$30;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$32;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$34;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$36;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$38;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3A;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3E;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$44;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$45;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$46;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$47;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$48;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$49;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4A;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4B;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4C;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4D;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4E;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$4F;b:$4;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$0;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$10;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$11;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$12;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$13;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$14;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$15;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$16;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$17;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$18;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$19;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1A;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1B;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1C;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1D;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1E;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1F;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$20;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$21;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$22;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$23;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$24;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$25;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$26;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$27;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DE;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E2;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E4;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E6;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E8;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EA;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EC;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EE;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F0;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F2;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F3;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F4;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F5;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F6;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F7;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F8;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F9;b:$4;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FA;b:$4;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$FB;b:$4;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B3;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B5;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B9;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BA;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BB;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BC;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BD;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BE;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BF;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C0;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C1;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C2;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C3;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C4;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C5;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C6;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C7;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C8;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$C9;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CA;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CB;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CC;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CD;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$CE;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$CF;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D0;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D1;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$D2;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D3;b:$4;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$97;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$98;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$99;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9A;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9B;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9C;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9D;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9E;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$9F;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A0;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A1;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A3;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A4;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A5;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A6;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A7;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A8;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$A9;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AA;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AB;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AC;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AD;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AE;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$AF;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B0;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B1;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B3;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B4;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B5;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B6;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B7;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B8;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$B9;b:$5;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$5;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BC;b:$5;c:$1;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$70;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$71;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$72;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$73;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$74;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$75;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$76;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$77;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$78;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$79;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7A;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7C;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7D;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$7E;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7F;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$80;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$81;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$82;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$83;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$84;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$85;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$86;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$87;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$88;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$89;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8A;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8C;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8D;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8E;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8F;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$90;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$91;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$92;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$94;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$95;b:$5;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1458),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1459),(C:80;C3:0;N:117;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:65;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:118;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:119;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:120;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:121;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:122;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:123;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:124;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:125;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:126;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:127;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:128;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C0;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C2;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C4;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D4;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D6;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DE;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E0;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E1;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E2;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E3;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E4;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E5;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E6;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E7;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E8;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$E9;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EA;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EB;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EC;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$ED;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EE;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$EF;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F0;b:$C;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F1;b:$C;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$F2;b:$C;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$80;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$81;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$82;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$83;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$84;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$85;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$86;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$87;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$88;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$89;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8A;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8B;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8C;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8D;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8E;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$8F;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$90;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$91;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$92;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$93;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$94;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$95;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$96;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$97;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$98;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$99;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9A;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9B;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9C;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9D;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$9E;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9F;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A2;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A3;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A4;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A5;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A7;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A8;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A9;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AA;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AC;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AD;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AF;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$C;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$80;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$81;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$82;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$83;b:$D;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$84;b:$D;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$85;b:$D;c:$1;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$50;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$51;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$52;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$53;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$54;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$55;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$56;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$57;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$58;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$59;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5A;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5B;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5C;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5D;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5E;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5F;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$60;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$61;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$62;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$63;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$64;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$65;b:$D;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1460),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1461),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1462),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1463),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1464),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1465),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1466),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1467),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1468),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1469),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1470),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1471),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1472),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1473),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1474),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1475),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1476),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1477),
    (C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1478),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C0;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C2;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C4;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D4;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D5;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D6;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D7;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D8;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D9;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DA;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DB;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DC;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DD;b:$18;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DE;b:$18;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$DF;b:$18;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A2;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A3;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A4;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A5;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A7;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A8;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A9;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AA;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AC;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AD;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AF;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B3;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B5;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B9;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BA;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BB;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BC;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BD;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$BE;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$BF;b:$18;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:48;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1479),
    (C:80;C3:0;N:129;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:130;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:131;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:132;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:133;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:1;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:11;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:2;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:32;C3:0;N:3;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:134;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:135;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:50;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:51;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:56;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:14;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:55;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:72;C3:0;N:38;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1480),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1481),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1482),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1483),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1484),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1485),(C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1486),
    (C:40;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1487),(C:80;C3:0;N:136;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:137;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:138;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:139;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1488),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1489),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1490),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$60;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$61;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$62;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$63;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$64;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$65;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$66;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$67;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$68;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$69;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6A;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6B;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6C;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6D;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6E;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$6F;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$70;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$71;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$72;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$73;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$74;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$75;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$76;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$77;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$78;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$79;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7A;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7B;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7C;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7D;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7E;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$7F;b:$6E;c:$1;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$40;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$41;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$42;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$43;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$44;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$45;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$46;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$47;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$48;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$49;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4A;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4B;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4C;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4D;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$4E;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4F;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$50;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$51;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$52;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$53;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$54;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$55;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$56;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$57;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$58;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$59;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5A;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5B;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5C;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5D;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5E;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$5F;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BB;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BC;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BD;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BE;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$BF;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C0;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C1;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C2;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C3;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C4;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C5;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C6;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C7;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C8;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$C9;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CA;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CB;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CC;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CD;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CE;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$CF;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D0;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D1;b:$6E;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D2;b:$6E;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$D3;b:$6E;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$A0;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A1;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A2;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A3;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A4;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A5;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A6;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A7;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A8;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$A9;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AA;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AB;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AC;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AD;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$AE;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$AF;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B0;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B1;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B2;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B3;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B4;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B5;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B6;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B7;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$B8;b:$6E;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:48;C3:6;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:72;C3:0;N:27;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1491),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1492),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1493),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1494),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1495),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1496),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1497),(C:48;C3:216;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:48;C3:226;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1498),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1499),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1500),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1501),(C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1502),
    (C:168;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1503),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$22;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$23;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$24;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$25;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$26;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$27;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$28;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$29;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2A;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2B;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2C;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2D;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2E;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$2F;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$30;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$31;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$32;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$33;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$34;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$35;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$36;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$37;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$38;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$39;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3A;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3B;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3C;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3D;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3E;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$3F;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$40;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$41;b:$E9;c:$1;);D:-1),(C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$42;b:$E9;c:$1;);D:-1),
    (C:0;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$43;b:$E9;c:$1;);D:-1),(C:8;C3:0;N:0;UC:(a:$0;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$2;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$3;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$4;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$5;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$6;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$7;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$8;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$9;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$A;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$B;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$C;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$D;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$E;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$F;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$10;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$11;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$12;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$13;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$14;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$15;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$16;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$17;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$18;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$19;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1A;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1B;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1C;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1D;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$1E;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$1F;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:8;C3:0;N:0;UC:(a:$20;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:8;C3:0;N:0;UC:(a:$21;b:$E9;c:$1;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:80;C3:0;N:140;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),
    (C:80;C3:0;N:141;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:-1),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1504),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1505),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1506),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1507),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1508),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1509),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1510),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1511),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1512),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1513),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1514),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1515),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1516),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1517),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1518),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1519),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1520),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1521),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1522),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1523),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1524),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1525),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1526),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1527),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1528),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1529),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1530),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1531),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1532),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1533),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1534),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1535),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1536),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1537),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1538),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1539),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1540),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1541),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1542),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1543),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1544),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1545),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1546),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1547),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1548),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1549),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1550),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1551),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1552),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1553),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1554),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1555),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1556),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1557),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1558),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1559),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1560),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1561),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1562),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1563),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1564),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1565),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1566),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1567),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1568),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1569),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1570),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1571),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1572),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1573),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1574),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1575),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1576),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1577),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1578),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1579),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1580),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1581),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1582),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1583),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1584),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1585),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1586),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1587),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1588),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1589),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1590),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1591),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1592),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1593),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1594),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1595),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1596),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1597),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1598),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1599),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1600),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1601),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1602),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1603),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1604),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1605),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1606),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1607),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1608),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1609),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1610),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1611),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1612),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1613),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1614),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1615),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1616),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1617),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1618),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1619),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1620),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1621),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1622),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1623),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1624),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1625),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1626),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1627),(C:32;C3:0;N:9;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1628),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1629),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1630),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1631),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1632),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1633),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1634),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1635),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1636),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1637),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1638),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1639),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1640),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1641),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1642),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1643),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1644),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1645),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1646),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1647),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1648),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1649),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1650),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1651),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1652),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1653),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1654),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1655),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1656),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1657),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1658),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1659),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1660),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1661),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1662),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1663),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1664),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1665),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1666),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1667),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1668),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1669),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1670),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1671),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1672),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1673),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1674),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1675),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1676),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1677),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1678),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1679),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1680),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1681),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1682),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1683),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1684),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1685),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1686),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1687),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1688),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1689),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1690),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1691),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1692),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1693),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1694),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1695),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1696),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1697),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1698),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1699),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1700),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1701),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1702),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1703),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1704),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1705),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1706),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1707),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1708),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1709),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1710),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1711),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1712),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1713),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1714),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1715),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1716),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1717),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1718),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1719),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1720),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1721),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1722),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1723),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1724),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1725),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1726),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1727),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1728),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1729),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1730),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1731),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1732),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1733),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1734),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1735),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1736),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1737),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1738),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1739),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1740),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1741),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1742),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1743),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1744),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1745),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1746),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1747),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1748),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1749),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1750),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1751),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1752),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1753),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1754),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1755),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1756),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1757),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1758),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1759),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1760),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1761),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1762),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1763),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1764),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1765),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1766),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1767),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1768),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1769),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1770),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1771),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1772),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1773),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1774),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1775),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1776),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1777),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1778),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1779),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1780),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1781),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1782),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1783),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1784),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1785),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1786),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1787),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1788),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1789),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1790),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1791),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1792),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1793),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1794),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1795),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1796),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1797),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1798),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1799),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1800),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1801),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1802),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1803),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1804),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1805),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1806),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1807),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1808),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1809),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1810),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1811),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1812),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1813),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1814),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1815),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1816),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1817),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1818),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1819),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1820),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1821),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1822),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1823),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1824),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1825),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1826),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1827),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1828),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1829),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1830),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1831),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1832),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1833),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1834),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1835),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1836),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1837),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1838),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1839),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1840),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1841),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1842),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1843),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1844),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1845),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1846),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1847),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1848),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1849),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1850),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1851),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1852),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1853),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1854),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1855),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1856),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1857),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1858),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1859),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1860),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1861),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1862),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1863),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1864),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1865),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1866),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1867),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1868),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1869),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1870),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1871),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1872),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1873),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1874),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1875),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1876),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1877),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1878),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1879),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1880),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1881),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1882),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1883),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1884),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1885),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1886),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1887),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1888),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1889),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1890),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1891),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1892),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1893),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1894),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1895),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1896),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1897),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1898),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1899),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1900),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1901),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1902),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1903),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1904),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1905),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1906),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1907),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1908),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1909),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1910),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1911),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1912),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1913),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1914),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1915),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1916),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1917),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1918),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1919),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1920),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1921),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1922),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1923),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1924),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1925),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1926),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1927),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1928),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1929),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1930),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1931),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1932),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1933),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1934),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1935),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1936),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1937),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1938),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1939),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1940),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1941),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1942),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1943),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1944),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1945),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1946),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1947),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1948),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1949),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1950),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1951),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1952),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1953),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1954),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1955),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1956),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1957),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1958),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1959),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1960),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1961),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1962),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1963),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1964),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1965),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1966),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1967),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1968),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1969),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1970),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1971),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1972),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1973),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1974),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1975),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1976),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1977),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1978),
    (C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1979),(C:32;C3:0;N:0;UC:(a:$0;b:$0;c:$0;);LC:(a:$0;b:$0;c:$0;);D:1980)
  );

const
  UC_DEC_BOOK_INDEX_LENGTH = 1981;
  UC_DEC_BOOK_DATA_LENGTH = 3027;
type
  TDecompositionIndexRec = packed record
    S : Word; //StartPosition
    L : Byte; //Length
  end;
  TDecompositionBookRec = packed record
    Index      : array[0..(UC_DEC_BOOK_INDEX_LENGTH-1)] of TDecompositionIndexRec;
    CodePoints : array[0..(UC_DEC_BOOK_DATA_LENGTH-1)] of UInt24;
  end;
const
  UC_DEC_BOOK_DATA : TDecompositionBookRec = (
    Index : (// Index BEGIN
      (S:0;L:2),(S:2;L:2),(S:4;L:2),(S:6;L:2),(S:8;L:2),(S:10;L:2),(S:12;L:2),(S:14;L:2),(S:16;L:2),
      (S:18;L:2),(S:20;L:2),(S:22;L:2),(S:24;L:2),(S:26;L:2),(S:28;L:2),(S:30;L:2),(S:32;L:2),(S:34;L:2),
      (S:36;L:2),(S:38;L:2),(S:40;L:2),(S:42;L:2),(S:44;L:2),(S:46;L:2),(S:48;L:2),(S:50;L:2),(S:52;L:2),
      (S:54;L:2),(S:56;L:2),(S:58;L:2),(S:60;L:2),(S:62;L:2),(S:64;L:2),(S:66;L:2),(S:68;L:2),(S:70;L:2),
      (S:72;L:2),(S:74;L:2),(S:76;L:2),(S:78;L:2),(S:80;L:2),(S:82;L:2),(S:84;L:2),(S:86;L:2),(S:88;L:2),
      (S:90;L:2),(S:92;L:2),(S:94;L:2),(S:96;L:2),(S:98;L:2),(S:100;L:2),(S:102;L:2),(S:104;L:2),(S:106;L:2),
      (S:108;L:2),(S:110;L:2),(S:112;L:2),(S:114;L:2),(S:116;L:2),(S:118;L:2),(S:120;L:2),(S:122;L:2),(S:124;L:2),
      (S:126;L:2),(S:128;L:2),(S:130;L:2),(S:132;L:2),(S:134;L:2),(S:136;L:2),(S:138;L:2),(S:140;L:2),(S:142;L:2),
      (S:144;L:2),(S:146;L:2),(S:148;L:2),(S:150;L:2),(S:152;L:2),(S:154;L:2),(S:156;L:2),(S:158;L:2),(S:160;L:2),
      (S:162;L:2),(S:164;L:2),(S:166;L:2),(S:168;L:2),(S:170;L:2),(S:172;L:2),(S:174;L:2),(S:176;L:2),(S:178;L:2),
      (S:180;L:2),(S:182;L:2),(S:184;L:2),(S:186;L:2),(S:188;L:2),(S:190;L:2),(S:192;L:2),(S:194;L:2),(S:196;L:2),
      (S:198;L:2),(S:200;L:2),(S:202;L:2),(S:204;L:2),(S:206;L:2),(S:208;L:2),(S:210;L:2),(S:212;L:2),(S:214;L:2),
      (S:216;L:2),(S:218;L:2),(S:220;L:2),(S:222;L:2),(S:224;L:2),(S:226;L:2),(S:228;L:2),(S:230;L:2),(S:232;L:2),
      (S:234;L:2),(S:236;L:2),(S:238;L:2),(S:240;L:2),(S:242;L:2),(S:244;L:2),(S:246;L:2),(S:248;L:2),(S:250;L:2),
      (S:252;L:2),(S:254;L:2),(S:256;L:2),(S:258;L:2),(S:260;L:2),(S:262;L:2),(S:264;L:2),(S:266;L:2),(S:268;L:2),
      (S:270;L:2),(S:272;L:2),(S:274;L:2),(S:276;L:2),(S:278;L:2),(S:280;L:2),(S:282;L:2),(S:284;L:2),(S:286;L:2),
      (S:288;L:2),(S:290;L:2),(S:292;L:2),(S:294;L:2),(S:296;L:2),(S:298;L:2),(S:300;L:2),(S:302;L:2),(S:304;L:2),
      (S:306;L:2),(S:308;L:2),(S:310;L:2),(S:312;L:2),(S:314;L:2),(S:316;L:2),(S:318;L:2),(S:320;L:2),(S:322;L:2),
      (S:324;L:2),(S:326;L:2),(S:328;L:2),(S:330;L:2),(S:332;L:2),(S:334;L:2),(S:336;L:2),(S:338;L:2),(S:340;L:2),
      (S:342;L:2),(S:344;L:2),(S:346;L:2),(S:348;L:2),(S:350;L:2),(S:352;L:2),(S:354;L:2),(S:356;L:2),(S:358;L:2),
      (S:360;L:2),(S:362;L:2),(S:364;L:2),(S:366;L:2),(S:368;L:2),(S:370;L:2),(S:372;L:2),(S:374;L:2),(S:376;L:2),
      (S:378;L:2),(S:380;L:2),(S:382;L:2),(S:384;L:2),(S:386;L:2),(S:388;L:2),(S:390;L:2),(S:392;L:2),(S:394;L:2),
      (S:396;L:2),(S:398;L:2),(S:400;L:2),(S:402;L:2),(S:404;L:2),(S:406;L:2),(S:408;L:2),(S:410;L:2),(S:412;L:2),
      (S:414;L:2),(S:416;L:2),(S:418;L:2),(S:420;L:2),(S:422;L:2),(S:424;L:2),(S:426;L:2),(S:428;L:2),(S:430;L:2),
      (S:432;L:2),(S:434;L:2),(S:436;L:2),(S:438;L:2),(S:440;L:2),(S:442;L:2),(S:444;L:2),(S:446;L:2),(S:448;L:2),
      (S:450;L:2),(S:452;L:2),(S:454;L:2),(S:456;L:2),(S:458;L:2),(S:460;L:2),(S:462;L:2),(S:464;L:2),(S:466;L:2),
      (S:468;L:2),(S:470;L:2),(S:472;L:2),(S:474;L:2),(S:476;L:2),(S:478;L:2),(S:480;L:2),(S:482;L:2),(S:484;L:2),
      (S:486;L:2),(S:488;L:2),(S:490;L:2),(S:492;L:2),(S:494;L:2),(S:496;L:2),(S:498;L:2),(S:500;L:2),(S:502;L:2),
      (S:504;L:1),(S:505;L:1),(S:506;L:1),(S:507;L:2),(S:509;L:1),(S:510;L:1),(S:511;L:2),(S:513;L:2),(S:515;L:1),
      (S:516;L:2),(S:518;L:2),(S:520;L:2),(S:522;L:2),(S:524;L:2),(S:526;L:2),(S:528;L:2),(S:530;L:2),(S:532;L:2),
      (S:534;L:2),(S:536;L:2),(S:538;L:2),(S:540;L:2),(S:542;L:2),(S:544;L:2),(S:546;L:2),(S:548;L:2),(S:550;L:2),
      (S:552;L:2),(S:554;L:2),(S:556;L:2),(S:558;L:2),(S:560;L:2),(S:562;L:2),(S:564;L:2),(S:566;L:2),(S:568;L:2),
      (S:570;L:2),(S:572;L:2),(S:574;L:2),(S:576;L:2),(S:578;L:2),(S:580;L:2),(S:582;L:2),(S:584;L:2),(S:586;L:2),
      (S:588;L:2),(S:590;L:2),(S:592;L:2),(S:594;L:2),(S:596;L:2),(S:598;L:2),(S:600;L:2),(S:602;L:2),(S:604;L:2),
      (S:606;L:2),(S:608;L:2),(S:610;L:2),(S:612;L:2),(S:614;L:2),(S:616;L:2),(S:618;L:2),(S:620;L:2),(S:622;L:2),
      (S:624;L:2),(S:626;L:2),(S:628;L:2),(S:630;L:2),(S:632;L:2),(S:634;L:2),(S:636;L:2),(S:638;L:2),(S:640;L:2),
      (S:642;L:2),(S:644;L:2),(S:646;L:2),(S:648;L:2),(S:650;L:2),(S:652;L:2),(S:654;L:2),(S:656;L:2),(S:658;L:2),
      (S:660;L:2),(S:662;L:2),(S:664;L:2),(S:666;L:2),(S:668;L:2),(S:670;L:2),(S:672;L:2),(S:674;L:2),(S:676;L:2),
      (S:678;L:2),(S:680;L:2),(S:682;L:2),(S:684;L:2),(S:686;L:2),(S:688;L:2),(S:690;L:2),(S:692;L:2),(S:694;L:2),
      (S:696;L:2),(S:698;L:2),(S:700;L:2),(S:702;L:2),(S:704;L:2),(S:706;L:2),(S:708;L:2),(S:710;L:2),(S:712;L:2),
      (S:714;L:2),(S:716;L:2),(S:718;L:2),(S:720;L:2),(S:722;L:2),(S:724;L:2),(S:726;L:2),(S:728;L:2),(S:730;L:2),
      (S:732;L:2),(S:734;L:2),(S:736;L:2),(S:738;L:2),(S:740;L:2),(S:742;L:2),(S:744;L:2),(S:746;L:2),(S:748;L:2),
      (S:750;L:2),(S:752;L:2),(S:754;L:2),(S:756;L:2),(S:758;L:2),(S:760;L:2),(S:762;L:2),(S:764;L:2),(S:766;L:2),
      (S:768;L:2),(S:770;L:2),(S:772;L:2),(S:774;L:2),(S:776;L:2),(S:778;L:2),(S:780;L:2),(S:782;L:2),(S:784;L:2),
      (S:786;L:2),(S:788;L:2),(S:790;L:2),(S:792;L:2),(S:794;L:2),(S:796;L:2),(S:798;L:2),(S:800;L:2),(S:802;L:2),
      (S:804;L:2),(S:806;L:2),(S:808;L:2),(S:810;L:2),(S:812;L:2),(S:814;L:2),(S:816;L:2),(S:818;L:2),(S:820;L:2),
      (S:822;L:2),(S:824;L:2),(S:826;L:2),(S:828;L:2),(S:830;L:2),(S:832;L:2),(S:834;L:2),(S:836;L:2),(S:838;L:2),
      (S:840;L:2),(S:842;L:2),(S:844;L:2),(S:846;L:2),(S:848;L:2),(S:850;L:2),(S:852;L:2),(S:854;L:2),(S:856;L:2),
      (S:858;L:2),(S:860;L:2),(S:862;L:2),(S:864;L:2),(S:866;L:2),(S:868;L:2),(S:870;L:2),(S:872;L:2),(S:874;L:2),
      (S:876;L:2),(S:878;L:2),(S:880;L:2),(S:882;L:2),(S:884;L:2),(S:886;L:2),(S:888;L:2),(S:890;L:2),(S:892;L:2),
      (S:894;L:2),(S:896;L:2),(S:898;L:2),(S:900;L:2),(S:902;L:2),(S:904;L:2),(S:906;L:2),(S:908;L:2),(S:910;L:2),
      (S:912;L:2),(S:914;L:2),(S:916;L:2),(S:918;L:2),(S:920;L:2),(S:922;L:2),(S:924;L:2),(S:926;L:2),(S:928;L:2),
      (S:930;L:2),(S:932;L:2),(S:934;L:2),(S:936;L:2),(S:938;L:2),(S:940;L:2),(S:942;L:2),(S:944;L:2),(S:946;L:2),
      (S:948;L:2),(S:950;L:2),(S:952;L:2),(S:954;L:2),(S:956;L:2),(S:958;L:2),(S:960;L:2),(S:962;L:2),(S:964;L:2),
      (S:966;L:2),(S:968;L:2),(S:970;L:2),(S:972;L:2),(S:974;L:2),(S:976;L:2),(S:978;L:2),(S:980;L:2),(S:982;L:2),
      (S:984;L:2),(S:986;L:2),(S:988;L:2),(S:990;L:2),(S:992;L:2),(S:994;L:2),(S:996;L:2),(S:998;L:2),(S:1000;L:2),
      (S:1002;L:2),(S:1004;L:2),(S:1006;L:2),(S:1008;L:2),(S:1010;L:2),(S:1012;L:2),(S:1014;L:2),(S:1016;L:2),(S:1018;L:2),
      (S:1020;L:2),(S:1022;L:2),(S:1024;L:2),(S:1026;L:2),(S:1028;L:2),(S:1030;L:2),(S:1032;L:2),(S:1034;L:2),(S:1036;L:2),
      (S:1038;L:2),(S:1040;L:2),(S:1042;L:2),(S:1044;L:2),(S:1046;L:2),(S:1048;L:2),(S:1050;L:2),(S:1052;L:2),(S:1054;L:2),
      (S:1056;L:2),(S:1058;L:2),(S:1060;L:2),(S:1062;L:2),(S:1064;L:2),(S:1066;L:2),(S:1068;L:2),(S:1070;L:2),(S:1072;L:2),
      (S:1074;L:2),(S:1076;L:2),(S:1078;L:2),(S:1080;L:2),(S:1082;L:2),(S:1084;L:2),(S:1086;L:2),(S:1088;L:2),(S:1090;L:2),
      (S:1092;L:2),(S:1094;L:2),(S:1096;L:2),(S:1098;L:2),(S:1100;L:2),(S:1102;L:2),(S:1104;L:2),(S:1106;L:2),(S:1108;L:2),
      (S:1110;L:2),(S:1112;L:2),(S:1114;L:2),(S:1116;L:2),(S:1118;L:2),(S:1120;L:2),(S:1122;L:2),(S:1124;L:2),(S:1126;L:2),
      (S:1128;L:2),(S:1130;L:2),(S:1132;L:2),(S:1134;L:2),(S:1136;L:2),(S:1138;L:2),(S:1140;L:2),(S:1142;L:2),(S:1144;L:2),
      (S:1146;L:2),(S:1148;L:2),(S:1150;L:2),(S:1152;L:2),(S:1154;L:2),(S:1156;L:2),(S:1158;L:2),(S:1160;L:2),(S:1162;L:2),
      (S:1164;L:2),(S:1166;L:2),(S:1168;L:2),(S:1170;L:2),(S:1172;L:2),(S:1174;L:2),(S:1176;L:2),(S:1178;L:2),(S:1180;L:2),
      (S:1182;L:2),(S:1184;L:2),(S:1186;L:2),(S:1188;L:2),(S:1190;L:2),(S:1192;L:2),(S:1194;L:2),(S:1196;L:2),(S:1198;L:2),
      (S:1200;L:2),(S:1202;L:2),(S:1204;L:2),(S:1206;L:2),(S:1208;L:2),(S:1210;L:2),(S:1212;L:2),(S:1214;L:2),(S:1216;L:2),
      (S:1218;L:2),(S:1220;L:2),(S:1222;L:2),(S:1224;L:2),(S:1226;L:2),(S:1228;L:2),(S:1230;L:2),(S:1232;L:2),(S:1234;L:2),
      (S:1236;L:2),(S:1238;L:2),(S:1240;L:2),(S:1242;L:2),(S:1244;L:2),(S:1246;L:2),(S:1248;L:2),(S:1250;L:2),(S:1252;L:2),
      (S:1254;L:2),(S:1256;L:2),(S:1258;L:2),(S:1260;L:2),(S:1262;L:2),(S:1264;L:2),(S:1266;L:2),(S:1268;L:2),(S:1270;L:2),
      (S:1272;L:2),(S:1274;L:2),(S:1276;L:2),(S:1278;L:2),(S:1280;L:2),(S:1282;L:2),(S:1284;L:2),(S:1286;L:2),(S:1288;L:2),
      (S:1290;L:2),(S:1292;L:2),(S:1294;L:2),(S:1296;L:2),(S:1298;L:2),(S:1300;L:2),(S:1302;L:2),(S:1304;L:2),(S:1306;L:2),
      (S:1308;L:2),(S:1310;L:2),(S:1312;L:2),(S:1314;L:2),(S:1316;L:2),(S:1318;L:2),(S:1320;L:2),(S:1322;L:2),(S:1324;L:2),
      (S:1326;L:2),(S:1328;L:2),(S:1330;L:2),(S:1332;L:2),(S:1334;L:2),(S:1336;L:2),(S:1338;L:2),(S:1340;L:2),(S:1342;L:2),
      (S:1344;L:2),(S:1346;L:2),(S:1348;L:2),(S:1350;L:2),(S:1352;L:2),(S:1354;L:2),(S:1356;L:2),(S:1358;L:2),(S:1360;L:2),
      (S:1362;L:2),(S:1364;L:2),(S:1366;L:2),(S:1368;L:2),(S:1370;L:2),(S:1372;L:2),(S:1374;L:2),(S:1376;L:2),(S:1378;L:2),
      (S:1380;L:2),(S:1382;L:2),(S:1384;L:2),(S:1386;L:2),(S:1388;L:2),(S:1390;L:2),(S:1392;L:2),(S:1394;L:2),(S:1396;L:2),
      (S:1398;L:2),(S:1400;L:2),(S:1402;L:2),(S:1404;L:2),(S:1406;L:2),(S:1408;L:2),(S:1410;L:2),(S:1412;L:2),(S:1414;L:2),
      (S:1416;L:2),(S:1418;L:2),(S:1420;L:2),(S:1422;L:2),(S:1424;L:2),(S:1426;L:2),(S:1428;L:2),(S:1430;L:2),(S:1432;L:2),
      (S:1434;L:2),(S:1436;L:2),(S:1438;L:2),(S:1440;L:2),(S:1442;L:2),(S:1444;L:2),(S:1446;L:2),(S:1448;L:2),(S:1450;L:2),
      (S:1452;L:2),(S:1454;L:2),(S:1456;L:2),(S:1458;L:2),(S:1460;L:2),(S:1462;L:2),(S:1464;L:2),(S:1466;L:2),(S:1468;L:2),
      (S:1470;L:2),(S:1472;L:2),(S:1474;L:2),(S:1476;L:2),(S:1478;L:2),(S:1480;L:2),(S:1482;L:2),(S:1484;L:2),(S:1486;L:2),
      (S:1488;L:2),(S:1490;L:2),(S:1492;L:2),(S:1494;L:2),(S:1496;L:2),(S:1498;L:2),(S:1500;L:2),(S:1502;L:2),(S:1504;L:2),
      (S:1506;L:2),(S:1508;L:2),(S:1510;L:2),(S:1512;L:2),(S:1514;L:2),(S:1516;L:1),(S:1517;L:2),(S:1519;L:1),(S:1520;L:2),
      (S:1522;L:1),(S:1523;L:2),(S:1525;L:1),(S:1526;L:2),(S:1528;L:1),(S:1529;L:2),(S:1531;L:1),(S:1532;L:2),(S:1534;L:1),
      (S:1535;L:2),(S:1537;L:2),(S:1539;L:2),(S:1541;L:2),(S:1543;L:2),(S:1545;L:2),(S:1547;L:2),(S:1549;L:2),(S:1551;L:2),
      (S:1553;L:2),(S:1555;L:2),(S:1557;L:2),(S:1559;L:2),(S:1561;L:2),(S:1563;L:2),(S:1565;L:2),(S:1567;L:2),(S:1569;L:2),
      (S:1571;L:2),(S:1573;L:2),(S:1575;L:2),(S:1577;L:2),(S:1579;L:2),(S:1581;L:2),(S:1583;L:2),(S:1585;L:2),(S:1587;L:2),
      (S:1589;L:2),(S:1591;L:2),(S:1593;L:2),(S:1595;L:2),(S:1597;L:2),(S:1599;L:2),(S:1601;L:2),(S:1603;L:2),(S:1605;L:2),
      (S:1607;L:2),(S:1609;L:2),(S:1611;L:2),(S:1613;L:2),(S:1615;L:2),(S:1617;L:2),(S:1619;L:2),(S:1621;L:2),(S:1623;L:2),
      (S:1625;L:2),(S:1627;L:2),(S:1629;L:2),(S:1631;L:2),(S:1633;L:2),(S:1635;L:2),(S:1637;L:2),(S:1639;L:2),(S:1641;L:2),
      (S:1643;L:2),(S:1645;L:2),(S:1647;L:2),(S:1649;L:2),(S:1651;L:1),(S:1652;L:2),(S:1654;L:1),(S:1655;L:2),(S:1657;L:2),
      (S:1659;L:2),(S:1661;L:2),(S:1663;L:2),(S:1665;L:2),(S:1667;L:2),(S:1669;L:1),(S:1670;L:2),(S:1672;L:1),(S:1673;L:2),
      (S:1675;L:2),(S:1677;L:2),(S:1679;L:2),(S:1681;L:2),(S:1683;L:2),(S:1685;L:2),(S:1687;L:1),(S:1688;L:2),(S:1690;L:2),
      (S:1692;L:2),(S:1694;L:2),(S:1696;L:2),(S:1698;L:1),(S:1699;L:2),(S:1701;L:2),(S:1703;L:2),(S:1705;L:2),(S:1707;L:2),
      (S:1709;L:2),(S:1711;L:1),(S:1712;L:2),(S:1714;L:2),(S:1716;L:2),(S:1718;L:2),(S:1720;L:2),(S:1722;L:2),(S:1724;L:2),
      (S:1726;L:1),(S:1727;L:2),(S:1729;L:2),(S:1731;L:1),(S:1732;L:1),(S:1733;L:2),(S:1735;L:2),(S:1737;L:2),(S:1739;L:2),
      (S:1741;L:2),(S:1743;L:2),(S:1745;L:1),(S:1746;L:2),(S:1748;L:1),(S:1749;L:2),(S:1751;L:1),(S:1752;L:1),(S:1753;L:1),
      (S:1754;L:1),(S:1755;L:1),(S:1756;L:1),(S:1757;L:2),(S:1759;L:2),(S:1761;L:2),(S:1763;L:2),(S:1765;L:2),(S:1767;L:2),
      (S:1769;L:2),(S:1771;L:2),(S:1773;L:2),(S:1775;L:2),(S:1777;L:2),(S:1779;L:2),(S:1781;L:2),(S:1783;L:2),(S:1785;L:2),
      (S:1787;L:2),(S:1789;L:2),(S:1791;L:2),(S:1793;L:2),(S:1795;L:2),(S:1797;L:2),(S:1799;L:2),(S:1801;L:2),(S:1803;L:2),
      (S:1805;L:2),(S:1807;L:2),(S:1809;L:2),(S:1811;L:2),(S:1813;L:2),(S:1815;L:2),(S:1817;L:2),(S:1819;L:2),(S:1821;L:2),
      (S:1823;L:2),(S:1825;L:2),(S:1827;L:2),(S:1829;L:2),(S:1831;L:2),(S:1833;L:2),(S:1835;L:2),(S:1837;L:2),(S:1839;L:2),
      (S:1841;L:2),(S:1843;L:2),(S:1845;L:1),(S:1846;L:1),(S:1847;L:2),(S:1849;L:2),(S:1851;L:2),(S:1853;L:2),(S:1855;L:2),
      (S:1857;L:2),(S:1859;L:2),(S:1861;L:2),(S:1863;L:2),(S:1865;L:2),(S:1867;L:2),(S:1869;L:2),(S:1871;L:2),(S:1873;L:2),
      (S:1875;L:2),(S:1877;L:2),(S:1879;L:2),(S:1881;L:2),(S:1883;L:2),(S:1885;L:2),(S:1887;L:2),(S:1889;L:2),(S:1891;L:2),
      (S:1893;L:2),(S:1895;L:2),(S:1897;L:2),(S:1899;L:2),(S:1901;L:2),(S:1903;L:2),(S:1905;L:2),(S:1907;L:2),(S:1909;L:2),
      (S:1911;L:2),(S:1913;L:2),(S:1915;L:2),(S:1917;L:2),(S:1919;L:2),(S:1921;L:2),(S:1923;L:2),(S:1925;L:2),(S:1927;L:2),
      (S:1929;L:2),(S:1931;L:2),(S:1933;L:2),(S:1935;L:2),(S:1937;L:2),(S:1939;L:2),(S:1941;L:2),(S:1943;L:2),(S:1945;L:2),
      (S:1947;L:2),(S:1949;L:2),(S:1951;L:2),(S:1953;L:2),(S:1955;L:2),(S:1957;L:2),(S:1959;L:2),(S:1961;L:2),(S:1963;L:2),
      (S:1965;L:1),(S:1966;L:1),(S:1967;L:1),(S:1968;L:1),(S:1969;L:1),(S:1970;L:1),(S:1971;L:1),(S:1972;L:1),(S:1973;L:1),
      (S:1974;L:1),(S:1975;L:1),(S:1976;L:1),(S:1977;L:1),(S:1978;L:1),(S:1979;L:1),(S:1980;L:1),(S:1981;L:1),(S:1982;L:1),
      (S:1983;L:1),(S:1984;L:1),(S:1985;L:1),(S:1986;L:1),(S:1987;L:1),(S:1988;L:1),(S:1989;L:1),(S:1990;L:1),(S:1991;L:1),
      (S:1992;L:1),(S:1993;L:1),(S:1994;L:1),(S:1995;L:1),(S:1996;L:1),(S:1997;L:1),(S:1998;L:1),(S:1999;L:1),(S:2000;L:1),
      (S:2001;L:1),(S:2002;L:1),(S:2003;L:1),(S:2004;L:1),(S:2005;L:1),(S:2006;L:1),(S:2007;L:1),(S:2008;L:1),(S:2009;L:1),
      (S:2010;L:1),(S:2011;L:1),(S:2012;L:1),(S:2013;L:1),(S:2014;L:1),(S:2015;L:1),(S:2016;L:1),(S:2017;L:1),(S:2018;L:1),
      (S:2019;L:1),(S:2020;L:1),(S:2021;L:1),(S:2022;L:1),(S:2023;L:1),(S:2024;L:1),(S:2025;L:1),(S:2026;L:1),(S:2027;L:1),
      (S:2028;L:1),(S:2029;L:1),(S:2030;L:1),(S:2031;L:1),(S:2032;L:1),(S:2033;L:1),(S:2034;L:1),(S:2035;L:1),(S:2036;L:1),
      (S:2037;L:1),(S:2038;L:1),(S:2039;L:1),(S:2040;L:1),(S:2041;L:1),(S:2042;L:1),(S:2043;L:1),(S:2044;L:1),(S:2045;L:1),
      (S:2046;L:1),(S:2047;L:1),(S:2048;L:1),(S:2049;L:1),(S:2050;L:1),(S:2051;L:1),(S:2052;L:1),(S:2053;L:1),(S:2054;L:1),
      (S:2055;L:1),(S:2056;L:1),(S:2057;L:1),(S:2058;L:1),(S:2059;L:1),(S:2060;L:1),(S:2061;L:1),(S:2062;L:1),(S:2063;L:1),
      (S:2064;L:1),(S:2065;L:1),(S:2066;L:1),(S:2067;L:1),(S:2068;L:1),(S:2069;L:1),(S:2070;L:1),(S:2071;L:1),(S:2072;L:1),
      (S:2073;L:1),(S:2074;L:1),(S:2075;L:1),(S:2076;L:1),(S:2077;L:1),(S:2078;L:1),(S:2079;L:1),(S:2080;L:1),(S:2081;L:1),
      (S:2082;L:1),(S:2083;L:1),(S:2084;L:1),(S:2085;L:1),(S:2086;L:1),(S:2087;L:1),(S:2088;L:1),(S:2089;L:1),(S:2090;L:1),
      (S:2091;L:1),(S:2092;L:1),(S:2093;L:1),(S:2094;L:1),(S:2095;L:1),(S:2096;L:1),(S:2097;L:1),(S:2098;L:1),(S:2099;L:1),
      (S:2100;L:1),(S:2101;L:1),(S:2102;L:1),(S:2103;L:1),(S:2104;L:1),(S:2105;L:1),(S:2106;L:1),(S:2107;L:1),(S:2108;L:1),
      (S:2109;L:1),(S:2110;L:1),(S:2111;L:1),(S:2112;L:1),(S:2113;L:1),(S:2114;L:1),(S:2115;L:1),(S:2116;L:1),(S:2117;L:1),
      (S:2118;L:1),(S:2119;L:1),(S:2120;L:1),(S:2121;L:1),(S:2122;L:1),(S:2123;L:1),(S:2124;L:1),(S:2125;L:1),(S:2126;L:1),
      (S:2127;L:1),(S:2128;L:1),(S:2129;L:1),(S:2130;L:1),(S:2131;L:1),(S:2132;L:1),(S:2133;L:1),(S:2134;L:1),(S:2135;L:1),
      (S:2136;L:1),(S:2137;L:1),(S:2138;L:1),(S:2139;L:1),(S:2140;L:1),(S:2141;L:1),(S:2142;L:1),(S:2143;L:1),(S:2144;L:1),
      (S:2145;L:1),(S:2146;L:1),(S:2147;L:1),(S:2148;L:1),(S:2149;L:1),(S:2150;L:1),(S:2151;L:1),(S:2152;L:1),(S:2153;L:1),
      (S:2154;L:1),(S:2155;L:1),(S:2156;L:1),(S:2157;L:1),(S:2158;L:1),(S:2159;L:1),(S:2160;L:1),(S:2161;L:1),(S:2162;L:1),
      (S:2163;L:1),(S:2164;L:1),(S:2165;L:1),(S:2166;L:1),(S:2167;L:1),(S:2168;L:1),(S:2169;L:1),(S:2170;L:1),(S:2171;L:1),
      (S:2172;L:1),(S:2173;L:1),(S:2174;L:1),(S:2175;L:1),(S:2176;L:1),(S:2177;L:1),(S:2178;L:1),(S:2179;L:1),(S:2180;L:1),
      (S:2181;L:1),(S:2182;L:1),(S:2183;L:1),(S:2184;L:1),(S:2185;L:1),(S:2186;L:1),(S:2187;L:1),(S:2188;L:1),(S:2189;L:1),
      (S:2190;L:1),(S:2191;L:1),(S:2192;L:1),(S:2193;L:1),(S:2194;L:1),(S:2195;L:1),(S:2196;L:1),(S:2197;L:1),(S:2198;L:1),
      (S:2199;L:1),(S:2200;L:1),(S:2201;L:1),(S:2202;L:1),(S:2203;L:1),(S:2204;L:1),(S:2205;L:1),(S:2206;L:1),(S:2207;L:1),
      (S:2208;L:1),(S:2209;L:1),(S:2210;L:1),(S:2211;L:1),(S:2212;L:1),(S:2213;L:1),(S:2214;L:1),(S:2215;L:1),(S:2216;L:1),
      (S:2217;L:1),(S:2218;L:1),(S:2219;L:1),(S:2220;L:1),(S:2221;L:1),(S:2222;L:1),(S:2223;L:1),(S:2224;L:1),(S:2225;L:1),
      (S:2226;L:1),(S:2227;L:1),(S:2228;L:1),(S:2229;L:1),(S:2230;L:1),(S:2231;L:1),(S:2232;L:1),(S:2233;L:1),(S:2234;L:1),
      (S:2235;L:1),(S:2236;L:1),(S:2237;L:1),(S:2238;L:1),(S:2239;L:1),(S:2240;L:1),(S:2241;L:1),(S:2242;L:1),(S:2243;L:1),
      (S:2244;L:1),(S:2245;L:1),(S:2246;L:1),(S:2247;L:1),(S:2248;L:1),(S:2249;L:1),(S:2250;L:1),(S:2251;L:1),(S:2252;L:1),
      (S:2253;L:1),(S:2254;L:1),(S:2255;L:1),(S:2256;L:1),(S:2257;L:1),(S:2258;L:1),(S:2259;L:1),(S:2260;L:1),(S:2261;L:1),
      (S:2262;L:1),(S:2263;L:1),(S:2264;L:1),(S:2265;L:1),(S:2266;L:1),(S:2267;L:1),(S:2268;L:1),(S:2269;L:1),(S:2270;L:1),
      (S:2271;L:1),(S:2272;L:1),(S:2273;L:1),(S:2274;L:1),(S:2275;L:1),(S:2276;L:1),(S:2277;L:1),(S:2278;L:1),(S:2279;L:1),
      (S:2280;L:1),(S:2281;L:1),(S:2282;L:1),(S:2283;L:1),(S:2284;L:1),(S:2285;L:1),(S:2286;L:1),(S:2287;L:1),(S:2288;L:1),
      (S:2289;L:1),(S:2290;L:1),(S:2291;L:1),(S:2292;L:1),(S:2293;L:1),(S:2294;L:1),(S:2295;L:1),(S:2296;L:1),(S:2297;L:1),
      (S:2298;L:1),(S:2299;L:1),(S:2300;L:1),(S:2301;L:1),(S:2302;L:1),(S:2303;L:1),(S:2304;L:1),(S:2305;L:1),(S:2306;L:1),
      (S:2307;L:1),(S:2308;L:1),(S:2309;L:1),(S:2310;L:1),(S:2311;L:1),(S:2312;L:1),(S:2313;L:1),(S:2314;L:1),(S:2315;L:1),
      (S:2316;L:1),(S:2317;L:1),(S:2318;L:1),(S:2319;L:1),(S:2320;L:1),(S:2321;L:1),(S:2322;L:1),(S:2323;L:1),(S:2324;L:1),
      (S:2325;L:1),(S:2326;L:1),(S:2327;L:1),(S:2328;L:1),(S:2329;L:1),(S:2330;L:1),(S:2331;L:1),(S:2332;L:1),(S:2333;L:1),
      (S:2334;L:1),(S:2335;L:1),(S:2336;L:1),(S:2337;L:1),(S:2338;L:1),(S:2339;L:1),(S:2340;L:1),(S:2341;L:1),(S:2342;L:1),
      (S:2343;L:1),(S:2344;L:1),(S:2345;L:1),(S:2346;L:1),(S:2347;L:1),(S:2348;L:1),(S:2349;L:1),(S:2350;L:1),(S:2351;L:1),
      (S:2352;L:1),(S:2353;L:1),(S:2354;L:1),(S:2355;L:1),(S:2356;L:1),(S:2357;L:1),(S:2358;L:1),(S:2359;L:1),(S:2360;L:1),
      (S:2361;L:1),(S:2362;L:1),(S:2363;L:1),(S:2364;L:1),(S:2365;L:1),(S:2366;L:1),(S:2367;L:1),(S:2368;L:1),(S:2369;L:1),
      (S:2370;L:1),(S:2371;L:1),(S:2372;L:1),(S:2373;L:1),(S:2374;L:1),(S:2375;L:1),(S:2376;L:1),(S:2377;L:1),(S:2378;L:1),
      (S:2379;L:1),(S:2380;L:1),(S:2381;L:1),(S:2382;L:1),(S:2383;L:1),(S:2384;L:1),(S:2385;L:1),(S:2386;L:1),(S:2387;L:1),
      (S:2388;L:1),(S:2389;L:1),(S:2390;L:2),(S:2392;L:2),(S:2394;L:2),(S:2396;L:2),(S:2398;L:2),(S:2400;L:2),(S:2402;L:2),
      (S:2404;L:2),(S:2406;L:2),(S:2408;L:2),(S:2410;L:2),(S:2412;L:2),(S:2414;L:2),(S:2416;L:2),(S:2418;L:2),(S:2420;L:2),
      (S:2422;L:2),(S:2424;L:2),(S:2426;L:2),(S:2428;L:2),(S:2430;L:2),(S:2432;L:2),(S:2434;L:2),(S:2436;L:2),(S:2438;L:2),
      (S:2440;L:2),(S:2442;L:2),(S:2444;L:2),(S:2446;L:2),(S:2448;L:2),(S:2450;L:2),(S:2452;L:2),(S:2454;L:2),(S:2456;L:2),
      (S:2458;L:2),(S:2460;L:2),(S:2462;L:2),(S:2464;L:2),(S:2466;L:2),(S:2468;L:2),(S:2470;L:2),(S:2472;L:2),(S:2474;L:2),
      (S:2476;L:2),(S:2478;L:2),(S:2480;L:2),(S:2482;L:2),(S:2484;L:2),(S:2486;L:2),(S:2488;L:2),(S:2490;L:2),(S:2492;L:2),
      (S:2494;L:2),(S:2496;L:2),(S:2498;L:2),(S:2500;L:2),(S:2502;L:2),(S:2504;L:2),(S:2506;L:2),(S:2508;L:2),(S:2510;L:2),
      (S:2512;L:2),(S:2514;L:2),(S:2516;L:2),(S:2518;L:2),(S:2520;L:2),(S:2522;L:2),(S:2524;L:2),(S:2526;L:2),(S:2528;L:2),
      (S:2530;L:2),(S:2532;L:2),(S:2534;L:2),(S:2536;L:2),(S:2538;L:2),(S:2540;L:2),(S:2542;L:2),(S:2544;L:2),(S:2546;L:2),
      (S:2548;L:2),(S:2550;L:1),(S:2551;L:1),(S:2552;L:1),(S:2553;L:1),(S:2554;L:1),(S:2555;L:1),(S:2556;L:1),(S:2557;L:1),
      (S:2558;L:1),(S:2559;L:1),(S:2560;L:1),(S:2561;L:1),(S:2562;L:1),(S:2563;L:1),(S:2564;L:1),(S:2565;L:1),(S:2566;L:1),
      (S:2567;L:1),(S:2568;L:1),(S:2569;L:1),(S:2570;L:1),(S:2571;L:1),(S:2572;L:1),(S:2573;L:1),(S:2574;L:1),(S:2575;L:1),
      (S:2576;L:1),(S:2577;L:1),(S:2578;L:1),(S:2579;L:1),(S:2580;L:1),(S:2581;L:1),(S:2582;L:1),(S:2583;L:1),(S:2584;L:1),
      (S:2585;L:1),(S:2586;L:1),(S:2587;L:1),(S:2588;L:1),(S:2589;L:1),(S:2590;L:1),(S:2591;L:1),(S:2592;L:1),(S:2593;L:1),
      (S:2594;L:1),(S:2595;L:1),(S:2596;L:1),(S:2597;L:1),(S:2598;L:1),(S:2599;L:1),(S:2600;L:1),(S:2601;L:1),(S:2602;L:1),
      (S:2603;L:1),(S:2604;L:1),(S:2605;L:1),(S:2606;L:1),(S:2607;L:1),(S:2608;L:1),(S:2609;L:1),(S:2610;L:1),(S:2611;L:1),
      (S:2612;L:1),(S:2613;L:1),(S:2614;L:1),(S:2615;L:1),(S:2616;L:1),(S:2617;L:1),(S:2618;L:1),(S:2619;L:1),(S:2620;L:1),
      (S:2621;L:1),(S:2622;L:1),(S:2623;L:1),(S:2624;L:1),(S:2625;L:1),(S:2626;L:1),(S:2627;L:1),(S:2628;L:1),(S:2629;L:1),
      (S:2630;L:1),(S:2631;L:1),(S:2632;L:1),(S:2633;L:1),(S:2634;L:1),(S:2635;L:1),(S:2636;L:1),(S:2637;L:1),(S:2638;L:1),
      (S:2639;L:1),(S:2640;L:1),(S:2641;L:1),(S:2642;L:1),(S:2643;L:1),(S:2644;L:1),(S:2645;L:1),(S:2646;L:1),(S:2647;L:1),
      (S:2648;L:1),(S:2649;L:1),(S:2650;L:1),(S:2651;L:1),(S:2652;L:1),(S:2653;L:1),(S:2654;L:1),(S:2655;L:1),(S:2656;L:1),
      (S:2657;L:1),(S:2658;L:1),(S:2659;L:1),(S:2660;L:1),(S:2661;L:1),(S:2662;L:1),(S:2663;L:1),(S:2664;L:1),(S:2665;L:1),
      (S:2666;L:1),(S:2667;L:1),(S:2668;L:1),(S:2669;L:1),(S:2670;L:1),(S:2671;L:1),(S:2672;L:1),(S:2673;L:1),(S:2674;L:1),
      (S:2675;L:1),(S:2676;L:1),(S:2677;L:1),(S:2678;L:1),(S:2679;L:1),(S:2680;L:1),(S:2681;L:1),(S:2682;L:1),(S:2683;L:1),
      (S:2684;L:1),(S:2685;L:1),(S:2686;L:1),(S:2687;L:1),(S:2688;L:1),(S:2689;L:1),(S:2690;L:1),(S:2691;L:1),(S:2692;L:1),
      (S:2693;L:1),(S:2694;L:1),(S:2695;L:1),(S:2696;L:1),(S:2697;L:1),(S:2698;L:1),(S:2699;L:1),(S:2700;L:1),(S:2701;L:1),
      (S:2702;L:1),(S:2703;L:1),(S:2704;L:1),(S:2705;L:1),(S:2706;L:1),(S:2707;L:1),(S:2708;L:1),(S:2709;L:1),(S:2710;L:1),
      (S:2711;L:1),(S:2712;L:1),(S:2713;L:1),(S:2714;L:1),(S:2715;L:1),(S:2716;L:1),(S:2717;L:1),(S:2718;L:1),(S:2719;L:1),
      (S:2720;L:1),(S:2721;L:1),(S:2722;L:1),(S:2723;L:1),(S:2724;L:1),(S:2725;L:1),(S:2726;L:1),(S:2727;L:1),(S:2728;L:1),
      (S:2729;L:1),(S:2730;L:1),(S:2731;L:1),(S:2732;L:1),(S:2733;L:1),(S:2734;L:1),(S:2735;L:1),(S:2736;L:1),(S:2737;L:1),
      (S:2738;L:1),(S:2739;L:1),(S:2740;L:1),(S:2741;L:1),(S:2742;L:1),(S:2743;L:1),(S:2744;L:1),(S:2745;L:1),(S:2746;L:1),
      (S:2747;L:1),(S:2748;L:1),(S:2749;L:1),(S:2750;L:1),(S:2751;L:1),(S:2752;L:1),(S:2753;L:1),(S:2754;L:1),(S:2755;L:1),
      (S:2756;L:1),(S:2757;L:1),(S:2758;L:1),(S:2759;L:1),(S:2760;L:1),(S:2761;L:1),(S:2762;L:1),(S:2763;L:1),(S:2764;L:1),
      (S:2765;L:1),(S:2766;L:1),(S:2767;L:1),(S:2768;L:1),(S:2769;L:1),(S:2770;L:1),(S:2771;L:1),(S:2772;L:1),(S:2773;L:1),
      (S:2774;L:1),(S:2775;L:1),(S:2776;L:1),(S:2777;L:1),(S:2778;L:1),(S:2779;L:1),(S:2780;L:1),(S:2781;L:1),(S:2782;L:1),
      (S:2783;L:1),(S:2784;L:1),(S:2785;L:1),(S:2786;L:1),(S:2787;L:1),(S:2788;L:1),(S:2789;L:1),(S:2790;L:1),(S:2791;L:1),
      (S:2792;L:1),(S:2793;L:1),(S:2794;L:1),(S:2795;L:1),(S:2796;L:1),(S:2797;L:1),(S:2798;L:1),(S:2799;L:1),(S:2800;L:1),
      (S:2801;L:1),(S:2802;L:1),(S:2803;L:1),(S:2804;L:1),(S:2805;L:1),(S:2806;L:1),(S:2807;L:1),(S:2808;L:1),(S:2809;L:1),
      (S:2810;L:1),(S:2811;L:1),(S:2812;L:1),(S:2813;L:1),(S:2814;L:1),(S:2815;L:1),(S:2816;L:1),(S:2817;L:1),(S:2818;L:1),
      (S:2819;L:1),(S:2820;L:1),(S:2821;L:1),(S:2822;L:1),(S:2823;L:1),(S:2824;L:1),(S:2825;L:1),(S:2826;L:1),(S:2827;L:1),
      (S:2828;L:1),(S:2829;L:1),(S:2830;L:1),(S:2831;L:1),(S:2832;L:1),(S:2833;L:1),(S:2834;L:1),(S:2835;L:1),(S:2836;L:1),
      (S:2837;L:1),(S:2838;L:1),(S:2839;L:1),(S:2840;L:1),(S:2841;L:1),(S:2842;L:1),(S:2843;L:1),(S:2844;L:1),(S:2845;L:1),
      (S:2846;L:1),(S:2847;L:1),(S:2848;L:1),(S:2849;L:1),(S:2850;L:1),(S:2851;L:1),(S:2852;L:1),(S:2853;L:1),(S:2854;L:1),
      (S:2855;L:1),(S:2856;L:1),(S:2857;L:1),(S:2858;L:1),(S:2859;L:1),(S:2860;L:1),(S:2861;L:1),(S:2862;L:1),(S:2863;L:1),
      (S:2864;L:1),(S:2865;L:1),(S:2866;L:1),(S:2867;L:1),(S:2868;L:1),(S:2869;L:1),(S:2870;L:1),(S:2871;L:1),(S:2872;L:1),
      (S:2873;L:1),(S:2874;L:1),(S:2875;L:1),(S:2876;L:1),(S:2877;L:1),(S:2878;L:1),(S:2879;L:1),(S:2880;L:1),(S:2881;L:1),
      (S:2882;L:1),(S:2883;L:1),(S:2884;L:1),(S:2885;L:1),(S:2886;L:1),(S:2887;L:1),(S:2888;L:1),(S:2889;L:1),(S:2890;L:1),
      (S:2891;L:1),(S:2892;L:1),(S:2893;L:1),(S:2894;L:1),(S:2895;L:1),(S:2896;L:1),(S:2897;L:1),(S:2898;L:1),(S:2899;L:1),
      (S:2900;L:1),(S:2901;L:1),(S:2902;L:1),(S:2903;L:1),(S:2904;L:1),(S:2905;L:1),(S:2906;L:1),(S:2907;L:1),(S:2908;L:1),
      (S:2909;L:1),(S:2910;L:1),(S:2911;L:1),(S:2912;L:1),(S:2913;L:1),(S:2914;L:1),(S:2915;L:1),(S:2916;L:1),(S:2917;L:1),
      (S:2918;L:1),(S:2919;L:1),(S:2920;L:1),(S:2921;L:1),(S:2922;L:1),(S:2923;L:1),(S:2924;L:1),(S:2925;L:1),(S:2926;L:1),
      (S:2927;L:1),(S:2928;L:1),(S:2929;L:1),(S:2930;L:1),(S:2931;L:1),(S:2932;L:1),(S:2933;L:1),(S:2934;L:1),(S:2935;L:1),
      (S:2936;L:1),(S:2937;L:1),(S:2938;L:1),(S:2939;L:1),(S:2940;L:1),(S:2941;L:1),(S:2942;L:1),(S:2943;L:1),(S:2944;L:1),
      (S:2945;L:1),(S:2946;L:1),(S:2947;L:1),(S:2948;L:1),(S:2949;L:1),(S:2950;L:1),(S:2951;L:1),(S:2952;L:1),(S:2953;L:1),
      (S:2954;L:1),(S:2955;L:1),(S:2956;L:1),(S:2957;L:1),(S:2958;L:1),(S:2959;L:1),(S:2960;L:1),(S:2961;L:1),(S:2962;L:1),
      (S:2963;L:1),(S:2964;L:1),(S:2965;L:1),(S:2966;L:1),(S:2967;L:1),(S:2968;L:1),(S:2969;L:1),(S:2970;L:1),(S:2971;L:1),
      (S:2972;L:1),(S:2973;L:1),(S:2974;L:1),(S:2975;L:1),(S:2976;L:1),(S:2977;L:1),(S:2978;L:1),(S:2979;L:1),(S:2980;L:1),
      (S:2981;L:1),(S:2982;L:1),(S:2983;L:1),(S:2984;L:1),(S:2985;L:1),(S:2986;L:1),(S:2987;L:1),(S:2988;L:1),(S:2989;L:1),
      (S:2990;L:1),(S:2991;L:1),(S:2992;L:1),(S:2993;L:1),(S:2994;L:1),(S:2995;L:1),(S:2996;L:1),(S:2997;L:1),(S:2998;L:1),
      (S:2999;L:1),(S:3000;L:1),(S:3001;L:1),(S:3002;L:1),(S:3003;L:1),(S:3004;L:1),(S:3005;L:1),(S:3006;L:1),(S:3007;L:1),
      (S:3008;L:1),(S:3009;L:1),(S:3010;L:1),(S:3011;L:1),(S:3012;L:1),(S:3013;L:1),(S:3014;L:1),(S:3015;L:1),(S:3016;L:1),
      (S:3017;L:1),(S:3018;L:1),(S:3019;L:1),(S:3020;L:1),(S:3021;L:1),(S:3022;L:1),(S:3023;L:1),(S:3024;L:1),(S:3025;L:1),
      (S:3026;L:1)
    ); // Index END
    CodePoints : (// CodePoints BEGIN
      (a:$41;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$A;b:$3;c:$0;),(a:$43;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$45;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$3;b:$3;c:$0;),
      (a:$4F;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$55;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$A;b:$3;c:$0;),
      (a:$63;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$69;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$75;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$6;b:$3;c:$0;),
      (a:$61;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$43;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$63;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$43;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$63;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$43;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$63;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$43;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$63;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$44;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$6;b:$3;c:$0;),
      (a:$65;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$67;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$68;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$28;b:$3;c:$0;),
      (a:$69;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$4A;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$6A;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$4B;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$6B;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$4C;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$4C;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$4C;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$27;b:$3;c:$0;),
      (a:$4E;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$B;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$B;b:$3;c:$0;),
      (a:$52;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$53;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$53;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$53;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$53;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$54;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$27;b:$3;c:$0;),
      (a:$54;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$6;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$6;b:$3;c:$0;),
      (a:$55;b:$0;c:$0;),(a:$A;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$A;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$B;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$B;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$57;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$59;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$5A;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$7A;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$5A;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$7A;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$5A;b:$0;c:$0;),(a:$C;b:$3;c:$0;),
      (a:$7A;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$1B;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$1B;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$1B;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$1B;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$C;b:$3;c:$0;),
      (a:$69;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$DC;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$FC;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$DC;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$FC;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$DC;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$FC;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$DC;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$FC;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$C4;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$E4;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$26;b:$2;c:$0;),(a:$4;b:$3;c:$0;),
      (a:$27;b:$2;c:$0;),(a:$4;b:$3;c:$0;),(a:$C6;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$E6;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4B;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$6B;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$28;b:$3;c:$0;),
      (a:$6F;b:$0;c:$0;),(a:$28;b:$3;c:$0;),(a:$EA;b:$1;c:$0;),(a:$4;b:$3;c:$0;),(a:$EB;b:$1;c:$0;),(a:$4;b:$3;c:$0;),(a:$B7;b:$1;c:$0;),(a:$C;b:$3;c:$0;),(a:$92;b:$2;c:$0;),(a:$C;b:$3;c:$0;),(a:$6A;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$4E;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$C5;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$E5;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$C6;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$E6;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$D8;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$F8;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$41;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$11;b:$3;c:$0;),
      (a:$49;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$11;b:$3;c:$0;),
      (a:$52;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$F;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$11;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$11;b:$3;c:$0;),
      (a:$53;b:$0;c:$0;),(a:$26;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$26;b:$3;c:$0;),(a:$54;b:$0;c:$0;),(a:$26;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$26;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$C;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$45;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$D6;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$F6;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$D5;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$F5;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$2E;b:$2;c:$0;),(a:$4;b:$3;c:$0;),(a:$2F;b:$2;c:$0;),(a:$4;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$B9;b:$2;c:$0;),(a:$3B;b:$0;c:$0;),(a:$A8;b:$0;c:$0;),
      (a:$1;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$B7;b:$0;c:$0;),(a:$95;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$97;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$9F;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$A9;b:$3;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$CA;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$B5;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$B7;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$CB;b:$3;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$B9;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$BF;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$D2;b:$3;c:$0;),(a:$1;b:$3;c:$0;),(a:$D2;b:$3;c:$0;),(a:$8;b:$3;c:$0;),(a:$15;b:$4;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$15;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$13;b:$4;c:$0;),(a:$1;b:$3;c:$0;),(a:$6;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$1A;b:$4;c:$0;),(a:$1;b:$3;c:$0;),(a:$18;b:$4;c:$0;),(a:$0;b:$3;c:$0;),(a:$23;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$18;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$38;b:$4;c:$0;),(a:$6;b:$3;c:$0;),
      (a:$35;b:$4;c:$0;),(a:$0;b:$3;c:$0;),(a:$35;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$33;b:$4;c:$0;),(a:$1;b:$3;c:$0;),(a:$56;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$3A;b:$4;c:$0;),(a:$1;b:$3;c:$0;),(a:$38;b:$4;c:$0;),(a:$0;b:$3;c:$0;),(a:$43;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$74;b:$4;c:$0;),(a:$F;b:$3;c:$0;),
      (a:$75;b:$4;c:$0;),(a:$F;b:$3;c:$0;),(a:$16;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$36;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$10;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$30;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$10;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$30;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$15;b:$4;c:$0;),(a:$6;b:$3;c:$0;),
      (a:$35;b:$4;c:$0;),(a:$6;b:$3;c:$0;),(a:$D8;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$D9;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$16;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$36;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$17;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$37;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$18;b:$4;c:$0;),(a:$4;b:$3;c:$0;),
      (a:$38;b:$4;c:$0;),(a:$4;b:$3;c:$0;),(a:$18;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$38;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$1E;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$3E;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$E8;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$E9;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$2D;b:$4;c:$0;),(a:$8;b:$3;c:$0;),
      (a:$4D;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$23;b:$4;c:$0;),(a:$4;b:$3;c:$0;),(a:$43;b:$4;c:$0;),(a:$4;b:$3;c:$0;),(a:$23;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$43;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$23;b:$4;c:$0;),(a:$B;b:$3;c:$0;),(a:$43;b:$4;c:$0;),(a:$B;b:$3;c:$0;),(a:$27;b:$4;c:$0;),(a:$8;b:$3;c:$0;),
      (a:$47;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$2B;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$4B;b:$4;c:$0;),(a:$8;b:$3;c:$0;),(a:$27;b:$6;c:$0;),(a:$53;b:$6;c:$0;),(a:$27;b:$6;c:$0;),(a:$54;b:$6;c:$0;),(a:$48;b:$6;c:$0;),(a:$54;b:$6;c:$0;),(a:$27;b:$6;c:$0;),(a:$55;b:$6;c:$0;),(a:$4A;b:$6;c:$0;),(a:$54;b:$6;c:$0;),
      (a:$D5;b:$6;c:$0;),(a:$54;b:$6;c:$0;),(a:$C1;b:$6;c:$0;),(a:$54;b:$6;c:$0;),(a:$D2;b:$6;c:$0;),(a:$54;b:$6;c:$0;),(a:$28;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$30;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$33;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$15;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$16;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),
      (a:$17;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$1C;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$21;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$22;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$2B;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$2F;b:$9;c:$0;),(a:$3C;b:$9;c:$0;),(a:$C7;b:$9;c:$0;),(a:$BE;b:$9;c:$0;),(a:$C7;b:$9;c:$0;),(a:$D7;b:$9;c:$0;),
      (a:$A1;b:$9;c:$0;),(a:$BC;b:$9;c:$0;),(a:$A2;b:$9;c:$0;),(a:$BC;b:$9;c:$0;),(a:$AF;b:$9;c:$0;),(a:$BC;b:$9;c:$0;),(a:$32;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),(a:$38;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),(a:$16;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),(a:$17;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),(a:$1C;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),
      (a:$2B;b:$A;c:$0;),(a:$3C;b:$A;c:$0;),(a:$47;b:$B;c:$0;),(a:$56;b:$B;c:$0;),(a:$47;b:$B;c:$0;),(a:$3E;b:$B;c:$0;),(a:$47;b:$B;c:$0;),(a:$57;b:$B;c:$0;),(a:$21;b:$B;c:$0;),(a:$3C;b:$B;c:$0;),(a:$22;b:$B;c:$0;),(a:$3C;b:$B;c:$0;),(a:$92;b:$B;c:$0;),(a:$D7;b:$B;c:$0;),(a:$C6;b:$B;c:$0;),(a:$BE;b:$B;c:$0;),
      (a:$C7;b:$B;c:$0;),(a:$BE;b:$B;c:$0;),(a:$C6;b:$B;c:$0;),(a:$D7;b:$B;c:$0;),(a:$46;b:$C;c:$0;),(a:$56;b:$C;c:$0;),(a:$BF;b:$C;c:$0;),(a:$D5;b:$C;c:$0;),(a:$C6;b:$C;c:$0;),(a:$D5;b:$C;c:$0;),(a:$C6;b:$C;c:$0;),(a:$D6;b:$C;c:$0;),(a:$C6;b:$C;c:$0;),(a:$C2;b:$C;c:$0;),(a:$CA;b:$C;c:$0;),(a:$D5;b:$C;c:$0;),
      (a:$46;b:$D;c:$0;),(a:$3E;b:$D;c:$0;),(a:$47;b:$D;c:$0;),(a:$3E;b:$D;c:$0;),(a:$46;b:$D;c:$0;),(a:$57;b:$D;c:$0;),(a:$D9;b:$D;c:$0;),(a:$CA;b:$D;c:$0;),(a:$D9;b:$D;c:$0;),(a:$CF;b:$D;c:$0;),(a:$DC;b:$D;c:$0;),(a:$CA;b:$D;c:$0;),(a:$D9;b:$D;c:$0;),(a:$DF;b:$D;c:$0;),(a:$42;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),
      (a:$4C;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$51;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$56;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$5B;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$40;b:$F;c:$0;),(a:$B5;b:$F;c:$0;),(a:$71;b:$F;c:$0;),(a:$72;b:$F;c:$0;),(a:$71;b:$F;c:$0;),(a:$74;b:$F;c:$0;),(a:$B2;b:$F;c:$0;),(a:$80;b:$F;c:$0;),
      (a:$B3;b:$F;c:$0;),(a:$80;b:$F;c:$0;),(a:$71;b:$F;c:$0;),(a:$80;b:$F;c:$0;),(a:$92;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$9C;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$A1;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$A6;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$AB;b:$F;c:$0;),(a:$B7;b:$F;c:$0;),(a:$90;b:$F;c:$0;),(a:$B5;b:$F;c:$0;),
      (a:$25;b:$10;c:$0;),(a:$2E;b:$10;c:$0;),(a:$5;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$7;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$9;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$B;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$D;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$11;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$3A;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),
      (a:$3C;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$3E;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$3F;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$42;b:$1B;c:$0;),(a:$35;b:$1B;c:$0;),(a:$41;b:$0;c:$0;),(a:$25;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$25;b:$3;c:$0;),(a:$42;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$62;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$42;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$62;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$42;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$62;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$C7;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$E7;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$44;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$44;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$44;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$44;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$44;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$64;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),
      (a:$12;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$13;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$12;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$13;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$30;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$30;b:$3;c:$0;),
      (a:$28;b:$2;c:$0;),(a:$6;b:$3;c:$0;),(a:$29;b:$2;c:$0;),(a:$6;b:$3;c:$0;),(a:$46;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$66;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$47;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$67;b:$0;c:$0;),(a:$4;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$48;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$27;b:$3;c:$0;),(a:$48;b:$0;c:$0;),(a:$2E;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$2E;b:$3;c:$0;),
      (a:$49;b:$0;c:$0;),(a:$30;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$30;b:$3;c:$0;),(a:$CF;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$EF;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$4B;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$6B;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$4B;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$6B;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$4B;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$6B;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$4C;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$36;b:$1E;c:$0;),(a:$4;b:$3;c:$0;),(a:$37;b:$1E;c:$0;),(a:$4;b:$3;c:$0;),(a:$4C;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$31;b:$3;c:$0;),
      (a:$4C;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$6C;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$4D;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$6D;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$4D;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$6D;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$4D;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$6D;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$4E;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$4E;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$6E;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),
      (a:$D5;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$F5;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$D5;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$F5;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$4C;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$4D;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$4C;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$4D;b:$1;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$50;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$70;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$50;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$70;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$5A;b:$1E;c:$0;),(a:$4;b:$3;c:$0;),(a:$5B;b:$1E;c:$0;),(a:$4;b:$3;c:$0;),(a:$52;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$72;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$53;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$53;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$73;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$5A;b:$1;c:$0;),(a:$7;b:$3;c:$0;),(a:$5B;b:$1;c:$0;),(a:$7;b:$3;c:$0;),(a:$60;b:$1;c:$0;),(a:$7;b:$3;c:$0;),(a:$61;b:$1;c:$0;),(a:$7;b:$3;c:$0;),(a:$62;b:$1E;c:$0;),(a:$7;b:$3;c:$0;),(a:$63;b:$1E;c:$0;),(a:$7;b:$3;c:$0;),(a:$54;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$54;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$54;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$54;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$24;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$24;b:$3;c:$0;),
      (a:$55;b:$0;c:$0;),(a:$30;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$30;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$2D;b:$3;c:$0;),(a:$68;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$69;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$6A;b:$1;c:$0;),(a:$8;b:$3;c:$0;),(a:$6B;b:$1;c:$0;),(a:$8;b:$3;c:$0;),
      (a:$56;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$76;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$56;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$76;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$57;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$57;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$57;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$57;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$57;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$58;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$78;b:$0;c:$0;),(a:$7;b:$3;c:$0;),
      (a:$58;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$78;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$7;b:$3;c:$0;),(a:$5A;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$7A;b:$0;c:$0;),(a:$2;b:$3;c:$0;),(a:$5A;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$7A;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$5A;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$7A;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$68;b:$0;c:$0;),(a:$31;b:$3;c:$0;),(a:$74;b:$0;c:$0;),(a:$8;b:$3;c:$0;),(a:$77;b:$0;c:$0;),(a:$A;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$A;b:$3;c:$0;),(a:$7F;b:$1;c:$0;),(a:$7;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$61;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$41;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$61;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$C2;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$E2;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$C2;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$E2;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$C2;b:$0;c:$0;),(a:$9;b:$3;c:$0;),
      (a:$E2;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$C2;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$E2;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$A0;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),(a:$A1;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),(a:$2;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$3;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$2;b:$1;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$3;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$2;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$3;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$2;b:$1;c:$0;),(a:$3;b:$3;c:$0;),(a:$3;b:$1;c:$0;),(a:$3;b:$3;c:$0;),(a:$A0;b:$1E;c:$0;),(a:$6;b:$3;c:$0;),(a:$A1;b:$1E;c:$0;),(a:$6;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$65;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$45;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$65;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$CA;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$EA;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$CA;b:$0;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$EA;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$CA;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$EA;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$CA;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$EA;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$B8;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),(a:$B9;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$9;b:$3;c:$0;),
      (a:$69;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$49;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$69;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$4F;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$6F;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$D4;b:$0;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$F4;b:$0;c:$0;),(a:$1;b:$3;c:$0;),(a:$D4;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$F4;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$D4;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$F4;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$D4;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$F4;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$CC;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),
      (a:$CD;b:$1E;c:$0;),(a:$2;b:$3;c:$0;),(a:$A0;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$A1;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$A0;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$A1;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$A0;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$A1;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$A0;b:$1;c:$0;),(a:$3;b:$3;c:$0;),
      (a:$A1;b:$1;c:$0;),(a:$3;b:$3;c:$0;),(a:$A0;b:$1;c:$0;),(a:$23;b:$3;c:$0;),(a:$A1;b:$1;c:$0;),(a:$23;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$55;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$75;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$AF;b:$1;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$B0;b:$1;c:$0;),(a:$1;b:$3;c:$0;),(a:$AF;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$B0;b:$1;c:$0;),(a:$0;b:$3;c:$0;),(a:$AF;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$B0;b:$1;c:$0;),(a:$9;b:$3;c:$0;),(a:$AF;b:$1;c:$0;),(a:$3;b:$3;c:$0;),(a:$B0;b:$1;c:$0;),(a:$3;b:$3;c:$0;),(a:$AF;b:$1;c:$0;),(a:$23;b:$3;c:$0;),
      (a:$B0;b:$1;c:$0;),(a:$23;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$23;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$79;b:$0;c:$0;),(a:$9;b:$3;c:$0;),(a:$59;b:$0;c:$0;),(a:$3;b:$3;c:$0;),
      (a:$79;b:$0;c:$0;),(a:$3;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$0;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$1;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$0;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$1;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$0;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),
      (a:$1;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$8;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$9;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$8;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$9;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$8;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),
      (a:$9;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$B5;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$B5;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$10;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$11;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$10;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$11;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$95;b:$3;c:$0;),(a:$13;b:$3;c:$0;),
      (a:$95;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$18;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$19;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$18;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$19;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$B7;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$B7;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$20;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$21;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$20;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$21;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$20;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$21;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$97;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$97;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$28;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$29;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$28;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$29;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$28;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$29;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$30;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$31;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$30;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$31;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$30;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$31;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$38;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$39;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$38;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$39;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$38;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$39;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$BF;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$BF;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$40;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$41;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$40;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$41;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$9F;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$9F;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$48;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$49;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$48;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),
      (a:$49;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$50;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$51;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$50;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$51;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$50;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),
      (a:$51;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$59;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$59;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$59;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$60;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$61;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$60;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$61;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$60;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$61;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$A9;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$A9;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$68;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),
      (a:$69;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$68;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$69;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$68;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$69;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$AC;b:$3;c:$0;),(a:$B5;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$AD;b:$3;c:$0;),
      (a:$B7;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$AE;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$AF;b:$3;c:$0;),(a:$BF;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$CC;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$CD;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$CE;b:$3;c:$0;),(a:$0;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$1;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$3;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$4;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$5;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$7;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$8;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$9;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$A;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$B;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$C;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$D;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$E;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$F;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$20;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$21;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$22;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$23;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$24;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$25;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$26;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$27;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$28;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$29;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2A;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2B;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2C;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2D;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2E;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$2F;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$60;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$61;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$62;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$63;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$64;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$65;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$66;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$67;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$68;b:$1F;c:$0;),
      (a:$45;b:$3;c:$0;),(a:$69;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6A;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6B;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6C;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6D;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6E;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$6F;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),
      (a:$6;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$4;b:$3;c:$0;),(a:$70;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$AC;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$B1;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$B6;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$6;b:$3;c:$0;),(a:$91;b:$3;c:$0;),
      (a:$4;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$86;b:$3;c:$0;),(a:$91;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$A8;b:$0;c:$0;),(a:$42;b:$3;c:$0;),(a:$74;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$B7;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$AE;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$B7;b:$3;c:$0;),
      (a:$42;b:$3;c:$0;),(a:$C6;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$95;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$88;b:$3;c:$0;),(a:$97;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$89;b:$3;c:$0;),(a:$97;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$BF;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$BF;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$BF;b:$1F;c:$0;),
      (a:$42;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$6;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$4;b:$3;c:$0;),(a:$CA;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$90;b:$3;c:$0;),(a:$B9;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$CA;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$6;b:$3;c:$0;),(a:$99;b:$3;c:$0;),(a:$4;b:$3;c:$0;),
      (a:$99;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$8A;b:$3;c:$0;),(a:$FE;b:$1F;c:$0;),(a:$0;b:$3;c:$0;),(a:$FE;b:$1F;c:$0;),(a:$1;b:$3;c:$0;),(a:$FE;b:$1F;c:$0;),(a:$42;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$6;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$4;b:$3;c:$0;),(a:$CB;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$B0;b:$3;c:$0;),
      (a:$C1;b:$3;c:$0;),(a:$13;b:$3;c:$0;),(a:$C1;b:$3;c:$0;),(a:$14;b:$3;c:$0;),(a:$C5;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$CB;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$6;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$4;b:$3;c:$0;),(a:$A5;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$8E;b:$3;c:$0;),(a:$A1;b:$3;c:$0;),
      (a:$14;b:$3;c:$0;),(a:$A8;b:$0;c:$0;),(a:$0;b:$3;c:$0;),(a:$85;b:$3;c:$0;),(a:$60;b:$0;c:$0;),(a:$7C;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$CE;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$C9;b:$3;c:$0;),(a:$42;b:$3;c:$0;),(a:$F6;b:$1F;c:$0;),(a:$45;b:$3;c:$0;),(a:$9F;b:$3;c:$0;),
      (a:$0;b:$3;c:$0;),(a:$8C;b:$3;c:$0;),(a:$A9;b:$3;c:$0;),(a:$0;b:$3;c:$0;),(a:$8F;b:$3;c:$0;),(a:$A9;b:$3;c:$0;),(a:$45;b:$3;c:$0;),(a:$B4;b:$0;c:$0;),(a:$2;b:$20;c:$0;),(a:$3;b:$20;c:$0;),(a:$A9;b:$3;c:$0;),(a:$4B;b:$0;c:$0;),(a:$C5;b:$0;c:$0;),(a:$90;b:$21;c:$0;),(a:$38;b:$3;c:$0;),(a:$92;b:$21;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$94;b:$21;c:$0;),(a:$38;b:$3;c:$0;),(a:$D0;b:$21;c:$0;),(a:$38;b:$3;c:$0;),(a:$D4;b:$21;c:$0;),(a:$38;b:$3;c:$0;),(a:$D2;b:$21;c:$0;),(a:$38;b:$3;c:$0;),(a:$3;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$8;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$B;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$23;b:$22;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$25;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$3C;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$43;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$45;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$48;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$3D;b:$0;c:$0;),(a:$38;b:$3;c:$0;),(a:$61;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$4D;b:$22;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$3C;b:$0;c:$0;),(a:$38;b:$3;c:$0;),(a:$3E;b:$0;c:$0;),(a:$38;b:$3;c:$0;),(a:$64;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$65;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$72;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$73;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$76;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$77;b:$22;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$7A;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$7B;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$82;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$83;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$86;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$87;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$A2;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$A8;b:$22;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$A9;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$AB;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$7C;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$7D;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$91;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$92;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$B2;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$B3;b:$22;c:$0;),
      (a:$38;b:$3;c:$0;),(a:$B4;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$B5;b:$22;c:$0;),(a:$38;b:$3;c:$0;),(a:$8;b:$30;c:$0;),(a:$9;b:$30;c:$0;),(a:$DD;b:$2A;c:$0;),(a:$38;b:$3;c:$0;),(a:$4B;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$4D;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$4F;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$51;b:$30;c:$0;),
      (a:$99;b:$30;c:$0;),(a:$53;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$55;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$57;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$59;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$5B;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$5D;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$5F;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$61;b:$30;c:$0;),
      (a:$99;b:$30;c:$0;),(a:$64;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$66;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$68;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$6F;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$6F;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$72;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$72;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$75;b:$30;c:$0;),
      (a:$99;b:$30;c:$0;),(a:$75;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$78;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$78;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$7B;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$7B;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$46;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$9D;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$AB;b:$30;c:$0;),
      (a:$99;b:$30;c:$0;),(a:$AD;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$AF;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$B1;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$B3;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$B5;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$B7;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$B9;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$BB;b:$30;c:$0;),
      (a:$99;b:$30;c:$0;),(a:$BD;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$BF;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$C1;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$C4;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$C6;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$C8;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$CF;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$CF;b:$30;c:$0;),
      (a:$9A;b:$30;c:$0;),(a:$D2;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$D2;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$D5;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$D5;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$D8;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$D8;b:$30;c:$0;),(a:$9A;b:$30;c:$0;),(a:$DB;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$DB;b:$30;c:$0;),
      (a:$9A;b:$30;c:$0;),(a:$A6;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$EF;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$F0;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$F1;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$F2;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$FD;b:$30;c:$0;),(a:$99;b:$30;c:$0;),(a:$48;b:$8C;c:$0;),(a:$F4;b:$66;c:$0;),(a:$CA;b:$8E;c:$0;),
      (a:$C8;b:$8C;c:$0;),(a:$D1;b:$6E;c:$0;),(a:$32;b:$4E;c:$0;),(a:$E5;b:$53;c:$0;),(a:$9C;b:$9F;c:$0;),(a:$51;b:$59;c:$0;),(a:$D1;b:$91;c:$0;),(a:$87;b:$55;c:$0;),(a:$48;b:$59;c:$0;),(a:$F6;b:$61;c:$0;),(a:$69;b:$76;c:$0;),(a:$85;b:$7F;c:$0;),(a:$3F;b:$86;c:$0;),(a:$BA;b:$87;c:$0;),(a:$F8;b:$88;c:$0;),(a:$8F;b:$90;c:$0;),
      (a:$2;b:$6A;c:$0;),(a:$1B;b:$6D;c:$0;),(a:$D9;b:$70;c:$0;),(a:$DE;b:$73;c:$0;),(a:$3D;b:$84;c:$0;),(a:$6A;b:$91;c:$0;),(a:$F1;b:$99;c:$0;),(a:$82;b:$4E;c:$0;),(a:$75;b:$53;c:$0;),(a:$4;b:$6B;c:$0;),(a:$1B;b:$72;c:$0;),(a:$2D;b:$86;c:$0;),(a:$1E;b:$9E;c:$0;),(a:$50;b:$5D;c:$0;),(a:$EB;b:$6F;c:$0;),(a:$CD;b:$85;c:$0;),
      (a:$64;b:$89;c:$0;),(a:$C9;b:$62;c:$0;),(a:$D8;b:$81;c:$0;),(a:$1F;b:$88;c:$0;),(a:$CA;b:$5E;c:$0;),(a:$17;b:$67;c:$0;),(a:$6A;b:$6D;c:$0;),(a:$FC;b:$72;c:$0;),(a:$CE;b:$90;c:$0;),(a:$86;b:$4F;c:$0;),(a:$B7;b:$51;c:$0;),(a:$DE;b:$52;c:$0;),(a:$C4;b:$64;c:$0;),(a:$D3;b:$6A;c:$0;),(a:$10;b:$72;c:$0;),(a:$E7;b:$76;c:$0;),
      (a:$1;b:$80;c:$0;),(a:$6;b:$86;c:$0;),(a:$5C;b:$86;c:$0;),(a:$EF;b:$8D;c:$0;),(a:$32;b:$97;c:$0;),(a:$6F;b:$9B;c:$0;),(a:$FA;b:$9D;c:$0;),(a:$8C;b:$78;c:$0;),(a:$7F;b:$79;c:$0;),(a:$A0;b:$7D;c:$0;),(a:$C9;b:$83;c:$0;),(a:$4;b:$93;c:$0;),(a:$7F;b:$9E;c:$0;),(a:$D6;b:$8A;c:$0;),(a:$DF;b:$58;c:$0;),(a:$4;b:$5F;c:$0;),
      (a:$60;b:$7C;c:$0;),(a:$7E;b:$80;c:$0;),(a:$62;b:$72;c:$0;),(a:$CA;b:$78;c:$0;),(a:$C2;b:$8C;c:$0;),(a:$F7;b:$96;c:$0;),(a:$D8;b:$58;c:$0;),(a:$62;b:$5C;c:$0;),(a:$13;b:$6A;c:$0;),(a:$DA;b:$6D;c:$0;),(a:$F;b:$6F;c:$0;),(a:$2F;b:$7D;c:$0;),(a:$37;b:$7E;c:$0;),(a:$4B;b:$96;c:$0;),(a:$D2;b:$52;c:$0;),(a:$8B;b:$80;c:$0;),
      (a:$DC;b:$51;c:$0;),(a:$CC;b:$51;c:$0;),(a:$1C;b:$7A;c:$0;),(a:$BE;b:$7D;c:$0;),(a:$F1;b:$83;c:$0;),(a:$75;b:$96;c:$0;),(a:$80;b:$8B;c:$0;),(a:$CF;b:$62;c:$0;),(a:$FE;b:$8A;c:$0;),(a:$39;b:$4E;c:$0;),(a:$E7;b:$5B;c:$0;),(a:$12;b:$60;c:$0;),(a:$87;b:$73;c:$0;),(a:$70;b:$75;c:$0;),(a:$17;b:$53;c:$0;),(a:$FB;b:$78;c:$0;),
      (a:$BF;b:$4F;c:$0;),(a:$A9;b:$5F;c:$0;),(a:$D;b:$4E;c:$0;),(a:$CC;b:$6C;c:$0;),(a:$78;b:$65;c:$0;),(a:$22;b:$7D;c:$0;),(a:$C3;b:$53;c:$0;),(a:$5E;b:$58;c:$0;),(a:$1;b:$77;c:$0;),(a:$49;b:$84;c:$0;),(a:$AA;b:$8A;c:$0;),(a:$BA;b:$6B;c:$0;),(a:$B0;b:$8F;c:$0;),(a:$88;b:$6C;c:$0;),(a:$FE;b:$62;c:$0;),(a:$E5;b:$82;c:$0;),
      (a:$A0;b:$63;c:$0;),(a:$65;b:$75;c:$0;),(a:$AE;b:$4E;c:$0;),(a:$69;b:$51;c:$0;),(a:$C9;b:$51;c:$0;),(a:$81;b:$68;c:$0;),(a:$E7;b:$7C;c:$0;),(a:$6F;b:$82;c:$0;),(a:$D2;b:$8A;c:$0;),(a:$CF;b:$91;c:$0;),(a:$F5;b:$52;c:$0;),(a:$42;b:$54;c:$0;),(a:$73;b:$59;c:$0;),(a:$EC;b:$5E;c:$0;),(a:$C5;b:$65;c:$0;),(a:$FE;b:$6F;c:$0;),
      (a:$2A;b:$79;c:$0;),(a:$AD;b:$95;c:$0;),(a:$6A;b:$9A;c:$0;),(a:$97;b:$9E;c:$0;),(a:$CE;b:$9E;c:$0;),(a:$9B;b:$52;c:$0;),(a:$C6;b:$66;c:$0;),(a:$77;b:$6B;c:$0;),(a:$62;b:$8F;c:$0;),(a:$74;b:$5E;c:$0;),(a:$90;b:$61;c:$0;),(a:$0;b:$62;c:$0;),(a:$9A;b:$64;c:$0;),(a:$23;b:$6F;c:$0;),(a:$49;b:$71;c:$0;),(a:$89;b:$74;c:$0;),
      (a:$CA;b:$79;c:$0;),(a:$F4;b:$7D;c:$0;),(a:$6F;b:$80;c:$0;),(a:$26;b:$8F;c:$0;),(a:$EE;b:$84;c:$0;),(a:$23;b:$90;c:$0;),(a:$4A;b:$93;c:$0;),(a:$17;b:$52;c:$0;),(a:$A3;b:$52;c:$0;),(a:$BD;b:$54;c:$0;),(a:$C8;b:$70;c:$0;),(a:$C2;b:$88;c:$0;),(a:$C9;b:$5E;c:$0;),(a:$F5;b:$5F;c:$0;),(a:$7B;b:$63;c:$0;),(a:$AE;b:$6B;c:$0;),
      (a:$3E;b:$7C;c:$0;),(a:$75;b:$73;c:$0;),(a:$E4;b:$4E;c:$0;),(a:$F9;b:$56;c:$0;),(a:$BA;b:$5D;c:$0;),(a:$1C;b:$60;c:$0;),(a:$B2;b:$73;c:$0;),(a:$69;b:$74;c:$0;),(a:$9A;b:$7F;c:$0;),(a:$46;b:$80;c:$0;),(a:$34;b:$92;c:$0;),(a:$F6;b:$96;c:$0;),(a:$48;b:$97;c:$0;),(a:$18;b:$98;c:$0;),(a:$8B;b:$4F;c:$0;),(a:$AE;b:$79;c:$0;),
      (a:$B4;b:$91;c:$0;),(a:$B8;b:$96;c:$0;),(a:$E1;b:$60;c:$0;),(a:$86;b:$4E;c:$0;),(a:$DA;b:$50;c:$0;),(a:$EE;b:$5B;c:$0;),(a:$3F;b:$5C;c:$0;),(a:$99;b:$65;c:$0;),(a:$CE;b:$71;c:$0;),(a:$42;b:$76;c:$0;),(a:$FC;b:$84;c:$0;),(a:$7C;b:$90;c:$0;),(a:$8D;b:$9F;c:$0;),(a:$88;b:$66;c:$0;),(a:$2E;b:$96;c:$0;),(a:$89;b:$52;c:$0;),
      (a:$7B;b:$67;c:$0;),(a:$F3;b:$67;c:$0;),(a:$41;b:$6D;c:$0;),(a:$9C;b:$6E;c:$0;),(a:$9;b:$74;c:$0;),(a:$59;b:$75;c:$0;),(a:$6B;b:$78;c:$0;),(a:$10;b:$7D;c:$0;),(a:$5E;b:$98;c:$0;),(a:$6D;b:$51;c:$0;),(a:$2E;b:$62;c:$0;),(a:$78;b:$96;c:$0;),(a:$2B;b:$50;c:$0;),(a:$19;b:$5D;c:$0;),(a:$EA;b:$6D;c:$0;),(a:$2A;b:$8F;c:$0;),
      (a:$8B;b:$5F;c:$0;),(a:$44;b:$61;c:$0;),(a:$17;b:$68;c:$0;),(a:$86;b:$96;c:$0;),(a:$29;b:$52;c:$0;),(a:$F;b:$54;c:$0;),(a:$65;b:$5C;c:$0;),(a:$13;b:$66;c:$0;),(a:$4E;b:$67;c:$0;),(a:$A8;b:$68;c:$0;),(a:$E5;b:$6C;c:$0;),(a:$6;b:$74;c:$0;),(a:$E2;b:$75;c:$0;),(a:$79;b:$7F;c:$0;),(a:$CF;b:$88;c:$0;),(a:$E1;b:$88;c:$0;),
      (a:$CC;b:$91;c:$0;),(a:$E2;b:$96;c:$0;),(a:$3F;b:$53;c:$0;),(a:$BA;b:$6E;c:$0;),(a:$1D;b:$54;c:$0;),(a:$D0;b:$71;c:$0;),(a:$98;b:$74;c:$0;),(a:$FA;b:$85;c:$0;),(a:$A3;b:$96;c:$0;),(a:$57;b:$9C;c:$0;),(a:$9F;b:$9E;c:$0;),(a:$97;b:$67;c:$0;),(a:$CB;b:$6D;c:$0;),(a:$E8;b:$81;c:$0;),(a:$CB;b:$7A;c:$0;),(a:$20;b:$7B;c:$0;),
      (a:$92;b:$7C;c:$0;),(a:$C0;b:$72;c:$0;),(a:$99;b:$70;c:$0;),(a:$58;b:$8B;c:$0;),(a:$C0;b:$4E;c:$0;),(a:$36;b:$83;c:$0;),(a:$3A;b:$52;c:$0;),(a:$7;b:$52;c:$0;),(a:$A6;b:$5E;c:$0;),(a:$D3;b:$62;c:$0;),(a:$D6;b:$7C;c:$0;),(a:$85;b:$5B;c:$0;),(a:$1E;b:$6D;c:$0;),(a:$B4;b:$66;c:$0;),(a:$3B;b:$8F;c:$0;),(a:$4C;b:$88;c:$0;),
      (a:$4D;b:$96;c:$0;),(a:$8B;b:$89;c:$0;),(a:$D3;b:$5E;c:$0;),(a:$40;b:$51;c:$0;),(a:$C0;b:$55;c:$0;),(a:$5A;b:$58;c:$0;),(a:$74;b:$66;c:$0;),(a:$DE;b:$51;c:$0;),(a:$2A;b:$73;c:$0;),(a:$CA;b:$76;c:$0;),(a:$3C;b:$79;c:$0;),(a:$5E;b:$79;c:$0;),(a:$65;b:$79;c:$0;),(a:$8F;b:$79;c:$0;),(a:$56;b:$97;c:$0;),(a:$BE;b:$7C;c:$0;),
      (a:$BD;b:$7F;c:$0;),(a:$12;b:$86;c:$0;),(a:$F8;b:$8A;c:$0;),(a:$38;b:$90;c:$0;),(a:$FD;b:$90;c:$0;),(a:$EF;b:$98;c:$0;),(a:$FC;b:$98;c:$0;),(a:$28;b:$99;c:$0;),(a:$B4;b:$9D;c:$0;),(a:$DE;b:$90;c:$0;),(a:$B7;b:$96;c:$0;),(a:$AE;b:$4F;c:$0;),(a:$E7;b:$50;c:$0;),(a:$4D;b:$51;c:$0;),(a:$C9;b:$52;c:$0;),(a:$E4;b:$52;c:$0;),
      (a:$51;b:$53;c:$0;),(a:$9D;b:$55;c:$0;),(a:$6;b:$56;c:$0;),(a:$68;b:$56;c:$0;),(a:$40;b:$58;c:$0;),(a:$A8;b:$58;c:$0;),(a:$64;b:$5C;c:$0;),(a:$6E;b:$5C;c:$0;),(a:$94;b:$60;c:$0;),(a:$68;b:$61;c:$0;),(a:$8E;b:$61;c:$0;),(a:$F2;b:$61;c:$0;),(a:$4F;b:$65;c:$0;),(a:$E2;b:$65;c:$0;),(a:$91;b:$66;c:$0;),(a:$85;b:$68;c:$0;),
      (a:$77;b:$6D;c:$0;),(a:$1A;b:$6E;c:$0;),(a:$22;b:$6F;c:$0;),(a:$6E;b:$71;c:$0;),(a:$2B;b:$72;c:$0;),(a:$22;b:$74;c:$0;),(a:$91;b:$78;c:$0;),(a:$3E;b:$79;c:$0;),(a:$49;b:$79;c:$0;),(a:$48;b:$79;c:$0;),(a:$50;b:$79;c:$0;),(a:$56;b:$79;c:$0;),(a:$5D;b:$79;c:$0;),(a:$8D;b:$79;c:$0;),(a:$8E;b:$79;c:$0;),(a:$40;b:$7A;c:$0;),
      (a:$81;b:$7A;c:$0;),(a:$C0;b:$7B;c:$0;),(a:$9;b:$7E;c:$0;),(a:$41;b:$7E;c:$0;),(a:$72;b:$7F;c:$0;),(a:$5;b:$80;c:$0;),(a:$ED;b:$81;c:$0;),(a:$79;b:$82;c:$0;),(a:$57;b:$84;c:$0;),(a:$10;b:$89;c:$0;),(a:$96;b:$89;c:$0;),(a:$1;b:$8B;c:$0;),(a:$39;b:$8B;c:$0;),(a:$D3;b:$8C;c:$0;),(a:$8;b:$8D;c:$0;),(a:$B6;b:$8F;c:$0;),
      (a:$E3;b:$96;c:$0;),(a:$FF;b:$97;c:$0;),(a:$3B;b:$98;c:$0;),(a:$75;b:$60;c:$0;),(a:$EE;b:$42;c:$2;),(a:$18;b:$82;c:$0;),(a:$26;b:$4E;c:$0;),(a:$B5;b:$51;c:$0;),(a:$68;b:$51;c:$0;),(a:$80;b:$4F;c:$0;),(a:$45;b:$51;c:$0;),(a:$80;b:$51;c:$0;),(a:$C7;b:$52;c:$0;),(a:$FA;b:$52;c:$0;),(a:$55;b:$55;c:$0;),(a:$99;b:$55;c:$0;),
      (a:$E2;b:$55;c:$0;),(a:$B3;b:$58;c:$0;),(a:$44;b:$59;c:$0;),(a:$54;b:$59;c:$0;),(a:$62;b:$5A;c:$0;),(a:$28;b:$5B;c:$0;),(a:$D2;b:$5E;c:$0;),(a:$D9;b:$5E;c:$0;),(a:$69;b:$5F;c:$0;),(a:$AD;b:$5F;c:$0;),(a:$D8;b:$60;c:$0;),(a:$4E;b:$61;c:$0;),(a:$8;b:$61;c:$0;),(a:$60;b:$61;c:$0;),(a:$34;b:$62;c:$0;),(a:$C4;b:$63;c:$0;),
      (a:$1C;b:$64;c:$0;),(a:$52;b:$64;c:$0;),(a:$56;b:$65;c:$0;),(a:$1B;b:$67;c:$0;),(a:$56;b:$67;c:$0;),(a:$79;b:$6B;c:$0;),(a:$DB;b:$6E;c:$0;),(a:$CB;b:$6E;c:$0;),(a:$1E;b:$70;c:$0;),(a:$A7;b:$77;c:$0;),(a:$35;b:$72;c:$0;),(a:$AF;b:$72;c:$0;),(a:$71;b:$74;c:$0;),(a:$6;b:$75;c:$0;),(a:$3B;b:$75;c:$0;),(a:$1D;b:$76;c:$0;),
      (a:$1F;b:$76;c:$0;),(a:$DB;b:$76;c:$0;),(a:$F4;b:$76;c:$0;),(a:$4A;b:$77;c:$0;),(a:$40;b:$77;c:$0;),(a:$CC;b:$78;c:$0;),(a:$B1;b:$7A;c:$0;),(a:$7B;b:$7C;c:$0;),(a:$5B;b:$7D;c:$0;),(a:$3E;b:$7F;c:$0;),(a:$52;b:$83;c:$0;),(a:$EF;b:$83;c:$0;),(a:$79;b:$87;c:$0;),(a:$41;b:$89;c:$0;),(a:$86;b:$89;c:$0;),(a:$BF;b:$8A;c:$0;),
      (a:$CB;b:$8A;c:$0;),(a:$ED;b:$8A;c:$0;),(a:$8A;b:$8B;c:$0;),(a:$38;b:$8F;c:$0;),(a:$72;b:$90;c:$0;),(a:$99;b:$91;c:$0;),(a:$76;b:$92;c:$0;),(a:$7C;b:$96;c:$0;),(a:$DB;b:$97;c:$0;),(a:$B;b:$98;c:$0;),(a:$12;b:$9B;c:$0;),(a:$4A;b:$28;c:$2;),(a:$44;b:$28;c:$2;),(a:$D5;b:$33;c:$2;),(a:$9D;b:$3B;c:$0;),(a:$18;b:$40;c:$0;),
      (a:$39;b:$40;c:$0;),(a:$49;b:$52;c:$2;),(a:$D0;b:$5C;c:$2;),(a:$D3;b:$7E;c:$2;),(a:$43;b:$9F;c:$0;),(a:$8E;b:$9F;c:$0;),(a:$D9;b:$5;c:$0;),(a:$B4;b:$5;c:$0;),(a:$F2;b:$5;c:$0;),(a:$B7;b:$5;c:$0;),(a:$E9;b:$5;c:$0;),(a:$C1;b:$5;c:$0;),(a:$E9;b:$5;c:$0;),(a:$C2;b:$5;c:$0;),(a:$49;b:$FB;c:$0;),(a:$C1;b:$5;c:$0;),
      (a:$49;b:$FB;c:$0;),(a:$C2;b:$5;c:$0;),(a:$D0;b:$5;c:$0;),(a:$B7;b:$5;c:$0;),(a:$D0;b:$5;c:$0;),(a:$B8;b:$5;c:$0;),(a:$D0;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D1;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D2;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D3;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D4;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),
      (a:$D5;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D6;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D8;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D9;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$DA;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$DB;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$DC;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$DE;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),
      (a:$E0;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E1;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E3;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E4;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E6;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E7;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E8;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$E9;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),
      (a:$EA;b:$5;c:$0;),(a:$BC;b:$5;c:$0;),(a:$D5;b:$5;c:$0;),(a:$B9;b:$5;c:$0;),(a:$D1;b:$5;c:$0;),(a:$BF;b:$5;c:$0;),(a:$DB;b:$5;c:$0;),(a:$BF;b:$5;c:$0;),(a:$E4;b:$5;c:$0;),(a:$BF;b:$5;c:$0;),(a:$D2;b:$5;c:$1;),(a:$7;b:$3;c:$0;),(a:$DA;b:$5;c:$1;),(a:$7;b:$3;c:$0;),(a:$99;b:$10;c:$1;),(a:$BA;b:$10;c:$1;),
      (a:$9B;b:$10;c:$1;),(a:$BA;b:$10;c:$1;),(a:$A5;b:$10;c:$1;),(a:$BA;b:$10;c:$1;),(a:$31;b:$11;c:$1;),(a:$27;b:$11;c:$1;),(a:$32;b:$11;c:$1;),(a:$27;b:$11;c:$1;),(a:$47;b:$13;c:$1;),(a:$3E;b:$13;c:$1;),(a:$47;b:$13;c:$1;),(a:$57;b:$13;c:$1;),(a:$82;b:$13;c:$1;),(a:$C9;b:$13;c:$1;),(a:$84;b:$13;c:$1;),(a:$BB;b:$13;c:$1;),
      (a:$8B;b:$13;c:$1;),(a:$C2;b:$13;c:$1;),(a:$90;b:$13;c:$1;),(a:$C9;b:$13;c:$1;),(a:$C2;b:$13;c:$1;),(a:$C2;b:$13;c:$1;),(a:$C2;b:$13;c:$1;),(a:$B8;b:$13;c:$1;),(a:$C2;b:$13;c:$1;),(a:$C9;b:$13;c:$1;),(a:$B9;b:$14;c:$1;),(a:$BA;b:$14;c:$1;),(a:$B9;b:$14;c:$1;),(a:$B0;b:$14;c:$1;),(a:$B9;b:$14;c:$1;),(a:$BD;b:$14;c:$1;),
      (a:$B8;b:$15;c:$1;),(a:$AF;b:$15;c:$1;),(a:$B9;b:$15;c:$1;),(a:$AF;b:$15;c:$1;),(a:$35;b:$19;c:$1;),(a:$30;b:$19;c:$1;),(a:$1E;b:$61;c:$1;),(a:$1E;b:$61;c:$1;),(a:$1E;b:$61;c:$1;),(a:$29;b:$61;c:$1;),(a:$1E;b:$61;c:$1;),(a:$1F;b:$61;c:$1;),(a:$29;b:$61;c:$1;),(a:$1F;b:$61;c:$1;),(a:$1E;b:$61;c:$1;),(a:$20;b:$61;c:$1;),
      (a:$21;b:$61;c:$1;),(a:$1F;b:$61;c:$1;),(a:$22;b:$61;c:$1;),(a:$1F;b:$61;c:$1;),(a:$21;b:$61;c:$1;),(a:$20;b:$61;c:$1;),(a:$67;b:$6D;c:$1;),(a:$67;b:$6D;c:$1;),(a:$63;b:$6D;c:$1;),(a:$67;b:$6D;c:$1;),(a:$69;b:$6D;c:$1;),(a:$67;b:$6D;c:$1;),(a:$57;b:$D1;c:$1;),(a:$65;b:$D1;c:$1;),(a:$58;b:$D1;c:$1;),(a:$65;b:$D1;c:$1;),
      (a:$5F;b:$D1;c:$1;),(a:$6E;b:$D1;c:$1;),(a:$5F;b:$D1;c:$1;),(a:$6F;b:$D1;c:$1;),(a:$5F;b:$D1;c:$1;),(a:$70;b:$D1;c:$1;),(a:$5F;b:$D1;c:$1;),(a:$71;b:$D1;c:$1;),(a:$5F;b:$D1;c:$1;),(a:$72;b:$D1;c:$1;),(a:$B9;b:$D1;c:$1;),(a:$65;b:$D1;c:$1;),(a:$BA;b:$D1;c:$1;),(a:$65;b:$D1;c:$1;),(a:$BB;b:$D1;c:$1;),(a:$6E;b:$D1;c:$1;),
      (a:$BC;b:$D1;c:$1;),(a:$6E;b:$D1;c:$1;),(a:$BB;b:$D1;c:$1;),(a:$6F;b:$D1;c:$1;),(a:$BC;b:$D1;c:$1;),(a:$6F;b:$D1;c:$1;),(a:$3D;b:$4E;c:$0;),(a:$38;b:$4E;c:$0;),(a:$41;b:$4E;c:$0;),(a:$22;b:$1;c:$2;),(a:$60;b:$4F;c:$0;),(a:$BB;b:$4F;c:$0;),(a:$2;b:$50;c:$0;),(a:$7A;b:$50;c:$0;),(a:$99;b:$50;c:$0;),(a:$CF;b:$50;c:$0;),
      (a:$9E;b:$34;c:$0;),(a:$3A;b:$6;c:$2;),(a:$54;b:$51;c:$0;),(a:$64;b:$51;c:$0;),(a:$77;b:$51;c:$0;),(a:$1C;b:$5;c:$2;),(a:$B9;b:$34;c:$0;),(a:$67;b:$51;c:$0;),(a:$8D;b:$51;c:$0;),(a:$4B;b:$5;c:$2;),(a:$97;b:$51;c:$0;),(a:$A4;b:$51;c:$0;),(a:$CC;b:$4E;c:$0;),(a:$AC;b:$51;c:$0;),(a:$DF;b:$91;c:$2;),(a:$F5;b:$51;c:$0;),
      (a:$3;b:$52;c:$0;),(a:$DF;b:$34;c:$0;),(a:$3B;b:$52;c:$0;),(a:$46;b:$52;c:$0;),(a:$72;b:$52;c:$0;),(a:$77;b:$52;c:$0;),(a:$15;b:$35;c:$0;),(a:$5;b:$53;c:$0;),(a:$6;b:$53;c:$0;),(a:$49;b:$53;c:$0;),(a:$5A;b:$53;c:$0;),(a:$73;b:$53;c:$0;),(a:$7D;b:$53;c:$0;),(a:$7F;b:$53;c:$0;),(a:$2C;b:$A;c:$2;),(a:$70;b:$70;c:$0;),
      (a:$CA;b:$53;c:$0;),(a:$DF;b:$53;c:$0;),(a:$63;b:$B;c:$2;),(a:$EB;b:$53;c:$0;),(a:$F1;b:$53;c:$0;),(a:$6;b:$54;c:$0;),(a:$9E;b:$54;c:$0;),(a:$38;b:$54;c:$0;),(a:$48;b:$54;c:$0;),(a:$68;b:$54;c:$0;),(a:$A2;b:$54;c:$0;),(a:$F6;b:$54;c:$0;),(a:$10;b:$55;c:$0;),(a:$53;b:$55;c:$0;),(a:$63;b:$55;c:$0;),(a:$84;b:$55;c:$0;),
      (a:$AB;b:$55;c:$0;),(a:$B3;b:$55;c:$0;),(a:$C2;b:$55;c:$0;),(a:$16;b:$57;c:$0;),(a:$17;b:$57;c:$0;),(a:$51;b:$56;c:$0;),(a:$74;b:$56;c:$0;),(a:$EE;b:$58;c:$0;),(a:$CE;b:$57;c:$0;),(a:$F4;b:$57;c:$0;),(a:$D;b:$58;c:$0;),(a:$8B;b:$57;c:$0;),(a:$32;b:$58;c:$0;),(a:$31;b:$58;c:$0;),(a:$AC;b:$58;c:$0;),(a:$E4;b:$14;c:$2;),
      (a:$F2;b:$58;c:$0;),(a:$F7;b:$58;c:$0;),(a:$6;b:$59;c:$0;),(a:$1A;b:$59;c:$0;),(a:$22;b:$59;c:$0;),(a:$62;b:$59;c:$0;),(a:$A8;b:$16;c:$2;),(a:$EA;b:$16;c:$2;),(a:$EC;b:$59;c:$0;),(a:$1B;b:$5A;c:$0;),(a:$27;b:$5A;c:$0;),(a:$D8;b:$59;c:$0;),(a:$66;b:$5A;c:$0;),(a:$EE;b:$36;c:$0;),(a:$FC;b:$36;c:$0;),(a:$8;b:$5B;c:$0;),
      (a:$3E;b:$5B;c:$0;),(a:$C8;b:$19;c:$2;),(a:$C3;b:$5B;c:$0;),(a:$D8;b:$5B;c:$0;),(a:$F3;b:$5B;c:$0;),(a:$18;b:$1B;c:$2;),(a:$FF;b:$5B;c:$0;),(a:$6;b:$5C;c:$0;),(a:$53;b:$5F;c:$0;),(a:$22;b:$5C;c:$0;),(a:$81;b:$37;c:$0;),(a:$60;b:$5C;c:$0;),(a:$C0;b:$5C;c:$0;),(a:$8D;b:$5C;c:$0;),(a:$E4;b:$1D;c:$2;),(a:$43;b:$5D;c:$0;),
      (a:$E6;b:$1D;c:$2;),(a:$6E;b:$5D;c:$0;),(a:$6B;b:$5D;c:$0;),(a:$7C;b:$5D;c:$0;),(a:$E1;b:$5D;c:$0;),(a:$E2;b:$5D;c:$0;),(a:$2F;b:$38;c:$0;),(a:$FD;b:$5D;c:$0;),(a:$28;b:$5E;c:$0;),(a:$3D;b:$5E;c:$0;),(a:$69;b:$5E;c:$0;),(a:$62;b:$38;c:$0;),(a:$83;b:$21;c:$2;),(a:$7C;b:$38;c:$0;),(a:$B0;b:$5E;c:$0;),(a:$B3;b:$5E;c:$0;),
      (a:$B6;b:$5E;c:$0;),(a:$92;b:$A3;c:$2;),(a:$FE;b:$5E;c:$0;),(a:$31;b:$23;c:$2;),(a:$1;b:$82;c:$0;),(a:$22;b:$5F;c:$0;),(a:$C7;b:$38;c:$0;),(a:$B8;b:$32;c:$2;),(a:$DA;b:$61;c:$2;),(a:$62;b:$5F;c:$0;),(a:$6B;b:$5F;c:$0;),(a:$E3;b:$38;c:$0;),(a:$9A;b:$5F;c:$0;),(a:$CD;b:$5F;c:$0;),(a:$D7;b:$5F;c:$0;),(a:$F9;b:$5F;c:$0;),
      (a:$81;b:$60;c:$0;),(a:$3A;b:$39;c:$0;),(a:$1C;b:$39;c:$0;),(a:$D4;b:$26;c:$2;),(a:$C7;b:$60;c:$0;),(a:$48;b:$61;c:$0;),(a:$4C;b:$61;c:$0;),(a:$7A;b:$61;c:$0;),(a:$B2;b:$61;c:$0;),(a:$A4;b:$61;c:$0;),(a:$AF;b:$61;c:$0;),(a:$DE;b:$61;c:$0;),(a:$10;b:$62;c:$0;),(a:$1B;b:$62;c:$0;),(a:$5D;b:$62;c:$0;),(a:$B1;b:$62;c:$0;),
      (a:$D4;b:$62;c:$0;),(a:$50;b:$63;c:$0;),(a:$C;b:$2B;c:$2;),(a:$3D;b:$63;c:$0;),(a:$FC;b:$62;c:$0;),(a:$68;b:$63;c:$0;),(a:$83;b:$63;c:$0;),(a:$E4;b:$63;c:$0;),(a:$F1;b:$2B;c:$2;),(a:$22;b:$64;c:$0;),(a:$C5;b:$63;c:$0;),(a:$A9;b:$63;c:$0;),(a:$2E;b:$3A;c:$0;),(a:$69;b:$64;c:$0;),(a:$7E;b:$64;c:$0;),(a:$9D;b:$64;c:$0;),
      (a:$77;b:$64;c:$0;),(a:$6C;b:$3A;c:$0;),(a:$6C;b:$65;c:$0;),(a:$A;b:$30;c:$2;),(a:$E3;b:$65;c:$0;),(a:$F8;b:$66;c:$0;),(a:$49;b:$66;c:$0;),(a:$19;b:$3B;c:$0;),(a:$8;b:$3B;c:$0;),(a:$E4;b:$3A;c:$0;),(a:$92;b:$51;c:$0;),(a:$95;b:$51;c:$0;),(a:$0;b:$67;c:$0;),(a:$9C;b:$66;c:$0;),(a:$AD;b:$80;c:$0;),(a:$D9;b:$43;c:$0;),
      (a:$21;b:$67;c:$0;),(a:$5E;b:$67;c:$0;),(a:$53;b:$67;c:$0;),(a:$C3;b:$33;c:$2;),(a:$49;b:$3B;c:$0;),(a:$FA;b:$67;c:$0;),(a:$85;b:$67;c:$0;),(a:$52;b:$68;c:$0;),(a:$6D;b:$34;c:$2;),(a:$8E;b:$68;c:$0;),(a:$1F;b:$68;c:$0;),(a:$14;b:$69;c:$0;),(a:$42;b:$69;c:$0;),(a:$A3;b:$69;c:$0;),(a:$EA;b:$69;c:$0;),(a:$A8;b:$6A;c:$0;),
      (a:$A3;b:$36;c:$2;),(a:$DB;b:$6A;c:$0;),(a:$18;b:$3C;c:$0;),(a:$21;b:$6B;c:$0;),(a:$A7;b:$38;c:$2;),(a:$54;b:$6B;c:$0;),(a:$4E;b:$3C;c:$0;),(a:$72;b:$6B;c:$0;),(a:$9F;b:$6B;c:$0;),(a:$BB;b:$6B;c:$0;),(a:$8D;b:$3A;c:$2;),(a:$B;b:$1D;c:$2;),(a:$FA;b:$3A;c:$2;),(a:$4E;b:$6C;c:$0;),(a:$BC;b:$3C;c:$2;),(a:$BF;b:$6C;c:$0;),
      (a:$CD;b:$6C;c:$0;),(a:$67;b:$6C;c:$0;),(a:$16;b:$6D;c:$0;),(a:$3E;b:$6D;c:$0;),(a:$69;b:$6D;c:$0;),(a:$78;b:$6D;c:$0;),(a:$85;b:$6D;c:$0;),(a:$1E;b:$3D;c:$2;),(a:$34;b:$6D;c:$0;),(a:$2F;b:$6E;c:$0;),(a:$6E;b:$6E;c:$0;),(a:$33;b:$3D;c:$0;),(a:$C7;b:$6E;c:$0;),(a:$D1;b:$3E;c:$2;),(a:$F9;b:$6D;c:$0;),(a:$6E;b:$6F;c:$0;),
      (a:$5E;b:$3F;c:$2;),(a:$8E;b:$3F;c:$2;),(a:$C6;b:$6F;c:$0;),(a:$39;b:$70;c:$0;),(a:$1B;b:$70;c:$0;),(a:$96;b:$3D;c:$0;),(a:$4A;b:$70;c:$0;),(a:$7D;b:$70;c:$0;),(a:$77;b:$70;c:$0;),(a:$AD;b:$70;c:$0;),(a:$25;b:$5;c:$2;),(a:$45;b:$71;c:$0;),(a:$63;b:$42;c:$2;),(a:$9C;b:$71;c:$0;),(a:$AB;b:$43;c:$2;),(a:$28;b:$72;c:$0;),
      (a:$50;b:$72;c:$0;),(a:$8;b:$46;c:$2;),(a:$80;b:$72;c:$0;),(a:$95;b:$72;c:$0;),(a:$35;b:$47;c:$2;),(a:$14;b:$48;c:$2;),(a:$7A;b:$73;c:$0;),(a:$8B;b:$73;c:$0;),(a:$AC;b:$3E;c:$0;),(a:$A5;b:$73;c:$0;),(a:$B8;b:$3E;c:$0;),(a:$47;b:$74;c:$0;),(a:$5C;b:$74;c:$0;),(a:$85;b:$74;c:$0;),(a:$CA;b:$74;c:$0;),(a:$1B;b:$3F;c:$0;),
      (a:$24;b:$75;c:$0;),(a:$36;b:$4C;c:$2;),(a:$3E;b:$75;c:$0;),(a:$92;b:$4C;c:$2;),(a:$9F;b:$21;c:$2;),(a:$10;b:$76;c:$0;),(a:$A1;b:$4F;c:$2;),(a:$B8;b:$4F;c:$2;),(a:$44;b:$50;c:$2;),(a:$FC;b:$3F;c:$0;),(a:$8;b:$40;c:$0;),(a:$F3;b:$50;c:$2;),(a:$F2;b:$50;c:$2;),(a:$19;b:$51;c:$2;),(a:$33;b:$51;c:$2;),(a:$1E;b:$77;c:$0;),
      (a:$1F;b:$77;c:$0;),(a:$8B;b:$77;c:$0;),(a:$46;b:$40;c:$0;),(a:$96;b:$40;c:$0;),(a:$1D;b:$54;c:$2;),(a:$4E;b:$78;c:$0;),(a:$E3;b:$40;c:$0;),(a:$26;b:$56;c:$2;),(a:$9A;b:$56;c:$2;),(a:$C5;b:$56;c:$2;),(a:$EB;b:$79;c:$0;),(a:$2F;b:$41;c:$0;),(a:$4A;b:$7A;c:$0;),(a:$4F;b:$7A;c:$0;),(a:$7C;b:$59;c:$2;),(a:$A7;b:$5A;c:$2;),
      (a:$EE;b:$7A;c:$0;),(a:$2;b:$42;c:$0;),(a:$AB;b:$5B;c:$2;),(a:$C6;b:$7B;c:$0;),(a:$C9;b:$7B;c:$0;),(a:$27;b:$42;c:$0;),(a:$80;b:$5C;c:$2;),(a:$D2;b:$7C;c:$0;),(a:$A0;b:$42;c:$0;),(a:$E8;b:$7C;c:$0;),(a:$E3;b:$7C;c:$0;),(a:$0;b:$7D;c:$0;),(a:$86;b:$5F;c:$2;),(a:$63;b:$7D;c:$0;),(a:$1;b:$43;c:$0;),(a:$C7;b:$7D;c:$0;),
      (a:$2;b:$7E;c:$0;),(a:$45;b:$7E;c:$0;),(a:$34;b:$43;c:$0;),(a:$28;b:$62;c:$2;),(a:$47;b:$62;c:$2;),(a:$59;b:$43;c:$0;),(a:$D9;b:$62;c:$2;),(a:$7A;b:$7F;c:$0;),(a:$3E;b:$63;c:$2;),(a:$95;b:$7F;c:$0;),(a:$FA;b:$7F;c:$0;),(a:$DA;b:$64;c:$2;),(a:$23;b:$65;c:$2;),(a:$60;b:$80;c:$0;),(a:$A8;b:$65;c:$2;),(a:$70;b:$80;c:$0;),
      (a:$5F;b:$33;c:$2;),(a:$D5;b:$43;c:$0;),(a:$B2;b:$80;c:$0;),(a:$3;b:$81;c:$0;),(a:$B;b:$44;c:$0;),(a:$3E;b:$81;c:$0;),(a:$B5;b:$5A;c:$0;),(a:$A7;b:$67;c:$2;),(a:$B5;b:$67;c:$2;),(a:$93;b:$33;c:$2;),(a:$9C;b:$33;c:$2;),(a:$4;b:$82;c:$0;),(a:$9E;b:$8F;c:$0;),(a:$6B;b:$44;c:$0;),(a:$91;b:$82;c:$0;),(a:$8B;b:$82;c:$0;),
      (a:$9D;b:$82;c:$0;),(a:$B3;b:$52;c:$0;),(a:$B1;b:$82;c:$0;),(a:$B3;b:$82;c:$0;),(a:$BD;b:$82;c:$0;),(a:$E6;b:$82;c:$0;),(a:$3C;b:$6B;c:$2;),(a:$1D;b:$83;c:$0;),(a:$63;b:$83;c:$0;),(a:$AD;b:$83;c:$0;),(a:$23;b:$83;c:$0;),(a:$BD;b:$83;c:$0;),(a:$E7;b:$83;c:$0;),(a:$53;b:$83;c:$0;),(a:$CA;b:$83;c:$0;),(a:$CC;b:$83;c:$0;),
      (a:$DC;b:$83;c:$0;),(a:$36;b:$6C;c:$2;),(a:$6B;b:$6D;c:$2;),(a:$D5;b:$6C;c:$2;),(a:$2B;b:$45;c:$0;),(a:$F1;b:$84;c:$0;),(a:$F3;b:$84;c:$0;),(a:$16;b:$85;c:$0;),(a:$CA;b:$73;c:$2;),(a:$64;b:$85;c:$0;),(a:$2C;b:$6F;c:$2;),(a:$5D;b:$45;c:$0;),(a:$61;b:$45;c:$0;),(a:$B1;b:$6F;c:$2;),(a:$D2;b:$70;c:$2;),(a:$6B;b:$45;c:$0;),
      (a:$50;b:$86;c:$0;),(a:$67;b:$86;c:$0;),(a:$69;b:$86;c:$0;),(a:$A9;b:$86;c:$0;),(a:$88;b:$86;c:$0;),(a:$E;b:$87;c:$0;),(a:$E2;b:$86;c:$0;),(a:$28;b:$87;c:$0;),(a:$6B;b:$87;c:$0;),(a:$86;b:$87;c:$0;),(a:$D7;b:$45;c:$0;),(a:$E1;b:$87;c:$0;),(a:$1;b:$88;c:$0;),(a:$F9;b:$45;c:$0;),(a:$60;b:$88;c:$0;),(a:$63;b:$88;c:$0;),
      (a:$67;b:$76;c:$2;),(a:$D7;b:$88;c:$0;),(a:$DE;b:$88;c:$0;),(a:$35;b:$46;c:$0;),(a:$FA;b:$88;c:$0;),(a:$BB;b:$34;c:$0;),(a:$AE;b:$78;c:$2;),(a:$66;b:$79;c:$2;),(a:$BE;b:$46;c:$0;),(a:$C7;b:$46;c:$0;),(a:$A0;b:$8A;c:$0;),(a:$55;b:$8C;c:$0;),(a:$A8;b:$7C;c:$2;),(a:$AB;b:$8C;c:$0;),(a:$C1;b:$8C;c:$0;),(a:$1B;b:$8D;c:$0;),
      (a:$77;b:$8D;c:$0;),(a:$2F;b:$7F;c:$2;),(a:$4;b:$8;c:$2;),(a:$CB;b:$8D;c:$0;),(a:$BC;b:$8D;c:$0;),(a:$F0;b:$8D;c:$0;),(a:$DE;b:$8;c:$2;),(a:$D4;b:$8E;c:$0;),(a:$D2;b:$85;c:$2;),(a:$ED;b:$85;c:$2;),(a:$94;b:$90;c:$0;),(a:$F1;b:$90;c:$0;),(a:$11;b:$91;c:$0;),(a:$2E;b:$87;c:$2;),(a:$1B;b:$91;c:$0;),(a:$38;b:$92;c:$0;),
      (a:$D7;b:$92;c:$0;),(a:$D8;b:$92;c:$0;),(a:$7C;b:$92;c:$0;),(a:$F9;b:$93;c:$0;),(a:$15;b:$94;c:$0;),(a:$FA;b:$8B;c:$2;),(a:$8B;b:$95;c:$0;),(a:$95;b:$49;c:$0;),(a:$B7;b:$95;c:$0;),(a:$77;b:$8D;c:$2;),(a:$E6;b:$49;c:$0;),(a:$C3;b:$96;c:$0;),(a:$B2;b:$5D;c:$0;),(a:$23;b:$97;c:$0;),(a:$45;b:$91;c:$2;),(a:$1A;b:$92;c:$2;),
      (a:$6E;b:$4A;c:$0;),(a:$76;b:$4A;c:$0;),(a:$E0;b:$97;c:$0;),(a:$A;b:$94;c:$2;),(a:$B2;b:$4A;c:$0;),(a:$96;b:$94;c:$2;),(a:$29;b:$98;c:$0;),(a:$B6;b:$95;c:$2;),(a:$E2;b:$98;c:$0;),(a:$33;b:$4B;c:$0;),(a:$29;b:$99;c:$0;),(a:$A7;b:$99;c:$0;),(a:$C2;b:$99;c:$0;),(a:$FE;b:$99;c:$0;),(a:$CE;b:$4B;c:$0;),(a:$30;b:$9B;c:$2;),
      (a:$40;b:$9C;c:$0;),(a:$FD;b:$9C;c:$0;),(a:$CE;b:$4C;c:$0;),(a:$ED;b:$4C;c:$0;),(a:$67;b:$9D;c:$0;),(a:$CE;b:$A0;c:$2;),(a:$F8;b:$4C;c:$0;),(a:$5;b:$A1;c:$2;),(a:$E;b:$A2;c:$2;),(a:$91;b:$A2;c:$2;),(a:$BB;b:$9E;c:$0;),(a:$56;b:$4D;c:$0;),(a:$F9;b:$9E;c:$0;),(a:$FE;b:$9E;c:$0;),(a:$5;b:$9F;c:$0;),(a:$F;b:$9F;c:$0;),
      (a:$16;b:$9F;c:$0;),(a:$3B;b:$9F;c:$0;),(a:$0;b:$A6;c:$2;)
    ); // CodePoints END
  );

procedure FromUCS4(const AValue : UCS4Char; out AHighS, ALowS : UnicodeChar);
begin
  AHighS := UnicodeChar((AValue - $10000) shr 10 + $d800);
  ALowS := UnicodeChar((AValue - $10000) and $3ff + $dc00);
end;

function ToUCS4(const AHighS, ALowS : UnicodeChar) : UCS4Char;inline;
begin
  Result := (UCS4Char(Word(AHighS)) - HIGH_SURROGATE_BEGIN) shl 10 +
            (UCS4Char(Word(ALowS)) - LOW_SURROGATE_BEGIN) + UCS4_HALF_BASE;
end;

function UnicodeIsSurrogatePair(
  const AHighSurrogate,
        ALowSurrogate   : UnicodeChar
) : Boolean;
begin
  Result :=
    ( (Word(AHighSurrogate) >= HIGH_SURROGATE_BEGIN) and
      (Word(AHighSurrogate) <= HIGH_SURROGATE_END)
    ) and
    ( (Word(ALowSurrogate) >= LOW_SURROGATE_BEGIN) and
      (Word(ALowSurrogate) <= LOW_SURROGATE_END)
    )
end;

function UnicodeIsHighSurrogate(const AValue : UnicodeChar) : Boolean;
begin
  Result := (Word(AValue) >= HIGH_SURROGATE_BEGIN) and
            (Word(AValue) <= HIGH_SURROGATE_END);
end;

function UnicodeIsLowSurrogate(const AValue : UnicodeChar) : Boolean;
begin
  Result := (Word(AValue) >= LOW_SURROGATE_BEGIN) and
            (Word(AValue) <= LOW_SURROGATE_END);
end;

function GetProps(const ACodePoint : Word) : PUC_Prop;overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
begin
  Result:=
    @UC_PROP_ARRAY[
       UC_TABLE_3[
         UC_TABLE_2[UC_TABLE_1[hi(ACodePoint)]]
           [lo(ACodePoint) shr 4]
       ][lo(ACodePoint) and $F]
     ];    {
    @UC_PROP_ARRAY[
       UC_TABLE_2[
         (UC_TABLE_1[WordRec(ACodePoint).Hi] * 256) +
         WordRec(ACodePoint).Lo
       ]
     ];}
end;

function GetProps(const AHighS, ALowS : UnicodeChar): PUC_Prop;overload;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
begin
  Result:=
    @UC_PROP_ARRAY[
       UCO_TABLE_3[
         UCO_TABLE_2[UCO_TABLE_1[Word(AHighS)-HIGH_SURROGATE_BEGIN]]
           [(Word(ALowS) - LOW_SURROGATE_BEGIN) div 32]
       ][(Word(ALowS) - LOW_SURROGATE_BEGIN) mod 32]
     ];    {
  Result:=
    @UC_PROP_ARRAY[
       UCO_TABLE_2[
         (UCO_TABLE_1[Word(AHighS)-HIGH_SURROGATE_BEGIN] * HIGH_SURROGATE_COUNT) +
         Word(ALowS) - LOW_SURROGATE_BEGIN
       ]
     ]; }
end;

function GetProps(const ACodePoint : Cardinal) : PUC_Prop;inline;
var
  l, h : UnicodeChar;
begin
  if (ACodePoint <= High(Word)) then
    exit(GetProps(Word(ACodePoint)));
  FromUCS4(ACodePoint,h,l);
  Result := GetProps(h,l);
end;

function UnicodeToUpper(
  const AString                : UnicodeString;
  const AIgnoreInvalidSequence : Boolean;
  out   AResultString          : UnicodeString
) : Integer;
var
  i, c : SizeInt;
  pp, pr : PUnicodeChar;
  pu : PUC_Prop;
  locIsSurrogate : Boolean;
  r : UnicodeString;
begin
  c := Length(AString);
  SetLength(r,2*c);
  if (c > 0) then begin
    pp := @AString[1];
    pr := @r[1];
    i := 1;
    while (i <= c) do begin
      pu := GetProps(Word(pp^));
      locIsSurrogate := (pu^.Category = UGC_Surrogate);
      if locIsSurrogate then begin
        if (i = c) or not(UnicodeIsSurrogatePair(pp[0],pp[1])) then begin
          if AIgnoreInvalidSequence then begin
            pr^ := pp^;
            Inc(pp);
            Inc(pr);
            Inc(i);
            Continue;
          end;
          exit(ERROR_INVALID_CODEPOINT_SEQUENCE);
        end;
        pu := GetProps(pp^,AString[i+1]);
      end;
      if (pu^.SimpleUpperCase = 0) then begin
        pr^ := pp^;
        if locIsSurrogate then begin
          Inc(pp);
          Inc(pr);
          Inc(i);
          pr^ := pp^;
        end;
      end else begin
        if (pu^.SimpleUpperCase <= $FFFF) then begin
          pr^ := UnicodeChar(Word(pu^.SimpleUpperCase));
        end else begin
          FromUCS4(UCS4Char(Cardinal(pu^.SimpleUpperCase)),pr^,PUnicodeChar(PtrUInt(pr)+SizeOf(UnicodeChar))^);
          Inc(pr);
        end;
        if locIsSurrogate then begin
          Inc(pp);
          Inc(i);
        end;
      end;
      Inc(pp);
      Inc(pr);
      Inc(i);
    end;
    Dec(pp);
    i := ((PtrUInt(pr) - PtrUInt(@r[1])) div SizeOf(UnicodeChar));
    SetLength(r,i);
    AResultString := r;
  end;
  Result := 0;
end;

function UnicodeToLower(
  const AString                : UnicodeString;
  const AIgnoreInvalidSequence : Boolean;
  out   AResultString          : UnicodeString
) : Integer;
var
  i, c : SizeInt;
  pp, pr : PUnicodeChar;
  pu : PUC_Prop;
  locIsSurrogate : Boolean;
  r : UnicodeString;
begin
  c := Length(AString);
  SetLength(r,2*c);
  if (c > 0) then begin
    pp := @AString[1];
    pr := @r[1];
    i := 1;
    while (i <= c) do begin
      pu := GetProps(Word(pp^));
      locIsSurrogate := (pu^.Category = UGC_Surrogate);
      if locIsSurrogate then begin
        if (i = c) or not(UnicodeIsSurrogatePair(pp[0],pp[1])) then begin
          if AIgnoreInvalidSequence then begin
            pr^ := pp^;
            Inc(pp);
            Inc(pr);
            Inc(i);
            Continue;
          end;
          exit(ERROR_INVALID_CODEPOINT_SEQUENCE);
        end;
        pu := GetProps(pp^,AString[i+1]);
      end;
      if (pu^.SimpleLowerCase = 0) then begin
        pr^ := pp^;
        if locIsSurrogate then begin
          Inc(pp);
          Inc(pr);
          Inc(i);
          pr^ := pp^;
        end;
      end else begin
        if (pu^.SimpleLowerCase <= $FFFF) then begin
          pr^ := UnicodeChar(Word(pu^.SimpleLowerCase));
        end else begin
          FromUCS4(UCS4Char(Cardinal(pu^.SimpleLowerCase)),pr^,PUnicodeChar(PtrUInt(pr)+SizeOf(UnicodeChar))^);
          Inc(pr);
        end;
        if locIsSurrogate then begin
          Inc(pp);
          Inc(i);
        end;
      end;
      Inc(pp);
      Inc(pr);
      Inc(i);
    end;
    Dec(pp);
    i := ((PtrUInt(pr) - PtrUInt(@r[1])) div SizeOf(UnicodeChar));
    SetLength(r,i);
    AResultString := r;
  end;
  Result := 0;
end;

//----------------------------------------------------------------------
function DecomposeHangul(const AChar : Cardinal; ABuffer : PCardinal) : Integer;
const
  SBase  = $AC00;
  LBase  = $1100;
  VBase  = $1161;
  TBase  = $11A7;
  LCount = 19;
  VCount = 21;
  TCount = 28;
  NCount = VCount * TCount;   // 588
  SCount = LCount * NCount;   // 11172
var
  SIndex, L, V, T : Integer;
begin
  SIndex := AChar - SBase;
  if (SIndex < 0) or (SIndex >= SCount) then begin
    ABuffer^ := AChar;
    exit(1);
  end;
  L := LBase + SIndex div NCount;
  V := VBase + (SIndex mod NCount) div TCount;
  T := TBase + SIndex mod TCount;
  ABuffer[0] := L;
  ABuffer[1] := V;
  Result := 2;
  if (T <> TBase) then begin
    ABuffer[2] := T;
    Inc(Result);
  end;
end;

function Decompose(const ADecomposeIndex : Integer; ABuffer : PUnicodeChar) : Integer;
var
  locStack : array[0..23] of Cardinal;
  locStackIdx : Integer;
  ResultBuffer : array[0..23] of Cardinal;
  ResultIdx : Integer;

  procedure AddCompositionToStack(const AIndex : Integer);
  var
    pdecIdx : ^TDecompositionIndexRec;
    k, kc : Integer;
    pu : ^UInt24;
  begin
    pdecIdx := @(UC_DEC_BOOK_DATA.Index[AIndex]);
    pu := @(UC_DEC_BOOK_DATA.CodePoints[pdecIdx^.S]);
    kc := pdecIdx^.L;
    Inc(pu,kc);
    for k := 1 to kc do begin
      Dec(pu);
      locStack[locStackIdx + k] := pu^;
    end;
    locStackIdx := locStackIdx + kc;
  end;

  procedure AddResult(const AChar : Cardinal);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Inc(ResultIdx);
    ResultBuffer[ResultIdx] := AChar;
  end;

  function PopStack() : Cardinal;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := locStack[locStackIdx];
    Dec(locStackIdx);
  end;

var
  cu : Cardinal;
  decIdx : SmallInt;
  locIsWord : Boolean;
  i : Integer;
  p : PUnicodeChar;
begin
  ResultIdx := -1;
  locStackIdx := -1;
  AddCompositionToStack(ADecomposeIndex);
  while (locStackIdx >= 0) do begin
    cu := PopStack();
    locIsWord := (cu <= MAX_WORD);
    if locIsWord then
      decIdx := GetProps(Word(cu))^.DecompositionID
    else
      decIdx := GetProps(cu)^.DecompositionID;
    if (decIdx = -1) then
      AddResult(cu)
    else
      AddCompositionToStack(decIdx);
  end;
  p := ABuffer;
  Result := 0;
  for i := 0 to ResultIdx do begin
    cu := ResultBuffer[i];
    if (cu <= MAX_WORD) then begin
      p[0] := UnicodeChar(Word(cu));
      Inc(p);
    end else begin
      FromUCS4(cu,p[0],p[1]);
      Inc(p,2);
      Inc(Result);
    end;
  end;
  Result := Result + ResultIdx + 1;
end;

procedure CanonicalOrder(var AString : UnicodeString);
begin
  CanonicalOrder(@AString[1],Length(AString));
end;

procedure CanonicalOrder(AStr : PUnicodeChar; const ALength : SizeInt);
var
  i, c : SizeInt;
  p, q : PUnicodeChar;
  locIsSurrogateP, locIsSurrogateQ : Boolean;

  procedure Swap();
  var
    t, t1 : UnicodeChar;
  begin
    if not locIsSurrogateP then begin
      if not locIsSurrogateQ then begin
        t := p^;
        p^ := q^;
        q^ := t;
        exit;
      end;
      t := p^;
      p[0] := q[0];
      p[1] := q[1];
      q[1] := t;
      exit;
    end;
    if not locIsSurrogateQ then begin
      t := q[0];
      p[2] := p[1];
      p[1] := p[0];
      p[0] := t;
      exit;
    end;
    t := p[0];
    t1 := p[1];
    p[0] := q[0];
    p[1] := q[1];
    q[0] := t;
    q[1] := t1;
  end;

var
  pu : PUC_Prop;
  cccp, cccq : Byte;
begin
  c := ALength;
  if (c < 2) then
    exit;
  p := AStr;
  i := 1;
  while (i < c) do begin
    pu := GetProps(Word(p^));
    locIsSurrogateP := (pu^.Category = UGC_Surrogate);
    if locIsSurrogateP then begin
      if (i = (c - 1)) then
        Break;
      if not UnicodeIsSurrogatePair(p[0],p[1]) then begin
        Inc(p);
        Inc(i);
        Continue;
      end;
      pu := GetProps(p[0],p[1]);
    end;
    if (pu^.C3 > 0) then begin
      cccp := pu^.C3;
      if locIsSurrogateP then
        q := p + 2
      else
        q := p + 1;
      pu := GetProps(Word(q^));
      locIsSurrogateQ := (pu^.Category = UGC_Surrogate);
      if locIsSurrogateQ then begin
        if (i = c) then
          Break;
        if not UnicodeIsSurrogatePair(q[0],q[1]) then begin
          Inc(p);
          Inc(i);
          Continue;
        end;
        pu := GetProps(q[0],q[1]);
      end;
      cccq := pu^.C3;
      if (cccq > 0) and (cccp > cccq) then begin
        Swap();
        if (i > 1) then begin
          Dec(p);
          Dec(i);
          pu := GetProps(Word(p^));
          if (pu^.Category = UGC_Surrogate) then begin
            if (i > 1) then begin
              Dec(p);
              Dec(i);
            end;
          end;
          Continue;
        end;
      end;
    end;
    if locIsSurrogateP then begin
      Inc(p);
      Inc(i);
    end;
    Inc(p);
    Inc(i);
  end;
end;

//Canonical Decomposition
function NormalizeNFD(const AString : UnicodeString) : UnicodeString;
begin
  Result := NormalizeNFD(@AString[1],Length(AString));
end;

function NormalizeNFD(const AStr : PUnicodeChar; ALength : SizeInt) : UnicodeString;
const MAX_EXPAND = 3;
var
  i, c, kc, k : SizeInt;
  pp, pr : PUnicodeChar;
  pu : PUC_Prop;
  locIsSurrogate : Boolean;
  cpArray : array[0..7] of Cardinal;
  cp : Cardinal;
begin
  c := ALength;
  SetLength(Result,(MAX_EXPAND*c));
  if (c > 0) then begin
    pp := AStr;
    pr := @Result[1];
    i := 1;
    while (i <= c) do begin
      pu := GetProps(Word(pp^));
      locIsSurrogate := (pu^.Category = UGC_Surrogate);
      if locIsSurrogate then begin
        if (i = c) then
          Break;
        if not UnicodeIsSurrogatePair(pp[0],pp[1]) then begin
          pr^ := pp^;
          Inc(pp);
          Inc(pr);
          Inc(i);
          Continue;
        end;
        pu := GetProps(pp[0],pp[1]);
      end;
      if pu^.HangulSyllable then begin
        if locIsSurrogate then begin
          cp := ToUCS4(pp[0],pp[1]);
          Inc(pp);
          Inc(i);
        end else begin
          cp := Word(pp^);
        end;
        kc := DecomposeHangul(cp,@cpArray[0]);
        for k := 0 to kc - 1 do begin
          if (cpArray[k] <= MAX_WORD) then begin
            pr^ := UnicodeChar(Word(cpArray[k]));
            pr := pr + 1;
          end else begin
            FromUCS4(cpArray[k],pr[0],pr[1]);
            pr := pr + 2;
          end;
        end;
        if (kc > 0) then
          Dec(pr);
      end else begin
        if (pu^.DecompositionID = -1) then begin
          pr^ := pp^;
          if locIsSurrogate then begin
            Inc(pp);
            Inc(pr);
            Inc(i);
            pr^ := pp^;
          end;
        end else begin
          k := Decompose(pu^.DecompositionID,pr);
          pr := pr + (k - 1);
          if locIsSurrogate then begin
            Inc(pp);
            Inc(i);
          end;
        end;
      end;
      Inc(pp);
      Inc(pr);
      Inc(i);
    end;
    Dec(pp);
    i := ((PtrUInt(pr) - PtrUInt(@Result[1])) div SizeOf(UnicodeChar));
    SetLength(Result,i);
    CanonicalOrder(@Result[1],Length(Result));
  end;
end;

{ TUCA_PropItemContextTreeNodeRec }

function TUCA_PropItemContextTreeNodeRec.GetLeftNode: PUCA_PropItemContextTreeNodeRec;
begin
  if (Self.Left = 0) then
    Result := nil
  else
    Result := PUCA_PropItemContextTreeNodeRec(PtrUInt(@Self) + Self.Left);
end;

function TUCA_PropItemContextTreeNodeRec.GetRightNode: PUCA_PropItemContextTreeNodeRec;
begin
  if (Self.Right = 0) then
    Result := nil
  else
    Result := PUCA_PropItemContextTreeNodeRec(PtrUInt(@Self) + Self.Right);
end;

{ TUCA_PropItemContextRec }

function TUCA_PropItemContextRec.GetCodePoints() : PUInt24;
begin
  Result := PUInt24(
              PtrUInt(@Self) + SizeOf(Self.CodePointCount) +
              SizeOf(Self.WeightCount)
            );
end;

function TUCA_PropItemContextRec.GetWeights: PUCA_PropWeights;
begin
  Result := PUCA_PropWeights(
              PtrUInt(@Self) +
                SizeOf(Self.CodePointCount) + SizeOf(Self.WeightCount) +
                (Self.CodePointCount*SizeOf(UInt24))
            );
end;

{ TUCA_PropItemContextTreeRec }

function TUCA_PropItemContextTreeRec.GetData: PUCA_PropItemContextTreeNodeRec;
begin
  if (Size = 0) then
    Result := nil
  else
    Result := PUCA_PropItemContextTreeNodeRec(
                PtrUInt(
                  PtrUInt(@Self) + SizeOf(UInt24){Size}
                )
              );
end;

function CompareCodePoints(
  A : PUInt24; LA : Integer;
  B : PUInt24; LB : Integer
) : Integer;
var
  i, hb : Integer;
begin
  if (A = B) then
    exit(0);
  Result := 1;
  hb := LB - 1;
  for i := 0 to LA - 1 do begin
    if (i > hb) then
      exit;
    if (A[i] < B[i]) then
      exit(-1);
    if (A[i] > B[i]) then
      exit(1);
  end;
  if (LA = LB) then
    exit(0);
  exit(-1);
end;

function TUCA_PropItemContextTreeRec.Find(
  const AChars     : PUInt24;
  const ACharCount : Integer;
  out   ANode      : PUCA_PropItemContextTreeNodeRec
) : Boolean;
var
  t : PUCA_PropItemContextTreeNodeRec;
begin
  t := Data;
  while (t <> nil) do begin
    case CompareCodePoints(AChars,ACharCount,t^.Data.GetCodePoints(),t^.Data.CodePointCount) of
       0   : Break;
      -1   : t := t^.GetLeftNode();
      else
        t := t^.GetRightNode();
    end;
  end;
  Result := (t <> nil);
  if Result then
    ANode := t;
end;

{ TUC_Prop }

function TUC_Prop.GetCategory: Byte;
begin
  Result := Byte((C and Byte($F8)) shr 3);
end;

function TUC_Prop.GetNumericValue: Double;
begin
  Result := UC_NUMERIC_ARRAY[NumericIndex];
end;

function TUC_Prop.GetUnifiedIdeograph : Boolean;
begin
  Result := IsBitON(C,2);
end;

procedure TUC_Prop.SetCategory(AValue: Byte);
begin
  C := Byte(C or Byte(AValue shl 3));
end;

function TUC_Prop.GetWhiteSpace: Boolean;
begin
  Result := IsBitON(C,0);
end;

procedure TUC_Prop.SetWhiteSpace(AValue: Boolean);
begin
  SetBit(C,0,AValue);
end;

function TUC_Prop.GetHangulSyllable: Boolean;
begin
  Result := IsBitON(C,1);
end;

procedure TUC_Prop.SetHangulSyllable(AValue: Boolean);
begin
   SetBit(C,1,AValue);
end;

{ TUCA_DataBook }

function TUCA_DataBook.IsVariable(const AWeight: PUCA_PropWeights): Boolean;
begin
  Result := (AWeight^.Weights[0] >= Self.VariableLowLimit) and
            (AWeight^.Weights[0] <= Self.VariableHighLimit);
end;

{ TUCA_PropItemRec }

function TUCA_PropItemRec.IsWeightCompress_1 : Boolean;
begin
  Result := IsBitON(Flags,FLAG_COMPRESS_WEIGHT_1);
end;

function TUCA_PropItemRec.IsWeightCompress_2 : Boolean;
begin
  Result := IsBitON(Flags,FLAG_COMPRESS_WEIGHT_2);
end;

function TUCA_PropItemRec.GetCodePoint() : UInt24;
begin
  if HasCodePoint() then begin
    if Contextual then
      Result := {$IFDEF HAS_UNALIGNED}Unaligned{$ENDIF}(
                  PUInt24(
                    PtrUInt(@Self) + Self.GetSelfOnlySize()- SizeOf(UInt24) -
                    Cardinal(GetContext()^.Size)
                  )^
                )
    else
      Result := {$IFDEF HAS_UNALIGNED}Unaligned{$ENDIF}(
                  PUInt24(PtrUInt(@Self) + Self.GetSelfOnlySize() - SizeOf(UInt24))^
                )
  end else begin
  {$ifdef uni_debug}
    raise EUnicodeException.Create('TUCA_PropItemRec.GetCodePoint : "No code point available."');
  {$else uni_debug}
    Result := ZERO_UINT24;
  {$endif uni_debug}
  end
end;

function TUCA_PropItemRec.HasCodePoint() : Boolean;
begin
  Result := IsBitON(Flags,FLAG_CODEPOINT);
end;

function TUCA_PropItemRec.IsValid() : Boolean;
begin
  Result := IsBitON(Flags,FLAG_VALID);
end;

{function TUCA_PropItemRec.GetWeightArray: PUCA_PropWeights;
begin
  Result := PUCA_PropWeights(PtrUInt(@Self) + SizeOf(TUCA_PropItemRec));
end;}

procedure TUCA_PropItemRec.GetWeightArray(ADest: PUCA_PropWeights);
var
  c : Integer;
  p : PByte;
  pd : PUCA_PropWeights;
begin
  c := WeightLength;
  p := PByte(PtrUInt(@Self) + SizeOf(TUCA_PropItemRec));
  pd := ADest;
  pd^.Weights[0] := {$IFDEF HAS_UNALIGNED}Unaligned{$ENDIF}(PWord(p)^);
  p := p + 2;
  if not IsWeightCompress_1() then begin
    pd^.Weights[1] := {$IFDEF HAS_UNALIGNED}Unaligned{$ENDIF}(PWord(p)^);
    p := p + 2;
  end else begin
    pd^.Weights[1] := p^;
    p := p + 1;
  end;
  if not IsWeightCompress_2() then begin
    pd^.Weights[2] := {$IFDEF HAS_UNALIGNED}Unaligned{$ENDIF}(PWord(p)^);
    p := p + 2;
  end else begin
    pd^.Weights[2] := p^;
    p := p + 1;
  end;
  if (c > 1) then
    Move(p^, (pd+1)^, ((c-1)*SizeOf(TUCA_PropWeights)));
end;

function TUCA_PropItemRec.GetSelfOnlySize() : Cardinal;
begin
  Result := SizeOf(TUCA_PropItemRec);
  if (WeightLength > 0) then begin
    Result := Result + (WeightLength * Sizeof(TUCA_PropWeights));
    if IsWeightCompress_1() then
      Result := Result - 1;
    if IsWeightCompress_2() then
      Result := Result - 1;
  end;
  if HasCodePoint() then
    Result := Result + SizeOf(UInt24);
  if Contextual then
    Result := Result + Cardinal(GetContext()^.Size);
end;

function TUCA_PropItemRec.GetContextual: Boolean;
begin
  Result := IsBitON(Flags,FLAG_CONTEXTUAL);
end;

function TUCA_PropItemRec.GetContext: PUCA_PropItemContextTreeRec;
var
  p : PtrUInt;
begin
  if not Contextual then
    exit(nil);
  p := PtrUInt(@Self) + SizeOf(TUCA_PropItemRec);
  if IsBitON(Flags,FLAG_CODEPOINT) then
    p := p + SizeOf(UInt24);
  Result := PUCA_PropItemContextTreeRec(p);
end;

function TUCA_PropItemRec.IsDeleted() : Boolean;
begin
  Result := IsBitON(Flags,FLAG_DELETION);
end;


function GetPropUCA(const AChar : UnicodeChar; const ABook : PUCA_DataBook) : PUCA_PropItemRec;
var
  i : Cardinal;
begin
  if (ABook^.BMP_Table2 = nil) then
    exit(nil);
  i := PUInt24(
         PtrUInt(ABook^.BMP_Table2) +
         ( ((ABook^.BMP_Table1[Hi(Word(AChar))] * 256) + Lo(Word(AChar))) *
           SizeOf(UInt24)
         )
       )^;
  {i := ABook^.BMP_Table2[
         (ABook^.BMP_Table1[Hi(Word(AChar))] * 256) +
         Lo(Word(AChar))
       ];}
  if (i > 0) then
    Result:= PUCA_PropItemRec(PtrUInt(ABook^.Props) + i - 1)
  else
    Result := nil;
end;

function GetPropUCA(const AHighS, ALowS : UnicodeChar; const ABook : PUCA_DataBook): PUCA_PropItemRec;
var
  i : Cardinal;
begin
  if (ABook^.OBMP_Table2 = nil) then
    exit(nil);
  i := PUInt24(
         PtrUInt(ABook^.OBMP_Table2) +
         ( (ABook^.OBMP_Table1[Word(AHighS)-HIGH_SURROGATE_BEGIN] * HIGH_SURROGATE_COUNT) +
           Word(ALowS) - LOW_SURROGATE_BEGIN
         ) *
         SizeOf(UInt24)
       )^;
  {i := ABook^.OBMP_Table2[
         (ABook^.OBMP_Table1[Word(AHighS)-HIGH_SURROGATE_BEGIN] * HIGH_SURROGATE_COUNT) +
         Word(ALowS) - LOW_SURROGATE_BEGIN
       ]; }
  if (i > 0) then
    Result:= PUCA_PropItemRec(PtrUInt(ABook^.Props) + i - 1)
  else
    Result := nil;
end;

{$UNDEF UNI_BUILD_TIME}

function IsCJK_Unified_Ideographs(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $4E00) and (ACodePoint <= $9FFF); // $9FCC, $9FFF
end;

function IsCJK_Compatibility_Ideographs(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $F900) and (ACodePoint <= $FAFF);
end;

function IsTangut(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $17000) and (ACodePoint <= $187FF);
end;

function IsTangutComponent(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $18800) and (ACodePoint <= $18AFF);
end;

function IsTangutSupplement(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $18D00) and (ACodePoint <= $18D7F);
end;

function IsTangutComponentSupplement(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $18D80) and (ACodePoint <= $18DFF);
end;

procedure DeriveWeightTangut(const ACodePoint : Cardinal; AResult : PUCA_PropWeights);inline;
begin
  AResult[0].Weights[0] := Word($FB00);
  AResult[0].Weights[1] := $20;
  AResult[0].Weights[2] := $2;

  AResult[1].Weights[0] := (ACodePoint - $17000) or $8000;
  AResult[1].Weights[1] := 0;
  AResult[1].Weights[2] := 0;
end;

procedure DeriveWeightTangutComponent(const ACodePoint : Cardinal; AResult : PUCA_PropWeights);inline;
begin
  AResult[0].Weights[0] := Word($FB01);
  AResult[0].Weights[1] := $20;
  AResult[0].Weights[2] := $2;

  AResult[1].Weights[0] := (ACodePoint - $18800) or $8000;
  AResult[1].Weights[1] := 0;
  AResult[1].Weights[2] := 0;
end;

function IsNushu(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $1B170) and (ACodePoint <= $1B2FF);
end;

function IsKhitanSmallScript(ACodePoint : Cardinal) : Boolean;inline;
begin
  Result := (ACodePoint >= $18B00) and (ACodePoint <= $18CFF);
end;

procedure DeriveWeightNushu(const ACodePoint : Cardinal; AResult : PUCA_PropWeights);inline;
begin
  AResult[0].Weights[0] := Word($FB02);
  AResult[0].Weights[1] := $20;
  AResult[0].Weights[2] := $2;

  AResult[1].Weights[0] := (ACodePoint - $1B170) or $8000;
  AResult[1].Weights[1] := 0;
  AResult[1].Weights[2] := 0;
end;

procedure DeriveWeightKhitanSmallScript(const ACodePoint : Cardinal; AResult : PUCA_PropWeights);inline;
begin
  AResult[0].Weights[0] := Word($FB03);
  AResult[0].Weights[1] := $20;
  AResult[0].Weights[2] := $2;

  AResult[1].Weights[0] := (ACodePoint - $18B00) or $8000;
  AResult[1].Weights[1] := 0;
  AResult[1].Weights[2] := 0;
end;

{$IFDEF UNI_BUILD_TIME}
function isUnifiedIdeograph(const ACodePoint : Cardinal; const AUnifiedIdeographs : TCodePointRecArray) : boolean;
begin
  Result := IsIncluded(ACodePoint,AUnifiedIdeographs);
end;
{$ENDIF UNI_BUILD_TIME}

{$IFNDEF UNI_BUILD_TIME}
function isUnifiedIdeograph(const ACodePoint : Cardinal) : boolean;
var
  p : PUC_Prop;
begin
  p := GetProps(ACodePoint);
  Result := (p <> nil) and p^.UnifiedIdeograph;
end;
{$ENDIF UNI_BUILD_TIME}

procedure DeriveWeight(
  const ACodePoint : Cardinal;
        AResult    : PUCA_PropWeights
{$IFDEF UNI_BUILD_TIME}
 ;const AUnifiedIdeographs : TCodePointRecArray
{$ENDIF UNI_BUILD_TIME}
);
const
  BASE_1 = Word($FB40);
  BASE_2 = Word($FB80);
  BASE_3 = Word($FBC0);
var
  base : Word;
  ui : boolean;
begin
  if IsTangut(ACodePoint) or
     IsTangutSupplement(ACodePoint)
  then begin
    DeriveWeightTangut(ACodePoint,AResult);
  end else if IsTangutComponent(ACodePoint) or
    IsTangutComponentSupplement(ACodePoint)
  then begin
    DeriveWeightTangutComponent(ACodePoint,AResult);
  end else if IsNushu(ACodePoint) then begin
    DeriveWeightNushu(ACodePoint,AResult);
  end else if IsKhitanSmallScript(ACodePoint) then begin
    DeriveWeightKhitanSmallScript(ACodePoint,AResult);
  end else begin
    ui := isUnifiedIdeograph(ACodePoint{$IFDEF UNI_BUILD_TIME},AUnifiedIdeographs{$ENDIF UNI_BUILD_TIME});
    if ui and
       (IsCJK_Unified_Ideographs(ACodePoint) or IsCJK_Compatibility_Ideographs(ACodePoint))
    then begin
      base := BASE_1
    end else if ui and
             not(IsCJK_Unified_Ideographs(ACodePoint) or IsCJK_Compatibility_Ideographs(ACodePoint))
    then begin
      base := BASE_2
    end else begin
      base := BASE_3;
    end;

    AResult[0].Weights[0] := base + (ACodePoint shr 15);
    AResult[0].Weights[1] := $20;
    AResult[0].Weights[2] := $2;

    AResult[1].Weights[0] := (ACodePoint and $7FFF) or $8000;
    AResult[1].Weights[1] := 0;
    AResult[1].Weights[2] := 0;
  end;
end;
function CompareSortKey(const A : TUCASortKey; const B : array of Word) : Integer;
var
  bb : TUCASortKey;
begin
  SetLength(bb,Length(B));
  if (Length(bb) > 0) then
    Move(B[0],bb[0],(Length(bb)*SizeOf(B[0])));
  Result := CompareSortKey(A,bb);
end;

function CompareSortKey(const A, B : TUCASortKey) : Integer;
var
  i, hb : Integer;
begin
  if (Pointer(A) = Pointer(B)) then
    exit(0);
  Result := 1;
  hb := Length(B) - 1;
  for i := 0 to Length(A) - 1 do begin
    if (i > hb) then
      exit;
    if (A[i] < B[i]) then
      exit(-1);
    if (A[i] > B[i]) then
      exit(1);
  end;
  if (Length(A) = Length(B)) then
    exit(0);
  exit(-1);
end;

type
  TUCA_PropWeightsArray = array of TUCA_PropWeights;
function FormKeyBlanked(const ACEList : TUCA_PropWeightsArray; const ACollation : PUCA_DataBook) : TUCASortKey;
var
  r : TUCASortKey;
  i, c, k, ral, levelCount : Integer;
  pce : PUCA_PropWeights;
begin
  c := Length(ACEList);
  if (c = 0) then
    exit(nil);
  levelCount := Length(ACEList[0].Weights);
  if (ACollation^.ComparisonStrength > 0) and
     (ACollation^.ComparisonStrength < levelCount)
  then begin
    levelCount := ACollation^.ComparisonStrength;
  end;
  SetLength(r,(levelCount*c + levelCount));
  ral := 0;
  for i := 0 to levelCount - 1 do begin
    if not ACollation^.Backwards[i] then begin
      pce := @ACEList[0];
      for k := 0 to c - 1 do begin
        if not(ACollation^.IsVariable(pce)) and (pce^.Weights[i] <> 0) then begin
          r[ral] := pce^.Weights[i];
          ral := ral + 1;
        end;
        pce := pce + 1;
      end;
    end else begin
      pce := @ACEList[c-1];
      for k := 0 to c - 1 do begin
        if not(ACollation^.IsVariable(pce)) and (pce^.Weights[i] <> 0) then begin
          r[ral] := pce^.Weights[i];
          ral := ral + 1;
        end;
        pce := pce - 1;
      end;
    end;
    r[ral] := 0;
    ral := ral + 1;
  end;
  ral := ral - 1;
  SetLength(r,ral);
  Result := r;
end;

function FormKeyNonIgnorable(const ACEList : TUCA_PropWeightsArray; const ACollation : PUCA_DataBook) : TUCASortKey;
var
  r : TUCASortKey;
  i, c, k, ral, levelCount : Integer;
  pce : PUCA_PropWeights;
begin
  c := Length(ACEList);
  if (c = 0) then
    exit(nil);
  levelCount := Length(ACEList[0].Weights);
  if (ACollation^.ComparisonStrength > 0) and
     (ACollation^.ComparisonStrength < levelCount)
  then begin
    levelCount := ACollation^.ComparisonStrength;
  end;
  SetLength(r,(levelCount*c + levelCount));
  ral := 0;
  for i := 0 to levelCount - 1 do begin
    if not ACollation^.Backwards[i] then begin
      pce := @ACEList[0];
      for k := 0 to c - 1 do begin
        if (pce^.Weights[i] <> 0) then begin
          r[ral] := pce^.Weights[i];
          ral := ral + 1;
        end;
        pce := pce + 1;
      end;
    end else begin
      pce := @ACEList[c-1];
      for k := 0 to c - 1 do begin
        if (pce^.Weights[i] <> 0) then begin
          r[ral] := pce^.Weights[i];
          ral := ral + 1;
        end;
        pce := pce - 1;
      end;
    end;
    r[ral] := 0;
    ral := ral + 1;
  end;
  ral := ral - 1;
  SetLength(r,ral);
  Result := r;
end;

function FormKeyShifted(const ACEList : TUCA_PropWeightsArray; const ACollation : PUCA_DataBook) : TUCASortKey;
var
  r : TUCASortKey;
  i, c, k, ral, levelCount : Integer;
  pce : PUCA_PropWeights;
  variableState : Boolean;
begin
  c := Length(ACEList);
  if (c = 0) then
    exit(nil);
  levelCount := Length(ACEList[0].Weights);
  if (ACollation^.ComparisonStrength > 0) and
     (ACollation^.ComparisonStrength < levelCount)
  then begin
    levelCount := ACollation^.ComparisonStrength;
  end;
  SetLength(r,(levelCount*c + levelCount));
  ral := 0;
  variableState := False;
  for i := 0 to levelCount - 1 do begin
    if not ACollation^.Backwards[i] then begin
      variableState := False;
      pce := @ACEList[0];
      for k := 0 to c - 1 do begin
        if not ACollation^.IsVariable(pce) then begin
          if (pce^.Weights[0] <> 0) then
            variableState := False;
          if (pce^.Weights[i] <> 0) and not(variableState) then begin
            r[ral] := pce^.Weights[i];
            ral := ral + 1;
          end;
        end else begin
          variableState := True;
        end;
        pce := pce + 1;
      end;
    end else begin
      pce := @ACEList[c-1];
      for k := 0 to c - 1 do begin
        if not ACollation^.IsVariable(pce) then begin
          if (pce^.Weights[0] <> 0) then
            variableState := False;
          if (pce^.Weights[i] <> 0) and not(variableState) then begin
            r[ral] := pce^.Weights[i];
            ral := ral + 1;
          end;
        end else begin
          variableState := True;
        end;
        pce := pce - 1;
      end;
    end;
    r[ral] := 0;
    ral := ral + 1;
  end;
  ral := ral - 1;
  SetLength(r,ral);
  Result := r;
end;

function FormKeyShiftedTrimmed(
  const ACEList : TUCA_PropWeightsArray;
  const ACollation : PUCA_DataBook
) : TUCASortKey;
var
  i : Integer;
  p : ^TUCASortKeyItem;
begin
  Result := FormKeyShifted(ACEList,ACollation);
  i := Length(Result) - 1;
  if (i >= 0) then begin
    p := @Result[i];
    while (i >= 0) do begin
      if (p^ <> $FFFF) then
        Break;
      Dec(i);
      Dec(p);
    end;
    if ((i+1) < Length(Result)) then
      SetLength(Result,(i+1));
  end;
end;

function FindChild(
  const ACodePoint : Cardinal;
  const AParent    : PUCA_PropItemRec
) : PUCA_PropItemRec;inline;
var
  k : Integer;
begin
  Result := PUCA_PropItemRec(PtrUInt(AParent) + AParent^.GetSelfOnlySize());
  for k := 0 to AParent^.ChildCount - 1 do begin
    if (ACodePoint = Result^.CodePoint) then
      exit;
    Result := PUCA_PropItemRec(PtrUInt(Result) + Result^.Size);
  end;
  Result := nil;
end;

function ComputeSortKey(
  const AString    : UnicodeString;
  const ACollation : PUCA_DataBook
) : TUCASortKey;
begin
  Result := ComputeSortKey(@AString[1],Length(AString),ACollation);
end;

function ComputeRawSortKey(
  const AStr       : PUnicodeChar;
  const ALength    : SizeInt;
  const ACollation : PUCA_DataBook
) : TUCA_PropWeightsArray;
var
  r : TUCA_PropWeightsArray;
  ral {used length of "r"}: Integer;
  rl  {capacity of "r"} : Integer;

  procedure GrowKey(const AMinGrow : Integer = 0);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (rl < AMinGrow) then
      rl := rl + AMinGrow
    else
      rl := 2 * rl;
    SetLength(r,rl);
  end;

var
  i : Integer;
  s : UnicodeString;
  psBase : PUnicodeChar;
  ps : PUnicodeChar;
  cp : Cardinal;
  cl : PUCA_DataBook;
  pp : PUCA_PropItemRec;
  ppLevel : Byte;
  removedCharIndex : array of DWord;
  removedCharIndexLength : DWord;
  locHistory : array[0..24] of record
                                 i  : Integer;
                                 cl : PUCA_DataBook;
                                 pp : PUCA_PropItemRec;
                                 ppLevel : Byte;
                                 cp      : Cardinal;
                                 removedCharIndexLength : DWord;
                               end;
  locHistoryTop : Integer;
  suppressState : record
                    cl : PUCA_DataBook;
                    CharCount : Integer;
                  end;
  LastKeyOwner : record
                    Length : Integer;
                    Chars  : array[0..24] of UInt24;
                 end;

  procedure SaveKeyOwner();
  var
    k : Integer;
    kppLevel : Byte;
  begin
    k := 0;
    kppLevel := High(Byte);
    while (k <= locHistoryTop) do begin
      if (kppLevel <> locHistory[k].ppLevel) then begin
        LastKeyOwner.Chars[k] := locHistory[k].cp;
        kppLevel := locHistory[k].ppLevel;
      end;
      k := k + 1;
    end;
    if (k = 0) or (kppLevel <> ppLevel) then begin
      LastKeyOwner.Chars[k] := cp;
      k := k + 1;
    end;
    LastKeyOwner.Length := k;
  end;

  procedure AddWeights(AItem : PUCA_PropItemRec);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    SaveKeyOwner();
    if ((ral + AItem^.WeightLength) > rl) then
      GrowKey(AItem^.WeightLength);
    AItem^.GetWeightArray(@r[ral]);
    ral := ral + AItem^.WeightLength;
  end;

  procedure AddContextWeights(AItem : PUCA_PropItemContextRec);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if ((ral + AItem^.WeightCount) > rl) then
      GrowKey(AItem^.WeightCount);
    Move(AItem^.GetWeights()^,r[ral],(AItem^.WeightCount*SizeOf(r[0])));
    ral := ral + AItem^.WeightCount;
  end;

  procedure AddComputedWeights(ACodePoint : Cardinal);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    SaveKeyOwner();
    if ((ral + 2) > rl) then
      GrowKey();
    DeriveWeight(ACodePoint,@r[ral]);
    ral := ral + 2;
  end;

  procedure RecordDeletion();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if pp^.IsValid() and pp^.IsDeleted() (*pp^.GetWeightLength() = 0*) then begin
      if (suppressState.cl = nil) or
         (suppressState.CharCount > ppLevel)
      then begin
        suppressState.cl := cl;
        suppressState.CharCount := ppLevel;
      end;
    end;
  end;

  procedure RecordStep();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Inc(locHistoryTop);
    locHistory[locHistoryTop].i := i;
    locHistory[locHistoryTop].cl := cl;
    locHistory[locHistoryTop].pp := pp;
    locHistory[locHistoryTop].ppLevel := ppLevel;
    locHistory[locHistoryTop].cp := cp;
    locHistory[locHistoryTop].removedCharIndexLength := removedCharIndexLength;
    RecordDeletion();
  end;

  procedure ClearHistory();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    locHistoryTop := -1;
  end;

  function HasHistory() : Boolean;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := (locHistoryTop >= 0);
  end;

  function GetHistoryLength() : Integer;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := (locHistoryTop + 1);
  end;

  procedure GoBack();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Assert(locHistoryTop >= 0);
    i := locHistory[locHistoryTop].i;
    cp := locHistory[locHistoryTop].cp;
    cl := locHistory[locHistoryTop].cl;
    pp := locHistory[locHistoryTop].pp;
    ppLevel := locHistory[locHistoryTop].ppLevel;
    removedCharIndexLength := locHistory[locHistoryTop].removedCharIndexLength;
    ps := psBase + (i-1);
    Dec(locHistoryTop);
  end;

var
  c : Integer;
  lastUnblockedNonstarterCCC : Byte;

  function IsUnblockedNonstarter(const AStartFrom : Integer) : Boolean;
  var
    k : DWord;
    pk : PUnicodeChar;
    puk : PUC_Prop;
  begin
    k := AStartFrom;
    if (k > c) then
      exit(False);
    if (removedCharIndexLength>0) and
       (IndexInArrayDWord(removedCharIndex,k) >= 0)
    then begin
      exit(False);
    end;
    {if (k = (i+1)) or
       ( (k = (i+2)) and UnicodeIsHighSurrogate(s[i]) )
    then
      lastUnblockedNonstarterCCC := 0;}
    pk := psBase + k-1;
    if UnicodeIsHighSurrogate(pk^) then begin
      if (k = c) then
        exit(False);
      if UnicodeIsLowSurrogate(pk[1]) then
        puk := GetProps(pk[0],pk[1])
      else
        puk := GetProps(Word(pk^));
    end else begin
      puk := GetProps(Word(pk^));
    end;
    if (puk^.C3 = 0) or (lastUnblockedNonstarterCCC >= puk^.C3) then
      exit(False);
    lastUnblockedNonstarterCCC := puk^.C3;
    Result := True;
  end;

  procedure RemoveChar(APos : Integer);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (removedCharIndexLength >= Length(removedCharIndex)) then
      SetLength(removedCharIndex,(2*removedCharIndexLength + 2));
    removedCharIndex[removedCharIndexLength] := APos;
    Inc(removedCharIndexLength);
    if UnicodeIsHighSurrogate(psBase[APos]) and (APos < c) and UnicodeIsLowSurrogate(psBase[APos+1]) then begin
      if (removedCharIndexLength >= Length(removedCharIndex)) then
          SetLength(removedCharIndex,(2*removedCharIndexLength + 2));
        removedCharIndex[removedCharIndexLength] := APos+1;
        Inc(removedCharIndexLength);
    end;
  end;

  procedure Inc_I();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (removedCharIndexLength = 0) then begin
      Inc(i);
      Inc(ps);
      exit;
    end;
    while True do begin
      Inc(i);
      Inc(ps);
      if (IndexInArrayDWord(removedCharIndex,i) = -1) then
        Break;
    end;
  end;

var
  surrogateState : Boolean;

  function MoveToNextChar() : Boolean;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := True;
    if UnicodeIsHighSurrogate(ps[0]) then begin
      if (i = c) then
        exit(False);
      if UnicodeIsLowSurrogate(ps[1]) then begin
        surrogateState := True;
        cp := ToUCS4(ps[0],ps[1]);
      end else begin
        surrogateState := False;
        cp := Word(ps[0]);
      end;
    end else begin
      surrogateState := False;
      cp := Word(ps[0]);
    end;
  end;

  procedure ClearPP(const AClearSuppressInfo : Boolean = True);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    cl := nil;
    pp := nil;
    ppLevel := 0;
    if AClearSuppressInfo then begin
      suppressState.cl := nil;
      suppressState.CharCount := 0;
    end;
  end;

  function FindPropUCA() : Boolean;
  var
    candidateCL : PUCA_DataBook;
  begin
    pp := nil;
    if (cl = nil) then
      candidateCL := ACollation
    else
      candidateCL := cl;
    if surrogateState then begin
      while (candidateCL <> nil) do begin
        pp := GetPropUCA(ps[0],ps[1],candidateCL);
        if (pp <> nil) then
          break;
        candidateCL := candidateCL^.Base;
      end;
    end else begin
      while (candidateCL <> nil) do begin
        pp := GetPropUCA(ps[0],candidateCL);
        if (pp <> nil) then
          break;
        candidateCL := candidateCL^.Base;
      end;
    end;
    cl := candidateCL;
    Result := (pp <> nil);
  end;

  procedure AddWeightsAndClear();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  var
    ctxNode : PUCA_PropItemContextTreeNodeRec;
  begin
    if (pp^.WeightLength > 0) then begin
      AddWeights(pp);
    end else
    if (LastKeyOwner.Length > 0) and pp^.Contextual and
       pp^.GetContext()^.Find(@LastKeyOwner.Chars[0],LastKeyOwner.Length,ctxNode) and
       (ctxNode^.Data.WeightCount > 0)
    then begin
      AddContextWeights(@ctxNode^.Data);
    end;
    //AddWeights(pp);
    ClearHistory();
    ClearPP();
  end;

  procedure StartMatch();

    procedure HandleLastChar();
    var
      ctxNode : PUCA_PropItemContextTreeNodeRec;
    begin
      while True do begin
        if pp^.IsValid() then begin
          if (pp^.WeightLength > 0) then
            AddWeights(pp)
          else
          if (LastKeyOwner.Length > 0) and pp^.Contextual and
             pp^.GetContext()^.Find(@LastKeyOwner.Chars[0],LastKeyOwner.Length,ctxNode) and
             (ctxNode^.Data.WeightCount > 0)
          then
            AddContextWeights(@ctxNode^.Data)
          else
            AddComputedWeights(cp){handle deletion of code point};
          break;
        end;
        if (cl^.Base = nil) then begin
          AddComputedWeights(cp);
          break;
        end;
        cl := cl^.Base;
        if not FindPropUCA() then begin
          AddComputedWeights(cp);
          break;
        end;
      end;
    end;
  var
    tmpCtxNode : PUCA_PropItemContextTreeNodeRec;
  begin
    ppLevel := 0;
    if not FindPropUCA() then begin
      AddComputedWeights(cp);
      ClearHistory();
      ClearPP();
    end else begin
      if (i = c) then begin
        HandleLastChar();
      end else begin
        if pp^.IsValid()then begin
          if (pp^.ChildCount = 0) then begin
            if (pp^.WeightLength > 0) then
              AddWeights(pp)
            else
            if (LastKeyOwner.Length > 0) and pp^.Contextual and
               pp^.GetContext()^.Find(@LastKeyOwner.Chars[0],LastKeyOwner.Length,tmpCtxNode) and
               (tmpCtxNode^.Data.WeightCount > 0)
            then
              AddContextWeights(@tmpCtxNode^.Data)
            else
              AddComputedWeights(cp){handle deletion of code point};
            ClearPP();
            ClearHistory();
          end else begin
            RecordStep();
          end
        end else begin
          if (pp^.ChildCount = 0) then begin
            AddComputedWeights(cp);
            ClearPP();
            ClearHistory();
          end else begin
            RecordStep();
          end;
        end ;
      end;
    end;
  end;

  function TryPermutation() : Boolean;
  var
    kk, kkidx : Integer;
    b : Boolean;
    puk : PUC_Prop;
    ppk : PUCA_PropItemRec;
  begin
    Result := False;
    puk := GetProps(cp);
    if (puk^.C3 = 0) then
      exit;
    lastUnblockedNonstarterCCC := puk^.C3;
    if surrogateState then
      kk := i + 2
    else
      kk := i + 1;
    while IsUnblockedNonstarter(kk) do begin
      kkidx := kk-1;
      b := UnicodeIsHighSurrogate(psBase[kkidx]) and (kk<c) and UnicodeIsLowSurrogate(psBase[kkidx+1]);
      if b then
        ppk := FindChild(ToUCS4(psBase[kkidx],psBase[kkidx+1]),pp)
      else
        ppk := FindChild(Word(psBase[kkidx]),pp);
      if (ppk <> nil) then begin
        pp := ppk;
        RemoveChar(kk);
        Inc(ppLevel);
        RecordStep();
        Result := True;
        if (pp^.ChildCount = 0 ) then
          Break;
      end;
      if b then
        Inc(kk);
      Inc(kk);
    end;
  end;

  procedure AdvanceCharPos();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if UnicodeIsHighSurrogate(ps[0]) and (i<c) and UnicodeIsLowSurrogate(ps[1]) then begin
      Inc(i);
      Inc(ps);
    end;
    Inc_I();
  end;

var
  ok : Boolean;
  pp1 : PUCA_PropItemRec;
  cltemp : PUCA_DataBook;
  ctxNode : PUCA_PropItemContextTreeNodeRec;
begin
  if (ALength = 0) then
    exit(nil);
  s := '';
  if ACollation^.NoNormalization then begin
    psBase := AStr;
    c := ALength;
  end else begin
    s := NormalizeNFD(AStr,ALength);
    c := Length(s);
    psBase := @s[1];
  end;
  rl := 3*c;
  SetLength(r,rl);
  ral := 0;
  ps := psBase;
  ClearPP();
  locHistoryTop := -1;
  removedCharIndexLength := 0;
  FillChar(suppressState,SizeOf(suppressState),#0);
  LastKeyOwner.Length := 0;
  i := 1;
  while (i <= c) and MoveToNextChar() do begin
    if (pp = nil) then begin // Start Matching
      StartMatch();
    end else begin
      pp1 := FindChild(cp,pp);
      if (pp1 <> nil) then begin
        Inc(ppLevel);
        pp := pp1;
        if (pp^.ChildCount = 0) or (i = c) then begin
          ok := False;
          if pp^.IsValid() and (suppressState.CharCount = 0) then begin
            if (pp^.WeightLength > 0) then begin
              AddWeightsAndClear();
              ok := True;
            end else
            if (LastKeyOwner.Length > 0) and pp^.Contextual and
               pp^.GetContext()^.Find(@LastKeyOwner.Chars[0],LastKeyOwner.Length,ctxNode) and
               (ctxNode^.Data.WeightCount > 0)
            then begin
              AddContextWeights(@ctxNode^.Data);
              ClearHistory();
              ClearPP();
              ok := True;
            end
          end;
          if not ok then begin
            RecordDeletion();
            ok := False;
            while HasHistory() do begin
              GoBack();
              if pp^.IsValid() and
                 ( ( (cl = suppressState.cl) and (ppLevel <> suppressState.CharCount) ) or
                   ( (cl <> suppressState.cl) and (ppLevel < suppressState.CharCount) )
                 )
              then begin
                AddWeightsAndClear();
                ok := True;
                Break;
              end;
            end;
            if not ok then begin
              cltemp := cl^.Base;
              if (cltemp <> nil) then begin
                ClearPP(False);
                cl := cltemp;
                Continue;
              end;
            end;

            if not ok then begin
              AddComputedWeights(cp);
              ClearHistory();
              ClearPP();
            end;
          end;
        end else begin
          RecordStep();
        end;
      end else begin
        // permutations !
        ok := False;
        if TryPermutation() and pp^.IsValid() then begin
          if (suppressState.CharCount = 0) then begin
            AddWeightsAndClear();
            Continue;
          end;
          while True do begin
            if pp^.IsValid() and
               (pp^.WeightLength > 0) and
               ( ( (cl = suppressState.cl) and (ppLevel <> suppressState.CharCount) ) or
                 ( (cl <> suppressState.cl) and (ppLevel < suppressState.CharCount) )
               )
            then begin
              AddWeightsAndClear();
              ok := True;
              break;
            end;
            if not HasHistory() then
              break;
            GoBack();
            if (pp = nil) then
              break;
          end;
        end;
        if not ok then begin
          if pp^.IsValid() and (suppressState.CharCount = 0) then begin
            if (pp^.WeightLength > 0) then begin
              AddWeightsAndClear();
              ok := True;
            end else
            if (LastKeyOwner.Length > 0) and pp^.Contextual and
               pp^.GetContext()^.Find(@LastKeyOwner.Chars[0],LastKeyOwner.Length,ctxNode) and
               (ctxNode^.Data.WeightCount > 0)
            then begin
              AddContextWeights(@ctxNode^.Data);
              ClearHistory();
              ClearPP();
              ok := True;
            end
          end;
          if ok then
            Continue;
        end;
        if not ok then begin
          if (cl^.Base <> nil) then begin
            cltemp := cl^.Base;
            while HasHistory() do
              GoBack();
            pp := nil;
            ppLevel := 0;
            cl := cltemp;
            Continue;
          end;

          //walk back
          ok := False;
          while HasHistory() do begin
            GoBack();
            if pp^.IsValid() and
               (pp^.WeightLength > 0) and
               ( (suppressState.CharCount = 0) or
                 ( ( (cl = suppressState.cl) and (ppLevel <> suppressState.CharCount) ) or
                   ( (cl <> suppressState.cl) and (ppLevel < suppressState.CharCount) )
                 )
               )
            then begin
              AddWeightsAndClear();
              ok := True;
              Break;
            end;
          end;
          if ok then begin
            AdvanceCharPos();
            Continue;
          end;
          if (pp <> nil) then begin
            AddComputedWeights(cp);
            ClearHistory();
            ClearPP();
          end;
        end;
      end;
    end;
    if surrogateState then begin
      Inc(ps);
      Inc(i);
    end;
    //
    Inc_I();
  end;
  SetLength(r,ral);
  Result := r;
end;

type
  TComputeKeyContext = record
    Collation : PUCA_DataBook;
    r : TUCA_PropWeightsArray;
    ral {used length of "r"}: Integer;
    rl  {capacity of "r"} : Integer;
    i : Integer;
    s : UnicodeString;
    ps : PUnicodeChar;
    cp : Cardinal;
    cl : PUCA_DataBook;
    pp : PUCA_PropItemRec;
    ppLevel : Byte;
    removedCharIndex : array of DWord;
    removedCharIndexLength : DWord;
    locHistoryTop : Integer;
    locHistory : array[0..24] of record
                                   i  : Integer;
                                   cl : PUCA_DataBook;
                                   pp : PUCA_PropItemRec;
                                   ppLevel : Byte;
                                   cp      : Cardinal;
                                   removedCharIndexLength : DWord;
                                 end;
    suppressState : record
                      cl : PUCA_DataBook;
                      CharCount : Integer;
                    end;
    LastKeyOwner : record
                      Length : Integer;
                      Chars  : array[0..24] of UInt24;
                   end;
    c : Integer;
    lastUnblockedNonstarterCCC : Byte;
    surrogateState : Boolean;
    Finished : Boolean;
  end;
  PComputeKeyContext = ^TComputeKeyContext;

procedure ClearPP(AContext : PComputeKeyContext; const AClearSuppressInfo : Boolean = True);inline;
begin
  AContext^.cl := nil;
  AContext^.pp := nil;
  AContext^.ppLevel := 0;
  if AClearSuppressInfo then begin
    AContext^.suppressState.cl := nil;
    AContext^.suppressState.CharCount := 0;
  end;
end;

procedure InitContext(
        AContext   : PComputeKeyContext;
  const AStr       : PUnicodeChar;
  const ALength    : SizeInt;
  const ACollation : PUCA_DataBook
);
begin
  AContext^.Collation := ACollation;
  AContext^.c := ALength;
  AContext^.s := NormalizeNFD(AStr,AContext^.c);
  AContext^.c := Length(AContext^.s);
  AContext^.rl := 3*AContext^.c;
  SetLength(AContext^.r,AContext^.rl);
  AContext^.ral := 0;
  AContext^.ps := @AContext^.s[1];
  ClearPP(AContext);
  AContext^.locHistoryTop := -1;
  AContext^.removedCharIndexLength := 0;
  FillChar(AContext^.suppressState,SizeOf(AContext^.suppressState),#0);
  AContext^.LastKeyOwner.Length := 0;
  AContext^.i := 1;
  AContext^.Finished := False;
end;

function FormKey(
  const AWeightArray  : TUCA_PropWeightsArray;
  const ACollation    : PUCA_DataBook
) : TUCASortKey;inline;
begin
  case ACollation.VariableWeight of
    TUCA_VariableKind.ucaShifted        : Result := FormKeyShifted(AWeightArray,ACollation);
    TUCA_VariableKind.ucaBlanked        : Result := FormKeyBlanked(AWeightArray,ACollation);
    TUCA_VariableKind.ucaNonIgnorable   : Result := FormKeyNonIgnorable(AWeightArray,ACollation);
    TUCA_VariableKind.ucaShiftedTrimmed : Result := FormKeyShiftedTrimmed(AWeightArray,ACollation);
    else
      Result := FormKeyShifted(AWeightArray,ACollation);
  end;
end;

function ComputeRawSortKeyNextItem(
  const AContext   : PComputeKeyContext
) : Boolean;forward;
function IncrementalCompareString_NonIgnorable(
  const AStrA      : PUnicodeChar;
  const ALengthA   : SizeInt;
  const AStrB      : PUnicodeChar;
  const ALengthB   : SizeInt;
  const ACollation : PUCA_DataBook
) : Integer;
var
  ctxA, ctxB : TComputeKeyContext;
  lastKeyIndexA, keyIndexA, lengthMaxA : Integer;
  keyIndexB : Integer;
  keyA, keyB : TUCASortKey;
begin
  if ( (ALengthA = 0) and (ALengthB = 0) ) or
     ( (PtrUInt(AStrA) = PtrUInt(AStrB)) and
       (ALengthA = ALengthB)
     )
  then
    exit(0);
  if (ALengthA = 0) then
    exit(-1);
  if (ALengthB = 0) then
    exit(1);

  InitContext(@ctxA,AStrA,ALengthA,ACollation);
  InitContext(@ctxB,AStrB,ALengthB,ACollation);
  lastKeyIndexA := -1;
  keyIndexA := -1;
  lengthMaxA := 0;
  keyIndexB := -1;
  while True do begin
    if not ComputeRawSortKeyNextItem(@ctxA) then
      Break;
    if (ctxA.ral = lengthMaxA) then
      Continue;
    lengthMaxA := ctxA.ral;
    keyIndexA := lastKeyIndexA + 1;
    while (keyIndexA < lengthMaxA) and (ctxA.r[keyIndexA].Weights[0] = 0) do begin
      Inc(keyIndexA);
    end;
    if (keyIndexA = lengthMaxA) then begin
      lastKeyIndexA := keyIndexA-1;
      Continue;
    end;

    while (keyIndexA < lengthMaxA) do begin
      if (ctxA.r[keyIndexA].Weights[0] = 0) then begin
        Inc(keyIndexA);
        Continue;
      end;
      Inc(keyIndexB);
      while (ctxB.ral <= keyIndexB) or (ctxB.r[keyIndexB].Weights[0] = 0) do begin
        if (ctxB.ral <= keyIndexB) then begin
          if not ComputeRawSortKeyNextItem(@ctxB) then
            Break;
          Continue;
        end;
        Inc(keyIndexB);
      end;
      if (ctxB.ral <= keyIndexB) then
        exit(1);
      if (ctxA.r[keyIndexA].Weights[0] > ctxB.r[keyIndexB].Weights[0]) then
        exit(1);
      if (ctxA.r[keyIndexA].Weights[0] < ctxB.r[keyIndexB].Weights[0]) then
        exit(-1);
      Inc(keyIndexA);
    end;
    lastKeyIndexA := keyIndexA - 1;
  end;
  //Key(A) is completed !
  Inc(keyIndexB);
  while (ctxB.ral <= keyIndexB) or (ctxB.r[keyIndexB].Weights[0] = 0) do begin
    if (ctxB.ral <= keyIndexB) then begin
      if not ComputeRawSortKeyNextItem(@ctxB) then
        Break;
      Continue;
    end;
    Inc(keyIndexB);
  end;
  if (ctxB.ral > keyIndexB) then begin
    //B has at least one more primary weight that A
    exit(-1);
  end;
  while ComputeRawSortKeyNextItem(@ctxB) do begin
    //
  end;
  //Key(B) is completed !
  keyA := FormKey(ctxA.r,ctxA.Collation);
  keyB := FormKey(ctxB.r,ctxB.Collation);
  Result := CompareSortKey(keyA,keyB);
end;

function IncrementalCompareString_Shift(
  const AStrA      : PUnicodeChar;
  const ALengthA   : SizeInt;
  const AStrB      : PUnicodeChar;
  const ALengthB   : SizeInt;
  const ACollation : PUCA_DataBook
) : Integer;
var
  ctxA, ctxB : TComputeKeyContext;
  lastKeyIndexA, keyIndexA, lengthMaxA : Integer;
  keyIndexB : Integer;
  keyA, keyB : TUCASortKey;
begin
  if ( (ALengthA = 0) and (ALengthB = 0) ) or
     ( (PtrUInt(AStrA) = PtrUInt(AStrB)) and
       (ALengthA = ALengthB)
     )
  then
    exit(0);
  if (ALengthA = 0) then
    exit(-1);
  if (ALengthB = 0) then
    exit(1);

  InitContext(@ctxA,AStrA,ALengthA,ACollation);
  InitContext(@ctxB,AStrB,ALengthB,ACollation);
  lastKeyIndexA := -1;
  keyIndexA := -1;
  lengthMaxA := 0;
  keyIndexB := -1;
  while True do begin
    if not ComputeRawSortKeyNextItem(@ctxA) then
      Break;
    if (ctxA.ral = lengthMaxA) then
      Continue;
    lengthMaxA := ctxA.ral;
    keyIndexA := lastKeyIndexA + 1;
    while (keyIndexA < lengthMaxA) and
          ( (ctxA.r[keyIndexA].Weights[0] = 0) or
            ctxA.Collation^.IsVariable(@ctxA.r[keyIndexA].Weights)
          )
    do begin
      Inc(keyIndexA);
    end;
    if (keyIndexA = lengthMaxA) then begin
      lastKeyIndexA := keyIndexA-1;
      Continue;
    end;

    while (keyIndexA < lengthMaxA) do begin
      if (ctxA.r[keyIndexA].Weights[0] = 0) or
         ctxA.Collation^.IsVariable(@ctxA.r[keyIndexA].Weights)
      then begin
        Inc(keyIndexA);
        Continue;
      end;
      Inc(keyIndexB);
      while (ctxB.ral <= keyIndexB) or
            (ctxB.r[keyIndexB].Weights[0] = 0) or
            ctxB.Collation^.IsVariable(@ctxB.r[keyIndexB].Weights)
      do begin
        if (ctxB.ral <= keyIndexB) then begin
          if not ComputeRawSortKeyNextItem(@ctxB) then
            Break;
          Continue;
        end;
        Inc(keyIndexB);
      end;
      if (ctxB.ral <= keyIndexB) then
        exit(1);
      if (ctxA.r[keyIndexA].Weights[0] > ctxB.r[keyIndexB].Weights[0]) then
        exit(1);
      if (ctxA.r[keyIndexA].Weights[0] < ctxB.r[keyIndexB].Weights[0]) then
        exit(-1);
      Inc(keyIndexA);
    end;
    lastKeyIndexA := keyIndexA - 1;
  end;
  //Key(A) is completed !
  Inc(keyIndexB);
  while (ctxB.ral <= keyIndexB) or
        (ctxB.r[keyIndexB].Weights[0] = 0) or
        ctxB.Collation^.IsVariable(@ctxB.r[keyIndexB].Weights)
  do begin
    if (ctxB.ral <= keyIndexB) then begin
      if not ComputeRawSortKeyNextItem(@ctxB) then
        Break;
      Continue;
    end;
    Inc(keyIndexB);
  end;
  if (ctxB.ral > keyIndexB) then begin
    //B has at least one more primary weight that A
    exit(-1);
  end;
  while ComputeRawSortKeyNextItem(@ctxB) do begin
    //
  end;
  //Key(B) is completed !
  keyA := FormKey(ctxA.r,ctxA.Collation);
  keyB := FormKey(ctxB.r,ctxB.Collation);
  Result := CompareSortKey(keyA,keyB);
end;

function IncrementalCompareString(
  const AStrA      : PUnicodeChar;
  const ALengthA   : SizeInt;
  const AStrB      : PUnicodeChar;
  const ALengthB   : SizeInt;
  const ACollation : PUCA_DataBook
) : Integer;
begin
  case ACollation^.VariableWeight of
    TUCA_VariableKind.ucaNonIgnorable :
      begin
        Result := IncrementalCompareString_NonIgnorable(
                    AStrA,ALengthA,AStrB,ALengthB,ACollation
                  );
      end;
    TUCA_VariableKind.ucaBlanked,
    TUCA_VariableKind.ucaShiftedTrimmed,
    TUCA_VariableKind.ucaIgnoreSP,
    TUCA_VariableKind.ucaShifted:
      begin
        Result := IncrementalCompareString_Shift(
                    AStrA,ALengthA,AStrB,ALengthB,ACollation
                  );
      end;
    else
      begin
        Result := IncrementalCompareString_Shift(
                    AStrA,ALengthA,AStrB,ALengthB,ACollation
                  );
      end;
  end;
end;

function IncrementalCompareString(
  const AStrA,
        AStrB      : UnicodeString;
  const ACollation : PUCA_DataBook
) : Integer;
begin
  Result := IncrementalCompareString(
              Pointer(AStrA),Length(AStrA),Pointer(AStrB),Length(AStrB),
              ACollation
            );
end;

function FilterString(
  const AStr          : PUnicodeChar;
  const ALength       : SizeInt;
  const AExcludedMask : TCategoryMask
) : UnicodeString;
var
  i, c : SizeInt;
  pp, pr : PUnicodeChar;
  pu : PUC_Prop;
  locIsSurrogate : Boolean;
begin
  c := ALength;
  SetLength(Result,(2*c));
  if (c > 0) then begin
    pp := AStr;
    pr := @Result[1];
    i := 1;
    while (i <= c) do begin
      pu := GetProps(Word(pp^));
      locIsSurrogate := (pu^.Category = UGC_Surrogate);
      if locIsSurrogate then begin
        if (i = c) then
          Break;
        if not UnicodeIsSurrogatePair(pp[0],pp[1]) then begin
          Inc(pp);
          Inc(i);
          Continue;
        end;
        pu := GetProps(pp[0],pp[1]);
      end;
      if not(pu^.Category in AExcludedMask) then begin
        pr^ := pp^;
        Inc(pr);
        if locIsSurrogate then begin
          Inc(pp);
          Inc(pr);
          Inc(i);
          pr^ := pp^;
        end;
      end;
      Inc(pp);
      Inc(i);
    end;
    i := ((PtrUInt(pr) - PtrUInt(@Result[1])) div SizeOf(UnicodeChar));
    SetLength(Result,i);
  end;
end;

function FilterString(
  const AStr          : UnicodeString;
  const AExcludedMask : TCategoryMask
) : UnicodeString;
begin
  if (AStr = '') then
    Result := ''
  else
    Result := FilterString(@AStr[1],Length(AStr),AExcludedMask);
end;

function ComputeRawSortKeyNextItem(
  const AContext : PComputeKeyContext
) : Boolean;
var
  ctx : PComputeKeyContext;

  procedure GrowKey(const AMinGrow : Integer = 0);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (ctx^.rl < AMinGrow) then
      ctx^.rl := ctx^.rl + AMinGrow
    else
      ctx^.rl := 2 * ctx^.rl;
    SetLength(ctx^.r,ctx^.rl);
  end;

  procedure SaveKeyOwner();
  var
    k : Integer;
    kppLevel : Byte;
  begin
    k := 0;
    kppLevel := High(Byte);
    while (k <= ctx^.locHistoryTop) do begin
      if (kppLevel <> ctx^.locHistory[k].ppLevel) then begin
        ctx^.LastKeyOwner.Chars[k] := ctx^.locHistory[k].cp;
        kppLevel := ctx^.locHistory[k].ppLevel;
      end;
      k := k + 1;
    end;
    if (k = 0) or (kppLevel <> ctx^.ppLevel) then begin
      ctx^.LastKeyOwner.Chars[k] := ctx^.cp;
      k := k + 1;
    end;
    ctx^.LastKeyOwner.Length := k;
  end;

  procedure AddWeights(AItem : PUCA_PropItemRec);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    SaveKeyOwner();
    if ((ctx^.ral + AItem^.WeightLength) > ctx^.rl) then
      GrowKey(AItem^.WeightLength);
    AItem^.GetWeightArray(@ctx^.r[ctx^.ral]);
    ctx^.ral := ctx^.ral + AItem^.WeightLength;
  end;

  procedure AddContextWeights(AItem : PUCA_PropItemContextRec);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if ((ctx^.ral + AItem^.WeightCount) > ctx^.rl) then
      GrowKey(AItem^.WeightCount);
    Move(AItem^.GetWeights()^,ctx^.r[ctx^.ral],(AItem^.WeightCount*SizeOf(ctx^.r[0])));
    ctx^.ral := ctx^.ral + AItem^.WeightCount;
  end;

  procedure AddComputedWeights(ACodePoint : Cardinal);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    SaveKeyOwner();
    if ((ctx^.ral + 2) > ctx^.rl) then
      GrowKey();
    DeriveWeight(ACodePoint,@ctx^.r[ctx^.ral]);
    ctx^.ral := ctx^.ral + 2;
  end;

  procedure RecordDeletion();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if ctx^.pp^.IsValid() and ctx^.pp^.IsDeleted() (*pp^.GetWeightLength() = 0*) then begin
      if (ctx^.suppressState.cl = nil) or
         (ctx^.suppressState.CharCount > ctx^.ppLevel)
      then begin
        ctx^.suppressState.cl := ctx^.cl;
        ctx^.suppressState.CharCount := ctx^.ppLevel;
      end;
    end;
  end;

  procedure RecordStep();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Inc(ctx^.locHistoryTop);
    ctx^.locHistory[ctx^.locHistoryTop].i := ctx^.i;
    ctx^.locHistory[ctx^.locHistoryTop].cl := ctx^.cl;
    ctx^.locHistory[ctx^.locHistoryTop].pp := ctx^.pp;
    ctx^.locHistory[ctx^.locHistoryTop].ppLevel := ctx^.ppLevel;
    ctx^.locHistory[ctx^.locHistoryTop].cp := ctx^.cp;
    ctx^.locHistory[ctx^.locHistoryTop].removedCharIndexLength := ctx^.removedCharIndexLength;
    RecordDeletion();
  end;

  procedure ClearHistory();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    ctx^.locHistoryTop := -1;
  end;

  function HasHistory() : Boolean;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := (ctx^.locHistoryTop >= 0);
  end;

  function GetHistoryLength() : Integer;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := (ctx^.locHistoryTop + 1);
  end;

  procedure GoBack();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Assert(ctx^.locHistoryTop >= 0);
    ctx^.i := ctx^.locHistory[ctx^.locHistoryTop].i;
    ctx^.cp := ctx^.locHistory[ctx^.locHistoryTop].cp;
    ctx^.cl := ctx^.locHistory[ctx^.locHistoryTop].cl;
    ctx^.pp := ctx^.locHistory[ctx^.locHistoryTop].pp;
    ctx^.ppLevel := ctx^.locHistory[ctx^.locHistoryTop].ppLevel;
    ctx^.removedCharIndexLength := ctx^.locHistory[ctx^.locHistoryTop].removedCharIndexLength;
    ctx^.ps := @ctx^.s[ctx^.i];
    Dec(ctx^.locHistoryTop);
  end;

  function IsUnblockedNonstarter(const AStartFrom : Integer) : Boolean;
  var
    k : DWord;
    pk : PUnicodeChar;
    puk : PUC_Prop;
  begin
    k := AStartFrom;
    if (k > ctx^.c) then
      exit(False);
    if (ctx^.removedCharIndexLength>0) and
       (IndexInArrayDWord(ctx^.removedCharIndex,k) >= 0)
    then begin
      exit(False);
    end;
    {if (k = (i+1)) or
       ( (k = (i+2)) and UnicodeIsHighSurrogate(s[i]) )
    then
      lastUnblockedNonstarterCCC := 0;}
    pk := @ctx^.s[k];
    if UnicodeIsHighSurrogate(pk^) then begin
      if (k = ctx^.c) then
        exit(False);
      if UnicodeIsLowSurrogate(pk[1]) then
        puk := GetProps(pk[0],pk[1])
      else
        puk := GetProps(Word(pk^));
    end else begin
      puk := GetProps(Word(pk^));
    end;
    if (puk^.C3 = 0) or (ctx^.lastUnblockedNonstarterCCC >= puk^.C3) then
      exit(False);
    ctx^.lastUnblockedNonstarterCCC := puk^.C3;
    Result := True;
  end;

  procedure RemoveChar(APos : Integer);{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (ctx^.removedCharIndexLength >= Length(ctx^.removedCharIndex)) then
      SetLength(ctx^.removedCharIndex,(2*ctx^.removedCharIndexLength + 2));
    ctx^.removedCharIndex[ctx^.removedCharIndexLength] := APos;
    Inc(ctx^.removedCharIndexLength);
    if UnicodeIsHighSurrogate(ctx^.s[APos]) and (APos < ctx^.c) and UnicodeIsLowSurrogate(ctx^.s[APos+1]) then begin
      if (ctx^.removedCharIndexLength >= Length(ctx^.removedCharIndex)) then
          SetLength(ctx^.removedCharIndex,(2*ctx^.removedCharIndexLength + 2));
        ctx^.removedCharIndex[ctx^.removedCharIndexLength] := APos+1;
        Inc(ctx^.removedCharIndexLength);
    end;
  end;

  procedure Inc_I();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if (ctx^.removedCharIndexLength = 0) then begin
      Inc(ctx^.i);
      Inc(ctx^.ps);
      exit;
    end;
    while True do begin
      Inc(ctx^.i);
      Inc(ctx^.ps);
      if (IndexInArrayDWord(ctx^.removedCharIndex,ctx^.i) = -1) then
        Break;
    end;
  end;

  function MoveToNextChar() : Boolean;{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    Result := True;
    if UnicodeIsHighSurrogate(ctx^.ps[0]) then begin
      if (ctx^.i = ctx^.c) then
        exit(False);
      if UnicodeIsLowSurrogate(ctx^.ps[1]) then begin
        ctx^.surrogateState := True;
        ctx^.cp := ToUCS4(ctx^.ps[0],ctx^.ps[1]);
      end else begin
        ctx^.surrogateState := False;
        ctx^.cp := Word(ctx^.ps[0]);
      end;
    end else begin
      ctx^.surrogateState := False;
      ctx^.cp := Word(ctx^.ps[0]);
    end;
  end;

  function FindPropUCA() : Boolean;
  var
    candidateCL : PUCA_DataBook;
  begin
    ctx^.pp := nil;
    if (ctx^.cl = nil) then
      candidateCL := ctx^.Collation
    else
      candidateCL := ctx^.cl;
    if ctx^.surrogateState then begin
      while (candidateCL <> nil) do begin
        ctx^.pp := GetPropUCA(ctx^.ps[0],ctx^.ps[1],candidateCL);
        if (ctx^.pp <> nil) then
          break;
        candidateCL := candidateCL^.Base;
      end;
    end else begin
      while (candidateCL <> nil) do begin
        ctx^.pp := GetPropUCA(ctx^.ps[0],candidateCL);
        if (ctx^.pp <> nil) then
          break;
        candidateCL := candidateCL^.Base;
      end;
    end;
    ctx^.cl := candidateCL;
    Result := (ctx^.pp <> nil);
  end;

  procedure AddWeightsAndClear();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  var
    ctxNode : PUCA_PropItemContextTreeNodeRec;
  begin
    if (ctx^.pp^.WeightLength > 0) then begin
      AddWeights(ctx^.pp);
    end else
    if (ctx^.LastKeyOwner.Length > 0) and ctx^.pp^.Contextual and
       ctx^.pp^.GetContext()^.Find(@ctx^.LastKeyOwner.Chars[0],ctx^.LastKeyOwner.Length,ctxNode) and
       (ctxNode^.Data.WeightCount > 0)
    then begin
      AddContextWeights(@ctxNode^.Data);
    end;
    //AddWeights(pp);
    ClearHistory();
    ClearPP(ctx);
  end;

  function StartMatch() : Boolean;

    procedure HandleLastChar();
    var
      ctxNode : PUCA_PropItemContextTreeNodeRec;
    begin
      while True do begin
        if ctx^.pp^.IsValid() then begin
          if (ctx^.pp^.WeightLength > 0) then
            AddWeights(ctx^.pp)
          else
          if (ctx^.LastKeyOwner.Length > 0) and ctx^.pp^.Contextual and
             ctx^.pp^.GetContext()^.Find(@ctx^.LastKeyOwner.Chars[0],ctx^.LastKeyOwner.Length,ctxNode) and
             (ctxNode^.Data.WeightCount > 0)
          then
            AddContextWeights(@ctxNode^.Data)
          else
            AddComputedWeights(ctx^.cp){handle deletion of code point};
          break;
        end;
        if (ctx^.cl^.Base = nil) then begin
          AddComputedWeights(ctx^.cp);
          break;
        end;
        ctx^.cl := ctx^.cl^.Base;
        if not FindPropUCA() then begin
          AddComputedWeights(ctx^.cp);
          break;
        end;
      end;
    end;
  var
    tmpCtxNode : PUCA_PropItemContextTreeNodeRec;
  begin
    Result := False;
    ctx^.ppLevel := 0;
    if not FindPropUCA() then begin
      AddComputedWeights(ctx^.cp);
      ClearHistory();
      ClearPP(ctx);
      Result := True;
    end else begin
      if (ctx^.i = ctx^.c) then begin
        HandleLastChar();
        Result := True;
      end else begin
        if ctx^.pp^.IsValid()then begin
          if (ctx^.pp^.ChildCount = 0) then begin
            if (ctx^.pp^.WeightLength > 0) then
              AddWeights(ctx^.pp)
            else
            if (ctx^.LastKeyOwner.Length > 0) and ctx^.pp^.Contextual and
               ctx^.pp^.GetContext()^.Find(@ctx^.LastKeyOwner.Chars[0],ctx^.LastKeyOwner.Length,tmpCtxNode) and
               (tmpCtxNode^.Data.WeightCount > 0)
            then
              AddContextWeights(@tmpCtxNode^.Data)
            else
              AddComputedWeights(ctx^.cp){handle deletion of code point};
            ClearPP(ctx);
            ClearHistory();
            Result := True;
          end else begin
            RecordStep();
          end
        end else begin
          if (ctx^.pp^.ChildCount = 0) then begin
            AddComputedWeights(ctx^.cp);
            ClearPP(ctx);
            ClearHistory();
            Result := True;
          end else begin
            RecordStep();
          end;
        end;
      end;
    end;
  end;

  function TryPermutation() : Boolean;
  var
    kk : Integer;
    b : Boolean;
    puk : PUC_Prop;
    ppk : PUCA_PropItemRec;
  begin
    Result := False;
    puk := GetProps(ctx^.cp);
    if (puk^.C3 = 0) then
      exit;
    ctx^.lastUnblockedNonstarterCCC := puk^.C3;
    if ctx^.surrogateState then
      kk := ctx^.i + 2
    else
      kk := ctx^.i + 1;
    while IsUnblockedNonstarter(kk) do begin
      b := UnicodeIsHighSurrogate(ctx^.s[kk]) and (kk<ctx^.c) and UnicodeIsLowSurrogate(ctx^.s[kk+1]);
      if b then
        ppk := FindChild(ToUCS4(ctx^.s[kk],ctx^.s[kk+1]),ctx^.pp)
      else
        ppk := FindChild(Word(ctx^.s[kk]),ctx^.pp);
      if (ppk <> nil) then begin
        ctx^.pp := ppk;
        RemoveChar(kk);
        Inc(ctx^.ppLevel);
        RecordStep();
        Result := True;
        if (ctx^.pp^.ChildCount = 0 ) then
          Break;
      end;
      if b then
        Inc(kk);
      Inc(kk);
    end;
  end;

  procedure AdvanceCharPos();{$IFDEF INLINE_SUPPORT_PRIVATE_VARS}inline;{$ENDIF}
  begin
    if UnicodeIsHighSurrogate(ctx^.ps[0]) and (ctx^.i<ctx^.c) and UnicodeIsLowSurrogate(ctx^.ps[1]) then begin
      Inc(ctx^.i);
      Inc(ctx^.ps);
    end;
    Inc_I();
  end;

var
  ok : Boolean;
  pp1 : PUCA_PropItemRec;
  cltemp : PUCA_DataBook;
  ctxNode : PUCA_PropItemContextTreeNodeRec;
begin
  if AContext^.Finished then
    exit(False);
  ctx := AContext;
  while (ctx^.i <= ctx^.c) and MoveToNextChar() do begin
    ok := False;
    if (ctx^.pp = nil) then begin // Start Matching
      ok := StartMatch();
    end else begin
      pp1 := FindChild(ctx^.cp,ctx^.pp);
      if (pp1 <> nil) then begin
        Inc(ctx^.ppLevel);
        ctx^.pp := pp1;
        if (ctx^.pp^.ChildCount = 0) or (ctx^.i = ctx^.c) then begin
          ok := False;
          if ctx^.pp^.IsValid() and (ctx^.suppressState.CharCount = 0) then begin
            if (ctx^.pp^.WeightLength > 0) then begin
              AddWeightsAndClear();
              ok := True;
            end else
            if (ctx^.LastKeyOwner.Length > 0) and ctx^.pp^.Contextual and
               ctx^.pp^.GetContext()^.Find(@ctx^.LastKeyOwner.Chars[0],ctx^.LastKeyOwner.Length,ctxNode) and
               (ctxNode^.Data.WeightCount > 0)
            then begin
              AddContextWeights(@ctxNode^.Data);
              ClearHistory();
              ClearPP(ctx);
              ok := True;
            end
          end;
          if not ok then begin
            RecordDeletion();
            while HasHistory() do begin
              GoBack();
              if ctx^.pp^.IsValid() and
                 ( ( (ctx^.cl = ctx^.suppressState.cl) and (ctx^.ppLevel <> ctx^.suppressState.CharCount) ) or
                   ( (ctx^.cl <> ctx^.suppressState.cl) and (ctx^.ppLevel < ctx^.suppressState.CharCount) )
                 )
              then begin
                AddWeightsAndClear();
                ok := True;
                Break;
              end;
            end;
            if not ok then begin
              cltemp := ctx^.cl^.Base;
              if (cltemp <> nil) then begin
                ClearPP(ctx,False);
                ctx^.cl := cltemp;
                Continue;
              end;
            end;

            if not ok then begin
              AddComputedWeights(ctx^.cp);
              ClearHistory();
              ClearPP(ctx);
              ok := True;
            end;
          end;
        end else begin
          RecordStep();
        end;
      end else begin
        // permutations !
        ok := False;
        if TryPermutation() and ctx^.pp^.IsValid() then begin
          if (ctx^.suppressState.CharCount = 0) then begin
            AddWeightsAndClear();
            //ok := True;
            exit(True);// Continue;
          end;
          while True do begin
            if ctx^.pp^.IsValid() and
               (ctx^.pp^.WeightLength > 0) and
               ( ( (ctx^.cl = ctx^.suppressState.cl) and (ctx^.ppLevel <> ctx^.suppressState.CharCount) ) or
                 ( (ctx^.cl <> ctx^.suppressState.cl) and (ctx^.ppLevel < ctx^.suppressState.CharCount) )
               )
            then begin
              AddWeightsAndClear();
              ok := True;
              break;
            end;
            if not HasHistory() then
              break;
            GoBack();
            if (ctx^.pp = nil) then
              break;
          end;
        end;
        if not ok then begin
          if ctx^.pp^.IsValid() and (ctx^.suppressState.CharCount = 0) then begin
            if (ctx^.pp^.WeightLength > 0) then begin
              AddWeightsAndClear();
              ok := True;
            end else
            if (ctx^.LastKeyOwner.Length > 0) and ctx^.pp^.Contextual and
               ctx^.pp^.GetContext()^.Find(@ctx^.LastKeyOwner.Chars[0],ctx^.LastKeyOwner.Length,ctxNode) and
               (ctxNode^.Data.WeightCount > 0)
            then begin
              AddContextWeights(@ctxNode^.Data);
              ClearHistory();
              ClearPP(ctx);
              ok := True;
            end
          end;
          if ok then
            exit(True);// Continue;
        end;
        if not ok then begin
          if (ctx^.cl^.Base <> nil) then begin
            cltemp := ctx^.cl^.Base;
            while HasHistory() do
              GoBack();
            ctx^.pp := nil;
            ctx^.ppLevel := 0;
            ctx^.cl := cltemp;
            Continue;
          end;

          //walk back
          ok := False;
          while HasHistory() do begin
            GoBack();
            if ctx^.pp^.IsValid() and
               (ctx^.pp^.WeightLength > 0) and
               ( (ctx^.suppressState.CharCount = 0) or
                 ( ( (ctx^.cl = ctx^.suppressState.cl) and (ctx^.ppLevel <> ctx^.suppressState.CharCount) ) or
                   ( (ctx^.cl <> ctx^.suppressState.cl) and (ctx^.ppLevel < ctx^.suppressState.CharCount) )
                 )
               )
            then begin
              AddWeightsAndClear();
              ok := True;
              Break;
            end;
          end;
          if ok then begin
            AdvanceCharPos();
            exit(True);// Continue;
          end;
          if (ctx^.pp <> nil) then begin
            AddComputedWeights(ctx^.cp);
            ClearHistory();
            ClearPP(ctx);
            ok := True;
          end;
        end;
      end;
    end;
    if ctx^.surrogateState then begin
      Inc(ctx^.ps);
      Inc(ctx^.i);
    end;
    //
    Inc_I();
    if ok then
      exit(True);
  end;
  SetLength(ctx^.r,ctx^.ral);
  ctx^.Finished := True;
  Result := True;
end;

function ComputeSortKey(
  const AStr       : PUnicodeChar;
  const ALength    : SizeInt;
  const ACollation : PUCA_DataBook
) : TUCASortKey;
var
  r : TUCA_PropWeightsArray;
begin
  r := ComputeRawSortKey(AStr,ALength,ACollation);
  Result := FormKey(r,ACollation);
end;

end.
