/// <summary>
///   배포 서버(sc-deploy) HTTP 클라이언트 — 서명 매니페스트 조회(ETag·304)와 blob 공급원(<c>ISCBlobSource</c>).
/// </summary>
/// <remarks>
///   <c>FBUpdate</c>(엔진)는 HTTP 를 모르게 두고, 이 유닛이 sc_http.dll(<c>ISCRestClient</c>)로 잇는다.
///   <list type="bullet">
///     <item><c>FetchManifest</c> — <c>GET /v1/manifest?channel=&amp;site=</c>. 앞서 받은 ETag 를 주면 바뀐 것이 없을 때 304 로
///       본문 없이 끝난다(아침 로그인 집중 때 대부분이 이 경로).</item>
///     <item><c>TSCHttpBlobSource</c> — <c>GET /v1/blobs/&lt;sha256&gt;</c> 를 파일로 받는다. 검증(해시·크기)은 엔진이 한다.</item>
///   </list>
/// </remarks>
unit SCUpdate.Http;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  SCHttp.Rest,
  SCUpdate.Engine;
{$ENDREGION}

type
  /// <summary>매니페스트 내려받기 결과. 새 내용·바뀌지 않음·실패 중 하나.</summary>
  TSCManifestFetch = (mfChanged, mfNotModified, mfFailed);

  /// <summary>배포 서버 HTTP 클라이언트(매니페스트 받기).</summary>
  TSCDeployClient = class sealed
  public
    /// <summary>
    ///   서명 봉투를 받는다. <c>AETag</c> 에 앞서 받은 값을 주면 바뀐 것이 없을 때 <c>mfNotModified</c>.
    ///   받았으면 <c>AEnvelope</c>·<c>AETag</c> 를 채운다.
    /// </summary>
    class function FetchManifest(const ABaseUrl, AChannel, ASite: string; var AETag: string;
      out AEnvelope, AError: string): TSCManifestFetch; static;
  end;

  /// <summary>HTTP 로 blob 을 내려받는 공급원(<c>/v1/blobs/&lt;sha256&gt;</c>).</summary>
  TSCHttpBlobSource = class(TInterfacedObject, ISCBlobSource)
  strict private
    FClient: ISCRestClient;
  public
    constructor Create(const ABaseUrl: string);
    /// <summary>해시(소문자)의 blob 을 <c>ADestFile</c> 로 내려받는다. 실패면 False(<c>AError</c>).</summary>
    function Fetch(const ASha256: string; const ADestFile: string; out AError: string): Boolean;
  end;

implementation

{$REGION 'uses'}
uses
  System.NetEncoding,
  SCHttp.Client,
  SCLang;
{$ENDREGION}

resourcestring
  SUpdateHttp_01 = '내려받기 실패: %s';

class function TSCDeployClient.FetchManifest(const ABaseUrl, AChannel, ASite: string; var AETag: string;
  out AEnvelope, AError: string): TSCManifestFetch;
begin
  AEnvelope := '';
  AError := '';
  try
    var LClient := TSCRestClient.New(ABaseUrl);
    var LReq := LClient.NewRequest(Format('/v1/manifest?channel=%s&site=%s',
      [TNetEncoding.URL.Encode(AChannel), TNetEncoding.URL.Encode(ASite)])).Method(hmGet).Accept('application/json');
    if AETag <> '' then
      LReq := LReq.Header('If-None-Match', AETag);
    var LResp := LReq.Send;
    case LResp.StatusCode of
      200:
        begin
          AEnvelope := LResp.Body;
          AETag := LResp.GetHeader('ETag');
          Result := mfChanged;
        end;
      304:
        Result := mfNotModified;
    else
      AError := Format('HTTP %d', [LResp.StatusCode]);
      Result := mfFailed;
    end;
  except
    on E: Exception do
    begin
      AError := E.ClassName + ': ' + E.Message;
      Result := mfFailed;
    end;
  end;
end;

constructor TSCHttpBlobSource.Create(const ABaseUrl: string);
begin
  inherited Create;
  FClient := TSCRestClient.New(ABaseUrl);
end;

function TSCHttpBlobSource.Fetch(const ASha256, ADestFile: string; out AError: string): Boolean;
begin
  AError := '';
  try
    Result := FClient.Download('/v1/blobs/' + ASha256.ToLower, ADestFile);
    if not Result then
      AError := Format(SRes(@SUpdateHttp_01), [ASha256]);
  except
    on E: Exception do
    begin
      AError := E.ClassName + ': ' + E.Message;
      Result := False;
    end;
  end;
end;

end.
