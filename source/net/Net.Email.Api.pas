{$WARN SYMBOL_PLATFORM OFF}
unit Net.Email.Api;

{******************************************************************************
  sc_email.dll import unit
  - SMTP 발송 (PLAIN/LOGIN/XOAUTH2, STARTTLS/Implicit TLS)
  - IMAP 수신 (폴더/검색/읽기/첨부/플래그/이동/삭제)
  - POP3 수신 (목록/읽기/삭제)
******************************************************************************}

interface

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

const
  SC_MAIL_OK             = 0;
  SC_MAIL_ERROR_PARAM    = -1;
  SC_MAIL_ERROR_CONNECT  = -2;
  SC_MAIL_ERROR_TLS      = -3;
  SC_MAIL_ERROR_AUTH     = -4;
  SC_MAIL_ERROR_PROTOCOL = -5;
  SC_MAIL_ERROR_SEND     = -6;
  SC_MAIL_ERROR_MEMORY   = -7;

  SC_MAIL_TLS_NONE     = 0;
  SC_MAIL_TLS_STARTTLS = 1;
  SC_MAIL_TLS_IMPLICIT = 2;

type
  HSCEmail = Pointer;
  HSCSmtp  = Pointer;
  HSCImap  = Pointer;
  HSCPop3  = Pointer;

const
  DLL_NAME = 'sc_email.dll';

{ ==== Email Builder ==== }
/// <summary>메일 빌더 핸들을 만들어 AEmail 로 돌려준다. 해제는 sc_email_free 로 한다.</summary>
function sc_email_create(out AEmail: HSCEmail): Int32; stdcall; external DLL_NAME delayed;
/// <summary>메일 빌더 핸들을 해제한다.</summary>
function sc_email_free(AEmail: HSCEmail): Int32; stdcall; external DLL_NAME delayed;
/// <summary>보내는 사람 주소와 표시 이름을 지정한다.</summary>
function sc_email_set_from(AEmail: HSCEmail; AAddr, AName: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>받는 사람(To)을 추가한다.</summary>
function sc_email_add_to(AEmail: HSCEmail; AAddr, AName: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>참조(Cc)를 추가한다.</summary>
function sc_email_add_cc(AEmail: HSCEmail; AAddr, AName: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>숨은 참조(Bcc)를 추가한다.</summary>
function sc_email_add_bcc(AEmail: HSCEmail; AAddr, AName: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>회신 주소를 지정한다.</summary>
function sc_email_set_reply_to(AEmail: HSCEmail; AAddr: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>제목을 지정한다.</summary>
function sc_email_set_subject(AEmail: HSCEmail; ASubj: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>본문을 일반 텍스트로 지정한다.</summary>
function sc_email_set_body_text(AEmail: HSCEmail; AText: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>본문을 HTML 로 지정한다.</summary>
function sc_email_set_body_html(AEmail: HSCEmail; AHtml: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>파일 경로의 파일을 첨부로 추가한다.</summary>
function sc_email_add_attachment(AEmail: HSCEmail; APath: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>파일을 인라인 이미지로 추가한다. 본문에서는 ACid 를 Content-ID 로 참조한다.</summary>
function sc_email_add_inline_image(AEmail: HSCEmail; APath, ACid: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>사용자 지정 헤더를 AName·AVal 로 지정한다.</summary>
function sc_email_set_header(AEmail: HSCEmail; AName, AVal: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>중요도를 지정한다. 1 은 높음, 3 은 보통, 5 는 낮음이다.</summary>
function sc_email_set_priority(AEmail: HSCEmail; APriority: Int32): Int32; stdcall; external DLL_NAME delayed;
/// <summary>빌더 내용으로 원시 MIME 을 만들어 AOut·ALen 으로 돌려준다. 주의: AOut 은 sc_email_free_buffer 로 해제한다. FreeMem 으로 해제하지 않는다.</summary>
function sc_email_build_mime(AEmail: HSCEmail; out AOut: PAnsiChar; out ALen: Int32): Int32; stdcall; external DLL_NAME delayed;
/// <summary>DLL 이 할당해 돌려준 출력 버퍼를 해제한다.</summary>
procedure sc_email_free_buffer(ABuf: Pointer); stdcall; external DLL_NAME delayed;

{ ==== SMTP ==== }
/// <summary>SMTP 서버에 연결하고 세션 핸들을 ASmtp 로 돌려준다. ATls 는 SC_MAIL_TLS_* 값이다.</summary>
function sc_smtp_connect(AHost: PWideChar; APort, ATls: Int32; out ASmtp: HSCSmtp): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ID·비밀번호(PLAIN 또는 LOGIN)로 인증한다.</summary>
function sc_smtp_auth(ASmtp: HSCSmtp; AUser, APass: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>OAuth2 토큰(XOAUTH2)으로 인증한다.</summary>
function sc_smtp_auth_oauth2(ASmtp: HSCSmtp; AUser, AToken: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>빌더의 메일을 연결된 SMTP 세션으로 보낸다.</summary>
function sc_smtp_send(ASmtp: HSCSmtp; AEmail: HSCEmail): Int32; stdcall; external DLL_NAME delayed;
/// <summary>SMTP 세션을 닫는다.</summary>
function sc_smtp_close(ASmtp: HSCSmtp): Int32; stdcall; external DLL_NAME delayed;
/// <summary>연결·인증·발송·종료를 한 번에 수행한다.</summary>
function sc_smtp_send_simple(AEmail: HSCEmail; AHost: PWideChar; APort: Int32; AUser, APass: PWideChar; ATls: Int32): Int32; stdcall; external DLL_NAME delayed;

{ ==== IMAP ==== }
/// <summary>IMAP 서버에 연결하고 세션 핸들을 AImap 으로 돌려준다. ATls 는 SC_MAIL_TLS_* 값이다.</summary>
function sc_imap_connect(AHost: PWideChar; APort, ATls: Int32; out AImap: HSCImap): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ID·비밀번호로 인증한다.</summary>
function sc_imap_auth(AImap: HSCImap; AUser, APass: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>OAuth2 토큰으로 인증한다.</summary>
function sc_imap_auth_oauth2(AImap: HSCImap; AUser, AToken: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>IMAP 세션을 닫는다.</summary>
function sc_imap_close(AImap: HSCImap): Int32; stdcall; external DLL_NAME delayed;
/// <summary>폴더 목록을 JSON 배열로 AJson 에 돌려준다. 주의: AJson 은 sc_email_free_buffer 로 해제한다.</summary>
function sc_imap_list_folders(AImap: HSCImap; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>폴더를 선택하고 메시지 수를 ACount 에 돌려준다.</summary>
function sc_imap_select(AImap: HSCImap; AFolder: PWideChar; ACount: PInteger): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ACriteria 검색 조건(예: UNSEEN)에 맞는 UID 목록을 JSON 배열로 AJson 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_imap_search(AImap: HSCImap; ACriteria: PWideChar; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 헤더를 JSON 으로 AJson 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_imap_fetch_headers(AImap: HSCImap; AUid: Int32; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 본문(디코딩된 텍스트)을 ABody 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_imap_fetch_body(AImap: HSCImap; AUid: Int32; out ABody: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 원시 MIME 을 AMime·ALen 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_imap_fetch_raw(AImap: HSCImap; AUid: Int32; out AMime: PAnsiChar; out ALen: Int32): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 첨부 목록을 JSON 으로 AJson 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_imap_list_attachments(AImap: HSCImap; AUid: Int32; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 AIdx 번째 첨부를 ADest 경로에 저장한다. AIdx 는 0 부터 센다.</summary>
function sc_imap_save_attachment(AImap: HSCImap; AUid, AIdx: Int32; ADest: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지에 플래그를 설정한다. 예: \Seen, \Deleted, \Flagged</summary>
function sc_imap_set_flag(AImap: HSCImap; AUid: Int32; AFlag: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지의 플래그를 해제한다.</summary>
function sc_imap_clear_flag(AImap: HSCImap; AUid: Int32; AFlag: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지를 ADest 폴더로 옮긴다.</summary>
function sc_imap_move(AImap: HSCImap; AUid: Int32; ADest: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>AUid 메시지에 \Deleted 플래그를 설정하고 EXPUNGE 한다. 주의: EXPUNGE 는 선택된 폴더의 \Deleted 메시지를 모두 영구 삭제한다.</summary>
function sc_imap_delete(AImap: HSCImap; AUid: Int32): Int32; stdcall; external DLL_NAME delayed;

{ ==== POP3 ==== }
/// <summary>POP3 서버에 연결하고 세션 핸들을 APop3 로 돌려준다. ATls 는 SC_MAIL_TLS_* 값이다.</summary>
function sc_pop3_connect(AHost: PWideChar; APort, ATls: Int32; out APop3: HSCPop3): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ID·비밀번호로 인증한다.</summary>
function sc_pop3_auth(APop3: HSCPop3; AUser, APass: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>POP3 세션을 닫는다. 삭제 표시된 메시지는 이때 실제로 삭제된다.</summary>
function sc_pop3_close(APop3: HSCPop3): Int32; stdcall; external DLL_NAME delayed;
/// <summary>메시지 수와 전체 크기를 ACount·ASize 에 돌려준다.</summary>
function sc_pop3_stat(APop3: HSCPop3; ACount, ASize: PInteger): Int32; stdcall; external DLL_NAME delayed;
/// <summary>메시지 목록을 JSON 배열로 AJson 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_pop3_list(APop3: HSCPop3; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ANum 번째 메시지의 헤더를 JSON 으로 AJson 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_pop3_fetch_headers(APop3: HSCPop3; ANum: Int32; out AJson: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ANum 번째 메시지의 본문(디코딩된 텍스트)을 ABody 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_pop3_fetch_body(APop3: HSCPop3; ANum: Int32; out ABody: PWideChar): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ANum 번째 메시지의 원시 MIME 을 AMime·ALen 에 돌려준다. 해제는 sc_email_free_buffer 로 한다.</summary>
function sc_pop3_fetch_raw(APop3: HSCPop3; ANum: Int32; out AMime: PAnsiChar; out ALen: Int32): Int32; stdcall; external DLL_NAME delayed;
/// <summary>ANum 번째 메시지를 삭제 표시한다. 실제 삭제는 sc_pop3_close 에서 이뤄진다.</summary>
function sc_pop3_delete(APop3: HSCPop3; ANum: Int32): Int32; stdcall; external DLL_NAME delayed;

{ ==== Error ==== }
/// <summary>마지막 오류 메시지를 AOut 에 복사한다. AMaxLen 을 넘는 부분은 잘린다.</summary>
function sc_email_get_last_error(AOut: PWideChar; AMaxLen: Int32): Int32; stdcall; external DLL_NAME delayed;

{ ==== Init ==== }
/// <summary>WinSock 을 초기화한다. DLL 로드 시 자동 호출되므로 보통 직접 부르지 않는다.</summary>
procedure sc_email_init; stdcall; external DLL_NAME delayed;
/// <summary>WinSock 을 해제한다. DLL 언로드 시 자동 호출되므로 보통 직접 부르지 않는다.</summary>
procedure sc_email_cleanup; stdcall; external DLL_NAME delayed;

implementation

uses
  System.DllLoader;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(System.DllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
