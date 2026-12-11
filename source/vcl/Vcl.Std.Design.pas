unit Vcl.Std.Design;

{ The component editors of vclctrls that change the component itself (Delphi's): the page control's and a page's
  (new, next, previous, delete page), the tool bar's (new button, new separator). A double click stays the
  default event's (TDefaultEditor). In the design package dclvclctrls. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Designer, Vcl.PageControl;
{$ENDREGION}

type
  { TPageControl's, and a page's (TPageTabSheet: Delete Page too) }
  TPageControlEditor = class(TDefaultEditor)
  private
    function Pages: TPageControl;
    procedure NewPage;
    procedure ShowPage(AIndex: Integer);
    procedure DeletePage;
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure PrepareItem(AIndex: Integer; AItem: TVerbItem); override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  TToolBarEditor = class(TDefaultEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

implementation

{$REGION 'uses'}
uses
  System.SysUtils, System.Lang,
  Vcl.Bar;
{$ENDREGION}

resourcestring
  SVerbNewPage = '새 페이지';
  SVerbNextPage = '다음 페이지';
  SVerbPreviousPage = '이전 페이지';
  SVerbDeletePage = '페이지 삭제';
  SVerbNewButton = '새 단추';
  SVerbNewSeparator = '새 구분선';

var
  Verbs: array[0..5] of TResStringItem;

function TPageControlEditor.Pages: TPageControl;
begin
  Result := if Component is TPageTabSheet then TPageTabSheet(Component).PageControl else Component as TPageControl;
end;

function TPageControlEditor.GetVerbCount: Integer;
begin
  Result := if Component is TPageTabSheet then 4 else 3;
end;

function TPageControlEditor.GetVerb(AIndex: Integer): string;
begin
  case AIndex of
    0: Result := SRes(@SVerbNewPage);
    1: Result := SRes(@SVerbNextPage);
    2: Result := SRes(@SVerbPreviousPage);
  else
    Result := SRes(@SVerbDeletePage);
  end;
end;

function TPageControlEditor.GetVerbIcon(AIndex: Integer): string;
begin
  case AIndex of
    0: Result := 'add';
    1: Result := 'chevron-right';
    2: Result := 'chevron-left';
  else
    Result := 'trash';
  end;
end;

procedure TPageControlEditor.PrepareItem(AIndex: Integer; AItem: TVerbItem);
begin
  if AIndex in [1, 2] then
    AItem.Enabled := Assigned(Pages) and (Pages.PageCount > 1);
end;

procedure TPageControlEditor.ExecuteVerb(AIndex: Integer);
begin
  if Pages = nil then
    Exit;
  case AIndex of
    0: NewPage;
    1: ShowPage(Pages.ActiveTabIndex + 1);
    2: ShowPage(Pages.ActiveTabIndex - 1);
  else
    DeletePage;
  end;
end;

procedure TPageControlEditor.NewPage;
begin
  var Control := Pages;
  var Number := 1;
  while Designer.Form.FindComponent('TabSheet' + IntToStr(Number)) <> nil do
    Inc(Number);
  var Sheet := TPageTabSheet.Create(Designer.Form);
  Sheet.Name := 'TabSheet' + IntToStr(Number);
  Control.AddTabSheet(Sheet, Sheet.Name);
  Designer.Select(Sheet);
  Designer.Modified;
end;

{ AIndex around the ends (Delphi's Next Page goes from the last to the first) }
procedure TPageControlEditor.ShowPage(AIndex: Integer);
begin
  var Control := Pages;
  if Control.PageCount = 0 then
    Exit;
  Control.ActiveTabIndex := (AIndex + Control.PageCount) mod Control.PageCount;
  Designer.Select(Control.ActivePage);
  Designer.Modified;
end;

{ the page with what is on it, as the designer deletes (an inherited one stays) }
procedure TPageControlEditor.DeletePage;
begin
  var Control := Pages;
  Designer.Select(TPageTabSheet(Component));
  if Designer.DeleteSelected then
    Designer.Select(Control);
end;

function TToolBarEditor.GetVerbCount: Integer;
begin
  Result := 2;
end;

function TToolBarEditor.GetVerb(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then SRes(@SVerbNewButton) else SRes(@SVerbNewSeparator);
end;

function TToolBarEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then 'add' else 'border-left';
end;

procedure TToolBarEditor.ExecuteVerb(AIndex: Integer);
begin
  var Bar := TToolBar(Component);
  if AIndex = 0 then
  begin
    var Item := TToolItem(Bar.Items.Add);
    Item.Caption := 'Button' + IntToStr(Bar.Items.Count);
  end
  else
    Bar.AddSeparator;
  Designer.Modified;
end;

initialization
  Verbs[0].Res := @SVerbNewPage; Verbs[0].Name := 'SVerbNewPage';
  Verbs[1].Res := @SVerbNextPage; Verbs[1].Name := 'SVerbNextPage';
  Verbs[2].Res := @SVerbPreviousPage; Verbs[2].Name := 'SVerbPreviousPage';
  Verbs[3].Res := @SVerbDeletePage; Verbs[3].Name := 'SVerbDeletePage';
  Verbs[4].Res := @SVerbNewButton; Verbs[4].Name := 'SVerbNewButton';
  Verbs[5].Res := @SVerbNewSeparator; Verbs[5].Name := 'SVerbNewSeparator';
  SCRegisterResStrings('Vcl.Std.Design', Verbs);

finalization
  { the strings live in this package: off the registry before it is unloaded }
  SCUnregisterResStrings(Verbs);

end.
