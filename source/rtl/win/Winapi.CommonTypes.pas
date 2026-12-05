unit Winapi.CommonTypes;

{ the platform's mode, written here: the RTL's units (in their own modes) are built with these units }
{$mode unleashed}

{ The part of Delphi's Winapi.CommonTypes that SC uses,. }

interface

{$SCOPEDENUMS ON}

type
  AsyncStatus = (Started = 0, Completed = 1, Canceled = 2, Error = 3);
  PAsyncStatus = ^AsyncStatus;

implementation

end.
