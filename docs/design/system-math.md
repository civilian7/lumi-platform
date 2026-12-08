# System.Math 개선안 (2026-12-07)

델파이 13 의 System.Math 는 기능이 적고 느리다. 우리 System.Math(FPC math 유래, `source\rtl\common\System.Math.pas`)를
델파이와 같은 코드로 재 보고, 둘 다 못하는 것까지 넣어 델파이보다 낫게 만든다.

측정: `out\mathbench\MathBench.dpr` 를 dcc64(델파이 13, Win64 PUREPASCAL)와 우리 툴체인으로 각각 빌드.
배열 100만 개, 단일 호출 1000만 번. 두 컴파일러의 Random 이 달라 입력값은 다르다(시간만 비교).

## 1. 현재 위치

| 루틴 | 델파이 | 우리 | 비고 |
|---|---:|---:|---|
| Sum ×100 | 474 ms | 77 ms | 우리 6배 빠름(쌍별 합) |
| SumOfSquares ×100 | 481 | 87 | |
| MeanAndStdDev ×20 | 189 | 33 | |
| Variance ×20 | 193 | 31 | |
| MinValue+MaxValue ×100 | 1509 | 86 | 델파이는 원소마다 Extended 임시값·IsNan 호출 |
| MinIntValue+MaxIntValue ×100 | 207 | 95 | |
| Floor+Ceil | 149 | 77 | |
| RoundTo(-2) | 178 | 38 | 델파이는 MXCSR 를 두 번 바꿈 |
| SimpleRoundTo | 100 | 99 | |
| Power | 468 | 424 | |
| IntPower | 117 | 102 | |
| Sin | 252 | 173 | 우리는 x87 fsincos |
| SinCos | 352 | 234 | |
| Tan | 348 | 228 | |
| ArcTan2 | 479 | 225 | |
| **Hypot** | **93** | **122** | 우리가 느림(비인라인 IsNan·IsInfinite 4번) |
| **Log10** | **178** | **230** | 우리가 느림(System ln 이 Pascal genmath) |
| SameValue | 161 | 86 | |
| **IsZero** | **20** | **25** | 우리 인라인 껍데기가 비인라인 본체 호출 |
| Max+EnsureRange | 107 | 34 | |

속도는 이미 대부분 앞선다. 느린 것은 Hypot·Log10·IsZero 셋이다.

정확도(기준은 Python `math`):

| 항목 | 정답 | 델파이 | 우리 |
|---|---|---|---|
| Log10(1e15) | 15 | 14.999999999999997 | 15 |
| ArcTan2(-0, -1) | -π | -π | **+π** (부호 있는 0 무시) |
| Floor(3e9) | 3000000000 | -1294967296 | -1294967296 (둘 다 조용히 넘침) |
| Power(1.0045, 360) | 5.034760199013601 | …0134842 | …01348 (둘 다 약 20 ulp 오차) |
| IntPower(10,-2) = 0.01 | True | False | False |
| RoundTo(2.675, -2) | 2.68(보이는 값 기준) | 2.68 | 2.67(이진값 2.67499… 기준) |
| RoundTo(1.005, -2) | 1.01(보이는 값 기준) | 1 | 1 |
| StdDev(1e9+U) | 0.28867513459812… | 맞음 | 맞음 |

조사로 찾은 결함(줄 번호는 우리 파일):
- `ClearExceptions` 가 x87 `fnclex` 만 실행해 SSE(MXCSR) 플래그가 Win64 에서 지워지지 않음(926-933).
- Sin/Cos/Tan 이 x87 `fsincos`(787-810): 느리고, 2^63 넘는 인수에서 틀림, xmm→메모리 왕복.
- ArcTan2 가 부호 있는 0·무한대를 처리 못함(1249-1269), ArcSin·ArcCos 도 이를 씀.
- IntPower 가 단순 반복이고, 음의 지수에서 밑을 먼저 뒤집어 오차가 커짐(1951-1971).
- InterestRate 가 수렴하지 않아도 값을 조용히 돌려줌(5071-5099).
- 정수 RandomRange 가 간격이 MaxInt 를 넘으면 넘침(2627).
- 델파이 쪽 결함(우리는 없음): N=1 인 Variance 의 0 나누기, MomentSkewKurtosis 원시 합 공식의 큰 평균 정확도 붕괴.

## 2. 단계

### 1단계 — 바로잡기(델파이 호환 포함)
1. ArcTan2·ArcSin·ArcCos: 부호 있는 0, ±Inf 표(C99 atan2 규칙).
2. ClearExceptions·SetExceptionMask·SetRoundMode: SSE(MXCSR) 를 다루고, 델파이의 FPU/SSE 분리 API
   (Get/SetSSERoundMode, Get/SetSSEExceptionMask, ClearSSEExceptions, TArithmeticException…)를 추가.
3. Floor/Ceil: Integer 범위를 넘으면 ERangeError(넘침 대신). Floor64/Ceil64 은 이미 있음.
4. IntPower: 제곱 반복(지수 360 → 곱셈 약 9번), 음의 지수는 양의 거듭제곱을 만든 뒤 한 번 나눔.
   Power 의 정수 지수 경로도 이를 씀 → Power(1.0045,360) 오차 축소.
5. DivMod 를 델파이 시그니처(Cardinal, Word)로, 몫이 넘치면 예외. 부호 있는 Int64 판과 내림 나눗셈 판은 별도.
6. Min/Max(실수)의 NaN·-0 규칙을 델파이와 같게.
7. RandomRange 넘침, InterestRate 수렴 실패 시 예외, 재무 함수의 rate ≤ -1 검사.
8. 델파이에만 있는 것 채우기: Poly, Hypot(X,Y,Z), 재무 7개(NetPresentValue, InternalRateOfReturn,
   InterestPayment, PeriodPayment, DoubleDecliningBalance, SLNDepreciation, SYDDepreciation),
   Min/Max 의 Byte·ShortInt·SmallInt·Word·Cardinal 판, Single 판(Tan, ArcTan2, Hypot, Log*, Power, Floor/Ceil…),
   MinSingleDenormal 등 상수.

**1단계 결과(2026-12-07)** — `tests\rtl\math\MathCheck.dpr`(기준값: Python 고정밀·엑셀 예제) 통과.
- 위 1~7과 8의 Poly·Hypot3·재무 7개·상수 완료. 3단계 1(십진 반올림 모드)도 함께: `RoundTo(값, 자릿수, 모드)`,
  SysUtils `RoundDecimal`·`TDecimalRounding`(Java RoundingMode 이름), 옛 이진값 기준 RoundTo 는 `RoundToExact`.
  **RoundTo 기본이 바뀜**: 델파이는 은행가(2.5 → 2)·이진값 기준(1.005 → 1), 우리는 보이는 값 기준 사사오입(1.01).
- 하지 않은 것: Min/Max 의 Byte·ShortInt·SmallInt·Word 판(FPC 가 Cardinal 판을 "득보다 실"이라 주석 처리한 것과
  같은 이유 — 정수 리터럴 인자에서 모호 오류), Single 판 함수들(Double 로 승격돼 동작은 함).
- IntPower: double-double 제곱 반복. FMA 가 있으면(System.Internal.Cpu `FMASupport`) `fma` 로 오차 항을 구하고
  재정규화 없이 모음(델파이와 같은 속도), 없으면 Dekker 분할(정확, 약 8배 느림). 음의 지수는 역수의 나머지를
  `fma(-q, h, 1)` 로 보정. 무작위 2870건 중 2868건 정확한 반올림. 결과가 1e±290 바깥이면 일반 반복으로
  내려가 수십 ulp — 지수를 따로 들고 가는 판은 2단계.
- 툴체인 `-O3` 핍홀이 Dekker 분할을 틀리게 만들어(bh = 0) Dekker 판만 `{$optimization nopeephole}` 로 우회.
  docs\compiler-backlog.md. 같은 모양의 다른 실수 코드도 틀릴 수 있어 컴파일러 쪽 우선 수정 대상.
- 비정규 수의 ToString 이 최단이 아님(Val 결함, 백로그) — MathCheck 는 비정규 수를 비트로 비교.

| 1e7회, ms | 델파이 13 | 전 | 1단계 후 |
|---|---|---|---|
| RoundTo(-2) | 181 | 37(이진값 기준) | 91 |
| SimpleRoundTo | 91 | 101 | 90 |
| IntPower | 135 | 117(20 ulp 오차) | 130~160 |
| ArcTan2 | 473 | 228 | 276 |
| Floor+Ceil | 143 | 72 | 71 |

### 2단계 — 속도(느린 세 개 + 남은 병목)
1. IsNan·IsInfinite·IsZero·SameValue·CopySign·Floor·Ceil 인라인(비트 검사 한 번).
2. Hypot: 비인라인 검사 4번 제거, 큰 값·작은 값은 배율 조정으로 넘침 방지.
3. Ln·Log10·Log2·Exp: SSE 용 다항식(fdlibm 계열) — System 의 genmath 대신 Math 안에서. Log10 은 10의 거듭제곱에서 정확.
4. Sin·Cos·SinCos·Tan: x87 fsincos 를 SSE 다항식 + 정확한 인수 축소(Payne-Hanek)로.
5. Power: fdlibm pow(정수 지수는 IntPower), 음수 밑 + 소수 지수는 NaN.
6. Sum·SumOfSquares·MinValue/MaxValue: 4~8 누산기 블록(128~256개씩) + 쌍별 결합. 정확도는 유지하고 SIMD 로 내려가게.

**2단계 결과(2026-12-08)** — MathCheck 와 새 `tests\rtl\math\accuracy`(무작위 입력의 결과를 Python decimal
고정밀값과 ulp 로 비교, `MathAccuracy && python check.py`) 통과. 커널은 fdlibm·FreeBSD msun 을 옮긴 것.

| 최악 오차(ulp) | 전 | 2단계 후 | 정확한 반올림 아닌 비율 |
|---|---|---|---|
| Power(소수 지수) | 19,034,540 | 0.78 | 9.8% |
| Log10 / Log2 | 1.77 / 1.53 | 0.82 / 0.78 | 3% (10·2의 거듭제곱은 정확) |
| Hypot | 1.77 | 1.03 (FMA 없으면 1.12) | 9.6% |
| Tan·Cotan (2^20·π/2 아래) | 1.2e15 (큰 인수) | 0.76 | 7.9% |
| Tan·Cotan (그 위) | 같음 | 2.5 (System Sin/Cos 비) | |
| SinCos | 7.4e14 (x87, 큰 인수) | 1.46 (System Sin/Cos 와 같은 비트) | 22% |

| 1e7회 또는 배열, ms | 델파이 13 | 1단계 후 | 2단계 후 |
|---|---|---|---|
| Sum ×100 | 476 | 86 | 16 |
| SumOfSquares ×100 | 468 | 93 | 20 |
| MeanAndStdDev ×20 | 186 | 38 | 15 |
| Min+MaxValue ×100 | 1433 | 75 | 45 |
| SinCos | 331 | 230 | 157 |
| Tan | 390 | 245 | 154 |
| Hypot | 92 | 147 | 33 |
| Log10 | 182 | 224 | 93 |
| SameValue | 164 | 83 | 21 |
| IsZero | 25 | 12 | 6 |
| **Power** | 465 | 419 | **750** |

- Power 는 정확도와 바꿔 느려졌다. fdlibm pow 는 앞 결과를 기다리는 긴 사슬이고, 하위 32비트 자르기(ClearLow)가
  레지스터 → 메모리 → 레지스터를 오가 지연이 쌓인다. 빠르게 하려면 표 기반 pow(ARM optimized-routines,
  128개 표 + FMA)가 필요 — 다음 과제. 정수 지수는 여전히 IntPower(115 ms).
- Sum 계열은 numpy 방식: 128개 블록을 네 누산기로, 블록끼리는 쌍별. 결과 비트가 전과 조금 다를 수 있다.
- Sin·Cos 자체(System)는 툴체인 몫이라 그대로(Cephes, 1.46 ulp). SinCos 는 같은 다항식이라 Sin/Cos 와 일치.
- Ln·Exp(System) 도 그대로. Ln 은 Log10(93 ms)보다 느리다(212 ms) — System 쪽 개선은 툴체인 작업.
- 찾은 툴체인 결함(docs\compiler-backlog.md): `$pop` 이 FPU 형을 되돌리지 않아 1단계의 FMA 블록 뒤 함수가
  전부 AVX 코드였다(AVX 없는 CPU 에서 예외) — `{$fputype sse64}` 로 직접 되돌림. 실수 리터럴·`var X := 1.0` 이
  Single 로 정해져 `LdExp(1, 1015)` 가 Single 판으로 감.

### 3단계 — 델파이에 없는 기능(업무 앱용)
1. **십진 반올림 모드**: `RoundTo(값, 자릿수, 모드)` — 사사오입(기본), 은행가, 올림, 내림, 0 방향, 0 반대.
   기준은 helper `Double.Round` 와 같이 "보이는 십진값"(1.005 → 1.01, 엑셀 ROUND 와 같음). 단위 반올림
   (0.05 단위 현금), Currency 판(RoundTo·Sum·Min/Max).
2. **통계**: Median, Percentile/Quantile(nth_element, 정렬 없이), Mode, WeightedMean, Covariance,
   Correlation, LinearRegression(기울기·절편·R²), MovingAverage, 한 번 읽는 Welford.
3. **스칼라**: 제네릭 Clamp, Lerp/InverseLerp/Remap, 공개 CopySign, IsFinite, FMA, Cbrt, Exp2/Exp10, NextAfter/Ulp.
4. **정수**: GCD/LCM, IsPowerOf2, NextPowerOf2, ILog2/ILog10, BitCount/LeadingZeros/TrailingZeros,
   넘침 검사 TryAdd/TrySub/TryMul(Int32/Int64), 128비트 중간값 MulDiv64.
5. **배열 커널**(Single/Double/Int32/Int64): Dot, MinMax 한 번에, ArgMin/ArgMax, Scale/Add/Mul 제자리, Count/IndexOf.
6. **재무 추가**: XNPV/XIRR(날짜 있는 현금흐름), EffectiveRate/NominalRate, 상환 일정.

### 함께 고칠 것(SysUtils)
- StrToFloat(Val) 가 15자리 문자열 100만 개 중 20개를 1 ulp 틀리게 읽음 → `InternalTextToFloat` 에
  Clinger 빠른 길 + Eisel-Lemire. (docs\compiler-backlog.md 에 기록, Val 자체는 툴체인.)
- `TFormatSettings.Create('de-DE')` 가 ENotSupportedException — 로캘 이름 → 서식 변환(GetLocaleInfoEx) 구현.

## 3. 검증

수학·재무 함수는 속도만큼 정확도가 중요하다(사용자, 2026-12-08). `python tests\rtl\math\run_math.py`
(`--long`: 무작위 5배, `--crt`: Windows CRT 오차표 함께) 가 아래를 모두 빌드·실행하고 MATH SUITE OK 를 낸다.
lib 은 build-tools.ps1 로 먼저 빌드. 약 2분 30초(--long 은 10분 남짓).

| 도구 | 무엇을 | 기준 |
|---|---|---|
| `MathCheck.dpr` | 고정 사례: 정확한 값, 경계, 델파이 동작 | 손으로 정한 기대값 |
| `accuracy\MathAccuracy.dpr` + `check.py` | 무작위 + 어려운 입력(π/2 배수 근처, 1 근처, 넘침·비정규 경계, 큰 평균의 통계, 작은 이율의 재무) 결과를 덤프 | Python `fractions`(정확)·`decimal`(70자리). 함수마다 정확한 반올림 아닌 비율, 최악 ulp, 문제 자체가 상쇄하는 것(합·분산·재무)은 "민감도 × eps" 단위 |
| `props\MathProps.dpr` | 성질 520만 건: 단조, 홀짝 대칭, 정확값(Log10(10^k)=k, Power(x,0.5)=Sqrt), 특수값, 2의 거듭제곱 배율에 정확히 비례, IPMT+PPMT=PMT·원금 합=대출, IRR 이 근, 두 코드 경로 1 ulp 안 | 기준값 없이 성질 |
| 경로 | `SetMathCodePath(mcpBaseline)` 로 FMA 없는 CPU 의 코드를 같은 기계에서 시험, 재무·통계는 두 경로가 같은 비트 | best/baseline 덤프 비교 |
| 교차 | System.Math 를 소스에서 -O1·-O3 로 다시 빌드(`MathCross`) | 덤프가 lib 과 같은 비트(최적화기 결함 탐지) |

`SetMathCodePath`/`GetMathCodePath`(interface): `mcpBest` 는 FMA 가 있으면 FMA 경로(IntPower·Hypot·재무의 정확한 곱),
`mcpBaseline` 은 모든 x64 CPU 가 도는 SSE2 경로. 시험·비교용.

**이 검증이 찾은 결함(2026-12-08, 모두 고침)**

| 함수 | 증상 | 원인 → 수정 |
|---|---|---|
| Variance·StdDev | 평균 1e15 + (-1,1) 자료에서 1.3e14 ulp | 반올림된 평균의 오차가 N·δ² 로 들어감 → 편차 합으로 보정하는 corrected two-pass |
| FutureValue·PresentValue·Payment | 이율 1e-8 에서 수백만 eps | 1+r 반올림 후 (q^n-1)/(q-1) 상쇄 → (1+r)^n 을 1+r 을 두 double 로 나눠 double-double 로 |
| Payment | PV≈-FV(7.3e6 대 7.3e6)에서 2000 eps, 음의 이율·큰 n 에서도 | 분자 FV+PV·q^n 과 (PV+FV)+PV·(q^n-1) 이 서로 다른 곳에서 상쇄 → 항이 작은 쪽을 고름 |
| InterestPayment·PeriodPayment | r=24.6%, n=470 에서 이자 -2.1e17(맞는 값 -852,518) | PV·q^k + PMT·(q^k-1)/r 의 두 항(2.9e34)이 상쇄 → 잔액 (PV(q^n-q^k)+FV(1-q^k))/(q^n-1), 원금 -r(PV+FV)q^(p-1)/(q^n-1) |
| InternalRateOfReturn | 999999.99 를 답으로 반환, 정밀도 1e-12 | -0.999999 에서 NPV 가 Inf-Inf=NaN, NaN 은 부호가 안 바뀌어 이분법이 끝까지 감 → 유한한 점만 쓰는 격자, -1 아래로 가는 뉴턴 단계는 절반만, 마지막은 double-double NPV 로 뉴턴(996건 모두 정확한 반올림) |
| NetPresentValue | 60개 흐름에서 30 eps | 할인율 곱마다 반올림 → double-double Horner(1000건 모두 정확한 반올림) |
| IntPower | 결과 1e295 넘으면 2e5 ulp, IntPower(1.7e308, 1) = 0 | Dekker 범위 밖은 평범한 반복 → 지수를 따로 들고 2^±400 안에서 계산, 마지막에 한 번 반올림 |
| Cotan | Cotan(5e-324) = NaN | fdlibm 의 -1/x 에서 하위 워드 지우기가 비정규 x 를 0 으로 → 1/x 직접 |
| Hypot(FMA) | Hypot(x,y) ≠ Hypot(y,x) (마지막 비트) | FMA(X,X,Y²) 가 비대칭 → 큰 쪽을 정확히 제곱 |
| Mean | 같은 값 1000개의 평균이 그 값이 아님(19.99 → 19.990000000000002 류) | 합의 반올림 → 평균에서의 편차 합으로 한 번 보정(MeanAndStdDev 의 평균과 같은 비트) |

`--long` 이 짧은 실행에 없던 것(Payment, Sin/Cos 한도)을 찾았다 - 큰 변경 뒤에는 `--long` 도 돌린다.

시험 자체의 함정: 상쇄하는 공식의 항 크기로 오차를 재면 틀린 결과가 숨는다(IPMT 가 그랬다) — 민감도는 문제
자체(안정한 공식)의 항으로 잰다. 남은 것: System 의 Sin/Cos 가 단조가 아님(툴체인, compiler-backlog) —
MathProps 가 KNOWN 으로 센다.

속도 대가(1000개 배열 / 호출, 같은 기계 반복 측정): Mean 34 → 약 85 ms(두 번 읽음), Variance·MeanAndStdDev 는
115 → 70 ms 로 오히려 빨라짐(블록 커널), IntPower 그대로(범위 안 빠른 길), FutureValue·Payment 20 → 31 ms,
IPMT 12 → 25 ms, NetPresentValue 16 → 180 ms(흐름당 약 9 ns, double-double 사슬의 지연 - 흐름 10~100개면 호출당
0.1~1 µs).

## 4. 다른 언어와 비교

델파이와 우리만 보면 기준이 낮다. 업무 앱에서 쓰는 다른 언어의 수학 세트(표준 라이브러리)와 맞대 보았다.
○ 있음, △ 일부, × 없음. "우리"는 지금 System.Math + helper.

| 기능 | 델파이 | 우리 | C# (.NET 9) | Java 21 | Python 3.13 | Rust | Go | 엑셀 |
|---|---|---|---|---|---|---|---|---|
| 반올림 모드(은행가·올림·내림…) | × | × | ○ MidpointRounding | ○ RoundingMode·BigDecimal | ○ decimal | △ | × | ○ ROUNDUP/DOWN·MROUND |
| 보이는 십진값 반올림(1.005→1.01) | × | △ helper | × (decimal 은 ○) | ○ BigDecimal | ○ decimal | × | × | ○ ROUND |
| 가장 짧은 왕복 출력 | × | ○ helper | ○ ToString("R") | ○ toString | ○ repr | ○ | ○ | – |
| 넘침 검사 정수 연산 | × | × | ○ checked·Math.*Checked | ○ addExact·multiplyExact | (무한 정수) | ○ checked_/saturating_ | × | – |
| 내림 나눗셈·나머지 | × | × | × | ○ floorDiv·floorMod·ceilDiv | ○ //, % | ○ div_euclid | × | ○ MOD |
| 128비트 곱 상위 | × | × | ○ BigMul | ○ multiplyHigh | – | ○ u128 | ○ bits.Mul64 | – |
| FMA·ScaleB·ILogB·NextAfter·Ulp | × | × | ○ | ○ | ○ | ○ | ○ | – |
| Clamp·Lerp | × | △ helper Clamp | ○ Clamp·Lerp | ○ clamp | × | ○ clamp | × | – |
| Cbrt·Exp2·Exp10·Log1p·ExpM1·RootN | × | △ ExpM1·LnXP1 | ○ | △ cbrt·log1p·expm1 | ○ | ○ | ○ | – |
| 정확한 합(Kahan·쌍별) | △ Kahan(느림) | ○ 쌍별 | ○ TensorPrimitives | × | ○ fsum | × | × | – |
| isclose(상대·절대 허용오차) | △ SameValue | △ | × | × | ○ isclose | × | × | – |
| GCD·LCM·isqrt·comb·perm·factorial | × | × | ○ BigInteger.GCD | ○ BigInteger.gcd | ○ 모두 | × | ○ big | ○ GCD·LCM·COMBIN·FACT |
| 비트 연산(popcount·lzcnt·rotate·IsPow2) | × | △ System | ○ BitOperations | ○ Integer.bitCount… | ○ bit_count | ○ | ○ math/bits | – |
| 통계: median·quantile·mode | × | × | × | × | ○ statistics | × | × | ○ MEDIAN·PERCENTILE·MODE |
| 통계: 공분산·상관·선형회귀 | × | × | × | × | ○ correlation·linear_regression | × | × | ○ CORREL·SLOPE·RSQ·FORECAST |
| 기하·조화 평균·정규분포 | × | × | × | × | ○ NormalDist | × | × | ○ NORM.DIST |
| 재무: PMT·FV·PV·RATE·NPER | ○ | ○ | × | × | × (numpy-financial) | × | × | ○ |
| 재무: IPMT·PPMT·NPV·IRR | ○ | × | × | × | × | × | × | ○ |
| 재무: XNPV·XIRR·MIRR·DB·VDB·EFFECT·NOMINAL | × | × | × | × | × | × | × | ○ |
| 배열 커널(Sum·Dot·Min/Max·ArgMax·코사인 유사도·SoftMax) | △ Sum·MinValue | △ | ○ TensorPrimitives(SIMD) | × | △ sumprod | × | × | ○ SUMPRODUCT |
| SIMD 자동 선택(AVX2·AVX-512) | × | × | ○ Vector<T>·실행 시 선택 | ○ JIT 내장 | × (numpy) | ○ target_feature | × | – |
| 십진 고정소수 형 | ○ Currency(4자리) | ○ Currency | ○ decimal(28자리) | ○ BigDecimal | ○ decimal | × | × | – |

우리가 가장 앞설 수 있는 지점(다른 언어도 한 곳에 다 갖춘 곳이 없음):
엑셀 수준의 재무·통계 + 반올림 모드 + SIMD 배열 커널 + 넘침 검사 정수 연산을 한 유닛에.

3단계에 추가할 것(비교에서 나옴):
- 반올림 모드는 Java RoundingMode 와 같은 집합(UP, DOWN, CEILING, FLOOR, HALF_UP, HALF_DOWN, HALF_EVEN),
  엑셀의 ROUNDUP·ROUNDDOWN·MROUND(단위 반올림)·CEILING.MATH·FLOOR.MATH.
- 정수: 넘침 검사(TryAdd·TryMul + 예외 판 AddExact·MulExact), 포화 연산(SaturatingAdd), FloorDiv·FloorMod·CeilDiv,
  MultiplyHigh(128비트 상위), Isqrt, Factorial·Comb·Perm, GCD·LCM, 비트 연산 모음.
- 실수: FMA, ScaleB, ILogB, NextAfter·NextUp·NextDown·Ulp, Cbrt, Exp2·Exp10, Log1p, RootN, IEEERemainder,
  MaxMagnitude·MinMagnitude, IsClose(상대·절대 허용오차), 정확한 합 FSum, Prod.
- 통계: Python statistics 모듈 전부(mean, fmean, geometric_mean, harmonic_mean, median_low/high, mode, multimode,
  quantiles, pstdev/stdev, pvariance/variance, covariance, correlation, linear_regression, NormalDist).
- 재무: 엑셀 전부(IPMT, PPMT, NPV, IRR, MIRR, XNPV, XIRR, DB, DDB, VDB, SLN, SYD, EFFECT, NOMINAL, CUMIPMT, CUMPRINC).
- 배열 커널: .NET TensorPrimitives 의 업무용 부분(Sum, Dot, Min/Max, ArgMin/ArgMax, Abs, Add/Multiply 제자리,
  CosineSimilarity, Distance, Normalize).

## 5. 최신 CPU 명령어

- 컴파일러는 x86-64-v4(AVX-512)까지 코드를 만들 수 있다(`-Cp`/`-Cf`, 지금 빌드는 기본값 x86-64-v1 = SSE2).
- `{$push}{$FPUTYPE AVX2} … {$pop}` 로 감싸도 `$pop` 이 FPU 형을 되돌리지 않아 뒤 함수도 VEX 가 된다
  (2026-12-08 확인, 백로그). 블록 뒤에 `{$fputype sse64}` 를 직접 쓰고 objdump 로 확인할 것.
  인라인 어셈블러는 AVX2·FMA(`vfmadd231pd`)·AVX-512 를 받는다.
- RTL 에 CPUID 판별(`System.Internal.Cpu`: AVX2·FMA·AVX-512·AVX10·APX)이 이미 있다.

방침:
- 기본 코드는 SSE2 로 둔다(Win10 x64 의 오래된 PC 도 실행). Win11 은 x86-64-v2 를 요구하지만 Win10 은 아니다.
- 뜨거운 커널(배열 합·내적·Min/Max·ArgMax·SinCos 배열·Exp/Log 배열·Move/Fill 계열)은 SSE2·AVX2+FMA·AVX-512
  세 판을 만들고, 유닛 초기화에서 CPUID 로 한 번 골라 함수 포인터에 넣는다(.NET·Java 와 같은 방식).
  AVX-512 는 클럭 저하가 있는 오래된 인텔(Skylake-X)에서는 AVX2 판을 쓴다.
- 스칼라 함수(Sin·Log…)는 SSE2 다항식으로 충분하다. FMA 판은 정확도 이득(곱셈·덧셈 한 번 반올림)이 있어 AVX2 판에 쓴다.
- 시험은 판마다 같은 결과(허용 1 ulp)를 확인하고, 실행 PC 가 없는 판은 Intel SDE 로 돌린다.

## 6. 결정(2026-12-07, 사용자 "모두")
1. `CompareValue(실수, 0)` 은 델파이처럼 자동 허용오차(SameValue).
2. `RoundTo` 기본은 보이는 십진값(1.005→1.01, 2.675→2.68), 모드 인자로 다른 방식.
3. Floor/Ceil 넘침은 ERangeError.
