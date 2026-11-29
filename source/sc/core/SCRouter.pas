/// <summary>
///   범용 명령 라우터. TDictionary 기반 문자열 키 → 핸들러 매핑.
/// </summary>
unit SCRouter;

interface

{$REGION 'uses'}
uses
  System.Generics.Collections,
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>
  ///   범용 명령 라우터
  /// </summary>
  /// <typeparam name="T">핸들러 타입 (reference to procedure/function)</typeparam>
  TSCRouter<T> = class
  private
    FRoutes: TDictionary<string, T>;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>
    ///   명령 핸들러를 등록합니다.
    /// </summary>
    /// <param name="ACommand">
    ///   명령 이름
    /// </param>
    /// <param name="AHandler">
    ///   핸들러
    /// </param>
    procedure Add(const ACommand: string; const AHandler: T);
    /// <summary>
    ///   등록된 명령 수
    /// </summary>
    function Count: Integer;
    /// <summary>
    ///   명령 핸들러를 조회합니다.
    /// </summary>
    /// <param name="ACommand">
    ///   명령 이름
    /// </param>
    /// <param name="AHandler">
    ///   조회된 핸들러 (출력)
    /// </param>
    /// <returns>
    ///   핸들러 존재 여부
    /// </returns>
    function TryGet(const ACommand: string; out AHandler: T): Boolean;
  end;

implementation

{$REGION 'TSCRouter<T>'}
constructor TSCRouter<T>.Create;
begin
  inherited Create;

  FRoutes := TDictionary<string, T>.Create;
end;

destructor TSCRouter<T>.Destroy;
begin
  FRoutes.Clear;
  FRoutes.Free;

  inherited;
end;

procedure TSCRouter<T>.Add(const ACommand: string; const AHandler: T);
begin
  { AddOrSetValue — 서브클래스가 같은 명령을 재등록(override)할 수 있도록 허용.
    TDictionary.Add 는 중복 키 시 예외 → 이후 Add 호출 전체가 건너뛰어지는 버그 방지. }
  FRoutes.AddOrSetValue(ACommand, AHandler);
end;

function TSCRouter<T>.Count: Integer;
begin
  Result := FRoutes.Count;
end;

function TSCRouter<T>.TryGet(const ACommand: string; out AHandler: T): Boolean;
begin
  Result := FRoutes.TryGetValue(ACommand, AHandler);
end;
{$ENDREGION}

end.
