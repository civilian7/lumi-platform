unit Vcl.TextEditor.Scroll.Shadow;

interface

{$REGION 'uses'}
uses
  Vcl.TextEditor.Shadow;
{$ENDREGION}

type
  /// <summary>수평 스크롤 가장자리 그림자. 구현은 <see cref="TTextEditorShadow"/> 공통 클래스에 있고
  ///   여기서는 <c>Visible</c> 기본값(True — 스크롤 그림자는 기본 표시)만 지정한다.</summary>
  TTextEditorScrollShadow = class(TTextEditorShadow)
  published
    property Visible default True;
  end;

implementation

end.
