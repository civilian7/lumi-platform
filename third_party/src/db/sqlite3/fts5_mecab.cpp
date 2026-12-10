/*
** fts5_mecab.cpp — FTS5 mecab-ko 한국어 형태소 토크나이저
**
** SQLite FTS5 에 "mecab" 토크나이저를 등록한다. mecab-ko(은전한닢) 형태소 분석기로
** 한국어 텍스트를 형태소 단위로 분리하므로, 교착어인 한국어의 조사/어미를 분리해
** unicode61(어절 단위)보다 정확한 검색 재현율을 제공한다. (예: "환자의" → 환자 + 의)
**
** 사용:  CREATE VIRTUAL TABLE t USING fts5(x, tokenize = 'mecab');
**        CREATE VIRTUAL TABLE t USING fts5(x, tokenize = 'mecab dicdir=C:\path\mecab-ko-dic');
**
** 사전(mecab-ko-dic)은 용량(약 330MB)이 커 DLL 에 포함하지 않고 외부 폴더로 배포한다.
** dicdir 인자를 생략하면 lumisqlite.dll 과 같은 폴더의 'mecab-ko-dic' 하위 폴더를 찾는다.
**
** ── 우아한 성능 저하(graceful degradation) ──
** 사전이 없으면 CREATE VIRTUAL TABLE 은 성공하되(런타임 오류 없음), 형태소 분석 대신
** 유니코드 공백/구두점 기준 폴백 토크나이징으로 동작한다. 즉 "사용만 안 되는" 상태이며
** 크래시하지 않는다. (사전 미배포 시 한국어 형태소 검색 품질만 저하)
**
** mecab-ko 정적 라이브러리(libmecab.a, /MD)에 링크한다. DllMain 에서
** sqlite3_auto_extension 으로 모든 연결에 자동 등록(lumisqlite.cpp).
*/

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  ifndef NOMINMAX
#    define NOMINMAX
#  endif
#  include <windows.h>
#endif

#define MECAB_STATIC   /* mecab.h: dllimport 대신 일반 extern 사용(정적 링크) */

#include "sqlite3.h"   /* fts5_api / fts5_tokenizer / Fts5Tokenizer 정의 포함(sqlite3mc) */
#include "mecab.h"     /* mecab C API (mecab_new/mecab_sparse_tonode2/...) */

#include <string.h>
#include <stdlib.h>

/* ── 토크나이저 인스턴스 ──
**   mecab 핸들은 첫 토크나이즈 시점에 지연 생성(lazy)한다. xCreate 단계에서 생성하면
**   사전 부재 시 CREATE VIRTUAL TABLE 자체가 실패하므로, 지연 생성으로 테이블 생성은
**   항상 성공시키고 사전 부재는 폴백 토크나이징으로 흡수한다. */
typedef struct MecabTokenizer {
  mecab_t *pMecab;        /* mecab 핸들. NULL = 미초기화 또는 사전 부재(폴백 모드) */
  int      bTried;        /* 초기화 시도 여부(중복 시도 방지) */
  char     zDicDir[1024]; /* 사전 폴더 경로(UTF-8). "" = DLL 옆 기본 경로 사용 */
} MecabTokenizer;

/* ── DLL(자기 자신) 폴더 경로를 UTF-8 로 얻는다(Windows). ──
**   dicdir 미지정 시 DLL 옆 'mecab-ko-dic' 을 기본 사전으로 사용하기 위함. */
#ifdef _WIN32
static int mecabModuleDir(char *zOut, int nOut){
  HMODULE hMod = 0;
  if( !GetModuleHandleExW(
        GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
        (LPCWSTR)(void*)&mecabModuleDir, &hMod) ){
    return 0;
  }

  wchar_t wPath[1024];
  DWORD n = GetModuleFileNameW(hMod, wPath, (DWORD)(sizeof(wPath)/sizeof(wPath[0])));
  if( n==0 || n>=sizeof(wPath)/sizeof(wPath[0]) ){
    return 0;
  }

  /* 마지막 '\' 까지만 남겨 폴더 경로로 만든다. */
  for( DWORD i=n; i>0; i-- ){
    if( wPath[i-1]==L'\\' || wPath[i-1]==L'/' ){
      wPath[i-1] = 0;
      break;
    }
  }

  int r = WideCharToMultiByte(CP_UTF8, 0, wPath, -1, zOut, nOut, NULL, NULL);
  return r>0 ? 1 : 0;
}
#endif

/* ── mecab 핸들 지연 생성. 실패 시 NULL 유지(폴백 모드). ── */
static void mecabEnsure(MecabTokenizer *p){
  if( p->bTried ){
    return;
  }

  p->bTried = 1;

  char zDic[1024];
  zDic[0] = 0;
  if( p->zDicDir[0] ){
    strncpy(zDic, p->zDicDir, sizeof(zDic)-1);
    zDic[sizeof(zDic)-1] = 0;
  }
  else{
#ifdef _WIN32
    char zMod[1024];
    if( mecabModuleDir(zMod, (int)sizeof(zMod)) ){
      /* DLL 폴더 + "mecab-ko-dic" */
      int n = (int)strlen(zMod);
      if( n>0 && zMod[n-1]!='\\' && zMod[n-1]!='/' && n < (int)sizeof(zMod)-1 ){
        zMod[n++] = '\\';
        zMod[n] = 0;
      }
      strncpy(zDic, zMod, sizeof(zDic)-1);
      zDic[sizeof(zDic)-1] = 0;
      strncat(zDic, "mecab-ko-dic", sizeof(zDic)-strlen(zDic)-1);
    }
#endif
  }

  if( zDic[0]==0 ){
    /* 사전 경로를 알 수 없음 → 폴백 모드 */
    return;
  }

  /* mecab_new(argc, argv) 로 명시 인자 전달(경로에 공백이 있어도 안전).
  **   -d <dicdir> : 시스템 사전 폴더, -r <dicdir>\dicrc : 리소스 파일. */
  char zRc[1100];
  zRc[0] = 0;
  {
    int n = (int)strlen(zDic);
    strncpy(zRc, zDic, sizeof(zRc)-1);
    zRc[sizeof(zRc)-1] = 0;
    if( n>0 && zDic[n-1]!='\\' && zDic[n-1]!='/' ){
      strncat(zRc, "\\", sizeof(zRc)-strlen(zRc)-1);
    }
    strncat(zRc, "dicrc", sizeof(zRc)-strlen(zRc)-1);
  }

  char *argv[5];
  argv[0] = (char*)"lumisqlite";
  argv[1] = (char*)"-d";
  argv[2] = zDic;
  argv[3] = (char*)"-r";
  argv[4] = zRc;

  /* mecab_new 는 실패 시 NULL 반환(예외/크래시 없음) → 폴백 모드로 흡수. */
  p->pMecab = mecab_new(5, argv);
}

/* ── 폴백 토크나이저: 유니코드 비단어 바이트(ASCII 공백/구두점) 기준 분할. ──
**   사전 부재 시 최소한의 검색성을 유지(Latin 식별자 등). ASCII 대문자는 소문자화. */
static int mecabFallbackTokenize(
  void *pCtx,
  const char *pText, int nText,
  int (*xToken)(void*, int, const char*, int, int, int)
){
  char buf[256];
  int rc = SQLITE_OK;
  int i = 0;
  while( i < nText ){
    /* 토큰 시작 찾기: ASCII 공백/구두점이 아닌 바이트 */
    unsigned char c = (unsigned char)pText[i];
    if( c<0x80 && !(((c|0x20)>='a'&&(c|0x20)<='z') || (c>='0'&&c<='9')) ){
      i++;
      continue;
    }

    int start = i;
    int blen = 0;
    while( i < nText ){
      unsigned char d = (unsigned char)pText[i];
      if( d<0x80 && !(((d|0x20)>='a'&&(d|0x20)<='z') || (d>='0'&&d<='9')) ){
        break;
      }

      if( blen < (int)sizeof(buf) ){
        /* ASCII 대문자 → 소문자 */
        if( d>='A' && d<='Z' ){
          buf[blen] = (char)(d + 32);
        }
        else{
          buf[blen] = (char)d;
        }

        blen++;
      }

      i++;
    }

    if( blen>0 ){
      rc = xToken(pCtx, 0, buf, blen, start, i);
      if( rc!=SQLITE_OK ){
        break;
      }
    }
  }

  return rc;
}

static int mecabCreate(void *pCtx, const char **azArg, int nArg, Fts5Tokenizer **ppOut){
  (void)pCtx;
  MecabTokenizer *p = (MecabTokenizer*)sqlite3_malloc(sizeof(MecabTokenizer));
  if( p==0 ){
    return SQLITE_NOMEM;
  }

  memset(p, 0, sizeof(*p));

  /* 인자 파싱: 'dicdir=<경로>' 형태만 인식. 경로에 공백이 있으면 FTS5 가 따옴표로
  **   묶어 단일 인자로 전달하므로 그대로 받는다. */
  for( int i=0; i<nArg; i++ ){
    if( azArg[i] && strncmp(azArg[i], "dicdir=", 7)==0 ){
      const char *zVal = azArg[i] + 7;
      strncpy(p->zDicDir, zVal, sizeof(p->zDicDir)-1);
      p->zDicDir[sizeof(p->zDicDir)-1] = 0;
    }
  }

  *ppOut = (Fts5Tokenizer*)p;
  return SQLITE_OK;
}

static void mecabDelete(Fts5Tokenizer *pTok){
  MecabTokenizer *p = (MecabTokenizer*)pTok;
  if( p ){
    if( p->pMecab ){
      mecab_destroy(p->pMecab);
    }

    sqlite3_free(p);
  }
}

static int mecabTokenize(
  Fts5Tokenizer *pTok, void *pCtx, int flags,
  const char *pText, int nText,
  int (*xToken)(void*, int, const char*, int, int, int)
){
  (void)flags;
  MecabTokenizer *p = (MecabTokenizer*)pTok;
  if( nText<=0 ){
    return SQLITE_OK;
  }

  mecabEnsure(p);

  /* 사전 부재(폴백 모드) — 크래시 없이 최소 토크나이징 */
  if( p->pMecab==0 ){
    return mecabFallbackTokenize(pCtx, pText, nText, xToken);
  }

  /* mecab 형태소 분석. surface 포인터는 입력 버퍼(pText) 내부를 가리키므로
  **   바이트 오프셋 = surface - pText 로 정확히 계산된다. */
  const mecab_node_t *node = mecab_sparse_tonode2(p->pMecab, pText, (size_t)nText);
  if( node==0 ){
    /* 분석 실패 시에도 폴백으로 흡수 */
    return mecabFallbackTokenize(pCtx, pText, nText, xToken);
  }

  char buf[512];
  int rc = SQLITE_OK;
  for( ; node!=0; node = node->next ){
    /* 문장 시작/끝 가상 노드는 건너뜀 */
    if( node->stat==MECAB_BOS_NODE || node->stat==MECAB_EOS_NODE ){
      continue;
    }

    int len = (int)node->length;
    if( len<=0 ){
      continue;
    }

    int off = (int)(node->surface - pText);
    if( off<0 || off+len>nText ){
      continue;   /* 방어적: 입력 범위를 벗어나면 건너뜀 */
    }

    /* 토큰 바이트 복사 + ASCII 대문자 소문자화(한국어 UTF-8 바이트는 그대로) */
    const char *pSurf = node->surface;
    char *pBuf = buf;
    char *pAlloc = 0;
    if( len > (int)sizeof(buf) ){
      pAlloc = (char*)sqlite3_malloc(len);
      if( pAlloc==0 ){
        rc = SQLITE_NOMEM;
        break;
      }

      pBuf = pAlloc;
    }

    for( int i=0; i<len; i++ ){
      unsigned char c = (unsigned char)pSurf[i];
      if( c>='A' && c<='Z' ){
        pBuf[i] = (char)(c + 32);
      }
      else{
        pBuf[i] = (char)c;
      }
    }

    rc = xToken(pCtx, 0, pBuf, len, off, off+len);

    if( pAlloc ){
      sqlite3_free(pAlloc);
    }

    if( rc!=SQLITE_OK ){
      break;
    }
  }

  return rc;
}

/* ── fts5_api 핸들 획득(표준 패턴) ── */
static fts5_api *mecab_fts5_api_from_db(sqlite3 *db){
  fts5_api *pRet = 0;
  sqlite3_stmt *pStmt = 0;
  if( SQLITE_OK==sqlite3_prepare_v2(db, "SELECT fts5(?1)", -1, &pStmt, 0) ){
    sqlite3_bind_pointer(pStmt, 1, (void*)&pRet, "fts5_api_ptr", 0);
    sqlite3_step(pStmt);
  }

  sqlite3_finalize(pStmt);
  return pRet;
}

/* ── 등록 진입점(sqlite3_auto_extension 으로 모든 연결에 등록) ── */
extern "C" int sqlite3_fts5mecab_init(sqlite3 *db, char **pzErrMsg, const sqlite3_api_routines *pApi){
  (void)pzErrMsg;
  (void)pApi;
  static fts5_tokenizer tokenizer = { mecabCreate, mecabDelete, mecabTokenize };
  fts5_api *p = mecab_fts5_api_from_db(db);
  if( p==0 ){
    /* FTS5 가 없으면 조용히 무시(다른 자동확장에 영향 없음) */
    return SQLITE_OK;
  }

  return p->xCreateTokenizer(p, "mecab", (void*)p, &tokenizer, 0);
}
