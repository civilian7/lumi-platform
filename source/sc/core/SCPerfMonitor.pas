/// <summary>
///   시스템 성능 모니터 — CPU(전체·코어별)·메모리·네트워크·디스크·프로세스 부하를
///   주기적으로 잰다.
/// </summary>
/// <remarks>
///   주의: <b>표본 두 개가 있어야 비율이 나온다.</b> 이 클래스는 직전 호출의 카운터를 들고
///   있다가 다음 호출과의 <b>차이</b>로 비율을 계산한다. 그래서 <b>첫 <see
///   cref="TSCPerfMonitor.Sample"/> 은 기준점만 잡고 비율이 전부 0</b>이다.
///   <para>주의: <b>당기는(pull) 방식이다</b> — 스레드를 만들지 않는다. 부르는 쪽이 타이머로
///   주기를 정한다. 그래야 UI 갱신 주기와 표본 주기를 따로 놀리지 않고, 스레드 안전성
///   문제도 생기지 않는다.</para>
///
///   주의: <b>PDH(성능 카운터)를 쓰지 않는다 — 다만 흔히 말하는 이유 때문은 아니다.</b>
///   <para>「PDH 카운터 이름이 지역화되어 영어 경로가 깨진다」는 말이 널리 퍼져 있는데,
///   <b>실측하니 이 PC(한국어 Windows)에서는 재현되지 않았다</b> — 인덱스 238·6 이
///   각각 <c>"Processor"</c>·<c>"% Processor Time"</c> 로 <b>영어</b>였고
///   <c>PdhAddCounter</c> 에 영어 경로를 그대로 줘도 OK 였다. 그러니 그 근거는 쓰지 않는다.</para>
///   <para>실제 이유는 셋이다. ①<see cref="SCSysInfo"/> 와 같은 방식이라 의존이 늘지
///   않는다. ②성능 카운터 하부는 <b>망가지거나 꺼질 수 있다</b>(현장에서 <c>lodctr /R</c>
///   로 복구하는 그 문제) — 여기 쓰는 API 들은 그 하부를 타지 않는다.
///   ③PDH 는 미리 계산된 비율을 주는데, 우리는 <b>원시 카운터</b>를 받아 창(window)을
///   부르는 쪽이 정하게 하고 싶다. 그래도 MS 가 <c>PdhAddEnglishCounter</c> 를 따로 둔
///   것은 이름이 <b>지역화될 수 있기 때문</b>이므로, 나중에 PDH 를 쓰게 되면 그쪽을 쓴다.</para>
/// </remarks>
unit SCPerfMonitor;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows;
{$ENDREGION}

type
  /// <summary>CPU 부하. 값은 0~100 (%).</summary>
  TSCCpuLoad = record
    /// <summary>전체 사용률.</summary>
    TotalPercent: Double;
    /// <summary>커널 모드 몫(유휴 제외).</summary>
    KernelPercent: Double;
    /// <summary>사용자 모드 몫.</summary>
    UserPercent: Double;
    /// <summary>인터럽트 + DPC 몫. 이 값이 크면 드라이버·장치를 의심한다.</summary>
    InterruptPercent: Double;
    /// <summary>코어별 사용률. 논리 프로세서 수만큼 들어온다.</summary>
    PerCore: TArray<Double>;
  end;

  /// <summary>메모리 부하.</summary>
  TSCMemoryLoad = record
    TotalPhysical: UInt64;
    AvailPhysical: UInt64;
    UsedPhysical: UInt64;
    /// <summary>물리 메모리 사용률(0~100).</summary>
    UsedPercent: Double;
    CommitTotal: UInt64;
    CommitLimit: UInt64;
    /// <summary>커밋 사용률(0~100). 주의: 이쪽이 100 에 닿으면 「메모리 부족」 대화상자가 뜬다.</summary>
    CommitPercent: Double;
    SystemCache: UInt64;
    KernelPaged: UInt64;
    KernelNonPaged: UInt64;
  end;

  /// <summary>어댑터 하나의 트래픽.</summary>
  TSCNetLoad = record
    Name: string;
    /// <summary>인터페이스 색인(<c>MIB_IFROW.dwIndex</c>).</summary>
    IfIndex: Cardinal;
    /// <summary>초당 받은 바이트.</summary>
    InBytesPerSec: Double;
    /// <summary>초당 보낸 바이트.</summary>
    OutBytesPerSec: Double;
    /// <summary>링크 속도(bps). 0 이면 모른다.</summary>
    /// <remarks>
    ///   주의: <b>이 값은 32비트에서 포화된다</b> — <c>MIB_IFROW.dwSpeed</c> 가 DWORD 라
    ///   상한이 <c>$FFFFFFFF</c>(약 4.29 Gbps)다. Hyper-V 가상
    ///   어댑터가 전부 <b>4294 Mbps</b> 로 찍히는데 실제 속도가 아니라 포화값이다.
    ///   <b>10GbE 이상에서는 믿지 말 것</b> — 정확한 값이 필요하면
    ///   <c>GetIfEntry2</c>(64비트 <c>TransmitLinkSpeed</c>)를 따로 불러야 한다.
    /// </remarks>
    LinkSpeedBps: UInt64;
    IsUp: Boolean;
    /// <summary>
    ///   루프백 어댑터인지.
    /// </summary>
    /// <remarks>
    ///   주의: <b>합계에서 빼야 한다.</b> 루프백은 <b>자기 자신과의 통신</b>이라 「네트워크를
    ///   얼마나 쓰는가」와 무관한데, <c>GetIfTable</c> 은 그것도 한 줄로 준다. 넣고 세면
    ///   프로세스 간 통신이 많은 PC 에서 트래픽이 크게 부풀려진다 —
    ///   <see cref="TSCPerfSample.NetInTotalBytesPerSec"/> 는 이 값을 보고 건너뛴다.
    /// </remarks>
    IsLoopback: Boolean;
  end;

  /// <summary>물리 디스크 하나의 입출력.</summary>
  TSCDiskLoad = record
    /// <summary><c>\\.\PhysicalDriveN</c> 의 N.</summary>
    Index: Cardinal;
    ReadBytesPerSec: Double;
    WriteBytesPerSec: Double;
    ReadsPerSec: Double;
    WritesPerSec: Double;
    /// <summary>대기 중인 요청 수. 꾸준히 높으면 디스크가 병목이다.</summary>
    QueueDepth: Cardinal;
    /// <summary>바쁜 시간 비율(0~100).</summary>
    BusyPercent: Double;
  end;

  /// <summary>프로세스·핸들 총계.</summary>
  TSCSystemLoad = record
    ProcessCount: Cardinal;
    ThreadCount: Cardinal;
    HandleCount: Cardinal;
  end;

  /// <summary>한 번 잰 결과 전체.</summary>
  TSCPerfSample = record
    /// <summary>잰 시각.</summary>
    Timestamp: TDateTime;
    /// <summary>직전 표본과의 간격(ms). 첫 표본은 0.</summary>
    ElapsedMs: Double;
    /// <summary>첫 표본이면 True — 비율이 전부 0 이므로 화면에 그리지 않는다.</summary>
    IsBaseline: Boolean;
    Cpu: TSCCpuLoad;
    Memory: TSCMemoryLoad;
    System: TSCSystemLoad;
    Net: TArray<TSCNetLoad>;
    Disks: TArray<TSCDiskLoad>;
    /// <summary>초당 받은 바이트 합. <b>루프백은 빠진다</b>.</summary>
    function NetInTotalBytesPerSec: Double;
    /// <summary>초당 보낸 바이트 합. <b>루프백은 빠진다</b>.</summary>
    function NetOutTotalBytesPerSec: Double;
  end;

  /// <summary>
  ///   주기적으로 <see cref="Sample"/> 을 불러 시스템 부하를 잰다.
  /// </summary>
  /// <remarks>
  ///   주의: 어느 메서드도 예외를 내지 않는다 — 못 읽은 부분은 0 이나 빈 배열로 남는다.
  ///   주의: 스레드 안전하지 않다(직전 카운터를 들고 있다). 인스턴스를 스레드마다 따로 만든다.
  /// </remarks>
  TSCPerfMonitor = class
  strict private
    FPrevCpu: TBytes;
    FPrevNetIn: TArray<UInt64>;
    FPrevNetOut: TArray<UInt64>;
    FPrevDiskRead: TArray<UInt64>;
    FPrevDiskWrite: TArray<UInt64>;
    FPrevDiskReads: TArray<UInt64>;
    FPrevDiskWrites: TArray<UInt64>;
    FPrevDiskIdle: TArray<Int64>;
    FPrevDiskQuery: TArray<Int64>;
    FPrevTick: UInt64;
    FHasPrev: Boolean;
    FIncludeDisks: Boolean;
    FIncludeNet: Boolean;
    procedure ReadCpu(const AElapsedMs: Double; var ALoad: TSCCpuLoad);
    procedure ReadDisks(const AElapsedMs: Double; var AList: TArray<TSCDiskLoad>);
    procedure ReadMemory(var ALoad: TSCMemoryLoad; var ASys: TSCSystemLoad);
    procedure ReadNet(const AElapsedMs: Double; var AList: TArray<TSCNetLoad>);
  public
    constructor Create;

    /// <summary>지금 부하를 잽니다.</summary>
    /// <remarks>
    ///   주의: <b>첫 호출은 기준점만 잡는다</b> — 돌아온 값의 <c>IsBaseline</c> 이 True 이고
    ///   비율은 전부 0 이다. 두 번째 호출부터 뜻이 있다.
    ///   <para>주의: 부르는 간격이 너무 짧으면(수십 ms) 차이가 잡음에 묻힌다. <b>0.5~2초</b>가
    ///   무난하다.</para>
    /// </remarks>
    function Sample: TSCPerfSample;

    /// <summary>다음 표본에서 기준점을 다시 잡습니다(간격이 크게 벌어진 뒤에 씁니다).</summary>
    procedure Reset;

    /// <summary>디스크 입출력을 잴지. 기본 True.</summary>
    /// <remarks>
    ///   주의: 디스크마다 핸들을 열고 IOCTL 을 부르므로 <b>표본당 수 ms</b>가 든다.
    ///   자주 재야 하면 꺼서 비용을 줄인다.
    /// </remarks>
    property IncludeDisks: Boolean read FIncludeDisks write FIncludeDisks;

    /// <summary>네트워크를 잴지. 기본 True.</summary>
    property IncludeNet: Boolean read FIncludeNet write FIncludeNet;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.DateUtils,
  Winapi.IpHlpApi,
  Winapi.IpRtrMib,
  Winapi.IpTypes;
{$ENDREGION}

{ 이번 값 - 이전 값. 줄었으면(카운터가 새로 시작함) 0 이다. }
function DeltaOrZero(ANow, APrev: UInt64): UInt64;
begin
  if ANow >= APrev then
    Result := ANow - APrev
  else
    Result := 0;
end;


const
  // NtQuerySystemInformation 의 클래스 번호.
  SystemProcessorPerformanceInformation_ = 8;

  IOCTL_DISK_PERFORMANCE_ = $00070020;

  // 주의: RTL 에 MIB_IF_OPER_STATUS_* 상수가 없다 — 5 가 OPERATIONAL 이다.
  MIB_IF_OPER_STATUS_OPERATIONAL_ = 5;
  // IANA ifType. 24 = softwareLoopback.
  IF_TYPE_SOFTWARE_LOOPBACK_ = 24;

type
  // 코어 하나의 시간. 주의: KernelTime 은 IdleTime 을 <포함>한다 — 빼야 실제 커널 시간이다.
  TSysProcPerfInfo = record
    IdleTime: Int64;
    KernelTime: Int64;
    UserTime: Int64;
    DpcTime: Int64;
    InterruptTime: Int64;
    InterruptCount: ULONG;
    Reserved: ULONG;
  end;
  PSysProcPerfInfo = ^TSysProcPerfInfo;

  // DISK_PERFORMANCE. 주의: packed 로 두지 않는다 — 자연 정렬이다.
  TDiskPerformance_ = record
    BytesRead: Int64;
    BytesWritten: Int64;
    ReadTime: Int64;
    WriteTime: Int64;
    IdleTime: Int64;
    ReadCount: DWORD;
    WriteCount: DWORD;
    QueueDepth: DWORD;
    SplitCount: DWORD;
    QueryTime: Int64;
    StorageDeviceNumber: DWORD;
    StorageManagerName: array[0..7] of WideChar;
  end;

  TPerformanceInformation_ = record
    cb: DWORD;
    CommitTotal: SIZE_T;
    CommitLimit: SIZE_T;
    CommitPeak: SIZE_T;
    PhysicalTotal: SIZE_T;
    PhysicalAvailable: SIZE_T;
    SystemCache: SIZE_T;
    KernelTotal: SIZE_T;
    KernelPaged: SIZE_T;
    KernelNonpaged: SIZE_T;
    PageSize: SIZE_T;
    HandleCount: DWORD;
    ProcessCount: DWORD;
    ThreadCount: DWORD;
  end;

function NtQuerySystemInformation(AClass: DWORD; ABuffer: Pointer;
  ALength: ULONG; AReturned: PULONG): LongInt; stdcall;
  external 'ntdll.dll' name 'NtQuerySystemInformation';

function GetPerformanceInfo(var AInfo: TPerformanceInformation_; ASize: DWORD): BOOL; stdcall;
  external 'psapi.dll' name 'GetPerformanceInfo';

{ ---------- 도우미 ---------- }

// 주의: 32비트 카운터의 차이. GetIfTable 의 dwInOctets/dwOutOctets 는 32비트라
//   약 4.29 GB 마다 0 으로 돈다. 그냥 빼면 <음수(=거대한 양수)>가 되어 스파이크가
//   찍히므로, 되돌아간 것으로 보고 보정한다.
//   주의: 이 보정이 성립하는 조건: 한 표본 구간의 트래픽이 4GB 를 넘지 않을 것.
//     1 Gbps 로 꽉 채워도 4GB 에 약 34초가 걸리므로 0.5~2초 간격에서는 안전하다.
//     10 Gbps 이상에서 표본 간격을 몇 초로 벌리면 이 가정이 깨진다.
function Delta32(const ANow, APrev: UInt64): UInt64;
begin
  if ANow >= APrev then
  begin
    Exit(ANow - APrev);
  end;

  Result := (UInt64($100000000) - APrev) + ANow;
end;

function PerSec(const ADelta: UInt64; const AElapsedMs: Double): Double;
begin
  if AElapsedMs <= 0 then
  begin
    Exit(0);
  end;

  Result := ADelta / (AElapsedMs / 1000);
end;

function ClampPercent(const AValue: Double): Double;
begin
  Result := AValue;
  if Result < 0 then
  begin
    Result := 0;
  end;

  if Result > 100 then
  begin
    Result := 100;
  end;
end;

{$REGION 'TSCPerfSample'}
// 주의: 루프백은 뺀다 — 자기 자신과의 통신이라 「네트워크를 얼마나 쓰는가」와 무관하다.
//   넣고 세면 프로세스 간 통신이 많은 PC 에서 트래픽이 크게 부풀려진다.
//   (갤러리 데모를 만들다 드러났다 — 화면에 나온 합계가 실제 회선보다 컸다.)
function TSCPerfSample.NetInTotalBytesPerSec: Double;
begin
  Result := 0;
  for var LItem in Net do
  begin
    if not LItem.IsLoopback then
    begin
      Result := Result + LItem.InBytesPerSec;
    end;
  end;
end;

function TSCPerfSample.NetOutTotalBytesPerSec: Double;
begin
  Result := 0;
  for var LItem in Net do
  begin
    if not LItem.IsLoopback then
    begin
      Result := Result + LItem.OutBytesPerSec;
    end;
  end;
end;
{$ENDREGION}

{$REGION 'TSCPerfMonitor'}
constructor TSCPerfMonitor.Create;
begin
  inherited Create;

  FIncludeDisks := True;
  FIncludeNet := True;
  FHasPrev := False;
end;

procedure TSCPerfMonitor.Reset;
begin
  FHasPrev := False;
  FPrevCpu := nil;
  FPrevNetIn := nil;
  FPrevNetOut := nil;
  FPrevDiskRead := nil;
  FPrevDiskWrite := nil;
  FPrevDiskReads := nil;
  FPrevDiskWrites := nil;
  FPrevDiskIdle := nil;
  FPrevDiskQuery := nil;
end;

procedure TSCPerfMonitor.ReadCpu(const AElapsedMs: Double; var ALoad: TSCCpuLoad);
var
  LSi: TSystemInfo;
  LReturned: ULONG;
begin
  ALoad := Default(TSCCpuLoad);

  GetNativeSystemInfo(LSi);
  var LCount := Integer(LSi.dwNumberOfProcessors);
  if LCount <= 0 then
  begin
    Exit;
  end;

  var LSize := LCount * SizeOf(TSysProcPerfInfo);
  var LBuf: TBytes;
  SetLength(LBuf, LSize);
  LReturned := 0;
  if NtQuerySystemInformation(SystemProcessorPerformanceInformation_,
    @LBuf[0], LSize, @LReturned) < 0 then
  begin
    Exit;
  end;

  if not FHasPrev or (Length(FPrevCpu) <> LSize) then
  begin
    FPrevCpu := LBuf;
    Exit;   // 기준점만 잡는다
  end;

  SetLength(ALoad.PerCore, LCount);

  var LSumKernel: Int64 := 0;
  var LSumUser: Int64 := 0;
  var LSumIntr: Int64 := 0;
  var LSumTotal: Int64 := 0;

  for var I := 0 to LCount - 1 do
  begin
    var LNow := PSysProcPerfInfo(@LBuf[I * SizeOf(TSysProcPerfInfo)]);
    var LOld := PSysProcPerfInfo(@FPrevCpu[I * SizeOf(TSysProcPerfInfo)]);

    var LIdle := LNow.IdleTime - LOld.IdleTime;
    // 주의: KernelTime 은 IdleTime 을 포함한다 — 빼야 「실제로 일한 커널 시간」이다.
    var LKernel := (LNow.KernelTime - LOld.KernelTime) - LIdle;
    var LUser := LNow.UserTime - LOld.UserTime;
    var LIntr := (LNow.InterruptTime - LOld.InterruptTime) + (LNow.DpcTime - LOld.DpcTime);
    var LTotal := LIdle + LKernel + LUser;

    if LTotal > 0 then
    begin
      ALoad.PerCore[I] := ClampPercent((LKernel + LUser) / LTotal * 100);
    end;

    Inc(LSumKernel, LKernel);
    Inc(LSumUser, LUser);
    Inc(LSumIntr, LIntr);
    Inc(LSumTotal, LTotal);
  end;

  if LSumTotal > 0 then
  begin
    ALoad.TotalPercent := ClampPercent((LSumKernel + LSumUser) / LSumTotal * 100);
    ALoad.KernelPercent := ClampPercent(LSumKernel / LSumTotal * 100);
    ALoad.UserPercent := ClampPercent(LSumUser / LSumTotal * 100);
    ALoad.InterruptPercent := ClampPercent(LSumIntr / LSumTotal * 100);
  end;

  FPrevCpu := LBuf;
end;

procedure TSCPerfMonitor.ReadMemory(var ALoad: TSCMemoryLoad; var ASys: TSCSystemLoad);
var
  LMs: TMemoryStatusEx;
  LPi: TPerformanceInformation_;
begin
  ALoad := Default(TSCMemoryLoad);
  ASys := Default(TSCSystemLoad);

  FillChar(LMs, SizeOf(LMs), 0);
  LMs.dwLength := SizeOf(LMs);
  if GlobalMemoryStatusEx(LMs) then
  begin
    ALoad.TotalPhysical := LMs.ullTotalPhys;
    ALoad.AvailPhysical := LMs.ullAvailPhys;
    ALoad.UsedPhysical := LMs.ullTotalPhys - LMs.ullAvailPhys;
    if LMs.ullTotalPhys > 0 then
    begin
      ALoad.UsedPercent := ClampPercent(ALoad.UsedPhysical / LMs.ullTotalPhys * 100);
    end;
  end;

  FillChar(LPi, SizeOf(LPi), 0);
  LPi.cb := SizeOf(LPi);
  if not GetPerformanceInfo(LPi, SizeOf(LPi)) then
  begin
    Exit;
  end;

  ALoad.CommitTotal := UInt64(LPi.CommitTotal) * LPi.PageSize;
  ALoad.CommitLimit := UInt64(LPi.CommitLimit) * LPi.PageSize;
  ALoad.SystemCache := UInt64(LPi.SystemCache) * LPi.PageSize;
  ALoad.KernelPaged := UInt64(LPi.KernelPaged) * LPi.PageSize;
  ALoad.KernelNonPaged := UInt64(LPi.KernelNonpaged) * LPi.PageSize;
  if ALoad.CommitLimit > 0 then
  begin
    ALoad.CommitPercent := ClampPercent(ALoad.CommitTotal / ALoad.CommitLimit * 100);
  end;

  ASys.ProcessCount := LPi.ProcessCount;
  ASys.ThreadCount := LPi.ThreadCount;
  ASys.HandleCount := LPi.HandleCount;
end;

procedure TSCPerfMonitor.ReadNet(const AElapsedMs: Double; var AList: TArray<TSCNetLoad>);
var
  LSize: ULONG;
  LBuf: TBytes;
begin
  AList := nil;

  LSize := 0;
  if GetIfTable(nil, LSize, False) <> ERROR_INSUFFICIENT_BUFFER then
  begin
    Exit;
  end;

  SetLength(LBuf, LSize);
  var LTable := PMIB_IFTABLE(@LBuf[0]);
  if GetIfTable(LTable, LSize, False) <> NO_ERROR then
  begin
    Exit;
  end;

  var LCount := Integer(LTable.dwNumEntries);
  if LCount <= 0 then
  begin
    Exit;
  end;

  var LNowIn: TArray<UInt64>;
  var LNowOut: TArray<UInt64>;
  SetLength(LNowIn, LCount);
  SetLength(LNowOut, LCount);
  SetLength(AList, LCount);

  var LSame := FHasPrev and (Length(FPrevNetIn) = LCount);

  for var I := 0 to LCount - 1 do
  begin
    // 주의: table 은 array[0..0] 로 선언돼 있어 인덱싱으로는 둘째 행부터 못 읽는다 — 포인터로 옮긴다.
    var LRow := PMIB_IFROW(PByte(@LTable.table[0]) + NativeInt(I) * SizeOf(MIB_IFROW));
    LNowIn[I] := LRow.dwInOctets;
    LNowOut[I] := LRow.dwOutOctets;

    var LItem := Default(TSCNetLoad);
    LItem.IfIndex := LRow.dwIndex;
    // dwDescr 은 NUL 로 끝나는 ANSI 다.
    LItem.Name := Trim(string(AnsiString(PAnsiChar(@LRow.bDescr[0]))));
    LItem.LinkSpeedBps := LRow.dwSpeed;
    LItem.IsUp := LRow.dwOperStatus = MIB_IF_OPER_STATUS_OPERATIONAL_;
    LItem.IsLoopback := LRow.dwType = IF_TYPE_SOFTWARE_LOOPBACK_;

    if LSame then
    begin
      LItem.InBytesPerSec := PerSec(Delta32(LNowIn[I], FPrevNetIn[I]), AElapsedMs);
      LItem.OutBytesPerSec := PerSec(Delta32(LNowOut[I], FPrevNetOut[I]), AElapsedMs);
    end;

    AList[I] := LItem;
  end;

  FPrevNetIn := LNowIn;
  FPrevNetOut := LNowOut;
end;

procedure TSCPerfMonitor.ReadDisks(const AElapsedMs: Double; var AList: TArray<TSCDiskLoad>);
const
  MAX_DRIVES = 16;
var
  LPerf: TDiskPerformance_;
  LRet: DWORD;
begin
  AList := nil;

  var LNowRead: TArray<UInt64>;
  var LNowWrite: TArray<UInt64>;
  var LNowReads: TArray<UInt64>;
  var LNowWrites: TArray<UInt64>;
  var LNowIdle: TArray<Int64>;
  var LNowQuery: TArray<Int64>;
  SetLength(LNowRead, MAX_DRIVES);
  SetLength(LNowWrite, MAX_DRIVES);
  SetLength(LNowReads, MAX_DRIVES);
  SetLength(LNowWrites, MAX_DRIVES);
  SetLength(LNowIdle, MAX_DRIVES);
  SetLength(LNowQuery, MAX_DRIVES);

  var LSame := FHasPrev and (Length(FPrevDiskRead) = MAX_DRIVES);

  for var I := 0 to MAX_DRIVES - 1 do
  begin
    var LPath := Format('\\.\PhysicalDrive%d', [I]);
    // 주의: 접근 권한 0 으로 연다 — 관리자가 아니어도 조회가 되게.
    var LHandle := CreateFile(PChar(LPath), 0, FILE_SHARE_READ or FILE_SHARE_WRITE,
      nil, OPEN_EXISTING, 0, 0);
    if LHandle = INVALID_HANDLE_VALUE then
    begin
      Continue;
    end;

    try
      FillChar(LPerf, SizeOf(LPerf), 0);
      LRet := 0;
      if not DeviceIoControl(LHandle, IOCTL_DISK_PERFORMANCE_, nil, 0,
        @LPerf, SizeOf(LPerf), LRet, nil) then
      begin
        Continue;   // 디스크 성능 카운터가 꺼져 있으면 여기로 온다 — 결함이 아니다.
      end;
    finally
      CloseHandle(LHandle);
    end;

    LNowRead[I] := LPerf.BytesRead;
    LNowWrite[I] := LPerf.BytesWritten;
    LNowReads[I] := LPerf.ReadCount;
    LNowWrites[I] := LPerf.WriteCount;
    LNowIdle[I] := LPerf.IdleTime;
    LNowQuery[I] := LPerf.QueryTime;

    var LItem := Default(TSCDiskLoad);
    LItem.Index := I;
    LItem.QueueDepth := LPerf.QueueDepth;

    if LSame and (FPrevDiskQuery[I] <> 0) then
    begin
      { 주의: 줄어든 카운터(같은 번호에 다른 디스크를 꽂음·DWORD 카운터 감김)는 다시 기준을 잡는다(0) — 부호 없는 뺄셈이
        감겨 초당 1.8e19 가 나왔다. }
      LItem.ReadBytesPerSec := PerSec(DeltaOrZero(LNowRead[I], FPrevDiskRead[I]), AElapsedMs);
      LItem.WriteBytesPerSec := PerSec(DeltaOrZero(LNowWrite[I], FPrevDiskWrite[I]), AElapsedMs);
      LItem.ReadsPerSec := PerSec(DeltaOrZero(LNowReads[I], FPrevDiskReads[I]), AElapsedMs);
      LItem.WritesPerSec := PerSec(DeltaOrZero(LNowWrites[I], FPrevDiskWrites[I]), AElapsedMs);

      // 바쁨 = 1 - (유휴시간 / 흐른시간). 둘 다 100ns 단위다.
      var LSpan := LNowQuery[I] - FPrevDiskQuery[I];
      var LIdle := LNowIdle[I] - FPrevDiskIdle[I];
      if LSpan > 0 then
      begin
        LItem.BusyPercent := ClampPercent((1 - (LIdle / LSpan)) * 100);
      end;
    end;

    AList := AList + [LItem];
  end;

  FPrevDiskRead := LNowRead;
  FPrevDiskWrite := LNowWrite;
  FPrevDiskReads := LNowReads;
  FPrevDiskWrites := LNowWrites;
  FPrevDiskIdle := LNowIdle;
  FPrevDiskQuery := LNowQuery;
end;

function TSCPerfMonitor.Sample: TSCPerfSample;
begin
  Result := Default(TSCPerfSample);
  Result.Timestamp := Now;

  var LTick := GetTickCount64;
  var LElapsed: Double := 0;
  if FHasPrev then
  begin
    LElapsed := LTick - FPrevTick;
  end;

  Result.ElapsedMs := LElapsed;
  Result.IsBaseline := not FHasPrev;

  ReadCpu(LElapsed, Result.Cpu);
  ReadMemory(Result.Memory, Result.System);

  { 주의: 건너뛴 영역은 이전 값을 비운다 — 남겨 두면 다시 켰을 때 꺼져 있던 동안 쌓인 바이트를 한 주기로 나눠 터무니없는
    순간값이 나왔다. 비우면 다음 표본이 새 기준이 된다. }
  if FIncludeNet then
  begin
    ReadNet(LElapsed, Result.Net);
  end
  else
  begin
    FPrevNetIn := nil;
    FPrevNetOut := nil;
  end;

  if FIncludeDisks then
  begin
    ReadDisks(LElapsed, Result.Disks);
  end
  else
  begin
    FPrevDiskRead := nil;
    FPrevDiskWrite := nil;
    FPrevDiskReads := nil;
    FPrevDiskWrites := nil;
    FPrevDiskIdle := nil;
    FPrevDiskQuery := nil;
  end;

  FPrevTick := LTick;
  FHasPrev := True;
end;
{$ENDREGION}

end.
