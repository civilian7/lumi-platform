/// <summary>
///   What SC's hash and crypt tests (DUnitX) need to run as a console program: one line a check,
///   <c>ok &lt;name&gt;</c> or <c>FAIL &lt;name&gt;: &lt;why&gt;</c>, and an exit code that is not 0 when a check failed.
/// </summary>
/// <remarks>
///   The tests keep their DUnitX bodies: <c>Assert.X</c> became <c>Expect.X</c> (Assert is the language's own), the
///   fixtures' attributes became the RunTests procedure at the end of each test unit (port_tests.py writes it).
/// </remarks>
unit HashTestKit;

interface

{$REGION 'uses'}
uses
  System.SysUtils;
{$ENDREGION}

type
  /// <summary>A check that did not hold.</summary>
  EExpectFailed = class(Exception);

  /// <summary>DUnitX's Assert, the part SC's tests use.</summary>
  Expect = class
  public
    class procedure Fail(const AMessage: string); static;
    class procedure IsTrue(ACondition: Boolean; const AMessage: string = ''); static;
    class procedure IsFalse(ACondition: Boolean; const AMessage: string = ''); static;
    class procedure AreEqual(const AExpected, AActual: string; const AMessage: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: Integer; const AMessage: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: Cardinal; const AMessage: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: UInt64; const AMessage: string = ''); overload; static;
    class procedure AreNotEqual(const AExpected, AActual: string; const AMessage: string = ''); static;
    class procedure StartsWith(const APrefix, AValue: string; const AMessage: string = ''); static;
    class procedure WillRaise(const AProc: TProc; AClass: ExceptClass; const AMessage: string = ''); static;
  end;

/// <summary>Runs one test: prints <c>ok AName</c>, or <c>FAIL AName: ...</c> when a check failed or it raised.
///   ATearDown runs after it either way.</summary>
procedure RunTest(const AName: string; const ATest: TProc; const ATearDown: TProc = nil);

/// <summary>Prints the totals; the exit code is 1 when a test failed.</summary>
procedure FinishTests;

implementation

var
  GPassed: Integer;
  GFailed: Integer;

function Detail(const AMessage, AWhat: string): string;
begin
  if AMessage = '' then
    Result := AWhat
  else
    Result := AMessage + ': ' + AWhat;
end;

{$REGION 'Expect'}
class procedure Expect.Fail(const AMessage: string);
begin
  raise EExpectFailed.Create(AMessage);
end;

class procedure Expect.IsTrue(ACondition: Boolean; const AMessage: string);
begin
  if not ACondition then
    Fail(Detail(AMessage, 'expected True'));
end;

class procedure Expect.IsFalse(ACondition: Boolean; const AMessage: string);
begin
  if ACondition then
    Fail(Detail(AMessage, 'expected False'));
end;

class procedure Expect.AreEqual(const AExpected, AActual: string; const AMessage: string);
begin
  if AExpected <> AActual then
    Fail(Detail(AMessage, 'expected "' + AExpected + '", got "' + AActual + '"'));
end;

class procedure Expect.AreEqual(AExpected, AActual: Integer; const AMessage: string);
begin
  if AExpected <> AActual then
    Fail(Detail(AMessage, 'expected ' + IntToStr(AExpected) + ', got ' + IntToStr(AActual)));
end;

class procedure Expect.AreEqual(AExpected, AActual: Cardinal; const AMessage: string);
begin
  if AExpected <> AActual then
    Fail(Detail(AMessage, 'expected $' + IntToHex(AExpected, 8) + ', got $' + IntToHex(AActual, 8)));
end;

class procedure Expect.AreEqual(AExpected, AActual: UInt64; const AMessage: string);
begin
  if AExpected <> AActual then
    Fail(Detail(AMessage, 'expected $' + IntToHex(AExpected, 16) + ', got $' + IntToHex(AActual, 16)));
end;

class procedure Expect.AreNotEqual(const AExpected, AActual: string; const AMessage: string);
begin
  if AExpected = AActual then
    Fail(Detail(AMessage, 'both are "' + AActual + '"'));
end;

class procedure Expect.StartsWith(const APrefix, AValue: string; const AMessage: string);
begin
  if not AValue.StartsWith(APrefix) then
    Fail(Detail(AMessage, '"' + AValue + '" does not start with "' + APrefix + '"'));
end;

class procedure Expect.WillRaise(const AProc: TProc; AClass: ExceptClass; const AMessage: string);
begin
  try
    AProc();
  except
    on E: Exception do
    begin
      if E is AClass then
        Exit;

      Fail(Detail(AMessage, 'expected ' + AClass.ClassName + ', got ' + E.ClassName + ': ' + E.Message));
    end;
  end;

  Fail(Detail(AMessage, 'expected ' + AClass.ClassName + ', nothing was raised'));
end;
{$ENDREGION}

procedure RunTest(const AName: string; const ATest: TProc; const ATearDown: TProc);
begin
  var LFailure := '';
  try
    try
      ATest();
    finally
      if Assigned(ATearDown) then
        ATearDown();
    end;
  except
    on E: EExpectFailed do
      LFailure := E.Message;
    on E: Exception do
      LFailure := E.ClassName + ': ' + E.Message;
  end;

  if LFailure = '' then
  begin
    WriteLn('ok   ', AName);
    Inc(GPassed);
  end
  else
  begin
    WriteLn('FAIL ', AName, ': ', LFailure);
    Inc(GFailed);
  end;
end;

procedure FinishTests;
begin
  WriteLn(GPassed + GFailed, ' tests, ', GPassed, ' passed, ', GFailed, ' failed');
  if GFailed > 0 then
    ExitCode := 1;
end;

end.
