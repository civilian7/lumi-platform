#pragma once

/*
 * sc_qjs_intl.h - Intl (ECMA-402) 4단계: 숫자 . 대조 . 날짜 . 복수 . 상대시간 .
 *                 목록 . 분절 . 표시이름 . 로케일 . 지속시간
 *
 * quickjs-ng 는 Intl 을 빼고 빌드된다(ICU 의존을 원하지 않아서다). 그래서 이 파일이
 * <윈도우가 이미 들고 있는 icu.dll> 을 런타임에 열어 그 위에 Intl 을 얹는다.
 *
 * 주의: 설계의 핵심은 「Intl 은 <항상> 정의된다」이다. 라이브러리들이 `typeof Intl` 로
 *   갈래를 타므로, ICU 가 없다고 Intl 을 안 만들면 그 라이브러리들이 통째로 다른
 *   경로를 타거나 죽는다. ICU 가 없으면 내장 ko/en 폴백이 대신 답한다.
 *
 * 설치되는 것:
 *   Intl.NumberFormat        format . formatToParts . formatRange . formatRangeToParts .
 *                            supportedLocalesOf . resolvedOptions
 *   Intl.Collator            compare . supportedLocalesOf . resolvedOptions
 *   Intl.DateTimeFormat      format . formatToParts . formatRange . formatRangeToParts .
 *                            supportedLocalesOf . resolvedOptions
 *   Intl.PluralRules         select . supportedLocalesOf . resolvedOptions
 *   Intl.RelativeTimeFormat  format . formatToParts . supportedLocalesOf . resolvedOptions
 *   Intl.ListFormat          format . formatToParts . supportedLocalesOf . resolvedOptions
 *   Intl.Segmenter           segment(-> Segments: 반복 가능 . containing) . resolvedOptions
 *   Intl.DisplayNames        of . resolvedOptions
 *   Intl.DurationFormat      format . formatToParts . supportedLocalesOf . resolvedOptions
 *   Intl.Locale              toString . maximize . minimize . 부분태그/-u- 접근자 .
 *                            getCalendars . getCollations . getHourCycles .
 *                            getNumberingSystems . getTimeZones . getTextInfo . getWeekInfo
 *   Intl.getCanonicalLocales . Intl.supportedValuesOf
 *   Number.prototype.toLocaleString . BigInt.prototype.toLocaleString
 *   String.prototype.localeCompare
 *   Date.prototype.toLocaleString . toLocaleDateString . toLocaleTimeString
 *   Intl.__sc                비표준 진단용(아래 참조)
 *
 * 주의: Intl.DurationFormat 은 ICU 에 대응하는 C 진입점이 없다 — 사양이 적은 대로
 *   NumberFormat(style:'unit') + ListFormat(type:'unit') 로 짓는다. digital 의 구분자만
 *   CLDR 자료라 표로 들고 있다(기본 ':', 여섯 언어만 '.'). 상세는 sc_qjs_intl.c 의 주석.
 *
 * 주의: Intl.Locale 의 getWeekInfo 는 firstDay 와 weekend 만 낸다 — minimalDays 는 2023년
 *   개정에서 빠졌다(Node 24 도 내지 않는다).
 *
 * 주의: 비표준 진단(Intl.__sc, resolvedOptions() 의 _engine/_pattern/_skeleton)은 남겨 두되
 *   전부 <비열거>다 — JSON.stringify(resolvedOptions()) 와 Object.keys 가 사양과
 *   글자 하나까지 같아야 하기 때문이다(Node 와 대조해 확인).
 *
 * 주의: ICU 가 없을 때의 폴백 범위:
 *   NumberFormat/DateTimeFormat/RelativeTimeFormat/ListFormat 의 formatToParts 는
 *     <우리가 글자를 지으므로> 조각이 정확하다(값을 이으면 format 과 같다).
 *   ListFormat 은 ko/en 의 이음말만 안다(그 밖의 언어는 en 모양).
 *   Segmenter 는 자소(결합 문자 . 서로게이트 쌍 . 한글 자모 . 지역 표시자 . ZWJ 이모지 .
 *     변이 선택자 . CRLF)와 단어(글자/숫자/가나/한자 묶기)를 나눈다. 문장은 <근사>다.
 *   DisplayNames 는 ko/en 의 지역 42개 . 언어 24개 표만 안다 — 그 밖에는 fallback
 *     규칙대로 코드를 돌려주거나(기본) undefined 다.
 *   supportedValuesOf 는 unit(사양 고정 목록)만 온전하고 나머지는 최소 목록이다.
 *   Intl.Locale 의 maximize/minimize 는 자기 자신을 돌려준다(likely subtags 표가 없다).
 *   DurationFormat 은 digital 이 온전하고(숫자와 ':' 는 우리가 짓는다), long/short/narrow
 *     의 단위 이름은 ko/en 표만 안다. 그 밖의 언어는 en 모양이고 resolvedOptions().locale
 *     이 'en' 이라고 답한다.
 *   Intl.Locale 의 목록 접근자는 <사양이 「자료 없음」에 대해 적어 둔 값>을 돌려준다
 *     (gregory . emoji/eor . h23 . latn . 빈 시간대 목록 . CLDR 뿌리의 주 정보). 쓰기 방향만
 *     스크립트/언어의 닫힌 목록으로 판정한다.
 *
 * 주의: 프로토타입 단축 경로(Number/Date/String 의 toLocale*)는 (로케일, 스켈레톤)
 *   캐시를 쓴다. 명시적으로 만든 Intl.* 인스턴스는 제 ICU 핸들을 소유한다.
 */

#include "quickjs.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Intl 전역을 이 컨텍스트에 설치한다. ICU 가 없어도 성공한다(폴백이 답한다). */
void sc_qjs_install_intl(JSContext* ctx);

/* ICU 를 실제로 쓰고 있는가. 1 = ICU, 0 = 내장 폴백.
   주의: 처음 부를 때 ICU 로딩이 일어난다(스레드 안전, 한 번만). */
int sc_qjs_intl_icu_available(void);

/* 로드된 ICU 의 버전("72.1.0.4"). ICU 가 없으면 빈 문자열. */
const char* sc_qjs_intl_icu_version(void);

/* 실제로 연 DLL 이름("icu.dll" 등). 못 열었으면 빈 문자열. */
const char* sc_qjs_intl_icu_dll(void);

/* 이 런타임에서 def 클래스가 받은 ID. 처음 부르면 ID 를 받아 등록한다.
   주의: 클래스 ID 를 전역 변수에 두고 런타임끼리 나눠 쓰지 않는다 - ID 는 런타임마다 다르다. */
JSClassID sc_qjs_class_id(JSRuntime* rt, JSClassDef* def);

#ifdef __cplusplus
}
#endif
