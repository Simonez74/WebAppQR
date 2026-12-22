program ManagerWebAppQR;

{ Gestione delle tabelle del database di WebAppQR e caricamento dei documenti
  nelle cartelle lette da WebAppQR.ini. Configurazione: ManagerWebAppQR.ini accanto all'exe. }

uses
  System.SysUtils,
  Vcl.Forms,
  Vcl.Dialogs,
  uDati in 'uDati.pas',
  uFrScheda in 'uFrScheda.pas' {frScheda: TFrame},
  uFrDocumenti in 'uFrDocumenti.pas' {frDocumenti: TFrame},
  uMain in 'uMain.pas' {frmMain},
  uCarica in 'uCarica.pas' {frmCarica},
  uCercaLookup in 'uCercaLookup.pas' {frmCercaLookup},
  uAuth in '..\uAuth.pas',
  Vcl.Themes,
  Vcl.Styles;

{$R *.res}

begin
  ReportMemoryLeaksOnShutdown := DebugHook <> 0;
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'Manager WebAppQR';
  try
    Dati := TDati.Create;
  except
    on E: Exception do
    begin
      MessageDlg('Avvio non riuscito:' + sLineBreak + sLineBreak + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  try
    Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
  finally
    Dati.Free;
  end;
end.
