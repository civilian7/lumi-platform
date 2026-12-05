/// <summary>
///   여러 컨트롤·대화상자가 함께 쓰는 공통 어휘 — 같은 말을 곳마다 적지 않는다.
/// </summary>
/// <remarks>
///   주의: <c>SRes(@SCommonOK)</c> 로 읽는다 — 이름으로 바로 쓰면 번역되지 않는다.
///   주의: 접근키(&amp;)는 넣지 않는다 — 자리마다 다르다. 필요한 곳이 붙인다.
///   주의: <c>System.StringsExt</c>(문자열 알고리즘)와 다른 유닛이다.
/// </remarks>
unit System.CommonStrings;

interface

resourcestring
  SCommonOK = '확인';
  SCommonCancel = '취소';
  SCommonClose = '닫기';
  SCommonYes = '예';
  SCommonNo = '아니요';
  SCommonApply = '적용';
  SCommonHelp = '도움말';
  SCommonSave = '저장';
  SCommonOpen = '열기';
  SCommonDelete = '삭제';
  SCommonRename = '이름 바꾸기';
  SCommonCopy = '복사';
  SCommonPaste = '붙여넣기';
  SCommonCut = '잘라내기';
  SCommonUndo = '실행 취소';
  SCommonRedo = '다시 실행';
  SCommonSelectAll = '모두 선택';
  SCommonFind = '찾기';
  SCommonReplace = '바꾸기';
  SCommonSettings = '설정';

implementation

end.
