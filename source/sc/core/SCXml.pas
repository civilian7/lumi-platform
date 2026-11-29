/// <summary>
///   pugixml(sc_xml.dll) 기반 XML 문서 OO 래퍼.
/// </summary>
/// <remarks>
///   <c>[[SCXml.Api]]</c> 의 opaque 핸들 API 를 델파이 친화적 클래스/레코드로 감쌈.
///   <c>TSCXMLDocument</c> — 문서 수명/파싱/직렬화 담당(소유자).
///   <c>TSCXmlNode</c>     — 경량 레코드(소유권 없음). 탐색/속성/XPath.
/// </remarks>
unit SCXml;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  SCXml.Api;
{$ENDREGION}

resourcestring
  SXmlCreateFailed = 'SCXML_Create failed (sc_xml.dll 로드 또는 메모리 부족)';
  SXmlDocumentHandleMissing = 'XML 문서 핸들이 없습니다(초기화 실패)';
  SXmlParseFailed = 'XML parse 실패(%d): %s';
  SXmlFileLoadFailed = 'XML 파일 로드 실패(%d): %s — %s';
  SXmlFileSaveFailed = 'XML 파일 저장 실패(%d): %s';

type
  /// <summary>XML 문서 생성, 로드, 파일 저장 및 노드 변경 실패를 알리는 예외.</summary>
  ESCXmlError = class(Exception);

  /// <summary>
  ///   노드 종류. <c>SCXML_NODE_*</c> 와 일대일.
  /// </summary>
  TSCXmlNodeKind = (
    xnkNull,
    xnkDocument,
    xnkElement,
    xnkPCData,
    xnkCData,
    xnkComment,
    xnkPI,
    xnkDeclaration
  );

  /// <summary>
  ///   직렬화 포맷 옵션.
  /// </summary>
  TSCXmlSaveOption = (
    xsoIndent,
    xsoRaw,
    xsoNoDecl
  );
  /// <summary>들여쓰기, 줄바꿈 없는 출력, XML 선언 자동 생성 생략을 조합하는 직렬화 옵션 집합.</summary>
  TSCXmlSaveOptions = set of TSCXmlSaveOption;

  /// <summary>
  ///   인코딩.
  /// </summary>
  TSCXmlEncoding = (xeAuto, xeUtf8, xeUtf16);

  /// <summary>
  ///   경량 노드(opaque 핸들 래퍼). 소유권 없음 — 문서 free 시 무효화.
  /// </summary>
  TSCXmlNode = record
  private
    FHandle: HXmlNode;

    function  GetAttrCount: Integer;
    function  GetChildCount: Integer;
    function  GetFirstChild: TSCXmlNode;
    function  GetInnerXml: string;
    function  GetIsValid: Boolean;
    function  GetKind: TSCXmlNodeKind;
    function  GetLastChild: TSCXmlNode;
    function  GetName: string;
    function  GetNextSibling: TSCXmlNode;
    function  GetParent: TSCXmlNode;
    function  GetPrevSibling: TSCXmlNode;
    function  GetText: string;
    procedure SetName(const AValue: string);
    procedure SetText(const AValue: string);
  public
    /// <summary>기존 노드 핸들을 소유권 없이 감싼 레코드를 반환.</summary>
    class function FromHandle(AHandle: HXmlNode): TSCXmlNode; static;

    /// <summary>
    ///   유효한 노드인지(<c>IsValid</c> 의 짧은 별칭).
    /// </summary>
    function IsAssigned: Boolean; inline;

    { 탐색 }
    /// <summary>
    ///   이름으로 자식 엘리먼트 찾기.
    /// </summary>
    function Child(const AName: string): TSCXmlNode;

    { 속성 read }
    /// <summary>지정한 이름의 속성에 비어 있지 않은 값이 있는지 확인.</summary>
    /// <remarks>주의: 값이 빈 문자열인 속성이 있어도 False 를 반환한다.</remarks>
    function HasAttr(const AName: string): Boolean;
    /// <summary>이름으로 속성 문자열을 읽고, 속성이 없으면 <c>ADefault</c> 를 반환.</summary>
    /// <remarks>주의: 속성값이 빈 문자열이어도 <c>ADefault</c> 를 반환한다.</remarks>
    function GetAttr(const AName: string; const ADefault: string = ''): string;
    /// <summary>속성값을 Int64 로 읽고, 속성이 없거나 값이 비어 있으면 <c>ADefault</c> 를 반환.</summary>
    /// <remarks>주의: 비어 있지 않은 값에서 정수를 읽을 수 없으면 0 을 반환한다.</remarks>
    function GetAttrInt(const AName: string; ADefault: Int64 = 0): Int64;
    /// <summary>속성값을 Double 로 읽고, 속성이 없거나 값이 비어 있으면 <c>ADefault</c> 를 반환.</summary>
    /// <remarks>주의: 비어 있지 않은 값에서 실수를 읽을 수 없으면 0 을 반환한다.</remarks>
    function GetAttrDouble(const AName: string; ADefault: Double = 0): Double;
    /// <summary><c>AIndex</c> 번째 속성의 이름(0 기반, 문서 순서).</summary>
    /// <param name="AIndex">0 ~ <see cref="AttrCount"/>-1.</param>
    /// <returns>속성 이름. 범위를 벗어나면 빈 문자열.</returns>
    /// <remarks>주의: 이름을 모르는 채 속성을 <b>훑어야 할 때</b> 쓴다(다른 XML DOM 을 이 위로
    ///   옮길 때 필요). pugixml 은 앞으로만 순회하므로 매번 <c>AIndex</c> 까지 걸어간다 —
    ///   전체를 훑을 때 O(n²) 이므로 속성이 아주 많은 노드에서는 유의한다.</remarks>
    function AttrNameAt(AIndex: Integer): string;

    { 속성 write }
    /// <summary>지정한 이름의 속성을 찾아 문자열 값을 설정합니다. 속성이 없으면 추가합니다.</summary>
    procedure SetAttr(const AName, AValue: string);
    /// <summary>지정한 이름의 속성에 Int64 값을 문자열로 저장합니다. 속성이 없으면 추가합니다.</summary>
    procedure SetAttrInt(const AName: string; AValue: Int64);
    /// <summary>지정한 이름의 속성에 Double 값을 문자열로 저장합니다. 속성이 없으면 추가합니다.</summary>
    procedure SetAttrDouble(const AName: string; AValue: Double);
    /// <summary>지정한 이름의 속성을 삭제합니다. 해당 속성이나 현재 노드가 없으면 그대로 둡니다.</summary>
    procedure RemoveAttr(const AName: string);

    { 트리 수정 }
    /// <summary>자식 목록의 끝에 지정한 이름의 엘리먼트를 추가하고 반환합니다.</summary>
    function AppendChild(const AName: string): TSCXmlNode;
    /// <summary>자식 목록의 처음에 지정한 이름의 엘리먼트를 추가하고 반환합니다.</summary>
    function PrependChild(const AName: string): TSCXmlNode;
    /// <summary>현재 노드의 자식 <c>ASibling</c> 바로 뒤에 새 엘리먼트를 삽입하고 반환합니다.</summary>
    function InsertAfter(const AName: string; const ASibling: TSCXmlNode): TSCXmlNode;
    /// <summary>현재 노드의 자식 <c>ASibling</c> 바로 앞에 새 엘리먼트를 삽입하고 반환합니다.</summary>
    function InsertBefore(const AName: string; const ASibling: TSCXmlNode): TSCXmlNode;
    /// <summary>지정한 직계 자식과 그 하위 트리를 삭제합니다. 두 핸들 중 하나가 nil 이면 그대로 둡니다.</summary>
    procedure RemoveChild(const AChild: TSCXmlNode);

    { CDATA / 노드종류 생성 }
    /// <summary>
    ///   CDATA 섹션 자식을 추가하고 본문을 설정합니다.
    ///   본문에 종료자 <c>]]&gt;</c> 가 포함되면 호출측이 여러 CDATA 로 분할해야 합니다(라이브러리는 그대로 기록).
    /// </summary>
    /// <param name="AText">CDATA 본문</param>
    /// <returns>생성된 CDATA 노드</returns>
    /// <exception cref="ESCXmlError">현재 노드가 null 이거나 생성 실패 시</exception>
    function AppendCData(const AText: string): TSCXmlNode;

    /// <summary>
    ///   주석(comment) 자식을 추가하고 본문을 설정합니다.
    /// </summary>
    /// <param name="AText">주석 본문</param>
    /// <returns>생성된 comment 노드</returns>
    /// <exception cref="ESCXmlError">현재 노드가 null 이거나 생성 실패 시</exception>
    function AppendComment(const AText: string): TSCXmlNode;

    /// <summary>
    ///   PCDATA(일반 텍스트) 자식을 추가하고 본문을 설정합니다.
    /// </summary>
    /// <param name="AText">텍스트 본문</param>
    /// <returns>생성된 pcdata 노드</returns>
    /// <exception cref="ESCXmlError">현재 노드가 null 이거나 생성 실패 시</exception>
    function AppendPCData(const AText: string): TSCXmlNode;

    /// <summary>
    ///   노드의 raw 값(cdata/pcdata/comment/pi 본문)을 설정합니다. element 의 <c>Text</c> 와 구분됩니다.
    /// </summary>
    /// <param name="AValue">설정할 raw 값</param>
    /// <exception cref="ESCXmlError">현재 노드가 null 이거나 설정 실패 시</exception>
    procedure SetValue(const AValue: string);

    /// <summary>
    ///   노드의 raw 값(cdata/pcdata/comment/pi 본문)을 반환합니다.
    /// </summary>
    function GetValue: string;

    { XPath (현재 노드를 컨텍스트로) }
    /// <summary>현재 노드에서 XPath 로 찾은 첫 일치 항목을 노드로 반환합니다. 일치 항목이 없거나 평가에 실패하면 null 노드를 반환합니다.</summary>
    /// <remarks>주의: 첫 일치 항목이 속성이면 null 노드를 반환합니다.</remarks>
    function XPathNode(const AExpr: string): TSCXmlNode;
    /// <summary>현재 노드에서 XPath 로 찾은 결과를 노드 배열로 반환합니다. 일치 항목이 없거나 평가에 실패하면 빈 배열을 반환합니다.</summary>
    /// <remarks>주의: XPath 결과에 포함된 속성은 배열에서 null 노드로 나타납니다.</remarks>
    function XPathNodes(const AExpr: string): TArray<TSCXmlNode>;
    /// <summary>현재 노드에서 XPath 식을 평가해 문자열로 반환합니다. 평가에 실패하면 빈 문자열을 반환합니다.</summary>
    function XPathString(const AExpr: string): string;
    /// <summary>현재 노드에서 XPath 식을 평가해 Double 값으로 반환합니다. 식의 평가에 실패하면 0 을 반환합니다.</summary>
    function XPathNumber(const AExpr: string): Double;
    /// <summary>현재 노드에서 XPath 식을 평가해 Boolean 값으로 반환합니다. 평가에 실패하면 False 를 반환합니다.</summary>
    function XPathBool(const AExpr: string): Boolean;

    /// <summary>현재 노드에 직접 붙은 XML 속성 수.</summary>
    property AttrCount: Integer read GetAttrCount;
    /// <summary>텍스트 등 모든 종류를 포함한 직계 자식 노드 수.</summary>
    property ChildCount: Integer read GetChildCount;
    /// <summary>자식 목록의 첫 노드. 자식이 없으면 null 노드.</summary>
    property FirstChild: TSCXmlNode read GetFirstChild;
    /// <summary>네이티브 API 에 전달할 노드 핸들. 소유권 없음.</summary>
    property Handle: HXmlNode read FHandle;
    /// <summary>직계 자식 노드와 그 하위 트리를 문서 순서로 직렬화한 XML 문자열.</summary>
    property InnerXml: string read GetInnerXml;
    /// <summary>노드 핸들이 nil 이 아닌지 확인.</summary>
    /// <remarks>주의: 삭제된 노드나 해제된 문서의 핸들도 True 를 반환할 수 있다.</remarks>
    property IsValid: Boolean read GetIsValid;
    /// <summary>현재 노드의 XML 종류. 핸들이 nil 이면 <c>xnkNull</c>.</summary>
    property Kind: TSCXmlNodeKind read GetKind;
    /// <summary>자식 목록의 마지막 노드. 자식이 없으면 null 노드.</summary>
    property LastChild: TSCXmlNode read GetLastChild;
    /// <summary>엘리먼트명 등 노드에 부여된 이름을 읽거나 변경. 이름이 없는 노드에서 읽으면 빈 문자열.</summary>
    property Name: string read GetName write SetName;
    /// <summary>같은 부모 아래에서 바로 뒤에 있는 노드. 뒤에 노드가 없으면 null 노드.</summary>
    property NextSibling: TSCXmlNode read GetNextSibling;
    /// <summary>현재 노드를 직접 포함하는 부모 노드. 부모가 없으면 null 노드.</summary>
    property Parent: TSCXmlNode read GetParent;
    /// <summary>같은 부모 아래에서 바로 앞에 있는 노드. 앞에 노드가 없으면 null 노드.</summary>
    property PrevSibling: TSCXmlNode read GetPrevSibling;
    /// <summary>PCDATA 또는 CDATA 노드 자체의 텍스트나 첫 직계 텍스트 자식의 값을 읽거나 변경.</summary>
    /// <remarks>엘리먼트에 텍스트 자식이 없을 때 값을 쓰면 PCDATA 자식을 추가한다.</remarks>
    property Text: string read GetText write SetText;
  end;

  /// <summary>
  ///   XML 문서 인터페이스. 참조 카운트로 수명 관리.
  /// </summary>
  ISCXMLDocument = interface
    ['{8A1F0F2C-3F6E-4E2C-9A1B-7B0F4C1A2D11}']
    /// <summary>최상위 노드들을 담는 문서 노드를 반환.</summary>
    function  GetDocumentNode: TSCXmlNode;
    /// <summary>네이티브 API 에 전달할 문서 핸들을 반환. 소유권은 문서에 있음.</summary>
    function  GetHandle: HXmlDoc;
    /// <summary>네이티브 문서에 기록된 오류 메시지를 반환. 기록된 메시지가 없으면 빈 문자열.</summary>
    function  GetLastError: string;
    /// <summary>문서 노드 아래 첫 엘리먼트를 반환. 엘리먼트가 없으면 null 노드.</summary>
    function  GetRoot: TSCXmlNode;

    /// <summary>기존 문서를 해제하고 빈 문서를 생성. 기존 문서의 노드 핸들도 무효화.</summary>
    procedure Clear;
    /// <summary>바이트 배열에서 XML 로드. BOM 이 없으면 UTF-8 로 읽고, 배열이 비어 있으면 문서를 초기화.</summary>
    procedure LoadFromBytes(const ABytes: TBytes);
    /// <summary>지정한 파일에서 XML 로드. 파일 읽기나 파싱 실패 시 <c>ESCXmlError</c>.</summary>
    procedure LoadFromFile(const AFileName: string);
    /// <summary>스트림의 현재 위치부터 끝까지 XML 로드. 남은 데이터가 없으면 문서를 초기화.</summary>
    procedure LoadFromStream(AStream: TStream);
    /// <summary>문자열을 파싱해 문서에 로드. 파싱 실패 시 <c>ESCXmlError</c>.</summary>
    procedure LoadFromString(const AXml: string);
    /// <summary>XML 을 BOM 이 포함된 바이트 배열로 직렬화. <c>xeAuto</c> 는 UTF-8 로 취급.</summary>
    function  SaveToBytes(AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]): TBytes;
    /// <summary>지정한 인코딩과 서식으로 XML 파일 저장. 실패 시 <c>ESCXmlError</c>.</summary>
    procedure SaveToFile(const AFileName: string; AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]);
    /// <summary>스트림의 현재 위치에 BOM 을 포함한 XML 바이트를 기록. <c>xeAuto</c> 는 UTF-8 로 취급.</summary>
    procedure SaveToStream(AStream: TStream; AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]);
    /// <summary>지정한 서식으로 문서를 UTF-16 문자열로 직렬화.</summary>
    function  SaveToString(AOptions: TSCXmlSaveOptions = [xsoIndent]): string;
    /// <summary>문서를 지정한 XSD 파일로 검증합니다. 검증을 통과하면 True, 스키마 위반이나 오류가 있으면 False 를 반환합니다.</summary>
    function  ValidateSchema(const AXsdPath: string): Boolean;
    /// <summary>문서를 전달받은 XSD 문자열로 검증합니다. 검증을 통과하면 True, 스키마 위반이나 오류가 있으면 False 를 반환합니다.</summary>
    function  ValidateSchemaText(const AXsdText: string): Boolean;

    /// <summary>최상위 노드들을 담는 문서 노드.</summary>
    property DocumentNode: TSCXmlNode read GetDocumentNode;
    /// <summary>네이티브 API 에 전달할 문서 핸들. 소유권은 문서에 있음.</summary>
    property Handle: HXmlDoc read GetHandle;
    /// <summary>네이티브 문서에 기록된 오류 메시지. 기록된 메시지가 없으면 빈 문자열.</summary>
    property LastError: string read GetLastError;
    /// <summary>문서 노드 아래 첫 엘리먼트. 엘리먼트가 없으면 null 노드.</summary>
    property Root: TSCXmlNode read GetRoot;
  end;

  /// <summary>
  ///   XML 문서. opaque <c>HXmlDoc</c> 소유자. <c>ISCXMLDocument</c> 구현.
  /// </summary>
  TSCXMLDocument = class(TInterfacedObject, ISCXMLDocument)
  strict private
    FHandle: HXmlDoc;

    function FlagsOf(AOptions: TSCXmlSaveOptions): Integer;
    function GetDocumentNode: TSCXmlNode;
    function GetHandle: HXmlDoc;
    function GetLastError: string;
    function GetRoot: TSCXmlNode;
  public
    constructor Create;
    destructor Destroy; override;

    /// <summary>
    ///   새 문서 인스턴스를 인터페이스로 반환(DI 친화).
    /// </summary>
    class function New: ISCXMLDocument; static;

    /// <summary>
    ///   모든 내용을 비우고 새 문서로 초기화.
    /// </summary>
    procedure Clear;
    /// <summary>
    ///   바이트 배열에서 XML 로드. BOM 자동 감지, 없으면 UTF-8.
    /// </summary>
    procedure LoadFromBytes(const ABytes: TBytes);
    /// <summary>
    ///   파일에서 XML 로드. 실패 시 <c>ESCXmlError</c>.
    /// </summary>
    procedure LoadFromFile(const AFileName: string);
    /// <summary>
    ///   스트림에서 XML 로드(현재 위치 ~ 끝). BOM 자동 감지(UTF-8/16 LE/BE), 없으면 UTF-8.
    /// </summary>
    procedure LoadFromStream(AStream: TStream);
    /// <summary>
    ///   문자열에서 XML 파싱. 실패 시 <c>ESCXmlError</c>(메시지 = <c>LastError</c>).
    /// </summary>
    procedure LoadFromString(const AXml: string);
    /// <summary>
    ///   바이트 배열로 직렬화(BOM 포함).
    /// </summary>
    function SaveToBytes(AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]): TBytes;
    /// <summary>
    ///   파일로 저장. 실패 시 <c>ESCXmlError</c>.
    /// </summary>
    procedure SaveToFile(const AFileName: string; AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]);
    /// <summary>
    ///   스트림으로 직렬화. <c>AEncoding=xeUtf8/Utf16</c>(BOM 포함), <c>xeAuto</c>는 UTF-8 로 취급.
    /// </summary>
    procedure SaveToStream(AStream: TStream; AEncoding: TSCXmlEncoding = xeUtf8; AOptions: TSCXmlSaveOptions = [xsoIndent]);
    /// <summary>
    ///   문자열로 직렬화(인메모리 UTF-16).
    /// </summary>
    function SaveToString(AOptions: TSCXmlSaveOptions = [xsoIndent]): string;

    /// <summary>
    ///   문서를 XSD 스키마 파일로 검증합니다(libxml2 백엔드, serialize-then-validate).
    /// </summary>
    /// <param name="AXsdPath">XSD 스키마 파일 경로</param>
    /// <returns>스키마에 합격하면 True, 위반/오류면 False(상세는 <c>LastError</c>)</returns>
    function ValidateSchema(const AXsdPath: string): Boolean;
    /// <summary>
    ///   문서를 XSD 스키마 문자열로 검증합니다.
    /// </summary>
    /// <param name="AXsdText">XSD 스키마 텍스트</param>
    /// <returns>스키마에 합격하면 True, 위반/오류면 False(상세는 <c>LastError</c>)</returns>
    function ValidateSchemaText(const AXsdText: string): Boolean;

    /// <summary>
    ///   sc_xml.dll 버전 ('M.m.p').
    /// </summary>
    class function Version: string; static;

    /// <summary>최상위 노드들을 담는 문서 노드.</summary>
    property DocumentNode: TSCXmlNode read GetDocumentNode;
    /// <summary>네이티브 API 에 전달할 문서 핸들. 소유권은 문서에 있음.</summary>
    property Handle: HXmlDoc read FHandle;
    /// <summary>네이티브 문서에 기록된 오류 메시지. 기록된 메시지가 없으면 빈 문자열.</summary>
    property LastError: string read GetLastError;
    /// <summary>문서 노드 아래 첫 엘리먼트. 엘리먼트가 없으면 null 노드.</summary>
    property Root: TSCXmlNode read GetRoot;
  end;

implementation

{$REGION 'uses'}
uses
  System.Math,
  System.RegularExpressions,
  SCEncoding,
  SCJson,
  SCJsonHelpers,
  SCLang;
{$ENDREGION}

{$REGION 'low-level helpers'}

type
  TProcBuf = reference to procedure(ABuf: PWideChar; ALen: Integer);
  TFuncBuf = reference to function(ABuf: PWideChar; ALen: Integer): Integer;

/// <summary>
///   버퍼 채움형(반환값 없음) 호출 결과를 문자열로 수집.
///     끝 2 WideChar 가 모두 #0 이 아니면 잘림으로 간주, 크기를 2 배씩 키워 재시도.
/// </summary>
function CollectProc(const AProc: TProcBuf): string;
const
  CMaxCap = 1 shl 22;  // 4M WideChar 가드
var
  LBuf: TArray<WideChar>;
  LCap, LLen: Integer;
begin
  LCap := 256;
  while LCap <= CMaxCap do
  begin
    SetLength(LBuf, LCap);
    FillChar(LBuf[0], LCap * SizeOf(WideChar), 0);
    AProc(@LBuf[0], LCap);
    if (LBuf[LCap - 1] = #0) then
    begin
      LLen := 0;
      while (LLen < LCap) and (LBuf[LLen] <> #0) do
        Inc(LLen);

      SetLength(Result, LLen);
      if LLen > 0 then
        Move(LBuf[0], Result[Low(string)], LLen * SizeOf(WideChar));
      Exit;

    end;
    LCap := LCap * 2;
  end;

  Result := '';
end;

/// <summary>
///   크기 반환형(<c>Integer</c>: 필요 길이) 호출. 한 번에 충분히 받기 위해
///     먼저 (nil, 0) 으로 길이 질의, 그 후 본 버퍼 호출.
/// </summary>
function CollectFunc(const AFunc: TFuncBuf): string;
const
  MAX_COLLECT_LEN = 256 * 1024 * 1024;   // 256M WideChar — 무상한 할당/LNeed+1 오버플로 방어
var
  LNeed: Integer;
  LLen: Integer;
  LBuf: TArray<WideChar>;
begin
  LNeed := AFunc(nil, 0);
  if LNeed <= 0 then
    Exit('');

  { 손상/조작 입력이 비정상적으로 큰 길이를 반환하면 OOM DoS·정수 오버플로가 되므로 상한을 둔다. }
  if LNeed > MAX_COLLECT_LEN then
    LNeed := MAX_COLLECT_LEN;

  SetLength(LBuf, LNeed + 1);
  FillChar(LBuf[0], (LNeed + 1) * SizeOf(WideChar), 0);
  AFunc(@LBuf[0], LNeed + 1);

  // 네이티브가 반환하는 필요 길이는 널 종단을 포함하는 버퍼 크기일 수 있어
  // LNeed 를 그대로 쓰면 끝에 #0 이 딸려온다. XML 텍스트엔 #0 이 올 수 없으므로
  // 첫 #0 위치까지를 실제 길이로 삼는다(CollectProc 와 동일 방식)
  LLen := 0;
  while (LLen < LNeed) and (LBuf[LLen] <> #0) do
    Inc(LLen);

  SetLength(Result, LLen);
  if LLen > 0 then
    Move(LBuf[0], Result[Low(string)], LLen * SizeOf(WideChar));
end;

function NodeKindOf(AValue: Integer): TSCXmlNodeKind;
begin
  case AValue of
    SCXML_NODE_DOCUMENT:
      Result := xnkDocument;
    SCXML_NODE_ELEMENT:
      Result := xnkElement;
    SCXML_NODE_PCDATA:
      Result := xnkPCData;
    SCXML_NODE_CDATA:
      Result := xnkCData;
    SCXML_NODE_COMMENT:
      Result := xnkComment;
    SCXML_NODE_PI:
      Result := xnkPI;
    SCXML_NODE_DECLARATION:
      Result := xnkDeclaration;
  else
    Result := xnkNull;
  end;
end;

{$ENDREGION}

{$REGION 'TSCXmlNode'}

class function TSCXmlNode.FromHandle(AHandle: HXmlNode): TSCXmlNode;
begin
  Result.FHandle := AHandle;
end;

function TSCXmlNode.IsAssigned: Boolean;
begin
  Result := GetIsValid;
end;

function TSCXmlNode.GetIsValid: Boolean;
begin
  Result := (FHandle <> nil) and (SCXML_NodeValid(FHandle) <> 0);
end;

function TSCXmlNode.GetKind: TSCXmlNodeKind;
begin
  if FHandle = nil then
    Exit(xnkNull);

  Result := NodeKindOf(SCXML_NodeType(FHandle));
end;

function TSCXmlNode.GetChildCount: Integer;
begin
  if FHandle = nil then
    Exit(0);

  Result := SCXML_ChildCount(FHandle);
end;

function TSCXmlNode.GetAttrCount: Integer;
begin
  if FHandle = nil then
    Exit(0);

  Result := SCXML_AttrCount(FHandle);
end;

function TSCXmlNode.AttrNameAt(AIndex: Integer): string;
var
  LHandle: HXmlNode;
begin
  if (FHandle = nil) or (AIndex < 0) then
    Exit('');

  LHandle := FHandle;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_AttrNameAt(LHandle, AIndex, ABuf, ALen);
    end
  );
end;

function TSCXmlNode.GetName: string;
var
  LHandle: HXmlNode;
begin
  if FHandle = nil then
    Exit('');

  LHandle := FHandle;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_NodeName(LHandle, ABuf, ALen);
    end
  );
end;

function TSCXmlNode.GetText: string;
var
  LHandle: HXmlNode;
begin
  if FHandle = nil then
    Exit('');

  LHandle := FHandle;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_NodeText(LHandle, ABuf, ALen);
    end
  );
end;

function TSCXmlNode.GetInnerXml: string;
var
  LHandle: HXmlNode;
begin
  if FHandle = nil then
    Exit('');

  LHandle := FHandle;
  Result := CollectFunc(
    function(ABuf: PWideChar; ALen: Integer): Integer
    begin
      Result := SCXML_InnerXml(LHandle, ABuf, ALen);
    end
  );
end;

procedure TSCXmlNode.SetName(const AValue: string);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetName: null node');

  if SCXML_SetNodeName(FHandle, PWideChar(AValue)) <> SCXML_OK then
    raise ESCXmlError.CreateFmt('SetName(%s) failed', [AValue]);
end;

procedure TSCXmlNode.SetText(const AValue: string);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetText: null node');

  if SCXML_SetNodeText(FHandle, PWideChar(AValue)) <> SCXML_OK then
    raise ESCXmlError.Create('SetText failed');
end;

function TSCXmlNode.GetParent: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_Parent(FHandle);
end;

function TSCXmlNode.GetFirstChild: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_FirstChild(FHandle);
end;

function TSCXmlNode.GetLastChild: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_LastChild(FHandle);
end;

function TSCXmlNode.GetNextSibling: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_NextSibling(FHandle);
end;

function TSCXmlNode.GetPrevSibling: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_PrevSibling(FHandle);
end;

function TSCXmlNode.Child(const AName: string): TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_Child(FHandle, PWideChar(AName));
end;

function TSCXmlNode.HasAttr(const AName: string): Boolean;
var
  LValue: string;
begin
  if FHandle = nil then
    Exit(False);

  // 별도 Has API 가 없어 빈값 + 기본 sentinel 로 판단하는 대신 GetAttr 결과 길이로 판정 불가 →
  // 안전하게 두 개의 sentinel 로 비교
  LValue := GetAttr(AName, #1);
  if LValue = #1 then
  begin
    LValue := GetAttr(AName, #2);
    Result := LValue <> #2;
  end
  else
    Result := True;
end;

function TSCXmlNode.GetAttr(const AName, ADefault: string): string;
var
  LHandle: HXmlNode;
  LName: string;
  LResult: string;
begin
  if FHandle = nil then
    Exit(ADefault);

  LHandle := FHandle;
  LName := AName;
  LResult := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_GetAttr(LHandle, PWideChar(LName), ABuf, ALen);
    end
  );

  if LResult = '' then
    Result := ADefault
  else
    Result := LResult;
end;

function TSCXmlNode.GetAttrInt(const AName: string; ADefault: Int64): Int64;
begin
  if FHandle = nil then
  begin
    Exit(ADefault);
  end;

  if not HasAttr(AName) then
  begin
    Exit(ADefault);
  end;

  Result := SCXML_GetAttrInt(FHandle, PWideChar(AName));
end;

function TSCXmlNode.GetAttrDouble(const AName: string; ADefault: Double): Double;
begin
  if FHandle = nil then
    Exit(ADefault);

  if not HasAttr(AName) then
    Exit(ADefault);

  Result := SCXML_GetAttrDouble(FHandle, PWideChar(AName));
end;

procedure TSCXmlNode.SetAttr(const AName, AValue: string);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetAttr: null node');

  if SCXML_SetAttr(FHandle, PWideChar(AName), PWideChar(AValue)) <> SCXML_OK then
    raise ESCXmlError.CreateFmt('SetAttr(%s) failed', [AName]);
end;

procedure TSCXmlNode.SetAttrInt(const AName: string; AValue: Int64);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetAttrInt: null node');
  if SCXML_SetAttrInt(FHandle, PWideChar(AName), AValue) <> SCXML_OK then
    raise ESCXmlError.CreateFmt('SetAttrInt(%s) failed', [AName]);
end;

procedure TSCXmlNode.SetAttrDouble(const AName: string; AValue: Double);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetAttrDouble: null node');

  if SCXML_SetAttrDouble(FHandle, PWideChar(AName), AValue) <> SCXML_OK then
    raise ESCXmlError.CreateFmt('SetAttrDouble(%s) failed', [AName]);
end;

procedure TSCXmlNode.RemoveAttr(const AName: string);
begin
  if FHandle = nil then
    Exit;

  SCXML_RemoveAttr(FHandle, PWideChar(AName));
end;

function TSCXmlNode.AppendChild(const AName: string): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('AppendChild: null parent');
  Result.FHandle := SCXML_AppendChild(FHandle, PWideChar(AName));
  if Result.FHandle = nil then
    raise ESCXmlError.CreateFmt('AppendChild(%s) failed', [AName]);
end;

function TSCXmlNode.PrependChild(const AName: string): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('PrependChild: null parent');

  Result.FHandle := SCXML_PrependChild(FHandle, PWideChar(AName));
  if Result.FHandle = nil then
    raise ESCXmlError.CreateFmt('PrependChild(%s) failed', [AName]);
end;

function TSCXmlNode.InsertAfter(const AName: string; const ASibling: TSCXmlNode): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('InsertAfter: null parent');

  Result.FHandle := SCXML_InsertAfter(FHandle, PWideChar(AName), ASibling.FHandle);
  if Result.FHandle = nil then
    raise ESCXmlError.CreateFmt('InsertAfter(%s) failed', [AName]);
end;

function TSCXmlNode.InsertBefore(const AName: string; const ASibling: TSCXmlNode): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('InsertBefore: null parent');

  Result.FHandle := SCXML_InsertBefore(FHandle, PWideChar(AName), ASibling.FHandle);
  if Result.FHandle = nil then
    raise ESCXmlError.CreateFmt('InsertBefore(%s) failed', [AName]);
end;

procedure TSCXmlNode.RemoveChild(const AChild: TSCXmlNode);
begin
  if (FHandle = nil) or (AChild.FHandle = nil) then
    Exit;

  if SCXML_RemoveChild(FHandle, AChild.FHandle) <> SCXML_OK then
    raise ESCXmlError.Create('RemoveChild failed');
end;

function TSCXmlNode.AppendCData(const AText: string): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('AppendCData: null parent');

  Result.FHandle := SCXML_AppendChildKind(FHandle, SCXML_NODE_CDATA);
  if Result.FHandle = nil then
    raise ESCXmlError.Create('AppendCData failed');

  Result.SetValue(AText);
end;

function TSCXmlNode.AppendComment(const AText: string): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('AppendComment: null parent');

  Result.FHandle := SCXML_AppendChildKind(FHandle, SCXML_NODE_COMMENT);
  if Result.FHandle = nil then
    raise ESCXmlError.Create('AppendComment failed');

  Result.SetValue(AText);
end;

function TSCXmlNode.AppendPCData(const AText: string): TSCXmlNode;
begin
  if FHandle = nil then
    raise ESCXmlError.Create('AppendPCData: null parent');

  Result.FHandle := SCXML_AppendChildKind(FHandle, SCXML_NODE_PCDATA);
  if Result.FHandle = nil then
    raise ESCXmlError.Create('AppendPCData failed');

  Result.SetValue(AText);
end;

procedure TSCXmlNode.SetValue(const AValue: string);
begin
  if FHandle = nil then
    raise ESCXmlError.Create('SetValue: null node');

  if SCXML_SetValue(FHandle, PWideChar(AValue)) <> SCXML_OK then
    raise ESCXmlError.Create('SetValue failed');
end;

function TSCXmlNode.GetValue: string;
var
  LHandle: HXmlNode;
begin
  if FHandle = nil then
    Exit('');

  LHandle := FHandle;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_NodeValueRaw(LHandle, ABuf, ALen);
    end);
end;

function TSCXmlNode.XPathNode(const AExpr: string): TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_XPathNode(FHandle, PWideChar(AExpr));
end;

function TSCXmlNode.XPathNodes(const AExpr: string): TArray<TSCXmlNode>;
const
  CMaxCap = 1 shl 22;  // 4M WideChar 가드
var
  LBuf: TArray<WideChar>;
  LCap, LMatched, I: Integer;
  LJson: string;
  LArr: TJsonArray;
  LRaw: Int64;
begin
  SetLength(Result, 0);
  if FHandle = nil then
    Exit;

  // 반환값은 매칭 수(글자 수 아님) — 끝 #0 검사로 잘림 판정 후 2배 grow
  LCap := 1024;
  var LFit := False;
  while LCap <= CMaxCap do
  begin
    SetLength(LBuf, LCap);
    FillChar(LBuf[0], LCap * SizeOf(WideChar), 0);
    LMatched := SCXML_XPathNodes(FHandle, PWideChar(AExpr), @LBuf[0], LCap);
    if LMatched <= 0 then
      Exit;

    if LBuf[LCap - 1] = #0 then
    begin
      LFit := True;
      Break;
    end;

    LCap := LCap * 2;
  end;

  // 4M WideChar 를 넘는 결과는 널종료를 보장할 수 없어 PWideChar 읽기가 버퍼 밖(힙 범위초과)으로
  // 나갈 수 있다. fit 하지 못했으면 안전하게 포기한다.
  if not LFit then
    Exit;

  LJson := PWideChar(@LBuf[0]);
  if LJson = '' then
    Exit;

  { 네이티브가 준 핸들 배열이다 — 깨져 있으면 빈 목록으로 둔다. }
  LArr := TSCJsonHelper.TryParseArr(LJson);
  if not Assigned(LArr) then
  begin
    Exit;
  end;

  try
    SetLength(Result, LArr.Count);
    for I := 0 to LArr.Count - 1 do
    begin
      LRaw := LArr.L[I];
      Result[I].FHandle := HXmlNode(NativeUInt(LRaw));
    end;
  finally
    LArr.Free;
  end;
end;

function TSCXmlNode.XPathString(const AExpr: string): string;
var
  LHandle: HXmlNode;
  LExpr: string;
begin
  if FHandle = nil then
  begin
    Exit('');
  end;

  LHandle := FHandle;
  LExpr := AExpr;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_XPathString(LHandle, PWideChar(LExpr), ABuf, ALen);
    end
  );
end;

function TSCXmlNode.XPathNumber(const AExpr: string): Double;
begin
  if FHandle = nil then
    Exit(0);

  Result := SCXML_XPathNumber(FHandle, PWideChar(AExpr));
end;

function TSCXmlNode.XPathBool(const AExpr: string): Boolean;
begin
  if FHandle = nil then
    Exit(False);

  Result := SCXML_XPathBool(FHandle, PWideChar(AExpr)) <> 0;
end;

{$ENDREGION}

{$REGION 'TSCXMLDocument'}

constructor TSCXMLDocument.Create;
begin
  inherited Create;

  FHandle := SCXML_Create;
  if FHandle = nil then
    raise ESCXmlError.Create(SRes(@SXmlCreateFailed));
end;

class function TSCXMLDocument.New: ISCXMLDocument;
begin
  Result := TSCXMLDocument.Create;
end;

function TSCXMLDocument.GetHandle: HXmlDoc;
begin
  Result := FHandle;
end;

destructor TSCXMLDocument.Destroy;
begin
  if FHandle <> nil then
  begin
    SCXML_Destroy(FHandle);
    FHandle := nil;
  end;
  inherited;
end;

procedure TSCXMLDocument.Clear;
begin
  if FHandle <> nil then
    SCXML_Destroy(FHandle);

  FHandle := SCXML_Create;
  if FHandle = nil then
    raise ESCXmlError.Create('Clear: SCXML_Create failed');
end;

function TSCXMLDocument.GetLastError: string;
var
  LHandle: HXmlDoc;
begin
  if FHandle = nil then
    Exit('');

  LHandle := FHandle;
  Result := CollectProc(
    procedure(ABuf: PWideChar; ALen: Integer)
    begin
      SCXML_GetLastError(LHandle, ABuf, ALen);
    end
  );
end;

procedure TSCXMLDocument.LoadFromString(const AXml: string);
var
  LRc: Integer;
begin
  if FHandle = nil then
    raise ESCXmlError.Create(SRes(@SXmlDocumentHandleMissing));

  LRc := SCXML_ParseString(FHandle, PWideChar(AXml));
  if LRc <> SCXML_OK then
    raise ESCXmlError.Create(SRes(@SXmlParseFailed, [LRc, GetLastError]));
end;

{ BOM 없는 XML 의 인코딩 — XML 1.0 부록 F 의 순서: UTF-16(첫 '<' 의 바이트 모양), 그다음 선언의 encoding.
  선언이 없거나 모르는 이름이면 nil(호출자가 UTF-8 로 읽는다). 돌려준 인코딩은 호출자가 해제한다(표준 인스턴스가 아니면). }
function XmlDeclaredEncoding(const ABytes: TBytes): TEncoding;
begin
  Result := nil;
  if (Length(ABytes) >= 2) and (ABytes[0] = Ord('<')) and (ABytes[1] = 0) then
  begin
    Exit(TEncoding.Unicode);
  end;

  if (Length(ABytes) >= 2) and (ABytes[0] = 0) and (ABytes[1] = Ord('<')) then
  begin
    Exit(TEncoding.BigEndianUnicode);
  end;

  // 선언은 ASCII 범위다 — 앞부분만 1바이트씩 읽어 encoding 값을 찾는다.
  var LHead := TEncoding.ANSI.GetString(ABytes, 0, Min(Length(ABytes), 200));
  var LEnd := Pos('?>', LHead);
  if not LHead.StartsWith('<?xml') or (LEnd = 0) then
  begin
    Exit;
  end;

  var LMatch := TRegEx.&Match(Copy(LHead, 1, LEnd), 'encoding\s*=\s*["'']([A-Za-z0-9._:-]+)["'']');
  if not LMatch.Success or SameText(LMatch.Groups[1].Value, 'UTF-8') then
  begin
    Exit;
  end;

  try
    Result := TEncoding.GetEncoding(LMatch.Groups[1].Value);
  except
    on EEncodingError do
      Result := nil;
  end;
end;

procedure TSCXMLDocument.LoadFromBytes(const ABytes: TBytes);
begin
  if Length(ABytes) = 0 then
  begin
    Clear;
    Exit;
  end;

  { 주의: BOM 이 없으면 선언의 encoding 을 따른다 — 무조건 UTF-8 로 읽으면 「encoding="EUC-KR"」 문서의 한글이 전부
    U+FFFD 로 깨졌다. BOM 판별은 SCEncoding 이 한다(UTF-32 포함). }
  var LBomLen: Integer;
  var LEnc := TSCEncoding.DetectWithBomLength(ABytes, LBomLen);
  var LOwned: TEncoding := nil;
  if LBomLen = 0 then
  begin
    LOwned := XmlDeclaredEncoding(ABytes);
    if TEncoding.IsStandardEncoding(LOwned) then
    begin
      LEnc := LOwned;
      LOwned := nil;
    end
    else
    if LOwned <> nil then
    begin
      LEnc := LOwned;
    end
    else
    begin
      LEnc := TEncoding.UTF8;
    end;
  end;

  try
    LoadFromString(LEnc.GetString(ABytes, LBomLen, Length(ABytes) - LBomLen));
  finally
    LOwned.Free;
  end;
end;

procedure TSCXMLDocument.LoadFromStream(AStream: TStream);
var
  LBytes: TBytes;
  LSize: Int64;
begin
  LSize := AStream.Size - AStream.Position;
  if LSize <= 0 then
  begin
    Clear;
    Exit;
  end;

  SetLength(LBytes, LSize);
  AStream.ReadBuffer(LBytes[0], LSize);
  LoadFromBytes(LBytes);
end;

procedure TSCXMLDocument.LoadFromFile(const AFileName: string);
var
  LRc: Integer;
begin
  if FHandle = nil then
    raise ESCXmlError.Create(SRes(@SXmlDocumentHandleMissing));

  LRc := SCXML_LoadFile(FHandle, PWideChar(AFileName));
  if LRc <> SCXML_OK then
    raise ESCXmlError.Create(SRes(@SXmlFileLoadFailed,
      [LRc, AFileName, GetLastError]));
end;

function TSCXMLDocument.FlagsOf(AOptions: TSCXmlSaveOptions): Integer;
begin
  Result := 0;

  if xsoIndent in AOptions then
    Result := Result or SCXML_FORMAT_INDENT;

  if xsoRaw in AOptions then
    Result := Result or SCXML_FORMAT_RAW;

  if xsoNoDecl in AOptions then
    Result := Result or SCXML_FORMAT_NO_DECL;
end;

procedure TSCXMLDocument.SaveToFile(const AFileName: string; AEncoding: TSCXmlEncoding; AOptions: TSCXmlSaveOptions);
const
  CEnc: array[TSCXmlEncoding] of Integer = (
    SCXML_ENCODING_AUTO,
    SCXML_ENCODING_UTF8,
    SCXML_ENCODING_UTF16
  );
var
  LRc: Integer;
begin
  if FHandle = nil then
    raise ESCXmlError.Create(SRes(@SXmlDocumentHandleMissing));

  LRc := SCXML_SaveFile(FHandle, PWideChar(AFileName), CEnc[AEncoding], FlagsOf(AOptions));
  if LRc <> SCXML_OK then
    raise ESCXmlError.Create(SRes(@SXmlFileSaveFailed, [LRc, AFileName]));
end;

function TSCXMLDocument.SaveToString(AOptions: TSCXmlSaveOptions): string;
var
  LHandle: HXmlDoc;
  LFlags: Integer;
begin
  LHandle := FHandle;
  LFlags := FlagsOf(AOptions);
  Result := CollectFunc(
    function(ABuf: PWideChar; ALen: Integer): Integer
    begin
      Result := SCXML_SaveString(LHandle, ABuf, ALen, LFlags);
    end
  );
end;

function TSCXMLDocument.SaveToBytes(AEncoding: TSCXmlEncoding; AOptions: TSCXmlSaveOptions): TBytes;
var
  LText: string;
  LEnc: TEncoding;
  LBom, LBody: TBytes;
begin
  LText := SaveToString(AOptions);
  case AEncoding of
    xeUtf16: LEnc := TEncoding.Unicode;       // UTF-16 LE
  else
    LEnc := TEncoding.UTF8;
  end;

  LBom := LEnc.GetPreamble;
  LBody := LEnc.GetBytes(LText);
  SetLength(Result, Length(LBom) + Length(LBody));
  if Length(LBom) > 0 then
    Move(LBom[0], Result[0], Length(LBom));

  if Length(LBody) > 0 then
    Move(LBody[0], Result[Length(LBom)], Length(LBody));
end;

procedure TSCXMLDocument.SaveToStream(AStream: TStream; AEncoding: TSCXmlEncoding; AOptions: TSCXmlSaveOptions);
var
  LBytes: TBytes;
begin
  LBytes := SaveToBytes(AEncoding, AOptions);
  if Length(LBytes) > 0 then
    AStream.WriteBuffer(LBytes[0], Length(LBytes));
end;

function TSCXMLDocument.GetRoot: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_Root(FHandle);
end;

function TSCXMLDocument.GetDocumentNode: TSCXmlNode;
begin
  if FHandle = nil then
    Result.FHandle := nil
  else
    Result.FHandle := SCXML_DocumentNode(FHandle);
end;

function TSCXMLDocument.ValidateSchema(const AXsdPath: string): Boolean;
begin
  if FHandle = nil then
    Exit(False);

  Result := SCXML_ValidateSchema(FHandle, PWideChar(AXsdPath)) = SCXML_OK;
end;

function TSCXMLDocument.ValidateSchemaText(const AXsdText: string): Boolean;
begin
  if FHandle = nil then
    Exit(False);

  Result := SCXML_ValidateSchemaString(FHandle, PWideChar(AXsdText)) = SCXML_OK;
end;

class function TSCXMLDocument.Version: string;
var
  LVer: Integer;
begin
  LVer := SCXML_Version;
  Result := Format('%d.%d.%d', [LVer div 1000000, (LVer div 1000) mod 1000, LVer mod 1000]);
end;

{$ENDREGION}

end.
