program WebAppQR;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  uQrServer in 'uQrServer.pas',
  uReport in 'uReport.pas',
  uPdfLite in 'uPdfLite.pas',
  uAuth in 'uAuth.pas';

var
  App: TQrApp;
begin
  try
    App := TQrApp.Create(ChangeFileExt(ParamStr(0), '.ini'));
    try
      App.Start;
      Writeln('Server attivo. Premi INVIO per fermare.');
      Readln;
      App.Stop;
    finally
      App.Free;
    end;
  except
    on E: Exception do
      Writeln(E.ClassName, ': ', E.Message);
  end;
end.
