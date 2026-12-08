/// <summary>
///   SC 프레임 베이스 클래스. VCL TWinFrame 기반 — IDE 디자이너로 시각 설계 가능하며,
///   테마/언어에 자동 연동됩니다.
/// </summary>
/// <remarks>
///   File > New > Other 의 "SC Frame" 위저드가 이 클래스를 상속하는 프레임을 생성합니다.
///   프레임에 올린 SC 컨트롤은 전역 테마를 자동 추종하고, 프레임 자체 배경/폰트도
///   테마 변경 시 갱신됩니다.
/// </remarks>
unit Vcl.Frame;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.Async,
  Vcl.UiThread,
  Vcl.WinControls,
  Vcl.WinForms,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Themes;
{$ENDREGION}

type
  /// <summary>
  ///   모든 SC 프레임의 베이스 클래스. TWinFrame 기반(.dfm 쌍을 가지는 디자인 가능 모듈).
  /// </summary>
  TFrame = class(TWinFrame, ILanguage, IThemeObserver)
  private
    FUiCalls: TUiCalls;
    procedure ApplyFrameTheme;
  protected
    procedure CreateParams(var AParams: TCreateParams); override;
    /// <summary>언어 변경 시 호출. 서브클래스에서 텍스트 갱신.</summary>
    procedure ApplyLanguage; virtual;
    /// <summary>IThemeObserver — 테마 변경 시 호출.</summary>
    procedure ThemeChanged; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    { UI work from any thread, tied to this frame's life (Vcl.UiThread): a value wanted back from the UI -
      RunOnUiAndWait, else RunOnUi; long work - RunInBackground (its AWork may use the frame: freed, it waits for it) }
    procedure RunOnUi(const AProc: TProc);
    function RunOnUiAndWait<T>(const AFunc: TFunc<T>; const ADefault: T): T;
    procedure RunInBackground(const AWork: TProc<ICancellationToken>; const ADone: TProc = nil;
      const AError: TProc<Exception> = nil);

    /// <summary>현재 테마를 프레임에 적용합니다.</summary>
    procedure ApplyTheme; virtual;
  end;

  /// <summary>TFrame 또는 그 하위 클래스를 참조하는 클래스 참조 타입입니다.</summary>
  TFrameClass = class of TFrame;

implementation

{$REGION 'uses'}
uses
  System.Lang;
{$ENDREGION}

{$REGION 'TFrame'}
constructor TFrame.Create(AOwner: TComponent);
begin
  inherited;
  FUiCalls := TUiCalls.Create(ClassName);
  Font.Name := SLang('system.font');
  Font.Size := 9;
  ApplyFrameTheme;
  RegisterThemeObserver(Self);
end;

destructor TFrame.Destroy;
begin
  if Assigned(FUiCalls) then
    FUiCalls.Shutdown;
  UnregisterThemeObserver(Self);
  FreeAndNil(FUiCalls);
  inherited;
end;

procedure TFrame.RunOnUi(const AProc: TProc);
begin
  FUiCalls.RunOnUi(AProc);
end;

function TFrame.RunOnUiAndWait<T>(const AFunc: TFunc<T>; const ADefault: T): T;
begin
  Result := FUiCalls.RunOnUiAndWait<T>(AFunc, ADefault);
end;

procedure TFrame.RunInBackground(const AWork: TProc<ICancellationToken>; const ADone: TProc;
  const AError: TProc<Exception>);
begin
  FUiCalls.RunInBackground(AWork, ADone, AError);
end;

procedure TFrame.ApplyFrameTheme;
begin
  Color := Theme('bg');
  Font.Color := Theme('text');
end;

procedure TFrame.ApplyLanguage;
begin
  { 서브클래스에서 오버라이드 }
end;

procedure TFrame.ApplyTheme;
begin
  ApplyFrameTheme;
end;

procedure TFrame.CreateParams(var AParams: TCreateParams);
begin
  inherited;
  { Tab 키로 자식 컨트롤 순회 가능하도록 }
  AParams.ExStyle := AParams.ExStyle or WS_EX_CONTROLPARENT;
end;

procedure TFrame.ThemeChanged;
begin
  ApplyFrameTheme;
  Invalidate;
end;
{$ENDREGION}

end.
