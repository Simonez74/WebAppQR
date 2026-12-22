inherited frDocumenti: TfrDocumenti
  Height = 544
  ExplicitHeight = 544
  object Splitter1: TSplitter [0]
    Left = 0
    Top = 331
    Width = 900
    Height = 3
    Cursor = crVSplit
    Align = alBottom
    ExplicitTop = 107
    ExplicitWidth = 393
  end
  inherited Barra: TPanel
    StyleElements = [seFont, seClient, seBorder]
    object lblVista: TLabel [0]
      Left = 664
      Top = 12
      Width = 28
      Height = 15
      Caption = 'Vista:'
    end
    inherited Nav: TDBNavigator
      Visible = False
      StyleElements = [seFont, seClient, seBorder]
    end
    inherited btnAggiorna: TButton
      Left = 566
      TabOrder = 6
      ExplicitLeft = 566
    end
    object btnCarica: TButton
      Left = 6
      Top = 6
      Width = 140
      Height = 27
      Caption = 'Carica documento...'
      TabOrder = 1
      OnClick = btnCaricaClick
    end
    object btnNuovaVersione: TButton
      Left = 152
      Top = 6
      Width = 130
      Height = 27
      Caption = 'Nuova versione...'
      TabOrder = 2
      OnClick = btnNuovaVersioneClick
    end
    object btnElimina: TButton
      Left = 288
      Top = 6
      Width = 80
      Height = 27
      Caption = 'Elimina'
      TabOrder = 3
      OnClick = btnEliminaClick
    end
    object btnApriFile: TButton
      Left = 374
      Top = 6
      Width = 80
      Height = 27
      Caption = 'Apri file'
      TabOrder = 4
      OnClick = btnApriFileClick
    end
    object btnApriCartella: TButton
      Left = 460
      Top = 6
      Width = 100
      Height = 27
      Caption = 'Apri cartella'
      TabOrder = 5
      OnClick = btnApriCartellaClick
    end
    object cbVista: TComboBox
      Left = 700
      Top = 8
      Width = 190
      Height = 23
      Style = csDropDownList
      TabOrder = 7
      OnChange = cbVistaChange
      Items.Strings = (
        'Griglia (modificabile)'
        'Elenco per destinatario')
    end
  end
  inherited pnlCerca: TPanel
    StyleElements = [seFont, seClient, seBorder]
    inherited lblCerca: TLabel
      StyleElements = [seFont, seClient, seBorder]
    end
    object lblTipo: TLabel [1]
      Left = 286
      Top = 9
      Width = 27
      Height = 15
      Caption = 'Tipo:'
    end
    object lblNota: TLabel [2]
      Left = 462
      Top = 9
      Width = 518
      Height = 15
      Caption = 
        'Nella griglia si modificano titolo, categoria, note e pubblico. ' +
        'Il file si cambia con "Nuova versione".'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    inherited edCerca: TEdit
      StyleElements = [seFont, seClient, seBorder]
      OnChange = FiltroCambiato
    end
    object cbTipo: TComboBox
      Left = 318
      Top = 5
      Width = 130
      Height = 23
      Style = csDropDownList
      TabOrder = 1
      OnChange = FiltroCambiato
      Items.Strings = (
        'Tutti'
        'Matricola'
        'Cliente'
        'Modello'
        'Comune')
    end
  end
  object pnlFiltri: TPanel [3]
    Left = 0
    Top = 73
    Width = 900
    Height = 34
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 3
    object lblModello: TLabel
      Left = 8
      Top = 9
      Width = 47
      Height = 15
      Caption = 'Modello:'
    end
    object lblCliente: TLabel
      Left = 222
      Top = 9
      Width = 40
      Height = 15
      Caption = 'Cliente:'
    end
    object lblCat: TLabel
      Left = 474
      Top = 9
      Width = 54
      Height = 15
      Caption = 'Categoria:'
    end
    object lblTitolo: TLabel
      Left = 682
      Top = 9
      Width = 34
      Height = 15
      Caption = 'Titolo:'
    end
    object lblTrovati: TLabel
      Left = 990
      Top = 9
      Width = 3
      Height = 15
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object cbModello: TComboBox
      Left = 62
      Top = 5
      Width = 150
      Height = 23
      AutoComplete = False
      DropDownCount = 20
      TabOrder = 0
      OnChange = FiltroCambiato
    end
    object cbCliente: TComboBox
      Left = 268
      Top = 5
      Width = 196
      Height = 23
      AutoComplete = False
      DropDownCount = 20
      TabOrder = 1
      OnChange = FiltroCambiato
    end
    object cbCat: TComboBox
      Left = 536
      Top = 5
      Width = 136
      Height = 23
      AutoComplete = False
      DropDownCount = 20
      TabOrder = 2
      OnChange = FiltroCambiato
    end
    object edTitolo: TEdit
      Left = 720
      Top = 5
      Width = 160
      Height = 23
      TabOrder = 3
      TextHint = 'parte del titolo'
      OnChange = FiltroCambiato
    end
    object btnAzzera: TButton
      Left = 888
      Top = 4
      Width = 92
      Height = 25
      Caption = 'Azzera filtri'
      TabOrder = 4
      OnClick = btnAzzeraClick
    end
  end
  inherited Grid: TDBGrid
    Top = 107
    Height = 224
  end
  object lvDoc: TListView [5]
    Left = 0
    Top = 107
    Width = 900
    Height = 224
    Align = alClient
    Columns = <
      item
        Caption = 'Titolo'
        Width = 300
      end
      item
        Alignment = taRightJustify
        Caption = 'Ver.'
        Width = 45
      end
      item
        Caption = 'Categoria'
        Width = 120
      end
      item
        Caption = 'File'
        Width = 220
      end
      item
        Alignment = taRightJustify
        Caption = 'Dimensione'
        Width = 90
      end
      item
        Caption = 'Caricato il'
        Width = 120
      end
      item
        Caption = 'Pubblico'
        Width = 65
      end
      item
        Caption = 'Su disco'
        Width = 70
      end>
    HideSelection = False
    GroupView = True
    ReadOnly = True
    RowSelect = True
    TabOrder = 4
    ViewStyle = vsReport
    Visible = False
    OnCustomDrawItem = lvDocCustomDrawItem
    OnDblClick = btnApriFileClick
    OnSelectItem = lvDocSelectItem
  end
  object pnlDettaglio: TPanel [6]
    Left = 0
    Top = 334
    Width = 900
    Height = 210
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 5
    DesignSize = (
      900
      210)
    object lblDTipo: TLabel
      Left = 8
      Top = 6
      Width = 24
      Height = 15
      Caption = 'Tipo'
    end
    object lblDDi: TLabel
      Left = 106
      Top = 6
      Width = 151
      Height = 15
      Caption = 'Matricola / cliente / modello'
    end
    object lblDModello: TLabel
      Left = 334
      Top = 6
      Width = 44
      Height = 15
      Caption = 'Modello'
    end
    object lblDCliente: TLabel
      Left = 482
      Top = 6
      Width = 37
      Height = 15
      Caption = 'Cliente'
    end
    object lblDCategoria: TLabel
      Left = 8
      Top = 52
      Width = 53
      Height = 15
      Caption = 'Categoria'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblDTitolo: TLabel
      Left = 196
      Top = 52
      Width = 32
      Height = 15
      Caption = 'Titolo'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblDNote: TLabel
      Left = 8
      Top = 98
      Width = 108
      Height = 15
      Caption = 'Note della versione'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblDFile: TLabel
      Left = 8
      Top = 144
      Width = 18
      Height = 15
      Caption = 'File'
    end
    object lblDSuDisco: TLabel
      Left = 316
      Top = 144
      Width = 44
      Height = 15
      Caption = 'Su disco'
    end
    object lblDDimensione: TLabel
      Left = 394
      Top = 144
      Width = 63
      Height = 15
      Caption = 'Dimensione'
    end
    object lblDCaricatoIl: TLabel
      Left = 492
      Top = 144
      Width = 53
      Height = 15
      Caption = 'Caricato il'
    end
    object lblDCaricatoDa: TLabel
      Left = 630
      Top = 144
      Width = 60
      Height = 15
      Caption = 'Caricato da'
    end
    object lblDVersione: TLabel
      Left = 760
      Top = 52
      Width = 19
      Height = 15
      Anchors = [akTop, akRight]
      Caption = 'Ver.'
    end
    object lblDLegenda: TLabel
      Left = 8
      Top = 189
      Width = 447
      Height = 15
      Caption = 
        'In grassetto i campi modificabili (si salvano cambiando document' +
        'o o con Aggiorna).'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
    end
    object dbTipo: TDBEdit
      Left = 8
      Top = 22
      Width = 90
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'tipo'
      DataSource = DS
      ReadOnly = True
      TabOrder = 0
    end
    object dbDi: TDBEdit
      Left = 106
      Top = 22
      Width = 220
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'di'
      DataSource = DS
      ReadOnly = True
      TabOrder = 1
    end
    object dbModello: TDBEdit
      Left = 334
      Top = 22
      Width = 140
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'modello_rif'
      DataSource = DS
      ReadOnly = True
      TabOrder = 2
    end
    object dbCliente: TDBEdit
      Left = 482
      Top = 22
      Width = 410
      Height = 23
      TabStop = False
      Anchors = [akLeft, akTop, akRight]
      Color = clBtnFace
      DataField = 'cliente'
      DataSource = DS
      ReadOnly = True
      TabOrder = 3
    end
    object dbCategoria: TDBEdit
      Left = 8
      Top = 68
      Width = 180
      Height = 23
      DataField = 'categoria'
      DataSource = DS
      TabOrder = 4
    end
    object dbTitolo: TDBEdit
      Left = 196
      Top = 68
      Width = 556
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      DataField = 'titolo'
      DataSource = DS
      TabOrder = 5
    end
    object dbNote: TDBEdit
      Left = 8
      Top = 114
      Width = 884
      Height = 23
      Anchors = [akLeft, akTop, akRight]
      DataField = 'note_versione'
      DataSource = DS
      TabOrder = 6
    end
    object dbFile: TDBEdit
      Left = 8
      Top = 160
      Width = 300
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'nome_file'
      DataSource = DS
      ReadOnly = True
      TabOrder = 7
    end
    object dbSuDisco: TDBEdit
      Left = 316
      Top = 160
      Width = 70
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'su_disco'
      DataSource = DS
      ReadOnly = True
      TabOrder = 8
    end
    object dbDimensione: TDBEdit
      Left = 394
      Top = 160
      Width = 90
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'dimensione'
      DataSource = DS
      ReadOnly = True
      TabOrder = 9
    end
    object dbCaricatoIl: TDBEdit
      Left = 492
      Top = 160
      Width = 130
      Height = 23
      TabStop = False
      Color = clBtnFace
      DataField = 'caricato_il'
      DataSource = DS
      ReadOnly = True
      TabOrder = 10
    end
    object dbCaricatoDa: TDBEdit
      Left = 630
      Top = 160
      Width = 262
      Height = 23
      TabStop = False
      Anchors = [akLeft, akTop, akRight]
      Color = clBtnFace
      DataField = 'caricato_da'
      DataSource = DS
      ReadOnly = True
      TabOrder = 11
    end
    object dbVersione: TDBEdit
      Left = 760
      Top = 68
      Width = 50
      Height = 23
      TabStop = False
      Anchors = [akTop, akRight]
      Color = clBtnFace
      DataField = 'versione'
      DataSource = DS
      ReadOnly = True
      TabOrder = 12
    end
    object chkPubblico: TDBCheckBox
      Left = 820
      Top = 70
      Width = 72
      Height = 19
      Anchors = [akTop, akRight]
      Caption = 'Pubblico'
      DataField = 'pubblico'
      DataSource = DS
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 13
    end
  end
  inherited Q: TFDQuery
    OnCalcFields = QCalcFields
  end
end
