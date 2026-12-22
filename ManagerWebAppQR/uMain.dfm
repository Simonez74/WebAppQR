object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Manager WebAppQR'
  ClientHeight = 680
  ClientWidth = 1184
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Padding.Left = 8
  Padding.Top = 4
  Padding.Right = 8
  Padding.Bottom = 4
  Position = poScreenCenter
  OnCloseQuery = FormCloseQuery
  OnCreate = FormCreate
  TextHeight = 15
  object Pages: TPageControl
    Left = 8
    Top = 4
    Width = 1168
    Height = 653
    ActivePage = tsClienti
    Align = alClient
    TabOrder = 0
    OnChange = PagesChange
    OnChanging = PagesChanging
    object tsClienti: TTabSheet
      AlignWithMargins = True
      Caption = 'Clienti         '
      inline frClienti: TfrScheda
        Left = 0
        Top = 0
        Width = 1154
        Height = 617
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1154
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1176
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1154
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1176
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1154
          Height = 544
        end
      end
    end
    object tsMacchine: TTabSheet
      Caption = 'Macchine          '
      ImageIndex = 1
      inline frMacchine: TfrScheda
        Left = 0
        Top = 0
        Width = 1160
        Height = 623
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1160
          Height = 550
        end
      end
    end
    object tsDocumenti: TTabSheet
      Caption = 'Documenti            '
      ImageIndex = 2
      inline frDocumenti: TfrDocumenti
        Left = 0
        Top = 0
        Width = 1160
        Height = 623
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1176
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited lblTipo: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited lblNota: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited cbTipo: TComboBox
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1160
          Height = 550
        end
      end
    end
    object tsNormative: TTabSheet
      Caption = 'Normative              '
      ImageIndex = 3
      inline frNormative: TfrScheda
        Left = 0
        Top = 0
        Width = 1160
        Height = 623
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1160
          Height = 550
        end
      end
    end
    object tsModelliNormative: TTabSheet
      Caption = 'Modelli - normative              '
      ImageIndex = 4
      inline frModelliNormative: TfrScheda
        Left = 0
        Top = 0
        Width = 1160
        Height = 623
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1160
          Height = 550
        end
      end
    end
    object tsUtenti: TTabSheet
      Caption = 'Utenti        '
      ImageIndex = 5
      inline frUtenti: TfrScheda
        Left = 0
        Top = 0
        Width = 1160
        Height = 623
        Align = alClient
        TabOrder = 0
        ExplicitWidth = 1176
        ExplicitHeight = 631
        inherited Barra: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited Nav: TDBNavigator
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited pnlCerca: TPanel
          Width = 1160
          StyleElements = [seFont, seClient, seBorder]
          ExplicitWidth = 1160
          inherited lblCerca: TLabel
            StyleElements = [seFont, seClient, seBorder]
          end
          inherited edCerca: TEdit
            StyleElements = [seFont, seClient, seBorder]
          end
        end
        inherited Grid: TDBGrid
          Width = 1160
          Height = 550
        end
      end
    end
  end
  object Status: TStatusBar
    Left = 8
    Top = 657
    Width = 1168
    Height = 19
    Panels = <>
    SimplePanel = True
    ExplicitLeft = 0
    ExplicitTop = 661
    ExplicitWidth = 1184
  end
end
