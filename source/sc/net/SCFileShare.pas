/// <summary>
///   같은 네트워크의 <b>폰과 파일을 주고받는</b> 서버 — 폰에는 아무것도 깔지 않는다.
/// </summary>
/// <remarks>
///   앱이 작은 HTTP 서버를 열고, 폰은 <b>브라우저</b>로 붙는다. 주소는 QR 로 건넨다.
///   올리기는 <c>&lt;input type="file"&gt;</c>, 내려받기는 그냥 링크라 폰 쪽에 코드가 없다.
///
///   <para>주의: <b>평문 HTTP 를 쓴다 — 일부러다.</b> 자체 서명 인증서는 폰마다 매번
///   <b>차단형</b> 경고를 띄워 「고급 → 계속」을 누르게 만드는데, 그것이 평문보다 나쁘다.
///   사설 IP(<c>192.168.*</c>·<c>10.*</c>·<c>172.16~31.*</c>)는 크로미움의 HTTPS 기본화
///   (2026-10 Chrome 154)에서도 <b>경고 대상에서 빠진다</b>. 공인 인증서를 받으려면 공개
///   도메인·DNS·갱신이 필요하고 <b>인터넷이 있어야 해서 망분리와 충돌</b>한다.</para>
///
///   <para>주의: <b>비밀번호 입력칸을 두지 않는다.</b> 평문 HTTP 에서 브라우저가 눈에 띄게
///   경고하는 것은 <c>input type="password"</c> 하나다. 대신 주소에 1회용 토큰을 넣고
///   그 주소를 QR 로만 건넨다 — 같은 네트워크의 남이 포트를 알아도 들어오지 못한다.</para>
///
///   <para>주의: QR 은 이 컴포넌트가 그리지 않는다(비시각으로 두려는 것이다). 앱이
///   <c>TSCBarcode</c>(<c>controls/src/SCBarcode.pas</c>)에 <see cref="Url"/> 을 넣으면 된다.</para>
/// </remarks>
unit SCFileShare;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  SCHttpServer;
{$ENDREGION}

type
  /// <summary>파일 한 건이 오갔을 때.</summary>
  /// <remarks>주의: <b>서버 스레드에서 불린다</b> — UI 를 직접 건드리지 말 것.</remarks>
  TSCFileShareFileEvent = procedure(ASender: TObject; const AFileName, AFullPath: string) of object;

  /// <summary>사람이 읽을 진행 기록.</summary>
  /// <remarks>주의: <see cref="TSCFileShareFileEvent"/> 와 같이 서버 스레드에서 불린다.</remarks>
  TSCFileShareLogEvent = procedure(ASender: TObject; const AText: string) of object;

  /// <summary>
  ///   폰↔PC 파일 주고받기 서버(비시각).
  /// </summary>
  /// <remarks>
  ///   쓰는 차례: <see cref="ReceiveFolder"/> 를 정하고 → 내려줄 것이 있으면
  ///   <see cref="Offer"/> → <see cref="Start"/> → <see cref="Url"/> 을 QR 로 보여준다.
  ///   <para>주의: <b>같은 인스턴스를 다시 Start 하면 토큰이 새로 발급된다</b> — 전에 뿌린
  ///   QR 은 그때부터 통하지 않는다. 일부러 그렇다(공유를 끝내면 끝난 것이다).</para>
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCFileShareServer = class(TComponent)
  private
    FActive: Boolean;
    FAddress: string;
    FBindAddress: string;
    FMaxUploadMB: Integer;
    FOffered: TStringList;
    FPort: Integer;
    FReceiveFolder: string;
    FServer: TSCHttpServer;
    /// <summary><c>.dfm</c> 에서 읽은 <c>Active</c> — 다른 값이 다 읽힌 뒤 <c>Loaded</c> 에서 연다.</summary>
    FStreamedActive: Boolean;
    FTitle: string;
    FToken: string;

    FOnFileReceived: TSCFileShareFileEvent;
    FOnFileSent: TSCFileShareFileEvent;
    FOnLog: TSCFileShareLogEvent;
    function  BuildPage: string;
    function  GetUrl: string;
    function  Root: string;
    function  SafeFileName(const AName: string): string;
    function  UniquePath(const AName: string): string;
    procedure HandleDownload(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
    procedure HandleIndex(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
    procedure HandleUpload(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
    procedure Log(const AText: string);
    procedure SetActive(AValue: Boolean);
  protected
    /// <summary><c>.dfm</c> 에 <c>Active = True</c> 가 있었으면 이제 연다.</summary>
    /// <remarks>
    ///   주의: 읽는 도중에 열면 안 된다 — <c>Active</c> 가 <c>ReceiveFolder</c>·<c>Port</c> 보다 먼저 읽혀(이름 순)
    ///   받을 폴더가 비어 있다는 예외로 폼 읽기가 멈춘다.
    /// </remarks>
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>내려줄 파일을 목록에 더한다(없는 파일은 무시).</summary>
    /// <remarks>주의: <see cref="Start"/> 뒤에 더해도 된다 — 목록은 요청할 때 읽는다.</remarks>
    procedure Offer(const AFileName: string);
    /// <summary>내려줄 파일 목록을 비운다.</summary>
    procedure ClearOffers;
    /// <summary>서버를 연다. 이미 열려 있으면 아무 일도 하지 않는다.</summary>
    /// <exception cref="ESCFileShareError">주소를 찾지 못했거나 포트를 열지 못한 경우.</exception>
    procedure Start;
    /// <summary>서버를 닫는다.</summary>
    procedure Stop;

    /// <summary>
    ///   이 PC 가 LAN 에서 쓰는 IPv4 주소들. 앞에 있는 것일수록 그럴듯하다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>여기가 가장 많이 틀리는 자리다.</b> VPN·Hyper-V·WSL 가상 어댑터가 섞여
    ///   있으면 엉뚱한 주소를 골라 <b>폰이 붙지 못한다</b>. 그래서 <b>기본 게이트웨이가
    ///   있는</b> 어댑터를 앞에 둔다 — 실제로 바깥과 통하는 길이 그것이다.
    ///   <para>여럿이면 사용자에게 고르게 하는 편이 낫다(<see cref="BindAddress"/>).</para>
    /// </remarks>
    class function LanAddresses: TArray<string>; static;

    /// <summary>폰에게 건넬 주소. 닫혀 있으면 빈 문자열.</summary>
    /// <remarks>주의: 이 값을 그대로 QR 로 만든다 — 토큰이 들어 있다.</remarks>
    property Url: string read GetUrl;
    /// <summary>실제로 듣고 있는 주소. 닫혀 있으면 빈 문자열.</summary>
    property Address: string read FAddress;
    /// <summary>이번에 발급된 1회용 토큰. 닫혀 있으면 빈 문자열.</summary>
    property Token: string read FToken;
  published
    /// <summary>열고 닫기.</summary>
    property Active: Boolean read FActive write SetActive default False;
    /// <summary>
    ///   묶을 주소. 비우면 <see cref="LanAddresses"/> 의 첫 번째.
    /// </summary>
    /// <remarks>주의: 어댑터가 여럿인 PC 에서 사용자가 고른 값을 넣는 자리다.</remarks>
    property BindAddress: string read FBindAddress write FBindAddress;
    /// <summary>들을 포트.</summary>
    property Port: Integer read FPort write FPort default 8421;
    /// <summary>
    ///   폰에서 올라온 파일을 놓을 폴더. 비면 Start 가 실패한다.
    /// </summary>
    /// <remarks>주의: 없으면 만든다. 같은 이름이 있으면 <c>(2)</c> 를 붙여 <b>덮어쓰지 않는다</b>.</remarks>
    property ReceiveFolder: string read FReceiveFolder write FReceiveFolder;
    /// <summary>폰 화면 맨 위에 보일 제목. 비우면 기본 문구(「파일 전송」).</summary>
    /// <remarks>주의: 기본 문구를 값으로 두지 않는다 — 두면 화면 문구가 <c>.dfm</c> 에 실리고 언어를 바꿔도 따라가지 않는다.</remarks>
    property Title: string read FTitle write FTitle;
    /// <summary>
    ///   한 번에 받을 수 있는 최대 크기(MB).
    /// </summary>
    /// <remarks>
    ///   주의: <b>네이티브가 본문을 64MB 로 잘라 버린다</b>(sc_httpserver 의 MAX_BODY_SIZE) —
    ///   그보다 크게 잡아도 그 위는 받지 못한다. 기본 50.
    /// </remarks>
    property MaxUploadMB: Integer read FMaxUploadMB write FMaxUploadMB default 50;

    /// <summary>폰에서 파일을 받아 저장한 뒤 호출된다(파일 이름·저장 경로).</summary>
    property OnFileReceived: TSCFileShareFileEvent read FOnFileReceived write FOnFileReceived;
    /// <summary>파일을 폰으로 보낸 뒤 호출된다(파일 이름·경로).</summary>
    property OnFileSent: TSCFileShareFileEvent read FOnFileSent write FOnFileSent;
    /// <summary>로그 한 줄을 알릴 때 호출된다.</summary>
    property OnLog: TSCFileShareLogEvent read FOnLog write FOnLog;
  end;

  /// <summary>파일 공유 서버 작업 실패 예외.</summary>
  ESCFileShareError = class(Exception);

implementation

{$REGION 'uses'}
uses
  System.NetEncoding,
  SCSysInfo;
{$ENDREGION}

const
  DEFAULT_PORT = 8421;
  DEFAULT_MAX_MB = 50;

{$REGION 'TSCFileShareServer'}

constructor TSCFileShareServer.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  FPort := DEFAULT_PORT;
  FMaxUploadMB := DEFAULT_MAX_MB;
  FOffered := TStringList.Create;
end;

destructor TSCFileShareServer.Destroy;
begin
  Stop;
  FOffered.Free;

  inherited;
end;

procedure TSCFileShareServer.ClearOffers;
begin
  FOffered.Clear;
end;

procedure TSCFileShareServer.Offer(const AFileName: string);
begin
  if (AFileName = '') or not TFile.Exists(AFileName) then
  begin
    Exit;
  end;

  if FOffered.IndexOf(AFileName) < 0 then
  begin
    FOffered.Add(AFileName);
  end;
end;

class function TSCFileShareServer.LanAddresses: TArray<string>;
begin
  Result := nil;

  var LWithGateway: TArray<string> := nil;
  var LOthers: TArray<string> := nil;

  for var LAdapter in TSCSysInfo.NetAdapters do
  begin
    if (not LAdapter.IsUp) or LAdapter.IsLoopback then
    begin
      Continue;
    end;

    for var LIp in LAdapter.IpAddresses do
    begin
      { IPv6 와 APIPA(169.254.*)는 버린다 — 폰이 붙을 수 있는 주소가 아니다. }
      if (LIp = '') or LIp.Contains(':') or LIp.StartsWith('169.254.') then
      begin
        Continue;
      end;

      if Length(LAdapter.Gateways) > 0 then
      begin
        LWithGateway := LWithGateway + [LIp];
      end
      else
      begin
        LOthers := LOthers + [LIp];
      end;
    end;
  end;

  Result := LWithGateway + LOthers;
end;

function TSCFileShareServer.Root: string;
begin
  Result := '/s/' + FToken;
end;

function TSCFileShareServer.GetUrl: string;
begin
  Result := '';

  if not FActive then
  begin
    Exit;
  end;

  Result := Format('http://%s:%d%s/', [FAddress, FPort, Root]);
end;

procedure TSCFileShareServer.Log(const AText: string);
begin
  if Assigned(FOnLog) then
  begin
    FOnLog(Self, AText);
  end;
end;

{ 폰이 보낸 이름을 그대로 믿지 않는다.

  주의: <b>경로를 지어 보내는 것이 고전적인 공격이다</b> — `..\..\Windows\System32\x.dll`.
  이름만 남기고 경로 구분자·드라이브를 통째로 걷어낸다. 파일 이름이 비면 우리가 짓는다. }
function TSCFileShareServer.SafeFileName(const AName: string): string;
begin
  Result := AName;

  { 어느 쪽 구분자로 보냈든 마지막 조각만 쓴다. }
  var LAt := Result.LastIndexOfAny(['/', '\']);
  if LAt >= 0 then
  begin
    Result := Result.Substring(LAt + 1);
  end;

  for var LBad in TPath.GetInvalidFileNameChars do
  begin
    Result := Result.Replace(LBad, '_', [rfReplaceAll]);
  end;

  Result := Result.Trim(['.', ' ']);

  if Result = '' then
  begin
    Result := FormatDateTime('yyyymmdd_hhnnss', Now) + '.bin';
  end;
end;

{ 같은 이름이 있으면 <c>(2)</c> 를 붙인다 — <b>덮어쓰지 않는다</b>.
  받는 쪽이 모르는 사이에 남의 파일을 지우는 일이 없어야 한다. }
function TSCFileShareServer.UniquePath(const AName: string): string;
begin
  Result := TPath.Combine(FReceiveFolder, AName);

  if not TFile.Exists(Result) then
  begin
    Exit;
  end;

  var LBase := TPath.GetFileNameWithoutExtension(AName);
  var LExt := TPath.GetExtension(AName);

  for var I := 2 to 9999 do
  begin
    Result := TPath.Combine(FReceiveFolder, Format('%s(%d)%s', [LBase, I, LExt]));

    if not TFile.Exists(Result) then
    begin
      Exit;
    end;
  end;
end;

function TSCFileShareServer.BuildPage: string;
begin
  var LList := '';

  for var I := 0 to FOffered.Count - 1 do
  begin
    var LName := TPath.GetFileName(FOffered[I]);
    var LSize: Int64;

    try
      LSize := TFile.GetSize(FOffered[I]);
    except
      { 목록에 있었는데 그 사이 사라진 것 — 크기를 0 으로 두고 계속한다. }
      LSize := 0;
    end;

    LList := LList +
      '<li><a href="' + Root + '/dl?i=' + I.ToString + '">' +
      TNetEncoding.HTML.Encode(LName) + '</a>' +
      '<span class="sz">' + Format('%.1f MB', [LSize / 1024 / 1024]) + '</span></li>';
  end;

  if LList = '' then
  begin
    LList := '<li class="empty">내려받을 파일이 없습니다</li>';
  end;

  { 주의: viewport 가 없으면 폰에서 글자가 깨알같이 나온다 — 데스크톱 폭으로 그리기 때문이다. }
  Result := '''
<!doctype html>
<html lang="ko"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>@TITLE@</title>
<style>
 body{font:16px/1.6 -apple-system,"Segoe UI",sans-serif;margin:0;padding:20px;background:#f5f6f8;color:#222}
 h1{font-size:20px;margin:0 0 16px}
 .card{background:#fff;border-radius:12px;padding:16px;margin-bottom:16px;box-shadow:0 1px 3px rgba(0,0,0,.08)}
 h2{font-size:15px;margin:0 0 12px;color:#555}
 input[type=file]{width:100%;margin-bottom:12px}
 button{width:100%;padding:14px;font-size:16px;border:0;border-radius:8px;background:#2f6fed;color:#fff}
 button:disabled{background:#9bb6f0}
 ul{list-style:none;margin:0;padding:0}
 li{padding:10px 0;border-bottom:1px solid #eee;display:flex;justify-content:space-between;align-items:center}
 li:last-child{border-bottom:0}
 li.empty{color:#999;justify-content:center}
 .sz{color:#888;font-size:13px;margin-left:12px;flex:none}
 #msg{margin-top:10px;font-size:14px;color:#2f6fed;min-height:20px}
</style></head><body>
<h1>@TITLE@</h1>

<div class="card">
  <h2>이 기기에서 PC 로 보내기</h2>
  <form id="f" method="post" enctype="multipart/form-data" action="@ROOT@/up">
    <input type="file" name="file" multiple>
    <button type="submit">보내기</button>
  </form>
  <div id="msg"></div>
</div>

<div class="card">
  <h2>PC 에서 받기</h2>
  <ul>@LIST@</ul>
</div>

<script>
// 보내는 동안 단추를 잠그고 진행률을 보여 준다 — 큰 파일에서 "멈춘 줄 알고" 다시 누르는 것을 막는다.
var f=document.getElementById('f'),m=document.getElementById('msg');
f.addEventListener('submit',function(e){
  e.preventDefault();
  var b=f.querySelector('button'); b.disabled=true;
  var x=new XMLHttpRequest();
  x.open('POST',f.action);
  x.upload.onprogress=function(ev){
    if(ev.lengthComputable) m.textContent='보내는 중 '+Math.round(ev.loaded/ev.total*100)+'%';
  };
  x.onload=function(){ m.textContent=x.status===200?'보냈습니다':('실패: '+x.status+' '+x.responseText); b.disabled=false; f.reset(); };
  x.onerror=function(){ m.textContent='보내지 못했습니다'; b.disabled=false; };
  x.send(new FormData(f));
});
</script>
</body></html>
''';

  var LTitle := FTitle;
  if LTitle = '' then
  begin
    LTitle := '파일 전송';
  end;

  Result := Result.Replace('@TITLE@', TNetEncoding.HTML.Encode(LTitle), [rfReplaceAll]);
  Result := Result.Replace('@ROOT@', Root, [rfReplaceAll]);
  Result := Result.Replace('@LIST@', LList, [rfReplaceAll]);
end;

procedure TSCFileShareServer.HandleIndex(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
begin
  ARes.Send(200, 'text/html; charset=utf-8', BuildPage);
end;

procedure TSCFileShareServer.HandleUpload(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
begin
  { 주의: ParseFilesBin 이다 — 문자열 판(ParseFiles)은 UTF-8 디코드를 거쳐 사진·zip 을 깨뜨린다. }
  var LFiles := AReq.ParseFilesBin;

  if Length(LFiles) = 0 then
  begin
    ARes.Send(400, 'text/plain; charset=utf-8', '받은 파일이 없습니다');

    Exit;
  end;

  var LLimit := Int64(FMaxUploadMB) * 1024 * 1024;
  var LSaved := 0;

  for var LFile in LFiles do
  begin
    if (LLimit > 0) and (Length(LFile.Data) > LLimit) then
    begin
      Log(Format('너무 큼(%d MB 제한): %s', [FMaxUploadMB, LFile.FileName]));

      Continue;
    end;

    var LPath := UniquePath(SafeFileName(LFile.FileName));

    try
      var LStream := TFileStream.Create(LPath, fmCreate);
      try
        if Length(LFile.Data) > 0 then
        begin
          LStream.WriteBuffer(LFile.Data[0], Length(LFile.Data));
        end;
      finally
        LStream.Free;
      end;
    except
      on E: Exception do
      begin
        Log(Format('쓰지 못했습니다: %s (%s: %s)', [LPath, E.ClassName, E.Message]));

        Continue;
      end;
    end;

    Inc(LSaved);
    Log(Format('받음: %s (%d 바이트)', [TPath.GetFileName(LPath), Length(LFile.Data)]));

    if Assigned(FOnFileReceived) then
    begin
      FOnFileReceived(Self, TPath.GetFileName(LPath), LPath);
    end;
  end;

  if LSaved = 0 then
  begin
    ARes.Send(413, 'text/plain; charset=utf-8', '저장하지 못했습니다');

    Exit;
  end;

  ARes.Send(200, 'text/plain; charset=utf-8', Format('%d개 받았습니다', [LSaved]));
end;

procedure TSCFileShareServer.HandleDownload(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse);
begin
  var LIndex := StrToIntDef(AReq.QueryParam('i'), -1);

  if (LIndex < 0) or (LIndex >= FOffered.Count) then
  begin
    ARes.Send(404, 'text/plain; charset=utf-8', '없는 항목입니다');

    Exit;
  end;

  var LPath := FOffered[LIndex];

  if not TFile.Exists(LPath) then
  begin
    ARes.Send(404, 'text/plain; charset=utf-8', '파일이 사라졌습니다');

    Exit;
  end;

  var LBytes: TBytes;
  try
    LBytes := TFile.ReadAllBytes(LPath);
  except
    on E: Exception do
    begin
      Log(Format('읽지 못했습니다: %s (%s)', [LPath, E.ClassName]));
      ARes.Send(500, 'text/plain; charset=utf-8', '읽지 못했습니다');

      Exit;
    end;
  end;

  { 주의: 파일 이름은 RFC 5987 로 싣는다 — 한글 이름을 그냥 넣으면 헤더가 깨진다. }
  var LName := TPath.GetFileName(LPath);
  ARes.SetHeader('Content-Disposition',
    'attachment; filename*=UTF-8''''' + TNetEncoding.URL.Encode(LName));

  if Length(LBytes) > 0 then
  begin
    ARes.SendBinary(200, 'application/octet-stream', @LBytes[0], Length(LBytes));
  end
  else
  begin
    ARes.SendBinary(200, 'application/octet-stream', nil, 0);
  end;

  Log('보냄: ' + LName);

  if Assigned(FOnFileSent) then
  begin
    FOnFileSent(Self, LName, LPath);
  end;
end;

procedure TSCFileShareServer.SetActive(AValue: Boolean);
begin
  if FActive = AValue then
  begin
    Exit;
  end;

  { 주의: 디자인타임에는 열지 않는다 — IDE 가 포트를 물고 앉는다. }
  if csDesigning in ComponentState then
  begin
    FActive := AValue;

    Exit;
  end;

  if csLoading in ComponentState then
  begin
    FStreamedActive := AValue;

    Exit;
  end;

  if AValue then
  begin
    Start;
  end
  else
  begin
    Stop;
  end;
end;

procedure TSCFileShareServer.Loaded;
begin
  inherited;

  if FStreamedActive and not (csDesigning in ComponentState) then
  begin
    FStreamedActive := False;
    Start;
  end;
end;

procedure TSCFileShareServer.Start;
begin
  if FActive then
  begin
    Exit;
  end;

  if FReceiveFolder = '' then
  begin
    raise ESCFileShareError.Create('받을 폴더(ReceiveFolder)를 정해야 합니다');
  end;

  if not TDirectory.Exists(FReceiveFolder) then
  begin
    TDirectory.CreateDirectory(FReceiveFolder);
  end;

  FAddress := FBindAddress;

  if FAddress = '' then
  begin
    var LAddrs := LanAddresses;

    if Length(LAddrs) = 0 then
    begin
      raise ESCFileShareError.Create('이 PC 의 네트워크 주소를 찾지 못했습니다');
    end;

    FAddress := LAddrs[0];
  end;

  { 1회용 토큰. 주소를 아는 사람만 들어온다 — 이것이 유일한 문지기다. }
  FToken := LowerCase(TGuid.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', ''));
  FToken := FToken.Substring(0, 12);

  FServer := TSCHttpServer.Create(FPort);
  try
    FServer.SetBindAddress(FAddress);

    FServer.Get(Root + '/', HandleIndex);
    FServer.Get(Root, HandleIndex);
    FServer.Get(Root + '/dl', HandleDownload);
    FServer.Post(Root + '/up', HandleUpload);

    if not FServer.Start then
    begin
      var LErr := FServer.GetLastError;
      FreeAndNil(FServer);

      raise ESCFileShareError.CreateFmt('포트 %d 를 열지 못했습니다: %s', [FPort, LErr]);
    end;
  except
    FreeAndNil(FServer);
    FToken := '';
    FAddress := '';

    raise;
  end;

  FActive := True;
  Log('열림: ' + GetUrl);
end;

procedure TSCFileShareServer.Stop;
begin
  if Assigned(FServer) then
  begin
    FServer.Stop;
    FreeAndNil(FServer);
  end;

  if FActive then
  begin
    Log('닫힘');
  end;

  FActive := False;
  FToken := '';
  FAddress := '';
end;

{$ENDREGION}

end.
