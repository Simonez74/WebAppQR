program WebAppQRService;

uses
  Vcl.SvcMgr,
  uQrServer in 'uQrServer.pas',
  uReport in 'uReport.pas',
  uPdfLite in 'uPdfLite.pas',
  uAuth in 'uAuth.pas',
  uQrService in 'uQrService.pas';

begin
  if not Application.DelayInitialize or Application.Installing then
    Application.Initialize;
  Application.CreateForm(TQrSvc, QrSvc);
  Application.Run;
end.
