/// <summary>
///   링크 통신을 지원하는 데이터모듈 베이스. 생성 시 TSCLinkManager 에 자동 등록되고,
///   AddCommand 로 명령 핸들러를 등록해 다른 폼/데이터모듈의 요청을 처리합니다.
/// </summary>
unit SCDataModule;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  SCLink;
{$ENDREGION}

type
  /// <summary>
  ///   ISCLinkable 을 구현하는 데이터모듈. LinkName 은 클래스명에서 'T' 접두어를 뺀 값입니다
  ///   (예: TdmOrder -> dmOrder). 다른 곳에서 TSCLinkManager.Send('dmOrder', ...) 로 호출.
  /// </summary>
  TSCDataModule = class(TDataModule, ISCLinkable)
  strict private
    FDispatcher: TSCLinkDispatcher;
    FGroupName: string;

    function  GetGroupName: string;
    procedure SetGroupName(const AValue: string);
  protected
    /// <summary>ISCLinkable.GetLinkName. 기본은 클래스명 - 'T'. 필요 시 오버라이드.</summary>
    function  GetLinkName: string; virtual;
    /// <summary>수신한 링크를 등록된 명령 핸들러로 분배합니다. 오버라이드 시 inherited 호출.</summary>
    procedure LinkExecute(const ALink: ISCLink); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    /// <summary>명령 핸들러를 등록합니다.</summary>
    procedure AddCommand(const ACommand: string; const AProc: TSCLinkProc);

    /// <summary>대상 식별 이름.</summary>
    property LinkName: string read GetLinkName;
  published
    /// <summary>브로드캐스트 그룹 이름.</summary>
    property GroupName: string read GetGroupName write SetGroupName;
  end;

  /// <summary>TSCDataModule 또는 그 하위 클래스를 참조하는 형식입니다.</summary>
  TSCDataModuleClass = class of TSCDataModule;

implementation

{$REGION 'TSCDataModule'}

constructor TSCDataModule.Create(AOwner: TComponent);
begin
  inherited;

  FDispatcher := TSCLinkDispatcher.Create;
  FGroupName := '';

  if not (csDesigning in ComponentState) then
    TSCLinkManager.Register(Self);
end;

destructor TSCDataModule.Destroy;
begin
  if not (csDesigning in ComponentState) then
    TSCLinkManager.Unregister(Self);

  FDispatcher.Free;

  inherited;
end;

procedure TSCDataModule.AddCommand(const ACommand: string; const AProc: TSCLinkProc);
begin
  FDispatcher.Add(ACommand, AProc);
end;

procedure TSCDataModule.LinkExecute(const ALink: ISCLink);
begin
  FDispatcher.Execute(ALink);
end;

function TSCDataModule.GetGroupName: string;
begin
  Result := FGroupName;
end;

function TSCDataModule.GetLinkName: string;
begin
  Result := ClassName.Substring(1);
end;

procedure TSCDataModule.SetGroupName(const AValue: string);
begin
  FGroupName := AValue;
end;

{$ENDREGION}

end.
