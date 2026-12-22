unit uCarica;

{ Finestra "Carica documento": sceglie a chi appartiene il documento (macchina, cliente,
  modello o tutti), il file, categoria e titolo; copia il file nella cartella giusta
  (creandola se manca) e inserisce il record in documenti.
  Si apre con TfrmCarica.Nuovo o TfrmCarica.NuovaVersione (non e' creata all'avvio). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Dialogs,
  FireDAC.Comp.Client, uDati, uCercaLookup;

type
  TfrmCarica = class(TForm)
    rgTipo: TRadioGroup;
    lblDest: TLabel;
    cbDest: TComboBox;
    btnCercaDest: TButton;
    lblFile: TLabel;
    edFile: TEdit;
    btnSfoglia: TButton;
    lblCategoria: TLabel;
    cbCategoria: TComboBox;
    lblTitolo: TLabel;
    edTitolo: TEdit;
    lblNote: TLabel;
    edNote: TEdit;
    chkPubblico: TCheckBox;
    lblInfo: TLabel;
    btnOk: TButton;
    btnAnnulla: TButton;
    dlgFile: TOpenDialog;
    procedure FormCreate(Sender: TObject);
    procedure rgTipoClick(Sender: TObject);
    procedure AggiornaInfo(Sender: TObject);
    procedure btnSfogliaClick(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
    procedure btnCercaDestClick(Sender: TObject);
    procedure cbDestKeyPress(Sender: TObject; var Key: Char);
  private
    FTipoCaricato: Integer;
    FNuovaVersione: Boolean;
    FNewId: Integer;
    FMessaggio: string;
    { Ricerca su tutto il testo delle voci di cbDest (uCercaLookup) }
    procedure CercaDestinazione(const Iniziale: string);
    procedure CaricaCategorie;
    procedure CaricaDestinazioni;
    function TipoScelto: TTipoDoc;
    function Proprietario(out Id: Integer; out Modello: string): Boolean;
    procedure SelezionaDestinazione(Tipo: TTipoDoc; Id: Integer; const Modello: string);
  public
    { Nuovo documento. Restituisce True se caricato; NewId = id del nuovo record }
    class function Nuovo(AOwner: TComponent; out NewId: Integer; out Messaggio: string): Boolean;
    { Nuova versione di un documento esistente: proprietario, categoria e titolo bloccati }
    class function NuovaVersione(AOwner: TComponent; Tipo: TTipoDoc; Id: Integer;
      const Modello, Categoria, Titolo: string; Pubblico: Boolean;
      out NewId: Integer; out Messaggio: string): Boolean;
  end;

implementation

{$R *.dfm}

procedure TfrmCarica.FormCreate(Sender: TObject);
begin
  FTipoCaricato := -1;
  CaricaCategorie;
  CaricaDestinazioni;
end;

procedure TfrmCarica.CaricaCategorie;
var
  Q: TFDQuery;
begin
  cbCategoria.Items.Clear;
  Q := Dati.NewQuery('SELECT DISTINCT categoria FROM documenti ORDER BY categoria');
  try
    Q.Open;
    while not Q.Eof do
    begin
      cbCategoria.Items.Add(Q.Fields[0].AsString);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  if cbCategoria.Items.IndexOf('Altro') < 0 then cbCategoria.Items.Add('Altro');
end;

function TfrmCarica.TipoScelto: TTipoDoc;
begin
  Result := TTipoDoc(rgTipo.ItemIndex);
end;

procedure TfrmCarica.rgTipoClick(Sender: TObject);
begin
  CaricaDestinazioni;
end;

// Elenco del tipo scelto: matricole, clienti o modelli (quelli presenti nelle macchine)
procedure TfrmCarica.CaricaDestinazioni;
var
  Q: TFDQuery;
begin
  if FTipoCaricato = rgTipo.ItemIndex then
    Exit;
  FTipoCaricato := rgTipo.ItemIndex;
  cbDest.Items.BeginUpdate;
  try
    cbDest.Items.Clear;
    Q := nil;
    try
      case TipoScelto of
        tdMacchina:
          begin
            lblDest.Caption := 'Matricola (cartella macchine\<id macchina>)';
            Q := Dati.NewQuery('SELECT m.id, CONCAT(m.matricola, '' - '', m.descrizione, ' +
              ''' ('', c.nome, '')'') FROM macchine m JOIN clienti c ON c.id = m.cliente_id ' +
              'ORDER BY m.matricola');
          end;
        tdCliente:
          begin
            lblDest.Caption := 'Cliente (cartella clienti\<id cliente>)';
            Q := Dati.NewQuery('SELECT id, nome FROM clienti ORDER BY nome');
          end;
        tdModello:
          begin
            lblDest.Caption := 'Modello (cartella modelli\<modello>; elenco dei modelli presenti nelle macchine)';
            Q := Dati.NewQuery('SELECT 0, modello FROM macchine WHERE modello IS NOT NULL AND modello <> '''' ' +
              'GROUP BY modello ORDER BY modello');
          end;
      else
        lblDest.Caption := 'Documento per tutti (cartella comuni)';
      end;
      if Q <> nil then
      begin
        Q.Open;
        while not Q.Eof do
        begin
          cbDest.Items.AddObject(Q.Fields[1].AsString, TObject(NativeInt(Q.Fields[0].AsInteger)));
          Q.Next;
        end;
      end;
    finally
      Q.Free;
    end;
  finally
    cbDest.Items.EndUpdate;
  end;
  cbDest.Enabled := TipoScelto <> tdComune;
  btnCercaDest.Enabled := cbDest.Enabled;
  AggiornaInfo(nil);
end;

procedure TfrmCarica.CercaDestinazione(const Iniziale: string);
var
  R: TRect;
  I: Integer;
begin
  if not cbDest.Enabled then
    Exit;
  cbDest.DroppedDown := False;
  R.TopLeft := cbDest.ClientToScreen(Point(0, 0));
  R.BottomRight := cbDest.ClientToScreen(Point(cbDest.Width, cbDest.Height));
  if TfrmCercaLookup.ScegliDaElenco(Copy(lblDest.Caption, 1, Pos(' (', lblDest.Caption + ' (') - 1),
    cbDest.Items, R, Iniziale, cbDest.ItemIndex, I) then
  begin
    cbDest.ItemIndex := I;
    AggiornaInfo(cbDest);     // ItemIndex da codice non genera OnChange
  end;
  if cbDest.CanFocus then
    cbDest.SetFocus;
end;

procedure TfrmCarica.btnCercaDestClick(Sender: TObject);
begin
  CercaDestinazione('');
end;

// scrivendo nella casella si apre la ricerca con il testo digitato (al posto della ricerca
// standard della combo, che trova solo per iniziale)
procedure TfrmCarica.cbDestKeyPress(Sender: TObject; var Key: Char);
var
  S: string;
begin
  if Key < ' ' then
    Exit;
  S := Key;
  Key := #0;
  CercaDestinazione(S);
end;

function TfrmCarica.Proprietario(out Id: Integer; out Modello: string): Boolean;
begin
  Id := 0;
  Modello := '';
  if TipoScelto = tdComune then
    Exit(True);
  Result := cbDest.ItemIndex >= 0;
  if not Result then
    Exit;
  if TipoScelto = tdModello then
    Modello := cbDest.Items[cbDest.ItemIndex]
  else
    Id := NativeInt(cbDest.Items.Objects[cbDest.ItemIndex]);
end;

// Mostra dove finira' il file e con quale versione
procedure TfrmCarica.AggiornaInfo(Sender: TObject);
var
  Id, Ver: Integer;
  Modello, Dir: string;
begin
  if (Sender = edFile) and (edTitolo.Text = '') and not FNuovaVersione then
    edTitolo.Text := TPath.GetFileNameWithoutExtension(edFile.Text).Replace('_', ' ');
  if not Proprietario(Id, Modello) then
  begin
    lblInfo.Caption := 'Scegli ' + LowerCase(Copy(lblDest.Caption, 1, Pos(' ', lblDest.Caption + ' ') - 1)) + '.';
    Exit;
  end;
  Dir := Dati.CartellaDoc(TipoScelto, Id, Modello);
  if (Trim(cbCategoria.Text) = '') or (Trim(edTitolo.Text) = '') then
  begin
    lblInfo.Caption := 'Cartella: ' + Dir;
    Exit;
  end;
  try
    Ver := Dati.ProssimaVersione(TipoScelto, Id, Modello, Trim(cbCategoria.Text), Trim(edTitolo.Text));
    if Trim(edFile.Text) <> '' then
      lblInfo.Caption := Format('Versione %d. Il file sara'' salvato come:'#13#10'%s',
        [Ver, TPath.Combine(Dir, Dati.NomeFileLibero(TipoScelto, Id, Modello, Trim(edFile.Text), Ver))])
    else
      lblInfo.Caption := Format('Versione %d. Cartella: %s', [Ver, Dir]);
  except
    on E: Exception do lblInfo.Caption := E.Message;
  end;
end;

procedure TfrmCarica.btnSfogliaClick(Sender: TObject);
begin
  if dlgFile.Execute then
    edFile.Text := dlgFile.FileName;      // OnChange aggiorna titolo e destinazione
end;

procedure TfrmCarica.btnOkClick(Sender: TObject);
var
  Id, Ver: Integer;
  Modello, Dest, Base: string;
begin
  if not Proprietario(Id, Modello) then
  begin
    ShowMessage(lblDest.Caption + ': scegli un valore dall''elenco.');
    cbDest.SetFocus;
    Exit;
  end;
  if not TFile.Exists(Trim(edFile.Text)) then
  begin
    ShowMessage('Scegli un file esistente.');
    edFile.SetFocus;
    Exit;
  end;
  if Trim(cbCategoria.Text) = '' then
  begin
    ShowMessage('Indica la categoria.');
    cbCategoria.SetFocus;
    Exit;
  end;
  if Trim(edTitolo.Text) = '' then
  begin
    ShowMessage('Indica il titolo.');
    edTitolo.SetFocus;
    Exit;
  end;
  // Se manca la cartella principale (es. ...\docs\macchine) probabilmente il percorso in
  // WebAppQR.ini non e' quello giusto: meglio chiedere prima di crearla
  Base := Dati.CartellaTipo(TipoScelto);
  if not TDirectory.Exists(Base) and (MessageDlg('La cartella' + sLineBreak + Base + sLineBreak +
    'non esiste ancora. Verificare che sia quella usata da WebAppQR (' + Dati.OrigineCartelle +
    ').' + sLineBreak + sLineBreak + 'Crearla e caricare il documento?',
    mtWarning, [mbYes, mbNo], 0) <> mrYes) then
    Exit;

  Screen.Cursor := crHourGlass;
  try
    FNewId := Dati.CaricaDocumento(TipoScelto, Id, Modello, Trim(cbCategoria.Text),
      Trim(edTitolo.Text), edNote.Text, Trim(edFile.Text), chkPubblico.Checked, Ver, Dest);
  finally
    Screen.Cursor := crDefault;
  end;
  FMessaggio := Format('Documento caricato (versione %d):'#13#10'%s', [Ver, Dest]);
  ModalResult := mrOk;
end;

procedure TfrmCarica.SelezionaDestinazione(Tipo: TTipoDoc; Id: Integer; const Modello: string);
var
  I: Integer;
begin
  rgTipo.ItemIndex := Ord(Tipo);
  CaricaDestinazioni;
  for I := 0 to cbDest.Items.Count - 1 do
    if ((Tipo = tdModello) and SameText(cbDest.Items[I], Modello)) or
       ((Tipo <> tdModello) and (NativeInt(cbDest.Items.Objects[I]) = Id)) then
    begin
      cbDest.ItemIndex := I;
      Break;
    end;
  // modello del documento non piu' presente nelle macchine: lo si aggiunge per poterlo scegliere
  if (Tipo = tdModello) and (cbDest.ItemIndex < 0) then
    cbDest.ItemIndex := cbDest.Items.Add(Modello);
end;

class function TfrmCarica.Nuovo(AOwner: TComponent; out NewId: Integer; out Messaggio: string): Boolean;
var
  F: TfrmCarica;
begin
  F := TfrmCarica.Create(AOwner);
  try
    Result := F.ShowModal = mrOk;
    NewId := F.FNewId;
    Messaggio := F.FMessaggio;
  finally
    F.Free;
  end;
end;

class function TfrmCarica.NuovaVersione(AOwner: TComponent; Tipo: TTipoDoc; Id: Integer;
  const Modello, Categoria, Titolo: string; Pubblico: Boolean;
  out NewId: Integer; out Messaggio: string): Boolean;
var
  F: TfrmCarica;
begin
  F := TfrmCarica.Create(AOwner);
  try
    F.Caption := 'Nuova versione di: ' + Titolo;
    F.FNuovaVersione := True;
    F.SelezionaDestinazione(Tipo, Id, Modello);
    F.cbCategoria.Text := Categoria;
    F.edTitolo.Text := Titolo;
    F.chkPubblico.Checked := Pubblico;
    F.rgTipo.Enabled := False;
    F.cbDest.Enabled := False;
    F.btnCercaDest.Enabled := False;
    F.cbCategoria.Enabled := False;
    F.edTitolo.Enabled := False;
    F.AggiornaInfo(nil);
    Result := F.ShowModal = mrOk;
    NewId := F.FNewId;
    Messaggio := F.FMessaggio;
  finally
    F.Free;
  end;
end;

end.
