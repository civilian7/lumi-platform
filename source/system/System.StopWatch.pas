/// <summary>
///   간편 구간 타이머. 생성 없이 record 로 즉시 쓴다.
/// </summary>
/// <remarks>
///   <code>
///   var SW := TStopWatchExt.Start;
///   // ... 작업 ...
///   ODS('elapsed: %d ms', [SW.ElapsedMs]);
///
///   // 구간별 측정 — 시작 · 구간1 · 구간2 · … · 종료
///   var SW := TStopWatchExt.Start('SQL');
///   DoQuery;
///   SW.Lap('QueryResult');   // → '[SQL] QueryResult: 123.4 ms'
///   DoCount;
///   SW.Lap('COUNT(*)');      // → '[SQL] COUNT(*): 45.1 ms'
///   SW.Report;               // → 구간을 <b>긴 순으로</b> 표로 낸다 + 합계
///   </code>
///
///   주의: <b>시간 원천은 <c>QueryPerformanceCounter</c></b> 다.
///   <c>GetTickCount64</c> 는 해상도가 <b>15.6 ms</b> 라 그보다 짧은 구간이
///   전부 <c>0 ms</c> 로 뭉개진다 — 갤러리 프레임 166개를 재면
///   <b>129개가 0 ms</b> 로 나와 순위를 매길 수 없다. 값이 0·16·31·47 로만 떨어지면
///   그것이 이 증상이다.
///
///   주의: <b><c>Lap</c> 은 찍고 <u>지나가지 않는다</u> — 모아 둔다.</b> 구간이 로그에만
///   흩어지면 「어느 구간이 제일 긴가」를 답하려고 로그를 되파싱하게 된다.
///   <see cref="TStopWatchExt.Report"/> 가 모은 것을 정렬해 낸다.
/// </remarks>
unit System.StopWatch;

interface

{$REGION 'uses'}
uses
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>구간 하나의 기록.</summary>
  TStopWatchLap = record
    /// <summary>구간 이름(<c>Lap</c> 에 넘긴 라벨).</summary>
    Name: string;
    /// <summary>구간에 걸린 시간(마이크로초).</summary>
    Micros: Int64;
  end;

  TStopWatchLaps = TArray<TStopWatchLap>;

  /// <summary>고해상도 카운터로 전체 경과 시간과 구간별 소요 시간을 측정하고 구간 기록을 모으는 레코드.</summary>
  TStopWatchExt = record
  private
    FLapTick: Int64;
    FLaps: TStopWatchLaps;
    FStartTick: Int64;
    FStartTime: TDateTime;
    FTag: string;
    class function Now64: Int64; static;
    class function Freq: Int64; static;
    function  ToMicros(ATicks: Int64): Int64;
    procedure Emit(const AText: string);
  public
    /// <summary>타이머 시작. 태그 없음.</summary>
    class function Start: TStopWatchExt; overload; static;

    /// <summary>타이머 시작. 태그 지정(<c>Lap</c>·<c>Total</c> 로그의 접두어).</summary>
    class function Start(const ATag: string): TStopWatchExt; overload; static;

    /// <summary>시작부터 경과 시간 (ms).</summary>
    /// <remarks>주의: 정수라 1 ms 미만은 0 이 된다 — 짧은 구간은 <see cref="ElapsedUs"/> 로 본다.</remarks>
    function ElapsedMs: Int64;

    /// <summary>시작부터 경과 시간 (ms). <see cref="ElapsedMs"/> 의 별칭.</summary>
    function ElapsedMilliseconds: Int64;

    /// <summary>시작부터 경과 시간 (<b>마이크로초</b>).</summary>
    function ElapsedUs: Int64;

    /// <summary>타이머를 현재 시점으로 재시작. <b>모아 둔 구간도 비운다.</b></summary>
    procedure Reset;

    /// <summary>마지막 시작/리셋 시점의 벽시계 시각.</summary>
    property LastTime: TDateTime read FStartTime;

    /// <summary>마지막 <c>Lap</c>(또는 <c>Start</c>)부터 경과 시간 (ms). 구간 시점을 갱신한다.</summary>
    function LapMs: Int64;

    /// <summary>마지막 <c>Lap</c>(또는 <c>Start</c>)부터 경과 시간 (<b>마이크로초</b>). 구간 시점을 갱신한다.</summary>
    function LapUs: Int64;

    /// <summary>구간을 끊어 기록하고 로그에 낸다. <c>'[Tag] ALabel: N.N ms'</c> 형식.</summary>
    /// <param name="ALabel">구간 이름. <see cref="Report"/> 에 그대로 쓰인다.</param>
    procedure Lap(const ALabel: string); overload;

    /// <summary>구간 + 추가 정보. <c>'[Tag] ALabel: N.N ms (AExtra)'</c> 형식.</summary>
    procedure Lap(const ALabel, AExtra: string); overload;

    /// <summary>구간을 <b>기록만</b> 하고 로그에는 내지 않는다.</summary>
    /// <remarks>
    ///   주의: 구간이 수백 개일 때 쓴다 — 줄마다 로그를 쓰면 <b>측정이 측정을 방해한다</b>.
    ///   모아 두었다가 <see cref="Report"/> 로 한 번에 낸다.
    /// </remarks>
    procedure Mark(const ALabel: string);

    /// <summary>전체 경과 시간을 로그에 낸다. <c>'[Tag] Total: N.N ms'</c> 형식.</summary>
    procedure Total; overload;

    /// <summary>전체 경과 시간을 지정한 이름으로 로그에 낸다.</summary>
    procedure Total(const ALabel: string); overload;

    /// <summary>모아 둔 구간을 <b>긴 순으로</b> 정렬해 로그에 낸다(합계 포함).</summary>
    /// <param name="ATopN">낼 개수. <c>0</c> 이면 전부.</param>
    /// <remarks>
    ///   주의: <b>느린 곳을 짐작하지 않기 위한 것</b>이다. 구간이 흩어져 있으면 눈으로 훑어
    ///   「이게 느린 것 같다」가 되는데, 정렬해 놓으면 첫 줄이 답이다.
    /// </remarks>
    procedure Report(ATopN: Integer = 0);

    /// <summary>모아 둔 구간(측정 순서 그대로).</summary>
    /// <remarks>직접 집계·저장할 때 쓴다. <see cref="Report"/> 는 이것을 정렬해 낸다.</remarks>
    property Laps: TStopWatchLaps read FLaps;
  end;

implementation

{$REGION 'uses'}
uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  System.SysUtils,
  System.Log,
  System.Utils;
{$ENDREGION}

var
  { QueryPerformanceFrequency 는 부팅 뒤 바뀌지 않는다 — 한 번만 묻는다. }
  GFreq: Int64 = 0;

{$REGION 'TStopWatchExt'}
class function TStopWatchExt.Freq: Int64;
begin
  if GFreq = 0 then
  begin
    if not QueryPerformanceFrequency(GFreq) then
    begin
      GFreq := 1;   { 있을 수 없는 상태 — 0 으로 나누지 않기 위한 최소 방어 }
    end;
  end;

  Result := GFreq;
end;

class function TStopWatchExt.Now64: Int64;
begin
  QueryPerformanceCounter(Result);
end;

function TStopWatchExt.ToMicros(ATicks: Int64): Int64;
begin
  { 주의: 몫과 나머지를 나눠 셈한다 — 통째로 먼저 곱하면 10MHz 카운터에서 약 10.7일 뒤 Int64 가 넘쳐 음수가 됐고,
    나누기를 먼저 하면 1초 미만이 전부 0 이 된다. }
  Result := (ATicks div Freq) * 1000000 + (ATicks mod Freq) * 1000000 div Freq;
end;

procedure TStopWatchExt.Emit(const AText: string);
begin
  ODS(AText);
  TLog.Instance.Debug(AText, System.StrUtils.IfThen(FTag <> '', FTag, 'PERF'));
end;

class function TStopWatchExt.Start: TStopWatchExt;
begin
  Result := TStopWatchExt.Start('');
end;

class function TStopWatchExt.Start(const ATag: string): TStopWatchExt;
begin
  Result.FStartTick := Now64;
  Result.FLapTick := Result.FStartTick;
  Result.FTag := ATag;
  Result.FStartTime := System.SysUtils.Now;
  Result.FLaps := nil;
end;

function TStopWatchExt.ElapsedUs: Int64;
begin
  Result := ToMicros(Now64 - FStartTick);
end;

function TStopWatchExt.ElapsedMs: Int64;
begin
  Result := ElapsedUs div 1000;
end;

function TStopWatchExt.ElapsedMilliseconds: Int64;
begin
  Result := ElapsedMs;
end;

procedure TStopWatchExt.Reset;
begin
  FStartTick := Now64;
  FLapTick := FStartTick;
  FStartTime := System.SysUtils.Now;
  FLaps := nil;
end;

function TStopWatchExt.LapUs: Int64;
begin
  var LNow := Now64;
  Result := ToMicros(LNow - FLapTick);
  FLapTick := LNow;
end;

function TStopWatchExt.LapMs: Int64;
begin
  Result := LapUs div 1000;
end;

procedure TStopWatchExt.Mark(const ALabel: string);
begin
  var LUs := LapUs;

  var LRec: TStopWatchLap;
  LRec.Name := ALabel;
  LRec.Micros := LUs;

  FLaps := FLaps + [LRec];
end;

procedure TStopWatchExt.Lap(const ALabel: string);
begin
  { Mark 가 구간 시점을 갱신하므로 여기서 다시 재지 않는다 — 두 번 재면 둘째가 0 이 된다. }
  Mark(ALabel);
  var LUs := FLaps[High(FLaps)].Micros;

  if FTag <> '' then
  begin
    Emit(Format('[%s] %s: %.1f ms', [FTag, ALabel, LUs / 1000]));
  end
  else
  begin
    Emit(Format('%s: %.1f ms', [ALabel, LUs / 1000]));
  end;
end;

procedure TStopWatchExt.Lap(const ALabel, AExtra: string);
begin
  Mark(ALabel);
  var LUs := FLaps[High(FLaps)].Micros;

  if FTag <> '' then
  begin
    Emit(Format('[%s] %s: %.1f ms (%s)', [FTag, ALabel, LUs / 1000, AExtra]));
  end
  else
  begin
    Emit(Format('%s: %.1f ms (%s)', [ALabel, LUs / 1000, AExtra]));
  end;
end;

procedure TStopWatchExt.Total;
begin
  Total('Total');
end;

procedure TStopWatchExt.Total(const ALabel: string);
begin
  var LUs := ElapsedUs;

  if FTag <> '' then
  begin
    Emit(Format('[%s] %s: %.1f ms', [FTag, ALabel, LUs / 1000]));
  end
  else
  begin
    Emit(Format('%s: %.1f ms', [ALabel, LUs / 1000]));
  end;
end;

procedure TStopWatchExt.Report(ATopN: Integer);
begin
  if Length(FLaps) = 0 then
  begin
    Total('Total (구간 없음)');
    Exit;
  end;

  { 주의: 원본 순서를 흩지 않는다 — Laps 는 측정 순서 그대로여야 호출측이 흐름을 읽는다. }
  var LSorted := Copy(FLaps);
  TArray.Sort<TStopWatchLap>(LSorted,
    TComparer<TStopWatchLap>.Construct(
      function(const A, B: TStopWatchLap): Integer
      begin
        { 내림차순 — 뺄셈으로 만들지 않는다. Int64 차가 Integer 범위를 넘을 수 있다. }
        if B.Micros > A.Micros then
        begin
          Result := 1;
        end
        else
        if B.Micros < A.Micros then
        begin
          Result := -1;
        end
        else
        begin
          Result := 0;
        end;
      end));

  var LCount := Length(LSorted);
  if (ATopN > 0) and (ATopN < LCount) then
  begin
    LCount := ATopN;
  end;

  var LSum: Int64 := 0;
  for var I := 0 to High(FLaps) do
  begin
    LSum := LSum + FLaps[I].Micros;
  end;

  Emit(Format('%s구간 %d개 · 합계 %.1f ms',
    [System.StrUtils.IfThen(FTag <> '', '[' + FTag + '] ', ''), Length(FLaps), LSum / 1000]));

  for var I := 0 to LCount - 1 do
  begin
    Emit(Format('%s  %8.1f ms  %s',
      [System.StrUtils.IfThen(FTag <> '', '[' + FTag + ']', ''),
       LSorted[I].Micros / 1000, LSorted[I].Name]));
  end;
end;

{$ENDREGION}

end.
