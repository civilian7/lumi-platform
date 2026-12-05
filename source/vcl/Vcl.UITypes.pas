/// <summary>
///   RTL 의 <c>System.UITypes</c> 와 <c>Vcl.Graphics</c> 가 가진 폰트·펜·브러시 타입을
///   <b>비스코프 이름으로 다시 여는</b> 얇은 유닛. 색은 <c>Vcl.Color</c> 가 맡는다.
/// </summary>
/// <remarks>
///   <para>주의: <b>왜 필요한가.</b> <c>System.UITypes</c> 는 <c>{$SCOPEDENUMS ON}</c> 구간에서
///   <c>TFontStyle</c> 을 선언해, 그 유닛만 <c>uses</c> 해서는 <c>fsBold</c> 를 쓸 수 없고
///   <c>TFontStyle.fsBold</c> 로 적어야 한다. <c>Vcl.Graphics</c> 가 비스코프 별칭을 다시
///   열어 주고 있었기 때문에, <b>폰트 스타일 하나 때문에 그래픽 객체와 무관한 유닛까지
///   <c>Vcl.Graphics</c> 를 물고 있었다</b>.</para>
///
///   <para>주의: <b><c>TPenStyle</c>·<c>TBrushStyle</c>·<c>TPenMode</c> 는 RTL 에 없다</b> —
///   <c>Vcl.Graphics</c> 가 원본이다. 그래서 이 유닛은 그것을 물지만, <b>소비자는 풀어
///   준다</b>. 의존이 사라진 것이 아니라 한 곳으로 모인 것이다. 그 셋을 진짜로 걷어내려면
///   <c>Vcl.Canvas</c> 의 <c>TStrokeStyle</c> 로 갈아타야 하고, 그건 별건이다.</para>
///
///   <para>여기에는 <b>별칭만</b> 둔다. 값도 동작도 원본 그대로이며, 새 타입을 만들지
///   않으므로 <c>.dfm</c> 스트리밍과 Object Inspector 가 그대로 산다.</para>
/// </remarks>
unit Vcl.UITypes;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  Vcl.Graphics;
{$ENDREGION}

type
  { ---- 폰트 (원본: System.UITypes) ---- }
  TFontStyle   = System.UITypes.TFontStyle;
  TFontStyles  = System.UITypes.TFontStyles;
  TFontName    = System.UITypes.TFontName;
  TFontCharset = System.UITypes.TFontCharset;
  TFontPitch   = System.UITypes.TFontPitch;
  TFontQuality = System.UITypes.TFontQuality;

  { ---- 펜·브러시 (원본: Vcl.Graphics — RTL 에 없다) ---- }
  TPenStyle    = Vcl.Graphics.TPenStyle;
  TPenMode     = Vcl.Graphics.TPenMode;
  TBrushStyle  = Vcl.Graphics.TBrushStyle;

const
  // 폰트 스타일
  fsBold      = System.UITypes.TFontStyle.fsBold;
  fsItalic    = System.UITypes.TFontStyle.fsItalic;
  fsUnderline = System.UITypes.TFontStyle.fsUnderline;
  fsStrikeOut = System.UITypes.TFontStyle.fsStrikeOut;

  // 폰트 피치
  fpDefault  = System.UITypes.TFontPitch.fpDefault;
  fpVariable = System.UITypes.TFontPitch.fpVariable;
  fpFixed    = System.UITypes.TFontPitch.fpFixed;

  // 폰트 품질
  fqDefault           = System.UITypes.TFontQuality.fqDefault;
  fqDraft             = System.UITypes.TFontQuality.fqDraft;
  fqProof             = System.UITypes.TFontQuality.fqProof;
  fqNonAntialiased    = System.UITypes.TFontQuality.fqNonAntialiased;
  fqAntialiased       = System.UITypes.TFontQuality.fqAntialiased;
  fqClearType         = System.UITypes.TFontQuality.fqClearType;
  fqClearTypeNatural  = System.UITypes.TFontQuality.fqClearTypeNatural;

  // 펜 스타일
  psSolid       = Vcl.Graphics.psSolid;
  psDash        = Vcl.Graphics.psDash;
  psDot         = Vcl.Graphics.psDot;
  psDashDot     = Vcl.Graphics.psDashDot;
  psDashDotDot  = Vcl.Graphics.psDashDotDot;
  psClear       = Vcl.Graphics.psClear;
  psInsideFrame = Vcl.Graphics.psInsideFrame;
  psUserStyle   = Vcl.Graphics.psUserStyle;
  psAlternate   = Vcl.Graphics.psAlternate;

  // 펜 모드
  pmBlack       = Vcl.Graphics.pmBlack;
  pmWhite       = Vcl.Graphics.pmWhite;
  pmNop         = Vcl.Graphics.pmNop;
  pmNot         = Vcl.Graphics.pmNot;
  pmCopy        = Vcl.Graphics.pmCopy;
  pmNotCopy     = Vcl.Graphics.pmNotCopy;
  pmMergePenNot = Vcl.Graphics.pmMergePenNot;
  pmMaskPenNot  = Vcl.Graphics.pmMaskPenNot;
  pmMergeNotPen = Vcl.Graphics.pmMergeNotPen;
  pmMaskNotPen  = Vcl.Graphics.pmMaskNotPen;
  pmMerge       = Vcl.Graphics.pmMerge;
  pmNotMerge    = Vcl.Graphics.pmNotMerge;
  pmMask        = Vcl.Graphics.pmMask;
  pmNotMask     = Vcl.Graphics.pmNotMask;
  pmXor         = Vcl.Graphics.pmXor;
  pmNotXor      = Vcl.Graphics.pmNotXor;

  // 브러시 스타일
  bsSolid      = Vcl.Graphics.bsSolid;
  bsClear      = Vcl.Graphics.bsClear;
  bsHorizontal = Vcl.Graphics.bsHorizontal;
  bsVertical   = Vcl.Graphics.bsVertical;
  bsFDiagonal  = Vcl.Graphics.bsFDiagonal;
  bsBDiagonal  = Vcl.Graphics.bsBDiagonal;
  bsCross      = Vcl.Graphics.bsCross;
  bsDiagCross  = Vcl.Graphics.bsDiagCross;

implementation

end.
