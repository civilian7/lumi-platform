/// <summary>
///   sc_xml.dll Delphi import unit. pugixml 기반 XML 엔진.
/// </summary>
/// <remarks>
///   Opaque handle + stdcall + PWideChar. pugixml 1.15 WCHAR 모드.
///   XPath, DOM 탐색/수정, 파일/문자열 입출력 지원.
/// </remarks>
unit System.Xml.Api;

{$WARN SYMBOL_PLATFORM OFF}

interface

type
  /// <summary>
  ///   불투명 XML 문서 핸들
  /// </summary>
  HXmlDoc = type Pointer;
  /// <summary>
  ///   불투명 XML 노드 핸들 (경량, 소유권 없음)
  /// </summary>
  HXmlNode = type Pointer;

const
  XmlDll = 'sc_xml.dll';

  { 결과 코드 }
  SCXML_OK               =  0;
  SCXML_ERROR             = -1;
  SCXML_PARSE_ERROR       = -2;
  SCXML_FILE_ERROR        = -3;
  SCXML_XPATH_ERROR       = -4;
  SCXML_INVALID_HANDLE    = -5;
  SCXML_BUFFER_TOO_SMALL  = -6;

  { 노드 타입 }
  SCXML_NODE_NULL         = 0;
  SCXML_NODE_DOCUMENT     = 1;
  SCXML_NODE_ELEMENT      = 2;
  SCXML_NODE_PCDATA       = 3;
  SCXML_NODE_CDATA        = 4;
  SCXML_NODE_COMMENT      = 5;
  SCXML_NODE_PI           = 6;
  SCXML_NODE_DECLARATION  = 7;

  { 인코딩 }
  SCXML_ENCODING_AUTO  = 0;
  SCXML_ENCODING_UTF8  = 1;
  SCXML_ENCODING_UTF16 = 2;

  { 포맷 플래그 }
  SCXML_FORMAT_INDENT  = 1;
  SCXML_FORMAT_RAW     = 2;
  SCXML_FORMAT_NO_DECL = 4;

// ================================================================
//  Lifecycle
// ================================================================

/// <summary>
///   빈 XML 문서를 생성합니다.
/// </summary>
function SCXML_Create: HXmlDoc; stdcall; external XmlDll delayed;

/// <summary>
///   XML 문서를 해제합니다.
/// </summary>
procedure SCXML_Destroy(ADoc: HXmlDoc); stdcall; external XmlDll delayed;

// ================================================================
//  Parse / Load
// ================================================================

/// <summary>
///   문자열에서 XML을 파싱합니다.
/// </summary>
function SCXML_ParseString(ADoc: HXmlDoc; AXml: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   파일에서 XML을 로드합니다.
/// </summary>
function SCXML_LoadFile(ADoc: HXmlDoc; AFilePath: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   마지막 파싱 에러 메시지를 가져옵니다.
/// </summary>
procedure SCXML_GetLastError(ADoc: HXmlDoc; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

// ================================================================
//  Save / Serialize
// ================================================================

/// <summary>
///   문서를 파일로 저장합니다.
/// </summary>
function SCXML_SaveFile(ADoc: HXmlDoc; AFilePath: PWideChar; AEncoding, AFlags: Integer): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   문서를 문자열 버퍼로 직렬화합니다. 필요한 버퍼 크기를 반환합니다.
/// </summary>
function SCXML_SaveString(ADoc: HXmlDoc; ABuf: PWideChar; ABufLen: Integer; AFlags: Integer): Integer; stdcall; external XmlDll delayed;

// ================================================================
//  Navigation
// ================================================================

/// <summary>
///   루트 엘리먼트 노드를 반환합니다.
/// </summary>
function SCXML_Root(ADoc: HXmlDoc): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   문서 노드를 반환합니다.
/// </summary>
function SCXML_DocumentNode(ADoc: HXmlDoc): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   첫 번째 자식 노드.
/// </summary>
function SCXML_FirstChild(ANode: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   마지막 자식 노드.
/// </summary>
function SCXML_LastChild(ANode: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   다음 형제 노드.
/// </summary>
function SCXML_NextSibling(ANode: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   이전 형제 노드.
/// </summary>
function SCXML_PrevSibling(ANode: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   부모 노드.
/// </summary>
function SCXML_Parent(ANode: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   이름으로 자식 노드를 찾습니다.
/// </summary>
function SCXML_Child(ANode: HXmlNode; AName: PWideChar): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   노드 타입 (SCXML_NODE_*).
/// </summary>
function SCXML_NodeType(ANode: HXmlNode): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   노드 핸들이 유효한지 확인합니다.
/// </summary>
function SCXML_NodeValid(ANode: HXmlNode): Integer; stdcall; external XmlDll delayed;

// ================================================================
//  Node Properties (read)
// ================================================================

/// <summary>
///   노드 태그 이름.
/// </summary>
procedure SCXML_NodeName(ANode: HXmlNode; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

/// <summary>
///   노드 텍스트 내용.
/// </summary>
procedure SCXML_NodeText(ANode: HXmlNode; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

/// <summary>
///   내부 XML (자식 직렬화).
/// </summary>
function SCXML_InnerXml(ANode: HXmlNode; ABuf: PWideChar; ABufLen: Integer): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   속성 값 (이름으로).
/// </summary>
procedure SCXML_GetAttr(ANode: HXmlNode; AName: PWideChar; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

/// <summary>
///   속성 값 (정수).
/// </summary>
function SCXML_GetAttrInt(ANode: HXmlNode; AName: PWideChar): Int64; stdcall; external XmlDll delayed;

/// <summary>
///   속성 값 (실수).
/// </summary>
function SCXML_GetAttrDouble(ANode: HXmlNode; AName: PWideChar): Double; stdcall; external XmlDll delayed;

/// <summary>
///   자식 엘리먼트 수.
/// </summary>
function SCXML_ChildCount(ANode: HXmlNode): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   속성 수.
/// </summary>
function SCXML_AttrCount(ANode: HXmlNode): Integer; stdcall; external XmlDll delayed;
/// <summary>AIndex 번째 속성의 이름(0 기반, 문서 순서). 범위를 벗어나면 빈 문자열.</summary>
procedure SCXML_AttrNameAt(ANode: HXmlNode; AIndex: Integer; ABuf: PWideChar;
  ABufLen: Integer); stdcall; external XmlDll delayed;

// ================================================================
//  Node Modification
// ================================================================

/// <summary>
///   노드 텍스트를 설정합니다.
/// </summary>
function SCXML_SetNodeText(ANode: HXmlNode; AText: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   노드 이름을 변경합니다.
/// </summary>
function SCXML_SetNodeName(ANode: HXmlNode; AName: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   속성 설정 (없으면 생성).
/// </summary>
function SCXML_SetAttr(ANode: HXmlNode; AName, AValue: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   정수 속성 설정.
/// </summary>
function SCXML_SetAttrInt(ANode: HXmlNode; AName: PWideChar; AValue: Int64): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   실수 속성 설정.
/// </summary>
function SCXML_SetAttrDouble(ANode: HXmlNode; AName: PWideChar; AValue: Double): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   속성 제거.
/// </summary>
function SCXML_RemoveAttr(ANode: HXmlNode; AName: PWideChar): Integer; stdcall; external XmlDll delayed;

// ================================================================
//  Tree Modification
// ================================================================

/// <summary>
///   자식 엘리먼트 추가 (맨 뒤).
/// </summary>
function SCXML_AppendChild(AParent: HXmlNode; AName: PWideChar): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   자식 엘리먼트 추가 (맨 앞).
/// </summary>
function SCXML_PrependChild(AParent: HXmlNode; AName: PWideChar): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   형제 뒤에 자식 엘리먼트 삽입.
/// </summary>
function SCXML_InsertAfter(AParent: HXmlNode; AName: PWideChar; AAfter: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   형제 앞에 자식 엘리먼트 삽입.
/// </summary>
function SCXML_InsertBefore(AParent: HXmlNode; AName: PWideChar; ABefore: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   자식 노드 제거.
/// </summary>
function SCXML_RemoveChild(AParent, AChild: HXmlNode): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   지정한 종류(SCXML_NODE_*)의 자식 노드를 맨 뒤에 추가.
///   element 외 종류는 본문을 SCXML_SetValue 로 설정.
/// </summary>
function SCXML_AppendChildKind(AParent: HXmlNode; AKind: Integer): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   지정한 종류의 자식 노드를 형제 뒤에 삽입.
/// </summary>
function SCXML_InsertChildKindAfter(AParent: HXmlNode; AKind: Integer; AAfter: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   지정한 종류의 자식 노드를 형제 앞에 삽입.
/// </summary>
function SCXML_InsertChildKindBefore(AParent: HXmlNode; AKind: Integer; ABefore: HXmlNode): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   노드의 raw 값(cdata/pcdata/comment/pi 본문)을 설정. element text 와 구분.
/// </summary>
function SCXML_SetValue(ANode: HXmlNode; AValue: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   노드의 raw 값(node.value(): cdata/pcdata/comment/pi 본문)을 읽음.
/// </summary>
procedure SCXML_NodeValueRaw(ANode: HXmlNode; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

// ================================================================
//  XPath
// ================================================================

/// <summary>
///   XPath 평가 → 첫 번째 매칭 노드.
/// </summary>
function SCXML_XPathNode(AContext: HXmlNode; AExpr: PWideChar): HXmlNode; stdcall; external XmlDll delayed;

/// <summary>
///   XPath 평가 → 매칭 노드 핸들 JSON 배열. 매칭 수 반환.
/// </summary>
function SCXML_XPathNodes(AContext: HXmlNode; AExpr: PWideChar; ABuf: PWideChar; ABufLen: Integer): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   XPath 평가 → 문자열 결과.
/// </summary>
procedure SCXML_XPathString(AContext: HXmlNode; AExpr: PWideChar; ABuf: PWideChar; ABufLen: Integer); stdcall; external XmlDll delayed;

/// <summary>
///   XPath 평가 → 수치 결과.
/// </summary>
function SCXML_XPathNumber(AContext: HXmlNode; AExpr: PWideChar): Double; stdcall; external XmlDll delayed;

/// <summary>
///   XPath 평가 → 불리언 결과.
/// </summary>
function SCXML_XPathBool(AContext: HXmlNode; AExpr: PWideChar): Integer; stdcall; external XmlDll delayed;

// ================================================================
//  Utility
// ================================================================

/// <summary>
///   DLL 버전 (major * 1000000 + minor * 1000 + patch).
/// </summary>
function SCXML_Version: Integer; stdcall; external XmlDll delayed;

// ================================================================
//  Schema Validation (XSD)
// ================================================================

/// <summary>
///   문서를 XSD 스키마 파일로 검증. 0=valid, 음수=오류. 오류 상세는 SCXML_GetLastError.
/// </summary>
function SCXML_ValidateSchema(ADoc: HXmlDoc; AXsdPath: PWideChar): Integer; stdcall; external XmlDll delayed;

/// <summary>
///   문서를 XSD 스키마 문자열로 검증. 0=valid, 음수=오류.
/// </summary>
function SCXML_ValidateSchemaString(ADoc: HXmlDoc; AXsdText: PWideChar): Integer; stdcall; external XmlDll delayed;

implementation

end.
