unit uFrScheda;

{ Frame con la griglia modificabile di una tabella: barra con navigatore, ricerca, griglia.
  La tabella si sceglie a runtime con Apri (es. frClienti.Apri('clienti', 'nome', [], [])).
  TfrDocumenti (uFrDocumenti) eredita da questo frame. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCtrls,
  Vcl.Grids, Vcl.DBGrids, Data.DB,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error,
  FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  uDati, uCercaLookup, Vcl.Buttons, Winapi.Messages;

type
  TLookup = record
    Campo, Tabella, Risultato, Etichetta: string;   // Campo = chiave esterna, verso Tabella.id
  end;

  TfrScheda = class(TFrame)
    Barra: TPanel;
    Nav: TDBNavigator;
    btnAggiorna: TButton;
    pnlCerca: TPanel;
    lblCerca: TLabel;
    edCerca: TEdit;
    Grid: TDBGrid;
    Q: TFDQuery;
    DS: TDataSource;
    procedure btnAggiornaClick(Sender: TObject);
    procedure edCercaChange(Sender: TObject);
    procedure QNewRecord(DataSet: TDataSet);
    procedure QFilterRecord(DataSet: TDataSet; var Accept: Boolean);
    procedure GridEditButtonClick(Sender: TObject);
    procedure GridDblClick(Sender: TObject);
    procedure GridKeyPress(Sender: TObject; var Key: Char);
    procedure GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FDefault: TStringList;        // valori predefiniti delle colonne (INFORMATION_SCHEMA)
    procedure LeggiDefault;
    { Colonne della griglia per i campi visibili; sui lookup il pulsante "..." }
    procedure CreaColonne;
    { Campo lookup della cella corrente, nil se la colonna non e' un lookup }
    function CampoLookup: TField;
    { Finestra di ricerca per il lookup della cella corrente }
    procedure ScegliLookup(const Iniziale: string);
  protected
    FTabella: string;
    { Il record passa il filtro? Base: il testo di "Cerca" in una colonna visibile }
    function Accetta(DataSet: TDataSet): Boolean; virtual;
    function FiltroAttivo: Boolean; virtual;
    { Un campo per colonna della query (servono campi persistenti per lookup e calcolati) }
    procedure CreaCampi;
    { Si'/No per i booleani, formato date, larghezza massima delle colonne di testo }
    procedure FormattaCampi;
  public
    destructor Destroy; override;
    { Collega il frame alla tabella. Lookups: chiavi esterne mostrate come nome (nella
      griglia si scelgono con la ricerca di uCercaLookup); Nascosti: colonne da non mostrare }
    procedure Apri(const Tabella, OrderBy: string; const Lookups: array of TLookup;
      const Nascosti: array of string);
    procedure Ricarica; virtual;
    procedure Salva;
    { Pulsante in piu' nella barra, dopo quelli presenti }
    function AggiungiPulsante(const Testo: string; Larghezza: Integer; Click: TNotifyEvent): TButton;
    property Tabella: string read FTabella;
  end;

function Lookup(const Campo, Tabella, Risultato, Etichetta: string): TLookup;

implementation

{$R *.dfm}

function Lookup(const Campo, Tabella, Risultato, Etichetta: string): TLookup;
begin
  Result.Campo := Campo;
  Result.Tabella := Tabella;
  Result.Risultato := Risultato;
  Result.Etichetta := Etichetta;
end;

destructor TfrScheda.Destroy;
begin
  FDefault.Free;
  inherited;          // Q, DS, griglia e campi sono componenti del frame: li libera lui
end;

procedure TfrScheda.Apri(const Tabella, OrderBy: string; const Lookups: array of TLookup;
  const Nascosti: array of string);
var
  L: TLookup;
  F, K: TField;
  N: string;
begin
  FTabella := Tabella;
  LeggiDefault;

  Q.Close;
  Q.Connection := Dati.Conn;
  Q.SQL.Text := 'SELECT * FROM ' + Tabella + ' ORDER BY ' + OrderBy;
  Q.UpdateOptions.UpdateTableName := Tabella;
  CreaCampi;
  for L in Lookups do
  begin
    K := Q.FieldByName(L.Campo);
    F := TWideStringField.Create(Q);
    F.FieldName := L.Campo + '_lookup';
    F.DisplayLabel := L.Etichetta;
    F.FieldKind := fkLookup;
    F.KeyFields := L.Campo;
    F.LookupDataSet := Dati.LookupDataSet(L.Tabella, L.Risultato);
    F.LookupKeyFields := 'id';
    F.LookupResultField := L.Risultato;
    F.Size := 150;
    F.DisplayWidth := 30;
    F.DataSet := Q;
    F.Index := K.Index;
    K.Visible := False;
  end;
  for N in Nascosti do
    Q.FieldByName(N).Visible := False;
  FormattaCampi;
  Q.Open;
  if Length(Lookups) > 0 then
    CreaColonne;
end;

type
  TGridAccess = class(TDBGrid);   // per Col/Row (protetti) della cella corrente

procedure TfrScheda.CreaColonne;
var
  F: TField;
  C: TColumn;
begin
  // colonne "persistenti" (create qui): a differenza di quelle automatiche restano anche
  // dopo Close/Open e si puo' impostare ButtonStyle. Il pulsante "..." sostituisce la
  // tendina standard della DBGrid, che cerca solo per iniziale
  Grid.Columns.BeginUpdate;
  try
    Grid.Columns.Clear;
    for F in Q.Fields do
      if F.Visible then
      begin
        C := Grid.Columns.Add;
        C.FieldName := F.FieldName;
        if F.FieldKind = fkLookup then
          C.ButtonStyle := cbsEllipsis;
      end;
  finally
    Grid.Columns.EndUpdate;
  end;
end;

function TfrScheda.CampoLookup: TField;
begin
  Result := Grid.SelectedField;
  if (Result <> nil) and (Result.FieldKind <> fkLookup) then
    Result := nil;
end;

procedure TfrScheda.ScegliLookup(const Iniziale: string);
var
  F, K: TField;
  R: TRect;
  Id: Variant;
begin
  F := CampoLookup;
  if (F = nil) or Grid.ReadOnly or not Q.CanModify then
     Exit;
  K := Q.FieldByName(F.KeyFields);
  R := TGridAccess(Grid).CellRect(TGridAccess(Grid).Col, TGridAccess(Grid).Row);
  R.TopLeft := Grid.ClientToScreen(R.TopLeft);
  R.BottomRight := Grid.ClientToScreen(R.BottomRight);
  if not TfrmCercaLookup.Scegli(F, R, Iniziale, K.Value, Id) then
    Exit;
  Grid.EditorMode := False;
  if not (Q.State in dsEditModes) then
    Q.Edit;
  K.Value := Id;                    // il campo lookup si aggiorna da solo
end;

procedure TfrScheda.GridEditButtonClick(Sender: TObject);
begin
  ScegliLookup('');
end;

procedure TfrScheda.GridDblClick(Sender: TObject);
begin
  if CampoLookup <> nil then
    ScegliLookup('');
end;

// scrivendo in una cella lookup si apre la ricerca con il testo gia' digitato
procedure TfrScheda.GridKeyPress(Sender: TObject; var Key: Char);
var
  S: string;
begin
  if (CampoLookup = nil) or (Key < ' ') then
    Exit;
  S := Key;
  Key := #0;
  ScegliLookup(S);
end;

// F4 o Alt+Giu' come nelle caselle a tendina
procedure TfrScheda.GridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (CampoLookup <> nil) and ((Key = VK_F4) or ((Key = VK_DOWN) and (ssAlt in Shift))) then
  begin
    Key := 0;
    ScegliLookup('');
  end;
end;

procedure TfrScheda.LeggiDefault;
var
  D: TFDQuery;
begin
  if FDefault = nil then
    FDefault := TStringList.Create;
  FDefault.Clear;
  D := Dati.NewQuery('SELECT COLUMN_NAME, COLUMN_DEFAULT FROM INFORMATION_SCHEMA.COLUMNS ' +
    'WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = :t AND COLUMN_DEFAULT IS NOT NULL');
  try
    D.ParamByName('t').AsString := FTabella;
    D.Open;
    while not D.Eof do
    begin
      FDefault.Add(D.Fields[0].AsString + '=' + D.Fields[1].AsString);
      D.Next;
    end;
  finally
    D.Free;
  end;
end;

procedure TfrScheda.CreaCampi;
var
  I: Integer;
begin
  Q.Fields.Clear;
  Q.FieldDefs.Update;
  for I := 0 to Q.FieldDefs.Count - 1 do
    Q.FieldDefs[I].CreateField(Q);
end;

procedure TfrScheda.FormattaCampi;
var
  F: TField;
begin
  for F in Q.Fields do
  begin
    if F is TBooleanField then
      TBooleanField(F).DisplayValues := 'Sì;No';
    if ((F is TStringField) or (F is TWideStringField)) and (F.DisplayWidth > 40) then
      F.DisplayWidth := 40;
    if F is TDateTimeField then
      TDateTimeField(F).DisplayFormat := 'dd/mm/yyyy hh:nn';
    if F is TDateField then
      TDateField(F).DisplayFormat := 'dd/mm/yyyy';
  end;
end;

procedure TfrScheda.Salva;
begin
  if Q.State in dsEditModes then
    Q.Post;
end;

procedure TfrScheda.Ricarica;
var
  Id: Variant;
  K: TField;
begin
  if not Q.Active then
    Exit;
  Salva;
  K := Q.FindField('id');
  if (K <> nil) and not Q.IsEmpty then
    Id := K.Value
  else
    Id := Null;
  Q.DisableControls;
  try
    Q.Close;
    Q.Open;
    if not VarIsNull(Id) then
      Q.Locate('id', Id, []);
  finally
    Q.EnableControls;
  end;
end;

function TfrScheda.AggiungiPulsante(const Testo: string; Larghezza: Integer;
  Click: TNotifyEvent): TButton;
var
  X, I: Integer;
begin
  X := 6;
  for I := 0 to Barra.ControlCount - 1 do
    if Barra.Controls[I].Visible and (Barra.Controls[I].Left + Barra.Controls[I].Width + 6 > X) then
      X := Barra.Controls[I].Left + Barra.Controls[I].Width + 6;
  Result := TButton.Create(Self);
  Result.Parent := Barra;
  Result.SetBounds(X, btnAggiorna.Top, Larghezza, btnAggiorna.Height);
  Result.Caption := Testo;
  Result.OnClick := Click;
end;

procedure TfrScheda.btnAggiornaClick(Sender: TObject);
begin
  Ricarica;
end;

function TfrScheda.FiltroAttivo: Boolean;
begin
  Result := Trim(edCerca.Text) <> '';
end;

function TfrScheda.Accetta(DataSet: TDataSet): Boolean;
var
  F: TField;
  T: string;
begin
  T := LowerCase(Trim(edCerca.Text));
  Result := T = '';
  if Result then
    Exit;
  for F in DataSet.Fields do
    if F.Visible and (Pos(T, LowerCase(F.DisplayText)) > 0) then
      Exit(True);
end;

// usato anche dagli altri filtri dei frame derivati (es. tipo documento)
procedure TfrScheda.edCercaChange(Sender: TObject);
begin
  if not Q.Active then
    Exit;
  Salva;
  Q.Filtered := False;
  Q.Filtered := FiltroAttivo;
end;

procedure TfrScheda.QFilterRecord(DataSet: TDataSet; var Accept: Boolean);
begin
  Accept := Accetta(DataSet);
end;

// Valori predefiniti del database nel nuovo record: FireDAC altrimenti inserirebbe NULL
procedure TfrScheda.QNewRecord(DataSet: TDataSet);
var
  I: Integer;
  F: TField;
  V: string;
begin
  if FDefault <> nil then
    for I := 0 to FDefault.Count - 1 do
    begin
      F := DataSet.FindField(FDefault.Names[I]);
      if (F = nil) or F.ReadOnly or (F.DataType = ftAutoInc) then Continue;
      V := FDefault.ValueFromIndex[I];
      if SameText(V, 'CURRENT_TIMESTAMP') or SameText(V, 'now()') then
      begin
        if F is TDateTimeField then F.AsDateTime := Now;
      end
      else if F is TBooleanField then
        F.AsBoolean := V <> '0'
      else
        F.AsString := V;
    end;
  // nuovo utente: nessuna password valida finche' non si usa "Imposta password..."
  if SameText(FTabella, 'utenti') then
    DataSet.FieldByName('password_hash').AsString := '!';
end;

end.
