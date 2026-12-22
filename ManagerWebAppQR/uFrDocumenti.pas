unit uFrDocumenti;

{ Frame dei documenti: eredita da TfrScheda (griglia, ricerca) e aggiunge caricamento,
  nuova versione, eliminazione (record + file), apertura del file e della cartella.
  Nella griglia si modificano solo titolo, categoria, note e pubblico.

  Filtri a cascata: Tipo -> Modello -> Cliente -> Categoria -> Titolo -> Cerca.
  Ogni tendina propone solo i valori dei documenti che passano i filtri precedenti
  (es. scelto il modello, in Cliente restano solo i clienti con documenti di quel modello).

  Due viste: "Griglia" (modificabile) ed "Elenco" (TListView raggruppata per
  matricola / cliente / modello, con l'icona del tipo di file). }

interface

uses
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.Variants, System.Classes,
  System.IOUtils, System.UITypes, System.Generics.Collections, Vcl.Graphics, Vcl.Controls,
  Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCtrls, Vcl.Grids, Vcl.DBGrids,
  Vcl.ComCtrls, Vcl.ImgList, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error,
  FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  uDati, uFrScheda, Vcl.Buttons, Vcl.Mask, System.ImageList;

type
  TfrDocumenti = class(TfrScheda)
    btnCarica: TButton;
    btnNuovaVersione: TButton;
    btnElimina: TButton;
    btnApriFile: TButton;
    btnApriCartella: TButton;
    lblVista: TLabel;
    cbVista: TComboBox;
    lblTipo: TLabel;
    cbTipo: TComboBox;
    lblNota: TLabel;
    pnlFiltri: TPanel;
    lblModello: TLabel;
    cbModello: TComboBox;
    lblCliente: TLabel;
    cbCliente: TComboBox;
    lblCat: TLabel;
    cbCat: TComboBox;
    lblTitolo: TLabel;
    edTitolo: TEdit;
    btnAzzera: TButton;
    lblTrovati: TLabel;
    lvDoc: TListView;
    Splitter1: TSplitter;
    pnlDettaglio: TPanel;           // dettaglio del documento corrente (stesso DS della griglia)
    lblDTipo: TLabel;
    dbTipo: TDBEdit;
    lblDDi: TLabel;
    dbDi: TDBEdit;
    lblDModello: TLabel;
    dbModello: TDBEdit;
    lblDCliente: TLabel;
    dbCliente: TDBEdit;
    lblDCategoria: TLabel;
    dbCategoria: TDBEdit;
    lblDTitolo: TLabel;
    dbTitolo: TDBEdit;
    lblDVersione: TLabel;
    dbVersione: TDBEdit;
    chkPubblico: TDBCheckBox;
    lblDNote: TLabel;
    dbNote: TDBEdit;
    lblDFile: TLabel;
    dbFile: TDBEdit;
    lblDSuDisco: TLabel;
    dbSuDisco: TDBEdit;
    lblDDimensione: TLabel;
    dbDimensione: TDBEdit;
    lblDCaricatoIl: TLabel;
    dbCaricatoIl: TDBEdit;
    lblDCaricatoDa: TLabel;
    dbCaricatoDa: TDBEdit;
    lblDLegenda: TLabel;
    procedure btnCaricaClick(Sender: TObject);
    procedure btnNuovaVersioneClick(Sender: TObject);
    procedure btnEliminaClick(Sender: TObject);
    procedure btnApriFileClick(Sender: TObject);
    procedure btnApriCartellaClick(Sender: TObject);
    procedure QCalcFields(DataSet: TDataSet);
    procedure FiltroCambiato(Sender: TObject);
    procedure btnAzzeraClick(Sender: TObject);
    procedure cbVistaChange(Sender: TObject);
    procedure lvDocSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvDocCustomDrawItem(Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean);

  private
    FOnMessaggio: TGetStrProc;
    FAggiorno: Boolean;                    // evita rientri mentre si aggiornano filtri/elenco
    FIcone: TDictionary<string, Integer>;  // estensione -> indice nell'image list di sistema
    FImmagini: TImageList;
    procedure Messaggio(const S: string);
    procedure RicaricaSu(NewId: Integer);
    { Filtri: Stadio 0 tipo, 1 modello, 2 cliente, 3 categoria, 4 titolo, 5 cerca }
    function PassaStadio(DataSet: TDataSet; Stadio: Integer): Boolean;
    function PassaFino(DataSet: TDataSet; Stadi: Integer): Boolean;
    function ComboStadio(Stadio: Integer): TComboBox;
    { Testo su cui filtra la tendina: '' = nessun filtro ("(tutti)" o casella vuota).
      Vale sia per csDropDownList (voce scelta) sia per csDropDown (testo scritto) }
    function TestoFiltro(Cb: TComboBox): string;
    function Valore(DataSet: TDataSet; Stadio: Integer): string;
    { Ricostruisce le tendine dopo lo stadio Da (-1 = tutte) }
    procedure AggiornaCombo(Da: Integer);
    procedure ApplicaFiltri(Da: Integer);
    { Vista elenco }
    procedure AggiornaLista;
    procedure SelezionaInLista;
    function IconaFile(const NomeFile: string): Integer;
    function IdCorrente: Variant;
  protected
    function Accetta(DataSet: TDataSet): Boolean; override;
    function FiltroAttivo: Boolean; override;
  public
    destructor Destroy; override;
    { Collega il frame alla tabella documenti }
    procedure Prepara;
    procedure Ricarica; override;
    { Messaggi per la barra di stato della finestra }
    property OnMessaggio: TGetStrProc read FOnMessaggio write FOnMessaggio;
  end;

implementation

{$R *.dfm}

uses
  uCarica;

const
  VUOTO = '(vuoto)';
  TUTTI = '(tutti)';
  // campo di ogni stadio con tendina
  CAMPO_STADIO: array[1..3] of string = ('modello_rif', 'cliente', 'categoria');
  // colonne dell'elenco (SubItems)
  SI_SU_DISCO = 6;
  // campi tolti dalla griglia (si vedono nel dettaglio) ma su cui "Cerca" deve ancora cercare
  NASCOSTI_CERCA: array[0..4] of string = ('id', 'caricato_il' , 'macchina_id', 'cliente_id', 'modello'  );


destructor TfrDocumenti.Destroy;
begin
  FIcone.Free;
  inherited;
end;

procedure TfrDocumenti.Prepara;
var
  F: TField;
  Calc: TWideStringField;
  N: string;
  Info: TSHFileInfo;
begin
  FTabella := 'documenti';
  cbTipo.ItemIndex := 0;
  cbVista.ItemIndex := 0;

  // icone dei tipi di file: image list di sistema (condivisa, non va liberata)
  if FImmagini = nil then
  begin
    FImmagini := TImageList.Create(Self);
    FImmagini.ShareImages := True;
    {Passaggio fondamentale per evitare crash.
    Indica a Delphi che l'handle delle immagini è condiviso
    con il sistema operativo.
    In questo modo, quando FImmagini viene distrutta,
    Delphi non tenterà di cancellare la lista di icone di Windows
    dalla memoria (cosa che causerebbe gravi errori di sistema
    o la scomparsa delle icone in Windows).

    }
    FImmagini.Handle := SHGetFileInfo('', 0, Info, SizeOf(Info), SHGFI_SYSICONINDEX or SHGFI_SMALLICON);
    lvDoc.SmallImages := FImmagini;
    FIcone := TDictionary<string, Integer>.Create;
  end;

  Q.Close;
  Q.Connection := Dati.Conn;
  Q.SQL.Text :=
    'SELECT d.id, ' +
    '  CASE WHEN d.macchina_id IS NOT NULL THEN ''Matricola'' ' +
    '       WHEN d.modello IS NOT NULL THEN ''Modello'' ' +
    '       WHEN d.cliente_id IS NOT NULL THEN ''Cliente'' ELSE ''Comune'' END AS tipo, ' +
    '  CASE WHEN d.macchina_id IS NOT NULL THEN m.matricola ' +
    '       WHEN d.modello IS NOT NULL THEN d.modello ' +
    '       WHEN d.cliente_id IS NOT NULL THEN c.nome ELSE ''(tutti)'' END AS di, ' +
    '  COALESCE(d.modello, m.modello) AS modello_rif, ' +
    '  c.nome AS cliente, d.categoria, d.titolo, d.versione, d.pubblico, d.note_versione, ' +
    '  d.nome_file, d.dimensione, d.caricato_il, d.caricato_da, d.macchina_id, d.cliente_id, d.modello ' +
    'FROM documenti d ' +
    'LEFT JOIN macchine m ON m.id = d.macchina_id ' +
    'LEFT JOIN clienti c ON c.id = COALESCE(d.cliente_id, m.cliente_id) ' +
    'ORDER BY tipo, di, d.categoria, d.titolo, d.versione DESC';
  Q.UpdateOptions.UpdateTableName := 'documenti';
  Q.UpdateOptions.KeyFields := 'id';
  Q.UpdateOptions.EnableInsert := False;    // si inserisce solo con "Carica documento"
  Q.UpdateOptions.EnableDelete := False;    // si elimina con "Elimina" (cancella anche il file)
  CreaCampi;
  for F in Q.Fields do
    if Pos(';' + LowerCase(F.FieldName) + ';', ';categoria;titolo;pubblico;note_versione;') = 0 then
    begin
      F.ReadOnly := True;
      if SameText(F.FieldName, 'id') then
        F.ProviderFlags := [pfInWhere, pfInKey]
      else
        F.ProviderFlags := [];
    end;
//  Q.FieldByName('macchina_id').Visible := False;
//  Q.FieldByName('cliente_id').Visible := False;
//  Q.FieldByName('modello').Visible := False;
  Q.FieldByName('di').DisplayLabel := 'matricola / cliente / modello';
  Q.FieldByName('modello_rif').DisplayLabel := 'modello';
  Q.FieldByName('versione').DisplayLabel := 'ver.';
  if Q.FieldByName('dimensione') is TNumericField then
    TNumericField(Q.FieldByName('dimensione')).DisplayFormat := '#,##0';

  // il file c'e' davvero su disco, dove lo cerca l'app QR?
  Calc := TWideStringField.Create(Q);
  Calc.FieldName := 'su_disco';
  Calc.DisplayLabel := 'file su disco';
  Calc.FieldKind := fkCalculated;
  Calc.Size := 10;
  Calc.DataSet := Q;
  Calc.Index := Q.FieldByName('nome_file').Index + 1;

  // colonne tolte dalla griglia: restano nel pannello dettaglio e nella ricerca "Cerca"
  for N in NASCOSTI_CERCA do
    Q.FieldByName(N).Visible := False;
  FormattaCampi;
  Q.Open;
  ApplicaFiltri(-1);
end;

procedure TfrDocumenti.Ricarica;
begin
  inherited;
  ApplicaFiltri(-1);
end;

procedure TfrDocumenti.Messaggio(const S: string);
begin
  if Assigned(FOnMessaggio) then
    FOnMessaggio(StringReplace(S, sLineBreak, ' ', [rfReplaceAll]));
end;

procedure TfrDocumenti.RicaricaSu(NewId: Integer);
begin
  Ricarica;
  if NewId > 0 then
    Q.Locate('id', NewId, []);
  SelezionaInLista;
end;

function TfrDocumenti.IdCorrente: Variant;
begin
  if Q.Active and not Q.IsEmpty then
    Result := Q.FieldByName('id').Value
  else
    Result := Null;
end;

{ --- filtri --- }

function TfrDocumenti.ComboStadio(Stadio: Integer): TComboBox;
begin
  case Stadio of
    1: Result := cbModello;
    2: Result := cbCliente;
    3: Result := cbCat;
  else
    Result := nil;
  end;
end;

function TfrDocumenti.Valore(DataSet: TDataSet; Stadio: Integer): string;
begin
  Result := Trim(DataSet.FieldByName(CAMPO_STADIO[Stadio]).AsString);
  if Result = '' then
    Result := VUOTO;
end;

function TfrDocumenti.PassaStadio(DataSet: TDataSet; Stadio: Integer): Boolean;
var
  T, N: string;
begin
  case Stadio of
    0:
      Result := (cbTipo.ItemIndex <= 0) or SameText(DataSet.FieldByName('tipo').AsString, cbTipo.Text);
    1..3:
      begin
        T := TestoFiltro(ComboStadio(Stadio));
        if T = '' then
          Result := True
        else if ComboStadio(Stadio).Items.IndexOf(T) > 0 then
          // voce scelta dall'elenco: valore esatto (es. "cliente" non deve prendere "cliente inglese")
          Result := SameText(Valore(DataSet, Stadio), T)
        else
          // testo scritto a mano: basta che sia contenuto
          Result := Pos(AnsiLowerCase(T), AnsiLowerCase(Valore(DataSet, Stadio))) > 0;
      end;
    4:
      begin
        T := AnsiLowerCase(Trim(edTitolo.Text));
        Result := (T = '') or (Pos(T, AnsiLowerCase(DataSet.FieldByName('titolo').AsString)) > 0);
      end;
  else
    begin
      // "Cerca": testo in una colonna visibile qualsiasi o in quelle tolte dalla griglia
      Result := inherited Accetta(DataSet);
      if not Result then
      begin
        T := AnsiLowerCase(Trim(edCerca.Text));
        for N in NASCOSTI_CERCA do
          if Pos(T, AnsiLowerCase(DataSet.FieldByName(N).DisplayText)) > 0 then
            Exit(True);
      end;
    end;
  end;
end;

function TfrDocumenti.PassaFino(DataSet: TDataSet; Stadi: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to Stadi - 1 do
    if not PassaStadio(DataSet, I) then
      Exit(False);
  Result := True;
end;

function TfrDocumenti.Accetta(DataSet: TDataSet): Boolean;
begin
  Result := PassaFino(DataSet, 6);
end;

function TfrDocumenti.FiltroAttivo: Boolean;
begin
  Result := inherited FiltroAttivo or (cbTipo.ItemIndex > 0) or (TestoFiltro(cbModello) <> '') or
    (TestoFiltro(cbCliente) <> '') or (TestoFiltro(cbCat) <> '') or (Trim(edTitolo.Text) <> '');
end;

function TfrDocumenti.TestoFiltro(Cb: TComboBox): string;
begin
  if Cb.Style = csDropDownList then
  begin
    if Cb.ItemIndex > 0 then
      Result := Cb.Text
    else
      Result := '';
  end
  else
  begin
    // csDropDown: conta il testo nella casella; se e' una voce, ItemIndex lo dice, ma il
    // testo scritto a mano ha ItemIndex = -1
    Result := Trim(Cb.Text);
    if SameText(Result, TUTTI) then
      Result := '';
  end;
end;

// Una tendina alla volta, in ordine: i valori della successiva dipendono dalla scelta
// (eventualmente azzerata) della precedente. Chiamata con Q non filtrata.
procedure TfrDocumenti.AggiornaCombo(Da: Integer);
var
  K: Integer;
  Cb: TComboBox;
  Valori: TStringList;
  Scelto: string;
begin
  Valori := TStringList.Create;
  try
    Valori.Sorted := True;
    Valori.Duplicates := dupIgnore;
    Valori.CaseSensitive := False;
    for K := 1 to 3 do
    begin
      if K <= Da then
        Continue;
      Cb := ComboStadio(K);
      Scelto := TestoFiltro(Cb);
      Valori.Clear;
      Q.First;
      while not Q.Eof do
      begin
        if PassaFino(Q, K) then
          Valori.Add(Valore(Q, K));
        Q.Next;
      end;
      Cb.Items.BeginUpdate;
      try
        Cb.Items.Clear;
        Cb.Items.Add(TUTTI);
        Cb.Items.AddStrings(Valori);
      finally
        Cb.Items.EndUpdate;
      end;
      // la scelta resta se c'e' ancora, altrimenti "(tutti)"; in csDropDown il testo scritto
      // a mano (es. "rossi") resta com'e' anche se non e' una voce: e' un filtro "contiene"
      Cb.ItemIndex := Cb.Items.IndexOf(Scelto);
      if Cb.ItemIndex < 0 then
      begin
        if (Cb.Style = csDropDown) and (Scelto <> '') then
          Cb.Text := Scelto
        else
          Cb.ItemIndex := 0;
      end;
    end;
  finally
    Valori.Free;
  end;
end;

procedure TfrDocumenti.ApplicaFiltri(Da: Integer);
var
  Id: Variant;
begin
  if not Q.Active or FAggiorno then
    Exit;
  Salva;
  FAggiorno := True;
  Q.DisableControls;
  try
    Id := IdCorrente;
    Q.Filtered := False;
    AggiornaCombo(Da);
    Q.Filtered := FiltroAttivo;
    if not VarIsNull(Id) then
      Q.Locate('id', Id, []);
  finally
    Q.EnableControls;
    FAggiorno := False;
  end;
  lblTrovati.Caption := Format('%d documenti', [Q.RecordCount]);
  AggiornaLista;
end;

// stadio della tendina cambiata: si ricostruiscono solo quelle che vengono dopo
procedure TfrDocumenti.FiltroCambiato(Sender: TObject);
begin
  if Sender = cbTipo then
    ApplicaFiltri(0)
  else if Sender = cbModello then
    ApplicaFiltri(1)
  else if Sender = cbCliente then
    ApplicaFiltri(2)
  else
    ApplicaFiltri(3);     // categoria, titolo, cerca: nessuna tendina da ricostruire
end;

procedure TfrDocumenti.btnAzzeraClick(Sender: TObject);
begin
  FAggiorno := True;
  try
    cbTipo.ItemIndex := 0;
    cbModello.ItemIndex := 0;
    cbCliente.ItemIndex := 0;
    cbCat.ItemIndex := 0;
    edTitolo.Text := '';
    edCerca.Text := '';
  finally
    FAggiorno := False;
  end;
  ApplicaFiltri(-1);
end;

{ --- vista elenco --- }

procedure TfrDocumenti.cbVistaChange(Sender: TObject);
begin
  Salva;
  lvDoc.Visible := cbVista.ItemIndex = 1;
  Grid.Visible := not lvDoc.Visible;
  // dettaglio solo con la griglia; lo splitter va rimesso sopra il pannello quando ricompare
  pnlDettaglio.Visible := Grid.Visible;
  Splitter1.Visible := Grid.Visible;
  if Splitter1.Visible then
    Splitter1.Top := pnlDettaglio.Top - Splitter1.Height;
  lblNota.Visible := Grid.Visible;
  AggiornaLista;
end;

function TfrDocumenti.IconaFile(const NomeFile: string): Integer;
var
  Ext: string;
  Info: TSHFileInfo;
begin
  Ext := LowerCase(ExtractFileExt(NomeFile));
  if not FIcone.TryGetValue(Ext, Result) then
  begin
    // SHGFI_USEFILEATTRIBUTES: basta l'estensione, il file non deve esistere
    if SHGetFileInfo(PChar('x' + Ext), FILE_ATTRIBUTE_NORMAL, Info, SizeOf(Info),
      SHGFI_SYSICONINDEX or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES) <> 0 then
      Result := Info.iIcon
    else
      Result := -1;
    FIcone.Add(Ext, Result);
  end;
end;

procedure TfrDocumenti.AggiornaLista;
var
  Id: Variant;
  Chiave, UltimaChiave, Intest, Tipo, Di, Cliente, Modello: string;
  G: TListGroup;
  It: TListItem;
begin
  if not lvDoc.Visible or not Q.Active then
    Exit;
  FAggiorno := True;
  lvDoc.Items.BeginUpdate;
  Q.DisableControls;
  try
    Id := IdCorrente;
    lvDoc.Items.Clear;
    lvDoc.Groups.Clear;
    G := nil;
    UltimaChiave := #0;
    Q.First;
    while not Q.Eof do
    begin
      Tipo := Q.FieldByName('tipo').AsString;
      Di := Q.FieldByName('di').AsString;
      Chiave := Tipo + '|' + Di;
      if (G = nil) or (Chiave <> UltimaChiave) then
      begin
        UltimaChiave := Chiave;
        Cliente := Q.FieldByName('cliente').AsString;
        Modello := Q.FieldByName('modello_rif').AsString;
        if Tipo = 'Matricola' then
        begin
          Intest := 'Matricola ' + Di;
          if Modello <> '' then
            Intest := Intest + '  (' + Modello + ')';
          if Cliente <> '' then
            Intest := Intest + '  -  ' + Cliente;
        end
        else if Tipo = 'Comune' then
          Intest := 'Documenti per tutti'
        else
          Intest := Tipo + ' ' + Di;
        G := lvDoc.Groups.Add;
        G.Header := Intest;
        G.State := [lgsNormal, lgsCollapsible];
      end;
      It := lvDoc.Items.Add;
      It.Caption := Q.FieldByName('titolo').AsString;
      It.SubItems.Add(Q.FieldByName('versione').AsString);
      It.SubItems.Add(Q.FieldByName('categoria').AsString);
      It.SubItems.Add(Q.FieldByName('nome_file').AsString);
      It.SubItems.Add(Q.FieldByName('dimensione').DisplayText);
      It.SubItems.Add(Q.FieldByName('caricato_il').DisplayText);
      It.SubItems.Add(Q.FieldByName('pubblico').DisplayText);
      It.SubItems.Add(Q.FieldByName('su_disco').AsString);
      It.ImageIndex := IconaFile(Q.FieldByName('nome_file').AsString);
      It.GroupID := G.GroupID;
      It.Data := Pointer(NativeInt(Q.FieldByName('id').AsInteger));
      Q.Next;
    end;
    if not VarIsNull(Id) then
      Q.Locate('id', Id, []);
  finally
    Q.EnableControls;
    lvDoc.Items.EndUpdate;
    FAggiorno := False;
  end;
  SelezionaInLista;
end;

procedure TfrDocumenti.SelezionaInLista;
var
  I, Id: Integer;
begin
  if not lvDoc.Visible or Q.IsEmpty then
    Exit;
  Id := Q.FieldByName('id').AsInteger;
  FAggiorno := True;
  try
    for I := 0 to lvDoc.Items.Count - 1 do
      if NativeInt(lvDoc.Items[I].Data) = Id then
      begin
        lvDoc.Items[I].Selected := True;
        lvDoc.Items[I].Focused := True;
        lvDoc.Items[I].MakeVisible(False);
        Break;
      end;
  finally
    FAggiorno := False;
  end;
end;

// il documento scelto nell'elenco diventa il record corrente: i pulsanti agiscono su di lui
procedure TfrDocumenti.lvDocSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FAggiorno and (Item <> nil) then
    Q.Locate('id', Integer(NativeInt(Item.Data)), []);
end;

procedure TfrDocumenti.lvDocCustomDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if (Item.SubItems.Count > SI_SU_DISCO) and (Item.SubItems[SI_SU_DISCO] = 'MANCA') then
    Sender.Canvas.Font.Color := clRed;
end;

procedure TfrDocumenti.QCalcFields(DataSet: TDataSet);
begin
  if TFile.Exists(Dati.PercorsoDocumento(DataSet)) then
    DataSet.FieldByName('su_disco').AsString := 'Sì'
  else
    DataSet.FieldByName('su_disco').AsString := 'MANCA';
end;

{procedure TfrDocumenti.QFilterRecord(DataSet: TDataSet; var Accept: Boolean);
begin
  inherited;

end;

 --- pulsanti --- }

procedure TfrDocumenti.btnCaricaClick(Sender: TObject);
var
  Id: Integer;
  Msg: string;
begin
  Salva;
  if TfrmCarica.Nuovo(Self, Id, Msg) then
  begin
    RicaricaSu(Id);
    Messaggio(Msg);
  end;
end;

procedure TfrDocumenti.btnNuovaVersioneClick(Sender: TObject);
var
  Tipo: TTipoDoc;
  Id, NewId: Integer;
  Msg: string;
begin
  Salva;
  if Q.IsEmpty then Exit;
  Tipo := TipoDi(Q);
  case Tipo of
    tdMatricola: Id := Q.FieldByName('macchina_id').AsInteger;
    tdCliente:  Id := Q.FieldByName('cliente_id').AsInteger;
  else
    Id := 0;
  end;
  if TfrmCarica.NuovaVersione(Self, Tipo, Id, Q.FieldByName('modello').AsString,
    Q.FieldByName('categoria').AsString, Q.FieldByName('titolo').AsString,
    Q.FieldByName('pubblico').AsBoolean, NewId, Msg) then
  begin
    RicaricaSu(NewId);
    Messaggio(Msg);
  end;
end;

procedure TfrDocumenti.btnEliminaClick(Sender: TObject);
var
  Eliminato: string;
begin
  Salva;
  if Q.IsEmpty then Exit;
  if MessageDlg(Format('Eliminare il documento "%s" (versione %d, %s %s)?' + sLineBreak +
    sLineBreak + 'Viene cancellato anche il file:' + sLineBreak + '%s',
    [Q.FieldByName('titolo').AsString, Q.FieldByName('versione').AsInteger,
     Q.FieldByName('tipo').AsString, Q.FieldByName('di').AsString, Dati.PercorsoDocumento(Q)]),
    mtWarning, [mbYes, mbNo], 0, mbNo) <> mrYes then
    Exit;
  Dati.EliminaDocumento(Q.FieldByName('id').AsInteger, Eliminato);
  RicaricaSu(0);
  if Eliminato <> '' then
    Messaggio('Documento eliminato, file cancellato: ' + Eliminato)
  else
    Messaggio('Documento eliminato (il file non c''era o e'' usato da un altro documento)');
end;

procedure TfrDocumenti.btnApriFileClick(Sender: TObject);
var
  P: string;
begin
  if Q.IsEmpty then
    Exit;
  P := Dati.PercorsoDocumento(Q);
  if not TFile.Exists(P) then
    MessageDlg('File non trovato:' + sLineBreak + P, mtWarning, [mbOK], 0)
  else
    ShellExecute(Handle, 'open', PChar(P), nil, nil, SW_SHOWNORMAL);
end;

procedure TfrDocumenti.btnApriCartellaClick(Sender: TObject);
var
  P: string;
begin
  if Q.IsEmpty then Exit;
  P := Dati.PercorsoDocumento(Q);
  if TFile.Exists(P) then
    ShellExecute(Handle, nil, 'explorer.exe', PChar('/select,"' + P + '"'), nil, SW_SHOWNORMAL)
  else if TDirectory.Exists(ExtractFileDir(P)) then
    ShellExecute(Handle, 'open', PChar(ExtractFileDir(P)), nil, nil, SW_SHOWNORMAL)
  else
    MessageDlg('La cartella non esiste:' + sLineBreak + ExtractFileDir(P), mtWarning, [mbOK], 0);
end;

end.
