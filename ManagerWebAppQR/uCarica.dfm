object frmCarica: TfrmCarica
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Carica documento'
  ClientHeight = 470
  ClientWidth = 592
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCreate = FormCreate
  TextHeight = 15
  object lblDest: TLabel
    Left = 16
    Top = 72
    Width = 50
    Height = 15
    Caption = 'Matricola'
  end
  object lblFile: TLabel
    Left = 16
    Top = 122
    Width = 78
    Height = 15
    Caption = 'File da caricare'
  end
  object lblCategoria: TLabel
    Left = 16
    Top = 172
    Width = 224
    Height = 15
    Caption = 'Categoria (es. Manuale, Collaudo, Disegni)'
  end
  object lblTitolo: TLabel
    Left = 16
    Top = 222
    Width = 389
    Height = 15
    Caption = 
      'Titolo (stesso titolo e categoria = nuova versione dello stesso ' +
      'documento)'
  end
  object lblNote: TLabel
    Left = 16
    Top = 272
    Width = 366
    Height = 15
    Caption = 
      'Note della versione (cosa cambia rispetto alla precedente, facol' +
      'tativo)'
  end
  object lblInfo: TLabel
    Left = 16
    Top = 354
    Width = 560
    Height = 64
    AutoSize = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 8404992
    Font.Height = -12
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object rgTipo: TRadioGroup
    Left = 16
    Top = 16
    Width = 560
    Height = 46
    Caption = 'Associa il documento a'
    Columns = 4
    ItemIndex = 0
    Items.Strings = (
      'Matricola'
      'Cliente'
      'Categoria'
      'Tutti (comune)')
    TabOrder = 0
    OnClick = rgTipoClick
  end
  object cbDest: TComboBox
    Left = 16
    Top = 89
    Width = 528
    Height = 23
    Hint = 'Scrivi una parte del nome per cercare'
    Style = csDropDownList
    DropDownCount = 20
    ParentShowHint = False
    ShowHint = True
    TabOrder = 1
    OnChange = AggiornaInfo
    OnKeyPress = cbDestKeyPress
  end
  object btnCercaDest: TButton
    Left = 548
    Top = 89
    Width = 28
    Height = 23
    Hint = 'Cerca (anche una parte del nome)'
    Caption = '...'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 10
    TabStop = False
    OnClick = btnCercaDestClick
  end
  object edFile: TEdit
    Left = 16
    Top = 139
    Width = 470
    Height = 23
    TabOrder = 2
    OnChange = AggiornaInfo
  end
  object btnSfoglia: TButton
    Left = 492
    Top = 138
    Width = 84
    Height = 25
    Caption = 'Sfoglia...'
    TabOrder = 3
    OnClick = btnSfogliaClick
  end
  object cbCategoria: TComboBox
    Left = 16
    Top = 189
    Width = 250
    Height = 23
    DropDownCount = 20
    MaxLength = 40
    TabOrder = 4
    OnChange = AggiornaInfo
  end
  object edTitolo: TEdit
    Left = 16
    Top = 239
    Width = 560
    Height = 23
    MaxLength = 150
    TabOrder = 5
    OnChange = AggiornaInfo
  end
  object edNote: TEdit
    Left = 16
    Top = 289
    Width = 560
    Height = 23
    MaxLength = 200
    TabOrder = 6
  end
  object chkPubblico: TCheckBox
    Left = 16
    Top = 324
    Width = 560
    Height = 19
    Caption = 'Pubblico: visibile nell'#39'app QR (senza login)'
    Checked = True
    State = cbChecked
    TabOrder = 7
  end
  object btnOk: TButton
    Left = 376
    Top = 426
    Width = 110
    Height = 28
    Caption = 'Carica'
    Default = True
    TabOrder = 8
    OnClick = btnOkClick
  end
  object btnAnnulla: TButton
    Left = 492
    Top = 426
    Width = 84
    Height = 28
    Cancel = True
    Caption = 'Annulla'
    ModalResult = 2
    TabOrder = 9
  end
  object dlgFile: TOpenDialog
    Filter = 
      'Documenti (*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.jpg;*.png;*.zip;*.t' +
      'xt)|*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.jpg;*.jpeg;*.png;*.zip;*.t' +
      'xt|Tutti i file (*.*)|*.*'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Title = 'File da caricare'
    Left = 520
    Top = 360
  end
end
