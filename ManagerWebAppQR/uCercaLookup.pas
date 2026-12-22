unit uCercaLookup;

{ Scelta del valore di un campo lookup (es. il cliente di una macchina) con ricerca mentre
  si scrive. Il testo viene cercato in tutta la stringa, non solo all'inizio, senza badare
  a maiuscole/minuscole; con piu' parole devono esserci tutte, in qualsiasi ordine
  (es. "ross offic" trova "Officine Rossi").
  Si apre da TfrScheda: pulsante "..." della cella, doppio clic o scrivendo nella cella;
  da TfrmCarica (ScegliDaElenco) per la casella cliente/matricola/modello. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Data.DB;

type
  TfrmCercaLookup = class(TForm)
    pnlCerca: TPanel;
    edCerca: TEdit;
    lstValori: TListBox;
    pnlFondo: TPanel;
    lblConteggio: TLabel;
    btnOk: TButton;
    btnAnnulla: TButton;
    procedure edCercaChange(Sender: TObject);
    procedure edCercaKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lstValoriDblClick(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
  private
    FIds: TArray<Variant>;
    FTesti: TArray<string>;       // in minuscolo, per la ricerca
    FNomi: TArray<string>;
    FNullabile: Boolean;
    FCorrente: Variant;
    procedure Carica(Campo: TField);
    procedure CaricaVoci(Voci: TStrings);
    procedure Filtra;
    function IdScelto: Variant;
    { Testo iniziale, posizione sotto Rett e ShowModal }
    function Mostra(const Rett: TRect; const Iniziale: string): Boolean;
  public
    { Mostra l'elenco sotto la cella Rett (coordinate schermo). Iniziale: testo gia' scritto
      nella cella; Corrente: valore attuale della chiave. True se l'utente ha scelto }
    class function Scegli(Campo: TField; const Rett: TRect; const Iniziale: string;
      const Corrente: Variant; out Id: Variant): Boolean;
    { Stessa ricerca su un elenco qualsiasi (es. Items di una TComboBox). Corrente e Indice
      sono posizioni in Voci (-1 = nessuna) }
    class function ScegliDaElenco(const Titolo: string; Voci: TStrings; const Rett: TRect;
      const Iniziale: string; Corrente: Integer; out Indice: Integer): Boolean;
  end;

implementation

{$R *.dfm}

const
  NESSUNO = -1;   // voce "(nessuno)": chiave a NULL

class function TfrmCercaLookup.Scegli(Campo: TField; const Rett: TRect; const Iniziale: string;
  const Corrente: Variant; out Id: Variant): Boolean;
var
  F: TfrmCercaLookup;
begin
  Id := Null;
  F := TfrmCercaLookup.Create(Application);
  try
    F.Caption := Campo.DisplayLabel;
    F.FCorrente := Corrente;
    F.Carica(Campo);
    Result := F.Mostra(Rett, Iniziale);
    if Result then
      Id := F.IdScelto;
  finally
    F.Free;
  end;
end;

class function TfrmCercaLookup.ScegliDaElenco(const Titolo: string; Voci: TStrings;
  const Rett: TRect; const Iniziale: string; Corrente: Integer; out Indice: Integer): Boolean;
var
  F: TfrmCercaLookup;
  V: Variant;
begin
  Indice := -1;
  F := TfrmCercaLookup.Create(Application);
  try
    F.Caption := Titolo;
    if Corrente >= 0 then
      F.FCorrente := Corrente
    else
      F.FCorrente := Null;
    F.CaricaVoci(Voci);
    Result := F.Mostra(Rett, Iniziale);
    if Result then
    begin
      V := F.IdScelto;
      Result := not VarIsNull(V);
      if Result then
        Indice := V;
    end;
  finally
    F.Free;
  end;
end;

function TfrmCercaLookup.Mostra(const Rett: TRect; const Iniziale: string): Boolean;
var
  Area: TRect;
begin
  edCerca.Text := Iniziale;       // fa partire Filtra
  edCerca.SelStart := Length(Iniziale);
  if Iniziale = '' then
    Filtra;

  // sotto la cella (o la casella), larga almeno quanto lei, dentro lo schermo
  Area := Screen.MonitorFromPoint(Rett.TopLeft).WorkareaRect;
  if Rett.Width > Width then
    Width := Rett.Width;
  if Width > Area.Width then
    Width := Area.Width;
  Left := Rett.Left;
  Top := Rett.Bottom;
  if Left + Width > Area.Right then
    Left := Area.Right - Width;
  if Left < Area.Left then
    Left := Area.Left;
  if Top + Height > Area.Bottom then
    Top := Rett.Top - Height;
  if Top < Area.Top then
    Top := Area.Top;

  Result := ShowModal = mrOk;
end;

// l'"id" di ogni voce e' la sua posizione nell'elenco
procedure TfrmCercaLookup.CaricaVoci(Voci: TStrings);
var
  I: Integer;
begin
  FNullabile := False;
  SetLength(FIds, Voci.Count);
  SetLength(FNomi, Voci.Count);
  SetLength(FTesti, Voci.Count);
  for I := 0 to Voci.Count - 1 do
  begin
    FIds[I] := I;
    FNomi[I] := Voci[I];
    FTesti[I] := AnsiLowerCase(Voci[I]);
  end;
end;

procedure TfrmCercaLookup.Carica(Campo: TField);
var
  D: TDataSet;
  K, R: TField;
  N: Integer;
begin
  FNullabile := not Campo.DataSet.FieldByName(Campo.KeyFields).Required;
  D := Campo.LookupDataSet;
  if not D.Active then
    D.Open;
  K := D.FieldByName(Campo.LookupKeyFields);
  R := D.FieldByName(Campo.LookupResultField);
  SetLength(FIds, D.RecordCount);
  SetLength(FNomi, D.RecordCount);
  SetLength(FTesti, D.RecordCount);
  N := 0;
  D.DisableControls;
  try
    D.First;
    while not D.Eof do
    begin
      if N >= Length(FIds) then
      begin
        SetLength(FIds, N + 64);
        SetLength(FNomi, N + 64);
        SetLength(FTesti, N + 64);
      end;
      FIds[N] := K.Value;
      FNomi[N] := R.DisplayText;
      FTesti[N] := AnsiLowerCase(FNomi[N]);
      Inc(N);
      D.Next;
    end;
  finally
    D.EnableControls;
  end;
  SetLength(FIds, N);
  SetLength(FNomi, N);
  SetLength(FTesti, N);
end;

procedure TfrmCercaLookup.Filtra;
var
  Parole: TArray<string>;
  P: string;
  I, Sel: Integer;
  Ok: Boolean;
begin
  Parole := AnsiLowerCase(Trim(edCerca.Text)).Split([' '], TStringSplitOptions.ExcludeEmpty);
  Sel := -1;
  lstValori.Items.BeginUpdate;
  try
    lstValori.Items.Clear;
    if FNullabile and (Length(Parole) = 0) then
      lstValori.Items.AddObject('(nessuno)', TObject(NativeInt(NESSUNO)));
    for I := 0 to High(FIds) do
    begin
      Ok := True;
      for P in Parole do
        if Pos(P, FTesti[I]) = 0 then
        begin
          Ok := False;
          Break;
        end;
      if not Ok then
        Continue;
      lstValori.Items.AddObject(FNomi[I], TObject(NativeInt(I)));
      if (Sel < 0) and not VarIsNull(FCorrente) and not VarIsEmpty(FCorrente) and
        (VarCompareValue(FIds[I], FCorrente) = vrEqual) then
        Sel := lstValori.Items.Count - 1;
    end;
  finally
    lstValori.Items.EndUpdate;
  end;
  // con un filtro scritto si propone il primo trovato, senza filtro il valore attuale
  if (Sel < 0) or (Length(Parole) > 0) then
    Sel := 0;
  if lstValori.Items.Count = 0 then
    Sel := -1;
  lstValori.ItemIndex := Sel;
  lblConteggio.Caption := Format('%d di %d', [lstValori.Items.Count -
    Ord(FNullabile and (Length(Parole) = 0)), Length(FIds)]);
  btnOk.Enabled := Sel >= 0;
end;

function TfrmCercaLookup.IdScelto: Variant;
var
  I: NativeInt;
begin
  Result := Null;
  if lstValori.ItemIndex < 0 then
    Exit;
  I := NativeInt(lstValori.Items.Objects[lstValori.ItemIndex]);
  if I <> NESSUNO then
    Result := FIds[I];
end;

procedure TfrmCercaLookup.edCercaChange(Sender: TObject);
begin
  Filtra;
end;

// le frecce e pagina su/giu' scorrono l'elenco restando nella casella di ricerca
procedure TfrmCercaLookup.edCercaKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  I, Pagina: Integer;
begin
  if lstValori.Items.Count = 0 then
    Exit;
  Pagina := lstValori.ClientHeight div lstValori.ItemHeight;
  I := lstValori.ItemIndex;
  case Key of
    VK_DOWN:  Inc(I);
    VK_UP:    Dec(I);
    VK_NEXT:  Inc(I, Pagina);
    VK_PRIOR: Dec(I, Pagina);
  else
    Exit;
  end;
  if I < 0 then
    I := 0;
  if I >= lstValori.Items.Count then
    I := lstValori.Items.Count - 1;
  lstValori.ItemIndex := I;
  btnOk.Enabled := True;
  Key := 0;
end;

procedure TfrmCercaLookup.lstValoriDblClick(Sender: TObject);
begin
  btnOk.Click;
end;

procedure TfrmCercaLookup.btnOkClick(Sender: TObject);
begin
  if lstValori.ItemIndex >= 0 then
    ModalResult := mrOk;
end;

end.
