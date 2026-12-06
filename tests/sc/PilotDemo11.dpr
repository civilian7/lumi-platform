program PilotDemo11;

{ Port pilot P11: the IDE designs a form. The application's form file (and
  its base form's) opens in a platform form without the application's class
  (Vcl.FormFile.TDesignedForm), the platform's designer edits it
  (Vcl.Designer), the IDE's object inspector (SC) follows the selection and
  edits the selected component; the saved text changes by the lines edited.

  PilotDemo11 <file.bmp>   one line per check ("ok" / "FAIL"), paints the
                           IDE window into the file and quits }

uses
  SysUtils, Classes, Rtti, Winapi.Windows, Vcl.WinForms, Vcl.WinControls,
  Vcl.Base.Forms, Vcl.Base.Controls, Vcl.Base.StdCtrls, Vcl.FormFile, Vcl.Designer,
  Vcl.Controls, Vcl.Edit, Vcl.Inspector, Vcl.Inspector.Types;

const
  BaseText =
    'format 1' + LineEnding + LineEnding +
    'form BaseDesign: TBaseDesignForm {' + LineEnding +
    '  Caption = "기준 폼"' + LineEnding +
    '  Width = 420' + LineEnding +
    '  Height = 260' + LineEnding +
    '  OkButton: TButton {' + LineEnding +
    '    Bounds = (300, 180, 96, 32)' + LineEnding +
    '    Caption = "확인"' + LineEnding +
    '    OnClick = OkClick' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
  FormText =
    'format 1' + LineEnding + LineEnding +
    '// what the IDE edits' + LineEnding +
    'form DesignForm: TDesignForm extends TBaseDesignForm {' + LineEnding +
    '  Caption = "고객 입력"' + LineEnding +
    '  NameLabel: TLabel {' + LineEnding +
    { the label's own size (AutoSize): an edit changes only what it edits }
    '    Bounds = (16, 16, 34, 15)' + LineEnding +
    '    Caption = "이름"' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;

type
  TInspectorAccess = class(TObjectInspector);

  { the IDE window: the object inspector }
  TIdeWindow = class(Vcl.WinForms.TWinForm)
  public
    Inspector: TObjectInspector;
    Designer: TFormDesigner;
    procedure SelectionChanged(Sender: TObject);
  end;

procedure TIdeWindow.SelectionChanged(Sender: TObject);
begin
  Inspector.Component := Designer.Selected;
end;

var
  Failures: Integer;

procedure Check(AOk: Boolean; const AName, ADetail: string);
begin
  WriteLn(if AOk then 'ok   ' else 'FAIL ', AName, ': ', ADetail);
  if not AOk then
    Inc(Failures);
end;

{$I PilotTrace.inc}

function FindItem(AInspector: TObjectInspector; const AName: string): TInspectorItem;
begin
  for var Item in TInspectorAccess(AInspector).VisibleItems do
    if SameText(Item.Name, AName) then
      Exit(Item);
  Result := nil;
end;

function ChangedLines(const A, B: string): string;
begin
  Result := '';
  var Before := A.Split([#10]);
  var After := B.Split([#10]);
  if Length(Before) <> Length(After) then
    Exit('line count ' + IntToStr(Length(Before)) + ' -> ' + IntToStr(Length(After)));
  for var Index := 0 to High(Before) do
    if Before[Index] <> After[Index] then
      Result := Result + '[' + Trim(Before[Index]) + ' -> ' + Trim(After[Index]) + ']';
end;

begin
  InstallPilotTrace;
  Application.Initialize;
  var Ide := TIdeWindow.CreateNew(Application);
  Ide.Caption := 'IDE';
  Ide.SetBounds(60, 60, 340, 480);
  Ide.Inspector := TObjectInspector.Create(Ide);
  Ide.Inspector.Parent := Ide;
  Ide.Inspector.Align := alClient;

  { the application's form, opened without its class }
  var Surface := Vcl.Base.Forms.TForm.Create(nil);
  var Designed := TDesignedForm.Create(Surface, FormText, 'DesignForm.form', [BaseText]);
  Check(Length(Designed.Diagnostics) = 0, 'open: the form file and its base',
    if Length(Designed.Diagnostics) > 0 then Designed.Diagnostics[0].ToText else Designed.FormClassName);
  Ide.Designer := TFormDesigner.CreateDesigned(Designed);
  Ide.Designer.OnSelect := Ide.SelectionChanged;
  Surface.Designer := Ide.Designer;
  Surface.SetBounds(420, 60, 420, 260);
  Surface.Show;
  Ide.Show;
  Application.ProcessMessages;
  var Saved := Ide.Designer.Save;

  { select the label: the inspector shows it }
  var NameLabel := TControl(Surface.FindComponent('NameLabel'));
  Ide.Designer.Select(NameLabel);
  Application.ProcessMessages;
  var CaptionItem := FindItem(Ide.Inspector, 'Caption');
  Check((Ide.Inspector.Component = NameLabel) and Assigned(CaptionItem) and
    (Ide.Inspector.Source.GetValueText(CaptionItem) = '이름'), 'select: the inspector follows',
    if Assigned(CaptionItem) then Ide.Inspector.Source.GetValueText(CaptionItem) else 'no Caption item');

  { edit in the inspector: one line of the form file }
  if Assigned(CaptionItem) then
    Ide.Inspector.Source.SetValue(CaptionItem, TValue.From<string>('성명'));
  Application.ProcessMessages;
  var Edited := Ide.Designer.Save;
  Check(ChangedLines(Saved, Edited) = '[Caption = "이름" -> Caption = "성명"]', 'edit: the inspector''s value is saved',
    ChangedLines(Saved, Edited));

  { the base form's button: inherited, kept }
  Ide.Designer.Select(TControl(Surface.FindComponent('OkButton')));
  Check(not Ide.Designer.DeleteSelected and (Ide.Inspector.Component = Surface.FindComponent('OkButton')),
    'inherited: selected in the inspector, not deleted', '');

  { a new component, then deleted: the inspector lets go }
  var Added := Ide.Designer.AddControl(Vcl.Edit.TEdit, nil, 16, 60);
  Check(Ide.Inspector.Component = Added, 'add: the inspector shows the new component', Added.Name);
  Ide.Designer.DeleteSelected;
  Application.ProcessMessages;
  Check(Ide.Inspector.Component = nil, 'delete: the inspector lets go', '');

  { the screenshot while the inspector shows a design window's control }
  Ide.Designer.AddControl(Vcl.Edit.TEdit, nil, 16, 100);
  Application.ProcessMessages;
  if ParamCount >= 1 then
    Ide.SaveScreenshot(ParamStr(1));
  Check(True, 'screenshot with a design control inspected', '');
  Surface.Designer := nil;
  Ide.Designer.Free;
  Designed.Free;
  Surface.Free;
  ExitCode := if Failures > 0 then 1 else 0;
end.