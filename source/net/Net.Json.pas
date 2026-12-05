unit Net.Json;

{ The platform's JSON: objects, arrays, values; parse and write (SC's JSON, JsonDataObjects - its
  names are exported: TJsonObject, TJsonArray, TJsonBaseObject ...), and short ways to build a
  document in one expression:

    JsonObjectOf(['id', Command.Id, 'line', 3, 'ok', True, 'items', JsonArrayOf([1, 2])])

  A value is a string, a number, a Boolean, nil (null), a Variant, or a TJsonObject / TJsonArray -
  which the new document then owns. }

interface

uses
  export System.JsonDataObjects;

function JsonObjectOf(const APairs: array of const): TJsonObject;
function JsonArrayOf(const AItems: array of const): TJsonArray;
{ text as a JSON document (object or array); nil when it is empty or not one }
function ParseJsonObject(const AText: string): TJsonObject;
function ParseJsonArray(const AText: string): TJsonArray;
{ a value as JSON text: "a string" (escaped), a number, true/false, null }
function JsonValueText(const AValue: Variant): string;

implementation

uses
  SysUtils, Variants;

{ a Variant into a document by its kind (the library does not know FPC's Unicode string variant) }
procedure SetVariant(AObject: TJsonObject; const AName: string; const AValue: Variant);
begin
  if VarIsNull(AValue) or VarIsEmpty(AValue) then
    AObject.O[AName] := nil
  else if VarIsStr(AValue) then
    AObject.S[AName] := string(AValue)
  else if VarIsType(AValue, varBoolean) then
    AObject.B[AName] := Boolean(AValue)
  else if VarIsOrdinal(AValue) then
    AObject.L[AName] := Int64(AValue)
  else if VarIsFloat(AValue) then
    AObject.F[AName] := Double(AValue)
  else
    AObject.S[AName] := VarToStr(AValue);
end;

procedure AddVariant(AArray: TJsonArray; const AValue: Variant);
begin
  if VarIsNull(AValue) or VarIsEmpty(AValue) then
    AArray.AddObject(nil)
  else if VarIsStr(AValue) then
    AArray.Add(string(AValue))
  else if VarIsType(AValue, varBoolean) then
    AArray.Add(Boolean(AValue))
  else if VarIsOrdinal(AValue) then
    AArray.Add(Int64(AValue))
  else if VarIsFloat(AValue) then
    AArray.Add(Double(AValue))
  else
    AArray.Add(VarToStr(AValue));
end;

function TextOf(const AValue: TVarRec): string;
begin
  case AValue.VType of
    vtUnicodeString: Result := string(UnicodeString(AValue.VUnicodeString));
    vtAnsiString: Result := string(AnsiString(AValue.VAnsiString));
    vtWideString: Result := string(WideString(AValue.VWideString));
    vtString: Result := string(AValue.VString^);
    vtChar: Result := string(AValue.VChar);
    vtWideChar: Result := AValue.VWideChar;
    vtPChar: Result := string(AnsiString(AValue.VPChar));
    vtPWideChar: Result := AValue.VPWideChar;
  else
    raise EJsonException.Create('JsonObjectOf: a name must be a string');
  end;
end;

procedure SetValue(AObject: TJsonObject; const AName: string; const AValue: TVarRec);
begin
  case AValue.VType of
    vtInteger: AObject.I[AName] := AValue.VInteger;
    vtInt64: AObject.L[AName] := AValue.VInt64^;
    vtQWord: AObject.U[AName] := AValue.VQWord^;
    vtBoolean: AObject.B[AName] := AValue.VBoolean;
    vtExtended: AObject.F[AName] := AValue.VExtended^;
    vtCurrency: AObject.F[AName] := AValue.VCurrency^;
    vtVariant: SetVariant(AObject, AName, AValue.VVariant^);
    vtPointer:
      if AValue.VPointer = nil then
        AObject.O[AName] := nil
      else
        raise EJsonException.CreateFmt('JsonObjectOf: %s is a pointer', [AName]);
    vtObject:
      if AValue.VObject = nil then
        AObject.O[AName] := nil
      else if AValue.VObject is TJsonObject then
        AObject.O[AName] := TJsonObject(AValue.VObject)
      else if AValue.VObject is TJsonArray then
        AObject.A[AName] := TJsonArray(AValue.VObject)
      else
        raise EJsonException.CreateFmt('JsonObjectOf: %s is a %s', [AName, AValue.VObject.ClassName]);
  else
    AObject.S[AName] := TextOf(AValue);
  end;
end;

procedure AddValue(AArray: TJsonArray; const AValue: TVarRec);
begin
  case AValue.VType of
    vtInteger: AArray.Add(AValue.VInteger);
    vtInt64: AArray.Add(AValue.VInt64^);
    vtQWord: AArray.Add(AValue.VQWord^);
    vtBoolean: AArray.Add(AValue.VBoolean);
    vtExtended: AArray.Add(Double(AValue.VExtended^));
    vtCurrency: AArray.Add(Double(AValue.VCurrency^));
    vtVariant: AddVariant(AArray, AValue.VVariant^);
    vtPointer: AArray.AddObject(nil);
    vtObject:
      if AValue.VObject = nil then
        AArray.AddObject(nil)
      else if AValue.VObject is TJsonObject then
        AArray.Add(TJsonObject(AValue.VObject))
      else if AValue.VObject is TJsonArray then
        AArray.Add(TJsonArray(AValue.VObject))
      else
        raise EJsonException.CreateFmt('JsonArrayOf: a %s', [AValue.VObject.ClassName]);
  else
    AArray.Add(TextOf(AValue));
  end;
end;

function JsonObjectOf(const APairs: array of const): TJsonObject;
begin
  if Odd(Length(APairs)) then
    raise EJsonException.Create('JsonObjectOf: names and values in pairs');
  Result := TJsonObject.Create;
  try
    var Index := 0;
    while Index < High(APairs) do
    begin
      SetValue(Result, TextOf(APairs[Index]), APairs[Index + 1]);
      Inc(Index, 2);
    end;
  except
    Result.Free;
    raise;
  end;
end;

function JsonArrayOf(const AItems: array of const): TJsonArray;
begin
  Result := TJsonArray.Create;
  try
    for var Index := 0 to High(AItems) do
      AddValue(Result, AItems[Index]);
  except
    Result.Free;
    raise;
  end;
end;

function ParseJsonObject(const AText: string): TJsonObject;
begin
  Result := nil;
  if Trim(AText) = '' then
    Exit;
  try
    var Parsed := TJsonBaseObject.Parse(AText);
    if Parsed is TJsonObject then
      Result := TJsonObject(Parsed)
    else
      Parsed.Free;
  except
    on EJsonException do
      Result := nil;
  end;
end;

function ParseJsonArray(const AText: string): TJsonArray;
begin
  Result := nil;
  if Trim(AText) = '' then
    Exit;
  try
    var Parsed := TJsonBaseObject.Parse(AText);
    if Parsed is TJsonArray then
      Result := TJsonArray(Parsed)
    else
      Parsed.Free;
  except
    on EJsonException do
      Result := nil;
  end;
end;

function JsonValueText(const AValue: Variant): string;
begin
  if VarIsNull(AValue) or VarIsEmpty(AValue) then
    Exit('null');
  { a one-value array written, its brackets taken off: the library's own escaping and numbers }
  var Holder := TJsonArray.Create;
  try
    AddVariant(Holder, AValue);
    var Text := Holder.ToJSON(True);
    Result := Copy(Text, 2, Length(Text) - 2);
  finally
    Holder.Free;
  end;
end;

end.
