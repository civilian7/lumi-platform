unit Winapi.Messages;

{ Delphi's Winapi.Messages for MoonCompiler (FPC): FPC's Messages, plus the
  message records and constants Delphi's unit has besides. }

interface

uses
  Windows, export Messages;

const
  WM_DPICHANGED = $02E0;
  WM_DPICHANGED_BEFOREPARENT = $02E2;
  WM_DPICHANGED_AFTERPARENT = $02E3;
  WM_GETDPISCALEDSIZE = $02E4;

type
  { WM_DPICHANGED: the new DPI and the window's suggested place }
  TWMDpi = record
    Msg: Cardinal;
    MsgFiller: TDWordFiller;
    YDpi: Word;
    XDpi: Word;
    WParamFiller: TDWordFiller;
    ScaledRect: PRect;
    Result: LRESULT;
  end;

  TWMNCActivate = record
    Msg: Cardinal;
    MsgFiller: TDWordFiller;
    Active: BOOL;
    ActiveFiller: TDWordFiller;
    Unused: LPARAM;
    Result: LRESULT;
  end;

implementation

end.
