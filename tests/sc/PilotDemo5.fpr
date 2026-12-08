program PilotDemo5;

{ Port pilot P5: the IDE's object inspector. A TObjectInspector lists the
  published properties of a TButton through RTTI, shows their values, and a
  value set through the inspector's source reaches the button.

  PilotDemo5            shows the form
  PilotDemo5 <file.bmp> inspects, edits, prints each step, paints the form into
                        the file and quits (exit code 1 if a step fails) }

uses
  SysUtils, Classes, Rtti, Vcl.WinForms, Vcl.WinControls,
  Vcl.Controls, Vcl.Buttons, Vcl.Inspector, Vcl.Inspector.Types;

type
  { VisibleItems is protected: reached through a descendant here }
  TInspectorAccess = class(TObjectInspector);

  TPilot = class(TWinForm)
  public
    Inspector: TObjectInspector;
    Button: TButton;
    procedure Build;
  end;

procedure TPilot.Build;
begin
  Caption := 'SC port pilot 5';
  SetBounds(100, 100, 560, 420);

  Inspector := TObjectInspector.Create(Self);
  Inspector.Parent := Self;
  Inspector.Align := alLeft;
  Inspector.Width := 300;

  Button := TButton.Create(Self);
  Button.Name := 'SaveButton';
  Button.Parent := Self;
  Button.SetBounds(330, 24, 160, 34);
  Button.Caption := '저장';

  Inspector.Component := Button;
end;

var
  Pilot: TPilot;
  Failures: Integer = 0;

procedure Check(const AStep: string; AOk: Boolean; const ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AStep, ': ', ADetail);
  if not AOk then
    Inc(Failures);
end;

function FindItem(const AName: string): TInspectorItem;
begin
  for var Item in TInspectorAccess(Pilot.Inspector).VisibleItems do
    if SameText(Item.Name, AName) then
      Exit(Item);
  Result := nil;
end;

begin
  Application.Initialize;
  Pilot := TPilot.CreateNew(Application);
  Pilot.Build;
  if ParamCount >= 1 then
  begin
    Pilot.Show;
    Application.ProcessMessages;
    var Inspector := Pilot.Inspector;
    Check('list', TInspectorAccess(Inspector).VisibleItems.Count > 10, 'visible items=' + IntToStr(TInspectorAccess(Inspector).VisibleItems.Count));

    if GetEnvironmentVariable('PILOT_TRACE') <> '' then
      for var Item in TInspectorAccess(Inspector).VisibleItems do
        Write(ErrOutput, Item.Name, ' ');
    var CaptionItem := FindItem('Caption');
    Check('caption item', Assigned(CaptionItem),
      if Assigned(CaptionItem) then 'value="' + Inspector.Source.GetValueText(CaptionItem) + '"' else 'missing');

    var WidthItem := FindItem('Width');
    Check('width item', Assigned(WidthItem),
      if Assigned(WidthItem) then 'value=' + Inspector.Source.GetValueText(WidthItem) else 'missing');

    if Assigned(CaptionItem) then
    begin
      Inspector.Source.SetValue(CaptionItem, TValue.From<string>('주문 저장'));
      Application.ProcessMessages;
      Check('edit', Pilot.Button.Caption = '주문 저장', 'button caption="' + Pilot.Button.Caption + '"');
    end;

    Pilot.SaveScreenshot(ParamStr(1));
    if Failures > 0 then
      Halt(1);
    Exit;
  end;
  Pilot.Show;
  Application.Run;
end.
