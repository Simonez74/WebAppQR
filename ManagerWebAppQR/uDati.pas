unit uDati;

{ Connessione al database e gestione dei file dei documenti.

  Le cartelle dei documenti sono lette da WebAppQR.ini (sezione [Paths]) con le STESSE regole
  di uQrServer.pas, cosi' un file caricato qui e' esattamente dove l'app QR lo cerca:
    documento di una macchina : <DocsMacchine>\<macchine.id>\<nome file>
    documento di un cliente   : <DocsClienti>\<clienti.id>\<nome file>
    documento di un modello   : <DocsModelli>\<modello>\<nome file>
    documento comune          : <DocsComuni>\<nome file>
  Le cartelle mancanti vengono create al caricamento. }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, System.IOUtils, System.Character,
  System.Variants, System.Generics.Collections, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.Stan.Def,
  FireDAC.Stan.Pool, FireDAC.Stan.Async, FireDAC.Stan.Param, FireDAC.DApt,
  FireDAC.Phys, FireDAC.Phys.Intf, FireDAC.Phys.MySQL, FireDAC.Phys.MySQLDef,
  FireDAC.UI.Intf, FireDAC.VCLUI.Wait, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TTipoDoc = (tdMacchina, tdCliente, tdModello, tdComune);

  TDati = class
  private
    FConn: TFDConnection;
    FIniManager, FIniWebApp, FOrigineCartelle: string;
    FDirDocs, FDirClienti, FDirMacchine, FDirModelli, FDirComuni: string;
    FElenchi: TObjectDictionary<string, TFDQuery>;   // dati dei menu a tendina (lookup)
    procedure CalcolaCartelle(Ini: TCustomIniFile; const Base: string);
    function CondizioneProprietario(Tipo: TTipoDoc): string;
    procedure ImpostaProprietario(Q: TFDQuery; Id: Integer; const Modello: string);
    function NomeUsato(Tipo: TTipoDoc; Id: Integer; const Modello, Nome: string): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function NewQuery(const Sql: string = ''): TFDQuery;
    { Elenco id + Risultato di una tabella per i campi lookup delle griglie (uno per tabella,
      condiviso). Lo libera TDati, dopo le finestre che lo usano }
    function LookupDataSet(const Tabella, Risultato: string): TFDQuery;
    { Rilegge gli elenchi (es. dopo aver aggiunto un cliente) }
    procedure AggiornaElenchi;

    { Cartella in cui stanno i documenti di quel proprietario (Id: macchina o cliente) }
    function CartellaDoc(Tipo: TTipoDoc; Id: Integer; const Modello: string): string;
    { Cartella principale del tipo (es. ...\docs\macchine) }
    function CartellaTipo(Tipo: TTipoDoc): string;
    { Percorso completo del file di un record di documenti (campi macchina_id, cliente_id,
      modello, nome_file), con la stessa regola del server }
    function PercorsoDocumento(DS: TDataSet): string;
    { Versione che avra' il prossimo documento con stesso proprietario, categoria e titolo }
    function ProssimaVersione(Tipo: TTipoDoc; Id: Integer; const Modello, Categoria, Titolo: string): Integer;
    { Nome con cui il file verra' salvato: quello originale, con _v<n> dalla versione 2 e un
      numero in piu' se nella cartella c'e' gia' un file (o un documento) con quel nome }
    function NomeFileLibero(Tipo: TTipoDoc; Id: Integer; const Modello, FileOrigine: string;
      Versione: Integer): string;
    { Copia il file nella cartella (creandola se manca) e inserisce il record. Restituisce l'id }
    function CaricaDocumento(Tipo: TTipoDoc; Id: Integer; const Modello, Categoria, Titolo,
      NoteVersione, FileOrigine: string; Pubblico: Boolean; out Versione: Integer;
      out Destinazione: string): Integer;
    { Elimina il record e il suo file (se nessun altro documento usa lo stesso file) }
    procedure EliminaDocumento(Id: Integer; out FileEliminato: string);

    property Conn: TFDConnection read FConn;
    property IniManager: string read FIniManager;
    property IniWebApp: string read FIniWebApp;
    property OrigineCartelle: string read FOrigineCartelle;
    property DirDocs: string read FDirDocs;
  end;

{ Stessa regola di uQrServer.CartellaModello: se cambia la' va cambiata anche qui }
function CartellaModello(const Modello: string): string;
function NomeTipo(Tipo: TTipoDoc): string;
function TipoDi(DS: TDataSet): TTipoDoc;

var
  Dati: TDati;

implementation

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
  Result := Result.TrimRight(['.', ' ']);
  if Result = '' then
    Result := '_';
end;

function NomeTipo(Tipo: TTipoDoc): string;
begin
  case Tipo of
    tdMacchina: Result := 'Macchina';
    tdCliente:  Result := 'Cliente';
    tdModello:  Result := 'Modello';
  else
    Result := 'Comune';
  end;
end;

// Come il server: macchina_id -> macchina; altrimenti modello -> modello;
// altrimenti cliente_id -> cliente; tutti vuoti -> comune
function TipoDi(DS: TDataSet): TTipoDoc;
begin
  if not DS.FieldByName('macchina_id').IsNull then
    Result := tdMacchina
  else if DS.FieldByName('modello').AsString <> '' then
   Result := tdModello
  else if not DS.FieldByName('cliente_id').IsNull then
    Result := tdCliente
  else
   Result := tdComune;
end;

// Nome di file accettato da Windows: i caratteri non validi diventano '_'
function NomeFilePulito(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in TPath.GetFileName(S) do
    if TPath.IsValidFileNameChar(C) then Result := Result + C else Result := Result + '_';
  Result := Result.Trim;
  if Result = '' then Result := 'documento';
end;

{ TDati }

constructor TDati.Create;
var
  M, W: TMemIniFile;
  Params: TStringList;
  S, Base: string;
  I: Integer;
begin
  inherited Create;
  Base := ExtractFilePath(ParamStr(0));
  FIniManager := ChangeFileExt(ParamStr(0), '.ini');
  if not TFile.Exists(FIniManager) then
    raise Exception.Create('File di configurazione mancante:' + sLineBreak + FIniManager);

  M := TMemIniFile.Create(FIniManager, TEncoding.UTF8);
  W := nil;
  Params := TStringList.Create;
  try
    S := M.ReadString('WebAppQR', 'Ini', '');
    if S = '' then
      raise Exception.Create('In ' + FIniManager + ' manca il percorso di WebAppQR.ini:' +
        sLineBreak + '[WebAppQR]' + sLineBreak + 'Ini=...\WebAppQR.ini');
    FIniWebApp := TPath.GetFullPath(TPath.Combine(Base, S));
    if not TFile.Exists(FIniWebApp) then
      raise Exception.Create('WebAppQR.ini non trovato:' + sLineBreak + FIniWebApp +
        sLineBreak + sLineBreak + '(impostato in ' + FIniManager + ', [WebAppQR] Ini=)');
    W := TMemIniFile.Create(FIniWebApp, TEncoding.UTF8);

    // Cartelle: quelle di WebAppQR.ini, relative alla cartella dell'eseguibile WebAppQR.
    // Una sezione [Paths] nel .ini del Manager le sostituisce (es. percorsi di rete).
    if M.SectionExists('Paths') then
    begin
      CalcolaCartelle(M, Base);
      FOrigineCartelle := FIniManager;
    end
    else
    begin
      CalcolaCartelle(W, ExtractFilePath(FIniWebApp));
      FOrigineCartelle := FIniWebApp;
    end;

    // Database: [Database] del Manager (utente con permessi di scrittura); se manca, quella di WebAppQR.ini
    if M.SectionExists('Database') then
      M.ReadSectionValues('Database', Params)
    else
      W.ReadSectionValues('Database', Params);
    if Params.Values['DriverID'] = '' then
      Params.Values['DriverID'] := 'MySQL';

    FConn := TFDConnection.Create(nil);
    FConn.LoginPrompt := False;
    for I := 0 to Params.Count - 1 do
      FConn.Params.Add(Params[I]);
    // Campi TEXT come stringhe: si vedono e si modificano nella griglia
    FConn.FormatOptions.OwnMapRules := True;
    with FConn.FormatOptions.MapRules.Add do
    begin
      SourceDataType := dtMemo;
      TargetDataType := dtWideString;
    end;
    with FConn.FormatOptions.MapRules.Add do
    begin
      SourceDataType := dtWideMemo;
      TargetDataType := dtWideString;
    end;
    FConn.Connected := True;
  finally
    Params.Free;
    W.Free;
    M.Free;
  end;
end;

destructor TDati.Destroy;
begin
  FElenchi.Free;      // le query prima della connessione
  FConn.Free;
  inherited;
end;

function TDati.LookupDataSet(const Tabella, Risultato: string): TFDQuery;
begin
  if FElenchi = nil then
    FElenchi := TObjectDictionary<string, TFDQuery>.Create([doOwnsValues]);
  if not FElenchi.TryGetValue(Tabella, Result) then
  begin
    Result := NewQuery('SELECT id, ' + Risultato + ' FROM ' + Tabella + ' ORDER BY ' + Risultato);
    Result.Open;
    FElenchi.Add(Tabella, Result);
  end;
end;

procedure TDati.AggiornaElenchi;
var
  Q: TFDQuery;
begin
  if FElenchi <> nil then
    for Q in FElenchi.Values do
      Q.Refresh;
end;

// Stesso calcolo di TQrApp.Create (uQrServer.pas)
procedure TDati.CalcolaCartelle(Ini: TCustomIniFile; const Base: string);
begin
  FDirDocs := TPath.GetFullPath(TPath.Combine(Base, Ini.ReadString('Paths', 'Docs', '..\WebApp\docs')));
  FDirClienti := TPath.GetFullPath(TPath.Combine(Base,
    Ini.ReadString('Paths', 'DocsClienti', TPath.Combine(FDirDocs, 'clienti'))));
  FDirMacchine := TPath.GetFullPath(TPath.Combine(Base,
    Ini.ReadString('Paths', 'DocsMacchine', TPath.Combine(FDirDocs, 'macchine'))));
  FDirModelli := TPath.GetFullPath(TPath.Combine(Base,
    Ini.ReadString('Paths', 'DocsModelli', TPath.Combine(FDirDocs, 'modelli'))));
  FDirComuni := TPath.GetFullPath(TPath.Combine(Base,
    Ini.ReadString('Paths', 'DocsComuni', TPath.Combine(FDirDocs, 'comuni'))));
end;

function TDati.NewQuery(const Sql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConn;
  Result.SQL.Text := Sql;
end;

function TDati.CartellaTipo(Tipo: TTipoDoc): string;
begin
  case Tipo of
    tdMacchina: Result := FDirMacchine;
    tdCliente:  Result := FDirClienti;
    tdModello:  Result := FDirModelli;
  else
    Result := FDirComuni;
  end;
end;

function TDati.CartellaDoc(Tipo: TTipoDoc; Id: Integer; const Modello: string): string;
begin
  case Tipo of
    tdMacchina, tdCliente: Result := TPath.Combine(CartellaTipo(Tipo), IntToStr(Id));
    tdModello: Result := TPath.Combine(FDirModelli, CartellaModello(Modello));
  else
    Result := FDirComuni;
  end;
end;

function TDati.PercorsoDocumento(DS: TDataSet): string;
var
  Tipo: TTipoDoc;
  Id: Integer;
begin
  Tipo := TipoDi(DS);
  case Tipo of
    tdMacchina: Id := DS.FieldByName('macchina_id').AsInteger;
    tdCliente:  Id := DS.FieldByName('cliente_id').AsInteger;
  else
    Id := 0;
  end;
  Result := TPath.Combine(CartellaDoc(Tipo, Id, DS.FieldByName('modello').AsString),
    TPath.GetFileName(DS.FieldByName('nome_file').AsString));
end;

// Documenti dello stesso proprietario, con le stesse condizioni usate dal server
function TDati.CondizioneProprietario(Tipo: TTipoDoc): string;
begin
  case Tipo of
    tdMacchina: Result := 'macchina_id = :id';
    tdCliente:  Result := 'macchina_id IS NULL AND modello IS NULL AND cliente_id = :id';
    tdModello:  Result := 'macchina_id IS NULL AND cliente_id IS NULL AND modello = :mod';
  else
    Result := 'macchina_id IS NULL AND cliente_id IS NULL AND modello IS NULL';
  end;
end;

procedure TDati.ImpostaProprietario(Q: TFDQuery; Id: Integer; const Modello: string);
begin
  if Q.FindParam('id') <> nil then Q.ParamByName('id').AsInteger := Id;
  if Q.FindParam('mod') <> nil then Q.ParamByName('mod').AsString := Modello;
end;

function TDati.ProssimaVersione(Tipo: TTipoDoc; Id: Integer; const Modello, Categoria, Titolo: string): Integer;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT COALESCE(MAX(versione), 0) + 1 FROM documenti WHERE ' +
    CondizioneProprietario(Tipo) + ' AND categoria = :cat AND titolo = :tit');
  try
    ImpostaProprietario(Q, Id, Modello);
    Q.ParamByName('cat').AsString := Categoria;
    Q.ParamByName('tit').AsString := Titolo;
    Q.Open;
    Result := Q.Fields[0].AsInteger;
  finally
    Q.Free;
  end;
end;

function TDati.NomeUsato(Tipo: TTipoDoc; Id: Integer; const Modello, Nome: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT COUNT(*) FROM documenti WHERE ' + CondizioneProprietario(Tipo) +
    ' AND nome_file = :nome');
  try
    ImpostaProprietario(Q, Id, Modello);
    Q.ParamByName('nome').AsString := Nome;
    Q.Open;
    Result := Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
end;

function TDati.NomeFileLibero(Tipo: TTipoDoc; Id: Integer; const Modello, FileOrigine: string;
  Versione: Integer): string;
var
  Dir, Nome, Ext: string;
  N: Integer;
begin
  Dir := CartellaDoc(Tipo, Id, Modello);
  Nome := NomeFilePulito(FileOrigine);
  Ext := TPath.GetExtension(Nome);
  Nome := TPath.GetFileNameWithoutExtension(Nome);
  if Versione > 1 then
    Nome := Nome + '_v' + IntToStr(Versione);
  Result := Nome + Ext;
  N := 1;
  // mai sovrascrivere: un file con lo stesso nome nella cartella e' di un altro documento
  while TFile.Exists(TPath.Combine(Dir, Result)) or NomeUsato(Tipo, Id, Modello, Result) do
  begin
    Inc(N);
    Result := Nome + '_' + IntToStr(N) + Ext;
  end;
end;

function TDati.CaricaDocumento(Tipo: TTipoDoc; Id: Integer; const Modello, Categoria, Titolo,
  NoteVersione, FileOrigine: string; Pubblico: Boolean; out Versione: Integer;
  out Destinazione: string): Integer;
var
  Dir, Nome: string;
  Q: TFDQuery;
  ClienteId: Variant;
begin
  if not TFile.Exists(FileOrigine) then
    raise Exception.Create('File non trovato: ' + FileOrigine);

  Dir := CartellaDoc(Tipo, Id, Modello);
  ForceDirectories(Dir);
  if not TDirectory.Exists(Dir) then
    raise Exception.Create('Impossibile creare la cartella:' + sLineBreak + Dir);

  Versione := ProssimaVersione(Tipo, Id, Modello, Categoria, Titolo);
  Nome := NomeFileLibero(Tipo, Id, Modello, FileOrigine, Versione);
  Destinazione := TPath.Combine(Dir, Nome);

  // il documento di una macchina porta anche il cliente della macchina (come i dati esistenti)
  case Tipo of
    tdMacchina: ClienteId := FConn.ExecSQLScalar('SELECT cliente_id FROM macchine WHERE id = :id', [Id]);
    tdCliente:  ClienteId := Id;
  else
    ClienteId := Null;
  end;

  TFile.Copy(FileOrigine, Destinazione, False);
  try
    Q := NewQuery('INSERT INTO documenti (cliente_id, macchina_id, modello, categoria, titolo, ' +
      'nome_file, dimensione, caricato_da, versione, note_versione, pubblico) VALUES ' +
      '(:cli, :mac, :mod, :cat, :tit, :nome, :dim, :da, :ver, :note, :pub)');
    try
      Q.ParamByName('cli').DataType := ftInteger;
      if VarIsNull(ClienteId) then
        Q.ParamByName('cli').Clear
      else
       Q.ParamByName('cli').AsInteger := ClienteId;
      Q.ParamByName('mac').DataType := ftInteger;
      if Tipo = tdMacchina then
        Q.ParamByName('mac').AsInteger := Id
      else
        Q.ParamByName('mac').Clear;
      Q.ParamByName('mod').DataType := ftWideString;
      if Tipo = tdModello then
        Q.ParamByName('mod').AsWideString := Modello
      else
        Q.ParamByName('mod').Clear;
      Q.ParamByName('cat').AsWideString := Categoria;
      Q.ParamByName('tit').AsWideString := Titolo;
      Q.ParamByName('nome').AsWideString := Nome;
      Q.ParamByName('dim').AsLargeInt := TFile.GetSize(Destinazione);
      Q.ParamByName('da').AsWideString := Copy(GetEnvironmentVariable('USERNAME'), 1, 50);
      Q.ParamByName('ver').AsInteger := Versione;
      Q.ParamByName('note').DataType := ftWideString;
      if NoteVersione.Trim = '' then
        Q.ParamByName('note').Clear
      else
        Q.ParamByName('note').AsWideString := NoteVersione.Trim;
      Q.ParamByName('pub').AsInteger := Ord(Pubblico);
      Q.ExecSQL;
      Result := FConn.ExecSQLScalar('SELECT LAST_INSERT_ID()');
    finally
      Q.Free;
    end;
  except
    // record non inserito: il file copiato non servirebbe a nessuno
    TFile.Delete(Destinazione);
    raise;
  end;
end;

procedure TDati.EliminaDocumento(Id: Integer; out FileEliminato: string);
var
  Q: TFDQuery;
  Tipo: TTipoDoc;
  Proprietario: Integer;
  Modello, Nome, Percorso: string;
begin
  FileEliminato := '';
  Q := NewQuery('SELECT macchina_id, cliente_id, modello, nome_file FROM documenti WHERE id = :i');
  try
    Q.ParamByName('i').AsInteger := Id;
    Q.Open;
    if Q.IsEmpty then Exit;
    Tipo := TipoDi(Q);
    case Tipo of
      tdMacchina: Proprietario := Q.FieldByName('macchina_id').AsInteger;
      tdCliente:  Proprietario := Q.FieldByName('cliente_id').AsInteger;
    else
      Proprietario := 0;
    end;
    Modello := Q.FieldByName('modello').AsString;
    Nome := TPath.GetFileName(Q.FieldByName('nome_file').AsString);
    Percorso := PercorsoDocumento(Q);
  finally
    Q.Free;
  end;

  FConn.ExecSQL('DELETE FROM documenti WHERE id = :i', [Id]);
  // il file si cancella solo se non e' usato da un altro documento della stessa cartella
  if TFile.Exists(Percorso) and not NomeUsato(Tipo, Proprietario, Modello, Nome) then
  begin
    TFile.Delete(Percorso);
    FileEliminato := Percorso;
  end;
end;

end.
