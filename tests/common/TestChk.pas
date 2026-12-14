unit TestChk;

{ The tests' assertions (DUnitX's Assert, as the ported tests wrote them) over fpcunit: a failed one fails the test. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  Data.DB,
  fpcunit;
{$ENDREGION}

type
  /// <summary>DUnitX 의 Assert 자리 — 원본 시험의 단언을 fpcunit 실패로 바꾼다.</summary>
  Chk = class
  public
    class procedure AreEqual(AExpected, AActual: Integer; const AMsg: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: Int64; const AMsg: string = ''); overload; static;
    class procedure AreEqual(const AExpected, AActual: string; const AMsg: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: Boolean; const AMsg: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual: TFieldType; const AMsg: string = ''); overload; static;
    class procedure AreEqual(AExpected, AActual, ADelta: Double; const AMsg: string = ''); overload; static;
    class procedure AreNotEqual(AUnexpected, AActual: Integer; const AMsg: string = ''); overload; static;
    class procedure AreNotEqual(const AUnexpected, AActual: string; const AMsg: string = ''); overload; static;
    class procedure Contains(const AText, ASub: string; const AMsg: string = ''); static;
    class procedure IsTrue(ACondition: Boolean; const AMsg: string = ''); static;
    class procedure IsFalse(ACondition: Boolean; const AMsg: string = ''); static;
    class procedure IsNull(AValue: TObject; const AMsg: string = ''); static;
    class procedure IsNotNull(AValue: TObject; const AMsg: string = ''); static;
    class procedure WillRaise(const AProc: TProc; AClass: ExceptClass; const AMsg: string = ''); static;
  end;


implementation

class procedure Chk.AreEqual(AExpected, AActual: Integer; const AMsg: string);
begin
  if AExpected <> AActual then
    TAssert.Fail(Format('%s: expected %d but was %d', [AMsg, AExpected, AActual]));
end;

class procedure Chk.AreEqual(AExpected, AActual: Int64; const AMsg: string);
begin
  if AExpected <> AActual then
    TAssert.Fail(Format('%s: expected %d but was %d', [AMsg, AExpected, AActual]));
end;

class procedure Chk.AreEqual(const AExpected, AActual: string; const AMsg: string);
begin
  if AExpected <> AActual then
    TAssert.Fail(Format('%s: expected "%s" but was "%s"', [AMsg, AExpected, AActual]));
end;

class procedure Chk.AreEqual(AExpected, AActual: Boolean; const AMsg: string);
begin
  if AExpected <> AActual then
    TAssert.Fail(Format('%s: expected %s but was %s', [AMsg, BoolToStr(AExpected, True), BoolToStr(AActual, True)]));
end;

class procedure Chk.AreEqual(AExpected, AActual: TFieldType; const AMsg: string);
begin
  if AExpected <> AActual then
    TAssert.Fail(Format('%s: expected field type %d but was %d', [AMsg, Ord(AExpected), Ord(AActual)]));
end;

class procedure Chk.AreEqual(AExpected, AActual, ADelta: Double; const AMsg: string);
begin
  if Abs(AExpected - AActual) > ADelta then
    TAssert.Fail(Format('%s: expected %g but was %g', [AMsg, AExpected, AActual]));
end;

class procedure Chk.AreNotEqual(AUnexpected, AActual: Integer; const AMsg: string);
begin
  if AUnexpected = AActual then
    TAssert.Fail(Format('%s: expected a value other than %d', [AMsg, AUnexpected]));
end;

class procedure Chk.AreNotEqual(const AUnexpected, AActual: string; const AMsg: string);
begin
  if AUnexpected = AActual then
    TAssert.Fail(Format('%s: expected a value other than "%s"', [AMsg, AUnexpected]));
end;

class procedure Chk.Contains(const AText, ASub: string; const AMsg: string);
begin
  if Pos(ASub, AText) = 0 then
    TAssert.Fail(Format('%s: "%s" not found in "%s"', [AMsg, ASub, AText]));
end;

class procedure Chk.IsTrue(ACondition: Boolean; const AMsg: string);
begin
  if not ACondition then
    TAssert.Fail(AMsg);
end;

class procedure Chk.IsFalse(ACondition: Boolean; const AMsg: string);
begin
  if ACondition then
    TAssert.Fail(AMsg);
end;

class procedure Chk.IsNull(AValue: TObject; const AMsg: string);
begin
  if AValue <> nil then
    TAssert.Fail(AMsg);
end;

class procedure Chk.IsNotNull(AValue: TObject; const AMsg: string);
begin
  if AValue = nil then
    TAssert.Fail(AMsg);
end;

class procedure Chk.WillRaise(const AProc: TProc; AClass: ExceptClass; const AMsg: string);
begin
  try
    AProc();
  except
    on E: Exception do
    begin
      if not (E is AClass) then
        TAssert.Fail(Format('%s: raised %s, expected %s', [AMsg, E.ClassName, AClass.ClassName]));
      Exit;
    end;
  end;
  TAssert.Fail(AMsg + ': no exception');
end;


end.
