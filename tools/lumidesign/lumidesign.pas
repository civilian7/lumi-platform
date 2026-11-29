program lumidesign;

(* Design host: what an IDE does with the platform's packages, from the
  command line. Built against the run-time packages (rtl, winapi, ui,
  data) like an application, it loads the design-time packages at run
  time, as Delphi's IDE loads a .bpl, and calls their Register procedures.

    lumidesign palette [--json]   load every design-time package of the
                                 platform (redist\win64\dcl*.fpl), list the
                                 registered components: page, class, unit,
                                 package, published properties and events
    lumidesign check   [--json]   the design-host contract, checked: package
                                 kinds, registration, design mode (a form with
                                 a designer gets the input, its controls run no
                                 event handler), unload and reload

  With --json the result is one JSON object on stdout.
  Exit code: 0 success, 1 failed check, 2 usage. *)

{$APPTYPE CONSOLE}

uses
  mormot.core.base, mormot.core.unicode, mormot.core.text, mormot.core.variants,
  Windows, SysUtils, Classes, TypInfo,
  Win32.Foundation, Win32.UI.WindowsAndMessaging, Win32.Macros,
  UI.Styles, UI.Graphics, UI.Controls, UI.Forms, UI.StdCtrls;

type
  { the REGPROCS export of a package (doc\DYNAMIC_PACKAGES.md) }
  TRegProc = record
    Proc: procedure;
    UnitName: PShortString;
  end;
  PRegProcs = ^TRegProcs;
  TRegProcs = record
    Count: PtrUInt;
    Procs: array[1..MaxInt div SizeOf(TRegProc)] of TRegProc;
  end;

  TRegistered = record
    Page: string;
    ComponentClass: TComponentClass;
    Package: string;
  end;

  TLoaded = record
    FileName: string;
    Handle: HMODULE;
    Flags: Cardinal;
  end;

  { the IDE side of design mode: selects the control under a click }
  TSelectDesigner = class(TDesigner)
    Selected: TControl;
    Messages, Overlays: Integer;
    function IsDesignMsg(AForm: TWinControl; AMsg: Cardinal; AWParam: WPARAM; ALParam: LPARAM): Boolean; override;
    procedure PaintOverlay(AForm: TWinControl; ACanvas: TCanvas); override;
  end;

  TComponentAccess = class(TComponent);

const
  { the designer's own marks, not the application's CSS }
  SelectionColor: TStyleColor = (Rgb: $0067C0; A: 1);

type
  TClickCounter = class
    Clicks: Integer;
    procedure Click(Sender: TObject);
  end;

var
  Registered: array of TRegistered;
  Loading: string;
  JsonOut: Boolean;
  Checks: TDocVariantData;
  Failures: Integer;

procedure CollectComponents(const Page: string; ComponentClasses: array of TComponentClass);
var
  C: TComponentClass;
begin
  for C in ComponentClasses do
  begin
    SetLength(Registered, Length(Registered) + 1);
    { Page may live in the package's data: copy it before the package goes }
    Registered[High(Registered)].Page := Copy(Page, 1, MaxInt);
    Registered[High(Registered)].ComponentClass := C;
    Registered[High(Registered)].Package := Loading;
  end;
end;

function TSelectDesigner.IsDesignMsg(AForm: TWinControl; AMsg: Cardinal; AWParam: WPARAM; ALParam: LPARAM): Boolean;
begin
  Inc(Messages);
  if AMsg = WM_LBUTTONDOWN then
  begin
    Selected := AForm.ControlAt(GET_X_LPARAM(ALParam) / AForm.Scale, GET_Y_LPARAM(ALParam) / AForm.Scale);
    AForm.RequestPaint;
  end;
  Result := True;
end;

procedure TSelectDesigner.PaintOverlay(AForm: TWinControl; ACanvas: TCanvas);
var
  X, Y: Single;
begin
  Inc(Overlays);
  if Assigned(Selected) and (Selected <> AForm) then
  begin
    Selected.FormOrigin(X, Y);
    ACanvas.FrameRect(X - 2, Y - 2, Selected.Width + 4, Selected.Height + 4, SelectionColor);
  end;
end;

function Pick(ACond: Boolean; const AYes, ANo: string): string;
begin
  if ACond then Result := AYes else Result := ANo;
end;

function JsonText(const AValue: Variant): string;
begin
  Result := Utf8ToString(_Safe(AValue)^.ToJson);
end;

procedure TClickCounter.Click(Sender: TObject);
begin
  Inc(Clicks);
end;

{ ---- packages ---- }

function RedistDir: string;
begin
  Result := ExpandFileName(ExtractFilePath(ParamStr(0)) + '..\redist\win64\');
end;

function DesignPackageFiles: TStringArray;
var
  SR: TSearchRec;
begin
  Result := nil;
  if FindFirst(RedistDir + 'dcl*.fpl', faAnyFile, SR) = 0 then
  try
    repeat
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := RedistDir + SR.Name;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

{ Load a design-time package and run its Register procedures, Delphi's
  install step. }
function InstallPackage(const AFile: string): TLoaded;
var
  Flags: PCardinal;
  Table: PRegProcs;
  I: Integer;
begin
  Result.FileName := ExtractFileName(AFile);
  Result.Handle := LoadPackage(AFile);
  Flags := Pointer(GetProcAddress(Result.Handle, 'PACKAGEFLAGS'));
  Result.Flags := 0;
  if Assigned(Flags) then
    Result.Flags := Flags^;
  Table := Pointer(GetProcAddress(Result.Handle, 'REGPROCS'));
  if Table = nil then
    raise Exception.CreateFmt('%s: no REGPROCS export (a run-only package installs nothing)', [Result.FileName]);
  Loading := Result.FileName;
  RegisterComponentsProc := CollectComponents;
  try
    for I := 1 to Table^.Count do
      if Assigned(Table^.Procs[I].Proc) then
        Table^.Procs[I].Proc();
  finally
    RegisterComponentsProc := nil;
    Loading := '';
  end;
end;

procedure UninstallPackage(var APackage: TLoaded);
var
  I, J: Integer;
begin
  J := 0;
  for I := 0 to High(Registered) do
    if Registered[I].Package <> APackage.FileName then
    begin
      Registered[J] := Registered[I];
      Inc(J);
    end;
  SetLength(Registered, J);
  UnloadPackage(APackage.Handle);
  APackage.Handle := 0;
end;

{ ---- output ---- }

function TypeText(AInfo: PTypeInfo): RawUtf8;
begin
  Result := StringToUtf8(string(AInfo^.Name));
end;

function ComponentJson(const R: TRegistered): Variant;
var
  Props, Events: TDocVariantData;
  List: PPropList;
  N, I: Integer;
  Info: PPropInfo;
begin
  Props.InitFast(dvArray);
  Events.InitFast(dvArray);
  N := GetPropList(R.ComponentClass, List);
  try
    for I := 0 to N - 1 do
    begin
      Info := List^[I];
      if Info^.PropType^.Kind = tkMethod then
        Events.AddItem(StringToUtf8(string(Info^.Name)))
      else
        Props.AddItem(_ObjFast(['name', StringToUtf8(string(Info^.Name)), 'type', TypeText(Info^.PropType)]));
    end;
  finally
    FreeMem(List);
  end;
  Result := _ObjFast(['page', StringToUtf8(R.Page), 'class', StringToUtf8(R.ComponentClass.ClassName),
    'unit', StringToUtf8(R.ComponentClass.UnitName), 'package', StringToUtf8(R.Package),
    'ancestor', StringToUtf8(R.ComponentClass.ClassParent.ClassName),
    'properties', Variant(Props), 'events', Variant(Events)]);
end;

procedure Check(AOk: Boolean; const AName: string; const ADetail: string = '');
begin
  if not AOk then
    Inc(Failures);
  Checks.AddItem(_ObjFast(['check', StringToUtf8(AName), 'pass', AOk, 'detail', StringToUtf8(ADetail)]));
  if not JsonOut then
  begin
    if AOk then Write('[OK]   ') else Write('[FAIL] ');
    WriteLn(AName, '  ', ADetail);
  end;
end;

function Palette: Boolean;
var
  Files: TStringArray;
  Loaded: array of TLoaded;
  Items: TDocVariantData;
  F: string;
  I: Integer;
begin
  Files := DesignPackageFiles;
  Items.InitFast(dvArray);
  SetLength(Loaded, 0);
  for F in Files do
  begin
    SetLength(Loaded, Length(Loaded) + 1);
    Loaded[High(Loaded)] := InstallPackage(F);
  end;
  for I := 0 to High(Registered) do
    if JsonOut then
      Items.AddItem(ComponentJson(Registered[I]))
    else
      WriteLn(Format('%-10s %-14s %-18s %s', [Registered[I].Page, Registered[I].ComponentClass.ClassName,
        Registered[I].ComponentClass.UnitName, Registered[I].Package]));
  for I := High(Loaded) downto 0 do
    UninstallPackage(Loaded[I]);
  if JsonOut then
    WriteLn(JsonText(_ObjFast(['ok', True, 'command', 'palette', 'components', Variant(Items)])));
  Result := Length(Files) > 0;
end;

function FindRegistered(const AClass: string): TComponentClass;
var
  R: TRegistered;
begin
  for R in Registered do
    if SameText(R.ComponentClass.ClassName, AClass) then
      Exit(R.ComponentClass);
  Result := nil;
end;

procedure ClickAt(AForm: TForm; AControl: TControl);
var
  X, Y: Single;
  P: LPARAM;
begin
  AControl.FormOrigin(X, Y);
  P := MAKELPARAM(Round((X + AControl.Width / 2) * AForm.Scale), Round((Y + AControl.Height / 2) * AForm.Scale));
  SendMessageW(AForm.Handle, WM_LBUTTONDOWN, MK_LBUTTON, P);
  SendMessageW(AForm.Handle, WM_LBUTTONUP, 0, P);
end;

function CheckContract: Boolean;
var
  Files: TStringArray;
  Pkg: TLoaded;
  Form: TForm;
  ButtonClass: TComponentClass;
  Button: TButton;
  Designer: TSelectDesigner;
  Counter: TClickCounter;
  Pass: Integer;
  Names: string;
  R: TRegistered;
begin
  Files := DesignPackageFiles;
  Check(Length(Files) > 0, 'design-time packages found', RedistDir + 'dcl*.fpl');
  if Length(Files) = 0 then
    Exit(False);
  for Pass := 1 to 2 do
  begin
    Pkg := InstallPackage(Files[0]);
    Check(Pkg.Flags and 1 <> 0, Format('round %d: %s is design-only (PACKAGEFLAGS)', [Pass, Pkg.FileName]),
      IntToStr(Pkg.Flags));
    Names := '';
    for R in Registered do
      Names := Names + R.Page + '/' + R.ComponentClass.ClassName + ' ';
    Check((FindRegistered('TButton') <> nil) and (FindRegistered('TDataWindow') <> nil),
      '  Register called through REGPROCS', Trim(Names));
    ButtonClass := FindRegistered('TButton');
    Check((ButtonClass <> nil) and (ButtonClass = TButton), '  registered class is the host''s TButton (one ui)');

    { a form open in the designer }
    Form := TForm.Create(nil);
    Designer := TSelectDesigner.Create;
    Counter := TClickCounter.Create;
    try
      TComponentAccess(Form).SetDesigning(True);
      Form.Caption := 'design';
      Button := TButton(ButtonClass.Create(Form));
      Button.Name := 'Button1';
      Button.Parent := Form;
      Button.SetBounds(40, 40, 120, 32);
      Button.Caption := '저장';
      Button.OnClick := Counter.Click;
      Check(csDesigning in Button.ComponentState, '  child created in design mode (csDesigning)');
      Form.Show;
      Form.Designer := Designer;
      ClickAt(Form, Button);
      Application.ProcessMessages;
      Check((Designer.Selected = Button) and (Counter.Clicks = 0),
        '  designer gets the click, OnClick does not run',
        Format('selected=%s clicks=%d messages=%d', [Pick(Assigned(Designer.Selected), 'Button1', 'nil'),
          Counter.Clicks, Designer.Messages]));
      Form.SaveScreenshot(ExtractFilePath(ParamStr(0)) + '..\out\lumidesign.bmp');
      Check(Designer.Overlays > 0, '  designer paints its overlay', IntToStr(Designer.Overlays) + ' times');
      Form.Designer := nil;
      ClickAt(Form, Button);
      Application.ProcessMessages;
      Check(Counter.Clicks = 1, '  without a designer the click reaches the button', IntToStr(Counter.Clicks));
    finally
      Form.Free;
      Designer.Free;
      Counter.Free;
    end;
    UninstallPackage(Pkg);
    Check(Length(Registered) = 0, '  unloaded, palette empty');
  end;
  Result := Failures = 0;
end;

var
  Command: string;
  I: Integer;
  Ok: Boolean;
begin
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  Command := LowerCase(ParamStr(1));
  for I := 2 to ParamCount do
    if ParamStr(I) = '--json' then
      JsonOut := True;
  Checks.InitFast(dvArray);
  Application.Initialize;
  try
    if Command = 'palette' then
      Ok := Palette
    else if Command = 'check' then
    begin
      Ok := CheckContract;
      if JsonOut then
        WriteLn(JsonText(_ObjFast(['ok', Ok, 'command', 'check', 'checks', Variant(Checks)])))
      else
        WriteLn('DESIGN_CHECK ', Pick(Ok, 'OK', 'FAIL'), ' failures=', Failures);
    end
    else
    begin
      WriteLn('usage: lumidesign palette|check [--json]');
      Halt(2);
    end;
  except
    on E: Exception do
    begin
      WriteLn('lumidesign: ', E.ClassName, ': ', E.Message);
      Halt(1);
    end;
  end;
  if Ok then Halt(0) else Halt(1);
end.
