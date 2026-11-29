/// <summary>
///   엑셀의 "값 필드 설정" 대화상자에 해당하는 다이얼로그. 값 영역에 놓인
///   <see cref="TSCPivotField"/> 의 표시 이름·집계 종류·값 표시 형식·숫자 서식을 편집한다.
///   계산·검증은 전혀 하지 않는다 — 화면 컨트롤과 필드 프로퍼티를 오가는 것이 전부다.
/// </summary>
unit SCPivotValueDlg;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  SCComboBox,
  SCDialogFooter,
  SCEdit,
  SCForm,
  SCLabels,
  SCPanel,
  SCPivotTypes;
{$ENDREGION}

type
  /// <summary>
  ///   값 필드 설정 다이얼로그 폼. <see cref="EditPivotValueField"/> 파사드를 통해서만
  ///   쓴다 — 폼 클래스 자체는 공개돼 있지만 호출부는 파사드만 쓴다.
  /// </summary>
  TSCPivotValueDlgForm = class(TSCDialog)
    FCboAggregate: TSCComboBox;
    FCboShowAs: TSCComboBox;
    FEdtCaption: TSCEdit;
    FEdtFormat: TSCEdit;
    FLblField: TSCLabel;
    FPnlContent: TSCPanel;
  private
    // 집계 콤보 인덱스 ↔ TSCPivotAggregate 변환. 항목이 늘어도 이 두 함수만 고치면 된다.
    function  AggregateFromIndex(AIndex: Integer): TSCPivotAggregate;
    // 두 콤보의 표시 항목을 채운다 — 순서는 *FromIndex/IndexFrom* 매핑과 반드시 같아야 한다.
    procedure FillCombos;
    function  IndexFromAggregate(AAggregate: TSCPivotAggregate): Integer;
    function  IndexFromShowAs(AShowAs: TSCPivotShowAs): Integer;
    // 값 표시 형식 콤보 인덱스 ↔ TSCPivotShowAs 변환.
    function  ShowAsFromIndex(AIndex: Integer): TSCPivotShowAs;
  public
    /// <summary>다이얼로그를 만들고 값 필드 설정용 콤보 항목을 채운다.</summary>
    /// <param name="AOwner">소유자.</param>
    constructor Create(AOwner: TComponent); override;

    /// <summary>필드의 현재 설정을 화면 컨트롤에 반영한다.</summary>
    /// <param name="AField">읽어올 필드.</param>
    procedure LoadFrom(AField: TSCPivotField);
    /// <summary>화면 컨트롤의 값을 필드에 되돌려 쓴다. 확인을 눌렀을 때만 호출한다.</summary>
    /// <param name="AField">기록할 필드.</param>
    procedure SaveTo(AField: TSCPivotField);
  end;

/// <summary>값 필드 설정 다이얼로그를 띄운다.</summary>
/// <param name="AField">
///   수정할 필드. <c>nil</c> 이면 다이얼로그를 띄우지 않고 <c>False</c> 를 돌려준다.
///   확인을 누르면 이 객체가 직접 갱신된다 — 취소 시에는 무변경.
/// </param>
/// <param name="AAggregateChanged">
///   확인 후 <see cref="TSCPivotField.Aggregate"/> 가 실제로 바뀌었으면 <c>True</c>.
///   집계 종류가 바뀌면 큐브를 다시 만들어야 하므로, 호출부가 <c>pukCube</c>/<c>pukLayout</c>
///   중 무엇을 요청할지 이 값으로 가른다.
/// </param>
/// <returns>사용자가 확인을 눌렀으면 <c>True</c>.</returns>
/// <remarks>
///   브리프 원안은 <c>function EditPivotValueField(AField: TSCPivotField): Boolean;</c> 였으나,
///   집계 종류 변경 여부를 호출부(<c>TSCPivotFieldList</c>)가 알아야 <c>pukCube</c>/<c>pukLayout</c>
///   을 정확히 가릴 수 있어 <c>out AAggregateChanged</c> 를 추가했다.
/// </remarks>
function EditPivotValueField(AField: TSCPivotField; out AAggregateChanged: Boolean): Boolean;

implementation

{$REGION 'uses'}
uses
  SCLang,
  SCEvents;   { SLang — UI 캡션 지역화(A 경로) }
{$ENDREGION}

{$R *.dfm}

function EditPivotValueField(AField: TSCPivotField; out AAggregateChanged: Boolean): Boolean;
begin
  AAggregateChanged := False;

  if not Assigned(AField) then
  begin
    Result := False;
    Exit;
  end;

  var LDlg := TSCPivotValueDlgForm.Create(nil);
  try
    LDlg.LoadFrom(AField);
    Result := LDlg.ShowModal = mrOk;
    if Result then
    begin
      var LOldAggregate := AField.Aggregate;
      LDlg.SaveTo(AField);
      AAggregateChanged := AField.Aggregate <> LOldAggregate;
    end;
  finally
    LDlg.Free;
  end;
end;

{$REGION 'TSCPivotValueDlgForm'}
constructor TSCPivotValueDlgForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);

  { 콘텐츠 여백은 .dfm 의 FPnlContent 가 직접 관리 — 기본 ContentPadding 과 이중으로
    겹치지 않도록 0으로 비운다(SCInputBox/SCCronBuilderDialog 와 같은 관례). }
  ContentPadding := 0;
  FPnlContent.Parent := ContentPanel;

  var LFooter := TSCDialogFooter.Create(Self, [dbOK, dbCancel]);
  LFooter.Parent := ContentPanel;
  LFooter.OnClick := SCEvent(LFooter,
    procedure(AButton: TSCDialogButton)
    begin
      case AButton of
        dbOK:
          begin
            ModalResult := mrOk;
          end;
        dbCancel:
          begin
            ModalResult := mrCancel;
          end;
      end;
    end);

  FillCombos;
end;

function TSCPivotValueDlgForm.AggregateFromIndex(AIndex: Integer): TSCPivotAggregate;
begin
  case AIndex of
    0:
      begin
        Result := pvgSum;
      end;
    1:
      begin
        Result := pvgCount;
      end;
    2:
      begin
        Result := pvgAverage;
      end;
    3:
      begin
        Result := pvgMin;
      end;
    4:
      begin
        Result := pvgMax;
      end;
  else
    begin
      Result := pvgSum;
    end;
  end;
end;

procedure TSCPivotValueDlgForm.FillCombos;
begin
  FCboAggregate.ClearItems;
  FCboAggregate.AddItem(SLang('pivot.agg.sum'), '');
  FCboAggregate.AddItem(SLang('pivot.agg.count'), '');
  FCboAggregate.AddItem(SLang('pivot.agg.avg'), '');
  FCboAggregate.AddItem(SLang('pivot.agg.min'), '');
  FCboAggregate.AddItem(SLang('pivot.agg.max'), '');

  FCboShowAs.ClearItems;
  FCboShowAs.AddItem(SLang('pivot.showas.none'), '');
  FCboShowAs.AddItem(SLang('pivot.showas.pct.grand'), '');
  FCboShowAs.AddItem(SLang('pivot.showas.pct.row'), '');
  FCboShowAs.AddItem(SLang('pivot.showas.pct.col'), '');
  FCboShowAs.AddItem(SLang('pivot.showas.running'), '');
  FCboShowAs.AddItem(SLang('pivot.showas.rank'), '');
end;

function TSCPivotValueDlgForm.IndexFromAggregate(AAggregate: TSCPivotAggregate): Integer;
begin
  case AAggregate of
    pvgSum:
      begin
        Result := 0;
      end;
    pvgCount:
      begin
        Result := 1;
      end;
    pvgAverage:
      begin
        Result := 2;
      end;
    pvgMin:
      begin
        Result := 3;
      end;
    pvgMax:
      begin
        Result := 4;
      end;
  else
    begin
      Result := 0;
    end;
  end;
end;

function TSCPivotValueDlgForm.IndexFromShowAs(AShowAs: TSCPivotShowAs): Integer;
begin
  case AShowAs of
    psNormal:
      begin
        Result := 0;
      end;
    psPercentOfGrandTotal:
      begin
        Result := 1;
      end;
    psPercentOfRowTotal:
      begin
        Result := 2;
      end;
    psPercentOfColumnTotal:
      begin
        Result := 3;
      end;
    psRunningTotal:
      begin
        Result := 4;
      end;
    psRank:
      begin
        Result := 5;
      end;
  else
    begin
      Result := 0;
    end;
  end;
end;

procedure TSCPivotValueDlgForm.LoadFrom(AField: TSCPivotField);
begin
  FLblField.Caption := SLang('pivot.valuedlg.sourcefield') + ' ' + AField.FieldName;
  FEdtCaption.Text := AField.Caption;
  FCboAggregate.ItemIndex := IndexFromAggregate(AField.Aggregate);
  FCboShowAs.ItemIndex := IndexFromShowAs(AField.ShowAs);
  FEdtFormat.Text := AField.DisplayFormat;
end;

procedure TSCPivotValueDlgForm.SaveTo(AField: TSCPivotField);
begin
  { 비워 두면 자동(DisplayCaption 이 FieldName 폴백) — 지운 경우도 그대로 빈 문자열 저장. }
  AField.Caption := FEdtCaption.Text.Trim;
  AField.Aggregate := AggregateFromIndex(FCboAggregate.ItemIndex);
  AField.ShowAs := ShowAsFromIndex(FCboShowAs.ItemIndex);
  { 숫자 서식은 자유 입력 — 검증하지 않는다. 잘못된 서식은 그리드가 셀 단위로 폴백한다. }
  AField.DisplayFormat := FEdtFormat.Text;
end;

function TSCPivotValueDlgForm.ShowAsFromIndex(AIndex: Integer): TSCPivotShowAs;
begin
  case AIndex of
    0:
      begin
        Result := psNormal;
      end;
    1:
      begin
        Result := psPercentOfGrandTotal;
      end;
    2:
      begin
        Result := psPercentOfRowTotal;
      end;
    3:
      begin
        Result := psPercentOfColumnTotal;
      end;
    4:
      begin
        Result := psRunningTotal;
      end;
    5:
      begin
        Result := psRank;
      end;
  else
    begin
      Result := psNormal;
    end;
  end;
end;
{$ENDREGION}

end.
