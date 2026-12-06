unit IdeDesignApi;

{ The open API's seventh stage (ToolsAPI v2): the form designer - a form opened, its components (a tree by
  parent), added, deleted, moved and sized, their properties read and written, the selection, event handlers made
  and connected, cut, copy and paste as form text, creation and tab order; the components' verbs, a plugin's too
  (IDesignProviderServices). Commands in api\form.json, designer.json. A path names the form (its .form or its
  unit); none: the one in front, else the last one shown. }

interface

{$REGION 'uses'}
uses
  System.SysUtils, System.Classes, Vcl.WinForms;
{$ENDREGION}

type
  TIdeDesignApi = class
  public
    { the IDE's main window (a TIdeShell: Shell, in this unit's implementation) }
    ShellForm: Vcl.WinForms.TWinForm;
    constructor Create(AShell: Vcl.WinForms.TWinForm);
    procedure RegisterCommands;
  end;

implementation

{$REGION 'uses'}
uses
  System.TypInfo, System.Variants, Vcl.Base.Controls, Vcl.Designer, System.JsonDataObjects, Net.Json, Vcl.Commands, Vcl.Events, Vcl.IdeServices,
  IdeShell, IdeFormDesigner;
{$ENDREGION}

type
  { the main window as what it is (the interface cannot name TIdeShell: IdeShell uses this unit there) }
  TIdeDesignApiShell = class helper for TIdeDesignApi
    function Shell: TIdeShell; inline;
  end;

function TIdeDesignApiShell.Shell: TIdeShell;
begin
  Result := TIdeShell(ShellForm);
end;

constructor TIdeDesignApi.Create(AShell: Vcl.WinForms.TWinForm);
begin
  inherited Create;
  ShellForm := AShell;
end;

{ a property's value as text: a component by its name, an object by its class, the rest as TypInfo gives it }
function PropertyText(ATarget: TObject; AInfo: PPropInfo): string;
begin
  case AInfo^.PropType^.Kind of
    tkClass:
      begin
        var Value := GetObjectProp(ATarget, AInfo);
        if Value = nil then
          Result := ''
        else if Value is TComponent then
          Result := TComponent(Value).Name
        else
          Result := '(' + string(Value.ClassName) + ')';
      end;
    tkMethod:
      Result := '';
  else
    try
      Result := VarToStr(GetPropValue(ATarget, AInfo, True));
    except
      Result := '';
    end;
  end;
end;

procedure TIdeDesignApi.RegisterCommands;
begin
  var Shell := Self.Shell;
  var Designer := Shell.FormDesigner;

  { the design a call names (path: a .form or its unit, opened when it is not), else the one in front }
  var DesignFor := function(ACall: TCommandCall): TDesign
    begin
      var Path := ACall.ArgText('path');
      if Path <> '' then
      begin
        Path := ExpandFileName(Path);
        if not SameText(ExtractFileExt(Path), '.form') then
          Path := ChangeFileExt(Path, '.form');
        if not FileExists(Path) then
          raise Exception.Create('no form file ' + Path);
        Shell.OpenFile(Path);
        Result := Designer.OpenDesign(Path);
      end
      else
        Result := if Assigned(Designer.ActiveDesign) then Designer.ActiveDesign else Designer.LastDesign;
      if Result = nil then
        raise Exception.Create('no form is open in the designer');
    end;

  { a component of the design by its name ('' or the form's: the form) }
  var ComponentFor := function(ADesign: TDesign; const AName: string): TComponent
    begin
      if (AName = '') or SameText(AName, ADesign.Surface.Name) then
        Exit(ADesign.Surface);
      Result := ADesign.Surface.FindComponent(AName);
      if Result = nil then
        raise Exception.CreateFmt('no component %s', [AName]);
    end;

  { what the designer selects for a component: a control itself, a non-visual one's tile }
  var ControlFor := function(ADesign: TDesign; AComponent: TComponent): Vcl.Base.Controls.TControl
    begin
      if AComponent is Vcl.Base.Controls.TControl then
        Result := Vcl.Base.Controls.TControl(AComponent)
      else
        Result := Vcl.Base.Controls.TControl(ADesign.Designer.TileOf(AComponent));
      if Result = nil then
        raise Exception.CreateFmt('%s cannot be selected', [AComponent.Name]);
    end;

  { the names of a call's array argument }
  var NamesOf := function(ACall: TCommandCall; const AKey: string): TArray<string>
    begin
      Result := nil;
      { an array, or (from a plugin's interface) its JSON text }
      var Holder: TJsonObject := nil;
      if Assigned(ACall.Args) and (ACall.Args.Types[AKey] <> jdtArray) then
        Holder := ParseJsonObject('{"a":' + ACall.ArgText(AKey, '[]') + '}');
      try
        var Names: TJsonArray := nil;
        if Assigned(Holder) then
          Names := Holder.A['a']
        else if Assigned(ACall.Args) then
          Names := ACall.Args.A[AKey];
        if Assigned(Names) then
          for var Index := 0 to Names.Count - 1 do
            Result := Result + [Names.S[Index]];
      finally
        Holder.Free;
      end;
    end;

  { a design changed through the API: marked, its inspector and structure showing it }
  var Changed := procedure(ADesign: TDesign)
    begin
      ADesign.Designer.Modified;
      ADesign.Modified := True;
    end;

  RegisterCommand('form.open', function: string begin Result := 'Open a form in the designer'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      ACall.ResultDoc := JsonObjectOf(['file', Design.FileName, 'class', Design.Designed.FormClassName,
        'name', Design.Surface.Name, 'dataModule', Design.IsDataModule]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.components', function: string begin Result := 'A form''s components'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Components := TJsonArray.Create;
      for var Index := 0 to Design.Surface.ComponentCount - 1 do
      begin
        var Component := Design.Surface.Components[Index];
        var Item := JsonObjectOf(['name', Component.Name, 'class', string(Component.ClassName),
          'inherited', Design.Designer.IsInherited(Component), 'visual', Component is Vcl.Base.Controls.TControl]);
        if Component is Vcl.Base.Controls.TControl then
        begin
          var Control := Vcl.Base.Controls.TControl(Component);
          Item.S['parent'] := if Assigned(Control.Parent) and (Control.Parent <> Design.Surface) then
            Control.Parent.Name else '';
          Item.I['left'] := Round(Control.Left);
          Item.I['top'] := Round(Control.Top);
          Item.I['width'] := Round(Control.Width);
          Item.I['height'] := Round(Control.Height);
          Item.I['tabOrder'] := Control.TabOrder;
        end;
        Components.Add(Item);
      end;
      ACall.ResultDoc := JsonObjectOf(['form', Design.Surface.Name, 'components', Components]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.add', function: string begin Result := 'Add a component to a form'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var ComponentClass := GetClass(ACall.ArgText('class'));
      if not Assigned(ComponentClass) or not ComponentClass.InheritsFrom(TComponent) then
        raise Exception.CreateFmt('no component class %s', [ACall.ArgText('class')]);
      var Added: TComponent;
      if ComponentClass.InheritsFrom(Vcl.Base.Controls.TControl) then
      begin
        var Parent: Vcl.Base.Controls.TControl := nil;
        if ACall.ArgText('parent') <> '' then
        begin
          var Named := ComponentFor(Design, ACall.ArgText('parent'));
          if not (Named is Vcl.Base.Controls.TControl) then
            raise Exception.CreateFmt('%s cannot hold controls', [ACall.ArgText('parent')]);
          Parent := Vcl.Base.Controls.TControl(Named);
        end;
        Added := Design.Designer.AddControl(Vcl.Base.Controls.TControlClass(ComponentClass), Parent, ACall.ArgInt('x', 16),
          ACall.ArgInt('y', 16));
      end
      else
        Added := Design.Designer.AddComponent(TComponentClass(ComponentClass), ACall.ArgInt('x', 16),
          ACall.ArgInt('y', 16));
      if ACall.ArgText('name') <> '' then
      begin
        { a caption that was its name follows it (Delphi) }
        var OldName := Added.Name;
        var Caption := GetPropInfo(Added, 'Caption');
        var Follows := Assigned(Caption) and (Caption^.PropType^.Kind in [tkUString, tkAString, tkWString, tkSString])
          and (GetStrProp(Added, Caption) = OldName);
        Added.Name := ACall.ArgText('name');
        if Follows then
          SetStrProp(Added, Caption, Added.Name);
        Changed(Design);
      end;
      ACall.Result := Added.Name;
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.delete', function: string begin Result := 'Delete a form''s component'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component := ComponentFor(Design, ACall.ArgText('name'));
      if Component = Design.Surface then
        raise Exception.Create('the form itself cannot be deleted');
      if Design.Designer.IsInherited(Component) then
        raise Exception.CreateFmt('%s is inherited: delete it in its base form', [Component.Name]);
      Design.Designer.Select(ControlFor(Design, Component));
      if not Design.Designer.DeleteSelected then
        raise Exception.CreateFmt('%s was not deleted', [ACall.ArgText('name')]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.setBounds', function: string begin Result := 'Move and size a control'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component := ComponentFor(Design, ACall.ArgText('name'));
      if not (Component is Vcl.Base.Controls.TControl) then
        raise Exception.CreateFmt('%s is not a control', [ACall.ArgText('name')]);
      var Control := Vcl.Base.Controls.TControl(Component);
      Control.SetBounds(ACall.ArgInt('left', Round(Control.Left)), ACall.ArgInt('top', Round(Control.Top)),
        ACall.ArgInt('width', Round(Control.Width)), ACall.ArgInt('height', Round(Control.Height)));
      Changed(Design);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.getProperty', function: string begin Result := 'A component''s property'; end,
    procedure(ACall: TCommandCall)
    begin
      var Target := ComponentFor(DesignFor(ACall), ACall.ArgText('component'));
      var Info := GetPropInfo(Target, ACall.ArgText('property'));
      if Info = nil then
        raise Exception.CreateFmt('%s has no property %s', [Target.Name, ACall.ArgText('property')]);
      ACall.Result := PropertyText(Target, Info);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.properties', function: string begin Result := 'A component''s properties'; end,
    procedure(ACall: TCommandCall)
    begin
      var Target := ComponentFor(DesignFor(ACall), ACall.ArgText('component'));
      var Properties := TJsonArray.Create;
      var List: PPropList := nil;
      var Count := GetPropList(Target, List);
      try
        for var Index := 0 to Count - 1 do
          if List^[Index]^.PropType^.Kind <> tkMethod then
            Properties.Add(JsonObjectOf(['name', string(List^[Index]^.Name),
              'type', string(List^[Index]^.PropType^.Name), 'value', PropertyText(Target, List^[Index])]));
      finally
        FreeMem(List);
      end;
      ACall.ResultDoc := JsonObjectOf(['component', Target.Name, 'class', string(Target.ClassName),
        'properties', Properties]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.select', function: string begin Result := 'Select components'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Names := NamesOf(ACall, 'names');
      if Length(Names) = 0 then
        raise Exception.Create('names: the components to select');
      for var Index := 0 to High(Names) do
      begin
        var Control := ControlFor(Design, ComponentFor(Design, Names[Index]));
        if Index = 0 then
          Design.Designer.Select(Control)
        else if not Design.Designer.IsSelected(Control) then
          Design.Designer.ToggleSelection(Control);
      end;
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.selection', function: string begin Result := 'The selected components'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Names := TJsonArray.Create;
      for var Index := 0 to Design.Designer.SelectionCount - 1 do
        Names.Add(Design.Designer.ComponentOf(Design.Designer.Selection[Index]).Name);
      ACall.ResultDoc := JsonObjectOf(['names', Names]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.events', function: string begin Result := 'A form''s event handlers'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Only := ACall.ArgText('component');
      var Events := TJsonArray.Create;
      for var Index := 0 to Design.Designed.Events.Count - 1 do
      begin
        var Key := Design.Designed.Events.Names[Index];
        var Component := Copy(Key, 1, Pos('.', Key) - 1);
        if (Only = '') or SameText(Only, Component) then
          Events.Add(JsonObjectOf(['component', Component, 'event', Copy(Key, Pos('.', Key) + 1, MaxInt),
            'handler', Design.Designed.Events.ValueFromIndex[Index]]));
      end;
      var Methods := TJsonArray.Create;
      for var Method in Shell.HandlerMethods(Design) do
        Methods.Add(Method);
      ACall.ResultDoc := JsonObjectOf(['events', Events, 'methods', Methods]);
    end, 'designer', '', '', '', Shell);

  { an event of a component, checked: a method property }
  var EventOf := function(ADesign: TDesign; ACall: TCommandCall; out AComponent: TComponent): string
    begin
      AComponent := ComponentFor(ADesign, ACall.ArgText('component'));
      Result := ACall.ArgText('event');
      var Info := GetPropInfo(AComponent, Result);
      if (Info = nil) or (Info^.PropType^.Kind <> tkMethod) then
        raise Exception.CreateFmt('%s has no event %s', [AComponent.Name, Result]);
      Result := string(Info^.Name);
    end;

  RegisterCommand('form.createHandler', function: string begin Result := 'Make an event handler'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component: TComponent;
      var EventName := EventOf(Design, ACall, Component);
      Shell.CreateEventHandler(Design, Component, EventName, ACall.ArgText('method'));
      ACall.Result := Design.Designed.Events.Values[Component.Name + '.' + EventName];
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.connectHandler', function: string begin Result := 'Connect an event to a handler'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component: TComponent;
      var EventName := EventOf(Design, ACall, Component);
      var Method := ACall.ArgText('method');
      var Known := Method = '';
      for var Existing in Shell.HandlerMethods(Design) do
        Known := Known or SameText(Existing, Method);
      if not Known then
        raise Exception.CreateFmt('the form class has no method %s (form.createHandler makes one)', [Method]);
      { '' disconnects }
      var Key := Component.Name + '.' + EventName;
      if Method = '' then
      begin
        var At := Design.Designed.Events.IndexOfName(Key);
        if At >= 0 then
          Design.Designed.Events.Delete(At);
      end
      else
        Design.Designed.Events.Values[Key] := Method;
      Design.Modified := True;
      Design.Designer.Modified;
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.copy', function: string begin Result := 'The selection as form text'; end,
    procedure(ACall: TCommandCall)
    begin
      ACall.Result := DesignFor(ACall).Designer.SelectionText;
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.paste', function: string begin Result := 'Paste form text'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      if not Design.Designer.PasteText(ACall.ArgText('text')) then
        raise Exception.Create('not form text');
      var Names := TJsonArray.Create;
      for var Index := 0 to Design.Designer.SelectionCount - 1 do
        Names.Add(Design.Designer.ComponentOf(Design.Designer.Selection[Index]).Name);
      ACall.ResultDoc := JsonObjectOf(['names', Names]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.tabOrder', function: string begin Result := 'Set the tab order'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Order: TArray<Vcl.Base.Controls.TControl> := nil;
      for var Name in NamesOf(ACall, 'names') do
      begin
        var Component := ComponentFor(Design, Name);
        if not (Component is Vcl.Base.Controls.TControl) then
          raise Exception.CreateFmt('%s is not a control', [Name]);
        Order := Order + [Vcl.Base.Controls.TControl(Component)];
      end;
      for var Index := 0 to High(Order) do
        Order[Index].TabOrder := Index;
      Changed(Design);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('form.creationOrder', function: string begin Result := 'Set the creation order'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Order: TArray<TComponent> := nil;
      for var Name in NamesOf(ACall, 'names') do
        Order := Order + [ComponentFor(Design, Name)];
      Design.Designer.SetCreationOrder(Order);
      Changed(Design);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('designer.verbs', function: string begin Result := 'A component''s verbs'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component := ComponentFor(Design, ACall.ArgText('component'));
      var Verbs := TJsonArray.Create;
      var Editor := GetComponentEditor(Component, Design.Designer);
      if Assigned(Editor) then
        try
          for var Index := 0 to Editor.GetVerbCount - 1 do
            Verbs.Add(JsonObjectOf(['text', Editor.GetVerb(Index), 'plugin', False]));
        finally
          Editor.Free;
        end;
      for var Verb in PluginVerbs(ClassChainOf(Component), Component.Name) do
        Verbs.Add(JsonObjectOf(['text', Verb.Text, 'plugin', True]));
      ACall.ResultDoc := JsonObjectOf(['component', Component.Name, 'verbs', Verbs]);
    end, 'designer', '', '', '', Shell);

  RegisterCommand('designer.runVerb', function: string begin Result := 'Run a component''s verb'; end,
    procedure(ACall: TCommandCall)
    begin
      var Design := DesignFor(ACall);
      var Component := ComponentFor(Design, ACall.ArgText('component'));
      var Wanted := ACall.ArgText('verb');
      { its own verbs first (a component editor's, as the context menu has them), then the plugins' }
      var Editor := GetComponentEditor(Component, Design.Designer);
      if Assigned(Editor) then
        try
          for var Index := 0 to Editor.GetVerbCount - 1 do
            if SameText(Editor.GetVerb(Index).Replace('&', ''), Wanted.Replace('&', '')) then
            begin
              Editor.ExecuteVerb(Index);
              Exit;
            end;
        finally
          Editor.Free;
        end;
      for var Verb in PluginVerbs(ClassChainOf(Component), Component.Name) do
        if SameText(Verb.Text.Replace('&', ''), Wanted.Replace('&', '')) then
        begin
          RunPluginVerb(Verb, string(Component.ClassName), Component.Name);
          Exit;
        end;
      raise Exception.CreateFmt('%s has no verb %s', [Component.Name, Wanted]);
    end, 'designer', '', '', '', Shell);
end;

end.
