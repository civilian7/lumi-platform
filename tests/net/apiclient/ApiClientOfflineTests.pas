unit ApiClientOfflineTests;

{ lumi-api 엔진 중 네트워크가 없는 부분 — 컬렉션 읽기/쓰기, 변수 치환, 환경, 비밀 경고, curl, 기록. }

interface

uses
  fpcunit,
  testregistry,
  TestChk;

type
  TApiClientOfflineTests = class(TTestCase)
  published
    procedure Collection_RoundTripIsByteIdentical;
    procedure Collection_RejectsOtherFormat;
    procedure Collection_SkipsEmptyFields;
    procedure Auth_InheritsFromFolderThenCollection;
    procedure Expand_NestedAndMissing;
    procedure Expand_DynamicGuidIsFresh;
    procedure Env_PrivateOverridesSharedAndEnvRef;
    procedure Env_LoadsFolderFiles;
    procedure Secrets_WarnForLiteralsOnly;
    procedure Curl_ImportsMultilineBash;
    procedure Curl_ImportsCmdCaretAndGetData;
    procedure Curl_RoundTrip;
    procedure Curl_RejectsNonCurl;
    procedure History_StoresWithoutAuthorization;
    procedure PairsText_RoundTripAndDisabled;
    procedure Save_KeepsExistingBomAndLineEnds;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  Net.ApiClient.Model,
  Net.ApiClient.Env,
  Net.ApiClient.Runner,
  Net.ApiClient.Curl,
  Net.ApiClient.History;

function SampleJson: string;
begin
  Result := string.Join(#10, TArray<string>.Create(
    '{',
    '  "format": "lumi-api/1",',
    '  "name": "order",',
    '  "variables": [',
    '    {',
    '      "name": "base",',
    '      "value": "http://127.0.0.1:8101"',
    '    }',
    '  ],',
    '  "auth": {',
    '    "type": "oauth2-password",',
    '    "tokenUrl": "{{base}}/auth/token",',
    '    "clientId": "dev-app",',
    '    "username": "{{user}}",',
    '    "password": "{{password}}"',
    '  },',
    '  "items": [',
    '    {',
    '      "name": "주문 조회",',
    '      "method": "GET",',
    '      "url": "{{base}}/order/hello",',
    '      "query": [',
    '        {',
    '          "name": "q",',
    '          "value": "a b"',
    '        },',
    '        {',
    '          "name": "off",',
    '          "value": "1",',
    '          "enabled": false',
    '        }',
    '      ]',
    '    },',
    '    {',
    '      "folder": "DB",',
    '      "auth": {',
    '        "type": "none"',
    '      },',
    '      "items": [',
    '        {',
    '          "name": "시각",',
    '          "method": "POST",',
    '          "url": "{{base}}/order/time",',
    '          "headers": [',
    '            {',
    '              "name": "X-A",',
    '              "value": "1"',
    '            }',
    '          ],',
    '          "body": {',
    '            "type": "json",',
    '            "text": "{\"id\": 1}"',
    '          },',
    '          "expect": {',
    '            "status": 200,',
    '            "json": {',
    '              "$.now": "exists"',
    '            }',
    '          }',
    '        }',
    '      ]',
    '    }',
    '  ]',
    '}'));
end;

procedure TApiClientOfflineTests.Collection_RoundTripIsByteIdentical;
begin
  var LColl := TApiCollection.FromJson(SampleJson);
  try
    Chk.AreEqual(SampleJson + #10, LColl.ToJson, '읽고 바로 쓰면 같은 바이트(끝 줄바꿈 하나) — 키 순서가 고정이어야 diff 가 읽힌다');
    Chk.AreEqual(2, Integer(Length(LColl.AllRequests)));
    Chk.AreEqual('POST', LColl.AllRequests[1].Method);
  finally
    LColl.Free;
  end;
end;

procedure TApiClientOfflineTests.Collection_RejectsOtherFormat;
begin
  Chk.WillRaise(
    procedure
    begin
      TApiCollection.FromJson('{"info":{"name":"postman"}}').Free;
    end, EApiFormat);

  Chk.WillRaise(
    procedure
    begin
      TApiCollection.FromJson('not json').Free;
    end, EApiFormat);
end;

procedure TApiClientOfflineTests.Collection_SkipsEmptyFields;
begin
  var LColl := TApiCollection.Create;
  try
    LColl.Name := 'x';
    LColl.Root.AddRequest('a', 'get', '/a');
    var LJson := LColl.ToJson;
    Chk.IsFalse(LJson.Contains('"query"'), '빈 쿼리는 쓰지 않는다');
    Chk.IsFalse(LJson.Contains('"auth"'), '상속 인증은 쓰지 않는다');
    Chk.IsFalse(LJson.Contains('"body"'), '본문 없음은 쓰지 않는다');
    Chk.IsTrue(LJson.Contains('"method": "GET"'), '메서드는 대문자로');
  finally
    LColl.Free;
  end;
end;

procedure TApiClientOfflineTests.Auth_InheritsFromFolderThenCollection;
begin
  var LColl := TApiCollection.FromJson(SampleJson);
  try
    var LReqs := LColl.AllRequests;
    Chk.AreEqual(Ord(aakOAuth2Password), Ord(LReqs[0].EffectiveAuth(LColl.Auth).Kind), '최상위는 컬렉션 것');
    Chk.AreEqual(Ord(aakNone), Ord(LReqs[1].EffectiveAuth(LColl.Auth).Kind), '폴더의 none 이 이긴다');
  finally
    LColl.Free;
  end;
end;

procedure TApiClientOfflineTests.Expand_NestedAndMissing;
begin
  var LLookup: TApiLookup :=
    function(const AName: string; out AValue: string): Boolean
    begin
      Result := True;
      if AName = 'base' then
      begin
        AValue := 'http://{{host}}:8101';
      end
      else
      begin
        if AName = 'host' then
        begin
          AValue := '127.0.0.1';
        end
        else
        begin
          Result := False;
        end;
      end;
    end;

  var LRes := ApiExpand('{{base}}/x/{{ id }}/{{nope}}', LLookup);
  Chk.AreEqual('http://127.0.0.1:8101/x/{{ id }}/{{nope}}', LRes.Text, '값 안의 변수도 풀고, 없는 것은 그대로');
  Chk.AreEqual(2, Integer(Length(LRes.Missing)));
  Chk.AreEqual('id', LRes.Missing[0]);
  Chk.AreEqual('nope', LRes.Missing[1]);
end;

procedure TApiClientOfflineTests.Expand_DynamicGuidIsFresh;
begin
  var LA := ApiExpand('{{$guid}}', nil).Text;
  var LB := ApiExpand('{{$guid}}', nil).Text;
  Chk.AreEqual(36, Integer(Length(LA)));
  Chk.AreNotEqual(LA, LB, '부를 때마다 새 값');
  Chk.AreEqual(0, Integer(Length(ApiExpand('{{$timestamp}}', nil).Missing)));
end;

procedure TApiClientOfflineTests.Env_PrivateOverridesSharedAndEnvRef;
begin
  var LEnvs := TApiEnvironments.Create;
  try
    LEnvs.SetShared('dev', 'base', 'http://a');
    LEnvs.SetShared('dev', 'password', 'shared');
    LEnvs.SetPrivate('dev', 'password', 'env:API_TEST_PW');
    SetEnvironmentVariable('API_TEST_PW', 'from-env');
    try
      var LColl := TApiCollection.Create;
      try
        LColl.Variables := [TApiKeyValue.Create('base', 'http://collection'),
          TApiKeyValue.Create('only', 'coll')];
        var LLookup := ApiLookupOf(LEnvs, 'dev', LColl);
        Chk.AreEqual('http://a from-env coll', ApiExpand('{{base}} {{password}} {{only}}', LLookup).Text,
          '환경이 컬렉션 변수를 이기고, 비밀 파일이 공유 파일을 이기고, env: 는 풀린다');
        Chk.AreEqual('http://collection', ApiExpand('{{base}}', ApiLookupOf(LEnvs, '', LColl)).Text,
          '환경을 고르지 않으면 컬렉션 변수');
      finally
        LColl.Free;
      end;
    finally
      SetEnvironmentVariable('API_TEST_PW', nil);
    end;
  finally
    LEnvs.Free;
  end;
end;

procedure TApiClientOfflineTests.Env_LoadsFolderFiles;
begin
  var LDir := TPath.Combine(TPath.GetTempPath, 'lumi-api-env-' + TGUID.NewGuid.ToString);
  ForceDirectories(LDir);
  try
    TFile.WriteAllText(TPath.Combine(LDir, API_ENV_FILE),
      '{"dev":{"base":"http://dev","user":"dev"},"stage":{"base":"http://stage"}}');
    TFile.WriteAllText(TPath.Combine(LDir, API_ENV_PRIVATE_FILE), '{"dev":{"password":"pw"}}');
    var LEnvs := TApiEnvironments.Create;
    try
      LEnvs.LoadFromFolder(LDir);
      Chk.AreEqual(2, Integer(Length(LEnvs.Names)));
      Chk.AreEqual('dev', LEnvs.Names[0], '파일에 나온 순서');
      var LValue: string;
      Chk.IsTrue(LEnvs.TryGet('dev', 'PASSWORD', LValue), '이름은 대소문자를 가리지 않는다');
      Chk.AreEqual('pw', LValue);
      Chk.IsFalse(LEnvs.TryGet('stage', 'password', LValue));
    finally
      LEnvs.Free;
    end;
  finally
    TDirectory.Delete(LDir, True);
  end;
end;

procedure TApiClientOfflineTests.Secrets_WarnForLiteralsOnly;
begin
  var LEnvs := TApiEnvironments.Create;
  try
    LEnvs.SetShared('dev', 'password', 'plain');
    LEnvs.SetShared('dev', 'apiKey', 'env:X');
    LEnvs.SetShared('dev', 'clientSecret', '{{secret}}');
    LEnvs.SetPrivate('dev', 'token', 'plain-ok-here');
    var LWarn := LEnvs.SharedSecretWarnings;
    Chk.AreEqual(1, Integer(Length(LWarn)), 'env: 와 변수 참조는 비밀이 아니고, 비밀 파일은 경고하지 않는다');
    Chk.Contains(LWarn[0], 'dev.password');
  finally
    LEnvs.Free;
  end;

  var LColl := TApiCollection.FromJson(SampleJson);
  try
    Chk.AreEqual(0, Integer(Length(ApiCollectionSecretWarnings(LColl))), '본보기는 변수만 쓴다');
    LColl.Auth.Password := 'literal';
    Chk.AreEqual(1, Integer(Length(ApiCollectionSecretWarnings(LColl))));
  finally
    LColl.Free;
  end;
end;

procedure TApiClientOfflineTests.Curl_ImportsMultilineBash;
begin
  var LItem := ApiFromCurl(
    'curl -X POST ''https://api.example.com/v1/orders?page=2&q=a%20b'' \' + #10 +
    '  -H ''Content-Type: application/json'' \' + #10 +
    '  -H "Authorization: Bearer abc" \' + #10 +
    '  --data-raw ''{"name": "it''\''''s"}'' -s --compressed');
  try
    Chk.AreEqual('POST', LItem.Method);
    Chk.AreEqual('https://api.example.com/v1/orders', LItem.Url, '쿼리는 따로 뗀다');
    Chk.AreEqual(2, Integer(Length(LItem.Query)));
    Chk.AreEqual('a b', LItem.Query[1].Value, '쿼리 값은 풀어서');
    Chk.AreEqual(2, Integer(Length(LItem.Headers)));
    Chk.AreEqual('Bearer abc', LItem.Headers[1].Value);
    Chk.AreEqual(Ord(abkJson), Ord(LItem.Body.Kind));
    Chk.AreEqual('{"name": "it''s"}', LItem.Body.Text, 'bash 따옴표 안의 작은따옴표');
    Chk.AreEqual('POST /v1/orders', LItem.Name);
  finally
    LItem.Free;
  end;
end;

procedure TApiClientOfflineTests.Curl_ImportsCmdCaretAndGetData;
begin
  var LItem := ApiFromCurl('curl.exe -G "http://h/s" ^' + #13#10 + ' -d "x=1" -d "y=2" -u bob:pw');
  try
    Chk.AreEqual('GET', LItem.Method, '-G 는 데이터를 쿼리로');
    Chk.AreEqual(2, Integer(Length(LItem.Query)));
    Chk.AreEqual(Ord(abkNone), Ord(LItem.Body.Kind));
    Chk.AreEqual(Ord(aakBasic), Ord(LItem.Auth.Kind));
    Chk.AreEqual('pw', LItem.Auth.Password);
  finally
    LItem.Free;
  end;

  LItem := ApiFromCurl('curl -d "a=1" http://h/form');
  try
    Chk.AreEqual('POST', LItem.Method, '-d 만 있으면 POST');
    Chk.AreEqual(Ord(abkRaw), Ord(LItem.Body.Kind));
    Chk.AreEqual('application/x-www-form-urlencoded', LItem.Body.ContentType, 'curl -d 의 기본 형식');
  finally
    LItem.Free;
  end;
end;

procedure TApiClientOfflineTests.Curl_RoundTrip;
begin
  var LPrepared: TApiPrepared;
  LPrepared.Method := 'PUT';
  LPrepared.Url := 'http://h/a?x=1';
  LPrepared.Headers := [TApiKeyValue.Create('Content-Type', 'application/json'),
    TApiKeyValue.Create('X-Q', 'it''s'), TApiKeyValue.Create('traceparent', '00-aa-bb-01')];
  LPrepared.Body := TEncoding.UTF8.GetBytes('{"v":"it''s"}');
  var LCurl := ApiToCurl(LPrepared);
  Chk.IsFalse(LCurl.Contains('traceparent'), '자동 추적 헤더는 빼고 복사');
  var LItem := ApiFromCurl(LCurl);
  try
    Chk.AreEqual('PUT', LItem.Method);
    Chk.AreEqual('http://h/a', LItem.Url);
    Chk.AreEqual('x', LItem.Query[0].Name);
    Chk.AreEqual(2, Integer(Length(LItem.Headers)));
    Chk.AreEqual('it''s', LItem.Headers[1].Value);
    Chk.AreEqual('{"v":"it''s"}', LItem.Body.Text);
  finally
    LItem.Free;
  end;
end;

procedure TApiClientOfflineTests.Curl_RejectsNonCurl;
begin
  Chk.WillRaise(
    procedure
    begin
      ApiFromCurl('wget http://h').Free;
    end, EApiCurl);

  Chk.WillRaise(
    procedure
    begin
      ApiFromCurl('curl -H "A: b"').Free;
    end, EApiCurl);
end;

procedure TApiClientOfflineTests.History_StoresWithoutAuthorization;
begin
  var LFile := TPath.Combine(TPath.GetTempPath, 'lumi-api-history-' + TGUID.NewGuid.ToString + '.jsonl');
  var LHistory := TApiHistory.Create(LFile);
  try
    var LItem := TApiItem.Create(nil);
    var LResp := TApiResponse.Create;
    try
      LItem.Name := 'a';
      LItem.Url := '{{base}}/a';
      LItem.Headers := [TApiKeyValue.Create('Authorization', 'Bearer secret'), TApiKeyValue.Create('X', '1')];
      LItem.Auth.Kind := aakBearer;
      LItem.Auth.Token := 'secret';
      LResp.Method := 'GET';
      LResp.Url := 'http://h/a';
      LResp.StatusCode := 200;
      LResp.ElapsedMs := 12;
      LResp.Body := TEncoding.UTF8.GetBytes('{"ok":true}');
      LHistory.Append(LItem, LResp);
      LResp.StatusCode := 404;
      LHistory.Append(LItem, LResp);
    finally
      LResp.Free;
      LItem.Free;
    end;

    Chk.IsFalse(TFile.ReadAllText(LFile).Contains('secret'), '토큰·Authorization 은 기록에 남지 않는다');
    var LRecent := LHistory.Recent;
    Chk.AreEqual(2, Integer(Length(LRecent)));
    Chk.AreEqual(404, LRecent[0].StatusCode, '최근 것부터');
    var LBack := ApiItemFromJson(LRecent[0].RequestJson);
    try
      Chk.AreEqual('{{base}}/a', LBack.Url, '다시 보내기용 원본(변수 그대로)');
      Chk.AreEqual(1, Integer(Length(LBack.Headers)));
    finally
      LBack.Free;
    end;
  finally
    LHistory.Clear;
    LHistory.Free;
  end;
end;

procedure TApiClientOfflineTests.PairsText_RoundTripAndDisabled;
begin
  var LPairs: TApiKeyValues := [TApiKeyValue.Create('Accept', 'application/json'),
    TApiKeyValue.Create('X-Off', 'a: b', False), TApiKeyValue.Create('Empty', '')];
  var LText := ApiPairsToText(LPairs, ': ');
  Chk.AreEqual('Accept: application/json' + sLineBreak + '#X-Off: a: b' + sLineBreak + 'Empty: ', LText);
  var LBack := ApiPairsFromText(LText + sLineBreak + sLineBreak + '  NoSep  ', ': ');
  Chk.AreEqual(4, Integer(Length(LBack)), '빈 줄은 건너뛴다');
  Chk.IsFalse(LBack[1].Enabled, '# 은 꺼 둔 것');
  Chk.AreEqual('a: b', LBack[1].Value, '첫 구분자에서만 자른다');
  Chk.AreEqual('NoSep', LBack[3].Name);
  Chk.AreEqual('', LBack[3].Value);

  var LQuery := ApiPairsFromText('q = a b' + #10 + 'x=1=2', '=');
  Chk.AreEqual('a b', LQuery[0].Value, '구분자 앞뒤 공백은 지우고 값 안 공백은 둔다');
  Chk.AreEqual('1=2', LQuery[1].Value);
end;

procedure TApiClientOfflineTests.Save_KeepsExistingBomAndLineEnds;
begin
  var LFile := TPath.Combine(TPath.GetTempPath, 'lumi-api-style-' + TGUID.NewGuid.ToString + API_EXT);
  try
    var LColl := TApiCollection.FromJson(SampleJson);
    try
      // 스캐폴드가 찍은 꼴(BOM·CRLF) — 다시 저장해도 바이트가 같아야 한다.
      var LScaffolded := SampleJson.Replace(#10, #13#10) + #13#10;
      TFile.WriteAllText(LFile, LScaffolded, TUTF8Encoding.Create(True));
      var LBefore := TFile.ReadAllBytes(LFile);
      LColl.SaveToFile(LFile);
      Chk.AreEqual(TEncoding.UTF8.GetString(LBefore), TEncoding.UTF8.GetString(TFile.ReadAllBytes(LFile)),
        '있던 파일의 BOM·줄 끝을 따른다');

      // LF·BOM 없음도 그대로.
      TFile.WriteAllText(LFile, SampleJson + #10, TUTF8Encoding.Create(False));
      LColl.SaveToFile(LFile);
      var LBytes := TFile.ReadAllBytes(LFile);
      Chk.AreNotEqual($EF, LBytes[0], 'BOM 을 더하지 않는다');
      Chk.IsFalse(TEncoding.UTF8.GetString(LBytes).Contains(#13), 'CR 을 더하지 않는다');

      // 새 파일은 CRLF.
      TFile.Delete(LFile);
      LColl.SaveToFile(LFile);
      Chk.IsTrue(TEncoding.UTF8.GetString(TFile.ReadAllBytes(LFile)).Contains(#13#10));
    finally
      LColl.Free;
    end;
  finally
    if TFile.Exists(LFile) then
    begin
      TFile.Delete(LFile);
    end;
  end;
end;

initialization
  RegisterTest(TApiClientOfflineTests);

end.
