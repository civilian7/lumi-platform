unit Insight.Docs;

{ A declaration's own words: the comment written over it (or after it on its line) - what the help shows for a
  name (F1, and the tip over it), Delphi's Help Insight. The comment as written, its markers taken away:
  brace and (* *) blocks, // and /// lines; an XML doc comment's tags (<summary>, <param name="X">) made plain. }

interface

uses
  SysUtils;

{ the comment over line ALine (from 1) of ALines - attributes ([Weak]) between them passed over; then the one
  after the declaration on its own line; '' when there is none }
function DeclarationComment(const ALines: TArray<string>; ALine: Integer): string;

implementation

{ an XML doc comment's tags as plain text: <param name="AText"> -> AText: }
function PlainXmlDoc(const AText: string): string;
begin
  Result := AText;
  var At := Pos('<param name="', Result);
  while At > 0 do
  begin
    var Close := Pos('">', Result, At);
    if Close = 0 then
      Break;
    var Name := Copy(Result, At + 13, Close - At - 13);
    Result := Copy(Result, 1, At - 1) + Name + ': ' + Copy(Result, Close + 2, MaxInt);
    At := Pos('<param name="', Result);
  end;
  for var Tag in ['<summary>', '</summary>', '</param>', '<returns>', '</returns>', '<remarks>', '</remarks>', '<para>', '</para>',
    '<c>', '</c>'] do
    Result := Result.Replace(Tag, '');
  Result := Result.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&amp;', '&');
end;

{ lines with their common indentation taken away, blank ones at the ends dropped }
function Tidy(const ALines: TArray<string>): string;
begin
  var Lines := ALines;
  while (Length(Lines) > 0) and (Trim(Lines[0]) = '') do
    Delete(Lines, 0, 1);
  while (Length(Lines) > 0) and (Trim(Lines[High(Lines)]) = '') do
    SetLength(Lines, Length(Lines) - 1);
  var Common := MaxInt;
  for var Line in Lines do
    if Trim(Line) <> '' then
    begin
      var Spaces := 0;
      while (Spaces < Length(Line)) and (Line[Spaces + 1] = ' ') do
        Inc(Spaces);
      if Spaces < Common then
        Common := Spaces;
    end;
  if Common = MaxInt then
    Common := 0;
  for var Index := 0 to High(Lines) do
    Lines[Index] := TrimRight(Copy(Lines[Index], Common + 1, MaxInt));
  Result := string.Join(sLineBreak, Lines);
end;

function DeclarationComment(const ALines: TArray<string>; ALine: Integer): string;
begin
  Result := '';
  var Index := ALine - 2;
  { attributes over it: passed over }
  while (Index >= 0) and Trim(ALines[Index]).StartsWith('[') and Trim(ALines[Index]).EndsWith(']') do
    Dec(Index);
  if (Index >= 0) and (Index < Length(ALines)) then
  begin
    var Last := Trim(ALines[Index]);
    if Last.StartsWith('//') then
    begin
      { // lines: as many as there are together }
      var Gathered: TArray<string> := nil;
      while (Index >= 0) and Trim(ALines[Index]).StartsWith('//') do
      begin
        var Text := Trim(ALines[Index]);
        while Text.StartsWith('/') do
          Delete(Text, 1, 1);
        if Text.StartsWith(' ') then
          Delete(Text, 1, 1);
        Gathered := [Text] + Gathered;
        Dec(Index);
      end;
      Result := PlainXmlDoc(Tidy(Gathered));
    end
    else if (Last.EndsWith('}') and not Last.StartsWith('{$')) or Last.EndsWith('*)') then
    begin
      { a block: up to the line it opens on }
      var Opener := if Last.EndsWith('}') then '{' else '(*';
      var Closer := if Last.EndsWith('}') then '}' else '*)';
      var Gathered: TArray<string> := nil;
      while Index >= 0 do
      begin
        var Text := ALines[Index];
        var Opens := Pos(Opener, Text);
        if Opens > 0 then
        begin
          { the code before the opener on its line (a field with its comment after it) is not the comment's }
          if Trim(Copy(Text, 1, Opens - 1)) <> '' then
            Exit('');
          Gathered := [StringOfChar(' ', Opens - 1 + Length(Opener)) + Copy(Text, Opens + Length(Opener), MaxInt)] + Gathered;
          Break;
        end;
        Gathered := [Text] + Gathered;
        Dec(Index);
      end;
      if Index < 0 then
        Exit('');
      var Joined := Tidy(Gathered);
      if Joined.EndsWith(Closer) then
        Joined := TrimRight(Copy(Joined, 1, Length(Joined) - Length(Closer)));
      Result := Trim(Tidy(Joined.Split([sLineBreak])));
    end;
  end;
  if Result <> '' then
    Exit;
  { after it on its line: Count: Integer; // the number of ... }
  if (ALine >= 1) and (ALine <= Length(ALines)) then
  begin
    var Text := ALines[ALine - 1];
    var At := Pos('//', Text);
    if (At > 0) and (Pos('''', Copy(Text, 1, At)) = 0) then
      Result := Trim(Copy(Text, At + 2, MaxInt).TrimLeft(['/']))
    else
    begin
      At := Pos('{ ', Text);
      if (At > 1) and Text.TrimRight.EndsWith('}') and (Pos('''', Copy(Text, 1, At)) = 0) then
        Result := Trim(Copy(Text.TrimRight, At + 1, Length(Text.TrimRight) - At - 1));
    end;
  end;
end;

end.
