unit Vcl.SlideFx;

// sc_slidefx.dll 래퍼 — recorder slide_effects.c 재사용 전환 효과.
// 모든 효과는 32-bit BGRA(top-down, stride=w*4) 버퍼에 in-place 동작. progress 0..100.

interface

{ delayed 는 Windows 전용 지시어라 W1002(Symbol 'DELAYED' is specific to a platform)가
  선언마다 뜬다. 이 유닛은 <b>Windows 전용 DLL 바인딩</b> 자체이므로 경고에 뜻이 없다 —
  유닛 범위로만 끈다(전역 억제 아님). }
{$WARN SYMBOL_PLATFORM OFF}


{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

const
  SC_SLIDEFX_DLL = 'sc_slidefx.dll';

/// <summary>전환 효과 개수(현재 30).</summary>
function sc_slidefx_count: Integer; stdcall; external SC_SLIDEFX_DLL name 'sc_slidefx_count' delayed;

/// <summary>index 번째 효과의 스크립트명(ANSI). 범위 밖이면 빈 문자열.</summary>
function sc_slidefx_name(AIndex: Integer): PAnsiChar; stdcall; external SC_SLIDEFX_DLL name 'sc_slidefx_name' delayed;

/// <summary>효과 적용. ADisplay 에 old 가 들어있고 결과를 in-place 로 쓴다. 0=성공.</summary>
function sc_slidefx_apply(AEffect, AProgress: Integer; ADisplay: PByte; AImage: PByte; AW, AH, AStride: Integer): Integer; stdcall; external SC_SLIDEFX_DLL name 'sc_slidefx_apply' delayed;

/// <summary>모든 효과 스크립트명을 순서대로 반환(UI 드롭다운용). DLL 미탑재면 빈 배열.</summary>
function SlideFxNames: TArray<string>;

implementation

uses
  System.DllLoader;

function SlideFxNames: TArray<string>;
begin
  Result := [];

  { 주의: 지연 가져오기라 DLL 이 없으면 첫 호출이 예외다 — 문서대로 빈 배열로 답한다(효과 목록을 만드는 화면이
    DLL 없이 배포된 앱에서 죽었다). }
  var LCount: Integer;
  try
    LCount := sc_slidefx_count;
  except
    on E: Exception do
    begin
      Exit;
    end;
  end;

  SetLength(Result, LCount);
  for var I := 0 to LCount - 1 do
  begin
    Result[I] := string(AnsiString(sc_slidefx_name(I)));
  end;
end;

initialization
  // 이 모듈(BPL)의 지연 임포트도 DLL 폴백을 받게 한다 — 훅 자리는 모듈마다 따로다(System.DllLoader.InstallFallbackAt).
  TSCDllLoader.InstallFallbackAt(pfnDliFailureHook);

finalization
  TSCDllLoader.UninstallFallbackAt(pfnDliFailureHook);

end.
