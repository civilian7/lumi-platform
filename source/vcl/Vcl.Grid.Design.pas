unit Vcl.Grid.Design;

{ TGrid's component editor, in the design package dclvclgrid: the columns editor, and the columns cleared. }

interface

{$REGION 'uses'}
uses
  Vcl.Designer.Editors;
{$ENDREGION}

type
  TGridEditor = class(TColumnsEditor)
  public
    function GetVerbCount: Integer; override;
    function GetVerb(AIndex: Integer): string; override;
    function GetVerbIcon(AIndex: Integer): string; override;
    procedure ExecuteVerb(AIndex: Integer); override;
  end;

implementation

{$REGION 'uses'}
uses
  System.Lang,
  Vcl.Grid,
  Vcl.WinControls;   { last: the helper the designer's own units use }
{$ENDREGION}

resourcestring
  SVerbClearColumns = '열 모두 지우기';

function TGridEditor.GetVerbCount: Integer;
begin
  Result := inherited GetVerbCount + 1;
end;

function TGridEditor.GetVerb(AIndex: Integer): string;
begin
  Result := if AIndex < inherited GetVerbCount then inherited GetVerb(AIndex) else SRes(@SVerbClearColumns);
end;

function TGridEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := if AIndex < inherited GetVerbCount then inherited GetVerbIcon(AIndex) else 'trash';
end;

procedure TGridEditor.ExecuteVerb(AIndex: Integer);
begin
  if AIndex < inherited GetVerbCount then
    inherited ExecuteVerb(AIndex)
  else
  begin
    var Grid := TGrid(Component);
    if Grid.Columns.Count = 0 then
      Exit;
    Grid.Columns.Clear;
    Designer.Modified;
  end;
end;

end.
