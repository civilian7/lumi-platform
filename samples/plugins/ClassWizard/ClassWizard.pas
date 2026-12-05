library ClassWizard;

{ An example IDE plugin (Ide.ToolsApi): a new item wizard. File > New > Other lists "Class Unit"; it makes a new
  unit with a class in it (its name: the argument name, else TMyClass), and F1 on ClassWizard shows how to use it.

  What it shows: IWizardServices (a command as a new item), IEditorServices (the new unit's text), IHelpServices (a
  help topic and a line in Help > About), and the wizard and the topic taken away when the plugin is unloaded.

  Build: fpc @platform.cfg -Fusource\vcl -Fusource\ToolsAPI samples\plugins\ClassWizard\ClassWizard.pas }

uses
  SysUtils, Ide.ToolsApi;

const
  CommandId = 'classWizard.newUnit';

var
  Services: IIdeServices;

type
  { a new unit (file.new.unit) with a class: its text set; the result: the class's name }
  TNewClassUnit = class(TInterfacedObject, ICommandHandler)
    function Execute(const AArgsJson: WideString): WideString; safecall;
  end;

function TNewClassUnit.Execute(const AArgsJson: WideString): WideString;
begin
  var ClassName := JsonField(AArgsJson, 'name');
  if ClassName = '' then
    ClassName := 'TMyClass';
  if not ClassName.StartsWith('T') then
    ClassName := 'T' + ClassName;

  Services.Commands.Execute('file.new.unit', '');
  var Path := JsonField(Services.Editor.Caret(''), 'path');
  var UnitName := ChangeFileExt(ExtractFileName(Path), '');
  if UnitName = '' then
    UnitName := 'Unit1';
  Services.Editor.SetText('', string.Join(sLineBreak, [
    'unit ' + UnitName + ';',
    '',
    'interface',
    '',
    'type',
    '  ' + ClassName + ' = class',
    '  public',
    '    constructor Create;',
    '    destructor Destroy; override;',
    '  end;',
    '',
    'implementation',
    '',
    'constructor ' + ClassName + '.Create;',
    'begin',
    '  inherited Create;',
    'end;',
    '',
    'destructor ' + ClassName + '.Destroy;',
    'begin',
    '  inherited Destroy;',
    'end;',
    '',
    'end.',
    '']));
  Result := '{"class":' + JsonQuote(ClassName) + ',"path":' + JsonQuote(Path) + '}';
end;

function IdePluginApiVersion: Integer; stdcall;
begin
  Result := IdeApiVersion;
end;

procedure IdePluginRegister(const AServices: IIdeServices); stdcall;
begin
  Services := AServices;
  Services.Commands.RegisterCommand(CommandId, 'Class Unit', '클래스 유닛', 'plugin',  '',
    '{"type":"object","properties":{"name":{"type":"string","description":"the class (TMyClass)"}}}',
    TNewClassUnit.Create);
  Services.Wizards.Register(CommandId, 'Class Unit', 'Lumi examples');
  Services.Help.AddTopic('ClassWizard', '# Class Unit' + #10#10 + 'File > New > Other > Class Unit: a new unit ' +
    'with a class, its constructor and destructor.', '');
  Services.Help.AddAboutLine('ClassWizard example plugin');
end;

procedure IdePluginUnregister; stdcall;
begin
  Services.Wizards.Unregister(CommandId);
  Services.Help.RemoveTopic('ClassWizard');
  Services.Help.RemoveAboutLine('ClassWizard example plugin');
  Services := nil;
end;

exports
  IdePluginApiVersion, IdePluginRegister, IdePluginUnregister;

end.
