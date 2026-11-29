/// <summary>
///   값 하나에 묶이는 DB 연동 컨트롤 — 단추·노브·증감·볼륨·인증코드·단축키·태그·구간·진행 표시.
/// </summary>
/// <remarks>
///   <c>SCDbCtrls</c> 의 컨트롤들과 같은 계약이다: <c>DataSource</c>·<c>DataField</c> 로 데이터셋에 잇거나
///   <c>BindTo</c> 로 다른 소스(JSON·XML)에 잇는다. 사용자가 값을 바꾸면 레코드를 편집 상태로 올리고,
///   레코드가 저장될 때 필드에 쓴다.
///   주의: 편집 상태로 올리지 못하면(읽기 전용 데이터셋·필드) 화면 값을 필드 값으로 <b>되돌린다</b> —
///   화면만 바뀌고 저장되지 않는 값을 남기지 않는다.
/// </remarks>
unit SCDbValueCtrls;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Data.DB,
  SCButtons,
  SCKnob,
  SCStepper,
  SCVolumeControl,
  SCOtpInput,
  SCKeyCaptureEdit,
  SCRangeControls,
  SCWaveProgressBar,
  SCTagEdit,
  SCRangeSlider,
  SCDataBinding,
  SCDbFieldLink;
{$ENDREGION}

type
  /// <summary>토글 단추. <c>Checked</c> 를 불리언 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbToggleButton = class(TSCToggleButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>세그먼트 단추. 고른 칸의 번호(<c>SelectedIndex</c>)를 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 첫 칸을 보인다(이 단추는 고르지 않은 상태가 없다).</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbSegmentedButton = class(TSCSegmentedButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>노브. <c>Position</c> 을 숫자 필드와 양방향으로 잇는다. 값은 <c>Min</c>~<c>Max</c> 로 가둔다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbKnob = class(TSCKnob)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>증감 단추. <c>Value</c> 를 숫자 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbStepper = class(TSCStepper)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>볼륨 조절. <c>Volume</c>(0~100)을 숫자 필드와 양방향으로 잇는다. 음소거 여부는 잇지 않는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbVolumeControl = class(TSCVolumeControl)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>인증코드 입력. <c>Text</c> 를 문자열 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbOtpInput = class(TSCOtpInput)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>단축키 입력. <c>Shortcut</c> 글자(예: 'Ctrl+Shift+K')를 문자열 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbKeyCaptureEdit = class(TSCKeyCaptureEdit)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>값이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>진행 막대. 숫자 필드의 값을 <c>Position</c> 으로 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbProgressBar = class(TSCProgressBar)
  strict private
    FLink: TSCDbFieldLink;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>보여 줄 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
  end;

  /// <summary>물결 진행 표시. 숫자 필드의 값을 <c>Position</c> 으로 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbWaveProgressBar = class(TSCWaveProgressBar)
  strict private
    FLink: TSCDbFieldLink;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>보여 줄 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
  end;

  /// <summary>
  ///   태그 입력. 태그 목록을 구분자로 이어 붙여 문자열 필드 하나와 양방향으로 잇는다.
  /// </summary>
  /// <remarks>주의: 태그 글자에 구분자가 들어 있으면 읽을 때 둘로 갈린다 — 태그에 쓰지 않는 글자를 구분자로 고른다.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbTagEdit = class(TSCTagEdit)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    FDelimiter: Char;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDelimiter(AValue: Char);
    procedure UpdateData(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>데이터셋이 아닌 소스(JSON·XML 등)에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>필드에 쓸 때 태그 사이에 넣는 글자. 기본 쉼표.</summary>
    property Delimiter: Char read FDelimiter write SetDelimiter default ',';
    /// <summary>태그가 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnTagsChanged: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>
  ///   구간 슬라이더. 하한(<c>LowValue</c>)과 상한(<c>HighValue</c>)을 숫자 필드 둘과 양방향으로 잇는다.
  /// </summary>
  /// <remarks>두 필드는 같은 데이터 소스에 있어야 한다. 한쪽 필드만 정해도 된다 — 그쪽만 잇는다.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbRangeSlider = class(TSCRangeSlider)
  strict private
    FLowLink: TSCDbFieldLink;
    FHighLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataSource: TDataSource;
    function  GetHighDataField: string;
    function  GetLowDataField: string;
    procedure InternalOnChange(ASender: TObject);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetHighDataField(const AValue: string);
    procedure SetLowDataField(const AValue: string);
    procedure UpdateHigh(ASender: TObject);
    procedure UpdateLow(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;
  published
    /// <summary>이을 데이터 소스(두 필드 공통).</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>하한을 담는 필드 이름.</summary>
    property LowDataField: string read GetLowDataField write SetLowDataField;
    /// <summary>상한을 담는 필드 이름.</summary>
    property HighDataField: string read GetHighDataField write SetHighDataField;
    /// <summary>구간이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

implementation

{$REGION 'TSCDbToggleButton'}

constructor TSCDbToggleButton.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbToggleButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Checked := FLink.Binding.GetAsBoolean;
    end
    else
    begin
      Checked := False;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbToggleButton.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbToggleButton.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetAsBoolean(Checked);
end;

procedure TSCDbToggleButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbToggleButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbToggleButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbToggleButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbToggleButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbToggleButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbToggleButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbSegmentedButton'}

constructor TSCDbSegmentedButton.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbSegmentedButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      SelectedIndex := Integer(FLink.Binding.GetAsInteger);
    end
    else
    begin
      SelectedIndex := 0;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbSegmentedButton.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbSegmentedButton.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetAsInteger(SelectedIndex);
end;

procedure TSCDbSegmentedButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbSegmentedButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbSegmentedButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbSegmentedButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbSegmentedButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbSegmentedButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbSegmentedButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbKnob'}

constructor TSCDbKnob.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbKnob.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Position := Round(FLink.Binding.GetAsFloat);
    end
    else
    begin
      Position := Min;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbKnob.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbKnob.UpdateData(ASender: TObject);
begin
  if FLink.Binding.FieldInfo.DataType = dtInteger then
  begin
    FLink.Binding.SetAsInteger(Position);
  end
  else
  begin
    FLink.Binding.SetAsFloat(Position);
  end;
end;

procedure TSCDbKnob.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbKnob.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbKnob.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbKnob.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbKnob.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbKnob.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbKnob.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbStepper'}

constructor TSCDbStepper.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbStepper.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Value := FLink.Binding.GetAsFloat;
    end
    else
    begin
      Value := Min;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbStepper.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbStepper.UpdateData(ASender: TObject);
begin
  if FLink.Binding.FieldInfo.DataType = dtInteger then
  begin
    FLink.Binding.SetAsInteger(Round(Value));
  end
  else
  begin
    FLink.Binding.SetAsFloat(Value);
  end;
end;

procedure TSCDbStepper.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbStepper.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbStepper.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbStepper.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbStepper.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbStepper.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbStepper.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbVolumeControl'}

constructor TSCDbVolumeControl.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbVolumeControl.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Volume := Round(FLink.Binding.GetAsFloat);
    end
    else
    begin
      Volume := 0;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbVolumeControl.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbVolumeControl.UpdateData(ASender: TObject);
begin
  if FLink.Binding.FieldInfo.DataType = dtInteger then
  begin
    FLink.Binding.SetAsInteger(Volume);
  end
  else
  begin
    FLink.Binding.SetAsFloat(Volume);
  end;
end;

procedure TSCDbVolumeControl.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbVolumeControl.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbVolumeControl.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbVolumeControl.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbVolumeControl.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbVolumeControl.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbVolumeControl.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbOtpInput'}

constructor TSCDbOtpInput.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbOtpInput.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Text := FLink.Binding.GetText;
    end
    else
    begin
      Text := '';
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbOtpInput.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbOtpInput.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Text);
end;

procedure TSCDbOtpInput.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbOtpInput.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbOtpInput.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbOtpInput.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbOtpInput.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbOtpInput.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbOtpInput.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbKeyCaptureEdit'}

constructor TSCDbKeyCaptureEdit.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbKeyCaptureEdit.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Shortcut := FLink.Binding.GetText;
    end
    else
    begin
      Shortcut := '';
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbKeyCaptureEdit.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbKeyCaptureEdit.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Shortcut);
end;

procedure TSCDbKeyCaptureEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbKeyCaptureEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbKeyCaptureEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbKeyCaptureEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbKeyCaptureEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbKeyCaptureEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbKeyCaptureEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbProgressBar'}

constructor TSCDbProgressBar.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbProgressBar.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Position := Round(FLink.Binding.GetAsFloat);
  end
  else
  begin
    Position := Min;
  end;
end;

procedure TSCDbProgressBar.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbProgressBar.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbProgressBar.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbProgressBar.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbProgressBar.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbProgressBar.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbProgressBar.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbWaveProgressBar'}

constructor TSCDbWaveProgressBar.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbWaveProgressBar.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Position := Round(FLink.Binding.GetAsFloat);
  end
  else
  begin
    Position := Min;
  end;
end;

procedure TSCDbWaveProgressBar.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbWaveProgressBar.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbWaveProgressBar.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbWaveProgressBar.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbWaveProgressBar.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbWaveProgressBar.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbWaveProgressBar.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbTagEdit'}

constructor TSCDbTagEdit.Create(AOwner: TComponent);
begin
  inherited;

  FDelimiter := ',';
  inherited OnTagsChanged := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbTagEdit.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  FUpdatingFromField := True;
  try
    var LTags := TStringList.Create;
    try
      if FLink.Binding.IsBound and not FLink.Binding.IsNull then
      begin
        for var LPart in FLink.Binding.GetText.Split([FDelimiter]) do
        begin
          var LTag := LPart.Trim;
          if LTag <> '' then
          begin
            LTags.Add(LTag);
          end;
        end;
      end;

      Tags := LTags;
    finally
      LTags.Free;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbTagEdit.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    { 주의: 데이터셋은 편집 상태로 들어가면서 「레코드가 바뀌었다」고 알린다. 그 통지를 그대로 받으면
      사용자가 방금 바꾼 값이 필드의 옛 값으로 덮인다(첫 조작이 사라진다). 들어가는 동안은 받지 않는다. }
    var LEditing: Boolean;
    FEnteringEdit := True;
    try
      LEditing := FLink.Binding.BeginEdit;
    finally
      FEnteringEdit := False;
    end;

    if LEditing then
    begin
      FLink.Binding.MarkModified;
    end
    else
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbTagEdit.SetDelimiter(AValue: Char);
begin
  if FDelimiter <> AValue then
  begin
    FDelimiter := AValue;
    DataChange(Self);
  end;
end;

procedure TSCDbTagEdit.UpdateData(ASender: TObject);
begin
  if Tags.Count = 0 then
  begin
    FLink.Binding.Clear;
    Exit;
  end;

  FLink.Binding.SetText(string.Join(FDelimiter, Tags.ToStringArray));
end;

procedure TSCDbTagEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbTagEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbTagEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbTagEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbTagEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbTagEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbTagEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbRangeSlider'}

constructor TSCDbRangeSlider.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLowLink.Setup(Self, DataChange, UpdateLow);
  FHighLink.Setup(Self, DataChange, UpdateHigh);
end;

procedure TSCDbRangeSlider.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  FUpdatingFromField := True;
  try
    var LLow := Min;
    var LHigh := Max;

    if FLowLink.Binding.IsBound and not FLowLink.Binding.IsNull then
    begin
      LLow := Round(FLowLink.Binding.GetAsFloat);
    end;

    if FHighLink.Binding.IsBound and not FHighLink.Binding.IsNull then
    begin
      LHigh := Round(FHighLink.Binding.GetAsFloat);
    end;

    { 주의: 하한은 상한을, 상한은 하한을 넘지 못한다(조상의 설정자가 가둔다). 새 구간이 지금 구간과
      겹치지 않으면 넣는 순서에 따라 한쪽이 잘린다 — 넓히는 쪽부터 넣는다. }
    if LHigh >= HighValue then
    begin
      HighValue := LHigh;
      LowValue := LLow;
    end
    else
    begin
      LowValue := LLow;
      HighValue := LHigh;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbRangeSlider.GetDataSource: TDataSource;
begin
  Result := FLowLink.DataSource;
end;

function TSCDbRangeSlider.GetHighDataField: string;
begin
  Result := FHighLink.DataField;
end;

function TSCDbRangeSlider.GetLowDataField: string;
begin
  Result := FLowLink.DataField;
end;

procedure TSCDbRangeSlider.InternalOnChange(ASender: TObject);
begin
  if not FUpdatingFromField then
  begin
    var LEditing := True;
    FEnteringEdit := True;
    try

    if FLowLink.Binding.IsBound then
    begin
      LEditing := FLowLink.Binding.BeginEdit;
      if LEditing then
      begin
        FLowLink.Binding.MarkModified;
      end;
    end;

    if LEditing and FHighLink.Binding.IsBound then
    begin
      LEditing := FHighLink.Binding.BeginEdit;
      if LEditing then
      begin
        FHighLink.Binding.MarkModified;
      end;
    end;
    finally
      FEnteringEdit := False;
    end;

    if not LEditing then
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

procedure TSCDbRangeSlider.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLowLink.Notify(AComponent, AOperation);
  FHighLink.Notify(AComponent, AOperation);
end;

procedure TSCDbRangeSlider.SetDataSource(AValue: TDataSource);
begin
  FLowLink.DataSource := AValue;
  FHighLink.DataSource := AValue;
end;

procedure TSCDbRangeSlider.SetHighDataField(const AValue: string);
begin
  FHighLink.DataField := AValue;
end;

procedure TSCDbRangeSlider.SetLowDataField(const AValue: string);
begin
  FLowLink.DataField := AValue;
end;

procedure TSCDbRangeSlider.UpdateHigh(ASender: TObject);
begin
  if FHighLink.Binding.FieldInfo.DataType = dtInteger then
  begin
    FHighLink.Binding.SetAsInteger(HighValue);
  end
  else
  begin
    FHighLink.Binding.SetAsFloat(HighValue);
  end;
end;

procedure TSCDbRangeSlider.UpdateLow(ASender: TObject);
begin
  if FLowLink.Binding.FieldInfo.DataType = dtInteger then
  begin
    FLowLink.Binding.SetAsInteger(LowValue);
  end
  else
  begin
    FLowLink.Binding.SetAsFloat(LowValue);
  end;
end;

{$ENDREGION}

end.
