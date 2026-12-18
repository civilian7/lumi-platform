unit Unit1;

interface

uses
  Vcl.Base.Forms, Vcl.StatusBar, Vcl.TextEditor, Vcl.Bar, Vcl.ActionList, Vcl.Edit, Vcl.ToolButton, Vcl.Labels;

type
  TForm1 = class(TForm)
  published
    MenuBar1: TMenuBar;
    StatusBar1: TStatusBar;
    ToolBar1: TToolBar;
    TextEditor1: TTextEditor;
    ActionList1: TActionList;
    Action1: TAction;
    Edit1: TEdit;
    ToolButton1: TToolButton;
    ToolButton2: TToolButton;
    ToolButton3: TToolButton;
    Label1: TLabel;
    ToolButton4: TToolButton;
  end;

var
  Form1: TForm1;

implementation

{$R *.form}

end.
