object frScheda: TfrScheda
  Left = 0
  Top = 0
  Width = 900
  Height = 500
  TabOrder = 0
  object Barra: TPanel
    Left = 0
    Top = 0
    Width = 900
    Height = 39
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object Nav: TDBNavigator
      Left = 6
      Top = 6
      Width = 300
      Height = 27
      DataSource = DS
      Hints.Strings = (
        'Primo'
        'Precedente'
        'Successivo'
        'Ultimo'
        'Nuovo'
        'Elimina'
        'Modifica'
        'Salva'
        'Annulla modifiche'
        'Ricarica dal database')
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
    end
    object btnAggiorna: TButton
      Left = 312
      Top = 6
      Width = 80
      Height = 27
      Caption = 'Aggiorna'
      TabOrder = 1
      OnClick = btnAggiornaClick
    end
  end
  object pnlCerca: TPanel
    Left = 0
    Top = 39
    Width = 900
    Height = 34
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblCerca: TLabel
      Left = 8
      Top = 9
      Width = 33
      Height = 15
      Caption = 'Cerca:'
    end
    object edCerca: TEdit
      Left = 50
      Top = 5
      Width = 220
      Height = 23
      TabOrder = 0
      OnChange = edCercaChange
    end
  end
  object Grid: TDBGrid
    Left = 0
    Top = 73
    Width = 900
    Height = 427
    Align = alClient
    DataSource = DS
    Options = [dgEditing, dgTitles, dgIndicator, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgAlwaysShowSelection, dgConfirmDelete, dgCancelOnExit]
    TabOrder = 2
    TitleFont.Charset = DEFAULT_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -12
    TitleFont.Name = 'Segoe UI'
    TitleFont.Style = []
    OnDblClick = GridDblClick
    OnEditButtonClick = GridEditButtonClick
    OnKeyDown = GridKeyDown
    OnKeyPress = GridKeyPress
  end
  object Q: TFDQuery
    OnNewRecord = QNewRecord
    OnFilterRecord = QFilterRecord
    Left = 600
    Top = 200
  end
  object DS: TDataSource
    DataSet = Q
    Left = 660
    Top = 200
  end
end
