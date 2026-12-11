unit uAuth;

{ Autenticazione senza librerie esterne (solo RTL Delphi):
  - password salvate come PBKDF2-HMAC-SHA256:  pbkdf2$<iterazioni>$<salt hex>$<hash hex>
  - token di sessione:  <payload JSON in hex>.<HMAC-SHA256 hex>   (scadenza inclusa)
  - blocco temporaneo dopo troppi tentativi falliti }

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Hash, System.Math,
  System.Generics.Collections;

const
  PBKDF2_ITERATIONS = 100000;
  // hash fittizio: serve a impiegare lo stesso tempo anche con utente inesistente
  DUMMY_HASH = 'pbkdf2$100000$00112233445566778899aabbccddeeff$' +
    '0000000000000000000000000000000000000000000000000000000000000000';

function HashPassword(const Password: string): string;
function VerifyPassword(const Password, Stored: string): Boolean;

{ Se Secret e' vuoto ne viene generato uno casuale (le sessioni decadono al riavvio) }
procedure SetTokenSecret(const Secret: string);
function MakeToken(const User, Role: string; ClienteId, TtlSeconds: Integer): string;
function ReadToken(const Token: string; out User, Role: string; out ClienteId: Integer): Boolean;
{ Token monouso per il reset password (si salva solo l'hash SHA-256 nel database) }
{ Password casuale (alfabeto senza caratteri ambigui l, o, 0, 1, I, O). Campionamento senza bias. }
function RandomPassword(Len: Integer = 14): string;
function RandomToken: string;
function Sha256Hex(const S: string): string;

type
  TLoginGuard = class
  private
    type
      TInfo = record
        Count: Integer;
        BlockedUntil: TDateTime;
      end;
  private
    FLock: TObject;
    FItems: TDictionary<string, TInfo>;
    FMaxFails: Integer;
    FBlockMinutes: Integer;
  public
    constructor Create(MaxFails: Integer = 5; BlockMinutes: Integer = 5);
    destructor Destroy; override;
    function IsBlocked(const Key: string): Boolean;
    procedure Fail(const Key: string);
    procedure Success(const Key: string);
  end;

implementation

var
  GSecret: TBytes;

function BytesToHex(const B: TBytes): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[I], 2));
end;

function HexToBytes(const S: string): TBytes;
var
  I, V: Integer;
begin
  Result := nil;
  if (Length(S) = 0) or Odd(Length(S)) then Exit;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
  begin
    if not TryStrToInt('$' + Copy(S, I * 2 + 1, 2), V) then
    begin
      Result := nil;
      Exit;
    end;
    Result[I] := V;
  end;
end;

function SameBytes(const A, B: TBytes): Boolean;
var
  I: Integer;
  D: Byte;
begin
  Result := Length(A) = Length(B);
  if not Result then Exit;
  D := 0;
  for I := 0 to High(A) do
    D := D or (A[I] xor B[I]);   // confronto a tempo costante
  Result := D = 0;
end;

function RandomBytes(Count: Integer): TBytes;
var
  G: TGUID;
  I: Integer;
begin
  SetLength(Result, Count);
  I := 0;
  while I < Count do
  begin
    G := TGUID.NewGuid;              // GUID v4 = dati casuali del sistema
    Move(G, Result[I], Min(16, Count - I));
    Inc(I, 16);
  end;
end;

function PBKDF2(const Password: string; const Salt: TBytes; Iterations: Integer): TBytes;
var
  Key, SaltI, U, T: TBytes;
  I, J: Integer;
begin
  Key := TEncoding.UTF8.GetBytes(Password);
  SetLength(SaltI, Length(Salt) + 4);          // salt || INT(1)  (un solo blocco da 32 byte)
  if Length(Salt) > 0 then Move(Salt[0], SaltI[0], Length(Salt));
  SaltI[Length(Salt) + 3] := 1;

  U := THashSHA2.GetHMACAsBytes(SaltI, Key, SHA256);
  T := Copy(U);
  for I := 2 to Iterations do
  begin
    U := THashSHA2.GetHMACAsBytes(U, Key, SHA256);
    for J := 0 to High(T) do
      T[J] := T[J] xor U[J];
  end;
  Result := T;
end;

function HashPassword(const Password: string): string;
var
  Salt: TBytes;
begin
  Salt := RandomBytes(16);
  Result := 'pbkdf2$' + IntToStr(PBKDF2_ITERATIONS) + '$' + BytesToHex(Salt) + '$' +
    BytesToHex(PBKDF2(Password, Salt, PBKDF2_ITERATIONS));
end;

function VerifyPassword(const Password, Stored: string): Boolean;
var
  P: TArray<string>;
  Iter: Integer;
  Salt, Expected: TBytes;
begin
  Result := False;
  P := Stored.Split(['$']);
  if (Length(P) <> 4) or (P[0] <> 'pbkdf2') then Exit;
  Iter := StrToIntDef(P[1], 0);
  Salt := HexToBytes(P[2]);
  Expected := HexToBytes(P[3]);
  if (Iter < 1000) or (Salt = nil) or (Expected = nil) then Exit;
  Result := SameBytes(PBKDF2(Password, Salt, Iter), Expected);
end;

procedure SetTokenSecret(const Secret: string);
begin
  if Secret = '' then
    GSecret := RandomBytes(32)
  else
    GSecret := TEncoding.UTF8.GetBytes(Secret);
end;

function MakeToken(const User, Role: string; ClienteId, TtlSeconds: Integer): string;
var
  O: TJSONObject;
  Payload: TBytes;
begin
  O := TJSONObject.Create;
  try
    O.AddPair('u', User);
    O.AddPair('r', Role);
    O.AddPair('c', TJSONNumber.Create(ClienteId));   // 0 = tutti i clienti (admin), -1 = nessuno
    O.AddPair('e', TJSONNumber.Create(DateTimeToUnix(Now, False) + TtlSeconds));
    Payload := TEncoding.UTF8.GetBytes(O.ToJSON);
  finally
    O.Free;
  end;
  Result := BytesToHex(Payload) + '.' +
    BytesToHex(THashSHA2.GetHMACAsBytes(Payload, GSecret, SHA256));
end;

function ReadToken(const Token: string; out User, Role: string; out ClienteId: Integer): Boolean;
var
  P: TArray<string>;
  Payload, Sig: TBytes;
  V: TJSONValue;
  Exp: Int64;
begin
  Result := False;
  User := '';
  Role := '';
  ClienteId := -1;
  P := Token.Split(['.']);
  if Length(P) <> 2 then Exit;
  Payload := HexToBytes(P[0]);
  Sig := HexToBytes(P[1]);
  if (Payload = nil) or (Sig = nil) then Exit;
  if not SameBytes(THashSHA2.GetHMACAsBytes(Payload, GSecret, SHA256), Sig) then Exit;

  V := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Payload));
  try
    if not (V is TJSONObject) then Exit;
    if not TJSONObject(V).TryGetValue<Int64>('e', Exp) then Exit;
    if Exp < DateTimeToUnix(Now, False) then Exit;     // scaduto
    if not TJSONObject(V).TryGetValue<string>('u', User) then Exit;
    TJSONObject(V).TryGetValue<string>('r', Role);
    if not TJSONObject(V).TryGetValue<Integer>('c', ClienteId) then ClienteId := -1;
    Result := True;
  finally
    V.Free;
  end;
end;

function RandomPassword(Len: Integer): string;
const
  ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';   // 56 caratteri
var
  B: TBytes;
  I: Integer;
begin
  Result := '';
  while Length(Result) < Len do
  begin
    B := RandomBytes(32);
    for I := 0 to High(B) do
      if (B[I] < 224) and (Length(Result) < Len) then    // 224 = 4 x 56: nessuna distorsione
        Result := Result + ALPHABET[(B[I] mod 56) + 1];
  end;
end;

function RandomToken: string;
begin
  Result := BytesToHex(RandomBytes(32));
end;

function Sha256Hex(const S: string): string;
begin
  Result := THashSHA2.GetHashString(S, SHA256);
end;

{ TLoginGuard }

constructor TLoginGuard.Create(MaxFails, BlockMinutes: Integer);
begin
  inherited Create;
  FLock := TObject.Create;
  FItems := TDictionary<string, TInfo>.Create;
  FMaxFails := MaxFails;
  FBlockMinutes := BlockMinutes;
end;

destructor TLoginGuard.Destroy;
begin
  FItems.Free;
  FLock.Free;
  inherited;
end;

function TLoginGuard.IsBlocked(const Key: string): Boolean;
var
  I: TInfo;
begin
  TMonitor.Enter(FLock);
  try
    Result := FItems.TryGetValue(Key, I) and (I.BlockedUntil > Now);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLoginGuard.Fail(const Key: string);
var
  I: TInfo;
begin
  TMonitor.Enter(FLock);
  try
    if not FItems.TryGetValue(Key, I) then
    begin
      I.Count := 0;
      I.BlockedUntil := 0;
    end;
    Inc(I.Count);
    if I.Count >= FMaxFails then
    begin
      I.Count := 0;
      I.BlockedUntil := IncMinute(Now, FBlockMinutes);
    end;
    FItems.AddOrSetValue(Key, I);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TLoginGuard.Success(const Key: string);
begin
  TMonitor.Enter(FLock);
  try
    FItems.Remove(Key);
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
