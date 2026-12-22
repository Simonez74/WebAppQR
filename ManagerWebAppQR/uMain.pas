unit uMain;

{ Finestra principale: una scheda per tabella. In ogni scheda c'e' un frame TfrScheda
  (Documenti: TfrDocumenti), posato nel .dfm; la tabella gli viene assegnata in FormCreate. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Data.DB, FireDAC.Stan.Error,
  uDati, uFrScheda, uFrDocumenti;

type
  TfrmMain = class(TForm)
    Pages: TPageControl;
    tsClienti: TTabSheet;
    tsMacchine: TTabSheet;
    tsDocumenti: TTabSheet;
    tsNormative: TTabSheet;
    tsModelliNormative: TTabSheet;
    tsUtenti: TTabSheet;
    frClienti: TfrScheda;
    frMacchine: TfrScheda;
    frDocumenti: TfrDocumenti;
    frNormative: TfrScheda;
    frModelliNormative: TfrScheda;
    frUtenti: TfrScheda;
    Status: TStatusBar;
    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure PagesChange(Sender: TObject);
    procedure PagesChanging(Sender: TObject; var AllowChange: Boolean);
  private
    FSchede: TArray<TfrScheda>;    // solo un elenco: i frame appartengono alla form
    function SchedaCorrente: TfrScheda;
    procedure Errore(Sender: TObject; E: Exception);
    procedure Messaggio(const S: string);
    procedure UtentiPassword(Sender: TObject);
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  uAuth;

procedure TfrmMain.FormCreate(Sender: TObject);
var
  S: string;
begin
  Application.OnException := Errore;

  frClienti.Apri('clienti', 'nome', [], []);
  frMacchine.Apri('macchine', 'matricola',
    [Lookup('cliente_id', 'clienti', 'nome', 'cliente')], []);
  frDocumenti.Prepara;
  frDocumenti.OnMessaggio := Messaggio;
  frNormative.Apri('normative', 'tipo, codice', [], []);
  frModelliNormative.Apri('modelli_normative', 'modello, ordine',
    [Lookup('normativa_id', 'normative', 'codice', 'normativa')], []);
  frUtenti.Apri('utenti', 'username',
    [Lookup('cliente_id', 'clienti', 'nome', 'cliente (vuoto = tutti se admin)')], ['password_hash']);
  frUtenti.AggiungiPulsante('Imposta password...', 130, UtentiPassword);

  FSchede := [frClienti, frMacchine, frDocumenti, frNormative, frModelliNormative, frUtenti];

  S := 'Database: ' + Dati.Conn.Params.Values['Server'] + '/' + Dati.Conn.Params.Values['Database'] +
    '   |   Documenti: ' + Dati.DirDocs;
  if not TDirectory.Exists(Dati.DirDocs) then
    S := S + '  (LA CARTELLA NON ESISTE: controllare [Paths] in ' + Dati.OrigineCartelle + ')';
  Status.SimpleText := S;
  Pages.ActivePage := tsClienti;
end;

function TfrmMain.SchedaCorrente: TfrScheda;
var
  S: TfrScheda;
begin
  Result := nil;
  for S in FSchede do
    if S.Parent = Pages.ActivePage then
      Exit(S);
end;

procedure TfrmMain.PagesChanging(Sender: TObject; var AllowChange: Boolean);
var
  S: TfrScheda;
begin
  S := SchedaCorrente;
  if S <> nil then
    S.Salva;          // se il salvataggio fallisce si resta sulla scheda
end;

// Tornando su una scheda: elenchi dei menu a tendina e dati aggiornati (modificati in altre schede)
procedure TfrmMain.PagesChange(Sender: TObject);
var
  S: TfrScheda;
begin
  Dati.AggiornaElenchi;
  S := SchedaCorrente;
  if S <> nil then
    S.Ricarica;
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  S: TfrScheda;
begin
  for S in FSchede do
    if S.Q.State in dsEditModes then
      case MessageDlg('Ci sono modifiche non salvate in "' + TTabSheet(S.Parent).Caption +
        '". Salvarle?', mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
        mrYes: S.Q.Post;
        mrNo: S.Q.Cancel;
      else
        CanClose := False;
        Exit;
      end;
end;

procedure TfrmMain.Messaggio(const S: string);
begin
  Status.SimpleText := S;
end;

// Messaggi comprensibili per gli errori piu' comuni del database
procedure TfrmMain.Errore(Sender: TObject; E: Exception);
var
  Msg: string;
begin
  Msg := E.Message;
  if E is EFDDBEngineException then
    case EFDDBEngineException(E).Kind of
      ekFKViolated:
        Msg := 'Operazione non possibile: il record e'' collegato ad altri dati ' +
          '(es. un cliente con macchine o documenti, una macchina con documenti), ' +
          'oppure il valore scelto non esiste.' + sLineBreak + sLineBreak + E.Message;
      ekUKViolated:
        Msg := 'Valore gia'' presente: deve essere unico (es. matricola, codice, username, email).' +
          sLineBreak + sLineBreak + E.Message;
    end;
  MessageDlg(Msg, mtError, [mbOK], 0);
end;

procedure TfrmMain.UtentiPassword(Sender: TObject);
var
  V: array of string;
begin
  frUtenti.Salva;
  if frUtenti.Q.IsEmpty then Exit;
  SetLength(V, 2);
  // il carattere #31 davanti all'etichetta nasconde il testo digitato
  if not InputQuery('Password di ' + frUtenti.Q.FieldByName('username').AsString,
    [#31'Nuova password (almeno 8 caratteri):', #31'Ripeti la password:'], V) then
    Exit;
  if V[0] <> V[1] then
    raise Exception.Create('Le due password non coincidono.');
  if Length(V[0]) < 8 then
    raise Exception.Create('La password deve avere almeno 8 caratteri.');
  frUtenti.Q.Edit;
  frUtenti.Q.FieldByName('password_hash').AsString := HashPassword(V[0]);
  frUtenti.Q.Post;
  Messaggio('Password impostata per ' + frUtenti.Q.FieldByName('username').AsString);
end;

end.
