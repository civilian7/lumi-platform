program MenuManagerApp;

{ MenuManagerApp <report.txt>: the menu manager (a singleton) reads a JSON definition, fills a menu bar, a tool bar
  and a side menu from it, and hands the menu info on when any of their items is clicked. One line per check,
  "ok" or "FAIL"; exit code 1 when one fails. }

{$APPTYPE GUI}

uses
  SysUtils, Classes, Vcl.Base.Controls, Vcl.Base.Forms, Vcl.Bar, Vcl.BarBase, Vcl.NavView, Vcl.MenuManager,
  Vcl.MenuBinder;

const
  Definition =
    '{' +
    ' "main": [' +
    '  { "id": "file", "caption": "File", "items": [' +
    '    { "id": "file.open", "caption": "Open", "icon": "folder", "shortcut": "Ctrl+O", "screen": "open", "level": 3, "audit": true, ' +
    '"roles": [ "admin", "user" ], "meta": { "owner": "sales" } },' +
    '    { "type": "separator" },' +
    '    { "id": "file.exit", "caption": "Exit", "enabled": false } ] },' +
    '  { "id": "help", "caption": "Help" } ],' +
    ' "toolbar": [ { "ref": "file.open" }, { "type": "separator" }, { "id": "tool.find", "icon": "search", "hint": "Find" } ],' +
    ' "side": [ { "type": "group", "caption": "Work", "items": [' +
    '    { "id": "sales", "caption": "Sales", "badge": "3", "items": [ { "id": "sales.orders", "caption": "Orders" } ] },' +
    '    { "ref": "file.exit" } ] } ]' +
    '}';

type
  { opens the side menu's click, which a program reaches through the mouse }
  TNavViewProbe = class(TNavView)
  public
    procedure Click(AItem: TNavItem);
  end;

var
  Failed: Integer;
  Report: TStringList;
  Seen: string;

procedure TNavViewProbe.Click(AItem: TNavItem);
begin
  DoItemClick(AItem);
end;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  if AOk then
    Report.Add('ok ' + AName)
  else
  begin
    Report.Add('FAIL ' + AName + ': ' + ADetail);
    Inc(Failed);
  end;
end;

function Raises(const AJson: string): Boolean;
begin
  Result := False;
  try
    TMenuManager.Instance.LoadFromJson(AJson);
  except
    on EMenuError do
      Result := True;
  end;
end;

procedure Run;
begin
  var Manager := TMenuManager.Instance;
  Check('singleton: one instance', Manager = TMenuManager.Instance);

  Manager.LoadFromJson(Definition);
  Check('load: sections', (Manager.MainItems.Count = 2) and (Manager.ToolbarItems.Count = 3) and
    (Manager.SideItems.Count = 1), Format('%d %d %d', [Manager.MainItems.Count, Manager.ToolbarItems.Count,
    Manager.SideItems.Count]));
  var Open := Manager.Find('FILE.OPEN');
  Check('find: case-blind, values', (Open <> nil) and (Open.Caption = 'Open') and (Open.Shortcut = 'Ctrl+O') and
    (Open.Icon = 'folder') and (Open.Path = 'file/file.open'));
  { every key that is not a standard one is a free key-value, of any kind }
  Check('free keys: string, number, bool', (Open <> nil) and Open.Has('screen') and (Open.Str('screen') = 'open') and
    (Open.Int('level') = 3) and Open.Bool('audit'));
  Check('free keys: array and object', (Open <> nil) and (Open.Data.A['roles'].Count = 2) and
    (Open.Data.A['roles'].S[0] = 'admin') and (Open.Data.O['meta'].S['owner'] = 'sales'));
  Check('free keys: standard keys stay out', (Open <> nil) and (not Open.Has('caption')) and (not Open.Has('id')) and
    (not Open.Has('items')) and (Open.Data.Count = 5), IntToStr(Open.Data.Count));
  Check('free keys: defaults when missing', (Open <> nil) and (Open.Str('x', 'd') = 'd') and (Open.Int('x', 7) = 7) and
    Open.Bool('x', True) and (Manager.Find('help').Data.Count = 0));
  Open.Data.S['added'] := 'later';
  Check('free keys: set from code', Open.Str('added') = 'later');
  Check('ref: the same info', Manager.ToolbarItems[0] = Open);
  Check('ref: side points to main', Manager.SideItems[0].Items[1] = Manager.Find('file.exit'));
  Check('state: enabled false from the file', not Manager.Find('file.exit').Enabled);

  { handlers: the id's own first, then the general one }
  Seen := '';
  Manager.Handle('file.open',
    procedure(const AInfo: TMenuInfo; ASource: TObject)
    begin
      Seen := Seen + 'H:' + AInfo.Id + ';';
    end);
  Manager.OnClick :=
    procedure(const AInfo: TMenuInfo; ASource: TObject)
    begin
      Seen := Seen + 'G:' + AInfo.Id + ';';
    end;
  Check('click: found', Manager.Click('file.open'));
  Check('click: order', Seen = 'H:file.open;G:file.open;', Seen);
  Seen := '';
  Check('click: unknown id calls nothing', (not Manager.Click('nope')) and (Seen = ''));

  { errors keep the old definition }
  Check('error: duplicate id', Raises('{ "main": [ { "id": "a" }, { "id": "A" } ] }'));
  Check('error: unknown ref', Raises('{ "toolbar": [ { "ref": "zzz" } ] }'));
  Check('error: ref in main', Raises('{ "main": [ { "ref": "a" } ] }'));
  Check('error: bad type', Raises('{ "main": [ { "id": "a", "type": "box" } ] }'));
  Check('error: old definition kept', (Manager.Find('file.open') <> nil) and (Manager.MainItems.Count = 2));

  { controls }
  var Form := TForm.Create(nil);
  try
    var MenuBar := TMenuBar.Create(Form);
    MenuBar.Parent := Form;
    var ToolBar := TToolBar.Create(Form);
    ToolBar.Parent := Form;
    var Side := TNavViewProbe.Create(Form);
    Side.Parent := Form;
    Manager.BindMenuBar(MenuBar);
    Manager.BindToolBar(ToolBar);
    Manager.BindNavView(Side);

    Check('menu bar: filled', (MenuBar.Items.Count = 2) and (MenuBar.Items[0].Items.Count = 3) and
      (MenuBar.Items[0].Items[0].MenuId = 'file.open') and (MenuBar.Items[0].Items[0].Shortcut = 'Ctrl+O'),
      IntToStr(MenuBar.Items.Count));
    Check('menu bar: disabled item', not MenuBar.Items[0].Items[2].Enabled);
    Check('tool bar: filled', (ToolBar.Items.Count = 3) and (ToolBar.Items[0].MenuId = 'file.open') and
      (ToolBar.Items[2].MenuId = 'tool.find'), IntToStr(ToolBar.Items.Count));
    Check('side menu: filled', (Side.Items.Count >= 3) and (Side.Items[0].Kind = nikGroupHeader) and
      (Side.Items[1].MenuId = 'sales') and (Side.Items[1].Badge = '3') and (Side.Items[1].SubItems.Count = 1),
      IntToStr(Side.Items.Count));

    Seen := '';
    MenuBar.Items[0].Items[0].DoClick(nil);
    Check('menu bar click: info handed on', Seen = 'H:file.open;G:file.open;', Seen);
    Seen := '';
    ToolBar.Items[0].InvokeClickHandlers;
    Check('tool bar click: same info', Seen = 'H:file.open;G:file.open;', Seen);
    Seen := '';
    Side.Click(Side.Items[1]);
    Check('side menu click', Seen = 'G:sales;', Seen);

    Manager.SetEnabled('file.open', False);
    Check('state: bars follow', (not MenuBar.Items[0].Items[0].Enabled) and (not ToolBar.Items[0].Enabled));
    Manager.SetChecked('file.open', True);
    Check('state: checked follows', MenuBar.Items[0].Items[0].Checked);

    Manager.LoadFromJson('{ "main": [ { "id": "only", "caption": "Only" } ] }');
    Check('reload: bars rebuilt', (MenuBar.Items.Count = 1) and (MenuBar.Items[0].MenuId = 'only') and
      (ToolBar.Items.Count = 0) and (Side.Items.Count = 0), IntToStr(MenuBar.Items.Count));

    { a handler that reads the definition again: the clicked item must not be freed under its own click }
    Manager.OnClick := nil;
    Manager.Handle('only',
      procedure(const AInfo: TMenuInfo; ASource: TObject)
      begin
        Manager.LoadFromJson('{ "main": [ { "id": "second", "caption": "Second" } ] }');
      end);
    var Clicked := MenuBar.Items[0];
    Clicked.DoClick(nil);
    Check('reload in a click: deferred', (MenuBar.Items.Count = 1) and (MenuBar.Items[0] = Clicked) and
      (Clicked.MenuId = 'only'));
    Application.ProcessMessages;
    Check('reload in a click: rebuilt after', (MenuBar.Items.Count = 1) and (MenuBar.Items[0].MenuId = 'second'),
      MenuBar.Items[0].MenuId);
  finally
    Form.Free;
  end;
  Check('bars gone: manager still fine', Manager.Find('second') <> nil);
  Manager.OnClick := nil;
  Manager.Clear;
end;

begin
  Report := TStringList.Create;
  try
    Application.Initialize;
    Application.Unattended := True;
    Run;
  except
    on E: Exception do
    begin
      Report.Add('FAIL exception: ' + E.ClassName + ': ' + E.Message);
      Inc(Failed);
    end;
  end;
  if ParamCount > 0 then
    Report.SaveToFile(ParamStr(1));
  ExitCode := if Failed > 0 then 1 else 0;
end.
