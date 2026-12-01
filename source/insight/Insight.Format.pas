unit Insight.Format;

{ lumiStudio's source formatter (Delphi's Format Source, Ctrl+D), the cautious part of it: rules that only touch
  white space, never what a line means - trailing white space, tabs in the indentation, runs of blank lines, a
  space after a comma and around := (outside strings and comments), one line break at the end. Line breaks and
  indentation levels are left as they are. }

interface

{ AText formatted (its line breaks as CRLF) }
function FormatPascal(const AText: string): string;

implementation

uses
  SysUtils;

type
  TCommentState = (csCode, csBrace, csParen);

{ one line's code parts spaced: AState carries a brace or paren-star comment across lines }
function SpaceLine(const ALine: string; var AState: TCommentState): string;
begin
  Result := '';
  var At := 1;
  while At <= Length(ALine) do
  begin
    var Ch := ALine[At];
    case AState of
      csBrace:
        begin
          Result := Result + Ch;
          if Ch = '}' then
            AState := csCode;
          Inc(At);
          Continue;
        end;
      csParen:
        begin
          Result := Result + Ch;
          if (Ch = '*') and (At < Length(ALine)) and (ALine[At + 1] = ')') then
          begin
            Result := Result + ')';
            Inc(At);
            AState := csCode;
          end;
          Inc(At);
          Continue;
        end;
    end;
    { code }
    if Ch = '''' then
    begin
      { a string to its end ('' inside it is a quote) }
      var Stop := At + 1;
      while Stop <= Length(ALine) do
      begin
        if ALine[Stop] = '''' then
        begin
          if (Stop < Length(ALine)) and (ALine[Stop + 1] = '''') then
          begin
            Inc(Stop, 2);
            Continue;
          end;
          Break;
        end;
        Inc(Stop);
      end;
      Result := Result + Copy(ALine, At, Stop - At + 1);
      At := Stop + 1;
      Continue;
    end;
    if (Ch = '/') and (At < Length(ALine)) and (ALine[At + 1] = '/') then
    begin
      Result := Result + Copy(ALine, At, MaxInt);
      Break;
    end;
    if Ch = '{' then
    begin
      AState := csBrace;
      Result := Result + Ch;
      Inc(At);
      Continue;
    end;
    if (Ch = '(') and (At < Length(ALine)) and (ALine[At + 1] = '*') then
    begin
      AState := csParen;
      Result := Result + '(*';
      Inc(At, 2);
      Continue;
    end;
    if (Ch = ':') and (At < Length(ALine)) and (ALine[At + 1] = '=') then
    begin
      { one space on each side }
      Result := Result.TrimRight + ' := ';
      Inc(At, 2);
      while (At <= Length(ALine)) and (ALine[At] = ' ') do
        Inc(At);
      Continue;
    end;
    if Ch = ',' then
    begin
      Result := Result.TrimRight + ',';
      Inc(At);
      { a space before what follows on the line }
      if (At <= Length(ALine)) and (ALine[At] <> ' ') then
        Result := Result + ' ';
      Continue;
    end;
    Result := Result + Ch;
    Inc(At);
  end;
end;

function FormatPascal(const AText: string): string;
begin
  var Lines := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  var Output: TArray<string> := nil;
  var State := csCode;
  var BlankRun := 0;
  for var Line in Lines do
  begin
    { the indentation's tabs: two spaces each }
    var Indent := 0;
    var Text := Line;
    var Lead := 1;
    if State = csCode then
    begin
      while (Lead <= Length(Text)) and CharInSet(Text[Lead], [' ', #9]) do
      begin
        Inc(Indent, if Text[Lead] = #9 then 2 else 1);
        Inc(Lead);
      end;
      Text := StringOfChar(' ', Indent) + Copy(Text, Lead, MaxInt);
    end;
    Text := SpaceLine(Text, State).TrimRight;
    { one blank line at most }
    if Text = '' then
    begin
      Inc(BlankRun);
      if BlankRun > 1 then
        Continue;
    end
    else
      BlankRun := 0;
    Output := Output + [Text];
  end;
  { no blank lines at the end }
  while (Length(Output) > 0) and (Output[High(Output)] = '') do
    SetLength(Output, Length(Output) - 1);
  Result := string.Join(#13#10, Output) + #13#10;
end;

end.
