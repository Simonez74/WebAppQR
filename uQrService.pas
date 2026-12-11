unit uQrService;

interface

uses
  Winapi.Windows, Winapi.WinSvc, System.SysUtils, System.Classes,
  Vcl.SvcMgr, uQrServer;

type
  TQrSvc = class(TService)
  private
    FApp: TQrApp;
    procedure DoStart(Sender: TService; var Started: Boolean);
    procedure DoStop(Sender: TService; var Stopped: Boolean);
  public
    constructor CreateNew(AOwner: TComponent; Dummy: Integer = 0); override;
    function GetServiceController: TServiceController; override;
  end;

var
  QrSvc: TQrSvc;

implementation

procedure ServiceController(CtrlCode: DWORD); stdcall;
begin
  QrSvc.Controller(CtrlCode);
end;

constructor TQrSvc.CreateNew(AOwner: TComponent; Dummy: Integer);
begin
  inherited CreateNew(AOwner, Dummy);
  Name := 'WebAppQRService';
  DisplayName := 'WebApp QR - consultazione matricole';
  Description := 'Server web senza login: dati, documenti e certificati tramite matricola o QR code';
  AllowPause := False;
  StartType := stAuto;
  OnStart := DoStart;
  OnStop := DoStop;
end;

function TQrSvc.GetServiceController: TServiceController;
begin
  Result := ServiceController;
end;

procedure TQrSvc.DoStart(Sender: TService; var Started: Boolean);
begin
  try
    FApp := TQrApp.Create(ChangeFileExt(ParamStr(0), '.ini'));
    FApp.Start;
    Started := True;
  except
    on E: Exception do
    begin
      LogMessage('Avvio fallito: ' + E.Message, EVENTLOG_ERROR_TYPE);
      FreeAndNil(FApp);
      Started := False;
    end;
  end;
end;

procedure TQrSvc.DoStop(Sender: TService; var Stopped: Boolean);
begin
  FreeAndNil(FApp);
  Stopped := True;
end;

end.
