/// <summary>
///   드롭다운 안에 놓을 <b>프레임의 베이스</b>. IDE 디자이너로 내용을 그려 놓고
///   <c>TSCDropdownEdit.DropdownControl</c> 에 대입하면 됩니다.
/// </summary>
/// <remarks>
///   드롭다운 내용은 아무 <c>TWinControl</c> 이나 될 수 있습니다 — 이 베이스는 그중
///   <b>프레임으로 만들 때</b> 매번 다시 짜게 되는 것을 미리 갖춰 둔 것입니다.
///   <list type="bullet">
///     <item>스스로 닫고 값을 돌려주기 (<see cref="Confirm"/> / <see cref="Cancel"/>)</item>
///     <item>열릴 때 에디트의 현재 값 받기 (<see cref="PrepareDropdown"/>)</item>
///     <item>필요한 높이를 스스로 알리기 (<see cref="DropdownPreferredHeight"/>)</item>
///     <item>테마·언어 자동 연동 (<c>TSCFrame</c> 에서 상속)</item>
///   </list>
///
///   <para>쓰는 법 — 이 클래스를 상속한 프레임을 만들고, 사용자가 고르는 지점에서
///   <c>Confirm(값)</c> 을 부릅니다. 호스트가 그 값을 <c>Text</c> 에 넣고 닫습니다.</para>
///
///   <code>
///   procedure TframeMyPicker.ItemClick(Sender: TObject);
///   begin
///     Confirm(TSCButton(Sender).Caption);
///   end;
///
///   // 호스트 쪽
///   FPicker := TframeMyPicker.Create(Self);
///   Edit.DropdownHeight := 0;            // 0 = 프레임이 정한 높이를 쓴다
///   Edit.DropdownControl := FPicker;
///   </code>
///
///   주의: 프레임의 <b>수명은 앱이 갖습니다</b>. 드롭다운은 열 때 <c>Parent</c> 를 잡고 닫을 때
///   놓을 뿐 해제하지 않습니다. 닫히면 창 핸들이 파괴되므로 스크롤 위치·포커스 같은
///   핸들 상태는 초기화되고, 필드에 담아 둔 값은 남습니다.
/// </remarks>
unit SCDropdownFrame;

interface

{$REGION 'uses'}
uses
  System.Classes,
  SCButtonEdit,
  SCFrame;
{$ENDREGION}

type
  /// <summary>드롭다운 내용으로 쓰는 프레임의 베이스.</summary>
  TSCDropdownFrame = class(TSCFrame, ISCDropdownContent)
  private
    FHost: ISCDropdownHost;
    FValue: string;
  protected
    { ISCDropdownContent }
    procedure SetDropdownHost(const AHost: ISCDropdownHost);
    /// <summary>
    ///   열리기 직전 호출됩니다. 에디트의 현재 값이 <see cref="Value"/> 에 담깁니다.
    /// </summary>
    /// <remarks>
    ///   파생에서 override 해 지금 값에 맞춰 화면을 맞추십시오(선택 항목 강조 등).
    ///   <b><c>inherited</c> 를 먼저 호출</b>해야 <c>Value</c> 가 채워집니다.
    /// </remarks>
    procedure PrepareDropdown(const AValue: string); virtual;
    /// <summary>
    ///   이 프레임이 바라는 높이(device px). 기본은 디자이너에서 잡은 <c>Height</c>.
    /// </summary>
    /// <remarks>
    ///   주의: 호스트는 <c>DropdownHeight</c> 가 0 일 때만 이 값을 씁니다 — 앱이 지정한
    ///   높이를 내용이 말없이 덮으면 "높이를 정했는데 안 먹는" 상태가 됩니다.
    /// </remarks>
    function  DropdownPreferredHeight: Integer; virtual;

    /// <summary>값을 확정하고 드롭다운을 닫습니다.</summary>
    /// <param name="AValue">에디트에 넣을 값.</param>
    /// <remarks>호스트가 없으면(드롭다운 밖에서 쓰이는 중) 아무 일도 하지 않습니다.</remarks>
    procedure Confirm(const AValue: string);
    /// <summary>값을 바꾸지 않고 드롭다운을 닫습니다.</summary>
    procedure Cancel;

    /// <summary>지금 이 프레임을 띄운 호스트. 드롭다운 밖이면 <c>nil</c>.</summary>
    property Host: ISCDropdownHost read FHost;
  public
    /// <summary>열릴 때 호스트가 건넨 값(에디트의 현재 텍스트).</summary>
    property Value: string read FValue;
  end;

implementation

{$REGION 'TSCDropdownFrame'}
procedure TSCDropdownFrame.SetDropdownHost(const AHost: ISCDropdownHost);
begin
  FHost := AHost;
end;

procedure TSCDropdownFrame.PrepareDropdown(const AValue: string);
begin
  FValue := AValue;
end;

function TSCDropdownFrame.DropdownPreferredHeight: Integer;
begin
  Result := Height;
end;

procedure TSCDropdownFrame.Confirm(const AValue: string);
begin
  if FHost = nil then
  begin
    Exit;
  end;

  { 주의: 지역 변수로 옮겨 부른다 — AcceptDropdownValue 안에서 드롭다운이 닫히며
    SetDropdownHost(nil) 이 돌아오므로, FHost 를 그대로 쓰면 호출 도중 비워진다. }
  var LHost := FHost;
  LHost.AcceptDropdownValue(AValue);
end;

procedure TSCDropdownFrame.Cancel;
begin
  if FHost = nil then
  begin
    Exit;
  end;

  var LHost := FHost;
  LHost.CloseDropdown;
end;
{$ENDREGION}

end.
