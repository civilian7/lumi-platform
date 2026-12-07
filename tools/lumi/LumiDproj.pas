unit LumiDproj;

(* Delphi's project file (.dproj, MSBuild XML) read into lumi.json: the main source (MainSource), and from the
  configuration every build shares (the PropertyGroup for $(Base), else the first without a condition) the
  defines (DCC_Define), the unit search path (DCC_UnitSearchPath), the unit scopes (DCC_Namespace), the
  optimization (DCC_Optimize) and the debug information (DCC_DebugInformation); the folders of the units the
  project names (DCCReference) join the paths. MSBuild macros ($(...)) are left out. The build stays lumi's:
  lumi.json is the one place its settings live. *)

interface

uses
  SysUtils, Classes, LumiXml, System.JsonDataObjects;

{ the .dproj's settings as lumi.json text; AWarnings: what was not carried over (macros, other configurations) }
function DprojToLumiJson(const ADproj: string; out AWarnings: TStringArray): string;

implementation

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
  var Document := ReadXmlFile(ADproj);
  var Paths := TStringList.Create;
  var Defines := TStringList.Create;
  var Scopes := TStringList.Create;
  var Skipped := TStringList.Create;
  try
    var Main := '';
    var Optimize := False;
    var DebugInfo := False;
    { the shared group: Condition "'$(Base)'!=''", else the first PropertyGroup without a condition }
    var Shared: TXmlElement := nil;
    var Plain: TXmlElement := nil;
    var Groups := Document.Descendants('PropertyGroup');
    for var Group in Groups do
    begin
      var Condition := Group.Attribute('Condition').Replace(' ', '');
      if (Condition = '''$(Base)''!=''''') and (Shared = nil) then
        Shared := Group
      else if (Condition = '') and (Plain = nil) then
        Plain := Group;
      { MainSource sits in the first group }
      if Main = '' then
        Main := Group.ChildText('MainSource');
    end;
    if Shared = nil then
      Shared := Plain;
    if Assigned(Shared) then
    begin
      AddParts(Shared.ChildText('DCC_Define'), Defines, Skipped, False);
      AddParts(Shared.ChildText('DCC_UnitSearchPath'), Paths, Skipped, True);
      AddParts(Shared.ChildText('DCC_Namespace'), Scopes, Skipped, False);
      Optimize := SameText(Shared.ChildText('DCC_Optimize'), 'true');
      var Debug := Shared.ChildText('DCC_DebugInformation');
      DebugInfo := (Debug <> '') and not SameText(Debug, 'false') and (Debug <> '0');
    end;
    { the configurations' own settings (Debug, Release): not carried over }
    for var Group in Groups do
    begin
      var Condition := Group.Attribute('Condition');
      if (Group <> Shared) and (Pos('$(Cfg_', Condition) > 0) and Assigned(Group.Child('DCC_Define')) then
        AWarnings := AWarnings + [Format('configuration %s: its defines (%s) are not in lumi.json', [Condition,
          Group.ChildText('DCC_Define')])];
    end;
    { the units the project names: their folders }
    for var Reference in Document.Descendants('DCCReference') do
    begin
      var Include := Reference.Attribute('Include');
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
    var Json := JsonObjectOf(['main', Main]);
    try
      for var Item in Paths do
        Json.A['paths'].Add(Item);
      for var Item in Defines do
        Json.A['defines'].Add(Item);
      for var Item in Scopes do
        Json.A['unitScopes'].Add(Item);
      if Optimize then
        Json.B['optimize'] := True;
      if DebugInfo then
        Json.B['debugInfo'] := True;
      Result := Json.ToJSON(False);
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
