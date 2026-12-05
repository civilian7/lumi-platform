unit Vcl.TextEditor.RightMargin;

interface

uses
  System.Classes, System.UITypes, Vcl.TextEditor.Types;

type
  TTextEditorRightMargin = class(TPersistent)
  strict private
    FCursor: TCursor;
    FMouseOver: Boolean;
    FMoving: Boolean;
    FOnChange: TNotifyEvent;
    FOptions: TTextEditorRightMarginOptions;
    FPosition: Integer;
    FVisible: Boolean;
    procedure DoChange;
    procedure SetPosition(const AValue: Integer);
    procedure SetVisible(const AValue: Boolean);
  public
    constructor Create;
    procedure Assign(ASource: TPersistent); override;
    procedure SetOption(const AOption: TTextEditorRightMarginOption; const AEnabled: Boolean);
    property Moving: Boolean read FMoving write FMoving;
    property MouseOver: Boolean read FMouseOver write FMouseOver;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    property Cursor: TCursor read FCursor write FCursor default crHSplit;
    property Options: TTextEditorRightMarginOptions read FOptions write FOptions default [rmoMouseMove, rmoShowMovingHint];
    property Position: Integer read FPosition write SetPosition default 80;
    /// <summary>
    ///   우측 컬럼 가이드선을 보일지. <b>기본 False</b>.
    /// </summary>
    /// <remarks>
    ///   주의: 예전 기본값은 True 였다 — 코드 폭을 재는 용도인데 대부분의 화면에서는
    ///   <b>편집기 테두리가 하나 더 있는 것처럼</b> 보여 방해가 됐다(사용자 피드백).
    ///   필요한 곳에서만 켠다. 켤 때의 색도 <c>TDefaultColors.RightMargin</c> 으로 옅게 잡았다.
    /// </remarks>
    property Visible: Boolean read FVisible write SetVisible default False;
  end;

implementation

constructor TTextEditorRightMargin.Create;
begin
  inherited;

  FVisible := False;
  FPosition := 80;
  FOptions := [rmoMouseMove, rmoShowMovingHint];
  FMoving := False;
  FMouseOver := False;
  FCursor := crHSplit;
end;

procedure TTextEditorRightMargin.Assign(ASource: TPersistent);
begin
  if Assigned(ASource) and (ASource is TTextEditorRightMargin) then
  with ASource as TTextEditorRightMargin do
  begin
    Self.FVisible := FVisible;
    Self.FPosition := FPosition;
    Self.FOptions := FOptions;
    Self.FCursor := FCursor;

    Self.DoChange;
  end
  else
    inherited Assign(ASource);
end;

procedure TTextEditorRightMargin.SetOption(const AOption: TTextEditorRightMarginOption; const AEnabled: Boolean);
begin
  if AEnabled then
    Include(FOptions, AOption)
  else
    Exclude(FOptions, AOption);
end;

procedure TTextEditorRightMargin.DoChange;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TTextEditorRightMargin.SetPosition(const AValue: Integer);
begin
  if FPosition <> AValue then
  begin
    FPosition := AValue;

    DoChange;
  end;
end;

procedure TTextEditorRightMargin.SetVisible(const AValue: Boolean);
begin
  if FVisible <> AValue then
  begin
    FVisible := AValue;

    DoChange;
  end;
end;


end.
