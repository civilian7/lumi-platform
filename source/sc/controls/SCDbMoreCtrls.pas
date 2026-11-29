/// <summary>
///   DB 연동 컨트롤 — 증감·스크롤바, 글꼴·선·무늬 콤보, 색 팔레트, 체크·라디오 묶음, 드롭다운 단추, 좌우 목록,
///   검색 상자, 폴더 고르기, 이름/값 표와 표시 전용(게이지·바코드·흐르는 글자).
/// </summary>
/// <remarks>
///   <c>SCDbCtrls</c>·<c>SCDbValueCtrls</c> 와 같은 계약이다: <c>DataSource</c>·<c>DataField</c> 로 데이터셋에 잇거나
///   <c>BindTo</c> 로 다른 소스(JSON·XML)에 잇는다. 사용자가 값을 바꾸면 레코드를 편집 상태로 올리고,
///   레코드가 저장될 때 필드에 쓴다.
///   주의: 편집 상태로 올리지 못하면(읽기 전용 데이터셋·필드) 화면 값을 필드 값으로 <b>되돌린다</b> —
///   화면만 바뀌고 저장되지 않는 값을 남기지 않는다.
/// </remarks>
unit SCDbMoreCtrls;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Data.DB,
  SCUpDown,
  SCRangeControls,
  SCFontTypes,
  SCFontComboBox,
  SCLineCombos,
  SCBrushComboBox,
  SCColorButton,
  SCFontStyleGroup,
  SCCheckControls,
  SCCheckGroup,
  SCDropDownButton,
  SCListBox,
  SCDualListBox,
  SCSearchBox,
  SCShellTreeComboBox,
  SCTreeView,
  SCValueListEditor,
  SCGauge,
  SCBarcode,
  SCScrollText,
  SCDataBinding,
  SCDbFieldLink;
{$ENDREGION}

type
  /// <summary>증감 단추. <c>Position</c> 을 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 <c>Min</c> 을 보인다.</summary>
  /// <remarks>
  ///   주의: 편집으로 치는 것은 <b>단추·키로 한 조작</b>뿐이다. 코드가 <c>Position</c> 에 넣은 값은 필드에 쓰지 않는다
  ///   (조상이 그 경로에서는 <c>OnClick</c> 을 내지 않는다).
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbUpDown = class(TSCUpDown)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnClick: TSCUpDownClickEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalClick(ASender: TObject; AButton: TSCUpDownButton);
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
    /// <summary>단추나 키로 값을 올리고 내렸을 때 발생한다.</summary>
    property OnClick: TSCUpDownClickEvent read FUserOnClick write FUserOnClick;
  end;

  /// <summary>스크롤바. <c>Position</c> 을 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 <c>Min</c> 을 보인다.</summary>
  /// <remarks>
  ///   주의: 조상은 코드가 <c>Position</c> 에 넣은 값에도 <c>OnChange</c> 를 낸다 — 그래서 코드로 옮긴 위치도
  ///   편집으로 쳐서 필드에 쓴다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbScrollBar = class(TSCScrollBar)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalOnChange(ASender: TObject);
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
    /// <summary>위치가 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>글꼴 콤보. 글꼴 이름(<c>SelectedFont</c>)을 문자열 필드와 양방향으로 잇는다. 필드가 NULL 이면 칸을 비운다.</summary>
  /// <remarks>
  ///   주의: 필드에 쓰는 것은 <b>확정한 값</b>뿐이다(목록에서 고르기·Enter·포커스 이동). 치는 도중의 글자는 쓰지 않는다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbFontComboBox = class(TSCFontComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnFontChange: TSCFontNameEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalFontChange(ASender: TObject; const AName: string);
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
    /// <summary>사용자가 글꼴을 확정했을 때 발생한다.</summary>
    property OnFontChange: TSCFontNameEvent read FUserOnFontChange write FUserOnFontChange;
  end;

  /// <summary>글꼴 크기 콤보. 크기(<c>SelectedSize</c>)를 실수 필드와 양방향으로 잇는다. 필드가 NULL 이면 칸을 비운다.</summary>
  /// <remarks>
  ///   주의: 필드에 쓰는 것은 <b>확정한 값</b>뿐이다(목록에서 고르기·Enter·포커스 이동). 숫자로 읽히지 않는 글자는
  ///   조상이 확정으로 치지 않으므로 필드에 가지 않는다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbFontSizeComboBox = class(TSCFontSizeComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnSizeChange: TSCFontSizeEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalSizeChange(ASender: TObject; ASize: Double);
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
    /// <summary>사용자가 크기를 확정했을 때 발생한다.</summary>
    property OnSizeChange: TSCFontSizeEvent read FUserOnSizeChange write FUserOnSizeChange;
  end;

  /// <summary>선모양 콤보. 고른 모양(<c>Kind</c>)의 서수를 정수 필드와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   주의: 필드가 NULL 이거나 목록에 없는 서수면 <b>고른 것이 없는 상태</b>(<c>ItemIndex = -1</c>)로 둔다 —
  ///   그대로 두면 앞 레코드의 모양이 이 레코드의 값처럼 보인다. 그 상태에서 <c>Kind</c> 는 <c>lskSolid</c> 를 돌려준다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbLineStyleComboBox = class(TSCLineStyleComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalOnChange(ASender: TObject);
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
    /// <summary>고른 값이 바뀌면 발생한다.</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>선굵기 콤보. 고른 굵기(<c>LineWidth</c>)를 실수 필드와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   주의: 목록에 없는 굵기는 <b>가장 가까운 항목</b>으로 보인다(조상의 규칙). 사용자가 고르기 전에는 필드 값을
  ///   건드리지 않으므로 보기만 해서는 값이 바뀌지 않는다.
  ///   주의: 필드가 NULL 이면 고른 것이 없는 상태(<c>ItemIndex = -1</c>)로 둔다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbLineWidthComboBox = class(TSCLineWidthComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalOnChange(ASender: TObject);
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
    /// <summary>고른 값이 바뀌면 발생한다.</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>채우기 무늬 콤보. 고른 무늬(<c>BrushStyle</c>)의 서수를 정수 필드와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   주의: 필드가 NULL 이거나 <c>TBrushStyle</c> 범위 밖이면 고른 것이 없는 상태(<c>ItemIndex = -1</c>)로 둔다.
  ///   그 상태에서 <c>BrushStyle</c> 은 <c>bsSolid</c> 를 돌려준다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbBrushComboBox = class(TSCBrushComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalOnChange(ASender: TObject);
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
    /// <summary>고른 값이 바뀌면 발생한다.</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>색 팔레트. 고른 색(<c>Selected</c>)을 <c>TColor</c> 값 그대로 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 <c>clNone</c>.</summary>
  /// <remarks>
  ///   사용자가 색을 고르면 <c>Selected</c> 를 그 색으로 옮긴 뒤 필드에 쓴다(조상은 고른 색을 알리기만 하고
  ///   <c>Selected</c> 는 호출측에 맡긴다). <c>OnPick</c> 은 그 뒤에 그대로 발생한다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbColorPalette = class(TSCColorPalette)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
  protected
    /// <summary>고른 색을 <c>Selected</c> 와 필드에 옮긴 뒤 조상의 통지를 낸다.</summary>
    /// <param name="AColor">사용자가 고른 색.</param>
    procedure DoPick(AColor: TColor); override;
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
  end;

  /// <summary>글꼴 스타일 단추 묶음. 켜진 속성(<c>Features</c>)을 비트마스크로 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 모두 끈다.</summary>
  /// <remarks>비트 번호는 <c>Ord(TSCFontFeature)</c> 다 — 굵게 1, 기울임 2, 밑줄 4, 취소선 8, 위 첨자 16, 아래 첨자 32.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbFontStyleGroup = class(TSCFontStyleGroup)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnFeatureToggle: TSCFontFeatureEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalFeatureToggle(ASender: TObject; AFeature: TSCFontFeature; AOn: Boolean);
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
    /// <summary>사용자가 속성 단추를 켜고 껐을 때 발생한다.</summary>
    property OnFeatureToggle: TSCFontFeatureEvent read FUserOnFeatureToggle write FUserOnFeatureToggle;
  end;

  /// <summary>라디오 단추 하나. 필드 글자가 <c>ValueChecked</c> 와 같으면 켜지고, 누르면 <c>ValueChecked</c> 를 필드에 쓴다.</summary>
  /// <remarks>
  ///   한 필드의 선택지마다 단추를 하나씩 두고 같은 <c>DataField</c>·<c>GroupIndex</c> 에 서로 다른
  ///   <c>ValueChecked</c> 를 준다. 필드가 NULL 이거나 어느 값과도 맞지 않으면 모두 꺼진다.
  ///   주의: 누르면 레코드를 편집 상태로 올리고 <b>그 자리에서</b> 필드에 쓴다(저장은 레코드를 저장할 때).
  ///   다른 컨트롤처럼 저장 때까지 미루면, 같은 필드의 다른 단추가 편집 진입 통지에 옛 값으로 되켜지면서
  ///   방금 누른 단추를 끈다.
  ///   주의: 비교는 <b>대소문자를 가린다</b>.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbRadioButton = class(TSCRadioButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnClick: TNotifyEvent;
    FValueChecked: string;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalClick(ASender: TObject);
    procedure RevertGroup;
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
    /// <summary>이 단추가 뜻하는 필드 값. 필드 글자가 이것과 같으면 켜진다.</summary>
    property ValueChecked: string read FValueChecked write FValueChecked;
    /// <summary>눌러서 켰을 때 발생한다.</summary>
    property OnClick: TNotifyEvent read FUserOnClick write FUserOnClick;
  end;

  /// <summary>체크 묶음. 켜진 항목을 <b>항목 번호의 비트마스크</b>로 정수 필드와 양방향으로 잇는다. 필드가 NULL 이면 모두 끈다.</summary>
  /// <remarks>
  ///   항목 0 이 비트 1, 항목 1 이 비트 2 … 이다. 중간 상태(<c>scsGrayed</c>)는 꺼진 것으로 쓴다.
  ///   주의: 비트는 <b>항목의 자리</b>를 가리킨다. 항목을 끼워 넣거나 <c>Sorted</c> 로 순서가 바뀌면 저장된 값이
  ///   다른 항목을 가리킨다 — 새 항목은 끝에만 덧붙인다.
  ///   주의: 32비트 정수 필드에는 31개, 64비트 필드에는 63개까지 담긴다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbCheckGroup = class(TSCCheckGroup)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnItemCheck: TSCCheckGroupItemEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalItemCheck(ASender: TObject; AIndex: Integer);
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
    /// <summary>항목 하나의 체크 상태가 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnItemCheck: TSCCheckGroupItemEvent read FUserOnItemCheck write FUserOnItemCheck;
  end;

  /// <summary>체크 목록 드롭다운 단추. 체크한 항목의 캡션을 <c>Delimiter</c> 로 이어 문자열 필드와 양방향으로 잇는다. 필드가 NULL 이면 모두 끈다.</summary>
  /// <remarks>
  ///   주의: 필드에 적힌 이름 중 <c>Items</c> 에 <b>없는 것은 보이지 않고</b>, 사용자가 체크를 바꿔 저장하면
  ///   필드에서도 사라진다. 캡션에 <c>Delimiter</c> 글자가 들어 있으면 나뉘어 읽힌다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbDropDownCheckBoxButton = class(TSCDropDownCheckBoxButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FDelimiter: Char;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
  protected
    /// <summary>목록에서 체크가 바뀐 것을 필드에 옮긴 뒤 조상의 통지(<c>OnCheckChange</c>)를 낸다.</summary>
    /// <param name="AContent">열려 있는 드롭다운 내용.</param>
    procedure DoContentPreview(AContent: TSCDropDownContent); override;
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
    /// <summary>필드 안에서 이름을 가르는 글자(기본 쉼표).</summary>
    property Delimiter: Char read FDelimiter write FDelimiter default ',';
  end;

  /// <summary>좌우 목록. 오른쪽(고른) 목록의 문구를 <c>Delimiter</c> 로 이어 문자열 필드와 양방향으로 잇는다. 필드가 NULL 이면 고른 것이 없다.</summary>
  /// <remarks>
  ///   고를 수 있는 항목 전체는 미리 넣어 둔다(<c>AddAvailable</c>). 레코드가 바뀌면 필드에 적힌 순서대로 오른쪽에
  ///   옮겨 놓고 나머지는 왼쪽에 둔다.
  ///   주의: 필드에 적힌 이름 중 <b>어느 목록에도 없는 것은 보이지 않고</b>, 사용자가 항목을 옮겨 저장하면 필드에서도
  ///   사라진다. 문구에 <c>Delimiter</c> 글자가 들어 있으면 나뉘어 읽힌다.
  ///   주의: 잠긴 항목(<c>Locked</c>)도 필드 값을 따라 옮겨진다 — 잠금은 사용자 조작만 막는다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbDualListBox = class(TSCDualListBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FDelimiter: Char;
    FUserOnMove: TSCDualMoveEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalMove(ASender: TObject; AToSelected: Boolean);
  protected
    /// <summary>데이터 소스에 이어져 있으면 고른 목록을 <c>.dfm</c> 에 쓰지 않는다 — 그것은 필드 값에서 온다.</summary>
    /// <returns>쓸 것이면 True.</returns>
    function  IsSelectedItemsStored: Boolean; override;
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
    /// <summary>필드 안에서 이름을 가르는 글자(기본 쉼표).</summary>
    property Delimiter: Char read FDelimiter write FDelimiter default ',';
    /// <summary>사용자가 항목을 옮길 때마다 발생한다.</summary>
    property OnMove: TSCDualMoveEvent read FUserOnMove write FUserOnMove;
  end;

  /// <summary>검색 상자. 글자를 문자열 필드와 양방향으로 잇는다. 필드가 NULL 이면 칸을 비운다.</summary>
  /// <remarks>
  ///   주의: 조상은 글자 변화를 <b>200ms 모아서</b> 알린다. 치자마자 그 안에 레코드를 저장하면 마지막 글자들은
  ///   아직 편집으로 잡히지 않아 필드에 가지 않는다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbSearchBox = class(TSCSearchBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
  protected
    /// <summary>사용자가 바꾼 글자를 필드에 옮긴 뒤 조상의 통지(<c>OnTextChanged</c>)를 낸다.</summary>
    /// <param name="AText">바뀐 검색어.</param>
    procedure DoTextChanged(const AText: string); override;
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
  end;

  /// <summary>폴더 고르기 칸. 고른 경로(<c>Path</c>)를 문자열 필드와 양방향으로 잇는다. 필드가 NULL 이면 칸을 비운다.</summary>
  /// <remarks>필드의 경로가 지금 이 컴퓨터에 없어도 글자 그대로 보인다 — 있는지는 드롭다운을 열 때만 본다.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbShellTreeComboBox = class(TSCShellTreeComboBox)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FUserOnChange: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalOnChange(ASender: TObject);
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
    /// <summary>사용자가 폴더를 골랐을 때 발생한다.</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>여러 칸 목록 드롭다운 단추. 고른 행의 <c>KeyColumn</c> 칸 글자를 문자열 필드와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   필드 값과 <c>KeyColumn</c> 칸이 같은 <b>첫 행</b>을 고른 것으로 보이고, 단추에는 그 행의 첫 칸을 적는다
  ///   (조상이 고를 때 하는 것과 같다).
  ///   주의: 필드가 NULL 이거나 맞는 행이 없으면 고른 것이 없는 상태(<c>SelectedRow = -1</c>)가 되고 단추 글자를 비운다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbListButton = class(TSCListButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FKeyColumn: Integer;
    FUserOnSelect: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalSelect(ASender: TObject);
    function  KeyOfRow(ARow: Integer; const AKey: string): Boolean;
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
    /// <summary>필드에 담을 값이 있는 칸 번호(0부터, 기본 0).</summary>
    property KeyColumn: Integer read FKeyColumn write FKeyColumn default 0;
    /// <summary>사용자가 행을 골라 확정했을 때 발생한다.</summary>
    property OnSelect: TNotifyEvent read FUserOnSelect write FUserOnSelect;
  end;

  /// <summary>트리 드롭다운 단추. 고른 노드의 <b>경로</b>(뿌리부터 노드 글자를 <c>PathDelimiter</c> 로 이은 것)를 문자열 필드와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   노드 글자만 담으면 가지가 달라도 이름이 같은 노드를 가르지 못해 경로를 담는다.
  ///   주의: 조상의 <c>SelectedNode</c> 는 드롭다운에서 고를 때만 바뀌고 밖에서 넣을 길이 없다. 그래서 이 클래스가
  ///   <c>SelectedNode</c> 를 <b>다시 선언</b>해 필드가 가리키는 노드를 돌려준다 — 변수를 조상 타입
  ///   (<c>TSCDropDownTreeViewButton</c>)으로 잡고 읽으면 마지막으로 <b>드롭다운에서 고른</b> 노드가 나온다.
  ///   주의: 필드가 NULL 이거나 경로에 맞는 노드가 없으면 <c>SelectedNode</c> 는 nil 이고 단추 글자를 비운다.
  ///   노드 글자에 <c>PathDelimiter</c> 가 들어 있으면 경로가 어긋난다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbDropDownTreeViewButton = class(TSCDropDownTreeViewButton)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FNodePath: string;
    FPathDelimiter: Char;
    FUserOnSelect: TNotifyEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    function  FindNode(const APath: string): TSCTreeNode;
    function  GetSelectedNode: TSCTreeNode;
    procedure InternalSelect(ASender: TObject);
    function  PathOf(ANode: TSCTreeNode): string;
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
    /// <summary>필드가 가리키는(또는 방금 고른) 노드. 없으면 nil.</summary>
    /// <remarks>주의: 경로로 매번 찾는다 — 노드를 지우거나 이름을 바꾼 뒤에도 사라진 노드를 가리키지 않는다.</remarks>
    property SelectedNode: TSCTreeNode read GetSelectedNode;
    /// <summary>고른 노드의 경로. 필드에 담기는 값 그대로다.</summary>
    property SelectedPath: string read FNodePath;
  published
    /// <summary>이을 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>경로에서 노드 글자를 가르는 글자(기본 <c>/</c>).</summary>
    property PathDelimiter: Char read FPathDelimiter write FPathDelimiter default '/';
    /// <summary>사용자가 노드를 골라 확정했을 때 발생한다.</summary>
    property OnSelect: TNotifyEvent read FUserOnSelect write FUserOnSelect;
  end;

  /// <summary>이름/값 표. 행들을 <c>이름=값</c> 줄로 적어 메모·문자열 필드 하나와 양방향으로 잇는다.</summary>
  /// <remarks>
  ///   <c>RowsFromField</c> 가 꺼져 있으면(기본) 행은 컨트롤에 정해 둔 그대로이고 값만 이름으로 찾아 채운다 —
  ///   필드에 없는 이름은 빈 값이 되고, 필드가 NULL 이면 모든 값이 빈다. 켜면 레코드마다 필드의 줄로 행을 다시 만든다.
  ///   주의: 꺼진 상태에서 필드에만 있는 이름은 <b>보이지 않고</b>, 사용자가 값을 고쳐 저장하면 필드에서도 사라진다.
  ///   주의: 값에 줄바꿈이 들어 있으면 다음 줄이 다른 행으로 읽힌다. 이름에는 <c>=</c> 를 쓸 수 없다.
  /// </remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbValueListEditor = class(TSCValueListEditor)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FEnteringEdit: Boolean;
    FRowsFromField: Boolean;
    FUserOnValueChanged: TSCValueListEditChangeEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure UpdateData(ASender: TObject);
    procedure UserChanged;
    procedure InternalValueChanged(ASender: TObject; AIndex: Integer; const AKey, AValue: string);
    procedure SetRowsFromField(AValue: Boolean);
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
    /// <summary>켜면 레코드마다 필드의 줄로 행을 다시 만든다. 끄면(기본) 정해 둔 행에 값만 채운다.</summary>
    /// <remarks>주의: 켜 두면 코드나 디자이너로 넣어 둔 행은 필드를 읽는 순간 지워진다.</remarks>
    property RowsFromField: Boolean read FRowsFromField write SetRowsFromField default False;
    /// <summary>사용자가 값을 고쳐 확정했을 때 발생한다.</summary>
    property OnValueChanged: TSCValueListEditChangeEvent read FUserOnValueChanged write FUserOnValueChanged;
  end;

  /// <summary>게이지. 숫자 필드의 값을 <c>Value</c> 로 <b>보여 주기만</b> 한다. 필드가 NULL 이면 <c>Minimum</c> 을 가리킨다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbGauge = class(TSCGauge)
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

  /// <summary>바코드. 필드 값을 <c>Data</c> 로 인코딩해 <b>보여 주기만</b> 한다. 필드가 NULL 이면 <c>Data</c> 를 비운다.</summary>
  /// <remarks>규격에 맞지 않는 값은 예외가 아니라 조상의 <c>ErrorText</c> 로 드러난다.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbBarcode = class(TSCBarcode)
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

  /// <summary>흐르는 글자판. 문자열·메모 필드의 내용을 <c>Lines</c> 로 <b>보여 주기만</b> 한다. 필드가 NULL 이면 비운다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbScrollText = class(TSCScrollText)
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

implementation

const
  { 비트마스크로 담을 수 있는 항목 수 — 부호 비트를 뺀 Int64. }
  C_MASK_BITS = 63;

{ 「이름=값」 한 줄을 가른다. 빈 줄이면 False. '=' 가 없으면 줄 전체가 이름이고 값은 비어 있다. }
function SplitKeyValue(const ALine: string; out AKey, AValue: string): Boolean;
begin
  AKey := '';
  AValue := '';

  if ALine.Trim = '' then
  begin
    Exit(False);
  end;

  var LPos := ALine.IndexOf('=');
  if LPos < 0 then
  begin
    AKey := ALine;
  end
  else
  begin
    AKey := ALine.Substring(0, LPos);
    AValue := ALine.Substring(LPos + 1);
  end;

  Result := True;
end;

{$REGION 'TSCDbUpDown'}

constructor TSCDbUpDown.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnClick := InternalClick;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbUpDown.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbUpDown.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Position := Integer(FLink.Binding.GetAsInteger);
    end
    else
    begin
      Position := Min;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbUpDown.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbUpDown.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbUpDown.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbUpDown.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbUpDown.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbUpDown.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbUpDown.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetAsInteger(Position);
end;

procedure TSCDbUpDown.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbUpDown.InternalClick(ASender: TObject; AButton: TSCUpDownButton);
begin
  { 끝값에서 더 누르면 값은 그대로인데 이벤트는 온다 — 바뀐 것이 없으면 레코드를 편집 상태로 올리지 않는다. }
  if FLink.Binding.IsNull or (FLink.Binding.GetAsInteger <> Position) then
  begin
    UserChanged;
  end;

  if Assigned(FUserOnClick) then
  begin
    FUserOnClick(Self, AButton);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbScrollBar'}

constructor TSCDbScrollBar.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbScrollBar.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbScrollBar.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Position := Integer(FLink.Binding.GetAsInteger);
    end
    else
    begin
      Position := Min;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbScrollBar.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbScrollBar.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbScrollBar.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbScrollBar.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbScrollBar.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbScrollBar.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbScrollBar.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetAsInteger(Position);
end;

procedure TSCDbScrollBar.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbScrollBar.InternalOnChange(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbFontComboBox'}

constructor TSCDbFontComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnFontChange := InternalFontChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbFontComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbFontComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      SelectedFont := FLink.Binding.GetText;
    end
    else
    begin
      SelectedFont := '';
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbFontComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbFontComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbFontComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbFontComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbFontComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbFontComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbFontComboBox.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(SelectedFont);
end;

procedure TSCDbFontComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbFontComboBox.InternalFontChange(ASender: TObject; const AName: string);
begin
  UserChanged;

  if Assigned(FUserOnFontChange) then
  begin
    FUserOnFontChange(Self, AName);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbFontSizeComboBox'}

constructor TSCDbFontSizeComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnSizeChange := InternalSizeChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbFontSizeComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbFontSizeComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      SelectedSize := FLink.Binding.GetAsFloat;
    end
    else
    begin
      { 주의: 0 을 먼저 넣는다. 조상은 「마지막으로 알린 크기」와 같은 값은 확정으로 알리지 않는데, 글자만 비우면
        그 기준이 앞 레코드의 크기로 남아 같은 크기를 고른 조작이 필드에 가지 않는다. }
      SelectedSize := 0;
      Text := '';
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbFontSizeComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbFontSizeComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbFontSizeComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbFontSizeComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbFontSizeComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbFontSizeComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbFontSizeComboBox.UpdateData(ASender: TObject);
begin
  if SelectedSize <= 0 then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsFloat(SelectedSize);
  end;
end;

procedure TSCDbFontSizeComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbFontSizeComboBox.InternalSizeChange(ASender: TObject; ASize: Double);
begin
  UserChanged;

  if Assigned(FUserOnSizeChange) then
  begin
    FUserOnSizeChange(Self, ASize);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbLineStyleComboBox'}

constructor TSCDbLineStyleComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbLineStyleComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbLineStyleComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LIndex := -1;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      var LValue := FLink.Binding.GetAsInteger;
      if (LValue >= Ord(Low(TSCLineStyleKind))) and (LValue <= Ord(High(TSCLineStyleKind))) then
      begin
        LIndex := Integer(LValue);
      end;
    end;

    ItemIndex := LIndex;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbLineStyleComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbLineStyleComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbLineStyleComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbLineStyleComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbLineStyleComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbLineStyleComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbLineStyleComboBox.UpdateData(ASender: TObject);
begin
  if ItemIndex < 0 then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsInteger(Ord(Kind));
  end;
end;

procedure TSCDbLineStyleComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbLineStyleComboBox.InternalOnChange(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbLineWidthComboBox'}

constructor TSCDbLineWidthComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbLineWidthComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbLineWidthComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      LineWidth := FLink.Binding.GetAsFloat;
    end
    else
    begin
      ItemIndex := -1;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbLineWidthComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbLineWidthComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbLineWidthComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbLineWidthComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbLineWidthComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbLineWidthComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbLineWidthComboBox.UpdateData(ASender: TObject);
begin
  if ItemIndex < 0 then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsFloat(LineWidth);
  end;
end;

procedure TSCDbLineWidthComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbLineWidthComboBox.InternalOnChange(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbBrushComboBox'}

constructor TSCDbBrushComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbBrushComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbBrushComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LKnown := False;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      var LValue := FLink.Binding.GetAsInteger;
      if (LValue >= Ord(Low(TBrushStyle))) and (LValue <= Ord(High(TBrushStyle))) then
      begin
        BrushStyle := TBrushStyle(LValue);
        LKnown := True;
      end;
    end;

    if not LKnown then
    begin
      ItemIndex := -1;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbBrushComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbBrushComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbBrushComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbBrushComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbBrushComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbBrushComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbBrushComboBox.UpdateData(ASender: TObject);
begin
  if ItemIndex < 0 then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsInteger(Ord(BrushStyle));
  end;
end;

procedure TSCDbBrushComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbBrushComboBox.InternalOnChange(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbColorPalette'}

constructor TSCDbColorPalette.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbColorPalette.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbColorPalette.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Selected := TColor(FLink.Binding.GetAsInteger);
    end
    else
    begin
      Selected := clNone;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbColorPalette.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbColorPalette.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbColorPalette.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbColorPalette.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbColorPalette.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbColorPalette.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbColorPalette.UpdateData(ASender: TObject);
begin
  if Selected = clNone then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsInteger(Selected);
  end;
end;

procedure TSCDbColorPalette.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbColorPalette.DoPick(AColor: TColor);
begin
  Selected := AColor;
  UserChanged;

  inherited DoPick(AColor);
end;

{$ENDREGION}

{$REGION 'TSCDbFontStyleGroup'}

constructor TSCDbFontStyleGroup.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnFeatureToggle := InternalFeatureToggle;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbFontStyleGroup.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbFontStyleGroup.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LFeatures: TSCFontFeatures := [];
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      var LMask := FLink.Binding.GetAsInteger;
      for var LFeature := Low(TSCFontFeature) to High(TSCFontFeature) do
      begin
        if (LMask and (Int64(1) shl Ord(LFeature))) <> 0 then
        begin
          Include(LFeatures, LFeature);
        end;
      end;
    end;

    Features := LFeatures;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbFontStyleGroup.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbFontStyleGroup.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbFontStyleGroup.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbFontStyleGroup.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbFontStyleGroup.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbFontStyleGroup.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbFontStyleGroup.UpdateData(ASender: TObject);
begin
  var LMask: Int64 := 0;
  var LFeatures := Features;
  for var LFeature := Low(TSCFontFeature) to High(TSCFontFeature) do
  begin
    if LFeature in LFeatures then
    begin
      LMask := LMask or (Int64(1) shl Ord(LFeature));
    end;
  end;

  FLink.Binding.SetAsInteger(LMask);
end;

procedure TSCDbFontStyleGroup.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbFontStyleGroup.InternalFeatureToggle(ASender: TObject; AFeature: TSCFontFeature; AOn: Boolean);
begin
  UserChanged;

  if Assigned(FUserOnFeatureToggle) then
  begin
    FUserOnFeatureToggle(Self, AFeature, AOn);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbRadioButton'}

constructor TSCDbRadioButton.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnClick := InternalClick;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbRadioButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbRadioButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    Checked := FLink.Binding.IsBound and not FLink.Binding.IsNull and (FLink.Binding.GetText = FValueChecked);
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbRadioButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbRadioButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbRadioButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbRadioButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbRadioButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbRadioButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbRadioButton.UpdateData(ASender: TObject);
begin
  // 꺼진 단추는 쓸 값이 없다 — 같은 필드의 켜진 단추가 쓴다.
  if Checked then
  begin
    FLink.Binding.SetText(FValueChecked);
  end;
end;

procedure TSCDbRadioButton.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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
    { 주의: 여기서 바로 쓴다. 편집 상태로 들어가는 통지에 같은 필드의 다른 단추가 옛 값으로 되켜지면서 이 단추를
      껐을 수 있다 — 필드가 바뀌면 묶음의 단추가 모두 새 값으로 다시 맞춰진다. }
    FLink.Binding.SetText(FValueChecked);
    Checked := True;
  end
  else
  begin
    // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
    RevertGroup;
  end;
end;

procedure TSCDbRadioButton.InternalClick(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnClick) then
  begin
    FUserOnClick(Self);
  end;
end;

procedure TSCDbRadioButton.RevertGroup;
begin
  DataChange(Self);

  if Parent = nil then
  begin
    Exit;
  end;

  { 주의: 이 단추를 켜는 순간 조상이 같은 묶음의 다른 단추를 껐다. 이 단추만 되돌리면 묶음 전체가 꺼진 채
    남으므로 묶음의 단추들도 제 필드 값으로 되돌린다. }
  for var I := 0 to Parent.ControlCount - 1 do
  begin
    var LControl := Parent.Controls[I];
    if (LControl <> Self) and (LControl is TSCDbRadioButton) and (TSCDbRadioButton(LControl).GroupIndex = GroupIndex) then
    begin
      TSCDbRadioButton(LControl).DataChange(LControl);
    end;
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbCheckGroup'}

constructor TSCDbCheckGroup.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnItemCheck := InternalItemCheck;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbCheckGroup.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbCheckGroup.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LMask: Int64 := 0;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      LMask := FLink.Binding.GetAsInteger;
    end;

    for var I := 0 to ItemList.Count - 1 do
    begin
      Checked[I] := (I < C_MASK_BITS) and ((LMask and (Int64(1) shl I)) <> 0);
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbCheckGroup.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbCheckGroup.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbCheckGroup.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbCheckGroup.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbCheckGroup.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbCheckGroup.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbCheckGroup.UpdateData(ASender: TObject);
begin
  var LMask: Int64 := 0;
  for var I := 0 to ItemList.Count - 1 do
  begin
    if (I < C_MASK_BITS) and Checked[I] then
    begin
      LMask := LMask or (Int64(1) shl I);
    end;
  end;

  FLink.Binding.SetAsInteger(LMask);
end;

procedure TSCDbCheckGroup.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbCheckGroup.InternalItemCheck(ASender: TObject; AIndex: Integer);
begin
  UserChanged;

  if Assigned(FUserOnItemCheck) then
  begin
    FUserOnItemCheck(Self, AIndex);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbDropDownCheckBoxButton'}

constructor TSCDbDropDownCheckBoxButton.Create(AOwner: TComponent);
begin
  inherited;

  FDelimiter := ',';

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbDropDownCheckBoxButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbDropDownCheckBoxButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LNames: TArray<string> := nil;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      LNames := FLink.Binding.GetText.Split([FDelimiter]);
    end;

    for var I := 0 to Items.Count - 1 do
    begin
      var LChecked := False;
      for var LName in LNames do
      begin
        if LName.Trim = Items[I].Caption then
        begin
          LChecked := True;
          Break;
        end;
      end;

      Items[I].Checked := LChecked;
    end;

    Invalidate;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbDropDownCheckBoxButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbDropDownCheckBoxButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbDropDownCheckBoxButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbDropDownCheckBoxButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbDropDownCheckBoxButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbDropDownCheckBoxButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbDropDownCheckBoxButton.UpdateData(ASender: TObject);
begin
  var LText := string.Join(FDelimiter, CheckedCaptions);
  if LText = '' then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetText(LText);
  end;
end;

procedure TSCDbDropDownCheckBoxButton.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbDropDownCheckBoxButton.DoContentPreview(AContent: TSCDropDownContent);
begin
  UserChanged;

  // 되돌렸을 수 있다 — 열려 있는 목록도 지금 체크 상태로 다시 그린다.
  if AContent <> nil then
  begin
    AContent.Invalidate;
  end;

  inherited DoContentPreview(AContent);
end;

{$ENDREGION}

{$REGION 'TSCDbDualListBox'}

constructor TSCDbDualListBox.Create(AOwner: TComponent);
begin
  inherited;

  FDelimiter := ',';
  inherited OnMove := InternalMove;

  FLink.Setup(Self, DataChange, UpdateData);
end;

function TSCDbDualListBox.IsSelectedItemsStored: Boolean;
begin
  Result := (GetDataSource = nil) and inherited IsSelectedItemsStored;
end;

procedure TSCDbDualListBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbDualListBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LNames: TArray<string> := nil;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      LNames := FLink.Binding.GetText.Split([FDelimiter]);
    end;

    // 고른 것을 모두 왼쪽으로 돌려보낸 뒤 필드에 적힌 순서대로 다시 옮긴다 — 오른쪽의 순서가 필드와 같아진다.
    while Selected.Items.Count > 0 do
    begin
      Selected.Items[0].Collection := Available.Items;
    end;

    for var LName in LNames do
    begin
      var LCaption := LName.Trim;
      for var I := 0 to Available.Items.Count - 1 do
      begin
        if Available.Items[I].Caption = LCaption then
        begin
          Available.Items[I].Collection := Selected.Items;
          Break;
        end;
      end;
    end;

    Available.SelectedIndex := -1;
    Selected.SelectedIndex := -1;
    Available.Invalidate;
    Selected.Invalidate;

    { 주의: 가운데 단추의 켜짐 상태는 조상이 비공개로 계산한다. 조상이 목록의 체크 클릭에 걸어 둔 처리기가 그 계산만
      하므로 그것을 부른다 — 부르지 않으면 항목이 건너왔는데도 「모두 옮기기」가 꺼진 채 남는다. }
    if Assigned(Available.OnCheckClick) then
    begin
      Available.OnCheckClick(Available, -1);
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbDualListBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbDualListBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbDualListBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbDualListBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbDualListBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbDualListBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbDualListBox.UpdateData(ASender: TObject);
begin
  var LText := string.Join(FDelimiter, SelectedCaptions);
  if LText = '' then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetText(LText);
  end;
end;

procedure TSCDbDualListBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbDualListBox.InternalMove(ASender: TObject; AToSelected: Boolean);
begin
  UserChanged;

  if Assigned(FUserOnMove) then
  begin
    FUserOnMove(Self, AToSelected);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbSearchBox'}

constructor TSCDbSearchBox.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbSearchBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbSearchBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      SetText(FLink.Binding.GetText);
    end
    else
    begin
      SetText('');
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbSearchBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbSearchBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbSearchBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbSearchBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbSearchBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbSearchBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbSearchBox.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Text);
end;

procedure TSCDbSearchBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbSearchBox.DoTextChanged(const AText: string);
begin
  UserChanged;

  inherited DoTextChanged(AText);
end;

{$ENDREGION}

{$REGION 'TSCDbShellTreeComboBox'}

constructor TSCDbShellTreeComboBox.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbShellTreeComboBox.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbShellTreeComboBox.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      Path := FLink.Binding.GetText;
    end
    else
    begin
      Path := '';
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbShellTreeComboBox.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbShellTreeComboBox.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbShellTreeComboBox.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbShellTreeComboBox.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbShellTreeComboBox.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbShellTreeComboBox.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbShellTreeComboBox.UpdateData(ASender: TObject);
begin
  if Path = '' then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetText(Path);
  end;
end;

procedure TSCDbShellTreeComboBox.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbShellTreeComboBox.InternalOnChange(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnChange) then
  begin
    FUserOnChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbListButton'}

constructor TSCDbListButton.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnSelect := InternalSelect;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbListButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbListButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LRow := -1;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      var LKey := FLink.Binding.GetText;
      for var I := 0 to Rows.Count - 1 do
      begin
        if KeyOfRow(I, LKey) then
        begin
          LRow := I;
          Break;
        end;
      end;
    end;

    SelectedRow := LRow;

    if (LRow >= 0) and (Length(Rows[LRow].Cells) > 0) then
    begin
      Caption := Rows[LRow].Cells[0];
    end
    else
    begin
      Caption := '';
    end;

    Invalidate;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbListButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbListButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbListButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbListButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbListButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbListButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbListButton.UpdateData(ASender: TObject);
begin
  var LRow := SelectedRow;
  if (LRow >= 0) and (LRow < Rows.Count) and (FKeyColumn >= 0) and (FKeyColumn < Length(Rows[LRow].Cells)) then
  begin
    FLink.Binding.SetText(Rows[LRow].Cells[FKeyColumn]);
  end
  else
  begin
    FLink.Binding.Clear;
  end;
end;

procedure TSCDbListButton.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbListButton.InternalSelect(ASender: TObject);
begin
  UserChanged;

  if Assigned(FUserOnSelect) then
  begin
    FUserOnSelect(Self);
  end;
end;

function TSCDbListButton.KeyOfRow(ARow: Integer; const AKey: string): Boolean;
begin
  var LCells := Rows[ARow].Cells;
  Result := (FKeyColumn >= 0) and (FKeyColumn < Length(LCells)) and (LCells[FKeyColumn] = AKey);
end;

{$ENDREGION}

{$REGION 'TSCDbDropDownTreeViewButton'}

constructor TSCDbDropDownTreeViewButton.Create(AOwner: TComponent);
begin
  inherited;

  FPathDelimiter := '/';
  inherited OnSelect := InternalSelect;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbDropDownTreeViewButton.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbDropDownTreeViewButton.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      FNodePath := FLink.Binding.GetText;
    end
    else
    begin
      FNodePath := '';
    end;

    var LNode := FindNode(FNodePath);
    if LNode <> nil then
    begin
      Caption := LNode.Text;
    end
    else
    begin
      Caption := '';
    end;

    Invalidate;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbDropDownTreeViewButton.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbDropDownTreeViewButton.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbDropDownTreeViewButton.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbDropDownTreeViewButton.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbDropDownTreeViewButton.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbDropDownTreeViewButton.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbDropDownTreeViewButton.UpdateData(ASender: TObject);
begin
  if FNodePath = '' then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetText(FNodePath);
  end;
end;

procedure TSCDbDropDownTreeViewButton.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

function TSCDbDropDownTreeViewButton.FindNode(const APath: string): TSCTreeNode;
begin
  Result := nil;
  if APath = '' then
  begin
    Exit;
  end;

  var LNodes := RootNodes;
  for var LName in APath.Split([FPathDelimiter]) do
  begin
    var LFound: TSCTreeNode := nil;
    if LNodes <> nil then
    begin
      for var I := 0 to LNodes.Count - 1 do
      begin
        if LNodes[I].Text = LName then
        begin
          LFound := LNodes[I];
          Break;
        end;
      end;
    end;

    if LFound = nil then
    begin
      Exit(nil);
    end;

    Result := LFound;
    LNodes := LFound.Children;
  end;
end;

function TSCDbDropDownTreeViewButton.GetSelectedNode: TSCTreeNode;
begin
  Result := FindNode(FNodePath);
end;

procedure TSCDbDropDownTreeViewButton.InternalSelect(ASender: TObject);
begin
  var LNode := inherited SelectedNode;
  if LNode <> nil then
  begin
    FNodePath := PathOf(LNode);
  end;

  UserChanged;

  if Assigned(FUserOnSelect) then
  begin
    FUserOnSelect(Self);
  end;
end;

function TSCDbDropDownTreeViewButton.PathOf(ANode: TSCTreeNode): string;
begin
  Result := ANode.Text;

  var LParent := ANode.Parent;
  while LParent <> nil do
  begin
    Result := LParent.Text + FPathDelimiter + Result;
    LParent := LParent.Parent;
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbValueListEditor'}

constructor TSCDbValueListEditor.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnValueChanged := InternalValueChanged;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbValueListEditor.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbValueListEditor.DataChange(ASender: TObject);
begin
  if FEnteringEdit then
  begin
    Exit;
  end;

  // 필드 값을 화면에 옮기는 중임을 표시한다 — 그동안의 변화를 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LLines := TStringList.Create;
    try
      if FLink.Binding.IsBound and not FLink.Binding.IsNull then
      begin
        LLines.Text := FLink.Binding.GetText;
      end;

      var LKey: string;
      var LValue: string;

      if FRowsFromField then
      begin
        Clear;
        for var I := 0 to LLines.Count - 1 do
        begin
          if SplitKeyValue(LLines[I], LKey, LValue) then
          begin
            Items.Add(LKey, LValue);
          end;
        end;
      end
      else
      begin
        for var I := 0 to Items.Count - 1 do
        begin
          var LFound := '';
          for var J := 0 to LLines.Count - 1 do
          begin
            if SplitKeyValue(LLines[J], LKey, LValue) and (LKey = Items[I].Key) then
            begin
              LFound := LValue;
              Break;
            end;
          end;

          SetValue(I, LFound);
        end;
      end;
    finally
      LLines.Free;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbValueListEditor.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbValueListEditor.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbValueListEditor.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbValueListEditor.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbValueListEditor.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbValueListEditor.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbValueListEditor.UpdateData(ASender: TObject);
begin
  if Items.Count = 0 then
  begin
    FLink.Binding.Clear;
    Exit;
  end;

  var LLines := TStringList.Create;
  try
    // 마지막 줄 뒤에 줄바꿈을 붙이지 않는다 — 붙이면 읽고 쓸 때마다 필드 글자가 달라진다.
    LLines.TrailingLineBreak := False;
    for var I := 0 to Items.Count - 1 do
    begin
      LLines.Add(Items[I].Key + '=' + Items[I].Value);
    end;

    FLink.Binding.SetText(LLines.Text);
  finally
    LLines.Free;
  end;
end;

procedure TSCDbValueListEditor.UserChanged;
begin
  if FUpdatingFromField or not FLink.Binding.IsBound then
  begin
    Exit;
  end;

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

procedure TSCDbValueListEditor.InternalValueChanged(ASender: TObject; AIndex: Integer; const AKey, AValue: string);
begin
  UserChanged;

  if Assigned(FUserOnValueChanged) then
  begin
    FUserOnValueChanged(Self, AIndex, AKey, AValue);
  end;
end;

procedure TSCDbValueListEditor.SetRowsFromField(AValue: Boolean);
begin
  if FRowsFromField = AValue then
  begin
    Exit;
  end;

  FRowsFromField := AValue;

  // 행을 만드는 규칙이 달라졌다 — 로드 중이 아니면 지금 필드로 다시 맞춘다.
  if not (csLoading in ComponentState) then
  begin
    DataChange(Self);
  end;
end;

{$ENDREGION}

{$REGION 'TSCDbGauge'}

constructor TSCDbGauge.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbGauge.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbGauge.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Value := FLink.Binding.GetAsFloat;
  end
  else
  begin
    Value := Minimum;
  end;
end;

function TSCDbGauge.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbGauge.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbGauge.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbGauge.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbGauge.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbGauge.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbBarcode'}

constructor TSCDbBarcode.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbBarcode.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbBarcode.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Data := FLink.Binding.GetText;
  end
  else
  begin
    Data := '';
  end;
end;

function TSCDbBarcode.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbBarcode.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbBarcode.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbBarcode.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbBarcode.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbBarcode.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbScrollText'}

constructor TSCDbScrollText.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbScrollText.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

procedure TSCDbScrollText.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Lines.Text := FLink.Binding.GetText;
  end
  else
  begin
    Lines.Clear;
  end;
end;

function TSCDbScrollText.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbScrollText.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbScrollText.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbScrollText.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbScrollText.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbScrollText.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

end.
