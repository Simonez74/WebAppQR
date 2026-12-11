unit uPdfLite;

{ Mini generatore PDF senza librerie esterne.
  - Pagine A4 (595 x 842 punti; 1 punto = 1/72 di pollice = 0,353 mm)
  - Coordinate con origine in ALTO a sinistra (Y cresce verso il basso)
  - Font standard Helvetica / Helvetica-Bold (non incorporati), codifica WinAnsi
    (cp1252): copre it, en, de, fr, es, pt ecc.
  - Testo con a capo automatico, allineamento sinistra/centro/destra, colore
  - Linee, rettangoli (bordo e/o riempimento)
  - Immagini JPEG (qualsiasi) e PNG a 8 bit non interlacciati, anche trasparenti
  Per alfabeti non latini (russo, cinese...) serve una libreria con font incorporati. }

interface

uses
  System.SysUtils, System.Classes, System.Math, System.ZLib, System.IOUtils,
  System.Generics.Collections;

type
  TPdfAlign = (paLeft, paCenter, paRight);

  TPdfImage = class
  public
    Name: string;           // nome della risorsa nel PDF: Im1, Im2...
    Width, Height: Integer; // pixel
    Bpc: Integer;           // bit per componente
    ColorSpace: string;
    Filter: string;
    Extra: string;          // voci aggiuntive del dizionario (es. /Decode)
    Data: TBytes;           // dati gia' compressi
    Alpha: TBytes;          // trasparenza (Flate, scala di grigi); vuoto se assente
  end;

  TPdfLite = class
  private
    FEnc: TEncoding;
    FFmt: TFormatSettings;
    FPages: TObjectList<TStringBuilder>;
    FCur: TStringBuilder;
    FImages: TObjectList<TPdfImage>;
    FImgByFile: TDictionary<string, TPdfImage>;
    function Num(V: Double): string;
    function Hex(const S: string): string;
    function ColorOp(const Color: string; Stroke: Boolean): string;
    function Wrap(const S: string; Size, MaxWidth: Double; Bold: Boolean): TArray<string>;
    function GetImage(const FileName: string): TPdfImage;
  public
    constructor Create;
    destructor Destroy; override;
    procedure NewPage;
    { Larghezza in punti del testo con il font standard }
    function TextWidth(const S: string; Size: Double; Bold: Boolean): Double;
    { Disegna testo. Y e' la linea di base della prima riga.
      MaxWidth > 0: va a capo entro quella larghezza (anche #10 manda a capo).
      Align: paCenter/paRight allineano dentro X..X+MaxWidth; con MaxWidth = 0
      dentro X..(595 - X), cioe' con margini uguali: paCenter = centro pagina.
      Color: '#RRGGBB' (vuoto = nero). Restituisce il numero di righe usate. }
    function Text(X, Y, Size: Double; Bold: Boolean; const S: string;
      MaxWidth: Double = 0; Align: TPdfAlign = paLeft; const Color: string = ''): Integer;
    procedure Line(X1, Y1, X2, Y2, W: Double; const Color: string = '');
    { Rettangolo con angolo in alto a sinistra in X,Y.
      Stroke/Fill '#RRGGBB'; Fill vuoto = solo bordo; Stroke vuoto con Fill = solo riempimento }
    procedure Rect(X, Y, W, H, LineW: Double; const Stroke, Fill: string);
    { Immagine JPEG o PNG con angolo in alto a sinistra in X,Y. Con W o H = 0 si
      mantengono le proporzioni (entrambi 0 = dimensione naturale a 96 dpi).
      Lo stesso file usato su piu' pagine viene incluso una sola volta. }
    procedure Image(const FileName: string; X, Y, W, H: Double);
    procedure SaveToStream(Output: TStream);
  end;

implementation

const
  PageW = 595;
  PageH = 842;

  // Larghezze (millesimi di em) di Helvetica e Helvetica-Bold, caratteri 32..126
  HelvW: array[32..126] of Word = (
    278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
    556, 556, 556, 556, 556, 556, 556, 556, 556, 556,
    278, 278, 584, 584, 584, 556, 1015,
    667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833,
    722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611,
    278, 278, 278, 469, 556, 333,
    556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833,
    556, 556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500,
    334, 260, 334, 584);
  HelvBW: array[32..126] of Word = (
    278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278,
    556, 556, 556, 556, 556, 556, 556, 556, 556, 556,
    333, 333, 584, 584, 584, 611, 975,
    722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833,
    722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611,
    333, 278, 333, 584, 556, 333,
    556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889,
    611, 611, 611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500,
    389, 280, 389, 584);
  // Caratteri cp1252 192..255 ricondotti alla lettera base per stimarne la larghezza
  Accents = 'AAAAAA?CEEEEIIII?NOOOOO?OUUUUY??aaaaaa?ceeeeiiii?nooooo?ouuuuy?y';

function CharWidth(C: Byte; Bold: Boolean): Integer;
begin
  if C >= 192 then
    C := Ord(Accents[C - 191])
  else if C in [145, 146] then      // apostrofi tipografici
    C := Ord('i')
  else if C = 151 then              // trattino lungo
    Exit(1000);
  if (C >= 32) and (C <= 126) then
  begin
    if Bold then Result := HelvBW[C] else Result := HelvW[C];
  end
  else
    Result := 556;
end;

function BytesToHex(const B: TBytes): string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  SB := TStringBuilder.Create(Length(B) * 2);
  try
    for I := 0 to High(B) do
      SB.Append(IntToHex(B[I], 2));
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

{ ---------- immagini ---------- }

function BE32(const B: TBytes; P: Integer): Integer;
begin
  Result := (B[P] shl 24) or (B[P + 1] shl 16) or (B[P + 2] shl 8) or B[P + 3];
end;

function Deflate(const Data: TBytes): TBytes;
var
  Dst: TBytesStream;
  Z: TZCompressionStream;
begin
  Dst := TBytesStream.Create;
  try
    Z := TZCompressionStream.Create(Dst);
    try
      if Length(Data) > 0 then Z.WriteBuffer(Data[0], Length(Data));
    finally
      Z.Free;                     // chiude il flusso compresso
    end;
    Result := Copy(Dst.Bytes, 0, Dst.Size);
  finally
    Dst.Free;
  end;
end;

procedure LoadJpeg(const B: TBytes; Img: TPdfImage);
var
  P, L: Integer;
  M: Byte;
  Adobe: Boolean;
begin
  // Il JPEG va nel PDF cosi' com'e' (/DCTDecode): basta leggere dimensioni e canali
  Adobe := False;
  P := 2;
  while P + 9 < Length(B) do
  begin
    if B[P] <> $FF then Break;
    M := B[P + 1];
    if M = $FF then begin Inc(P); Continue; end;
    if (M = $01) or ((M >= $D0) and (M <= $D8)) then begin Inc(P, 2); Continue; end;
    L := (B[P + 2] shl 8) or B[P + 3];
    if (M = $EE) and (TEncoding.ASCII.GetString(B, P + 4, 5) = 'Adobe') then
      Adobe := True;
    if (M >= $C0) and (M <= $CF) and not (M in [$C4, $C8, $CC]) then
    begin
      Img.Bpc := B[P + 4];
      Img.Height := (B[P + 5] shl 8) or B[P + 6];
      Img.Width := (B[P + 7] shl 8) or B[P + 8];
      case B[P + 9] of
        1: Img.ColorSpace := '/DeviceGray';
        3: Img.ColorSpace := '/DeviceRGB';
        4: begin
             Img.ColorSpace := '/DeviceCMYK';
             if Adobe then Img.Extra := ' /Decode [1 0 1 0 1 0 1 0]';  // CMYK di Photoshop
           end;
      else
        raise Exception.Create('JPEG con numero di canali non supportato');
      end;
      Img.Filter := '/DCTDecode';
      Img.Data := B;
      Exit;
    end;
    Inc(P, 2 + L);
  end;
  raise Exception.Create('JPEG non valido');
end;

function Paeth(A, B, C: Integer): Integer;
var
  P, PA, PB, PC: Integer;
begin
  P := A + B - C;
  PA := Abs(P - A);
  PB := Abs(P - B);
  PC := Abs(P - C);
  if (PA <= PB) and (PA <= PC) then Result := A
  else if PB <= PC then Result := B
  else Result := C;
end;

procedure LoadPng(const B: TBytes; Img: TPdfImage);
var
  P, Len, W, H, Depth, CT, Ch, NC, Bpp, Stride, X, Y, I, A, Bv, C, V: Integer;
  Interlaced: Boolean;
  Typ: string;
  Idat: TMemoryStream;
  Z: TZDecompressionStream;
  Raw, Pix, Col, Alpha, Pal: TBytes;
begin
  W := 0; H := 0; Depth := 0; CT := 0; Interlaced := False;
  Idat := TMemoryStream.Create;
  try
    // 1) blocchi del file: IHDR (dimensioni), PLTE (palette), IDAT (pixel compressi)
    P := 8;
    while P + 12 <= Length(B) do
    begin
      Len := BE32(B, P);
      if (Len < 0) or (P + 12 + Len > Length(B)) then Break;
      Typ := TEncoding.ASCII.GetString(B, P + 4, 4);
      if Typ = 'IHDR' then
      begin
        W := BE32(B, P + 8);
        H := BE32(B, P + 12);
        Depth := B[P + 16];
        CT := B[P + 17];
        Interlaced := B[P + 20] <> 0;
      end
      else if Typ = 'PLTE' then
        Pal := Copy(B, P + 8, Len)
      else if (Typ = 'IDAT') and (Len > 0) then
        Idat.WriteBuffer(B[P + 8], Len)
      else if Typ = 'IEND' then
        Break;
      Inc(P, 12 + Len);
    end;

    if (W <= 0) or (H <= 0) or (Idat.Size = 0) then
      raise Exception.Create('PNG non valido');
    if Interlaced then
      raise Exception.Create('PNG interlacciato non supportato: salvalo senza interlacciamento o in JPG');
    case CT of
      0: Ch := 1;   // grigio
      2: Ch := 3;   // RGB
      3: Ch := 1;   // palette
      4: Ch := 2;   // grigio + trasparenza
      6: Ch := 4;   // RGB + trasparenza
    else
      raise Exception.Create('PNG di tipo non supportato');
    end;
    if ((CT = 3) and (Depth > 8)) or ((CT <> 3) and (Depth <> 8)) then
      raise Exception.Create('PNG a ' + IntToStr(Depth) + ' bit non supportato: salvalo a 8 bit o in JPG');
    if (CT = 3) and (Length(Pal) < 3) then
      raise Exception.Create('PNG senza palette');

    Bpp := Max(1, Ch * Depth div 8);          // byte per pixel (per i filtri)
    Stride := (W * Ch * Depth + 7) div 8;     // byte per riga

    // 2) decompressione: ogni riga = 1 byte di filtro + Stride byte
    SetLength(Raw, H * (Stride + 1));
    Idat.Position := 0;
    Z := TZDecompressionStream.Create(Idat);
    try
      Z.ReadBuffer(Raw[0], Length(Raw));
    finally
      Z.Free;
    end;
  finally
    Idat.Free;
  end;

  // 3) toglie i filtri di riga del PNG
  SetLength(Pix, H * Stride);
  for Y := 0 to H - 1 do
    for X := 0 to Stride - 1 do
    begin
      if X >= Bpp then A := Pix[Y * Stride + X - Bpp] else A := 0;
      if Y > 0 then Bv := Pix[(Y - 1) * Stride + X] else Bv := 0;
      if (X >= Bpp) and (Y > 0) then C := Pix[(Y - 1) * Stride + X - Bpp] else C := 0;
      V := Raw[Y * (Stride + 1) + 1 + X];
      case Raw[Y * (Stride + 1)] of
        1: Inc(V, A);
        2: Inc(V, Bv);
        3: Inc(V, (A + Bv) shr 1);
        4: Inc(V, Paeth(A, Bv, C));
      end;
      Pix[Y * Stride + X] := V and $FF;
    end;

  // 4) separa colore e trasparenza (nel PDF la trasparenza e' una seconda immagine)
  if (CT = 4) or (CT = 6) then
  begin
    NC := Ch - 1;
    SetLength(Col, W * H * NC);
    SetLength(Alpha, W * H);
    for I := 0 to W * H - 1 do
    begin
      Move(Pix[I * Ch], Col[I * NC], NC);
      Alpha[I] := Pix[I * Ch + NC];
    end;
    Pix := Col;
    Img.Alpha := Deflate(Alpha);
  end;

  Img.Width := W;
  Img.Height := H;
  Img.Bpc := Depth;
  Img.Filter := '/FlateDecode';
  case CT of
    0, 4: Img.ColorSpace := '/DeviceGray';
    2, 6: Img.ColorSpace := '/DeviceRGB';
    3: Img.ColorSpace := '[/Indexed /DeviceRGB ' + IntToStr(Length(Pal) div 3 - 1) +
         ' <' + BytesToHex(Pal) + '>]';
  end;
  Img.Data := Deflate(Pix);
end;

{ ---------- TPdfLite ---------- }

constructor TPdfLite.Create;
begin
  inherited;
  FEnc := TEncoding.GetEncoding(1252);
  FFmt := TFormatSettings.Create('en-US');
  FPages := TObjectList<TStringBuilder>.Create(True);
  FImages := TObjectList<TPdfImage>.Create(True);
  FImgByFile := TDictionary<string, TPdfImage>.Create;
end;

destructor TPdfLite.Destroy;
begin
  FImgByFile.Free;
  FImages.Free;
  FPages.Free;
  FEnc.Free;
  inherited;
end;

function TPdfLite.Num(V: Double): string;
begin
  Result := FormatFloat('0.###', V, FFmt);
end;

function TPdfLite.Hex(const S: string): string;
begin
  Result := BytesToHex(FEnc.GetBytes(S));
end;

function TPdfLite.ColorOp(const Color: string; Stroke: Boolean): string;
var
  S: string;
  R, G, B: Integer;
begin
  // '#RRGGBB' -> "r g b rg" (riempimento/testo) o "r g b RG" (linee); default nero
  S := Color.Trim;
  if S.StartsWith('#') then Delete(S, 1, 1);
  if (Length(S) = 6) and TryStrToInt('$' + Copy(S, 1, 2), R) and
     TryStrToInt('$' + Copy(S, 3, 2), G) and TryStrToInt('$' + Copy(S, 5, 2), B) then
    Result := Num(R / 255) + ' ' + Num(G / 255) + ' ' + Num(B / 255)
  else
    Result := '0 0 0';
  if Stroke then Result := Result + ' RG' else Result := Result + ' rg';
end;

procedure TPdfLite.NewPage;
begin
  FCur := TStringBuilder.Create;
  FPages.Add(FCur);
end;

function TPdfLite.TextWidth(const S: string; Size: Double; Bold: Boolean): Double;
var
  B: TBytes;
  I, Sum: Integer;
begin
  B := FEnc.GetBytes(S);
  Sum := 0;
  for I := 0 to High(B) do
    Inc(Sum, CharWidth(B[I], Bold));
  Result := Sum * Size / 1000;
end;

function TPdfLite.Wrap(const S: string; Size, MaxWidth: Double; Bold: Boolean): TArray<string>;
var
  L: TList<string>;
  Par, Line, W: string;
begin
  L := TList<string>.Create;
  try
    for Par in S.Replace(#13, '').Split([#10]) do   // #10 (\n nel JSON) = a capo forzato
      if MaxWidth <= 0 then
        L.Add(Par)
      else
      begin
        Line := '';
        for W in Par.Split([' ']) do
          if Line = '' then
            Line := W
          else if TextWidth(Line + ' ' + W, Size, Bold) > MaxWidth then
          begin
            L.Add(Line);
            Line := W;
          end
          else
            Line := Line + ' ' + W;
        L.Add(Line);
      end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function TPdfLite.Text(X, Y, Size: Double; Bold: Boolean; const S: string;
  MaxWidth: Double; Align: TPdfAlign; const Color: string): Integer;
var
  Lines: TArray<string>;
  I: Integer;
  Font: string;
  Box, X0: Double;
begin
  if FCur = nil then NewPage;
  if Bold then Font := 'F2' else Font := 'F1';
  Lines := Wrap(S, Size, MaxWidth, Bold);
  if MaxWidth > 0 then Box := MaxWidth else Box := PageW - 2 * X;
  for I := 0 to High(Lines) do
  begin
    case Align of
      paCenter: X0 := X + (Box - TextWidth(Lines[I], Size, Bold)) / 2;
      paRight:  X0 := X + Box - TextWidth(Lines[I], Size, Bold);
    else
      X0 := X;
    end;
    FCur.Append('BT ' + ColorOp(Color, False) + ' /' + Font + ' ' + Num(Size) + ' Tf ' +
      Num(X0) + ' ' + Num(PageH - Y - I * Size * 1.2) + ' Td <' + Hex(Lines[I]) + '> Tj ET'#10);
  end;
  Result := Length(Lines);
end;

procedure TPdfLite.Line(X1, Y1, X2, Y2, W: Double; const Color: string);
begin
  if FCur = nil then NewPage;
  FCur.Append('q ' + ColorOp(Color, True) + ' ' + Num(W) + ' w ' + Num(X1) + ' ' +
    Num(PageH - Y1) + ' m ' + Num(X2) + ' ' + Num(PageH - Y2) + ' l S Q'#10);
end;

procedure TPdfLite.Rect(X, Y, W, H, LineW: Double; const Stroke, Fill: string);
var
  Op: string;
begin
  if FCur = nil then NewPage;
  if (Fill <> '') and (Stroke <> '') then Op := 'B'     // riempie e contorna
  else if Fill <> '' then Op := 'f'                     // solo riempimento
  else Op := 'S';                                       // solo bordo
  FCur.Append('q ' + Num(LineW) + ' w ' + ColorOp(Stroke, True) + ' ' +
    ColorOp(Fill, False) + ' ' + Num(X) + ' ' + Num(PageH - Y - H) + ' ' +
    Num(W) + ' ' + Num(H) + ' re ' + Op + ' Q'#10);
end;

function TPdfLite.GetImage(const FileName: string): TPdfImage;
var
  Key: string;
  B: TBytes;
begin
  Key := LowerCase(FileName);
  if FImgByFile.TryGetValue(Key, Result) then Exit;
  if not TFile.Exists(FileName) then
    raise Exception.Create('Immagine non trovata: ' + FileName);
  B := TFile.ReadAllBytes(FileName);
  Result := TPdfImage.Create;
  try
    if (Length(B) > 3) and (B[0] = $FF) and (B[1] = $D8) then
      LoadJpeg(B, Result)
    else if (Length(B) > 8) and (B[0] = $89) and (B[1] = Ord('P')) and (B[2] = Ord('N')) then
      LoadPng(B, Result)
    else
      raise Exception.Create('formato non supportato (usa JPG o PNG)');
  except
    on E: Exception do
    begin
      Result.Free;
      raise Exception.Create('Immagine ' + TPath.GetFileName(FileName) + ': ' + E.Message);
    end;
  end;
  Result.Name := 'Im' + IntToStr(FImages.Count + 1);
  FImages.Add(Result);
  FImgByFile.Add(Key, Result);
end;

procedure TPdfLite.Image(const FileName: string; X, Y, W, H: Double);
var
  Img: TPdfImage;
begin
  if FCur = nil then NewPage;
  Img := GetImage(FileName);
  if (W <= 0) and (H <= 0) then
  begin
    W := Img.Width * 0.75;              // pixel a 96 dpi -> punti
    H := Img.Height * 0.75;
  end
  else if W <= 0 then
    W := H * Img.Width / Img.Height
  else if H <= 0 then
    H := W * Img.Height / Img.Width;
  FCur.Append('q ' + Num(W) + ' 0 0 ' + Num(H) + ' ' + Num(X) + ' ' +
    Num(PageH - Y - H) + ' cm /' + Img.Name + ' Do Q'#10);
end;

procedure TPdfLite.SaveToStream(Output: TStream);
var
  Base, XrefPos: Int64;
  Offs: TArray<Int64>;
  ImgId, MaskId: TArray<Integer>;
  N, I, NextId, FirstPage, Total: Integer;
  Kids, XObj, S: string;
  Img: TPdfImage;

  procedure W(const Txt: string);
  var
    B: TBytes;
  begin
    B := TEncoding.ASCII.GetBytes(Txt);
    if Length(B) > 0 then Output.WriteBuffer(B[0], Length(B));
  end;

  procedure WB(const B: TBytes);
  begin
    if Length(B) > 0 then Output.WriteBuffer(B[0], Length(B));
  end;

  procedure StartObj(Id: Integer);
  begin
    Offs[Id] := Output.Position - Base;
    W(IntToStr(Id) + ' 0 obj'#10);
  end;

begin
  if FPages.Count = 0 then NewPage;   // un PDF deve avere almeno una pagina
  N := FPages.Count;

  // Numerazione oggetti: 1 catalogo, 2 pagine, 3-4 font, poi immagini (+ maschere),
  // poi per ogni pagina: pagina + contenuto
  NextId := 5;
  SetLength(ImgId, FImages.Count);
  SetLength(MaskId, FImages.Count);
  XObj := '';
  for I := 0 to FImages.Count - 1 do
  begin
    ImgId[I] := NextId; Inc(NextId);
    if Length(FImages[I].Alpha) > 0 then
    begin
      MaskId[I] := NextId; Inc(NextId);
    end
    else
      MaskId[I] := 0;
    XObj := XObj + '/' + FImages[I].Name + ' ' + IntToStr(ImgId[I]) + ' 0 R ';
  end;
  if XObj <> '' then XObj := ' /XObject << ' + XObj + '>>';
  FirstPage := NextId;
  Total := FirstPage + 2 * N - 1;
  SetLength(Offs, Total + 1);
  Base := Output.Position;

  W('%PDF-1.4'#10);
  StartObj(1); W('<< /Type /Catalog /Pages 2 0 R >>'#10'endobj'#10);

  Kids := '';
  for I := 0 to N - 1 do
    Kids := Kids + IntToStr(FirstPage + 2 * I) + ' 0 R ';
  StartObj(2); W('<< /Type /Pages /Kids [' + Kids + '] /Count ' + IntToStr(N) + ' >>'#10'endobj'#10);

  StartObj(3); W('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>'#10'endobj'#10);
  StartObj(4); W('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>'#10'endobj'#10);

  for I := 0 to FImages.Count - 1 do
  begin
    Img := FImages[I];
    StartObj(ImgId[I]);
    S := '<< /Type /XObject /Subtype /Image /Width ' + IntToStr(Img.Width) +
      ' /Height ' + IntToStr(Img.Height) + ' /ColorSpace ' + Img.ColorSpace +
      ' /BitsPerComponent ' + IntToStr(Img.Bpc) + ' /Filter ' + Img.Filter + Img.Extra;
    if MaskId[I] > 0 then S := S + ' /SMask ' + IntToStr(MaskId[I]) + ' 0 R';
    W(S + ' /Length ' + IntToStr(Length(Img.Data)) + ' >>'#10'stream'#10);
    WB(Img.Data);
    W(#10'endstream'#10'endobj'#10);
    if MaskId[I] > 0 then
    begin
      StartObj(MaskId[I]);
      W('<< /Type /XObject /Subtype /Image /Width ' + IntToStr(Img.Width) +
        ' /Height ' + IntToStr(Img.Height) + ' /ColorSpace /DeviceGray' +
        ' /BitsPerComponent 8 /Filter /FlateDecode /Length ' + IntToStr(Length(Img.Alpha)) +
        ' >>'#10'stream'#10);
      WB(Img.Alpha);
      W(#10'endstream'#10'endobj'#10);
    end;
  end;

  for I := 0 to N - 1 do
  begin
    StartObj(FirstPage + 2 * I);
    W('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + IntToStr(PageW) + ' ' + IntToStr(PageH) + '] ' +
      '/Resources << /Font << /F1 3 0 R /F2 4 0 R >>' + XObj + ' >> /Contents ' +
      IntToStr(FirstPage + 2 * I + 1) + ' 0 R >>'#10'endobj'#10);

    S := FPages[I].ToString;
    StartObj(FirstPage + 2 * I + 1);
    W('<< /Length ' + IntToStr(Length(TEncoding.ASCII.GetBytes(S))) + ' >>'#10'stream'#10);
    W(S);
    W(#10'endstream'#10'endobj'#10);
  end;

  XrefPos := Output.Position - Base;
  W('xref'#10'0 ' + IntToStr(Total + 1) + #10);
  W('0000000000 65535 f '#10);
  for I := 1 to Total do
    W(Format('%.10d 00000 n '#10, [Offs[I]]));
  W('trailer'#10'<< /Size ' + IntToStr(Total + 1) + ' /Root 1 0 R >>'#10 +
    'startxref'#10 + IntToStr(XrefPos) + #10'%%EOF'#10);
end;

end.
