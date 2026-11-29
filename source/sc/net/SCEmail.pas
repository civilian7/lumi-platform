unit SCEmail;

{******************************************************************************
  TSCEmail / TSCSmtpClient / TSCImapClient / TSCPop3Client
  sc_email.dll 고수준 Delphi 래퍼.

  사용 예 (SMTP 발송):
    var LMail := TSCEmail.Create;
    try
      LMail.SetFrom('bot@company.com', 'Bot');
      LMail.AddTo('user@company.com');
      LMail.SetSubject('보고서');
      LMail.SetBodyHtml('<h1>보고서</h1>');
      LMail.AddAttachment('C:\report.xlsx');
      LMail.SendSimple('smtp.company.com', 587, 'user', 'pass', SC_MAIL_TLS_STARTTLS);
    finally
      LMail.Free;
    end;

  사용 예 (IMAP 수신):
    var LImap := TSCImapClient.Create('imap.gmail.com', 993, 'user', 'pass', SC_MAIL_TLS_IMPLICIT);
    try
      var LFolders := LImap.ListFolders;
      LImap.Select('INBOX');
      var LUids := LImap.Search('UNSEEN');
      for var LUid in LUids do
        var LHeaders := LImap.FetchHeaders(LUid);
    finally
      LImap.Free;
    end;
******************************************************************************}

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  SCEmail.Api;
{$ENDREGION}

type
  /// <summary>이메일 모듈 오류 예외</summary>
  ESCEmailError = class(Exception);

  /// <summary>
  ///   이메일 메시지 빌더
  /// </summary>
  TSCEmail = class
  private
    FHandle: HSCEmail;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>첨부 파일 추가</summary>
    procedure AddAttachment(const APath: string);
    /// <summary>숨은 참조 수신자 추가</summary>
    procedure AddBcc(const AAddress: string; const AName: string = '');
    /// <summary>참조 수신자 추가</summary>
    procedure AddCc(const AAddress: string; const AName: string = '');
    /// <summary>본문 HTML 에서 cid: 로 참조할 인라인 이미지 추가</summary>
    procedure AddInlineImage(const APath, AContentId: string);
    /// <summary>수신자 추가</summary>
    procedure AddTo(const AAddress: string; const AName: string = '');
    /// <summary>메시지를 MIME 원문 바이트로 만든다</summary>
    function  BuildMime: RawByteString;
    /// <summary>
    ///   원스텝 발송 (connect + auth + send + close)
    /// </summary>
    function  SendSimple(const AHost: string; APort: Integer; const AUser, APass: string; ATls: Integer): Boolean;
    /// <summary>HTML 본문 설정</summary>
    procedure SetBodyHtml(const AHtml: string);
    /// <summary>텍스트 본문 설정</summary>
    procedure SetBodyText(const AText: string);
    /// <summary>보낸 사람 설정</summary>
    procedure SetFrom(const AAddress: string; const AName: string = '');
    /// <summary>사용자 정의 헤더 설정</summary>
    procedure SetHeader(const AName, AValue: string);
    /// <summary>메일 중요도 설정</summary>
    procedure SetPriority(APriority: Integer);
    /// <summary>회신 주소 설정</summary>
    procedure SetReplyTo(const AAddress: string);
    /// <summary>제목 설정</summary>
    procedure SetSubject(const ASubject: string);

    /// <summary>네이티브 메시지 핸들</summary>
    property Handle: HSCEmail read FHandle;
  end;

  /// <summary>
  ///   SMTP 클라이언트 (세션 유지)
  /// </summary>
  TSCSmtpClient = class
  private
    FHandle: HSCSmtp;
  public
    constructor Create(const AHost: string; APort: Integer; ATls: Integer);
    destructor Destroy; override;

    /// <summary>사용자 이름과 암호로 인증</summary>
    procedure Auth(const AUser, APass: string);
    /// <summary>OAuth2 액세스 토큰으로 인증</summary>
    procedure AuthOAuth2(const AUser, AToken: string);
    /// <summary>메시지 발송</summary>
    procedure Send(AEmail: TSCEmail);
  end;

  /// <summary>
  ///   IMAP 클라이언트
  /// </summary>
  TSCImapClient = class
  private
    FHandle: HSCImap;
  public
    constructor Create(const AHost: string; APort: Integer; const AUser, APass: string; ATls: Integer);
    destructor Destroy; override;

    /// <summary>메시지 플래그 제거</summary>
    procedure ClearFlag(AUid: Integer; const AFlag: string);
    /// <summary>메시지 삭제</summary>
    procedure Delete(AUid: Integer);
    /// <summary>메시지 본문 텍스트 가져오기</summary>
    function  FetchBody(AUid: Integer): string;
    /// <summary>메시지 헤더 가져오기 (JSON 문자열)</summary>
    function  FetchHeaders(AUid: Integer): string;
    /// <summary>첨부 목록 가져오기 (JSON 문자열)</summary>
    function  ListAttachments(AUid: Integer): string;
    /// <summary>폴더 목록 가져오기 (JSON 문자열)</summary>
    function  ListFolders: string;
    /// <summary>메시지를 다른 폴더로 이동</summary>
    procedure Move(AUid: Integer; const ADestFolder: string);
    /// <summary>AUid 메시지의 AIndex 번째 첨부를 파일로 저장</summary>
    procedure SaveAttachment(AUid, AIndex: Integer; const ADestPath: string);
    /// <summary>검색 결과 (JSON 문자열)</summary>
    function  Search(const ACriteria: string): string;
    /// <summary>폴더를 선택하고 메시지 수 반환</summary>
    function  Select(const AFolder: string): Integer;
    /// <summary>메시지 플래그 설정</summary>
    procedure SetFlag(AUid: Integer; const AFlag: string);
  end;

  /// <summary>
  ///   POP3 클라이언트
  /// </summary>
  TSCPop3Client = class
  private
    FHandle: HSCPop3;
  public
    constructor Create(const AHost: string; APort: Integer; const AUser, APass: string; ATls: Integer);
    destructor Destroy; override;

    /// <summary>메시지 삭제</summary>
    procedure Delete(AMsgNum: Integer);
    /// <summary>메시지 본문 텍스트 가져오기</summary>
    function  FetchBody(AMsgNum: Integer): string;
    /// <summary>메시지 헤더 가져오기 (JSON 문자열)</summary>
    function  FetchHeaders(AMsgNum: Integer): string;
    /// <summary>메시지 목록 가져오기 (JSON 문자열)</summary>
    function  List: string;
    /// <summary>메일함의 메시지 수와 전체 크기 조회</summary>
    procedure Stat(out ACount, ASize: Integer);
  end;

/// <summary>
///   마지막 에러 메시지
/// </summary>
function SCEmailLastError: string;

implementation

function SCEmailLastError: string;
begin
  var LBuf: array[0..1023] of WideChar;
  sc_email_get_last_error(@LBuf[0], Length(LBuf));
  Result := LBuf;
end;

procedure Check(AResult: Int32);
begin
  if AResult <> SC_MAIL_OK then
    raise ESCEmailError.Create(SCEmailLastError);
end;

{$REGION 'TSCEmail'}
constructor TSCEmail.Create;
begin
  inherited Create;
  Check(sc_email_create(FHandle));
end;

destructor TSCEmail.Destroy;
begin
  if FHandle <> nil then
    sc_email_free(FHandle);
  inherited;
end;

procedure TSCEmail.AddAttachment(const APath: string);
begin
  Check(sc_email_add_attachment(FHandle, PWideChar(APath)));
end;

procedure TSCEmail.AddBcc(const AAddress, AName: string);
begin
  Check(sc_email_add_bcc(FHandle, PWideChar(AAddress), PWideChar(AName)));
end;

procedure TSCEmail.AddCc(const AAddress, AName: string);
begin
  Check(sc_email_add_cc(FHandle, PWideChar(AAddress), PWideChar(AName)));
end;

procedure TSCEmail.AddInlineImage(const APath, AContentId: string);
begin
  Check(sc_email_add_inline_image(FHandle, PWideChar(APath), PWideChar(AContentId)));
end;

procedure TSCEmail.AddTo(const AAddress, AName: string);
begin
  Check(sc_email_add_to(FHandle, PWideChar(AAddress), PWideChar(AName)));
end;

function TSCEmail.BuildMime: RawByteString;
begin
  var LMime: PAnsiChar;
  var LLen: Int32;
  Check(sc_email_build_mime(FHandle, LMime, LLen));
  try
    SetLength(Result, LLen);
    Move(LMime^, Result[1], LLen);
  finally
    sc_email_free_buffer(LMime);
  end;
end;

function TSCEmail.SendSimple(const AHost: string; APort: Integer;
  const AUser, APass: string; ATls: Integer): Boolean;
begin
  Result := sc_smtp_send_simple(FHandle, PWideChar(AHost), APort,
    PWideChar(AUser), PWideChar(APass), ATls) = SC_MAIL_OK;
end;

procedure TSCEmail.SetBodyHtml(const AHtml: string);
begin
  Check(sc_email_set_body_html(FHandle, PWideChar(AHtml)));
end;

procedure TSCEmail.SetBodyText(const AText: string);
begin
  Check(sc_email_set_body_text(FHandle, PWideChar(AText)));
end;

procedure TSCEmail.SetFrom(const AAddress, AName: string);
begin
  Check(sc_email_set_from(FHandle, PWideChar(AAddress), PWideChar(AName)));
end;

procedure TSCEmail.SetHeader(const AName, AValue: string);
begin
  Check(sc_email_set_header(FHandle, PWideChar(AName), PWideChar(AValue)));
end;

procedure TSCEmail.SetPriority(APriority: Integer);
begin
  Check(sc_email_set_priority(FHandle, APriority));
end;

procedure TSCEmail.SetReplyTo(const AAddress: string);
begin
  Check(sc_email_set_reply_to(FHandle, PWideChar(AAddress)));
end;

procedure TSCEmail.SetSubject(const ASubject: string);
begin
  Check(sc_email_set_subject(FHandle, PWideChar(ASubject)));
end;

{ TSCSmtpClient }

{$ENDREGION}

{$REGION 'TSCSmtpClient'}
constructor TSCSmtpClient.Create(const AHost: string; APort, ATls: Integer);
begin
  inherited Create;
  Check(sc_smtp_connect(PWideChar(AHost), APort, ATls, FHandle));
end;

destructor TSCSmtpClient.Destroy;
begin
  if FHandle <> nil then
    sc_smtp_close(FHandle);
  inherited;
end;

procedure TSCSmtpClient.Auth(const AUser, APass: string);
begin
  Check(sc_smtp_auth(FHandle, PWideChar(AUser), PWideChar(APass)));
end;

procedure TSCSmtpClient.AuthOAuth2(const AUser, AToken: string);
begin
  Check(sc_smtp_auth_oauth2(FHandle, PWideChar(AUser), PWideChar(AToken)));
end;

procedure TSCSmtpClient.Send(AEmail: TSCEmail);
begin
  Check(sc_smtp_send(FHandle, AEmail.Handle));
end;

{ TSCImapClient }

{$ENDREGION}

{$REGION 'TSCImapClient'}
constructor TSCImapClient.Create(const AHost: string; APort: Integer;
  const AUser, APass: string; ATls: Integer);
begin
  inherited Create;
  Check(sc_imap_connect(PWideChar(AHost), APort, ATls, FHandle));
  Check(sc_imap_auth(FHandle, PWideChar(AUser), PWideChar(APass)));
end;

destructor TSCImapClient.Destroy;
begin
  if FHandle <> nil then
    sc_imap_close(FHandle);
  inherited;
end;

procedure TSCImapClient.ClearFlag(AUid: Integer; const AFlag: string);
begin
  Check(sc_imap_clear_flag(FHandle, AUid, PWideChar(AFlag)));
end;

procedure TSCImapClient.Delete(AUid: Integer);
begin
  Check(sc_imap_delete(FHandle, AUid));
end;

function TSCImapClient.FetchBody(AUid: Integer): string;
begin
  var LBody: PWideChar;
  Check(sc_imap_fetch_body(FHandle, AUid, LBody));
  try
    Result := LBody;
  finally
    sc_email_free_buffer(LBody);
  end;
end;

function TSCImapClient.FetchHeaders(AUid: Integer): string;
begin
  var LJson: PWideChar;
  Check(sc_imap_fetch_headers(FHandle, AUid, LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

function TSCImapClient.ListAttachments(AUid: Integer): string;
begin
  var LJson: PWideChar;
  Check(sc_imap_list_attachments(FHandle, AUid, LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

function TSCImapClient.ListFolders: string;
begin
  var LJson: PWideChar;
  Check(sc_imap_list_folders(FHandle, LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

procedure TSCImapClient.Move(AUid: Integer; const ADestFolder: string);
begin
  Check(sc_imap_move(FHandle, AUid, PWideChar(ADestFolder)));
end;

procedure TSCImapClient.SaveAttachment(AUid, AIndex: Integer; const ADestPath: string);
begin
  Check(sc_imap_save_attachment(FHandle, AUid, AIndex, PWideChar(ADestPath)));
end;

function TSCImapClient.Search(const ACriteria: string): string;
begin
  var LJson: PWideChar;
  Check(sc_imap_search(FHandle, PWideChar(ACriteria), LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

function TSCImapClient.Select(const AFolder: string): Integer;
begin
  Check(sc_imap_select(FHandle, PWideChar(AFolder), @Result));
end;

procedure TSCImapClient.SetFlag(AUid: Integer; const AFlag: string);
begin
  Check(sc_imap_set_flag(FHandle, AUid, PWideChar(AFlag)));
end;

{ TSCPop3Client }

{$ENDREGION}

{$REGION 'TSCPop3Client'}
constructor TSCPop3Client.Create(const AHost: string; APort: Integer;
  const AUser, APass: string; ATls: Integer);
begin
  inherited Create;
  Check(sc_pop3_connect(PWideChar(AHost), APort, ATls, FHandle));
  Check(sc_pop3_auth(FHandle, PWideChar(AUser), PWideChar(APass)));
end;

destructor TSCPop3Client.Destroy;
begin
  if FHandle <> nil then
    sc_pop3_close(FHandle);
  inherited;
end;

procedure TSCPop3Client.Delete(AMsgNum: Integer);
begin
  Check(sc_pop3_delete(FHandle, AMsgNum));
end;

function TSCPop3Client.FetchBody(AMsgNum: Integer): string;
begin
  var LBody: PWideChar;
  Check(sc_pop3_fetch_body(FHandle, AMsgNum, LBody));
  try
    Result := LBody;
  finally
    sc_email_free_buffer(LBody);
  end;
end;

function TSCPop3Client.FetchHeaders(AMsgNum: Integer): string;
begin
  var LJson: PWideChar;
  Check(sc_pop3_fetch_headers(FHandle, AMsgNum, LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

function TSCPop3Client.List: string;
begin
  var LJson: PWideChar;
  Check(sc_pop3_list(FHandle, LJson));
  try
    Result := LJson;
  finally
    sc_email_free_buffer(LJson);
  end;
end;

procedure TSCPop3Client.Stat(out ACount, ASize: Integer);
begin
  Check(sc_pop3_stat(FHandle, @ACount, @ASize));
end;

{$ENDREGION}

end.
