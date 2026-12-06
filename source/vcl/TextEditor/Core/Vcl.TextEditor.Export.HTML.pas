unit Vcl.TextEditor.Export.HTML;

interface

uses
  System.Classes, System.SysUtils, Vcl.WinControls, Vcl.Graphics, Vcl.TextEditor.Highlighter.Attributes;

type
  TTextEditorExportHTML = class(TObject)
  private
    FCharSet: string;
    FFont: TFont;
    FStringList: TStrings;
    FTextEditor: TCustomWinControl;
    procedure CreateFooter;
    procedure CreateHTMLDocument;
    procedure CreateHeader;
    procedure CreateLines;
    procedure GetStyle(const AHighlighterAttribute: TTextEditorHighlighterAttribute; var AStyle: string);
  public
    constructor Create(const ATextEditor: TCustomWinControl; const AFont: TFont; const ACharSet: string); overload;
    destructor Destroy; override;
    function AsText(const AClipboardFormat: Boolean = False): string;
    procedure SaveToStream(AStream: TStream; AEncoding: System.SysUtils.TEncoding);
  end;

implementation

uses
  Winapi.Windows, System.NetEncoding, System.UITypes, Vcl.TextEditor, Vcl.TextEditor.Consts, Vcl.TextEditor.Types, Vcl.TextEditor.Utils;

constructor TTextEditorExportHTML.Create(const ATextEditor: TCustomWinControl; const AFont: TFont; const ACharSet: string);
begin
  inherited Create;

  FTextEditor := ATextEditor;
  FFont := AFont;
  FCharSet := ACharSet;

  if FCharSet.IsEmpty then
    FCharSet := 'utf-8';

  FStringList := TStringList.Create;
end;

destructor TTextEditorExportHTML.Destroy;
begin
  FStringList.Free;

  inherited Destroy;
end;

procedure TTextEditorExportHTML.CreateHTMLDocument;
begin
  FStringList.BeginUpdate;

  CreateHeader;
  CreateLines;
  CreateFooter;

  FStringList.EndUpdate;
end;

procedure TTextEditorExportHTML.CreateHeader;
begin
  with FStringList do
  begin
    Add('<!DOCTYPE HTML>');
    Add('<html>');
    Add('<head>');
	  Add('  <meta charset="' + FCharSet + '">');
    Add('</head>');
    Add('<body>');
  end;
end;

procedure TTextEditorExportHTML.GetStyle(const AHighlighterAttribute: TTextEditorHighlighterAttribute; var AStyle: string);
begin
  AStyle := 'box-sizing:border-box;font-family:' + FFont.Name +
    ';font-size:' + IntToStr(FFont.Size) + 'pt' +
    ';color:' + ColorToHex(AHighlighterAttribute.Foreground).ToLower +
    ';background-color:' + ColorToHex(AHighlighterAttribute.Background).ToLower;

  if TFontStyle.fsBold in AHighlighterAttribute.FontStyles then
  begin
    AStyle := AStyle + ';font-weight:700';
  end
  else
  begin
    AStyle := AStyle + ';font-weight:400';
  end;

  if TFontStyle.fsItalic in AHighlighterAttribute.FontStyles then
    AStyle := AStyle + ';font-style:italic';

  if TFontStyle.fsUnderline in AHighlighterAttribute.FontStyles then
    AStyle := AStyle + ';text-decoration:underline';

  if TFontStyle.fsStrikeOut in AHighlighterAttribute.FontStyles then
    AStyle := AStyle + ';text-decoration:line-through';
end;

procedure TTextEditorExportHTML.CreateLines;
var
  LTextEditor: TTextEditor;
  LShowLineNumbers: Boolean;
  LPreviousElement: string;
  LSelectionAvailable: Boolean;
  LStartLine: Integer;
  LEndLine: Integer;
  LLineNumber: string;
  LLineNumberHTML: string;
  LTextLine, LSpaces, LToken, LStyle: string;
  LHighlighterAttribute: TTextEditorHighlighterAttribute;
begin
  LTextEditor := FTextEditor as TTextEditor;
  LShowLineNumbers := eoShowLineNumbersInHTMLExport in LTextEditor.Options;
  LPreviousElement := '';
  LSelectionAvailable := LTextEditor.SelectionAvailable;
  if LSelectionAvailable then
  begin
    LStartLine := LTextEditor.SelectionStartPosition.Line;
  end
  else
  begin
    LStartLine := 0;
  end;
  if LSelectionAvailable then
  begin
    LEndLine := LTextEditor.SelectionEndPosition.Line;
  end
  else
  begin
    LEndLine := LTextEditor.Lines.Count - 1;
  end;
  LLineNumber := '';
  LLineNumberHTML := '';
  if LShowLineNumbers then
  begin
    LLineNumberHTML :=
      '<span style="display:inline-block;text-align:right;text-valign:center;' +
      ';font-family:' + LTextEditor.Fonts.LineNumbers.Name +
      ';font-size:' + IntToStr(LTextEditor.Fonts.LineNumbers.Size) + 'pt' +
      ';color:' + ColorToHex(LTextEditor.Colors.LeftMarginLineNumbers).ToLower +
      ';background-color:' + ColorToHex(LTextEditor.Colors.LeftMarginBackground).ToLower +
      { 주의: <b><c>Canvas.TextWidth</c> 을 쓰지 않는다 — 그 캔버스는 <u>편집기가 그리는 글꼴이
        아니다</u>.</b> 본문은 DirectWrite 로 그리고 VCL <c>Canvas</c> 의 글꼴은 아무도 세우지
        않으므로(폼 기본값이 남는다) 거기서 잰 폭은 화면과 무관한 수다. 편집기가 셈에 쓰는
        한 칸 폭을 그대로 곱한다. }
      ';width:' + (LTextEditor.CharWidth * (LEndLine.ToString.Length + 1)).ToString + 'px' +
      '">%d&nbsp;</span>';
  end;

  LTextEditor.Highlighter.ResetRange;

  for var LIndex := LStartLine to LEndLine do
  begin
    if LIndex > 0 then
      LTextEditor.Highlighter.SetRange(LTextEditor.Lines.Ranges[LIndex - 1]);

    LTextEditor.Highlighter.SetLine(LTextEditor.Lines.ExpandedStrings[LIndex]);

    if LShowLineNumbers then
      LLineNumber := Format(LLineNumberHTML, [LIndex + 1]);

    LPreviousElement := '';
    LTextLine := '';
    LSpaces := '';

    while not LTextEditor.Highlighter.EndOfLine do
    begin
      LHighlighterAttribute := LTextEditor.Highlighter.TokenAttribute;
      LTextEditor.Highlighter.GetToken(LToken);

      LToken := TNetEncoding.HTML.Encode(LToken);

      if LToken = TCharacters.Space then
        LSpaces := LSpaces + '&nbsp;'
      else
      if Assigned(LHighlighterAttribute) then
      begin
        if not LPreviousElement.IsEmpty and (LPreviousElement <> LHighlighterAttribute.Element) then
          LTextLine := LTextLine + '</span>';

        if LPreviousElement <> LHighlighterAttribute.Element then
        begin
          GetStyle(LHighlighterAttribute, LStyle);
          LTextLine := LTextLine + '<span style="' + LStyle + '">';
        end;

        if not LSpaces.IsEmpty then
        begin
          LTextLine := LTextLine + LSpaces;
          LSpaces := '';
        end;

        LTextLine := LTextLine + LToken;
        LPreviousElement := LHighlighterAttribute.Element;
      end
      else
        LTextLine := LTextLine + LToken;

      LTextEditor.Highlighter.Next;
    end;

    FStringList.Add('<p style="box-sizing:border-box;margin:0px;' +
      'line-height:' + IntToStr(LTextEditor.Fonts.Text.Size + 1) + 'pt;' +
      'color:' + ColorToHex(LTextEditor.Colors.EditorForeground).ToLower + ';' +
      'background-color:' + ColorToHex(LTextEditor.Colors.EditorBackground).ToLower + '">' +
      LLineNumber + LTextLine + '<br style="box-sizing:border-box"></p>');
  end;
end;

procedure TTextEditorExportHTML.CreateFooter;
begin
  with FStringList do
  begin
    Add('</body>');
    Add('</html>');
  end;
end;

procedure TTextEditorExportHTML.SaveToStream(AStream: TStream; AEncoding: System.SysUtils.TEncoding);
begin
  CreateHTMLDocument;

  if not Assigned(AEncoding) then
    AEncoding := TEncoding.UTF8;

  FStringList.SaveToStream(AStream, AEncoding);
end;

function TTextEditorExportHTML.AsText(const AClipboardFormat: Boolean = False): string;
begin
  FStringList.Clear;

  if AClipboardFormat then
    CreateLines
  else
    CreateHTMLDocument;

  Result := FStringList.Text;
end;

end.
