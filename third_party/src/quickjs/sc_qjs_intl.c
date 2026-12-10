/*
 * sc_qjs_intl.c - Intl (ECMA-402). 무엇이 들어 있는지는 sc_qjs_intl.h 를 본다.
 *
 * ICU 를 <헤더 없이> 런타임 바인딩한다. 윈도우 10 1703+ 는 시스템에 ICU 를 들고
 * 있는데(icu.dll), SDK 헤더/임포트 라이브러리는 배포 대상 PC 마다 있다고 보장할 수
 * 없다. 그래서 필요한 타입만 다시 선언하고 GetProcAddress 로 붙인다.
 *
 * 주의: 심볼 이름에 버전 접미어가 붙는 배포본이 있다(icuuc72.dll 의 u_errorName_72).
 *   윈도우의 icu.dll 은 접미어 없이 낸다 — 둘 다 받게 카나리 심볼로 접미어를 한 번
 *   탐지해 둔다. 어느 쪽도 못 찾으면 ICU 없음으로 보고 폴백으로 간다.
 *
 * 주의: ICU 함수는 __cdecl 이다(U_EXPORT2). x64 는 호출규약이 하나뿐이라 티가 안 나지만
 *   Win32 에서 __stdcall 로 선언하면 스택이 깨진다 — 반드시 __cdecl 로 적는다.
 *
 * 주의: 버전마다 없는 심볼이 있다. 윈도우 10 1903 은 ICU 64 라 unumrf_* 가 없고, 1903
 *   미만에는 ICU 자체가 없다. 그래서 <쓰는 심볼마다> 존재를 확인하고, 없으면 그
 *   기능만 폴백으로 내려간다(전체가 죽지 않는다).
 *
 * 폴백(ICU 없음): 3자리 묶기 . 소수 자릿수 반올림 . KRW/USD/EUR/JPY 기본 패턴 .
 *   퍼센트 . 코드포인트 비교(numeric/sensitivity 근사). locale 은 'ko' 또는 'en'
 *   으로 보고되므로 resolvedOptions().locale 을 보면 무엇이 일어났는지 알 수 있다.
 *   (3단계 폴백의 정확한 범위는 sc_qjs_intl.h 의 목록을 본다.)
 *
 * 테스트 훅: 환경변수 SC_QJS_ICU_DLL 에 DLL 이름을 주면 icu.dll 대신 그것을 연다.
 *   없는 이름(예: sc_no_such_icu.dll)을 주면 폴백 경로를 그대로 시험할 수 있다.
 */

#include "sc_qjs_intl.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <wchar.h>
#include <wctype.h>
#include <windows.h>

/* ======================================================================
 *  클래스 ID 등록부 - 런타임마다 따로
 * ====================================================================== */

/* 주의: QuickJS 의 클래스 ID 는 런타임마다 따로 매긴다(JS_NewClassID 가 그 런타임의 카운터를
   올린다). 첫 런타임에서 받은 ID 를 전역에 두고 다음 런타임에서 다시 쓰면, 새 런타임의
   카운터는 그 ID 들을 지나가지 않았으므로 뒤에 클래스를 등록하는 쪽(델파이 브리지·자동화 등)이
   같은 번호를 받는다. 그 클래스의 JS_NewClass 는 이미 차 있어 실패하고, 그 객체가 우리
   파이널라이저(ICU close·free)로 풀려 힙이 깨진다. 그래서 (런타임, 클래스 정의) 마다 ID 를 받아
   여기 두고, 런타임이 풀릴 때 그 런타임의 항목을 지운다. */
typedef struct SCClassReg {
    JSRuntime* rt;
    const JSClassDef* def;
    JSClassID id;
    struct SCClassReg* next;
} SCClassReg;

static SRWLOCK g_class_reg_lock = SRWLOCK_INIT;
static SCClassReg* g_class_reg = NULL;

static void class_reg_forget_runtime(JSRuntime* rt, void* arg) {
    (void)arg;
    AcquireSRWLockExclusive(&g_class_reg_lock);
    SCClassReg** pp = &g_class_reg;
    while (*pp) {
        SCClassReg* e = *pp;
        if (e->rt == rt) {
            *pp = e->next;
            free(e);
        } else {
            pp = &e->next;
        }
    }
    ReleaseSRWLockExclusive(&g_class_reg_lock);
}

JSClassID sc_qjs_class_id(JSRuntime* rt, JSClassDef* def) {
    JSClassID id = 0;
    int rt_known = 0;
    AcquireSRWLockShared(&g_class_reg_lock);
    for (SCClassReg* e = g_class_reg; e; e = e->next) {
        if (e->rt != rt) continue;
        rt_known = 1;
        if (e->def == def) { id = e->id; break; }
    }
    ReleaseSRWLockShared(&g_class_reg_lock);
    if (id != 0) return id;

    /* 한 런타임은 한 스레드만 쓰므로 같은 (rt, def) 를 두 스레드가 동시에 등록하지 않는다. */
    SCClassReg* e = (SCClassReg*)malloc(sizeof(SCClassReg));
    if (!e) return 0;
    if (!rt_known && JS_AddRuntimeFinalizer(rt, class_reg_forget_runtime, NULL) < 0) {
        free(e);
        return 0;
    }
    JS_NewClassID(rt, &id);
    JS_NewClass(rt, id, def);
    e->rt = rt;
    e->def = def;
    e->id = id;
    AcquireSRWLockExclusive(&g_class_reg_lock);
    e->next = g_class_reg;
    g_class_reg = e;
    ReleaseSRWLockExclusive(&g_class_reg_lock);
    return id;
}

#define CLASS_ID(rt, name) sc_qjs_class_id((rt), &name##_class_def)

/* ======================================================================
 *  ICU 최소 선언 (헤더 없이)
 * ====================================================================== */

typedef uint16_t SCUChar;
typedef int32_t  SCUErrorCode;   /* UErrorCode 는 enum = int32 */
typedef int8_t   SCUBool;        /* ICU 68 이하 int8_t, 69+ bool - 둘 다 1바이트 */

#define SC_U_ZERO_ERROR 0
#define SC_U_FAILURE(e) ((e) > 0)

typedef void SCUCollator;
typedef void SCUNumberFormatter;
typedef void SCUFormattedNumber;
typedef void SCUNumberFormat;
typedef void SCUNumberingSystem;

/* UColAttribute (ucol.h - 값 고정) */
#define SC_UCOL_ALTERNATE_HANDLING 1
#define SC_UCOL_CASE_FIRST         2
#define SC_UCOL_CASE_LEVEL         3
#define SC_UCOL_STRENGTH           5
#define SC_UCOL_NUMERIC_COLLATION  7

/* UColAttributeValue */
#define SC_UCOL_PRIMARY        0
#define SC_UCOL_SECONDARY      1
#define SC_UCOL_TERTIARY       2
#define SC_UCOL_OFF           16
#define SC_UCOL_ON            17
#define SC_UCOL_SHIFTED       20
#define SC_UCOL_NON_IGNORABLE 21
#define SC_UCOL_LOWER_FIRST   24
#define SC_UCOL_UPPER_FIRST   25

/* ULocDataLocaleType */
#define SC_ULOC_ACTUAL_LOCALE 0
#define SC_ULOC_VALID_LOCALE  1

/* UNumberFormatStyle - 로케일 해석용으로만 쓴다 */
#define SC_UNUM_DECIMAL 1

typedef const char* (__cdecl *fn_u_errorName)(SCUErrorCode);
typedef void        (__cdecl *fn_u_getVersion)(uint8_t* versionArray);
typedef void        (__cdecl *fn_u_versionToString)(uint8_t* versionArray, char* result);
typedef char*       (__cdecl *fn_u_strToUTF8)(char* dest, int32_t destCapacity, int32_t* pDestLength,
                                              const SCUChar* src, int32_t srcLength, SCUErrorCode* ec);

typedef int32_t     (__cdecl *fn_uloc_forLanguageTag)(const char* langtag, char* localeID, int32_t cap,
                                                      int32_t* parsedLength, SCUErrorCode* err);
typedef int32_t     (__cdecl *fn_uloc_toLanguageTag)(const char* localeID, char* langtag, int32_t cap,
                                                     SCUBool strict, SCUErrorCode* err);
typedef const char* (__cdecl *fn_uloc_getDefault)(void);
typedef int32_t     (__cdecl *fn_uloc_getLanguage)(const char* localeID, char* language, int32_t cap,
                                                   SCUErrorCode* err);

typedef SCUCollator* (__cdecl *fn_ucol_open)(const char* loc, SCUErrorCode* status);
typedef void         (__cdecl *fn_ucol_close)(SCUCollator* coll);
typedef void         (__cdecl *fn_ucol_setAttribute)(SCUCollator* coll, int32_t attr, int32_t value,
                                                     SCUErrorCode* status);
typedef int32_t      (__cdecl *fn_ucol_strcollUTF8)(const SCUCollator* coll,
                                                    const char* source, int32_t sourceLength,
                                                    const char* target, int32_t targetLength,
                                                    SCUErrorCode* status);
typedef const char*  (__cdecl *fn_ucol_getLocaleByType)(const SCUCollator* coll, int32_t type,
                                                        SCUErrorCode* status);

typedef SCUNumberFormatter* (__cdecl *fn_unumf_open)(const SCUChar* skeleton, int32_t skeletonLen,
                                                     const char* locale, SCUErrorCode* ec);
typedef void                (__cdecl *fn_unumf_close)(SCUNumberFormatter* f);
typedef SCUFormattedNumber* (__cdecl *fn_unumf_openResult)(SCUErrorCode* ec);
typedef void                (__cdecl *fn_unumf_closeResult)(SCUFormattedNumber* r);
typedef void                (__cdecl *fn_unumf_formatDouble)(const SCUNumberFormatter* f, double value,
                                                             SCUFormattedNumber* r, SCUErrorCode* ec);
typedef void                (__cdecl *fn_unumf_formatDecimal)(const SCUNumberFormatter* f, const char* value,
                                                              int32_t valueLen, SCUFormattedNumber* r,
                                                              SCUErrorCode* ec);
typedef int32_t             (__cdecl *fn_unumf_resultToString)(const SCUFormattedNumber* r, SCUChar* buffer,
                                                               int32_t bufferCapacity, SCUErrorCode* ec);
/* …WithError 판은 UParseError* 가 하나 더 있다 */
typedef SCUNumberFormatter* (__cdecl *fn_unumf_open_err)(const SCUChar* sk, int32_t len, const char* loc,
                                                         void* perr, SCUErrorCode* ec);

typedef SCUNumberFormat* (__cdecl *fn_unum_open)(int32_t style, const SCUChar* pattern, int32_t patternLength,
                                                 const char* locale, void* parseErr, SCUErrorCode* status);
typedef void             (__cdecl *fn_unum_close)(SCUNumberFormat* fmt);
typedef const char*      (__cdecl *fn_unum_getLocaleByType)(const SCUNumberFormat* fmt, int32_t type,
                                                            SCUErrorCode* status);

typedef SCUNumberingSystem* (__cdecl *fn_unumsys_open)(const char* locale, SCUErrorCode* status);
typedef void                (__cdecl *fn_unumsys_close)(SCUNumberingSystem* ns);
typedef const char*         (__cdecl *fn_unumsys_getName)(const SCUNumberingSystem* ns);

/* ---- 2단계: 날짜 . 복수 . 상대시간 ---------------------------------- */

typedef void SCUDateFormat;
typedef void SCUDatePatternGen;
typedef void SCUCalendar;
typedef void SCUDateIntervalFormat;
typedef void SCUPluralRules;
typedef void SCURelDateFormat;
typedef void SCUEnumeration;

/* UDateFormatStyle */
#define SC_UDAT_FULL     0
#define SC_UDAT_LONG     1
#define SC_UDAT_MEDIUM   2
#define SC_UDAT_SHORT    3
#define SC_UDAT_NONE   (-1)
#define SC_UDAT_PATTERN (-2)

/* UDateFormatHourCycle (udatpg_getDefaultHourCycle) */
#define SC_UDAT_HC_11 0
#define SC_UDAT_HC_12 1
#define SC_UDAT_HC_23 2
#define SC_UDAT_HC_24 3

/* UDateTimePatternMatchOptions - 요청한 시각 필드 폭을 그대로 살린다.
   주의: 마스크는 1 << UDATPG_HOUR_FIELD 이고 그 열거값은 <11> 이다(era0 year1 quarter2
     month3 woy4 wom5 weekday6 doy7 dowim8 day9 dayPeriod10 hour11). 1<<10 으로 적으면
     dayPeriod 필드를 가리켜 시각 폭이 안 먹고 — 실측으로 en-US 의 hour:'2-digit' 가
     '6' 으로, de-DE 의 hour:'numeric' 이 '06' 으로 나왔다. */
#define SC_UDATPG_MATCH_HOUR_FIELD_LENGTH (1 << 11)

/* UPluralType */
#define SC_UPLURAL_CARDINAL 0
#define SC_UPLURAL_ORDINAL  1

/* UDateRelativeDateTimeFormatterStyle */
#define SC_UDAT_STYLE_LONG   0
#define SC_UDAT_STYLE_SHORT  1
#define SC_UDAT_STYLE_NARROW 2

/* UDisplayContext - UDISPCTX_CAPITALIZATION_NONE */
#define SC_UDISPCTX_CAP_NONE 0x100

typedef SCUChar* (__cdecl *fn_u_strFromUTF8)(SCUChar* dest, int32_t destCapacity, int32_t* pDestLength,
                                             const char* src, int32_t srcLength, SCUErrorCode* ec);
typedef int32_t  (__cdecl *fn_uloc_setKeywordValue)(const char* keywordName, const char* keywordValue,
                                                    char* buffer, int32_t bufferCapacity, SCUErrorCode* status);
typedef const char* (__cdecl *fn_uloc_toUnicodeLocaleType)(const char* keyword, const char* value);
typedef const char* (__cdecl *fn_uloc_toLegacyType)(const char* keyword, const char* value);
typedef SCUEnumeration* (__cdecl *fn_ucal_openTimeZones)(SCUErrorCode* ec);

typedef SCUDateFormat* (__cdecl *fn_udat_open)(int32_t timeStyle, int32_t dateStyle, const char* locale,
                                               const SCUChar* tzID, int32_t tzIDLength,
                                               const SCUChar* pattern, int32_t patternLength, SCUErrorCode* status);
typedef void           (__cdecl *fn_udat_close)(SCUDateFormat* fmt);
typedef int32_t        (__cdecl *fn_udat_format)(const SCUDateFormat* fmt, double dateToFormat, SCUChar* result,
                                                 int32_t resultLength, void* pos, SCUErrorCode* status);
typedef int32_t        (__cdecl *fn_udat_toPattern)(const SCUDateFormat* fmt, SCUBool localized, SCUChar* result,
                                                    int32_t resultLength, SCUErrorCode* status);
typedef const SCUCalendar* (__cdecl *fn_udat_getCalendar)(const SCUDateFormat* fmt);
typedef const char*    (__cdecl *fn_udat_getLocaleByType)(const SCUDateFormat* fmt, int32_t type, SCUErrorCode* status);

typedef SCUDatePatternGen* (__cdecl *fn_udatpg_open)(const char* locale, SCUErrorCode* ec);
typedef void               (__cdecl *fn_udatpg_close)(SCUDatePatternGen* dtpg);
typedef int32_t            (__cdecl *fn_udatpg_getBestPattern)(SCUDatePatternGen* dtpg, const SCUChar* skeleton,
                                                               int32_t length, SCUChar* best, int32_t cap, SCUErrorCode* ec);
typedef int32_t            (__cdecl *fn_udatpg_getBestPatternWithOptions)(SCUDatePatternGen* dtpg, const SCUChar* skeleton,
                                                               int32_t length, int32_t options, SCUChar* best,
                                                               int32_t cap, SCUErrorCode* ec);
typedef int32_t            (__cdecl *fn_udatpg_getSkeleton)(SCUDatePatternGen* dtpg, const SCUChar* pattern, int32_t length,
                                                            SCUChar* skeleton, int32_t cap, SCUErrorCode* ec);
typedef int32_t            (__cdecl *fn_udatpg_getDefaultHourCycle)(const SCUDatePatternGen* dtpg, SCUErrorCode* ec);

typedef SCUCalendar* (__cdecl *fn_ucal_open)(const SCUChar* zoneID, int32_t len, const char* locale,
                                             int32_t type, SCUErrorCode* status);
typedef void         (__cdecl *fn_ucal_close)(SCUCalendar* cal);
typedef int32_t      (__cdecl *fn_ucal_getDefaultTimeZone)(SCUChar* result, int32_t cap, SCUErrorCode* ec);
typedef int32_t      (__cdecl *fn_ucal_getCanonicalTimeZoneID)(const SCUChar* id, int32_t len, SCUChar* result,
                                                               int32_t cap, SCUBool* isSystemID, SCUErrorCode* status);
typedef const char*  (__cdecl *fn_ucal_getType)(const SCUCalendar* cal, SCUErrorCode* status);
typedef int32_t      (__cdecl *fn_ucal_getTimeZoneID)(const SCUCalendar* cal, SCUChar* result, int32_t len,
                                                      SCUErrorCode* status);
typedef SCUCalendar* (__cdecl *fn_ucal_clone)(const SCUCalendar* cal, SCUErrorCode* status);
typedef void         (__cdecl *fn_ucal_setGregorianChange)(SCUCalendar* cal, double date, SCUErrorCode* status);
typedef void         (__cdecl *fn_udat_setCalendar)(SCUDateFormat* fmt, const SCUCalendar* cal);

typedef SCUDateIntervalFormat* (__cdecl *fn_udtitvfmt_open)(const char* locale, const SCUChar* skeleton, int32_t skelLen,
                                                            const SCUChar* tzID, int32_t tzLen, SCUErrorCode* status);
typedef void                   (__cdecl *fn_udtitvfmt_close)(SCUDateIntervalFormat* f);
typedef int32_t                (__cdecl *fn_udtitvfmt_format)(const SCUDateIntervalFormat* f, double from, double to,
                                                              SCUChar* result, int32_t cap, void* pos, SCUErrorCode* status);

typedef SCUPluralRules* (__cdecl *fn_uplrules_openForType)(const char* locale, int32_t type, SCUErrorCode* status);
typedef void            (__cdecl *fn_uplrules_close)(SCUPluralRules* p);
typedef int32_t         (__cdecl *fn_uplrules_select)(const SCUPluralRules* p, double number, SCUChar* keyword,
                                                      int32_t cap, SCUErrorCode* status);
typedef int32_t         (__cdecl *fn_uplrules_selectFormatted)(const SCUPluralRules* p, const SCUFormattedNumber* n,
                                                               SCUChar* keyword, int32_t cap, SCUErrorCode* status);
typedef SCUEnumeration* (__cdecl *fn_uplrules_getKeywords)(const SCUPluralRules* p, SCUErrorCode* status);
typedef const char*     (__cdecl *fn_uenum_next)(SCUEnumeration* e, int32_t* len, SCUErrorCode* status);
typedef void            (__cdecl *fn_uenum_close)(SCUEnumeration* e);

typedef SCURelDateFormat* (__cdecl *fn_ureldatefmt_open)(const char* locale, SCUNumberFormat* nfToAdopt,
                                                         int32_t width, int32_t capCtx, SCUErrorCode* status);
typedef void              (__cdecl *fn_ureldatefmt_close)(SCURelDateFormat* f);
typedef int32_t           (__cdecl *fn_ureldatefmt_formatNumeric)(const SCURelDateFormat* f, double offset, int32_t unit,
                                                                  SCUChar* result, int32_t cap, SCUErrorCode* status);
typedef int32_t           (__cdecl *fn_ureldatefmt_format)(const SCURelDateFormat* f, double offset, int32_t unit,
                                                           SCUChar* result, int32_t cap, SCUErrorCode* status);

/* ---- 3단계: formatToParts . ListFormat . Segmenter . DisplayNames . Locale ---- */

typedef void SCUListFormatter;
typedef void SCUFormattedList;
typedef void SCUFormattedValue;
typedef void SCUCFPos;                  /* UConstrainedFieldPosition */
typedef void SCUBreakIterator;
typedef void SCULocaleDisplayNames;
typedef void SCUNumberRangeFormatter;
typedef void SCUFormattedNumberRange;
typedef void SCUFormattedDateInterval;
typedef void SCUFieldPosIter;           /* UFieldPositionIterator */

/* UFieldPosition (umisc.h) - 이 배치는 ICU 전 버전에서 같다. */
typedef struct SCUFieldPosition {
    int32_t field;
    int32_t beginIndex;
    int32_t endIndex;
} SCUFieldPosition;

/* UNumberFormatFields (unum.h) */
#define SC_UNUM_INTEGER              0
#define SC_UNUM_FRACTION             1
#define SC_UNUM_DECIMAL_SEPARATOR    2
#define SC_UNUM_EXPONENT_SYMBOL      3
#define SC_UNUM_EXPONENT_SIGN        4
#define SC_UNUM_EXPONENT             5
#define SC_UNUM_GROUPING_SEPARATOR   6
#define SC_UNUM_CURRENCY             7
#define SC_UNUM_PERCENT              8
#define SC_UNUM_PERMILL              9
#define SC_UNUM_SIGN                10
#define SC_UNUM_MEASURE_UNIT        11
#define SC_UNUM_COMPACT             12
#define SC_UNUM_APPROX_SIGN         13

/* UFieldCategory (uformattedvalue.h) */
#define SC_UFIELD_CAT_DATE               1
#define SC_UFIELD_CAT_NUMBER             2
#define SC_UFIELD_CAT_LIST               3
#define SC_UFIELD_CAT_DATE_INTERVAL      5
#define SC_UFIELD_CAT_LIST_SPAN          0x1003
#define SC_UFIELD_CAT_NUMBER_RANGE_SPAN  0x1002
#define SC_UFIELD_CAT_DATE_INTERVAL_SPAN 0x1005

/* UListFormatterField / Type / Width (ulistformatter.h) */
#define SC_ULISTFMT_LITERAL_FIELD 0
#define SC_ULISTFMT_ELEMENT_FIELD 1
#define SC_ULISTFMT_TYPE_AND   0
#define SC_ULISTFMT_TYPE_OR    1
#define SC_ULISTFMT_TYPE_UNITS 2
#define SC_ULISTFMT_WIDTH_WIDE   0
#define SC_ULISTFMT_WIDTH_SHORT  1
#define SC_ULISTFMT_WIDTH_NARROW 2

/* UBreakIteratorType (ubrk.h) */
#define SC_UBRK_CHARACTER 0
#define SC_UBRK_WORD      1
#define SC_UBRK_LINE      2
#define SC_UBRK_SENTENCE  3
#define SC_UBRK_DONE    (-1)
#define SC_UBRK_WORD_NONE_LIMIT 100     /* 이 미만이면 «단어가 아니다» */

/* UNumberRangeCollapse / UNumberRangeIdentityFallback (unumberrangeformatter.h) */
#define SC_UNUM_RANGE_COLLAPSE_AUTO 0
#define SC_UNUM_IDENTITY_FALLBACK_APPROXIMATELY 2

/* UDialectHandling (uldnames.h) */
#define SC_ULDN_STANDARD_NAMES 0
#define SC_ULDN_DIALECT_NAMES  1

/* UCurrNameStyle (ucurr.h) */
#define SC_UCURR_SYMBOL_NAME        0
#define SC_UCURR_LONG_NAME          1
#define SC_UCURR_NARROW_SYMBOL_NAME 3

/* UCurrCurrencyType - 공통 + 현행 */
#define SC_UCURR_COMMON         1
#define SC_UCURR_NON_DEPRECATED 8

/* USystemTimeZoneType */
#define SC_UCAL_ZONE_TYPE_CANONICAL          1
#define SC_UCAL_ZONE_TYPE_CANONICAL_LOCATION 2

/* UDateTimePatternField / UDateTimePGDisplayWidth (udatpg.h) */
#define SC_UDATPG_WIDE 0

/* 주의: UBool 을 돌려주는 함수는 <반드시> SCUBool(1바이트)로 선언한다 — int32_t 로 적으면
     EAX 의 위쪽 바이트에 남은 쓰레기까지 읽어 «거짓」이 «참」이 된다. x64 는 호출측이
     대개 0으로 확장해 두어 티가 안 나지만 <Win32 에서는 formatToParts 가 무한 루프로
     굳는다>(실측 2026-09-20: 32비트 스모크가 15분간 CPU 를 태웠다). */
typedef SCUBool (__cdecl *fn_unumf_resultNextFieldPosition)(const SCUFormattedNumber* r,
                                                            SCUFieldPosition* fpos, SCUErrorCode* ec);

typedef SCUNumberRangeFormatter* (__cdecl *fn_unumrf_open)(const SCUChar* skeleton, int32_t skeletonLen,
                                                           int32_t collapse, int32_t identityFallback,
                                                           const char* locale, void* perror, SCUErrorCode* ec);
typedef void                     (__cdecl *fn_unumrf_close)(SCUNumberRangeFormatter* f);
typedef SCUFormattedNumberRange* (__cdecl *fn_unumrf_openResult)(SCUErrorCode* ec);
typedef void                     (__cdecl *fn_unumrf_closeResult)(SCUFormattedNumberRange* r);
typedef void                     (__cdecl *fn_unumrf_formatDoubleRange)(const SCUNumberRangeFormatter* f,
                                                                        double first, double second,
                                                                        SCUFormattedNumberRange* r, SCUErrorCode* ec);
typedef const SCUFormattedValue* (__cdecl *fn_unumrf_resultAsValue)(const SCUFormattedNumberRange* r,
                                                                    SCUErrorCode* ec);

typedef const SCUChar* (__cdecl *fn_ufmtval_getString)(const SCUFormattedValue* v, int32_t* len, SCUErrorCode* ec);
typedef SCUBool        (__cdecl *fn_ufmtval_nextPosition)(const SCUFormattedValue* v, SCUCFPos* cfpos,
                                                          SCUErrorCode* ec);
typedef SCUCFPos* (__cdecl *fn_ucfpos_open)(SCUErrorCode* ec);
typedef void      (__cdecl *fn_ucfpos_close)(SCUCFPos* p);
typedef void      (__cdecl *fn_ucfpos_reset)(SCUCFPos* p, SCUErrorCode* ec);
typedef int32_t   (__cdecl *fn_ucfpos_getCategory)(const SCUCFPos* p, SCUErrorCode* ec);
typedef int32_t   (__cdecl *fn_ucfpos_getField)(const SCUCFPos* p, SCUErrorCode* ec);
typedef void      (__cdecl *fn_ucfpos_getIndexes)(const SCUCFPos* p, int32_t* start, int32_t* limit,
                                                  SCUErrorCode* ec);

typedef SCUFieldPosIter* (__cdecl *fn_ufieldpositer_open)(SCUErrorCode* ec);
typedef void             (__cdecl *fn_ufieldpositer_close)(SCUFieldPosIter* it);
typedef int32_t          (__cdecl *fn_ufieldpositer_next)(SCUFieldPosIter* it, int32_t* begin, int32_t* end);
typedef int32_t          (__cdecl *fn_udat_formatForFields)(const SCUDateFormat* f, double date, SCUChar* result,
                                                            int32_t cap, SCUFieldPosIter* it, SCUErrorCode* ec);

typedef SCUFormattedDateInterval* (__cdecl *fn_udtitvfmt_openResult)(SCUErrorCode* ec);
typedef void                      (__cdecl *fn_udtitvfmt_closeResult)(SCUFormattedDateInterval* r);
typedef void                      (__cdecl *fn_udtitvfmt_formatToResult)(const SCUDateIntervalFormat* f,
                                                                         double from, double to,
                                                                         SCUFormattedDateInterval* r,
                                                                         SCUErrorCode* ec);
typedef const SCUFormattedValue*  (__cdecl *fn_udtitvfmt_resultAsValue)(const SCUFormattedDateInterval* r,
                                                                        SCUErrorCode* ec);

typedef SCUListFormatter* (__cdecl *fn_ulistfmt_openForType)(const char* locale, int32_t type, int32_t width,
                                                             SCUErrorCode* ec);
typedef void              (__cdecl *fn_ulistfmt_close)(SCUListFormatter* f);
typedef int32_t           (__cdecl *fn_ulistfmt_format)(const SCUListFormatter* f, const SCUChar* const strings[],
                                                        const int32_t* lengths, int32_t count,
                                                        SCUChar* result, int32_t cap, SCUErrorCode* ec);
typedef SCUFormattedList* (__cdecl *fn_ulistfmt_openResult)(SCUErrorCode* ec);
typedef void              (__cdecl *fn_ulistfmt_closeResult)(SCUFormattedList* r);
typedef void              (__cdecl *fn_ulistfmt_formatStringsToResult)(const SCUListFormatter* f,
                                                                       const SCUChar* const strings[],
                                                                       const int32_t* lengths, int32_t count,
                                                                       SCUFormattedList* r, SCUErrorCode* ec);
typedef const SCUFormattedValue* (__cdecl *fn_ulistfmt_resultAsValue)(const SCUFormattedList* r, SCUErrorCode* ec);

typedef SCUBreakIterator* (__cdecl *fn_ubrk_open)(int32_t type, const char* locale, const SCUChar* text,
                                                  int32_t textLength, SCUErrorCode* ec);
typedef void              (__cdecl *fn_ubrk_close)(SCUBreakIterator* b);
typedef void              (__cdecl *fn_ubrk_setText)(SCUBreakIterator* b, const SCUChar* text, int32_t len,
                                                     SCUErrorCode* ec);
typedef int32_t           (__cdecl *fn_ubrk_first)(SCUBreakIterator* b);
typedef int32_t           (__cdecl *fn_ubrk_following)(SCUBreakIterator* b, int32_t offset);
typedef int32_t           (__cdecl *fn_ubrk_preceding)(SCUBreakIterator* b, int32_t offset);
typedef int32_t           (__cdecl *fn_ubrk_getRuleStatus)(const SCUBreakIterator* b);

typedef SCULocaleDisplayNames* (__cdecl *fn_uldn_open)(const char* locale, int32_t dialectHandling,
                                                       SCUErrorCode* ec);
typedef void    (__cdecl *fn_uldn_close)(SCULocaleDisplayNames* n);
typedef int32_t (__cdecl *fn_uldn_name3)(const SCULocaleDisplayNames* n, const char* code,
                                         SCUChar* result, int32_t cap, SCUErrorCode* ec);
typedef int32_t (__cdecl *fn_uldn_keyValueDisplayName)(const SCULocaleDisplayNames* n, const char* key,
                                                       const char* value, SCUChar* result, int32_t cap,
                                                       SCUErrorCode* ec);
typedef const SCUChar* (__cdecl *fn_ucurr_getName)(const SCUChar* currency, const char* locale, int32_t nameStyle,
                                                   SCUBool* isChoice, int32_t* len, SCUErrorCode* ec);
typedef int32_t (__cdecl *fn_udatpg_getFieldDisplayName)(const SCUDatePatternGen* g, int32_t field, int32_t width,
                                                         SCUChar* result, int32_t cap, SCUErrorCode* ec);

typedef SCUEnumeration* (__cdecl *fn_ucal_getKeywordValuesForLocale)(const char* key, const char* locale,
                                                                     SCUBool commonlyUsed, SCUErrorCode* ec);
typedef SCUEnumeration* (__cdecl *fn_ucol_getKeywordValues)(const char* keyword, SCUErrorCode* ec);
typedef SCUEnumeration* (__cdecl *fn_ucurr_openISOCurrencies)(uint32_t currType, SCUErrorCode* ec);
typedef SCUEnumeration* (__cdecl *fn_unumsys_openAvailableNames)(SCUErrorCode* ec);
typedef SCUNumberingSystem* (__cdecl *fn_unumsys_openByName)(const char* name, SCUErrorCode* ec);
typedef SCUBool         (__cdecl *fn_unumsys_isAlgorithmic)(const SCUNumberingSystem* ns);
typedef SCUEnumeration* (__cdecl *fn_ucal_openTimeZoneIDEnumeration)(int32_t zoneType, const char* region,
                                                                     const int32_t* rawOffset, SCUErrorCode* ec);

/* ---- 4단계: Intl.Locale 의 목록 접근자 -------------------------------
   주의: ucol_getKeywordValuesForLocale 은 <로케일별> 대조 규칙을 준다 — 이미 바인딩해 둔
     ucol_getKeywordValues 는 로케일을 받지 않아 전역 목록만 준다. 시그니처가 ucal 판과
     같아 typedef 를 함께 쓴다. */

/* UCalendarAttribute (ucal.h) */
#define SC_UCAL_FIRST_DAY_OF_WEEK 1

/* UCalendarWeekdayType (ucal.h) — 0 만 평일이고 나머지 셋(주말/주말시작/주말끝)은 주말이다 */
#define SC_UCAL_WEEKDAY 0

/* ULayoutType (uloc.h) */
#define SC_ULOC_LAYOUT_LTR 0
#define SC_ULOC_LAYOUT_RTL 1

/* UDateFormatHourCycle 값은 위 SC_UDAT_HC_* 와 같다. */

typedef int32_t (__cdecl *fn_uloc_getCharacterOrientation)(const char* localeId, SCUErrorCode* ec);
typedef int32_t (__cdecl *fn_ucal_getAttribute)(const SCUCalendar* cal, int32_t attr);
typedef int32_t (__cdecl *fn_ucal_getDayOfWeekType)(const SCUCalendar* cal, int32_t dayOfWeek,
                                                    SCUErrorCode* ec);

typedef int32_t (__cdecl *fn_uloc_subtags)(const char* localeID, char* out, int32_t cap, SCUErrorCode* ec);
typedef int32_t (__cdecl *fn_uloc_getPart)(const char* localeID, char* out, int32_t cap, SCUErrorCode* ec);
typedef int32_t (__cdecl *fn_uloc_getKeywordValue)(const char* localeID, const char* keywordName,
                                                   char* buffer, int32_t cap, SCUErrorCode* ec);

typedef struct SCIcuApi {
    int     ok;             /* 공통(문자열/로케일) 심볼이 전부 있다 */
    int     has_numfmt;     /* unumf_* 가 있다 */
    int     has_collator;   /* ucol_* 가 있다 */
    int     has_datefmt;    /* udat_* + udatpg_* + ucal_* 가 있다 */
    int     has_interval;   /* udtitvfmt_* 가 있다 */
    int     has_plural;     /* uplrules_* 가 있다 */
    int     has_reldate;    /* ureldatefmt_* 가 있다 */
    int     has_plural_fmt; /* uplrules_selectFormatted 가 있다 */
    int     has_numparts;   /* unumf_resultNextFieldPosition 이 있다 */
    int     has_numrange;   /* unumrf_* 가 있다 */
    int     has_fmtval;     /* ufmtval_* + ucfpos_* 가 있다 */
    int     has_dateparts;  /* udat_formatForFields + ufieldpositer_* 가 있다 */
    int     has_itvparts;   /* udtitvfmt_formatToResult + ufmtval 이 있다(ICU 67+) */
    int     has_listfmt;    /* ulistfmt_openForType + ulistfmt_format 이 있다 */
    int     has_listparts;  /* ulistfmt_formatStringsToResult + ufmtval 이 있다 */
    int     has_brk;        /* ubrk_* 가 있다 */
    int     has_uldn;       /* uldn_* 가 있다 */
    int     has_ucurrname;  /* ucurr_getName 이 있다 */
    int     has_fielddn;    /* udatpg_getFieldDisplayName 이 있다 */
    int     has_likely;     /* uloc_addLikelySubtags/minimizeSubtags 가 있다 */
    int     has_localeinfo; /* Intl.Locale 목록 접근자에 필요한 심볼이 다 있다 */
    int     ver_major;      /* 72 . 0 = 모른다 */
    char    version[32];
    char    dll[64];

    fn_u_errorName          u_errorName;
    fn_u_getVersion         u_getVersion;
    fn_u_versionToString    u_versionToString;
    fn_u_strToUTF8          u_strToUTF8;

    fn_uloc_forLanguageTag  uloc_forLanguageTag;
    fn_uloc_toLanguageTag   uloc_toLanguageTag;
    fn_uloc_getDefault      uloc_getDefault;
    fn_uloc_getLanguage     uloc_getLanguage;

    fn_ucol_open            ucol_open;
    fn_ucol_close           ucol_close;
    fn_ucol_setAttribute    ucol_setAttribute;
    fn_ucol_strcollUTF8     ucol_strcollUTF8;
    fn_ucol_getLocaleByType ucol_getLocaleByType;

    fn_unumf_open           unumf_open;
    fn_unumf_open_err       unumf_open_err;
    fn_unumf_close          unumf_close;
    fn_unumf_openResult     unumf_openResult;
    fn_unumf_closeResult    unumf_closeResult;
    fn_unumf_formatDouble   unumf_formatDouble;
    fn_unumf_formatDecimal  unumf_formatDecimal;
    fn_unumf_resultToString unumf_resultToString;

    fn_unum_open            unum_open;
    fn_unum_close           unum_close;
    fn_unum_getLocaleByType unum_getLocaleByType;

    fn_unumsys_open         unumsys_open;
    fn_unumsys_close        unumsys_close;
    fn_unumsys_getName      unumsys_getName;

    fn_u_strFromUTF8            u_strFromUTF8;
    fn_uloc_setKeywordValue     uloc_setKeywordValue;
    fn_uloc_toUnicodeLocaleType uloc_toUnicodeLocaleType;
    fn_uloc_toLegacyType        uloc_toLegacyType;
    fn_ucal_openTimeZones       ucal_openTimeZones;

    fn_udat_open            udat_open;
    fn_udat_close           udat_close;
    fn_udat_format          udat_format;
    fn_udat_toPattern       udat_toPattern;
    fn_udat_getCalendar     udat_getCalendar;
    fn_udat_getLocaleByType udat_getLocaleByType;

    fn_udatpg_open                      udatpg_open;
    fn_udatpg_close                     udatpg_close;
    fn_udatpg_getBestPattern            udatpg_getBestPattern;
    fn_udatpg_getBestPatternWithOptions udatpg_getBestPatternWithOptions;
    fn_udatpg_getSkeleton               udatpg_getSkeleton;
    fn_udatpg_getDefaultHourCycle       udatpg_getDefaultHourCycle;

    fn_ucal_open                  ucal_open;
    fn_ucal_close                 ucal_close;
    fn_ucal_getDefaultTimeZone    ucal_getDefaultTimeZone;
    fn_ucal_getCanonicalTimeZoneID ucal_getCanonicalTimeZoneID;
    fn_ucal_getType               ucal_getType;
    fn_ucal_getTimeZoneID         ucal_getTimeZoneID;
    fn_ucal_clone                 ucal_clone;
    fn_ucal_setGregorianChange    ucal_setGregorianChange;
    fn_udat_setCalendar           udat_setCalendar;

    fn_udtitvfmt_open   udtitvfmt_open;
    fn_udtitvfmt_close  udtitvfmt_close;
    fn_udtitvfmt_format udtitvfmt_format;

    fn_uplrules_openForType     uplrules_openForType;
    fn_uplrules_close           uplrules_close;
    fn_uplrules_select          uplrules_select;
    fn_uplrules_selectFormatted uplrules_selectFormatted;
    fn_uplrules_getKeywords     uplrules_getKeywords;
    fn_uenum_next               uenum_next;
    fn_uenum_close              uenum_close;

    fn_ureldatefmt_open          ureldatefmt_open;
    fn_ureldatefmt_close         ureldatefmt_close;
    fn_ureldatefmt_formatNumeric ureldatefmt_formatNumeric;
    fn_ureldatefmt_format        ureldatefmt_format;

    /* ---- 3단계 ---- */
    fn_unumf_resultNextFieldPosition unumf_resultNextFieldPosition;

    fn_unumrf_open              unumrf_open;
    fn_unumrf_close             unumrf_close;
    fn_unumrf_openResult        unumrf_openResult;
    fn_unumrf_closeResult       unumrf_closeResult;
    fn_unumrf_formatDoubleRange unumrf_formatDoubleRange;
    fn_unumrf_resultAsValue     unumrf_resultAsValue;

    fn_ufmtval_getString   ufmtval_getString;
    fn_ufmtval_nextPosition ufmtval_nextPosition;
    fn_ucfpos_open         ucfpos_open;
    fn_ucfpos_close        ucfpos_close;
    fn_ucfpos_reset        ucfpos_reset;
    fn_ucfpos_getCategory  ucfpos_getCategory;
    fn_ucfpos_getField     ucfpos_getField;
    fn_ucfpos_getIndexes   ucfpos_getIndexes;

    fn_ufieldpositer_open  ufieldpositer_open;
    fn_ufieldpositer_close ufieldpositer_close;
    fn_ufieldpositer_next  ufieldpositer_next;
    fn_udat_formatForFields udat_formatForFields;

    fn_udtitvfmt_openResult     udtitvfmt_openResult;
    fn_udtitvfmt_closeResult    udtitvfmt_closeResult;
    fn_udtitvfmt_formatToResult udtitvfmt_formatToResult;
    fn_udtitvfmt_resultAsValue  udtitvfmt_resultAsValue;

    fn_ulistfmt_openForType          ulistfmt_openForType;
    fn_ulistfmt_close                ulistfmt_close;
    fn_ulistfmt_format               ulistfmt_format;
    fn_ulistfmt_openResult           ulistfmt_openResult;
    fn_ulistfmt_closeResult          ulistfmt_closeResult;
    fn_ulistfmt_formatStringsToResult ulistfmt_formatStringsToResult;
    fn_ulistfmt_resultAsValue        ulistfmt_resultAsValue;

    fn_ubrk_open          ubrk_open;
    fn_ubrk_close         ubrk_close;
    fn_ubrk_setText       ubrk_setText;
    fn_ubrk_first         ubrk_first;
    fn_ubrk_following     ubrk_following;
    fn_ubrk_preceding     ubrk_preceding;
    fn_ubrk_getRuleStatus ubrk_getRuleStatus;

    fn_uldn_open   uldn_open;
    fn_uldn_close  uldn_close;
    fn_uldn_name3  uldn_localeDisplayName;
    fn_uldn_name3  uldn_languageDisplayName;
    fn_uldn_name3  uldn_scriptDisplayName;
    fn_uldn_name3  uldn_regionDisplayName;
    fn_uldn_keyValueDisplayName uldn_keyValueDisplayName;
    fn_ucurr_getName            ucurr_getName;
    fn_udatpg_getFieldDisplayName udatpg_getFieldDisplayName;

    fn_ucal_getKeywordValuesForLocale ucal_getKeywordValuesForLocale;
    fn_ucol_getKeywordValues          ucol_getKeywordValues;
    fn_ucurr_openISOCurrencies        ucurr_openISOCurrencies;
    fn_unumsys_openAvailableNames     unumsys_openAvailableNames;
    fn_unumsys_openByName             unumsys_openByName;
    fn_unumsys_isAlgorithmic          unumsys_isAlgorithmic;
    fn_ucal_openTimeZoneIDEnumeration ucal_openTimeZoneIDEnumeration;

    fn_ucal_getKeywordValuesForLocale ucol_getKeywordValuesForLocale;
    fn_uloc_getCharacterOrientation   uloc_getCharacterOrientation;
    fn_ucal_getAttribute              ucal_getAttribute;
    fn_ucal_getDayOfWeekType          ucal_getDayOfWeekType;

    fn_uloc_subtags     uloc_addLikelySubtags;
    fn_uloc_subtags     uloc_minimizeSubtags;
    fn_uloc_getPart     uloc_getScript;
    fn_uloc_getPart     uloc_getCountry;
    fn_uloc_getKeywordValue uloc_getKeywordValue;
} SCIcuApi;

static SCIcuApi   g_icu;
static HMODULE    g_icu_mods[3];
static char       g_icu_suffix[16];
static INIT_ONCE  g_icu_once = INIT_ONCE_STATIC_INIT;

static FARPROC icu_sym(const char* name) {
    char buf[160];
    for (int i = 0; i < 3; i++) {
        if (!g_icu_mods[i]) continue;
        FARPROC p = GetProcAddress(g_icu_mods[i], name);
        if (p) return p;
        if (g_icu_suffix[0]) {
            snprintf(buf, sizeof(buf), "%s%s", name, g_icu_suffix);
            p = GetProcAddress(g_icu_mods[i], buf);
            if (p) return p;
        }
    }
    return NULL;
}

/* 카나리 심볼 하나로 버전 접미어를 찾는다. 윈도우 icu.dll 은 접미어가 없다. */
static int icu_detect_suffix(void) {
    for (int i = 0; i < 3; i++) {
        if (g_icu_mods[i] && GetProcAddress(g_icu_mods[i], "u_errorName")) {
            g_icu_suffix[0] = 0;
            return 1;
        }
    }
    char buf[64];
    for (int v = 90; v >= 44; v--) {
        snprintf(buf, sizeof(buf), "u_errorName_%d", v);
        for (int i = 0; i < 3; i++) {
            if (g_icu_mods[i] && GetProcAddress(g_icu_mods[i], buf)) {
                snprintf(g_icu_suffix, sizeof(g_icu_suffix), "_%d", v);
                return 1;
            }
        }
    }
    return 0;
}

/* 주의: 시스템 ICU 는 <System32 에서만> 찾는다. 이름만 주고 LoadLibrary 하면 검색 순서상
   exe 폴더가 먼저라, 거기 놓인 icu.dll 이 우리 프로세스로 들어온다(DLL 하이재킹).
   LOAD_LIBRARY_SEARCH_SYSTEM32 가 안 먹는 옛 OS 에서는 평범한 로드로 물러선다. */
static HMODULE load_system_dll(const char* name) {
    HMODULE h = LoadLibraryExA(name, NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (h) return h;
    if (GetLastError() == ERROR_INVALID_PARAMETER) return LoadLibraryA(name);
    return NULL;
}

static BOOL CALLBACK icu_init_once(PINIT_ONCE once, PVOID param, PVOID* ctx) {
    (void)once; (void)param; (void)ctx;
    memset(&g_icu, 0, sizeof(g_icu));

    char override[128];
    DWORD n = GetEnvironmentVariableA("SC_QJS_ICU_DLL", override, (DWORD)sizeof(override));
    if (n > 0 && n < sizeof(override)) {
        /* 테스트 훅 - 여기만 보통의 검색 순서를 쓴다(없는 이름을 주어 폴백을 시험한다). */
        g_icu_mods[0] = LoadLibraryA(override);
        if (g_icu_mods[0]) snprintf(g_icu.dll, sizeof(g_icu.dll), "%s", override);
    } else {
        /* 윈도우 10 1703+ 는 icu.dll 하나에 common+i18n 이 함께 있다.
           icuuc/icuin 은 그 앞으로 넘기는 포워더이지만, 갈라져 있는 배포본도 받는다. */
        g_icu_mods[0] = load_system_dll("icu.dll");
        if (g_icu_mods[0]) {
            snprintf(g_icu.dll, sizeof(g_icu.dll), "icu.dll");
        } else {
            g_icu_mods[1] = load_system_dll("icuuc.dll");
            g_icu_mods[2] = load_system_dll("icuin.dll");
            if (g_icu_mods[1] || g_icu_mods[2])
                snprintf(g_icu.dll, sizeof(g_icu.dll), "icuuc.dll+icuin.dll");
        }
    }
    if (!g_icu_mods[0] && !g_icu_mods[1] && !g_icu_mods[2]) return TRUE;
    if (!icu_detect_suffix()) { g_icu.dll[0] = 0; return TRUE; }

    g_icu.u_errorName       = (fn_u_errorName)      icu_sym("u_errorName");
    g_icu.u_getVersion      = (fn_u_getVersion)     icu_sym("u_getVersion");
    g_icu.u_versionToString = (fn_u_versionToString)icu_sym("u_versionToString");
    g_icu.u_strToUTF8       = (fn_u_strToUTF8)      icu_sym("u_strToUTF8");

    g_icu.uloc_forLanguageTag = (fn_uloc_forLanguageTag)icu_sym("uloc_forLanguageTag");
    g_icu.uloc_toLanguageTag  = (fn_uloc_toLanguageTag) icu_sym("uloc_toLanguageTag");
    g_icu.uloc_getDefault     = (fn_uloc_getDefault)    icu_sym("uloc_getDefault");
    g_icu.uloc_getLanguage    = (fn_uloc_getLanguage)   icu_sym("uloc_getLanguage");

    g_icu.ucol_open            = (fn_ucol_open)           icu_sym("ucol_open");
    g_icu.ucol_close           = (fn_ucol_close)          icu_sym("ucol_close");
    g_icu.ucol_setAttribute    = (fn_ucol_setAttribute)   icu_sym("ucol_setAttribute");
    g_icu.ucol_strcollUTF8     = (fn_ucol_strcollUTF8)    icu_sym("ucol_strcollUTF8");
    g_icu.ucol_getLocaleByType = (fn_ucol_getLocaleByType)icu_sym("ucol_getLocaleByType");

    /* 주의: unumf_openForSkeletonAndLocale 과 …WithError 는 <시그니처가 다르다>
       (뒤쪽에 UParseError* 가 하나 더 있다). 그래서 하나의 함수 포인터로 묶지 못하고,
       아래 unumf_open_any 가 있는 쪽을 골라 부른다. */
    g_icu.unumf_open = (fn_unumf_open)icu_sym("unumf_openForSkeletonAndLocale");
    g_icu.unumf_close           = (fn_unumf_close)          icu_sym("unumf_close");
    g_icu.unumf_openResult      = (fn_unumf_openResult)     icu_sym("unumf_openResult");
    g_icu.unumf_closeResult     = (fn_unumf_closeResult)    icu_sym("unumf_closeResult");
    g_icu.unumf_formatDouble    = (fn_unumf_formatDouble)   icu_sym("unumf_formatDouble");
    g_icu.unumf_formatDecimal   = (fn_unumf_formatDecimal)  icu_sym("unumf_formatDecimal");
    g_icu.unumf_resultToString  = (fn_unumf_resultToString) icu_sym("unumf_resultToString");

    g_icu.unum_open            = (fn_unum_open)           icu_sym("unum_open");
    g_icu.unum_close           = (fn_unum_close)          icu_sym("unum_close");
    g_icu.unum_getLocaleByType = (fn_unum_getLocaleByType)icu_sym("unum_getLocaleByType");

    g_icu.unumsys_open    = (fn_unumsys_open)   icu_sym("unumsys_open");
    g_icu.unumsys_close   = (fn_unumsys_close)  icu_sym("unumsys_close");
    g_icu.unumsys_getName = (fn_unumsys_getName)icu_sym("unumsys_getName");

    g_icu.u_strFromUTF8            = (fn_u_strFromUTF8)           icu_sym("u_strFromUTF8");
    g_icu.uloc_setKeywordValue     = (fn_uloc_setKeywordValue)    icu_sym("uloc_setKeywordValue");
    g_icu.uloc_toUnicodeLocaleType = (fn_uloc_toUnicodeLocaleType)icu_sym("uloc_toUnicodeLocaleType");
    g_icu.uloc_toLegacyType        = (fn_uloc_toLegacyType)       icu_sym("uloc_toLegacyType");
    g_icu.ucal_openTimeZones       = (fn_ucal_openTimeZones)      icu_sym("ucal_openTimeZones");

    g_icu.udat_open            = (fn_udat_open)           icu_sym("udat_open");
    g_icu.udat_close           = (fn_udat_close)          icu_sym("udat_close");
    g_icu.udat_format          = (fn_udat_format)         icu_sym("udat_format");
    g_icu.udat_toPattern       = (fn_udat_toPattern)      icu_sym("udat_toPattern");
    g_icu.udat_getCalendar     = (fn_udat_getCalendar)    icu_sym("udat_getCalendar");
    g_icu.udat_getLocaleByType = (fn_udat_getLocaleByType)icu_sym("udat_getLocaleByType");

    g_icu.udatpg_open                      = (fn_udatpg_open)           icu_sym("udatpg_open");
    g_icu.udatpg_close                     = (fn_udatpg_close)          icu_sym("udatpg_close");
    g_icu.udatpg_getBestPattern            = (fn_udatpg_getBestPattern) icu_sym("udatpg_getBestPattern");
    g_icu.udatpg_getBestPatternWithOptions = (fn_udatpg_getBestPatternWithOptions)
                                             icu_sym("udatpg_getBestPatternWithOptions");
    g_icu.udatpg_getSkeleton               = (fn_udatpg_getSkeleton)    icu_sym("udatpg_getSkeleton");
    g_icu.udatpg_getDefaultHourCycle       = (fn_udatpg_getDefaultHourCycle)
                                             icu_sym("udatpg_getDefaultHourCycle");

    g_icu.ucal_open                 = (fn_ucal_open)                icu_sym("ucal_open");
    g_icu.ucal_close                = (fn_ucal_close)               icu_sym("ucal_close");
    g_icu.ucal_getDefaultTimeZone   = (fn_ucal_getDefaultTimeZone)  icu_sym("ucal_getDefaultTimeZone");
    g_icu.ucal_getCanonicalTimeZoneID = (fn_ucal_getCanonicalTimeZoneID)
                                        icu_sym("ucal_getCanonicalTimeZoneID");
    g_icu.ucal_getType              = (fn_ucal_getType)             icu_sym("ucal_getType");
    g_icu.ucal_getTimeZoneID        = (fn_ucal_getTimeZoneID)       icu_sym("ucal_getTimeZoneID");
    g_icu.ucal_clone                = (fn_ucal_clone)               icu_sym("ucal_clone");
    g_icu.ucal_setGregorianChange   = (fn_ucal_setGregorianChange)  icu_sym("ucal_setGregorianChange");
    g_icu.udat_setCalendar          = (fn_udat_setCalendar)         icu_sym("udat_setCalendar");

    g_icu.udtitvfmt_open   = (fn_udtitvfmt_open)  icu_sym("udtitvfmt_open");
    g_icu.udtitvfmt_close  = (fn_udtitvfmt_close) icu_sym("udtitvfmt_close");
    g_icu.udtitvfmt_format = (fn_udtitvfmt_format)icu_sym("udtitvfmt_format");

    g_icu.uplrules_openForType     = (fn_uplrules_openForType)    icu_sym("uplrules_openForType");
    g_icu.uplrules_close           = (fn_uplrules_close)          icu_sym("uplrules_close");
    g_icu.uplrules_select          = (fn_uplrules_select)         icu_sym("uplrules_select");
    g_icu.uplrules_selectFormatted = (fn_uplrules_selectFormatted)icu_sym("uplrules_selectFormatted");
    g_icu.uplrules_getKeywords     = (fn_uplrules_getKeywords)    icu_sym("uplrules_getKeywords");
    g_icu.uenum_next               = (fn_uenum_next)              icu_sym("uenum_next");
    g_icu.uenum_close              = (fn_uenum_close)             icu_sym("uenum_close");

    g_icu.ureldatefmt_open          = (fn_ureldatefmt_open)         icu_sym("ureldatefmt_open");
    g_icu.ureldatefmt_close         = (fn_ureldatefmt_close)        icu_sym("ureldatefmt_close");
    g_icu.ureldatefmt_formatNumeric = (fn_ureldatefmt_formatNumeric)icu_sym("ureldatefmt_formatNumeric");
    g_icu.ureldatefmt_format        = (fn_ureldatefmt_format)       icu_sym("ureldatefmt_format");

    /* ---- 3단계 ---- */
    g_icu.unumf_resultNextFieldPosition =
        (fn_unumf_resultNextFieldPosition)icu_sym("unumf_resultNextFieldPosition");

    g_icu.unumrf_open =
        (fn_unumrf_open)icu_sym("unumrf_openForSkeletonWithCollapseAndIdentityFallback");
    g_icu.unumrf_close             = (fn_unumrf_close)            icu_sym("unumrf_close");
    g_icu.unumrf_openResult        = (fn_unumrf_openResult)       icu_sym("unumrf_openResult");
    g_icu.unumrf_closeResult       = (fn_unumrf_closeResult)      icu_sym("unumrf_closeResult");
    g_icu.unumrf_formatDoubleRange = (fn_unumrf_formatDoubleRange)icu_sym("unumrf_formatDoubleRange");
    g_icu.unumrf_resultAsValue     = (fn_unumrf_resultAsValue)    icu_sym("unumrf_resultAsValue");

    g_icu.ufmtval_getString   = (fn_ufmtval_getString)  icu_sym("ufmtval_getString");
    g_icu.ufmtval_nextPosition= (fn_ufmtval_nextPosition)icu_sym("ufmtval_nextPosition");
    g_icu.ucfpos_open         = (fn_ucfpos_open)        icu_sym("ucfpos_open");
    g_icu.ucfpos_close        = (fn_ucfpos_close)       icu_sym("ucfpos_close");
    g_icu.ucfpos_reset        = (fn_ucfpos_reset)       icu_sym("ucfpos_reset");
    g_icu.ucfpos_getCategory  = (fn_ucfpos_getCategory) icu_sym("ucfpos_getCategory");
    g_icu.ucfpos_getField     = (fn_ucfpos_getField)    icu_sym("ucfpos_getField");
    g_icu.ucfpos_getIndexes   = (fn_ucfpos_getIndexes)  icu_sym("ucfpos_getIndexes");

    g_icu.ufieldpositer_open  = (fn_ufieldpositer_open) icu_sym("ufieldpositer_open");
    g_icu.ufieldpositer_close = (fn_ufieldpositer_close)icu_sym("ufieldpositer_close");
    g_icu.ufieldpositer_next  = (fn_ufieldpositer_next) icu_sym("ufieldpositer_next");
    g_icu.udat_formatForFields= (fn_udat_formatForFields)icu_sym("udat_formatForFields");

    g_icu.udtitvfmt_openResult     = (fn_udtitvfmt_openResult)    icu_sym("udtitvfmt_openResult");
    g_icu.udtitvfmt_closeResult    = (fn_udtitvfmt_closeResult)   icu_sym("udtitvfmt_closeResult");
    g_icu.udtitvfmt_formatToResult = (fn_udtitvfmt_formatToResult)icu_sym("udtitvfmt_formatToResult");
    g_icu.udtitvfmt_resultAsValue  = (fn_udtitvfmt_resultAsValue) icu_sym("udtitvfmt_resultAsValue");

    g_icu.ulistfmt_openForType = (fn_ulistfmt_openForType)icu_sym("ulistfmt_openForType");
    g_icu.ulistfmt_close       = (fn_ulistfmt_close)      icu_sym("ulistfmt_close");
    g_icu.ulistfmt_format      = (fn_ulistfmt_format)     icu_sym("ulistfmt_format");
    g_icu.ulistfmt_openResult  = (fn_ulistfmt_openResult) icu_sym("ulistfmt_openResult");
    g_icu.ulistfmt_closeResult = (fn_ulistfmt_closeResult)icu_sym("ulistfmt_closeResult");
    g_icu.ulistfmt_formatStringsToResult =
        (fn_ulistfmt_formatStringsToResult)icu_sym("ulistfmt_formatStringsToResult");
    g_icu.ulistfmt_resultAsValue = (fn_ulistfmt_resultAsValue)icu_sym("ulistfmt_resultAsValue");

    g_icu.ubrk_open          = (fn_ubrk_open)         icu_sym("ubrk_open");
    g_icu.ubrk_close         = (fn_ubrk_close)        icu_sym("ubrk_close");
    g_icu.ubrk_setText       = (fn_ubrk_setText)      icu_sym("ubrk_setText");
    g_icu.ubrk_first         = (fn_ubrk_first)        icu_sym("ubrk_first");
    g_icu.ubrk_following     = (fn_ubrk_following)    icu_sym("ubrk_following");
    g_icu.ubrk_preceding     = (fn_ubrk_preceding)    icu_sym("ubrk_preceding");
    g_icu.ubrk_getRuleStatus = (fn_ubrk_getRuleStatus)icu_sym("ubrk_getRuleStatus");

    g_icu.uldn_open  = (fn_uldn_open) icu_sym("uldn_open");
    g_icu.uldn_close = (fn_uldn_close)icu_sym("uldn_close");
    g_icu.uldn_localeDisplayName   = (fn_uldn_name3)icu_sym("uldn_localeDisplayName");
    g_icu.uldn_languageDisplayName = (fn_uldn_name3)icu_sym("uldn_languageDisplayName");
    g_icu.uldn_scriptDisplayName   = (fn_uldn_name3)icu_sym("uldn_scriptDisplayName");
    g_icu.uldn_regionDisplayName   = (fn_uldn_name3)icu_sym("uldn_regionDisplayName");
    g_icu.uldn_keyValueDisplayName = (fn_uldn_keyValueDisplayName)icu_sym("uldn_keyValueDisplayName");
    g_icu.ucurr_getName            = (fn_ucurr_getName)icu_sym("ucurr_getName");
    g_icu.udatpg_getFieldDisplayName =
        (fn_udatpg_getFieldDisplayName)icu_sym("udatpg_getFieldDisplayName");

    g_icu.ucal_getKeywordValuesForLocale =
        (fn_ucal_getKeywordValuesForLocale)icu_sym("ucal_getKeywordValuesForLocale");
    g_icu.ucol_getKeywordValues    = (fn_ucol_getKeywordValues)   icu_sym("ucol_getKeywordValues");
    g_icu.ucurr_openISOCurrencies  = (fn_ucurr_openISOCurrencies) icu_sym("ucurr_openISOCurrencies");
    g_icu.unumsys_openAvailableNames = (fn_unumsys_openAvailableNames)icu_sym("unumsys_openAvailableNames");
    g_icu.unumsys_openByName       = (fn_unumsys_openByName)      icu_sym("unumsys_openByName");
    g_icu.unumsys_isAlgorithmic    = (fn_unumsys_isAlgorithmic)   icu_sym("unumsys_isAlgorithmic");
    g_icu.ucal_openTimeZoneIDEnumeration =
        (fn_ucal_openTimeZoneIDEnumeration)icu_sym("ucal_openTimeZoneIDEnumeration");

    g_icu.ucol_getKeywordValuesForLocale =
        (fn_ucal_getKeywordValuesForLocale)icu_sym("ucol_getKeywordValuesForLocale");
    g_icu.uloc_getCharacterOrientation =
        (fn_uloc_getCharacterOrientation)icu_sym("uloc_getCharacterOrientation");
    g_icu.ucal_getAttribute     = (fn_ucal_getAttribute)    icu_sym("ucal_getAttribute");
    g_icu.ucal_getDayOfWeekType = (fn_ucal_getDayOfWeekType)icu_sym("ucal_getDayOfWeekType");

    g_icu.uloc_addLikelySubtags = (fn_uloc_subtags)icu_sym("uloc_addLikelySubtags");
    g_icu.uloc_minimizeSubtags  = (fn_uloc_subtags)icu_sym("uloc_minimizeSubtags");
    g_icu.uloc_getScript        = (fn_uloc_getPart)icu_sym("uloc_getScript");
    g_icu.uloc_getCountry       = (fn_uloc_getPart)icu_sym("uloc_getCountry");
    g_icu.uloc_getKeywordValue  = (fn_uloc_getKeywordValue)icu_sym("uloc_getKeywordValue");

    g_icu.ok = (g_icu.u_errorName && g_icu.u_strToUTF8 &&
                g_icu.uloc_forLanguageTag && g_icu.uloc_toLanguageTag) ? 1 : 0;

    if (!g_icu.unumf_open)
        g_icu.unumf_open_err = (fn_unumf_open_err)icu_sym("unumf_openForSkeletonAndLocaleWithError");

    g_icu.has_numfmt = (g_icu.ok && (g_icu.unumf_open || g_icu.unumf_open_err) && g_icu.unumf_close &&
                        g_icu.unumf_openResult && g_icu.unumf_closeResult &&
                        g_icu.unumf_formatDouble && g_icu.unumf_resultToString) ? 1 : 0;

    g_icu.has_collator = (g_icu.ok && g_icu.ucol_open && g_icu.ucol_close &&
                          g_icu.ucol_setAttribute && g_icu.ucol_strcollUTF8) ? 1 : 0;

    /* 주의: 날짜는 udat + udatpg + ucal 셋이 다 있어야 성립한다. udatpg 가 없으면
       옵션 조합에서 패턴을 만들 길이 없고, ucal 이 없으면 표준 시간대를 못 푼다. */
    g_icu.has_datefmt = (g_icu.ok && g_icu.u_strFromUTF8 &&
                         g_icu.udat_open && g_icu.udat_close && g_icu.udat_format &&
                         g_icu.udat_toPattern &&
                         g_icu.udatpg_open && g_icu.udatpg_close && g_icu.udatpg_getBestPattern &&
                         g_icu.ucal_open && g_icu.ucal_close &&
                         g_icu.ucal_getDefaultTimeZone && g_icu.ucal_getCanonicalTimeZoneID) ? 1 : 0;

    /* formatRange 전용 - 없으면 그 메서드만 또렷하게 거절한다(나머지는 산다). */
    g_icu.has_interval = (g_icu.has_datefmt && g_icu.udtitvfmt_open && g_icu.udtitvfmt_close &&
                          g_icu.udtitvfmt_format && g_icu.udatpg_getSkeleton) ? 1 : 0;

    /* 주의: uplrules_selectFormatted 는 ICU 60+ 다. 없으면 uplrules_select(double) 로 내려간다 —
       자릿수 옵션이 선택에 반영되지 않는다는 차이만 남고 기능은 산다. */
    g_icu.has_plural = (g_icu.ok && g_icu.uplrules_openForType && g_icu.uplrules_close &&
                        g_icu.uplrules_select) ? 1 : 0;
    g_icu.has_plural_fmt = (g_icu.has_plural && g_icu.has_numfmt && g_icu.uplrules_selectFormatted) ? 1 : 0;

    g_icu.has_reldate = (g_icu.ok && g_icu.ureldatefmt_open && g_icu.ureldatefmt_close &&
                         g_icu.ureldatefmt_formatNumeric && g_icu.ureldatefmt_format) ? 1 : 0;

    if (g_icu.ok && g_icu.u_getVersion && g_icu.u_versionToString) {
        uint8_t ver[4] = {0, 0, 0, 0};
        char tmp[24] = {0};
        g_icu.u_getVersion(ver);
        g_icu.u_versionToString(ver, tmp);
        snprintf(g_icu.version, sizeof(g_icu.version), "%s", tmp);
        g_icu.ver_major = ver[0];
    }

    /* ---- 3단계 기능 플래그 ----
       주의: 심볼이 <있으면 시그니처도 그 모양>이라는 전제가 대부분 성립하지만,
         udtitvfmt_formatToResult 만은 예외다 — ICU 64~66 의 draft 판은 인자 차례가
         (formatter, result, from, to) 였고 67 에서 (formatter, from, to, result) 로
         바뀌었다. 잘못 부르면 UDate 자리에 포인터가 들어가 조용히 쓰레기를 낸다.
         그래서 이것만 버전으로 가른다. */
    g_icu.has_numparts = (g_icu.has_numfmt && g_icu.unumf_resultNextFieldPosition) ? 1 : 0;

    g_icu.has_fmtval = (g_icu.ok && g_icu.ufmtval_getString && g_icu.ufmtval_nextPosition &&
                        g_icu.ucfpos_open && g_icu.ucfpos_close && g_icu.ucfpos_getCategory &&
                        g_icu.ucfpos_getField && g_icu.ucfpos_getIndexes) ? 1 : 0;

    g_icu.has_numrange = (g_icu.has_fmtval && g_icu.unumrf_open && g_icu.unumrf_close &&
                          g_icu.unumrf_openResult && g_icu.unumrf_closeResult &&
                          g_icu.unumrf_formatDoubleRange && g_icu.unumrf_resultAsValue) ? 1 : 0;

    g_icu.has_dateparts = (g_icu.has_datefmt && g_icu.udat_formatForFields &&
                           g_icu.ufieldpositer_open && g_icu.ufieldpositer_close &&
                           g_icu.ufieldpositer_next) ? 1 : 0;

    g_icu.has_itvparts = (g_icu.has_interval && g_icu.has_fmtval && g_icu.ver_major >= 67 &&
                          g_icu.udtitvfmt_openResult && g_icu.udtitvfmt_closeResult &&
                          g_icu.udtitvfmt_formatToResult && g_icu.udtitvfmt_resultAsValue) ? 1 : 0;

    g_icu.has_listfmt = (g_icu.ok && g_icu.u_strFromUTF8 && g_icu.ulistfmt_openForType &&
                         g_icu.ulistfmt_close && g_icu.ulistfmt_format) ? 1 : 0;

    g_icu.has_listparts = (g_icu.has_listfmt && g_icu.has_fmtval && g_icu.ulistfmt_openResult &&
                           g_icu.ulistfmt_closeResult && g_icu.ulistfmt_formatStringsToResult &&
                           g_icu.ulistfmt_resultAsValue) ? 1 : 0;

    g_icu.has_brk = (g_icu.ok && g_icu.ubrk_open && g_icu.ubrk_close && g_icu.ubrk_first &&
                     g_icu.ubrk_following && g_icu.ubrk_preceding && g_icu.ubrk_getRuleStatus) ? 1 : 0;

    g_icu.has_uldn = (g_icu.ok && g_icu.uldn_open && g_icu.uldn_close &&
                      g_icu.uldn_localeDisplayName && g_icu.uldn_regionDisplayName &&
                      g_icu.uldn_scriptDisplayName) ? 1 : 0;

    g_icu.has_ucurrname = (g_icu.ok && g_icu.ucurr_getName) ? 1 : 0;
    g_icu.has_fielddn   = (g_icu.has_datefmt && g_icu.udatpg_getFieldDisplayName) ? 1 : 0;
    g_icu.has_likely    = (g_icu.ok && g_icu.uloc_addLikelySubtags && g_icu.uloc_minimizeSubtags) ? 1 : 0;

    /* 주의: 목록 접근자는 <심볼이 하나라도 없으면> 통째로 폴백이다 — 일곱 개 중 몇 개만 ICU 로
         답하면 같은 로케일에 대해 서로 앞뒤가 안 맞는 답이 섞인다(달력은 ICU, 주 정보는
         기본값). 「반쯤 맞는 대답」이 「또렷한 기본값」보다 나쁘다. */
    g_icu.has_localeinfo = (g_icu.ok && g_icu.uenum_next && g_icu.uenum_close &&
                            g_icu.ucal_getKeywordValuesForLocale && g_icu.ucol_getKeywordValuesForLocale &&
                            g_icu.ucal_open && g_icu.ucal_close && g_icu.ucal_getAttribute &&
                            g_icu.ucal_getDayOfWeekType && g_icu.uloc_getCharacterOrientation &&
                            g_icu.udatpg_open && g_icu.udatpg_close &&
                            g_icu.udatpg_getDefaultHourCycle && g_icu.unumsys_open &&
                            g_icu.unumsys_getName && g_icu.unumsys_close) ? 1 : 0;

    if (!g_icu.ok) g_icu.dll[0] = 0;
    return TRUE;
}

static const SCIcuApi* icu(void) {
    InitOnceExecuteOnce(&g_icu_once, icu_init_once, NULL, NULL);
    return &g_icu;
}

int sc_qjs_intl_icu_available(void) {
    const SCIcuApi* a = icu();
    return (a->ok && (a->has_numfmt || a->has_collator || a->has_datefmt)) ? 1 : 0;
}

const char* sc_qjs_intl_icu_version(void) { return icu()->version; }
const char* sc_qjs_intl_icu_dll(void)     { return icu()->dll; }

/* ======================================================================
 *  작은 도우미
 * ====================================================================== */

/* UTF-16 -> UTF-8. 실패 시 0 반환(out 은 빈 문자열). */
static int u16_to_u8(const SCUChar* src, int32_t len, char* out, int32_t outcap) {
    const SCIcuApi* a = &g_icu;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    int32_t got = 0;
    out[0] = 0;
    if (!a->u_strToUTF8) return 0;
    a->u_strToUTF8(out, outcap - 1, &got, src, len, &ec);
    if (SC_U_FAILURE(ec)) { out[0] = 0; return 0; }
    if (got >= outcap) got = outcap - 1;
    out[got] = 0;
    return 1;
}

static void ascii_to_u16(const char* s, SCUChar* out, int32_t* len) {
    int32_t n = 0;
    while (s[n] && n < 318) { out[n] = (SCUChar)(unsigned char)s[n]; n++; }
    out[n] = 0;
    *len = n;
}

/* UTF-8 -> UTF-16. ICU 가 있으면 u_strFromUTF8, 없으면 Win32 로 간다(폴백도 쓴다). */
static int u8_to_u16(const char* s, SCUChar* out, int32_t cap, int32_t* len) {
    const SCIcuApi* a = &g_icu;
    out[0] = 0;
    if (len) *len = 0;
    if (!s) return 0;
    if (a->u_strFromUTF8) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t got = 0;
        a->u_strFromUTF8(out, cap - 1, &got, s, -1, &ec);
        if (SC_U_FAILURE(ec)) { out[0] = 0; return 0; }
        if (got >= cap) got = cap - 1;
        out[got] = 0;
        if (len) *len = got;
        return 1;
    }
    int got = MultiByteToWideChar(CP_UTF8, 0, s, -1, (wchar_t*)out, cap);
    if (got <= 0) { out[0] = 0; return 0; }
    if (len) *len = got - 1;
    return 1;
}

static void sc_strlcpy(char* dst, const char* src, size_t cap) {
    if (!cap) return;
    size_t n = 0;
    while (src && src[n] && n + 1 < cap) { dst[n] = src[n]; n++; }
    dst[n] = 0;
}

static void sc_cat(char* dst, size_t cap, const char* s) {
    size_t n = strlen(dst);
    if (n >= cap) return;
    sc_strlcpy(dst + n, s, cap - n);
}

/* 이 PC 의 기본 로케일(BCP-47). ICU 유무와 무관하게 윈도우에서 가져온다. */
static const char* default_locale_tag(void) {
    static char cached[96];
    if (cached[0]) return cached;
    wchar_t w[LOCALE_NAME_MAX_LENGTH];
    if (GetUserDefaultLocaleName(w, LOCALE_NAME_MAX_LENGTH) > 0) {
        WideCharToMultiByte(CP_UTF8, 0, w, -1, cached, (int)sizeof(cached), NULL, NULL);
    }
    if (!cached[0]) sc_strlcpy(cached, "en-US", sizeof(cached));
    return cached;
}

/* ---- UTF-8 <-> UTF-16 (ICU 없이) ------------------------------------
   주의: 3단계는 <UTF-16 인덱스>로 사는 코드가 많다. formatToParts 의 필드 위치도,
     Segmenter 가 내는 index 도 전부 UTF-16 코드 단위다(자바스크립트 문자열의
     인덱스와 같아야 한다). 그래서 잘라 쓰는 변환을 ICU 에 기대지 않는다 —
     폴백 경로에서도 같은 코드가 돌아야 하기 때문이다. */

/* UTF-8 에서 코드포인트 하나를 읽는다. */
static uint32_t u8_next(const char* s, size_t len, size_t* i) {
    unsigned char c = (unsigned char)s[*i];
    if (c < 0x80) { (*i)++; return c; }
    uint32_t cp = 0;
    int n = 0;
    if ((c & 0xE0) == 0xC0) { cp = c & 0x1F; n = 1; }
    else if ((c & 0xF0) == 0xE0) { cp = c & 0x0F; n = 2; }
    else if ((c & 0xF8) == 0xF0) { cp = c & 0x07; n = 3; }
    else { (*i)++; return 0xFFFD; }
    (*i)++;
    for (int k = 0; k < n; k++) {
        if (*i >= len) return 0xFFFD;
        cp = (cp << 6) | ((unsigned char)s[*i] & 0x3F);
        (*i)++;
    }
    return cp;
}

/* 필요한 UTF-16 길이(널 제외). 잘못된 바이트열은 U+FFFD 하나로 센다. */
static int32_t u8_u16_len(const char* s, size_t n) {
    int32_t out = 0;
    size_t i = 0;
    while (i < n) {
        uint32_t cp = u8_next(s, n, &i);
        out += (cp >= 0x10000) ? 2 : 1;
    }
    return out;
}

static int32_t u8_to_u16_buf(const char* s, size_t n, SCUChar* out, int32_t cap) {
    int32_t j = 0;
    size_t i = 0;
    while (i < n && j < cap) {
        uint32_t cp = u8_next(s, n, &i);
        if (cp >= 0x10000) {
            if (j + 2 > cap) break;
            cp -= 0x10000;
            out[j++] = (SCUChar)(0xD800 + (cp >> 10));
            out[j++] = (SCUChar)(0xDC00 + (cp & 0x3FF));
        } else {
            out[j++] = (SCUChar)cp;
        }
    }
    return j;
}

/* UTF-16 조각 -> UTF-8. out 이 NULL 이면 필요한 바이트 수만 잰다(널 제외). */
static size_t u16_to_u8_buf(const SCUChar* s, int32_t len, char* out, size_t cap) {
    size_t j = 0;
    for (int32_t i = 0; i < len; i++) {
        uint32_t cp = s[i];
        if (cp >= 0xD800 && cp <= 0xDBFF && i + 1 < len && s[i + 1] >= 0xDC00 && s[i + 1] <= 0xDFFF) {
            cp = 0x10000 + ((cp - 0xD800) << 10) + (s[i + 1] - 0xDC00);
            i++;
        } else if (cp >= 0xD800 && cp <= 0xDFFF) {
            cp = 0xFFFD;                      /* 짝 없는 서로게이트 */
        }
        int n = (cp < 0x80) ? 1 : (cp < 0x800) ? 2 : (cp < 0x10000) ? 3 : 4;
        if (!out) { j += (size_t)n; continue; }
        if (j + (size_t)n >= cap) break;
        switch (n) {
        case 1: out[j++] = (char)cp; break;
        case 2: out[j++] = (char)(0xC0 | (cp >> 6));  out[j++] = (char)(0x80 | (cp & 0x3F)); break;
        case 3: out[j++] = (char)(0xE0 | (cp >> 12)); out[j++] = (char)(0x80 | ((cp >> 6) & 0x3F));
                out[j++] = (char)(0x80 | (cp & 0x3F)); break;
        default: out[j++] = (char)(0xF0 | (cp >> 18)); out[j++] = (char)(0x80 | ((cp >> 12) & 0x3F));
                 out[j++] = (char)(0x80 | ((cp >> 6) & 0x3F)); out[j++] = (char)(0x80 | (cp & 0x3F)); break;
        }
    }
    if (out && cap) out[j] = 0;
    return j;
}

/* UTF-16 조각을 JS 문자열로. 실패하면 예외 값. */
static JSValue js_str_u16(JSContext* ctx, const SCUChar* s, int32_t len) {
    if (len <= 0) return JS_NewStringLen(ctx, "", 0);
    char stack[256];
    size_t need = u16_to_u8_buf(s, len, NULL, 0);
    char* buf = stack;
    if (need + 1 > sizeof(stack)) {
        buf = (char*)malloc(need + 1);
        if (!buf) return JS_ThrowOutOfMemory(ctx);
    }
    size_t got = u16_to_u8_buf(s, len, buf, need + 1);
    JSValue v = JS_NewStringLen(ctx, buf, got);
    if (buf != stack) free(buf);
    return v;
}

/* JS 값을 UTF-16 버퍼로. 성공하면 0, 실패하면 -1(예외 설정됨).
   *out 은 호출자가 free 한다. 항상 널로 끝난다. */
static int js_to_u16(JSContext* ctx, JSValueConst v, SCUChar** out, int32_t* outlen) {
    *out = NULL;
    *outlen = 0;
    size_t n = 0;
    const char* s = JS_ToCStringLen(ctx, &n, v);
    if (!s) return -1;
    int32_t need = u8_u16_len(s, n);
    SCUChar* buf = (SCUChar*)malloc(((size_t)need + 1) * sizeof(SCUChar));
    if (!buf) { JS_FreeCString(ctx, s); JS_ThrowOutOfMemory(ctx); return -1; }
    int32_t got = u8_to_u16_buf(s, n, buf, need);
    buf[got] = 0;
    JS_FreeCString(ctx, s);
    *out = buf;
    *outlen = got;
    return 0;
}

/* 비표준/내부 속성은 열거되지 않게 단다 — JSON.stringify 와 Object.keys 가
   주의: 사양과 <글자 하나까지> 같아야 한다. 그래야 진단을 남겨 둘 수 있다. */
static void def_hidden(JSContext* ctx, JSValueConst obj, const char* name, JSValue val) {
    JS_DefinePropertyValueStr(ctx, obj, name, val, JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
}

/* ECMA-402 의 Intl 속성·프로토타입 메서드는 전부 비열거다(Node 도 그렇다). */
static void def_method(JSContext* ctx, JSValueConst obj, const char* name, JSCFunction* fn, int nargs) {
    JS_DefinePropertyValueStr(ctx, obj, name, JS_NewCFunction(ctx, fn, name, nargs),
                              JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
}

/* ======================================================================
 *  ICU 포매터 캐시
 *
 *  주의: 1단계는 toLocaleString 을 부를 때마다 UNumberFormatter 를 새로 열었다 —
 *    100,000회에 2.2초(호출당 21.6us)였고, 그 중 거의 전부가 여는 비용이다.
 *    (같은 포매터를 재사용하는 new Intl.NumberFormat(...).format 은 0.54us.)
 *
 *  주의: ICU 결과 객체(UFormattedNumber)는 스레드 안전하지 않고, 캐시 자체도
 *    여러 스레드에서 열릴 수 있다(런타임이 스레드마다 하나씩 산다). 그래서
 *    <조회부터 포맷까지> 한 임계구역 안에서 끝낸다. 임계구역 안에서 JS 를
 *    부르지 않는 것이 이 설계의 전제다 — 값 변환(valueOf 가 돌 수 있다)은
 *    반드시 잠금 <밖>에서 먼저 끝낸다.
 *
 *  명시적으로 만든 Intl.* 인스턴스는 여기 오지 않는다(자기 핸들을 소유한다).
 *  캐시는 Number/Date/String 의 프로토타입 단축 경로 전용이다.
 * ====================================================================== */

enum { CK_FREE = 0, CK_NUMF, CK_DATE, CK_COLL, CK_PLUR, CK_RELD };

#define SC_CACHE_MAX 48
#define SC_CACHE_KEY 384

typedef struct SCCacheEnt {
    int   kind;
    char  key[SC_CACHE_KEY];
    void* h1;
    void* h2;
} SCCacheEnt;

static SCCacheEnt      g_cache[SC_CACHE_MAX];
static int             g_cache_n = 0;
static CRITICAL_SECTION g_cache_cs;
static INIT_ONCE       g_cache_once = INIT_ONCE_STATIC_INIT;

static BOOL CALLBACK cache_init_once(PINIT_ONCE o, PVOID p, PVOID* c) {
    (void)o; (void)p; (void)c;
    InitializeCriticalSection(&g_cache_cs);
    return TRUE;
}

static void cache_lock(void) {
    InitOnceExecuteOnce(&g_cache_once, cache_init_once, NULL, NULL);
    EnterCriticalSection(&g_cache_cs);
}

static void cache_unlock(void) { LeaveCriticalSection(&g_cache_cs); }

static void cache_close_ent(SCCacheEnt* e) {
    switch (e->kind) {
    case CK_NUMF:
        if (e->h2 && g_icu.unumf_closeResult) g_icu.unumf_closeResult(e->h2);
        if (e->h1 && g_icu.unumf_close) g_icu.unumf_close(e->h1);
        break;
    case CK_DATE:
        if (e->h1 && g_icu.udat_close) g_icu.udat_close(e->h1);
        break;
    case CK_COLL:
        if (e->h1 && g_icu.ucol_close) g_icu.ucol_close(e->h1);
        break;
    case CK_PLUR:
        if (e->h2 && g_icu.unumf_closeResult) g_icu.unumf_closeResult(e->h2);
        if (e->h1 && g_icu.uplrules_close) g_icu.uplrules_close(e->h1);
        break;
    case CK_RELD:
        if (e->h1 && g_icu.ureldatefmt_close) g_icu.ureldatefmt_close(e->h1);
        break;
    default: break;
    }
    e->kind = CK_FREE;
    e->h1 = e->h2 = NULL;
    e->key[0] = 0;
}

/* 찾으면 맨 앞으로 옮기고 1. 잠금을 <이미 잡은 채> 부른다. */
static int cache_find(int kind, const char* key, void** h1, void** h2) {
    for (int i = 0; i < g_cache_n; i++) {
        if (g_cache[i].kind != kind || strcmp(g_cache[i].key, key) != 0) continue;
        if (i > 0) {
            SCCacheEnt t = g_cache[i];
            memmove(&g_cache[1], &g_cache[0], (size_t)i * sizeof(SCCacheEnt));
            g_cache[0] = t;
        }
        *h1 = g_cache[0].h1;
        if (h2) *h2 = g_cache[0].h2;
        return 1;
    }
    return 0;
}

/* 넣었으면 1. 주의: 0 을 돌려주면 <호출자가 그 핸들의 주인>이다 — 그러지 않으면
   캐시가 받지 않은 객체를 아무도 닫지 않아 샌다. */
static int cache_put(int kind, const char* key, void* h1, void* h2) {
    if (strlen(key) >= SC_CACHE_KEY) return 0;     /* 키가 길면 캐시하지 않는다 */
    if (g_cache_n == SC_CACHE_MAX) {
        cache_close_ent(&g_cache[SC_CACHE_MAX - 1]);
        g_cache_n--;
    }
    memmove(&g_cache[1], &g_cache[0], (size_t)g_cache_n * sizeof(SCCacheEnt));
    g_cache_n++;
    g_cache[0].kind = kind;
    g_cache[0].h1 = h1;
    g_cache[0].h2 = h2;
    sc_strlcpy(g_cache[0].key, key, SC_CACHE_KEY);
    return 1;
}

/* ======================================================================
 *  로케일
 * ====================================================================== */

/* BCP-47 태그의 구조 유효성(러프). ICU 가 없을 때도 RangeError 를 내야 해서 필요하다. */
static int tag_structurally_valid(const char* tag) {
    if (!tag || !*tag) return 0;
    int seglen = 0, seg = 0;
    for (const char* p = tag; ; p++) {
        char c = *p;
        if (c == '-' || c == '\0') {
            if (seglen < 1 || seglen > 8) return 0;
            seg++;
            seglen = 0;
            if (!c) break;
            continue;
        }
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))) return 0;
        seglen++;
    }
    /* 첫 조각은 언어(2~8자 알파) 또는 'x'(private use) */
    if (!((tag[0] >= 'a' && tag[0] <= 'z') || (tag[0] >= 'A' && tag[0] <= 'Z'))) return 0;
    return seg >= 1;
}

/* BCP-47 -> ICU 로케일 id. 실패하면 0. */
static int tag_to_icu_locale(const char* tag, char* out, size_t cap) {
    const SCIcuApi* a = icu();
    out[0] = 0;
    if (!a->ok) { sc_strlcpy(out, tag, cap); return tag_structurally_valid(tag); }
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    int32_t parsed = 0;
    a->uloc_forLanguageTag(tag, out, (int32_t)cap, &parsed, &ec);
    if (SC_U_FAILURE(ec)) { out[0] = 0; return 0; }
    /* 주의: parsed 가 태그 전체를 먹지 않았으면 뒤에 쓰레기가 붙은 것이다 - ICU 는
       그래도 성공을 돌려주므로 여기서 걸러야 'ko-KR!!' 같은 값이 통과하지 않는다. */
    if (parsed != (int32_t)strlen(tag)) { out[0] = 0; return 0; }
    /* 주의: 'und'(뿌리 로케일)는 ICU 가 <빈 문자열>로 준다 - 실패가 아니다.
         빈 값을 실패로 보면 new Intl.Locale('und') 가 RangeError 로 죽는다. */
    return 1;
}

/* ICU 로케일 id -> BCP-47 태그. */
static void icu_locale_to_tag(const char* loc, char* out, size_t cap) {
    const SCIcuApi* a = icu();
    out[0] = 0;
    if (!loc || !*loc) { sc_strlcpy(out, "und", cap); return; }   /* 뿌리 로케일 */
    if (a->ok) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        a->uloc_toLanguageTag(loc, out, (int32_t)cap, 1, &ec);
        if (!SC_U_FAILURE(ec) && out[0]) return;
        out[0] = 0;
    }
    sc_strlcpy(out, loc ? loc : "", cap);
}

/* BCP-47 태그 정규화. 실패하면 0. */
static int canonicalize_tag(const char* tag, char* out, size_t cap) {
    char loc[128];
    if (!tag_to_icu_locale(tag, loc, sizeof(loc))) return 0;
    const SCIcuApi* a = icu();
    if (!a->ok) {
        /* 폴백: 언어는 소문자, 2글자 지역은 대문자, 4글자 스크립트는 첫 글자만 대문자.
           주의: 싱글턴(-u- 등)을 만나면 그 뒤는 <전부 소문자>다 — 확장 키를 지역으로 착각해
             'en-US-u-kn-true' 가 'en-US-u-KN-True' 가 되고, 그러면 우리 코드가 그 키를
             못 알아봐 numeric 이 조용히 꺼진다(실측). */
        size_t j = 0, segstart = 0, segidx = 0;
        int after_singleton = 0;
        for (size_t i = 0; ; i++) {
            char c = tag[i];
            if (c == '-' || c == '\0') {
                size_t len = i - segstart;
                for (size_t k = 0; k < len && j + 1 < cap; k++) {
                    char ch = tag[segstart + k];
                    if (after_singleton || segidx == 0) ch = (char)tolower((unsigned char)ch);
                    else if (len == 2) ch = (char)toupper((unsigned char)ch);
                    else if (len == 4) ch = (k == 0) ? (char)toupper((unsigned char)ch)
                                                     : (char)tolower((unsigned char)ch);
                    else ch = (char)tolower((unsigned char)ch);
                    out[j++] = ch;
                }
                if (len == 1 && segidx > 0) after_singleton = 1;
                if (!c) break;
                if (j + 1 < cap) out[j++] = '-';
                segstart = i + 1;
                segidx++;
                continue;
            }
        }
        out[j] = 0;
        return 1;
    }
    icu_locale_to_tag(loc, out, cap);
    return out[0] != 0;
}

/* -u- 유니코드 확장에서 <이 서비스가 실제로 해석하는> 키만 남긴다.
   주의: 해석하지도 않은 키를 resolvedOptions().locale 에 그대로 남기면 「이 설정이 먹혔다」는
     거짓말이 된다 — Node 도 관련 없는 키는 떼고 답한다(ja-JP-u-ca-japanese -> ja-JP).
     반대로 실제로 먹은 키는 남겨야 한다(en-US-u-nu-latn 은 그대로).
   keep 가 NULL 이면 확장을 통째로 떼고, 아니면 거기 적힌 두 글자 키(공백으로 여럿)와
   그 값만 남긴다. */
static int ext_key_kept(const char* keep, const char* key) {
    if (!keep) return 0;
    size_t n = strlen(key);
    for (const char* p = keep; *p; ) {
        const char* sp = strchr(p, ' ');
        size_t len = sp ? (size_t)(sp - p) : strlen(p);
        if (len == n && _strnicmp(p, key, n) == 0) return 1;
        if (!sp) break;
        p = sp + 1;
    }
    return 0;
}

static void filter_unicode_ext(char* tag, size_t cap, const char* keep) {
    char* p = tag;
    while (*p) {
        if (p[0] == '-' && (p[1] == 'u' || p[1] == 'U') && p[2] == '-') break;
        p++;
    }
    if (!*p) return;

    /* 확장의 끝 = 다음 싱글턴(-x- 처럼 한 글자 부분태그) 또는 문자열 끝 */
    char* end = p + 3;
    while (*end) {
        if (end[0] == '-' && end[1] && (end[2] == '-' || end[2] == '\0')) break;
        end++;
    }

    char kept[128];
    int kl = 0;
    if (keep) {
        /* 부분태그를 훑어 keep 키와 그 값 부분태그들만 모은다 */
        char region[192];
        size_t rn = (size_t)(end - (p + 3));
        if (rn >= sizeof(region)) rn = sizeof(region) - 1;
        memcpy(region, p + 3, rn);
        region[rn] = 0;
        int taking = 0;
        char* s = region;
        while (*s) {
            char* dash = strchr(s, '-');
            if (dash) *dash = 0;
            size_t len = strlen(s);
            if (len == 2) {
                taking = ext_key_kept(keep, s);
                if (taking && kl + 4 < (int)sizeof(kept)) kl += snprintf(kept + kl, sizeof(kept) - (size_t)kl, "-%s", s);
            } else if (taking && kl + 10 < (int)sizeof(kept)) {
                kl += snprintf(kept + kl, sizeof(kept) - (size_t)kl, "-%s", s);
            }
            if (!dash) break;
            s = dash + 1;
        }
    }
    kept[kl] = 0;

    char tail[192];
    sc_strlcpy(tail, end, sizeof(tail));
    size_t left = cap - (size_t)(p - tag);
    if (kl > 0) {
        snprintf(p, left, "-u%s%s", kept, tail);
    } else {
        sc_strlcpy(p, tail, left);
    }
}

/* BCP-47 태그의 -u- 확장에서 두 글자 키의 값을 꺼낸다.
   키가 있으면 1(값이 없으면 out 은 빈 문자열 — «-u-kn» 처럼 값을 생략한 꼴이다). */
static int tag_u_value(const char* tag, const char* key, char* out, size_t cap) {
    out[0] = 0;
    const char* p = tag;
    while (*p) {
        if (p[0] == '-' && (p[1] == 'u' || p[1] == 'U') && p[2] == '-') break;
        p++;
    }
    if (!*p) return 0;
    char region[256];
    sc_strlcpy(region, p + 3, sizeof(region));
    /* 다음 싱글턴에서 끊는다 */
    for (char* q = region; *q; q++) {
        if (q[0] == '-' && q[1] && (q[2] == '-' || q[2] == 0)) { *q = 0; break; }
    }
    int taking = 0, wrote = 0;
    char* s = region;
    while (*s) {
        char* dash = strchr(s, '-');
        if (dash) *dash = 0;
        size_t len = strlen(s);
        if (len == 2) {
            if (taking) return 1;                 /* 값이 끝났다 */
            taking = (_stricmp(s, key) == 0);
        } else if (taking) {
            if (wrote) sc_cat(out, cap, "-");
            sc_cat(out, cap, s);
            wrote = 1;
        }
        if (!dash) break;
        s = dash + 1;
    }
    return taking;
}

/* 언어 부분만 뽑는다(소문자). */
static void tag_language(const char* tag, char* out, size_t cap) {
    size_t j = 0;
    for (size_t i = 0; tag[i] && tag[i] != '-' && tag[i] != '_' && j + 1 < cap; i++)
        out[j++] = (char)tolower((unsigned char)tag[i]);
    out[j] = 0;
}

/* ======================================================================
 *  폴백 십진 처리 - ICU 가 없을 때만 쓴다
 * ====================================================================== */

#define SC_DEC_MAX 64

/* 최단 왕복 십진 표현. value = 0.d[0..nd) * 10^exp10
   주의: printf("%.17g") 를 그냥 쓰면 1.1 이 1.1000000000000001 로 나온다. JS 의
     Number::toString 과 같은 <최단 표현>이어야 자릿수 반올림이 어긋나지 않는다. */
static void dec_from_double(double v, int* neg, char* d, int* nd, int* exp10) {
    char buf[64];
    *neg = (v < 0.0) || (v == 0.0 && signbit(v));
    double a = fabs(v);
    if (a == 0.0) { d[0] = '0'; d[1] = 0; *nd = 1; *exp10 = 1; return; }

    int prec = 17;
    for (int p = 1; p <= 17; p++) {
        snprintf(buf, sizeof(buf), "%.*e", p - 1, a);
        if (strtod(buf, NULL) == a) { prec = p; break; }
    }
    snprintf(buf, sizeof(buf), "%.*e", prec - 1, a);

    int j = 0, e = 0;
    const char* p = buf;
    for (; *p && *p != 'e' && *p != 'E'; p++) {
        if (*p >= '0' && *p <= '9' && j < SC_DEC_MAX - 1) d[j++] = *p;
    }
    if (*p) e = atoi(p + 1);
    /* 뒤쪽 0 은 의미가 없다(최단 표현이므로 원래 거의 없다) */
    while (j > 1 && d[j - 1] == '0') j--;
    d[j] = 0;
    *nd = j;
    *exp10 = e + 1;   /* d.ddd * 10^e == 0.dddd * 10^(e+1) */
}

/* 앞 keep 자리만 남기고 half-up 반올림. keep <= 0 이면 0 또는 자리올림. */
static void dec_round(char* d, int* nd, int* exp10, int keep) {
    if (keep >= *nd) return;
    if (keep < 0) keep = 0;
    int up = 0;
    if (keep < *nd) up = (d[keep] >= '5');
    if (keep == 0) {
        if (up) { d[0] = '1'; d[1] = 0; *nd = 1; *exp10 = *exp10 + 1; }
        else    { d[0] = '0'; d[1] = 0; *nd = 1; *exp10 = 1; }
        return;
    }
    d[keep] = 0;
    *nd = keep;
    if (up) {
        int i = keep - 1;
        while (i >= 0) {
            if (d[i] < '9') { d[i]++; break; }
            d[i] = '0';
            i--;
        }
        if (i < 0) {
            /* 전부 올림 - 앞에 1 을 붙이고 지수를 하나 올린다 */
            memmove(d + 1, d, (size_t)keep + 1);
            d[0] = '1';
            *nd = keep + 1;
            *exp10 = *exp10 + 1;
            while (*nd > 1 && d[*nd - 1] == '0') { (*nd)--; d[*nd] = 0; }
        }
    }
    while (*nd > 1 && d[*nd - 1] == '0') { (*nd)--; d[*nd] = 0; }
}

/* ======================================================================
 *  NumberFormat 상태
 * ====================================================================== */

enum { STY_DECIMAL = 0, STY_PERCENT, STY_CURRENCY, STY_UNIT };
enum { CD_SYMBOL = 0, CD_NARROW, CD_CODE, CD_NAME };
enum { NOT_STANDARD = 0, NOT_COMPACT, NOT_SCIENTIFIC, NOT_ENGINEERING };
enum { GRP_OFF = 0, GRP_AUTO, GRP_ALWAYS, GRP_MIN2 };
enum { SGN_AUTO = 0, SGN_ALWAYS, SGN_NEVER, SGN_EXCEPT_ZERO, SGN_NEGATIVE };

typedef struct SCNumFmt {
    SCUNumberFormatter* fmt;      /* NULL = 폴백 */
    SCUFormattedNumber* res;      /* 재사용. 이 객체가 소유한다 */
    char locale[96];              /* resolvedOptions().locale */
    char icu_locale[128];
    char numbering[16];
    int  style;
    char currency[8];
    int  currency_display;
    char unit[64];
    int  unit_display;            /* 0 short 1 narrow 2 long */
    int  notation;
    int  compact_long;
    int  min_int;
    int  min_frac, max_frac;
    int  min_sig, max_sig;        /* 0 = 미지정 */
    int  has_frac_opt, has_sig_opt;
    int  grouping;
    int  sign_display;
    int  currency_sign;           /* 0 standard 1 accounting */
    int  rounding_mode;           /* SC_RM_* */
    int  rounding_increment;      /* 1 = 기본 */
    int  trailing_zero_strip;     /* trailingZeroDisplay = stripIfInteger */
    int  rounding_priority;       /* 0 auto 1 morePrecision 2 lessPrecision */
    char skeleton[320];
    int  use_icu;
    int  owns;                    /* 0 = 캐시에서 빌려 왔다(닫지 않는다) */
} SCNumFmt;

enum {
    SC_RM_HALF_EXPAND = 0, SC_RM_CEIL, SC_RM_FLOOR, SC_RM_EXPAND, SC_RM_TRUNC,
    SC_RM_HALF_CEIL, SC_RM_HALF_FLOOR, SC_RM_HALF_TRUNC, SC_RM_HALF_EVEN
};

static const char* const RM_SKEL[] = {
    "rounding-mode-half-up", "rounding-mode-ceiling", "rounding-mode-floor",
    "rounding-mode-up", "rounding-mode-down", "rounding-mode-half-ceiling",
    "rounding-mode-half-floor", "rounding-mode-half-down", "rounding-mode-half-even"
};
static const char* const RM_NAME[] = {
    "halfExpand", "ceil", "floor", "expand", "trunc",
    "halfCeil", "halfFloor", "halfTrunc", "halfEven"
};

/* ECMA-402 가 허용하는 단위 -> ICU measure-unit id */
typedef struct { const char* js; const char* icu; } SCUnitMap;
static const SCUnitMap UNIT_MAP[] = {
    {"acre","area-acre"}, {"bit","digital-bit"}, {"byte","digital-byte"},
    {"celsius","temperature-celsius"}, {"centimeter","length-centimeter"},
    {"day","duration-day"}, {"degree","angle-degree"}, {"fahrenheit","temperature-fahrenheit"},
    {"fluid-ounce","volume-fluid-ounce"}, {"foot","length-foot"}, {"gallon","volume-gallon"},
    {"gigabit","digital-gigabit"}, {"gigabyte","digital-gigabyte"}, {"gram","mass-gram"},
    {"hectare","area-hectare"}, {"hour","duration-hour"}, {"inch","length-inch"},
    {"kilobit","digital-kilobit"}, {"kilobyte","digital-kilobyte"}, {"kilogram","mass-kilogram"},
    {"kilometer","length-kilometer"}, {"liter","volume-liter"}, {"megabit","digital-megabit"},
    {"megabyte","digital-megabyte"}, {"meter","length-meter"}, {"microsecond","duration-microsecond"},
    {"mile","length-mile"}, {"mile-scandinavian","length-mile-scandinavian"},
    {"milliliter","volume-milliliter"}, {"millimeter","length-millimeter"},
    {"millisecond","duration-millisecond"}, {"minute","duration-minute"},
    {"month","duration-month"}, {"nanosecond","duration-nanosecond"}, {"ounce","mass-ounce"},
    {"percent","concentr-percent"}, {"petabyte","digital-petabyte"}, {"pound","mass-pound"},
    {"second","duration-second"}, {"stone","mass-stone"}, {"terabit","digital-terabit"},
    {"terabyte","digital-terabyte"}, {"week","duration-week"}, {"yard","length-yard"},
    {"year","duration-year"}, {NULL, NULL}
};

static const char* unit_to_icu(const char* js) {
    for (int i = 0; UNIT_MAP[i].js; i++)
        if (strcmp(UNIT_MAP[i].js, js) == 0) return UNIT_MAP[i].icu;
    return NULL;
}

/* ======================================================================
 *  스켈레톤
 * ====================================================================== */

static void sk_add(char* sk, size_t cap, const char* tok) {
    size_t n = strlen(sk);
    if (n && n + 1 < cap) sk[n++] = ' ';
    sc_strlcpy(sk + n, tok, cap - n);
}

/* level 0 = 모든 ICU 버전에서 안전한 토큰만, 1 = 신형 토큰까지.
   주의: ICU 69 미만에는 sign-negative 가, 67 미만에는 integer-width 의 별표 꼴이 없다.
     없는 토큰이 하나라도 있으면 <스켈레톤 전체>가 거부되므로 level 을 낮춰 재시도한다. */
static void build_skeleton(const SCNumFmt* f, int level, char* sk, size_t cap) {
    char tok[128];
    sk[0] = 0;

    switch (f->style) {
    case STY_PERCENT:
        sk_add(sk, cap, "percent scale/100");
        break;
    case STY_CURRENCY:
        snprintf(tok, sizeof(tok), "currency/%s", f->currency);
        sk_add(sk, cap, tok);
        if (f->currency_display == CD_NARROW)    sk_add(sk, cap, "unit-width-narrow");
        else if (f->currency_display == CD_CODE) sk_add(sk, cap, "unit-width-iso-code");
        else if (f->currency_display == CD_NAME) sk_add(sk, cap, "unit-width-full-name");
        break;
    case STY_UNIT: {
        const char* slash = strstr(f->unit, "-per-");
        if (slash) {
            char num[64], den[64];
            size_t nlen = (size_t)(slash - f->unit);
            if (nlen >= sizeof(num)) nlen = sizeof(num) - 1;
            memcpy(num, f->unit, nlen); num[nlen] = 0;
            sc_strlcpy(den, slash + 5, sizeof(den));
            const char* a = unit_to_icu(num);
            const char* b = unit_to_icu(den);
            if (a && b) {
                snprintf(tok, sizeof(tok), "measure-unit/%s", a); sk_add(sk, cap, tok);
                snprintf(tok, sizeof(tok), "per-measure-unit/%s", b); sk_add(sk, cap, tok);
            }
        } else {
            const char* a = unit_to_icu(f->unit);
            if (a) { snprintf(tok, sizeof(tok), "measure-unit/%s", a); sk_add(sk, cap, tok); }
        }
        if (f->unit_display == 1)      sk_add(sk, cap, "unit-width-narrow");
        else if (f->unit_display == 2) sk_add(sk, cap, "unit-width-full-name");
        else                           sk_add(sk, cap, "unit-width-short");
        break;
    }
    default: break;
    }

    if (f->notation == NOT_COMPACT)          sk_add(sk, cap, f->compact_long ? "compact-long" : "compact-short");
    else if (f->notation == NOT_SCIENTIFIC)  sk_add(sk, cap, "scientific");
    else if (f->notation == NOT_ENGINEERING) sk_add(sk, cap, "engineering");

    /* 정밀도.
       주의: roundingPriority 가 auto 가 아니면 <분수 자릿수 + 유효숫자>를 한 토큰으로 적는다
         (ICU 스켈레톤의 «.##/@@@r» 꼴 — r = relaxed = morePrecision, s = strict = lessPrecision).
       주의: roundingIncrement 는 precision-increment/<값> 이고 그 값은 maximumFractionDigits
         자리로 내린 실수다(2자리에 5 면 0.05). level 0 에서는 적지 않는다(ICU 62+). */
    char prec[192];
    prec[0] = 0;
    char sig[64];
    sig[0] = 0;
    if (f->has_sig_opt) {
        int j = 0;
        for (int i = 0; i < f->min_sig && j < 40; i++) sig[j++] = '@';
        for (int i = f->min_sig; i < f->max_sig && j < 40; i++) sig[j++] = '#';
        sig[j] = 0;
    }
    if (f->has_frac_opt || f->rounding_priority) {
        int j = 0;
        prec[j++] = '.';
        for (int i = 0; i < f->min_frac && j < 110; i++) prec[j++] = '0';
        for (int i = f->min_frac; i < f->max_frac && j < 110; i++) prec[j++] = '#';
        prec[j] = 0;
        if (f->max_frac == 0 && f->min_frac == 0) sc_strlcpy(prec, "precision-integer", sizeof(prec));
    }

    char ptok[288];
    ptok[0] = 0;
    if (f->rounding_priority && sig[0] && level >= 1) {
        snprintf(ptok, sizeof(ptok), "%s/%s%c", prec, sig, f->rounding_priority == 1 ? 'r' : 's');
    } else if (f->has_sig_opt) {
        sc_strlcpy(ptok, sig, sizeof(ptok));
    } else if (f->has_frac_opt) {
        if (f->rounding_increment > 1 && level >= 1) {
            /* precision-increment 가 자릿수 토큰을 겸한다.
               주의: 값은 roundingIncrement x 10^-maximumFractionDigits 다 — 즉 <소수점을
                 뒤에서 maxFrac 자리에> 찍는 것이지 «0.» 뒤에 붙이는 것이 아니다.
                 (10/1자리 = 1.0, 25/1자리 = 2.5, 5/2자리 = 0.05, 100/2자리 = 1.00)
                 예전에 «0.» 를 앞세워 10/1자리가 «0.10» 이 되어 1.234 가 0 으로 나왔다. */
            char digits[32];
            snprintf(digits, sizeof(digits), "%d", f->rounding_increment);
            int nd = (int)strlen(digits);
            char val[80];
            if (f->max_frac <= 0) {
                sc_strlcpy(val, digits, sizeof(val));
            } else {
                char pad[80];
                int k = 0;
                for (int i = nd; i <= f->max_frac && k < 70; i++) pad[k++] = '0';
                for (int i = 0; i < nd && k < 70; i++) pad[k++] = digits[i];
                pad[k] = 0;
                int ip = k - f->max_frac;
                int j = 0;
                for (int i = 0; i < ip && j < 70; i++) val[j++] = pad[i];
                val[j++] = '.';
                for (int i = ip; i < k && j < 78; i++) val[j++] = pad[i];
                val[j] = 0;
            }
            snprintf(ptok, sizeof(ptok), "precision-increment/%s", val);
        } else {
            sc_strlcpy(ptok, prec, sizeof(ptok));
        }
    } else if (f->notation != NOT_COMPACT) {
        /* 자릿수를 안 주면 스타일별 ECMA-402 기본값을 그대로 적는다.
           통화는 통화마다 다르므로 ICU 의 currency-standard 에 맡긴다(토큰 없음).
           주의: scientific/engineering 도 기본값은 decimal 과 같다(0~3) — 안 적으면
             ICU 가 유효숫자를 다 내어 -1234.5 가 «-1.2345E3»(Node 는 «-1.235E3»)가 된다.
             compact 만은 ICU 의 제 기본값(0~1 유효자리)이 사양과 맞으므로 건드리지 않는다. */
        if (f->style == STY_PERCENT)       sc_strlcpy(ptok, "precision-integer", sizeof(ptok));
        else if (f->style != STY_CURRENCY) sc_strlcpy(ptok, ".###", sizeof(ptok));
    }

    /* 주의: «/w» 는 독립 토큰이 아니라 정밀도 스템에 <붙는> 접미다(«.00/w»). 따로 적으면
         스켈레톤 전체가 거부되어 이 포매터만 조용히 폴백으로 떨어진다. */
    if (ptok[0] && f->trailing_zero_strip && level >= 1 && !strchr(ptok, '/'))
        sc_cat(ptok, sizeof(ptok), "/w");
    if (ptok[0]) sk_add(sk, cap, ptok);

    /* 묶기. 주의: compact 의 ECMA-402 기본값은 min2 다(standard 는 auto). */
    if (f->grouping == GRP_OFF)         sk_add(sk, cap, "group-off");
    else if (f->grouping == GRP_ALWAYS) sk_add(sk, cap, "group-on-aligned");
    else if (f->grouping == GRP_MIN2)   sk_add(sk, cap, "group-min2");
    else if (f->notation == NOT_COMPACT) sk_add(sk, cap, "group-min2");

    /* 주의: currencySign:'accounting' 은 부호 토큰과 <한 낱말>이다 — ICU 에는
         sign-accounting / sign-accounting-always / … 가 따로 있고, sign-always 와
         함께 적을 수 없다. */
    int acct = (f->style == STY_CURRENCY && f->currency_sign == 1);
    switch (f->sign_display) {
    case SGN_ALWAYS:      sk_add(sk, cap, acct ? "sign-accounting-always" : "sign-always"); break;
    case SGN_NEVER:       sk_add(sk, cap, "sign-never"); break;
    case SGN_EXCEPT_ZERO: sk_add(sk, cap, acct ? "sign-accounting-except-zero" : "sign-except-zero"); break;
    case SGN_NEGATIVE:    if (level >= 1) sk_add(sk, cap, acct ? "sign-accounting-negative" : "sign-negative"); break;
    default:              if (acct) sk_add(sk, cap, "sign-accounting"); break;
    }

    /* 주의: ICU 의 기본 반올림은 half-even 인데 ECMA-402 의 기본은 halfExpand 다.
       안 적으면 (2.5).toLocaleString(…,{maximumFractionDigits:0}) 가 Node 의 '3' 이
       아니라 '2' 가 된다 - 늘 적는다. */
    sk_add(sk, cap, RM_SKEL[f->rounding_mode]);

    if (f->min_int > 1 && level >= 1) {
        char p[64];
        int j = 0;
        p[j++] = '*';
        for (int i = 0; i < f->min_int && j < 40; i++) p[j++] = '0';
        p[j] = 0;
        snprintf(tok, sizeof(tok), "integer-width/%s", p);
        sk_add(sk, cap, tok);
    }
}

/* ======================================================================
 *  ICU 번호 포매터 열기
 * ====================================================================== */

/* 있는 쪽 시그니처로 연다(둘은 인자 수가 다르다). */
static SCUNumberFormatter* unumf_open_any(const char* skeleton, const char* locale, SCUErrorCode* ec) {
    const SCIcuApi* a = &g_icu;
    SCUChar u[320];
    int32_t ulen = 0;
    ascii_to_u16(skeleton, u, &ulen);
    if (a->unumf_open) return a->unumf_open(u, ulen, locale, ec);
    if (a->unumf_open_err) return a->unumf_open_err(u, ulen, locale, NULL, ec);
    *ec = 1;   /* U_ILLEGAL_ARGUMENT_ERROR — 호출자가 폴백으로 간다 */
    return NULL;
}

/* ICU 로 해석된 로케일 태그. 언어가 같으면 요청한 태그를 그대로 돌려준다
   (ECMA-402/V8 도 'de-DE' 를 'de' 로 깎지 않는다). */
static void resolve_number_locale(const char* req_tag, const char* icu_loc, char* out, size_t cap) {
    const SCIcuApi* a = &g_icu;
    sc_strlcpy(out, req_tag, cap);
    if (!a->unum_open || !a->unum_getLocaleByType || !a->unum_close) return;

    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUNumberFormat* nf = a->unum_open(SC_UNUM_DECIMAL, NULL, 0, icu_loc, NULL, &ec);
    if (SC_U_FAILURE(ec) || !nf) return;
    ec = SC_U_ZERO_ERROR;
    const char* valid = a->unum_getLocaleByType(nf, SC_ULOC_VALID_LOCALE, &ec);
    char vtag[96];
    vtag[0] = 0;
    if (!SC_U_FAILURE(ec) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
    a->unum_close(nf);

    if (!vtag[0]) return;
    char lreq[16], lval[16];
    tag_language(req_tag, lreq, sizeof(lreq));
    tag_language(vtag, lval, sizeof(lval));
    if (strcmp(lreq, lval) != 0)
        sc_strlcpy(out, vtag, cap);           /* 다른 로케일로 떨어졌다 - 사실대로 */
    /* nu(숫자 체계)는 ICU 가 실제로 먹는다 - 남긴다. 나머지 키는 뗀다. */
    filter_unicode_ext(out, cap, "nu");
}

static void resolve_numbering_system(const char* icu_loc, char* out, size_t cap) {
    const SCIcuApi* a = &g_icu;
    sc_strlcpy(out, "latn", cap);
    if (!a->unumsys_open || !a->unumsys_getName || !a->unumsys_close) return;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUNumberingSystem* ns = a->unumsys_open(icu_loc, &ec);
    if (SC_U_FAILURE(ec) || !ns) return;
    const char* name = a->unumsys_getName(ns);
    if (name && *name) sc_strlcpy(out, name, cap);
    a->unumsys_close(ns);
}

/* ======================================================================
 *  폴백 포매팅 (ICU 없음)
 * ====================================================================== */

typedef struct { const char* lang; const char* grp; const char* dec; } SCSepRow;
static const SCSepRow SEP_TABLE[] = {
    {"de", ".", ","}, {"es", ".", ","}, {"it", ".", ","}, {"nl", ".", ","},
    {"pt", ".", ","}, {"id", ".", ","}, {"tr", ".", ","}, {"da", ".", ","},
    {"ru", "\xc2\xa0", ","}, {"pl", "\xc2\xa0", ","}, {"sv", "\xc2\xa0", ","},
    {"fr", "\xe2\x80\xaf", ","},
    {NULL, NULL, NULL}
};

static void fallback_seps(const char* tag, const char** grp, const char** dec) {
    char lang[16];
    tag_language(tag, lang, sizeof(lang));
    *grp = ","; *dec = ".";
    for (int i = 0; SEP_TABLE[i].lang; i++) {
        if (strcmp(SEP_TABLE[i].lang, lang) == 0) { *grp = SEP_TABLE[i].grp; *dec = SEP_TABLE[i].dec; return; }
    }
}

typedef struct { const char* code; const char* sym; int digits; } SCCurRow;
static const SCCurRow CUR_TABLE[] = {
    {"KRW", "\xe2\x82\xa9", 0}, {"JPY", "\xc2\xa5", 0}, {"USD", "$", 2},
    {"EUR", "\xe2\x82\xac", 2}, {"GBP", "\xc2\xa3", 2}, {"CNY", "CN\xc2\xa5", 2},
    {NULL, NULL, 0}
};

static const SCCurRow* fallback_currency(const char* code) {
    for (int i = 0; CUR_TABLE[i].code; i++)
        if (strcmp(CUR_TABLE[i].code, code) == 0) return &CUR_TABLE[i];
    return NULL;
}

/* ---- 폴백 조각 모으기 -------------------------------------------------
   주의: 폴백은 <우리가 글자를 짓는다>. 그러니 formatToParts 를 「완성된 문자열을 다시
     쪼개서」 흉내 낼 이유가 없다 — 지으면서 그대로 적어 두면 정의상 정확하다.
     (ICU 경로는 반대로 ICU 가 알려 주는 필드 위치를 쓴다.) */

typedef struct SCFbPart {
    const char* type;
    char text[160];
} SCFbPart;

typedef struct SCFbSink {
    char*      out;
    size_t     cap;
    SCFbPart*  parts;
    int        n;
    int        maxn;
} SCFbSink;

static void fb_sink_init(SCFbSink* s, char* out, size_t cap, SCFbPart* parts, int maxn) {
    s->out = out;
    s->cap = cap;
    s->parts = parts;
    s->n = 0;
    s->maxn = maxn;
    if (cap) out[0] = 0;
}

/* 조각 하나를 붙인다. 이어지는 literal 은 하나로 합친다(Node 가 그렇게 낸다). */
static void fb_emit(SCFbSink* s, const char* type, const char* text) {
    if (!text || !*text) return;
    sc_cat(s->out, s->cap, text);
    if (!s->parts) return;
    if (s->n > 0 && strcmp(s->parts[s->n - 1].type, type) == 0 && strcmp(type, "literal") == 0) {
        sc_cat(s->parts[s->n - 1].text, sizeof(s->parts[0].text), text);
        return;
    }
    if (s->n >= s->maxn) return;
    s->parts[s->n].type = type;
    sc_strlcpy(s->parts[s->n].text, text, sizeof(s->parts[0].text));
    s->n++;
}

static void fb_emit_ch(SCFbSink* s, const char* type, char c) {
    char t[2];
    t[0] = c;
    t[1] = 0;
    fb_emit(s, type, t);
}

/* 폴백 포맷. out 은 충분히 크다고 가정(512+). parts 가 있으면 조각도 함께 적는다. */
static void fallback_format_ex(const SCNumFmt* f, double v, char* out, size_t cap,
                               SCFbPart* parts, int maxn, int* nparts) {
    SCFbSink sink;
    fb_sink_init(&sink, out, cap, parts, maxn);
    if (nparts) *nparts = 0;

    const char *grp, *dec;
    fallback_seps(f->locale, &grp, &dec);

    int is_nan = isnan(v);
    int is_inf = isinf(v);
    if (is_nan) {
        fb_emit(&sink, "nan", "NaN");
        if (nparts) *nparts = sink.n;
        return;
    }

    const SCCurRow* cur = (f->style == STY_CURRENCY) ? fallback_currency(f->currency) : NULL;

    int minf = f->min_frac, maxf = f->max_frac;
    if (!f->has_frac_opt) {
        if (f->style == STY_PERCENT)       { minf = 0; maxf = 0; }
        else if (f->style == STY_CURRENCY) { minf = maxf = cur ? cur->digits : 2; }
        else                               { minf = 0; maxf = 3; }
    }
    if (f->style == STY_PERCENT) v *= 100.0;

    int neg = 0;
    char ip[400], fp[128];
    int  ii = 0, fi = 0;
    ip[0] = 0;
    fp[0] = 0;
    if (is_inf) {
        neg = (v < 0);
    } else {
        char d[SC_DEC_MAX + 8];
        int nd = 0, e10 = 0;
        dec_from_double(v, &neg, d, &nd, &e10);

        if (f->has_sig_opt) {
            dec_round(d, &nd, &e10, f->max_sig);
        } else {
            int keep = e10 + maxf;
            dec_round(d, &nd, &e10, keep);
        }

        /* 정수부/소수부로 편다 */
        if (e10 <= 0) {
            ip[ii++] = '0';
            for (int k = 0; k < -e10 && fi < 120; k++) fp[fi++] = '0';
            for (int k = 0; k < nd && fi < 120; k++) fp[fi++] = d[k];
        } else if (e10 >= nd) {
            for (int k = 0; k < nd && ii < 380; k++) ip[ii++] = d[k];
            for (int k = nd; k < e10 && ii < 380; k++) ip[ii++] = '0';
        } else {
            for (int k = 0; k < e10 && ii < 380; k++) ip[ii++] = d[k];
            for (int k = e10; k < nd && fi < 120; k++) fp[fi++] = d[k];
        }
        ip[ii] = 0; fp[fi] = 0;
        if (ii == 1 && ip[0] == '0' && fi == 0) neg = neg && (v != 0.0);

        /* 유효숫자 모드의 최소 자릿수 채우기 */
        if (f->has_sig_opt) {
            int have = 0;
            for (int k = 0; k < ii; k++) if (!(have == 0 && ip[k] == '0')) have++;
            for (int k = 0; k < fi; k++) have++;
            while (have < f->min_sig && fi < 120) { fp[fi++] = '0'; have++; }
            fp[fi] = 0;
        } else {
            while (fi > minf && fi > 0 && fp[fi - 1] == '0') fp[--fi] = 0;
            while (fi < minf && fi < 120) { fp[fi++] = '0'; fp[fi] = 0; }
        }

        /* 최소 정수 자릿수 */
        while (ii < f->min_int && ii < 380) {
            memmove(ip + 1, ip, (size_t)ii + 1);
            ip[0] = '0';
            ii++;
        }
    }

    /* 부호 */
    const char* sign = "";
    if (f->sign_display == SGN_NEVER) sign = "";
    else if (neg) sign = "-";
    else if (f->sign_display == SGN_ALWAYS) sign = "+";
    else if (f->sign_display == SGN_EXCEPT_ZERO && v != 0.0) sign = "+";
    if (sign[0]) fb_emit(&sink, sign[0] == '-' ? "minusSign" : "plusSign", sign);

    if (f->style == STY_CURRENCY) {
        if (f->currency_display == CD_CODE || !cur) {
            fb_emit(&sink, "currency", f->currency);
            fb_emit(&sink, "literal", "\xc2\xa0");
        } else {
            fb_emit(&sink, "currency", cur->sym);
        }
    }

    if (is_inf) {
        fb_emit(&sink, "infinity", "\xe2\x88\x9e");     /* U+221E */
    } else {
        char t[400];
        if (f->grouping == GRP_OFF || ii <= 3) {
            /* 자리가 4개 미만이면 묶지 않는다(ko/en 관례). min2 도 같은 결과다. */
            memcpy(t, ip, (size_t)ii);
            t[ii] = 0;
            fb_emit(&sink, "integer", t);
        } else {
            int first = ii % 3;
            if (first == 0) first = 3;
            int ti = 0;
            for (int k = 0; k < ii; k++) {
                if (k == first || (k > first && (k - first) % 3 == 0)) {
                    t[ti] = 0;
                    fb_emit(&sink, "integer", t);
                    ti = 0;
                    fb_emit(&sink, "group", grp);
                }
                if (ti < 8) t[ti++] = ip[k];
            }
            t[ti] = 0;
            fb_emit(&sink, "integer", t);
        }
        if (fi > 0) {
            fb_emit(&sink, "decimal", dec);
            memcpy(t, fp, (size_t)fi);
            t[fi] = 0;
            fb_emit(&sink, "fraction", t);
        }
    }

    if (f->style == STY_PERCENT) fb_emit(&sink, "percentSign", "%");
    if (nparts) *nparts = sink.n;
}

static void fallback_format(const SCNumFmt* f, double v, char* out, size_t cap) {
    fallback_format_ex(f, v, out, cap, NULL, 0, NULL);
}

/* ======================================================================
 *  Collator 상태
 * ====================================================================== */

enum { SENS_BASE = 0, SENS_ACCENT, SENS_CASE, SENS_VARIANT };

typedef struct SCColl {
    SCUCollator* coll;
    char locale[128];
    char collation[24];  /* resolvedOptions().collation */
    int  usage;          /* 0 sort 1 search */
    int  sensitivity;
    int  has_sens_opt;
    int  numeric;
    int  case_first;     /* 0 false 1 upper 2 lower */
    int  has_numeric_opt;
    int  has_case_opt;
    int  ignore_punct;
    int  has_punct_opt;
    int  use_icu;
    int  owns;           /* 0 = 캐시에서 빌려 왔다 */
} SCColl;

static uint32_t fold_cp(uint32_t cp, int fold) {
    if (!fold) return cp;
    if (cp < 128) return (uint32_t)tolower((int)cp);
    if (cp < 0x10000) return (uint32_t)towlower((wint_t)cp);
    return cp;
}

/* 코드포인트 비교. numeric 이면 연속된 숫자를 수로 본다. */
static int fallback_compare(const SCColl* c, const char* a, size_t alen, const char* b, size_t blen) {
    int fold = (c->sensitivity == SENS_BASE || c->sensitivity == SENS_ACCENT);
    size_t i = 0, j = 0;
    while (i < alen && j < blen) {
        size_t si = i, sj = j;
        uint32_t ca = u8_next(a, alen, &i);
        uint32_t cb = u8_next(b, blen, &j);

        if (c->numeric && ca >= '0' && ca <= '9' && cb >= '0' && cb <= '9') {
            /* 연속 숫자열을 통째로 비교한다 - item2 < item10 */
            size_t ea = si, eb = sj;
            while (ea < alen && a[ea] >= '0' && a[ea] <= '9') ea++;
            while (eb < blen && b[eb] >= '0' && b[eb] <= '9') eb++;
            size_t pa = si, pb = sj;
            while (pa < ea - 1 && a[pa] == '0') pa++;
            while (pb < eb - 1 && b[pb] == '0') pb++;
            size_t la = ea - pa, lb = eb - pb;
            if (la != lb) return la < lb ? -1 : 1;
            int r = memcmp(a + pa, b + pb, la);
            if (r) return r < 0 ? -1 : 1;
            i = ea; j = eb;
            continue;
        }

        uint32_t fa = fold_cp(ca, fold), fb = fold_cp(cb, fold);
        if (fa != fb) return fa < fb ? -1 : 1;
        if (!fold && ca != cb) return ca < cb ? -1 : 1;
    }
    if (i < alen) return 1;
    if (j < blen) return -1;
    if (fold) {
        /* 접은 결과가 같으면 원문 바이트로 가른다(안정적인 전순서를 만들기 위해) */
        if (c->sensitivity == SENS_BASE || c->sensitivity == SENS_ACCENT) return 0;
    }
    return 0;
}

/* ======================================================================
 *  QuickJS 바인딩
 * ====================================================================== */

static JSClassDef nf_class_def;
static JSClassDef coll_class_def;
static JSClassDef locale_class_def;   /* Intl.Locale - read_locale_list 가 먼저 쓴다 */

static void nf_finalizer(JSRuntime* rt, JSValue val) {
    SCNumFmt* f = (SCNumFmt*)JS_GetOpaque(val, CLASS_ID(rt, nf));
    if (!f) return;
    /* 주의: ICU 객체는 이 JS 객체가 소유한다 - 여기서만 닫는다. */
    if (f->res && g_icu.unumf_closeResult) g_icu.unumf_closeResult(f->res);
    if (f->fmt && g_icu.unumf_close) g_icu.unumf_close(f->fmt);
    free(f);
}

static void coll_finalizer(JSRuntime* rt, JSValue val) {
    SCColl* c = (SCColl*)JS_GetOpaque(val, CLASS_ID(rt, coll));
    if (!c) return;
    if (c->coll && g_icu.ucol_close) g_icu.ucol_close(c->coll);
    free(c);
}

static JSClassDef nf_class_def   = { "Intl.NumberFormat", nf_finalizer, NULL, NULL, NULL };
static JSClassDef coll_class_def = { "Intl.Collator",     coll_finalizer, NULL, NULL, NULL };

/* ---- 옵션 읽기 도우미 ---- */

/* 문자열 옵션. 없으면 def 를 돌려준다. 돌려준 포인터는 buf 안이다. */
static int opt_str(JSContext* ctx, JSValueConst opts, const char* name, char* buf, size_t cap, const char* def) {
    sc_strlcpy(buf, def ? def : "", cap);
    if (JS_IsUndefined(opts) || !JS_IsObject(opts)) return 0;
    JSValue v = JS_GetPropertyStr(ctx, opts, name);
    if (JS_IsException(v)) return -1;
    if (JS_IsUndefined(v)) { JS_FreeValue(ctx, v); return 0; }
    const char* s = JS_ToCString(ctx, v);
    JS_FreeValue(ctx, v);
    if (!s) return -1;
    sc_strlcpy(buf, s, cap);
    JS_FreeCString(ctx, s);
    return 1;
}

static int opt_int(JSContext* ctx, JSValueConst opts, const char* name, int* out, int def) {
    *out = def;
    if (JS_IsUndefined(opts) || !JS_IsObject(opts)) return 0;
    JSValue v = JS_GetPropertyStr(ctx, opts, name);
    if (JS_IsException(v)) return -1;
    if (JS_IsUndefined(v)) { JS_FreeValue(ctx, v); return 0; }
    int32_t n = 0;
    int rc = JS_ToInt32(ctx, &n, v);
    JS_FreeValue(ctx, v);
    if (rc) return -1;
    *out = (int)n;
    return 1;
}

/* Intl.Locale 인스턴스면 그 태그를 꺼낸다. 아니면 0. */
typedef struct SCLocaleObj { char tag[192]; } SCLocaleObj;

static int locale_obj_tag(JSContext* ctx, JSValueConst v, char* out, size_t cap) {
    (void)ctx;
    if (!JS_IsObject(v)) return 0;
    SCLocaleObj* lo = (SCLocaleObj*)JS_GetOpaque(v, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!lo) return 0;
    sc_strlcpy(out, lo->tag, cap);
    return 1;
}

/* locales 인자 -> 태그 목록. 실패 시 -1(예외 설정됨). */
static int read_locale_list(JSContext* ctx, JSValueConst arg, char (*out)[96], int maxn, int* count) {
    *count = 0;
    if (JS_IsUndefined(arg) || JS_IsNull(arg)) return 0;

    /* 주의: Intl.Locale 객체는 <배열처럼> 훑으면 안 된다 — length 가 없어 0개로 읽히고,
         그 순간 요청한 로케일이 조용히 기본값으로 바뀐다. */
    char ltag[192];
    if (locale_obj_tag(ctx, arg, ltag, sizeof(ltag))) {
        if (!canonicalize_tag(ltag, out[0], sizeof(out[0]))) {
            JS_ThrowRangeError(ctx, "Intl: invalid language tag: %s", ltag);
            return -1;
        }
        *count = 1;
        return 0;
    }

    if (JS_IsString(arg)) {
        const char* s = JS_ToCString(ctx, arg);
        if (!s) return -1;
        int ok = canonicalize_tag(s, out[0], sizeof(out[0]));
        if (!ok) { JS_ThrowRangeError(ctx, "Intl: invalid language tag: %s", s); JS_FreeCString(ctx, s); return -1; }
        JS_FreeCString(ctx, s);
        *count = 1;
        return 0;
    }
    if (!JS_IsObject(arg)) {
        JS_ThrowTypeError(ctx, "Intl: locales must be a string or an array");
        return -1;
    }
    int64_t len = 0;
    if (JS_GetLength(ctx, arg, &len)) return -1;
    for (int64_t i = 0; i < len && *count < maxn; i++) {
        JSValue e = JS_GetPropertyUint32(ctx, arg, (uint32_t)i);
        if (JS_IsException(e)) return -1;
        if (JS_IsUndefined(e) || JS_IsNull(e)) { JS_FreeValue(ctx, e); continue; }
        if (locale_obj_tag(ctx, e, ltag, sizeof(ltag))) {
            JS_FreeValue(ctx, e);
            if (!canonicalize_tag(ltag, out[*count], sizeof(out[0]))) {
                JS_ThrowRangeError(ctx, "Intl: invalid language tag: %s", ltag);
                return -1;
            }
            (*count)++;
            continue;
        }
        const char* s = JS_ToCString(ctx, e);
        JS_FreeValue(ctx, e);
        if (!s) return -1;
        int ok = canonicalize_tag(s, out[*count], sizeof(out[0]));
        if (!ok) { JS_ThrowRangeError(ctx, "Intl: invalid language tag: %s", s); JS_FreeCString(ctx, s); return -1; }
        JS_FreeCString(ctx, s);
        (*count)++;
    }
    return 0;
}

/* ======================================================================
 *  formatToParts 공통 — 필드 지도
 *
 *  주의: ICU 가 알려 주는 필드 구간은 <겹친다>. integer 필드는 묶음 구분자까지
 *    통째로 덮고 그 안에 group 필드가 또 있다. 그래서 글자마다 「누가 주인인가」를
 *    적되 <넓은 구간부터> 칠해 좁은 것이 이기게 한다. 그러면 같은 주인이 이어지는
 *    구간이 곧 하나의 part 이고, 아무도 주장하지 않는 자리가 literal 이다.
 *
 *  주의: 인덱스는 전부 UTF-16 코드 단위다 — ICU 가 그렇게 주고, 자바스크립트 문자열의
 *    인덱스도 그것이다. UTF-8 로 재면 한글·이모지에서 어긋난다.
 * ====================================================================== */

typedef struct SCFieldSpan {
    int32_t begin;
    int32_t end;
    int     type;
} SCFieldSpan;

typedef struct SCPartsMap {
    const SCUChar* text;
    int32_t        len;
    int16_t*       owner;     /* -1 = literal */
    int8_t*        src;       /* 0 shared / 1 startRange / 2 endRange */
    SCFieldSpan*   spans;
    int            nspans;
    int            capspans;
    int            ok;
} SCPartsMap;

static const char* const SC_SRC_NAME[3] = { "shared", "startRange", "endRange" };

static int pm_init(SCPartsMap* m, const SCUChar* text, int32_t len) {
    memset(m, 0, sizeof(*m));
    m->text = text;
    m->len = len;
    size_t n = (size_t)(len > 0 ? len : 1);
    m->owner = (int16_t*)malloc(n * sizeof(int16_t));
    m->src = (int8_t*)malloc(n);
    if (!m->owner || !m->src) {
        free(m->owner);
        free(m->src);
        m->owner = NULL;
        m->src = NULL;
        return 0;
    }
    for (int32_t i = 0; i < len; i++) { m->owner[i] = -1; m->src[i] = 0; }
    m->ok = 1;
    return 1;
}

static void pm_free(SCPartsMap* m) {
    free(m->owner);
    free(m->src);
    free(m->spans);
    memset(m, 0, sizeof(*m));
}

static void pm_add(SCPartsMap* m, int32_t b, int32_t e, int type) {
    if (!m->ok || b < 0 || e > m->len || e <= b) return;
    if (m->nspans == m->capspans) {
        int cap = m->capspans ? m->capspans * 2 : 32;
        SCFieldSpan* p = (SCFieldSpan*)realloc(m->spans, (size_t)cap * sizeof(SCFieldSpan));
        if (!p) { m->ok = 0; return; }
        m->spans = p;
        m->capspans = cap;
    }
    m->spans[m->nspans].begin = b;
    m->spans[m->nspans].end = e;
    m->spans[m->nspans].type = type;
    m->nspans++;
}

static void pm_set_src(SCPartsMap* m, int32_t b, int32_t e, int s) {
    if (!m->ok || b < 0 || e > m->len) return;
    for (int32_t k = b; k < e; k++) m->src[k] = (int8_t)s;
}

/* 넓은 구간부터 칠한다. 필드 수가 수십 개라 삽입 정렬로 충분하다. */
static void pm_paint(SCPartsMap* m) {
    if (!m->ok) return;
    for (int i = 1; i < m->nspans; i++) {
        SCFieldSpan t = m->spans[i];
        int w = t.end - t.begin;
        int j = i - 1;
        while (j >= 0 && (m->spans[j].end - m->spans[j].begin) < w) {
            m->spans[j + 1] = m->spans[j];
            j--;
        }
        m->spans[j + 1] = t;
    }
    for (int i = 0; i < m->nspans; i++) {
        for (int32_t k = m->spans[i].begin; k < m->spans[i].end; k++)
            m->owner[k] = (int16_t)m->spans[i].type;
    }
}

typedef const char* (*SCPartNamer)(int type, const SCUChar* text, int32_t b, int32_t e);

/* 지도를 읽어 parts 배열을 만든다. extra_key 는 기본적으로 <필드 자리에만> 붙는다
   (RelativeTimeFormat 의 unit 은 literal 에 붙지 않는다).
   주의: extra_all 이면 literal 에도 붙인다 — DurationFormat 은 숫자 안의 literal(«1 yr» 의
     공백)까지 unit 을 달고, 목록을 잇는 literal(«, »)에만 달지 않는다(사양·Node 실측). */
static JSValue pm_build(JSContext* ctx, SCPartsMap* m, SCPartNamer namer, int with_source,
                        const char* extra_key, const char* extra_val, int extra_all) {
    JSValue arr = JS_NewArray(ctx);
    if (JS_IsException(arr)) return arr;
    uint32_t n = 0;
    int32_t i = 0;
    while (i < m->len) {
        int32_t j = i + 1;
        while (j < m->len && m->owner[j] == m->owner[i] && (!with_source || m->src[j] == m->src[i])) j++;
        JSValue o = JS_NewObject(ctx);
        const char* t = (m->owner[i] < 0) ? "literal" : namer(m->owner[i], m->text, i, j);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, t));
        JS_SetPropertyStr(ctx, o, "value", js_str_u16(ctx, m->text + i, j - i));
        if (with_source) JS_SetPropertyStr(ctx, o, "source", JS_NewString(ctx, SC_SRC_NAME[m->src[i]]));
        if (extra_key && (extra_all || m->owner[i] >= 0))
            JS_SetPropertyStr(ctx, o, extra_key, JS_NewString(ctx, extra_val));
        JS_SetPropertyUint32(ctx, arr, n++, o);
        i = j;
    }
    return arr;
}

/* 폴백 조각 목록 -> parts 배열. */
static JSValue fb_parts_to_array(JSContext* ctx, const SCFbPart* parts, int n,
                                 const char* extra_key, const char* extra_val, int extra_all) {
    JSValue arr = JS_NewArray(ctx);
    if (JS_IsException(arr)) return arr;
    for (int i = 0; i < n; i++) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, parts[i].type));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, parts[i].text));
        if (extra_key && (extra_all || strcmp(parts[i].type, "literal") != 0))
            JS_SetPropertyStr(ctx, o, extra_key, JS_NewString(ctx, extra_val));
        JS_SetPropertyUint32(ctx, arr, (uint32_t)i, o);
    }
    return arr;
}

/* ---- NumberFormat ---- */

static int nf_apply_options(JSContext* ctx, SCNumFmt* f, JSValueConst opts) {
    char buf[64];

    if (opt_str(ctx, opts, "style", buf, sizeof(buf), "decimal") < 0) return -1;
    if (strcmp(buf, "decimal") == 0)       f->style = STY_DECIMAL;
    else if (strcmp(buf, "percent") == 0)  f->style = STY_PERCENT;
    else if (strcmp(buf, "currency") == 0) f->style = STY_CURRENCY;
    else if (strcmp(buf, "unit") == 0)     f->style = STY_UNIT;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid style: %s", buf); return -1; }

    if (opt_str(ctx, opts, "currency", buf, sizeof(buf), "") < 0) return -1;
    for (int i = 0; buf[i]; i++) buf[i] = (char)toupper((unsigned char)buf[i]);
    sc_strlcpy(f->currency, buf, sizeof(f->currency));
    if (f->style == STY_CURRENCY && strlen(f->currency) != 3) {
        JS_ThrowTypeError(ctx, "Intl.NumberFormat: currency code is required with style 'currency'");
        return -1;
    }

    if (opt_str(ctx, opts, "currencyDisplay", buf, sizeof(buf), "symbol") < 0) return -1;
    if (strcmp(buf, "symbol") == 0)            f->currency_display = CD_SYMBOL;
    else if (strcmp(buf, "narrowSymbol") == 0) f->currency_display = CD_NARROW;
    else if (strcmp(buf, "code") == 0)         f->currency_display = CD_CODE;
    else if (strcmp(buf, "name") == 0)         f->currency_display = CD_NAME;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid currencyDisplay: %s", buf); return -1; }

    if (opt_str(ctx, opts, "unit", f->unit, sizeof(f->unit), "") < 0) return -1;
    if (f->style == STY_UNIT) {
        if (!f->unit[0]) {
            JS_ThrowTypeError(ctx, "Intl.NumberFormat: unit is required with style 'unit'");
            return -1;
        }
        /* ECMA-402 가 허용하는 단위는 고정 목록이다 - 모르는 이름은 RangeError.
           주의: 조용히 무시하면 숫자만 나와 「단위가 안 붙었다」를 한참 뒤지게 된다. */
        const char* per = strstr(f->unit, "-per-");
        int known;
        if (per) {
            char num[64];
            size_t nlen = (size_t)(per - f->unit);
            if (nlen >= sizeof(num)) nlen = sizeof(num) - 1;
            memcpy(num, f->unit, nlen); num[nlen] = 0;
            known = (unit_to_icu(num) != NULL) && (unit_to_icu(per + 5) != NULL);
        } else {
            known = (unit_to_icu(f->unit) != NULL);
        }
        if (!known) {
            JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid unit: %s", f->unit);
            return -1;
        }
    }
    if (opt_str(ctx, opts, "unitDisplay", buf, sizeof(buf), "short") < 0) return -1;
    if (strcmp(buf, "short") == 0)       f->unit_display = 0;
    else if (strcmp(buf, "narrow") == 0) f->unit_display = 1;
    else if (strcmp(buf, "long") == 0)   f->unit_display = 2;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid unitDisplay: %s", buf); return -1; }

    if (opt_str(ctx, opts, "notation", buf, sizeof(buf), "standard") < 0) return -1;
    if (strcmp(buf, "standard") == 0)         f->notation = NOT_STANDARD;
    else if (strcmp(buf, "compact") == 0)     f->notation = NOT_COMPACT;
    else if (strcmp(buf, "scientific") == 0)  f->notation = NOT_SCIENTIFIC;
    else if (strcmp(buf, "engineering") == 0) f->notation = NOT_ENGINEERING;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid notation: %s", buf); return -1; }

    if (opt_str(ctx, opts, "compactDisplay", buf, sizeof(buf), "short") < 0) return -1;
    f->compact_long = (strcmp(buf, "long") == 0);

    /* useGrouping 은 불리언도 문자열도 온다 */
    f->grouping = GRP_AUTO;
    if (JS_IsObject(opts)) {
        JSValue g = JS_GetPropertyStr(ctx, opts, "useGrouping");
        if (JS_IsException(g)) return -1;
        if (!JS_IsUndefined(g)) {
            if (JS_IsBool(g)) {
                f->grouping = JS_ToBool(ctx, g) ? GRP_AUTO : GRP_OFF;
            } else {
                const char* s = JS_ToCString(ctx, g);
                if (s) {
                    if (strcmp(s, "always") == 0)     f->grouping = GRP_ALWAYS;
                    else if (strcmp(s, "min2") == 0)  f->grouping = GRP_MIN2;
                    else if (strcmp(s, "auto") == 0)  f->grouping = GRP_AUTO;
                    else if (strcmp(s, "false") == 0) f->grouping = GRP_OFF;
                    else f->grouping = GRP_AUTO;
                    JS_FreeCString(ctx, s);
                }
            }
        }
        JS_FreeValue(ctx, g);
    }

    if (opt_str(ctx, opts, "signDisplay", buf, sizeof(buf), "auto") < 0) return -1;
    if (strcmp(buf, "auto") == 0)             f->sign_display = SGN_AUTO;
    else if (strcmp(buf, "always") == 0)      f->sign_display = SGN_ALWAYS;
    else if (strcmp(buf, "never") == 0)       f->sign_display = SGN_NEVER;
    else if (strcmp(buf, "exceptZero") == 0)  f->sign_display = SGN_EXCEPT_ZERO;
    else if (strcmp(buf, "negative") == 0)    f->sign_display = SGN_NEGATIVE;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid signDisplay: %s", buf); return -1; }

    if (opt_str(ctx, opts, "roundingMode", buf, sizeof(buf), "halfExpand") < 0) return -1;
    f->rounding_mode = SC_RM_HALF_EXPAND;
    for (int i = 0; i < (int)(sizeof(RM_NAME) / sizeof(RM_NAME[0])); i++)
        if (strcmp(RM_NAME[i], buf) == 0) { f->rounding_mode = i; break; }

    if (opt_str(ctx, opts, "currencySign", buf, sizeof(buf), "standard") < 0) return -1;
    if (strcmp(buf, "standard") == 0)        f->currency_sign = 0;
    else if (strcmp(buf, "accounting") == 0) f->currency_sign = 1;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid currencySign: %s", buf); return -1; }

    if (opt_str(ctx, opts, "trailingZeroDisplay", buf, sizeof(buf), "auto") < 0) return -1;
    if (strcmp(buf, "auto") == 0)                 f->trailing_zero_strip = 0;
    else if (strcmp(buf, "stripIfInteger") == 0)  f->trailing_zero_strip = 1;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid trailingZeroDisplay: %s", buf); return -1; }

    if (opt_str(ctx, opts, "roundingPriority", buf, sizeof(buf), "auto") < 0) return -1;
    if (strcmp(buf, "auto") == 0)               f->rounding_priority = 0;
    else if (strcmp(buf, "morePrecision") == 0) f->rounding_priority = 1;
    else if (strcmp(buf, "lessPrecision") == 0) f->rounding_priority = 2;
    else { JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid roundingPriority: %s", buf); return -1; }

    /* 주의: roundingIncrement 는 정해진 15개 값만 허용된다(ECMA-402). 아무 수나 받으면
         ICU 가 스켈레톤을 거부해 이 포매터만 조용히 폴백으로 떨어진다. */
    {
        static const int INC_OK[] = { 1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500,
                                      1000, 2000, 2500, 5000 };
        int inc = 1;
        if (opt_int(ctx, opts, "roundingIncrement", &inc, 1) < 0) return -1;
        int ok = 0;
        for (int i = 0; i < (int)(sizeof(INC_OK) / sizeof(INC_OK[0])); i++)
            if (INC_OK[i] == inc) { ok = 1; break; }
        if (!ok) {
            JS_ThrowRangeError(ctx, "Intl.NumberFormat: invalid roundingIncrement: %d", inc);
            return -1;
        }
        f->rounding_increment = inc;
    }

    int v;
    if (opt_int(ctx, opts, "minimumIntegerDigits", &v, 1) < 0) return -1;
    if (v < 1 || v > 21) { JS_ThrowRangeError(ctx, "minimumIntegerDigits는 1~21 이어야 합니다"); return -1; }
    f->min_int = v;

    int has_minf = opt_int(ctx, opts, "minimumFractionDigits", &f->min_frac, -1);
    if (has_minf < 0) return -1;
    int has_maxf = opt_int(ctx, opts, "maximumFractionDigits", &f->max_frac, -1);
    if (has_maxf < 0) return -1;
    int has_mins = opt_int(ctx, opts, "minimumSignificantDigits", &f->min_sig, -1);
    if (has_mins < 0) return -1;
    int has_maxs = opt_int(ctx, opts, "maximumSignificantDigits", &f->max_sig, -1);
    if (has_maxs < 0) return -1;

    /* 주의: roundingPriority 가 auto 가 아니면 <양쪽 다> 쓴다 — 한쪽만 주었어도 나머지는
         기본값으로 채운다(ECMA-402 SetNumberFormatDigitOptions). auto 면 유효숫자가 이긴다. */
    f->has_sig_opt = (has_mins > 0 || has_maxs > 0) || (f->rounding_priority != 0);
    int want_frac = (has_minf > 0 || has_maxf > 0) || (f->rounding_priority != 0);
    if (f->has_sig_opt) {
        if (f->min_sig < 0) f->min_sig = 1;
        if (f->max_sig < 0) f->max_sig = 21;
        if (f->min_sig < 1 || f->max_sig > 21 || f->min_sig > f->max_sig) {
            JS_ThrowRangeError(ctx, "significant digits 옵션이 1~21 범위를 벗어났습니다");
            return -1;
        }
        f->has_frac_opt = 0;
    }
    if (!f->has_sig_opt || f->rounding_priority != 0) {
        f->has_frac_opt = want_frac;
        if (has_minf > 0 || has_maxf > 0) {
            if (f->min_frac < 0) f->min_frac = 0;
            if (f->max_frac < 0) f->max_frac = (f->min_frac > 3) ? f->min_frac : 3;
            if (f->min_frac < 0 || f->max_frac > 100 || f->min_frac > f->max_frac) {
                JS_ThrowRangeError(ctx, "fraction digits 옵션이 0~100 범위를 벗어났습니다");
                return -1;
            }
        } else {
            /* 자릿수를 안 주면 ECMA-402 의 스타일별 기본값이다. 실제 포맷은 ICU 가
               정하지만(스켈레톤에 정밀도 토큰을 안 넣는다) resolvedOptions 가
               사실대로 답해야 하고, 폴백이 이 값을 그대로 쓴다. */
            if (f->style == STY_PERCENT) {
                f->min_frac = 0;
                f->max_frac = 0;
            } else if (f->style == STY_CURRENCY) {
                const SCCurRow* cr = fallback_currency(f->currency);
                f->min_frac = f->max_frac = cr ? cr->digits : 2;
            } else {
                f->min_frac = 0;
                f->max_frac = 3;
            }
        }
    }

    /* 주의: roundingIncrement 는 <분수 자릿수 모드>에서만, 그것도 min == max 일 때만 뜻이 있다
         (ECMA-402). 지금은 그냥 무시하는 대신 또렷하게 거절한다 — 조용히 무시하면
         「증분이 안 먹었다」를 한참 뒤지게 된다. */
    if (f->rounding_increment > 1) {
        if (f->has_sig_opt) {
            JS_ThrowTypeError(ctx, "Intl.NumberFormat: roundingIncrement 는 significant digits 와 함께 쓸 수 없습니다");
            return -1;
        }
        if (f->min_frac != f->max_frac) {
            JS_ThrowRangeError(ctx, "Intl.NumberFormat: roundingIncrement 는 min/maximumFractionDigits 가 같아야 합니다");
            return -1;
        }
    }
    return 0;
}

/* SCNumFmt 를 옵션에 맞춰 연다. 실패해도 폴백으로 동작한다(예외 없음).
   cached != 0 이면 (로케일, 스켈레톤) 캐시에서 빌려 온다 — 호출자가 캐시 잠금을
   이미 잡고 있어야 하고, resolvedOptions 용 로케일/숫자체계 해석은 건너뛴다
   (그 두 가지가 unum_open/unumsys_open 을 또 부르므로 단축 경로에서는 낭비다). */
static void nf_open(SCNumFmt* f, const char* req_tag, int cached) {
    const SCIcuApi* a = icu();
    sc_strlcpy(f->locale, req_tag, sizeof(f->locale));
    sc_strlcpy(f->numbering, "latn", sizeof(f->numbering));
    f->use_icu = 0;
    f->owns = 1;

    if (!a->has_numfmt) {
        /* 폴백은 ko/en 만 제대로 안다 - 무엇이 일어났는지 locale 이 말하게 한다. */
        char lang[16];
        tag_language(req_tag, lang, sizeof(lang));
        sc_strlcpy(f->locale, (strcmp(lang, "ko") == 0) ? "ko" : lang[0] ? lang : "en", sizeof(f->locale));
        return;
    }
    if (!tag_to_icu_locale(req_tag, f->icu_locale, sizeof(f->icu_locale)))
        sc_strlcpy(f->icu_locale, req_tag, sizeof(f->icu_locale));

    char ckey[SC_CACHE_KEY];
    if (cached) {
        build_skeleton(f, 1, f->skeleton, sizeof(f->skeleton));
        snprintf(ckey, sizeof(ckey), "%s\n%s", f->icu_locale, f->skeleton);
        void *h1 = NULL, *h2 = NULL;
        if (cache_find(CK_NUMF, ckey, &h1, &h2)) {
            f->fmt = h1;
            f->res = h2;
            f->use_icu = 1;
            f->owns = 0;
            return;
        }
    }

    /* level 1(신형 토큰 포함) -> 실패하면 level 0 으로 물러선다. */
    for (int level = 1; level >= 0; level--) {
        build_skeleton(f, level, f->skeleton, sizeof(f->skeleton));
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUNumberFormatter* nf = unumf_open_any(f->skeleton, f->icu_locale, &ec);
        if (!SC_U_FAILURE(ec) && nf) {
            f->fmt = nf;
            break;
        }
        if (nf && a->unumf_close) a->unumf_close(nf);
    }
    if (!f->fmt) return;

    SCUErrorCode ec = SC_U_ZERO_ERROR;
    f->res = a->unumf_openResult(&ec);
    if (SC_U_FAILURE(ec) || !f->res) {
        a->unumf_close(f->fmt);
        f->fmt = NULL;
        return;
    }
    f->use_icu = 1;
    if (cached) {
        if (cache_put(CK_NUMF, ckey, f->fmt, f->res)) f->owns = 0;
        return;
    }
    resolve_number_locale(req_tag, f->icu_locale, f->locale, sizeof(f->locale));
    resolve_numbering_system(f->icu_locale, f->numbering, sizeof(f->numbering));
}

/* 소유한 ICU 객체만 닫는다(캐시에서 빌려 온 것은 건드리지 않는다). */
static void nf_release(SCNumFmt* f) {
    if (!f->owns) return;
    if (f->res && g_icu.unumf_closeResult) g_icu.unumf_closeResult(f->res);
    if (f->fmt && g_icu.unumf_close) g_icu.unumf_close(f->fmt);
    f->res = NULL;
    f->fmt = NULL;
}

/* ICU 에 값을 넣어 f->res 를 채운다. 실패하면 0. */
static int nf_icu_do(SCNumFmt* f, double v, const char* dec, int declen) {
    const SCIcuApi* a = &g_icu;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    if (dec) {
        if (!a->unumf_formatDecimal) return 0;
        a->unumf_formatDecimal(f->fmt, dec, declen, f->res, &ec);
    } else {
        a->unumf_formatDouble(f->fmt, v, f->res, &ec);
    }
    return SC_U_FAILURE(ec) ? 0 : 1;
}

/* f->res 의 문자열을 UTF-16 으로 꺼낸다(호출자가 free). */
static SCUChar* nf_result_u16(SCNumFmt* f, int32_t* outlen) {
    const SCIcuApi* a = &g_icu;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    int32_t cap = 256;
    SCUChar* buf = (SCUChar*)malloc((size_t)cap * sizeof(SCUChar));
    if (!buf) return NULL;
    int32_t need = a->unumf_resultToString(f->res, buf, cap, &ec);
    if (ec == 15 /* U_BUFFER_OVERFLOW_ERROR */ || need >= cap) {
        free(buf);
        ec = SC_U_ZERO_ERROR;
        cap = need + 2;
        buf = (SCUChar*)malloc((size_t)cap * sizeof(SCUChar));
        if (!buf) return NULL;
        need = a->unumf_resultToString(f->res, buf, cap, &ec);
    }
    if (SC_U_FAILURE(ec) || need < 0) { free(buf); return NULL; }
    *outlen = need;
    return buf;
}

/* ICU 로 포맷. 실패하면 0. */
static int nf_icu_format(SCNumFmt* f, double v, const char* dec, int declen, char* out, size_t cap) {
    const SCIcuApi* a = &g_icu;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    if (!nf_icu_do(f, v, dec, declen)) return 0;

    SCUChar stack[256];
    SCUChar* buf = stack;
    int32_t cap16 = 256;
    ec = SC_U_ZERO_ERROR;
    int32_t need = a->unumf_resultToString(f->res, buf, cap16, &ec);
    if (ec == 15 /* U_BUFFER_OVERFLOW_ERROR */ || need >= cap16) {
        buf = (SCUChar*)malloc(((size_t)need + 2) * sizeof(SCUChar));
        if (!buf) return 0;
        cap16 = need + 1;
        ec = SC_U_ZERO_ERROR;
        need = a->unumf_resultToString(f->res, buf, cap16, &ec);
    }
    int ok = 0;
    if (!SC_U_FAILURE(ec)) ok = u16_to_u8(buf, need, out, (int32_t)cap);
    if (buf != stack) free(buf);
    return ok;
}

/* BigInt 를 십진 문자열로. 실패하면 0. */
static int bigint_to_decimal(JSContext* ctx, JSValueConst v, char* out, size_t cap) {
    JSValue s = JS_ToString(ctx, v);
    if (JS_IsException(s)) return 0;
    const char* cs = JS_ToCString(ctx, s);
    JS_FreeValue(ctx, s);
    if (!cs) return 0;
    sc_strlcpy(out, cs, cap);
    size_t n = strlen(cs);
    JS_FreeCString(ctx, cs);
    return (n > 0 && n < cap) ? 1 : 0;
}

/* JS 값을 double(+BigInt 면 십진 문자열)로 바꾼다. 실패하면 -1(예외 설정됨).
   주의: 여기서 사용자 코드(valueOf)가 돌 수 있으므로 <캐시 잠금 밖>에서 먼저 끝낸다. */
static int nf_value_extract(JSContext* ctx, JSValueConst arg, double* v, char* dec, size_t deccap) {
    dec[0] = 0;
    *v = 0;
    if (JS_IsBigInt(arg) && bigint_to_decimal(ctx, arg, dec, deccap)) {
        *v = strtod(dec, NULL);
        return 0;
    }
    if (JS_IsUndefined(arg)) { *v = NAN; return 0; }
    if (JS_ToFloat64(ctx, v, arg)) return -1;
    return 0;
}

static void nf_format_prepared(SCNumFmt* f, double v, const char* dec, char* out, size_t cap) {
    out[0] = 0;
    if (dec && dec[0] && f->use_icu && nf_icu_format(f, 0.0, dec, (int)strlen(dec), out, cap))
        return;
    if ((!dec || !dec[0]) && f->use_icu && nf_icu_format(f, v, NULL, 0, out, cap))
        return;
    /* 폴백은 double 로 떨어진다 - 2^53 을 넘으면 자릿수가 어긋날 수 있다. */
    fallback_format(f, v, out, cap);
}

static JSValue nf_format_value(JSContext* ctx, SCNumFmt* f, JSValueConst arg) {
    char out[1280];
    char dec[256];
    double v = 0;
    if (nf_value_extract(ctx, arg, &v, dec, sizeof(dec))) return JS_EXCEPTION;
    nf_format_prepared(f, v, dec, out, sizeof(out));
    return JS_NewString(ctx, out);
}

static JSValue js_nf_format_bound(JSContext* ctx, JSValueConst this_val, int argc,
                                  JSValueConst* argv, int magic, JSValueConst* func_data) {
    (void)this_val; (void)magic;
    SCNumFmt* f = (SCNumFmt*)JS_GetOpaque2(ctx, func_data[0], CLASS_ID(JS_GetRuntime(ctx), nf));
    if (!f) return JS_EXCEPTION;
    return nf_format_value(ctx, f, argc > 0 ? argv[0] : JS_UNDEFINED);
}

/* ---- formatToParts ---- */

#define SC_NUMPART_NAN 100
#define SC_NUMPART_INF 101

static const char* nf_field_name(int f, const SCUChar* t, int32_t b, int32_t e) {
    switch (f) {
    case SC_UNUM_INTEGER:           return "integer";
    case SC_UNUM_FRACTION:          return "fraction";
    case SC_UNUM_DECIMAL_SEPARATOR: return "decimal";
    case SC_UNUM_EXPONENT_SYMBOL:   return "exponentSeparator";
    /* 주의: ECMA-402 에는 exponentPlusSign 이 없다 — 지수 부호는 늘 exponentMinusSign 이다. */
    case SC_UNUM_EXPONENT_SIGN:     return "exponentMinusSign";
    case SC_UNUM_EXPONENT:          return "exponentInteger";
    case SC_UNUM_GROUPING_SEPARATOR:return "group";
    case SC_UNUM_CURRENCY:          return "currency";
    case SC_UNUM_PERCENT:           return "percentSign";
    case SC_UNUM_MEASURE_UNIT:      return "unit";
    case SC_UNUM_COMPACT:           return "compact";
    case SC_UNUM_APPROX_SIGN:       return "approximatelySign";
    case SC_NUMPART_NAN:            return "nan";
    case SC_NUMPART_INF:            return "infinity";
    case SC_UNUM_SIGN:
        for (int32_t i = b; i < e; i++) {
            if (t[i] == '-' || t[i] == 0x2212 || t[i] == 0xFE63 || t[i] == 0xFF0D) return "minusSign";
        }
        return "plusSign";
    default: return "literal";
    }
}

/* f->res 에 이미 값이 들어 있다고 보고 parts 를 만든다. 실패하면 JS_UNDEFINED. */
static JSValue nf_icu_parts(JSContext* ctx, SCNumFmt* f, int special,
                            const char* extra_key, const char* extra_val, int extra_all) {
    const SCIcuApi* a = &g_icu;
    int32_t len = 0;
    SCUChar* s = nf_result_u16(f, &len);
    if (!s) return JS_UNDEFINED;

    SCPartsMap m;
    if (!pm_init(&m, s, len)) { free(s); return JS_UNDEFINED; }

    /* 주의: unumf_resultNextFieldPosition 은 «다음 필드」가 아니라 «<지정한> 필드의 다음
         출현」을 준다 — ufpos.field 를 바꾸지 않은 채 돌리면 integer 하나만 나오고
         나머지가 통째로 literal 이 된다(실측: -12,345.678 이 «-» «12,345» «.678» 3조각).
         그래서 필드 갈래마다 커서를 새로 두고 훑는다(14번이면 끝난다). */
    for (int fld = SC_UNUM_INTEGER; fld <= SC_UNUM_APPROX_SIGN; fld++) {
        SCUFieldPosition fp;
        fp.field = fld;
        fp.beginIndex = 0;
        fp.endIndex = 0;
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        while (a->unumf_resultNextFieldPosition(f->res, &fp, &ec)) {
            if (SC_U_FAILURE(ec)) break;
            int t = fp.field;
            /* NaN . 무한대는 ICU 가 integer 필드로 준다 - 사양의 이름으로 바꾼다. */
            if (special && t == SC_UNUM_INTEGER) t = special;
            pm_add(&m, fp.beginIndex, fp.endIndex, t);
        }
    }
    pm_paint(&m);
    JSValue arr = m.ok ? pm_build(ctx, &m, nf_field_name, 0, extra_key, extra_val, extra_all) : JS_UNDEFINED;
    pm_free(&m);
    free(s);
    return arr;
}

/* 숫자 하나 -> parts. extra_key 가 있으면 필드 조각마다 그 키를 함께 단다
   (RelativeTimeFormat 의 unit). */
static JSValue nf_parts_prepared(JSContext* ctx, SCNumFmt* f, double v, const char* dec,
                                 const char* extra_key, const char* extra_val, int extra_all) {
    int special = isnan(v) ? SC_NUMPART_NAN : (isinf(v) ? SC_NUMPART_INF : 0);
    if (f->use_icu) {
        if (!g_icu.has_numparts) {
            return JS_ThrowTypeError(ctx,
                "Intl.NumberFormat.prototype.formatToParts: 이 ICU 빌드에 "
                "unumf_resultNextFieldPosition 이 없습니다 (ICU %s, %s)", g_icu.version, g_icu.dll);
        }
        int ok = (dec && dec[0]) ? nf_icu_do(f, 0.0, dec, (int)strlen(dec)) : nf_icu_do(f, v, NULL, 0);
        if (ok) {
            JSValue r = nf_icu_parts(ctx, f, special, extra_key, extra_val, extra_all);
            if (!JS_IsUndefined(r)) return r;
        }
    }
    /* 주의: 폴백은 우리가 글자를 지으므로 조각도 <정의상> 정확하다. */
    char out[1280];
    SCFbPart parts[80];
    int n = 0;
    fallback_format_ex(f, v, out, sizeof(out), parts, 80, &n);
    return fb_parts_to_array(ctx, parts, n, extra_key, extra_val, extra_all);
}

static JSValue nf_parts_value(JSContext* ctx, SCNumFmt* f, JSValueConst arg,
                              const char* extra_key, const char* extra_val) {
    char dec[256];
    double v = 0;
    if (nf_value_extract(ctx, arg, &v, dec, sizeof(dec))) return JS_EXCEPTION;
    return nf_parts_prepared(ctx, f, v, dec, extra_key, extra_val, 0);
}

static JSValue js_nf_formatToParts(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCNumFmt* f = (SCNumFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), nf));
    if (!f) return JS_EXCEPTION;
    return nf_parts_value(ctx, f, argc > 0 ? argv[0] : JS_UNDEFINED, NULL, NULL);
}

/* ---- formatRange / formatRangeToParts (unumrf_*) ---- */

/* 두 수를 ICU 구간 포매터로 낸다. 성공하면 1, 그때 *sv 가 결과 값이다.
   주의: UFormattedNumberRange 는 <이 호출 안에서만> 산다 - 문자열도 parts 도
     닫기 전에 다 뽑아야 한다. */
static JSValue nf_range_common(JSContext* ctx, SCNumFmt* f, double x, double y, int want_parts) {
    const SCIcuApi* a = &g_icu;
    if (!a->has_numrange) {
        return JS_ThrowTypeError(ctx,
            "Intl.NumberFormat.prototype.formatRange: 이 ICU 빌드에 unumrf_* 가 없습니다 (ICU %s, %s)",
            g_icu.version, g_icu.dll);
    }
    SCUChar usk[320];
    int32_t sklen = 0;
    ascii_to_u16(f->skeleton, usk, &sklen);

    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUNumberRangeFormatter* rf = a->unumrf_open(usk, sklen, SC_UNUM_RANGE_COLLAPSE_AUTO,
                                                 SC_UNUM_IDENTITY_FALLBACK_APPROXIMATELY,
                                                 f->icu_locale, NULL, &ec);
    if (SC_U_FAILURE(ec) || !rf) {
        if (rf) a->unumrf_close(rf);
        return JS_ThrowTypeError(ctx, "Intl.NumberFormat.prototype.formatRange: ICU 가 스켈레톤을 거절했습니다 (%s)",
                                 f->skeleton);
    }
    ec = SC_U_ZERO_ERROR;
    SCUFormattedNumberRange* res = a->unumrf_openResult(&ec);
    if (SC_U_FAILURE(ec) || !res) {
        a->unumrf_close(rf);
        return JS_ThrowInternalError(ctx, "Intl.NumberFormat.prototype.formatRange: unumrf_openResult 실패");
    }
    ec = SC_U_ZERO_ERROR;
    a->unumrf_formatDoubleRange(rf, x, y, res, &ec);
    JSValue out = JS_UNDEFINED;
    if (!SC_U_FAILURE(ec)) {
        ec = SC_U_ZERO_ERROR;
        const SCUFormattedValue* fv = a->unumrf_resultAsValue(res, &ec);
        int32_t slen = 0;
        const SCUChar* s = (!SC_U_FAILURE(ec) && fv) ? a->ufmtval_getString(fv, &slen, &ec) : NULL;
        if (!SC_U_FAILURE(ec) && s) {
            if (!want_parts) {
                out = js_str_u16(ctx, s, slen);
            } else {
                SCPartsMap m;
                if (pm_init(&m, s, slen)) {
                    SCUErrorCode e2 = SC_U_ZERO_ERROR;
                    SCUCFPos* p = a->ucfpos_open(&e2);
                    if (!SC_U_FAILURE(e2) && p) {
                        while (a->ufmtval_nextPosition(fv, p, &e2) && !SC_U_FAILURE(e2)) {
                            int32_t cat = a->ucfpos_getCategory(p, &e2);
                            int32_t fld = a->ucfpos_getField(p, &e2);
                            int32_t b = 0, e = 0;
                            a->ucfpos_getIndexes(p, &b, &e, &e2);
                            if (SC_U_FAILURE(e2)) break;
                            if (cat == SC_UFIELD_CAT_NUMBER) pm_add(&m, b, e, fld);
                            else if (cat == SC_UFIELD_CAT_NUMBER_RANGE_SPAN)
                                pm_set_src(&m, b, e, fld == 0 ? 1 : 2);
                        }
                        a->ucfpos_close(p);
                    }
                    pm_paint(&m);
                    if (m.ok) out = pm_build(ctx, &m, nf_field_name, 1, NULL, NULL, 0);
                    pm_free(&m);
                }
            }
        }
    }
    a->unumrf_closeResult(res);
    a->unumrf_close(rf);
    if (JS_IsUndefined(out))
        return JS_ThrowTypeError(ctx, "Intl.NumberFormat.prototype.formatRange: ICU 포맷 실패");
    return out;
}

static JSValue js_nf_formatRange(JSContext* ctx, JSValueConst this_val, int argc,
                                 JSValueConst* argv, int magic) {
    SCNumFmt* f = (SCNumFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), nf));
    if (!f) return JS_EXCEPTION;
    if (argc < 2 || JS_IsUndefined(argv[0]) || JS_IsUndefined(argv[1]))
        return JS_ThrowTypeError(ctx, "Intl.NumberFormat.prototype.formatRange: 인자 두 개가 필요합니다");
    double x = 0, y = 0;
    if (JS_ToFloat64(ctx, &x, argv[0])) return JS_EXCEPTION;
    if (JS_ToFloat64(ctx, &y, argv[1])) return JS_EXCEPTION;
    if (isnan(x) || isnan(y))
        return JS_ThrowRangeError(ctx, "Intl.NumberFormat.prototype.formatRange: 값이 NaN 입니다");
    if (!f->use_icu) {
        /* 폴백 - 두 끝을 따로 찍고 en dash 로 잇는다. parts 도 같은 규칙으로 만든다. */
        char sa[1280], sb[1280];
        if (magic == 0) {
            fallback_format(f, x, sa, sizeof(sa));
            fallback_format(f, y, sb, sizeof(sb));
            if (strcmp(sa, sb) == 0) return JS_NewString(ctx, sa);
            char out[2600];
            snprintf(out, sizeof(out), "%s\xe2\x80\x93%s", sa, sb);
            return JS_NewString(ctx, out);
        }
        SCFbPart pa[80], pb[80];
        int na = 0, nb = 0;
        fallback_format_ex(f, x, sa, sizeof(sa), pa, 80, &na);
        fallback_format_ex(f, y, sb, sizeof(sb), pb, 80, &nb);
        JSValue arr = JS_NewArray(ctx);
        uint32_t n = 0;
        int same = (strcmp(sa, sb) == 0);
        for (int i = 0; i < na; i++) {
            JSValue o = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, pa[i].type));
            JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, pa[i].text));
            JS_SetPropertyStr(ctx, o, "source", JS_NewString(ctx, same ? "shared" : "startRange"));
            JS_SetPropertyUint32(ctx, arr, n++, o);
        }
        if (!same) {
            JSValue o = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
            JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, "\xe2\x80\x93"));
            JS_SetPropertyStr(ctx, o, "source", JS_NewString(ctx, "shared"));
            JS_SetPropertyUint32(ctx, arr, n++, o);
            for (int i = 0; i < nb; i++) {
                JSValue o2 = JS_NewObject(ctx);
                JS_SetPropertyStr(ctx, o2, "type", JS_NewString(ctx, pb[i].type));
                JS_SetPropertyStr(ctx, o2, "value", JS_NewString(ctx, pb[i].text));
                JS_SetPropertyStr(ctx, o2, "source", JS_NewString(ctx, "endRange"));
                JS_SetPropertyUint32(ctx, arr, n++, o2);
            }
        }
        return arr;
    }
    return nf_range_common(ctx, f, x, y, magic);
}

static JSValue js_nf_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCNumFmt* f = (SCNumFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), nf));
    if (!f) return JS_EXCEPTION;

    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, f->locale));
    JS_SetPropertyStr(ctx, o, "numberingSystem", JS_NewString(ctx, f->numbering));
    JS_SetPropertyStr(ctx, o, "style", JS_NewString(ctx,
        f->style == STY_PERCENT ? "percent" : f->style == STY_CURRENCY ? "currency" :
        f->style == STY_UNIT ? "unit" : "decimal"));
    if (f->style == STY_CURRENCY) {
        JS_SetPropertyStr(ctx, o, "currency", JS_NewString(ctx, f->currency));
        JS_SetPropertyStr(ctx, o, "currencyDisplay", JS_NewString(ctx,
            f->currency_display == CD_NARROW ? "narrowSymbol" :
            f->currency_display == CD_CODE ? "code" :
            f->currency_display == CD_NAME ? "name" : "symbol"));
        JS_SetPropertyStr(ctx, o, "currencySign",
            JS_NewString(ctx, f->currency_sign ? "accounting" : "standard"));
    }
    if (f->style == STY_UNIT) {
        JS_SetPropertyStr(ctx, o, "unit", JS_NewString(ctx, f->unit));
        JS_SetPropertyStr(ctx, o, "unitDisplay", JS_NewString(ctx,
            f->unit_display == 1 ? "narrow" : f->unit_display == 2 ? "long" : "short"));
    }
    JS_SetPropertyStr(ctx, o, "minimumIntegerDigits", JS_NewInt32(ctx, f->min_int));
    /* 주의: 차례가 사양대로여야 한다 — JSON.stringify 로 Node 와 대조하므로 키 순서가 곧 계약이다.
         분수 자릿수가 먼저, 유효숫자가 나중이다(둘 다 나오는 roundingPriority 경우 포함). */
    if (f->has_frac_opt || !f->has_sig_opt) {
        JS_SetPropertyStr(ctx, o, "minimumFractionDigits", JS_NewInt32(ctx, f->min_frac));
        JS_SetPropertyStr(ctx, o, "maximumFractionDigits", JS_NewInt32(ctx, f->max_frac));
    }
    if (f->has_sig_opt) {
        JS_SetPropertyStr(ctx, o, "minimumSignificantDigits", JS_NewInt32(ctx, f->min_sig));
        JS_SetPropertyStr(ctx, o, "maximumSignificantDigits", JS_NewInt32(ctx, f->max_sig));
    }
    JS_SetPropertyStr(ctx, o, "useGrouping",
        f->grouping == GRP_OFF ? JS_FALSE :
        JS_NewString(ctx, f->grouping == GRP_ALWAYS ? "always" :
                          f->grouping == GRP_MIN2 ? "min2" : "auto"));
    JS_SetPropertyStr(ctx, o, "notation", JS_NewString(ctx,
        f->notation == NOT_COMPACT ? "compact" :
        f->notation == NOT_SCIENTIFIC ? "scientific" :
        f->notation == NOT_ENGINEERING ? "engineering" : "standard"));
    if (f->notation == NOT_COMPACT)
        JS_SetPropertyStr(ctx, o, "compactDisplay", JS_NewString(ctx, f->compact_long ? "long" : "short"));
    JS_SetPropertyStr(ctx, o, "signDisplay", JS_NewString(ctx,
        f->sign_display == SGN_ALWAYS ? "always" :
        f->sign_display == SGN_NEVER ? "never" :
        f->sign_display == SGN_EXCEPT_ZERO ? "exceptZero" :
        f->sign_display == SGN_NEGATIVE ? "negative" : "auto"));
    JS_SetPropertyStr(ctx, o, "roundingIncrement", JS_NewInt32(ctx, f->rounding_increment));
    JS_SetPropertyStr(ctx, o, "roundingMode", JS_NewString(ctx, RM_NAME[f->rounding_mode]));
    JS_SetPropertyStr(ctx, o, "roundingPriority", JS_NewString(ctx,
        f->rounding_priority == 1 ? "morePrecision" :
        f->rounding_priority == 2 ? "lessPrecision" : "auto"));
    JS_SetPropertyStr(ctx, o, "trailingZeroDisplay",
        JS_NewString(ctx, f->trailing_zero_strip ? "stripIfInteger" : "auto"));
    /* 주의: 비표준 진단 - 무엇이 실제로 답했는지 볼 수 있게 한다(테스트가 이것을 본다).
         <비열거>로 단다 — 그래야 JSON.stringify 와 Object.keys 가 사양과 같다. */
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, f->use_icu ? "icu" : "fallback"));
    def_hidden(ctx, o, "_skeleton", JS_NewString(ctx, f->skeleton));
    return o;
}

/* NumberFormat 인스턴스를 만든다. 실패 시 JS_EXCEPTION. */
static JSValue nf_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags))
        return JS_EXCEPTION;

    SCNumFmt* f = (SCNumFmt*)calloc(1, sizeof(SCNumFmt));
    if (!f) return JS_ThrowOutOfMemory(ctx);
    f->min_int = 1;

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    if (nf_apply_options(ctx, f, opts)) { free(f); return JS_EXCEPTION; }

    nf_open(f, ntags > 0 ? tags[0] : default_locale_tag(), 0);

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), nf));
    if (JS_IsException(obj)) {
        nf_release(f);
        free(f);
        return obj;
    }
    JS_SetOpaque(obj, f);

    /* 주의: format 은 <바인딩된> 함수여야 한다 - [1,2].map(nf.format) 이 그렇게 쓰인다.
       사양은 프로토타입의 getter 지만, 인스턴스의 데이터 속성으로 두어도 관찰 가능한
       동작은 같다(GC 는 func_data 를 따라가므로 순환 참조도 수거된다). */
    JSValue bound = JS_NewCFunctionData(ctx, js_nf_format_bound, 1, 0, 1, (JSValueConst*)&obj);
    JS_DefinePropertyValueStr(ctx, obj, "format", bound, JS_PROP_CONFIGURABLE);
    return obj;
}

static JSValue js_nf_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), nf));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), nf)); }
    }
    JSValue r = nf_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ---- Collator ---- */

static int coll_apply_options(JSContext* ctx, SCColl* c, JSValueConst opts) {
    char buf[64];

    if (opt_str(ctx, opts, "usage", buf, sizeof(buf), "sort") < 0) return -1;
    if (strcmp(buf, "sort") == 0)        c->usage = 0;
    else if (strcmp(buf, "search") == 0) c->usage = 1;
    else { JS_ThrowRangeError(ctx, "Intl.Collator: invalid usage: %s", buf); return -1; }

    int rc = opt_str(ctx, opts, "sensitivity", buf, sizeof(buf), "variant");
    if (rc < 0) return -1;
    c->has_sens_opt = (rc > 0);
    if (strcmp(buf, "base") == 0)         c->sensitivity = SENS_BASE;
    else if (strcmp(buf, "accent") == 0)  c->sensitivity = SENS_ACCENT;
    else if (strcmp(buf, "case") == 0)    c->sensitivity = SENS_CASE;
    else if (strcmp(buf, "variant") == 0) c->sensitivity = SENS_VARIANT;
    else { JS_ThrowRangeError(ctx, "Intl.Collator: invalid sensitivity: %s", buf); return -1; }

    rc = opt_str(ctx, opts, "caseFirst", buf, sizeof(buf), "false");
    if (rc < 0) return -1;
    c->has_case_opt = (rc > 0);
    if (strcmp(buf, "upper") == 0)      c->case_first = 1;
    else if (strcmp(buf, "lower") == 0) c->case_first = 2;
    else                                c->case_first = 0;

    c->numeric = 0;
    c->ignore_punct = 0;
    if (JS_IsObject(opts)) {
        JSValue n = JS_GetPropertyStr(ctx, opts, "numeric");
        if (JS_IsException(n)) return -1;
        if (!JS_IsUndefined(n)) { c->numeric = JS_ToBool(ctx, n) ? 1 : 0; c->has_numeric_opt = 1; }
        JS_FreeValue(ctx, n);

        JSValue p = JS_GetPropertyStr(ctx, opts, "ignorePunctuation");
        if (JS_IsException(p)) return -1;
        if (!JS_IsUndefined(p)) { c->ignore_punct = JS_ToBool(ctx, p) ? 1 : 0; c->has_punct_opt = 1; }
        JS_FreeValue(ctx, p);
    }
    return 0;
}

/* -u-co / -u-kn / -u-kf 를 읽어 <옵션이 없는 자리에만> 채운다(옵션이 이긴다).
   keep 에는 resolvedOptions().locale 에 <남겨야 할> 키를 적는다. */
static void coll_read_ext(SCColl* c, const char* tag, char* co, size_t cocap, char* keep, size_t keepcap) {
    char v[40];
    co[0] = 0;
    keep[0] = 0;
    if (tag_u_value(tag, "co", v, sizeof(v)) && v[0] &&
        strcmp(v, "standard") != 0 && strcmp(v, "search") != 0) {
        /* 주의: 'standard'·'search' 는 -u-co- 값으로 쓸 수 없다(ECMA-402) - 조용히 버린다. */
        sc_strlcpy(co, v, cocap);
        sc_cat(keep, keepcap, "co ");
    }
    if (!c->has_numeric_opt && tag_u_value(tag, "kn", v, sizeof(v))) {
        if (!v[0] || strcmp(v, "true") == 0) { c->numeric = 1; sc_cat(keep, keepcap, "kn "); }
        else if (strcmp(v, "false") == 0)    { c->numeric = 0; sc_cat(keep, keepcap, "kn "); }
    }
    if (!c->has_case_opt && tag_u_value(tag, "kf", v, sizeof(v))) {
        if (strcmp(v, "upper") == 0)      { c->case_first = 1; sc_cat(keep, keepcap, "kf "); }
        else if (strcmp(v, "lower") == 0) { c->case_first = 2; sc_cat(keep, keepcap, "kf "); }
        else if (strcmp(v, "false") == 0) { c->case_first = 0; sc_cat(keep, keepcap, "kf "); }
    }
}

/* 남은 확장 키를 알파벳 차례로 다시 붙인다(Node 와 같은 모양: en-US-u-kf-upper-kn). */
static void coll_locale_with_ext(SCColl* c, const char* base, const char* co, const char* keep,
                                 char* out, size_t cap) {
    sc_strlcpy(out, base, cap);
    filter_unicode_ext(out, cap, NULL);
    if (!keep[0]) return;
    sc_cat(out, cap, "-u");
    if (strstr(keep, "co ")) { sc_cat(out, cap, "-co-"); sc_cat(out, cap, co); }
    if (strstr(keep, "kf ")) {
        sc_cat(out, cap, "-kf-");
        sc_cat(out, cap, c->case_first == 1 ? "upper" : c->case_first == 2 ? "lower" : "false");
    }
    /* 주의: «-kn-true» 는 정규형에서 «-kn» 이다 - Node 도 그렇게 낸다. */
    if (strstr(keep, "kn ")) sc_cat(out, cap, c->numeric ? "-kn" : "-kn-false");
}

static void coll_open(SCColl* c, const char* req_tag, int cached) {
    const SCIcuApi* a = icu();
    sc_strlcpy(c->locale, req_tag, sizeof(c->locale));
    sc_strlcpy(c->collation, "default", sizeof(c->collation));
    c->use_icu = 0;
    c->owns = 1;

    /* 주의: -u- 확장은 <먼저> 읽는다 - 그 값이 numeric/caseFirst 의 기본이 되고,
         무엇을 resolvedOptions().locale 에 남길지도 여기서 정해진다. */
    char co[40], keep[32];
    coll_read_ext(c, req_tag, co, sizeof(co), keep, sizeof(keep));
    if (co[0]) sc_strlcpy(c->collation, co, sizeof(c->collation));

    if (!a->has_collator) {
        char lang[16], base[96];
        tag_language(req_tag, lang, sizeof(lang));
        sc_strlcpy(base, lang[0] ? lang : "en", sizeof(base));
        coll_locale_with_ext(c, base, co, keep, c->locale, sizeof(c->locale));
        return;
    }

    char loc[192];
    if (!tag_to_icu_locale(req_tag, loc, sizeof(loc))) sc_strlcpy(loc, req_tag, sizeof(loc));
    if (c->usage == 1) {
        size_t n = strlen(loc);
        snprintf(loc + n, sizeof(loc) - n, "%s", strchr(loc, '@') ? ";collation=search" : "@collation=search");
    }

    char ckey[SC_CACHE_KEY];
    if (cached) {
        snprintf(ckey, sizeof(ckey), "%s\n%d%d%d%d", loc, c->sensitivity, c->numeric,
                 c->case_first, c->ignore_punct);
        void* h1 = NULL;
        if (cache_find(CK_COLL, ckey, &h1, NULL)) {
            c->coll = h1;
            c->use_icu = 1;
            c->owns = 0;
            return;
        }
    }

    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUCollator* cl = a->ucol_open(loc, &ec);
    /* U_USING_DEFAULT_WARNING(-127) 등 경고는 성공이다 - 실패는 ec > 0 뿐. */
    if (SC_U_FAILURE(ec) || !cl) {
        if (cl) a->ucol_close(cl);
        char lang[16], base[96];
        tag_language(req_tag, lang, sizeof(lang));
        sc_strlcpy(base, lang[0] ? lang : "en", sizeof(base));
        coll_locale_with_ext(c, base, co, keep, c->locale, sizeof(c->locale));
        return;
    }

    ec = SC_U_ZERO_ERROR;
    switch (c->sensitivity) {
    case SENS_BASE:
        a->ucol_setAttribute(cl, SC_UCOL_STRENGTH, SC_UCOL_PRIMARY, &ec);
        break;
    case SENS_ACCENT:
        a->ucol_setAttribute(cl, SC_UCOL_STRENGTH, SC_UCOL_SECONDARY, &ec);
        break;
    case SENS_CASE:
        a->ucol_setAttribute(cl, SC_UCOL_STRENGTH, SC_UCOL_PRIMARY, &ec);
        a->ucol_setAttribute(cl, SC_UCOL_CASE_LEVEL, SC_UCOL_ON, &ec);
        break;
    default:
        a->ucol_setAttribute(cl, SC_UCOL_STRENGTH, SC_UCOL_TERTIARY, &ec);
        break;
    }
    a->ucol_setAttribute(cl, SC_UCOL_NUMERIC_COLLATION, c->numeric ? SC_UCOL_ON : SC_UCOL_OFF, &ec);
    if (c->case_first == 1)      a->ucol_setAttribute(cl, SC_UCOL_CASE_FIRST, SC_UCOL_UPPER_FIRST, &ec);
    else if (c->case_first == 2) a->ucol_setAttribute(cl, SC_UCOL_CASE_FIRST, SC_UCOL_LOWER_FIRST, &ec);
    else                         a->ucol_setAttribute(cl, SC_UCOL_CASE_FIRST, SC_UCOL_OFF, &ec);
    if (c->ignore_punct)
        a->ucol_setAttribute(cl, SC_UCOL_ALTERNATE_HANDLING, SC_UCOL_SHIFTED, &ec);

    c->coll = cl;
    c->use_icu = 1;

    if (cached) {
        if (cache_put(CK_COLL, ckey, cl, NULL)) c->owns = 0;
        return;
    }

    char base[96];
    sc_strlcpy(base, req_tag, sizeof(base));
    filter_unicode_ext(base, sizeof(base), NULL);
    if (a->ucol_getLocaleByType) {
        SCUErrorCode e2 = SC_U_ZERO_ERROR;
        const char* valid = a->ucol_getLocaleByType(cl, SC_ULOC_VALID_LOCALE, &e2);
        char vtag[96];
        vtag[0] = 0;
        if (!SC_U_FAILURE(e2) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
        /* 주의: 콜레이터는 ICU 가 <실제로 고른> 로케일을 그대로 보고한다 - NumberFormat 과
           달리 V8 도 그렇게 한다('ko-KR' -> 'ko'). 데이터가 실제로 언어 단위라서다.
           주의: 단 <요청보다 길어지면> 쓰지 않는다 — ICU 는 zh 의 유효 로케일을
             'zh_Hans_CN' 으로 주는데, 사양의 ResolveLocale 은 요청에 없던 부분태그를
             더하지 않는다(Node 도 'zh' 라고 답한다). */
        if (vtag[0]) {
            filter_unicode_ext(vtag, sizeof(vtag), NULL);
            int nreq = 1, nval = 1;
            for (const char* p = base; *p; p++) if (*p == '-') nreq++;
            for (const char* p = vtag; *p; p++) if (*p == '-') nval++;
            if (nval <= nreq) sc_strlcpy(base, vtag, sizeof(base));
        }
    }
    /* 주의: 실제로 먹은 확장 키(co/kn/kf)는 <되붙인다>. 2단계까지는 통째로 떼고 있었는데,
         그러면 «이 설정이 안 먹었다」로 읽혀 거짓말이 된다(Node 는 남긴다). 옵션이
         이긴 키는 여기서 이미 keep 에 없다. */
    coll_locale_with_ext(c, base, co, keep, c->locale, sizeof(c->locale));
}

static JSValue js_coll_compare_bound(JSContext* ctx, JSValueConst this_val, int argc,
                                     JSValueConst* argv, int magic, JSValueConst* func_data) {
    (void)this_val; (void)magic;
    SCColl* c = (SCColl*)JS_GetOpaque2(ctx, func_data[0], CLASS_ID(JS_GetRuntime(ctx), coll));
    if (!c) return JS_EXCEPTION;

    size_t alen = 0, blen = 0;
    const char* a = JS_ToCStringLen(ctx, &alen, argc > 0 ? argv[0] : JS_UNDEFINED);
    if (!a) return JS_EXCEPTION;
    const char* b = JS_ToCStringLen(ctx, &blen, argc > 1 ? argv[1] : JS_UNDEFINED);
    if (!b) { JS_FreeCString(ctx, a); return JS_EXCEPTION; }

    int r;
    if (c->use_icu) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        r = (int)g_icu.ucol_strcollUTF8(c->coll, a, (int32_t)alen, b, (int32_t)blen, &ec);
        if (SC_U_FAILURE(ec)) r = fallback_compare(c, a, alen, b, blen);
    } else {
        r = fallback_compare(c, a, alen, b, blen);
    }
    JS_FreeCString(ctx, a);
    JS_FreeCString(ctx, b);
    return JS_NewInt32(ctx, r < 0 ? -1 : (r > 0 ? 1 : 0));
}

static JSValue js_coll_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCColl* c = (SCColl*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), coll));
    if (!c) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, c->locale));
    JS_SetPropertyStr(ctx, o, "usage", JS_NewString(ctx, c->usage ? "search" : "sort"));
    JS_SetPropertyStr(ctx, o, "sensitivity", JS_NewString(ctx,
        c->sensitivity == SENS_BASE ? "base" : c->sensitivity == SENS_ACCENT ? "accent" :
        c->sensitivity == SENS_CASE ? "case" : "variant"));
    JS_SetPropertyStr(ctx, o, "ignorePunctuation", JS_NewBool(ctx, c->ignore_punct));
    JS_SetPropertyStr(ctx, o, "collation", JS_NewString(ctx, c->collation));
    JS_SetPropertyStr(ctx, o, "numeric", JS_NewBool(ctx, c->numeric));
    JS_SetPropertyStr(ctx, o, "caseFirst", JS_NewString(ctx,
        c->case_first == 1 ? "upper" : c->case_first == 2 ? "lower" : "false"));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, c->use_icu ? "icu" : "fallback"));
    return o;
}

static JSValue coll_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags))
        return JS_EXCEPTION;

    SCColl* c = (SCColl*)calloc(1, sizeof(SCColl));
    if (!c) return JS_ThrowOutOfMemory(ctx);

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    if (coll_apply_options(ctx, c, opts)) { free(c); return JS_EXCEPTION; }

    coll_open(c, ntags > 0 ? tags[0] : default_locale_tag(), 0);

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), coll));
    if (JS_IsException(obj)) {
        if (c->coll && g_icu.ucol_close) g_icu.ucol_close(c->coll);
        free(c);
        return obj;
    }
    JS_SetOpaque(obj, c);

    JSValue bound = JS_NewCFunctionData(ctx, js_coll_compare_bound, 2, 0, 1, (JSValueConst*)&obj);
    JS_DefinePropertyValueStr(ctx, obj, "compare", bound, JS_PROP_CONFIGURABLE);
    return obj;
}

static JSValue js_coll_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), coll));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), coll)); }
    }
    JSValue r = coll_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ---- supportedLocalesOf / getCanonicalLocales ---- */

/* 이 로케일을 실제로 지원하는가(언어 단위).
   magic: 0 = number, 1 = collator, 2 = date, 3 = plural, 4 = relative time
   주의: 복수/상대시간은 「이 로케일 데이터가 있는가」를 물을 API 가 따로 없다 —
     숫자 포맷과 같은 로케일 트리를 쓰므로 그 판정을 빌린다. */
static int locale_supported(const char* tag, int which) {
    const SCIcuApi* a = icu();
    char lang[16];
    tag_language(tag, lang, sizeof(lang));
    if (!lang[0]) return 0;

    int have;
    switch (which) {
    case 1:  have = a->has_collator; break;
    case 2:  have = a->has_datefmt;  break;
    case 3:  have = a->has_plural;   break;
    case 4:  have = a->has_reldate;  break;
    default: have = a->has_numfmt;   break;
    }
    if (!have) return (strcmp(lang, "ko") == 0 || strcmp(lang, "en") == 0);
    if (which == 3 || which == 4) which = a->has_numfmt ? 0 : 1;

    char loc[160];
    if (!tag_to_icu_locale(tag, loc, sizeof(loc))) return 0;

    char vtag[96];
    vtag[0] = 0;
    if (which == 2) {
        if (!a->udat_getLocaleByType) return 1;
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUDateFormat* df = a->udat_open(SC_UDAT_SHORT, SC_UDAT_SHORT, loc, NULL, 0, NULL, 0, &ec);
        if (SC_U_FAILURE(ec) || !df) return 0;
        ec = SC_U_ZERO_ERROR;
        const char* valid = a->udat_getLocaleByType(df, SC_ULOC_VALID_LOCALE, &ec);
        if (!SC_U_FAILURE(ec) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
        a->udat_close(df);
    } else if (which == 0) {
        if (!a->unum_open || !a->unum_getLocaleByType || !a->unum_close) return 1;
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUNumberFormat* nf = a->unum_open(SC_UNUM_DECIMAL, NULL, 0, loc, NULL, &ec);
        if (SC_U_FAILURE(ec) || !nf) return 0;
        ec = SC_U_ZERO_ERROR;
        const char* valid = a->unum_getLocaleByType(nf, SC_ULOC_VALID_LOCALE, &ec);
        if (!SC_U_FAILURE(ec) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
        a->unum_close(nf);
    } else {
        if (!a->ucol_getLocaleByType) return 1;
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUCollator* co = a->ucol_open(loc, &ec);
        if (SC_U_FAILURE(ec) || !co) return 0;
        ec = SC_U_ZERO_ERROR;
        const char* valid = a->ucol_getLocaleByType(co, SC_ULOC_VALID_LOCALE, &ec);
        if (!SC_U_FAILURE(ec) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
        a->ucol_close(co);
    }
    if (!vtag[0]) return 0;
    char lval[16];
    tag_language(vtag, lval, sizeof(lval));
    return strcmp(lang, lval) == 0;
}

static JSValue js_supportedLocalesOf(JSContext* ctx, JSValueConst this_val, int argc,
                                     JSValueConst* argv, int magic) {
    (void)this_val;
    char tags[32][96];
    int n = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 32, &n))
        return JS_EXCEPTION;

    JSValue arr = JS_NewArray(ctx);
    if (JS_IsException(arr)) return arr;
    uint32_t k = 0;
    for (int i = 0; i < n; i++) {
        if (locale_supported(tags[i], magic))
            JS_SetPropertyUint32(ctx, arr, k++, JS_NewString(ctx, tags[i]));
    }
    return arr;
}

static JSValue js_getCanonicalLocales(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    char tags[32][96];
    int n = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 32, &n))
        return JS_EXCEPTION;
    JSValue arr = JS_NewArray(ctx);
    if (JS_IsException(arr)) return arr;
    for (int i = 0; i < n; i++)
        JS_SetPropertyUint32(ctx, arr, (uint32_t)i, JS_NewString(ctx, tags[i]));
    return arr;
}

/* ---- Number/BigInt.prototype.toLocaleString, String.prototype.localeCompare ---- */

static JSValue js_number_toLocaleString(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    char tags[2][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 2, &ntags))
        return JS_EXCEPTION;

    SCNumFmt f;
    memset(&f, 0, sizeof(f));
    f.min_int = 1;
    if (nf_apply_options(ctx, &f, argc > 1 ? argv[1] : JS_UNDEFINED)) return JS_EXCEPTION;

    /* 주의: 값 변환이 먼저다 - 사용자 valueOf 가 돌 수 있으므로 캐시 잠금 밖에서 끝낸다. */
    char dec[256];
    double v = 0;
    if (nf_value_extract(ctx, this_val, &v, dec, sizeof(dec))) return JS_EXCEPTION;

    char out[1280];
    cache_lock();
    nf_open(&f, ntags > 0 ? tags[0] : default_locale_tag(), 1);
    nf_format_prepared(&f, v, dec, out, sizeof(out));
    nf_release(&f);   /* 캐시에서 빌렸으면 아무것도 하지 않는다 */
    cache_unlock();
    return JS_NewString(ctx, out);
}

static JSValue js_string_localeCompare(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    char tags[2][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 1 ? argv[1] : JS_UNDEFINED, tags, 2, &ntags))
        return JS_EXCEPTION;

    SCColl c;
    memset(&c, 0, sizeof(c));
    c.sensitivity = SENS_VARIANT;
    if (coll_apply_options(ctx, &c, argc > 2 ? argv[2] : JS_UNDEFINED)) return JS_EXCEPTION;

    /* 주의: 문자열 변환(toString 이 돌 수 있다)을 잠금 밖에서 먼저 끝낸다. */
    size_t alen = 0, blen = 0;
    const char* a = JS_ToCStringLen(ctx, &alen, this_val);
    const char* b = a ? JS_ToCStringLen(ctx, &blen, argc > 0 ? argv[0] : JS_UNDEFINED) : NULL;
    if (!a || !b) {
        if (a) JS_FreeCString(ctx, a);
        return JS_EXCEPTION;
    }

    int r = 0;
    cache_lock();
    coll_open(&c, ntags > 0 ? tags[0] : default_locale_tag(), 1);
    if (c.use_icu) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        r = (int)g_icu.ucol_strcollUTF8(c.coll, a, (int32_t)alen, b, (int32_t)blen, &ec);
        if (SC_U_FAILURE(ec)) r = fallback_compare(&c, a, alen, b, blen);
    } else {
        r = fallback_compare(&c, a, alen, b, blen);
    }
    if (c.owns && c.coll && g_icu.ucol_close) g_icu.ucol_close(c.coll);
    cache_unlock();

    JS_FreeCString(ctx, a);
    JS_FreeCString(ctx, b);
    return JS_NewInt32(ctx, r < 0 ? -1 : (r > 0 ? 1 : 0));
}

/* ======================================================================
 *  2단계 공통 - 옵션 도우미 . 달력 산술
 *
 *  주의: 이 파일의 narrow 문자열 리터럴에는 한글이 들어간다(폴백 표). CMake 가
 *    /utf-8 을 주므로 소스도 실행 문자집합도 UTF-8 이다 - 그 스위치를 빼면
 *    폴백 표가 통째로 깨진다.
 * ====================================================================== */

typedef struct { const char* name; int code; } SCEnumRow;

/* 문자열 열거 옵션. 없으면 def, 모르는 값이면 RangeError. */
static int opt_enum(JSContext* ctx, JSValueConst opts, const char* prop,
                    const SCEnumRow* rows, int def, int* out, const char* who) {
    char buf[40];
    int rc = opt_str(ctx, opts, prop, buf, sizeof(buf), "");
    if (rc < 0) return -1;
    *out = def;
    if (rc == 0) return 0;
    for (int i = 0; rows[i].name; i++) {
        if (strcmp(rows[i].name, buf) == 0) { *out = rows[i].code; return 1; }
    }
    JS_ThrowRangeError(ctx, "%s: invalid %s: %s", who, prop, buf);
    return -1;
}

/* 3값 불리언 - 없으면 -1. */
static int opt_bool_tri(JSContext* ctx, JSValueConst opts, const char* prop, int* out) {
    *out = -1;
    if (!JS_IsObject(opts)) return 0;
    JSValue v = JS_GetPropertyStr(ctx, opts, prop);
    if (JS_IsException(v)) return -1;
    if (!JS_IsUndefined(v)) *out = JS_ToBool(ctx, v) ? 1 : 0;
    JS_FreeValue(ctx, v);
    return 0;
}

static int64_t sc_floordiv(int64_t a, int64_t b) {
    int64_t q = a / b;
    if ((a % b) != 0 && ((a < 0) != (b < 0))) q--;
    return q;
}

static int64_t sc_floormod(int64_t a, int64_t b) { return a - sc_floordiv(a, b) * b; }

/* 그레고리력 날수 <-> 연월일 (Howard Hinnant). 1970-01-01 = 0 일. */
static void civil_from_days(int64_t z, int64_t* y, int* m, int* d) {
    z += 719468;
    int64_t era = sc_floordiv(z, 146097);
    int64_t doe = z - era * 146097;
    int64_t yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    int64_t yy  = yoe + era * 400;
    int64_t doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    int64_t mp  = (5 * doy + 2) / 153;
    int64_t dd  = doy - (153 * mp + 2) / 5 + 1;
    int64_t mm  = mp + (mp < 10 ? 3 : -9);
    *y = yy + ((mm <= 2) ? 1 : 0);
    *m = (int)mm;
    *d = (int)dd;
}

static int64_t days_from_civil(int64_t y, int m, int d) {
    if (m <= 2) y -= 1;
    int64_t era = sc_floordiv(y, 400);
    int64_t yoe = y - era * 400;
    int64_t doy = (153 * (m + ((m > 2) ? -3 : 9)) + 2) / 5 + d - 1;
    int64_t doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    return era * 146097 + doe - 719468;
}

typedef struct {
    int64_t year;          /* 천문학적 연도 - 0 = 기원전 1년 */
    int mon, day, wday, hour, min, sec, ms;
} SCCivil;

static void civil_from_ms(int64_t ms, SCCivil* c) {
    int64_t days = sc_floordiv(ms, 86400000);
    int64_t rem  = ms - days * 86400000;
    civil_from_days(days, &c->year, &c->mon, &c->day);
    c->wday = (int)sc_floormod(days + 4, 7);      /* 1970-01-01 = 목요일 */
    c->hour = (int)(rem / 3600000); rem %= 3600000;
    c->min  = (int)(rem / 60000);   rem %= 60000;
    c->sec  = (int)(rem / 1000);
    c->ms   = (int)(rem % 1000);
}

/* 이 PC 의 표준 시간대가 그 순간에 갖는 UTC 오프셋(분).
   주의: SystemTimeToTzSpecificLocalTime 은 <현재 등록된> DST 규칙을 과거에도 적용한다.
     폴백에만 쓰므로 그 근사를 받아들인다(ICU 가 있으면 여기 오지 않는다). */
static int system_offset_minutes(int64_t utc_ms) {
    SCCivil c;
    civil_from_ms(utc_ms, &c);
    if (c.year < 1601 || c.year > 30000) return 0;

    SYSTEMTIME u, l;
    memset(&u, 0, sizeof(u));
    memset(&l, 0, sizeof(l));
    u.wYear = (WORD)c.year;
    u.wMonth = (WORD)c.mon;
    u.wDay = (WORD)c.day;
    u.wDayOfWeek = (WORD)c.wday;
    u.wHour = (WORD)c.hour;
    u.wMinute = (WORD)c.min;
    u.wSecond = (WORD)c.sec;
    u.wMilliseconds = (WORD)c.ms;
    if (!SystemTimeToTzSpecificLocalTime(NULL, &u, &l)) return 0;

    int64_t du = days_from_civil(c.year, c.mon, c.day) * 1440 + c.hour * 60 + c.min;
    int64_t dl = days_from_civil(l.wYear, l.wMonth, l.wDay) * 1440 + l.wHour * 60 + l.wMinute;
    return (int)(dl - du);
}

/* ======================================================================
 *  Intl.DateTimeFormat
 * ====================================================================== */

enum { DF_NONE = 0, DF_NUMERIC, DF_2DIGIT, DF_NARROW, DF_SHORT, DF_LONG,
       DF_SHORTOFF, DF_LONGOFF, DF_SHORTGEN, DF_LONGGEN };

static const char* const DF_NAME[] = {
    "", "numeric", "2-digit", "narrow", "short", "long",
    "shortOffset", "longOffset", "shortGeneric", "longGeneric"
};

enum { DS_NONE = 0, DS_FULL, DS_LONG, DS_MEDIUM, DS_SHORT };
static const char* const DS_NAME[] = { "", "full", "long", "medium", "short" };
static const int DS_ICU[] = { SC_UDAT_NONE, SC_UDAT_FULL, SC_UDAT_LONG, SC_UDAT_MEDIUM, SC_UDAT_SHORT };

enum { TZK_UTC = 0, TZK_SYSTEM, TZK_FIXED, TZK_NAMED };

/* ToDateTimeOptions 의 required/defaults */
enum { DTR_DATE = 1, DTR_TIME = 2, DTR_ANY = 3 };

static const SCEnumRow ROW_NUM2[]   = { {"numeric",DF_NUMERIC}, {"2-digit",DF_2DIGIT}, {NULL,0} };
static const SCEnumRow ROW_NSL[]    = { {"narrow",DF_NARROW}, {"short",DF_SHORT}, {"long",DF_LONG}, {NULL,0} };
static const SCEnumRow ROW_MONTH[]  = { {"numeric",DF_NUMERIC}, {"2-digit",DF_2DIGIT}, {"narrow",DF_NARROW},
                                        {"short",DF_SHORT}, {"long",DF_LONG}, {NULL,0} };
static const SCEnumRow ROW_TZN[]    = { {"short",DF_SHORT}, {"long",DF_LONG},
                                        {"shortOffset",DF_SHORTOFF}, {"longOffset",DF_LONGOFF},
                                        {"shortGeneric",DF_SHORTGEN}, {"longGeneric",DF_LONGGEN}, {NULL,0} };
static const SCEnumRow ROW_STYLE[]  = { {"full",DS_FULL}, {"long",DS_LONG}, {"medium",DS_MEDIUM},
                                        {"short",DS_SHORT}, {NULL,0} };
static const SCEnumRow ROW_HC[]     = { {"h11",0}, {"h12",1}, {"h23",2}, {"h24",3}, {NULL,0} };

typedef struct SCDateFmt {
    SCUDateFormat*         fmt;
    SCUDateIntervalFormat* itv;
    int  owns;
    int  use_icu;
    int  itv_failed;

    char locale[96];
    char icu_locale[192];
    char calendar[32];
    char numbering[16];
    char timezone[96];         /* resolvedOptions().timeZone */
    char tz_icu[96];           /* ICU 에 넘기는 zone id */
    int  tz_kind;
    int  tz_offset_min;        /* TZK_FIXED 일 때 */

    int  date_style, time_style;
    int  weekday, era, year, month, day, dayperiod, hour, minute, second, tzname;
    int  frac;
    int  has_hour12, hour12;
    int  hour_cycle;           /* -1 미지정 - 아니면 0 h11 / 1 h12 / 2 h23 / 3 h24 */

    char skeleton[160];
    char pattern[288];
    int  lang_ko;
} SCDateFmt;

/* ---- 표준 시간대 ---- */

typedef struct { const char* win; const char* iana; } SCWinTz;

/* 주의: ICU 가 없을 때만 쓴다. 온 세상 표를 들고 있을 이유는 없고, 없으면 오프셋으로
   이름을 대신한다(시간 계산은 어느 쪽이든 윈도우가 하므로 정확하다). */
static const SCWinTz WINTZ[] = {
    {"Korea Standard Time", "Asia/Seoul"},
    {"Tokyo Standard Time", "Asia/Tokyo"},
    {"China Standard Time", "Asia/Shanghai"},
    {"Taipei Standard Time", "Asia/Taipei"},
    {"Singapore Standard Time", "Asia/Singapore"},
    {"India Standard Time", "Asia/Kolkata"},
    {"UTC", "UTC"},
    {"GMT Standard Time", "Europe/London"},
    {"W. Europe Standard Time", "Europe/Berlin"},
    {"Romance Standard Time", "Europe/Paris"},
    {"Central Europe Standard Time", "Europe/Budapest"},
    {"Central European Standard Time", "Europe/Warsaw"},
    {"Russian Standard Time", "Europe/Moscow"},
    {"Eastern Standard Time", "America/New_York"},
    {"Central Standard Time", "America/Chicago"},
    {"Mountain Standard Time", "America/Denver"},
    {"Pacific Standard Time", "America/Los_Angeles"},
    {"AUS Eastern Standard Time", "Australia/Sydney"},
    {NULL, NULL}
};

static int tz_is_utc_alias(const char* s) {
    return _stricmp(s, "UTC") == 0 || _stricmp(s, "GMT") == 0 ||
           _stricmp(s, "Etc/UTC") == 0 || _stricmp(s, "Etc/GMT") == 0 ||
           _stricmp(s, "Z") == 0 || _stricmp(s, "Universal") == 0 ||
           _stricmp(s, "Zulu") == 0;
}

/* "+09:00" / "+0900" / "+09" -> 분. 오프셋 꼴이 아니면 0. */
static int tz_parse_offset(const char* s, int* out) {
    if (*s != '+' && *s != '-') return 0;
    int sign = (*s == '-') ? -1 : 1;
    const char* p = s + 1;
    int h = 0, m = 0, nd = 0;
    while (p[nd] >= '0' && p[nd] <= '9') nd++;
    if (nd == 2) {
        h = (p[0] - '0') * 10 + (p[1] - '0');
        p += 2;
        if (*p == ':') p++;
        if (p[0] >= '0' && p[0] <= '9' && p[1] >= '0' && p[1] <= '9') { m = (p[0] - '0') * 10 + (p[1] - '0'); p += 2; }
    } else if (nd == 4) {
        h = (p[0] - '0') * 10 + (p[1] - '0');
        m = (p[2] - '0') * 10 + (p[3] - '0');
        p += 4;
    } else {
        return 0;
    }
    if (*p) return 0;
    if (h > 23 || m > 59) return 0;
    *out = sign * (h * 60 + m);
    return 1;
}

static void tz_offset_to_name(int off, char* out, size_t cap) {
    int a = off < 0 ? -off : off;
    snprintf(out, cap, "%c%02d:%02d", off < 0 ? '-' : '+', a / 60, a % 60);
}

/* 이 PC 의 기본 시간대 이름(폴백 전용). */
static void fallback_default_tz_name(char* out, size_t cap) {
    DYNAMIC_TIME_ZONE_INFORMATION dtz;
    memset(&dtz, 0, sizeof(dtz));
    out[0] = 0;
    if (GetDynamicTimeZoneInformation(&dtz) != TIME_ZONE_ID_INVALID && dtz.TimeZoneKeyName[0]) {
        char key[160];
        key[0] = 0;
        WideCharToMultiByte(CP_UTF8, 0, dtz.TimeZoneKeyName, -1, key, (int)sizeof(key), NULL, NULL);
        for (int i = 0; WINTZ[i].win; i++) {
            if (_stricmp(WINTZ[i].win, key) == 0) { sc_strlcpy(out, WINTZ[i].iana, cap); return; }
        }
    }
    /* 표에 없으면 <지금> 오프셋으로 이름을 짓는다 - 계산은 그래도 DST 를 따른다. */
    tz_offset_to_name(system_offset_minutes((int64_t)time(NULL) * 1000), out, cap);
}

/* ICU 의 표준 시간대 목록에서 대소문자 무시로 찾는다(‘asia/seoul’ 을 받으려고). */
static int tz_find_ci(const char* want, char* out, size_t cap) {
    const SCIcuApi* a = &g_icu;
    if (!a->ucal_openTimeZones || !a->uenum_next || !a->uenum_close) return 0;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUEnumeration* e = a->ucal_openTimeZones(&ec);
    if (SC_U_FAILURE(ec) || !e) return 0;
    int found = 0;
    for (;;) {
        ec = SC_U_ZERO_ERROR;
        const char* s = a->uenum_next(e, NULL, &ec);
        if (SC_U_FAILURE(ec) || !s) break;
        if (_stricmp(s, want) == 0) { sc_strlcpy(out, s, cap); found = 1; break; }
    }
    a->uenum_close(e);
    return found;
}

/* 0 = 성공. -1 = 모르는 시간대(호출자가 RangeError). */
static int dtf_resolve_tz(SCDateFmt* d, const char* req) {
    const SCIcuApi* a = icu();
    d->tz_offset_min = 0;

    if (!req || !*req) {
        if (a->has_datefmt) {
            SCUChar u[128];
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            int32_t n = a->ucal_getDefaultTimeZone(u, 128, &ec);
            if (!SC_U_FAILURE(ec) && n > 0 && u16_to_u8(u, n, d->timezone, (int32_t)sizeof(d->timezone))) {
                sc_strlcpy(d->tz_icu, d->timezone, sizeof(d->tz_icu));
                d->tz_kind = TZK_NAMED;
                return 0;
            }
        }
        fallback_default_tz_name(d->timezone, sizeof(d->timezone));
        sc_strlcpy(d->tz_icu, d->timezone, sizeof(d->tz_icu));
        d->tz_kind = TZK_SYSTEM;
        return 0;
    }

    if (tz_is_utc_alias(req)) {
        sc_strlcpy(d->timezone, "UTC", sizeof(d->timezone));
        sc_strlcpy(d->tz_icu, "UTC", sizeof(d->tz_icu));
        d->tz_kind = TZK_UTC;
        return 0;
    }

    int off = 0;
    if (tz_parse_offset(req, &off)) {
        tz_offset_to_name(off, d->timezone, sizeof(d->timezone));
        int aoff = off < 0 ? -off : off;
        snprintf(d->tz_icu, sizeof(d->tz_icu), "GMT%c%02d:%02d", off < 0 ? '-' : '+', aoff / 60, aoff % 60);
        d->tz_kind = TZK_FIXED;
        d->tz_offset_min = off;
        return 0;
    }

    if (!a->has_datefmt) {
        /* ICU 없음 - 이 PC 의 시간대 이름 하나만 더 받는다. */
        char sys[96];
        fallback_default_tz_name(sys, sizeof(sys));
        if (_stricmp(sys, req) == 0) {
            sc_strlcpy(d->timezone, sys, sizeof(d->timezone));
            sc_strlcpy(d->tz_icu, sys, sizeof(d->tz_icu));
            d->tz_kind = TZK_SYSTEM;
            return 0;
        }
        return -1;
    }

    SCUChar uin[160], uout[160];
    int32_t ulen = 0;
    if (!u8_to_u16(req, uin, 160, &ulen)) return -1;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUBool isSys = 0;
    int32_t n = a->ucal_getCanonicalTimeZoneID(uin, ulen, uout, 160, &isSys, &ec);
    if (!SC_U_FAILURE(ec) && isSys && n > 0 &&
        u16_to_u8(uout, n, d->timezone, (int32_t)sizeof(d->timezone))) {
        sc_strlcpy(d->tz_icu, d->timezone, sizeof(d->tz_icu));
        d->tz_kind = TZK_NAMED;
        return 0;
    }
    /* 대소문자만 다른 것은 받아 준다(Node 도 그렇다). */
    char hit[96];
    if (tz_find_ci(req, hit, sizeof(hit))) {
        ec = SC_U_ZERO_ERROR;
        if (u8_to_u16(hit, uin, 160, &ulen)) {
            n = a->ucal_getCanonicalTimeZoneID(uin, ulen, uout, 160, &isSys, &ec);
            if (!SC_U_FAILURE(ec) && n > 0) u16_to_u8(uout, n, hit, (int32_t)sizeof(hit));
        }
        sc_strlcpy(d->timezone, hit, sizeof(d->timezone));
        sc_strlcpy(d->tz_icu, hit, sizeof(d->tz_icu));
        d->tz_kind = TZK_NAMED;
        return 0;
    }
    return -1;
}

/* ---- 옵션 ---- */

static int is_locale_type_value(const char* s) {
    int seg = 0, len = 0;
    for (const char* p = s; ; p++) {
        if (*p == '-' || *p == 0) {
            if (len < 3 || len > 8) return 0;
            seg++;
            len = 0;
            if (!*p) break;
            continue;
        }
        if (!((*p >= 'a' && *p <= 'z') || (*p >= 'A' && *p <= 'Z') || (*p >= '0' && *p <= '9'))) return 0;
        len++;
    }
    return seg >= 1;
}

static int dtf_apply_options(JSContext* ctx, SCDateFmt* d, JSValueConst opts,
                             char* calopt, size_t calcap, char* nuopt, size_t nucap) {
    const char* who = "Intl.DateTimeFormat";

    if (opt_enum(ctx, opts, "weekday",   ROW_NSL,   DF_NONE, &d->weekday,   who) < 0) return -1;
    if (opt_enum(ctx, opts, "era",       ROW_NSL,   DF_NONE, &d->era,       who) < 0) return -1;
    if (opt_enum(ctx, opts, "year",      ROW_NUM2,  DF_NONE, &d->year,      who) < 0) return -1;
    if (opt_enum(ctx, opts, "month",     ROW_MONTH, DF_NONE, &d->month,     who) < 0) return -1;
    if (opt_enum(ctx, opts, "day",       ROW_NUM2,  DF_NONE, &d->day,       who) < 0) return -1;
    if (opt_enum(ctx, opts, "dayPeriod", ROW_NSL,   DF_NONE, &d->dayperiod, who) < 0) return -1;
    if (opt_enum(ctx, opts, "hour",      ROW_NUM2,  DF_NONE, &d->hour,      who) < 0) return -1;
    if (opt_enum(ctx, opts, "minute",    ROW_NUM2,  DF_NONE, &d->minute,    who) < 0) return -1;
    if (opt_enum(ctx, opts, "second",    ROW_NUM2,  DF_NONE, &d->second,    who) < 0) return -1;
    if (opt_enum(ctx, opts, "timeZoneName", ROW_TZN, DF_NONE, &d->tzname,   who) < 0) return -1;
    if (opt_enum(ctx, opts, "dateStyle", ROW_STYLE, DS_NONE, &d->date_style, who) < 0) return -1;
    if (opt_enum(ctx, opts, "timeStyle", ROW_STYLE, DS_NONE, &d->time_style, who) < 0) return -1;

    int fs = 0;
    int has_fs = opt_int(ctx, opts, "fractionalSecondDigits", &fs, 0);
    if (has_fs < 0) return -1;
    if (has_fs > 0) {
        if (fs < 1 || fs > 3) {
            JS_ThrowRangeError(ctx, "%s: fractionalSecondDigits는 1~3 이어야 합니다", who);
            return -1;
        }
        d->frac = fs;
    }

    if (opt_bool_tri(ctx, opts, "hour12", &d->hour12)) return -1;
    d->has_hour12 = (d->hour12 >= 0);

    int hc = -1;
    int rc = opt_enum(ctx, opts, "hourCycle", ROW_HC, -1, &hc, who);
    if (rc < 0) return -1;
    d->hour_cycle = hc;
    /* 주의: hour12 가 있으면 hourCycle 은 무시된다(ECMA-402). */
    if (d->has_hour12) d->hour_cycle = -1;

    if ((d->date_style || d->time_style) &&
        (d->weekday || d->era || d->year || d->month || d->day ||
         d->dayperiod || d->hour || d->minute || d->second || d->frac || d->tzname)) {
        JS_ThrowTypeError(ctx, "%s: dateStyle/timeStyle 은 개별 날짜 옵션과 함께 쓸 수 없습니다", who);
        return -1;
    }

    if (opt_str(ctx, opts, "calendar", calopt, calcap, "") < 0) return -1;
    if (calopt[0] && !is_locale_type_value(calopt)) {
        JS_ThrowRangeError(ctx, "%s: invalid calendar: %s", who, calopt);
        return -1;
    }
    if (opt_str(ctx, opts, "numberingSystem", nuopt, nucap, "") < 0) return -1;
    if (nuopt[0] && !is_locale_type_value(nuopt)) {
        JS_ThrowRangeError(ctx, "%s: invalid numberingSystem: %s", who, nuopt);
        return -1;
    }

    char tz[128];
    if (opt_str(ctx, opts, "timeZone", tz, sizeof(tz), "") < 0) return -1;
    if (dtf_resolve_tz(d, tz)) {
        JS_ThrowRangeError(ctx, "%s: invalid time zone: %s", who, tz);
        return -1;
    }
    return 0;
}

/* ToDateTimeOptions - 아무 필드도 안 주면 갈래마다 정해진 기본이 들어간다. */
static void dtf_apply_defaults(SCDateFmt* d, int required, int defaults) {
    int need = 1;
    if (d->date_style || d->time_style) need = 0;
    if (need && (required & DTR_DATE) && (d->weekday || d->year || d->month || d->day)) need = 0;
    if (need && (required & DTR_TIME) &&
        (d->dayperiod || d->hour || d->minute || d->second || d->frac)) need = 0;
    if (!need) return;
    if (defaults & DTR_DATE) {
        d->year = DF_NUMERIC;
        d->month = DF_NUMERIC;
        d->day = DF_NUMERIC;
    }
    if (defaults & DTR_TIME) {
        d->hour = DF_NUMERIC;
        d->minute = DF_NUMERIC;
        d->second = DF_NUMERIC;
    }
}

/* ---- 스켈레톤 ---- */

static void sk_rep(char* sk, size_t cap, char c, int n) {
    size_t len = strlen(sk);
    for (int i = 0; i < n && len + 1 < cap; i++) sk[len++] = c;
    sk[len] = 0;
}

static const char* const HC_NAME[4] = { "h11", "h12", "h23", "h24" };

/* hour12:true 가 뜻하는 12시제가 h11 인 지역인가.
   주의: CLDR supplemental 의 timeData 에서 12시제로 K(h11)를 쓰는 지역은 일본뿐이고
     나머지는 h(h12)다. 「기본 시각체계가 h11/h23 이면 h11」이라는 옛 사양 문구를
     그대로 옮기면 de-DE·ja-JP 가 둘 다 h11 로 떨어진다(Node 는 h12·h11).
   주의: CLDR 의 'C'(로케일이 선호하는 12시제) 스켈레톤 문자로 ICU 에게 맡겨 보았으나,
     ICU 72 의 udatpg_getBestPattern 은 그것을 'j' 와 같게 다뤄 쓸 수 없었다(실측). */
static int tag_prefers_h11(const char* tag) {
    const char* p = strchr(tag, '-');
    while (p) {
        const char* q = p + 1;
        size_t n = 0;
        while (q[n] && q[n] != '-') n++;
        if (n == 1) break;                       /* 싱글턴 - 여기부터는 확장이다 */
        if (n == 2 && isalpha((unsigned char)q[0]) && isalpha((unsigned char)q[1])) {
            return (toupper((unsigned char)q[0]) == 'J' && toupper((unsigned char)q[1]) == 'P');
        }
        p = q[n] ? q + n : NULL;
    }
    char lang[16];
    tag_language(tag, lang, sizeof(lang));
    return strcmp(lang, "ja") == 0;
}

/* 스켈레톤의 시각 문자를 'j'(로케일이 고른다)로 되돌리고 오전/오후 표시는 덜어 낸다.
   주의: ICU-20437 — 스켈레톤에 'a'/'b'/'B' 가 남아 있으면 시각 체계를 바꿔도 오전/오후가
     따라붙는다. 그 유무는 시각 문자가 정하므로 여기서 지우는 것이 맞다(V8 도 같다). */
static void skeleton_reset_hour(char* sk, size_t cap) {
    char out[192];
    size_t j = 0;
    for (size_t i = 0; sk[i] && j + 1 < sizeof(out); i++) {
        char c = sk[i];
        if (c == 'h' || c == 'H' || c == 'K' || c == 'k' || c == 'C') { out[j++] = 'j'; continue; }
        if (c == 'a' || c == 'b' || c == 'B') continue;
        out[j++] = c;
    }
    out[j] = 0;
    sc_strlcpy(sk, out, cap);
}

/* 요청한 옵션 -> CLDR 스켈레톤. hourch 는 시각 문자('j' = ICU 가 고른다). */
static void dtf_build_skeleton(const SCDateFmt* d, char hourch, char* sk, size_t cap) {
    sk[0] = 0;
    if (d->era == DF_SHORT)       sk_rep(sk, cap, 'G', 1);
    else if (d->era == DF_LONG)   sk_rep(sk, cap, 'G', 4);
    else if (d->era == DF_NARROW) sk_rep(sk, cap, 'G', 5);

    if (d->year == DF_NUMERIC)     sk_rep(sk, cap, 'y', 1);
    else if (d->year == DF_2DIGIT) sk_rep(sk, cap, 'y', 2);

    switch (d->month) {
    case DF_NUMERIC: sk_rep(sk, cap, 'M', 1); break;
    case DF_2DIGIT:  sk_rep(sk, cap, 'M', 2); break;
    case DF_SHORT:   sk_rep(sk, cap, 'M', 3); break;
    case DF_LONG:    sk_rep(sk, cap, 'M', 4); break;
    case DF_NARROW:  sk_rep(sk, cap, 'M', 5); break;
    default: break;
    }

    if (d->day == DF_NUMERIC)     sk_rep(sk, cap, 'd', 1);
    else if (d->day == DF_2DIGIT) sk_rep(sk, cap, 'd', 2);

    if (d->weekday == DF_SHORT)       sk_rep(sk, cap, 'E', 3);
    else if (d->weekday == DF_LONG)   sk_rep(sk, cap, 'E', 4);
    else if (d->weekday == DF_NARROW) sk_rep(sk, cap, 'E', 5);

    if (d->dayperiod == DF_SHORT)       sk_rep(sk, cap, 'B', 1);
    else if (d->dayperiod == DF_LONG)   sk_rep(sk, cap, 'B', 4);
    else if (d->dayperiod == DF_NARROW) sk_rep(sk, cap, 'B', 5);

    if (d->hour) sk_rep(sk, cap, hourch, d->hour == DF_2DIGIT ? 2 : 1);
    if (d->minute) sk_rep(sk, cap, 'm', d->minute == DF_2DIGIT ? 2 : 1);
    if (d->second) sk_rep(sk, cap, 's', d->second == DF_2DIGIT ? 2 : 1);
    if (d->frac) sk_rep(sk, cap, 'S', d->frac);

    switch (d->tzname) {
    case DF_SHORT:     sk_rep(sk, cap, 'z', 1); break;
    case DF_LONG:      sk_rep(sk, cap, 'z', 4); break;
    case DF_SHORTOFF:  sk_rep(sk, cap, 'O', 1); break;
    case DF_LONGOFF:   sk_rep(sk, cap, 'O', 4); break;
    case DF_SHORTGEN:  sk_rep(sk, cap, 'v', 1); break;
    case DF_LONGGEN:   sk_rep(sk, cap, 'v', 4); break;
    default: break;
    }
}

/* 패턴에서 시각 문자를 찾아 실제 시각 체계를 돌려준다. 없으면 -1. */
static int pattern_hour_cycle(const char* p) {
    int q = 0;
    for (; *p; p++) {
        if (*p == '\'') { q = !q; continue; }
        if (q) continue;
        if (*p == 'K') return 0;
        if (*p == 'h') return 1;
        if (*p == 'H') return 2;
        if (*p == 'k') return 3;
    }
    return -1;
}

/* dateStyle/timeStyle 로 얻은 패턴의 시각 문자를 바꾼다(hour12/hourCycle 지원).
   주의: 12시제 <-> 24시제 사이를 오갈 때는 오전/오후 표시('a')도 함께 넣고 뺀다 —
     안 그러면 24시제인데 'PM' 이 남거나 12시제인데 오전/오후가 사라진다. */
static void pattern_force_hour_cycle(char* pat, size_t cap, int hc) {
    char want = (hc == 0) ? 'K' : (hc == 1) ? 'h' : (hc == 2) ? 'H' : 'k';
    int want12 = (hc == 0 || hc == 1);
    int q = 0, has_a = 0, had_hour = 0;

    for (char* p = pat; *p; p++) {
        if (*p == '\'') { q = !q; continue; }
        if (q) continue;
        if (*p == 'K' || *p == 'h' || *p == 'H' || *p == 'k') { *p = want; had_hour = 1; }
        else if (*p == 'a' || *p == 'b' || *p == 'B') has_a = 1;
    }
    if (!had_hour) return;

    if (want12 && !has_a) {
        sc_cat(pat, cap, " a");
        return;
    }
    if (!want12 && has_a) {
        /* 'a' 런과 붙어 있는 공백 하나를 함께 지운다. */
        char out[288];
        size_t j = 0;
        q = 0;
        for (size_t i = 0; pat[i] && j + 1 < sizeof(out); i++) {
            char c = pat[i];
            if (c == '\'') { q = !q; out[j++] = c; continue; }
            if (!q && (c == 'a' || c == 'b' || c == 'B')) {
                while (pat[i + 1] == c) i++;
                if (j > 0 && out[j - 1] == ' ') j--;
                else if (pat[i + 1] == ' ') i++;
                continue;
            }
            out[j++] = c;
        }
        out[j] = 0;
        sc_strlcpy(pat, out, cap);
    }
}

/* 주의: ICU-20437 — 스켈레톤에 시각 문자와 'B'(유연 오전/오후)를 함께 넣으면 ICU 72 는
   B 를 버리고 고정 'a'(오전/오후)를 쓴다. dayPeriod 를 요청했으면 패턴의 'a' 를 그
   폭의 'B' 로 되돌린다 — 안 하면 en 의 «6 in the morning» 이 «6 AM» 으로 나오고
   resolvedOptions 에서도 dayPeriod 가 사라진다. */
static void pattern_fix_dayperiod(char* pat, size_t cap, int dp) {
    if (strchr(pat, 'B') || strchr(pat, 'b')) return;
    int n = (dp == DF_LONG) ? 4 : (dp == DF_NARROW) ? 5 : 1;
    char out[320];
    size_t j = 0;
    int q = 0, done = 0;
    for (size_t i = 0; pat[i] && j + 8 < sizeof(out); i++) {
        char c = pat[i];
        if (c == '\'') { q = !q; out[j++] = c; continue; }
        if (!q && c == 'a' && !done) {
            while (pat[i + 1] == 'a') i++;
            for (int k = 0; k < n; k++) out[j++] = 'B';
            done = 1;
            continue;
        }
        out[j++] = c;
    }
    out[j] = 0;
    if (done) sc_strlcpy(pat, out, cap);
}

/* 패턴을 읽어 resolvedOptions 가 답할 값을 되돌린다(ICU 가 실제로 준 것). */
static void dtf_read_pattern(SCDateFmt* d) {
    const char* p = d->pattern;
    d->weekday = d->era = d->year = d->month = d->day = DF_NONE;
    d->dayperiod = d->hour = d->minute = d->second = d->tzname = DF_NONE;
    d->frac = 0;

    int q = 0;
    while (*p) {
        if (*p == '\'') { q = !q; p++; continue; }
        if (q || !((*p >= 'a' && *p <= 'z') || (*p >= 'A' && *p <= 'Z'))) { p++; continue; }
        char c = *p;
        int n = 0;
        while (p[n] == c) n++;
        p += n;
        switch (c) {
        case 'G': d->era = (n <= 3) ? DF_SHORT : (n == 4) ? DF_LONG : DF_NARROW; break;
        case 'y': case 'Y': case 'u': case 'U': case 'r':
            d->year = (n == 2) ? DF_2DIGIT : DF_NUMERIC; break;
        case 'M': case 'L':
            d->month = (n == 1) ? DF_NUMERIC : (n == 2) ? DF_2DIGIT :
                       (n == 3) ? DF_SHORT : (n == 4) ? DF_LONG : DF_NARROW; break;
        case 'd': d->day = (n == 2) ? DF_2DIGIT : DF_NUMERIC; break;
        case 'E': case 'c': case 'e':
            d->weekday = (n <= 3) ? DF_SHORT : (n == 4) ? DF_LONG : (n == 5) ? DF_NARROW : DF_SHORT; break;
        case 'b': case 'B':
            d->dayperiod = (n <= 3) ? DF_SHORT : (n == 4) ? DF_LONG : DF_NARROW; break;
        case 'h': case 'H': case 'K': case 'k':
            d->hour = (n == 2) ? DF_2DIGIT : DF_NUMERIC;
            d->hour_cycle = (c == 'K') ? 0 : (c == 'h') ? 1 : (c == 'H') ? 2 : 3;
            break;
        case 'm': d->minute = (n == 2) ? DF_2DIGIT : DF_NUMERIC; break;
        case 's': d->second = (n == 2) ? DF_2DIGIT : DF_NUMERIC; break;
        case 'S': d->frac = (n > 3) ? 3 : n; break;
        case 'z': d->tzname = (n <= 3) ? DF_SHORT : DF_LONG; break;
        case 'O': d->tzname = (n == 1) ? DF_SHORTOFF : DF_LONGOFF; break;
        case 'v': d->tzname = (n == 1) ? DF_SHORTGEN : DF_LONGGEN; break;
        case 'V': d->tzname = (n == 4) ? DF_LONGGEN : DF_SHORTGEN; break;
        case 'X': case 'x': d->tzname = DF_SHORTOFF; break;
        default: break;
        }
    }
}

/* ICU 로케일 id 에 키워드를 얹는다(@calendar=... 등). */
static void icu_loc_set_keyword(char* loc, size_t cap, const char* key, const char* bcp47val) {
    const SCIcuApi* a = &g_icu;
    if (!bcp47val || !*bcp47val || !a->uloc_setKeywordValue) return;
    const char* legacy = bcp47val;
    if (a->uloc_toLegacyType) {
        const char* t = a->uloc_toLegacyType(key, bcp47val);
        if (t && *t) legacy = t;
    }
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    a->uloc_setKeywordValue(key, legacy, loc, (int32_t)cap, &ec);
}

/* 주의: ECMAScript 의 달력은 <외삽 그레고리력>이다 — 1582-10-15 이전에도 그레고리력 규칙을
   그대로 쓴다. ICU 의 GregorianCalendar 는 그 전을 율리우스력으로 셈해, 기원전 44년
   3월 15일이 3월 17일로 나온다(실측, Node 는 3월 15일). 전환일을 시간의 시작으로
   밀어 두어야 같은 답이 된다. 그레고리력이 아닌 달력에서는 ICU 가 이 호출을 거절하고,
   그것이 맞는 동작이라 오류를 무시한다. */
static void dtf_make_proleptic(const SCIcuApi* a, SCUDateFormat* f) {
    if (!a->udat_getCalendar || !a->ucal_clone || !a->ucal_setGregorianChange ||
        !a->udat_setCalendar || !a->ucal_close) return;
    const SCUCalendar* cal = a->udat_getCalendar(f);
    if (!cal) return;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUCalendar* c2 = a->ucal_clone(cal, &ec);
    if (SC_U_FAILURE(ec) || !c2) return;
    ec = SC_U_ZERO_ERROR;
    a->ucal_setGregorianChange(c2, -184303902528000000.0, &ec);   /* Calendar::MIN_MILLIS */
    if (!SC_U_FAILURE(ec)) a->udat_setCalendar(f, c2);
    a->ucal_close(c2);
}

static void dtf_release(SCDateFmt* d) {
    if (d->itv && g_icu.udtitvfmt_close) g_icu.udtitvfmt_close(d->itv);
    d->itv = NULL;
    if (!d->owns) return;
    if (d->fmt && g_icu.udat_close) g_icu.udat_close(d->fmt);
    d->fmt = NULL;
}

/* ICU 로 UDateFormat 을 연다. 실패하면 use_icu = 0 으로 남고 폴백이 답한다. */
static void dtf_open(SCDateFmt* d, const char* req_tag, const char* calopt, const char* nuopt, int cached) {
    const SCIcuApi* a = icu();
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    d->lang_ko = (strcmp(lang, "ko") == 0);
    sc_strlcpy(d->locale, req_tag, sizeof(d->locale));
    sc_strlcpy(d->calendar, "gregory", sizeof(d->calendar));
    sc_strlcpy(d->numbering, "latn", sizeof(d->numbering));
    d->owns = 1;
    d->use_icu = 0;

    if (!a->has_datefmt) {
        sc_strlcpy(d->locale, d->lang_ko ? "ko" : (lang[0] ? lang : "en"), sizeof(d->locale));
        if (calopt && *calopt) sc_strlcpy(d->calendar, calopt, sizeof(d->calendar));
        if (nuopt && *nuopt) sc_strlcpy(d->numbering, nuopt, sizeof(d->numbering));
        if (d->hour_cycle < 0) {
            if (d->has_hour12) d->hour_cycle = d->hour12 ? 1 : 2;
            else d->hour_cycle = 1;              /* ko/en 기본은 12시제 */
        }
        return;
    }

    if (!tag_to_icu_locale(req_tag, d->icu_locale, sizeof(d->icu_locale)))
        sc_strlcpy(d->icu_locale, req_tag, sizeof(d->icu_locale));
    icu_loc_set_keyword(d->icu_locale, sizeof(d->icu_locale), "calendar", calopt);
    icu_loc_set_keyword(d->icu_locale, sizeof(d->icu_locale), "numbers", nuopt);

    /* 주의: 시각 체계는 스켈레톤이 아니라 <로케일 키워드>로 넘긴다(@hours=h23).
       스켈레톤의 시각 문자를 직접 박으면 ICU 가 패턴을 만들 때 오전/오후 자리를
       모른다 — ja 의 24시제 패턴에는 그 자리가 없어서, 12시제로 되돌릴 때 «6:04 午前»
       처럼 뒤에 붙는다(Node 는 «午前6:04»). 키워드로 주면 udat_open(스타일)도
       udatpg(스켈레톤)도 그 로케일의 12시제 패턴을 통째로 골라 온다. */
    int hc = d->hour_cycle;              /* 명시적 hourCycle */
    if (d->has_hour12) hc = d->hour12 ? (tag_prefers_h11(req_tag) ? 0 : 1) : 2;
    if (hc >= 0) icu_loc_set_keyword(d->icu_locale, sizeof(d->icu_locale), "hours", HC_NAME[hc]);

    SCUChar utz[128];
    int32_t utzlen = 0;
    u8_to_u16(d->tz_icu, utz, 128, &utzlen);

    char ckey[SC_CACHE_KEY];
    if (cached) {
        if (d->date_style || d->time_style) {
            snprintf(ckey, sizeof(ckey), "%s\n%s\nS%d%d", d->icu_locale, d->tz_icu,
                     d->date_style, d->time_style);
        } else {
            dtf_build_skeleton(d, 'j', d->skeleton, sizeof(d->skeleton));
            snprintf(ckey, sizeof(ckey), "%s\n%s\nK%s", d->icu_locale, d->tz_icu, d->skeleton);
        }
        void* h1 = NULL;
        if (cache_find(CK_DATE, ckey, &h1, NULL)) {
            d->fmt = h1;
            d->use_icu = 1;
            d->owns = 0;
            return;
        }
    }

    SCUDatePatternGen* dtpg = NULL;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUDateFormat* f = NULL;
    SCUChar upat[320];
    SCUChar usk[192];
    char sk[192];

    if (d->date_style || d->time_style) {
        f = a->udat_open(DS_ICU[d->time_style], DS_ICU[d->date_style], d->icu_locale,
                         utzlen ? utz : NULL, utzlen, NULL, 0, &ec);
        if (SC_U_FAILURE(ec)) f = NULL;

        /* 주의: udat_open(스타일)은 @hours 키워드를 보지 않는다(ICU 72 실측) — 스타일 패턴을
           스켈레톤으로 되돌려 시각 문자를 'j' 로 비우고 최적 패턴을 다시 받는다. 그래야
           그 로케일이 정한 12시제 패턴을 통째로 고른다(ja: «午前6:04:05»).
           주의: 여기서는 시각 폭을 맞추지 않는다 — 스타일이 정한 폭(en-US 의 HH)을 살린다. */
        if (f && hc >= 0 && d->time_style && a->udatpg_getSkeleton) {
            ec = SC_U_ZERO_ERROR;
            int32_t n = a->udat_toPattern(f, 0, upat, 320, &ec);
            if (!SC_U_FAILURE(ec) && n > 0) {
                ec = SC_U_ZERO_ERROR;
                dtpg = a->udatpg_open(d->icu_locale, &ec);
                if (SC_U_FAILURE(ec)) dtpg = NULL;
                if (dtpg) {
                    ec = SC_U_ZERO_ERROR;
                    int32_t m = a->udatpg_getSkeleton(NULL, upat, n, usk, 192, &ec);
                    if (!SC_U_FAILURE(ec) && m > 0 && u16_to_u8(usk, m, sk, (int32_t)sizeof(sk))) {
                        skeleton_reset_hour(sk, sizeof(sk));
                        int32_t s2 = 0;
                        u8_to_u16(sk, usk, 192, &s2);
                        ec = SC_U_ZERO_ERROR;
                        int32_t k = a->udatpg_getBestPattern(dtpg, usk, s2, upat, 320, &ec);
                        if (!SC_U_FAILURE(ec) && k > 0) {
                            ec = SC_U_ZERO_ERROR;
                            SCUDateFormat* f2 = a->udat_open(SC_UDAT_PATTERN, SC_UDAT_PATTERN, d->icu_locale,
                                                             utzlen ? utz : NULL, utzlen, upat, k, &ec);
                            if (!SC_U_FAILURE(ec) && f2) { a->udat_close(f); f = f2; }
                            else if (f2) a->udat_close(f2);
                        }
                    }
                }
            }
        }
    } else {
        ec = SC_U_ZERO_ERROR;
        dtpg = a->udatpg_open(d->icu_locale, &ec);
        if (SC_U_FAILURE(ec)) dtpg = NULL;
        if (!d->skeleton[0]) dtf_build_skeleton(d, 'j', d->skeleton, sizeof(d->skeleton));
        if (dtpg) {
            int32_t sklen = 0;
            u8_to_u16(d->skeleton, usk, 192, &sklen);
            ec = SC_U_ZERO_ERROR;
            int32_t n;
            /* 주의: 요청한 시각 필드 폭(h vs hh)을 ICU 가 제 마음대로 넓히지 않게 한다. */
            if (a->udatpg_getBestPatternWithOptions) {
                n = a->udatpg_getBestPatternWithOptions(dtpg, usk, sklen,
                                                        SC_UDATPG_MATCH_HOUR_FIELD_LENGTH, upat, 320, &ec);
            } else {
                n = a->udatpg_getBestPattern(dtpg, usk, sklen, upat, 320, &ec);
            }
            if (!SC_U_FAILURE(ec) && n > 0 && n < 320) {
                ec = SC_U_ZERO_ERROR;
                f = a->udat_open(SC_UDAT_PATTERN, SC_UDAT_PATTERN, d->icu_locale,
                                 utzlen ? utz : NULL, utzlen, upat, n, &ec);
                if (SC_U_FAILURE(ec)) f = NULL;
            }
        }
    }

    /* 패턴 손질 — 바뀐 것이 있을 때만 다시 연다.
       (1) @hours 를 못 알아듣는 ICU 를 위한 안전망: 시각 문자를 요청대로 맞춘다.
       (2) dayPeriod 되살리기 (아래 주석 참조). */
    if (f && (hc >= 0 || (d->dayperiod && d->hour))) {
        ec = SC_U_ZERO_ERROR;
        int32_t n = a->udat_toPattern(f, 0, upat, 320, &ec);
        char pat[320];
        if (!SC_U_FAILURE(ec) && n > 0 && u16_to_u8(upat, n, pat, (int32_t)sizeof(pat))) {
            char before[320];
            sc_strlcpy(before, pat, sizeof(before));
            if (hc >= 0) pattern_force_hour_cycle(pat, sizeof(pat), hc);
            if (d->dayperiod && d->hour) pattern_fix_dayperiod(pat, sizeof(pat), d->dayperiod);
            int32_t plen = 0;
            if (strcmp(before, pat) != 0 && u8_to_u16(pat, upat, 320, &plen)) {
                ec = SC_U_ZERO_ERROR;
                SCUDateFormat* f2 = a->udat_open(SC_UDAT_PATTERN, SC_UDAT_PATTERN, d->icu_locale,
                                                 utzlen ? utz : NULL, utzlen, upat, plen, &ec);
                if (!SC_U_FAILURE(ec) && f2) { a->udat_close(f); f = f2; }
                else if (f2) a->udat_close(f2);
            }
        }
    }
    if (dtpg) a->udatpg_close(dtpg);
    if (f) dtf_make_proleptic(a, f);

    if (!f) {
        /* ICU 가 거절했다 - 폴백으로 간다. */
        sc_strlcpy(d->locale, d->lang_ko ? "ko" : (lang[0] ? lang : "en"), sizeof(d->locale));
        if (d->hour_cycle < 0) d->hour_cycle = d->has_hour12 ? (d->hour12 ? 1 : 2) : 1;
        return;
    }
    d->fmt = f;
    d->use_icu = 1;

    if (cached) {
        if (cache_put(CK_DATE, ckey, f, NULL)) d->owns = 0;
        return;
    }

    /* resolvedOptions 가 답할 값들 */
    ec = SC_U_ZERO_ERROR;
    SCUChar up[288];
    int32_t n = a->udat_toPattern(f, 0, up, 288, &ec);
    if (!SC_U_FAILURE(ec) && n > 0) u16_to_u8(up, n, d->pattern, (int32_t)sizeof(d->pattern));
    int st_ds = d->date_style, st_ts = d->time_style;
    dtf_read_pattern(d);
    if (st_ds || st_ts) { d->date_style = st_ds; d->time_style = st_ts; }
    if (d->hour_cycle < 0) d->hour_cycle = pattern_hour_cycle(d->pattern);

    if (a->udat_getCalendar && a->ucal_getType) {
        const SCUCalendar* cal = a->udat_getCalendar(f);
        if (cal) {
            ec = SC_U_ZERO_ERROR;
            const char* t = a->ucal_getType(cal, &ec);
            if (!SC_U_FAILURE(ec) && t && *t) {
                const char* b = t;
                if (a->uloc_toUnicodeLocaleType) {
                    const char* u = a->uloc_toUnicodeLocaleType("calendar", t);
                    if (u && *u) b = u;
                }
                sc_strlcpy(d->calendar, b, sizeof(d->calendar));
            }
        }
    }
    resolve_numbering_system(d->icu_locale, d->numbering, sizeof(d->numbering));

    if (a->udat_getLocaleByType) {
        ec = SC_U_ZERO_ERROR;
        const char* valid = a->udat_getLocaleByType(f, SC_ULOC_VALID_LOCALE, &ec);
        char vtag[96];
        vtag[0] = 0;
        if (!SC_U_FAILURE(ec) && valid && *valid) icu_locale_to_tag(valid, vtag, sizeof(vtag));
        if (vtag[0]) {
            char lreq[16], lval[16];
            tag_language(req_tag, lreq, sizeof(lreq));
            tag_language(vtag, lval, sizeof(lval));
            if (strcmp(lreq, lval) != 0) sc_strlcpy(d->locale, vtag, sizeof(d->locale));
        }
    }
    /* ca/nu 는 실제로 먹는다 - 남기고 나머지 확장 키는 뗀다. */
    filter_unicode_ext(d->locale, sizeof(d->locale), "ca nu");
}

static int dtf_icu_format(SCDateFmt* d, double t, char* out, size_t cap) {
    const SCIcuApi* a = &g_icu;
    SCUChar stack[320];
    SCUChar* buf = stack;
    int32_t bcap = 320;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    int32_t need = a->udat_format(d->fmt, t, buf, bcap, NULL, &ec);
    if (ec == 15 /* U_BUFFER_OVERFLOW_ERROR */ || need >= bcap) {
        buf = (SCUChar*)malloc(((size_t)need + 2) * sizeof(SCUChar));
        if (!buf) return 0;
        bcap = need + 1;
        ec = SC_U_ZERO_ERROR;
        need = a->udat_format(d->fmt, t, buf, bcap, NULL, &ec);
    }
    int ok = 0;
    if (!SC_U_FAILURE(ec)) ok = u16_to_u8(buf, need, out, (int32_t)cap);
    if (buf != stack) free(buf);
    return ok;
}

/* ---- 폴백 렌더러 (ICU 없음) ----------------------------------------
   ko/en 두 갈래만 제대로 안다. 그 밖의 언어는 en 모양으로 낸다.
   CLDR 과 <글자 하나까지> 같기를 약속하지 않는다 - 읽을 수 있고 뜻이 통하는
   것까지가 이 코드의 계약이다(무엇이 답했는지는 _engine 이 말한다). */

static const char* const EN_MON_LONG[12] = {
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December" };
static const char* const EN_MON_SHORT[12] = {
    "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" };
static const char* const EN_MON_NARROW[12] = {
    "J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D" };
static const char* const EN_WD_LONG[7] = {
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" };
static const char* const EN_WD_SHORT[7] = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" };
static const char* const EN_WD_NARROW[7] = { "S", "M", "T", "W", "T", "F", "S" };
static const char* const KO_WD_LONG[7] = {
    "일요일", "월요일", "화요일", "수요일", "목요일", "금요일", "토요일" };
static const char* const KO_WD_SHORT[7] = { "일", "월", "화", "수", "목", "금", "토" };

static int dtf_fallback_offset(const SCDateFmt* d, int64_t utc_ms) {
    switch (d->tz_kind) {
    case TZK_UTC:   return 0;
    case TZK_FIXED: return d->tz_offset_min;
    default:        return system_offset_minutes(utc_ms);
    }
}

static void fb_num_part(SCFbSink* s, const char* type, int v, int two) {
    char t[24];
    snprintf(t, sizeof(t), two ? "%02d" : "%d", v);
    fb_emit(s, type, t);
}

static void dtf_fallback_format_ex(const SCDateFmt* d, double t, char* out, size_t cap,
                                   SCFbPart* parts, int maxn, int* nparts) {
    SCFbSink sk;
    fb_sink_init(&sk, out, cap, parts, maxn);
    if (nparts) *nparts = 0;
    if (!(t == t) || t > 8.64e15 || t < -8.64e15) {
        fb_emit(&sk, "literal", "Invalid Date");
        if (nparts) *nparts = sk.n;
        return;
    }

    int64_t ms = (int64_t)t;
    int off = dtf_fallback_offset(d, ms);
    SCCivil c;
    civil_from_ms(ms + (int64_t)off * 60000, &c);

    int ko = d->lang_ko;
    int64_t dispYear = c.year;
    int bc = 0;
    if (dispYear <= 0) { bc = 1; dispYear = 1 - dispYear; }

    /* 스타일이 있으면 고정 패턴으로 간다. */
    int ds = d->date_style, ts = d->time_style;
    int wd = d->weekday, er = d->era, yr = d->year, mo = d->month, dy = d->day;
    int hr = d->hour, mi = d->minute, se = d->second, tzn = d->tzname, dp = d->dayperiod;
    int frac = d->frac;
    if (ds) {
        yr = (ds == DS_SHORT) ? DF_2DIGIT : DF_NUMERIC;
        dy = DF_NUMERIC;
        /* ko 는 어느 스타일에서도 월 이름을 쓰지 않는다('9월'은 숫자 + 접미사다). */
        if (ko) mo = DF_NUMERIC;
        else    mo = (ds == DS_FULL || ds == DS_LONG) ? DF_LONG : (ds == DS_MEDIUM) ? DF_SHORT : DF_NUMERIC;
        wd = (ds == DS_FULL) ? DF_LONG : DF_NONE;
        er = DF_NONE;
    }
    if (ts) {
        hr = DF_NUMERIC;
        mi = DF_2DIGIT;
        se = (ts == DS_SHORT) ? DF_NONE : DF_2DIGIT;
        tzn = (ts == DS_FULL || ts == DS_LONG) ? DF_SHORTOFF : DF_NONE;
    }

    int h12 = (d->hour_cycle == 0 || d->hour_cycle == 1 || d->hour_cycle < 0);
    int named_month = (mo == DF_SHORT || mo == DF_LONG || mo == DF_NARROW);

    if (ko) {
        if (er && bc) { fb_emit(&sk, "era", "기원전"); fb_emit(&sk, "literal", " "); }
        else if (er == DF_LONG || er == DF_SHORT) { fb_emit(&sk, "era", "서기"); fb_emit(&sk, "literal", " "); }
        /* '2026년 9월 20일' 꼴 - 스타일이 full/long 이거나 월 이름·연호를 요청했을 때 */
        if (named_month || er || ds == DS_FULL || ds == DS_LONG) {
            if (yr) { fb_num_part(&sk, "year", (int)(yr == DF_2DIGIT ? dispYear % 100 : dispYear),
                                  yr == DF_2DIGIT); fb_emit(&sk, "literal", "년 "); }
            if (mo) { fb_num_part(&sk, "month", c.mon, mo == DF_2DIGIT); fb_emit(&sk, "literal", "월 "); }
            if (dy) { fb_num_part(&sk, "day", c.day, dy == DF_2DIGIT); fb_emit(&sk, "literal", "일"); }
        } else {
            if (yr) { fb_num_part(&sk, "year", (int)(yr == DF_2DIGIT ? dispYear % 100 : dispYear),
                                  yr == DF_2DIGIT); fb_emit(&sk, "literal", ". "); }
            if (mo) { fb_num_part(&sk, "month", c.mon, mo == DF_2DIGIT); fb_emit(&sk, "literal", ". "); }
            if (dy) { fb_num_part(&sk, "day", c.day, dy == DF_2DIGIT); fb_emit(&sk, "literal", "."); }
        }
        if (wd) {
            if (out[0]) fb_emit(&sk, "literal", " ");
            fb_emit(&sk, "weekday", (wd == DF_LONG) ? KO_WD_LONG[c.wday] : KO_WD_SHORT[c.wday]);
        }
    } else {
        if (wd) {
            fb_emit(&sk, "weekday", (wd == DF_LONG) ? EN_WD_LONG[c.wday] :
                                    (wd == DF_NARROW) ? EN_WD_NARROW[c.wday] : EN_WD_SHORT[c.wday]);
            if (yr || mo || dy) fb_emit(&sk, "literal", ", ");
        }
        if (named_month) {
            fb_emit(&sk, "month", (mo == DF_LONG) ? EN_MON_LONG[c.mon - 1] :
                                  (mo == DF_NARROW) ? EN_MON_NARROW[c.mon - 1] : EN_MON_SHORT[c.mon - 1]);
            if (dy) { fb_emit(&sk, "literal", " "); fb_num_part(&sk, "day", c.day, dy == DF_2DIGIT); }
            if (yr) {
                fb_emit(&sk, "literal", dy ? ", " : " ");
                fb_num_part(&sk, "year", (int)(yr == DF_2DIGIT ? dispYear % 100 : dispYear), yr == DF_2DIGIT);
            }
        } else {
            int first = 1;
            if (mo) { fb_num_part(&sk, "month", c.mon, mo == DF_2DIGIT); first = 0; }
            if (dy) { if (!first) fb_emit(&sk, "literal", "/");
                      fb_num_part(&sk, "day", c.day, dy == DF_2DIGIT); first = 0; }
            if (yr) { if (!first) fb_emit(&sk, "literal", "/");
                      fb_num_part(&sk, "year", (int)(yr == DF_2DIGIT ? dispYear % 100 : dispYear), yr == DF_2DIGIT); }
        }
        if (er) {
            fb_emit(&sk, "literal", " ");
            if (er == DF_LONG)        fb_emit(&sk, "era", bc ? "Before Christ" : "Anno Domini");
            else if (er == DF_NARROW) fb_emit(&sk, "era", bc ? "B" : "A");
            else                      fb_emit(&sk, "era", bc ? "BC" : "AD");
        }
    }

    int have_date = (out[0] != 0);
    int have_clock = (hr || mi || se || dp);
    if (have_date && (have_clock || tzn)) fb_emit(&sk, "literal", ko ? " " : ", ");

    int hh = c.hour;
    if (h12) { hh = c.hour % 12; if (hh == 0) hh = 12; }
    int pm = (c.hour >= 12);

    if (have_clock) {
        int didper = 0;
        if (ko && (dp || (hr && h12))) { fb_emit(&sk, "dayPeriod", pm ? "오후" : "오전"); didper = 1; }
        if (ko && didper && (hr || mi || se)) fb_emit(&sk, "literal", " ");
        if (hr) fb_num_part(&sk, "hour", hh, (hr == DF_2DIGIT) || (!h12 && hr != DF_NUMERIC));
        if (mi) { if (hr) fb_emit(&sk, "literal", ":"); fb_num_part(&sk, "minute", c.min, 1); }
        if (se) { if (hr || mi) fb_emit(&sk, "literal", ":"); fb_num_part(&sk, "second", c.sec, 1); }
        if (frac) {
            char f[8];
            snprintf(f, sizeof(f), "%03d", c.ms);
            f[frac] = 0;
            fb_emit(&sk, "literal", ".");
            fb_emit(&sk, "fractionalSecond", f);
        }
        if (!ko && hr && h12) { fb_emit(&sk, "literal", " "); fb_emit(&sk, "dayPeriod", pm ? "PM" : "AM"); }
        if (!ko && !hr && dp) fb_emit(&sk, "dayPeriod", pm ? "PM" : "AM");
    }

    if (tzn) {
        char z[32];
        if (off == 0) {
            sc_strlcpy(z, "UTC", sizeof(z));
        } else {
            int ao = off < 0 ? -off : off;
            if (ao % 60) snprintf(z, sizeof(z), "GMT%c%d:%02d", off < 0 ? '-' : '+', ao / 60, ao % 60);
            else         snprintf(z, sizeof(z), "GMT%c%d", off < 0 ? '-' : '+', ao / 60);
        }
        if (have_clock) fb_emit(&sk, "literal", " ");
        fb_emit(&sk, "timeZoneName", z);
    }
    if (nparts) *nparts = sk.n;
}

static void dtf_fallback_format(const SCDateFmt* d, double t, char* out, size_t cap) {
    dtf_fallback_format_ex(d, t, out, cap, NULL, 0, NULL);
}

/* ---- QuickJS 바인딩 ---- */

static JSClassDef dtf_class_def;

static void dtf_finalizer(JSRuntime* rt, JSValue val) {
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque(val, CLASS_ID(rt, dtf));
    if (!d) return;
    dtf_release(d);
    free(d);
}

static JSClassDef dtf_class_def = { "Intl.DateTimeFormat", dtf_finalizer, NULL, NULL, NULL };

/* Date 값 하나를 꺼낸다. 0 = 성공. */
static int dtf_arg_time(JSContext* ctx, JSValueConst arg, double* t) {
    if (JS_IsUndefined(arg)) {
        *t = (double)((int64_t)time(NULL) * 1000);
        return 0;
    }
    if (JS_ToFloat64(ctx, t, arg)) return -1;
    return 0;
}

static JSValue dtf_do_format(JSContext* ctx, SCDateFmt* d, double t) {
    if (!(t == t) || t > 8.64e15 || t < -8.64e15)
        return JS_ThrowRangeError(ctx, "Intl.DateTimeFormat: invalid time value");
    char out[768];
    if (d->use_icu) {
        cache_lock();
        int ok = dtf_icu_format(d, t, out, sizeof(out));
        cache_unlock();
        if (ok) return JS_NewString(ctx, out);
    }
    dtf_fallback_format(d, t, out, sizeof(out));
    return JS_NewString(ctx, out);
}

static JSValue js_dtf_format_bound(JSContext* ctx, JSValueConst this_val, int argc,
                                   JSValueConst* argv, int magic, JSValueConst* func_data) {
    (void)this_val; (void)magic;
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque2(ctx, func_data[0], CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (!d) return JS_EXCEPTION;
    double t = 0;
    if (dtf_arg_time(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, &t)) return JS_EXCEPTION;
    return dtf_do_format(ctx, d, t);
}

/* UDateFormatField -> ECMA-402 의 part 이름. 사양에 없는 필드는 'unknown' 이다. */
static const char* dtf_field_name(int f, const SCUChar* t, int32_t b, int32_t e) {
    (void)t; (void)b; (void)e;
    switch (f) {
    case 0:  return "era";
    case 1: case 18: case 20: return "year";     /* year . year-of-week . extended year */
    case 2: case 26: return "month";             /* month . standalone month */
    case 3:  return "day";
    case 4: case 5: case 15: case 16: return "hour";   /* k H h K */
    case 6:  return "minute";
    case 7:  return "second";
    case 8:  return "fractionalSecond";
    case 9: case 19: case 25: return "weekday";  /* E . e . c */
    case 14: case 35: case 36: return "dayPeriod";
    case 17: case 23: case 24: case 29: case 31: case 32: case 33: return "timeZoneName";
    case 30: return "yearName";
    case 34: return "relatedYear";
    default: return "unknown";
    }
}

/* ICU 로 날짜 parts. 실패하면 JS_UNDEFINED. with_source 면 source: 'shared' 를 단다. */
static JSValue dtf_icu_parts(JSContext* ctx, SCDateFmt* d, double t, int with_source) {
    const SCIcuApi* a = &g_icu;
    int32_t cap = 512;
    SCUChar* buf = (SCUChar*)malloc((size_t)cap * sizeof(SCUChar));
    if (!buf) return JS_UNDEFINED;

    SCUFieldPosIter* it = NULL;
    int32_t need = 0;
    for (int tries = 0; tries < 2; tries++) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        if (it) a->ufieldpositer_close(it);
        it = a->ufieldpositer_open(&ec);
        if (SC_U_FAILURE(ec) || !it) { free(buf); return JS_UNDEFINED; }
        ec = SC_U_ZERO_ERROR;
        need = a->udat_formatForFields(d->fmt, t, buf, cap, it, &ec);
        if (!SC_U_FAILURE(ec) && need <= cap) break;
        if (need <= cap) { a->ufieldpositer_close(it); free(buf); return JS_UNDEFINED; }
        SCUChar* nb = (SCUChar*)realloc(buf, ((size_t)need + 2) * sizeof(SCUChar));
        if (!nb) { a->ufieldpositer_close(it); free(buf); return JS_UNDEFINED; }
        buf = nb;
        cap = need + 1;
    }

    SCPartsMap m;
    if (!pm_init(&m, buf, need)) { a->ufieldpositer_close(it); free(buf); return JS_UNDEFINED; }
    int32_t b = 0, e = 0;
    int fld;
    while ((fld = a->ufieldpositer_next(it, &b, &e)) >= 0) pm_add(&m, b, e, fld);
    a->ufieldpositer_close(it);
    pm_paint(&m);
    JSValue arr = m.ok ? pm_build(ctx, &m, dtf_field_name, with_source, NULL, NULL, 0) : JS_UNDEFINED;
    pm_free(&m);
    free(buf);
    return arr;
}

/* 폴백 조각 목록 -> source 가 달린 parts 배열. */
static void fb_parts_append_src(JSContext* ctx, JSValue arr, uint32_t* n,
                                const SCFbPart* parts, int cnt, const char* src) {
    for (int i = 0; i < cnt; i++) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, parts[i].type));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, parts[i].text));
        JS_SetPropertyStr(ctx, o, "source", JS_NewString(ctx, src));
        JS_SetPropertyUint32(ctx, arr, (*n)++, o);
    }
}

static JSValue js_dtf_formatToParts(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (!d) return JS_EXCEPTION;
    double t = 0;
    if (dtf_arg_time(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, &t)) return JS_EXCEPTION;
    if (!(t == t) || t > 8.64e15 || t < -8.64e15)
        return JS_ThrowRangeError(ctx, "Intl.DateTimeFormat: invalid time value");

    if (d->use_icu) {
        if (!g_icu.has_dateparts) {
            return JS_ThrowTypeError(ctx,
                "Intl.DateTimeFormat.prototype.formatToParts: 이 ICU 빌드에 udat_formatForFields 또는 "
                "ufieldpositer_* 가 없습니다 (ICU %s, %s)", g_icu.version, g_icu.dll);
        }
        cache_lock();
        JSValue r = dtf_icu_parts(ctx, d, t, 0);
        cache_unlock();
        if (!JS_IsUndefined(r)) return r;
    }
    char out[768];
    SCFbPart parts[64];
    int n = 0;
    dtf_fallback_format_ex(d, t, out, sizeof(out), parts, 64, &n);
    return fb_parts_to_array(ctx, parts, n, NULL, NULL, 0);
}

/* 구간 포매터를 (필요하면) 연다. */
static int dtf_open_interval(SCDateFmt* d) {
    const SCIcuApi* a = &g_icu;
    if (d->itv) return 1;
    if (d->itv_failed || !a->has_interval || !d->use_icu) return 0;

    /* 주의: 구간 스켈레톤은 <요청한> 것이 아니라 <실제로 쓰는 패턴>에서 되뽑는다.
       ja-JP 는 month:'short' 든 'numeric' 이든 패턴 글자가 'M' 이라, 요청 스켈레톤
       (MMM)을 그대로 넘기면 구간만 «2026年9月20日» 로 갈라진다(Node 는 «2026/9/20»).
       V8 도 포맷의 패턴에서 스켈레톤을 뽑아 넘긴다. */
    char sk[192];
    sk[0] = 0;
    SCUChar up[320], usk[192];
    int32_t plen = 0;
    if (d->pattern[0] && a->udatpg_getSkeleton && u8_to_u16(d->pattern, up, 320, &plen)) {
        SCUErrorCode ec0 = SC_U_ZERO_ERROR;
        int32_t n = a->udatpg_getSkeleton(NULL, up, plen, usk, 192, &ec0);
        if (!SC_U_FAILURE(ec0) && n > 0) u16_to_u8(usk, n, sk, (int32_t)sizeof(sk));
    }
    if (!sk[0]) sc_strlcpy(sk, d->skeleton, sizeof(sk));
    if (!sk[0]) { d->itv_failed = 1; return 0; }

    SCUChar utz[128];
    int32_t sklen = 0, tzlen = 0;
    u8_to_u16(sk, usk, 192, &sklen);
    u8_to_u16(d->tz_icu, utz, 128, &tzlen);
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUDateIntervalFormat* f = a->udtitvfmt_open(d->icu_locale, usk, sklen,
                                                 tzlen ? utz : NULL, tzlen, &ec);
    if (SC_U_FAILURE(ec) || !f) {
        if (f) a->udtitvfmt_close(f);
        d->itv_failed = 1;
        return 0;
    }
    d->itv = f;
    return 1;
}

static JSValue js_dtf_formatRange(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (!d) return JS_EXCEPTION;
    if (argc < 2 || JS_IsUndefined(argv[0]) || JS_IsUndefined(argv[1]))
        return JS_ThrowTypeError(ctx, "Intl.DateTimeFormat.prototype.formatRange: 인자 두 개가 필요합니다");

    double a = 0, b = 0;
    if (JS_ToFloat64(ctx, &a, argv[0])) return JS_EXCEPTION;
    if (JS_ToFloat64(ctx, &b, argv[1])) return JS_EXCEPTION;
    if (!(a == a) || !(b == b) || a > 8.64e15 || a < -8.64e15 || b > 8.64e15 || b < -8.64e15)
        return JS_ThrowRangeError(ctx, "Intl.DateTimeFormat.prototype.formatRange: invalid time value");

    /* 주의: 두 끝이 (패턴이 보는 한) 같으면 사양이 <구간이 아니라 한 번의 포맷>을 내라고
       한다(PartitionDateTimeRangePattern 의 dateFieldsPracticallyEqual). 구간 포매터에
       맡기면 ja-JP 에서 «2026/9/20» 처럼 스켈레톤 모양이 새어 나온다. */
    if (a == b) return dtf_do_format(ctx, d, a);

    if (d->use_icu) {
        cache_lock();
        int have = dtf_open_interval(d);
        char out[1024];
        int ok = 0;
        if (have) {
            SCUChar buf[512];
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            int32_t n = g_icu.udtitvfmt_format(d->itv, a, b, buf, 512, NULL, &ec);
            if (!SC_U_FAILURE(ec) && n > 0 && n < 512) ok = u16_to_u8(buf, n, out, (int32_t)sizeof(out));
        }
        cache_unlock();
        if (ok) return JS_NewString(ctx, out);
        if (!have && !g_icu.has_interval) {
            return JS_ThrowTypeError(ctx,
                "Intl.DateTimeFormat.prototype.formatRange: 이 ICU 빌드에 udtitvfmt_* 가 없습니다"
                " (ICU %s, %s)", g_icu.version, g_icu.dll);
        }
    }

    /* 폴백 - 두 끝을 따로 찍고 en dash 로 잇는다. */
    char sa[768], sb[768], out[1600];
    dtf_fallback_format(d, a, sa, sizeof(sa));
    dtf_fallback_format(d, b, sb, sizeof(sb));
    if (strcmp(sa, sb) == 0) return JS_NewString(ctx, sa);
    snprintf(out, sizeof(out), "%s \xe2\x80\x93 %s", sa, sb);
    return JS_NewString(ctx, out);
}

/* 구간 parts. 겹치는 자리는 shared, 한쪽에만 속한 자리는 startRange/endRange 다. */
static JSValue dtf_icu_range_parts(JSContext* ctx, SCDateFmt* d, double x, double y) {
    const SCIcuApi* a = &g_icu;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUFormattedDateInterval* res = a->udtitvfmt_openResult(&ec);
    if (SC_U_FAILURE(ec) || !res) {
        if (res) a->udtitvfmt_closeResult(res);
        return JS_UNDEFINED;
    }
    ec = SC_U_ZERO_ERROR;
    a->udtitvfmt_formatToResult(d->itv, x, y, res, &ec);
    JSValue out = JS_UNDEFINED;
    if (!SC_U_FAILURE(ec)) {
        ec = SC_U_ZERO_ERROR;
        const SCUFormattedValue* fv = a->udtitvfmt_resultAsValue(res, &ec);
        int32_t slen = 0;
        const SCUChar* s = (!SC_U_FAILURE(ec) && fv) ? a->ufmtval_getString(fv, &slen, &ec) : NULL;
        if (!SC_U_FAILURE(ec) && s) {
            SCPartsMap m;
            if (pm_init(&m, s, slen)) {
                SCUErrorCode e2 = SC_U_ZERO_ERROR;
                SCUCFPos* p = a->ucfpos_open(&e2);
                if (!SC_U_FAILURE(e2) && p) {
                    while (a->ufmtval_nextPosition(fv, p, &e2) && !SC_U_FAILURE(e2)) {
                        int32_t cat = a->ucfpos_getCategory(p, &e2);
                        int32_t fld = a->ucfpos_getField(p, &e2);
                        int32_t b = 0, e = 0;
                        a->ucfpos_getIndexes(p, &b, &e, &e2);
                        if (SC_U_FAILURE(e2)) break;
                        if (cat == SC_UFIELD_CAT_DATE) pm_add(&m, b, e, fld);
                        else if (cat == SC_UFIELD_CAT_DATE_INTERVAL_SPAN)
                            pm_set_src(&m, b, e, fld == 0 ? 1 : 2);
                    }
                    a->ucfpos_close(p);
                }
                pm_paint(&m);
                if (m.ok) out = pm_build(ctx, &m, dtf_field_name, 1, NULL, NULL, 0);
                pm_free(&m);
            }
        }
    }
    a->udtitvfmt_closeResult(res);
    return out;
}

static JSValue js_dtf_formatRangeToParts(JSContext* ctx, JSValueConst this_val, int argc,
                                         JSValueConst* argv) {
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (!d) return JS_EXCEPTION;
    if (argc < 2 || JS_IsUndefined(argv[0]) || JS_IsUndefined(argv[1]))
        return JS_ThrowTypeError(ctx, "Intl.DateTimeFormat.prototype.formatRangeToParts: 인자 두 개가 필요합니다");

    double x = 0, y = 0;
    if (JS_ToFloat64(ctx, &x, argv[0])) return JS_EXCEPTION;
    if (JS_ToFloat64(ctx, &y, argv[1])) return JS_EXCEPTION;
    if (!(x == x) || !(y == y) || x > 8.64e15 || x < -8.64e15 || y > 8.64e15 || y < -8.64e15)
        return JS_ThrowRangeError(ctx, "Intl.DateTimeFormat.prototype.formatRangeToParts: invalid time value");

    /* 주의: 두 끝이 같으면 <구간이 아니라 한 번의 포맷>이고 모든 조각이 shared 다. */
    if (x == y) {
        if (d->use_icu && g_icu.has_dateparts) {
            cache_lock();
            JSValue r = dtf_icu_parts(ctx, d, x, 1);
            cache_unlock();
            if (!JS_IsUndefined(r)) return r;
        }
        char out[768];
        SCFbPart parts[64];
        int n = 0;
        dtf_fallback_format_ex(d, x, out, sizeof(out), parts, 64, &n);
        JSValue arr = JS_NewArray(ctx);
        uint32_t k = 0;
        fb_parts_append_src(ctx, arr, &k, parts, n, "shared");
        return arr;
    }

    if (d->use_icu) {
        if (!g_icu.has_itvparts) {
            return JS_ThrowTypeError(ctx,
                "Intl.DateTimeFormat.prototype.formatRangeToParts: 이 ICU 빌드에 udtitvfmt_formatToResult "
                "(ICU 67+) 또는 ufmtval_* 가 없습니다 (ICU %s, %s)", g_icu.version, g_icu.dll);
        }
        cache_lock();
        int have = dtf_open_interval(d);
        JSValue r = have ? dtf_icu_range_parts(ctx, d, x, y) : JS_UNDEFINED;
        cache_unlock();
        if (!JS_IsUndefined(r)) return r;
    }

    /* 폴백 - 두 끝을 따로 찍고 en dash 로 잇는다. */
    char sa[768], sb[768];
    SCFbPart pa[64], pb[64];
    int na = 0, nb = 0;
    dtf_fallback_format_ex(d, x, sa, sizeof(sa), pa, 64, &na);
    dtf_fallback_format_ex(d, y, sb, sizeof(sb), pb, 64, &nb);
    JSValue arr = JS_NewArray(ctx);
    uint32_t k = 0;
    if (strcmp(sa, sb) == 0) {
        fb_parts_append_src(ctx, arr, &k, pa, na, "shared");
        return arr;
    }
    fb_parts_append_src(ctx, arr, &k, pa, na, "startRange");
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
    JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, " \xe2\x80\x93 "));
    JS_SetPropertyStr(ctx, o, "source", JS_NewString(ctx, "shared"));
    JS_SetPropertyUint32(ctx, arr, k++, o);
    fb_parts_append_src(ctx, arr, &k, pb, nb, "endRange");
    return arr;
}

static JSValue js_dtf_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCDateFmt* d = (SCDateFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (!d) return JS_EXCEPTION;

    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, d->locale));
    JS_SetPropertyStr(ctx, o, "calendar", JS_NewString(ctx, d->calendar));
    JS_SetPropertyStr(ctx, o, "numberingSystem", JS_NewString(ctx, d->numbering));
    JS_SetPropertyStr(ctx, o, "timeZone", JS_NewString(ctx, d->timezone));

    if (d->hour && d->hour_cycle >= 0) {
        static const char* const HCN[] = { "h11", "h12", "h23", "h24" };
        JS_SetPropertyStr(ctx, o, "hourCycle", JS_NewString(ctx, HCN[d->hour_cycle]));
        JS_SetPropertyStr(ctx, o, "hour12", JS_NewBool(ctx, d->hour_cycle == 0 || d->hour_cycle == 1));
    }

    if (d->date_style || d->time_style) {
        if (d->date_style) JS_SetPropertyStr(ctx, o, "dateStyle", JS_NewString(ctx, DS_NAME[d->date_style]));
        if (d->time_style) JS_SetPropertyStr(ctx, o, "timeStyle", JS_NewString(ctx, DS_NAME[d->time_style]));
    } else {
        if (d->weekday)   JS_SetPropertyStr(ctx, o, "weekday", JS_NewString(ctx, DF_NAME[d->weekday]));
        if (d->era)       JS_SetPropertyStr(ctx, o, "era", JS_NewString(ctx, DF_NAME[d->era]));
        if (d->year)      JS_SetPropertyStr(ctx, o, "year", JS_NewString(ctx, DF_NAME[d->year]));
        if (d->month)     JS_SetPropertyStr(ctx, o, "month", JS_NewString(ctx, DF_NAME[d->month]));
        if (d->day)       JS_SetPropertyStr(ctx, o, "day", JS_NewString(ctx, DF_NAME[d->day]));
        if (d->dayperiod) JS_SetPropertyStr(ctx, o, "dayPeriod", JS_NewString(ctx, DF_NAME[d->dayperiod]));
        if (d->hour)      JS_SetPropertyStr(ctx, o, "hour", JS_NewString(ctx, DF_NAME[d->hour]));
        if (d->minute)    JS_SetPropertyStr(ctx, o, "minute", JS_NewString(ctx, DF_NAME[d->minute]));
        if (d->second)    JS_SetPropertyStr(ctx, o, "second", JS_NewString(ctx, DF_NAME[d->second]));
        if (d->frac)      JS_SetPropertyStr(ctx, o, "fractionalSecondDigits", JS_NewInt32(ctx, d->frac));
        if (d->tzname)    JS_SetPropertyStr(ctx, o, "timeZoneName", JS_NewString(ctx, DF_NAME[d->tzname]));
    }
    /* 주의: 비표준 - 무엇이 실제로 쓰였는지 보여 준다. 날짜 결과가 Node 와 다를 때
         「CLDR 데이터가 다른가, 우리가 패턴을 잘못 골랐는가」를 이것 하나로 가른다.
         <비열거>로 단다 — JSON.stringify(resolvedOptions()) 가 사양과 같아야 한다. */
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, d->use_icu ? "icu" : "fallback"));
    def_hidden(ctx, o, "_pattern", JS_NewString(ctx, d->pattern));
    def_hidden(ctx, o, "_skeleton", JS_NewString(ctx, d->skeleton));
    return o;
}

static SCDateFmt* dtf_build(JSContext* ctx, int argc, JSValueConst* argv, int required, int defaults) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return NULL;

    SCDateFmt* d = (SCDateFmt*)calloc(1, sizeof(SCDateFmt));
    if (!d) { JS_ThrowOutOfMemory(ctx); return NULL; }
    d->hour_cycle = -1;
    d->hour12 = -1;

    char calopt[40], nuopt[40];
    if (dtf_apply_options(ctx, d, argc > 1 ? argv[1] : JS_UNDEFINED, calopt, sizeof(calopt),
                          nuopt, sizeof(nuopt))) {
        free(d);
        return NULL;
    }
    dtf_apply_defaults(d, required, defaults);
    dtf_open(d, ntags > 0 ? tags[0] : default_locale_tag(), calopt, nuopt, 0);
    return d;
}

static JSValue dtf_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    SCDateFmt* d = dtf_build(ctx, argc, argv, DTR_ANY, DTR_DATE);
    if (!d) return JS_EXCEPTION;

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), dtf));
    if (JS_IsException(obj)) {
        dtf_release(d);
        free(d);
        return obj;
    }
    JS_SetOpaque(obj, d);
    JSValue bound = JS_NewCFunctionData(ctx, js_dtf_format_bound, 1, 0, 1, (JSValueConst*)&obj);
    JS_DefinePropertyValueStr(ctx, obj, "format", bound, JS_PROP_CONFIGURABLE);
    return obj;
}

static JSValue js_dtf_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), dtf));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), dtf)); }
    }
    JSValue r = dtf_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* Date.prototype.toLocale{,Date,Time}String - magic 이 required/defaults 를 나른다. */
static JSValue js_date_toLocaleString(JSContext* ctx, JSValueConst this_val, int argc,
                                      JSValueConst* argv, int magic) {
    /* 주의: 시각 값을 먼저 꺼낸다 - Date 가 아닌 this 에서 valueOf 가 돌 수 있다. */
    double t = 0;
    if (JS_ToFloat64(ctx, &t, this_val)) return JS_EXCEPTION;
    if (!(t == t)) return JS_NewString(ctx, "Invalid Date");

    char tags[2][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 2, &ntags))
        return JS_EXCEPTION;

    SCDateFmt d;
    memset(&d, 0, sizeof(d));
    d.hour_cycle = -1;
    d.hour12 = -1;

    char calopt[40], nuopt[40];
    if (dtf_apply_options(ctx, &d, argc > 1 ? argv[1] : JS_UNDEFINED, calopt, sizeof(calopt),
                          nuopt, sizeof(nuopt)))
        return JS_EXCEPTION;
    int required = (magic == 1) ? DTR_DATE : (magic == 2) ? DTR_TIME : DTR_ANY;
    int defaults = (magic == 1) ? DTR_DATE : (magic == 2) ? DTR_TIME : (DTR_DATE | DTR_TIME);
    dtf_apply_defaults(&d, required, defaults);

    char out[768];
    cache_lock();
    dtf_open(&d, ntags > 0 ? tags[0] : default_locale_tag(), calopt, nuopt, 1);
    int ok = d.use_icu ? dtf_icu_format(&d, t, out, sizeof(out)) : 0;
    if (d.owns && d.fmt && g_icu.udat_close) g_icu.udat_close(d.fmt);
    cache_unlock();

    if (!ok) dtf_fallback_format(&d, t, out, sizeof(out));
    return JS_NewString(ctx, out);
}

/* ======================================================================
 *  Intl.PluralRules
 * ====================================================================== */

typedef struct SCPlural {
    SCUPluralRules* pr;
    SCNumFmt        nf;         /* 자릿수 옵션이 선택에 영향을 준다 */
    int  owns;
    int  use_icu;
    int  type;                  /* 0 cardinal 1 ordinal */
    char locale[96];
    char icu_locale[160];
} SCPlural;

static JSClassDef plur_class_def;

static void plur_release(SCPlural* p) {
    nf_release(&p->nf);
    if (p->owns && p->pr && g_icu.uplrules_close) g_icu.uplrules_close(p->pr);
    p->pr = NULL;
}

static void plur_finalizer(JSRuntime* rt, JSValue val) {
    SCPlural* p = (SCPlural*)JS_GetOpaque(val, CLASS_ID(rt, plur));
    if (!p) return;
    plur_release(p);
    free(p);
}

static JSClassDef plur_class_def = { "Intl.PluralRules", plur_finalizer, NULL, NULL, NULL };

/* 복수 규칙의 데이터는 <언어 단위>다 — CLDR plurals.xml 에서 지역까지 가르는 것은
   pt_PT 뿐이다. 그래서 해석된 로케일도 언어로 깎는다(Node 실측: en-US->en, ko-KR->ko,
   zh-Hant->zh, pt-BR->pt, 그리고 pt-PT 만 그대로). 이 목록이 늘면 여기 한 줄 늘린다. */
static const char* const PLURAL_REGION_LOCALES[] = { "pt-PT", NULL };

static void plur_resolve_locale(const char* req_tag, char* out, size_t cap) {
    for (int i = 0; PLURAL_REGION_LOCALES[i]; i++) {
        if (_stricmp(PLURAL_REGION_LOCALES[i], req_tag) == 0) {
            sc_strlcpy(out, PLURAL_REGION_LOCALES[i], cap);
            return;
        }
    }
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    sc_strlcpy(out, lang[0] ? lang : "en", cap);
}

static void plur_open(SCPlural* p, const char* req_tag, int cached) {
    const SCIcuApi* a = icu();
    plur_resolve_locale(req_tag, p->locale, sizeof(p->locale));
    p->owns = 1;
    p->use_icu = 0;

    if (!a->has_plural) return;
    if (!tag_to_icu_locale(req_tag, p->icu_locale, sizeof(p->icu_locale)))
        sc_strlcpy(p->icu_locale, req_tag, sizeof(p->icu_locale));

    char ckey[SC_CACHE_KEY];
    if (cached) {
        snprintf(ckey, sizeof(ckey), "%s\n%d", p->icu_locale, p->type);
        void* h1 = NULL;
        if (cache_find(CK_PLUR, ckey, &h1, NULL)) {
            p->pr = h1;
            p->use_icu = 1;
            p->owns = 0;
            return;
        }
    }
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUPluralRules* pr = a->uplrules_openForType(p->icu_locale, p->type, &ec);
    if (SC_U_FAILURE(ec) || !pr) {
        if (pr) a->uplrules_close(pr);
        return;
    }
    p->pr = pr;
    p->use_icu = 1;
    if (cached) {
        if (cache_put(CK_PLUR, ckey, pr, NULL)) p->owns = 0;
    }
}

/* ICU 없이 고르는 복수 범주.
   주의: ko/ja/zh/th/vi/id/ms 는 복수 범주가 'other' 하나뿐이다 - 영어 규칙을 그대로
     들이밀면 「1개」와 「3개」를 다르게 고르라고 답하게 된다. */
static const char* plural_fallback(const char* lang, int ordinal, double v, int frac_digits) {
    if (strcmp(lang, "ko") == 0 || strcmp(lang, "ja") == 0 || strcmp(lang, "zh") == 0 ||
        strcmp(lang, "th") == 0 || strcmp(lang, "vi") == 0 || strcmp(lang, "id") == 0 ||
        strcmp(lang, "ms") == 0 || strcmp(lang, "lo") == 0 || strcmp(lang, "my") == 0)
        return "other";

    double a = v < 0 ? -v : v;
    if (ordinal) {
        if (strcmp(lang, "en") != 0) return "other";
        int64_t n = (int64_t)a;
        if (n != a) return "other";
        int64_t m10 = n % 10, m100 = n % 100;
        if (m10 == 1 && m100 != 11) return "one";
        if (m10 == 2 && m100 != 12) return "two";
        if (m10 == 3 && m100 != 13) return "few";
        return "other";
    }
    /* cardinal - 'one/other' 갈래를 쓰는 언어들의 공통 규칙(i = 1 이고 소수 자리가 없다) */
    if (frac_digits > 0) return "other";
    return (a == 1.0) ? "one" : "other";
}

static JSValue js_plur_select(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCPlural* p = (SCPlural*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), plur));
    if (!p) return JS_EXCEPTION;
    double v = 0;
    if (argc > 0) {
        if (JS_ToFloat64(ctx, &v, argv[0])) return JS_EXCEPTION;
    } else {
        v = NAN;
    }

    char kw[32];
    kw[0] = 0;
    if (p->use_icu && !(v != v)) {
        const SCIcuApi* a = &g_icu;
        SCUChar u[32];
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t n = -1;
        cache_lock();
        if (a->has_plural_fmt && p->nf.use_icu && a->unumf_formatDouble) {
            a->unumf_formatDouble(p->nf.fmt, v, p->nf.res, &ec);
            if (!SC_U_FAILURE(ec)) {
                ec = SC_U_ZERO_ERROR;
                n = a->uplrules_selectFormatted(p->pr, p->nf.res, u, 32, &ec);
            }
        }
        if (n <= 0 || SC_U_FAILURE(ec)) {
            /* 주의: selectFormatted 가 없거나 실패하면 double 판으로 내려간다 -
               자릿수 옵션이 선택에 반영되지 않는 차이만 남는다. */
            ec = SC_U_ZERO_ERROR;
            n = a->uplrules_select(p->pr, v, u, 32, &ec);
        }
        cache_unlock();
        if (!SC_U_FAILURE(ec) && n > 0) u16_to_u8(u, n, kw, (int32_t)sizeof(kw));
    }
    if (!kw[0]) {
        char lang[16];
        tag_language(p->locale, lang, sizeof(lang));
        int fd = p->nf.has_frac_opt ? p->nf.min_frac : 0;
        sc_strlcpy(kw, plural_fallback(lang, p->type, v, fd), sizeof(kw));
    }
    return JS_NewString(ctx, kw);
}

/* zero < one < two < few < many < other - Node 가 내는 차례다. */
static int plural_cat_rank(const char* s) {
    static const char* const ORD[] = { "zero", "one", "two", "few", "many", "other" };
    for (int i = 0; i < 6; i++) if (strcmp(ORD[i], s) == 0) return i;
    return 9;
}

static JSValue js_plur_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCPlural* p = (SCPlural*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), plur));
    if (!p) return JS_EXCEPTION;

    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, p->locale));
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, p->type ? "ordinal" : "cardinal"));
    JS_SetPropertyStr(ctx, o, "minimumIntegerDigits", JS_NewInt32(ctx, p->nf.min_int));
    if (p->nf.has_frac_opt || !p->nf.has_sig_opt) {
        JS_SetPropertyStr(ctx, o, "minimumFractionDigits", JS_NewInt32(ctx, p->nf.min_frac));
        JS_SetPropertyStr(ctx, o, "maximumFractionDigits", JS_NewInt32(ctx, p->nf.max_frac));
    }
    if (p->nf.has_sig_opt) {
        JS_SetPropertyStr(ctx, o, "minimumSignificantDigits", JS_NewInt32(ctx, p->nf.min_sig));
        JS_SetPropertyStr(ctx, o, "maximumSignificantDigits", JS_NewInt32(ctx, p->nf.max_sig));
    }

    char cats[8][16];
    int nc = 0;
    if (p->use_icu && g_icu.uplrules_getKeywords && g_icu.uenum_next && g_icu.uenum_close) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUEnumeration* e = g_icu.uplrules_getKeywords(p->pr, &ec);
        if (!SC_U_FAILURE(ec) && e) {
            for (;;) {
                ec = SC_U_ZERO_ERROR;
                const char* s = g_icu.uenum_next(e, NULL, &ec);
                if (SC_U_FAILURE(ec) || !s || nc >= 8) break;
                sc_strlcpy(cats[nc++], s, sizeof(cats[0]));
            }
            g_icu.uenum_close(e);
        }
    }
    if (nc == 0) {
        char lang[16];
        tag_language(p->locale, lang, sizeof(lang));
        if (strcmp(plural_fallback(lang, p->type, 1, 0), "other") == 0) {
            sc_strlcpy(cats[nc++], "other", sizeof(cats[0]));
        } else if (p->type) {
            sc_strlcpy(cats[nc++], "one", sizeof(cats[0]));
            sc_strlcpy(cats[nc++], "two", sizeof(cats[0]));
            sc_strlcpy(cats[nc++], "few", sizeof(cats[0]));
            sc_strlcpy(cats[nc++], "other", sizeof(cats[0]));
        } else {
            sc_strlcpy(cats[nc++], "one", sizeof(cats[0]));
            sc_strlcpy(cats[nc++], "other", sizeof(cats[0]));
        }
    }
    for (int i = 1; i < nc; i++) {
        char t[16];
        sc_strlcpy(t, cats[i], sizeof(t));
        int j = i - 1;
        while (j >= 0 && plural_cat_rank(cats[j]) > plural_cat_rank(t)) {
            sc_strlcpy(cats[j + 1], cats[j], sizeof(cats[0]));
            j--;
        }
        sc_strlcpy(cats[j + 1], t, sizeof(cats[0]));
    }
    JSValue arr = JS_NewArray(ctx);
    for (int i = 0; i < nc; i++) JS_SetPropertyUint32(ctx, arr, (uint32_t)i, JS_NewString(ctx, cats[i]));
    JS_SetPropertyStr(ctx, o, "pluralCategories", arr);
    JS_SetPropertyStr(ctx, o, "roundingIncrement", JS_NewInt32(ctx, p->nf.rounding_increment));
    JS_SetPropertyStr(ctx, o, "roundingMode", JS_NewString(ctx, RM_NAME[p->nf.rounding_mode]));
    JS_SetPropertyStr(ctx, o, "roundingPriority", JS_NewString(ctx,
        p->nf.rounding_priority == 1 ? "morePrecision" :
        p->nf.rounding_priority == 2 ? "lessPrecision" : "auto"));
    JS_SetPropertyStr(ctx, o, "trailingZeroDisplay",
        JS_NewString(ctx, p->nf.trailing_zero_strip ? "stripIfInteger" : "auto"));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, p->use_icu ? "icu" : "fallback"));
    return o;
}

static JSValue plur_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    SCPlural* p = (SCPlural*)calloc(1, sizeof(SCPlural));
    if (!p) return JS_ThrowOutOfMemory(ctx);
    p->nf.min_int = 1;

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    static const SCEnumRow ROW_PT[] = { {"cardinal",0}, {"ordinal",1}, {NULL,0} };
    if (opt_enum(ctx, opts, "type", ROW_PT, 0, &p->type, "Intl.PluralRules") < 0) { free(p); return JS_EXCEPTION; }
    /* 자릿수 옵션은 NumberFormat 과 같은 것을 읽는다(style 은 늘 decimal 이다). */
    if (nf_apply_options(ctx, &p->nf, opts)) { free(p); return JS_EXCEPTION; }

    const char* tag = ntags > 0 ? tags[0] : default_locale_tag();
    plur_open(p, tag, 0);
    nf_open(&p->nf, tag, 0);

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), plur));
    if (JS_IsException(obj)) {
        plur_release(p);
        free(p);
        return obj;
    }
    JS_SetOpaque(obj, p);
    return obj;
}

static JSValue js_plur_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), plur));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), plur)); }
    }
    JSValue r = plur_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.RelativeTimeFormat
 * ====================================================================== */

typedef struct SCRelTime {
    SCURelDateFormat* rf;
    int  owns;
    int  use_icu;
    int  numeric;        /* 0 always, 1 auto */
    int  style;          /* 0 long 1 short 2 narrow */
    char locale[96];
    char icu_locale[160];
    char numbering[16];
    int  lang_ko;
} SCRelTime;

static JSClassDef rel_class_def;

static void rel_release(SCRelTime* r) {
    if (r->owns && r->rf && g_icu.ureldatefmt_close) g_icu.ureldatefmt_close(r->rf);
    r->rf = NULL;
}

static void rel_finalizer(JSRuntime* rt, JSValue val) {
    SCRelTime* r = (SCRelTime*)JS_GetOpaque(val, CLASS_ID(rt, rel));
    if (!r) return;
    rel_release(r);
    free(r);
}

static JSClassDef rel_class_def = { "Intl.RelativeTimeFormat", rel_finalizer, NULL, NULL, NULL };

static void rel_open(SCRelTime* r, const char* req_tag, int cached) {
    const SCIcuApi* a = icu();
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    r->lang_ko = (strcmp(lang, "ko") == 0);
    sc_strlcpy(r->locale, req_tag, sizeof(r->locale));
    sc_strlcpy(r->numbering, "latn", sizeof(r->numbering));
    r->owns = 1;
    r->use_icu = 0;

    if (!a->has_reldate) {
        sc_strlcpy(r->locale, lang[0] ? lang : "en", sizeof(r->locale));
        return;
    }
    if (!tag_to_icu_locale(req_tag, r->icu_locale, sizeof(r->icu_locale)))
        sc_strlcpy(r->icu_locale, req_tag, sizeof(r->icu_locale));

    char ckey[SC_CACHE_KEY];
    if (cached) {
        snprintf(ckey, sizeof(ckey), "%s\n%d", r->icu_locale, r->style);
        void* h1 = NULL;
        if (cache_find(CK_RELD, ckey, &h1, NULL)) {
            r->rf = h1;
            r->use_icu = 1;
            r->owns = 0;
            return;
        }
    }
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCURelDateFormat* f = a->ureldatefmt_open(r->icu_locale, NULL, r->style, SC_UDISPCTX_CAP_NONE, &ec);
    if (SC_U_FAILURE(ec) || !f) {
        if (f) a->ureldatefmt_close(f);
        sc_strlcpy(r->locale, lang[0] ? lang : "en", sizeof(r->locale));
        return;
    }
    r->rf = f;
    r->use_icu = 1;
    resolve_numbering_system(r->icu_locale, r->numbering, sizeof(r->numbering));
    if (cached) {
        if (cache_put(CK_RELD, ckey, f, NULL)) r->owns = 0;
    }
}

/* URelativeDateTimeUnit 과 같은 차례여야 한다. */
static const char* const REL_UNIT[] = { "year", "quarter", "month", "week", "day", "hour", "minute", "second" };

static int rel_unit_index(const char* s) {
    for (int i = 0; i < 8; i++) {
        size_t n = strlen(REL_UNIT[i]);
        if (strncmp(s, REL_UNIT[i], n) == 0 && (s[n] == 0 || (s[n] == 's' && s[n + 1] == 0))) return i;
    }
    return -1;
}

static const char* const EN_UNIT_S[8] = { "year", "quarter", "month", "week", "day", "hour", "minute", "second" };
static const char* const KO_UNIT[8]   = { "년", "분기", "개월", "주", "일", "시간", "분", "초" };
/* auto 갈래 - [지난, 이번, 다음] */
static const char* const EN_AUTO[8][3] = {
    { "last year", "this year", "next year" },
    { "last quarter", "this quarter", "next quarter" },
    { "last month", "this month", "next month" },
    { "last week", "this week", "next week" },
    { "yesterday", "today", "tomorrow" },
    { NULL, "this hour", NULL },
    { NULL, "this minute", NULL },
    { NULL, "now", NULL }
};
static const char* const KO_AUTO[8][3] = {
    { "작년", "올해", "내년" },
    { "지난 분기", "이번 분기", "다음 분기" },
    { "지난달", "이번 달", "다음 달" },
    { "지난주", "이번 주", "다음 주" },
    { "어제", "오늘", "내일" },
    { NULL, "현재 시간", NULL },
    { NULL, "현재 분", NULL },
    { NULL, "지금", NULL }
};

/* 폴백에서 쓸 수 하나. 주의: NumberFormat 폴백과 <같은 글자>여야 한다 — formatToParts 가
   그 결과를 문자열 안에서 찾아 조각으로 가르기 때문이다(«%g» 면 1234.5 가
   «1234.5» 가 되어 «1,234.5» 를 못 찾는다). */
static void rel_num_string(const SCRelTime* r, double a, char* out, size_t cap) {
    SCNumFmt nf;
    memset(&nf, 0, sizeof(nf));
    nf.min_int = 1;
    nf.min_frac = 0;
    nf.max_frac = 3;
    nf.rounding_increment = 1;
    nf.grouping = GRP_AUTO;
    sc_strlcpy(nf.locale, r->locale, sizeof(nf.locale));
    fallback_format(&nf, a, out, cap);
}

static void rel_fallback(const SCRelTime* r, double v, int unit, char* out, size_t cap) {
    out[0] = 0;
    if (r->numeric == 1 && v >= -1 && v <= 1 && v == (double)(int)v) {
        int idx = (int)v + 1;
        const char* s = r->lang_ko ? KO_AUTO[unit][idx] : EN_AUTO[unit][idx];
        if (s) { sc_strlcpy(out, s, cap); return; }
    }
    double a = v < 0 ? -v : v;
    char num[64];
    rel_num_string(r, a, num, sizeof(num));
    if (r->lang_ko) {
        snprintf(out, cap, "%s%s %s", num, KO_UNIT[unit], v < 0 ? "전" : "후");
    } else {
        int plural = (a != 1.0);
        if (v < 0) snprintf(out, cap, "%s %s%s ago", num, EN_UNIT_S[unit], plural ? "s" : "");
        else       snprintf(out, cap, "in %s %s%s", num, EN_UNIT_S[unit], plural ? "s" : "");
    }
}

/* 인자 검사 + 문자열 만들기. 0 = 성공, -1 = 예외 설정됨. */
static int rel_prepare(JSContext* ctx, SCRelTime* r, int argc, JSValueConst* argv,
                       double* v, int* unit, char* out, size_t cap) {
    *v = 0;
    *unit = -1;
    if (JS_ToFloat64(ctx, v, argc > 0 ? argv[0] : JS_UNDEFINED)) return -1;
    if (isnan(*v) || isinf(*v)) {
        JS_ThrowRangeError(ctx, "Intl.RelativeTimeFormat.prototype.format: 값이 유한수가 아닙니다");
        return -1;
    }
    const char* us = JS_ToCString(ctx, argc > 1 ? argv[1] : JS_UNDEFINED);
    if (!us) return -1;
    *unit = rel_unit_index(us);
    if (*unit < 0) {
        JS_ThrowRangeError(ctx, "Intl.RelativeTimeFormat: invalid unit: %s", us);
        JS_FreeCString(ctx, us);
        return -1;
    }
    JS_FreeCString(ctx, us);

    out[0] = 0;
    if (r->use_icu) {
        SCUChar u[256];
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        cache_lock();
        int32_t n = (r->numeric == 0)
            ? g_icu.ureldatefmt_formatNumeric(r->rf, *v, *unit, u, 256, &ec)
            : g_icu.ureldatefmt_format(r->rf, *v, *unit, u, 256, &ec);
        cache_unlock();
        if (!SC_U_FAILURE(ec) && n > 0 && n < 256) u16_to_u8(u, n, out, (int32_t)cap);
    }
    if (!out[0]) rel_fallback(r, *v, *unit, out, cap);
    return 0;
}

static JSValue js_rel_format(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCRelTime* r = (SCRelTime*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), rel));
    if (!r) return JS_EXCEPTION;
    double v = 0;
    int unit = -1;
    char out[512];
    if (rel_prepare(ctx, r, argc, argv, &v, &unit, out, sizeof(out))) return JS_EXCEPTION;
    return JS_NewString(ctx, out);
}

/* 주의: ICU 에는 «이 부분이 숫자다」를 알려 주는 ureldatefmt_*ToResult 가 ICU 64+ 에만
   있고 시그니처도 draft 로 흔들렸다. 그것에 기대는 대신, <같은 로케일의 NumberFormat 으로
   같은 수를 찍어> 그 글자를 결과 안에서 찾는다. 숫자 체계·구분자·자릿수가 모두 같은
   데이터에서 나오므로 찾지 못하는 경우는 「수가 아예 안 들어간 모양」(auto 의 «어제»)뿐이고,
   그때는 사양대로 literal 조각 하나가 답이다. */
static JSValue js_rel_formatToParts(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCRelTime* r = (SCRelTime*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), rel));
    if (!r) return JS_EXCEPTION;
    double v = 0;
    int unit = -1;
    char out[512];
    if (rel_prepare(ctx, r, argc, argv, &v, &unit, out, sizeof(out))) return JS_EXCEPTION;

    double a = v < 0 ? -v : v;
    SCNumFmt nf;
    memset(&nf, 0, sizeof(nf));
    nf.min_int = 1;
    nf.min_frac = 0;
    nf.max_frac = 3;
    nf.rounding_increment = 1;
    nf.grouping = GRP_AUTO;
    nf_open(&nf, r->locale, 0);

    char num[128];
    num[0] = 0;
    nf_format_prepared(&nf, a, NULL, num, sizeof(num));

    const char* hit = num[0] ? strstr(out, num) : NULL;
    JSValue arr = JS_NewArray(ctx);
    uint32_t k = 0;
    if (!hit) {
        nf_release(&nf);
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, out));
        JS_SetPropertyUint32(ctx, arr, k++, o);
        return arr;
    }

    size_t pre = (size_t)(hit - out);
    if (pre > 0) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
        JS_SetPropertyStr(ctx, o, "value", JS_NewStringLen(ctx, out, pre));
        JS_SetPropertyUint32(ctx, arr, k++, o);
    }
    JSValue nums = nf_parts_prepared(ctx, &nf, a, NULL, "unit", REL_UNIT[unit], 0);
    nf_release(&nf);
    if (JS_IsException(nums)) { JS_FreeValue(ctx, arr); return nums; }
    int64_t cnt = 0;
    JS_GetLength(ctx, nums, &cnt);
    for (int64_t i = 0; i < cnt; i++)
        JS_SetPropertyUint32(ctx, arr, k++, JS_GetPropertyUint32(ctx, nums, (uint32_t)i));
    JS_FreeValue(ctx, nums);

    const char* rest = hit + strlen(num);
    if (*rest) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, rest));
        JS_SetPropertyUint32(ctx, arr, k++, o);
    }
    return arr;
}

static JSValue js_rel_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCRelTime* r = (SCRelTime*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), rel));
    if (!r) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, r->locale));
    JS_SetPropertyStr(ctx, o, "style", JS_NewString(ctx,
        r->style == 1 ? "short" : r->style == 2 ? "narrow" : "long"));
    JS_SetPropertyStr(ctx, o, "numeric", JS_NewString(ctx, r->numeric ? "auto" : "always"));
    JS_SetPropertyStr(ctx, o, "numberingSystem", JS_NewString(ctx, r->numbering));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, r->use_icu ? "icu" : "fallback"));
    return o;
}

static JSValue rel_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    SCRelTime* r = (SCRelTime*)calloc(1, sizeof(SCRelTime));
    if (!r) return JS_ThrowOutOfMemory(ctx);

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    static const SCEnumRow ROW_NUMERIC[] = { {"always",0}, {"auto",1}, {NULL,0} };
    static const SCEnumRow ROW_RSTYLE[]  = { {"long",0}, {"short",1}, {"narrow",2}, {NULL,0} };
    if (opt_enum(ctx, opts, "numeric", ROW_NUMERIC, 0, &r->numeric, "Intl.RelativeTimeFormat") < 0) {
        free(r);
        return JS_EXCEPTION;
    }
    if (opt_enum(ctx, opts, "style", ROW_RSTYLE, 0, &r->style, "Intl.RelativeTimeFormat") < 0) {
        free(r);
        return JS_EXCEPTION;
    }
    rel_open(r, ntags > 0 ? tags[0] : default_locale_tag(), 0);

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), rel));
    if (JS_IsException(obj)) {
        rel_release(r);
        free(r);
        return obj;
    }
    JS_SetOpaque(obj, r);
    return obj;
}

static JSValue js_rel_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), rel));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), rel)); }
    }
    JSValue r = rel_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.ListFormat
 * ====================================================================== */

typedef struct SCListFmt {
    SCUListFormatter* lf;
    char locale[96];
    char icu_locale[160];
    int  type;          /* 0 conjunction 1 disjunction 2 unit */
    int  style;         /* 0 long 1 short 2 narrow */
    int  use_icu;
    int  lang_ko;
} SCListFmt;

static JSClassDef lf_class_def;

static void lf_finalizer(JSRuntime* rt, JSValue val) {
    SCListFmt* l = (SCListFmt*)JS_GetOpaque(val, CLASS_ID(rt, lf));
    if (!l) return;
    if (l->lf && g_icu.ulistfmt_close) g_icu.ulistfmt_close(l->lf);
    free(l);
}

static JSClassDef lf_class_def = { "Intl.ListFormat", lf_finalizer, NULL, NULL, NULL };

/* 폴백 이음말 - ko/en 만 안다. [둘, 처음, 가운데, 끝] */
typedef struct { const char* two; const char* start; const char* mid; const char* end; } SCListSep;

static void lf_fallback_seps(const SCListFmt* l, SCListSep* s) {
    if (l->lang_ko) {
        if (l->type == 2)      { s->two = " ";      s->start = " ";  s->mid = " ";  s->end = " "; }
        else if (l->type == 1) { s->two = " 또는 "; s->start = ", "; s->mid = ", "; s->end = " 또는 "; }
        else                   { s->two = " 및 ";   s->start = ", "; s->mid = ", "; s->end = " 및 "; }
        return;
    }
    if (l->type == 2) {
        if (l->style == 2) { s->two = " ";  s->start = " ";  s->mid = " ";  s->end = " "; }
        else               { s->two = ", "; s->start = ", "; s->mid = ", "; s->end = ", "; }
    } else if (l->type == 1) {
        s->two = " or "; s->start = ", "; s->mid = ", "; s->end = ", or ";
    } else if (l->style == 0) {
        s->two = " and "; s->start = ", "; s->mid = ", "; s->end = ", and ";
    } else if (l->style == 1) {
        s->two = " & ";   s->start = ", "; s->mid = ", "; s->end = ", & ";
    } else {
        s->two = ", ";    s->start = ", "; s->mid = ", "; s->end = ", ";
    }
}

/* 인자 -> 문자열 배열. 주의: Array.from 으로 받아 <반복 가능한 것>을 모두 지원한다. */
static int lf_read_items(JSContext* ctx, JSValueConst arg, JSValue* out_arr, int64_t* out_n) {
    *out_n = 0;
    *out_arr = JS_UNDEFINED;
    if (JS_IsUndefined(arg)) { *out_arr = JS_NewArray(ctx); return 0; }

    JSValue global = JS_GetGlobalObject(ctx);
    JSValue arrc = JS_GetPropertyStr(ctx, global, "Array");
    JSValue from = JS_GetPropertyStr(ctx, arrc, "from");
    JSValue a = JS_Call(ctx, from, arrc, 1, (JSValueConst*)&arg);
    JS_FreeValue(ctx, from);
    JS_FreeValue(ctx, arrc);
    JS_FreeValue(ctx, global);
    if (JS_IsException(a)) return -1;

    int64_t n = 0;
    if (JS_GetLength(ctx, a, &n)) { JS_FreeValue(ctx, a); return -1; }
    for (int64_t i = 0; i < n; i++) {
        JSValue e = JS_GetPropertyUint32(ctx, a, (uint32_t)i);
        if (JS_IsException(e)) { JS_FreeValue(ctx, a); return -1; }
        int isstr = JS_IsString(e);
        JS_FreeValue(ctx, e);
        if (!isstr) {
            JS_FreeValue(ctx, a);
            JS_ThrowTypeError(ctx, "Intl.ListFormat: 목록 원소는 문자열이어야 합니다");
            return -1;
        }
    }
    *out_arr = a;
    *out_n = n;
    return 0;
}

/* 주의: 목록만은 «같은 주인이 이어지면 한 조각」 규칙을 쓸 수 없다 — ja 의 unit/narrow 처럼
     이음말이 빈 로케일에서는 원소 셋이 맞붙어 한 덩이로 합쳐진다(실측: «ABC» 하나).
     그래서 원소 구간을 <차례대로> 훑고 그 사이를 literal 로 메운다. */
static JSValue lf_parts_from_spans(JSContext* ctx, SCPartsMap* m) {
    /* 시작 위치 차례로 정렬 */
    for (int i = 1; i < m->nspans; i++) {
        SCFieldSpan t = m->spans[i];
        int j = i - 1;
        while (j >= 0 && m->spans[j].begin > t.begin) { m->spans[j + 1] = m->spans[j]; j--; }
        m->spans[j + 1] = t;
    }
    JSValue arr = JS_NewArray(ctx);
    uint32_t n = 0;
    int32_t pos = 0;
    for (int i = 0; i < m->nspans; i++) {
        if (m->spans[i].begin > pos) {
            JSValue o = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
            JS_SetPropertyStr(ctx, o, "value", js_str_u16(ctx, m->text + pos, m->spans[i].begin - pos));
            JS_SetPropertyUint32(ctx, arr, n++, o);
        }
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "element"));
        JS_SetPropertyStr(ctx, o, "value",
                          js_str_u16(ctx, m->text + m->spans[i].begin,
                                     m->spans[i].end - m->spans[i].begin));
        JS_SetPropertyUint32(ctx, arr, n++, o);
        pos = m->spans[i].end;
    }
    if (pos < m->len) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
        JS_SetPropertyStr(ctx, o, "value", js_str_u16(ctx, m->text + pos, m->len - pos));
        JS_SetPropertyUint32(ctx, arr, n++, o);
    }
    return arr;
}

/* 이미 UTF-16 으로 옮겨 둔 원소들을 잇는다. want_parts 면 조각 배열을 돌려준다.
   주의: DurationFormat 이 이것을 그대로 쓴다 — 조각을 받아 element 자리에 제 숫자 조각을
     끼워 넣는 것이 사양의 ListFormatParts 다. */
static JSValue lf_join(JSContext* ctx, SCListFmt* l, SCUChar* const* strs, const int32_t* lens,
                       int64_t n, int want_parts) {
    JSValue out = JS_UNDEFINED;
    const SCIcuApi* api = &g_icu;

    if (l->use_icu && want_parts && !api->has_listparts) {
        return JS_ThrowTypeError(ctx,
            "Intl.ListFormat.prototype.formatToParts: 이 ICU 빌드에 ulistfmt_formatStringsToResult "
            "또는 ufmtval_* 가 없습니다 (ICU %s, %s)", g_icu.version, g_icu.dll);
    }

    if (l->use_icu && api->has_listparts) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUFormattedList* res = api->ulistfmt_openResult(&ec);
        if (!SC_U_FAILURE(ec) && res) {
            ec = SC_U_ZERO_ERROR;
            api->ulistfmt_formatStringsToResult(l->lf, (const SCUChar* const*)strs, lens, (int32_t)n, res, &ec);
            if (!SC_U_FAILURE(ec)) {
                ec = SC_U_ZERO_ERROR;
                const SCUFormattedValue* fv = api->ulistfmt_resultAsValue(res, &ec);
                int32_t slen = 0;
                const SCUChar* s = (!SC_U_FAILURE(ec) && fv) ? api->ufmtval_getString(fv, &slen, &ec) : NULL;
                if (!SC_U_FAILURE(ec) && s) {
                    if (!want_parts) {
                        out = js_str_u16(ctx, s, slen);
                    } else {
                        SCPartsMap m;
                        if (pm_init(&m, s, slen)) {
                            SCUErrorCode e2 = SC_U_ZERO_ERROR;
                            SCUCFPos* p = api->ucfpos_open(&e2);
                            if (!SC_U_FAILURE(e2) && p) {
                                while (api->ufmtval_nextPosition(fv, p, &e2) && !SC_U_FAILURE(e2)) {
                                    int32_t cat = api->ucfpos_getCategory(p, &e2);
                                    int32_t fld = api->ucfpos_getField(p, &e2);
                                    int32_t b = 0, e = 0;
                                    api->ucfpos_getIndexes(p, &b, &e, &e2);
                                    if (SC_U_FAILURE(e2)) break;
                                    if (cat == SC_UFIELD_CAT_LIST && fld == SC_ULISTFMT_ELEMENT_FIELD)
                                        pm_add(&m, b, e, SC_ULISTFMT_ELEMENT_FIELD);
                                }
                                api->ucfpos_close(p);
                            }
                            if (m.ok) out = lf_parts_from_spans(ctx, &m);
                            pm_free(&m);
                        }
                    }
                }
            }
            api->ulistfmt_closeResult(res);
        }
    } else if (l->use_icu && !want_parts) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t cap = 512;
        SCUChar* buf = (SCUChar*)malloc((size_t)cap * sizeof(SCUChar));
        if (buf) {
            int32_t need = api->ulistfmt_format(l->lf, (const SCUChar* const*)strs, lens, (int32_t)n,
                                                buf, cap, &ec);
            if (ec == 15 || need >= cap) {
                SCUChar* nb = (SCUChar*)realloc(buf, ((size_t)need + 2) * sizeof(SCUChar));
                if (nb) {
                    buf = nb;
                    cap = need + 1;
                    ec = SC_U_ZERO_ERROR;
                    need = api->ulistfmt_format(l->lf, (const SCUChar* const*)strs, lens, (int32_t)n,
                                                buf, cap, &ec);
                }
            }
            if (!SC_U_FAILURE(ec) && need >= 0) out = js_str_u16(ctx, buf, need);
            free(buf);
        }
    }

    if (!JS_IsUndefined(out)) return out;

    /* ---- 폴백: ko/en. 우리가 이으므로 조각도 정확하다. ---- */
    SCListSep sp;
    lf_fallback_seps(l, &sp);
    if (!want_parts) {
        char buf[4096];
        buf[0] = 0;
        for (int64_t i = 0; i < n; i++) {
            if (i > 0) {
                const char* s = (n == 2) ? sp.two : (i == n - 1) ? sp.end : (i == 1) ? sp.start : sp.mid;
                sc_cat(buf, sizeof(buf), s);
            }
            char piece[1024];
            u16_to_u8_buf(strs[i], lens[i], piece, sizeof(piece));
            sc_cat(buf, sizeof(buf), piece);
        }
        return JS_NewString(ctx, buf);
    }
    out = JS_NewArray(ctx);
    uint32_t k = 0;
    for (int64_t i = 0; i < n; i++) {
        if (i > 0) {
            const char* s = (n == 2) ? sp.two : (i == n - 1) ? sp.end : (i == 1) ? sp.start : sp.mid;
            JSValue o = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
            JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, s));
            JS_SetPropertyUint32(ctx, out, k++, o);
        }
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "element"));
        JS_SetPropertyStr(ctx, o, "value", js_str_u16(ctx, strs[i], lens[i]));
        JS_SetPropertyUint32(ctx, out, k++, o);
    }
    return out;
}

static JSValue lf_do(JSContext* ctx, SCListFmt* l, JSValueConst arg, int want_parts) {
    JSValue a = JS_UNDEFINED;
    int64_t n = 0;
    if (lf_read_items(ctx, arg, &a, &n)) return JS_EXCEPTION;

    /* UTF-16 으로 옮긴다 - ICU 도 폴백의 조각 계산도 이것으로 한다. */
    SCUChar** strs = NULL;
    int32_t* lens = NULL;
    if (n > 0) {
        strs = (SCUChar**)calloc((size_t)n, sizeof(SCUChar*));
        lens = (int32_t*)calloc((size_t)n, sizeof(int32_t));
        if (!strs || !lens) {
            free(strs); free(lens); JS_FreeValue(ctx, a);
            return JS_ThrowOutOfMemory(ctx);
        }
        for (int64_t i = 0; i < n; i++) {
            JSValue e = JS_GetPropertyUint32(ctx, a, (uint32_t)i);
            int rc = js_to_u16(ctx, e, &strs[i], &lens[i]);
            JS_FreeValue(ctx, e);
            if (rc) {
                for (int64_t k = 0; k < n; k++) free(strs[k]);
                free(strs); free(lens); JS_FreeValue(ctx, a);
                return JS_EXCEPTION;
            }
        }
    }
    JS_FreeValue(ctx, a);

    JSValue out = lf_join(ctx, l, strs, lens, n, want_parts);

    for (int64_t i = 0; i < n; i++) free(strs[i]);
    free(strs);
    free(lens);
    return out;
}

static JSValue js_lf_format(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCListFmt* l = (SCListFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), lf));
    if (!l) return JS_EXCEPTION;
    return lf_do(ctx, l, argc > 0 ? argv[0] : JS_UNDEFINED, 0);
}

static JSValue js_lf_formatToParts(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCListFmt* l = (SCListFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), lf));
    if (!l) return JS_EXCEPTION;
    return lf_do(ctx, l, argc > 0 ? argv[0] : JS_UNDEFINED, 1);
}

static JSValue js_lf_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCListFmt* l = (SCListFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), lf));
    if (!l) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, l->locale));
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx,
        l->type == 1 ? "disjunction" : l->type == 2 ? "unit" : "conjunction"));
    JS_SetPropertyStr(ctx, o, "style", JS_NewString(ctx,
        l->style == 1 ? "short" : l->style == 2 ? "narrow" : "long"));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, l->use_icu ? "icu" : "fallback"));
    return o;
}

static void lf_open(SCListFmt* l, const char* req_tag) {
    const SCIcuApi* a = icu();
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    l->lang_ko = (strcmp(lang, "ko") == 0);
    sc_strlcpy(l->locale, req_tag, sizeof(l->locale));
    l->use_icu = 0;
    if (!a->has_listfmt) {
        sc_strlcpy(l->locale, l->lang_ko ? "ko" : (lang[0] ? lang : "en"), sizeof(l->locale));
        return;
    }
    if (!tag_to_icu_locale(req_tag, l->icu_locale, sizeof(l->icu_locale)))
        sc_strlcpy(l->icu_locale, req_tag, sizeof(l->icu_locale));
    static const int WIDTH[3] = { SC_ULISTFMT_WIDTH_WIDE, SC_ULISTFMT_WIDTH_SHORT, SC_ULISTFMT_WIDTH_NARROW };
    static const int TYPE[3]  = { SC_ULISTFMT_TYPE_AND, SC_ULISTFMT_TYPE_OR, SC_ULISTFMT_TYPE_UNITS };
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    SCUListFormatter* f = a->ulistfmt_openForType(l->icu_locale, TYPE[l->type], WIDTH[l->style], &ec);
    if (SC_U_FAILURE(ec) || !f) {
        if (f) a->ulistfmt_close(f);
        sc_strlcpy(l->locale, l->lang_ko ? "ko" : (lang[0] ? lang : "en"), sizeof(l->locale));
        return;
    }
    l->lf = f;
    l->use_icu = 1;
    filter_unicode_ext(l->locale, sizeof(l->locale), NULL);
}

static JSValue lf_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    SCListFmt* l = (SCListFmt*)calloc(1, sizeof(SCListFmt));
    if (!l) return JS_ThrowOutOfMemory(ctx);

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    static const SCEnumRow ROW_LTYPE[] = { {"conjunction",0}, {"disjunction",1}, {"unit",2}, {NULL,0} };
    static const SCEnumRow ROW_LSTYLE[] = { {"long",0}, {"short",1}, {"narrow",2}, {NULL,0} };
    if (opt_enum(ctx, opts, "type", ROW_LTYPE, 0, &l->type, "Intl.ListFormat") < 0) { free(l); return JS_EXCEPTION; }
    if (opt_enum(ctx, opts, "style", ROW_LSTYLE, 0, &l->style, "Intl.ListFormat") < 0) { free(l); return JS_EXCEPTION; }

    lf_open(l, ntags > 0 ? tags[0] : default_locale_tag());

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), lf));
    if (JS_IsException(obj)) {
        if (l->lf && g_icu.ulistfmt_close) g_icu.ulistfmt_close(l->lf);
        free(l);
        return obj;
    }
    JS_SetOpaque(obj, l);
    return obj;
}

static JSValue js_lf_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), lf));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), lf)); }
    }
    JSValue r = lf_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.Segmenter
 *
 *  주의: 인덱스는 UTF-16 코드 단위다 — 자바스크립트 문자열 인덱스와 같아야 한다.
 *    그래서 본문을 UTF-16 으로 들고 다니고, 조각만 그때그때 UTF-8 로 바꾼다.
 * ====================================================================== */

enum { SEG_GRAPHEME = 0, SEG_WORD, SEG_SENTENCE };

/* ---- 폴백 경계 판정 (ICU 없음) ------------------------------------
   UAX #29 를 <그대로> 옮기려면 유니코드 표가 통째로 필요하다. 여기서는 실무에서
   실제로 걸리는 것만 덮는다: 결합 문자 . 서로게이트 쌍 . 한글 자모 조합 . 지역
   표시자(국기) . ZWJ 이모지 . CRLF . 변이 선택자 . 피부색 수정자.
   문장 경계는 <근사>다(종결 부호 + 공백). 무엇이 답했는지는 _engine 이 말한다. */

enum { GCB_OTHER = 0, GCB_CR, GCB_LF, GCB_CONTROL, GCB_EXTEND, GCB_ZWJ, GCB_RI,
       GCB_L, GCB_V, GCB_T, GCB_LV, GCB_LVT };

static uint32_t u16_cp_at(const SCUChar* t, int32_t len, int32_t i, int32_t* adv) {
    uint32_t c = t[i];
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < len && t[i + 1] >= 0xDC00 && t[i + 1] <= 0xDFFF) {
        *adv = 2;
        return 0x10000 + ((c - 0xD800) << 10) + (t[i + 1] - 0xDC00);
    }
    *adv = 1;
    return c;
}

static int in_range(uint32_t c, uint32_t a, uint32_t b) { return c >= a && c <= b; }

static int cp_is_extend(uint32_t c) {
    return in_range(c, 0x0300, 0x036F) || in_range(c, 0x0483, 0x0489) ||
           in_range(c, 0x0591, 0x05BD) || c == 0x05BF || in_range(c, 0x05C1, 0x05C2) ||
           in_range(c, 0x05C4, 0x05C5) || c == 0x05C7 || in_range(c, 0x0610, 0x061A) ||
           in_range(c, 0x064B, 0x065F) || c == 0x0670 || in_range(c, 0x06D6, 0x06DC) ||
           in_range(c, 0x06DF, 0x06E4) || in_range(c, 0x06E7, 0x06E8) || in_range(c, 0x06EA, 0x06ED) ||
           c == 0x0711 || in_range(c, 0x0730, 0x074A) || in_range(c, 0x07A6, 0x07B0) ||
           in_range(c, 0x07EB, 0x07F3) || in_range(c, 0x0816, 0x082D) || in_range(c, 0x0859, 0x085B) ||
           in_range(c, 0x0900, 0x0902) || c == 0x093A || c == 0x093C || in_range(c, 0x0941, 0x0948) ||
           c == 0x094D || in_range(c, 0x0951, 0x0957) || in_range(c, 0x0962, 0x0963) ||
           c == 0x0E31 || in_range(c, 0x0E34, 0x0E3A) || in_range(c, 0x0E47, 0x0E4E) ||
           c == 0x0EB1 || in_range(c, 0x0EB4, 0x0EBC) || in_range(c, 0x0EC8, 0x0ECD) ||
           in_range(c, 0x0F71, 0x0F84) || in_range(c, 0x0F86, 0x0F87) || in_range(c, 0x0F8D, 0x0FBC) ||
           in_range(c, 0x135D, 0x135F) || in_range(c, 0x1AB0, 0x1AFF) || in_range(c, 0x1DC0, 0x1DFF) ||
           in_range(c, 0x20D0, 0x20F0) || in_range(c, 0x3099, 0x309A) ||
           in_range(c, 0xA66F, 0xA672) || in_range(c, 0xA674, 0xA67D) ||
           in_range(c, 0xFE00, 0xFE0F) || in_range(c, 0xFE20, 0xFE2F) ||
           in_range(c, 0x1F3FB, 0x1F3FF) ||
           in_range(c, 0xE0020, 0xE007F) || in_range(c, 0xE0100, 0xE01EF);
}

static int cp_is_control(uint32_t c) {
    if (c == 0x0D || c == 0x0A) return 0;
    return c < 0x20 || in_range(c, 0x7F, 0x9F) || c == 0x00AD || c == 0x061C || c == 0x180E ||
           c == 0x200B || c == 0x200E || c == 0x200F || in_range(c, 0x2028, 0x202E) ||
           in_range(c, 0x2060, 0x2064) || in_range(c, 0x2066, 0x206F) || c == 0xFEFF;
}

/* 이모지처럼 생긴 것(GB11 용). 넉넉히 잡아도 ZWJ 둘레에서만 쓰이므로 해롭지 않다. */
static int cp_is_extpict(uint32_t c) {
    return c == 0x00A9 || c == 0x00AE || c == 0x203C || c == 0x2049 || c == 0x2122 ||
           in_range(c, 0x2190, 0x2BFF) || c == 0x3030 || c == 0x303D || c == 0x3297 || c == 0x3299 ||
           in_range(c, 0x1F000, 0x1FAFF) || in_range(c, 0x1FC00, 0x1FFFD);
}

static int gcb_class(uint32_t c) {
    if (c == 0x0D) return GCB_CR;
    if (c == 0x0A) return GCB_LF;
    if (c == 0x200D) return GCB_ZWJ;
    if (in_range(c, 0x1F1E6, 0x1F1FF)) return GCB_RI;
    if (cp_is_control(c)) return GCB_CONTROL;
    if (cp_is_extend(c)) return GCB_EXTEND;
    if (in_range(c, 0x1100, 0x115F) || in_range(c, 0xA960, 0xA97C)) return GCB_L;
    if (in_range(c, 0x1160, 0x11A7) || in_range(c, 0xD7B0, 0xD7C6)) return GCB_V;
    if (in_range(c, 0x11A8, 0x11FF) || in_range(c, 0xD7CB, 0xD7FB)) return GCB_T;
    if (in_range(c, 0xAC00, 0xD7A3)) return ((c - 0xAC00) % 28 == 0) ? GCB_LV : GCB_LVT;
    return GCB_OTHER;
}

static int32_t fb_grapheme_next(const SCUChar* t, int32_t len, int32_t from) {
    if (from >= len) return -1;
    int32_t i = from, adv = 0;
    uint32_t cp = u16_cp_at(t, len, i, &adv);
    int pc = gcb_class(cp);
    int pict = cp_is_extpict(cp);
    int ri = (pc == GCB_RI) ? 1 : 0;
    i += adv;
    while (i < len) {
        int32_t a2 = 0;
        uint32_t c2 = u16_cp_at(t, len, i, &a2);
        int nc = gcb_class(c2);
        int brk = 1;
        if (pc == GCB_CR && nc == GCB_LF) brk = 0;
        else if (pc == GCB_CR || pc == GCB_LF || pc == GCB_CONTROL) brk = 1;
        else if (nc == GCB_CR || nc == GCB_LF || nc == GCB_CONTROL) brk = 1;
        else if (pc == GCB_L && (nc == GCB_L || nc == GCB_V || nc == GCB_LV || nc == GCB_LVT)) brk = 0;
        else if ((pc == GCB_LV || pc == GCB_V) && (nc == GCB_V || nc == GCB_T)) brk = 0;
        else if ((pc == GCB_LVT || pc == GCB_T) && nc == GCB_T) brk = 0;
        else if (nc == GCB_EXTEND || nc == GCB_ZWJ) brk = 0;
        else if (pc == GCB_ZWJ && pict && cp_is_extpict(c2)) brk = 0;
        else if (pc == GCB_RI && nc == GCB_RI && (ri % 2) == 1) brk = 0;
        if (brk) return i;
        if (nc == GCB_RI) ri++;
        else if (nc != GCB_EXTEND && nc != GCB_ZWJ) ri = 0;
        if (cp_is_extpict(c2)) pict = 1;
        else if (nc != GCB_EXTEND && nc != GCB_ZWJ) pict = 0;
        pc = nc;
        i += a2;
    }
    return len;
}

enum { WC_OTHER = 0, WC_SPACE, WC_LETTER, WC_DIGIT, WC_HAN, WC_HIRA, WC_KATA, WC_MIDLET, WC_MIDNUM };

static int wb_class(uint32_t c) {
    if (c == ' ' || c == '\t' || c == 0x00A0 || c == 0x3000) return WC_SPACE;
    if (c >= '0' && c <= '9') return WC_DIGIT;
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_') return WC_LETTER;
    if (c == '\'' || c == 0x2019 || c == '.' || c == ':') return WC_MIDLET;
    if (c == ',' ) return WC_MIDNUM;
    if (in_range(c, 0x00C0, 0x024F) || in_range(c, 0x0370, 0x03FF) || in_range(c, 0x0400, 0x04FF) ||
        in_range(c, 0x0530, 0x058F) || in_range(c, 0x05D0, 0x05EA) || in_range(c, 0x0620, 0x064A) ||
        in_range(c, 0x0900, 0x097F) || in_range(c, 0x0E01, 0x0E2F) ||
        in_range(c, 0x1100, 0x11FF) || in_range(c, 0xAC00, 0xD7A3) || in_range(c, 0xA960, 0xA97C))
        return WC_LETTER;
    if (in_range(c, 0x3040, 0x309F)) return WC_HIRA;
    if (in_range(c, 0x30A0, 0x30FF) || in_range(c, 0x31F0, 0x31FF)) return WC_KATA;
    if (in_range(c, 0x3400, 0x4DBF) || in_range(c, 0x4E00, 0x9FFF) || in_range(c, 0xF900, 0xFAFF))
        return WC_HAN;
    if (cp_is_extend(c)) return WC_OTHER;
    return WC_OTHER;
}

/* 다음 단어 경계. *wordlike 에 «단어처럼 생겼나」를 담는다. */
static int32_t fb_word_next(const SCUChar* t, int32_t len, int32_t from, int* wordlike) {
    *wordlike = 0;
    if (from >= len) return -1;
    int32_t i = from, adv = 0;
    uint32_t cp = u16_cp_at(t, len, i, &adv);
    int cls = wb_class(cp);
    i += adv;

    if (cls == WC_LETTER || cls == WC_DIGIT || cls == WC_HAN || cls == WC_HIRA || cls == WC_KATA ||
        cls == WC_SPACE) {
        *wordlike = (cls != WC_SPACE);
        while (i < len) {
            int32_t a2 = 0;
            uint32_t c2 = u16_cp_at(t, len, i, &a2);
            int c2c = wb_class(c2);
            int join = 0;
            if (c2c == cls) join = 1;
            else if (cls != WC_SPACE && cp_is_extend(c2)) join = 1;
            else if ((cls == WC_LETTER && c2c == WC_DIGIT) || (cls == WC_DIGIT && c2c == WC_LETTER)) join = 1;
            else if (cls == WC_LETTER && c2c == WC_MIDLET) {
                /* 「don't」처럼 <글자 사이에> 있을 때만 잇는다 */
                int32_t a3 = 0;
                if (i + a2 < len) {
                    uint32_t c3 = u16_cp_at(t, len, i + a2, &a3);
                    join = (wb_class(c3) == WC_LETTER);
                }
            } else if (cls == WC_DIGIT && (c2c == WC_MIDNUM || c2 == '.')) {
                int32_t a3 = 0;
                if (i + a2 < len) {
                    uint32_t c3 = u16_cp_at(t, len, i + a2, &a3);
                    join = (wb_class(c3) == WC_DIGIT);
                }
            }
            if (!join) break;
            i += a2;
            if (wb_class(c2) == WC_MIDLET || wb_class(c2) == WC_MIDNUM) {
                int32_t a3 = 0;
                if (i < len) { u16_cp_at(t, len, i, &a3); i += a3; }
            }
        }
        return i;
    }
    /* 그 밖의 글자는 <자소 한 덩이>가 한 조각이다(결합 문자를 떼지 않기 위해). */
    int32_t g = fb_grapheme_next(t, len, from);
    return (g < 0) ? len : g;
}

static int32_t fb_sentence_next(const SCUChar* t, int32_t len, int32_t from) {
    if (from >= len) return -1;
    int32_t i = from;
    while (i < len) {
        SCUChar c = t[i];
        if (c == '.' || c == '!' || c == '?' || c == 0x3002 || c == 0xFF01 || c == 0xFF1F) {
            int32_t j = i + 1;
            while (j < len && (t[j] == '.' || t[j] == '!' || t[j] == '?')) j++;
            while (j < len && (t[j] == '"' || t[j] == '\'' || t[j] == ')' || t[j] == ']' ||
                               t[j] == 0x201D || t[j] == 0x2019)) j++;
            if (j >= len) return len;
            if (t[j] == ' ' || t[j] == '\t' || t[j] == '\n' || t[j] == '\r') {
                while (j < len && (t[j] == ' ' || t[j] == '\t')) j++;
                if (j < len && t[j] == '\r') { j++; if (j < len && t[j] == '\n') j++; }
                else if (j < len && t[j] == '\n') j++;
                return j;
            }
        } else if (c == '\n') {
            return i + 1;
        }
        i++;
    }
    return len;
}

/* ---- Segments / Segment Iterator ---- */

typedef struct SCSegments {
    SCUChar* text;
    int32_t  len;
    int      gran;
    char     icu_locale[160];
    SCUBreakIterator* brk;
    int      use_icu;
    int32_t  pos;          /* 반복자 전용 */
    /* 주의: 원본 문자열을 <그대로> 들고 있는다. 조각마다 UTF-16 을 UTF-8 로 되돌려
         새 문자열을 만들면 908조각짜리 글 한 번 훑는 데 6.8ms 가 든다(실측) —
         그것이 이 경로의 비용 거의 전부였다. 문자열은 다른 객체를 가리키지 못해
         순환이 생기지 않으므로 gc_mark 없이 붙들어도 안전하다. */
    JSValue  input;
} SCSegments;

static JSClassDef seg_class_def;
static JSClassDef segs_class_def;
static JSClassDef segit_class_def;

typedef struct SCSegmenter {
    char locale[96];
    char icu_locale[160];
    int  gran;
    int  use_icu;
} SCSegmenter;

static void segments_free(JSRuntime* rt, SCSegments* s) {
    if (!s) return;
    if (s->brk && g_icu.ubrk_close) g_icu.ubrk_close(s->brk);
    JS_FreeValueRT(rt, s->input);
    free(s->text);
    free(s);
}

static void seg_finalizer(JSRuntime* rt, JSValue val) {
    SCSegmenter* s = (SCSegmenter*)JS_GetOpaque(val, CLASS_ID(rt, seg));
    free(s);
}
static void segs_finalizer(JSRuntime* rt, JSValue val) {
    segments_free(rt, (SCSegments*)JS_GetOpaque(val, CLASS_ID(rt, segs)));
}
static void segit_finalizer(JSRuntime* rt, JSValue val) {
    segments_free(rt, (SCSegments*)JS_GetOpaque(val, CLASS_ID(rt, segit)));
}

static JSClassDef seg_class_def   = { "Intl.Segmenter", seg_finalizer, NULL, NULL, NULL };
static JSClassDef segs_class_def  = { "Segments", segs_finalizer, NULL, NULL, NULL };
static JSClassDef segit_class_def = { "Segment Iterator", segit_finalizer, NULL, NULL, NULL };

/* UTF-16 본문을 복사해 Segments 상태를 만든다. NULL = 메모리 부족.
   input 은 <소유권이 넘어온> 문자열 값이다(실패해도 이 함수가 해제한다). */
static SCSegments* segments_new(JSContext* ctx, const SCUChar* text, int32_t len, int gran,
                                const char* icu_locale, int use_icu, JSValue input) {
    SCSegments* s = (SCSegments*)calloc(1, sizeof(SCSegments));
    if (!s) { JS_FreeValue(ctx, input); return NULL; }
    s->input = input;
    s->text = (SCUChar*)malloc(((size_t)len + 1) * sizeof(SCUChar));
    if (!s->text) { JS_FreeValue(ctx, input); free(s); return NULL; }
    memcpy(s->text, text, (size_t)len * sizeof(SCUChar));
    s->text[len] = 0;
    s->len = len;
    s->gran = gran;
    s->use_icu = use_icu;
    sc_strlcpy(s->icu_locale, icu_locale, sizeof(s->icu_locale));
    if (use_icu && g_icu.has_brk) {
        static const int BT[3] = { SC_UBRK_CHARACTER, SC_UBRK_WORD, SC_UBRK_SENTENCE };
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        s->brk = g_icu.ubrk_open(BT[gran], s->icu_locale, s->text, s->len, &ec);
        if (SC_U_FAILURE(ec) || !s->brk) { s->brk = NULL; s->use_icu = 0; }
    } else {
        s->use_icu = 0;
    }
    return s;
}

/* from 다음 경계. -1 = 끝. */
static int32_t segments_next(SCSegments* s, int32_t from, int* wordlike) {
    *wordlike = 0;
    if (from >= s->len) return -1;
    if (s->brk) {
        int32_t e = g_icu.ubrk_following(s->brk, from);
        if (e == SC_UBRK_DONE) return -1;
        if (s->gran == SEG_WORD)
            *wordlike = (g_icu.ubrk_getRuleStatus(s->brk) >= SC_UBRK_WORD_NONE_LIMIT);
        return e;
    }
    if (s->gran == SEG_WORD) return fb_word_next(s->text, s->len, from, wordlike);
    if (s->gran == SEG_SENTENCE) return fb_sentence_next(s->text, s->len, from);
    return fb_grapheme_next(s->text, s->len, from);
}

/* idx 를 품는 조각. 0 = 없음(범위 밖). */
static int segments_containing(SCSegments* s, int32_t idx, int32_t* b, int32_t* e, int* wordlike) {
    *wordlike = 0;
    if (idx < 0 || idx >= s->len) return 0;
    if (s->brk) {
        int32_t start = g_icu.ubrk_preceding(s->brk, idx + 1);
        if (start == SC_UBRK_DONE) start = 0;
        int32_t end = g_icu.ubrk_following(s->brk, idx);
        if (end == SC_UBRK_DONE) end = s->len;
        if (s->gran == SEG_WORD)
            *wordlike = (g_icu.ubrk_getRuleStatus(s->brk) >= SC_UBRK_WORD_NONE_LIMIT);
        *b = start;
        *e = end;
        return 1;
    }
    int32_t p = 0;
    for (;;) {
        int wl = 0;
        int32_t n = segments_next(s, p, &wl);
        /* 주의: 경계가 앞으로 가지 않으면 멈춘다 — 규칙을 손보다 한 칸도 못 나아가는 경우를
             만들면 여기서 프로세스가 통째로 굳는다. */
        if (n <= p) return 0;
        if (idx < n) { *b = p; *e = n; *wordlike = wl; return 1; }
        p = n;
    }
}

/* {segment, index, input, isWordLike} 하나를 만든다. */
static JSValue segment_result(JSContext* ctx, SCSegments* s, int32_t b, int32_t e, int wordlike) {
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "segment", js_str_u16(ctx, s->text + b, e - b));
    JS_SetPropertyStr(ctx, o, "index", JS_NewInt32(ctx, b));
    JS_SetPropertyStr(ctx, o, "input", JS_DupValue(ctx, s->input));
    if (s->gran == SEG_WORD) JS_SetPropertyStr(ctx, o, "isWordLike", JS_NewBool(ctx, wordlike));
    return o;
}

static JSValue js_segit_next(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCSegments* s = (SCSegments*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), segit));
    if (!s) return JS_EXCEPTION;
    JSValue r = JS_NewObject(ctx);
    int wl = 0;
    int32_t e = segments_next(s, s->pos, &wl);
    if (e < 0 || e <= s->pos) {
        JS_SetPropertyStr(ctx, r, "value", JS_UNDEFINED);
        JS_SetPropertyStr(ctx, r, "done", JS_TRUE);
        return r;
    }
    JS_SetPropertyStr(ctx, r, "value", segment_result(ctx, s, s->pos, e, wl));
    JS_SetPropertyStr(ctx, r, "done", JS_FALSE);
    s->pos = e;
    return r;
}

static JSValue js_self(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    return JS_DupValue(ctx, this_val);
}

static JSValue js_segs_iterator(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCSegments* s = (SCSegments*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), segs));
    if (!s) return JS_EXCEPTION;
    SCSegments* it = segments_new(ctx, s->text, s->len, s->gran, s->icu_locale, s->use_icu,
                                  JS_DupValue(ctx, s->input));
    if (!it) return JS_ThrowOutOfMemory(ctx);
    JSValue proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), segit));
    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), segit));
    JS_FreeValue(ctx, proto);
    if (JS_IsException(obj)) { segments_free(JS_GetRuntime(ctx), it); return obj; }
    JS_SetOpaque(obj, it);
    return obj;
}

static JSValue js_segs_containing(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCSegments* s = (SCSegments*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), segs));
    if (!s) return JS_EXCEPTION;
    double d = 0;
    if (argc > 0 && JS_ToFloat64(ctx, &d, argv[0])) return JS_EXCEPTION;
    if (isnan(d)) d = 0;
    int32_t b = 0, e = 0, wl = 0;
    if (d < 0 || d >= (double)s->len) return JS_UNDEFINED;
    if (!segments_containing(s, (int32_t)d, &b, &e, &wl)) return JS_UNDEFINED;
    return segment_result(ctx, s, b, e, wl);
}

static JSValue js_seg_segment(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCSegmenter* sg = (SCSegmenter*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), seg));
    if (!sg) return JS_EXCEPTION;
    /* 사양대로 ToString 을 먼저 한다 — 그 문자열을 그대로 붙들어 input 으로 쓴다. */
    JSValue str = JS_ToString(ctx, (argc > 0) ? argv[0] : JS_UNDEFINED);
    if (JS_IsException(str)) return str;
    SCUChar* text = NULL;
    int32_t len = 0;
    if (js_to_u16(ctx, str, &text, &len)) { JS_FreeValue(ctx, str); return JS_EXCEPTION; }
    SCSegments* s = segments_new(ctx, text, len, sg->gran, sg->icu_locale, sg->use_icu, str);
    free(text);
    if (!s) return JS_ThrowOutOfMemory(ctx);

    JSValue proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), segs));
    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), segs));
    JS_FreeValue(ctx, proto);
    if (JS_IsException(obj)) { segments_free(JS_GetRuntime(ctx), s); return obj; }
    JS_SetOpaque(obj, s);
    return obj;
}

static JSValue js_seg_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCSegmenter* s = (SCSegmenter*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), seg));
    if (!s) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, s->locale));
    JS_SetPropertyStr(ctx, o, "granularity", JS_NewString(ctx,
        s->gran == SEG_WORD ? "word" : s->gran == SEG_SENTENCE ? "sentence" : "grapheme"));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, s->use_icu ? "icu" : "fallback"));
    return o;
}

static JSValue seg_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    SCSegmenter* s = (SCSegmenter*)calloc(1, sizeof(SCSegmenter));
    if (!s) return JS_ThrowOutOfMemory(ctx);
    static const SCEnumRow ROW_GRAN[] = { {"grapheme",SEG_GRAPHEME}, {"word",SEG_WORD},
                                          {"sentence",SEG_SENTENCE}, {NULL,0} };
    if (opt_enum(ctx, argc > 1 ? argv[1] : JS_UNDEFINED, "granularity", ROW_GRAN, SEG_GRAPHEME,
                 &s->gran, "Intl.Segmenter") < 0) {
        free(s);
        return JS_EXCEPTION;
    }
    const char* tag = ntags > 0 ? tags[0] : default_locale_tag();
    sc_strlcpy(s->locale, tag, sizeof(s->locale));
    filter_unicode_ext(s->locale, sizeof(s->locale), NULL);
    if (!tag_to_icu_locale(tag, s->icu_locale, sizeof(s->icu_locale)))
        sc_strlcpy(s->icu_locale, tag, sizeof(s->icu_locale));
    s->use_icu = icu()->has_brk ? 1 : 0;

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), seg));
    if (JS_IsException(obj)) { free(s); return obj; }
    JS_SetOpaque(obj, s);
    return obj;
}

static JSValue js_seg_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    JSValue proto;
    if (JS_IsUndefined(new_target)) {
        proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), seg));
    } else {
        proto = JS_GetPropertyStr(ctx, new_target, "prototype");
        if (JS_IsException(proto)) return proto;
        if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), seg)); }
    }
    JSValue r = seg_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.DisplayNames
 * ====================================================================== */

enum { DN_LANGUAGE = 0, DN_REGION, DN_SCRIPT, DN_CURRENCY, DN_CALENDAR, DN_DATETIMEFIELD };

typedef struct SCDispNames {
    SCULocaleDisplayNames* ldn;
    SCUDatePatternGen*     dtpg;
    char locale[96];
    char icu_locale[160];
    int  type;
    int  style;          /* 0 long 1 short 2 narrow */
    int  fallback_none;  /* fallback: 'none' */
    int  lang_standard;  /* languageDisplay: 'standard' */
    int  use_icu;
    int  lang_ko;
} SCDispNames;

static JSClassDef dn_class_def;

static void dn_finalizer(JSRuntime* rt, JSValue val) {
    SCDispNames* d = (SCDispNames*)JS_GetOpaque(val, CLASS_ID(rt, dn));
    if (!d) return;
    if (d->ldn && g_icu.uldn_close) g_icu.uldn_close(d->ldn);
    if (d->dtpg && g_icu.udatpg_close) g_icu.udatpg_close(d->dtpg);
    free(d);
}

static JSClassDef dn_class_def = { "Intl.DisplayNames", dn_finalizer, NULL, NULL, NULL };

/* 폴백 표 - ko/en 의 지역·언어만. 여기 없으면 fallback 규칙대로 코드나 undefined 다. */
typedef struct { const char* code; const char* en; const char* ko; } SCNameRow;

static const SCNameRow DN_REGION_TABLE[] = {
    {"KR","South Korea","대한민국"}, {"KP","North Korea","북한"}, {"US","United States","미국"},
    {"JP","Japan","일본"}, {"CN","China","중국"}, {"TW","Taiwan","대만"},
    {"HK","Hong Kong SAR China","홍콩"}, {"GB","United Kingdom","영국"}, {"DE","Germany","독일"},
    {"FR","France","프랑스"}, {"ES","Spain","스페인"}, {"IT","Italy","이탈리아"},
    {"RU","Russia","러시아"}, {"CA","Canada","캐나다"}, {"AU","Australia","호주"},
    {"IN","India","인도"}, {"BR","Brazil","브라질"}, {"MX","Mexico","멕시코"},
    {"NL","Netherlands","네덜란드"}, {"SE","Sweden","스웨덴"}, {"NO","Norway","노르웨이"},
    {"DK","Denmark","덴마크"}, {"FI","Finland","핀란드"}, {"PL","Poland","폴란드"},
    {"TR","Turkey","튀르키예"}, {"TH","Thailand","태국"}, {"VN","Vietnam","베트남"},
    {"ID","Indonesia","인도네시아"}, {"PH","Philippines","필리핀"}, {"SG","Singapore","싱가포르"},
    {"MY","Malaysia","말레이시아"}, {"NZ","New Zealand","뉴질랜드"}, {"CH","Switzerland","스위스"},
    {"AT","Austria","오스트리아"}, {"BE","Belgium","벨기에"}, {"PT","Portugal","포르투갈"},
    {"GR","Greece","그리스"}, {"EG","Egypt","이집트"}, {"SA","Saudi Arabia","사우디아라비아"},
    {"ZA","South Africa","남아프리카"}, {"AR","Argentina","아르헨티나"}, {"CL","Chile","칠레"},
    {NULL,NULL,NULL}
};

static const SCNameRow DN_LANG_TABLE[] = {
    {"ko","Korean","한국어"}, {"en","English","영어"}, {"ja","Japanese","일본어"},
    {"zh","Chinese","중국어"}, {"de","German","독일어"}, {"fr","French","프랑스어"},
    {"es","Spanish","스페인어"}, {"it","Italian","이탈리아어"}, {"ru","Russian","러시아어"},
    {"pt","Portuguese","포르투갈어"}, {"ar","Arabic","아랍어"}, {"hi","Hindi","힌디어"},
    {"th","Thai","태국어"}, {"vi","Vietnamese","베트남어"}, {"id","Indonesian","인도네시아어"},
    {"nl","Dutch","네덜란드어"}, {"sv","Swedish","스웨덴어"}, {"pl","Polish","폴란드어"},
    {"tr","Turkish","튀르키예어"}, {"da","Danish","덴마크어"}, {"fi","Finnish","핀란드어"},
    {"no","Norwegian","노르웨이어"}, {"el","Greek","그리스어"}, {"he","Hebrew","히브리어"},
    {NULL,NULL,NULL}
};

static const char* dn_table_lookup(const SCNameRow* tbl, const char* code, int ko) {
    for (int i = 0; tbl[i].code; i++)
        if (_stricmp(tbl[i].code, code) == 0) return ko ? tbl[i].ko : tbl[i].en;
    return NULL;
}

/* ECMA-402 의 dateTimeField 코드 -> UDateTimePatternField */
static int dn_dtf_field(const char* s) {
    static const char* const N[] = { "era", "year", "quarter", "month", "weekOfYear", "weekOfMonth",
                                     "weekday", "dayOfYear", "dayOfWeekInMonth", "day", "dayPeriod",
                                     "hour", "minute", "second", "fractionalSecond", "timeZoneName" };
    for (int i = 0; i < 16; i++) if (strcmp(N[i], s) == 0) return i;
    return -1;
}

static int dn_code_valid(int type, const char* s) {
    size_t n = strlen(s);
    switch (type) {
    case DN_REGION:
        if (n == 2) return isalpha((unsigned char)s[0]) && isalpha((unsigned char)s[1]);
        if (n == 3) return isdigit((unsigned char)s[0]) && isdigit((unsigned char)s[1]) &&
                           isdigit((unsigned char)s[2]);
        return 0;
    case DN_SCRIPT:
        if (n != 4) return 0;
        for (int i = 0; i < 4; i++) if (!isalpha((unsigned char)s[i])) return 0;
        return 1;
    case DN_CURRENCY:
        if (n != 3) return 0;
        for (int i = 0; i < 3; i++) if (!isalpha((unsigned char)s[i])) return 0;
        return 1;
    case DN_LANGUAGE:   return tag_structurally_valid(s);
    case DN_CALENDAR:   return is_locale_type_value(s);
    default:            return dn_dtf_field(s) >= 0;
    }
}

static JSValue js_dn_of(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    SCDispNames* d = (SCDispNames*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dn));
    if (!d) return JS_EXCEPTION;
    if (argc < 1) return JS_ThrowTypeError(ctx, "Intl.DisplayNames.prototype.of: 인자가 필요합니다");
    const char* cs = JS_ToCString(ctx, argv[0]);
    if (!cs) return JS_EXCEPTION;

    char code[128];
    sc_strlcpy(code, cs, sizeof(code));
    JS_FreeCString(ctx, cs);

    if (!dn_code_valid(d->type, code))
        return JS_ThrowRangeError(ctx, "Intl.DisplayNames.prototype.of: invalid code: %s", code);

    /* 코드 정규화 - region 은 대문자, script 는 첫 글자만 대문자, currency 는 대문자 */
    if (d->type == DN_REGION || d->type == DN_CURRENCY) {
        for (int i = 0; code[i]; i++) code[i] = (char)toupper((unsigned char)code[i]);
    } else if (d->type == DN_SCRIPT) {
        code[0] = (char)toupper((unsigned char)code[0]);
        for (int i = 1; code[i]; i++) code[i] = (char)tolower((unsigned char)code[i]);
    } else if (d->type == DN_LANGUAGE) {
        char canon[96];
        if (canonicalize_tag(code, canon, sizeof(canon))) sc_strlcpy(code, canon, sizeof(code));
    }

    char name[512];
    name[0] = 0;
    const SCIcuApi* a = &g_icu;
    SCUChar u[512];

    if (d->use_icu && d->ldn) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t n = 0;
        switch (d->type) {
        case DN_LANGUAGE: {
            char loc[160];
            if (!tag_to_icu_locale(code, loc, sizeof(loc))) sc_strlcpy(loc, code, sizeof(loc));
            n = a->uldn_localeDisplayName(d->ldn, loc, u, 512, &ec);
            break;
        }
        case DN_REGION:  n = a->uldn_regionDisplayName(d->ldn, code, u, 512, &ec); break;
        case DN_SCRIPT:  n = a->uldn_scriptDisplayName(d->ldn, code, u, 512, &ec); break;
        case DN_CALENDAR: {
            /* 주의: uldn_keyValueDisplayName 은 <옛 이름>을 받는다 — BCP-47 의 'gregory' 를
                 그대로 넘기면 아무것도 못 찾고 코드가 그대로 돌아온다('gregorian' 이어야 한다). */
            const char* legacy = code;
            if (a->uloc_toLegacyType) {
                const char* t = a->uloc_toLegacyType("calendar", code);
                if (t && *t) legacy = t;
            }
            if (a->uldn_keyValueDisplayName)
                n = a->uldn_keyValueDisplayName(d->ldn, "calendar", legacy, u, 512, &ec);
            break;
        }
        default: break;
        }
        if (!SC_U_FAILURE(ec) && n > 0) u16_to_u8(u, n, name, (int32_t)sizeof(name));
    }
    if (!name[0] && d->type == DN_CURRENCY && a->has_ucurrname) {
        SCUChar cu[8];
        int32_t clen = 0;
        ascii_to_u16(code, cu, &clen);
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUBool choice = 0;
        int32_t len = 0;
        int style = (d->style == 2) ? SC_UCURR_NARROW_SYMBOL_NAME : SC_UCURR_LONG_NAME;
        const SCUChar* s = a->ucurr_getName(cu, d->icu_locale, style, &choice, &len, &ec);
        if (!SC_U_FAILURE(ec) && s && len > 0) u16_to_u8(s, len, name, (int32_t)sizeof(name));
    }
    if (!name[0] && d->type == DN_DATETIMEFIELD && d->dtpg && a->udatpg_getFieldDisplayName) {
        int fld = dn_dtf_field(code);
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t n = a->udatpg_getFieldDisplayName(d->dtpg, fld, SC_UDATPG_WIDE, u, 512, &ec);
        if (!SC_U_FAILURE(ec) && n > 0) u16_to_u8(u, n, name, (int32_t)sizeof(name));
    }

    /* ICU 가 못 준 자리: ko/en 의 작은 표로 메운다. */
    if (!name[0]) {
        const char* hit = NULL;
        if (d->type == DN_REGION) hit = dn_table_lookup(DN_REGION_TABLE, code, d->lang_ko);
        else if (d->type == DN_LANGUAGE) {
            char lang[16];
            tag_language(code, lang, sizeof(lang));
            hit = dn_table_lookup(DN_LANG_TABLE, lang, d->lang_ko);
        }
        if (hit) sc_strlcpy(name, hit, sizeof(name));
    }

    /* 주의: ICU 는 이름을 못 찾으면 <코드를 그대로> 돌려준다 - 그것을 「찾았다」로 보면
         fallback:'none' 이 아무 일도 하지 않는다. 코드와 같으면 못 찾은 것으로 본다. */
    if (name[0] && strcmp(name, code) == 0) name[0] = 0;
    if (name[0]) return JS_NewString(ctx, name);
    if (d->fallback_none) return JS_UNDEFINED;
    return JS_NewString(ctx, code);
}

static JSValue js_dn_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCDispNames* d = (SCDispNames*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dn));
    if (!d) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, d->locale));
    JS_SetPropertyStr(ctx, o, "style", JS_NewString(ctx,
        d->style == 1 ? "short" : d->style == 2 ? "narrow" : "long"));
    static const char* const TN[] = { "language", "region", "script", "currency", "calendar",
                                      "dateTimeField" };
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, TN[d->type]));
    JS_SetPropertyStr(ctx, o, "fallback", JS_NewString(ctx, d->fallback_none ? "none" : "code"));
    if (d->type == DN_LANGUAGE)
        JS_SetPropertyStr(ctx, o, "languageDisplay",
                          JS_NewString(ctx, d->lang_standard ? "standard" : "dialect"));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, d->use_icu ? "icu" : "fallback"));
    return o;
}

static JSValue dn_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    if (!JS_IsObject(opts))
        return JS_ThrowTypeError(ctx, "Intl.DisplayNames: options 는 객체여야 합니다(type 이 필수입니다)");

    SCDispNames* d = (SCDispNames*)calloc(1, sizeof(SCDispNames));
    if (!d) return JS_ThrowOutOfMemory(ctx);

    static const SCEnumRow ROW_DNSTYLE[] = { {"long",0}, {"short",1}, {"narrow",2}, {NULL,0} };
    static const SCEnumRow ROW_DNTYPE[]  = { {"language",DN_LANGUAGE}, {"region",DN_REGION},
                                             {"script",DN_SCRIPT}, {"currency",DN_CURRENCY},
                                             {"calendar",DN_CALENDAR},
                                             {"dateTimeField",DN_DATETIMEFIELD}, {NULL,0} };
    static const SCEnumRow ROW_DNFB[]    = { {"code",0}, {"none",1}, {NULL,0} };
    static const SCEnumRow ROW_DNLD[]    = { {"dialect",0}, {"standard",1}, {NULL,0} };

    if (opt_enum(ctx, opts, "style", ROW_DNSTYLE, 0, &d->style, "Intl.DisplayNames") < 0) goto fail;
    char tbuf[40];
    int rc = opt_str(ctx, opts, "type", tbuf, sizeof(tbuf), "");
    if (rc < 0) goto fail;
    if (rc == 0) {
        free(d);
        return JS_ThrowTypeError(ctx, "Intl.DisplayNames: type 옵션이 필요합니다");
    }
    if (opt_enum(ctx, opts, "type", ROW_DNTYPE, DN_LANGUAGE, &d->type, "Intl.DisplayNames") < 0) goto fail;
    if (opt_enum(ctx, opts, "fallback", ROW_DNFB, 0, &d->fallback_none, "Intl.DisplayNames") < 0) goto fail;
    if (opt_enum(ctx, opts, "languageDisplay", ROW_DNLD, 0, &d->lang_standard, "Intl.DisplayNames") < 0) goto fail;

    const char* tag = ntags > 0 ? tags[0] : default_locale_tag();
    char lang[16];
    tag_language(tag, lang, sizeof(lang));
    d->lang_ko = (strcmp(lang, "ko") == 0);
    sc_strlcpy(d->locale, tag, sizeof(d->locale));
    filter_unicode_ext(d->locale, sizeof(d->locale), NULL);
    if (!tag_to_icu_locale(tag, d->icu_locale, sizeof(d->icu_locale)))
        sc_strlcpy(d->icu_locale, tag, sizeof(d->icu_locale));

    const SCIcuApi* a = icu();
    if (a->has_uldn) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        d->ldn = a->uldn_open(d->icu_locale,
                              d->lang_standard ? SC_ULDN_STANDARD_NAMES : SC_ULDN_DIALECT_NAMES, &ec);
        if (SC_U_FAILURE(ec)) d->ldn = NULL;
        if (d->ldn) d->use_icu = 1;
    }
    if (d->type == DN_DATETIMEFIELD && a->has_fielddn) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        d->dtpg = a->udatpg_open(d->icu_locale, &ec);
        if (SC_U_FAILURE(ec)) d->dtpg = NULL;
        if (d->dtpg) d->use_icu = 1;
    }
    if (d->type == DN_CURRENCY && a->has_ucurrname) d->use_icu = 1;
    if (!d->use_icu) sc_strlcpy(d->locale, d->lang_ko ? "ko" : (lang[0] ? lang : "en"), sizeof(d->locale));

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), dn));
    if (JS_IsException(obj)) {
        if (d->ldn && g_icu.uldn_close) g_icu.uldn_close(d->ldn);
        if (d->dtpg && g_icu.udatpg_close) g_icu.udatpg_close(d->dtpg);
        free(d);
        return obj;
    }
    JS_SetOpaque(obj, d);
    return obj;

fail:
    free(d);
    return JS_EXCEPTION;
}

static JSValue js_dn_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    /* 주의: Intl.DisplayNames 는 <반드시> new 로 불러야 한다(ECMA-402). */
    if (JS_IsUndefined(new_target))
        return JS_ThrowTypeError(ctx, "Intl.DisplayNames: new 없이 부를 수 없습니다");
    JSValue proto = JS_GetPropertyStr(ctx, new_target, "prototype");
    if (JS_IsException(proto)) return proto;
    if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), dn)); }
    JSValue r = dn_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.supportedValuesOf
 * ====================================================================== */

typedef struct SCStrList {
    char** v;
    int    n;
    int    cap;
} SCStrList;

static void sl_add(SCStrList* l, const char* s) {
    if (!s || !*s) return;
    if (l->n == l->cap) {
        int cap = l->cap ? l->cap * 2 : 64;
        char** p = (char**)realloc(l->v, (size_t)cap * sizeof(char*));
        if (!p) return;
        l->v = p;
        l->cap = cap;
    }
    size_t n = strlen(s) + 1;
    char* d = (char*)malloc(n);
    if (!d) return;
    memcpy(d, s, n);
    l->v[l->n++] = d;
}

static void sl_free(SCStrList* l) {
    for (int i = 0; i < l->n; i++) free(l->v[i]);
    free(l->v);
    l->v = NULL;
    l->n = l->cap = 0;
}

static int sl_cmp(const void* a, const void* b) {
    return strcmp(*(const char* const*)a, *(const char* const*)b);
}

static void sl_from_enum(SCStrList* l, SCUEnumeration* e) {
    if (!e) return;
    for (;;) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        const char* s = g_icu.uenum_next(e, NULL, &ec);
        if (SC_U_FAILURE(ec) || !s) break;
        sl_add(l, s);
    }
    g_icu.uenum_close(e);
}

static JSValue js_supportedValuesOf(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)this_val;
    const char* key = (argc > 0) ? JS_ToCString(ctx, argv[0]) : NULL;
    if (!key) return JS_ThrowTypeError(ctx, "Intl.supportedValuesOf: key 가 필요합니다");

    char k[40];
    sc_strlcpy(k, key, sizeof(k));
    JS_FreeCString(ctx, key);

    const SCIcuApi* a = icu();
    SCStrList l;
    memset(&l, 0, sizeof(l));

    if (strcmp(k, "unit") == 0) {
        /* 주의: 단위 목록은 ICU 가 아니라 <사양>이 정한다 - UNIT_MAP 이 그 목록이다. */
        for (int i = 0; UNIT_MAP[i].js; i++) sl_add(&l, UNIT_MAP[i].js);
    } else if (strcmp(k, "calendar") == 0) {
        if (a->ucal_getKeywordValuesForLocale && a->uenum_next && a->uenum_close) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucal_getKeywordValuesForLocale("calendar", NULL, 0, &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
        }
        if (l.n == 0) { sl_add(&l, "gregory"); sl_add(&l, "iso8601"); }
        /* ICU 는 'gregorian' 같은 옛 이름을 줄 수 있다 - BCP-47 형으로 바꾼다. */
        for (int i = 0; i < l.n; i++) {
            if (a->uloc_toUnicodeLocaleType) {
                const char* u = a->uloc_toUnicodeLocaleType("calendar", l.v[i]);
                if (u && *u && strcmp(u, l.v[i]) != 0) {
                    char* d = (char*)malloc(strlen(u) + 1);
                    if (d) { strcpy(d, u); free(l.v[i]); l.v[i] = d; }
                }
            }
        }
    } else if (strcmp(k, "collation") == 0) {
        if (a->ucol_getKeywordValues && a->uenum_next && a->uenum_close) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucol_getKeywordValues("collation", &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
        }
        /* 주의: 'standard'·'search' 는 -u-co- 값이 될 수 없으므로 목록에서도 뺀다. */
        int w = 0;
        for (int i = 0; i < l.n; i++) {
            if (strcmp(l.v[i], "standard") == 0 || strcmp(l.v[i], "search") == 0) { free(l.v[i]); continue; }
            if (a->uloc_toUnicodeLocaleType) {
                const char* u = a->uloc_toUnicodeLocaleType("collation", l.v[i]);
                if (u && *u && strcmp(u, l.v[i]) != 0) {
                    char* d = (char*)malloc(strlen(u) + 1);
                    if (d) { strcpy(d, u); free(l.v[i]); l.v[i] = d; }
                }
            }
            l.v[w++] = l.v[i];
        }
        l.n = w;
    } else if (strcmp(k, "currency") == 0) {
        if (a->ucurr_openISOCurrencies && a->uenum_next && a->uenum_close) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucurr_openISOCurrencies(SC_UCURR_COMMON | SC_UCURR_NON_DEPRECATED, &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
        }
        if (l.n == 0) for (int i = 0; CUR_TABLE[i].code; i++) sl_add(&l, CUR_TABLE[i].code);
    } else if (strcmp(k, "numberingSystem") == 0) {
        if (a->unumsys_openAvailableNames && a->uenum_next && a->uenum_close) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->unumsys_openAvailableNames(&ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
        }
        /* 주의: 사양은 <자릿수 10개로 도는> 체계만 센다 - 알고리즘식(roman, hebrew …)은 뺀다. */
        if (a->unumsys_openByName && a->unumsys_isAlgorithmic && a->unumsys_close) {
            int w = 0;
            for (int i = 0; i < l.n; i++) {
                SCUErrorCode ec = SC_U_ZERO_ERROR;
                SCUNumberingSystem* ns = a->unumsys_openByName(l.v[i], &ec);
                int keep = 0;
                if (!SC_U_FAILURE(ec) && ns) {
                    keep = !a->unumsys_isAlgorithmic(ns);
                    a->unumsys_close(ns);
                }
                if (keep) l.v[w++] = l.v[i];
                else free(l.v[i]);
            }
            l.n = w;
        }
        if (l.n == 0) sl_add(&l, "latn");
    } else if (strcmp(k, "timeZone") == 0) {
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUEnumeration* e = NULL;
        /* 주의: CANONICAL(1) 이 아니라 CANONICAL_LOCATION(2) 이다 — 사양이 원하는 것은
             「지역을 가리키는 표준 시간대」이고, 1 은 Etc/GMT+3 . CET . SystemV 류 같은
             자리 없는 것들까지 함께 준다(실측: 477개 대 418개). */
        if (a->ucal_openTimeZoneIDEnumeration)
            e = a->ucal_openTimeZoneIDEnumeration(SC_UCAL_ZONE_TYPE_CANONICAL_LOCATION, NULL, NULL, &ec);
        if ((!e || SC_U_FAILURE(ec)) && a->ucal_openTimeZones) {
            ec = SC_U_ZERO_ERROR;
            e = a->ucal_openTimeZones(&ec);
        }
        if (!SC_U_FAILURE(ec) && a->uenum_next && a->uenum_close) sl_from_enum(&l, e);
        else if (e && a->uenum_close) a->uenum_close(e);
        if (l.n == 0) { sl_add(&l, "UTC"); sl_add(&l, "Asia/Seoul"); }
    } else {
        JS_ThrowRangeError(ctx, "Intl.supportedValuesOf: invalid key: %s", k);
        return JS_EXCEPTION;
    }

    if (l.n > 1) qsort(l.v, (size_t)l.n, sizeof(char*), sl_cmp);
    JSValue arr = JS_NewArray(ctx);
    uint32_t n = 0;
    for (int i = 0; i < l.n; i++) {
        if (i > 0 && strcmp(l.v[i], l.v[i - 1]) == 0) continue;   /* 중복 제거 */
        JS_SetPropertyUint32(ctx, arr, n++, JS_NewString(ctx, l.v[i]));
    }
    sl_free(&l);
    return arr;
}

/* ======================================================================
 *  Intl.DurationFormat  (ECMA-402)
 *
 *  주의: ICU 에는 이 서비스에 해당하는 C 진입점이 <없다>. C++ 의 MeasureFormat 이
 *    formatMeasures 로 같은 일을 하지만 capi 가 없어 GetProcAddress 로 붙일 수 없다.
 *    그래서 사양이 적은 그대로 <NumberFormat(style:'unit') + ListFormat(type:'unit')>
 *    를 엮는다 — 사양의 PartitionDurationFormatPattern 이 실제로 그 둘로 정의돼 있어,
 *    없는 API 를 흉내 내는 것이 아니라 <적힌 대로> 짓는 것이다. 덤으로 단위 이름·복수
 *    규칙·목록 이음말이 전부 ICU 의 CLDR 에서 오므로 우리가 이고 있는 자료가 없다.
 *
 *  주의: 단 하나 ICU 에서 못 꺼내는 것이 digital 의 구분자(«h:mm:ss» 의 ':')다 —
 *    CLDR 의 durationUnit 패턴이고 C API 가 없다. ures_* 로 뒤질 수는 있으나 데이터
 *    꾸러미 이름(icudt<ver>l-unit)이 버전마다 달라 조용히 빗나간다. 그래서 <기본과
 *    다른 여섯 언어만> 표로 둔다(아래 DUR_DOT_LANGS). Node 24/ICU 78 로 286개 로케일을
 *    대조해 뽑았고, 두 자리 시(hh:mm:ss)를 쓰는 로케일은 하나도 없었다.
 *
 *  주의: format 한 번에 <단위마다> ICU 포매터를 연다(20,000회에 9초 — 호출당 약 0.1ms).
 *    캐시하지 않는 까닭은 위 「ICU 포매터 캐시」의 전제 때문이다: 빌려 준 UFormattedNumber
 *    는 스레드 안전하지 않아 <조회부터 포맷까지> 한 임계구역 안에서 끝내야 하는데,
 *    DurationFormat 은 그 사이에 목록 잇기와 조각 짜맞추기가 들어가 잠금 구간이 통째로
 *    커진다. 값비싼 것을 아끼려다 남의 스레드를 막는 쪽이 더 나쁘다고 보았다.
 * ====================================================================== */

enum { DU_YEARS = 0, DU_MONTHS, DU_WEEKS, DU_DAYS, DU_HOURS, DU_MINUTES,
       DU_SECONDS, DU_MILLI, DU_MICRO, DU_NANO, DU_COUNT };

/* 단위 스타일. 앞 넷은 DurationFormat 의 style 값이기도 하다. */
enum { DSTY_LONG = 0, DSTY_SHORT, DSTY_NARROW, DSTY_DIGITAL,
       DSTY_NUMERIC, DSTY_2DIGIT, DSTY_FRACTIONAL };

enum { DDSP_AUTO = 0, DDSP_ALWAYS };

static const char* const DUR_UNIT[DU_COUNT] = {
    "years", "months", "weeks", "days", "hours",
    "minutes", "seconds", "milliseconds", "microseconds", "nanoseconds"
};

/* NumberFormat 의 unit 이름(단수형). UNIT_MAP 에 모두 들어 있다. */
static const char* const DUR_NFUNIT[DU_COUNT] = {
    "year", "month", "week", "day", "hour",
    "minute", "second", "millisecond", "microsecond", "nanosecond"
};

/* 구분자가 ':' 가 아닌 언어(CLDR durationUnit). 그 밖은 전부 ':' 다. */
static const char* const DUR_DOT_LANGS[] = { "da", "fi", "id", "si", "smn", "su", NULL };

/* ---- ICU 없을 때의 단위 이름 (ko/en) --------------------------------
   주의: 여기까지가 폴백이 아는 전부다. 다른 언어는 ko/en 으로 떨어지고 그 사실이
     resolvedOptions().locale 에 그대로 나온다. */
typedef struct { const char* one; const char* other; } SCDurSuffix;

static const SCDurSuffix DUR_FB_EN[3][DU_COUNT] = {
    { {" year"," years"}, {" month"," months"}, {" week"," weeks"}, {" day"," days"},
      {" hour"," hours"}, {" minute"," minutes"}, {" second"," seconds"},
      {" millisecond"," milliseconds"}, {" microsecond"," microseconds"},
      {" nanosecond"," nanoseconds"} },
    { {" yr"," yrs"}, {" mth"," mths"}, {" wk"," wks"}, {" day"," days"},
      {" hr"," hr"}, {" min"," min"}, {" sec"," sec"},
      {" ms"," ms"}, {" \xce\xbcs"," \xce\xbcs"}, {" ns"," ns"} },
    { {"y","y"}, {"m","m"}, {"w","w"}, {"d","d"}, {"h","h"}, {"m","m"}, {"s","s"},
      {"ms","ms"}, {"\xce\xbcs","\xce\xbcs"}, {"ns","ns"} }
};

static const char* const DUR_FB_KO[3][DU_COUNT] = {
    { "\xeb\x85\x84", "\xea\xb0\x9c\xec\x9b\x94", "\xec\xa3\xbc", "\xec\x9d\xbc",
      "\xec\x8b\x9c\xea\xb0\x84", "\xeb\xb6\x84", "\xec\xb4\x88",
      "\xeb\xb0\x80\xeb\xa6\xac\xec\xb4\x88",
      "\xeb\xa7\x88\xec\x9d\xb4\xed\x81\xac\xeb\xa1\x9c\xec\xb4\x88",
      "\xeb\x82\x98\xeb\x85\xb8\xec\xb4\x88" },
    { "\xeb\x85\x84", "\xea\xb0\x9c\xec\x9b\x94", "\xec\xa3\xbc", "\xec\x9d\xbc",
      "\xec\x8b\x9c\xea\xb0\x84", "\xeb\xb6\x84", "\xec\xb4\x88",
      "ms", "\xce\xbcs", "ns" },
    { "\xeb\x85\x84", "\xea\xb0\x9c\xec\x9b\x94", "\xec\xa3\xbc", "\xec\x9d\xbc",
      "\xec\x8b\x9c\xea\xb0\x84", "\xeb\xb6\x84", "\xec\xb4\x88",
      "ms", "\xce\xbcs", "ns" }
};

typedef struct SCDurFmt {
    char      locale[96];
    char      icu_locale[160];
    char      numbering[16];
    int       style;                  /* DSTY_LONG..DSTY_DIGITAL */
    int       ustyle[DU_COUNT];
    int       udisplay[DU_COUNT];
    int       frac_digits;            /* -1 = 미지정 */
    char      sep[8];                 /* 시:분 과 분:초 가 같다(CLDR 실측) */
    int       two_digit_hours;
    SCListFmt lf;                     /* 목록 잇기 — type:'unit' */
    int       use_icu;
    int       fb_ko;
} SCDurFmt;

static JSClassDef dur_class_def;

static void dur_finalizer(JSRuntime* rt, JSValue val) {
    SCDurFmt* d = (SCDurFmt*)JS_GetOpaque(val, CLASS_ID(rt, dur));
    if (!d) return;
    if (d->lf.lf && g_icu.ulistfmt_close) g_icu.ulistfmt_close(d->lf.lf);
    free(d);
}

static JSClassDef dur_class_def = { "Intl.DurationFormat", dur_finalizer, NULL, NULL, NULL };

/* ---- 지속시간 레코드 ---- */

/* 사양은 <알파벳 차례>로 읽는다 — getter 가 달린 객체에서 관찰되는 순서다. */
static const struct { const char* name; int idx; } DUR_READ[DU_COUNT] = {
    {"days", DU_DAYS}, {"hours", DU_HOURS}, {"microseconds", DU_MICRO},
    {"milliseconds", DU_MILLI}, {"minutes", DU_MINUTES}, {"months", DU_MONTHS},
    {"nanoseconds", DU_NANO}, {"seconds", DU_SECONDS}, {"weeks", DU_WEEKS},
    {"years", DU_YEARS}
};

static int dur_sign(const double* v) {
    for (int i = 0; i < DU_COUNT; i++) {
        if (v[i] < 0) return -1;
        if (v[i] > 0) return 1;
    }
    return 0;
}

/* IsValidDuration — 부호가 섞이면 안 되고 크기 한계가 있다. */
static int dur_valid(const double* v) {
    int sign = 0;
    for (int i = 0; i < DU_COUNT; i++) {
        if (!isfinite(v[i])) return 0;
        if (v[i] < 0) {
            if (sign > 0) return 0;
            sign = -1;
        } else if (v[i] > 0) {
            if (sign < 0) return 0;
            sign = 1;
        }
    }
    if (fabs(v[DU_YEARS]) >= 4294967296.0) return 0;
    if (fabs(v[DU_MONTHS]) >= 4294967296.0) return 0;
    if (fabs(v[DU_WEEKS]) >= 4294967296.0) return 0;
    double secs = v[DU_DAYS] * 86400.0 + v[DU_HOURS] * 3600.0 + v[DU_MINUTES] * 60.0 +
                  v[DU_SECONDS] + v[DU_MILLI] * 1e-3 + v[DU_MICRO] * 1e-6 + v[DU_NANO] * 1e-9;
    if (!(fabs(secs) < 9007199254740992.0)) return 0;
    return 1;
}

/* ToDurationRecord. 실패하면 -1(예외 설정됨). */
static int dur_read_record(JSContext* ctx, JSValueConst input, double* v) {
    for (int i = 0; i < DU_COUNT; i++) v[i] = 0;
    if (!JS_IsObject(input)) {
        if (JS_IsString(input))
            JS_ThrowRangeError(ctx, "Intl.DurationFormat.prototype.format: 문자열은 지속시간이 아닙니다");
        else
            JS_ThrowTypeError(ctx, "Intl.DurationFormat.prototype.format: 지속시간 객체가 필요합니다");
        return -1;
    }
    int any = 0;
    for (int i = 0; i < DU_COUNT; i++) {
        JSValue p = JS_GetPropertyStr(ctx, input, DUR_READ[i].name);
        if (JS_IsException(p)) return -1;
        if (JS_IsUndefined(p)) { JS_FreeValue(ctx, p); continue; }
        double x = 0;
        int rc = JS_ToFloat64(ctx, &x, p);
        JS_FreeValue(ctx, p);
        if (rc) return -1;
        /* 주의: 정수가 아니면 RangeError 다 — 조용히 잘라 내면 1.5초가 1초로 나온다. */
        if (!isfinite(x) || x != trunc(x)) {
            JS_ThrowRangeError(ctx, "Intl.DurationFormat: %s 는 정수여야 합니다", DUR_READ[i].name);
            return -1;
        }
        v[DUR_READ[i].idx] = x;
        any = 1;
    }
    if (!any) {
        JS_ThrowTypeError(ctx, "Intl.DurationFormat.prototype.format: 지속시간 필드가 하나도 없습니다");
        return -1;
    }
    if (!dur_valid(v)) {
        JS_ThrowRangeError(ctx, "Intl.DurationFormat.prototype.format: 지속시간 값이 올바르지 않습니다");
        return -1;
    }
    return 0;
}

/* ---- 옵션 ---- */

static int dur_style_code(const char* s) {
    if (strcmp(s, "long") == 0)    return DSTY_LONG;
    if (strcmp(s, "short") == 0)   return DSTY_SHORT;
    if (strcmp(s, "narrow") == 0)  return DSTY_NARROW;
    if (strcmp(s, "digital") == 0) return DSTY_DIGITAL;
    if (strcmp(s, "numeric") == 0) return DSTY_NUMERIC;
    if (strcmp(s, "2-digit") == 0) return DSTY_2DIGIT;
    return -1;
}

static const char* dur_style_name(int c) {
    switch (c) {
    case DSTY_LONG:    return "long";
    case DSTY_SHORT:   return "short";
    case DSTY_NARROW:  return "narrow";
    case DSTY_DIGITAL: return "digital";
    case DSTY_2DIGIT:  return "2-digit";
    /* 주의: fractional 은 내부 상태다 — resolvedOptions 에는 numeric 으로 나간다(사양). */
    default:           return "numeric";
    }
}

/* GetDurationUnitOptions. 실패하면 -1(예외 설정됨). */
static int dur_unit_options(JSContext* ctx, JSValueConst opts, int u, int base_style,
                            int prev_style, int two_digit_hours, int* out_style, int* out_display) {
    /* 허용 값: 앞 넷은 long/short/narrow 만, 시·분·초는 numeric/2-digit 까지,
       ms 이하는 numeric 까지(2-digit 없음). */
    int max_code = (u <= DU_DAYS) ? DSTY_NARROW
                 : (u <= DU_SECONDS) ? DSTY_2DIGIT : DSTY_NUMERIC;

    char buf[24];
    int rc = opt_str(ctx, opts, DUR_UNIT[u], buf, sizeof(buf), "");
    if (rc < 0) return -1;

    int style = -1;
    if (rc > 0) {
        style = dur_style_code(buf);
        if (style < 0 || style > max_code || style == DSTY_DIGITAL) {
            JS_ThrowRangeError(ctx, "Intl.DurationFormat: invalid %s: %s", DUR_UNIT[u], buf);
            return -1;
        }
    }

    int display_default = DDSP_ALWAYS;
    if (style < 0) {
        if (base_style == DSTY_DIGITAL) {
            if (u < DU_HOURS || u > DU_SECONDS) display_default = DDSP_AUTO;
            style = (u <= DU_DAYS) ? DSTY_SHORT : DSTY_NUMERIC;   /* Digital Default */
        } else if (prev_style == DSTY_FRACTIONAL || prev_style == DSTY_NUMERIC ||
                   prev_style == DSTY_2DIGIT) {
            if (u != DU_MINUTES && u != DU_SECONDS) display_default = DDSP_AUTO;
            style = DSTY_NUMERIC;
        } else {
            display_default = DDSP_AUTO;
            style = base_style;
        }
    }
    if (style == DSTY_NUMERIC && u >= DU_MILLI) {
        style = DSTY_FRACTIONAL;
        display_default = DDSP_AUTO;
    }

    char dbuf[24];
    char dname[40];
    snprintf(dname, sizeof(dname), "%sDisplay", DUR_UNIT[u]);
    rc = opt_str(ctx, opts, dname, dbuf, sizeof(dbuf), "");
    if (rc < 0) return -1;
    int display = display_default;
    if (rc > 0) {
        if (strcmp(dbuf, "auto") == 0)        display = DDSP_AUTO;
        else if (strcmp(dbuf, "always") == 0) display = DDSP_ALWAYS;
        else {
            JS_ThrowRangeError(ctx, "Intl.DurationFormat: invalid %s: %s", dname, dbuf);
            return -1;
        }
    }
    if (display == DDSP_ALWAYS && style == DSTY_FRACTIONAL) {
        JS_ThrowRangeError(ctx, "Intl.DurationFormat: %s 는 소수부로 붙으므로 always 로 둘 수 없습니다",
                           DUR_UNIT[u]);
        return -1;
    }
    if (prev_style == DSTY_FRACTIONAL && style != DSTY_FRACTIONAL) {
        JS_ThrowRangeError(ctx, "Intl.DurationFormat: %s 는 소수부 뒤라 numeric 이어야 합니다",
                           DUR_UNIT[u]);
        return -1;
    }
    if (prev_style == DSTY_NUMERIC || prev_style == DSTY_2DIGIT) {
        if (style != DSTY_FRACTIONAL && style != DSTY_NUMERIC && style != DSTY_2DIGIT) {
            JS_ThrowRangeError(ctx, "Intl.DurationFormat: %s 는 numeric 뒤라 numeric 이어야 합니다",
                               DUR_UNIT[u]);
            return -1;
        }
        if (u == DU_MINUTES || u == DU_SECONDS) style = DSTY_2DIGIT;
    }
    if (u == DU_HOURS && two_digit_hours) style = DSTY_2DIGIT;

    *out_style = style;
    *out_display = display;
    return 0;
}

/* ---- 숫자 조각 ---- */

/* ComputeFractionalDigits — fractional 로 붙는 단위들을 하나의 소수로 접는다. */
static double dur_fraction(const SCDurFmt* d, const double* v) {
    double result = 0;
    double scale = 1000.0;
    for (int i = 0; i < DU_COUNT; i++) {
        if (d->ustyle[i] != DSTY_FRACTIONAL) continue;
        result += v[i] / scale;
        scale *= 1000.0;
    }
    return result;
}

static int dur_next_fractional(const SCDurFmt* d, int u) {
    if (u == DU_SECONDS) return d->ustyle[DU_MILLI] == DSTY_FRACTIONAL;
    if (u == DU_MILLI)   return d->ustyle[DU_MICRO] == DSTY_FRACTIONAL;
    if (u == DU_MICRO)   return d->ustyle[DU_NANO] == DSTY_FRACTIONAL;
    return 0;
}

/* 폴백 단위 이름. 앞에 공백이 붙어 있으면 literal 조각으로 갈린다. */
static const char* dur_fb_suffix(const SCDurFmt* d, int u, double value, int has_frac) {
    int w = (d->style == DSTY_DIGITAL) ? DSTY_SHORT : d->style;
    if (w > DSTY_NARROW) w = DSTY_SHORT;
    if (d->fb_ko) return DUR_FB_KO[w][u];
    return (value == 1.0 && !has_frac) ? DUR_FB_EN[w][u].one : DUR_FB_EN[w][u].other;
}

/* SCNumFmt 를 이 로케일의 기본값으로 채운다(사양이 nfOpts 를 빈 객체로 시작하는 자리). */
static void dur_nf_init(SCDurFmt* d, SCNumFmt* f) {
    memset(f, 0, sizeof(*f));
    f->min_int = 1;
    f->rounding_increment = 1;
    f->grouping = GRP_AUTO;
    f->min_frac = 0;
    f->max_frac = 3;
    sc_strlcpy(f->locale, d->locale, sizeof(f->locale));
    sc_strlcpy(f->icu_locale, d->icu_locale, sizeof(f->icu_locale));
    sc_strlcpy(f->numbering, d->numbering, sizeof(f->numbering));
}

/* SCNumFmt 를 ICU 포매터로 연다. 열지 못하면 0 — 호출자가 폴백을 골라야 한다.
   주의: measure-unit 스켈레톤이 거절당했는데 그대로 폴백 숫자 경로로 흘려보내면 단위 이름이
     조용히 사라져 «1 yr» 이 «1» 이 된다. 그래서 성패를 돌려준다. */
static int dur_nf_open(SCDurFmt* d, SCNumFmt* f) {
    const SCIcuApi* a = &g_icu;
    if (!d->use_icu) return 0;
    for (int level = 1; level >= 0; level--) {
        build_skeleton(f, level, f->skeleton, sizeof(f->skeleton));
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUNumberFormatter* nf = unumf_open_any(f->skeleton, f->icu_locale, &ec);
        if (!SC_U_FAILURE(ec) && nf) { f->fmt = nf; break; }
        if (nf && a->unumf_close) a->unumf_close(nf);
    }
    if (!f->fmt) return 0;
    SCUErrorCode ec = SC_U_ZERO_ERROR;
    f->res = a->unumf_openResult(&ec);
    if (SC_U_FAILURE(ec) || !f->res) {
        a->unumf_close(f->fmt);
        f->fmt = NULL;
        return 0;
    }
    f->use_icu = 1;
    f->owns = 1;
    return 1;
}

static JSValue dur_number_parts(JSContext* ctx, SCDurFmt* d, SCNumFmt* f, double value,
                                const char* unit_name) {
    dur_nf_open(d, f);
    JSValue r = nf_parts_prepared(ctx, f, value, NULL, "unit", unit_name, 1);
    nf_release(f);
    return r;
}

/* 폴백 단위 조각 — 숫자 뒤에 단위 이름을 붙인다. */
static JSValue dur_fb_unit_parts(JSContext* ctx, SCDurFmt* d, SCNumFmt* f, int u, double value) {
    char out[512];
    SCFbPart parts[80];
    int n = 0;
    fallback_format_ex(f, value, out, sizeof(out), parts, 80, &n);
    JSValue arr = fb_parts_to_array(ctx, parts, n, "unit", DUR_NFUNIT[u], 1);
    if (JS_IsException(arr)) return arr;
    uint32_t k = (uint32_t)n;
    const char* suf = dur_fb_suffix(d, u, value, f->min_frac > 0);
    if (suf[0] == ' ') {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, " "));
        JS_SetPropertyStr(ctx, o, "unit", JS_NewString(ctx, DUR_NFUNIT[u]));
        JS_SetPropertyUint32(ctx, arr, k++, o);
        suf++;
    }
    if (suf[0]) {
        JSValue o = JS_NewObject(ctx);
        JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "unit"));
        JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, suf));
        JS_SetPropertyStr(ctx, o, "unit", JS_NewString(ctx, DUR_NFUNIT[u]));
        JS_SetPropertyUint32(ctx, arr, k++, o);
    }
    return arr;
}

/* 주의: 폴백은 -0.0 의 부호를 버린다(작은 음수가 0 으로 반올림될 때 «-0» 을 내지 않으려는
     기존 규칙이다). digital 에서 «-0:02:03» 이 되어야 하는 자리만 손으로 되돌린다. */
static void dur_prepend_minus(JSContext* ctx, JSValue arr, const char* unit_name) {
    int64_t n = 0;
    if (JS_GetLength(ctx, arr, &n)) return;
    for (int64_t i = n; i > 0; i--)
        JS_SetPropertyUint32(ctx, arr, (uint32_t)i, JS_GetPropertyUint32(ctx, arr, (uint32_t)(i - 1)));
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "minusSign"));
    JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, "-"));
    if (unit_name) JS_SetPropertyStr(ctx, o, "unit", JS_NewString(ctx, unit_name));
    JS_SetPropertyUint32(ctx, arr, 0, o);
}

/* 배열 끝에 다른 배열의 조각을 잇는다(뒤 배열은 소비한다). */
static int dur_append_all(JSContext* ctx, JSValue dst, JSValue src) {
    int64_t dn = 0, sn = 0;
    if (JS_GetLength(ctx, dst, &dn) || JS_GetLength(ctx, src, &sn)) {
        JS_FreeValue(ctx, src);
        return -1;
    }
    for (int64_t i = 0; i < sn; i++)
        JS_SetPropertyUint32(ctx, dst, (uint32_t)(dn + i), JS_GetPropertyUint32(ctx, src, (uint32_t)i));
    JS_FreeValue(ctx, src);
    return 0;
}

static void dur_add_literal(JSContext* ctx, JSValue arr, const char* text) {
    int64_t n = 0;
    if (JS_GetLength(ctx, arr, &n)) return;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
    JS_SetPropertyStr(ctx, o, "value", JS_NewString(ctx, text));
    JS_SetPropertyUint32(ctx, arr, (uint32_t)n, o);
}

/* 시·분·초를 숫자꼴로 한 덩이에 담는다(FormatNumericUnits). */
static JSValue dur_numeric_units(JSContext* ctx, SCDurFmt* d, const double* v, int first,
                                 int* sign_displayed) {
    double hours = v[DU_HOURS];
    double minutes = v[DU_MINUTES];
    double seconds = v[DU_SECONDS];
    if (v[DU_MILLI] != 0 || v[DU_MICRO] != 0 || v[DU_NANO] != 0)
        seconds += dur_fraction(d, v);

    int hours_fmt = 0;
    if (first == DU_HOURS && (hours != 0 || d->udisplay[DU_HOURS] == DDSP_ALWAYS)) hours_fmt = 1;
    int seconds_fmt = (seconds != 0 || d->udisplay[DU_SECONDS] == DDSP_ALWAYS) ? 1 : 0;
    int minutes_fmt = 0;
    if (first == DU_HOURS || first == DU_MINUTES) {
        if (hours_fmt && seconds_fmt) minutes_fmt = 1;
        else if (minutes != 0 || d->udisplay[DU_MINUTES] == DDSP_ALWAYS) minutes_fmt = 1;
    }

    JSValue out = JS_NewArray(ctx);
    if (JS_IsException(out)) return out;
    int sign = dur_sign(v);

    for (int pass = 0; pass < 3; pass++) {
        int u = (pass == 0) ? DU_HOURS : (pass == 1) ? DU_MINUTES : DU_SECONDS;
        int want = (pass == 0) ? hours_fmt : (pass == 1) ? minutes_fmt : seconds_fmt;
        if (!want) continue;

        if (pass == 1 && hours_fmt) dur_add_literal(ctx, out, d->sep);
        if (pass == 2 && minutes_fmt) dur_add_literal(ctx, out, d->sep);

        double value = (pass == 0) ? hours : (pass == 1) ? minutes : seconds;
        int neg_zero = 0;
        SCNumFmt f;
        dur_nf_init(d, &f);
        f.grouping = GRP_OFF;
        if (d->ustyle[u] == DSTY_2DIGIT) f.min_int = 2;
        if (pass == 2) {
            f.has_frac_opt = 1;
            f.min_frac = (d->frac_digits >= 0) ? d->frac_digits : 0;
            f.max_frac = (d->frac_digits >= 0) ? d->frac_digits : 9;
            f.rounding_mode = SC_RM_TRUNC;
        }
        if (pass != 2 && *sign_displayed) {
            if (value == 0 && sign < 0) { value = -0.0; neg_zero = 1; }
        }
        if (!*sign_displayed) f.sign_display = SGN_NEVER;
        if (pass != 2) *sign_displayed = 0;

        JSValue p = dur_number_parts(ctx, d, &f, value, DUR_NFUNIT[u]);
        if (JS_IsException(p)) { JS_FreeValue(ctx, out); return p; }
        if (neg_zero && !f.use_icu) dur_prepend_minus(ctx, p, DUR_NFUNIT[u]);
        if (dur_append_all(ctx, out, p)) { JS_FreeValue(ctx, out); return JS_EXCEPTION; }
    }
    return out;
}

/* parts 배열의 value 를 이어 붙인다. 호출자가 free 한다. */
static char* dur_parts_text(JSContext* ctx, JSValueConst arr, size_t* outlen) {
    int64_t n = 0;
    *outlen = 0;
    if (JS_GetLength(ctx, arr, &n)) return NULL;
    size_t cap = 128, len = 0;
    char* buf = (char*)malloc(cap);
    if (!buf) return NULL;
    buf[0] = 0;
    for (int64_t i = 0; i < n; i++) {
        JSValue e = JS_GetPropertyUint32(ctx, arr, (uint32_t)i);
        JSValue vv = JS_GetPropertyStr(ctx, e, "value");
        JS_FreeValue(ctx, e);
        size_t sl = 0;
        const char* s = JS_ToCStringLen(ctx, &sl, vv);
        JS_FreeValue(ctx, vv);
        if (!s) { free(buf); return NULL; }
        if (len + sl + 1 > cap) {
            while (len + sl + 1 > cap) cap *= 2;
            char* nb = (char*)realloc(buf, cap);
            if (!nb) { JS_FreeCString(ctx, s); free(buf); return NULL; }
            buf = nb;
        }
        memcpy(buf + len, s, sl);
        len += sl;
        buf[len] = 0;
        JS_FreeCString(ctx, s);
    }
    *outlen = len;
    return buf;
}

/* PartitionDurationFormatPattern. 조각 배열을 돌려준다. */
static JSValue dur_partition(JSContext* ctx, SCDurFmt* d, const double* v) {
    JSValue lists[DU_COUNT];
    int nl = 0;
    int sign_displayed = 1;
    int sign = dur_sign(v);

    for (int u = 0; u < DU_COUNT; u++) {
        int style = d->ustyle[u];
        int numeric_found = 0;

        if (style == DSTY_NUMERIC || style == DSTY_2DIGIT) {
            JSValue g = dur_numeric_units(ctx, d, v, u, &sign_displayed);
            if (JS_IsException(g)) { for (int i = 0; i < nl; i++) JS_FreeValue(ctx, lists[i]); return g; }
            int64_t gn = 0;
            JS_GetLength(ctx, g, &gn);
            if (gn > 0) lists[nl++] = g;
            else JS_FreeValue(ctx, g);
            break;
        }

        double value = v[u];
        SCNumFmt f;
        dur_nf_init(d, &f);
        if ((u == DU_SECONDS || u == DU_MILLI || u == DU_MICRO) && dur_next_fractional(d, u)) {
            value += dur_fraction(d, v);
            f.has_frac_opt = 1;
            f.min_frac = (d->frac_digits >= 0) ? d->frac_digits : 0;
            f.max_frac = (d->frac_digits >= 0) ? d->frac_digits : 9;
            f.rounding_mode = SC_RM_TRUNC;
            numeric_found = 1;
        }

        if (value != 0 || d->udisplay[u] == DDSP_ALWAYS) {
            int neg_zero = 0;
            if (sign_displayed) {
                sign_displayed = 0;
                if (value == 0 && sign < 0) { value = -0.0; neg_zero = 1; }
            } else {
                f.sign_display = SGN_NEVER;
            }
            f.style = STY_UNIT;
            sc_strlcpy(f.unit, DUR_NFUNIT[u], sizeof(f.unit));
            f.unit_display = (style == DSTY_NARROW) ? 1 : (style == DSTY_LONG) ? 2 : 0;

            JSValue p;
            if (dur_nf_open(d, &f)) {
                p = nf_parts_prepared(ctx, &f, value, NULL, "unit", DUR_NFUNIT[u], 1);
                nf_release(&f);
            } else {
                /* 폴백에는 measure-unit 이 없다 — 숫자는 십진으로 찍고 이름은 표에서 온다. */
                f.style = STY_DECIMAL;
                p = dur_fb_unit_parts(ctx, d, &f, u, value);
                if (neg_zero && !JS_IsException(p)) dur_prepend_minus(ctx, p, DUR_NFUNIT[u]);
            }
            if (JS_IsException(p)) { for (int i = 0; i < nl; i++) JS_FreeValue(ctx, lists[i]); return p; }
            lists[nl++] = p;
        }
        if (numeric_found) break;
    }

    /* ---- ListFormatParts ---- */
    JSValue result = JS_NewArray(ctx);
    if (JS_IsException(result)) { for (int i = 0; i < nl; i++) JS_FreeValue(ctx, lists[i]); return result; }
    if (nl == 0) return result;

    SCUChar* strs[DU_COUNT];
    int32_t  lens[DU_COUNT];
    for (int i = 0; i < nl; i++) {
        size_t bl = 0;
        char* txt = dur_parts_text(ctx, lists[i], &bl);
        if (!txt) {
            for (int k = 0; k < i; k++) free(strs[k]);
            for (int k = 0; k < nl; k++) JS_FreeValue(ctx, lists[k]);
            JS_FreeValue(ctx, result);
            return JS_EXCEPTION;
        }
        int32_t need = u8_u16_len(txt, bl);
        strs[i] = (SCUChar*)malloc(((size_t)need + 1) * sizeof(SCUChar));
        if (!strs[i]) {
            free(txt);
            for (int k = 0; k < i; k++) free(strs[k]);
            for (int k = 0; k < nl; k++) JS_FreeValue(ctx, lists[k]);
            JS_FreeValue(ctx, result);
            return JS_ThrowOutOfMemory(ctx);
        }
        lens[i] = u8_to_u16_buf(txt, bl, strs[i], need);
        strs[i][lens[i]] = 0;
        free(txt);
    }

    JSValue listparts = lf_join(ctx, &d->lf, strs, lens, nl, 1);
    for (int i = 0; i < nl; i++) free(strs[i]);
    if (JS_IsException(listparts)) {
        for (int i = 0; i < nl; i++) JS_FreeValue(ctx, lists[i]);
        JS_FreeValue(ctx, result);
        return listparts;
    }

    int64_t lpn = 0;
    JS_GetLength(ctx, listparts, &lpn);
    int idx = 0;
    uint32_t outn = 0;
    for (int64_t i = 0; i < lpn; i++) {
        JSValue lp = JS_GetPropertyUint32(ctx, listparts, (uint32_t)i);
        JSValue tv = JS_GetPropertyStr(ctx, lp, "type");
        const char* t = JS_ToCString(ctx, tv);
        int is_elem = (t && strcmp(t, "element") == 0);
        if (t) JS_FreeCString(ctx, t);
        JS_FreeValue(ctx, tv);
        if (is_elem && idx < nl) {
            int64_t pn = 0;
            JS_GetLength(ctx, lists[idx], &pn);
            for (int64_t k = 0; k < pn; k++)
                JS_SetPropertyUint32(ctx, result, outn++,
                                     JS_GetPropertyUint32(ctx, lists[idx], (uint32_t)k));
            idx++;
            JS_FreeValue(ctx, lp);
        } else {
            JSValue vv = JS_GetPropertyStr(ctx, lp, "value");
            JS_FreeValue(ctx, lp);
            JSValue o = JS_NewObject(ctx);
            JS_SetPropertyStr(ctx, o, "type", JS_NewString(ctx, "literal"));
            JS_SetPropertyStr(ctx, o, "value", vv);
            JS_SetPropertyUint32(ctx, result, outn++, o);
        }
    }
    JS_FreeValue(ctx, listparts);
    for (int i = 0; i < nl; i++) JS_FreeValue(ctx, lists[i]);
    return result;
}

static JSValue js_dur_format(JSContext* ctx, JSValueConst this_val, int argc,
                             JSValueConst* argv, int magic) {
    SCDurFmt* d = (SCDurFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dur));
    if (!d) return JS_EXCEPTION;
    double v[DU_COUNT];
    if (dur_read_record(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, v)) return JS_EXCEPTION;
    JSValue parts = dur_partition(ctx, d, v);
    if (JS_IsException(parts) || magic) return parts;

    size_t len = 0;
    char* txt = dur_parts_text(ctx, parts, &len);
    JS_FreeValue(ctx, parts);
    if (!txt) return JS_EXCEPTION;
    JSValue r = JS_NewStringLen(ctx, txt, len);
    free(txt);
    return r;
}

static JSValue js_dur_resolvedOptions(JSContext* ctx, JSValueConst this_val, int argc,
                                      JSValueConst* argv) {
    (void)argc; (void)argv;
    SCDurFmt* d = (SCDurFmt*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), dur));
    if (!d) return JS_EXCEPTION;
    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "locale", JS_NewString(ctx, d->locale));
    JS_SetPropertyStr(ctx, o, "numberingSystem", JS_NewString(ctx, d->numbering));
    JS_SetPropertyStr(ctx, o, "style", JS_NewString(ctx, dur_style_name(d->style)));
    for (int u = 0; u < DU_COUNT; u++) {
        char name[40];
        JS_SetPropertyStr(ctx, o, DUR_UNIT[u], JS_NewString(ctx, dur_style_name(d->ustyle[u])));
        snprintf(name, sizeof(name), "%sDisplay", DUR_UNIT[u]);
        JS_SetPropertyStr(ctx, o, name,
                          JS_NewString(ctx, d->udisplay[u] == DDSP_ALWAYS ? "always" : "auto"));
    }
    if (d->frac_digits >= 0)
        JS_SetPropertyStr(ctx, o, "fractionalDigits", JS_NewInt32(ctx, d->frac_digits));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, d->use_icu ? "icu" : "fallback"));
    return o;
}

/* [[HourMinuteSeparator]] . [[MinuteSecondSeparator]] . [[TwoDigitHours]].
   주의: 생성자가 단위 옵션을 읽기 <전에> 정해져야 한다 — TwoDigitHours 가 hours 의 기본
     스타일을 바꾸기 때문이다(GetDurationUnitOptions 의 마지막 줄). */
static void dur_digital_format(const char* req_tag, char* sep, size_t cap, int* two_digit) {
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    sc_strlcpy(sep, ":", cap);
    for (int i = 0; DUR_DOT_LANGS[i]; i++)
        if (strcmp(lang, DUR_DOT_LANGS[i]) == 0) { sc_strlcpy(sep, ".", cap); break; }
    *two_digit = 0;
}

static void dur_open(SCDurFmt* d, const char* req_tag, const char* nu_opt) {
    const SCIcuApi* a = icu();
    char lang[16];
    tag_language(req_tag, lang, sizeof(lang));
    d->fb_ko = (strcmp(lang, "ko") == 0);

    char tag[192];
    sc_strlcpy(tag, req_tag, sizeof(tag));
    sc_strlcpy(d->numbering, "latn", sizeof(d->numbering));

    if (a->ok && nu_opt && nu_opt[0]) {
        char loc[224];
        if (tag_to_icu_locale(req_tag, loc, sizeof(loc))) {
            icu_loc_set_keyword(loc, sizeof(loc), "numbers", nu_opt);
            icu_locale_to_tag(loc, tag, sizeof(tag));
        }
    }

    d->use_icu = 0;
    if (!a->has_numfmt) {
        sc_strlcpy(d->locale, d->fb_ko ? "ko" : "en", sizeof(d->locale));
    } else {
        if (!tag_to_icu_locale(tag, d->icu_locale, sizeof(d->icu_locale)))
            sc_strlcpy(d->icu_locale, tag, sizeof(d->icu_locale));
        resolve_number_locale(tag, d->icu_locale, d->locale, sizeof(d->locale));
        resolve_numbering_system(d->icu_locale, d->numbering, sizeof(d->numbering));
        d->use_icu = 1;
    }

    /* 목록 잇기는 사양이 정한 그대로 type:'unit' 이고, digital 은 short 로 본다. */
    d->lf.type = 2;
    d->lf.style = (d->style == DSTY_DIGITAL) ? DSTY_SHORT : d->style;
    lf_open(&d->lf, d->locale);
}

static JSValue dur_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char tags[8][96];
    int ntags = 0;
    if (read_locale_list(ctx, argc > 0 ? argv[0] : JS_UNDEFINED, tags, 8, &ntags)) return JS_EXCEPTION;

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    if (!JS_IsUndefined(opts) && !JS_IsObject(opts))
        return JS_ThrowTypeError(ctx, "Intl.DurationFormat: options 는 객체여야 합니다");

    char nu[40];
    if (opt_str(ctx, opts, "numberingSystem", nu, sizeof(nu), "") < 0) return JS_EXCEPTION;
    if (nu[0] && !is_locale_type_value(nu))
        return JS_ThrowRangeError(ctx, "Intl.DurationFormat: invalid numberingSystem: %s", nu);

    char sbuf[24];
    if (opt_str(ctx, opts, "style", sbuf, sizeof(sbuf), "short") < 0) return JS_EXCEPTION;
    int style = dur_style_code(sbuf);
    if (style < 0 || style > DSTY_DIGITAL)
        return JS_ThrowRangeError(ctx, "Intl.DurationFormat: invalid style: %s", sbuf);

    SCDurFmt* d = (SCDurFmt*)calloc(1, sizeof(SCDurFmt));
    if (!d) return JS_ThrowOutOfMemory(ctx);
    d->style = style;
    d->frac_digits = -1;
    dur_digital_format(ntags > 0 ? tags[0] : default_locale_tag(),
                       d->sep, sizeof(d->sep), &d->two_digit_hours);

    int prev = -1;
    for (int u = 0; u < DU_COUNT; u++) {
        if (dur_unit_options(ctx, opts, u, style, prev, d->two_digit_hours,
                             &d->ustyle[u], &d->udisplay[u]) < 0) {
            free(d);
            return JS_EXCEPTION;
        }
        if (u >= DU_HOURS && u <= DU_MICRO) prev = d->ustyle[u];
    }

    int fd = -1;
    int rcfd = opt_int(ctx, opts, "fractionalDigits", &fd, -1);
    if (rcfd < 0) { free(d); return JS_EXCEPTION; }
    if (rcfd > 0) {
        if (fd < 0 || fd > 9) {
            free(d);
            return JS_ThrowRangeError(ctx, "Intl.DurationFormat: fractionalDigits 는 0~9 이어야 합니다");
        }
        d->frac_digits = fd;
    }

    dur_open(d, ntags > 0 ? tags[0] : default_locale_tag(), nu);

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), dur));
    if (JS_IsException(obj)) {
        if (d->lf.lf && g_icu.ulistfmt_close) g_icu.ulistfmt_close(d->lf.lf);
        free(d);
        return obj;
    }
    JS_SetOpaque(obj, d);
    return obj;
}

static JSValue js_dur_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    if (JS_IsUndefined(new_target))
        return JS_ThrowTypeError(ctx, "Intl.DurationFormat: new 없이 부를 수 없습니다");
    JSValue proto = JS_GetPropertyStr(ctx, new_target, "prototype");
    if (JS_IsException(proto)) return proto;
    if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), dur)); }
    JSValue r = dur_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  Intl.Locale
 * ====================================================================== */

static void locale_finalizer(JSRuntime* rt, JSValue val) {
    free((SCLocaleObj*)JS_GetOpaque(val, CLASS_ID(rt, locale)));
}

static JSClassDef locale_class_def = { "Intl.Locale", locale_finalizer, NULL, NULL, NULL };

/* 태그의 baseName(첫 싱글턴 앞까지). */
static void locale_base(const char* tag, char* out, size_t cap) {
    sc_strlcpy(out, tag, cap);
    for (char* p = out; *p; p++) {
        if (p[0] == '-' && p[1] && (p[2] == '-' || p[2] == 0)) { *p = 0; break; }
    }
}

/* baseName 의 i 번째 조각. 없으면 빈 문자열. */
static void locale_subtag(const char* base, int idx, char* out, size_t cap) {
    out[0] = 0;
    int seg = 0;
    const char* p = base;
    while (*p) {
        const char* q = p;
        while (*q && *q != '-') q++;
        if (seg == idx) {
            size_t n = (size_t)(q - p);
            if (n >= cap) n = cap - 1;
            memcpy(out, p, n);
            out[n] = 0;
            return;
        }
        seg++;
        p = *q ? q + 1 : q;
    }
}

static JSValue js_locale_toString(JSContext* ctx, JSValueConst this_val, int argc, JSValueConst* argv) {
    (void)argc; (void)argv;
    SCLocaleObj* l = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!l) return JS_EXCEPTION;
    return JS_NewString(ctx, l->tag);
}

enum { LG_BASENAME = 0, LG_LANGUAGE, LG_SCRIPT, LG_REGION, LG_CALENDAR, LG_CASEFIRST,
       LG_COLLATION, LG_HOURCYCLE, LG_NUMBERINGSYSTEM, LG_NUMERIC };

static JSValue js_locale_get(JSContext* ctx, JSValueConst this_val, int magic) {
    SCLocaleObj* l = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!l) return JS_EXCEPTION;
    char base[160], v[64];
    locale_base(l->tag, base, sizeof(base));
    switch (magic) {
    case LG_BASENAME: return JS_NewString(ctx, base);
    case LG_LANGUAGE:
        locale_subtag(base, 0, v, sizeof(v));
        /* 주의: 뿌리 로케일('und')의 언어는 <없음>이다 - Node 도 undefined 를 준다. */
        if (!v[0] || strcmp(v, "und") == 0) return JS_UNDEFINED;
        return JS_NewString(ctx, v);
    case LG_SCRIPT:
        locale_subtag(base, 1, v, sizeof(v));
        if (strlen(v) == 4 && isalpha((unsigned char)v[0])) return JS_NewString(ctx, v);
        return JS_UNDEFINED;
    case LG_REGION: {
        locale_subtag(base, 1, v, sizeof(v));
        if (strlen(v) == 4 && isalpha((unsigned char)v[0])) locale_subtag(base, 2, v, sizeof(v));
        size_t n = strlen(v);
        if ((n == 2 && isalpha((unsigned char)v[0])) || (n == 3 && isdigit((unsigned char)v[0])))
            return JS_NewString(ctx, v);
        return JS_UNDEFINED;
    }
    case LG_NUMERIC: {
        char t[40];
        if (!tag_u_value(l->tag, "kn", t, sizeof(t))) return JS_FALSE;
        return JS_NewBool(ctx, !t[0] || strcmp(t, "true") == 0);
    }
    default: {
        static const char* const KEYS[] = { "", "", "", "", "ca", "kf", "co", "hc", "nu" };
        char t[64];
        if (!tag_u_value(l->tag, KEYS[magic], t, sizeof(t)) || !t[0]) return JS_UNDEFINED;
        return JS_NewString(ctx, t);
    }
    }
}

/* ICU 로 maximize/minimize. ICU 가 없으면 그대로 베낀다. */
static JSValue js_locale_likely(JSContext* ctx, JSValueConst this_val, int argc,
                                JSValueConst* argv, int magic) {
    (void)argc; (void)argv;
    SCLocaleObj* l = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!l) return JS_EXCEPTION;

    char out[192];
    sc_strlcpy(out, l->tag, sizeof(out));
    const SCIcuApi* a = icu();
    if (a->has_likely) {
        char base[160], loc[192], big[192], tagout[192];
        locale_base(l->tag, base, sizeof(base));
        if (tag_to_icu_locale(base, loc, sizeof(loc))) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            if (magic == 0) a->uloc_addLikelySubtags(loc, big, (int32_t)sizeof(big), &ec);
            else            a->uloc_minimizeSubtags(loc, big, (int32_t)sizeof(big), &ec);
            if (!SC_U_FAILURE(ec) && big[0]) {
                icu_locale_to_tag(big, tagout, sizeof(tagout));
                if (tagout[0]) {
                    /* -u- 확장은 그대로 다시 붙인다. */
                    const char* ext = l->tag + strlen(base);
                    snprintf(out, sizeof(out), "%s%s", tagout, ext);
                }
            }
        }
    }

    SCLocaleObj* n = (SCLocaleObj*)calloc(1, sizeof(SCLocaleObj));
    if (!n) return JS_ThrowOutOfMemory(ctx);
    sc_strlcpy(n->tag, out, sizeof(n->tag));
    JSValue proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), locale));
    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), locale));
    JS_FreeValue(ctx, proto);
    if (JS_IsException(obj)) { free(n); return obj; }
    JS_SetOpaque(obj, n);
    return obj;
}

/* ---- 목록 접근자 (Intl Locale Info) --------------------------------
   주의: 반환 모양은 사양 그대로다: 배열 넷 + 시간대(지역이 없으면 undefined) +
     { direction } + { firstDay, weekend }.
   주의: minimalDays 는 <없다>. 2023년 개정에서 빠졌고 Node 24 도 내지 않는다 —
     CLDR 의 minDays 가 「첫 주」 계산용이라 주말 정보와 뜻이 어긋났기 때문이다.
   주의: ICU 심볼이 하나라도 없으면 일곱 개가 <함께> 폴백으로 간다(has_localeinfo).
     그때 돌려주는 값은 우리가 지어낸 것이 아니라 사양이 「자료 없음」에 대해 적어 둔
     값이다(gregory . emoji/eor . h23 . latn . 빈 목록). */

enum { LI_CALENDARS = 0, LI_COLLATIONS, LI_HOURCYCLES, LI_NUMBERINGSYSTEMS, LI_TIMEZONES };

/* baseName 의 지역 부분. 없으면 0. */
static int locale_region(const char* tag, char* out, size_t cap) {
    char base[160], v[24];
    locale_base(tag, base, sizeof(base));
    locale_subtag(base, 1, v, sizeof(v));
    if (strlen(v) == 4 && isalpha((unsigned char)v[0])) locale_subtag(base, 2, v, sizeof(v));
    size_t n = strlen(v);
    if (!((n == 2 && isalpha((unsigned char)v[0])) || (n == 3 && isdigit((unsigned char)v[0])))) return 0;
    for (size_t i = 0; i < n; i++) v[i] = (char)toupper((unsigned char)v[i]);
    sc_strlcpy(out, v, cap);
    return 1;
}

/* ICU 의 옛 이름을 BCP-47 형으로(gregorian -> gregory). 제자리에서 바꾼다. */
static void sl_to_bcp47(SCStrList* l, const char* key) {
    if (!g_icu.uloc_toUnicodeLocaleType) return;
    for (int i = 0; i < l->n; i++) {
        const char* u = g_icu.uloc_toUnicodeLocaleType(key, l->v[i]);
        if (!u || !*u || strcmp(u, l->v[i]) == 0) continue;
        char* dup = (char*)malloc(strlen(u) + 1);
        if (!dup) continue;
        strcpy(dup, u);
        free(l->v[i]);
        l->v[i] = dup;
    }
}

static JSValue sl_to_array(JSContext* ctx, SCStrList* l) {
    JSValue arr = JS_NewArray(ctx);
    uint32_t n = 0;
    for (int i = 0; i < l->n; i++) {
        if (i > 0 && strcmp(l->v[i], l->v[i - 1]) == 0) continue;
        JS_SetPropertyUint32(ctx, arr, n++, JS_NewString(ctx, l->v[i]));
    }
    return arr;
}

static JSValue js_locale_info(JSContext* ctx, JSValueConst this_val, int argc,
                              JSValueConst* argv, int magic) {
    (void)argc; (void)argv;
    SCLocaleObj* lo = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!lo) return JS_EXCEPTION;
    const SCIcuApi* a = icu();

    /* -u- 로 못 박혀 있으면 그것 하나만 돌려준다(CreateArrayFromListOrRestricted). */
    static const char* const EXTKEY[4] = { "ca", "co", "hc", "nu" };
    if (magic <= LI_NUMBERINGSYSTEMS) {
        char r[64];
        if (tag_u_value(lo->tag, EXTKEY[magic], r, sizeof(r)) && r[0]) {
            JSValue arr = JS_NewArray(ctx);
            JS_SetPropertyUint32(ctx, arr, 0, JS_NewString(ctx, r));
            return arr;
        }
    }

    char loc[192];
    if (!tag_to_icu_locale(lo->tag, loc, sizeof(loc))) sc_strlcpy(loc, lo->tag, sizeof(loc));

    SCStrList l;
    memset(&l, 0, sizeof(l));
    JSValue out = JS_UNDEFINED;

    switch (magic) {
    case LI_CALENDARS:
        if (a->has_localeinfo) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucal_getKeywordValuesForLocale("calendar", loc, 1, &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
            else if (e) a->uenum_close(e);
            sl_to_bcp47(&l, "calendar");
        }
        if (l.n == 0) sl_add(&l, "gregory");
        out = sl_to_array(ctx, &l);
        break;

    case LI_COLLATIONS: {
        if (a->has_localeinfo) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucol_getKeywordValuesForLocale("collation", loc, 0, &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
            else if (e) a->uenum_close(e);
            /* 주의: 'standard'·'search' 는 -u-co- 값이 될 수 없어 사양이 빼라고 적는다. */
            int w = 0;
            for (int i = 0; i < l.n; i++) {
                if (strcmp(l.v[i], "standard") == 0 || strcmp(l.v[i], "search") == 0) {
                    free(l.v[i]);
                    continue;
                }
                l.v[w++] = l.v[i];
            }
            l.n = w;
            sl_to_bcp47(&l, "collation");
        }
        if (l.n == 0) { sl_add(&l, "emoji"); sl_add(&l, "eor"); }
        if (l.n > 1) qsort(l.v, (size_t)l.n, sizeof(char*), sl_cmp);
        out = sl_to_array(ctx, &l);
        break;
    }

    case LI_HOURCYCLES: {
        const char* hc = "h23";
        if (a->has_localeinfo) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUDatePatternGen* g = a->udatpg_open(loc, &ec);
            if (!SC_U_FAILURE(ec) && g) {
                ec = SC_U_ZERO_ERROR;
                int32_t c = a->udatpg_getDefaultHourCycle(g, &ec);
                if (!SC_U_FAILURE(ec)) {
                    hc = (c == SC_UDAT_HC_11) ? "h11" : (c == SC_UDAT_HC_12) ? "h12" :
                         (c == SC_UDAT_HC_24) ? "h24" : "h23";
                }
                a->udatpg_close(g);
            }
        }
        out = JS_NewArray(ctx);
        JS_SetPropertyUint32(ctx, out, 0, JS_NewString(ctx, hc));
        break;
    }

    case LI_NUMBERINGSYSTEMS: {
        char nu[32];
        sc_strlcpy(nu, "latn", sizeof(nu));
        if (a->has_localeinfo) resolve_numbering_system(loc, nu, sizeof(nu));
        out = JS_NewArray(ctx);
        JS_SetPropertyUint32(ctx, out, 0, JS_NewString(ctx, nu));
        break;
    }

    default: {
        char region[8];
        if (!locale_region(lo->tag, region, sizeof(region))) return JS_UNDEFINED;
        if (a->has_localeinfo && a->ucal_openTimeZoneIDEnumeration) {
            SCUErrorCode ec = SC_U_ZERO_ERROR;
            SCUEnumeration* e = a->ucal_openTimeZoneIDEnumeration(SC_UCAL_ZONE_TYPE_CANONICAL_LOCATION,
                                                                  region, NULL, &ec);
            if (!SC_U_FAILURE(ec)) sl_from_enum(&l, e);
            else if (e) a->uenum_close(e);
        }
        if (l.n > 1) qsort(l.v, (size_t)l.n, sizeof(char*), sl_cmp);
        out = sl_to_array(ctx, &l);
        break;
    }
    }

    sl_free(&l);
    return out;
}

/* ICU 가 없을 때의 쓰기 방향. 스크립트가 먼저이고, 없으면 언어로 본다.
   주의: 닫힌 사실 목록이라 「그럴듯한 추측」이 아니다 — 여기 없는 것은 전부 ltr 이다. */
static int locale_is_rtl_fallback(const char* tag) {
    static const char* const RTL_SCRIPT[] = {
        "Adlm", "Arab", "Aran", "Hebr", "Mand", "Nkoo", "Rohg", "Samr", "Syrc",
        "Thaa", "Yezi", NULL
    };
    static const char* const RTL_LANG[] = {
        "ar", "arc", "ckb", "dv", "fa", "he", "iw", "ks", "ku", "nqo", "ps",
        "sd", "syr", "ug", "ur", "yi", NULL
    };
    char base[160], seg[24], lang[16];
    locale_base(tag, base, sizeof(base));
    locale_subtag(base, 1, seg, sizeof(seg));
    if (strlen(seg) == 4) {
        for (int i = 0; RTL_SCRIPT[i]; i++)
            if (_stricmp(seg, RTL_SCRIPT[i]) == 0) return 1;
        return 0;
    }
    tag_language(tag, lang, sizeof(lang));
    for (int i = 0; RTL_LANG[i]; i++)
        if (strcmp(lang, RTL_LANG[i]) == 0) return 1;
    return 0;
}

static JSValue js_locale_getTextInfo(JSContext* ctx, JSValueConst this_val, int argc,
                                     JSValueConst* argv) {
    (void)argc; (void)argv;
    SCLocaleObj* lo = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!lo) return JS_EXCEPTION;
    const SCIcuApi* a = icu();

    const char* dir = NULL;
    if (a->has_localeinfo) {
        char loc[192];
        if (!tag_to_icu_locale(lo->tag, loc, sizeof(loc))) sc_strlcpy(loc, lo->tag, sizeof(loc));
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        int32_t o = a->uloc_getCharacterOrientation(loc, &ec);
        if (!SC_U_FAILURE(ec)) {
            if (o == SC_ULOC_LAYOUT_RTL)      dir = "rtl";
            else if (o == SC_ULOC_LAYOUT_LTR) dir = "ltr";
        }
    } else {
        dir = locale_is_rtl_fallback(lo->tag) ? "rtl" : "ltr";
    }

    JSValue o = JS_NewObject(ctx);
    /* 주의: 방향을 못 정하면 속성을 아예 달지 않는다(사양) — 'ltr' 로 메우면 틀린 답이 된다. */
    if (dir) JS_SetPropertyStr(ctx, o, "direction", JS_NewString(ctx, dir));
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, a->has_localeinfo ? "icu" : "fallback"));
    return o;
}

/* -u-fw- 로 첫 요일을 덮어썼으면 그 ISO 값(1~7), 아니면 0. */
static int locale_fw_override(const char* tag) {
    static const struct { const char* name; int iso; } FW[] = {
        {"mon",1}, {"tue",2}, {"wed",3}, {"thu",4}, {"fri",5}, {"sat",6}, {"sun",7},
        {"1",1}, {"2",2}, {"3",3}, {"4",4}, {"5",5}, {"6",6}, {"7",7}, {"0",7}, {NULL,0}
    };
    char v[24];
    if (!tag_u_value(tag, "fw", v, sizeof(v)) || !v[0]) return 0;
    for (int i = 0; FW[i].name; i++)
        if (strcmp(v, FW[i].name) == 0) return FW[i].iso;
    return 0;
}

static JSValue js_locale_getWeekInfo(JSContext* ctx, JSValueConst this_val, int argc,
                                     JSValueConst* argv) {
    (void)argc; (void)argv;
    SCLocaleObj* lo = (SCLocaleObj*)JS_GetOpaque2(ctx, this_val, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (!lo) return JS_EXCEPTION;
    const SCIcuApi* a = icu();

    /* CLDR 뿌리 지역(001)의 값이 기본이다 — 월요일 시작, 토·일 주말. */
    int first = 1;
    int weekend[8];
    int nwe = 0;
    weekend[nwe++] = 6;
    weekend[nwe++] = 7;

    if (a->has_localeinfo) {
        char loc[192];
        if (!tag_to_icu_locale(lo->tag, loc, sizeof(loc))) sc_strlcpy(loc, lo->tag, sizeof(loc));
        SCUErrorCode ec = SC_U_ZERO_ERROR;
        SCUCalendar* cal = a->ucal_open(NULL, 0, loc, 0, &ec);
        if (!SC_U_FAILURE(ec) && cal) {
            int32_t fd = a->ucal_getAttribute(cal, SC_UCAL_FIRST_DAY_OF_WEEK);
            /* 주의: ICU 는 일요일이 1 이고 사양은 월요일이 1 이다 — 옮기지 않으면 하루씩 밀린다. */
            if (fd >= 1 && fd <= 7) first = (fd == 1) ? 7 : (int)fd - 1;
            nwe = 0;
            for (int iso = 1; iso <= 7; iso++) {
                int32_t icu_day = (iso == 7) ? 1 : iso + 1;
                SCUErrorCode e2 = SC_U_ZERO_ERROR;
                int32_t t = a->ucal_getDayOfWeekType(cal, icu_day, &e2);
                if (SC_U_FAILURE(e2)) continue;
                if (t != SC_UCAL_WEEKDAY) weekend[nwe++] = iso;
            }
            a->ucal_close(cal);
        }
    }

    int fw = locale_fw_override(lo->tag);
    if (fw) first = fw;

    JSValue o = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, o, "firstDay", JS_NewInt32(ctx, first));
    JSValue arr = JS_NewArray(ctx);
    for (int i = 0; i < nwe; i++) JS_SetPropertyUint32(ctx, arr, (uint32_t)i, JS_NewInt32(ctx, weekend[i]));
    JS_SetPropertyStr(ctx, o, "weekend", arr);
    def_hidden(ctx, o, "_engine", JS_NewString(ctx, a->has_localeinfo ? "icu" : "fallback"));
    return o;
}

static JSValue locale_create(JSContext* ctx, JSValueConst proto, int argc, JSValueConst* argv) {
    char raw[192];
    raw[0] = 0;
    JSValueConst arg = (argc > 0) ? argv[0] : JS_UNDEFINED;
    if (!locale_obj_tag(ctx, arg, raw, sizeof(raw))) {
        if (!JS_IsString(arg))
            return JS_ThrowTypeError(ctx, "Intl.Locale: 첫 인자는 문자열이거나 Intl.Locale 이어야 합니다");
        const char* s = JS_ToCString(ctx, arg);
        if (!s) return JS_EXCEPTION;
        sc_strlcpy(raw, s, sizeof(raw));
        JS_FreeCString(ctx, s);
    }

    JSValueConst opts = (argc > 1) ? argv[1] : JS_UNDEFINED;
    char language[24], script[24], region[24];
    if (opt_str(ctx, opts, "language", language, sizeof(language), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "script", script, sizeof(script), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "region", region, sizeof(region), "") < 0) return JS_EXCEPTION;

    /* baseName 조각 갈아 끼우기 */
    char base[160];
    locale_base(raw, base, sizeof(base));
    const char* ext = raw + strlen(base);
    if (language[0] || script[0] || region[0]) {
        char l0[24], s0[24], r0[24], rest[96];
        locale_subtag(base, 0, l0, sizeof(l0));
        locale_subtag(base, 1, s0, sizeof(s0));
        int idx = 2;
        if (!(strlen(s0) == 4 && isalpha((unsigned char)s0[0]))) { s0[0] = 0; idx = 1; }
        locale_subtag(base, idx, r0, sizeof(r0));
        size_t rn = strlen(r0);
        if (!((rn == 2 && isalpha((unsigned char)r0[0])) || (rn == 3 && isdigit((unsigned char)r0[0])))) {
            r0[0] = 0;
        } else {
            idx++;
        }
        rest[0] = 0;
        for (;;) {
            char seg[32];
            locale_subtag(base, idx, seg, sizeof(seg));
            if (!seg[0]) break;
            sc_cat(rest, sizeof(rest), "-");
            sc_cat(rest, sizeof(rest), seg);
            idx++;
        }
        if (language[0]) sc_strlcpy(l0, language, sizeof(l0));
        if (script[0])   sc_strlcpy(s0, script, sizeof(s0));
        if (region[0])   sc_strlcpy(r0, region, sizeof(r0));
        char nb[160];
        snprintf(nb, sizeof(nb), "%s%s%s%s%s%s", l0, s0[0] ? "-" : "", s0, r0[0] ? "-" : "", r0, rest);
        char full[192];
        snprintf(full, sizeof(full), "%s%s", nb, ext);
        sc_strlcpy(raw, full, sizeof(raw));
    }

    /* -u- 키워드 옵션 */
    char ca[40], co[40], hc[16], kf[16], nu[40];
    if (opt_str(ctx, opts, "calendar", ca, sizeof(ca), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "collation", co, sizeof(co), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "hourCycle", hc, sizeof(hc), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "caseFirst", kf, sizeof(kf), "") < 0) return JS_EXCEPTION;
    if (opt_str(ctx, opts, "numberingSystem", nu, sizeof(nu), "") < 0) return JS_EXCEPTION;
    int kn = -1;
    if (opt_bool_tri(ctx, opts, "numeric", &kn)) return JS_EXCEPTION;

    char tag[192];
    const SCIcuApi* a = icu();
    if (a->ok && (ca[0] || co[0] || hc[0] || kf[0] || nu[0] || kn >= 0)) {
        char loc[224];
        if (tag_to_icu_locale(raw, loc, sizeof(loc))) {
            icu_loc_set_keyword(loc, sizeof(loc), "calendar", ca);
            icu_loc_set_keyword(loc, sizeof(loc), "collation", co);
            icu_loc_set_keyword(loc, sizeof(loc), "hours", hc);
            icu_loc_set_keyword(loc, sizeof(loc), "colcasefirst", kf);
            icu_loc_set_keyword(loc, sizeof(loc), "numbers", nu);
            if (kn >= 0) icu_loc_set_keyword(loc, sizeof(loc), "colnumeric", kn ? "yes" : "no");
            icu_locale_to_tag(loc, tag, sizeof(tag));
        } else {
            sc_strlcpy(tag, raw, sizeof(tag));
        }
    } else {
        sc_strlcpy(tag, raw, sizeof(tag));
    }

    char canon[192];
    if (!canonicalize_tag(tag, canon, sizeof(canon)))
        return JS_ThrowRangeError(ctx, "Intl.Locale: invalid language tag: %s", tag);

    SCLocaleObj* l = (SCLocaleObj*)calloc(1, sizeof(SCLocaleObj));
    if (!l) return JS_ThrowOutOfMemory(ctx);
    sc_strlcpy(l->tag, canon, sizeof(l->tag));

    JSValue obj = JS_NewObjectProtoClass(ctx, proto, CLASS_ID(JS_GetRuntime(ctx), locale));
    if (JS_IsException(obj)) { free(l); return obj; }
    JS_SetOpaque(obj, l);
    return obj;
}

static JSValue js_locale_ctor(JSContext* ctx, JSValueConst new_target, int argc, JSValueConst* argv) {
    if (JS_IsUndefined(new_target))
        return JS_ThrowTypeError(ctx, "Intl.Locale: new 없이 부를 수 없습니다");
    JSValue proto = JS_GetPropertyStr(ctx, new_target, "prototype");
    if (JS_IsException(proto)) return proto;
    if (!JS_IsObject(proto)) { JS_FreeValue(ctx, proto); proto = JS_GetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), locale)); }
    JSValue r = locale_create(ctx, proto, argc, argv);
    JS_FreeValue(ctx, proto);
    return r;
}

/* ======================================================================
 *  설치
 * ====================================================================== */

static void wire_proto_method(JSContext* ctx, JSValueConst global, const char* ctor_name,
                              const char* method, JSCFunction* fn, int nargs) {
    JSValue c = JS_GetPropertyStr(ctx, global, ctor_name);
    if (!JS_IsObject(c)) { JS_FreeValue(ctx, c); return; }
    JSValue proto = JS_GetPropertyStr(ctx, c, "prototype");
    if (JS_IsObject(proto))
        JS_SetPropertyStr(ctx, proto, method, JS_NewCFunction(ctx, fn, method, nargs));
    JS_FreeValue(ctx, proto);
    JS_FreeValue(ctx, c);
}

/* 잘 알려진 심볼로 속성을 단다(Symbol.iterator . Symbol.toStringTag). */
static void def_symbol_prop(JSContext* ctx, JSValueConst obj, const char* sym, JSValue val) {
    JSValue global = JS_GetGlobalObject(ctx);
    JSValue sctor = JS_GetPropertyStr(ctx, global, "Symbol");
    JSValue s = JS_IsObject(sctor) ? JS_GetPropertyStr(ctx, sctor, sym) : JS_UNDEFINED;
    if (!JS_IsUndefined(s)) {
        JSAtom at = JS_ValueToAtom(ctx, s);
        JS_DefinePropertyValue(ctx, obj, at, val, JS_PROP_CONFIGURABLE);
        JS_FreeAtom(ctx, at);
    } else {
        JS_FreeValue(ctx, val);
    }
    JS_FreeValue(ctx, s);
    JS_FreeValue(ctx, sctor);
    JS_FreeValue(ctx, global);
}

/* 생성자 하나를 Intl 에 단다. 주의: ECMA-402 의 Intl 속성은 전부 <비열거>다 —
   Object.keys(Intl) 는 [] 여야 하고 Node 도 그렇다. */
static void install_ctor(JSContext* ctx, JSValueConst intl, const char* name, JSValue ctor,
                         JSValue proto, JSClassID cid, int sup_magic) {
    JS_SetClassProto(ctx, cid, JS_DupValue(ctx, proto));
    /* 주의: JS_SetConstructor 가 ctor.prototype 을 쓰기 금지로 박는다 - 그 뒤에 prototype 을
       다시 대입하면 TypeError 가 컨텍스트에 남아 <다음 평가가 엉뚱하게 실패한다>. */
    JS_SetConstructor(ctx, ctor, proto);
    char tag[64];
    snprintf(tag, sizeof(tag), "Intl.%s", name);
    def_symbol_prop(ctx, proto, "toStringTag", JS_NewString(ctx, tag));
    JS_FreeValue(ctx, proto);
    if (sup_magic >= 0) {
        JS_DefinePropertyValueStr(ctx, ctor, "supportedLocalesOf",
            JS_NewCFunctionMagic(ctx, js_supportedLocalesOf, "supportedLocalesOf", 1,
                                 JS_CFUNC_generic_magic, sup_magic),
            JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    }
    JS_DefinePropertyValueStr(ctx, intl, name, ctor, JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
}


void sc_qjs_install_intl(JSContext* ctx) {
    JSRuntime* rt = JS_GetRuntime(ctx);
    const SCIcuApi* a = icu();

    JSClassDef* CLS[] = {
        &nf_class_def, &coll_class_def, &dtf_class_def, &plur_class_def,
        &rel_class_def, &lf_class_def, &seg_class_def, &segs_class_def,
        &segit_class_def, &dn_class_def, &dur_class_def, &locale_class_def
    };
    for (int i = 0; i < (int)(sizeof(CLS) / sizeof(CLS[0])); i++) {
        sc_qjs_class_id(rt, CLS[i]);
    }

    JSValue global = JS_GetGlobalObject(ctx);
    JSValue intl = JS_NewObject(ctx);

    /* --- Intl.NumberFormat --- */
    JSValue nf_proto = JS_NewObject(ctx);
    def_method(ctx, nf_proto, "formatToParts", js_nf_formatToParts, 1);
    def_method(ctx, nf_proto, "resolvedOptions", js_nf_resolvedOptions, 0);
    JS_DefinePropertyValueStr(ctx, nf_proto, "formatRange",
        JS_NewCFunctionMagic(ctx, js_nf_formatRange, "formatRange", 2, JS_CFUNC_generic_magic, 0),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    JS_DefinePropertyValueStr(ctx, nf_proto, "formatRangeToParts",
        JS_NewCFunctionMagic(ctx, js_nf_formatRange, "formatRangeToParts", 2, JS_CFUNC_generic_magic, 1),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    install_ctor(ctx, intl, "NumberFormat",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_nf_ctor, "NumberFormat", 0, JS_CFUNC_constructor, 0),
                 nf_proto, CLASS_ID(JS_GetRuntime(ctx), nf), 0);

    /* --- Intl.Collator --- */
    JSValue coll_proto = JS_NewObject(ctx);
    def_method(ctx, coll_proto, "resolvedOptions", js_coll_resolvedOptions, 0);
    install_ctor(ctx, intl, "Collator",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_coll_ctor, "Collator", 0, JS_CFUNC_constructor, 0),
                 coll_proto, CLASS_ID(JS_GetRuntime(ctx), coll), 1);

    /* --- Intl.DateTimeFormat --- */
    JSValue dtf_proto = JS_NewObject(ctx);
    def_method(ctx, dtf_proto, "formatToParts", js_dtf_formatToParts, 1);
    def_method(ctx, dtf_proto, "formatRange", js_dtf_formatRange, 2);
    def_method(ctx, dtf_proto, "formatRangeToParts", js_dtf_formatRangeToParts, 2);
    def_method(ctx, dtf_proto, "resolvedOptions", js_dtf_resolvedOptions, 0);
    install_ctor(ctx, intl, "DateTimeFormat",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_dtf_ctor, "DateTimeFormat", 0, JS_CFUNC_constructor, 0),
                 dtf_proto, CLASS_ID(JS_GetRuntime(ctx), dtf), 2);

    /* --- Intl.PluralRules --- */
    JSValue plur_proto = JS_NewObject(ctx);
    def_method(ctx, plur_proto, "select", js_plur_select, 1);
    def_method(ctx, plur_proto, "resolvedOptions", js_plur_resolvedOptions, 0);
    install_ctor(ctx, intl, "PluralRules",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_plur_ctor, "PluralRules", 0, JS_CFUNC_constructor, 0),
                 plur_proto, CLASS_ID(JS_GetRuntime(ctx), plur), 3);

    /* --- Intl.RelativeTimeFormat --- */
    JSValue rel_proto = JS_NewObject(ctx);
    def_method(ctx, rel_proto, "format", js_rel_format, 2);
    def_method(ctx, rel_proto, "formatToParts", js_rel_formatToParts, 2);
    def_method(ctx, rel_proto, "resolvedOptions", js_rel_resolvedOptions, 0);
    install_ctor(ctx, intl, "RelativeTimeFormat",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_rel_ctor, "RelativeTimeFormat", 0,
                                  JS_CFUNC_constructor, 0),
                 rel_proto, CLASS_ID(JS_GetRuntime(ctx), rel), 4);

    /* --- Intl.ListFormat --- */
    JSValue lf_proto = JS_NewObject(ctx);
    def_method(ctx, lf_proto, "format", js_lf_format, 1);
    def_method(ctx, lf_proto, "formatToParts", js_lf_formatToParts, 1);
    def_method(ctx, lf_proto, "resolvedOptions", js_lf_resolvedOptions, 0);
    install_ctor(ctx, intl, "ListFormat",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_lf_ctor, "ListFormat", 0, JS_CFUNC_constructor, 0),
                 lf_proto, CLASS_ID(JS_GetRuntime(ctx), lf), 0);

    /* --- Intl.Segmenter (+ Segments . Segment Iterator) --- */
    JSValue segs_proto = JS_NewObject(ctx);
    def_method(ctx, segs_proto, "containing", js_segs_containing, 1);
    def_symbol_prop(ctx, segs_proto, "iterator",
                    JS_NewCFunction(ctx, js_segs_iterator, "[Symbol.iterator]", 0));
    JS_SetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), segs), segs_proto);

    JSValue segit_proto = JS_NewObject(ctx);
    def_method(ctx, segit_proto, "next", js_segit_next, 0);
    def_symbol_prop(ctx, segit_proto, "iterator",
                    JS_NewCFunction(ctx, js_self, "[Symbol.iterator]", 0));
    def_symbol_prop(ctx, segit_proto, "toStringTag", JS_NewString(ctx, "Segmenter String Iterator"));
    JS_SetClassProto(ctx, CLASS_ID(JS_GetRuntime(ctx), segit), segit_proto);

    JSValue seg_proto = JS_NewObject(ctx);
    def_method(ctx, seg_proto, "segment", js_seg_segment, 1);
    def_method(ctx, seg_proto, "resolvedOptions", js_seg_resolvedOptions, 0);
    install_ctor(ctx, intl, "Segmenter",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_seg_ctor, "Segmenter", 0, JS_CFUNC_constructor, 0),
                 seg_proto, CLASS_ID(JS_GetRuntime(ctx), seg), 0);

    /* --- Intl.DisplayNames --- */
    JSValue dn_proto = JS_NewObject(ctx);
    def_method(ctx, dn_proto, "of", js_dn_of, 1);
    def_method(ctx, dn_proto, "resolvedOptions", js_dn_resolvedOptions, 0);
    install_ctor(ctx, intl, "DisplayNames",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_dn_ctor, "DisplayNames", 0, JS_CFUNC_constructor, 0),
                 dn_proto, CLASS_ID(JS_GetRuntime(ctx), dn), 0);

    /* --- Intl.DurationFormat --- */
    JSValue dur_proto = JS_NewObject(ctx);
    JS_DefinePropertyValueStr(ctx, dur_proto, "format",
        JS_NewCFunctionMagic(ctx, js_dur_format, "format", 1, JS_CFUNC_generic_magic, 0),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    JS_DefinePropertyValueStr(ctx, dur_proto, "formatToParts",
        JS_NewCFunctionMagic(ctx, js_dur_format, "formatToParts", 1, JS_CFUNC_generic_magic, 1),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    def_method(ctx, dur_proto, "resolvedOptions", js_dur_resolvedOptions, 0);
    install_ctor(ctx, intl, "DurationFormat",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_dur_ctor, "DurationFormat", 0,
                                  JS_CFUNC_constructor, 0),
                 dur_proto, CLASS_ID(JS_GetRuntime(ctx), dur), 0);

    /* --- Intl.Locale --- */
    JSValue loc_proto = JS_NewObject(ctx);
    def_method(ctx, loc_proto, "toString", js_locale_toString, 0);
    {
        static const struct { const char* name; int magic; } LINFO[] = {
            { "getCalendars", LI_CALENDARS }, { "getCollations", LI_COLLATIONS },
            { "getHourCycles", LI_HOURCYCLES }, { "getNumberingSystems", LI_NUMBERINGSYSTEMS },
            { "getTimeZones", LI_TIMEZONES }
        };
        for (int i = 0; i < (int)(sizeof(LINFO) / sizeof(LINFO[0])); i++) {
            JS_DefinePropertyValueStr(ctx, loc_proto, LINFO[i].name,
                JS_NewCFunctionMagic(ctx, js_locale_info, LINFO[i].name, 0,
                                     JS_CFUNC_generic_magic, LINFO[i].magic),
                JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
        }
    }
    def_method(ctx, loc_proto, "getTextInfo", js_locale_getTextInfo, 0);
    def_method(ctx, loc_proto, "getWeekInfo", js_locale_getWeekInfo, 0);
    JS_DefinePropertyValueStr(ctx, loc_proto, "maximize",
        JS_NewCFunctionMagic(ctx, js_locale_likely, "maximize", 0, JS_CFUNC_generic_magic, 0),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    JS_DefinePropertyValueStr(ctx, loc_proto, "minimize",
        JS_NewCFunctionMagic(ctx, js_locale_likely, "minimize", 0, JS_CFUNC_generic_magic, 1),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    {
        static const struct { const char* name; int magic; } LGET[] = {
            { "baseName", LG_BASENAME }, { "language", LG_LANGUAGE }, { "script", LG_SCRIPT },
            { "region", LG_REGION }, { "calendar", LG_CALENDAR }, { "caseFirst", LG_CASEFIRST },
            { "collation", LG_COLLATION }, { "hourCycle", LG_HOURCYCLE },
            { "numberingSystem", LG_NUMBERINGSYSTEM }, { "numeric", LG_NUMERIC }
        };
        for (int i = 0; i < (int)(sizeof(LGET) / sizeof(LGET[0])); i++) {
            JSAtom at = JS_NewAtom(ctx, LGET[i].name);
            JSValue g = JS_NewCFunctionMagic(ctx, (JSCFunctionMagic*)js_locale_get, LGET[i].name, 0,
                                             JS_CFUNC_getter_magic, LGET[i].magic);
            JS_DefinePropertyGetSet(ctx, loc_proto, at, g, JS_UNDEFINED, JS_PROP_CONFIGURABLE);
            JS_FreeAtom(ctx, at);
        }
    }
    install_ctor(ctx, intl, "Locale",
                 JS_NewCFunction2(ctx, (JSCFunction*)js_locale_ctor, "Locale", 1, JS_CFUNC_constructor, 0),
                 loc_proto, CLASS_ID(JS_GetRuntime(ctx), locale), -1);

    JS_DefinePropertyValueStr(ctx, intl, "getCanonicalLocales",
        JS_NewCFunction(ctx, js_getCanonicalLocales, "getCanonicalLocales", 1),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    JS_DefinePropertyValueStr(ctx, intl, "supportedValuesOf",
        JS_NewCFunction(ctx, js_supportedValuesOf, "supportedValuesOf", 1),
        JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);
    def_symbol_prop(ctx, intl, "toStringTag", JS_NewString(ctx, "Intl"));

    /* 주의: 비표준 진단 - 무엇이 실제로 붙었는지 스크립트/테스트가 볼 수 있게 한다.
         <비열거>다 — Object.keys(Intl) 가 [] 여야 사양과 같다(Node 실측). */
    JSValue diag = JS_NewObject(ctx);
    JS_SetPropertyStr(ctx, diag, "icu", JS_NewBool(ctx, a->ok && (a->has_numfmt || a->has_collator)));
    JS_SetPropertyStr(ctx, diag, "icuVersion", JS_NewString(ctx, a->version));
    JS_SetPropertyStr(ctx, diag, "dll", JS_NewString(ctx, a->dll));
    JS_SetPropertyStr(ctx, diag, "numberFormat", JS_NewString(ctx, a->has_numfmt ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "collator", JS_NewString(ctx, a->has_collator ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "dateTimeFormat", JS_NewString(ctx, a->has_datefmt ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "pluralRules", JS_NewString(ctx, a->has_plural ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "relativeTimeFormat", JS_NewString(ctx, a->has_reldate ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "listFormat", JS_NewString(ctx, a->has_listfmt ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "segmenter", JS_NewString(ctx, a->has_brk ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "displayNames", JS_NewString(ctx, a->has_uldn ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "durationFormat", JS_NewString(ctx, a->has_numfmt ? "icu" : "fallback"));
    JS_SetPropertyStr(ctx, diag, "localeInfo", JS_NewString(ctx, a->has_localeinfo ? "icu" : "fallback"));
    /* 「있으면 더 정확한」 심볼들 - 없어도 기능은 산다(또는 또렷하게 거절한다). */
    JS_SetPropertyStr(ctx, diag, "dateInterval", JS_NewBool(ctx, a->has_interval));
    JS_SetPropertyStr(ctx, diag, "pluralSelectFormatted", JS_NewBool(ctx, a->has_plural_fmt));
    JS_SetPropertyStr(ctx, diag, "numberParts", JS_NewBool(ctx, a->has_numparts));
    JS_SetPropertyStr(ctx, diag, "numberRange", JS_NewBool(ctx, a->has_numrange));
    JS_SetPropertyStr(ctx, diag, "dateParts", JS_NewBool(ctx, a->has_dateparts));
    JS_SetPropertyStr(ctx, diag, "dateIntervalParts", JS_NewBool(ctx, a->has_itvparts));
    JS_SetPropertyStr(ctx, diag, "listParts", JS_NewBool(ctx, a->has_listparts));
    JS_SetPropertyStr(ctx, diag, "likelySubtags", JS_NewBool(ctx, a->has_likely));
    JS_SetPropertyStr(ctx, diag, "phase", JS_NewInt32(ctx, 4));
    def_hidden(ctx, intl, "__sc", diag);

    JS_DefinePropertyValueStr(ctx, global, "Intl", intl, JS_PROP_CONFIGURABLE | JS_PROP_WRITABLE);

    wire_proto_method(ctx, global, "Number", "toLocaleString", js_number_toLocaleString, 0);
    wire_proto_method(ctx, global, "BigInt", "toLocaleString", js_number_toLocaleString, 0);
    wire_proto_method(ctx, global, "String", "localeCompare", js_string_localeCompare, 1);

    /* Date.prototype.toLocale{,Date,Time}String - magic 0/1/2 가 갈래를 나른다. */
    JSValue dctor = JS_GetPropertyStr(ctx, global, "Date");
    if (JS_IsObject(dctor)) {
        JSValue dproto = JS_GetPropertyStr(ctx, dctor, "prototype");
        if (JS_IsObject(dproto)) {
            JS_SetPropertyStr(ctx, dproto, "toLocaleString",
                JS_NewCFunctionMagic(ctx, js_date_toLocaleString, "toLocaleString", 0,
                                     JS_CFUNC_generic_magic, 0));
            JS_SetPropertyStr(ctx, dproto, "toLocaleDateString",
                JS_NewCFunctionMagic(ctx, js_date_toLocaleString, "toLocaleDateString", 0,
                                     JS_CFUNC_generic_magic, 1));
            JS_SetPropertyStr(ctx, dproto, "toLocaleTimeString",
                JS_NewCFunctionMagic(ctx, js_date_toLocaleString, "toLocaleTimeString", 0,
                                     JS_CFUNC_generic_magic, 2));
        }
        JS_FreeValue(ctx, dproto);
    }
    JS_FreeValue(ctx, dctor);

    JS_FreeValue(ctx, global);
}
