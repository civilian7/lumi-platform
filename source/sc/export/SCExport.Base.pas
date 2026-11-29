/// <summary>
///   포맷 라이터 공통 base. 하위는 네이티브 방식(WriteFile 또는 WriteStream) 한쪽만
///   구현하고, 반대쪽은 이 base 의 브리지가 자동 제공한다.
///   - 텍스트 포맷(CSV/JSON 등): WriteStream 오버라이드 → WriteFile 은 TFileStream 브리지
///   - xlsx(파일-네이티브): WriteFile 오버라이드 → WriteStream 은 임시파일→복사 브리지
/// </summary>
unit SCExport.Base;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  SCExport.Types;
{$ENDREGION}

type
  /// <summary>포맷 라이터 base — 파일↔스트림 브리지 제공.</summary>
  TSCExportFormatBase = class(TInterfacedObject, ISCExportFormat)
  public
    /// <summary>포맷 이름. 하위 클래스가 구현한다.</summary>
    function  FormatName: string; virtual; abstract;
    /// <summary>기본 파일 확장자. 하위 클래스가 구현한다.</summary>
    function  FileExtension: string; virtual; abstract;
    /// <summary>기본: TFileStream 을 열어 WriteStream 에 위임(텍스트 포맷용).</summary>
    procedure WriteFile(const ASource: ISCExportSource; const AFileName: string; const AOptions: TSCExportOptions); virtual;
    /// <summary>기본: 임시파일로 WriteFile 후 스트림에 복사(파일-네이티브 포맷용).</summary>
    procedure WriteStream(const ASource: ISCExportSource; AStream: TStream; const AOptions: TSCExportOptions); virtual;
  end;

implementation

procedure TSCExportFormatBase.WriteFile(const ASource: ISCExportSource; const AFileName: string; const AOptions: TSCExportOptions);
begin
  var LStream := TFileStream.Create(AFileName, fmCreate);
  try
    WriteStream(ASource, LStream, AOptions);
  finally
    LStream.Free;
  end;
end;

procedure TSCExportFormatBase.WriteStream(const ASource: ISCExportSource; AStream: TStream; const AOptions: TSCExportOptions);
begin
  { 파일-네이티브 포맷(xlsx) 브리지 — 임시파일에 쓰고 스트림으로 복사한다. }
  var LTemp := TPath.GetTempFileName;
  try
    WriteFile(ASource, LTemp, AOptions);

    var LFile := TFileStream.Create(LTemp, fmOpenRead or fmShareDenyWrite);
    try
      AStream.CopyFrom(LFile, 0);
    finally
      LFile.Free;
    end;
  finally
    TFile.Delete(LTemp);
  end;
end;

end.
