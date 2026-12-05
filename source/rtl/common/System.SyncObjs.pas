{
    This file is part of the Free Component Library (FCL)
    Copyright (c) 1998 by Florian Klaempfl
    member of the Free Pascal development team

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

 **********************************************************************}
{$mode objfpc}
{$modeswitch advancedrecords}
{$modeswitch functionreferences}
{$modeswitch anonymousfunctions}
{$h+}




unit System.SyncObjs;

interface

uses
  system.timespan,
  DateUtils,
  Classes, // TThread
  sysutils, Types;

type
  PSecurityAttributes = Pointer;
  TEventHandle = Pointer;

{$IFNDEF NO_SEMAPHORE_SUPPORT}
{$ENDIF}

const
  INFINITE = Cardinal(-1);

type
   ESyncObjectException = Class(Exception);
   ELockException = Class(ESyncObjectException);
   ELockRecursionException = Class(ESyncObjectException);

   TWaitResult = Types.TWaitResult;
const
  wrSignaled = Types.wrSignaled;
  wrTimeout = Types.wrTimeout;
  wrAbandoned = Types.wrAbandoned;
  wrError = Types.wrError;
  wrIOCompletion = Types.wrIOCompletion;
type

   TSynchroObject = class(TObject)
      procedure Acquire;virtual;
      procedure Release;virtual;
      function WaitFor(Timeout: Cardinal = INFINITE): TWaitResult; overload; virtual;
      function WaitFor(const Timeout: TTimeSpan): TWaitResult; overload;
   end;

   { TLockGuard }
   generic TLockGuard<T:TSynchroObject> = record
     obj: T;
     class operator Initialize(var hdl: TLockGuard);
     class operator Finalize(var hdl: TLockGuard);
     procedure Init(AObj: T);
   end;

   TCriticalSection = class(TSynchroObject)
   private
      CriticalSection : TRTLCriticalSection;
   public
      procedure Acquire;override;
      procedure Release;override;
      procedure Enter;
      function  TryEnter:boolean;
      procedure Leave;
      constructor Create;
      destructor Destroy;override;
   end;
   TCriticalSectionGuard = specialize TLockGuard<TCriticalSection>;

   THandleObject= class;
   THandleObjectArray = array of THandleObject;

   { THandleObject }

   THandleObject = class abstract  (TSynchroObject)
   protected
      FHandle : TEventHandle;
      FLastError : Integer;
       // Windows specific, use COWait* functions for com compatibility.
        FUseCOMWait: Boolean;
        function GetHandle: THandle; inline;
   public
      constructor Create(UseComWait : Boolean=false);
      destructor Destroy; override;
      function WaitFor(Timeout : Cardinal=INFINITE) : TWaitResult;overload; override;
        class function WaitForMultiple(const HandleObjs: THandleObjectArray; Timeout: Cardinal; AAll: Boolean; out SignaledObj: THandleObject; UseCOMWait: Boolean = False; Len: Integer = 0): TWaitResult;
      property Handle: THandle read GetHandle;
      property LastError : Integer read FLastError;
   end;

   TEventObject = class(THandleObject)
   private
      FManualReset: Boolean;
   public
      constructor Create(EventAttributes : PSecurityAttributes;
        AManualReset,InitialState : Boolean;const Name : string;
        UseComWait:boolean=false); overload;
      procedure ResetEvent;
      procedure SetEvent;

      Property ManualReset : Boolean read FManualReset;
   end;

   TEvent = TEventObject;

   TSimpleEvent = class(TEventObject)
      constructor Create;
   end;

   TLightweightEvent = class(TSynchroObject)
   private
     FGuard: TObject;
     FSignaled, FSpinCount, FBlockedCount: Integer;
     FGeneration: QWord;
     function GetIsSet: Boolean;
   public
     constructor Create; overload;
     constructor Create(InitialState: Boolean); overload;
     constructor Create(InitialState: Boolean; SpinCount: Integer); overload;
     destructor Destroy; override;
     procedure Acquire; override;
     procedure SetEvent;
     procedure ResetEvent;
     function WaitFor(Timeout: Cardinal = INFINITE): TWaitResult; overload; override;
     property IsSet: Boolean read GetIsSet;
     property SpinCount: Integer read FSpinCount;
     property BlockedCount: Integer read FBlockedCount;
   end;

   TLightweightSemaphore = class(TSynchroObject)
   private
     FGuard: TObject;
     FCount, FMaximum, FWaiters, FBlockedCount: Integer;
     function TryAcquire: Boolean;
     function GetCurrentCount: Integer;
   public
     constructor Create(InitialCount: Integer; MaximumCount: Integer = MaxInt);
     destructor Destroy; override;
     procedure Acquire; override;
     function Release(Count: Integer = 1): Integer; reintroduce;
     function WaitFor(Timeout: Cardinal = INFINITE): TWaitResult; overload; override;
     property CurrentCount: Integer read GetCurrentCount;
     property BlockedCount: Integer read FBlockedCount;
   end;

   TCountdownEvent = class(TSynchroObject)
   private
     FGuard: TCriticalSection;
     FDone: TEvent;
     FInitial, FRemaining, FSpinCount: Integer;
     function GetCurrentCount: Integer;
     function GetInitialCount: Integer;
     function GetIsSet: Boolean;
   public
     constructor Create; overload;
     constructor Create(Count: Integer); overload;
     constructor Create(Count, SpinCount: Integer); overload;
     destructor Destroy; override;
     function Signal(Count: Integer = 1): Boolean;
     procedure AddCount(Count: Integer = 1);
     function TryAddCount(Count: Integer = 1): Boolean;
     procedure Reset; overload;
     procedure Reset(Count: Integer); overload;
     function WaitFor(Timeout: Cardinal = INFINITE): TWaitResult; overload; override;
     property CurrentCount: Integer read GetCurrentCount;
     property InitialCount: Integer read GetInitialCount;
     property IsSet: Boolean read GetIsSet;
   end;


  TBitOffset = 0 .. 31;

  TInterlocked = class sealed
    class function Add(var Target: Longint; aIncrement: Longint): Longint; overload; static; inline;
    class function Exchange(var Target: Longint; Value: Longint): Longint; overload; static; inline;
    class function CompareExchange(var Target: Longint; Value: Longint; Comparand: Longint): Longint; overload; static; inline;
    class function CompareExchange(var Target: Longint; Value: Longint; Comparand: Longint; out Succeeded: Boolean): Longint; overload; static;
    class function Decrement(var Target: Longint): Longint; overload; static; inline;
    class function Increment(var Target: Longint): Longint; overload; static; inline;

    class function BitTestAndSet(var Target: Longint; BitOffset: TBitOffset): Boolean; static;
    class function BitTestAndClear(var Target: Longint; BitOffset: TBitOffset): Boolean; static;

    class function Exchange(var Target: Single; Value: Single): Single; overload; static; inline;
    class function CompareExchange(var Target: Single; Value: Single; Comparand: Single): Single; overload; static; inline;
    class function Add(var Target: Int64; aIncrement: Int64): Int64; overload; static; inline;
    class function Exchange(var Target: Int64; Value: Int64): Int64; overload; static; inline;
    class function CompareExchange(var Target: Int64; Value: Int64; Comparand: Int64): Int64; overload; static; inline;
    class function Decrement(var Target: Int64): Int64; overload; static; inline;
    class function Increment(var Target: Int64): Int64; overload; static; inline;
    class function Read(var Target: Int64): Int64; static; inline;
    class function CompareExchange(var Target: Double; Value: Double; Comparand: Double): Double; overload; static; inline;
    class function Exchange(var Target: Double; Value: Double): Double; overload; static; inline;

{$IFNDEF NOPOINTER}
    class function Exchange(var Target: Pointer; Value: Pointer): Pointer; overload; static; inline;
    class function Exchange(var Target: TObject; Value: TObject): TObject; overload; static; inline;
    class function CompareExchange(var Target: Pointer; Value: Pointer; Comparand: Pointer): Pointer; overload; static; inline;
    class function CompareExchange(var Target: TObject; Value: TObject; Comparand: TObject): TObject; overload; static; inline;
    generic class function Exchange<T: class>(var Target: T; Value: T): T; overload; static; inline;
    generic class function CompareExchange<T: class>(var Target: T; Value: T; Comparand: T): T; overload; static; inline;
{$ENDIF NOPOINTER}
  end;

{$IFNDEF NO_SEMAPHORE_SUPPORT}
  TSemaphore = class(THandleObject)
   public
     constructor Create(aUseCOMWait: boolean = false); overload;
     constructor Create(aAttributes: PSecurityAttributes; aInitial, aMaximum: Integer;const aName: string;aUseCOMWait: boolean = false); overload;
     constructor Create(aAccess: Cardinal; aInherit: boolean; const aName: string; aUseCOMWait: boolean = False); overload;
     destructor Destroy; override;
     procedure Acquire; override;
     procedure Release; overload; override;
     function Release(aCount: Integer): Integer; reintroduce; overload;
     function WaitFor(aTimeout: Cardinal = INFINITE): TWaitResult; override;
   end;
   TSemaphoreGuard = specialize TLockGuard<TSemaphore>;
{$ENDIF}

{$IFNDEF NO_MUTEX_SUPPORT}
  TMutex = class(THandleObject)
  private
  public
    constructor Create(aUseCOMWait: Boolean = False); overload;
    constructor Create(aAttributes: PSecurityAttributes; aInitialOwner: Boolean; const aName: string; aUseCOMWait: Boolean = False); overload;
    constructor Create(aAccess: Cardinal; aInherit: Boolean; const aName: string; aUseCOMWait: Boolean = False); overload;
    destructor Destroy; override;
    function WaitFor(aTimeout: Cardinal): TWaitResult; override;
    procedure Acquire; override;
    procedure Release; override;
  end;
  TMutexGuard = specialize TLockGuard<TMutex>;
{$ENDIF}

  // Delphi compatible (hopefully) TSpinwait
  // Uses exponential backoff for first 10 SpinCycles, uses sleep(1) every 20 and sleep(1) every 5 cycles afterwards.
  TSpinFunction = reference to function : Boolean;

  TSpinWait = record
  private
    FCount : Integer;
    // Cache CPU count at program start, assuming it doesn't change
    class var FCPUCount : LongWord;

    class constructor Create;
    function GetNextSpinCycleWillYield: Boolean;
  public
    procedure Reset;
    procedure SpinCycle;

    class procedure SpinUntil(const aCondition: TSpinFunction); overload; static;
    class function SpinUntil(const aCondition: TSpinFunction; aTimeout: Cardinal): Boolean; overload; static;
    class function SpinUntil(const aCondition: TSpinFunction; const aTimeout: TTimeSpan): Boolean; overload; static;
    property Count: Integer read FCount;
    property NextSpinCycleWillYield: Boolean read GetNextSpinCycleWillYield;
  end;
  
  // Fast lock, to be used only when lock is held for short times: uses the spinner.
Type
  { TSpinLock }

  TSpinLock = record
  private
    FLock: LongInt;
    FOwningThread: TThreadID;
    FThreadTracking: Boolean;
    function GetIsLocked: Boolean; inline;
    function GetIsLockedByCurrentThread: Boolean;
    function GetIsThreadTrackingEnabled: Boolean; inline;
    function GetIsOwnedByCurrentThread: Boolean; inline;
  public
    constructor Create(EnableThreadTracking: Boolean);
    procedure Enter; inline;
    procedure Exit(PublishNow: Boolean = True); inline;
    function TryEnter: Boolean; overload; inline;
    function TryEnter(Timeout: Cardinal): Boolean; overload; inline;
    function TryEnter(const Timeout: TTimeSpan): Boolean; overload; inline;

    property IsLocked: Boolean read GetIsLocked;
    property IsOwnedByCurrentThread: Boolean read GetIsOwnedByCurrentThread;
    property IsLockedByCurrentThread: Boolean read GetIsLockedByCurrentThread;
    property IsThreadTrackingEnabled: Boolean read GetIsThreadTrackingEnabled;
  end;


  // Guardian pattern. Use to see if an object was freed or not by adding a guardian instance to it.

  IGuardian = interface
    function GetIsDismantled: Boolean;
    procedure Dismantle;
    property IsDismantled: Boolean read GetIsDismantled;
  end;

  TGuardian = class(TInterfacedObject, IGuardian)
  private
    FIsDismantled: Boolean;
    function GetIsDismantled: Boolean;
  public
    procedure Dismantle;
    property IsDismantled: Boolean read GetIsDismantled;
  end;

  { Readers/writer lock over the OS primitive (Windows: SRW lock, Linux:
    pthread rwlock), Delphi's System.SyncObjs.TLightweightMREW surface.  A
    zero-filled value - Default(), a class field, a global - is a ready,
    unlocked lock; there is nothing to create or finalize, and a value must
    not be copied while in use (it is part of its owner, not an object).
    Many readers at a time; a writer is exclusive and waits for the readers.
    Whether readers arriving while a writer waits get in before it is the
    primitive's choice: glibc's zero-initialised rwlock lets them in, the
    SRW lock promises no order - a writer can starve under a constant
    stream of readers on either platform.  Shared may be taken again by the
    same thread (on Windows only while no writer waits, as the SRW lock is
    not recursive); Exclusive may not (self-deadlock), and there is no
    upgrade.  The Try* forms without timeout never block and answer False
    when the lock is held, by anyone including the caller.  The timed forms
    exist on Linux only, as in Delphi: 0 tries once, INFINITE waits,
    anything else waits that many milliseconds of real time and answers
    False afterwards.  An OS error other than "busy"/"timed out" raises
    EOSError. }
  TLightweightMREW = record
  private
    FLock: Pointer;
  public
    class operator Initialize(var Lock: TLightweightMREW);
    procedure BeginRead;
    function TryBeginRead: Boolean; overload;
    procedure EndRead;
    procedure BeginWrite;
    function TryBeginWrite: Boolean; overload;
    procedure EndWrite;
  end;

implementation

uses winrtl; { the platform: winrtl, not FPC's windows unit }


Resourcestring
  SErrEventCreateFailed   = 'Failed to create OS basic event with name "%s"';
  SErrEventZeroNotAllowed = 'Handle count of zero is not allowed.';
  SErrEventMaxObjects     = 'The maximal amount of objects is %d.';
  SErrEventTooManyHandles = 'Length of object handles smaller than Len.';
  SErrNamesNotSupported   = 'Named semaphores are not supported on this platform';
  SErrNoSemaphoreSupport  = 'Semaphores are not supported on this platform';
  SErrInvalidReleaseCount = '%d is not a valid release count, count must be >0';
  SErrFailedToSignalSemaphore = 'Failed to signal semaphore at count %d';
  SErrMutexNotSupported   = 'Mutexes are not supported on this platform';

{ ---------------------------------------------------------------------
    Real syncobjs implementation
  ---------------------------------------------------------------------}


procedure TSynchroObject.Acquire;
begin
end;

procedure TSynchroObject.Release;
begin
end;

function TSynchroObject.WaitFor(Timeout: Cardinal): TWaitResult;
begin
  Result := wrError;
end;

function CheckedTimeout(const Timeout: TTimeSpan): Cardinal;
var
  Milliseconds: Int64;
begin
  Milliseconds:=Trunc(Timeout.TotalMilliseconds);
  if (Milliseconds<0) or (Milliseconds>MaxInt) then
    raise EArgumentOutOfRangeException.Create('Timeout must be between 0 and MaxInt milliseconds');
  Result:=Milliseconds;
end;

function TSynchroObject.WaitFor(const Timeout: TTimeSpan): TWaitResult;
begin
  Result := WaitFor(CheckedTimeout(Timeout));
end;

procedure TCriticalSection.Enter;
begin
  Acquire;
end;

procedure TCriticalSection.Leave;
begin
  Release;
end;

function  TCriticalSection.TryEnter:boolean;
begin
  result:=System.TryEnterCriticalSection(CriticalSection)<>0;
end;

procedure TCriticalSection.Acquire;

begin
  EnterCriticalSection(CriticalSection);
end;

procedure TCriticalSection.Release;

begin
  LeaveCriticalSection(CriticalSection);
end;

constructor TCriticalSection.Create;

begin
  Inherited Create;
  InitCriticalSection(CriticalSection);
end;

destructor TCriticalSection.Destroy;

begin
  DoneCriticalSection(CriticalSection);
  Inherited;
end;

{ THandleObject }

{$i countdown.inc}
{$i lightweight.inc}

function THandleObject.GetHandle: THandle;
begin
  Result := THandle(FHandle);
end;

constructor THandleObject.Create(UseComWait : Boolean=false);
begin
  FUseCOMWait:=UseComWait;
  FHandle := BasicEventCreate(nil, True,False,'');
  if (FHandle=Nil) then
    Raise ESyncObjectException.CreateFmt(SErrEventCreateFailed,['']);
end;

function THandleObject.WaitFor(Timeout : Cardinal) : TWaitResult;

begin
  Result := TWaitResult(basiceventWaitFor(Timeout, FHandle, FUseCOMWait));
  if Result = wrError then
  {$if declared(getlastoserror)}
    FLastError := GetLastOSError;
  {$else}
    FLastError:=-1;
  {$endif}
end;

class function THandleObject.WaitForMultiple(const HandleObjs: THandleObjectArray; Timeout: Cardinal; AAll: Boolean; out SignaledObj: THandleObject; UseCOMWait: Boolean = False; Len: Integer = 0): TWaitResult;
const COWAIT_DEFAULT = 0;
      COWAIT_WAITALL = 1;
      RPC_S_CALLPENDING = HRESULT($80010115);
var
  HandleIndex: SizeInt;
  ret, CoWaitFlags, SignaledIndex: DWord;
  WOHandles: TWOHandleArray;
begin
  SignaledObj:=nil;
  if Len = 0 then
    Len := Length(HandleObjs);

  if Len <= 0 then
    raise ESyncObjectException.Create(SErrEventZeroNotAllowed);

  if Len > Length(HandleObjs) then
    raise ESyncObjectException.Create(SErrEventTooManyHandles);

  if Len > MAXIMUM_WAIT_OBJECTS then
    raise ESyncObjectException.CreateFmt(SErrEventMaxObjects, [MAXIMUM_WAIT_OBJECTS]);

  for HandleIndex := 0 to Len - 1 do
    WOHandles[HandleIndex] := winrtl.HANDLE(HandleObjs[HandleIndex].Handle);

  // what about UseCOMWait?
  if UseCOMWait Then
    begin
      SetLastError(ERROR_SUCCESS); // workaround for mutexes, see docs on CoWaitForMultipleHandles.
      CoWaitFlags := COWAIT_DEFAULT;
      if AAll then
        CoWaitFlags := CoWaitFlags or COWAIT_WAITALL;
      case CoWaitForMultipleHandles(CoWaitFlags, Timeout, Len, @WOHandles, SignaledIndex) of
        S_OK:
          begin
            if not AAll then
              SignaledObj := HandleObjs[SignaledIndex];
            Exit(wrSignaled);
          end;
        RPC_S_CALLPENDING:
          Exit(wrTimeout);
        else
          Exit(wrError);
      end;
    end;

  ret := WaitForMultipleObjects(Len, @WOHandles, AAll, Timeout);

  if (ret >= WAIT_OBJECT_0) and (ret < (WAIT_OBJECT_0 + Len)) then
    begin
      if not AAll then
        SignaledObj := HandleObjs[ret];
      Exit(wrSignaled);
    end;

  if (ret >= WAIT_ABANDONED_0) and (ret < (WAIT_ABANDONED_0 + Len)) then
    begin
      if not AAll then
        SignaledObj := HandleObjs[ret-WAIT_ABANDONED_0];
      Exit(wrAbandoned);
    end;

  case ret of
    WAIT_TIMEOUT:
      Result := wrTimeout;
    else
      Result := wrError;
  end;
end;

destructor THandleObject.Destroy;
begin
  if (FHandle<>Nil) then
    BasicEventDestroy(FHandle);
end;

constructor TEventObject.Create(EventAttributes : PSecurityAttributes;
  AManualReset,InitialState : Boolean;const Name : string;UseComWait:boolean=false);

begin
    FUseCOMWait:=UseComWait;
  {$IF DEFINED(MSWINDOWS) AND (SIZEOF(CHAR)=2)}
  if Name<>'' then
    FHandle:=TEventHandle(CreateEventW(EventAttributes,AManualReset,InitialState,PWideChar(Name)))
  else
  {$ENDIF}
    FHandle := BasicEventCreate(EventAttributes, AManualReset, InitialState, Name);
  if (FHandle=Nil) then
    Raise ESyncObjectException.CreateFmt(SErrEventCreateFailed,[Name]);
  FManualReset:=AManualReset;
end;

procedure TEventObject.ResetEvent;

begin
  BasicEventResetEvent(FHandle);
end;

procedure TEventObject.SetEvent;

begin
  BasicEventSetEvent(FHandle);
end;

constructor TSimpleEvent.Create;

begin
  inherited Create(nil, True, False, '');
end;

{ ---------------------------------------------------------------------
  TInterlocked
  ---------------------------------------------------------------------}


class function TInterlocked.Add(var Target: Longint; aIncrement: Longint): Longint; overload; static; inline;
var
  PreviousValue: Longint;
begin
  PreviousValue := InterLockedExchangeAdd(Target, aIncrement); // returns previous value
  Result := PreviousValue + aIncrement;
end;


class function TInterlocked.CompareExchange(var Target: Longint; Value: Longint; Comparand: Longint): Longint; overload; static; inline;
begin
  Result := InterlockedCompareExchange(Target, Value, Comparand);
end;

class function TInterlocked.CompareExchange(var Target: Longint; Value: Longint; Comparand: Longint; out Succeeded: Boolean): Longint; overload; static;
begin
  Result := InterlockedCompareExchange(Target, Value, Comparand);
  Succeeded := (Result = Comparand);
end;



class function TInterlocked.Decrement(var Target: Longint): Longint; overload; static; inline;
begin
  Result := InterLockedDecrement(Target); // returns new value
end;


class function TInterlocked.Exchange(var Target: Longint; Value: Longint): Longint; overload; static; inline;
begin
  Result := InterLockedExchange(Target, Value);
end;




class function TInterlocked.Increment(var Target: Longint): Longint; overload; static; inline;
begin
  Result := InterLockedIncrement(Target); // returns new value
end;

class function TInterlocked.BitTestAndSet(var Target: Longint; BitOffset: TBitOffset): Boolean;
var
  Fetch, NewValue: Longint;
begin
  repeat
    Fetch := Target;
    Result := Boolean(Fetch shr BitOffset and 1);
    NewValue := Fetch or Longint(1) shl BitOffset;
  until InterlockedCompareExchange(Target, NewValue, Fetch) = Fetch;
end;

class function TInterlocked.BitTestAndClear(var Target: Longint; BitOffset: TBitOffset): Boolean;
var
  Fetch, NewValue: Longint;
begin
  repeat
    Fetch := Target;
    Result := Boolean(Fetch shr BitOffset and 1);
    NewValue := Fetch and not (Longint(1) shl BitOffset);
  until InterlockedCompareExchange(Target, NewValue, Fetch) = Fetch;
end;

{ ---------------------------------------------------------------------
  32-bit single versions
  ---------------------------------------------------------------------}

class function TInterlocked.Exchange(var Target: Single; Value: Single): Single; overload; static; inline;
begin
  Result := TSingleRec(TInterlocked.Exchange(Longint(Target), Longint(Value))).Value;
end;

class function TInterlocked.CompareExchange(var Target: Single; Value: Single; Comparand: Single): Single; overload; static; inline;
begin
  Result := TSingleRec(TInterlocked.CompareExchange(Longint(Target), Longint(Value), Longint(Comparand))).Value;
end;


{ ---------------------------------------------------------------------
  64-bit versions
  ---------------------------------------------------------------------}

class function TInterlocked.Read(var Target: Int64): Int64; static; inline;
begin
  Result := InterlockedCompareExchange64(Target, 0, 0);
end;

class function TInterlocked.Increment(var Target: Int64): Int64; overload; static; inline;
begin
  Result := InterLockedIncrement64(Target); // returns new value
end;

class function TInterlocked.Exchange(var Target: Int64; Value: Int64): Int64; overload; static; inline;
begin
  Result := System.InterLockedExchange64(Target, Value);
end;

class function TInterlocked.Decrement(var Target: Int64): Int64; overload; static; inline;
begin
  Result := InterLockedDecrement64(Target); // returns new value
end;class function TInterlocked.Add(var Target: Int64; aIncrement: Int64): Int64; overload; static; inline;
var
  PreviousValue: Int64;
begin
  PreviousValue := System.InterLockedExchangeAdd64(Target, aIncrement); // returns previous value
  Result := PreviousValue + aIncrement;
end;

class function TInterlocked.CompareExchange(var Target: Int64; Value: Int64; Comparand: Int64): Int64; overload; static; inline;
begin
  Result := System.InterlockedCompareExchange64(Target, Value, Comparand);
end;


{ ---------------------------------------------------------------------
  64-bit double versions
  ---------------------------------------------------------------------}

class function TInterlocked.CompareExchange(var Target: Double; Value: Double; Comparand: Double): Double; overload; static; inline;
begin
  Result := TDoubleRec(TInterlocked.CompareExchange(Int64(Target), Int64(Value), Int64(Comparand))).Value;
end;

class function TInterlocked.Exchange(var Target: Double; Value: Double): Double; overload; static; inline;
begin
  Result := TDoubleRec(TInterlocked.Exchange(Int64(Target), Int64(Value))).Value;
end;


{ ---------------------------------------------------------------------
  Pointer versions
  ---------------------------------------------------------------------}

{$IFNDEF NOPOINTER}
class function TInterlocked.CompareExchange(var Target: Pointer; Value: Pointer; Comparand: Pointer): Pointer; overload; static; inline;
begin
  Result := InterlockedCompareExchange(Target, Value, Comparand);
end;

class function TInterlocked.CompareExchange(var Target: TObject; Value: TObject; Comparand: TObject): TObject; overload; static; inline;
begin
  Result := TObject(InterlockedCompareExchange(Pointer(Target), Pointer(Value), Pointer(Comparand)));
end;

class function TInterlocked.Exchange(var Target: Pointer; Value: Pointer): Pointer; overload; static; inline;
begin
  Result := InterLockedExchange(Target, Value);
end;

class function TInterlocked.Exchange(var Target: TObject; Value: TObject): TObject; overload; static; inline;
begin
  Result := TObject(InterLockedExchange(Pointer(Target), Pointer(Value)));
end;

generic class function TInterlocked.CompareExchange<T>(var Target: T; Value: T; Comparand: T): T; overload; static; inline;
begin
  Result := T(InterlockedCompareExchange(Pointer(Target), Pointer(Value), Pointer(Comparand)));
end;

generic class function TInterlocked.Exchange<T>(var Target: T; Value: T): T; overload; static; inline;
begin
  Result := T(InterLockedExchange(Pointer(Target), Pointer(Value)));
end;

{$ENDIF NOPOINTER}


{ ---------------------------------------------------------------------
  TSemaphore
  ---------------------------------------------------------------------}
{$IFNDEF NO_SEMAPHORE_SUPPORT}
constructor TSemaphore.Create(aUseCOMWait: boolean = false);

begin
  Create(Nil,1,1,'',aUseComWait);
end;

constructor TSemaphore.Create(aAttributes: PSecurityAttributes; aInitial, aMaximum: Integer; const aName: string; aUseCOMWait: boolean = false);

var
  PN : PChar;
begin
  FUseCOMWait:=aUseCOMWait;
  PN:=Pchar(Pointer(aName));
{$IF SIZEOF(CHAR)=1}
  FHandle:=TEventHandle(CreateSemaphoreA(aAttributes,aInitial,aMaximum,PN));
{$ELSE}
  FHandle:=TEventHandle(CreateSemaphoreW(aAttributes,aInitial,aMaximum,PN));
{$ENDIF}
  if (FHandle=TEventHandle(0)) then
    RaiseLastOSError;
end;

constructor TSemaphore.Create(aAccess: Cardinal; aInherit: Boolean; const aName: string; aUseCOMWait: Boolean = False);

var
  PN : PChar;

begin
  FUseCOMWait:=aUseCOMWait;
  PN:=PChar(Pointer(aName));
{$IF SIZEOF(CHAR)=1}
  FHandle:=TEventHandle(OpenSemaphoreA(aAccess,aInherit,PN));
{$ELSE}
  FHandle:=TEventHandle(OpenSemaphoreW(aAccess,aInherit,PN));
{$ENDIF}
  if (FHandle=TEventHandle(0)) then
    RaiseLastOSError;
end;


destructor TSemaphore.Destroy;

begin
  inherited Destroy;
end;



function TSemaphore.WaitFor(aTimeout: Cardinal = INFINITE): TWaitResult;


begin
  Result:=Inherited WaitFor(aTimeOut);

end;


procedure TSemaphore.Acquire;

begin
  if WaitFor(INFINITE)=wrError then
    RaiseLastOSError;
end;

procedure TSemaphore.Release;

begin
  Release(1);
end;


function TSemaphore.Release(aCount: Integer): Integer;

begin
  if (aCount<1) then
    raise ESyncObjectException.CreateFmt(SErrInvalidReleaseCount, [aCount]);
  if not ReleaseSemaphore(PtrUint(FHandle),aCount,@Result) then
    RaiseLastOSError;
end;

{$ENDIF NO_SEMAPHORE_SUPPORT}

{ ---------------------------------------------------------------------
  TMutex
  ---------------------------------------------------------------------}

{$IFNDEF NO_MUTEX_SUPPORT}

constructor TMutex.Create(aUseCOMWait: Boolean = False);

begin
  Create(Nil,False,'',aUseComWait);
end;

constructor TMutex.Create(aAttributes: PSecurityAttributes; aInitialOwner: Boolean; const aName: string; aUseCOMWait: Boolean = False);

var
  PN : PChar;

begin
  FUseCOMWait:=aUseCOMWait;
  PN:=PChar(Pointer(aName));
  {$IF SIZEOF(CHAR)=1}
  FHandle:=TEventHandle(CreateMutexA(aAttributes,aInitialOwner,PN));
  {$ELSE}
  FHandle:=TEventHandle(CreateMutexW(aAttributes,aInitialOwner,PN));
  {$ENDIF}
  if (FHandle=TEventHandle(0)) then
    RaiseLastOSError;
end;

constructor TMutex.Create(aAccess: Cardinal; aInherit: Boolean; const aName: string; aUseCOMWait: Boolean = False);

var
  PN : PChar;

begin
  FUseCOMWait:=aUseCOMWait;
  PN:=PChar(Pointer(aName));
{$IF SIZEOF(CHAR)=1}
  FHandle:=TEventHandle(OpenMutexA(aAccess,aInherit,PN));
{$ELSE}
  FHandle:=TEventHandle(OpenMutexW(aAccess,aInherit,PN));
{$ENDIF}
  if FHandle=TEventHandle(0) then
    RaiseLastOSError;
end;

destructor TMutex.Destroy;

begin
  Inherited;
end;


function TMutex.WaitFor(aTimeout: Cardinal): TWaitResult;

begin
  Result:=Inherited WaitFor(aTimeOut);
end;

procedure TMutex.Acquire;

begin
  if WaitFor(INFINITE)=wrError then
    RaiseLastOSError;
end;

procedure TMutex.Release;

begin
  if not ReleaseMutex(PtrUInt(FHandle)) then
    RaiseLastOSError;
end;
{$ENDIF NO_MUTEX_SUPPORT}

{ TLockGuard }

class operator TLockGuard.Initialize(var hdl: TLockGuard);
begin
  hdl.obj := nil;
end;

class operator TLockGuard.Finalize(var hdl: TLockGuard);
begin
  if (hdl.obj=nil) then
    exit;
  hdl.obj.Release();
end;

procedure TLockGuard.Init(AObj:T);
begin
  self.obj := AObj;
  self.obj.Acquire();
end;

{ ---------------------------------------------------------------------
  TSpinWait
  ---------------------------------------------------------------------}

class constructor TSpinWait.Create;
begin
  // Get the number of cores on the system once
  FCPUCount := GetCPUCount; // Available in the System unit
end;

procedure TSpinWait.Reset;
begin
  FCount := 0;
end;

procedure TSpinWait.SpinCycle;
var
  i: Integer;
  SpinCount: Integer;
begin
  // Increment cycle count
  Inc(FCount);
  if (FCPUCount > 1) and (FCount <= 10) then
    begin
    // Exponential backoff for first 10 cycles
    // Base 2 exponentially increasing spin count starting at 4
    SpinCount := 2 shl FCount;
    TThread.SpinWait(SpinCount);
    // Do not fallback to Single-CPU yet
    exit;
    end;
  // Single-CPU behaviour, or large spin cycle counts:
  // Sleep 1ms every 20 cycles
  if (FCount mod 20) = 0 then
    Sleep(1)
  // Sleep 0ms every 5 cycles
  else if (FCount mod 5) = 0 then
    Sleep(0)
  // All other cycles simply yield
  else
    TThread.Yield; // Yield execution to other threads
end;


function TSpinWait.GetNextSpinCycleWillYield: Boolean;
begin
  // If CPUCount > 1, the first 10 cycles are pure spin (no yield/sleep), so it will not yield.
  if (FCPUCount > 1) and (FCount < 10) then
    Exit(False);
  // Single-CPU logic check (for FCPUCount = 1, or FCPUCount > 1 and FCount >= 10)
  // The *next* count will be FCount + 1.
  Result := (((FCount + 1) mod 20) <> 0) // Not a Sleep(1) cycle
            and (((FCount + 1) mod 5) <> 0);  // Not a Sleep(0) cycle
end;


class procedure TSpinWait.SpinUntil(const aCondition: TSpinFunction); overload; static;
var
  lWait : TSpinWait;
begin
  // Spin indefinitely until aCondition returns True
  lWait.Reset;
  while not aCondition() do
    lWait.SpinCycle;
end;


class function TSpinWait.SpinUntil(const aCondition: TSpinFunction; aTimeout: Cardinal): Boolean; overload;
static;
var
  lStartTime: TDateTime;
  lWait: TSpinWait;
begin
  Result:=False;
  if aCondition() then
    Exit(True);
  if aTimeout=0 then
    Exit;
  lWait.Reset;
  lStartTime:=Now;
  repeat
    lWait.SpinCycle;
    if aCondition() then
      Exit(True);
  until (aTimeout<>INFINITE) and (MilliSecondsBetween(Now,lStartTime)>=aTimeout);
end;


class function TSpinWait.SpinUntil(const aCondition: TSpinFunction; const aTimeout: TTimeSpan): Boolean; overload; static;
begin
  Result:=SpinUntil(aCondition,CheckedTimeout(aTimeout));
end;

{ ---------------------------------------------------------------------
  TSpinLock
  ---------------------------------------------------------------------}


function TSpinLock.GetIsLocked: Boolean;

begin
  Result:=FLock <> 0;
end;


function TSpinLock.GetIsThreadTrackingEnabled: Boolean; 

begin
  Result:=FThreadTracking;
end;


function TSpinLock.GetIsOwnedByCurrentThread: Boolean;

begin
  Result:=(FOwningThread = GetCurrentThreadId);
end;


function TSpinLock.GetIsLockedByCurrentThread: Boolean;

begin
  if not FThreadTracking then
    raise EInvalidOpException.Create('Thread ownership tracking is disabled');
  Result:=GetIsLocked and GetIsOwnedByCurrentThread;
end;


constructor TSpinLock.Create(EnableThreadTracking: Boolean);
 
begin
  FLock:=0;
  FOwningThread:=TThreadID(0);
  FThreadTracking:=EnableThreadTracking;
end;


procedure TSpinLock.Enter;

var
  Spinner: TSpinWait;
  CT: TThreadID;
  
begin
  if FThreadTracking then
    begin
    CT:=GetCurrentThreadId;
    if (FOwningThread=CT) then
      raise ELockRecursionException.Create('Spin locks are not recursive');
    end;

  Spinner.Reset;
  while TInterlocked.CompareExchange(FLock,1,0)<>0 do
    Spinner.SpinCycle;

  if FThreadTracking then
    begin
    FOwningThread:=GetCurrentThreadId;
    end;
end;


procedure TSpinLock.Exit(PublishNow: Boolean);

var
  CT: TThreadID;

begin
  if FThreadTracking then
    begin
    CT:=GetCurrentThreadId;
    if (FOwningThread<>CT) then
      raise ELockException.Create('Thread does not own the lock');
    
    FOwningThread:=TThreadID(0);
    end;
  
  if PublishNow then
    TInterlocked.Exchange(FLock, 0)
  else
    begin
    // Not 100% sure about this one ?
    ReadWriteBarrier;
    FLock:=0;
    end;
end;


function TSpinLock.TryEnter: Boolean;

begin
  if FThreadTracking and IsOwnedByCurrentThread then
    raise ELockRecursionException.Create('Spin locks are not recursive');

  Result:=TInterlocked.CompareExchange(FLock,1,0)=0;
  
  if Result and FThreadTracking then
  begin
    FOwningThread:=GetCurrentThreadId;
  end;
end;

function TSpinLock.TryEnter(const Timeout: TTimeSpan): Boolean;
begin
  Result:=TryEnter(CheckedTimeout(Timeout));
end;

function TSpinLock.TryEnter(Timeout: Cardinal): Boolean;
var
  LSpinner: TSpinWait;
  LStart: QWord;
begin
  if TryEnter() then
    System.Exit(True);

  LStart:=GetTickCount64;
  LSpinner.Reset;

  while (Timeout=INFINITE) or ((GetTickCount64-LStart)<Timeout) do
    begin
    LSpinner.SpinCycle;
    if TryEnter() then
      System.Exit(True);
    end;
  Result:=False;
end;


{ ---------------------------------------------------------------------
  TGuardian
  ---------------------------------------------------------------------}


procedure TGuardian.Dismantle;
begin
  FIsDismantled := True;
end;

function TGuardian.GetIsDismantled: Boolean;
begin
  Result := FIsDismantled;
end;

{ ---------------------------------------------------------------------
  TLightweightMREW
  ---------------------------------------------------------------------}

class operator TLightweightMREW.Initialize(var Lock: TLightweightMREW);
begin
  FillChar(Lock.FLock,SizeOf(Lock.FLock),0);
end;

{ Slim reader/writer locks, Windows Vista and later.  A zeroed pointer is
  SRWLOCK_INIT. }
procedure AcquireSRWLockExclusive(var SRWLock: Pointer); stdcall; external 'kernel32' name 'AcquireSRWLockExclusive';
procedure AcquireSRWLockShared(var SRWLock: Pointer); stdcall; external 'kernel32' name 'AcquireSRWLockShared';
procedure ReleaseSRWLockExclusive(var SRWLock: Pointer); stdcall; external 'kernel32' name 'ReleaseSRWLockExclusive';
procedure ReleaseSRWLockShared(var SRWLock: Pointer); stdcall; external 'kernel32' name 'ReleaseSRWLockShared';
function TryAcquireSRWLockExclusive(var SRWLock: Pointer): ByteBool; stdcall; external 'kernel32' name 'TryAcquireSRWLockExclusive';
function TryAcquireSRWLockShared(var SRWLock: Pointer): ByteBool; stdcall; external 'kernel32' name 'TryAcquireSRWLockShared';

procedure TLightweightMREW.BeginRead;
begin
  AcquireSRWLockShared(FLock);
end;

function TLightweightMREW.TryBeginRead: Boolean;
begin
  Result:=TryAcquireSRWLockShared(FLock);
end;

procedure TLightweightMREW.EndRead;
begin
  ReleaseSRWLockShared(FLock);
end;

procedure TLightweightMREW.BeginWrite;
begin
  AcquireSRWLockExclusive(FLock);
end;

function TLightweightMREW.TryBeginWrite: Boolean;
begin
  Result:=TryAcquireSRWLockExclusive(FLock);
end;

procedure TLightweightMREW.EndWrite;
begin
  ReleaseSRWLockExclusive(FLock);
end;


end.
