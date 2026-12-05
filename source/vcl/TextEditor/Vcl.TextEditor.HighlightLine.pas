unit Vcl.TextEditor.HighlightLine;

{$I Vcl.TextEditor.Defines.inc}

interface

uses
  System.Classes, System.RegularExpressions, System.UITypes, Vcl.Graphics, Vcl.TextEditor.Types;

type
  TTextEditorHighlightLineItem = class(TCollectionItem)
  strict private
    FBackground: TColor;
    FForeground: TColor;
    FImported: Boolean;
    FOptions: TTextEditorHighlightLineItemOptions;
    FPattern: string;
    /// <summary>컴파일해 둔 <see cref="Pattern"/>. <see cref="FRegExReady"/> 가 참일 때만 쓴다.</summary>
    /// <remarks>
    ///   주의: <b>줄마다·그릴 때마다 정규식을 새로 만들면 안 된다.</b> 이 판정은 <b>보이는 줄 수 ×
    ///    항목 수</b>만큼 <b>매 프레임</b> 돈다 — <c>TRegEx.Create</c> 를 그 자리에서 부르면
    ///    스크롤이 눈에 띄게 뻑뻑해진다. 패턴이 바뀔 때만 다시 짓는다.
    /// </remarks>
    FRegEx: TRegEx;
    FRegExReady: Boolean;
    procedure SetPattern(const AValue: string);
  protected
    function GetDisplayName: string; override;
  public
    constructor Create(ACollection: TCollection); override;
    procedure Assign(ASource: TPersistent); override;
    procedure SetOption(const AOption: TTextEditorHighlightLineItemOption; const AEnabled: Boolean);
    /// <summary>이 줄이 <see cref="Pattern"/> 에 걸리는가.</summary>
    /// <param name="AText">줄 하나의 글자.</param>
    /// <returns>걸리면 True. 패턴이 비었거나 정규식이 잘못됐으면 False.</returns>
    /// <remarks>
    ///   주의: <b>잘못된 패턴은 예외를 밖으로 내지 않는다</b> — 이 판정은 <b>그리는 도중</b>에
    ///   불린다. 거기서 예외가 나면 편집기가 그려지지 않고, 사용자는 「글이 사라졌다」로 본다.
    ///   못 알아들은 패턴은 <b>아무 줄도 걸지 않는</b> 것으로 다룬다.
    /// </remarks>
    function  Matches(const AText: string): Boolean;
    property Imported: Boolean read FImported write FImported;
  published
    property Background: TColor read FBackground write FBackground default TColors.SysNone;
    property Foreground: TColor read FForeground write FForeground default TColors.SysNone;
    property Options: TTextEditorHighlightLineItemOptions read FOptions write FOptions default TTextEditorDefaultOptions.HighlightLine;
    /// <summary>줄 전체에 견줄 <b>정규식</b>. 비면 아무 줄도 걸지 않는다.</summary>
    /// <remarks>주의: <c>hlIgnoreCase</c> 를 켜면 대소문자를 가리지 않는다. 값을 바꾸면 컴파일해 둔
    ///   것이 버려지고 다음 판정에서 다시 지어진다.</remarks>
    property Pattern: string read FPattern write SetPattern;
  end;

  TTextEditorHighlightLineItems = class(TOwnedCollection)
  protected
    function GetItem(const AIndex: Integer): TTextEditorHighlightLineItem;
    procedure SetItem(const AIndex: Integer; const AValue: TTextEditorHighlightLineItem);
  public
    function Add: TTextEditorHighlightLineItem;
    function Insert(const AIndex: Integer): TTextEditorHighlightLineItem;
    property Items[const AIndex: Integer]: TTextEditorHighlightLineItem read GetItem write SetItem;
  end;

  TTextEditorHighlightLine = class(TPersistent)
  strict private
    FActive: Boolean;
    FItems: TTextEditorHighlightLineItems;
    FMaxLineLength: Integer;
    FOwner: TPersistent;
    function GetItem(const AIndex: Integer): TTextEditorHighlightLineItem;
    function IsItemsStored: Boolean;
    procedure SetItems(const AValue: TTextEditorHighlightLineItems);
  protected
    function GetOwner: TPersistent; override;
  public
    constructor Create(const AOwner: TPersistent);
    destructor Destroy; override;
    procedure Assign(ASource: TPersistent); override;
    /// <summary>이 줄에 걸리는 <b>첫</b> 항목. 없으면 <c>nil</c>.</summary>
    /// <param name="AText">줄 하나의 글자.</param>
    /// <remarks>
    ///   주의: <b>첫 하나만 돌려준다</b> — 여러 항목이 같은 줄에 걸릴 수 있지만 색은 하나뿐이다.
    ///   목록의 <b>차례</b>가 곧 우선순위다.
    ///   주의: <see cref="Active"/> 가 꺼져 있거나 줄이 <see cref="MaxLineLength"/> 보다 길면
    ///   견주지 않는다 — 긴 줄에 정규식을 매 프레임 돌리면 스크롤이 무거워진다.
    /// </remarks>
    function  Find(const AText: string): TTextEditorHighlightLineItem;
    property Item[const AIndex: Integer]: TTextEditorHighlightLineItem read GetItem;
  published
    property Active: Boolean read FActive write FActive default False;
    property Items: TTextEditorHighlightLineItems read FItems write SetItems stored IsItemsStored;
    property MaxLineLength: Integer read FMaxLineLength write FMaxLineLength default 200;
  end;

implementation

uses
  System.SysUtils, Vcl.TextEditor.Language;

{ TTextEditorHighlightLineItem }

constructor TTextEditorHighlightLineItem.Create(ACollection: TCollection);
begin
  inherited Create(ACollection);

  FBackground := TColors.SysNone;
  FForeground := TColors.SysNone;
  FImported := False;
  FOptions := TTextEditorDefaultOptions.HighlightLine;
end;

procedure TTextEditorHighlightLineItem.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorHighlightLineItem) then
  with ASource as TTextEditorHighlightLineItem do
  begin
    Self.FBackground := FBackground;
    Self.FForeground := FForeground;
    Self.FOptions := FOptions;
    Self.FPattern := FPattern;
  end
  else
    inherited Assign(ASource);
end;

procedure TTextEditorHighlightLineItem.SetPattern(const AValue: string);
begin
  if FPattern = AValue then
    Exit;

  FPattern := AValue;
  FRegExReady := False;
end;

function TTextEditorHighlightLineItem.Matches(const AText: string): Boolean;
begin
  Result := False;

  if FPattern.IsEmpty then
    Exit;

  if not FRegExReady then
  begin
    var LOptions: TRegExOptions := [];

    if hlIgnoreCase in FOptions then
      Include(LOptions, roIgnoreCase);

    if hlMultiline in FOptions then
      Include(LOptions, roMultiLine);

    try
      FRegEx := TRegEx.Create(FPattern, LOptions);
    except
      on E: Exception do
      begin
        { 못 알아들은 패턴이다 — 빈 패턴과 같이 다뤄 아무 줄도 걸지 않는다. 다시 짓지 않도록
          준비됨으로 표시해 둔다(매 프레임 예외를 내는 것이 가장 나쁘다). }
        FPattern := '';
        FRegExReady := True;

        Exit;
      end;
    end;

    FRegExReady := True;
  end;

  try
    Result := FRegEx.IsMatch(AText);
  except
    on E: Exception do
    begin
      Result := False;
    end;
  end;
end;

procedure TTextEditorHighlightLineItem.SetOption(const AOption: TTextEditorHighlightLineItemOption; const AEnabled: Boolean);
begin
  if AEnabled then
    Include(FOptions, AOption)
  else
    Exclude(FOptions, AOption);
end;

function TTextEditorHighlightLineItem.GetDisplayName: string;
begin
  if FPattern.IsEmpty then
  begin
    Result := STextEditorHighlightLineItemUnnamed;
  end
  else
  begin
    Result := FPattern;
  end;
end;

{ TTextEditorHighlightLineCollection }

function TTextEditorHighlightLineItems.GetItem(const AIndex: Integer): TTextEditorHighlightLineItem;
begin
  Result := TTextEditorHighlightLineItem(inherited GetItem(AIndex));
end;

procedure TTextEditorHighlightLineItems.SetItem(const AIndex: Integer; const AValue: TTextEditorHighlightLineItem);
begin
  inherited SetItem(AIndex, AValue);
end;

function TTextEditorHighlightLineItems.Add: TTextEditorHighlightLineItem;
begin
  Result := TTextEditorHighlightLineItem(inherited Add);
end;

function TTextEditorHighlightLineItems.Insert(const AIndex: Integer): TTextEditorHighlightLineItem;
begin
  Result := Add;
  Result.Index := AIndex;
end;

{ TTextEditorHighlightLine }

constructor TTextEditorHighlightLine.Create(const AOwner: TPersistent);
begin
  inherited Create;

  FOwner := AOwner;
  FActive := False;
  FItems := TTextEditorHighlightLineItems.Create(Self, TTextEditorHighlightLineItem);
  FMaxLineLength := 200;
end;

destructor TTextEditorHighlightLine.Destroy;
begin
  FItems.Free;

  inherited Destroy;
end;

procedure TTextEditorHighlightLine.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorHighlightLine) then
  with ASource as TTextEditorHighlightLine do
  begin
    Self.FActive := FActive;
    Self.FItems.Assign(FItems);
    Self.FMaxLineLength := FMaxLineLength;
  end
  else
    inherited Assign(ASource);
end;

function TTextEditorHighlightLine.Find(const AText: string): TTextEditorHighlightLineItem;
begin
  Result := nil;

  if not FActive or (FItems.Count = 0) then
    Exit;

  if (FMaxLineLength > 0) and (AText.Length > FMaxLineLength) then
    Exit;

  for var LIndex := 0 to FItems.Count - 1 do
  begin
    var LItem := FItems.Items[LIndex];

    if LItem.Matches(AText) then
      Exit(LItem);
  end;
end;

function TTextEditorHighlightLine.IsItemsStored: Boolean;
begin
  Result := FItems.Count > 0;
end;

function TTextEditorHighlightLine.GetItem(const AIndex: Integer): TTextEditorHighlightLineItem;
begin
{$IFDEF TEXT_EDITOR_RANGE_CHECKS}
  if (AIndex < 0) or (AIndex > FItems.Count) then
    ListIndexOutOfBounds(AIndex);
{$ENDIF}
  Result := FItems.Items[AIndex];
end;

procedure TTextEditorHighlightLine.SetItems(const AValue: TTextEditorHighlightLineItems);
begin
  FItems.Assign(AValue);
end;

function TTextEditorHighlightLine.GetOwner: TPersistent;
begin
  Result := FOwner;
end;

end.
