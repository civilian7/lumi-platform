/// <summary>MCP 자동 노출용 메타데이터 어트리뷰트.
/// 호스트 메서드에 붙여 MCP 도구 스펙을 제어.</summary>
unit Net.Mcp.Attributes;

interface

type
  /// <summary>MCP 자동 노출에서 제외할 메서드에 붙임.</summary>
  McpHideAttribute = class(TCustomAttribute)
  end;

  /// <summary>MCP 도구 설명 (inputSchema.description). 권장.</summary>
  McpDocAttribute = class(TCustomAttribute)
  strict private
    FText: string;
  public
    constructor Create(const AText: string);

    /// <summary>MCP 도구 설명 문자열. 생성자 인자 값을 그대로 돌려준다.</summary>
    property Text: string read FText;
  end;

  /// <summary>블로킹 UI 는 MCP 에서 대개 부적절 — 이 어트리뷰트가 있으면
  /// 명시적으로 노출. 기본은 비차단.</summary>
  McpBlockingAttribute = class(TCustomAttribute)
  end;

  /// <summary>이 파라미터는 inputSchema.required 에서 제외 (default 인자).
  /// RTTI 가 default 값 감지를 노출하지 않아 수동 표시 필요.</summary>
  McpOptionalAttribute = class(TCustomAttribute)
  end;

implementation

{ McpDocAttribute }

constructor McpDocAttribute.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
end;

end.
