/// <summary>
///   키맵 시스템 — 단축키 프리셋(IDE 스타일 등)을 등록·조회하는 <b>기전만</b> 제공합니다.
/// </summary>
/// <remarks>
///   <para>주의: <b>내장 프리셋은 없다.</b> 레지스트리는 비어 있는 채로 시작하고, 어떤 명령에
///   어떤 키를 매길지는 <b>앱이 정한다</b>. 특정 앱의 프리셋을 <c>initialization</c> 에서
///   등록하면 FBControls 를 링크하는 <b>모든 앱</b>이 쓰지도 않는 남의 키맵을 물려받는다.</para>
///
///   <para>앱은 이렇게 등록한다:</para>
///   <code>
///   Keymaps.Define('default', '내 앱 (기본)', [
///     TSCKeymapBinding.Make('file.save', 'Ctrl+S'),
///     TSCKeymapBinding.Make('file.open', 'Ctrl+O')
///   ]);
///   </code>
///
///   <para>등록한 프리셋은 <c>TSCCommandManager.ApplyKeymap(이름)</c> 으로 적용한다.
///   주의: 프리셋이 하나도 없으면 <c>ApplyKeymap</c> 은 <b>아무 일도 하지 않는다</b>(예외 없음) —
///   명령이 <c>Commands.Add</c> 에서 받은 단축키를 그대로 유지한다.</para>
/// </remarks>
unit SCKeymap;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Generics.Collections;
{$ENDREGION}

type
  /// <summary>
  ///   키맵 항목: 명령 이름 → 단축키
  /// </summary>
  TSCKeymapEntry = record
    Command: string;
    Shortcut: string;
  end;

  /// <summary>
  ///   키맵 정의용 바인딩 한 쌍. 배열 리터럴로 프리셋을 한 번에 기술할 때 씁니다.
  /// </summary>
  TSCKeymapBinding = record
    Command: string;
    Shortcut: string;
    /// <summary>바인딩 하나를 만든다.</summary>
    /// <param name="ACommand">명령 이름(예: <c>file.save</c>).</param>
    /// <param name="AShortcut">단축키 문자열. 빈 문자열이면 미할당.</param>
    class function Make(const ACommand, AShortcut: string): TSCKeymapBinding; static;
  end;

  /// <summary>
  ///   키맵 프리셋
  /// </summary>
  TSCKeymap = class
  private
    FDisplayName: string;
    FEntries: TList<TSCKeymapEntry>;
    FName: string;
  public
    constructor Create(const AName, ADisplayName: string);
    destructor Destroy; override;

    /// <summary>명령과 단축키 쌍을 키맵 끝에 추가한다.</summary>
    /// <param name="AShortcut">단축키 문자열. 빈 문자열이면 미할당.</param>
    procedure Add(const ACommand, AShortcut: string);
    /// <summary>바인딩 배열을 한 번에 추가합니다.</summary>
    /// <param name="ABindings">명령·단축키 쌍의 배열.</param>
    procedure AddRange(const ABindings: array of TSCKeymapBinding);
    /// <summary>중복 명령을 포함해 키맵에 추가된 바인딩 수를 반환한다.</summary>
    function  Count: Integer;
    /// <summary>추가 순서에서 0부터 센 위치의 명령과 단축키 쌍을 반환한다.</summary>
    function  Entry(AIndex: Integer): TSCKeymapEntry;
    /// <summary>명령 이름의 대소문자를 무시하고 단축키를 찾는다.</summary>
    /// <returns>일치하는 바인딩이 없거나 단축키가 미할당이면 빈 문자열.</returns>
    /// <remarks>주의: 같은 명령을 여러 번 추가하면 첫 번째 바인딩의 단축키만 반환한다.</remarks>
    function  GetShortcut(const ACommand: string): string;

    /// <summary>설정 화면에 표시할 프리셋 이름이다.</summary>
    property DisplayName: string read FDisplayName;
    /// <summary>레지스트리에서 프리셋을 찾을 때 사용하는 식별자이다.</summary>
    property Name: string read FName;
  end;

  /// <summary>
  ///   키맵 레지스트리. 프리셋 등록 및 조회.
  /// </summary>
  TSCKeymapRegistry = class
  private
    FKeymaps: TObjectList<TSCKeymap>;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>등록된 프리셋을 모두 지웁니다.</summary>
    /// <remarks>키맵 세트를 통째로 갈아끼울 때 쓴다(설정에서 다시 읽어 들이는 경우 등).</remarks>
    procedure Clear;
    /// <summary>
    ///   프리셋을 만들어 등록하고 돌려줍니다(생성 + AddRange + Register 를 한 번에).
    /// </summary>
    /// <param name="AName">프리셋 식별자(예: <c>vscode</c>).</param>
    /// <param name="ADisplayName">설정 화면에 보일 이름.</param>
    /// <param name="ABindings">명령·단축키 쌍의 배열.</param>
    /// <returns>등록된 프리셋. 소유권은 레지스트리에 있다.</returns>
    function Define(const AName, ADisplayName: string;
      const ABindings: array of TSCKeymapBinding): TSCKeymap;
    /// <summary>프리셋 식별자의 대소문자를 무시하고 등록된 키맵을 찾는다.</summary>
    /// <returns>일치하는 프리셋. 없으면 <c>nil</c>.</returns>
    /// <remarks>주의: 같은 식별자로 여러 프리셋을 등록하면 먼저 등록한 프리셋을 반환한다.</remarks>
    function Find(const AName: string): TSCKeymap;
    /// <summary>레지스트리에 등록된 키맵 프리셋 수를 반환한다.</summary>
    function GetCount: Integer;
    /// <summary>등록 순서에서 0부터 센 위치의 키맵 프리셋을 반환한다.</summary>
    function GetKeymap(AIndex: Integer): TSCKeymap;
    /// <summary>키맵 프리셋을 레지스트리 끝에 추가하고 소유권을 넘겨받는다.</summary>
    procedure Register(AKeymap: TSCKeymap);
  end;

/// <summary>
///   전역 키맵 레지스트리
/// </summary>
function Keymaps: TSCKeymapRegistry;

implementation

var
  GRegistry: TSCKeymapRegistry;

{$REGION 'Standalone'}
function Keymaps: TSCKeymapRegistry;
begin
  Result := GRegistry;
end;

class function TSCKeymapBinding.Make(const ACommand, AShortcut: string): TSCKeymapBinding;
begin
  Result.Command := ACommand;
  Result.Shortcut := AShortcut;
end;
{$ENDREGION}

{$REGION 'TSCKeymap'}
constructor TSCKeymap.Create(const AName, ADisplayName: string);
begin
  inherited Create;
  FName := AName;
  FDisplayName := ADisplayName;
  FEntries := TList<TSCKeymapEntry>.Create;
end;

destructor TSCKeymap.Destroy;
begin
  FEntries.Free;

  inherited;
end;

procedure TSCKeymap.Add(const ACommand, AShortcut: string);
begin
  var LE: TSCKeymapEntry;
  LE.Command := ACommand;
  LE.Shortcut := AShortcut;
  FEntries.Add(LE);
end;

procedure TSCKeymap.AddRange(const ABindings: array of TSCKeymapBinding);
begin
  for var I := Low(ABindings) to High(ABindings) do
  begin
    Add(ABindings[I].Command, ABindings[I].Shortcut);
  end;
end;

function TSCKeymap.Count: Integer;
begin
  Result := FEntries.Count;
end;

function TSCKeymap.Entry(AIndex: Integer): TSCKeymapEntry;
begin
  Result := FEntries[AIndex];
end;

function TSCKeymap.GetShortcut(const ACommand: string): string;
begin
  Result := '';
  for var I := 0 to FEntries.Count - 1 do
  begin
    if SameText(FEntries[I].Command, ACommand) then
      Exit(FEntries[I].Shortcut);
  end;
end;
{$ENDREGION}

{$REGION 'TSCKeymapRegistry'}
constructor TSCKeymapRegistry.Create;
begin
  inherited;
  FKeymaps := TObjectList<TSCKeymap>.Create(True);
end;

destructor TSCKeymapRegistry.Destroy;
begin
  FKeymaps.Free;

  inherited;
end;

procedure TSCKeymapRegistry.Clear;
begin
  FKeymaps.Clear;   { TObjectList — 소유 인스턴스도 함께 해제된다. }
end;

function TSCKeymapRegistry.Define(const AName, ADisplayName: string;
  const ABindings: array of TSCKeymapBinding): TSCKeymap;
begin
  Result := TSCKeymap.Create(AName, ADisplayName);
  Result.AddRange(ABindings);
  Register(Result);
end;

function TSCKeymapRegistry.Find(const AName: string): TSCKeymap;
begin
  Result := nil;
  for var I := 0 to FKeymaps.Count - 1 do
  begin
    if SameText(FKeymaps[I].Name, AName) then
      Exit(FKeymaps[I]);
  end;
end;

function TSCKeymapRegistry.GetCount: Integer;
begin
  Result := FKeymaps.Count;
end;

function TSCKeymapRegistry.GetKeymap(AIndex: Integer): TSCKeymap;
begin
  Result := FKeymaps[AIndex];
end;

procedure TSCKeymapRegistry.Register(AKeymap: TSCKeymap);
begin
  FKeymaps.Add(AKeymap);
end;
{$ENDREGION}

initialization
  { 주의: 내장 프리셋을 등록하지 않는다 — 레지스트리는 <b>비어 있는 채로</b> 시작한다.
    여기서 등록하면 FBControls 를 링크하는 <b>모든 앱</b>이 남의 키맵을 물려받는다. }
  GRegistry := TSCKeymapRegistry.Create;

finalization
  GRegistry.Free;

end.
