/// <summary>
///   크래시 엔진(<c>System.CrashReport</c>)이 앱 쪽에 묻는 콜백 자리. 값만 담는 유닛이다.
/// </summary>
/// <remarks>
///   주의: 이 유닛은 RTL 밖의 것을 쓰지 않는다. <c>System.Global</c> 이 여기에 콜백을 채우는데, 이 자리가
///   <c>System.CrashReport</c> 안에 있으면 <c>System.Global</c> 을 쓰는 모든 앱에 크래시 엔진(스택 추적·심볼 해석
///   포함)이 통째로 링크된다.
/// </remarks>
unit System.CrashHooks;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

var
  /// <summary>크래시 로그 디렉터리 제공. 미설정 시 실행파일 폴더.</summary>
  GCrashLogDirProc: TFunc<string> = nil;
  /// <summary>헤드리스/자동화 모드 판정. 미설정 시 False(모달 허용).</summary>
  GCrashAutoModeProc: TFunc<Boolean> = nil;

implementation

end.
