/// <summary>다른 컨트롤 안에 얹혀 「창」이 아니라 「그릇」으로 동작할 수 있는 것의 계약.</summary>
/// <remarks>
///   <para>워크스페이스·사이드바처럼 폼을 받아 얹는 쪽은 컨트롤 패키지를 모른다(<c>FBAppShell.Api.Vcl</c> 은 VCL 기본
///   클래스만 다룬다). 그래서 폼의 구체 클래스 대신 이 인터페이스로 「얹힌 모드로 바꿔라」를 말한다.</para>
///   <para>얹힌 모드: OS 캡션·테두리·시스템 메뉴가 없고, 창 이동·크기 조절·활성화 같은 창 행동을 하지 않는 순수한 자식
///   콘텐츠다.</para>
/// </remarks>
unit System.Embeddable;

interface

type
  /// <summary>얹힌 모드로 바꿀 수 있는 뷰(예: <c>TSCForm</c>).</summary>
  IEmbeddable = interface
    ['{5B0E7C3A-9D41-4F26-8A1E-3C7D2B6F9A54}']
    /// <summary>
    ///   얹힌 모드를 켜거나 끈다. 켜면 캡션·테두리가 없는 순수 자식 콘텐츠가 된다.
    /// </summary>
    /// <remarks>주의: 부모에 얹기 <b>전에</b> 부른다 — 핸들이 이미 있으면 창을 다시 만들어 자식(WebView 등)이 흔들린다.</remarks>
    procedure SetEmbedded(const AValue: Boolean);
  end;

implementation

end.
