{******************************************************************************}
{                                                                              }
{       SNI 기반 가상 호스트 — 도메인별 SSL_CTX 라우터                          }
{                                                                              }
{******************************************************************************}
unit Net.SniVhost;

(*
  SNI(Server Name Indication) 라우터 — 한 listener 에서 다중 도메인을 다른 인증서로 서비스.

  사용:
    var Router := TSniVhostRouter.Create;
    Router.Add('a.example.com', CtxA);     // 각 도메인의 cert 가 적용된 SSL_CTX
    Router.Add('b.example.com', CtxB);
    InstallSniVhostCallback(BaseCtx, Router);   // BaseCtx 가 listener 의 master

    // 핸드셰이크 중 SNI 의 server name 으로 router 매칭 → SSL_set_SSL_CTX 로 교체.
    // 매칭 실패 시 BaseCtx 의 기본 cert 그대로 사용.

  비고:
    - 라우터는 콜백 인자(SSL_CTX_set_tlsext_servername_arg)로 넘긴다 — 컨텍스트마다 다른 라우터를 걸 수 있다.
    - 주의: 라우터를 해제하기 전에 UninstallSniVhostCallback 으로 떼거나, 그 컨텍스트로 더는 핸드셰이크하지 않게 한다.
      콜백이 해제된 라우터를 부른다.
    - 주의: 교체한 뒤의 핸드셰이크는 <b>가상 호스트 컨텍스트의</b> 콜백을 쓴다(ALPN 선택 등 — OpenSSL 은
      SNI 콜백 다음에 바뀐 컨텍스트에서 ALPN 콜백을 읽는다). ACME TLS-ALPN-01 을 가상 호스트에서도 받으려면
      InstallAcmeAlpnCallback 을 가상 호스트 컨텍스트마다 건다.
*)

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,

  Net.OpenSSL,
  Net.OpenSSL.Crypto;
{$ENDREGION}

type
  /// <summary>SNI 호스트 이름별 SSL_CTX 를 찾아 주는 라우터. 도메인은 대소문자를 구분하지 않는다.</summary>
  TSniVhostRouter = class
  strict private
    FLock: TCriticalSection;
    FMap: TDictionary<string, PSSL_CTX>;
  public
    constructor Create;
    destructor  Destroy; override;
    /// <summary>ADomain 에 컨텍스트를 등록한다. 같은 도메인이면 덮어쓰고, 빈 도메인이나 nil 컨텍스트는 무시한다.</summary>
    /// <remarks>주의: 라우터는 컨텍스트를 해제하지 않는다. 수명은 호출자가 관리한다.</remarks>
    procedure Add(const ADomain: string; const ACtx: PSSL_CTX);
    /// <summary>ADomain 의 등록을 지운다.</summary>
    procedure Remove(const ADomain: string);
    /// <summary>ADomain 에 등록된 컨텍스트를 찾는다.</summary>
    function  TryLookup(const ADomain: string; out ACtx: PSSL_CTX): Boolean;
    /// <summary>등록된 도메인 수.</summary>
    function  Count: Integer;
    /// <summary>모든 등록을 지운다.</summary>
    procedure Clear;
  end;

/// <summary>SNI 콜백 설치. 라우터는 호출자가 소유/유지.</summary>
/// <remarks>컨텍스트마다 따로 건다 — 다른 컨텍스트에 다른 라우터를 걸어도 서로 덮지 않는다.
/// 주의: 가상 호스트 컨텍스트로 바뀐 뒤의 ALPN 선택은 그 컨텍스트의 콜백을 쓴다(유닛 머리말 참조).</remarks>
procedure InstallSniVhostCallback(const ABaseCtx: PSSL_CTX; const ARouter: TSniVhostRouter);

/// <summary>ABaseCtx 의 SNI 콜백과 라우터 인자를 뗀다. 라우터를 해제하기 전에 부른다.</summary>
procedure UninstallSniVhostCallback(const ABaseCtx: PSSL_CTX);

implementation

const
  // SSL_CTX_set_tlsext_servername_arg 는 매크로다 — SSL_CTX_ctrl(ctx, 54, 0, arg).
  SSL_CTRL_SET_TLSEXT_SERVERNAME_ARG_ = 54;

const
  SSL_TLSEXT_ERR_OK_         = 0;
  SSL_TLSEXT_ERR_ALERT_FATAL_= 2;
  SSL_TLSEXT_ERR_NOACK_      = 3;

function SniSelectCb(s: PSSL; out al: Integer; arg: Pointer): Integer; cdecl;
var
  LName: string;
  LCtx: PSSL_CTX;
begin
  Result := SSL_TLSEXT_ERR_NOACK_;
  if (arg = nil) then Exit;
  try
    LName := TOpenSSLCrypto.GetServerName(s);
    if (LName = '') then Exit;
    if TSniVhostRouter(arg).TryLookup(LowerCase(LName), LCtx) and (LCtx <> nil) then
    begin
      TOpenSSLCrypto.SetSslCtx(s, LCtx);
      Result := SSL_TLSEXT_ERR_OK_;
    end;
  except
    // 콜백 안에서 예외가 cdecl 경계 밖으로 새지 않게.
    Result := SSL_TLSEXT_ERR_NOACK_;
  end;
end;

{ TSniVhostRouter }

constructor TSniVhostRouter.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FMap := TDictionary<string, PSSL_CTX>.Create;
end;

destructor TSniVhostRouter.Destroy;
begin
  FreeAndNil(FMap);
  FreeAndNil(FLock);
  inherited;
end;

procedure TSniVhostRouter.Add(const ADomain: string; const ACtx: PSSL_CTX);
begin
  if (ADomain = '') or (ACtx = nil) then Exit;
  FLock.Enter;
  try
    FMap.AddOrSetValue(LowerCase(ADomain), ACtx);
  finally
    FLock.Leave;
  end;
end;

procedure TSniVhostRouter.Remove(const ADomain: string);
begin
  FLock.Enter;
  try
    FMap.Remove(LowerCase(ADomain));
  finally
    FLock.Leave;
  end;
end;

function TSniVhostRouter.TryLookup(const ADomain: string; out ACtx: PSSL_CTX): Boolean;
begin
  FLock.Enter;
  try
    Result := FMap.TryGetValue(LowerCase(ADomain), ACtx);
  finally
    FLock.Leave;
  end;
end;

function TSniVhostRouter.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FMap.Count;
  finally
    FLock.Leave;
  end;
end;

procedure TSniVhostRouter.Clear;
begin
  FLock.Enter;
  try
    FMap.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure InstallSniVhostCallback(const ABaseCtx: PSSL_CTX; const ARouter: TSniVhostRouter);
begin
  if (ABaseCtx = nil) then
    raise Exception.Create('InstallSniVhostCallback: ABaseCtx is nil');
  if (ARouter = nil) then
    raise Exception.Create('InstallSniVhostCallback: ARouter is nil');
  if not Assigned(SSL_CTX_ctrl) then
    raise Exception.Create('InstallSniVhostCallback: OpenSSL not loaded');
  // 인자를 먼저 건다 — 콜백이 걸린 순간 핸드셰이크가 들어와도 nil 인자로 NOACK 할 뿐이다.
  SSL_CTX_ctrl(ABaseCtx, SSL_CTRL_SET_TLSEXT_SERVERNAME_ARG_, 0, MarshaledAString(Pointer(ARouter)));
  TOpenSSLCrypto.SetServerNameCallback(ABaseCtx, @SniSelectCb, nil);
end;

procedure UninstallSniVhostCallback(const ABaseCtx: PSSL_CTX);
begin
  if (ABaseCtx = nil) or not Assigned(SSL_CTX_ctrl) then Exit;
  TOpenSSLCrypto.SetServerNameCallback(ABaseCtx, nil, nil);
  SSL_CTX_ctrl(ABaseCtx, SSL_CTRL_SET_TLSEXT_SERVERNAME_ARG_, 0, nil);
end;

end.
