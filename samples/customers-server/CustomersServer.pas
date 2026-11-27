program CustomersServer;

{ Minimal REST server for the customers sample. In-memory store.

    CustomersServer [port]          (default 8080)

    GET  /health
    GET  /customers                 -> array of objects: id, name, phone, email
    PUT  /customers/<id>            <- object, answers the stored object
    POST /customers                 <- object, answers it with a new id

  HTTP and JSON are mORMot's (THttpServer, TDocVariant), from rtl.fpl.
  Requests run on the server's thread pool, so the store is locked. }

uses
  mormot.core.base, mormot.core.os, mormot.core.unicode, mormot.core.text,
  mormot.core.variants, mormot.core.json, mormot.net.http, mormot.net.server,
  SysUtils, Classes, SyncObjs;

type
  TServer = class
    Store: TDocVariantData;   // array of objects
    NextId: Int64;
    Guard: TCriticalSection;
    constructor Create;
    destructor Destroy; override;
    function FindIndex(AId: Int64): Integer;
    function Request(Ctxt: THttpServerRequestAbstract): Cardinal;
  end;

constructor TServer.Create;

  procedure Add(const AName, APhone, AEmail: string);
  begin
    Store.AddItem(_ObjFast(['id', NextId, 'name', StringToUtf8(AName),
      'phone', StringToUtf8(APhone), 'email', StringToUtf8(AEmail)]));
    Inc(NextId);
  end;

begin
  Guard := TCriticalSection.Create;
  Store.InitFast(dvArray);
  NextId := 1;
  Add('김민준', '010-1234-5678', 'minjun@example.com');
  Add('이서연', '010-2345-6789', 'seoyeon@example.com');
  Add('박지호', '010-3456-7890', 'jiho@example.com');
  Add('최유나', '010-4567-8901', 'yuna@example.com');
  Add('정하준', '010-5678-9012', 'hajun@example.com');
end;

destructor TServer.Destroy;
begin
  Guard.Free;
  inherited Destroy;
end;

function TServer.FindIndex(AId: Int64): Integer;
var
  I: Integer;
begin
  for I := 0 to Store.Count - 1 do
    if _Safe(Store.Values[I])^.I['id'] = AId then
      Exit(I);
  Result := -1;
end;

function TServer.Request(Ctxt: THttpServerRequestAbstract): Cardinal;

  function Reply(ACode: Cardinal; const AJson: RawUtf8): Cardinal;
  begin
    Ctxt.OutContent := AJson;
    Ctxt.OutContentType := JSON_CONTENT_TYPE;
    Result := ACode;
  end;

var
  Path, Method: string;
  Body: TDocVariantData;
  Id: Int64;
  I: Integer;
begin
  { routing compares text: take the request line as strings }
  Path := Utf8ToString(Ctxt.Url);
  Method := Utf8ToString(Ctxt.Method);
  Guard.Enter;
  try
    try
      if (Method = 'GET') and (Path = '/health') then
        Result := Reply(200, '{"status":"ok"}')
      else if (Method = 'GET') and (Path = '/customers') then
        Result := Reply(200, Store.ToJson)
      else if (Method = 'PUT') and (Copy(Path, 1, 11) = '/customers/') then
      begin
        Id := StrToInt64Def(Copy(Path, 12, MaxInt), -1);
        I := FindIndex(Id);
        if I < 0 then
          Result := Reply(404, '{"error":"no such customer"}')
        else if not Body.InitJson(Ctxt.InContent, JSON_FAST_FLOAT) or not Body.IsObject then
          Result := Reply(400, '{"error":"expected an object"}')
        else
        begin
          Body.Delete('id');
          Body.AddValue('id', Id);
          Store.Values[I] := Variant(Body);
          Result := Reply(200, Body.ToJson);
        end;
      end
      else if (Method = 'POST') and (Path = '/customers') then
      begin
        if not Body.InitJson(Ctxt.InContent, JSON_FAST_FLOAT) or not Body.IsObject then
          Result := Reply(400, '{"error":"expected an object"}')
        else
        begin
          Body.Delete('id');
          Body.AddValue('id', NextId);
          Inc(NextId);
          Store.AddItem(Variant(Body));
          Result := Reply(201, Body.ToJson);
        end;
      end
      else
        Result := Reply(404, '{"error":"not found"}');
    except
      on E: Exception do
        Result := Reply(500, FormatUtf8('{"error":%}', [QuotedStrJson(StringToUtf8(E.Message))]));
    end;
  finally
    Guard.Leave;
  end;
end;

var
  Server: TServer;
  Http: THttpServer;
begin
  Server := TServer.Create;
  Http := THttpServer.Create(StringToUtf8(IntToStr(StrToIntDef(ParamStr(1), 8080))), nil, nil, 'customers', 4);
  try
    Http.OnRequest := Server.Request;
    Http.WaitStarted;
    WriteLn('CustomersServer listening on port ', StrToIntDef(ParamStr(1), 8080));
    { serve until the process is ended }
    while True do
      Sleep(1000);
  finally
    Http.Free;
    Server.Free;
  end;
end.
