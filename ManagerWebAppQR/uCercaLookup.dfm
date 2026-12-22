object frmCercaLookup: TfrmCercaLookup
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsSizeToolWin
  Caption = 'Scegli'
  ClientHeight = 320
  ClientWidth = 380
  Color = clBtnFace
  Constraints.MinHeight = 200
  Constraints.MinWidth = 260
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poDesigned
  TextHeight = 15
  object pnlCerca: TPanel
    Left = 0
    Top = 0
    Width = 380
    Height = 33
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      380
      33)
    object edCerca: TEdit
      Left = 6
      Top = 5
      Width = 368
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      AutoSelect = False
      TabOrder = 0
      TextHint = 'Scrivi una parte del nome...'
      OnChange = edCercaChange
      OnKeyDown = edCercaKeyDown
    end
  end
  object lstValori: TListBox
    AlignWithMargins = True
    Left = 6
    Top = 33
    Width = 368
    Height = 244
    Margins.Left = 6
    Margins.Top = 0
    Margins.Right = 6
    Margins.Bottom = 0
    Align = alClient
    ItemHeight = 15
    TabOrder = 1
    OnDblClick = lstValoriDblClick
  end
  object pnlFondo: TPanel
    Left = 0
    Top = 277
    Width = 380
    Height = 43
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    DesignSize = (
      380
      43)
    object lblConteggio: TLabel
      Left = 8
      Top = 14
      Width = 3
      Height = 15
    end
    object btnOk: TButton
      Left = 210
      Top = 9
      Width = 80
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Scegli'
      Default = True
      TabOrder = 0
      OnClick = btnOkClick
    end
    object btnAnnulla: TButton
      Left = 294
      Top = 9
      Width = 80
      Height = 27
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Annulla'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
