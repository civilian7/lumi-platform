/// <summary>
///   표준 편집 명령(잘라내기·복사·붙여넣기·삭제·전체 선택)을 명령 매니저에 등록한다.
///   툴바·메뉴·리본이 <b>포커스된 컨트롤</b>에 그대로 시킬 수 있게 된다.
/// </summary>
/// <remarks>
///   <para>주의: <b>대상은 고정되지 않는다.</b> 실행할 때마다 지금 포커스를 가진 컨트롤에서
///   <see cref="ISCEditTarget"/> 를 찾는다(<c>SCFindEditTarget</c>). 그래서 같은 '복사'
///   단추가 편집상자·메모·앞으로 계약을 구현할 어떤 컨트롤에서든 동작한다 —
///   앱이 컨트롤 종류를 판별하는 코드를 갖지 않아도 된다.</para>
///
///   <para>주의: <b>단축키는 등록하지 않는다</b>(<c>ARegisterHotkey=False</c>). 편집 컨트롤은
///   Ctrl+C·Ctrl+V 를 자기 <c>KeyDown</c> 에서 이미 처리하므로, 전역 단축키를 걸면 같은
///   키가 두 곳에서 잡혀 어느 쪽이 먹을지 등록 순서에 달리게 된다. 이 명령들은
///   <b>툴바·메뉴에 올리기 위한 것</b>이다. (<c>SCGridCommands</c> 도 같은 이유로 그렇게 한다.)</para>
///
///   <para>사용: 앱 기동 시 <c>TSCStdCommands.Install;</c> 한 줄.</para>
/// </remarks>
unit SCStdCommands;

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.SysUtils,
  SCCommand;
{$ENDREGION}

type
  /// <summary>표준 편집 명령을 등록하는 도우미.</summary>
  TSCStdCommands = class
  public
    /// <summary>표준 편집 명령을 매니저에 등록한다.</summary>
    /// <remarks>
    ///   주의: 두 번 불러도 안전하다 — 이미 등록된 이름(앱이 먼저 등록한 같은 이름 포함)은 그대로 둔다.
    /// </remarks>
    /// <param name="AManager">등록할 매니저. <c>nil</c> 이면 전역 인스턴스.</param>
    class procedure Install(AManager: TSCCommandManager = nil); static;
  end;

const
  /// <summary>표준 편집 명령의 이름 — 툴바·메뉴가 <c>CommandName</c> 에 적는다.</summary>
  SC_CMD_EDIT_CUT       = 'edit.cut';
  SC_CMD_EDIT_COPY      = 'edit.copy';
  SC_CMD_EDIT_PASTE     = 'edit.paste';
  SC_CMD_EDIT_DELETE    = 'edit.delete';
  SC_CMD_EDIT_SELECTALL = 'edit.selectall';

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Vcl.Clipbrd,
  SCEditTarget,
  SCLang;
{$ENDREGION}

resourcestring
  SStdCut       = '잘라내기';
  SStdCopy      = '복사';
  SStdPaste     = '붙여넣기';
  SStdDelete    = '삭제';
  SStdSelectAll = '모두 선택';
  SStdCategory  = '편집';

  SStdNoTarget  = '편집할 수 있는 곳에 커서를 두세요';
  SStdNoSel     = '먼저 텍스트를 선택하세요';
  SStdReadOnly  = '읽기 전용입니다';
  SStdNoClip    = '클립보드가 비어 있습니다';
  SStdEmpty     = '선택할 내용이 없습니다';

{$REGION 'TSCStdCommands'}

class procedure TSCStdCommands.Install(AManager: TSCCommandManager);
begin
  var LMgr := AManager;
  if not Assigned(LMgr) then
  begin
    LMgr := TSCCommandManager.Instance;
  end;

  if not Assigned(LMgr) then
  begin
    Exit;
  end;

  { 각 명령은 실행 시점에 대상을 다시 찾는다 — 포커스가 옮겨 다니기 때문이다.
    주의: 이미 있는 이름은 건드리지 않는다 — 매니저는 중복 Add 에 있던 명령을 돌려주는데, 그것의 캡션·술어·힌트를 덮으면
    앱이 제 실행기로 등록해 둔 edit.copy 가 표준 술어에 묶여, 편집 대상에 포커스가 없을 때마다 꺼졌다. }

  if LMgr.Get(SC_CMD_EDIT_CUT) = nil then
  begin
    var LCut := LMgr.Add(SC_CMD_EDIT_CUT, '', 'cut',
      procedure
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and LTarget.CanCut then
        begin
          LTarget.EditCut;
        end;
      end, False);
    LCut.Caption := SRes(@SStdCut);
    LCut.Category := SRes(@SStdCategory);
    LCut.EnabledPredicate :=
      function: Boolean
      begin
        var LTarget := SCFindEditTarget;
        Result := Assigned(LTarget) and LTarget.CanCut;
      end;
    LCut.OnUpdate :=
      procedure(ACommand: TSCCommand)
      begin
        var LTarget := SCFindEditTarget;
        if not Assigned(LTarget) then
        begin
          ACommand.DisabledHint := SRes(@SStdNoTarget);
        end
        else
        if not LTarget.CanCopy then
        begin
          ACommand.DisabledHint := SRes(@SStdNoSel);
        end
        else
        begin
          ACommand.DisabledHint := SRes(@SStdReadOnly);
        end;
      end;
  end;

  if LMgr.Get(SC_CMD_EDIT_COPY) = nil then
  begin
    var LCopy := LMgr.Add(SC_CMD_EDIT_COPY, '', 'copy',
      procedure
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and LTarget.CanCopy then
        begin
          LTarget.EditCopy;
        end;
      end, False);
    LCopy.Caption := SRes(@SStdCopy);
    LCopy.Category := SRes(@SStdCategory);
    LCopy.EnabledPredicate :=
      function: Boolean
      begin
        var LTarget := SCFindEditTarget;
        Result := Assigned(LTarget) and LTarget.CanCopy;
      end;
    LCopy.OnUpdate :=
      procedure(ACommand: TSCCommand)
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) then
        begin
          ACommand.DisabledHint := SRes(@SStdNoSel);
        end
        else
        begin
          ACommand.DisabledHint := SRes(@SStdNoTarget);
        end;
      end;
  end;

  if LMgr.Get(SC_CMD_EDIT_PASTE) = nil then
  begin
    var LPaste := LMgr.Add(SC_CMD_EDIT_PASTE, '', 'edit-paste',
      procedure
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and LTarget.CanPaste then
        begin
          LTarget.EditPaste;
        end;
      end, False);
    LPaste.Caption := SRes(@SStdPaste);
    LPaste.Category := SRes(@SStdCategory);
    LPaste.EnabledPredicate :=
      function: Boolean
      begin
        var LTarget := SCFindEditTarget;
        Result := Assigned(LTarget) and LTarget.CanPaste;
      end;
    LPaste.OnUpdate :=
      procedure(ACommand: TSCCommand)
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and not Clipboard.HasFormat(CF_UNICODETEXT) then
        begin
          ACommand.DisabledHint := SRes(@SStdNoClip);
        end
        else
        { 클립보드에 글이 있는데 붙여 넣을 수 없으면 대상이 읽기 전용이다. }
        if Assigned(LTarget) then
        begin
          ACommand.DisabledHint := SRes(@SStdReadOnly);
        end
        else
        begin
          ACommand.DisabledHint := SRes(@SStdNoTarget);
        end;
      end;
  end;

  if LMgr.Get(SC_CMD_EDIT_DELETE) = nil then
  begin
    var LDelete := LMgr.Add(SC_CMD_EDIT_DELETE, '', 'trash',
      procedure
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and LTarget.CanDelete then
        begin
          LTarget.EditDelete;
        end;
      end, False);
    LDelete.Caption := SRes(@SStdDelete);
    LDelete.Category := SRes(@SStdCategory);
    LDelete.EnabledPredicate :=
      function: Boolean
      begin
        var LTarget := SCFindEditTarget;
        Result := Assigned(LTarget) and LTarget.CanDelete;
      end;
    LDelete.DisabledHint := SRes(@SStdNoSel);
  end;

  if LMgr.Get(SC_CMD_EDIT_SELECTALL) = nil then
  begin
    var LAll := LMgr.Add(SC_CMD_EDIT_SELECTALL, '', 'check',
      procedure
      begin
        var LTarget := SCFindEditTarget;
        if Assigned(LTarget) and LTarget.CanSelectAll then
        begin
          LTarget.EditSelectAll;
        end;
      end, False);
    LAll.Caption := SRes(@SStdSelectAll);
    LAll.Category := SRes(@SStdCategory);
    LAll.EnabledPredicate :=
      function: Boolean
      begin
        var LTarget := SCFindEditTarget;
        Result := Assigned(LTarget) and LTarget.CanSelectAll;
      end;
    LAll.DisabledHint := SRes(@SStdEmpty);
  end;
end;

{$ENDREGION}

end.
