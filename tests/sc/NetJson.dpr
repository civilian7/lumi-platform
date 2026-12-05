program NetJson;

{ SC's JSON and HTTP on the platform - what replaces mORMot in client programs:
  - System.JsonDataObjects: parse, read, build, write back (Korean text, numbers, nesting, escapes);
  - Net.HttpServer (sc_httpserver.dll) on 127.0.0.1 with GET and POST routes;
  - Net.Http.Fluent (sc_http.dll) calling them: the status, the body, JSON both ways.
  Prints one ok/FAIL line per check (tests\sc\run_pilots.ps1). }
{$APPTYPE CONSOLE}

uses
  SysUtils, Classes, Winapi.Windows, System.JsonDataObjects, Net.HttpServer, Net.Http.Fluent;

var
  Failures: Integer = 0;

procedure Check(AOk: Boolean; const AName, ADetail: string);
begin
  if AOk then
    WriteLn('ok   ', AName, ': ', ADetail)
  else
  begin
    WriteLn('FAIL ', AName, ': ', ADetail);
    Inc(Failures);
  end;
end;

begin
  SetConsoleOutputCP(CP_UTF8);
  { JSON }
  var Parsed := TJsonObject.Parse('{"name":"고객","count":3,"ratio":0.25,"tags":["a","b"],"inner":{"ok":true},"quote":"say \"hi\"\n"}') as TJsonObject;
  try
    Check((Parsed.S['name'] = '고객') and (Parsed.I['count'] = 3) and (Abs(Parsed.F['ratio'] - 0.25) < 1e-9) and
      (Parsed.A['tags'].Count = 2) and Parsed.O['inner'].B['ok'] and (Parsed.S['quote'] = 'say "hi"'#10),
      'json: parse and read', Parsed.S['name']);
    var Built := TJsonObject.Create;
    try
      Built.S['id'] := 'form.save';
      Built.I['line'] := 42;
      Built.A['args'].Add('이름');
      var Text := Built.ToJSON(True);
      var Again := TJsonObject.Parse(Text) as TJsonObject;
      try
        Check((Again.S['id'] = 'form.save') and (Again.I['line'] = 42) and (Again.A['args'].S[0] = '이름'),
          'json: build, write, read back', Text);
      finally
        Again.Free;
      end;
    finally
      Built.Free;
    end;
  finally
    Parsed.Free;
  end;

  { HTTP: a server on a free local port, a client calling it }
  var Port := 48900 + GetCurrentProcessId mod 500;
  var Server := TSCHttpServer.Create(Port);
  try
    Server.SetBindAddress('127.0.0.1');
    Server.Get('/hello', procedure(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse)
      begin
        ARes.Json(200, '{"greeting":"안녕"}');
      end);
    Server.Post('/echo', procedure(const AReq: TSCHttpRequest; var ARes: TSCHttpResponse)
      begin
        var Body := TJsonObject.Parse(AReq.Body) as TJsonObject;
        try
          Body.I['seen'] := Body.I['value'] + 1;
          ARes.Json(200, Body.ToJSON(True));
        finally
          Body.Free;
        end;
      end);
    var Started := Server.Start;
    Check(Started, 'http server: started', 'port ' + IntToStr(Port) + ' ' + Server.GetLastError);
    if Started then
    begin
      var Client: ISCHttpClient := TSCHttpClient.Create;
      var Hello := Client.Get(Format('http://127.0.0.1:%d/hello', [Port]));
      var HelloJson := TJsonObject.Parse(Hello.Body) as TJsonObject;
      try
        Check((Hello.StatusCode = 200) and (HelloJson.S['greeting'] = '안녕'), 'http client: GET json', Hello.Body);
      finally
        HelloJson.Free;
      end;
      var Echo := Client.Post(Format('http://127.0.0.1:%d/echo', [Port]), '{"value":41,"text":"폼"}');
      var EchoJson := TJsonObject.Parse(Echo.Body) as TJsonObject;
      try
        Check((Echo.StatusCode = 200) and (EchoJson.I['seen'] = 42) and (EchoJson.S['text'] = '폼'),
          'http client: POST json both ways', Echo.Body);
      finally
        EchoJson.Free;
      end;
      Server.Stop;
    end;
  finally
    Server.Free;
  end;
  if Failures > 0 then
    ExitCode := 1;
end.
