unit System.Internal.LeakTrack;

(* Memory leak report (Delphi's ReportMemoryLeaksOnShutdown, d7studio's Memory Leaks view) for a program run from
   the IDE: when the environment variable LUMI_LEAKS names a file, the memory manager is wrapped - every block
   allocated after this unit started is remembered with the return addresses that asked for it - and at the end,
   after every other unit and package has finalized, the blocks still allocated are written to that file, one JSON
   object a line, grouped by what they are:

     {"kind":"class","name":"TList","count":2,"bytes":80,"stack":["Hello.exe+1A2B","rtl100.fpl+3C4D"]}
     {"kind":"string","name":"UnicodeString","count":1,"bytes":40,"sample":"abc"}
     {"kind":"block","name":"","count":3,"bytes":96,"stack":[...]}
     {"kind":"done","count":6,"bytes":216}

   It is the first unit of the rtlwin package: it starts right after System and ends right before it, so what the
   rtl and ui packages free in their finalization is not reported. Without the variable it does nothing. It uses
   System alone (and kernel32): nothing here allocates from the heap it watches. *)

{ built with FPC's RTL (its own modes there): the platform's dialect }
{$mode unleashed}
{$H+}

interface

implementation

const
  Kernel = 'kernel32.dll';
  { the RTL's own frames (GetMem, NewInstance, Create) come first }
  StackDepth = 12;
  MEM_COMMIT = $1000;
  MEM_RESERVE = $2000;
  MEM_RELEASE = $8000;
  PAGE_READWRITE = $04;
  GENERIC_WRITE = $40000000;
  CREATE_ALWAYS = 2;
  FILE_ATTRIBUTE_NORMAL = $80;
  CP_UTF8 = 65001;
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS = 4;
  GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT = 2;
  PAGE_NOACCESS = $01;
  PAGE_GUARD = $100;
  StringHeader = 16;

type
  TMemoryBasicInformation = record
    BaseAddress, AllocationBase: Pointer;
    AllocationProtect: DWord;
    PartitionId: Word;
    RegionSize: PtrUInt;
    State, Protect, Type_: DWord;
  end;

function GetEnvironmentVariableW(AName: PWideChar; ABuffer: PWideChar; ASize: DWord): DWord; stdcall; external Kernel;
function VirtualAlloc(AAddress: Pointer; ASize: PtrUInt; AType, AProtect: DWord): Pointer; stdcall; external Kernel;
function VirtualFree(AAddress: Pointer; ASize: PtrUInt; AType: DWord): LongBool; stdcall; external Kernel;
function VirtualQuery(AAddress: Pointer; var AInfo: TMemoryBasicInformation; ASize: PtrUInt): PtrUInt; stdcall; external Kernel;
function CreateFileW(AName: PWideChar; AAccess, AShare: DWord; ASecurity: Pointer; ACreation, AFlags: DWord;
  ATemplate: THandle): THandle; stdcall; external Kernel;
function WriteFile(AFile: THandle; const ABuffer; ACount: DWord; var AWritten: DWord; AOverlapped: Pointer): LongBool; stdcall;
  external Kernel;
function CloseHandle(AHandle: THandle): LongBool; stdcall; external Kernel;
function WideCharToMultiByte(ACodePage, AFlags: DWord; AWide: PWideChar; AWideCount: LongInt; AMulti: PAnsiChar;
  AMultiCount: LongInt; ADefault: PAnsiChar; AUsedDefault: Pointer): LongInt; stdcall; external Kernel;
function GetModuleHandleExW(AFlags: DWord; AName: Pointer; var AModule: THandle): LongBool; stdcall; external Kernel;
function GetModuleHandleW(AName: PWideChar): THandle; stdcall; external Kernel;
{ System's loop over the units' initialization (its return address is in a block made while a unit initialized) }
procedure InitializeUnits; external name 'FPC_INITIALIZEUNITS';
function GetModuleFileNameW(AModule: THandle; AName: PWideChar; ASize: DWord): DWord; stdcall; external Kernel;

type
  PEntry = ^TEntry;
  TEntry = record
    Block: Pointer;
    Size: PtrUInt;
    { made while the units initialized, by none of the program's own code: a library's lasting object (a
      singleton, a lock) - not reported }
    Library_: Boolean;
    Stack: array[0..StackDepth - 1] of CodePointer;
  end;
  PEntries = ^TEntries;
  TEntries = array[0..0] of TEntry;

var
  Active: Boolean;
  Old: TMemoryManager;
  TableLock: TRTLCriticalSection;
  Table: PEntries;
  Capacity, Count: PtrUInt;
  ReportName: array[0..1023] of WideChar;
  ProgramStart, ProgramEnd: PtrUInt;

{ ---- the table of live blocks: open addressing, linear probing, a power-of-two capacity ---- }

function Slot(ABlock: Pointer): PtrUInt; inline;
begin
  Result := ((PtrUInt(ABlock) shr 4) * PtrUInt($9E3779B97F4A7C15)) and (Capacity - 1);
end;

function NewTable(ACapacity: PtrUInt): PEntries;
begin
  Result := VirtualAlloc(nil, ACapacity * SizeOf(TEntry), MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
end;

procedure Insert(const AEntry: TEntry); forward;

procedure Grow;
begin
  var OldTable := Table;
  var OldCapacity := Capacity;
  var Bigger := NewTable(OldCapacity * 2);
  if Bigger = nil then
    Exit;
  Table := Bigger;
  Capacity := OldCapacity * 2;
  Count := 0;
  for var Index := 0 to OldCapacity - 1 do
    if OldTable^[Index].Block <> nil then
      Insert(OldTable^[Index]);
  VirtualFree(OldTable, 0, MEM_RELEASE);
end;

procedure Insert(const AEntry: TEntry);
begin
  if (Count + 1) * 2 > Capacity then
    Grow;
  var Index := Slot(AEntry.Block);
  while (Table^[Index].Block <> nil) and (Table^[Index].Block <> AEntry.Block) do
    Index := (Index + 1) and (Capacity - 1);
  if Table^[Index].Block = nil then
    Inc(Count);
  Table^[Index] := AEntry;
end;

procedure Remove(ABlock: Pointer);
begin
  var Index := Slot(ABlock);
  while Table^[Index].Block <> ABlock do
  begin
    if Table^[Index].Block = nil then
      Exit;
    Index := (Index + 1) and (Capacity - 1);
  end;
  { backward shift: the ones after it that belong before the gap move up }
  var Gap := Index;
  var Next := (Gap + 1) and (Capacity - 1);
  while Table^[Next].Block <> nil do
  begin
    var Home := Slot(Table^[Next].Block);
    { Next may fill the gap when its home is not in (Gap, Next] (cyclically) }
    var Fits := if Gap <= Next then (Home <= Gap) or (Home > Next) else (Home <= Gap) and (Home > Next);
    if Fits then
    begin
      Table^[Gap] := Table^[Next];
      Gap := Next;
    end;
    Next := (Next + 1) and (Capacity - 1);
  end;
  Table^[Gap].Block := nil;
  Dec(Count);
end;

{ ---- the wrapped memory manager ---- }

procedure Remember(ABlock: Pointer; ASize: PtrUInt; AFrame: Pointer);
var
  Entry: TEntry;
begin
  Entry.Block := ABlock;
  Entry.Size := ASize;
  { the return addresses: the frame pointers' chain, while it goes up the stack }
  var Frame := AFrame;
  var InInitialization := False;
  var InProgram := False;
  for var Depth := 0 to StackDepth - 1 do
  begin
    Entry.Stack[Depth] := nil;
    if Frame = nil then
      Continue;
    Entry.Stack[Depth] := get_caller_addr(Frame);
    var Address := PtrUInt(Entry.Stack[Depth]);
    if (Address >= ProgramStart) and (Address < ProgramEnd) then
      InProgram := True;
    { a return address a little past the loop's start: the call of a unit's initialization }
    if (Address > PtrUInt(@InitializeUnits)) and (Address < PtrUInt(@InitializeUnits) + 512) then
      InInitialization := True;
    var Caller := get_caller_frame(Frame);
    if (PtrUInt(Caller) <= PtrUInt(Frame)) or (PtrUInt(Caller) - PtrUInt(Frame) > 1024 * 1024) then
      Frame := nil
    else
      Frame := Caller;
  end;
  Entry.Library_ := InInitialization and not InProgram;
  EnterCriticalSection(TableLock);
  try
    Insert(Entry);
  finally
    LeaveCriticalSection(TableLock);
  end;
end;

procedure Forget(ABlock: Pointer);
begin
  EnterCriticalSection(TableLock);
  try
    Remove(ABlock);
  finally
    LeaveCriticalSection(TableLock);
  end;
end;

function TrackGetMem(ASize: PtrUInt): Pointer;
begin
  Result := Old.Getmem(ASize);
  if Result <> nil then
    Remember(Result, ASize, get_frame);
end;

function TrackFreeMem(ABlock: Pointer): PtrUInt;
begin
  if ABlock <> nil then
    Forget(ABlock);
  Result := Old.Freemem(ABlock);
end;

function TrackFreeMemSize(ABlock: Pointer; ASize: PtrUInt): PtrUInt;
begin
  if ABlock <> nil then
    Forget(ABlock);
  Result := Old.FreememSize(ABlock, ASize);
end;

function TrackAllocMem(ASize: PtrUInt): Pointer;
begin
  Result := Old.AllocMem(ASize);
  if Result <> nil then
    Remember(Result, ASize, get_frame);
end;

function TrackReAllocMem(var ABlock: Pointer; ASize: PtrUInt): Pointer;
begin
  var Before := ABlock;
  Result := Old.ReAllocMem(ABlock, ASize);
  if Before <> nil then
    Forget(Before);
  if ABlock <> nil then
    Remember(ABlock, ASize, get_frame);
end;

{ ---- the report ---- }

var
  OutFile: THandle;
  Line: array[0..4095] of AnsiChar;
  LineLength: Integer;

procedure Put(const AText: ShortString);
begin
  for var Index := 1 to Length(AText) do
    if LineLength < High(Line) then
    begin
      Line[LineLength] := AText[Index];
      Inc(LineLength);
    end;
end;

procedure PutNumber(AValue: QWord);
var
  Digits: ShortString;
begin
  Str(AValue, Digits);
  Put(Digits);
end;

procedure PutHex(AValue: QWord);
const
  HexDigits: array[0..15] of AnsiChar = '0123456789ABCDEF';
var
  Text: ShortString;
begin
  Text := '';
  repeat
    Text := HexDigits[AValue and 15] + Text;
    AValue := AValue shr 4;
  until AValue = 0;
  Put(Text);
end;

{ UTF-16 characters as JSON text's (a string's sample, a module's name), in quotes or not }
procedure PutWide(AText: PWideChar; ACount: Integer; AQuoted: Boolean = True);
var
  Utf8: array[0..1023] of AnsiChar;
begin
  if AQuoted then
    Put('"');
  var Made := WideCharToMultiByte(CP_UTF8, 0, AText, ACount, @Utf8[0], High(Utf8), nil, nil);
  for var Index := 0 to Made - 1 do
    case Utf8[Index] of
      '"': Put('\"');
      '\': Put('\\');
      #0..#31: Put(' ');
    else
      if LineLength < High(Line) then
      begin
        Line[LineLength] := Utf8[Index];
        Inc(LineLength);
      end;
    end;
  if AQuoted then
    Put('"');
end;

procedure EndLine;
var
  Written: DWord;
begin
  Put(#10);
  WriteFile(OutFile, Line[0], LineLength, Written, nil);
  LineLength := 0;
end;

function Readable(AAddress: Pointer; ASize: PtrUInt): Boolean;
var
  Info: TMemoryBasicInformation;
begin
  Result := (PtrUInt(AAddress) >= $10000) and (VirtualQuery(AAddress, Info, SizeOf(Info)) = SizeOf(Info)) and
    (Info.State = MEM_COMMIT) and ((Info.Protect and (PAGE_NOACCESS or PAGE_GUARD)) = 0) and
    (PtrUInt(AAddress) + ASize <= PtrUInt(Info.BaseAddress) + Info.RegionSize);
end;

{ what a block is: an object (its first word a class's VMT: the instance size, then its negative), a string (its
  header: code page, element size, reference count, length), else a block }
procedure Classify(const AEntry: TEntry; out AKind: ShortString; out AName: ShortString; out AString: Boolean);
begin
  AKind := 'block';
  AName := '';
  AString := False;
  var Block := AEntry.Block;
  if AEntry.Size >= SizeOf(Pointer) then
  begin
    var Vmt := PPointer(Block)^;
    if Readable(Vmt, 4 * SizeOf(Pointer)) and (PSizeInt(Vmt)^ > 0) and (PSizeUInt(Vmt)^ <= AEntry.Size) and
      (PSizeInt(PByte(Vmt) + SizeOf(Pointer))^ = -PSizeInt(Vmt)^) then
    begin
      var NameAt := PPointer(PByte(Vmt) + 3 * SizeOf(Pointer))^;
      if Readable(NameAt, 1) and Readable(NameAt, 1 + PByte(NameAt)^) then
      begin
        AKind := 'class';
        AName := PShortString(NameAt)^;
        Exit;
      end;
    end;
  end;
  { a string's header (FPC's, 64-bit): code page (2), element size (2), reference count (4), length (8) }
  if AEntry.Size >= StringHeader then
  begin
    var ElementSize := PWord(PByte(Block) + 2)^;
    var References := PLongInt(PByte(Block) + 4)^;
    var Length_ := PSizeInt(PByte(Block) + 8)^;
    if ((ElementSize = 1) or (ElementSize = 2)) and (References >= 1) and (Length_ >= 0) and
      (PtrUInt(StringHeader + (Length_ + 1) * ElementSize) <= AEntry.Size) then
    begin
      AKind := 'string';
      AName := if ElementSize = 2 then 'UnicodeString' else 'AnsiString';
      AString := True;
    end;
  end;
end;

procedure PutStack(const AEntry: TEntry);
var
  Module: THandle;
  ModuleName: array[0..511] of WideChar;
begin
  Put(',"stack":[');
  var First := True;
  for var Depth := 0 to StackDepth - 1 do
  begin
    var Address := AEntry.Stack[Depth];
    if Address = nil then
      Break;
    if not First then
      Put(',');
    First := False;
    Module := 0;
    if GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS or GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, Address, Module) and
      (Module <> 0) then
    begin
      var Length_ := GetModuleFileNameW(Module, @ModuleName[0], High(ModuleName));
      { the file's name alone }
      var Start := Length_;
      while (Start > 0) and (ModuleName[Start - 1] <> '\') do
        Dec(Start);
      Put('"');
      PutWide(@ModuleName[Start], Length_ - Start, False);
      Put('+');
      PutHex(PtrUInt(Address) - PtrUInt(Module));
      Put('"');
    end
    else
    begin
      Put('"$');
      PutHex(PtrUInt(Address));
      Put('"');
    end;
  end;
  Put(']');
end;

procedure Report;
var
  Kind, Name, OtherKind, OtherName: ShortString;
  IsString, OtherString: Boolean;
begin
  OutFile := CreateFileW(@ReportName[0], GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if (OutFile = 0) or (OutFile = THandle(-1)) then
    Exit;
  var TotalCount: QWord := 0;
  var TotalBytes: QWord := 0;
  { a group a line: the first block of a kind and name not reported yet, with every one like it }
  for var Index := 0 to Capacity - 1 do
  begin
    if (Table^[Index].Block = nil) or Table^[Index].Library_ then
      Continue;
    Classify(Table^[Index], Kind, Name, IsString);
    var GroupCount: QWord := 0;
    var GroupBytes: QWord := 0;
    var Sample := Table^[Index];
    for var Other := Index to Capacity - 1 do
      if (Table^[Other].Block <> nil) and not Table^[Other].Library_ then
      begin
        Classify(Table^[Other], OtherKind, OtherName, OtherString);
        if (OtherKind = Kind) and (OtherName = Name) then
        begin
          Inc(GroupCount);
          Inc(GroupBytes, Table^[Other].Size);
          { reported: out of the table (not freed - the program is ending) }
          if Other <> Index then
            Table^[Other].Block := nil;
        end;
      end;
    Inc(TotalCount, GroupCount);
    Inc(TotalBytes, GroupBytes);
    Put('{"kind":"');
    Put(Kind);
    Put('","name":"');
    Put(Name);
    Put('","count":');
    PutNumber(GroupCount);
    Put(',"bytes":');
    PutNumber(GroupBytes);
    if IsString then
    begin
      var Length_ := PSizeInt(PByte(Sample.Block) + 8)^;
      if Length_ > 60 then
        Length_ := 60;
      Put(',"sample":');
      if PWord(PByte(Sample.Block) + 2)^ = 2 then
        PutWide(PWideChar(PByte(Sample.Block) + StringHeader), Length_)
      else
      begin
        Put('"');
        for var CharIndex := 0 to Length_ - 1 do
        begin
          var Ch := PAnsiChar(PByte(Sample.Block) + StringHeader)[CharIndex];
          if (Ch = '"') or (Ch = '\') or (Ch < ' ') then
            Put(' ')
          else
            Put(Ch);
        end;
        Put('"');
      end;
    end;
    PutStack(Sample);
    Put('}');
    EndLine;
    Table^[Index].Block := nil;
  end;
  Put('{"kind":"done","count":');
  PutNumber(TotalCount);
  Put(',"bytes":');
  PutNumber(TotalBytes);
  Put('}');
  EndLine;
  CloseHandle(OutFile);
end;

var
  Tracking: TMemoryManager;

initialization
  if GetEnvironmentVariableW('LUMI_LEAKS', @ReportName[0], High(ReportName)) > 0 then
  begin
    { the program's own module: its image (the PE header's SizeOfImage) }
    ProgramStart := GetModuleHandleW(nil);
    var PeHeader := PByte(ProgramStart) + PLongInt(PByte(ProgramStart) + $3C)^;
    ProgramEnd := ProgramStart + PDWord(PeHeader + 24 + 56)^;
    Capacity := 1 shl 16;
    Table := NewTable(Capacity);
    if Table <> nil then
    begin
      InitCriticalSection(TableLock);
      GetMemoryManager(Old);
      Tracking := Old;
      Tracking.Getmem := @TrackGetMem;
      Tracking.Freemem := @TrackFreeMem;
      Tracking.FreememSize := @TrackFreeMemSize;
      Tracking.AllocMem := @TrackAllocMem;
      Tracking.ReAllocMem := @TrackReAllocMem;
      SetMemoryManager(Tracking);
      Active := True;
    end;
  end;

finalization
  if Active then
  begin
    { what is still allocated now is the program's leaks: the old manager again, then the report }
    SetMemoryManager(Old);
    Active := False;
    Report;
  end;
end.
