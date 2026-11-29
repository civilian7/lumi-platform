/// <summary>
///   포커스를 가진 컨트롤에 <b>표준 편집 동작</b>(잘라내기·복사·붙여넣기·삭제·전체 선택)을
///   물어보고 시키는 계약.
/// </summary>
/// <remarks>
///   <para>주의: <b>왜 계약이 필요한가</b> — 지금까지 편집 컨트롤은 각자 <c>CopyToClipboard</c>
///   같은 메서드를 갖고 있었고 이름도 우연히 같았지만, <b>바깥에서 그것을 부를 방법이
///   없었다</b>. 그래서 툴바에 '복사' 단추를 놓으려면 앱이 컨트롤 종류를 일일이 판별해야
///   했고, 새 편집 컨트롤이 생기면 그 판별문을 다시 고쳐야 했다.</para>
///
///   <para>주의: <b>물어보는 것과 시키는 것을 가른다.</b> 단추를 회색으로 만들려면 "지금 할 수
///   있는가" 를 알아야 하는데, 그것을 실행 함수의 반환값으로 알면 <b>이미 실행된 뒤</b>다.
///   <c>CanXxx</c> 를 따로 두는 이유다.</para>
///
///   <para>구현은 이미 있는 메서드를 그대로 이어 주면 된다 — <c>TSCEdit</c>·<c>TSCMemo</c> 는
///   <c>CopyToClipboard</c>·<c>CutToClipboard</c>·<c>PasteFromClipboard</c>·<c>SelectAll</c>·
///   <c>DeleteSelection</c> 을 이미 갖고 있다.</para>
/// </remarks>
unit SCEditTarget;

interface

{$REGION 'uses'}
uses
  System.Classes,
  Vcl.Controls;
{$ENDREGION}

type
  /// <summary>표준 편집 동작을 받는 컨트롤이 구현하는 계약.</summary>
  ISCEditTarget = interface
    ['{2B7E4A19-6C35-4F8D-9A02-5E1D7C3B4F60}']
    /// <summary>지금 잘라낼 수 있는가(선택이 있고 읽기 전용이 아닌가).</summary>
    /// <returns>가능하면 True.</returns>
    function  CanCut: Boolean;
    /// <summary>지금 복사할 수 있는가(선택이 있는가).</summary>
    /// <returns>가능하면 True.</returns>
    function  CanCopy: Boolean;
    /// <summary>지금 붙여넣을 수 있는가(클립보드에 쓸 것이 있고 읽기 전용이 아닌가).</summary>
    /// <returns>가능하면 True.</returns>
    function  CanPaste: Boolean;
    /// <summary>지금 지울 수 있는가.</summary>
    /// <returns>가능하면 True.</returns>
    function  CanDelete: Boolean;
    /// <summary>지금 전체 선택할 수 있는가(내용이 있는가).</summary>
    /// <returns>가능하면 True.</returns>
    function  CanSelectAll: Boolean;

    /// <summary>선택 영역을 잘라낸다.</summary>
    procedure EditCut;
    /// <summary>선택 영역을 복사한다.</summary>
    procedure EditCopy;
    /// <summary>클립보드 내용을 넣는다.</summary>
    procedure EditPaste;
    /// <summary>선택 영역을 지운다(클립보드에 넣지 않는다).</summary>
    procedure EditDelete;
    /// <summary>전체를 선택한다.</summary>
    procedure EditSelectAll;
  end;

  /// <summary>실행 취소·다시 실행을 받는 컨트롤이 구현하는 계약.</summary>
  /// <remarks><see cref="ISCEditTarget"/> 와 나눈 것은 되돌리기 기록이 없는 컨트롤(목록·뷰어)이 빈 구현을 들고 있지 않게 하려는 것이다.</remarks>
  ISCUndoTarget = interface
    ['{5E0C9B21-7A4D-4C36-8F15-2D6B9A3E1C47}']
    /// <summary>되돌릴 편집이 있는가.</summary>
    /// <returns>있으면 True.</returns>
    function  CanUndo: Boolean;
    /// <summary>다시 실행할 편집이 있는가.</summary>
    /// <returns>있으면 True.</returns>
    function  CanRedo: Boolean;
    /// <summary>마지막 편집을 되돌린다.</summary>
    procedure EditUndo;
    /// <summary>되돌린 편집을 다시 실행한다.</summary>
    procedure EditRedo;
  end;

/// <summary>지금 포커스를 가진 컨트롤에서 편집 계약을 찾는다.</summary>
/// <remarks>
///   주의: <b>부모로 거슬러 올라간다</b> — 포커스가 컨트롤 안의 자식(내부 편집기 등)에 있어도
///   그것을 품은 컨트롤이 계약을 구현하고 있으면 그쪽으로 잇는다. 그러지 않으면 "안쪽을
///   눌렀을 때만 복사가 안 되는" 상태가 된다.
/// </remarks>
/// <param name="AControl">시작 컨트롤. <c>nil</c> 이면 <c>Screen.ActiveControl</c> 부터.</param>
/// <returns>찾은 계약. 없으면 <c>nil</c>.</returns>
function SCFindEditTarget(AControl: TWinControl = nil): ISCEditTarget;

/// <summary>편집 계약을 구현한 컨트롤 자신을 찾는다 — <see cref="SCFindEditTarget"/> 와 같은 길로 거슬러 올라간다.</summary>
/// <remarks>같은 컨트롤에서 다른 계약(<see cref="ISCUndoTarget"/>)을 함께 물을 때 쓴다.</remarks>
/// <param name="AControl">시작 컨트롤. <c>nil</c> 이면 <c>Screen.ActiveControl</c> 부터.</param>
/// <returns>찾은 컨트롤. 없으면 <c>nil</c>.</returns>
function SCFindEditControl(AControl: TWinControl = nil): TControl;

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  Vcl.Forms;
{$ENDREGION}

function SCFindEditTarget(AControl: TWinControl): ISCEditTarget;
begin
  Result := nil;

  var LControl: TControl := AControl;
  if not Assigned(LControl) then
  begin
    LControl := Screen.ActiveControl;
  end;

  while Assigned(LControl) do
  begin
    if Supports(LControl, ISCEditTarget, Result) then
    begin
      Exit;
    end;

    LControl := LControl.Parent;
  end;

  Result := nil;
end;

function SCFindEditControl(AControl: TWinControl): TControl;
begin
  Result := AControl;
  if not Assigned(Result) then
  begin
    Result := Screen.ActiveControl;
  end;

  while Assigned(Result) do
  begin
    if Supports(Result, ISCEditTarget) then
    begin
      Exit;
    end;

    Result := Result.Parent;
  end;
end;

end.
