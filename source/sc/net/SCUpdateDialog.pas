/// <summary>
///   도움말 메뉴의 <b>「업데이트 확인」</b> 창. 새 판이 나왔는지 묻고 결과를 보여 준다.
/// </summary>
/// <remarks>
///   <para>조회는 <see cref="SCUpdateCheck"/> 가 한다. 이 유닛은 <b>화면과 스레드</b>만 맡는다.</para>
///
///   <para>주의: <b>조회를 UI 스레드에서 하지 않는다.</b> 왕복이 수 초 걸릴 수 있고, 죽은
///   주소나 막힌 프록시에서는 타임아웃까지 앱 전체가 멎는다 — 사용자가 「업데이트 확인」을
///   누르고 나서 창이 하얗게 굳는 것이 그 증상이다. 워커에서 돌리고 결과만 가져온다.</para>
///
///   <para>주의: <b>창이 먼저 닫혀도 안전하다.</b> 사용자는 기다리다 닫는다. 생존 표식이
///   내려가면 늦게 도착한 결과가 <b>사라진 창</b>을 만지지 않고 물러난다.</para>
///
///   <para>주의: <b>「최신입니다」도 반드시 말해 준다.</b> 아무 일도 일어나지 않으면 사용자는
///   확인이 <b>동작하지 않은 것</b>으로 읽는다. 조용한 성공은 실패처럼 보인다.</para>
/// </remarks>
unit SCUpdateDialog;

interface

{$REGION 'uses'}
uses
  System.Classes,
  SCForm,
  SCLabels,
  SCMemo,
  SCButtons,
  SCAsync,
  SCUpdateCheck;
{$ENDREGION}

type
  /// <summary>어디에서 새 판을 찾을지.</summary>
  /// <remarks>
  ///   주의: <c>ManifestUrl</c> 이 있으면 <b>그것을 쓴다</b>(우리 서버). 없을 때만 GitHub 으로
  ///   물러선다 — 공개 배포 제품은 GitHub 릴리스가 그대로 CDN 이라 굳이 서버를 둘 이유가 없고,
  ///   감춰야 하는 빌드는 GitHub 으로 낼 수 없다. 한 앱이 둘 다 쓸 일은 없지만, <b>어느 쪽이
  ///   이기는지는 정해져 있어야 한다.</b>
  ///   <para>주의: 둘 다 비면 <b>통신하지 않는다</b> — 망분리 배포가 그 상태다.</para>
  /// </remarks>
  TSCUpdateSource = record
    /// <summary>매니페스트 주소(우리 서버). 있으면 이것이 이긴다.</summary>
    ManifestUrl: string;
    /// <summary>GitHub 소유자.</summary>
    GitHubOwner: string;
    /// <summary>GitHub 저장소.</summary>
    GitHubRepo: string;
    /// <summary>
    ///   한 저장소에 여러 제품의 릴리스가 있을 때 이 제품의 태그 접두어(예: <c>markdown-editor-v</c>).
    ///   있으면 그 태그들 가운데 가장 높은 판을 본다. 비면 저장소의 마지막 릴리스(<c>releases/latest</c>).
    /// </summary>
    GitHubTagPrefix: string;
    /// <summary>비교 기준 판번호. 비면 실행 파일에서 읽는다.</summary>
    CurrentVersion: string;
    /// <summary>제품 이름(창 문구에 쓴다). 비면 「이 프로그램」.</summary>
    ProductName: string;
  end;

  /// <summary>업데이트 확인 창.</summary>
  TSCUpdateDialog = class(TSCDialog)
  private
    FBtnDownload: TSCButton;
    FInfo: TSCUpdateInfo;
    FLabelStatus: TSCLabel;
    FLive: ISCAliveToken;
    FMemoNotes: TSCMemo;
    FSource: TSCUpdateSource;
    procedure DownloadClick(ASender: TObject);
    procedure ShowResult;
    procedure StartCheck;
  protected
    procedure CreateControls; override;
  public
    /// <summary>어디를 볼지 정해서 창을 만듭니다. 조회는 창이 뜬 뒤 시작합니다.</summary>
    constructor CreateFor(const ASource: TSCUpdateSource); reintroduce;

    destructor Destroy; override;

    /// <summary>조회 결과.</summary>
    property Info: TSCUpdateInfo read FInfo;
  end;

/// <summary>「업데이트 확인」 창을 띄웁니다. 도움말 메뉴에서 이 한 줄을 부르면 됩니다.</summary>
/// <param name="ASource">조회할 곳.</param>
procedure SCCheckForUpdates(const ASource: TSCUpdateSource);

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  SCDialogFooter,
  SCUtils,
  SCEvents;
{$ENDREGION}

const
  { 96DPI 기준 논리값. }
  DLG_WIDTH = 460;
  MARGIN = 16;
  GAP = 10;
  NOTES_HEIGHT = 150;

{$REGION 'TSCUpdateDialog'}
constructor TSCUpdateDialog.CreateFor(const ASource: TSCUpdateSource);
begin
  inherited CreateNew(nil);

  FSource := ASource;
  FLive := TSCAsync.NewAliveToken;
  Width := ScaleValue(DLG_WIDTH);
  SetTitle('업데이트 확인');
end;

destructor TSCUpdateDialog.Destroy;
begin
  { 늦게 도착하는 조회 결과가 사라진 창을 만지지 않게 한다. }
  FLive.Alive := False;

  inherited;
end;

procedure TSCUpdateDialog.CreateControls;
begin
  { 주의: 단추 줄을 먼저 — 생성자가 alBottom 을 세운다. }
  var LFooter := TSCDialogFooter.Create(Self, [dbClose]);
  FBtnDownload := LFooter.AddLeftButton('내려받기 페이지 열기', DownloadClick);
  FBtnDownload.Visible := False;

  LFooter.OnClick := SCEvent(LFooter,
    procedure(AButton: TSCDialogButton)
    begin
      ModalResult := mrCancel;
    end);

  var LY := Sc(MARGIN);

  FLabelStatus := TSCLabel.Create(Self);
  FLabelStatus.Parent := ContentPanel;
  FLabelStatus.AutoSize := False;
  FLabelStatus.WordWrap := True;
  FLabelStatus.SetBounds(Sc(MARGIN), LY, ClientWidth - Sc(MARGIN) * 2, Sc(40));
  FLabelStatus.Caption := '새 판이 있는지 확인하는 중입니다…';
  Inc(LY, FLabelStatus.Height + Sc(GAP));

  FMemoNotes := TSCMemo.Create(Self);
  FMemoNotes.Parent := ContentPanel;
  FMemoNotes.ReadOnly := True;
  FMemoNotes.Visible := False;
  FMemoNotes.SetBounds(Sc(MARGIN), LY, ClientWidth - Sc(MARGIN) * 2, Sc(NOTES_HEIGHT));

  { 확인 중에는 메모 자리를 비워 둔다 — 결과가 나오면 그때 창을 늘린다. }
  ClientHeight := LY + Sc(MARGIN) - Sc(GAP) + LFooter.Height;

  StartCheck;
end;

procedure TSCUpdateDialog.DownloadClick(ASender: TObject);
begin
  if FInfo.ReleaseUrl <> '' then
  begin
    SCShellExecute(FInfo.ReleaseUrl);
  end;
end;

procedure TSCUpdateDialog.ShowResult;
begin
  var LName := FSource.ProductName;
  if LName = '' then
  begin
    LName := '이 프로그램';
  end;

  if not FInfo.Ok then
  begin
    { 주의: 서버가 준 영문 사유를 그대로 내보내지 않는다 — 사용자가 할 수 있는 일이 없다.
      원문은 필요하면 로그로 간다. }
    FLabelStatus.Caption := '업데이트 정보를 확인하지 못했습니다. ' +
      '네트워크 상태를 확인한 뒤 다시 시도하십시오.';

    Exit;
  end;

  if not FInfo.HasUpdate then
  begin
    FLabelStatus.Caption := Format('%s 은(는) 최신 판입니다. (현재 %s)',
      [LName, FInfo.Current]);

    Exit;
  end;

  FLabelStatus.Caption := Format('새 판이 있습니다 — %s (현재 %s)',
    [FInfo.Latest, FInfo.Current]);

  FBtnDownload.Visible := FInfo.ReleaseUrl <> '';
  { 주의: 단추를 보이거나 감춘 뒤에는 푸터에 다시 배치를 시켜야 한다 — 푸터는 자식의
    Visible 변화를 통지받지 못한다. }
  if FBtnDownload.Parent is TSCDialogFooter then
  begin
    TSCDialogFooter(FBtnDownload.Parent).Relayout;
  end;

  if FInfo.ReleaseNotes <> '' then
  begin
    FMemoNotes.Lines.Text := FInfo.ReleaseNotes;
    FMemoNotes.Visible := True;
    ClientHeight := ClientHeight + FMemoNotes.Height + Sc(GAP);
  end;
end;

procedure TSCUpdateDialog.StartCheck;
var
  LLive: ISCAliveToken;
  LSource: TSCUpdateSource;
begin
  if (FSource.ManifestUrl = '') and (FSource.GitHubRepo = '') then
  begin
    { 주의: 조회할 곳이 없으면 소켓을 열지 않는다. 망분리 배포가 이 상태다 — 「확인할 수 없음」이
      아니라 「이 배포판은 확인하지 않는다」라고 말해 주어야 사용자가 기다리지 않는다. }
    FLabelStatus.Caption := '이 배포판은 자동 업데이트 확인을 쓰지 않습니다.';

    Exit;
  end;

  LLive := FLive;
  LSource := FSource;

  TThread.CreateAnonymousThread(
    procedure
    var
      LInfo: TSCUpdateInfo;
    begin
      if LSource.ManifestUrl <> '' then
      begin
        LInfo := TSCUpdateCheck.CheckManifest(LSource.ManifestUrl, LSource.CurrentVersion);
      end
      else
      begin
        if LSource.GitHubTagPrefix <> '' then
        begin
          LInfo := TSCUpdateCheck.CheckLatestTagged(LSource.GitHubOwner, LSource.GitHubRepo,
            LSource.GitHubTagPrefix, LSource.CurrentVersion);
        end
        else
        begin
          LInfo := TSCUpdateCheck.CheckLatest(LSource.GitHubOwner, LSource.GitHubRepo);
        end;
      end;

      TSCAsync.PostAlive(LLive,
        procedure
        begin
          FInfo := LInfo;
          ShowResult;
        end);
    end).Start;
end;
{$ENDREGION}

procedure SCCheckForUpdates(const ASource: TSCUpdateSource);
begin
  var LDlg := TSCUpdateDialog.CreateFor(ASource);
  try
    LDlg.ShowModal;
  finally
    LDlg.Free;
  end;
end;

end.
