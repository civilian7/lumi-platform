unit SCPlatformExtCtrls;

{ What SC's units use from Vcl.ExtCtrls, on the platform (FPC only; the port
  build aliases Vcl.ExtCtrls to this unit): TTimer is the platform's
  (Vcl.Timers: OnTimer on the thread that enabled it), and the VCL's bevel
  enumerations. }

interface

uses
  export Vcl.Timers;

type
  TBevelCut = (bvNone, bvLowered, bvRaised, bvSpace);
  TBevelShape = (bsBox, bsFrame, bsTopLine, bsBottomLine, bsLeftLine, bsRightLine, bsSpacer);
  TBevelStyle = (bsLowered, bsRaised);
  TBevelWidth = 1..MaxInt;

implementation

end.
