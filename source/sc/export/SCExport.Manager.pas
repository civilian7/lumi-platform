/// <summary>
///   내보내기 포맷 레지스트리 + 단일 진입점. 각 포맷 유닛이 initialization 에서
///   RegisterFormat 로 자신을 등록하며(자가등록), 소비자는 포맷 이름으로 내보낸다.
/// </summary>
unit SCExport.Manager;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  SCExport.Types;
{$ENDREGION}

resourcestring
  SExportUnsupportedFormat = '지원하지 않는 내보내기 포맷: %s';

type
  /// <summary>데이터 내보내기 진입점(클래스 메서드).</summary>
  TSCDataExport = class
  strict private
    class var FFormats: TDictionary<string, ISCExportFormat>;
    class var FLock: TCriticalSection;
    class constructor Create;
    class destructor Destroy;
  public
    /// <summary>포맷 라이터 등록(이름 소문자 정규화, 덮어쓰기 허용).</summary>
    class procedure RegisterFormat(const AFormat: ISCExportFormat);
    /// <summary>등록된 포맷 이름 목록(UI 드롭다운 등).</summary>
    class function  Formats: TArray<string>;
    /// <summary>포맷 조회(없으면 nil).</summary>
    class function  FindFormat(const AName: string): ISCExportFormat;
    /// <summary>지정 포맷으로 파일 내보내기. 미지원이면 ESCExportError.</summary>
    class procedure ExportFile(const ASource: ISCExportSource; const AFormat, AFileName: string; const AOptions: TSCExportOptions);
    /// <summary>지정 포맷으로 스트림 내보내기. 미지원이면 ESCExportError.</summary>
    class procedure ExportStream(const ASource: ISCExportSource; const AFormat: string; AStream: TStream; const AOptions: TSCExportOptions);
  end;

implementation

{$REGION 'uses'}
uses
  SCLang;
{$ENDREGION}

class constructor TSCDataExport.Create;
begin
  FFormats := TDictionary<string, ISCExportFormat>.Create;
  FLock := TCriticalSection.Create;
end;

class destructor TSCDataExport.Destroy;
begin
  FFormats.Free;
  FLock.Free;
end;

class procedure TSCDataExport.RegisterFormat(const AFormat: ISCExportFormat);
begin
  if not Assigned(AFormat) then
  begin
    Exit;
  end;

  FLock.Enter;
  try
    FFormats.AddOrSetValue(AFormat.FormatName.ToLower, AFormat);
  finally
    FLock.Leave;
  end;
end;

class function TSCDataExport.Formats: TArray<string>;
begin
  FLock.Enter;
  try
    Result := FFormats.Keys.ToArray;
  finally
    FLock.Leave;
  end;
end;

class function TSCDataExport.FindFormat(const AName: string): ISCExportFormat;
begin
  FLock.Enter;
  try
    if not FFormats.TryGetValue(AName.ToLower, Result) then
    begin
      Result := nil;
    end;
  finally
    FLock.Leave;
  end;
end;

class procedure TSCDataExport.ExportFile(const ASource: ISCExportSource; const AFormat, AFileName: string; const AOptions: TSCExportOptions);
begin
  var LFmt := FindFormat(AFormat);
  if not Assigned(LFmt) then
  begin
    raise ESCExportError.Create(SRes(@SExportUnsupportedFormat, [AFormat]));
  end;

  LFmt.WriteFile(ASource, AFileName, AOptions);
end;

class procedure TSCDataExport.ExportStream(const ASource: ISCExportSource; const AFormat: string; AStream: TStream; const AOptions: TSCExportOptions);
begin
  var LFmt := FindFormat(AFormat);
  if not Assigned(LFmt) then
  begin
    raise ESCExportError.Create(SRes(@SExportUnsupportedFormat, [AFormat]));
  end;

  LFmt.WriteStream(ASource, AStream, AOptions);
end;

end.
