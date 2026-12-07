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

### 2단계 — 속도(느린 세 개 + 남은 병목)
1. IsNan·IsInfinite·IsZero·SameValue·CopySign·Floor·Ceil 인라인(비트 검사 한 번).
2. Hypot: 비인라인 검사 4번 제거, 큰 값·작은 값은 배율 조정으로 넘침 방지.
3. Ln·Log10·Log2·Exp: SSE 용 다항식(fdlibm 계열) — System 의 genmath 대신 Math 안에서. Log10 은 10의 거듭제곱에서 정확.
4. Sin·Cos·SinCos·Tan: x87 fsincos 를 SSE 다항식 + 정확한 인수 축소(Payne-Hanek)로.
5. Power: fdlibm pow(정수 지수는 IntPower), 음수 밑 + 소수 지수는 NaN.
6. Sum·SumOfSquares·MinValue/MaxValue: 4~8 누산기 블록(128~256개씩) + 쌍별 결합. 정확도는 유지하고 SIMD 로 내려가게.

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
- `tests\rtl\math\MathCompare.dpr`: 같은 호출을 델파이·우리로 빌드해 출력 비교(helper 시험과 같은 방식),
  일부러 다른 항목은 목록으로 관리.
- `tests\rtl\math\MathAccuracy.dpr`: 기준값 표(Python `math`·mpmath 로 만든 상수)와 ulp 단위 비교.
  sin/cos/log/exp/pow 는 무작위 10만 개 + 경계값, 허용 1 ulp.
- `out\mathbench\MathBench.dpr` 를 단계마다 다시 재서 이 문서 표를 갱신.

## 4. 정할 것
1. `CompareValue(실수, 0)` — 델파이는 자동 허용오차(SameValue), 우리는 정확 비교. 권고: 델파이와 같게.
2. `RoundTo` 기본 기준 — 델파이(이진값 근사, 1.005→1), 우리 지금(이진값 정확, 2.675→2.67), 보이는 십진값
   (1.005→1.01, 2.675→2.68). 권고: 보이는 십진값(helper Round 와 같게), 모드 인자로 다른 방식 선택.
3. Floor/Ceil 넘침 — 델파이처럼 조용히 넘침 vs ERangeError. 권고: ERangeError.
