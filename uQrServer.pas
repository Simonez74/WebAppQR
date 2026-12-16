unit uQrServer;

{ Applicazione SENZA login e SENZA Horse: si inserisce o si scansiona la matricola e si vedono
  i dati, i documenti pubblici (con versioni) e i PDF generati dal database.

  Sicurezza senza utente/password:
  - si espongono solo i documenti marcati "pubblico" nel database e collegati a una macchina;
  - il download di un documento richiede anche la matricola a cui appartiene;
  - troppe matricole inesistenti dallo stesso indirizzo IP -> blocco temporaneo (anti enumerazione);
  - l'utente MySQL usato e' di sola lettura (nessun accesso a utenti o reset password). }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.JSON, System.IOUtils,
  System.StrUtils, Data.DB,
  IdContext, IdCustomHTTPServer, IdHTTPServer,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.DApt,
  FireDAC.Phys, FireDAC.Phys.Intf, FireDAC.Phys.MySQL, FireDAC.Phys.MySQLDef,
  FireDAC.ConsoleUI.Wait, FireDAC.Comp.Client, FireDAC.Comp.DataSet,
  uReport, uAuth, system.NetEncoding;

type
  TQrApp = class
  private
    FServer: TIdHTTPServer;
    FWwwDir, FTplDir, FLogFile: string;
    FDocsClientiDir: string;      // documenti generali: <cartella>\<clienti.id>\<nome_file>
    FDocsMacchineDir: string;     // documenti di macchina: <cartella>\<macchine.id>\<nome_file>
    FDocsComuniDir: string;       // documenti per tutti (cliente, macchina e modello NULL): <cartella>\<nome_file>
    FDocsModelliDir: string;      // documenti di un modello (cliente e macchina NULL): <cartella>\<modello>\<nome_file>
    FSql, FTemplate, FDefLang: string;
    FLists: TStringList;          // query delle liste dei PDF: nome=SQL (sezione [Liste] del .ini)
    FTrustProxy: Boolean;
    FGuard: TLoginGuard;          // conta le matricole inesistenti per IP
    FLogLock: TObject;

    procedure CommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo;
      AResponseInfo: TIdHTTPResponseInfo);
    function ClientIp(AContext: TIdContext; Req: TIdHTTPRequestInfo): string;
    procedure SendJson(R: TIdHTTPResponseInfo; Code: Integer; const Json: string);
    procedure SendFileTo(R: TIdHTTPResponseInfo; const Path, ContentType, DownloadName: string);
    function NewQuery(out Conn: TFDConnection): TFDQuery;
    procedure Log(const Msg: string);

    procedure ApiMacchina(const Matricola, Ip: string; R: TIdHTTPResponseInfo);
    procedure ApiDoc(const Matricola: string; DocId: Integer; R: TIdHTTPResponseInfo);
    procedure ApiComuni(R: TIdHTTPResponseInfo);
    procedure ApiComuneDoc(DocId: Integer; R: TIdHTTPResponseInfo);
    procedure ApiReport(const Matricola, Tpl, Lang, Ip: string; R: TIdHTTPResponseInfo);
    procedure StaticFile(const Doc: string; R: TIdHTTPResponseInfo);
  public
    constructor Create(const IniFileName: string);
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
  end;

implementation

uses
  System.Character;   // C.IsLetterOrDigit in CartellaModello


// Tipi di file statici serviti da www; '' = non consentito (404)
function MimeFromExt(const Ext: string): string;
var
  E: string;
begin
  E := LowerCase(Ext);
  if E = '.html' then Result := 'text/html; charset=utf-8'
  else if E = '.css' then Result := 'text/css; charset=utf-8'
  else if E = '.js' then Result := 'application/javascript'
  else if E = '.png' then Result := 'image/png'
  else if (E = '.jpg') or (E = '.jpeg') then Result := 'image/jpeg'
  else if E = '.gif' then Result := 'image/gif'
  else if E = '.svg' then Result := 'image/svg+xml'
  else if E = '.webp' then Result := 'image/webp'
  else if E = '.ico' then Result := 'image/x-icon'
  else Result := '';
end;



function ErrJson(const Msg: string): string;
var
  O: TJSONObject;
begin
  O := TJSONObject.Create;
  try
    O.AddPair('error', Msg);
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

function RowToJson(DS: TDataSet): TJSONObject;
var
  F: TField;
begin
  Result := TJSONObject.Create;
  for F in DS.Fields do
    if F.IsNull then
      Result.AddPair(F.FieldName, TJSONNull.Create)
    else
      case F.DataType of
        ftSmallint, ftInteger, ftLargeint, ftWord, ftAutoInc:
          Result.AddPair(F.FieldName, TJSONNumber.Create(F.AsLargeInt));
        ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftSingle, ftExtended:
          Result.AddPair(F.FieldName, TJSONNumber.Create(F.AsFloat));
        ftBoolean:
          Result.AddPair(F.FieldName, TJSONBool.Create(F.AsBoolean));
        ftDate, ftTime, ftDateTime, ftTimeStamp:
          Result.AddPair(F.FieldName,
            FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', F.AsDateTime));
        ftBlob, ftGraphic, ftStream:
          Result.AddPair(F.FieldName, TJSONNull.Create);
      else
        Result.AddPair(F.FieldName, F.AsString);
      end;
end;

// Nome del modello usato come cartella: lettere, cifre, spazio, '-', '_' e '.' restano,
// ogni altro carattere (\ / : * ? " < > | ...) diventa '_'. Es. 'RB-500' -> 'RB-500',
// 'PX/500' -> 'PX_500'. L'applicazione che carica i file deve usare la stessa regola.
function CartellaModello(const Modello: string): string;
var
  C: Char;
begin
  Result := '';
  for C in Modello.Trim do
    if C.IsLetterOrDigit or CharInSet(C, [' ', '-', '_', '.']) then
      Result := Result + C
    else
      Result := Result + '_';
  Result := Result.TrimRight(['.', ' ']);     // Windows non accetta cartelle che finiscono con '.'
  if Result = '' then
    Result := '_';
end;

function MimeFor(const Ext: string): string;
begin
  if Ext = 'pdf' then Result := 'application/pdf'
  else if Ext = 'png' then Result := 'image/png'
  else if (Ext = 'jpg') or (Ext = 'jpeg') then Result := 'image/jpeg'
  else if Ext = 'txt' then Result := 'text/plain'
  else if Ext = 'csv' then Result := 'text/csv'
  else if Ext = 'zip' then Result := 'application/zip'
  else Result := 'application/octet-stream';
end;

{ TQrApp }

constructor TQrApp.Create(const IniFileName: string);
var
  Ini: TIniFile;
  Params: TStringList;
  Base, Driver, Host, DocsDir, ListNames: string;
  I: Integer;
begin
  inherited Create;
  Base := ExtractFilePath(ParamStr(0));
  FLogLock := TObject.Create;
  FLogFile := TPath.Combine(Base, 'webappqr.log');
  Ini := TIniFile.Create(IniFileName);
  Params := TStringList.Create;
  try
    // GetFullPath normalizza anche percorsi relativi come ..\WebApp\docs
    FWwwDir := TPath.GetFullPath(TPath.Combine(Base, Ini.ReadString('Paths', 'Www', 'www')));
    // Documenti: per default <Docs>\clienti, \macchine, \modelli, \comuni, ciascuna sovrascrivibile
    DocsDir := TPath.Combine(Base, Ini.ReadString('Paths', 'Docs', '..\WebApp\docs'));
    FDocsClientiDir := TPath.GetFullPath(TPath.Combine(Base,
      Ini.ReadString('Paths', 'DocsClienti', TPath.Combine(DocsDir, 'clienti'))));
    FDocsMacchineDir := TPath.GetFullPath(TPath.Combine(Base,
      Ini.ReadString('Paths', 'DocsMacchine', TPath.Combine(DocsDir, 'macchine'))));
    FDocsModelliDir := TPath.GetFullPath(TPath.Combine(Base,
      Ini.ReadString('Paths', 'DocsModelli', TPath.Combine(DocsDir, 'modelli'))));
    FDocsComuniDir := TPath.GetFullPath(TPath.Combine(Base,
      Ini.ReadString('Paths', 'DocsComuni', TPath.Combine(DocsDir, 'comuni'))));
    FTplDir := TPath.GetFullPath(TPath.Combine(Base, Ini.ReadString('Paths', 'Templates', 'templates')));
    FSql := Ini.ReadString('Query', 'SQL', '');
    FTemplate := Ini.ReadString('Report', 'Template', 'scheda');
    FDefLang := Ini.ReadString('Report', 'DefaultLang', 'it');
    // Liste dei PDF (elementi "list" dei modelli), tutte e solo quelle della sezione [Liste]:
    // nome=SQL; :codice = matricola, gli altri parametri prendono il valore del campo
    // omonimo del record della macchina. Un modello che usa un "source" non presente
    // qui da' errore (nel log: "Lista non configurata").
    FLists := TStringList.Create;
    Ini.ReadSectionValues('Liste', FLists);
    ListNames := '';
    for I := 0 to FLists.Count - 1 do
      ListNames := ListNames + IfThen(ListNames <> '', ', ') + FLists.Names[I];
    if ListNames = '' then ListNames := '(nessuna)';
    Log('Avvio - liste PDF caricate dal .ini: ' + ListNames);
    FTrustProxy := Ini.ReadBool('Server', 'TrustProxy', False);
    FGuard := TLoginGuard.Create(10, 10);     // 10 matricole sbagliate -> blocco 10 minuti

    FServer := TIdHTTPServer.Create(nil);
    FServer.DefaultPort := Ini.ReadInteger('Server', 'Port', 8081);
    Host := Ini.ReadString('Server', 'Host', '');
    if Host <> '' then
      with FServer.Bindings.Add do
      begin
        IP := Host;
        Port := FServer.DefaultPort;
      end;
    FServer.OnCommandGet := CommandGet;

    Ini.ReadSectionValues('Database', Params);
    Driver := Params.Values['DriverID'];
    if Driver = '' then Driver := 'MySQL';
    Params.Values['Pooled'] := 'True';
    FDManager.AddConnectionDef('WEBDB', Driver, Params);
  finally
    Params.Free;
    Ini.Free;
  end;
end;

destructor TQrApp.Destroy;
begin
  Stop;
  FServer.Free;
  FGuard.Free;
  FLists.Free;
  FLogLock.Free;
  inherited;
end;

procedure TQrApp.Start;
begin
  FServer.Active := True;
end;

procedure TQrApp.Stop;
begin
  if Assigned(FServer) then
    FServer.Active := False;
end;

procedure TQrApp.Log(const Msg: string);
begin
  TMonitor.Enter(FLogLock);
  try
    try
      TFile.AppendAllText(FLogFile,
        FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + Msg + sLineBreak, TEncoding.UTF8);
    except
    end;
  finally
    TMonitor.Exit(FLogLock);
  end;
end;

function TQrApp.ClientIp(AContext: TIdContext; Req: TIdHTTPRequestInfo): string;
var
  X, Last: string;
  Parts: TArray<string>;
begin
  Result := AContext.Binding.PeerIP;     // chi ha aperto la connessione (dietro proxy: il proxy)
  if FTrustProxy then
  begin
    // Dietro reverse proxy l'IP vero e' nell'intestazione X-Forwarded-For.
    // Ogni proxy AGGIUNGE IN FONDO l'IP da cui ha ricevuto la richiesta, separato da virgola.
    // Si prende l'ULTIMO valore, cioe' quello scritto dal NOSTRO proxy, l'unico affidabile:
    // i valori precedenti possono essere stati scritti dal visitatore stesso.
    //
    //   Visitatore onesto:        X-Forwarded-For: 93.41.12.7
    //                             -> 93.41.12.7
    //   Visitatore che falsifica: manda "X-Forwarded-For: 1.1.1.1", il proxy aggiunge l'IP vero:
    //                             X-Forwarded-For: 1.1.1.1, 5.6.7.8
    //                             -> 5.6.7.8 (prendere [0] darebbe 1.1.1.1, inventato)
    //
    // Split([',']) divide in ['1.1.1.1', ' 5.6.7.8']; High(Parts) e' l'indice dell'ultimo.
    // Vale con UN proxy nostro davanti all'app (Caddy o IIS). Se un domani ce ne fossero
    // due in catena (es. bilanciatore + Caddy), andrebbe preso il penultimo.
    X := Trim(Req.RawHeaders.Values['X-Forwarded-For']);
    if X <> '' then
    begin
      Parts := X.Split([',']);
      Last := Trim(Parts[High(Parts)]);
      if Last <> '' then
        Result := Last;
    end;
  end;
end;

function TQrApp.NewQuery(out Conn: TFDConnection): TFDQuery;
begin
  Conn := TFDConnection.Create(nil);
  Conn.ConnectionDefName := 'WEBDB';
  Result := TFDQuery.Create(nil);
  Result.Connection := Conn;
end;

procedure TQrApp.SendJson(R: TIdHTTPResponseInfo; Code: Integer; const Json: string);
begin
  R.ResponseNo := Code;
  R.ContentType := 'application/json';
  R.CharSet := 'utf-8';
  R.ContentText := Json;
  R.CustomHeaders.Values['Cache-Control'] := 'no-store';
  R.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
end;

procedure TQrApp.SendFileTo(R: TIdHTTPResponseInfo; const Path, ContentType, DownloadName: string);
begin
  if not TFile.Exists(Path) then
  begin
    SendJson(R, 404, ErrJson('File non disponibile'));
    Exit;
  end;
  R.ResponseNo := 200;
  R.ContentType := ContentType;
  R.ContentStream := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  R.FreeContentStream := True;
  R.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
  if DownloadName <> '' then
    R.CustomHeaders.Values['Content-Disposition'] := 'attachment; filename="' + DownloadName + '"';
end;

{ ---------- instradamento ---------- }

procedure TQrApp.CommandGet(AContext: TIdContext; ARequestInfo: TIdHTTPRequestInfo;
  AResponseInfo: TIdHTTPResponseInfo);
var
  Doc, Ip: string;
  P: TArray<string>;
begin
  Doc := ARequestInfo.Document;
  P := Doc.Split(['/']);          // '/api/macchina/MAT-2201/doc/8' -> '', api, macchina, MAT-2201, doc, 8
  Ip := ClientIp(AContext, ARequestInfo);

  if (Length(P) >= 4) and (P[1] = 'api') and (P[2] = 'macchina') then
  begin
    if FGuard.IsBlocked(Ip) then
      SendJson(AResponseInfo, 429, ErrJson('Troppi tentativi. Riprova tra qualche minuto.'))
    else if Length(P) = 4 then
      ApiMacchina(Trim(P[3]), Ip, AResponseInfo)
    else if (Length(P) = 6) and (P[4] = 'doc') then
      ApiDoc(Trim(P[3]), StrToIntDef(P[5], 0), AResponseInfo)
    else
      SendJson(AResponseInfo, 404, ErrJson('Non trovato'));
  end
  // Documenti comuni (per tutti, senza matricola):
  //   /api/documenti      -> elenco JSON
  //   /api/documenti/12   -> download del documento 12
  else if (Length(P) >= 3) and (P[1] = 'api') and (P[2] = 'documenti') then
  begin
    if Length(P) = 3 then
      ApiComuni(AResponseInfo)
    else if Length(P) = 4 then
      ApiComuneDoc(StrToIntDef(P[3], 0), AResponseInfo)
    else
      SendJson(AResponseInfo, 404, ErrJson('Non trovato'));
  end
  else if (Length(P) = 3) and (P[1] = 'report') then
  begin
    if FGuard.IsBlocked(Ip) then
      SendJson(AResponseInfo, 429, ErrJson('Troppi tentativi. Riprova tra qualche minuto.'))
    else
      ApiReport(Trim(P[2]), ARequestInfo.Params.Values['tpl'],
        ARequestInfo.Params.Values['lang'], Ip, AResponseInfo);
  end
  else
    StaticFile(Doc, AResponseInfo);
end;

{ ---------- API ---------- }

procedure TQrApp.ApiMacchina(const Matricola, Ip: string; R: TIdHTTPResponseInfo);
var
  Conn: TFDConnection;
  Q, Q2: TFDQuery;
  Obj: TJSONObject;
  Docs: TJSONArray;
begin
  if (Matricola = '') or (Length(Matricola) > 40) then
  begin
    SendJson(R, 400, ErrJson('Matricola non valida'));
    Exit;
  end;
  Q := NewQuery(Conn);
  Q2 := TFDQuery.Create(nil);
  Q2.Connection := Conn;
  try
    try
      Q.SQL.Text := FSql;
      Q.ParamByName('codice').AsString := Matricola;
      Q.Open;
      if Q.IsEmpty then
      begin
        FGuard.Fail(Ip);                       // conta i tentativi con matricole inesistenti
        SendJson(R, 404, ErrJson('Matricola non trovata'));
        Exit;
      end;

      Obj := TJSONObject.Create;
      try
        Obj.AddPair('macchina', RowToJson(Q));

        // Solo documenti pubblici della macchina; tutte le versioni (la piu' alta e' la corrente)
        Q2.SQL.Text :=
          'SELECT d.id, d.titolo, d.categoria, d.nome_file, d.dimensione, d.versione, ' +
          'd.note_versione, d.caricato_il FROM documenti d ' +
          'JOIN macchine m ON m.id = d.macchina_id ' +
          'WHERE m.matricola = :m AND d.pubblico = 1 ' +
          'ORDER BY d.categoria, d.titolo, d.versione DESC';
        Q2.ParamByName('m').AsString := Matricola;
        Q2.Open;
        Docs := TJSONArray.Create;
        while not Q2.Eof do
        begin
          Docs.AddElement(RowToJson(Q2));
          Q2.Next;
        end;
        Obj.AddPair('documenti', Docs);

        // Documenti generali del cliente proprietario della macchina (macchina_id NULL):
        // solo quelli che l'admin ha reso pubblici, perche' l'app QR non ha login
        Q2.Close;
        Q2.SQL.Text :=
          'SELECT d.id, d.titolo, d.categoria, d.nome_file, d.dimensione, d.versione, ' +
          'd.note_versione, d.caricato_il FROM documenti d ' +
          'JOIN macchine m ON m.cliente_id = d.cliente_id ' +
          'WHERE m.matricola = :m AND d.macchina_id IS NULL AND d.modello IS NULL AND d.pubblico = 1 ' +
          'ORDER BY d.categoria, d.titolo, d.versione DESC';
        Q2.ParamByName('m').AsString := Matricola;
        Q2.Open;
        Docs := TJSONArray.Create;
        while not Q2.Eof do
        begin
          Docs.AddElement(RowToJson(Q2));
          Q2.Next;
        end;
        Obj.AddPair('documenti_cliente', Docs);


        // Documenti del modello della macchina (es. manuale valido per tutte le RB-500):
        // documento con modello valorizzato e senza cliente ne' macchina
        Q2.Close;
        Q2.SQL.Text :=
          'SELECT d.id, d.titolo, d.categoria, d.nome_file, d.dimensione, d.versione, ' +
          'd.note_versione, d.caricato_il FROM documenti d ' +
          'JOIN macchine m ON m.modello = d.modello ' +
          'WHERE m.matricola = :m AND d.cliente_id IS NULL AND d.macchina_id IS NULL ' +
          'AND d.pubblico = 1 ' +
          'ORDER BY d.categoria, d.titolo, d.versione DESC';
        Q2.ParamByName('m').AsString := Matricola;
        Q2.Open;
        Docs := TJSONArray.Create;
        while not Q2.Eof do
        begin
          Docs.AddElement(RowToJson(Q2));
          Q2.Next;
        end;
        Obj.AddPair('documenti_modello', Docs);

        // Nome del cliente e modello per i titoli delle sezioni (la query del .ini potrebbe non averli)
        Q2.Close;
        Q2.SQL.Text := 'SELECT c.nome, m.modello FROM macchine m JOIN clienti c ON c.id = m.cliente_id ' +
          'WHERE m.matricola = :m';
        Q2.ParamByName('m').AsString := Matricola;
        Q2.Open;
        if not Q2.IsEmpty then
        begin
          Obj.AddPair('cliente', Q2.Fields[0].AsString);
          Obj.AddPair('modello', Q2.Fields[1].AsString);
        end;

        SendJson(R, 200, Obj.ToJSON);
      finally
        Obj.Free;
      end;
    except
      on E: Exception do
      begin
        Log('Errore macchina: ' + E.Message);
        SendJson(R, 500, ErrJson('Errore interno'));
      end;
    end;
  finally
    Q2.Free;
    Q.Free;
    Conn.Free;
  end;
end;

procedure TQrApp.ApiDoc(const Matricola: string; DocId: Integer; R: TIdHTTPResponseInfo);
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Name, Path: string;
begin
  Q := NewQuery(Conn);
  try
    try
      // Documento pubblico E, rispetto alla matricola indicata, uno di questi:
      //   - documento della macchina
      //   - documento generale del suo cliente (senza macchina e senza modello)
      //   - documento del suo modello (senza cliente e senza macchina)
      Q.SQL.Text := 'SELECT d.cliente_id, d.macchina_id, d.modello, d.nome_file FROM documenti d ' +
        'JOIN macchine m ON m.matricola = :m ' +
        'WHERE d.id = :i AND d.pubblico = 1 AND (' +
        '  d.macchina_id = m.id' +
        '  OR (d.macchina_id IS NULL AND d.modello IS NULL AND d.cliente_id = m.cliente_id)' +
        '  OR (d.macchina_id IS NULL AND d.cliente_id IS NULL AND d.modello = m.modello))';
      Q.ParamByName('i').AsInteger := DocId;
      Q.ParamByName('m').AsString := Matricola;
      Q.Open;
      if Q.IsEmpty then
      begin
        SendJson(R, 404, ErrJson('Documento non trovato'));
        Exit;
      end;
      Name := TPath.GetFileName(Q.FieldByName('nome_file').AsString);   // niente ..\ nel nome
      if not Q.FieldByName('macchina_id').IsNull then
        // documento di una macchina: docs\macchine\<id macchina>\<nome file>
        Path := TPath.Combine(TPath.Combine(FDocsMacchineDir,
          IntToStr(Q.FieldByName('macchina_id').AsInteger)), Name)
      else if not Q.FieldByName('modello').IsNull then
        // documento di un modello: docs\modelli\<modello>\<nome file>
        Path := TPath.Combine(TPath.Combine(FDocsModelliDir,
          CartellaModello(Q.FieldByName('modello').AsString)), Name)
      else
        // documento generale del cliente: docs\clienti\<id cliente>\<nome file>
        Path := TPath.Combine(TPath.Combine(FDocsClientiDir,
          IntToStr(Q.FieldByName('cliente_id').AsInteger)), Name);
      SendFileTo(R, Path, MimeFor(LowerCase(Copy(TPath.GetExtension(Name), 2, MaxInt))), Name);
    except
      on E: Exception do
      begin
        Log('Errore documento: ' + E.Message);
        SendJson(R, 500, ErrJson('Errore interno'));
      end;
    end;
  finally
    Q.Free;
    Conn.Free;
  end;
end;

// Documenti comuni: non legati ne' a un cliente ne' a una macchina ne' a un modello, scaricabili da chiunque.
// Come per gli altri, l'app QR mostra solo quelli con pubblico = 1.
procedure TQrApp.ApiComuni(R: TIdHTTPResponseInfo);
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Docs: TJSONArray;
begin
  Q := NewQuery(Conn);
  try
    try
      Q.SQL.Text :=
        'SELECT d.id, d.titolo, d.categoria, d.nome_file, d.dimensione, d.versione, ' +
        'd.note_versione, d.caricato_il FROM documenti d ' +
        'WHERE d.cliente_id IS NULL AND d.macchina_id IS NULL AND d.modello IS NULL  AND d.pubblico = 1 ' +
        'ORDER BY d.categoria, d.titolo, d.versione DESC';
      Q.Open;
      Docs := TJSONArray.Create;
      try
        while not Q.Eof do
        begin
          Docs.AddElement(RowToJson(Q));
          Q.Next;
        end;
        SendJson(R, 200, Docs.ToJSON);
      finally
        Docs.Free;
      end;
    except
      on E: Exception do
      begin
        Log('Errore documenti comuni: ' + E.Message);
        SendJson(R, 500, ErrJson('Errore interno'));
      end;
    end;
  finally
    Q.Free;
    Conn.Free;
  end;
end;

procedure TQrApp.ApiComuneDoc(DocId: Integer; R: TIdHTTPResponseInfo);
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Name: string;
begin
  Q := NewQuery(Conn);
  try
    try
      // solo documenti comuni e pubblici: con questo indirizzo non si scaricano
      // documenti di clienti o macchine provando gli id
      Q.SQL.Text := 'SELECT d.nome_file FROM documenti d WHERE d.id = :i ' +
        'AND d.cliente_id IS NULL AND d.macchina_id IS NULL AND d.modello IS NULL AND d.pubblico = 1';
      Q.ParamByName('i').AsInteger := DocId;
      Q.Open;
      if Q.IsEmpty then
      begin
        SendJson(R, 404, ErrJson('Documento non trovato'));
        Exit;
      end;
      Name := TPath.GetFileName(Q.FieldByName('nome_file').AsString);   // niente ..\ nel nome
      // docs\comuni\<nome file>
      SendFileTo(R, TPath.Combine(FDocsComuniDir, Name),
        MimeFor(LowerCase(Copy(TPath.GetExtension(Name), 2, MaxInt))), Name);
    except
      on E: Exception do
      begin
        Log('Errore documento comune: ' + E.Message);
        SendJson(R, 500, ErrJson('Errore interno'));
      end;
    end;
  finally
    Q.Free;
    Conn.Free;
  end;
end;

procedure TQrApp.ApiReport(const Matricola, Tpl, Lang, Ip: string; R: TIdHTTPResponseInfo);
var
  Conn: TFDConnection;
  Q: TFDQuery;
  Rep: TReportBuilder;
  MS: TMemoryStream;
  T, Safe, M: string;
  Ch: Char;
begin
  M := Matricola;   // copia locale, usata dal fornitore delle liste
  // Modello: solo lettere, cifre, - e _ ; se manca si usa quello del .ini
  T := '';
  for Ch in Tpl do
    if CharInSet(Ch, ['a'..'z', 'A'..'Z', '0'..'9', '_', '-']) then
      T := T + Ch;
  if T = '' then T := FTemplate;
  if not TFile.Exists(TPath.Combine(FTplDir, T + '.json')) then
  begin
    SendJson(R, 404, ErrJson('Modello non trovato'));
    Exit;
  end;
  if (Matricola = '') or (Length(Matricola) > 40) then
  begin
    SendJson(R, 400, ErrJson('Matricola non valida'));
    Exit;
  end;

  Q := NewQuery(Conn);
  MS := nil;
  try
    try
      Q.SQL.Text := FSql;
      Q.ParamByName('codice').AsString := Matricola;
      Q.Open;
      if Q.IsEmpty then
      begin
        FGuard.Fail(Ip);
        SendJson(R, 404, ErrJson('Matricola non trovata'));
        Exit;
      end;

      MS := TMemoryStream.Create;
      Rep := TReportBuilder.Create(FTplDir, T, Lang, FDefLang);
      try
        // Per gli elementi "list" del modello: esegue la query della lista indicata
        // (sezione [Liste] del .ini) sulla stessa connessione
        Rep.ListProvider :=
          function(const Source: string; Rec: TDataSet): TDataSet
          var
            L: TFDQuery;
            I: Integer;
            F: TField;
            Sql: string;
          begin
            Sql := FLists.Values[Source];
            if Sql = '' then
              raise Exception.Create('Lista non configurata ([Liste] nel .ini): ' + Source);
            L := TFDQuery.Create(nil);
            try
              L.Connection := Conn;
              L.SQL.Text := Sql;
              for I := 0 to L.Params.Count - 1 do
                if SameText(L.Params[I].Name, 'codice') then
                  L.Params[I].AsString := M
                else
                begin
                  F := Rec.FindField(L.Params[I].Name);
                  if F <> nil then L.Params[I].Value := F.Value;
                end;
              L.Open;
            except
              L.Free;
              raise;
            end;
            Result := L;
          end;
        Rep.Render(Q, MS);
      finally
        Rep.Free;
      end;
      MS.Position := 0;

      Safe := '';
      for Ch in Matricola do
        if CharInSet(Ch, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
          Safe := Safe + Ch
        else
          Safe := Safe + '_';

      R.ResponseNo := 200;
      R.ContentType := 'application/pdf';
      R.CustomHeaders.Values['Content-Disposition'] :=
        'attachment; filename="' + T + '_' + Safe + '.pdf"';
      R.ContentStream := MS;
      R.FreeContentStream := True;
      MS := nil;                      // ora lo possiede la risposta
    except
      on E: Exception do
      begin
        Log('Errore report: ' + E.Message);
        SendJson(R, 500, ErrJson('Errore interno'));
      end;
    end;
  finally
    MS.Free;
    Q.Free;
    Conn.Free;
  end;
end;

procedure TQrApp.StaticFile(const Doc: string; R: TIdHTTPResponseInfo);
var
  Name, Mime:  string;
begin
  if Doc = '/' then
    Name := 'index.html'
  else
//    Name := TPath.GetFileName(Doc);      // evita path traversal (../)
      Name := TPath.GetFileName(TNetEncoding.URL.Decode(Doc)); // evita path traversal

    Mime := MimeFromExt(TPath.GetExtension(Name));
    if Mime <> '' then
      SendFileTo(R, TPath.Combine(FWwwDir, Name), Mime, '')
    else
    begin
      R.ResponseNo := 404;
      R.ContentText := 'Non trovato';
    end;
    {
  Ext := LowerCase(TPath.GetExtension(Name));
  if Ext = '.html' then CT := 'text/html; charset=utf-8'
  else if Ext = '.css' then CT := 'text/css; charset=utf-8'
  else if Ext = '.js' then CT := 'application/javascript'
  else CT := '';
  if CT = '' then
  begin
    R.ResponseNo := 404;
    R.ContentText := 'Non trovato';
    Exit;
  end;
  SendFileTo(R, TPath.Combine(FWwwDir, Name), CT, '');
  }
end;

end.
