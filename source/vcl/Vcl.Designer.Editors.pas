unit Vcl.Designer.Editors;

{ The component editors that open a property's editor (Delphi's "Columns Editor...", "Panels Editor..." and the
  like): the verb is the first one, so a double click opens it too. They name the property only, so a design
  package registers them for its classes without linking the editor's window - the host's (OnEditProperty). }

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Designer;
{$ENDREGION}

type
  { TGrid's and TDbGrid's }
  TColumnsEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { TStatusBar's }
  TPanelsEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { TTreeView's }
  TTreeItemsEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { TListView's: the columns, the items }
  TListViewEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { a memory dataset's fields (FieldDefs) }
  TFieldDefsEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { TQuery's: its SQL, its parameters }
  TQueryEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

  { TDatabase's connection parameters }
  TDatabaseEditor = class(TComponentEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

implementation

{$REGION 'uses'}
uses
  System.Lang;
{$ENDREGION}

resourcestring
  SVerbColumnsEditor = '열 편집기...';
  SVerbPanelsEditor = '패널 편집기...';
  SVerbItemsEditor = '항목 편집기...';
  SVerbFieldsEditor = '필드 편집기...';
  SVerbSqlEditor = 'SQL 편집기...';
  SVerbParamsEditor = '매개변수 편집기...';
  SVerbDatabaseEditor = '연결 매개변수 편집기...';

var
  Verbs: array[0..6] of TResStringItem;

function TColumnsEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TColumnsEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbColumnsEditor);
end;

function TColumnsEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'columns';
end;

procedure TColumnsEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, 'Columns');
end;

function TPanelsEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TPanelsEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbPanelsEditor);
end;

function TPanelsEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'columns';
end;

procedure TPanelsEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, 'Panels');
end;

function TTreeItemsEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TTreeItemsEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbItemsEditor);
end;

function TTreeItemsEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'tree';
end;

procedure TTreeItemsEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, 'RootNodes');
end;

function TListViewEditor.GetVerbCount: Integer;
begin
  Result := 2;
end;

function TListViewEditor.GetVerb(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then SRes(@SVerbColumnsEditor) else SRes(@SVerbItemsEditor);
end;

function TListViewEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then 'columns' else 'list-bullet';
end;

procedure TListViewEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, if AIndex = 0 then 'Columns' else 'Items');
end;

function TFieldDefsEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TFieldDefsEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbFieldsEditor);
end;

function TFieldDefsEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'field-text';
end;

procedure TFieldDefsEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, 'FieldDefs');
end;

function TQueryEditor.GetVerbCount: Integer;
begin
  Result := 2;
end;

function TQueryEditor.GetVerb(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then SRes(@SVerbSqlEditor) else SRes(@SVerbParamsEditor);
end;

function TQueryEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := if AIndex = 0 then 'file-sql' else 'tag';
end;

procedure TQueryEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, if AIndex = 0 then 'SQL' else 'Params');
end;

function TDatabaseEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TDatabaseEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SVerbDatabaseEditor);
end;

function TDatabaseEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'settings';
end;

procedure TDatabaseEditor.ExecuteVerb(AIndex: Integer);
begin
  Designer.EditProperty(Component, 'Params');
end;

initialization
  Verbs[0].Res := @SVerbColumnsEditor; Verbs[0].Name := 'SVerbColumnsEditor';
  Verbs[1].Res := @SVerbPanelsEditor; Verbs[1].Name := 'SVerbPanelsEditor';
  Verbs[2].Res := @SVerbItemsEditor; Verbs[2].Name := 'SVerbItemsEditor';
  Verbs[3].Res := @SVerbFieldsEditor; Verbs[3].Name := 'SVerbFieldsEditor';
  Verbs[4].Res := @SVerbSqlEditor; Verbs[4].Name := 'SVerbSqlEditor';
  Verbs[5].Res := @SVerbParamsEditor; Verbs[5].Name := 'SVerbParamsEditor';
  Verbs[6].Res := @SVerbDatabaseEditor; Verbs[6].Name := 'SVerbDatabaseEditor';
  SCRegisterResStrings('Vcl.Designer.Editors', Verbs);

finalization
  SCUnregisterResStrings(Verbs);

end.
