unit Vcl.TextEditor.CompletionProposal;

interface

uses
  System.Classes, Vcl.TextEditor.CompletionProposal.Snippets, Vcl.TextEditor.CompletionProposal.Trigger, Vcl.TextEditor.Types;

type
  TTextEditorCompletionProposal = class(TPersistent)
  strict private
    FActive: Boolean;
    FCloseChars: string;
    FKeywordCase: TTextEditorCompletionProposalKeywordCase;
    FMinHeight: Integer;
    FMinWidth: Integer;
    FOptions: TTextEditorCompletionProposalOptions;
    FOwner: TComponent;
    FShortCut: TShortCut;
    FSnippets: TTextEditorCompletionProposalSnippets;
    FTrigger: TTextEditorCompletionProposalTrigger;
    FTriggerChars: string;
    FVisible: Boolean;
    FVisibleLines: Integer;
    FWidth: Integer;
    function IsCloseCharsStored: Boolean;
    procedure SetSnippets(const AValue: TTextEditorCompletionProposalSnippets);
  protected
    function GetOwner: TPersistent; override;
  public
    constructor Create(AOwner: TComponent);
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    procedure ChangeScale(const AMultiplier, ADivider: Integer);
    procedure SetOption(const AOption: TTextEditorCompletionProposalOption; const AEnabled: Boolean);
    property Visible: Boolean read FVisible write FVisible;
  published
    property Active: Boolean read FActive write FActive default True;
    property CloseChars: string read FCloseChars write FCloseChars stored IsCloseCharsStored;
    property KeywordCase: TTextEditorCompletionProposalKeywordCase read FKeywordCase write FKeywordCase default kcLowerCase;
    property MinHeight: Integer read FMinHeight write FMinHeight default 0;
    property MinWidth: Integer read FMinWidth write FMinWidth default 0;
    property Options: TTextEditorCompletionProposalOptions read FOptions write FOptions default TTextEditorDefaultOptions.CompletionProposal;
    property ShortCut: TShortCut read FShortCut write FShortCut default 16416; // Ctrl+Space
    property Snippets: TTextEditorCompletionProposalSnippets read FSnippets write SetSnippets;
    property Trigger: TTextEditorCompletionProposalTrigger read FTrigger write FTrigger;
    /// <summary>
    ///   고른 항목으로 바꿔 칠 때 <b>낱말 앞의 이 글자도 함께 지운다</b>. 여러 개면 이어 적는다
    ///   (예: <c>':'</c>). 비어 있으면(기본) 아무것도 달라지지 않는다.
    /// </summary>
    /// <remarks>
    ///   주의: <b>없으면 방아쇠 글자가 화면에 남는다.</b> <c>:웃</c> 을 적고 이모지를 고르면
    ///   바꿔 칠 범위가 <c>웃</c> 뿐이라(<c>:</c> 는 낱말 구분 글자다) <c>:😀</c> 가 된다.
    ///   깃허브식 <c>:이름:</c> 손버릇을 받아 주려면 이 문이 필요하다.
    ///   <para>주의: <b>거르는 글자에는 넣지 않는다</b> — 목록을 좁히는 데 쓰는 낱말은 여전히
    ///   <c>웃</c> 이다. 방아쇠 글자까지 견주면 어느 항목과도 맞지 않아 목록이 비어 버린다.</para>
    /// </remarks>
    property TriggerChars: string read FTriggerChars write FTriggerChars;
    property VisibleLines: Integer read FVisibleLines write FVisibleLines default 8;
    property Width: Integer read FWidth write FWidth default 260;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, Vcl.Menus, Vcl.TextEditor.Consts;

constructor TTextEditorCompletionProposal.Create(AOwner: TComponent);
begin
  inherited Create;

  FOwner := AOwner;
  FActive := True;
  FCloseChars := TCharacterSets.DefaultCompletionProposalCloseChars;
  FSnippets := TTextEditorCompletionProposalSnippets.Create(Self);
  FOptions := TTextEditorDefaultOptions.CompletionProposal;
  FShortCut := Vcl.Menus.ShortCut(Ord(' '), [ssCtrl]);
  FTrigger := TTextEditorCompletionProposalTrigger.Create;
  FVisibleLines := 8;
  FMinHeight := 0;
  FMinWidth := 0;
  FWidth := 260;
  FKeywordCase := kcLowerCase;
end;

destructor TTextEditorCompletionProposal.Destroy;
begin
  FSnippets.Free;
  FTrigger.Free;

  inherited Destroy;
end;

procedure TTextEditorCompletionProposal.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorCompletionProposal) then
  with ASource as TTextEditorCompletionProposal do
  begin
    Self.FActive := FActive;
    Self.FCloseChars := FCloseChars;
    Self.FSnippets.Assign(FSnippets);
    Self.FOptions := FOptions;
    Self.FShortCut := FShortCut;
    Self.FTrigger.Assign(FTrigger);
    Self.FTriggerChars := FTriggerChars;
    Self.FVisibleLines := FVisibleLines;
    Self.FWidth := FWidth;
  end
  else
    inherited Assign(ASource);
end;

function TTextEditorCompletionProposal.IsCloseCharsStored: Boolean;
begin
  Result := FCloseChars <> TCharacterSets.DefaultCompletionProposalCloseChars;
end;

procedure TTextEditorCompletionProposal.ChangeScale(const AMultiplier, ADivider: Integer);
begin
  FWidth := MulDiv(FWidth, AMultiplier, ADivider);
end;

procedure TTextEditorCompletionProposal.SetOption(const AOption: TTextEditorCompletionProposalOption; const AEnabled: Boolean);
begin
  if AEnabled then
    Include(FOptions, AOption)
  else
    Exclude(FOptions, AOption);
end;

function TTextEditorCompletionProposal.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

procedure TTextEditorCompletionProposal.SetSnippets(const AValue: TTextEditorCompletionProposalSnippets);
begin
  FSnippets.Assign(AValue);
end;

end.
