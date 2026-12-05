unit Vcl.ActnList;

{ Delphi's action unit for code written against it: the platform's actions (SCActionList) under Delphi's names -
  the same classes, so a control's Action, a list's actions and the form file are one. A compatibility layer
  only: new code (and the form units the IDE writes) uses SCActionList. }

interface

{$REGION 'uses'}
uses
  SCActionList;
{$ENDREGION}

type
  TShortCut = SCActionList.TShortCut;
  TShortCutList = SCActionList.TShortCutList;
  TImageIndex = SCActionList.TImageIndex;
  TImageName = SCActionList.TImageName;
  THelpType = SCActionList.THelpType;
  THelpContext = SCActionList.THelpContext;
  TActionListState = SCActionList.TActionListState;
  THintEvent = SCActionList.THintEvent;
  TContainedAction = SCActionList.TContainedAction;
  TContainedActionClass = SCActionList.TContainedActionClass;
  TCustomAction = SCActionList.TCustomAction;
  TCustomActionClass = SCActionList.TCustomActionClass;
  TAction = SCActionList.TAction;
  TCustomActionList = SCActionList.TCustomActionList;
  TActionList = SCActionList.TActionList;
  TActionLink = SCActionList.TActionLink;
  TActionLinkClass = SCActionList.TActionLinkClass;

const
  { an alias of an enumeration does not bring its values along }
  htKeyword = SCActionList.htKeyword;
  htContext = SCActionList.htContext;
  asNormal = SCActionList.asNormal;
  asSuspended = SCActionList.asSuspended;
  asSuspendedEnabled = SCActionList.asSuspendedEnabled;

implementation

end.
