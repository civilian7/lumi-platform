unit Vcl.OleControl.Design;

{ TOleControl's component editor, in the design package dclvclx: the control's property pages (its own dialog),
  its properties kept in OleData. The control is made for the dialog only (it is not run in the designer
  otherwise). }

interface

{$REGION 'uses'}
uses
  Vcl.Designer;
{$ENDREGION}

type
  TOleControlEditor = class(TComponentEditor)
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
  Vcl.OleControl;
{$ENDREGION}

resourcestring
  SOleProperties = '속성 페이지...';

function TOleControlEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

function TOleControlEditor.GetVerb(AIndex: Integer): string;
begin
  Result := SRes(@SOleProperties);
end;

function TOleControlEditor.GetVerbIcon(AIndex: Integer): string;
begin
  Result := 'settings';
end;

procedure TOleControlEditor.ExecuteVerb(AIndex: Integer);
begin
  var Control := TOleControl(Component);
  var Before := Control.OleData;
  if Control.EditProperties and (Control.OleData <> Before) then
    Designer.Modified;
end;

end.
