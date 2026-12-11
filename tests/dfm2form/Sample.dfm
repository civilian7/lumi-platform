object SampleForm: TSampleForm
  Left = 0
  Top = 0
  Caption = #51452#47928' '#51077#47141
  ClientHeight = 300
  ClientWidth = 400
  Font.Name = 'Segoe UI'
  PixelsPerInch = 96
  TextHeight = 15
  object Panel: TPanel
    Left = 0
    Top = 0
    Width = 400
    Height = 41
    Align = alTop
    TabOrder = 0
    object SaveButton: TButton
      Left = 8
      Top = 8
      Width = 75
      Height = 25
      Caption = #51200#51109
      TabOrder = 0
      OnClick = SaveClick
    end
  end
  object Memo: TMemo
    Left = 0
    Top = 41
    Width = 400
    Height = 259
    Align = alClient
    Glyph.Data = {
      06000000424D01020304}
    Lines.Strings = (
      'first'
      'second')
    ExplicitWidth = 398
    TabOrder = 3
  end
  object Grid: TGrid
    Left = 1
    Top = 2
    Width = 3
    Height = 4
    Options = [goRowSelect, goEditing]
    Hint = 'a' +
      'b'
    Columns = <
      item
        Title = 'No'
        Width = 60
      end>
    Data = {
      0A0B0C}
  end
  object MainMenu1: TMainMenu
    Left = 32
    Top = 8
    object FileItem: TMenuItem
      Caption = '&File'
      object OpenItem: TMenuItem
        Caption = '&Open'
        ShortCut = 16463
        ImageIndex = 2
        OnClick = OpenClick
      end
      object LineItem: TMenuItem
        Caption = '-'
      end
    end
  end
end