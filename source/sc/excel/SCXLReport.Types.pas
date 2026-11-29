unit SCXLReport.Types;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>
  ///   sc_xlreport.dll 반환 에러 코드
  /// </summary>
  TSCXLReportError = (
    xreSuccess            =  0,
    xreTemplateOpenFailed = -1,
    xreJsonParseFailed    = -2,
    xreOutputSaveFailed   = -3,
    xreTemplateSyntax     = -4,
    xreJsonStructure      = -5,
    xreInternal           = -6
  );

  /// <summary>
  ///   리포트 생성 실패 시 발생하는 예외
  /// </summary>
  ESCXLReportException = class(Exception)
  private
    FErrorCode: TSCXLReportError;
  public
    constructor Create(AErrorCode: TSCXLReportError; const AMessage: string);
    /// <summary>
    ///   DLL에서 반환한 에러 코드
    /// </summary>
    property ErrorCode: TSCXLReportError read FErrorCode;
  end;

implementation

constructor ESCXLReportException.Create(AErrorCode: TSCXLReportError; const AMessage: string);
begin
  inherited Create(AMessage);
  FErrorCode := AErrorCode;
end;

end.
