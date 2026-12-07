program HelperTest;

{$APPTYPE CONSOLE}

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Character;
{$ENDREGION}

type
  TText = reference to function: string;

var
  Output: TStringList;

procedure P(const ALabel: string; const AValue: TText);
var
  LText: string;
begin
  try
    LText := AValue();
  except
    on E: Exception do
      LText := '!' + E.ClassName;
  end;
  Output.Add(ALabel + '=' + LText);
end;

function Sgn(AValue: Integer): Integer;
begin
  if AValue < 0 then
    Result := -1
  else if AValue > 0 then
    Result := 1
  else
    Result := 0;
end;

function Str(const AValue: string): string;
begin
  Result := AValue;
end;

function Ch(AValue: Char): Char;
begin
  Result := AValue;
end;

function B(AValue: Boolean): string;
begin
  if AValue then
    Result := 'T'
  else
    Result := 'F';
end;

function Arr(const AItems: TArray<string>): string;
begin
  Result := '[' + string.Join('|', AItems) + ']#' + IntToStr(Length(AItems));
end;

var
  S: string;
  FS: TFormatSettings;

begin
  Output := TStringList.Create;
  FS := TFormatSettings.Invariant;
  FormatSettings := FS;
  S := '  Hello, World  ';

  { --- string --- }
  P('Create', function: string begin Result := string.Create('x', 3) + string.Create(['a', 'b', 'c'], 1, 2); end);
  P('CompareMore', function: string begin Result := IntToStr(Sgn(string.Compare('a', 'B'))) + IntToStr(Sgn(string.Compare('a10', 'a9', [coDigitAsNumbers]))) + IntToStr(Sgn(string.Compare('ab', 'abc'))) + IntToStr(Sgn(string.Compare('', 'a'))) + IntToStr(Sgn(string.Compare('', ''))) + IntToStr(Sgn(string.Compare('xBc', 1, 'yaB', 1, 2))) + IntToStr(Sgn(string.Compare('xBc', 1, 'yab', 1, 2, True))); end);
  P('Compare', function: string begin Result := IntToStr(Sgn(string.Compare('abc', 'ABD'))) + IntToStr(Sgn(string.Compare('abc', 'ABC', True))) +
    IntToStr(Sgn(string.Compare('xabc', 1, 'yabd', 1, 2))) + IntToStr(Sgn(string.Compare('a', 'B', [coIgnoreCase]))); end);
  P('CompareOrdinal', function: string begin Result := IntToStr(Sgn(string.CompareOrdinal('a', 'B'))) + IntToStr(Sgn(string.CompareOrdinal('abc', 1, 'xbc', 1, 2))); end);
  P('CompareText', function: string begin Result := IntToStr(Sgn(string.CompareText('abc', 'ABC'))) + IntToStr(Sgn(string.CompareText('a', 'b'))); end);
  P('Parse', function: string begin Result := string.Parse(42) + ' ' + string.Parse(Int64(-7)) + ' ' + string.Parse(True) + ' ' + string.Parse(1.5); end);
  P('ToInteger', function: string begin Result := IntToStr('123'.ToInteger) + ' ' + IntToStr(string.ToInteger(' 5')); end);
  P('ToIntegerBad', function: string begin Result := IntToStr('12a'.ToInteger); end);
  P('ToInt64', function: string begin Result := IntToStr('9000000000'.ToInt64); end);
  P('ToBoolean', function: string begin Result := B('True'.ToBoolean) + B(Str('0').ToBoolean) + B('-1'.ToBoolean); end);
  P('ToBooleanBad', function: string begin Result := B('yes'.ToBoolean); end);
  P('ToDouble', function: string begin Result := FloatToStr('1.25'.ToDouble) + ' ' + FloatToStr(Str('3').ToSingle) + ' ' + FloatToStr('2.5E3'.ToExtended); end);
  P('LowerUpper', function: string begin Result := string.LowerCase('AbC') + string.UpperCase('aBc') + 'ÄÖ'.ToLower + 'äö'.ToUpper + 'Straße İ'.ToUpper + 'ΑΒΓ'.ToLower + 'Ab'.ToLowerInvariant + 'aB'.ToUpperInvariant; end);
  P('CompareTo', function: string begin Result := IntToStr(Sgn(Str('b').CompareTo('a'))) + IntToStr(Sgn(Str('a').CompareTo('a'))); end);
  P('Contains', function: string begin Result := B(S.Contains('World')) + B(S.Contains('world')) + B(S.Contains('')); end);
  P('Copy', function: string begin Result := string.Copy('abc'); end);
  P('CopyTo', function: string
    var
      LChars: TArray<Char>;
    begin
      SetLength(LChars, 5);
      FillChar(LChars[0], 10, Ord('-'));
      'abcdef'.CopyTo(1, LChars, 1, 3);
      Result := string.Create(LChars);
    end);
  P('CountChar', function: string begin Result := IntToStr('banana'.CountChar('a')); end);
  P('DeQuoted', function: string begin Result := '''it''''s'''.DeQuotedString + '|' + '"a""b"'.DeQuotedString('"') + '|' + 'plain'.DeQuotedString + '|' + ''''''.DeQuotedString + '|' + '''a'.DeQuotedString; end);
  P('EndsText', function: string begin Result := B(string.EndsText('LO', 'hello')) + B(string.EndsText('x', 'hello')) + B(string.EndsText('', 'hello')) + B(string.StartsText('HE', 'hello')) + B(string.StartsText('', 'x')) + B(string.StartsText('xy', 'x')); end);
  P('EndsWith', function: string begin Result := B('hello'.EndsWith('llo')) + B('hello'.EndsWith('LLO')) + B('hello'.EndsWith('LLO', True)) + B('hello'.EndsWith('')); end);
  P('Equals', function: string begin Result := B(Str('a').Equals('a')) + B(string.Equals('a', 'A')); end);
  P('Format', function: string begin Result := string.Format('%d-%s', [5, 'x']); end);
  P('IndexOf', function: string begin Result := IntToStr('hello'.IndexOf('l')) + ' ' + IntToStr('hello'.IndexOf('l', 3)) + ' ' +
    IntToStr('hello'.IndexOf('l', 0, 2)) + ' ' + IntToStr('hello'.IndexOf('lo')) + ' ' + IntToStr('hello'.IndexOf('z')) + ' ' +
    IntToStr('hello'.IndexOf('')) + ' ' + IntToStr('hello'.IndexOf('l', 9)); end);
  P('IndexOfAny', function: string begin Result := IntToStr('hello'.IndexOfAny(['o', 'l'])) + ' ' + IntToStr('hello'.IndexOfAny(['o', 'l'], 4)) + ' ' +
    IntToStr('hello'.IndexOfAny(['z'])); end);
  P('IndexOfAnyUnquoted', function: string begin Result := IntToStr('"a,b",c'.IndexOfAnyUnquoted([','], '"', '"')); end);
  P('Insert', function: string begin Result := 'hello'.Insert(2, 'XX') + ' ' + 'hello'.Insert(99, 'Z'); end);
  P('IsDelimiter', function: string begin Result := B('a,b'.IsDelimiter(',', 1)) + B('a,b'.IsDelimiter(',', 0)); end);
  P('IsEmpty', function: string begin Result := B(''.IsEmpty) + B(string.IsNullOrEmpty('')) + B(string.IsNullOrWhiteSpace(' '#9)) + B(string.IsNullOrWhiteSpace(' x')); end);
  P('Join', function: string begin Result := string.Join(',', TArray<string>.Create('a', 'b', 'c')) + ' ' + string.Join('-', TArray<string>.Create('a', 'b', 'c', 'd'), 1, 2); end);
  P('LastDelimiter', function: string begin Result := IntToStr('a.b/c.d'.LastDelimiter('./')) + ' ' + IntToStr('abc'.LastDelimiter('.')); end);
  P('LastIndexOf', function: string begin Result := IntToStr('hello'.LastIndexOf('l')) + ' ' + IntToStr('hello'.LastIndexOf('l', 2)) + ' ' +
    IntToStr('hello'.LastIndexOf('l', 4, 2)) + ' ' + IntToStr('hello'.LastIndexOf('he')) + ' ' + IntToStr('hello'.LastIndexOf('z')); end);
  P('LastIndexOfAny', function: string begin Result := IntToStr('hello'.LastIndexOfAny(['h', 'e'])) + ' ' + IntToStr('hello'.LastIndexOfAny(['l'], 2)); end);
  P('Pad', function: string begin Result := '[' + 'ab'.PadLeft(5) + '][' + 'ab'.PadRight(5, '.') + '][' + 'abcdef'.PadLeft(3) + ']'; end);
  P('Quoted', function: string begin Result := 'it''s'.QuotedString + ' ' + 'a"b'.QuotedString('"'); end);
  P('Remove', function: string begin Result := 'hello'.Remove(2) + ' ' + 'hello'.Remove(1, 2) + ' ' + 'hello'.Remove(1, 99); end);
  P('Replace', function: string begin Result := 'aAaA'.Replace('a', 'x') + ' ' + 'aAaA'.Replace('a', 'x', [rfReplaceAll, rfIgnoreCase]) + ' ' +
    'aAaA'.Replace('a', 'x', [rfIgnoreCase]) + ' ' + 'a.b.c'.Replace('.', '/'); end);
  P('Split', function: string begin Result := Arr('a,b,,c'.Split([','])) + ' ' + Arr('a,b,,c'.Split([','], TStringSplitOptions.ExcludeEmpty)) + ' ' +
    Arr('a,b,c,d'.Split([','], 2)) + ' ' + Arr('a, b;c'.Split([', ', ';'])) + ' ' + Arr('"a,b",c'.Split([','], '"')) + ' ' +
    Arr(''.Split([','])) + ' ' + Arr('a,'.Split([','])) + ' ' + Arr(',a,,'.Split([','], TStringSplitOptions.ExcludeEmpty)) + ' ' +
    Arr('a b  c'.Split([' '], TStringSplitOptions.ExcludeLastEmpty)) + ' ' + Arr('x,y,'.Split([','], TStringSplitOptions.ExcludeLastEmpty)); end);
  P('SplitQuoted', function: string begin Result := Arr('(a,b),c'.Split([','], '(', ')')) + ' ' + Arr('"a,b",,c'.Split([','], '"', '"', TStringSplitOptions.ExcludeEmpty)); end);
  P('StartsWith', function: string begin Result := B('hello'.StartsWith('he')) + B('hello'.StartsWith('HE')) + B('hello'.StartsWith('HE', True)) + B('hello'.StartsWith('')); end);
  P('Substring', function: string begin Result := 'hello'.Substring(1) + ' ' + 'hello'.Substring(1, 3) + ' ' + 'hello'.Substring(4, 9) + '|' + 'hello'.Substring(9) + '|'; end);
  P('ToCharArray', function: string begin Result := string.Create('hello'.ToCharArray) + ' ' + string.Create('hello'.ToCharArray(1, 2)); end);
  P('Trim', function: string begin Result := '[' + S.Trim + '][' + S.TrimLeft + '][' + S.TrimRight + '][' + 'xxaxx'.Trim(['x']) + '][' +
    'xxaxx'.TrimStart(['x']) + '][' + 'xxaxx'.TrimEnd(['x']) + '][' + #9' a '#13#10.Trim + ']'; end);
  P('Chars', function: string begin Result := 'hello'.Chars[0] + 'hello'.Chars[4] + IntToStr('hello'.Length); end);
  P('GetHashCodeSame', function: string begin Result := B('abc'.GetHashCode = 'abc'.GetHashCode) + B('abc'.GetHashCode <> 'abd'.GetHashCode); end);

  { --- ordinals --- }
  P('IntToString', function: string begin Result := Integer(-5).ToString + ' ' + Integer.MaxValue.ToString + ' ' + Integer.MinValue.ToString + ' ' + Byte(200).ToString; end);
  P('ToHexString', function: string begin Result := Integer(255).ToHexString + ' ' + Integer(255).ToHexString(4) + ' ' + Integer(-1).ToHexString + ' ' +
    Byte(10).ToHexString + ' ' + Word(10).ToHexString + ' ' + Int64(-1).ToHexString + ' ' + UInt64(255).ToHexString(1) + ' ' + SmallInt(-2).ToHexString; end);
  P('IntToBoolean', function: string begin Result := B(Integer(0).ToBoolean) + B(Integer(7).ToBoolean); end);
  P('IntToFloat', function: string begin Result := FloatToStr(Integer(3).ToSingle) + ' ' + FloatToStr(Integer(3).ToDouble) + ' ' + FloatToStr(Int64(3).ToExtended); end);
  P('IntParse', function: string begin Result := IntToStr(Integer.Parse('-12')) + ' ' + IntToStr(Int64.Parse('$FF')) + ' ' + IntToStr(Byte.Parse('255')); end);
  P('IntParseBad', function: string begin Result := IntToStr(Integer.Parse('x')); end);
  P('ByteParseRange', function: string begin Result := IntToStr(Byte.Parse('300')); end);
  P('ParseRange2', function: string
    var
      LByte: Byte;
      LShort: ShortInt;
    begin
      Result := B(Byte.TryParse('255', LByte)) + IntToStr(LByte) + B(Byte.TryParse('-1', LByte)) + B(ShortInt.TryParse('-128', LShort)) + IntToStr(LShort) + B(ShortInt.TryParse('128', LShort)) + IntToStr(Cardinal.Parse('4294967295')) + ' ' + IntToStr(Integer.Parse('$7FFFFFFF'));
    end);
  P('IntTryParse', function: string
    var
      LValue: Integer;
    begin
      Result := B(Integer.TryParse('77', LValue)) + IntToStr(LValue) + B(Integer.TryParse('7x', LValue));
    end);
  P('IntSize', function: string begin Result := IntToStr(Integer.Size) + IntToStr(Byte.Size) + IntToStr(Int64.Size) + IntToStr(Word.Size); end);
  P('MinMax', function: string begin Result := IntToStr(Byte.MaxValue) + ' ' + IntToStr(ShortInt.MinValue) + ' ' + IntToStr(Word.MaxValue) + ' ' +
    IntToStr(SmallInt.MinValue) + ' ' + UIntToStr(Cardinal.MaxValue) + ' ' + IntToStr(Int64.MinValue) + ' ' + UIntToStr(UInt64.MaxValue) + ' ' +
    IntToStr(NativeInt.MaxValue); end);

  { --- floats --- }
  P('FloatToString', function: string begin Result := Double(1.5).ToString + ' ' + Double(1.5).ToString(ffFixed, 15, 3) + ' ' + Single(0.1).ToString + ' ' +
    Extended(1E20).ToString + ' ' + Double(-0.0).ToString + ' ' + Double(1/3).ToString(FS); end);
  P('FloatParse', function: string begin Result := FloatToStr(Double.Parse('2.5')) + ' ' + FloatToStr(Single.Parse('1E2')) + ' ' + FloatToStr(Extended.Parse('-3.25')); end);
  P('FloatParseBad', function: string begin Result := FloatToStr(Double.Parse('abc')); end);
  P('FloatTryParse', function: string
    var
      LValue: Double;
    begin
      Result := B(Double.TryParse('1.75', LValue)) + FloatToStr(LValue) + B(Double.TryParse('z', LValue));
    end);
  P('FloatSpecial', function: string begin Result := B(Double.NaN.IsNan) + B(Double.PositiveInfinity.IsInfinity) + B(Double.NegativeInfinity.IsNegativeInfinity) +
    B(Double(1).IsPositiveInfinity) + B(Single.PositiveInfinity.IsPositiveInfinity) + ' ' + IntToStr(Ord(Double(1).SpecialType)) + IntToStr(Ord(Double.NaN.SpecialType)) +
    IntToStr(Ord(Double(-0.0).SpecialType)) + IntToStr(Ord(Double.NegativeInfinity.SpecialType)) + IntToStr(Ord(Double(-2).SpecialType)); end);
  P('FloatParts', function: string
    var
      LValue: Double;
    begin
      LValue := 6.5;
      Result := IntToStr(LValue.Exponent) + ' ' + FloatToStr(LValue.Fraction) + ' ' + UIntToStr(LValue.Mantissa) + ' ' + B(LValue.Sign) + ' ' +
        IntToStr(LValue.Exp) + ' ' + UIntToStr(LValue.Frac) + ' ' + IntToStr(LValue.Bytes[7]) + ' ' + IntToStr(LValue.Words[3]);
      LValue.BuildUp(True, UInt64(1) shl 51, 2);
      Result := Result + ' ' + FloatToStr(LValue);
      LValue.Sign := True;
      LValue.Exp := 1024;
      Result := Result + ' ' + FloatToStr(LValue);
    end);
  P('SingleParts', function: string
    var
      LValue: Single;
    begin
      LValue := -0.75;
      Result := IntToStr(LValue.Exponent) + ' ' + FloatToStr(LValue.Fraction) + ' ' + UIntToStr(LValue.Mantissa) + ' ' + B(LValue.Sign) + ' ' +
        IntToStr(LValue.Exp) + ' ' + UIntToStr(LValue.Frac) + ' ' + IntToStr(LValue.Bytes[3]);
    end);
  P('FloatConsts', function: string begin Result := FloatToStr(Single.MaxValue) + ' ' + FloatToStr(Double.Epsilon) + ' ' + FloatToStr(Double.MinValue) + ' ' +
    IntToStr(Double.Size) + IntToStr(Single.Size) + IntToStr(Extended.Size); end);

  { --- boolean, currency --- }
  P('BoolToString', function: string begin Result := True.ToString + ' ' + False.ToString(True) + ' ' + Boolean.ToString(True, TUseBoolStrs.True) + ' ' +
    IntToStr(True.ToInteger) + ' ' + IntToStr(Boolean.Size); end);
  P('BoolParse', function: string
    var
      LValue: Boolean;
    begin
      Result := B(Boolean.Parse('True')) + B(Boolean.Parse('0')) + B(Boolean.TryToParse('false', LValue)) + B(LValue) + B(Boolean.TryToParse('nope', LValue));
    end);
  P('BoolParseBad', function: string begin Result := B(Boolean.Parse('nope')); end);
  P('LongBool', function: string begin Result := LongBool(True).ToString + ' ' + IntToStr(LongBool(True).ToInteger) + ' ' + IntToStr(ByteBool(True).ToInteger); end);
  P('Currency', function: string begin Result := Currency(1.5).ToString + ' ' + CurrToStr(Currency.Parse('2.25')) + ' ' + IntToStr(Currency.Size) + ' ' + CurrToStr(Currency.MaxValue); end);

  { --- char --- }
  P('CharIs', function: string begin Result := B(Ch('a').IsLetter) + B(Ch('5').IsDigit) + B(Ch(' ').IsWhiteSpace) + B(Ch('!').IsPunctuation) + B(Ch('A').IsUpper) + B(Ch('a').IsLower) +
    B(Ch('가').IsLetter) + B(Ch('٣').IsDigit) + B(Ch('٣').IsNumber) + B(Ch(#$2028).IsSeparator) + B(Ch(#$D800).IsSurrogate) + B(Ch('+').IsSymbol) + B(Ch('_').IsLetterOrDigit) + B(Ch(#7).IsControl); end);
  P('CharTo', function: string begin Result := Ch('a').ToUpper + Ch('Q').ToLower + Ch('ß').ToUpper + Ch('İ').ToLower + FloatToStr(Ch('7').GetNumericValue) + FloatToStr(Ch('½').GetNumericValue) +
    FloatToStr(Ch('x').GetNumericValue) + FloatToStr(Ch('0').GetNumericValue) + FloatToStr(Char.GetNumericValue('a5', 1)); end);
  P('CharCategory', function: string begin Result := IntToStr(Ord(Ch('a').GetUnicodeCategory)) + ' ' + IntToStr(Ord(Ch('1').GetUnicodeCategory)) + ' ' +
    IntToStr(Ord(Ch(' ').GetUnicodeCategory)) + ' ' + IntToStr(Ord(Ch('가').GetUnicodeCategory)); end);
  P('CharUtf32', function: string begin Result := IntToStr(Length(Char.ConvertFromUtf32($1F600))) + ' ' + IntToStr(Char.ConvertToUtf32(Char.ConvertFromUtf32($1F600), 0)) + ' ' +
    B(Char.IsHighSurrogate(Char.ConvertFromUtf32($1F600), 0)); end);
  P('CharStatic', function: string begin Result := B(Char.IsLetter('abc1', 3)) + B(Char.IsDigit('abc1', 3)) + Char.ToUpper('abc') + B(Char.IsLowSurrogate(Char.ConvertFromUtf32($1F600), 1)) + B(Char.IsWhiteSpace('a b', 1)); end);

  { --- guid --- }
  P('Guid', function: string
    var
      LGuid: TGUID;
    begin
      LGuid := TGUID.Create('{11223344-5566-7788-99AA-BBCCDDEEFF00}');
      Result := LGuid.ToString + ' ' + TGUID.Empty.ToString + ' ' + IntToStr(Length(LGuid.ToByteArray())) + ' ' + IntToStr(LGuid.ToByteArray()[0]) + ' ' +
        TGUID.Create(LGuid.ToByteArray()).ToString + ' ' + B(LGuid = TGUID.Create('{11223344-5566-7788-99AA-BBCCDDEEFF00}')) + ' ' +
        TGUID.Create(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11).ToString;
    end);
  P('GuidBad', function: string begin Result := TGUID.Create('nonsense').ToString; end);
  Output.SaveToFile(ParamStr(1), TEncoding.UTF8);
end.
