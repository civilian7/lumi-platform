{******************************************************************************}
{                                                                              }
{       Delphi network library                                                          }
{                                                                              }
{       관측성 — W3C Trace Context (traceparent 파싱/생성/전파)                 }
{                                                                              }
{******************************************************************************}
unit Net.Trace;

{
  W3C Trace Context(https://www.w3.org/TR/trace-context/)의 traceparent 헤더 처리.
    traceparent = <version=00>-<trace-id:32hex>-<parent-id:16hex>-<flags:2hex>

  전파 모델: 서버는 수신 traceparent 의 trace-id 를 유지한 채 새 span-id 를 만들어
  하위 span 을 생성(FromIncoming). 수신 헤더가 없거나 유효하지 않으면 새 루트(NewRoot).
  span export(OTLP)는 범위 밖 — 컨텍스트 전파/상관에 집중.
}

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>W3C trace context(한 span). 다운스트림 호출 시 Traceparent 를 헤더로 전파.</summary>
  TTraceContext = record
    TraceId: string;    // 32 hex(소문자)
    ParentId: string;   // 16 hex — 상위(수신) span. 루트면 ''
    SpanId: string;     // 16 hex — 이 span
    Sampled: Boolean;
    /// <summary>traceparent 문자열 생성("00-trace-span-flags").</summary>
    function Traceparent: string;
    /// <summary>유효한 컨텍스트인지(trace/span 길이·hex).</summary>
    function IsValid: Boolean;
    /// <summary>새 루트 컨텍스트(신규 trace-id + span-id).</summary>
    class function NewRoot(const ASampled: Boolean = True): TTraceContext; static;
    /// <summary>traceparent 헤더 파싱(실패 시 IsValid=False).</summary>
    class function Parse(const AHeader: string): TTraceContext; static;
    /// <summary>수신 헤더로부터 하위 span 생성. 유효하면 trace-id 유지+새 span, 아니면 새 루트.</summary>
    class function FromIncoming(const AHeader: string): TTraceContext; static;
  end;

/// <summary>ALen 바이트 난수의 소문자 hex(예: 16→32자리). trace/span id 생성용.</summary>
function NewHexId(const AByteLen: Integer): string;

implementation

{$REGION 'helpers'}
function BytesToHex(const ABytes: TBytes): string;
const
  HEX: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  SetLength(Result, Length(ABytes) * 2);
  for I := 0 to High(ABytes) do
  begin
    Result[I * 2 + 1] := HEX[ABytes[I] shr 4];
    Result[I * 2 + 2] := HEX[ABytes[I] and $0F];
  end;
end;

function NewHexId(const AByteLen: Integer): string;
var
  LBytes: TBytes;
  LGuid: TGUID;
  LOff, LCopy: Integer;
begin
  SetLength(LBytes, AByteLen);
  LOff := 0;
  // GUID(16B 난수)를 이어붙여 원하는 바이트 수를 채운다
  while (LOff < AByteLen) do
  begin
    LGuid := TGUID.NewGuid;
    LCopy := AByteLen - LOff;
    if (LCopy > SizeOf(LGuid)) then LCopy := SizeOf(LGuid);
    Move(LGuid, LBytes[LOff], LCopy);
    Inc(LOff, LCopy);
  end;
  Result := BytesToHex(LBytes);
end;

function IsHex(const AStr: string; const ALen: Integer): Boolean;
var
  C: Char;
begin
  if (Length(AStr) <> ALen) then Exit(False);
  for C in AStr do
    if not (CharInSet(C, ['0'..'9', 'a'..'f', 'A'..'F'])) then Exit(False);
  Result := True;
end;

function IsAllZero(const AStr: string): Boolean;
var
  C: Char;
begin
  for C in AStr do
    if (C <> '0') then Exit(False);
  Result := True;
end;
{$ENDREGION}

{$REGION 'TTraceContext'}
function TTraceContext.Traceparent: string;
begin
  if Sampled then
    Result := '00-' + TraceId + '-' + SpanId + '-01'
  else
    Result := '00-' + TraceId + '-' + SpanId + '-00';
end;

function TTraceContext.IsValid: Boolean;
begin
  Result := IsHex(TraceId, 32) and not IsAllZero(TraceId)
    and IsHex(SpanId, 16) and not IsAllZero(SpanId);
end;

class function TTraceContext.NewRoot(const ASampled: Boolean): TTraceContext;
begin
  Result.TraceId := NewHexId(16);   // 16B → 32 hex
  Result.ParentId := '';
  Result.SpanId := NewHexId(8);     // 8B → 16 hex
  Result.Sampled := ASampled;
end;

class function TTraceContext.Parse(const AHeader: string): TTraceContext;
var
  LParts: TArray<string>;
  LFlags: Integer;
begin
  Result := Default(TTraceContext);
  if (AHeader = '') then Exit;

  LParts := AHeader.Split(['-']);
  if (Length(LParts) < 4) then Exit;
  if (LParts[0] <> '00') then Exit;            // version 00 만 지원
  if not IsHex(LParts[1], 32) or IsAllZero(LParts[1]) then Exit;
  if not IsHex(LParts[2], 16) or IsAllZero(LParts[2]) then Exit;
  if not IsHex(LParts[3], 2) then Exit;

  Result.TraceId := LParts[1].ToLower;
  // 수신 traceparent 의 span-id 만 보존. ParentId 는 의미상 미정(우리는 root 가 아니지만
  // 수신단에서는 alias 없음). FromIncoming 이 LIn.SpanId 를 새 컨텍스트의 ParentId 로
  // 사용. Parse 결과만 직접 보는 호출자가 ParentId 와 SpanId 가 같은 값으로 채워진
  // 것으로 오해하던 버그 차단.
  Result.ParentId := '';
  Result.SpanId := LParts[2].ToLower;
  LFlags := StrToIntDef('$' + LParts[3], 0);
  Result.Sampled := (LFlags and $01) <> 0;
end;

class function TTraceContext.FromIncoming(const AHeader: string): TTraceContext;
var
  LIn: TTraceContext;
begin
  LIn := Parse(AHeader);
  if LIn.IsValid then
  begin
    // 하위 span: trace-id 유지, 상위=수신 span, 새 span-id 발급
    Result.TraceId := LIn.TraceId;
    Result.ParentId := LIn.SpanId;
    Result.SpanId := NewHexId(8);
    Result.Sampled := LIn.Sampled;
  end
  else
    Result := NewRoot(True);
end;
{$ENDREGION}

end.
