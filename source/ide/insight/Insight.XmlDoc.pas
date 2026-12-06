unit Insight.XmlDoc;

{ XML doc comments (/// lines over a declaration): the block over a declaration found, read into its parts
  (summary, parameters, result, remarks, the other tags as written), the parts written back as /// lines, and
  what a declaration asks for (a parameter each, a result for a function). The texts are the tags' inner XML as
  written: <c>, <see cref="X"/>, <para> stay as they are. }

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  TXmlDocParam = record
    Name: string;
    Text: string;
  end;

  TXmlDoc = record
    Summary: string;
    Params: TArray<TXmlDocParam>;
    Returns: string;
    Remarks: string;
    { the other tags (exception, seealso, typeparam, example ...) and loose text, lines as written (LF) }
    Others: string;
    { the text of parameter AName ('' when it has none) }
    function ParamText(const AName: string): string;
  end;

{ the /// lines right over line ALine (0-based) of ALines, attribute lines ([Weak]) between passed over: the first
  one's index and how many; False when there are none (AFirst then the line a new block goes in: over the
  attributes) }
function FindXmlDocBlock(const ALines: TArray<string>; ALine: Integer; out AFirst, ACount: Integer): Boolean;
{ /// lines into their parts; without tags all of it is the summary }
function ParseXmlDoc(const ALines: TArray<string>): TXmlDoc;
{ the parts as /// lines, AIndent before each: the summary (always, as a block), the parameters, the result
  (when it has a text or AWithReturns), the remarks, the others }
function FormatXmlDoc(const ADoc: TXmlDoc; const AIndent: string; AWithReturns: Boolean = False): TArray<string>;
{ a routine's parameter names from its signature ("(const A: string; var B, C: Integer): Boolean") and whether
  it has a result }
procedure SignatureParts(const ASignature: string; out ANames: TArray<string>; out AHasResult: Boolean);
{ ADoc fitted to a declaration: a parameter for each of ANames in their order with the text it had, then the
  ones it had that the declaration no longer has (what was written is never dropped) }
function FitXmlDoc(const ADoc: TXmlDoc; const ANames: TArray<string>): TXmlDoc;

implementation

{$REGION 'TXmlDoc'}
function TXmlDoc.ParamText(const AName: string): string;
begin
  Result := '';
  for var Param in Params do
  begin
    if SameText(Param.Name, AName) then
    begin
      Exit(Param.Text);
    end;
  end;
end;
{$ENDREGION}

{ a line of a /// comment, or a line of a doc block's text: '///' and one blank after it taken away }
function IsDocLine(const ALine: string): Boolean;
begin
  var Code := TrimLeft(ALine);
  Result := Code.StartsWith('///') and not Code.StartsWith('////');
end;

function DocLineText(const ALine: string): string;
begin
  Result := Copy(TrimLeft(ALine), 4, MaxInt);
  if Result.StartsWith(' ') then
  begin
    Delete(Result, 1, 1);
  end;

  Result := TrimRight(Result);
end;

{ an attribute line: [Weak], [Test('x')] - alone on its line }
function IsAttributeLine(const ALine: string): Boolean;
begin
  var Code := Trim(ALine);
  Result := Code.StartsWith('[') and Code.EndsWith(']');
end;

function FindXmlDocBlock(const ALines: TArray<string>; ALine: Integer; out AFirst, ACount: Integer): Boolean;
begin
  var Above := ALine - 1;
  while (Above >= 0) and IsAttributeLine(ALines[Above]) do
  begin
    Dec(Above);
  end;

  AFirst := Above + 1;
  ACount := 0;
  while (Above >= 0) and IsDocLine(ALines[Above]) do
  begin
    AFirst := Above;
    Inc(ACount);
    Dec(Above);
  end;

  Result := ACount > 0;
end;

{ a tag's inner text tidied: blank lines at the ends dropped, the lines' common indentation taken away }
function TidyText(const AText: string): string;
begin
  var Lines := AText.Replace(#13#10, #10).Split([#10]);
  while (Length(Lines) > 0) and (Trim(Lines[0]) = '') do
  begin
    Delete(Lines, 0, 1);
  end;

  while (Length(Lines) > 0) and (Trim(Lines[High(Lines)]) = '') do
  begin
    SetLength(Lines, Length(Lines) - 1);
  end;

  var Common := MaxInt;
  for var Line in Lines do
  begin
    if Trim(Line) = '' then
    begin
      Continue;
    end;

    var Spaces := Length(Line) - Length(TrimLeft(Line));
    if Spaces < Common then
    begin
      Common := Spaces;
    end;
  end;

  if Common = MaxInt then
  begin
    Common := 0;
  end;

  for var Index := 0 to High(Lines) do
  begin
    Lines[Index] := TrimRight(Copy(Lines[Index], Common + 1, MaxInt));
  end;

  Result := string.Join(#10, Lines);
end;

{ the attribute AName's value in a start tag's text ('<param name="A">' -> A) }
function AttributeValue(const ATag, AName: string): string;
begin
  Result := '';
  var At := Pos(LowerCase(AName) + '="', LowerCase(ATag));
  if At = 0 then
  begin
    Exit;
  end;

  var Start := At + Length(AName) + 2;
  var Stop := Pos('"', ATag, Start);
  if Stop > 0 then
  begin
    Result := Copy(ATag, Start, Stop - Start);
  end;
end;

function ParseXmlDoc(const ALines: TArray<string>): TXmlDoc;
begin
  Result := Default(TXmlDoc);
  var Parts: TArray<string> := nil;
  for var Line in ALines do
  begin
    Parts := Parts + [DocLineText(Line)];
  end;

  var Text := string.Join(#10, Parts);
  var Loose := '';
  var Found := False;
  var At := 1;
  while At <= Length(Text) do
  begin
    { a top-level element: <name ...> ... </name>, or <name .../> }
    if (Text[At] = '<') and (At < Length(Text)) and CharInSet(Text[At + 1], ['A'..'Z', 'a'..'z']) then
    begin
      var TagEnd := Pos('>', Text, At);
      if TagEnd = 0 then
      begin
        Break;
      end;

      var StartTag := Copy(Text, At, TagEnd - At + 1);
      var NameEnd := At + 1;
      while (NameEnd <= Length(Text)) and CharInSet(Text[NameEnd], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-', ':']) do
      begin
        Inc(NameEnd);
      end;

      var Name := LowerCase(Copy(Text, At + 1, NameEnd - At - 1));
      var Inner := '';
      var Whole: string;
      var Next: Integer;
      if StartTag.EndsWith('/>') then
      begin
        Whole := StartTag;
        Next := TagEnd + 1;
      end
      else
      begin
        var Close := Pos('</' + Name + '>', LowerCase(Text), TagEnd);
        if Close = 0 then
        begin
          { not closed: the rest is its text }
          Close := Length(Text) + 1;
          Next := Close;
        end
        else
        begin
          Next := Close + Length(Name) + 3;
        end;

        Inner := Copy(Text, TagEnd + 1, Close - TagEnd - 1);
        Whole := Copy(Text, At, Next - At);
      end;

      Found := True;
      if Name = 'summary' then
      begin
        Result.Summary := TidyText(Inner);
      end
      else if (Name = 'param') and (AttributeValue(StartTag, 'name') <> '') then
      begin
        var Param: TXmlDocParam;
        Param.Name := AttributeValue(StartTag, 'name');
        Param.Text := TidyText(Inner);
        Result.Params := Result.Params + [Param];
      end
      else if Name = 'returns' then
      begin
        Result.Returns := TidyText(Inner);
      end
      else if Name = 'remarks' then
      begin
        Result.Remarks := TidyText(Inner);
      end
      else
      begin
        Result.Others := Result.Others + Whole + #10;
      end;

      At := Next;
      Continue;
    end;

    Loose := Loose + Text[At];
    Inc(At);
  end;

  Loose := TidyText(Loose);
  if not Found then
  begin
    Result.Summary := Loose;
  end
  else if Loose <> '' then
  begin
    Result.Others := Result.Others + Loose + #10;
  end;

  Result.Others := TidyText(Result.Others);
end;

{ a tag's text as /// lines: on the tag's line when it is one short line, else a block of its own lines }
procedure AddTag(var ALines: TArray<string>; const AIndent, AStartTag, AEndTag, AText: string; ABlock: Boolean);
begin
  if not ABlock and not AText.Contains(#10) then
  begin
    ALines := ALines + [AIndent + '/// ' + AStartTag + AText + AEndTag];
    Exit;
  end;

  ALines := ALines + [AIndent + '/// ' + AStartTag];
  if AText = '' then
  begin
    ALines := ALines + [AIndent + '///   '];
  end
  else
  begin
    for var Line in AText.Split([#10]) do
    begin
      ALines := ALines + [TrimRight(AIndent + '///   ' + Line)];
    end;
  end;

  ALines := ALines + [AIndent + '/// ' + AEndTag];
end;

function FormatXmlDoc(const ADoc: TXmlDoc; const AIndent: string; AWithReturns: Boolean): TArray<string>;
begin
  Result := nil;
  AddTag(Result, AIndent, '<summary>', '</summary>', TidyText(ADoc.Summary), True);
  for var Param in ADoc.Params do
  begin
    AddTag(Result, AIndent, '<param name="' + Param.Name + '">', '</param>', TidyText(Param.Text), False);
  end;

  if AWithReturns or (Trim(ADoc.Returns) <> '') then
  begin
    AddTag(Result, AIndent, '<returns>', '</returns>', TidyText(ADoc.Returns), False);
  end;

  if Trim(ADoc.Remarks) <> '' then
  begin
    AddTag(Result, AIndent, '<remarks>', '</remarks>', TidyText(ADoc.Remarks), True);
  end;

  if Trim(ADoc.Others) <> '' then
  begin
    for var Line in TidyText(ADoc.Others).Split([#10]) do
    begin
      Result := Result + [TrimRight(AIndent + '/// ' + Line)];
    end;
  end;
end;

{ AText split at ASeparator outside (), [], <> and quotes }
function SplitOutside(const AText: string; ASeparator: Char): TArray<string>;
begin
  Result := nil;
  var Depth := 0;
  var Quoted := False;
  var Start := 1;
  for var At := 1 to Length(AText) do
  begin
    var Ch := AText[At];
    if Ch = '''' then
    begin
      Quoted := not Quoted;
    end
    else if Quoted then
    begin
      Continue;
    end
    else if CharInSet(Ch, ['(', '[', '<']) then
    begin
      Inc(Depth);
    end
    else if CharInSet(Ch, [')', ']', '>']) then
    begin
      Dec(Depth);
    end
    else if (Ch = ASeparator) and (Depth = 0) then
    begin
      Result := Result + [Copy(AText, Start, At - Start)];
      Start := At + 1;
    end;
  end;

  Result := Result + [Copy(AText, Start, MaxInt)];
end;

procedure SignatureParts(const ASignature: string; out ANames: TArray<string>; out AHasResult: Boolean);
begin
  ANames := nil;
  var Text := Trim(ASignature);
  var After := Text;
  if Text.StartsWith('(') then
  begin
    { the parameters: to the parenthesis that closes the first }
    var Depth := 0;
    var Close := 0;
    for var At := 1 to Length(Text) do
    begin
      if Text[At] = '(' then
      begin
        Inc(Depth);
      end
      else if Text[At] = ')' then
      begin
        Dec(Depth);
        if Depth = 0 then
        begin
          Close := At;
          Break;
        end;
      end;
    end;

    if Close = 0 then
    begin
      Close := Length(Text) + 1;
    end;

    var Params := Copy(Text, 2, Close - 2);
    After := Trim(Copy(Text, Close + 1, MaxInt));
    for var Group in SplitOutside(Params, ';') do
    begin
      var Head := Group;
      var Colon := Pos(':', Head);
      if Colon > 0 then
      begin
        Head := Copy(Head, 1, Colon - 1);
      end;

      Head := Trim(Head);
      { an attribute before the name ([Ref]), then the modifier }
      while Head.StartsWith('[') and (Pos(']', Head) > 0) do
      begin
        Head := Trim(Copy(Head, Pos(']', Head) + 1, MaxInt));
      end;

      for var Modifier in ['constref ', 'const ', 'var ', 'out '] do
      begin
        if LowerCase(Head).StartsWith(Modifier) then
        begin
          Head := Trim(Copy(Head, Length(Modifier) + 1, MaxInt));
        end;
      end;

      while Head.StartsWith('[') and (Pos(']', Head) > 0) do
      begin
        Head := Trim(Copy(Head, Pos(']', Head) + 1, MaxInt));
      end;

      for var Name in Head.Split([',']) do
      begin
        if IsValidIdent(Trim(Name)) then
        begin
          ANames := ANames + [Trim(Name)];
        end;
      end;
    end;
  end;

  AHasResult := After.StartsWith(':');
end;

function FitXmlDoc(const ADoc: TXmlDoc; const ANames: TArray<string>): TXmlDoc;
begin
  Result := ADoc;
  Result.Params := nil;
  for var Name in ANames do
  begin
    var Param: TXmlDocParam;
    Param.Name := Name;
    Param.Text := ADoc.ParamText(Name);
    Result.Params := Result.Params + [Param];
  end;

  for var Old in ADoc.Params do
  begin
    var Kept := False;
    for var Name in ANames do
    begin
      if SameText(Name, Old.Name) then
      begin
        Kept := True;
      end;
    end;

    if not Kept and (Trim(Old.Text) <> '') then
    begin
      Result.Params := Result.Params + [Old];
    end;
  end;
end;

end.
