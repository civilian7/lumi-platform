object SCPivotValueDlgForm: TSCPivotValueDlgForm
  Caption = #44050' '#54596#46300' '#49444#51221
  ClientHeight = 322
  ClientWidth = 384
  BorderStyle = bsDialog
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 15
  object FPnlContent: TSCPanel
    Left = 0
    Top = 0
    Width = 380
    Height = 258
    object FLblField: TSCLabel
      Left = 16
      Top = 16
      Width = 348
      Height = 18
      Caption = 'FLblField'
    end
    object lblCaption: TSCLabel
      Left = 16
      Top = 42
      Width = 348
      Height = 16
      Caption = #54364#49884' '#51060#47492
    end
    object FEdtCaption: TSCEdit
      Left = 16
      Top = 60
      Width = 348
      Height = 26
      TabOrder = 0
    end
    object lblAggregate: TSCLabel
      Left = 16
      Top = 94
      Width = 348
      Height = 16
      Caption = #51665#44228' '#51333#47448
    end
    object FCboAggregate: TSCComboBox
      Left = 16
      Top = 112
      Width = 348
      Height = 26
      TabOrder = 1
    end
    object lblShowAs: TSCLabel
      Left = 16
      Top = 146
      Width = 348
      Height = 16
      Caption = #44050' '#54364#49884' '#54805#49885
    end
    object FCboShowAs: TSCComboBox
      Left = 16
      Top = 164
      Width = 348
      Height = 26
      TabOrder = 2
    end
    object lblFormat: TSCLabel
      Left = 16
      Top = 198
      Width = 348
      Height = 16
      Caption = #49707#51088' '#49436#49885
    end
    object FEdtFormat: TSCEdit
      Left = 16
      Top = 216
      Width = 348
      Height = 26
      Placeholder = #50696': #,##0.00'
      TabOrder = 3
    end
  end
end
