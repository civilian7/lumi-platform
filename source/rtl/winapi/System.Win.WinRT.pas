unit System.Win.WinRT;

{ the platform's mode, written here: the RTL (FPC's units, in their own modes) is built with these units too }
{$mode unleashed}

{ Delphi's TWindowsString for MoonCompiler (FPC): an HSTRING that is deleted
  when the last copy of the record goes away. }

interface

uses
  Winapi.WinRT;

type
  TWindowsString = record
  private type
    TNexus = class(TInterfacedObject)
    private
      FString: HSTRING;
    public
      constructor Create(AString: HSTRING);
      destructor Destroy; override;
    end;
  private
    FNexus: IInterface;
    FHandle: HSTRING;
    FValid: Boolean;
  public
    constructor Create(const S: string);
    property Valid: Boolean read FValid;
    class operator Implicit(const S: TWindowsString): HSTRING; inline;
    class operator Explicit(const S: string): TWindowsString;
  end;

implementation

constructor TWindowsString.TNexus.Create(AString: HSTRING);
begin
  inherited Create;
  FString := AString;
end;

destructor TWindowsString.TNexus.Destroy;
begin
  WindowsDeleteString(FString);
  inherited;
end;

constructor TWindowsString.Create(const S: string);
begin
  FValid := WindowsCreateString(PWideChar(S), Length(S), FHandle) = 0;
  if FValid then
    FNexus := TNexus.Create(FHandle)
  else
    FNexus := nil;
end;

class operator TWindowsString.Implicit(const S: TWindowsString): HSTRING;
begin
  Result := S.FHandle;
end;

class operator TWindowsString.Explicit(const S: string): TWindowsString;
begin
  Result := TWindowsString.Create(S);
end;

end.
