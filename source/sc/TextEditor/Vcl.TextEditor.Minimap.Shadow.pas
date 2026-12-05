unit Vcl.TextEditor.Minimap.Shadow;

interface

{$REGION 'uses'}
uses
  Vcl.TextEditor.Shadow;
{$ENDREGION}

type
  /// <summary>미니맵 가장자리 그림자. 구현은 <see cref="TTextEditorShadow"/> 공통 클래스에 있고
  ///   여기서는 <c>Visible</c> 기본값(False — 미니맵 그림자는 기본 숨김)만 지정한다.</summary>
  TTextEditorMinimapShadow = class(TTextEditorShadow)
  strict protected
    function DefaultVisible: Boolean; override;
  published
    property Visible default False;
  end;

implementation

function TTextEditorMinimapShadow.DefaultVisible: Boolean;
begin
  Result := False;
end;

end.
