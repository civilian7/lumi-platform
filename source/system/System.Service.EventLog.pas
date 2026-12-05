/// <summary>
///   Windows 이벤트 로그(응용 프로그램 로그)에 서비스 생애 사건 넷 —
///   시작 완료 · 정지 · 시작 실패 · 처리되지 않은 예외 — 을 남기는 얇은 래퍼.
/// </summary>
/// <remarks>
///   주의: <c>TEventLog</c> 의 모든 public 메서드는 예외를 <b>절대</b> 밖으로
///   내보내지 않는다. 이 클래스를 부르는 자리는 서비스 시작·정지 경로다 —
///   「알리기」에 실패했다고 서비스 자체가 죽으면 본말이 뒤집힌다. 실패는
///   삼키되, 가능하면 <c>System.Log</c> 로 대신 남긴다(생성자·<c>Write</c> 모두).
///   <para>주의: <c>RegisterEventSource</c> 는 레지스트리에 소스가 등록돼 있지
///   않아도 <b>성공</b>한다 — 그때는 이벤트 뷰어가 항목에 「메시지를 찾을 수
///   없습니다」를 덧붙일 뿐이다. 그래서 이 유닛은 등록 여부를 확인하지
///   않는다 — 레지스트리 등록은 <c>System.Service.Install</c> 의 <c>--install</c>
///   몫이다.</para>
/// </remarks>
unit System.Service.EventLog;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Winapi.Windows;
{$ENDREGION}

const
  // 주의: 서비스 생애 사건 ID — 우리가 정한 값이다(Windows 가 강제하지 않는다).
  //   한자리에 모아 둔다 — 흩어지면 이벤트 뷰어에서 ID 만 보고 무엇인지
  //   되짚어야 한다. Task 3 부터는 TServiceLifecycleEvent → (심각도, ID) 매핑의
  //   내부 값으로만 쓰인다 — 바깥에는 열거형 하나만 노출한다(아래 참조).
  //     1 = 시작 완료
  //     2 = 정지
  //     3 = 시작 실패
  //     4 = 처리되지 않은 예외
  SC_SVC_EVENTID_START      = 1;
  SC_SVC_EVENTID_STOP       = 2;
  SC_SVC_EVENTID_STARTFAIL  = 3;
  SC_SVC_EVENTID_EXCEPTION  = 4;

type
  /// <summary>이벤트 뷰어에 남길 서비스 생애 사건. 심각도와 이벤트 ID 가 이 값 하나로 정해진다.</summary>
  /// <remarks>
  ///   주의: <c>TEventLog.Write</c> 는 처음에 심각도(<c>TSCEventLogKind</c>)와 ID(<c>DWORD</c>)를
  ///   따로 받았다 — <c>Write(elkInfo, SC_SVC_EVENTID_EXCEPTION, …)</c> 처럼 심각도와 ID 가
  ///   어긋난 짝도 컴파일이 그대로 통과했다. <c>TService</c>(Task 3)의 부르는 자리 넷이
  ///   전부 <b>컴파일 타임에 고정된 짝</b>만 쓰고(런타임에 짝을 고르는 자리가 없다), 이
  ///   열거형 하나로 합쳐 어긋난 짝 자체가 나올 수 없게 했다.
  /// </remarks>
  TServiceLifecycleEvent = (
    /// <summary>시작 완료 — Info, ID 1.</summary>
    sleStart,
    /// <summary>정지 — Info, ID 2.</summary>
    sleStop,
    /// <summary>시작 실패 — Error, ID 3.</summary>
    sleStartFail,
    /// <summary>처리되지 않은 예외 — Error, ID 4.</summary>
    sleException
  );

  /// <summary>
  ///   <c>RegisterEventSource</c>/<c>ReportEvent</c>/<c>DeregisterEventSource</c> 를
  ///   감싼 얇은 래퍼. 인스턴스 하나가 소스 핸들 하나를 들고 있는다.
  /// </summary>
  TEventLog = class
  private
    FHandle: THandle;
    FSource: string;
  public
    /// <summary>이벤트 소스를 엽니다.</summary>
    /// <param name="ASource">소스 이름(보통 서비스 이름). 이벤트 뷰어의 「원본」 열에 그대로 나갑니다.</param>
    /// <remarks>
    ///   주의: 실패해도 예외를 던지지 않습니다 — <c>FHandle</c> 이 0 으로 남고,
    ///   이후 <c>Write</c> 호출은 조용히 아무 일도 하지 않습니다. 등록 자체가
    ///   실패했다는 사실만 <c>System.Log</c> 에 경고로 남깁니다(가능하면).
    /// </remarks>
    constructor Create(const ASource: string);

    /// <summary>소스 핸들을 닫습니다.</summary>
    /// <remarks>주의: 소멸자에서도 예외를 내보내지 않습니다.</remarks>
    destructor Destroy; override;

    /// <summary>이벤트 뷰어에 한 줄 남깁니다.</summary>
    /// <param name="AEvent">사건 종류. 심각도와 이벤트 ID 가 이 값 하나로 정해집니다.</param>
    /// <param name="AText">남길 본문 한 줄.</param>
    /// <remarks>
    ///   주의: <b>여기서 예외가 새면 안 된다.</b> 부르는 자리가 시작·정지 경로라,
    ///   알리기에 실패하는 것 때문에 서비스가 죽으면 본말이 뒤집힌다. 소스를
    ///   열지 못한 채면(<c>FHandle = 0</c>) 곧바로 돌아간다 — 이벤트 로그는
    ///   파일 로그(<c>System.Log</c>)를 <b>대체하지 않으므로</b>, 통로 하나가
    ///   죽어도 사건 자체의 기록은 사라지지 않는다.
    /// </remarks>
    procedure Write(AEvent: TServiceLifecycleEvent; const AText: string);
  end;

implementation

{$REGION 'uses'}
uses
  System.Log;
{$ENDREGION}

{$REGION 'TEventLog'}
constructor TEventLog.Create(const ASource: string);
begin
  inherited Create;

  FSource := ASource;

  try
    FHandle := Winapi.Windows.RegisterEventSource(nil, PChar(FSource));

    if FHandle = 0 then
    begin
      try
        TSCLog.Instance.Warn(Format('이벤트 로그 소스 등록 실패: %s (오류=%d)',
          [FSource, Winapi.Windows.GetLastError]), 'Service.EventLog');
      except
        // 주의: 로깅 그 자체가 던질 수 있다 — System.Log 의 구독자 디스패치(System.Log.pas)는
        //   try..finally 뿐 except 가 없어, 구독자(예: System.LogSink)가 예외를 내면
        //   Warn/Error 밖으로 그대로 샌다. 여기서는 이미 「알리기」에 실패한 뒤다 —
        //   그 알림의 알림까지 실패해도 상태는 달라지지 않으니, 삼키는 것이 맞다.
      end;
    end;
  except
    on E: Exception do
    begin
      // 주의: 생성자에서도 예외를 내보내지 않는다 — 알림 통로 하나 때문에
      //   서비스 기동 전체가 막히면 본말이 뒤집힌다.
      FHandle := 0;

      try
        TSCLog.Instance.Error(Format('이벤트 로그 소스 등록 중 예외: %s (%s: %s)',
          [FSource, E.ClassName, E.Message]), 'Service.EventLog');
      except
        // 위와 같은 이유로 삼킨다.
      end;
    end;
  end;
end;

destructor TEventLog.Destroy;
begin
  if FHandle <> 0 then
  begin
    try
      Winapi.Windows.DeregisterEventSource(FHandle);
    except
      // 정리 실패를 밖으로 던지지 않는다 — 소멸자가 예외를 내보내면 상위
      // 해제 연쇄(finally 체인)가 그 자리에서 끊긴다.
    end;
  end;

  inherited Destroy;
end;

procedure TEventLog.Write(AEvent: TServiceLifecycleEvent; const AText: string);
begin
  if FHandle = 0 then
  begin
    Exit;
  end;

  try
    var LType: Word;
    var LEventID: DWORD;

    // 주의: 심각도와 ID 는 여기 「한 곳」에서만 짝짓는다 — 부르는 쪽은 AEvent 하나만
    //   고르므로, 이 case 문 밖에서는 어긋난 짝이 애초에 만들어질 수 없다.
    case AEvent of
      sleStart:
      begin
        LType := EVENTLOG_INFORMATION_TYPE;
        LEventID := SC_SVC_EVENTID_START;
      end;

      sleStop:
      begin
        LType := EVENTLOG_INFORMATION_TYPE;
        LEventID := SC_SVC_EVENTID_STOP;
      end;

      sleStartFail:
      begin
        LType := EVENTLOG_ERROR_TYPE;
        LEventID := SC_SVC_EVENTID_STARTFAIL;
      end;

      sleException:
      begin
        LType := EVENTLOG_ERROR_TYPE;
        LEventID := SC_SVC_EVENTID_EXCEPTION;
      end;
    else
      begin
        LType := EVENTLOG_INFORMATION_TYPE;
        LEventID := 0;
      end;
    end;

    // 주의: ReportEvent 의 lpStrings 는 「PChar 배열의 포인터」다 — PChar 하나가 아니다.
    //   AText 는 이 프로시저가 끝날 때까지 살아 있으므로 그 내부 버퍼를 그대로 가리켜도 안전하다.
    var LStrings: array[0..0] of PChar;
    LStrings[0] := PChar(AText);

    if not Winapi.Windows.ReportEvent(FHandle, LType, 0, LEventID, nil, 1, 0, @LStrings, nil) then
    begin
      try
        TSCLog.Instance.Warn(Format('이벤트 로그 기록 실패: 소스=%s ID=%d (오류=%d)',
          [FSource, LEventID, Winapi.Windows.GetLastError]), 'Service.EventLog');
      except
        // 주의: Create 의 같은 자리와 같은 이유 — System.Log 구독자 디스패치에 except 가 없어
        //   Warn 이 그대로 던질 수 있다. 이미 실패를 알리는 중이니 그 알림이 다시
        //   실패해도 바뀌는 것이 없다 — 삼키는 것이 이 클래스의 계약이다.
      end;
    end;
  except
    on E: Exception do
    begin
      // 이벤트 로그 기록 실패를 삼킨다 — 여기가 예외를 내보내면 시작·정지 경로가 끊긴다.
      try
        TSCLog.Instance.Error(Format('이벤트 로그 기록 중 예외: 소스=%s 사건=%d (%s: %s)',
          [FSource, Ord(AEvent), E.ClassName, E.Message]), 'Service.EventLog');
      except
        // 위와 같은 이유로 삼킨다.
      end;
    end;
  end;
end;
{$ENDREGION}

end.
