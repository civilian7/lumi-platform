unit Vcl.ActnList;

{ Delphi's action unit for code written against it: the platform's actions (Vcl.ActionList) under Delphi's names -
  the same classes, so a control's Action, a list's actions and the form file are one. A compatibility layer
  only: new code (and the form units the IDE writes) uses Vcl.ActionList. }

interface

{$REGION 'uses'}
uses
  Vcl.ActionList;
{$ENDREGION}

type
  TShortCut = Vcl.ActionList.TShortCut;
  TShortCutList = Vcl.ActionList.TShortCutList;
  TImageIndex = Vcl.ActionList.TImageIndex;
  TImageName = Vcl.ActionList.TImageName;
  THelpType = Vcl.ActionList.THelpType;
  THelpContext = Vcl.ActionList.THelpContext;
  TActionListState = Vcl.ActionList.TActionListState;
  THintEvent = Vcl.ActionList.THintEvent;
  TContainedAction = Vcl.ActionList.TContainedAction;
  TContainedActionClass = Vcl.ActionList.TContainedActionClass;
  TCustomAction = Vcl.ActionList.TCustomAction;
  TCustomActionClass = Vcl.ActionList.TCustomActionClass;
  TAction = Vcl.ActionList.TAction;
  TCustomActionList = Vcl.ActionList.TCustomActionList;
  TActionList = Vcl.ActionList.TActionList;
  TActionLink = Vcl.ActionList.TActionLink;
  TActionLinkClass = Vcl.ActionList.TActionLinkClass;

const
  { an alias of an enumeration does not bring its values along }
  htKeyword = Vcl.ActionList.htKeyword;
  htContext = Vcl.ActionList.htContext;
  asNormal = Vcl.ActionList.asNormal;
  asSuspended = Vcl.ActionList.asSuspended;
  asSuspendedEnabled = Vcl.ActionList.asSuspendedEnabled;

implementation

end.
