# REST 데이터셋 이식 설계

상태: 초안(2026-12-14). 결정이 필요한 항목은 끝의 "열린 질문".

## 1. 목표와 범위

업무 백엔드를 REST 로 부르는 데이터셋을 플랫폼에 둔다. 두 가지 모양의 서버를 같은 컴포넌트로 다룬다.

| 모양 | 예 | 특징 |
|---|---|---|
| 서비스 계약 | 사내 업무 서버 | 모든 호출이 POST, 본문 `{"serviceId","params"}`, 스키마·저장 규약이 정해져 있음 |
| 일반 리소스 | 외부 백엔드·공개 API | `GET /customers?status=a`, `PUT /customers/7`, 응답이 배열이거나 래퍼, 스키마 없음 |

`TDatabase` 의 REST 드라이버는 만들지 않는다. SQL 이 없는 호출을 SQL 계약으로 감쌀 이유가 없고, `IDatabaseProvider` 계약 100여 개가 REST 에는 대부분 의미가 없다.

원본은 `E:\SmartWorks\Component\db\src` 의 `SCJsonDataSet`(3,574줄), `SCRest.DataSet`(623줄), `SCRest.Connection`(522줄), `SCRest.Schema`(457줄)이다. 원본 폴더는 읽기만 한다.

## 2. 원본에서 일반 백엔드에 걸리는 곳

| 항목 | 원본 | 일반 REST |
|---|---|---|
| 메서드 | 전부 `PostJsonObject` | GET·PUT·PATCH·DELETE 필요 |
| 요청 | 본문 `{"serviceId","params"}` | 경로·쿼리·본문 |
| 경로 | `ServiceCallPath` 의 `{serviceId}` 만 치환 | `{id}` 같은 자리 여럿 |
| 응답 | `CheckEnvelope` 가 JSON 오브젝트만 허용 | 최상위 배열이 흔함 |
| 인증 | Bearer 하나 | ApiKey 헤더·Basic·사용자 헤더 |
| 저장 | `ChangesToJson` 을 POST, 응답 `returned.inserted/updated` 를 순서로 짝지음 | 행마다 POST/PUT/DELETE, 응답 본문으로 새 키를 줌 |
| 스키마 | 서버의 스키마 엔드포인트 | 없음(첫 행 추론 또는 수동) |
| 페이징 | 없음 | offset/limit, page, next 링크 |

그대로 쓸 수 있는 것: `TSCJsonDataSet` 의 DOM 무복사 어댑터, 편집, 정렬, 필터, `RootPath`, 변경 추적, 첫 행 스키마 추론, 로그인 취소 처리, `OnServiceError`.

## 3. 핵심 설계: 서비스 계약을 "엔드포인트 해석기"로 내린다

데이터셋 코어는 **엔드포인트**(메서드·경로·호출 단위) 위에서 일한다. 서비스 계약은 `ServiceId` 를 엔드포인트로 풀어 주는 한 가지 방식일 뿐이다.

```
TRestDataSet ──엔드포인트──> TRestConnection ──> Net.RestClient(IRestClient)
   │                            ├ 인증(None/Bearer/ApiKey/Basic)
   │                            ├ 기본 헤더·시간 제한·재시도
   │                            ├ 응답 봉투 판정(ErrorCodePath 등)
   │                            └ 로그인 창 훅
   └ 서비스 모드: ServiceId → POST ServiceCallPath, 본문 {serviceId, params}
     리소스 모드: Select 엔드포인트 → 메서드·경로·쿼리/본문
```

### 3.1 연결 `TRestConnection`

- 속성: `BaseUrl`, `TimeoutMs`, `Auth`(`raNone·raBearer·raApiKey·raBasic`), `ApiKeyHeader`, `Headers`(TStrings), `ErrorCodePath`, `ErrorMessagePath`, `SuccessValue`, `ServiceCallPath`, `SchemaGetPath`, `SchemaListPath`, `SchemaDataPath`.
- 인증은 `Net.RestClient` 의 `RestBearer`·`RestApiKey`·`RestBasic` 에 연결한다. 이미 있다. 원본처럼 클라이언트를 다시 만들지 않고 `SetAuth` 로 토큰을 지금 값으로 읽는다.
- 메서드: `Send(Method, Path, Query, Body): IRestResult`. 응답은 `TJsonBaseObject`(오브젝트 또는 배열)를 돌려준다. 오류 판정은 응답이 오브젝트일 때만 `ErrorCodePath` 를 본다.
- 서비스 모드용 `CallService(ServiceId, Payload)`, `GetServiceSchema`, `ListServices` 는 `Send` 위의 얇은 함수로 둔다.
- 토큰은 `published` 로 노출하지 않는다(`.dfm` 평문 방지). 이 규칙은 원본 그대로.
- `ISCLoginDialog` 는 `IRestLoginDialog` 로 이름만 바꾼다. 로그인 취소는 예외가 아니라 `nil`.

### 3.2 엔드포인트 `TRestEndpoint`

`Select`, `Insert`, `Update`, `Delete` 네 개의 하위 속성(영속). 각각:

- `Method`(`GET`/`POST`/`PUT`/`PATCH`/`DELETE`), `Path`(`/customers/{id}`), `CallMode`(`rcmArray`/`rcmEachRow`).
- 서비스 모드에서는 비워 두고 `ServiceId`, `InsertServiceId`, `UpdateServiceId`, `DeleteServiceId`, `SaveServiceId`(원본 속성)를 그대로 쓴다. 원본 `.dfm` 과 속성 이름이 같으므로 이식된 화면이 깨지지 않는다.
- 서비스 모드와 리소스 모드는 `Mode: TRestMode`(`rmService`·`rmResource`) 하나로 고른다. 기본은 `rmResource`.

### 3.3 요청 만들기

- 경로 자리표시자 `{name}` 은 `Params` 의 같은 이름 값으로 채운다(퍼센트 인코딩). 쓰이지 않은 `Params` 는:
  - GET·DELETE → 쿼리 문자열
  - POST·PUT·PATCH → JSON 본문
  - 파라미터별로 바꾸려면 `TRestParam.Place`(`rpAuto·rpQuery·rpBody·rpHeader`)
- 값 없는 파라미터는 보내지 않는다(원본 규칙 유지).
- 저장 요청 본문:
  - 추가: 행 전체
  - 수정: PUT 이면 행 전체, PATCH 면 바뀐 필드. `SendOriginalValues` 는 서비스 모드 전용
  - 삭제: 본문 없음, 경로의 `{키}` 로 식별
- 키는 `KeyFields`(없으면 `pfInKey`). 수정·삭제인데 키가 없으면 저장하지 않고 오류(원본 규칙).

### 3.4 응답 처리

- `RootPath` 로 배열 위치를 잡는다. 응답 최상위가 배열이면 `RootPath=''`.
- 단일 오브젝트 응답은 `rkSingle` 로 한 행짜리 데이터셋.
- 저장 응답이 오브젝트면 현재 행에 병합한다(서버가 만든 id). 서비스 모드는 `returned.inserted/updated` 를 순서로 짝짓는 원본 방식.
- 로그인 취소와 `OnServiceError` 로 처리된 오류는 조용히 빈 데이터셋으로 연다(원본 규칙).

### 3.5 첫 판에서 빼는 것

- 페이징 자동 이어받기. `Params` 로 `limit/offset` 을 직접 넘기는 것은 된다. 다음 판에서 `Paging`(offset·page·nextLink) 속성을 둔다.
- 비동기 Open·취소. 원본 설계서가 U3 로 잡아 둔 항목이다. 이식 뒤에 따로 한다.
- `TSCApiClient`(앱 싱글턴 설정, Postman형 `apiclient/` 도구). 데이터셋이 `Connection` 을 안 정했을 때 쓰는 기본 연결이므로 이식 범위에서 뺀다. 대신 `TRestConnection.Default` 클래스 속성(앱이 한 번 세팅)을 둔다.
- Tmax·Mock 전송.

## 4. 유닛·패키지 배치(제안)

| 새 유닛 | 원본 | 패키지 | 비고 |
|---|---|---|---|
| `Data.JsonDataSet` | `SCJsonDataSet` | `dbrtl` | 네트워크 무관. `System.JsonDataObjects` 와 `Data.DB` 만 씀. 용도가 넓다 |
| `Data.Rest.Schema` | `SCRest.Schema` | `dbrest` | 서비스 모드 계약 파싱 |
| `Data.Rest.Connection` | `SCRest.Connection` | `dbrest` | 3.1 |
| `Data.Rest.DataSet` | `SCRest.DataSet` | `dbrest` | 3.2~3.4 |

- `dbrest` 는 `rtlwin`, `rtl`, `dbrtl`, `net` 을 requires 한다. `dbsql` 은 건드리지 않고, `net` 을 끌고 오지 않는다. 실행 전용(`{$RUNONLY}`) 패키지, 디자인타임은 `dcldbrest`.
- 클래스 이름은 `SC` 접두어를 뗀다: `TJsonDataSet`, `TRestConnection`, `TRestDataSet`, `TRestEndpoint`, `ERestServiceError`. `System.JsonBinding` 의 머리말이 `TJsonDataSet` 을 이미 언급하므로 그 이름과 맞는다.
- 유닛 이름이 `Data.*` 인 것은 `Data.DB`·`Data.MemDS` 와 같은 층이라서다. 다른 이름을 원하면 3번 질문.

## 5. 의존 치환

| 원본 | 플랫폼 | 확인할 점 |
|---|---|---|
| `SCJson` | `System.JsonDataObjects` | 숫자 표현. 원본은 숫자가 Double 이라 decimal 유효숫자 15자리 제한이 있다. 플랫폼 JSON 이 Int64·문자열 숫자를 주는지 확인 |
| `SCJsonHelpers`(`PathStr`·`PathObj`) | `System.JsonHelpers`(`PathS`·`PathObj`·`PathArr`) | 이름이 다르다. `TJsonObjectHelper` 의 메서드로 이어지는지 확인 |
| `SCLog` | `System.Log`(`TLog`) | 태그 'REST' 와 레벨 대응 |
| `SCLang` | 언어 자원(`resourcestring` + `data\lang\en`) | 한국어 `resourcestring` 은 그대로 두고 영어 줄을 `lang` 에 추가 |
| `ISCRestClient`, `ISCHttpReply` | `IRestClient`, `IHttpReply` | `PostJsonObject`·`AsJson` 등 대응 이름 확인 |
| `TSCApiClient` | 뺌 | 3.5 |

## 6. IDE 통합

- `tools/dcl/gen_dcl.py` 의 팔레트: `Data Access` 쪽에 `TRestConnection`, `TRestDataSet`, `TJsonDataSet`. `DESCRIPTIONS` 한 줄씩.
- 컴포넌트 에디터(`Vcl.Designer.Editors` 방식의 verb):
  - `TRestDataSet`: "필드 가져오기..."(연결·엔드포인트로 한 번 호출해 `FieldDefs` 채움, 디자인타임 시간 제한 `SCREST_DESIGN_TIMEOUT_MS`=5초), "엔드포인트 시험..."
  - `TRestConnection`: "연결 시험"
- 디자인타임 호출은 IDE 스레드에서 동기이므로 짧은 시간 제한을 둔다. 원본의 규칙 그대로.

## 7. 시험

- `tests/db` 아래에 `rest` 시험을 둔다. 서버는 플랫폼의 `Net.HttpServer` 를 프로세스 안에서 띄워 쓴다(외부 서버·DLL 불필요).
- 시험 항목:
  - 일반: GET 목록(최상위 배열), 래퍼 `data.items`, 단일 오브젝트, 경로 `{id}`·쿼리·본문 배치, ApiKey·Basic·사용자 헤더, 오류 봉투와 HTTP 오류, 로그인 취소.
  - 저장: POST·PUT·PATCH·DELETE 행 단위, 응답 병합, 키 없음 오류, 실패 시 성공분만 지움.
  - 서비스 계약: 원본 `TestDb.JsonDataSet.pas` 와 같은 응답 계약.
- 원본 시험 `E:\SmartWorks\Component\db\test\TestDb.JsonDataSet.pas` 를 같이 이식해 `TJsonDataSet` 회귀를 막는다.

## 8. 단계와 규모

| 단계 | 내용 | 규모 |
|---|---|---|
| 1 | `Data.JsonDataSet` 이식(`dbrtl`), 원본 시험 이식 | 3,574줄 이식, 가장 큰 일. 의존 치환 위주 |
| 2 | `Data.Rest.Connection` 일반화(메서드·인증·배열 응답) | 약 600줄 |
| 3 | `Data.Rest.DataSet` 엔드포인트 구조, 리소스 모드 요청·저장 | 약 900줄 |
| 4 | `Data.Rest.Schema`, 서비스 모드 호환 | 약 450줄 |
| 5 | 패키지 `dbrest`·`dcldbrest`, 팔레트, 컴포넌트 에디터 | 생성기 표와 verb |
| 6 | 시험(로컬 `Net.HttpServer`) | 일반·저장·서비스 |

1단계가 끝나면 REST 없이도 JSON 배열을 `TDataSet` 으로 쓸 수 있다. 중간에 멈춰도 쓸모가 있게 순서를 잡았다.

## 9. 위험

- `TJsonDataSet` 은 `TDataSet` 의 보호 메서드를 수백 군데 재정의한다. 플랫폼 `Data.DB.pas` 가 같은 표면을 주는지가 1단계의 첫 확인이다. 빠진 것이 있으면 `Data.DB` 를 먼저 채운다.
- 이식 도구로 일괄 변환하지 않는다. `tools\netport\port.py` 방식은 이름 치환이라 의존 치환(5절)과 맞지 않는다. 유닛별로 손으로 옮기고 컴파일한다.
- 숫자 정밀도(5절 첫 줄)가 다르면 decimal 필드의 편집 경로가 영향을 받는다.
- 서비스 모드는 업무 서버 규약(원본 계약 문서 §4~5)이 플랫폼 서버에서도 유지될 때만 의미가 있다. 플랫폼 서버의 REST API 가 다른 규약이면 서비스 모드는 호환용으로만 둔다.

## 10. 열린 질문

1. 서비스 모드(서비스 계약)를 첫 판에 넣을지, 리소스 모드만 먼저 낼지. 권고: **리소스 모드 먼저**, 서비스 모드는 4단계에서.
2. `TJsonDataSet` 을 `dbrtl` 에 넣어도 되는지(범용 가치가 있어 권고). 아니면 `dbrest` 안.
3. 유닛 이름 `Data.Json*`·`Data.Rest.*` 로 괜찮은지.
4. `TSCApiClient` 의 앱 단위 기본 연결을 이번에 이식할지(권고: 뺌).
5. 첫 판 저장 지원 범위: 읽기 전용 / 행 단위 저장까지(권고: 행 단위까지, 배열 일괄 저장은 서비스 모드에서만).

## 11. 진행 기록

### 1단계 (2026-12-14): `Data.JsonDataSet` 이식 — 완료

- `source\rtl\Data.JsonDataSet.pas`(3,574줄, 원본 `SCJsonDataSet`) — `dbrtl.fpk` 의 contains 에 추가. 컴파일러 표면 확인 결과: 플랫폼 `Data.DB` 가 Delphi 형 `TRecBuf`·`TValueBuffer` 오버로드를 이미 갖고 있어 재정의가 그대로 맞았다.
- 이름: `TSCJsonDataSet`→`TJsonDataSet`, `TSCSaveCallMode`(scmArray/scmEachRow)→`TSaveCallMode`(smArray/smEachRow), `TSCSaveKind`→`TSaveKind`, `TSCSaveCallFunc`→`TSaveCallFunc`, `TSCJsonBlobStream`→`TJsonBlobStream`. `SCJson`→`System.JsonDataObjects`(API 가 같아 치환만으로 컴파일), `SCLang`→`System.Lang`(`SRes` 동일).
- 위치: 유닛은 `dbrtl.fpk` 옆(`source\rtl\`)에 둔다. `source\rtl\data\` 는 FPC 에서 온 RTL 유닛(`units.txt`) 자리다.
- `tools\lumi\lumi.pas`: `dbrtl.fpk` 옆 유닛(`.pas` 가 있는 것)을 패키지 컴파일 전에 `net.cfg` 로 먼저 컴파일한다. 안 하면 패키지 컴파일 안에서 처음 빌드되어 `Internal error 2026032615` 가 난다(`rtl.fpk` 와 같은 사정). `lumi` 를 다시 빌드해야 한다(`build-tools.ps1`).
- 함정: `ActiveBuffer` 가 델파이에서는 `TRecBuf`(정수)인데 플랫폼 `Data.DB` 에서는 `TRecordBuffer`(`PAnsiChar`)다. 원본의 `if LBuf = 0 then Exit` 가 포인터와 정수 0 의 비교로 컴파일되어 항상 거짓처럼 동작, 모든 필드가 Null·0 으로 읽혔다(컴파일 경고 없음). `= nil` 로 고쳤다. 같은 종류의 코드를 이식할 때(`ActiveBuffer`·`CalcBuffer`·`TempBuffer`) 확인한다.
- 시험: `tests\db\jsondataset\`(`JsonDataSetTest.lumiproj`) — 원본 `TestDb.JsonDataSet.pas`(DUnitX) 를 fpcunit 으로 옮겼다. `lumi tests tests\db\jsondataset\JsonDataSetTest.lumiproj` → 35건 통과.
  - 서비스 계약 스키마(`SCRest.Schema`)를 쓰는 3건(`ContractTypes_ReadAllTwelve`, `ContractTypes_EditWritesContractLiterals`, `Decimal_Over15Digits_PostRaisesAndDomUntouched`)은 뺐다. 4단계 `Data.Rest.Schema` 이식 때 되살린다.
- 남은 확인: `Data.FmtBcd` 가 `ShortString` 을 받는 곳(`TryStrToBcd`, `BcdToStr`)에서 암묵 변환 경고 2건. decimal 값은 짧아 영향이 없으나 5절의 숫자 정밀도 확인 때 함께 본다.

### 2~6단계 (2026-12-14): 연결·데이터셋·스키마·패키지·시험 — 완료

- `Data.Rest.Connection`(`source\data`): `TRestConnection` — `Auth`(raNone·raBearer·raApiKey·raBasic), `Headers`, `Send(Method, Path, Query, Body, out Result)` 가 오브젝트·배열·빈 응답(204)을 모두 돌려준다. 토큰은 호출 때마다 지금 값으로 읽는다(`RestBearerDynamic`). 토큰·키·암호는 published 가 아니다. 클래스 속성은 `DefaultConnection`(`Default` 는 컴파일러 내장 이름과 겹쳐 피했다). 오류는 `ERestError`.
- `Data.Rest.DataSet`: `TRestDataSet` — 리소스 모드는 `SelectEndpoint`·`InsertEndpoint`·`UpdateEndpoint`·`DeleteEndpoint`(Method+Path), 경로 `{name}` 은 Params·행·키에서 채운다. 저장은 한 행씩, 삭제→수정→추가 순서. PUT 은 행 전체, PATCH 는 바뀐 필드. 서비스 모드(`Mode=rmService`)는 원본 호출 모양 그대로. `ApplySchema`·`LoadSchema` 로 계약을 적용한다.
- `TJsonDataSet` 에 `PayloadOf`·`SaveTargetOf`·`HasPerKindSave` 를 가상으로 열었다(저장 대상을 서브클래스가 정한다). 원본 동작은 그대로.
- `Data.Rest.Schema`: 원본 `SCRest.Schema` 이식. 1단계에서 뺀 3건을 `tests\db\restdataset\RestSchemaTests.pas` 에 되살렸다.
- 패키지 `dbrest`(`source\data\dbrest.fpk`, 이미지 기준 0x11D000000), `dcldbrest`(gen_dcl 표, 아이콘 `RestConnection`·`RestDataSet`), 팔레트 Data Access 쪽. `lumi lib` 가 net 다음에 빌드한다.
- 시험 `tests\db\restdataset`(27건, 프로세스 안 `THttpServer`): 열기·RootPath·단일 객체·쿼리 인코딩·POST 조회·오류(HTTP·봉투·경로 값 없음)·인증 3종·추가/수정/삭제·순서·실패 시 변경 보존·서비스 모드·스키마.
- 페이징(2026-12-14): `Paging`(rpNone·rpOffset·rpPage·rpNextLink), `PageSize`, `PageParam`, `SizeParam`, `NextLinkPath`, `MaxPages`(기본 100). 다른 호스트로 가는 다음 링크는 거부한다(로그인 정보가 따라가므로).
- 컴포넌트 에디터 `Vcl.Rest.Design.TRestDataSetEditor`(dcldbrest): "REST 호출 시험"(첫 쪽 행 수·필드), "서비스 계약 가져오기". 디자인타임 시간 제한 5초.
- 비동기 Open(2026-12-14): `OpenAsync`·`CancelOpen`·`Opening`·`OnOpenDone(AError)`. `System.Async` 의 async/await — `TAsync.Run` 안에서 `Await` 로 가져오고 `Post` 로 메인에 넘긴다. 가져오기(`RunFetch`)는 시작 때 복사한 `TRestFetchPlan` 만 읽는다(데이터셋 상태를 안 건드림, 동기 `Open` 도 같은 코드). 로그인 창은 시작 때 메인에서 먼저 묻고, 작업 중 토큰이 만료되면 창 없이 오류. 취소·데이터셋 파괴는 수명 보호 객체(`IRestOpenGuard`)가 답을 버린다; 날아간 HTTP 호출은 `TimeoutMs` 에 끝난다. 콘솔에서는 `CheckSynchronize` 를 펌프해야 한다.
- 남은 것: 없음(원본 설계서의 U3 까지 끝).
