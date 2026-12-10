program CustomersServer;

{ Minimal REST server for the customers sample (a stand-in for the real server, which runs on
  Linux with mORMot). In-memory store.

    CustomersServer [port]          (default 8080)

    GET  /health
    GET  /customers                 -> array of objects: id, name, phone, email
    PUT  /customers/<id>            <- object, answers the stored object
    POST /customers                 <- object, answers it with a new id

  HTTP and JSON are the platform's (Net.HttpServer from net.fpl, System.JsonDataObjects from rtl.fpl).
  Requests run on the server's threads, so the store is locked. }

uses
  SysUtils, Classes, SyncObjs, System.JsonDataObjects, Net.HttpServer.Base, Net.HttpServer, Net.HttpMiddleware;

type
  TStore = class
    Items: TJsonArray;   // the customers, objects
    NextId: Int64;
    Guard: TCriticalSection;
    constructor Create;
    destructor Destroy; override;
    function FindIndex(AId: Int64): Integer;
  end;

constructor TStore.Create;

  procedure Add(const AName, APhone, AEmail: string);
  begin
    Items.Add(JsonObjectOf(['id', NextId, 'name', AName, 'phone', APhone, 'email', AEmail]));
    Inc(NextId);
  end;

begin
  Guard := TCriticalSection.Create;
  Items := TJsonArray.Create;
  NextId := 1;
  Add('김민준', '010-1234-5678', 'minjun@example.com');
  Add('이서연', '010-2345-6789', 'seoyeon@example.com');
  Add('박지호', '010-3456-7890', 'jiho@example.com');
  Add('최유나', '010-4567-8901', 'yuna@example.com');
  Add('정하준', '010-5678-9012', 'hajun@example.com');
end;

destructor TStore.Destroy;
begin
  Items.Free;
  Guard.Free;
  inherited Destroy;
end;

function TStore.FindIndex(AId: Int64): Integer;
begin
  for var Index := 0 to Items.Count - 1 do
    if Items.O[Index].L['id'] = AId then
      Exit(Index);
  Result := -1;
end;

{ the status and a JSON text as the answer }
procedure SendJson(const AResponse: IHttpResponse; AStatus: Integer; const AJson: string);
begin
  AResponse.StatusCode := AStatus;
  AResponse.ContentType := 'application/json';
  AResponse.Send(AJson);
end;

var
  Store: TStore;
  Port: Integer;
begin
  Port := StrToIntDef(ParamStr(1), 8080);
  Store := TStore.Create;
  try
    var Http: IHttpServer := THttpServer.Create(4, False);
    Http.Get('/health', procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        SendJson(AResponse, 200, '{"status":"ok"}');
      end);
    Http.Get('/customers', procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        Store.Guard.Enter;
        try
          SendJson(AResponse, 200, Store.Items.ToJSON(True));
        finally
          Store.Guard.Leave;
        end;
      end);
    Http.Put('/customers/:id', procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        var Id := StrToInt64Def(ARequest.Params['id'], -1);
        var Body := ParseJsonObject(THttpMiddleware.GetBodyString(ARequest));
        if Body = nil then
        begin
          SendJson(AResponse, 400, '{"error":"expected an object"}');
          Exit;
        end;
        Store.Guard.Enter;
        try
          var At := Store.FindIndex(Id);
          if At < 0 then
          begin
            Body.Free;
            SendJson(AResponse, 404, '{"error":"no such customer"}');
            Exit;
          end;
          Body.L['id'] := Id;
          SendJson(AResponse, 200, Body.ToJSON(True));
          Store.Items.O[At] := Body;
        finally
          Store.Guard.Leave;
        end;
      end);
    Http.Post('/customers', procedure(const ARequest: IHttpRequest; const AResponse: IHttpResponse; var AHandled: Boolean)
      begin
        AHandled := True;
        var Body := ParseJsonObject(THttpMiddleware.GetBodyString(ARequest));
        if Body = nil then
        begin
          SendJson(AResponse, 400, '{"error":"expected an object"}');
          Exit;
        end;
        Store.Guard.Enter;
        try
          Body.L['id'] := Store.NextId;
          Inc(Store.NextId);
          SendJson(AResponse, 201, Body.ToJSON(True));
          Store.Items.Add(Body);
        finally
          Store.Guard.Leave;
        end;
      end);
    Http.Listen('', Port);
    Http.Start;
    if not Http.Active then
    begin
      WriteLn('CustomersServer: port ', Port, ': cannot listen');
      Halt(1);
    end;
    WriteLn('CustomersServer listening on port ', Port);
    { serve until the process is ended }
    while True do
      Sleep(1000);
  finally
    Store.Free;
  end;
end.
