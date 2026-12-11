unit uReport;

(* Costruisce un PDF da un modello JSON + file lingua JSON + record della query.

  Segnaposto nei testi del modello:
    {{campo}}   valore della colonna "campo" del record (formattato per la lingua)
    {{t:chiave}} testo tradotto dal file lingua
    {{data}}    data odierna nel formato della lingua

  Elementi del modello (coordinate in punti, A4 = 595 x 842, origine in alto a sinistra;
  gli elementi sono disegnati nell'ordine: il primo sta sotto a tutti):
    text   x, y, size, bold, text, width (a capo), align (left|center|right), color (#RRGGBB)
    line   x1, y1, x2, y2, w (spessore), color
    rect   x, y, w, h, lineWidth, stroke (#RRGGBB bordo), fill (#RRGGBB riempimento)
    image  file (in templates\img\, JPG o PNG), x, y, w, h (0 = proporzionale)
    fields x, y, size, labelWidth, valueWidth, step, columns (opzionale: ["matricola", ...]) *)

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.StrUtils,
  System.Math, Data.DB, uPdfLite;

type
  TReportBuilder = class
  private
    FTplDir: string;
    FTpl, FLang, FDef: TJSONObject;
    FElements: TJSONArray;
    FFmt: TFormatSettings;
    FDateFmt: string;
    FDepth: Integer;
    function Tr(const Key: string): string;
    function Resolve(const Key: string; DS: TDataSet): string;
    function Expand(const S: string; DS: TDataSet): string;
    function FormatValue(F: TField): string;
    procedure Draw(Pdf: TPdfLite; El: TJSONObject; DS: TDataSet);
  public
    { TplDir: cartella modelli. TemplateName: es. 'scheda' -> scheda.json
      Lang: lingua richiesta (es. 'en'); DefLang: lingua di riserva (es. 'it') }
    constructor Create(const TplDir, TemplateName, Lang, DefLang: string);
    destructor Destroy; override;
    { Una pagina per ogni record del dataset }
    procedure Render(DS: TDataSet; Output: TStream);
  end;

implementation

function SafeName(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if CharInSet(C, ['a'..'z', 'A'..'Z', '0'..'9', '_', '-']) then
      Result := Result + C;
end;

function LoadObj(const FileName: string): TJSONObject;
var
  V: TJSONValue;
begin
  Result := nil;
  if not TFile.Exists(FileName) then Exit;
  V := TJSONObject.ParseJSONValue(TFile.ReadAllText(FileName, TEncoding.UTF8));
  if V is TJSONObject then
    Result := TJSONObject(V)
  else
    V.Free;
end;

function JStr(O: TJSONObject; const K, D: string): string;
begin
  if not O.TryGetValue<string>(K, Result) then Result := D;
end;

function JNum(O: TJSONObject; const K: string; D: Double): Double;
begin
  if not O.TryGetValue<Double>(K, Result) then Result := D;
end;

function JBool(O: TJSONObject; const K: string; D: Boolean): Boolean;
begin
  if not O.TryGetValue<Boolean>(K, Result) then Result := D;
end;

{ TReportBuilder }

constructor TReportBuilder.Create(const TplDir, TemplateName, Lang, DefLang: string);
var
  LangDir, LangName, S: string;
begin
  inherited Create;
  FTplDir := TplDir;
  FTpl := LoadObj(TPath.Combine(TplDir, SafeName(TemplateName) + '.json'));
  if FTpl = nil then
    raise Exception.Create('Modello non trovato: ' + TemplateName);
  if not FTpl.TryGetValue<TJSONArray>('elements', FElements) then
    raise Exception.Create('Il modello non contiene "elements"');

  LangDir := TPath.Combine(TplDir, 'lang');
  FDef := LoadObj(TPath.Combine(LangDir, SafeName(DefLang) + '.json'));
  LangName := SafeName(Lang);
  if LangName = '' then LangName := SafeName(DefLang);
  FLang := LoadObj(TPath.Combine(LangDir, LangName + '.json'));

  // Formati numeri/date della lingua
  FFmt := TFormatSettings.Create('en-US');
  S := Tr('fmt.decimal');
  if S <> '' then FFmt.DecimalSeparator := S[1];
  FDateFmt := Tr('fmt.date');
  if FDateFmt = '' then FDateFmt := 'dd/mm/yyyy';
end;

destructor TReportBuilder.Destroy;
begin
  FTpl.Free;
  FLang.Free;
  FDef.Free;
  inherited;
end;

// Ricerca diretta della chiave: TryGetValue<T> interpreta il '.' come percorso
// ("f.matricola" = oggetto f -> campo matricola) e non troverebbe le chiavi con il punto
function LangValue(O: TJSONObject; const Key: string; out S: string): Boolean;
var
  V: TJSONValue;
begin
  Result := False;
  if O = nil then Exit;
  V := O.GetValue(Key);
  if V is TJSONString then
  begin
    S := V.Value;
    Result := True;
  end;
end;

function TReportBuilder.Tr(const Key: string): string;
begin
  if LangValue(FLang, Key, Result) then Exit;
  if LangValue(FDef, Key, Result) then Exit;
  Result := '';
end;

function TReportBuilder.FormatValue(F: TField): string;
begin
  if F.IsNull then Exit('');
  case F.DataType of
    ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftSingle, ftExtended:
      Result := FormatFloat('0.##', F.AsFloat, FFmt);
    ftDate:
      Result := FormatDateTime(FDateFmt, F.AsDateTime);
    ftDateTime, ftTimeStamp:
      Result := FormatDateTime(FDateFmt + ' hh:nn', F.AsDateTime);
    ftTime:
      Result := FormatDateTime('hh:nn:ss', F.AsDateTime);
    ftBoolean:
      if F.AsBoolean then Result := Tr('yes') else Result := Tr('no');
    ftBlob, ftGraphic:
      Result := '';
  else
    Result := F.AsString;
  end;
end;

function TReportBuilder.Resolve(const Key: string; DS: TDataSet): string;
var
  F: TField;
begin
  if StartsText('t:', Key) then
  begin
    Result := Tr(Copy(Key, 3, MaxInt));
    if Result = '' then
      Result := Copy(Key, 3, MaxInt)                    // chiave mancante: mostra la chiave
    else if FDepth < 3 then                             // le traduzioni possono contenere {{campo}}
    begin
      Inc(FDepth);
      try
        Result := Expand(Result, DS);
      finally
        Dec(FDepth);
      end;
    end;
  end
  else if SameText(Key, 'data') then
    Result := FormatDateTime(FDateFmt, Now)
  else
  begin
    F := DS.FindField(Key);
    if F <> nil then Result := FormatValue(F) else Result := '';
  end;
end;

function TReportBuilder.Expand(const S: string; DS: TDataSet): string;
var
  I, Q: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '{') and (I < Length(S)) and (S[I + 1] = '{') then
    begin
      Q := PosEx('}}', S, I + 2);
      if Q > 0 then
      begin
        Result := Result + Resolve(Trim(Copy(S, I + 2, Q - I - 2)), DS);
        I := Q + 2;
        Continue;
      end;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

function ParseAlign(const S: string): TPdfAlign;
begin
  if SameText(S, 'center') then Result := paCenter
  else if SameText(S, 'right') then Result := paRight
  else Result := paLeft;
end;

procedure TReportBuilder.Draw(Pdf: TPdfLite; El: TJSONObject; DS: TDataSet);
var
  Typ, Lbl: string;
  X, Y, Size, Step, LabelW, ValueW: Double;
  F: TField;
  Cols: TJSONArray;
  V: TJSONValue;

  procedure DrawField(Fld: TField);
  var
    N: Integer;
  begin
    Lbl := Tr('f.' + LowerCase(Fld.FieldName));
    if Lbl = '' then Lbl := Fld.FieldName;
    Pdf.Text(X, Y, Size, True, Lbl, LabelW - 8);
    N := Pdf.Text(X + LabelW, Y, Size, False, FormatValue(Fld), ValueW);
    Y := Y + Max(Step, N * Size * 1.2 + 4);
  end;

begin
  Typ := JStr(El, 'type', '');
  X := JNum(El, 'x', 0);
  Y := JNum(El, 'y', 0);
  Size := JNum(El, 'size', 11);

  if Typ = 'text' then
    Pdf.Text(X, Y, Size, JBool(El, 'bold', False),
      Expand(JStr(El, 'text', ''), DS), JNum(El, 'width', 0),
      ParseAlign(JStr(El, 'align', 'left')), JStr(El, 'color', ''))

  else if Typ = 'line' then
    Pdf.Line(JNum(El, 'x1', 0), JNum(El, 'y1', 0), JNum(El, 'x2', 0),
      JNum(El, 'y2', 0), JNum(El, 'w', 1), JStr(El, 'color', ''))

  else if Typ = 'rect' then
    Pdf.Rect(X, Y, JNum(El, 'w', 0), JNum(El, 'h', 0), JNum(El, 'lineWidth', 1),
      JStr(El, 'stroke', ''), JStr(El, 'fill', ''))

  else if Typ = 'image' then
    // solo il nome del file: le immagini stanno sempre in templates\img\
    Pdf.Image(TPath.Combine(TPath.Combine(FTplDir, 'img'),
      TPath.GetFileName(JStr(El, 'file', ''))), X, Y, JNum(El, 'w', 0), JNum(El, 'h', 0))

  else if Typ = 'fields' then
  begin
    // Etichetta tradotta (f.<colonna>) + valore: le colonne indicate in "columns",
    // oppure tutte le colonne del record
    Step := JNum(El, 'step', 18);
    LabelW := JNum(El, 'labelWidth', 150);
    ValueW := JNum(El, 'valueWidth', 300);
    if El.TryGetValue<TJSONArray>('columns', Cols) then
    begin
      for V in Cols do
      begin
        F := DS.FindField(V.Value);
        if F <> nil then DrawField(F);
      end;
    end
    else
      for F in DS.Fields do
        if not (F.DataType in [ftBlob, ftGraphic]) then
          DrawField(F);
  end;
end;

procedure TReportBuilder.Render(DS: TDataSet; Output: TStream);
var
  Pdf: TPdfLite;
  V: TJSONValue;
begin
  Pdf := TPdfLite.Create;
  try
    DS.First;
    while not DS.Eof do
    begin
      Pdf.NewPage;
      for V in FElements do
        if V is TJSONObject then
          Draw(Pdf, TJSONObject(V), DS);
      DS.Next;
    end;
    Pdf.SaveToStream(Output);
  finally
    Pdf.Free;
  end;
end;

end.
