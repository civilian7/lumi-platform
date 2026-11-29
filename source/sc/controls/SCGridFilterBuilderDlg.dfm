object SCFilterBuilderForm: TSCFilterBuilderForm
  Caption = #54596#53552' '#51312#44148' '#54200#51665
  ClientHeight = 470
  ClientWidth = 520
  BorderStyle = bsDialog
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 15
  object tree: TSCTreeList
    Left = 12
    Top = 12
    Width = 496
    Height = 220
    TabOrder = 0
  end
  object pnlButtons: TSCPanel
    Left = 12
    Top = 240
    Width = 496
    Height = 36
    TabOrder = 1
    object btnAddCond: TSCButton
      Left = 0
      Top = 4
      Width = 100
      Height = 28
      Caption = #51312#44148' '#52628#44032
      TabOrder = 0
    end
    object btnAddGroup: TSCButton
      Left = 108
      Top = 4
      Width = 100
      Height = 28
      Caption = #44536#47353' '#52628#44032
      TabOrder = 1
    end
    object btnDelete: TSCButton
      Left = 216
      Top = 4
      Width = 80
      Height = 28
      Caption = #49325#51228
      TabOrder = 2
    end
    object btnToggleGroup: TSCButton
      Left = 304
      Top = 4
      Width = 150
      Height = 28
      Caption = 'AND/OR '#51204#54872
      TabOrder = 3
    end
  end
  object pnlEdit: TSCPanel
    Left = 12
    Top = 284
    Width = 496
    Height = 110
    TabOrder = 2
    object lblColumnCaption: TSCLabel
      Left = 0
      Top = 4
      Width = 100
      Height = 16
      Caption = #50676
    end
    object lblOpCaption: TSCLabel
      Left = 246
      Top = 4
      Width = 100
      Height = 16
      Caption = #50672#49328#51088
    end
    object lblTilde: TSCLabel
      Left = 238
      Top = 66
      Width = 16
      Height = 18
      Caption = '~'
    end
    object cmbColumn: TSCComboBox
      Left = 0
      Top = 22
      Width = 230
      Height = 26
      TabOrder = 0
    end
    object cmbOp: TSCComboBox
      Left = 246
      Top = 22
      Width = 200
      Height = 26
      TabOrder = 1
    end
    object edtValue1: TSCEdit
      Left = 0
      Top = 62
      Width = 230
      Height = 26
      Placeholder = #44050
      TabOrder = 2
    end
    object edtValue2: TSCEdit
      Left = 262
      Top = 62
      Width = 184
      Height = 26
      Placeholder = #44050'2'
      TabOrder = 3
    end
  end
end
