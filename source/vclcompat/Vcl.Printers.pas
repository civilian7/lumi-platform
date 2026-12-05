unit Vcl.Printers;

{ Delphi's Vcl.Printers for MoonCompiler (FPC): the printers Windows knows
  and a GDI print job on one of them. Printer is the process' TPrinter;
  BeginDoc / NewPage / EndDoc make the job, Canvas draws on the current page
  (device pixels of the printer), Abort drops the job.

  The printer's settings are its DEVMODE (GetPrinter / SetPrinter hand it
  over as a global memory handle, as Delphi does); Orientation and Copies
  change it. }

interface

uses
  Winapi.Windows, Winapi.WinSpool, SysUtils, Classes, System.UITypes, Vcl.Graphics;

type
  TPrinterOrientation = System.UITypes.TPrinterOrientation;
const
  poPortrait = System.UITypes.poPortrait;
  poLandscape = System.UITypes.poLandscape;
type
  TPrinterCapability = (pcCopies, pcOrientation, pcCollation);
  TPrinterCapabilities = set of TPrinterCapability;
  EPrinter = class(Exception);

  TPrinter = class
  private
    FPrinters: TStringList;
    FPrinterIndex: Integer;
    FDevMode: HGLOBAL;
    FHandle: HDC;
    FCanvas: TCanvas;
    FPrinting: Boolean;
    FAborted: Boolean;
    FPageNumber: Integer;
    FTitle: string;
    FFileName: string;
    function GetPrinters: TStrings;
    function GetPrinterIndex: Integer;
    procedure SetPrinterIndex(AValue: Integer);
    function GetDeviceName: string;
    procedure LoadDevMode;
    function LockDevMode: PDeviceModeW;
    procedure UnlockDevMode;
    function GetHandle: HDC;
    procedure FreeHandle;
    function GetCanvas: TCanvas;
    function GetPageWidth: Integer;
    function GetPageHeight: Integer;
    function GetOrientation: TPrinterOrientation;
    procedure SetOrientation(AValue: TPrinterOrientation);
    function GetCopies: Integer;
    procedure SetCopies(AValue: Integer);
    function GetCapabilities: TPrinterCapabilities;
  public
    constructor Create;
    destructor Destroy; override;
    procedure BeginDoc;
    procedure EndDoc;
    procedure NewPage;
    procedure Abort;
    procedure Refresh;
    { the selected printer: device name, driver, port and its DEVMODE (a
      global memory handle the printer keeps owning) }
    procedure GetPrinter(ADevice, ADriver, APort: PChar; var ADeviceMode: THandle);
    { select by device name; ADeviceMode (may be 0) becomes the printer's
      settings - the printer takes it over }
    procedure SetPrinter(ADevice, ADriver, APort: PChar; ADeviceMode: THandle);
    { the driver's settings dialog for the selected printer }
    function PropertiesDlg(AOwner: HWND = 0): Boolean;
    property Aborted: Boolean read FAborted;
    property Canvas: TCanvas read GetCanvas;
    property Capabilities: TPrinterCapabilities read GetCapabilities;
    property Copies: Integer read GetCopies write SetCopies;
    { print to this file instead of the device ('' the device) }
    property FileName: string read FFileName write FFileName;
    property Handle: HDC read GetHandle;
    property Orientation: TPrinterOrientation read GetOrientation write SetOrientation;
    property PageHeight: Integer read GetPageHeight;
    property PageWidth: Integer read GetPageWidth;
    property PageNumber: Integer read FPageNumber;
    property PrinterIndex: Integer read GetPrinterIndex write SetPrinterIndex;
    property Printing: Boolean read FPrinting;
    property Printers: TStrings read GetPrinters;
    property Title: string read FTitle write FTitle;
  end;

function Printer: TPrinter;
function SetPrinter(ANewPrinter: TPrinter): TPrinter;

implementation

type
  { PRINTER_INFO_4W }
  TPrinterInfo4 = record
    pPrinterName: PWideChar;
    pServerName: PWideChar;
    Attributes: DWORD;
  end;
  PPrinterInfo4 = ^TPrinterInfo4;

function GetDefaultPrinterW(pszBuffer: PWideChar; var pcchBuffer: DWORD): BOOL; stdcall;
  external 'winspool.drv' name 'GetDefaultPrinterW';

var
  ThePrinter: TPrinter;

function Printer: TPrinter;
begin
  if not Assigned(ThePrinter) then
    ThePrinter := TPrinter.Create;
  Result := ThePrinter;
end;

function SetPrinter(ANewPrinter: TPrinter): TPrinter;
begin
  Result := ThePrinter;
  ThePrinter := ANewPrinter;
end;

constructor TPrinter.Create;
begin
  inherited Create;
  FPrinterIndex := -1;
end;

destructor TPrinter.Destroy;
begin
  if FPrinting then
    Abort;
  FreeHandle;
  FCanvas.Free;
  if FDevMode <> 0 then
    GlobalFree(FDevMode);
  FPrinters.Free;
  inherited Destroy;
end;

procedure TPrinter.Refresh;
begin
  FreeAndNil(FPrinters);
  FPrinterIndex := -1;
  FreeHandle;
  if FDevMode <> 0 then
  begin
    GlobalFree(FDevMode);
    FDevMode := 0;
  end;
end;

function TPrinter.GetPrinters: TStrings;
var
  Needed, Returned: DWORD;
begin
  if not Assigned(FPrinters) then
  begin
    FPrinters := TStringList.Create;
    Needed := 0;
    Returned := 0;
    EnumPrintersW(PRINTER_ENUM_LOCAL or PRINTER_ENUM_CONNECTIONS, nil, 4, nil, 0, @Needed, @Returned);
    if Needed > 0 then
    begin
      var Buffer: TBytes;
      SetLength(Buffer, Needed);
      if EnumPrintersW(PRINTER_ENUM_LOCAL or PRINTER_ENUM_CONNECTIONS, nil, 4, @Buffer[0], Needed, @Needed, @Returned) then
      begin
        var Info := PPrinterInfo4(@Buffer[0]);
        for var Index := 0 to Integer(Returned) - 1 do
        begin
          FPrinters.Add(Info^.pPrinterName);
          Inc(Info);
        end;
      end;
    end;
  end;
  Result := FPrinters;
end;

function TPrinter.GetPrinterIndex: Integer;
var
  Name: array[0..511] of WideChar;
  Size: DWORD;
begin
  if FPrinterIndex < 0 then
  begin
    Size := Length(Name);
    if GetDefaultPrinterW(@Name[0], Size) then
      FPrinterIndex := Printers.IndexOf(string(PWideChar(@Name[0])));
    if (FPrinterIndex < 0) and (Printers.Count > 0) then
      FPrinterIndex := 0;
  end;
  Result := FPrinterIndex;
end;

procedure TPrinter.SetPrinterIndex(AValue: Integer);
begin
  if FPrinting then
    raise EPrinter.Create('Printing in progress');
  if (AValue < -1) or (AValue >= Printers.Count) then
    raise EPrinter.Create('Printer index out of range');
  if AValue = -1 then
    AValue := -1;
  FPrinterIndex := AValue;
  FreeHandle;
  if FDevMode <> 0 then
  begin
    GlobalFree(FDevMode);
    FDevMode := 0;
  end;
end;

function TPrinter.GetDeviceName: string;
begin
  var Index := GetPrinterIndex;
  if Index < 0 then
    raise EPrinter.Create('There is no printer');
  Result := Printers[Index];
end;

{ the printer's current settings, from the driver }
procedure TPrinter.LoadDevMode;
var
  PrinterHandle: THandle;
begin
  if FDevMode <> 0 then
    Exit;
  var Device := GetDeviceName;
  if not OpenPrinterW(PWideChar(Device), @PrinterHandle, nil) then
    RaiseLastOSError;
  try
    var Size := DocumentPropertiesW(0, PrinterHandle, PWideChar(Device), nil, nil, 0);
    if Size <= 0 then
      RaiseLastOSError;
    FDevMode := GlobalAlloc(GHND, Size);
    var Mode := PDeviceModeW(GlobalLock(FDevMode));
    try
      DocumentPropertiesW(0, PrinterHandle, PWideChar(Device), Mode, nil, DM_OUT_BUFFER);
    finally
      GlobalUnlock(FDevMode);
    end;
  finally
    ClosePrinter(PrinterHandle);
  end;
end;

function TPrinter.LockDevMode: PDeviceModeW;
begin
  LoadDevMode;
  Result := PDeviceModeW(GlobalLock(FDevMode));
end;

procedure TPrinter.UnlockDevMode;
begin
  GlobalUnlock(FDevMode);
end;

function TPrinter.GetHandle: HDC;
begin
  if FHandle = 0 then
  begin
    var Mode := LockDevMode;
    try
      FHandle := CreateDCW(nil, PWideChar(GetDeviceName), nil, Mode);
    finally
      UnlockDevMode;
    end;
    if FHandle = 0 then
      RaiseLastOSError;
    if Assigned(FCanvas) then
      FCanvas.Handle := FHandle;
  end;
  Result := FHandle;
end;

procedure TPrinter.FreeHandle;
begin
  if FHandle <> 0 then
  begin
    if Assigned(FCanvas) then
      FCanvas.Handle := 0;
    DeleteDC(FHandle);
    FHandle := 0;
  end;
end;

function TPrinter.GetCanvas: TCanvas;
begin
  if not Assigned(FCanvas) then
    FCanvas := TCanvas.Create;
  FCanvas.Handle := GetHandle;
  Result := FCanvas;
end;

procedure TPrinter.BeginDoc;
var
  DocInfo: TDocInfoW;
begin
  if FPrinting then
    raise EPrinter.Create('Printing in progress');
  FAborted := False;
  FPageNumber := 1;
  DocInfo := Default(TDocInfoW);
  DocInfo.cbSize := SizeOf(DocInfo);
  DocInfo.lpszDocName := PWideChar(FTitle);
  if FFileName <> '' then
    DocInfo.lpszOutput := PWideChar(FFileName);
  if StartDocW(GetHandle, @DocInfo) <= 0 then
    RaiseLastOSError;
  FPrinting := True;
  StartPage(FHandle);
end;

procedure TPrinter.NewPage;
begin
  if not FPrinting then
    raise EPrinter.Create('Not printing');
  EndPage(FHandle);
  StartPage(FHandle);
  Inc(FPageNumber);
  { the device context forgets the selected objects with each page }
  if Assigned(FCanvas) then
  begin
    FCanvas.Handle := 0;
    FCanvas.Handle := FHandle;
  end;
end;

procedure TPrinter.EndDoc;
begin
  if not FPrinting then
    raise EPrinter.Create('Not printing');
  EndPage(FHandle);
  if not FAborted then
    Winapi.Windows.EndDoc(FHandle);
  FPrinting := False;
  FAborted := False;
  FPageNumber := 0;
  FreeHandle;
end;

procedure TPrinter.Abort;
begin
  if not FPrinting then
    raise EPrinter.Create('Not printing');
  AbortDoc(FHandle);
  FAborted := True;
  FPrinting := False;
  FreeHandle;
end;

function TPrinter.GetPageWidth: Integer;
begin
  Result := GetDeviceCaps(GetHandle, HORZRES);
end;

function TPrinter.GetPageHeight: Integer;
begin
  Result := GetDeviceCaps(GetHandle, VERTRES);
end;

function TPrinter.GetOrientation: TPrinterOrientation;
begin
  var Mode := LockDevMode;
  try
    Result := if Mode^.dmOrientation = DMORIENT_LANDSCAPE then poLandscape else poPortrait;
  finally
    UnlockDevMode;
  end;
end;

procedure TPrinter.SetOrientation(AValue: TPrinterOrientation);
begin
  var Mode := LockDevMode;
  try
    Mode^.dmOrientation := if AValue = poLandscape then DMORIENT_LANDSCAPE else DMORIENT_PORTRAIT;
    Mode^.dmFields := Mode^.dmFields or DM_ORIENTATION;
  finally
    UnlockDevMode;
  end;
  FreeHandle;
end;

function TPrinter.GetCopies: Integer;
begin
  var Mode := LockDevMode;
  try
    Result := Mode^.dmCopies;
  finally
    UnlockDevMode;
  end;
end;

procedure TPrinter.SetCopies(AValue: Integer);
begin
  var Mode := LockDevMode;
  try
    Mode^.dmCopies := AValue;
    Mode^.dmFields := Mode^.dmFields or DM_COPIES;
  finally
    UnlockDevMode;
  end;
  FreeHandle;
end;

function TPrinter.GetCapabilities: TPrinterCapabilities;
begin
  Result := [];
  var Mode := LockDevMode;
  try
    if Mode^.dmFields and DM_COPIES <> 0 then Include(Result, pcCopies);
    if Mode^.dmFields and DM_ORIENTATION <> 0 then Include(Result, pcOrientation);
    if Mode^.dmFields and DM_COLLATE <> 0 then Include(Result, pcCollation);
  finally
    UnlockDevMode;
  end;
end;

procedure TPrinter.GetPrinter(ADevice, ADriver, APort: PChar; var ADeviceMode: THandle);
begin
  var Device := GetDeviceName;
  if Assigned(ADevice) then
    StrPLCopy(ADevice, Device, 255);
  if Assigned(ADriver) then
    ADriver^ := #0;
  if Assigned(APort) then
    APort^ := #0;
  LoadDevMode;
  ADeviceMode := FDevMode;
end;

procedure TPrinter.SetPrinter(ADevice, ADriver, APort: PChar; ADeviceMode: THandle);
begin
  var Index := Printers.IndexOf(string(ADevice));
  if Index < 0 then
  begin
    { a printer added since the list was made }
    FreeAndNil(FPrinters);
    Index := Printers.IndexOf(string(ADevice));
    if Index < 0 then
      raise EPrinter.CreateFmt('Unknown printer: %s', [string(ADevice)]);
  end;
  if HGLOBAL(ADeviceMode) = FDevMode then
  begin
    FPrinterIndex := Index;
    FreeHandle;
    Exit;
  end;
  SetPrinterIndex(Index);
  FDevMode := HGLOBAL(ADeviceMode);
end;

function TPrinter.PropertiesDlg(AOwner: HWND): Boolean;
var
  PrinterHandle: THandle;
begin
  var Device := GetDeviceName;
  if not OpenPrinterW(PWideChar(Device), @PrinterHandle, nil) then
    Exit(False);
  try
    var Mode := LockDevMode;
    try
      Result := DocumentPropertiesW(AOwner, PrinterHandle, PWideChar(Device), Mode, Mode,
        DM_IN_BUFFER or DM_OUT_BUFFER or DM_IN_PROMPT) = IDOK;
    finally
      UnlockDevMode;
    end;
  finally
    ClosePrinter(PrinterHandle);
  end;
  FreeHandle;
end;

initialization

finalization
  FreeAndNil(ThePrinter);

end.
