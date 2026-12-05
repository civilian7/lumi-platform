unit Winapi.CommonTypes;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ The part of Delphi's Winapi.CommonTypes that SC uses, for MoonCompiler (FPC). }

interface

{$SCOPEDENUMS ON}

type
  AsyncStatus = (Started = 0, Completed = 1, Canceled = 2, Error = 3);
  PAsyncStatus = ^AsyncStatus;

implementation

end.
