/// <summary>
///   DB 연동 컨트롤 — 편집 칸 파생(비밀번호·파일·폴더·계산기), 표시 전용(배지·링크·플랩·뷰어), 서명판(BLOB), 기간(필드 둘).
/// </summary>
/// <remarks>
///   <c>SCDbCtrls</c>·<c>SCDbValueCtrls</c> 와 같은 계약이다: <c>DataSource</c>·<c>DataField</c> 로 데이터셋에 잇거나
///   <c>BindTo</c> 로 다른 소스에 잇는다.
/// </remarks>
unit SCDbExtraCtrls;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Data.DB,
  SCButtonEdit,
  SCCalculator,
  SCButtons,
  SCLabels,
  SCFlapDisplay,
  SCTextViewer,
  SCHtmlViewer,
  SCHexViewer,
  SCSignaturePad,
  SCDateRangePicker,
  SCDataBinding,
  SCDbFieldLink;
{$ENDREGION}

type
  /// <summary>비밀번호 입력 칸. 글자를 문자열 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbPasswordEdit = class(TSCPasswordEdit)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    procedure ActiveChange(ASender: TObject);
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    function  GetReadOnly: Boolean;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbReadOnly(AValue: Boolean);
    procedure UpdateData(ASender: TObject);
    procedure UpdateEffectiveReadOnly;
  protected
    procedure DoChange; override;
    procedure DoExit; override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>TFieldDataLink 를 생성하고 DataChange/UpdateData/ActiveChange 이벤트를 연결합니다.</summary>
    constructor Create(AOwner: TComponent); override;

    /// <summary>현재 바인딩된 필드(런타임 전용). DataSource/DataField 가 미설정이거나
    ///   필드를 찾지 못하면 nil 입니다.</summary>
    property Field: TField read GetField;

    /// <summary>
    ///   <c>TDataSet</c> 이 아닌 소스(JSON·XML 등)를 직접 붙입니다.
    /// </summary>
    /// <param name="ABinding">붙일 바인딩. <c>nil</c> 이면 <c>DataSource</c> 경로로 돌아갑니다.</param>
    /// <remarks>
    ///   지정하면 <c>DataSource</c>/<c>DataField</c> 는 무시됩니다 — 둘을 섞어 쓰지 마십시오.
    ///   소스가 값 변화를 알리면 화면이 <b>자동으로</b> 갱신됩니다(데이터셋 경로와 같은 동작).
    /// </remarks>
    procedure BindTo(const ABinding: ISCFieldBinding);
  published
    /// <summary>바인딩할 필드명. DataSource 의 데이터셋에서 이 이름의 필드를 찾아 연동합니다.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>바인딩할 TDataSource. 필드 값 조회/편집 반영이 이 데이터소스를 통해 이루어집니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>사용자가 설정한 읽기전용 의도(FDataLink.ReadOnly 에 위임). 실제 편집 가능 여부는
    ///   여기에 데이터셋/필드의 CanModify 상태까지 결합해 상속 ReadOnly 에 반영된다.</summary>
    property ReadOnly: Boolean read GetReadOnly write SetDbReadOnly default False;
  end;

  /// <summary>파일 경로 입력 칸. 경로를 문자열 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbFileEdit = class(TSCFileEdit)
  strict private
    FLink: TSCDbFieldLink;
    procedure ActiveChange(ASender: TObject);
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    function  GetReadOnly: Boolean;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbReadOnly(AValue: Boolean);
    procedure UpdateData(ASender: TObject);
    procedure UpdateEffectiveReadOnly;
  protected
    procedure DoChange; override;
    procedure DoExit; override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>TFieldDataLink 를 생성하고 DataChange/UpdateData/ActiveChange 이벤트를 연결합니다.</summary>
    constructor Create(AOwner: TComponent); override;

    /// <summary>현재 바인딩된 필드(런타임 전용). DataSource/DataField 가 미설정이거나
    ///   필드를 찾지 못하면 nil 입니다.</summary>
    property Field: TField read GetField;

    /// <summary>
    ///   <c>TDataSet</c> 이 아닌 소스(JSON·XML 등)를 직접 붙입니다.
    /// </summary>
    /// <param name="ABinding">붙일 바인딩. <c>nil</c> 이면 <c>DataSource</c> 경로로 돌아갑니다.</param>
    /// <remarks>
    ///   지정하면 <c>DataSource</c>/<c>DataField</c> 는 무시됩니다 — 둘을 섞어 쓰지 마십시오.
    ///   소스가 값 변화를 알리면 화면이 <b>자동으로</b> 갱신됩니다(데이터셋 경로와 같은 동작).
    /// </remarks>
    procedure BindTo(const ABinding: ISCFieldBinding);
  published
    /// <summary>바인딩할 필드명. DataSource 의 데이터셋에서 이 이름의 필드를 찾아 연동합니다.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>바인딩할 TDataSource. 필드 값 조회/편집 반영이 이 데이터소스를 통해 이루어집니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>사용자가 설정한 읽기전용 의도(FDataLink.ReadOnly 에 위임). 실제 편집 가능 여부는
    ///   여기에 데이터셋/필드의 CanModify 상태까지 결합해 상속 ReadOnly 에 반영된다.</summary>
    property ReadOnly: Boolean read GetReadOnly write SetDbReadOnly default False;
  end;

  /// <summary>폴더 경로 입력 칸. 경로를 문자열 필드와 양방향으로 잇는다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbDirectoryEdit = class(TSCDirectoryEdit)
  strict private
    FLink: TSCDbFieldLink;
    procedure ActiveChange(ASender: TObject);
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    function  GetReadOnly: Boolean;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbReadOnly(AValue: Boolean);
    procedure UpdateData(ASender: TObject);
    procedure UpdateEffectiveReadOnly;
  protected
    procedure DoChange; override;
    procedure DoExit; override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>TFieldDataLink 를 생성하고 DataChange/UpdateData/ActiveChange 이벤트를 연결합니다.</summary>
    constructor Create(AOwner: TComponent); override;

    /// <summary>현재 바인딩된 필드(런타임 전용). DataSource/DataField 가 미설정이거나
    ///   필드를 찾지 못하면 nil 입니다.</summary>
    property Field: TField read GetField;

    /// <summary>
    ///   <c>TDataSet</c> 이 아닌 소스(JSON·XML 등)를 직접 붙입니다.
    /// </summary>
    /// <param name="ABinding">붙일 바인딩. <c>nil</c> 이면 <c>DataSource</c> 경로로 돌아갑니다.</param>
    /// <remarks>
    ///   지정하면 <c>DataSource</c>/<c>DataField</c> 는 무시됩니다 — 둘을 섞어 쓰지 마십시오.
    ///   소스가 값 변화를 알리면 화면이 <b>자동으로</b> 갱신됩니다(데이터셋 경로와 같은 동작).
    /// </remarks>
    procedure BindTo(const ABinding: ISCFieldBinding);
  published
    /// <summary>바인딩할 필드명. DataSource 의 데이터셋에서 이 이름의 필드를 찾아 연동합니다.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>바인딩할 TDataSource. 필드 값 조회/편집 반영이 이 데이터소스를 통해 이루어집니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>사용자가 설정한 읽기전용 의도(FDataLink.ReadOnly 에 위임). 실제 편집 가능 여부는
    ///   여기에 데이터셋/필드의 CanModify 상태까지 결합해 상속 ReadOnly 에 반영된다.</summary>
    property ReadOnly: Boolean read GetReadOnly write SetDbReadOnly default False;
  end;

  /// <summary>계산기 입력 칸. <c>Value</c> 를 숫자 필드와 양방향으로 잇는다. 빈 칸은 NULL.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbCalcEdit = class(TSCCalcEdit)
  strict private
    FLink: TSCDbFieldLink;
    procedure ActiveChange(ASender: TObject);
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    function  GetReadOnly: Boolean;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetDbReadOnly(AValue: Boolean);
    procedure UpdateData(ASender: TObject);
    procedure UpdateEffectiveReadOnly;
  protected
    procedure DoChange; override;
    procedure DoExit; override;
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>TFieldDataLink 를 생성하고 DataChange/UpdateData/ActiveChange 이벤트를 연결합니다.</summary>
    constructor Create(AOwner: TComponent); override;

    /// <summary>현재 바인딩된 필드(런타임 전용). DataSource/DataField 가 미설정이거나
    ///   필드를 찾지 못하면 nil 입니다.</summary>
    property Field: TField read GetField;

    /// <summary>
    ///   <c>TDataSet</c> 이 아닌 소스(JSON·XML 등)를 직접 붙입니다.
    /// </summary>
    /// <param name="ABinding">붙일 바인딩. <c>nil</c> 이면 <c>DataSource</c> 경로로 돌아갑니다.</param>
    /// <remarks>
    ///   지정하면 <c>DataSource</c>/<c>DataField</c> 는 무시됩니다 — 둘을 섞어 쓰지 마십시오.
    ///   소스가 값 변화를 알리면 화면이 <b>자동으로</b> 갱신됩니다(데이터셋 경로와 같은 동작).
    /// </remarks>
    procedure BindTo(const ABinding: ISCFieldBinding);
  published
    /// <summary>바인딩할 필드명. DataSource 의 데이터셋에서 이 이름의 필드를 찾아 연동합니다.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>바인딩할 TDataSource. 필드 값 조회/편집 반영이 이 데이터소스를 통해 이루어집니다.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>사용자가 설정한 읽기전용 의도(FDataLink.ReadOnly 에 위임). 실제 편집 가능 여부는
    ///   여기에 데이터셋/필드의 CanModify 상태까지 결합해 상속 ReadOnly 에 반영된다.</summary>
    property ReadOnly: Boolean read GetReadOnly write SetDbReadOnly default False;
  end;

  /// <summary>배지. 필드 값을 <c>Caption</c> 으로 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbBadge = class(TSCBadge)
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

  /// <summary>링크 라벨. 필드 값을 <c>Caption</c> 으로 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbLinkLabel = class(TSCLinkLabel)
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

  /// <summary>플랩 표시판. 필드 값을 <c>Text</c> 로 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbFlapDisplay = class(TSCFlapDisplay)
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

  /// <summary>텍스트 뷰어. 문자열·메모 필드의 내용을 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbTextViewer = class(TSCTextViewer)
  strict private
    FLink: TSCDbFieldLink;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
  protected
    /// <summary>데이터 소스에 이어져 있으면 줄을 <c>.dfm</c> 에 쓰지 않는다 — 내용은 필드에서 온다.</summary>
    /// <returns>쓸 것이면 True.</returns>
    function  IsLinesStored: Boolean; override;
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

  /// <summary>HTML 뷰어. 문자열·메모 필드의 HTML 을 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbHtmlViewer = class(TSCHtmlViewer)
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

  /// <summary>헥스 뷰어. BLOB 필드의 바이트를 <b>보여 주기만</b> 한다.</summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbHexViewer = class(TSCHexViewer)
  strict private
    FLink: TSCDbFieldLink;
    procedure DataChange(ASender: TObject);
    function  GetDataField: string;
    function  GetDataSource: TDataSource;
    function  GetField: TField;
    procedure SetDataField(const AValue: string);
    procedure SetDataSource(AValue: TDataSource);
  protected
    /// <summary>데이터 소스에 이어져 있으면 바이트를 <c>.dfm</c> 에 쓰지 않는다 — 내용은 필드에서 온다.</summary>
    /// <returns>쓸 것이면 True.</returns>
    function  IsDataStored: Boolean; override;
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
  ///   서명판. 그린 서명을 BLOB 필드와 양방향으로 잇는다(서명판 자체의 저장 형식 그대로). 빈 서명은 NULL.
  /// </summary>
  [ComponentPlatforms(pfidWindows)]
  TSCDbSignaturePad = class(TSCSignaturePad)
  strict private
    FLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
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

    /// <summary>데이터셋이 아닌 소스에 잇는다. 붙인 직후 값을 한 번 읽어 온다.</summary>
    /// <param name="ABinding">필드 하나를 가리키는 바인딩.</param>
    procedure BindTo(const ABinding: ISCFieldBinding);

    /// <summary>연결된 필드. 연결되지 않았으면 nil.</summary>
    property Field: TField read GetField;
  published
    /// <summary>이을 BLOB 필드 이름.</summary>
    property DataField: string read GetDataField write SetDataField;
    /// <summary>이을 데이터 소스.</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>서명이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnChange: TNotifyEvent read FUserOnChange write FUserOnChange;
  end;

  /// <summary>
  ///   기간 선택. 시작일(<c>StartDate</c>)과 끝일(<c>EndDate</c>)을 날짜 필드 둘과 양방향으로 잇는다. 비어 있는 날짜는 NULL.
  /// </summary>
  /// <remarks>두 필드는 같은 데이터 소스에 있어야 한다.</remarks>
  [ComponentPlatforms(pfidWindows)]
  TSCDbDateRangePicker = class(TSCDateRangePicker)
  strict private
    FStartLink: TSCDbFieldLink;
    FEndLink: TSCDbFieldLink;
    FUpdatingFromField: Boolean;
    FUserOnRangeChange: TSCDateRangeEvent;
    procedure DataChange(ASender: TObject);
    function  GetDataSource: TDataSource;
    function  GetEndDataField: string;
    function  GetStartDataField: string;
    procedure InternalRangeChange(ASender: TObject);
    procedure SetDataSource(AValue: TDataSource);
    procedure SetEndDataField(const AValue: string);
    procedure SetStartDataField(const AValue: string);
    procedure UpdateEnd(ASender: TObject);
    procedure UpdateStart(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>컨트롤을 만들고 데이터 연결을 준비한다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;
  published
    /// <summary>이을 데이터 소스(두 필드 공통).</summary>
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    /// <summary>시작일을 담는 필드 이름.</summary>
    property StartDataField: string read GetStartDataField write SetStartDataField;
    /// <summary>끝일을 담는 필드 이름.</summary>
    property EndDataField: string read GetEndDataField write SetEndDataField;
    /// <summary>기간이 바뀌면 발생한다(사용자 조작과 필드 변화 모두).</summary>
    property OnRangeChange: TSCDateRangeEvent read FUserOnRangeChange write FUserOnRangeChange;
  end;

implementation

{$REGION 'TSCDbPasswordEdit'}

constructor TSCDbPasswordEdit.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData, ActiveChange);
end;

procedure TSCDbPasswordEdit.ActiveChange(ASender: TObject);
begin
  UpdateEffectiveReadOnly;
end;

procedure TSCDbPasswordEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  { 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 <b>이후</b> 변화만 알린다. }
  DataChange(Self);
end;

procedure TSCDbPasswordEdit.DataChange(ASender: TObject);
begin
  // 필드 값을 옮기는 동안의 변경은 사용자 입력이 아니다 — DoChange 가 편집으로 치지 않게 표시한다.
  FUpdatingFromField := True;
  try
  if FLink.Binding.IsBound then
  begin
    Text := FLink.Binding.GetText;
  end
  else
  begin
    Text := '';

    if (csDesigning in ComponentState) and (FLink.DataField <> '') then
    begin
      Placeholder := '[' + FLink.DataField + ']';
    end;
  end;
  finally
    FUpdatingFromField := False;
  end;

  UpdateEffectiveReadOnly;
end;

procedure TSCDbPasswordEdit.DoChange;
begin
  inherited DoChange;

  if FUpdatingFromField then
  begin
    Exit;
  end;

  if FLink.Binding.IsBound then
  begin
    if FLink.Binding.BeginEdit then
    begin
      FLink.Binding.MarkModified;
    end;
  end;
end;

procedure TSCDbPasswordEdit.DoExit;
begin
  if FLink.Binding.IsEditing then
  begin
    try
      FLink.Binding.CommitRecord;
    except
      SelectAll;
      SetFocus;
      raise;
    end;
  end;

  inherited DoExit;
end;

function TSCDbPasswordEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbPasswordEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbPasswordEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

function TSCDbPasswordEdit.GetReadOnly: Boolean;
begin
  Result := FLink.ReadOnly;
end;

procedure TSCDbPasswordEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbPasswordEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbPasswordEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbPasswordEdit.SetDbReadOnly(AValue: Boolean);
begin
  FLink.ReadOnly := AValue;
  UpdateEffectiveReadOnly;
end;

procedure TSCDbPasswordEdit.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Text);
end;

procedure TSCDbPasswordEdit.UpdateEffectiveReadOnly;
begin
  if FLink.DataSource = nil then
  begin
    SetReadOnly(FLink.ReadOnly);

    Exit;
  end;

  { 주의: 사용자 의도를 섞는 이유는 TSCDbEdit.UpdateEffectiveReadOnly 참조.
    Binding 검사는 방어다 — 이 경로에서는 실제로 nil 이 아니다. GetDataSource 가
    FDataLink.DataSource 를 읽으므로 위의 DataSource 검사를 통과했다면 FDataLink 가 있고,
    그러면 GetBinding 이 FBinding 을 만들어 돌려준다. TSCDbEdit 과 형태를 맞춰 둔다. }
  var LBinding := FLink.Binding;
  SetReadOnly(FLink.ReadOnly or (LBinding = nil) or not LBinding.CanModify);
end;

{$ENDREGION}

{$REGION 'TSCDbFileEdit'}

constructor TSCDbFileEdit.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData, ActiveChange);
end;

procedure TSCDbFileEdit.ActiveChange(ASender: TObject);
begin
  UpdateEffectiveReadOnly;
end;

procedure TSCDbFileEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  { 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 <b>이후</b> 변화만 알린다. }
  DataChange(Self);
end;

procedure TSCDbFileEdit.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound then
  begin
    SetText(FLink.Binding.GetText);
  end
  else
  begin
    SetText('');

    if (csDesigning in ComponentState) and (FLink.DataField <> '') then
    begin
      Placeholder := '[' + FLink.DataField + ']';
    end;
  end;

  UpdateEffectiveReadOnly;
end;

procedure TSCDbFileEdit.DoChange;
begin
  inherited DoChange;

  if FLink.Binding.IsBound then
  begin
    if FLink.Binding.BeginEdit then
    begin
      FLink.Binding.MarkModified;
    end;
  end;
end;

procedure TSCDbFileEdit.DoExit;
begin
  if FLink.Binding.IsEditing then
  begin
    try
      FLink.Binding.CommitRecord;
    except
      SelectAll;
      SetFocus;
      raise;
    end;
  end;

  inherited DoExit;
end;

function TSCDbFileEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbFileEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbFileEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

function TSCDbFileEdit.GetReadOnly: Boolean;
begin
  Result := FLink.ReadOnly;
end;

procedure TSCDbFileEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbFileEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbFileEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbFileEdit.SetDbReadOnly(AValue: Boolean);
begin
  FLink.ReadOnly := AValue;
  UpdateEffectiveReadOnly;
end;

procedure TSCDbFileEdit.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Text);
end;

procedure TSCDbFileEdit.UpdateEffectiveReadOnly;
begin
  if FLink.DataSource = nil then
  begin
    SetReadOnly(FLink.ReadOnly);

    Exit;
  end;

  { 주의: 사용자 의도를 섞는 이유는 TSCDbEdit.UpdateEffectiveReadOnly 참조.
    Binding 검사는 방어다 — 이 경로에서는 실제로 nil 이 아니다. GetDataSource 가
    FDataLink.DataSource 를 읽으므로 위의 DataSource 검사를 통과했다면 FDataLink 가 있고,
    그러면 GetBinding 이 FBinding 을 만들어 돌려준다. TSCDbEdit 과 형태를 맞춰 둔다. }
  var LBinding := FLink.Binding;
  SetReadOnly(FLink.ReadOnly or (LBinding = nil) or not LBinding.CanModify);
end;

{$ENDREGION}

{$REGION 'TSCDbDirectoryEdit'}

constructor TSCDbDirectoryEdit.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData, ActiveChange);
end;

procedure TSCDbDirectoryEdit.ActiveChange(ASender: TObject);
begin
  UpdateEffectiveReadOnly;
end;

procedure TSCDbDirectoryEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  { 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 <b>이후</b> 변화만 알린다. }
  DataChange(Self);
end;

procedure TSCDbDirectoryEdit.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound then
  begin
    SetText(FLink.Binding.GetText);
  end
  else
  begin
    SetText('');

    if (csDesigning in ComponentState) and (FLink.DataField <> '') then
    begin
      Placeholder := '[' + FLink.DataField + ']';
    end;
  end;

  UpdateEffectiveReadOnly;
end;

procedure TSCDbDirectoryEdit.DoChange;
begin
  inherited DoChange;

  if FLink.Binding.IsBound then
  begin
    if FLink.Binding.BeginEdit then
    begin
      FLink.Binding.MarkModified;
    end;
  end;
end;

procedure TSCDbDirectoryEdit.DoExit;
begin
  if FLink.Binding.IsEditing then
  begin
    try
      FLink.Binding.CommitRecord;
    except
      SelectAll;
      SetFocus;
      raise;
    end;
  end;

  inherited DoExit;
end;

function TSCDbDirectoryEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbDirectoryEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbDirectoryEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

function TSCDbDirectoryEdit.GetReadOnly: Boolean;
begin
  Result := FLink.ReadOnly;
end;

procedure TSCDbDirectoryEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbDirectoryEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbDirectoryEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbDirectoryEdit.SetDbReadOnly(AValue: Boolean);
begin
  FLink.ReadOnly := AValue;
  UpdateEffectiveReadOnly;
end;

procedure TSCDbDirectoryEdit.UpdateData(ASender: TObject);
begin
  FLink.Binding.SetText(Text);
end;

procedure TSCDbDirectoryEdit.UpdateEffectiveReadOnly;
begin
  if FLink.DataSource = nil then
  begin
    SetReadOnly(FLink.ReadOnly);

    Exit;
  end;

  { 주의: 사용자 의도를 섞는 이유는 TSCDbEdit.UpdateEffectiveReadOnly 참조.
    Binding 검사는 방어다 — 이 경로에서는 실제로 nil 이 아니다. GetDataSource 가
    FDataLink.DataSource 를 읽으므로 위의 DataSource 검사를 통과했다면 FDataLink 가 있고,
    그러면 GetBinding 이 FBinding 을 만들어 돌려준다. TSCDbEdit 과 형태를 맞춰 둔다. }
  var LBinding := FLink.Binding;
  SetReadOnly(FLink.ReadOnly or (LBinding = nil) or not LBinding.CanModify);
end;

{$ENDREGION}

{$REGION 'TSCDbCalcEdit'}

constructor TSCDbCalcEdit.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, UpdateData, ActiveChange);
end;

procedure TSCDbCalcEdit.ActiveChange(ASender: TObject);
begin
  UpdateEffectiveReadOnly;
end;

procedure TSCDbCalcEdit.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  { 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 <b>이후</b> 변화만 알린다. }
  DataChange(Self);
end;

procedure TSCDbCalcEdit.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound then
  begin
    // 숫자 필드의 값을 그대로 옮긴다 — 글자를 거치면 자릿수 구분·소수점 표기에 따라 다르게 읽힌다.
    if FLink.Binding.IsNull then
    begin
      SetText('');
    end
    else
    begin
      Value := FLink.Binding.GetAsFloat;
    end;
  end
  else
  begin
    SetText('');

    if (csDesigning in ComponentState) and (FLink.DataField <> '') then
    begin
      Placeholder := '[' + FLink.DataField + ']';
    end;
  end;

  UpdateEffectiveReadOnly;
end;

procedure TSCDbCalcEdit.DoChange;
begin
  inherited DoChange;

  if FLink.Binding.IsBound then
  begin
    if FLink.Binding.BeginEdit then
    begin
      FLink.Binding.MarkModified;
    end;
  end;
end;

procedure TSCDbCalcEdit.DoExit;
begin
  if FLink.Binding.IsEditing then
  begin
    try
      FLink.Binding.CommitRecord;
    except
      SelectAll;
      SetFocus;
      raise;
    end;
  end;

  inherited DoExit;
end;

function TSCDbCalcEdit.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbCalcEdit.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbCalcEdit.GetField: TField;
begin
  Result := FLink.Field;
end;

function TSCDbCalcEdit.GetReadOnly: Boolean;
begin
  Result := FLink.ReadOnly;
end;

procedure TSCDbCalcEdit.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbCalcEdit.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbCalcEdit.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

procedure TSCDbCalcEdit.SetDbReadOnly(AValue: Boolean);
begin
  FLink.ReadOnly := AValue;
  UpdateEffectiveReadOnly;
end;

procedure TSCDbCalcEdit.UpdateData(ASender: TObject);
begin
  if Trim(Text) = '' then
  begin
    FLink.Binding.Clear;
  end
  else
  begin
    FLink.Binding.SetAsFloat(Value);
  end;
end;

procedure TSCDbCalcEdit.UpdateEffectiveReadOnly;
begin
  if FLink.DataSource = nil then
  begin
    SetReadOnly(FLink.ReadOnly);

    Exit;
  end;

  { 주의: 사용자 의도를 섞는 이유는 TSCDbEdit.UpdateEffectiveReadOnly 참조.
    Binding 검사는 방어다 — 이 경로에서는 실제로 nil 이 아니다. GetDataSource 가
    FDataLink.DataSource 를 읽으므로 위의 DataSource 검사를 통과했다면 FDataLink 가 있고,
    그러면 GetBinding 이 FBinding 을 만들어 돌려준다. TSCDbEdit 과 형태를 맞춰 둔다. }
  var LBinding := FLink.Binding;
  SetReadOnly(FLink.ReadOnly or (LBinding = nil) or not LBinding.CanModify);
end;

{$ENDREGION}

{$REGION 'TSCDbBadge'}

constructor TSCDbBadge.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbBadge.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Caption := FLink.Binding.GetText;
  end
  else
  begin
    Caption := '';
  end;
end;

procedure TSCDbBadge.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbBadge.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbBadge.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbBadge.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbBadge.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbBadge.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbBadge.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbLinkLabel'}

constructor TSCDbLinkLabel.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbLinkLabel.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Caption := FLink.Binding.GetText;
  end
  else
  begin
    Caption := '';
  end;
end;

procedure TSCDbLinkLabel.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbLinkLabel.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbLinkLabel.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbLinkLabel.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbLinkLabel.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbLinkLabel.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbLinkLabel.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbFlapDisplay'}

constructor TSCDbFlapDisplay.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbFlapDisplay.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Text := FLink.Binding.GetText;
  end
  else
  begin
    Text := '';
  end;
end;

procedure TSCDbFlapDisplay.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbFlapDisplay.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbFlapDisplay.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbFlapDisplay.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbFlapDisplay.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbFlapDisplay.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbFlapDisplay.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbTextViewer'}

constructor TSCDbTextViewer.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

function TSCDbTextViewer.IsLinesStored: Boolean;
begin
  Result := (GetDataSource = nil) and inherited IsLinesStored;
end;

procedure TSCDbTextViewer.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Text := FLink.Binding.GetText;
  end
  else
  begin
    Text := '';
  end;
end;

procedure TSCDbTextViewer.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbTextViewer.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbTextViewer.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbTextViewer.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbTextViewer.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbTextViewer.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbTextViewer.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbHtmlViewer'}

constructor TSCDbHtmlViewer.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

procedure TSCDbHtmlViewer.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Html := FLink.Binding.GetText;
  end
  else
  begin
    Html := '';
  end;
end;

procedure TSCDbHtmlViewer.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbHtmlViewer.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbHtmlViewer.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbHtmlViewer.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbHtmlViewer.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbHtmlViewer.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbHtmlViewer.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbHexViewer'}

constructor TSCDbHexViewer.Create(AOwner: TComponent);
begin
  inherited;

  FLink.Setup(Self, DataChange, nil);
end;

function TSCDbHexViewer.IsDataStored: Boolean;
begin
  Result := (GetDataSource = nil) and inherited IsDataStored;
end;

procedure TSCDbHexViewer.DataChange(ASender: TObject);
begin
  if FLink.Binding.IsBound and not FLink.Binding.IsNull then
  begin
    Data := FLink.Binding.GetAsBytes;
  end
  else
  begin
    Data := nil;
  end;
end;

procedure TSCDbHexViewer.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbHexViewer.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbHexViewer.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbHexViewer.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbHexViewer.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbHexViewer.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbHexViewer.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbSignaturePad'}

constructor TSCDbSignaturePad.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnChange := InternalOnChange;

  FLink.Setup(Self, DataChange, UpdateData);
end;

procedure TSCDbSignaturePad.DataChange(ASender: TObject);
begin
  // 필드 값을 화면에 옮기는 중임을 표시한다 — InternalOnChange 가 사용자 조작으로 보고 되쓰지 않게.
  FUpdatingFromField := True;
  try
    var LBytes: TBytes := nil;
    if FLink.Binding.IsBound and not FLink.Binding.IsNull then
    begin
      LBytes := FLink.Binding.GetAsBytes;
    end;

    if Length(LBytes) = 0 then
    begin
      Clear;
      Exit;
    end;

    var LStream := TBytesStream.Create(LBytes);
    try
      try
        LoadFromStream(LStream);
      except
        // 서명판 형식이 아닌 바이트다 — 빈 판으로 둔다(레코드를 넘길 때마다 예외를 내지 않는다).
        on E: Exception do
        begin
          Clear;
        end;
      end;
    finally
      LStream.Free;
    end;
  finally
    FUpdatingFromField := False;
  end;
end;

procedure TSCDbSignaturePad.InternalOnChange(ASender: TObject);
begin
  if (not FUpdatingFromField) and FLink.Binding.IsBound then
  begin
    if FLink.Binding.BeginEdit then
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

procedure TSCDbSignaturePad.UpdateData(ASender: TObject);
begin
  if IsEmpty then
  begin
    FLink.Binding.Clear;
    Exit;
  end;

  var LStream := TBytesStream.Create;
  try
    SaveToStream(LStream);
    FLink.Binding.SetAsBytes(Copy(LStream.Bytes, 0, LStream.Size));
  finally
    LStream.Free;
  end;
end;

procedure TSCDbSignaturePad.BindTo(const ABinding: ISCFieldBinding);
begin
  FLink.SetExternalBinding(ABinding);

  // 붙인 직후 한 번은 직접 읽어 온다 — 관측자는 그 뒤의 변화만 알린다.
  DataChange(Self);
end;

function TSCDbSignaturePad.GetDataField: string;
begin
  Result := FLink.DataField;
end;

function TSCDbSignaturePad.GetDataSource: TDataSource;
begin
  Result := FLink.DataSource;
end;

function TSCDbSignaturePad.GetField: TField;
begin
  Result := FLink.Field;
end;

procedure TSCDbSignaturePad.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FLink.Notify(AComponent, AOperation);
end;

procedure TSCDbSignaturePad.SetDataField(const AValue: string);
begin
  FLink.DataField := AValue;
end;

procedure TSCDbSignaturePad.SetDataSource(AValue: TDataSource);
begin
  FLink.DataSource := AValue;
end;

{$ENDREGION}

{$REGION 'TSCDbDateRangePicker'}

constructor TSCDbDateRangePicker.Create(AOwner: TComponent);
begin
  inherited;

  inherited OnRangeChange := InternalRangeChange;

  FStartLink.Setup(Self, DataChange, UpdateStart);
  FEndLink.Setup(Self, DataChange, UpdateEnd);
end;

procedure TSCDbDateRangePicker.DataChange(ASender: TObject);
begin
  FUpdatingFromField := True;
  try
    var LStart: TDate := 0;
    var LEnd: TDate := 0;

    if FStartLink.Binding.IsBound and not FStartLink.Binding.IsNull then
    begin
      LStart := Trunc(FStartLink.Binding.GetAsDateTime);
    end;

    if FEndLink.Binding.IsBound and not FEndLink.Binding.IsNull then
    begin
      LEnd := Trunc(FEndLink.Binding.GetAsDateTime);
    end;

    { 주의: 시작일은 끝일을 넘지 못하게 조상의 설정자가 당긴다. 새 기간이 지금 기간보다 뒤에 있으면
      시작일부터 넣을 때 옛 끝일에 걸려 잘린다 — 먼저 비우고 넣는다. }
    StartDate := 0;
    EndDate := LEnd;
    StartDate := LStart;
  finally
    FUpdatingFromField := False;
  end;
end;

function TSCDbDateRangePicker.GetDataSource: TDataSource;
begin
  Result := FStartLink.DataSource;
end;

function TSCDbDateRangePicker.GetEndDataField: string;
begin
  Result := FEndLink.DataField;
end;

function TSCDbDateRangePicker.GetStartDataField: string;
begin
  Result := FStartLink.DataField;
end;

procedure TSCDbDateRangePicker.InternalRangeChange(ASender: TObject);
begin
  if not FUpdatingFromField then
  begin
    var LEditing := True;

    if FStartLink.Binding.IsBound then
    begin
      LEditing := FStartLink.Binding.BeginEdit;
      if LEditing then
      begin
        FStartLink.Binding.MarkModified;
      end;
    end;

    if LEditing and FEndLink.Binding.IsBound then
    begin
      LEditing := FEndLink.Binding.BeginEdit;
      if LEditing then
      begin
        FEndLink.Binding.MarkModified;
      end;
    end;

    if not LEditing then
    begin
      // 편집할 수 없는 레코드다 — 화면 값을 필드 값으로 되돌린다.
      DataChange(Self);
    end;
  end;

  if Assigned(FUserOnRangeChange) then
  begin
    FUserOnRangeChange(Self);
  end;
end;

procedure TSCDbDateRangePicker.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited;

  FStartLink.Notify(AComponent, AOperation);
  FEndLink.Notify(AComponent, AOperation);
end;

procedure TSCDbDateRangePicker.SetDataSource(AValue: TDataSource);
begin
  FStartLink.DataSource := AValue;
  FEndLink.DataSource := AValue;
end;

procedure TSCDbDateRangePicker.SetEndDataField(const AValue: string);
begin
  FEndLink.DataField := AValue;
end;

procedure TSCDbDateRangePicker.SetStartDataField(const AValue: string);
begin
  FStartLink.DataField := AValue;
end;

procedure TSCDbDateRangePicker.UpdateEnd(ASender: TObject);
begin
  if EndDate = 0 then
  begin
    FEndLink.Binding.Clear;
  end
  else
  begin
    FEndLink.Binding.SetAsDateTime(EndDate);
  end;
end;

procedure TSCDbDateRangePicker.UpdateStart(ASender: TObject);
begin
  if StartDate = 0 then
  begin
    FStartLink.Binding.Clear;
  end
  else
  begin
    FStartLink.Binding.SetAsDateTime(StartDate);
  end;
end;

{$ENDREGION}

end.
