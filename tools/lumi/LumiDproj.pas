unit LumiDproj;

(* Delphi's project file (.dproj, MSBuild XML) read into lumi.json: the main source (MainSource), and from the
  configuration every build shares (the PropertyGroup for $(Base), else the first without a condition) the
  defines (DCC_Define), the unit search path (DCC_UnitSearchPath), the unit scopes (DCC_Namespace), the
  optimization (DCC_Optimize) and the debug information (DCC_DebugInformation); the folders of the units the
  project names (DCCReference) join the paths. MSBuild macros ($(...)) are left out. The build stays lumi's:
  lumi.json is the one place its settings live. *)

interface

uses
  SysUtils, Classes, DOM, XMLRead, fpjson;

{ the .dproj's settings as lumi.json text; AWarnings: what was not carried over (macros, other configurations) }
function DprojToLumiJson(const ADproj: string; out AWarnings: TStringArray): string;

implementation

function TextOf(ANode: TDOMNode): string;
begin
  Result := if Assigned(ANode) then Trim(string(ANode.TextContent)) else '';
end;

{ a list in MSBuild's form ("a;b;$(X)"): its parts without macros (those are told) }
procedure AddParts(const AText: string; AList, ASkipped: TStringList; AIsPath: Boolean);
begin
  for var Part in AText.Split([';']) do
  begin
    var Item := Trim(Part);
    if Item = '' then
      Continue;
    if Pos('$(', Item) > 0 then
    begin
      if not Item.StartsWith('$(DCC_') then
        ASkipped.Add(Item);
      Continue;
    end;
    if AIsPath then
      Item := Item.Replace('\', '/');
    if AList.IndexOf(Item) < 0 then
      AList.Add(Item);
  end;
end;

function DprojToLumiJson(const ADproj: string; out AWarnings: TStringArray): string;
begin
  AWarnings := nil;
  var Document: TXMLDocument := nil;
  ReadXMLFile(Document, ADproj);
  var Paths := TStringList.Create;
  var Defines := TStringList.Create;
  var Scopes := TStringList.Create;
  var Skipped := TStringList.Create;
  try
    var Main := '';
    var Optimize := False;
    var DebugInfo := False;
    { the shared group: Condition "'$(Base)'!=''", else the first PropertyGroup without a condition }
    var Shared: TDOMElement := nil;
    var Plain: TDOMElement := nil;
    var Groups := Document.DocumentElement.GetElementsByTagName('PropertyGroup');
    for var Index := 0 to Groups.Count - 1 do
    begin
      var Group := TDOMElement(Groups[Index]);
      var Condition := string(Group.GetAttribute('Condition')).Replace(' ', '');
      if (Condition = '''$(Base)''!=''''') and (Shared = nil) then
        Shared := Group
      else if (Condition = '') and (Plain = nil) then
        Plain := Group;
      { MainSource sits in the first group }
      if Main = '' then
        Main := TextOf(Group.FindNode('MainSource'));
    end;
    if Shared = nil then
      Shared := Plain;
    if Assigned(Shared) then
    begin
      AddParts(TextOf(Shared.FindNode('DCC_Define')), Defines, Skipped, False);
      AddParts(TextOf(Shared.FindNode('DCC_UnitSearchPath')), Paths, Skipped, True);
      AddParts(TextOf(Shared.FindNode('DCC_Namespace')), Scopes, Skipped, False);
      Optimize := SameText(TextOf(Shared.FindNode('DCC_Optimize')), 'true');
      var Debug := TextOf(Shared.FindNode('DCC_DebugInformation'));
      DebugInfo := (Debug <> '') and not SameText(Debug, 'false') and (Debug <> '0');
    end;
    { the configurations' own settings (Debug, Release): not carried over }
    for var Index := 0 to Groups.Count - 1 do
    begin
      var Group := TDOMElement(Groups[Index]);
      var Condition := string(Group.GetAttribute('Condition'));
      if (Group <> Shared) and (Pos('$(Cfg_', Condition) > 0) and Assigned(Group.FindNode('DCC_Define')) then
        AWarnings := AWarnings + [Format('configuration %s: its defines (%s) are not in lumi.json', [Condition,
          TextOf(Group.FindNode('DCC_Define'))])];
    end;
    { the units the project names: their folders }
    var References := Document.DocumentElement.GetElementsByTagName('DCCReference');
    for var Index := 0 to References.Count - 1 do
    begin
      var Include := string(TDOMElement(References[Index]).GetAttribute('Include'));
      var Folder := ExtractFilePath(Include).Replace('\', '/');
      if (Folder <> '') and (Paths.IndexOf(ExcludeTrailingPathDelimiter(Folder)) < 0) and (Paths.IndexOf(Folder) < 0) then
        Paths.Add(Folder.TrimRight(['/']));
    end;
    if Main = '' then
      Main := ChangeFileExt(ExtractFileName(ADproj), '.dpr');
    if Paths.IndexOf('.') < 0 then
      Paths.Insert(0, '.');
    for var Item in Skipped do
      AWarnings := AWarnings + ['MSBuild macro left out: ' + Item];
    var Json := TJSONObject.Create(['main', Main]);
    try
      var List := TJSONArray.Create;
      for var Item in Paths do
        List.Add(Item);
      Json.Add('paths', List);
      if Defines.Count > 0 then
      begin
        List := TJSONArray.Create;
        for var Item in Defines do
          List.Add(Item);
        Json.Add('defines', List);
      end;
      if Scopes.Count > 0 then
      begin
        List := TJSONArray.Create;
        for var Item in Scopes do
          List.Add(Item);
        Json.Add('unitScopes', List);
      end;
      if Optimize then
        Json.Add('optimize', True);
      if DebugInfo then
        Json.Add('debugInfo', True);
      Result := Json.FormatJSON;
    finally
      Json.Free;
    end;
  finally
    Skipped.Free;
    Scopes.Free;
    Defines.Free;
    Paths.Free;
    Document.Free;
  end;
end;

end.
