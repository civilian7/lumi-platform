unit System.ExceptionReport.Enable;

{ The project option "reportExceptions" (Project > Options > Linker > Report unhandled exceptions): lumi adds this unit
  to the program, which turns the exception report on before the program's own code runs. }

interface

implementation

{$REGION 'uses'}
uses
  System.ExceptionReport;
{$ENDREGION}

initialization
  EnableExceptionReport;

end.
