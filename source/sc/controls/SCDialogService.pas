/// <summary>
///   표준 대화상자를 부르는 <b>한 곳</b>. 폼에 컴포넌트를 얹지 않고 한 줄로 부른다.
/// </summary>
/// <remarks>
///   <para>델파이의 관례는 폼에 <c>TOpenDialog</c> 를 얹는 것이지만, 실제 코드에서는 대부분
///   그때그때 만들어 쓰고 버린다 — 저장소 안에서만 <c>Create/try/속성/Execute/finally/Free</c>
///   여섯 줄이 서른 번 넘게 반복됐다. 그 여섯 줄을 한 줄로 줄인다.</para>
///
///   <para>주의: 어느 구현을 쓸지도 여기서 한 번에 정한다. 파일 대화상자는 OS 창(IFileDialog)이
///   테마를 제대로 따르므로 그대로 쓰고, 색·글꼴·인쇄·프린터 설정은 OS 창이 밝기밖에 못 맞춰
///   자체 구현을 쓴다. 호출부는 그 차이를 몰라도 된다 — 구현이 바뀌어도 이 유닛만 손대면 된다.</para>
/// </remarks>
unit SCDialogService;

interface

{$REGION 'uses'}
uses
  System.UITypes,
  Vcl.Graphics,
  SCPrintDialog,
  SCPrinterSetupDialog;
{$ENDREGION}

type
  /// <summary>표준 대화상자 진입점(전부 class function).</summary>
  TSCDialogService = class
  public
    /// <summary>파일 하나를 고릅니다.</summary>
    /// <param name="AFileName">들어올 때는 처음 보일 이름(빈 문자열 가능), 나갈 때는 고른 경로.</param>
    /// <param name="AFilter">필터. 비우면 모든 파일.</param>
    /// <param name="ADefaultExt">확장자를 빼고 입력했을 때 붙일 기본 확장자.</param>
    /// <param name="ATitle">창 제목. 비우면 OS 기본.</param>
    /// <param name="AInitialDir">처음 보여 줄 폴더. 비우면 OS 가 마지막 위치를 씁니다.</param>
    /// <param name="AFilterIndex">처음 선택할 필터 번호(1부터). 0이면 첫 번째.</param>
    /// <returns>골랐으면 True.</returns>
    class function OpenFile(var AFileName: string; const AFilter: string = '';
      const ADefaultExt: string = ''; const ATitle: string = '';
      const AInitialDir: string = ''; const AFilterIndex: Integer = 0): Boolean; static;

    /// <summary>파일 여러 개를 고릅니다.</summary>
    /// <param name="AFileNames">고른 경로들. 취소하면 비어 있습니다.</param>
    /// <param name="AFilter">필터. 비우면 모든 파일.</param>
    /// <param name="ATitle">창 제목.</param>
    /// <param name="AInitialDir">처음 보여 줄 폴더.</param>
    /// <returns>하나라도 골랐으면 True.</returns>
    class function OpenFiles(out AFileNames: TArray<string>; const AFilter: string = '';
      const ATitle: string = ''; const AInitialDir: string = ''): Boolean; static;

    /// <summary>저장할 파일 이름을 받습니다.</summary>
    /// <param name="AFileName">들어올 때는 제안할 이름, 나갈 때는 고른 경로.</param>
    /// <param name="AFilter">필터. 비우면 모든 파일.</param>
    /// <param name="ADefaultExt">확장자를 빼고 입력했을 때 붙일 기본 확장자.</param>
    /// <param name="ATitle">창 제목.</param>
    /// <param name="AInitialDir">처음 보여 줄 폴더.</param>
    /// <param name="AFilterIndex">처음 선택할 필터 번호(1부터). 0이면 첫 번째.</param>
    /// <returns>골랐으면 True.</returns>
    class function SaveFile(var AFileName: string; const AFilter: string = '';
      const ADefaultExt: string = ''; const ATitle: string = '';
      const AInitialDir: string = ''; const AFilterIndex: Integer = 0): Boolean; static;

    /// <summary>색을 고릅니다(자체 구현 — 테마와 완전히 맞습니다).</summary>
    /// <param name="AColor">들어올 때는 처음 선택할 색, 나갈 때는 고른 색.</param>
    /// <returns>골랐으면 True.</returns>
    class function SelectColor(var AColor: TColor): Boolean; overload; static;

    /// <summary>
    ///   색을 고르되 사용자 지정 색 16칸을 함께 주고받습니다 — 호출자가 보관했다 다음에
    ///   넘기면 이어서 쓸 수 있습니다.
    /// </summary>
    /// <param name="AColor">들어올 때는 처음 선택할 색, 나갈 때는 고른 색.</param>
    /// <param name="ACustom">사용자 지정 색 16칸. 대화상자에서 추가한 색이 반영돼 돌아옵니다.</param>
    /// <returns>골랐으면 True.</returns>
    class function SelectColor(var AColor: TColor;
      var ACustom: TArray<TColor>): Boolean; overload; static;

    /// <summary>글꼴을 고릅니다(자체 구현 — 테마와 완전히 맞습니다).</summary>
    /// <param name="AFont">들어올 때는 처음 글꼴, 고르면 그 값이 채워집니다.</param>
    /// <returns>골랐으면 True.</returns>
    class function SelectFont(AFont: TFont): Boolean; static;

    /// <summary>인쇄 설정을 받습니다(자체 구현 — 테마와 완전히 맞습니다).</summary>
    /// <param name="AMaxPage">문서의 마지막 페이지. 0 이면 페이지 수를 모른다는 뜻입니다.</param>
    /// <param name="AHasSelection">선택 영역이 있는지. False 면 '선택 영역' 을 고를 수 없습니다.</param>
    /// <returns>사용자가 고른 값. 인쇄를 눌렀으면 <c>Confirmed = True</c>.</returns>
    class function Print(AMaxPage: Integer = 0;
      AHasSelection: Boolean = False): TSCPrintResult; static;

    /// <summary>프린터 설정을 받습니다(자체 구현).</summary>
    /// <returns>사용자가 적용했으면 Confirmed=True 인 설정값.</returns>
    class function PrinterSetup: TSCPrinterSetupResult; static;
  end;

implementation

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.Dialogs,
  SCLang,
  SCColorDialog,
  SCFontDialog,
  SCDialogs;
{$ENDREGION}

{ 필터를 비워 두면 OS 창이 아무것도 못 고르게 되는 게 아니라 확장자 칸이 비어 어색하다 —
  "모든 파일" 을 기본으로 준다. }
function DefaultFilter(const AFilter: string): string;
begin
  if AFilter <> '' then
  begin
    Exit(AFilter);
  end;

  Result := SLangDef('dialog.filter.all', '모든 파일') + ' (*.*)|*.*';
end;

class function TSCDialogService.OpenFile(var AFileName: string; const AFilter: string;
  const ADefaultExt: string; const ATitle: string; const AInitialDir: string;
  const AFilterIndex: Integer): Boolean;
begin
  var LDlg := TSCOpenDialog.Create(nil);
  try
    LDlg.Filter := DefaultFilter(AFilter);
    LDlg.DefaultExt := ADefaultExt;
    LDlg.FileName := AFileName;
    LDlg.InitialDir := AInitialDir;
    if AFilterIndex > 0 then
    begin
      LDlg.FilterIndex := AFilterIndex;
    end;

    if ATitle <> '' then
    begin
      LDlg.Title := ATitle;
    end;

    Result := LDlg.Execute;
    if Result then
    begin
      AFileName := LDlg.FileName;
    end;
  finally
    LDlg.Free;
  end;
end;

class function TSCDialogService.OpenFiles(out AFileNames: TArray<string>;
  const AFilter: string; const ATitle: string; const AInitialDir: string): Boolean;
begin
  AFileNames := nil;

  var LDlg := TSCOpenDialog.Create(nil);
  try
    LDlg.Filter := DefaultFilter(AFilter);
    LDlg.InitialDir := AInitialDir;
    LDlg.Options := LDlg.Options + [ofAllowMultiSelect];
    if ATitle <> '' then
    begin
      LDlg.Title := ATitle;
    end;

    Result := LDlg.Execute;
    if Result then
    begin
      SetLength(AFileNames, LDlg.Files.Count);
      for var I := 0 to LDlg.Files.Count - 1 do
      begin
        AFileNames[I] := LDlg.Files[I];
      end;
    end;
  finally
    LDlg.Free;
  end;
end;

class function TSCDialogService.SaveFile(var AFileName: string; const AFilter: string;
  const ADefaultExt: string; const ATitle: string; const AInitialDir: string;
  const AFilterIndex: Integer): Boolean;
begin
  var LDlg := TSCSaveDialog.Create(nil);
  try
    LDlg.Filter := DefaultFilter(AFilter);
    LDlg.DefaultExt := ADefaultExt;
    LDlg.FileName := AFileName;
    LDlg.InitialDir := AInitialDir;
    LDlg.Options := LDlg.Options + [ofOverwritePrompt];
    if AFilterIndex > 0 then
    begin
      LDlg.FilterIndex := AFilterIndex;
    end;

    if ATitle <> '' then
    begin
      LDlg.Title := ATitle;
    end;

    Result := LDlg.Execute;
    if Result then
    begin
      AFileName := LDlg.FileName;
    end;
  finally
    LDlg.Free;
  end;
end;

class function TSCDialogService.SelectColor(var AColor: TColor): Boolean;
begin
  Result := TSCColorDialog.Execute(AColor);
end;

class function TSCDialogService.SelectColor(var AColor: TColor;
  var ACustom: TArray<TColor>): Boolean;
begin
  Result := TSCColorDialog.Execute(AColor, ACustom);
end;

class function TSCDialogService.SelectFont(AFont: TFont): Boolean;
begin
  if AFont = nil then
  begin
    Exit(False);
  end;

  Result := SCFontDialog.TSCFontDialog.Execute(AFont);
end;

class function TSCDialogService.Print(AMaxPage: Integer; AHasSelection: Boolean): TSCPrintResult;
begin
  Result := TSCPrintDialog.Execute(AMaxPage, AHasSelection);
end;

class function TSCDialogService.PrinterSetup: TSCPrinterSetupResult;
begin
  Result := TSCPrinterSetupDialog.Execute;
end;

end.
