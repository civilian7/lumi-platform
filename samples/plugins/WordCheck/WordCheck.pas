library WordCheck;

{ An example IDE plugin (Ide.ToolsApi): a diagnostics provider for text files (.md, .txt). The editor's problem
  marks, insight.check and the Messages show what it finds:

  - WORD1 a line longer than the limit (Tools > Options > Word Check, 100 by default),
  - WORD2 spaces at a line's end,
  - WORD3 a word twice in a row ("the the").

  What it shows: ICodeInsightProvider (diagnostics; no completions or hints), IOptionsServices (a page of its own
  in Tools > Options and the setting it keeps), and the page taken away when the plugin is unloaded.

  Build: fpc @platform.cfg -Fusource\vcl -Fusource\ToolsAPI samples\plugins\WordCheck\WordCheck.pas }

uses
  SysUtils, Ide.ToolsApi;

const
  Section = 'wordCheck';

var
  Services: IIdeServices;

{ a letter or a digit (any not ASCII counted: Korean is a word too) }
function IsWordChar(AChar: Char): Boolean;
begin
  Result := (AChar in ['0'..'9', 'A'..'Z', 'a'..'z', '_']) or (Ord(AChar) > 127);
end;

type
  TWordCheck = class(TInterfacedObject, ICodeInsightProvider)
    function Completions(const APath: WideString; ALine, AColumn: Integer; const ALineText: WideString): WideString; safecall;
    function Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString; safecall;
    function Diagnostics(const APath, AText: WideString): WideString; safecall;
  end;

function TWordCheck.Completions(const APath: WideString; ALine, AColumn: Integer;
  const ALineText: WideString): WideString;
begin
  Result := '[]';
end;

function TWordCheck.Hover(const APath: WideString; ALine, AColumn: Integer; const AWord: WideString): WideString;
begin
  Result := '';
end;

function TWordCheck.Diagnostics(const APath, AText: WideString): WideString;
begin
  var Limit := StrToIntDef(Services.Options.Setting(Section, 'maxLength'), 100);
  if Limit <= 0 then
    Limit := 100;
  var Found := '';
  var Add := procedure(ALine, AColumn: Integer; const ACode, AMessage: string)
    begin
      Found := Found + (if Found <> '' then ',' else '') + Format('{"line":%d,"column":%d,"severity":"warning",' +
        '"code":%s,"message":%s}', [ALine, AColumn, JsonQuote(ACode), JsonQuote(AMessage)]);
    end;

  var Lines := string(AText).Replace(#13, '').Split([#10]);
  for var Index := 0 to High(Lines) do
  begin
    var Line := Lines[Index];
    if Length(Line) > Limit then
      Add(Index + 1, Limit + 1, 'WORD1', Format('line longer than %d', [Limit]));
    if (Line <> '') and (Line[Length(Line)] = ' ') then
      Add(Index + 1, Length(TrimRight(Line)) + 1, 'WORD2', 'spaces at the end');

    { the words, each with where it starts }
    var Previous := '';
    var Word := '';
    var WordAt := 0;
    for var Column := 1 to Length(Line) + 1 do
      if (Column <= Length(Line)) and IsWordChar(Line[Column]) then
      begin
        if Word = '' then
          WordAt := Column;
        Word := Word + Line[Column];
      end
      else if Word <> '' then
      begin
        if SameText(Word, Previous) then
          Add(Index + 1, WordAt, 'WORD3', Format('"%s" twice', [Word]));
        Previous := Word;
        Word := '';
      end;
  end;
  Result := '[' + Found + ']';
end;

function IdePluginApiVersion: Integer; stdcall;
begin
  Result := IdeApiVersion;
end;

procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
begin
  Services := AServices;
  Services.InsightProviders.RegisterProvider('.md, .txt', TWordCheck.Create);
  Services.Options.AddPage(Section, 'Word Check', '[{"key":"maxLength","title":"Longest line","type":"integer"}]');
end;

procedure IdePluginUnregister; stdcall;
begin
  { the provider goes with the plugin; the page is the plugin's to take away }
  Services.Options.RemovePage(Section);
  Services := nil;
end;

exports
  IdePluginApiVersion, IdePluginRegister, IdePluginUnregister;

end.
