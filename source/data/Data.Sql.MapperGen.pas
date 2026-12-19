unit Data.Sql.MapperGen;

(* The typed face of a MyBatis mapper: a Pascal unit made from the mapper XML, one binder per statement with a
  setter per parameter (so a misspelt parameter or a wrong type is a compile error, and the editor completes the
  names). A parameter's type is what the XML says, the MyBatis way: #{city,javaType=String} (Integer, Long, String,
  Double, Boolean, Date); a parameter without it is a Variant. A foreach collection is a TArray of its item's type
  (the item's own #{one,javaType=Long}); a Long or Integer list is TArray<Int64>, any other TArray<string>.
  The unit is made from the same text the program runs, the generator stands in the dbsql package so the design
  time (the mapper dialog) and a build can both make it. *)

interface

{ The unit AUnitName for the mapper AXml: per statement a record TNamespaceIdParams with SetXxx per parameter and
  a function NamespaceId(AQuery: TQuery) that points the query at the statement and returns the record. Raises
  EMyBatisError for a mapper that does not load. }
function GenerateMapperUnit(const AXml, AUnitName: string): string;

{ A unit name for the mapper: its namespace as a Pascal name plus Mapper ('shop' -> 'ShopMapper'). }
function SuggestMapperUnitName(const AXml: string): string;

implementation

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, System.RegularExpressions, Data.Sql.MyBatis, Data.Sql.Components;
{$ENDREGION}

type
  TParamKind = (pkVariant, pkInteger, pkInt64, pkString, pkDouble, pkBoolean, pkDateTime);

function KindOfJavaType(const AJavaType: string): TParamKind;
begin
  if SameText(AJavaType, 'Integer') or SameText(AJavaType, 'Int') then
    Result := pkInteger
  else if SameText(AJavaType, 'Long') then
    Result := pkInt64
  else if SameText(AJavaType, 'String') then
    Result := pkString
  else if SameText(AJavaType, 'Double') or SameText(AJavaType, 'Float') then
    Result := pkDouble
  else if SameText(AJavaType, 'Boolean') then
    Result := pkBoolean
  else if SameText(AJavaType, 'Date') or SameText(AJavaType, 'DateTime') then
    Result := pkDateTime
  else
    Result := pkVariant;
end;

const
  PascalTypes: array[TParamKind] of string = ('Variant', 'Integer', 'Int64', 'string', 'Double', 'Boolean',
    'TDateTime');
  ParamAssignments: array[TParamKind] of string = ('Value', 'AsInteger', 'AsLargeInt', 'AsString', 'AsFloat',
    'AsBoolean', 'AsDateTime');

// The javaType written on the first #{Name,..} of the mapper text ('' when it names none).
function JavaTypeOf(const AXml, AName: string): string;
begin
  var Found := TRegEx.&Match(AXml, '#\{\s*' + TRegEx.Escape(AName) + '\s*,[^}]*?javaType\s*=\s*(\w+)',
    [roIgnoreCase]);
  if Found.Success then
    Result := Found.Groups[1].Value
  else
    Result := '';
end;

// The item alias of the foreach over collection AName ('' when it is no collection).
function ForeachItemOf(const AXml, AName: string): string;
begin
  Result := '';
  var Tags := TRegEx.Matches(AXml, '<foreach\b[^>]*>', [roIgnoreCase]);
  for var Found in Tags do
  begin
    var Collection := TRegEx.&Match(Found.Value, '\bcollection\s*=\s*"([^"]*)"');
    if Collection.Success and (Collection.Groups[1].Value = AName) then
    begin
      var Item := TRegEx.&Match(Found.Value, '\bitem\s*=\s*"([^"]*)"');
      if Item.Success then
        Exit(Item.Groups[1].Value);
      Exit('item');
    end;
  end;
end;

// A name in a Pascal identifier: parts split on dots and punctuation, each capitalised ('shop.find_all' -> ShopFindAll).
function PascalName(const AText: string): string;
begin
  Result := '';
  var Upper := True;
  for var Ch in AText do
  begin
    if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9']) then
    begin
      if Upper then
        Result := Result + UpCase(Ch)
      else
        Result := Result + Ch;
      Upper := False;
    end
    else
      Upper := True;
  end;
  if (Result <> '') and CharInSet(Result[1], ['0'..'9']) then
    Result := '_' + Result;
end;

function SuggestMapperUnitName(const AXml: string): string;
begin
  var Namespace := TRegEx.&Match(AXml, '<mapper\b[^>]*\bnamespace\s*=\s*"([^"]*)"', [roIgnoreCase]);
  Result := '';
  if Namespace.Success then
    Result := PascalName(Namespace.Groups[1].Value);
  if Result = '' then
    Result := 'Query';
  Result := Result + 'Mapper';
end;

function GenerateMapperUnit(const AXml, AUnitName: string): string;
begin
  var Mapper := TMyBatis.Create;
  try
    Mapper.LoadMapperString(AXml);
    var Types := TStringList.Create;
    var Bodies := TStringList.Create;
    var Consts := TStringList.Create;
    var Functions := TStringList.Create;
    var StatementList: TArray<string> := nil;
    try
      var Ids := TMapper.Create;
      try
        Ids.Xml.Text := AXml;
        StatementList := Ids.StatementIds;
      finally
        Ids.Free;
      end;
      for var Id in StatementList do
      begin
        if (Id = '') or not Mapper.HasStatement(Id) or (Consts.IndexOf(Format('  %sId = ''%s'';', [PascalName(Id), Id])) >= 0) then
          Continue;
        var Base := PascalName(Id);
        var Names := Mapper.StatementParamNames(Id);
        Consts.Add(Format('  %sId = ''%s'';', [Base, Id]));
        Types.Add(Format('  T%sParams = record', [Base]));
        Types.Add('  private');
        Types.Add('    FQuery: TQuery;');
        Types.Add('  public');
        Functions.Add(Format('function %s(AQuery: TQuery): T%sParams;', [Base, Base]));
        Bodies.Add(Format('function %s(AQuery: TQuery): T%sParams;', [Base, Base]));
        Bodies.Add('begin');
        Bodies.Add('  AQuery.Mapper.Active := True;');
        Bodies.Add(Format('  AQuery.Mapper.StatementId := %sId;', [Base]));
        Bodies.Add('  Result.FQuery := AQuery;');
        Bodies.Add('end;');
        Bodies.Add('');
        for var Name in Names do
        begin
          var Item := ForeachItemOf(AXml, Name);
          var Setter := 'Set' + PascalName(Name);
          if Item <> '' then
          begin
            var ItemKind := KindOfJavaType(JavaTypeOf(AXml, Item));
            var ListType := 'string';
            if ItemKind in [pkInteger, pkInt64] then
              ListType := 'Int64';
            Types.Add(Format('    procedure %s(const AValues: TArray<%s>);', [Setter, ListType]));
            Bodies.Add(Format('procedure T%sParams.%s(const AValues: TArray<%s>);', [Base, Setter, ListType]));
            Bodies.Add('begin');
            Bodies.Add(Format('  FQuery.SetParamList(''%s'', AValues);', [Name]));
            Bodies.Add('end;');
          end
          else
          begin
            var Kind := KindOfJavaType(JavaTypeOf(AXml, Name));
            Types.Add(Format('    procedure %s(const AValue: %s);', [Setter, PascalTypes[Kind]]));
            Bodies.Add(Format('procedure T%sParams.%s(const AValue: %s);', [Base, Setter, PascalTypes[Kind]]));
            Bodies.Add('begin');
            Bodies.Add(Format('  FQuery.ParamByName(''%s'').%s := AValue;', [Name, ParamAssignments[Kind]]));
            Bodies.Add('end;');
          end;
          Bodies.Add('');
        end;
        Types.Add('  end;');
        Types.Add('');
      end;

      var Text := TStringList.Create;
      try
        Text.Add('// Made from the mapper XML by Data.Sql.MapperGen - do not edit, make it again.');
        Text.Add('unit ' + AUnitName + ';');
        Text.Add('');
        Text.Add('interface');
        Text.Add('');
        Text.Add('uses');
        Text.Add('  System.SysUtils, Data.Sql.Components;');
        Text.Add('');
        Text.Add('const');
        Text.AddStrings(Consts);
        Text.Add('');
        Text.Add('type');
        Text.AddStrings(Types);
        Text.AddStrings(Functions);
        Text.Add('');
        Text.Add('implementation');
        Text.Add('');
        Text.AddStrings(Bodies);
        Text.Add('end.');
        Result := Text.Text;
      finally
        Text.Free;
      end;
    finally
      Functions.Free;
      Consts.Free;
      Bodies.Free;
      Types.Free;
    end;
  finally
    Mapper.Free;
  end;
end;

end.
