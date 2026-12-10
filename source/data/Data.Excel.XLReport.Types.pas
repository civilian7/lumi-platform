unit Data.Excel.XLReport.Types;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>
  ///   리포트 생성 오류 종류
  /// </summary>
  TXLReportError = (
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
  EXLReportException = class(Exception)
  private
    FErrorCode: TXLReportError;
  public
    constructor Create(AErrorCode: TXLReportError; const AMessage: string);
    /// <summary>
    ///   오류 종류
    /// </summary>
    property ErrorCode: TXLReportError read FErrorCode;
  end;

implementation

constructor EXLReportException.Create(AErrorCode: TXLReportError; const AMessage: string);
begin
  inherited Create(AMessage);
  FErrorCode := AErrorCode;
end;

end.
