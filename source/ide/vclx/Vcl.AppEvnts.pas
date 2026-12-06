unit Vcl.AppEvnts;

{ Delphi's Vcl.AppEvnts for MoonCompiler (FPC): the platform's
  TApplicationEvents (Vcl.Base.Forms), with OnShortCut in Delphi's form - the key
  message as a TWMKey. }

interface

uses
  Winapi.Windows, Winapi.Messages, Classes, Win32.UI.WindowsAndMessaging, Vcl.Base.Forms, Vcl.WinForms;

type
  TShortCutEvent = Vcl.WinForms.TShortCutEvent;
  { Delphi's: the message as Winapi.Windows.TMsg }
  TMessageEvent = procedure(var Msg: TMsg; var Handled: Boolean) of object;

  TApplicationEvents = class(Vcl.Base.Forms.TApplicationEvents)
  private
    FOnVclShortCut: TShortCutEvent;
    FOnVclMessage: TMessageEvent;
    procedure SetOnVclMessage(AValue: TMessageEvent);
    procedure Message(var AMsg: Win32.UI.WindowsAndMessaging.MSG; var AHandled: Boolean);
    procedure SetOnVclShortCut(AValue: TShortCutEvent);
    procedure ShortCut(AKey: Word; AShift: TShiftState; var AHandled: Boolean);
  published
    property OnShortCut: TShortCutEvent read FOnVclShortCut write SetOnVclShortCut;
    property OnMessage: TMessageEvent read FOnVclMessage write SetOnVclMessage;
  end;

implementation

procedure TApplicationEvents.SetOnVclShortCut(AValue: TShortCutEvent);
begin
  FOnVclShortCut := AValue;
  if Assigned(AValue) then
    inherited OnShortCut := ShortCut
  else
    inherited OnShortCut := nil;
end;

procedure TApplicationEvents.SetOnVclMessage(AValue: TMessageEvent);
begin
  FOnVclMessage := AValue;
  if Assigned(AValue) then
    inherited OnMessage := Message
  else
    inherited OnMessage := nil;
end;

{ the platform's MSG and Delphi's TMsg are the same record (winuser.h) }
procedure TApplicationEvents.Message(var AMsg: Win32.UI.WindowsAndMessaging.MSG; var AHandled: Boolean);
begin
  FOnVclMessage(TMsg(Pointer(@AMsg)^), AHandled);
end;

procedure TApplicationEvents.ShortCut(AKey: Word; AShift: TShiftState; var AHandled: Boolean);
var
  Key: TWMKey;
begin
  Key := Default(TWMKey);
  Key.Msg := if ssAlt in AShift then WM_SYSKEYDOWN else WM_KEYDOWN;
  Key.CharCode := AKey;
  { lParam bit 29: the Alt key is down (Delphi's KeyDataToShiftState reads it) }
  if ssAlt in AShift then
    Key.KeyData := $20000000;
  FOnVclShortCut(Key, AHandled);
end;

end.
