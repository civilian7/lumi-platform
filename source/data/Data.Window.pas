unit Data.Window;

{ Data window: the central object of a business screen.

  Declares a REST resource and its columns; retrieves the rows, lets a grid
  (or code) edit them, tracks what changed, and saves only the changed rows.

    object Customers: TDataWindow
      Url = 'http://localhost:8080/customers'
      KeyField = 'id'
      Columns = 'id:번호:60:ro; name:이름:160; phone:전화:140; email:이메일:220'
    end

  Columns: field:title:width[:ro], separated by ';'.

  The resource follows the plain REST shape:
    GET  <Url>          -> JSON array of objects
    PUT  <Url>/<key>    <- JSON object (changed rows)
    POST <Url>          <- JSON object (new rows), answers the stored object

  HTTP and JSON are mORMot's (mormot.net.client, TDocVariant). Bodies stay
  UTF-8 (RawUtf8) end to end; text becomes a string only at the cell.

  Retrieve and Update run on a worker thread (unleashed `async`); the UI never
  waits. Completion events fire on the main thread (unleashed `sync`). The
  *Sync variants block the caller and are meant for tests and tools. }

interface

uses
  mormot.core.base, mormot.core.unicode, mormot.core.text, mormot.core.variants,
  mormot.net.client,
  SysUtils, Classes, Variants, UI.Controls, UI.Grids;

type
  TRowState = (rsUnchanged, rsModified, rsNew);

  TDataColumn = record
    Field, Title: string;
    Width: Single;
    ReadOnly: Boolean;
  end;

  TDataRow = class
    Values: array of string;
    State: TRowState;
    Original: RawUtf8;   // the object as the server sent it (other fields kept), JSON
  end;

  TDataWindow = class(TGridSource)
  private
    FUrl, FKeyField, FColumnsText: string;
    FColumns: array of TDataColumn;
    FRows: TList;
    FBusy: Boolean;
    FLastError: string;
    FOnRetrieved, FOnUpdated, FOnError: TNotifyEvent;
    procedure SetColumnsText(const AValue: string);
    procedure ClearRows;
    function ColumnIndex(const AField: string): Integer;
    function Http(const AMethod, AUrl: string; const ABody: RawUtf8;
      const AExpected: array of Integer): RawUtf8;
    function RowToJson(ARow: TDataRow): RawUtf8;
    procedure ReadValues(ARow: TDataRow; const AObject: TDocVariantData);
    procedure Fail(const AMessage: string);
    procedure LoadJson(const AJson: RawUtf8);
    function DoUpdate: Integer;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { TGridSource }
    function ColCount: Integer; override;
    function ColTitle(ACol: Integer): string; override;
    function ColWidth(ACol: Integer): Single; override;
    function ColReadOnly(ACol: Integer): Boolean; override;
    function RowCount: Integer; override;
    function Cell(ARow, ACol: Integer): string; override;
    procedure SetCell(ARow, ACol: Integer; const AValue: string); override;
    function RowModified(ARow: Integer): Boolean; override;
    { data access }
    procedure Retrieve;
    procedure RetrieveSync;
    procedure Update;
    function UpdateSync: Integer;
    function InsertRow: Integer;
    function GetValue(ARow: Integer; const AField: string): string;
    procedure SetValue(ARow: Integer; const AField, AValue: string);
    function FindRow(const AField, AValue: string): Integer;
    function ModifiedCount: Integer;
    property Busy: Boolean read FBusy;
    property LastError: string read FLastError;
  published
    property Url: string read FUrl write FUrl;
    property KeyField: string read FKeyField write FKeyField;
    property Columns: string read FColumnsText write SetColumnsText;
    property OnRetrieved: TNotifyEvent read FOnRetrieved write FOnRetrieved;
    property OnUpdated: TNotifyEvent read FOnUpdated write FOnUpdated;
    property OnError: TNotifyEvent read FOnError write FOnError;
  end;

implementation

constructor TDataWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRows := TList.Create;
  FKeyField := 'id';
end;

destructor TDataWindow.Destroy;
begin
  ClearRows;
  FRows.Free;
  inherited Destroy;
end;

procedure TDataWindow.ClearRows;
var
  I: Integer;
begin
  UILock;
  try
    for I := 0 to FRows.Count - 1 do
      TDataRow(FRows[I]).Free;
    FRows.Clear;
  finally
    UIUnlock;
  end;
end;

procedure TDataWindow.SetColumnsText(const AValue: string);
var
  Parts, Bits: TStringArray;
  I: Integer;
  C: TDataColumn;
begin
  FColumnsText := AValue;
  FColumns := nil;
  Parts := AValue.Split([';']);
  for I := 0 to High(Parts) do
  begin
    Bits := Trim(Parts[I]).Split([':']);
    if (Length(Bits) = 0) or (Trim(Bits[0]) = '') then
      Continue;
    C.Field := Trim(Bits[0]);
    C.Title := C.Field;
    C.Width := 120;
    C.ReadOnly := False;
    if Length(Bits) > 1 then C.Title := Trim(Bits[1]);
    if Length(Bits) > 2 then C.Width := StrToFloatDef(Trim(Bits[2]), 120);
    if Length(Bits) > 3 then C.ReadOnly := SameText(Trim(Bits[3]), 'ro');
    SetLength(FColumns, Length(FColumns) + 1);
    FColumns[High(FColumns)] := C;
  end;
  DataChanged;
end;

function TDataWindow.ColumnIndex(const AField: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FColumns) do
    if SameText(FColumns[I].Field, AField) then
      Exit(I);
  Result := -1;
end;

function TDataWindow.ColCount: Integer;
begin
  Result := Length(FColumns);
end;

function TDataWindow.ColTitle(ACol: Integer): string;
begin
  Result := FColumns[ACol].Title;
end;

function TDataWindow.ColWidth(ACol: Integer): Single;
begin
  Result := FColumns[ACol].Width;
end;

function TDataWindow.ColReadOnly(ACol: Integer): Boolean;
begin
  Result := FColumns[ACol].ReadOnly;
end;

function TDataWindow.RowCount: Integer;
begin
  UILock; try Result := FRows.Count; finally UIUnlock; end;
end;

function TDataWindow.Cell(ARow, ACol: Integer): string;
begin
  UILock;
  try
    Result := TDataRow(FRows[ARow]).Values[ACol];
  finally
    UIUnlock;
  end;
end;

procedure TDataWindow.SetCell(ARow, ACol: Integer; const AValue: string);
var
  R: TDataRow;
begin
  UILock;
  try
    R := TDataRow(FRows[ARow]);
    if R.Values[ACol] = AValue then
      Exit;
    R.Values[ACol] := AValue;
    if R.State = rsUnchanged then
      R.State := rsModified;
  finally
    UIUnlock;
  end;
  DataChanged;
end;

function TDataWindow.RowModified(ARow: Integer): Boolean;
begin
  UILock; try Result := TDataRow(FRows[ARow]).State <> rsUnchanged; finally UIUnlock; end;
end;

function TDataWindow.GetValue(ARow: Integer; const AField: string): string;
var
  C: Integer;
begin
  C := ColumnIndex(AField);
  if C < 0 then
    raise Exception.CreateFmt('%s: no column "%s"', [Name, AField]);
  Result := Cell(ARow, C);
end;

procedure TDataWindow.SetValue(ARow: Integer; const AField, AValue: string);
var
  C: Integer;
begin
  C := ColumnIndex(AField);
  if C < 0 then
    raise Exception.CreateFmt('%s: no column "%s"', [Name, AField]);
  SetCell(ARow, C, AValue);
end;

function TDataWindow.FindRow(const AField, AValue: string): Integer;
var
  I: Integer;
begin
  for I := 0 to RowCount - 1 do
    if GetValue(I, AField) = AValue then
      Exit(I);
  Result := -1;
end;

function TDataWindow.ModifiedCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  UILock;
  try
    for I := 0 to FRows.Count - 1 do
      if TDataRow(FRows[I]).State <> rsUnchanged then
        Inc(Result);
  finally
    UIUnlock;
  end;
end;

function TDataWindow.InsertRow: Integer;
var
  R: TDataRow;
begin
  R := TDataRow.Create;
  SetLength(R.Values, Length(FColumns));
  R.State := rsNew;
  UILock;
  try
    Result := FRows.Add(R);
  finally
    UIUnlock;
  end;
  DataChanged;
end;

{ ---- HTTP and JSON ---- }

{ One request; the body is UTF-8 both ways. Any status not in AExpected is an
  error carrying the server's answer. }
function TDataWindow.Http(const AMethod, AUrl: string; const ABody: RawUtf8;
  const AExpected: array of Integer): RawUtf8;
var
  Client: IHttpClient;
  Status, S: Integer;
begin
  Client := TSimpleHttpClient.Create;
  if ABody = '' then
    Status := Client.Request(StringToUtf8(AUrl), StringToUtf8(AMethod), 'Accept: application/json')
  else
    Status := Client.Request(StringToUtf8(AUrl), StringToUtf8(AMethod), 'Accept: application/json',
      ABody, 'application/json; charset=utf-8');
  for S in AExpected do
    if Status = S then
      Exit(Client.Body);
  if Status = 0 then
    raise Exception.CreateFmt('%s %s: %s', [AMethod, AUrl, Client.LastError]);
  raise Exception.CreateFmt('%s %s: HTTP %d %s', [AMethod, AUrl, Status, Utf8ToString(Client.Body)]);
end;

{ A field as cell text: strings as they are, null or missing as '', anything
  else (numbers, booleans, nested values) as its JSON. }
function FieldText(const AObject: TDocVariantData; const AField: string): string;
var
  I: Integer;
begin
  I := AObject.GetValueIndex(StringToUtf8(AField));
  if (I < 0) or VarIsEmptyOrNull(AObject.Values[I]) then
    Result := ''
  else
    Result := Utf8ToString(VariantToUtf8(AObject.Values[I]));
end;

procedure TDataWindow.ReadValues(ARow: TDataRow; const AObject: TDocVariantData);
var
  C: Integer;
begin
  ARow.Original := AObject.ToJson;
  SetLength(ARow.Values, Length(FColumns));
  for C := 0 to High(FColumns) do
    ARow.Values[C] := FieldText(AObject, FColumns[C].Field);
end;

procedure TDataWindow.LoadJson(const AJson: RawUtf8);
var
  Doc: TDocVariantData;
  R: TDataRow;
  I: Integer;
  NewRows: TList;
begin
  if not Doc.InitJson(AJson, JSON_FAST_FLOAT) or not Doc.IsArray then
    raise Exception.Create('expected a JSON array of objects');
  NewRows := TList.Create;
  try
    for I := 0 to Doc.Count - 1 do
      if _Safe(Doc.Values[I])^.IsObject then
      begin
        R := TDataRow.Create;
        ReadValues(R, _Safe(Doc.Values[I])^);
        NewRows.Add(R);
      end;
    ClearRows;
    UILock;
    try
      FRows.Assign(NewRows);
    finally
      UIUnlock;
    end;
  finally
    NewRows.Free;
  end;
  DataChanged;
end;

{ The row as the object to send: the server's original object with the
  column values put back, each keeping the JSON type the server used. }
function TDataWindow.RowToJson(ARow: TDataRow): RawUtf8;
var
  Doc: TDocVariantData;
  C, I: Integer;
  Field: RawUtf8;
  V: string;
  N: Double;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if (ARow.Original = '') or not Doc.InitJson(ARow.Original, JSON_FAST_FLOAT) then
    Doc.InitFast(dvObject);
  for C := 0 to High(FColumns) do
  begin
    Field := StringToUtf8(FColumns[C].Field);
    V := ARow.Values[C];
    I := Doc.GetValueIndex(Field);
    if (I >= 0) and VarIsNumeric(Doc.Values[I]) and TryStrToFloat(V, N, FS) then
    begin
      if Frac(N) = 0 then
        Doc.AddOrUpdateValue(Field, Int64(Trunc(N)))
      else
        Doc.AddOrUpdateValue(Field, N);
    end
    else if (V = '') and SameText(FColumns[C].Field, FKeyField) and (ARow.State = rsNew) then
      Doc.Delete(Field)
    else
      Doc.AddOrUpdateValue(Field, RawUtf8ToVariant(StringToUtf8(V)));
  end;
  Result := Doc.ToJson;
end;

procedure TDataWindow.Fail(const AMessage: string);
begin
  FLastError := AMessage;
  if Assigned(FOnError) then
    FOnError(Self);
end;

function TDataWindow.DoUpdate: Integer;
var
  I, KeyCol: Integer;
  R: TDataRow;
  Body, Answer: RawUtf8;

  procedure TakeAnswer;
  var
    Stored: TDocVariantData;
  begin
    if (Answer <> '') and Stored.InitJson(Answer, JSON_FAST_FLOAT) and Stored.IsObject then
      ReadValues(R, Stored);
  end;

begin
  Result := 0;
  KeyCol := ColumnIndex(FKeyField);
  for I := 0 to RowCount - 1 do
  begin
    UILock;
    try
      R := TDataRow(FRows[I]);
      if R.State = rsUnchanged then
        Continue;
      Body := RowToJson(R);
    finally
      UIUnlock;
    end;
    if R.State = rsNew then
      Answer := Http('POST', FUrl, Body, [200, 201])
    else
    begin
      if KeyCol < 0 then
        raise Exception.CreateFmt('%s: key field "%s" is not a column', [Name, FKeyField]);
      Answer := Http('PUT', FUrl + '/' + R.Values[KeyCol], Body, [200, 204]);
    end;
    { the server answers with the stored object: take its values (new keys) }
    UILock;
    try
      TakeAnswer;
      R.State := rsUnchanged;
    finally
      UIUnlock;
    end;
    Inc(Result);
  end;
  DataChanged;
end;

procedure TDataWindow.RetrieveSync;
begin
  FLastError := '';
  LoadJson(Http('GET', FUrl, '', [200]));
end;

function TDataWindow.UpdateSync: Integer;
begin
  FLastError := '';
  Result := DoUpdate;
end;

procedure TDataWindow.Retrieve;
begin
  { a form open in the designer shows the columns, never live data }
  if FBusy or (csDesigning in ComponentState) then
    Exit;
  FBusy := True;
  FLastError := '';
  async begin
    var Error := '';
    try
      LoadJson(Http('GET', FUrl, '', [200]));
    except
      on E: Exception do Error := E.Message;
    end;
    sync begin
      FBusy := False;
      if Error <> '' then
        Fail(Error)
      else if Assigned(FOnRetrieved) then
        FOnRetrieved(Self);
    end;
  end;
end;

procedure TDataWindow.Update;
begin
  if FBusy or (csDesigning in ComponentState) then
    Exit;
  FBusy := True;
  FLastError := '';
  async begin
    var Error := '';
    try
      DoUpdate;
    except
      on E: Exception do Error := E.Message;
    end;
    sync begin
      FBusy := False;
      if Error <> '' then
        Fail(Error)
      else if Assigned(FOnUpdated) then
        FOnUpdated(Self);
    end;
  end;
end;

initialization
  RegisterClasses([TDataWindow]);

end.
