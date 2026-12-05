unit LumiXml;

{ A small XML reader for the tools (MSBuild's .dproj): elements, their attributes and text, the five entities
  and character references. Comments, processing instructions, CDATA and DOCTYPE are read past. No namespaces,
  no validation: what a project file needs, on the platform's RTL (FPC's DOM and XMLRead are not part of it). }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Generics.Collections;
{$ENDREGION}

type
  TXmlElement = class
  private
    FName: string;
    FText: string;
    FAttributes: TStringList;
    FChildren: TObjectList<TXmlElement>;
  public
    constructor Create(const AName: string);
    destructor Destroy; override;
    { an attribute's value ('' when it is not there) }
    function Attribute(const AName: string): string;
    { the first child of that name, nil none }
    function Child(const AName: string): TXmlElement;
    { the text of the first child of that name, trimmed ('' none) }
    function ChildText(const AName: string): string;
    { every element below this one (at any depth) of that name, in document order }
    function Descendants(const AName: string): TArray<TXmlElement>;
    property Name: string read FName;
    { the element's own text (its children's not), entities resolved }
    property Text: string read FText;
    property Children: TObjectList<TXmlElement> read FChildren;
  end;

{ the document's root element (the caller frees it); EParserError when the text is not well formed }
function ParseXml(const AText: string): TXmlElement;
function ReadXmlFile(const AFileName: string): TXmlElement;

implementation

constructor TXmlElement.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FAttributes := TStringList.Create;
  FChildren := TObjectList<TXmlElement>.Create(True);
end;

destructor TXmlElement.Destroy;
begin
  FChildren.Free;
  FAttributes.Free;
  inherited Destroy;
end;

function TXmlElement.Attribute(const AName: string): string;
begin
  var Index := FAttributes.IndexOfName(AName);
  Result := if Index < 0 then '' else FAttributes.ValueFromIndex[Index];
end;

function TXmlElement.Child(const AName: string): TXmlElement;
begin
  for var Item in FChildren do
    if Item.Name = AName then
      Exit(Item);
  Result := nil;
end;

function TXmlElement.ChildText(const AName: string): string;
begin
  var Found := Child(AName);
  Result := if Assigned(Found) then Trim(Found.Text) else '';
end;

function TXmlElement.Descendants(const AName: string): TArray<TXmlElement>;
begin
  Result := nil;
  for var Item in FChildren do
  begin
    if Item.Name = AName then
      Result := Result + [Item];
    Result := Result + Item.Descendants(AName);
  end;
end;

type
  TXmlParser = class
  private
    FText: string;
    FAt: Integer;
    procedure Fail(const AWhat: string);
    function AtEnd: Boolean;
    function StartsHere(const AWhat: string): Boolean;
    procedure SkipPast(const AEnd: string);
    procedure SkipSpace;
    function ReadName: string;
    function Decode(const AText: string): string;
    function ReadElement: TXmlElement;
  public
    constructor Create(const AText: string);
    function Parse: TXmlElement;
  end;

constructor TXmlParser.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FAt := 1;
  { the byte order mark }
  if (FText <> '') and (FText[1] = #$FEFF) then
    FAt := 2;
end;

procedure TXmlParser.Fail(const AWhat: string);
begin
  raise EParserError.CreateFmt('XML: %s at character %d', [AWhat, FAt]);
end;

function TXmlParser.AtEnd: Boolean;
begin
  Result := FAt > Length(FText);
end;

function TXmlParser.StartsHere(const AWhat: string): Boolean;
begin
  Result := Copy(FText, FAt, Length(AWhat)) = AWhat;
end;

procedure TXmlParser.SkipPast(const AEnd: string);
begin
  var Found := Pos(AEnd, FText, FAt);
  if Found = 0 then
    Fail('"' + AEnd + '" missing');
  FAt := Found + Length(AEnd);
end;

procedure TXmlParser.SkipSpace;
begin
  while not AtEnd and CharInSet(FText[FAt], [' ', #9, #10, #13]) do
    Inc(FAt);
end;

function TXmlParser.ReadName: string;
begin
  var Start := FAt;
  while not AtEnd and not CharInSet(FText[FAt], [' ', #9, #10, #13, '=', '/', '>', '<', '"', '''']) do
    Inc(FAt);
  if FAt = Start then
    Fail('a name expected');
  Result := Copy(FText, Start, FAt - Start);
end;

function TXmlParser.Decode(const AText: string): string;
begin
  if Pos('&', AText) = 0 then
    Exit(AText);
  Result := '';
  var At := 1;
  while At <= Length(AText) do
  begin
    var Semicolon := if AText[At] = '&' then Pos(';', AText, At) else 0;
    if Semicolon = 0 then
    begin
      Result := Result + AText[At];
      Inc(At);
      Continue;
    end;
    var Entity := Copy(AText, At + 1, Semicolon - At - 1);
    if Entity = 'lt' then
      Result := Result + '<'
    else if Entity = 'gt' then
      Result := Result + '>'
    else if Entity = 'amp' then
      Result := Result + '&'
    else if Entity = 'quot' then
      Result := Result + '"'
    else if Entity = 'apos' then
      Result := Result + ''''
    else if Entity.StartsWith('#x') then
      Result := Result + Char(StrToInt('$' + Copy(Entity, 3, MaxInt)))
    else if Entity.StartsWith('#') then
      Result := Result + Char(StrToInt(Copy(Entity, 2, MaxInt)))
    else
      Result := Result + '&' + Entity + ';';
    At := Semicolon + 1;
  end;
end;

{ at "<name": the element, its attributes, its content up to its end tag }
function TXmlParser.ReadElement: TXmlElement;
begin
  Inc(FAt);
  Result := TXmlElement.Create(ReadName);
  try
    repeat
      SkipSpace;
      if AtEnd then
        Fail('the tag of <' + Result.Name + '> is not closed');
      if StartsHere('/>') then
      begin
        Inc(FAt, 2);
        Exit;
      end;
      if FText[FAt] = '>' then
      begin
        Inc(FAt);
        Break;
      end;
      var AttributeName := ReadName;
      SkipSpace;
      if AtEnd or (FText[FAt] <> '=') then
        Fail('"=" expected after ' + AttributeName);
      Inc(FAt);
      SkipSpace;
      if AtEnd or not CharInSet(FText[FAt], ['"', '''']) then
        Fail('a quoted value expected for ' + AttributeName);
      var Quote := FText[FAt];
      var Close := Pos(Quote, FText, FAt + 1);
      if Close = 0 then
        Fail('the value of ' + AttributeName + ' is not closed');
      Result.FAttributes.Add(AttributeName + '=' + Decode(Copy(FText, FAt + 1, Close - FAt - 1)));
      FAt := Close + 1;
    until False;
    { the content: text, children, and what is read past }
    while True do
    begin
      if AtEnd then
        Fail('<' + Result.Name + '> is not closed');
      if StartsHere('</') then
      begin
        Inc(FAt, 2);
        var Closing := ReadName;
        if Closing <> Result.Name then
          Fail('</' + Closing + '> closes <' + Result.Name + '>');
        SkipSpace;
        if AtEnd or (FText[FAt] <> '>') then
          Fail('">" expected');
        Inc(FAt);
        Exit;
      end;
      if StartsHere('<!--') then
        SkipPast('-->')
      else if StartsHere('<![CDATA[') then
      begin
        var Start := FAt + 9;
        SkipPast(']]>');
        Result.FText := Result.FText + Copy(FText, Start, FAt - 3 - Start);
      end
      else if StartsHere('<?') then
        SkipPast('?>')
      else if FText[FAt] = '<' then
        Result.FChildren.Add(ReadElement)
      else
      begin
        var Next := Pos('<', FText, FAt);
        if Next = 0 then
          Next := Length(FText) + 1;
        Result.FText := Result.FText + Decode(Copy(FText, FAt, Next - FAt));
        FAt := Next;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TXmlParser.Parse: TXmlElement;
begin
  Result := nil;
  while not AtEnd do
  begin
    SkipSpace;
    if AtEnd then
      Break;
    if StartsHere('<?') then
      SkipPast('?>')
    else if StartsHere('<!--') then
      SkipPast('-->')
    else if StartsHere('<!') then
      SkipPast('>')
    else if FText[FAt] = '<' then
      Exit(ReadElement)
    else
      Fail('text outside the root element');
  end;
  Fail('no root element');
end;

function ParseXml(const AText: string): TXmlElement;
begin
  var Parser := TXmlParser.Create(AText);
  try
    Result := Parser.Parse;
  finally
    Parser.Free;
  end;
end;

function ReadXmlFile(const AFileName: string): TXmlElement;
begin
  var Stream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    var Bytes: TBytes;
    SetLength(Bytes, Stream.Size);
    if Length(Bytes) > 0 then
      Stream.ReadBuffer(Bytes[0], Length(Bytes));
    { MSBuild writes UTF-8 (a UTF-16 file starts with its byte order mark) }
    var Encoding: TEncoding := nil;
    var Skip := TEncoding.GetBufferEncoding(Bytes, Encoding, TEncoding.UTF8);
    Result := ParseXml(Encoding.GetString(Bytes, Skip, Length(Bytes) - Skip));
  finally
    Stream.Free;
  end;
end;

end.
