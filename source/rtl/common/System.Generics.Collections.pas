{
    This file is part of the Free Pascal/NewPascal run time library.
    Copyright (c) 2014 by Maciej Izak (hnb)
    member of the NewPascal development team (http://newpascal.org)

    Copyright(c) 2004-2018 DaThoX

    It contains the generics collections library

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

    Acknowledgment

    Thanks to Sphere 10 Software (http://sphere10.com) for sponsoring
    many new types and major refactoring of entire library

    Thanks to mORMot (http://synopse.info) project for the best implementations
    of hashing functions like crc32c and xxHash32 :)

 **********************************************************************}

unit System.Generics.Collections;

{$MODE DELPHI}{$H+}
{$MACRO ON}
{$COPERATORS ON}
{$DEFINE CUSTOM_DICTIONARY_CONSTRAINTS := TKey, TValue, THashFactory}
{$DEFINE OPEN_ADDRESSING_CONSTRAINTS := TKey, TValue, THashFactory, TProbeSequence}
{$DEFINE CUCKOO_CONSTRAINTS := TKey, TValue, THashFactory, TCuckooCfg}
{$DEFINE TREE_CONSTRAINTS := TKey, TValue, TInfo}
{$WARNINGS OFF}
{$HINTS OFF}
{$NOTES OFF}
{$OVERFLOWCHECKS OFF}
{$RANGECHECKS OFF}
{$POINTERMATH ON}

interface

uses
    RtlConsts, Classes, SysUtils, System.Internal.Generics.MemoryExpanders, System.Generics.Defaults,
    System.Internal.Generics.Helpers, System.Internal.Generics.Strings, Types, Rtti, TypInfo;

{.$define EXTRA_WARNINGS}
{.$define ENABLE_METHODS_WITH_TEnumerableWithPointers}

type
  EAVLTree = class(Exception);
  EIndexedAVLTree = class(EAVLTree);

  TDuplicates = Classes.TDuplicates;

  // bug #24254 workaround
  // should be TArray = record class procedure Sort<T>(...) etc.
  TBinarySearchResult = record
    FoundIndex, CandidateIndex: SizeInt;
    CompareResult: SizeInt;
  end;

  TArray = record
    class procedure Sort<T>(var AValues: array of T); static; overload;
    class procedure Sort<T>(var AValues: array of T;
      const AComparer: IComparer<T>); static; overload;
    class procedure Sort<T>(var AValues: array of T;
      const AComparer: IComparer<T>; AIndex, ACount: SizeInt); static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt; const AComparer: IComparer<T>;
      AIndex, ACount: SizeInt): Boolean; static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt; const AComparer: IComparer<T>): Boolean; static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt): Boolean; static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: Integer; const AComparer: IComparer<T>;
      AIndex, ACount: Integer): Boolean; static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: Integer; const AComparer: IComparer<T>): Boolean; static; overload;
    class function BinarySearch<T>(const AValues: array of T; const AItem: T;
      out AFoundIndex: Integer): Boolean; static; overload;
    class procedure Copy<T>(const ASource: array of T;
      var ADestination: array of T; ASourceIndex, ADestIndex,
      ACount: NativeInt); static; overload;
    class procedure Copy<T>(const ASource: array of T;
      var ADestination: array of T; ACount: NativeInt); static; overload;
    { Delphi 12's: the index of AItem (compared with AComparer, else the
      default comparer) in AValues, -1 if absent; Contains: IndexOf >= 0 }
    class function IndexOf<T>(const AValues: array of T; const AItem: T): SizeInt; static; overload;
    class function IndexOf<T>(const AValues: array of T; const AItem: T;
      const AComparer: IComparer<T>): SizeInt; static; overload;
    class function LastIndexOf<T>(const AValues: array of T; const AItem: T): SizeInt; static; overload;
    class function LastIndexOf<T>(const AValues: array of T; const AItem: T;
      const AComparer: IComparer<T>): SizeInt; static; overload;
    class function Contains<T>(const AValues: array of T; const AItem: T): Boolean; static; overload;
    class function Contains<T>(const AValues: array of T; const AItem: T;
      const AComparer: IComparer<T>): Boolean; static; overload;
  end;

  { Integers sorted with their own order (the default comparer's): TArrayHelper<T>.QuickSort sends them here instead
    of calling the comparer for every comparison (a quarter of TList<Integer>.Sort's time). AWidth 4 or 8, ASigned. }
  procedure SortOrdinals(AValues: Pointer; ACount: SizeInt; AWidth: Integer; ASigned: Boolean);

type
  TCustomArrayHelper<T> = class abstract
  private
    type
      // bug #24282
      TComparerBugHack = TComparer<T>;
  protected
    class procedure QuickSort(var AValues: array of T; ALeft, ARight: SizeInt; const AComparer: IComparer<T>);
      virtual; abstract;
  public
    class procedure Sort(var AValues: array of T); overload;
    class procedure Sort(var AValues: array of T;
      const AComparer: IComparer<T>);   overload;
    class procedure Sort(var AValues: array of T;
      const AComparer: IComparer<T>; AIndex, ACount: SizeInt); overload;

    class function BinarySearch(const AValues: array of T; const AItem: T;
      out ASearchResult: TBinarySearchResult; const AComparer: IComparer<T>;
      AIndex, ACount: SizeInt): Boolean; virtual; abstract; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt; const AComparer: IComparer<T>;
      AIndex, ACount: SizeInt): Boolean; virtual; abstract; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt; const AComparer: IComparer<T>): Boolean; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt): Boolean; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out ASearchResult: TBinarySearchResult; const AComparer: IComparer<T>): Boolean; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out ASearchResult: TBinarySearchResult): Boolean; overload;
  end {$ifdef EXTRA_WARNINGS}experimental{$endif}; // will be renamed to TCustomArray (bug #24254)

  { TArrayHelper }

  TArrayHelper<T> = class(TCustomArrayHelper<T>)
  private
    type
      PT = ^T;
    class procedure QSort(p: PT; n, reasonable: SizeUint; const cmp: IComparer<T>); static;
    class function Median(p: PT; n: SizeUint; const cmp: IComparer<T>): PT; static;
    class procedure HeapSort(p: PT; n: SizeUint; const cmp: IComparer<T>); static;
    class procedure HeapReplacePessimistic(q: PT; nq, id: SizeUint; const item: T; const cmp: IComparer<T>); static;
  protected
    class procedure QuickSort(var AValues: array of T; ALeft, ARight: SizeInt; const AComparer: IComparer<T>); override;
  public
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out ASearchResult: TBinarySearchResult; const AComparer: IComparer<T>;
      AIndex, ACount: SizeInt): Boolean; override; overload;
    class function BinarySearch(const AValues: array of T; const AItem: T;
      out AFoundIndex: SizeInt; const AComparer: IComparer<T>;
      AIndex, ACount: SizeInt): Boolean; override; overload;
    class function Concat(const Args: array of TArray<T>): TArray<T>; static;
    class function IndexOf(const Args: array of T; Const aItem : T; const AComparer: IComparer<T>) : SizeInt; overload;
    class function IndexOf(const Args: array of T; Const aItem : T) : SizeInt; overload;
    class function FirstIndexOf(const Args: array of T; const aItem: T; const AComparer: IComparer<T>): SizeInt; overload;
    class function FirstIndexOf(const Args: array of T; const aItem: T): SizeInt; overload;
    class function LastIndexOf(const Args: array of T; Const aItem : T; const AComparer: IComparer<T>) : SizeInt; overload;
    class function LastIndexOf(const Args: array of T; Const aItem : T) : SizeInt; overload;
    class function Min(const Args: array of T; const AComparer: IComparer<T>; const aDefault : T) : T; overload;
    class function Min(const Args: array of T; const aDefault : T) : T; overload;
    class function Max(const Args: array of T; const AComparer: IComparer<T>; const aDefault : T) : T; overload;
    class function Max(const Args: array of T; const aDefault : T) : T; overload;
    class procedure Copy(const aSource: array of T; var aDestination: array of T; aCount: NativeInt); overload;
    class procedure Copy(const aSource: array of T; var aDestination: array of T; aSourceIndex, aDestIndex, aCount: SizeInt); overload;
    class procedure Reverse(const aSource: Tarray<T>; var aTarget : TArray<T>);
    class function Contains(const Args: array of T; const aItem: T; const AComparer: IComparer<T>) : Boolean;
  end {$ifdef EXTRA_WARNINGS}experimental{$endif}; // will be renamed to TArray (bug #24254)

  { the Classes type, as in Delphi }
  TCollectionNotification = Classes.TCollectionNotification;
  TCollectionNotifyEvent<T> = procedure(ASender: TObject; const AItem: T; AAction: TCollectionNotification)
    of object;

  { TEnumerator }

  TEnumerator<T> = class abstract
  protected
    function DoGetCurrent: T; virtual; abstract;
    function DoMoveNext: boolean; virtual;
  public
    property Current: T read DoGetCurrent;
    function MoveNext: boolean;
  end;

  { TEnumerable }

  TEnumerable<T> = class abstract
  public type
    PT = ^T;
  protected // no forward generics declarations (needed by TPointersCollection<T, PT>), this should be moved into TEnumerableWithPointers
    function GetPtrEnumerator: TEnumerator<PT>; virtual; abstract;
  protected
    function ToArrayImpl(ACount: SizeInt): TArray<T>; overload; // used by descendants
  protected
    function DoGetEnumerator: TEnumerator<T>; virtual; abstract;
  public
    function GetEnumerator: TEnumerator<T>; inline;
    function ToArray: TArray<T>; virtual; overload;
  end;

  // error: no memory left for TCustomPointersEnumerator<PT> version
  TCustomPointersEnumerator<T, PT> = class abstract(TEnumerator<PT>);

  TCustomPointersCollection<T, PT> = object
  strict private type
    TLocalEnumerable = TEnumerable<T>; // compiler has bug for directly usage of TEnumerable<T>
  protected
    function Enumerable: TLocalEnumerable; inline;
  public
    function GetEnumerator: TEnumerator<PT>;
  end;

  TEnumerableWithPointers<T> = class(TEnumerable<T>)
  strict private type
    TPointersCollection = TCustomPointersCollection<T, PT>;
    PPointersCollection = ^TPointersCollection;
  private
    function GetPtr: PPointersCollection; inline;
  public
    property Ptr: PPointersCollection read GetPtr;
  end;

  TCustomList<T> = class abstract(TEnumerableWithPointers<T>)
  public type
    PT = ^T;
  protected
    type // bug #24282
      TArrayHelperBugHack = TArrayHelper<T>;
      TArrayOfT = array of T;
  private
    FOnNotify: TCollectionNotifyEvent<T>;
    function GetCapacity: SizeInt; inline;
  protected
    FLength: SizeInt;
    FItems: TArrayOfT;
    class procedure RelocateOwned(const Source; var Dest; Bytes: SizeInt); static; inline;

    class function GrowCapacity(ACapacity: SizeInt): SizeInt; static; inline;
    function PrepareAddingItem: SizeInt; virtual;
    function PrepareAddingRange(ACount: SizeInt): SizeInt; virtual;
    procedure Notify(const AValue: T; ACollectionNotification: TCollectionNotification); virtual;
    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T; virtual;
    procedure SetCapacity(AValue: SizeInt); virtual; abstract;
    function GetCount: SizeInt; virtual;
  public
    function ToArray: TArray<T>; override;

    property Count: SizeInt read GetCount;
    property Capacity: SizeInt read GetCapacity write SetCapacity;
    property List: TArrayOfT read FItems;
    property OnNotify: TCollectionNotifyEvent<T> read FOnNotify write FOnNotify;

    procedure TrimExcess; virtual; abstract;
  end;

  TCustomListEnumerator<T> = class abstract(TEnumerator<T>)
  protected
    FList: TCustomList<T>;
    FIndex: SizeInt;
    function DirectCurrent: T; inline;
    function DoMoveNext: boolean; override;
    function DoGetCurrent: T; override;
    function GetCurrent: T; virtual;
  public
    constructor Create(AList: TCustomList<T>);
  end;

  TCustomListWithPointers<T> = class(TCustomList<T>)
  public type
    TPointersEnumerator = class(TCustomPointersEnumerator<T, PT>)
    protected
      FList: TCustomListWithPointers<T>;
      FIndex: SizeInt;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: PT; override;
    public
      constructor Create(AList: TCustomListWithPointers<T>);
    end;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
  end;

  TList<T> = class(TCustomListWithPointers<T>)
  private var
    FComparer: IComparer<T>;
    FUseDefaultComparer: Boolean;
  protected
    // bug #24287 - workaround for generics type name conflict (Identifier not found)
    // next bug workaround - for another error related to previous workaround
    // change order (method must be declared before TEnumerator declaration)
    function DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>; override;
  public
    // with this type declaration i found #24285, #24285
    type
      // bug workaround
      TEnumerator = class(TCustomListEnumerator<T>)
      public
        function MoveNext: boolean; reintroduce; inline;
        property Current: T read DirectCurrent;
      end;
      TEmptyFunc = reference to function (const L, R: T): Boolean;
      arrayofT = TArrayOfT;

    function GetEnumerator: TEnumerator; reintroduce;
  protected
    procedure SetCapacity(AValue: SizeInt); override;
    procedure SetCount(AValue: SizeInt);
    procedure InitializeList; virtual;
    procedure InternalInsert(AIndex: SizeInt; const AValue: T);
  private
    function TryInsertBorrowed(AIndex: SizeInt; const AValue: T): Boolean; noinline;
    procedure InsertFromStorage(AIndex: SizeInt; Value: Pointer; ElementSize: SizeUInt; ACount: SizeInt; SingleItem: Boolean);
    procedure OpenGap(AIndex, OldCount, ACount: SizeInt; InitializeGap: Boolean); inline;
    function GetItem(AIndex: SizeInt): T; inline;
    procedure SetItem(AIndex: SizeInt; const AValue: T); inline;
    class procedure SwapUnmanaged(var Left, Right: T); static; inline;
    class procedure SwapManaged(var Left, Right: T); static; inline;
    class procedure SwapOwned(var Left, Right: T); static; inline;
    { the one gate for every storage fast path: an exact TList<T> cannot
      have Notify overridden in a descendant, and without a subscriber
      the virtual Notify is an empty call - the elements may then be
      moved as raw storage instead of one-by-one }
    function DirectStorage: Boolean; inline;
    { noinline: a generic method's body is compiled in the USER's module
      with the user's -O switches, so without it -O3 auto-inline folds
      this arm back into Delete's caller frame - and with it the
      discarded-DoRemove-result temp pair this split exists to remove }
    procedure DeleteFallback(AIndex: SizeInt); noinline;
  public
    constructor Create; overload;
    constructor Create(const AComparer: IComparer<T>); overload;
    constructor Create(ACollection: TList<T>); overload;
    constructor Create(ACollection: TEnumerable<T>); overload;
    constructor Create(aValues : Array of T); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>); overload;
    {$ENDIF}
    destructor Destroy; override;

    function Add(const AValue: T): SizeInt; virtual;
    procedure AddRange(const AValues: array of T); virtual; overload;
    procedure AddRange(const AEnumerable: IEnumerable<T>); overload;
    procedure AddRange(AEnumerable: TEnumerable<T>); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    procedure AddRange(AEnumerable: TEnumerableWithPointers<T>); overload;
    {$ENDIF}

    procedure Insert(AIndex: SizeInt; const AValue: T); virtual;
    procedure InsertRange(AIndex: SizeInt; const AValues: array of T); virtual; overload;
    procedure InsertRange(AIndex: SizeInt; const AEnumerable: IEnumerable<T>); overload;
    procedure InsertRange(AIndex: SizeInt; const AEnumerable: TEnumerable<T>); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    procedure InsertRange(AIndex: SizeInt; const AEnumerable: TEnumerableWithPointers<T>); overload;
    {$ENDIF}

    procedure Pack; overload;
    procedure Pack(const IsEmpty: TEmptyFunc); overload;

    function Remove(const AValue: T): SizeInt;
    function RemoveItem(const Value: T; Direction: TDirection): SizeInt;
    procedure Delete(AIndex: SizeInt); inline;
    procedure DeleteRange(AIndex, ACount: SizeInt);
    function ExtractIndex(const AIndex: SizeInt): T; overload;
    Function ExtractAt(const AIndex: SizeInt): T; inline;
    function Extract(const AValue: T): T; overload;

    procedure Exchange(AIndex1, AIndex2: SizeInt); virtual;
    procedure Move(AIndex, ANewIndex: SizeInt); virtual;

    function First: T; inline;
    function Last: T; inline;

    procedure Clear;

    function Contains(const AValue: T): Boolean; inline;
    function IndexOf(const AValue: T): SizeInt; virtual;
    function LastIndexOf(const AValue: T): SizeInt; virtual;

    procedure Reverse;

    procedure TrimExcess; override;

    procedure Sort; overload;
    procedure Sort(const AComparer: IComparer<T>); overload;
    function BinarySearch(const AItem: T; out AIndex: SizeInt): Boolean; overload;
    function BinarySearch(const AItem: T; out AIndex: SizeInt; const AComparer: IComparer<T>): Boolean; overload;
    function BinarySearch(const AItem: T; out AIndex: Integer): Boolean; overload;
    function BinarySearch(const AItem: T; out AIndex: Integer; const AComparer: IComparer<T>): Boolean; overload;

    property Count: SizeInt read FLength write SetCount;
    property Items[Index: SizeInt]: T read GetItem write SetItem; default;
  end;

  TCollectionSortStyle = (cssNone,cssUser,cssAuto);
  TCollectionSortStyles = Set of TCollectionSortStyle;

  TSortedList<T> = class(TList<T>)
  private
    FDuplicates: TDuplicates;
    FSortStyle: TCollectionSortStyle;
    function GetSorted: boolean;
    procedure SetSorted(AValue: boolean);
    procedure SetSortStyle(AValue: TCollectionSortStyle);
  protected
    procedure InitializeList; override;
  public
    function Add(const AValue: T): SizeInt; override; overload;
    procedure AddRange(const AValues: array of T); override; overload;
    procedure Insert(AIndex: SizeInt; const AValue: T); override;
    procedure Exchange(AIndex1, AIndex2: SizeInt); override;
    procedure Move(AIndex, ANewIndex: SizeInt); override;
    procedure InsertRange(AIndex: SizeInt; const AValues: array of T); override; overload;
    property Duplicates: TDuplicates read FDuplicates write FDuplicates;
    property Sorted: Boolean read GetSorted write SetSorted;
    property SortStyle: TCollectionSortStyle read FSortStyle write SetSortStyle;

    function ConsistencyCheck(ARaiseException: boolean = true): boolean; virtual;
  end;

  TThreadList<T> = class
  private
    FList: TList<T>;
    FLock: TRTLCriticalSection;
    FDuplicates: TDuplicates;
  public
    constructor Create;
    destructor Destroy; override;

    procedure Add(const AValue: T);
    procedure Remove(const AValue: T);
    procedure Clear;

    function LockList: TList<T>;
    procedure UnlockList; inline;

    property Duplicates: TDuplicates read FDuplicates write FDuplicates;
  end;

  { A bounded FIFO. Call DoShutDown, join users, then destroy the queue. }
  TThreadedQueue<T> = class
  private
    FBuffer: array of T;
    FGuard: TRTLCriticalSection;
    FReadable, FWritable: PEventState;
    FReaders, FWriters: NativeInt;
    FHead, FCount: NativeInt;
    FPushed, FPopped: UInt64;
    FClosed: Boolean;
    FPushTimeout, FPopTimeout: Cardinal;
    function GetQueueSize: NativeInt;
    function GetShutDown: Boolean;
    function GetTotalItemsPushed: UInt64;
    function GetTotalItemsPopped: UInt64;
    function WaitReady(Event: PEventState; var Waiters: NativeInt; Timeout: Cardinal; Started: QWord): TWaitResult;
  public
    constructor Create(AQueueDepth: Integer = 10; PushTimeout: Cardinal = High(Cardinal);
      PopTimeout: Cardinal = High(Cardinal));
    destructor Destroy; override;
    procedure Grow(ADelta: NativeInt);
    function PushItem(const AItem: T): TWaitResult; overload;
    function PushItem(const AItem: T; out AQueueSize: NativeInt): TWaitResult; overload;
    function PopItem: T; overload;
    function PopItem(out AQueueSize: NativeInt): T; overload;
    function PopItem(out AQueueSize: NativeInt; var AItem: T): TWaitResult; overload;
    function PopItem(var AItem: T): TWaitResult; overload;
    function PushItem(const AItem: T; out AQueueSize: Integer): TWaitResult; overload;
    function PopItem(out AQueueSize: Integer): T; overload;
    function PopItem(out AQueueSize: Integer; var AItem: T): TWaitResult; overload;
    procedure DoShutDown;
    property QueueSize: NativeInt read GetQueueSize;
    property ShutDown: Boolean read GetShutDown;
    property TotalItemsPushed: UInt64 read GetTotalItemsPushed;
    property TotalItemsPopped: UInt64 read GetTotalItemsPopped;
  end;

  TQueue<T> = class(TCustomList<T>)
  public type
    TPointersEnumerator = class(TCustomPointersEnumerator<T, PT>)
    protected
      FQueue: TQueue<T>;
      FIndex: SizeInt;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: PT; override;
    public
      constructor Create(AQueue: TQueue<T>);
    end;
  protected
    function PrepareAddingItem: SizeInt; override;
    function GetPtrEnumerator: TEnumerator<PT>; override;
  protected
    // bug #24287 - workaround for generics type name conflict (Identifier not found)
    // next bug workaround - for another error related to previous workaround
    // change order (function must be declared before TEnumerator declaration}
    function DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>; override;
  public
    type
      TEnumerator = class(TCustomListEnumerator<T>)
      public
        constructor Create(AQueue: TQueue<T>);
        function MoveNext: boolean; reintroduce; inline;
        property Current: T read DirectCurrent;
      end;

    function GetEnumerator: TEnumerator; reintroduce;
  private
    FLow: SizeInt;
    procedure MoveToFront;
  protected
    procedure SetCapacity(AValue: SizeInt); override;
    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T; override;
    function GetCount: SizeInt; override;
  public
    function ToArray: TArray<T>; override;
    constructor Create(ACollection: TEnumerable<T>); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>); overload;
    {$ENDIF}
    destructor Destroy; override;
    procedure Enqueue(const AValue: T);
    function Dequeue: T;
    function Extract: T;
    function Peek: T; inline;
    procedure Clear;
    procedure TrimExcess; override;
  end;

  TStack<T> = class(TCustomListWithPointers<T>)
  protected
  // bug #24287 - workaround for generics type name conflict (Identifier not found)
  // next bug workaround - for another error related to previous workaround
  // change order (function must be declared before TEnumerator declaration}
    function DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>; override;
  public
    type
      TEnumerator = class(TCustomListEnumerator<T>)
      public
        function MoveNext: boolean; reintroduce; inline;
        property Current: T read DirectCurrent;
      end;

    function GetEnumerator: TEnumerator; reintroduce;
  protected
    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T; override;
    procedure SetCapacity(AValue: SizeInt); override;
  public
    constructor Create(ACollection: TEnumerable<T>); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>); overload;
    {$ENDIF}
    destructor Destroy; override;
    procedure Clear;
    procedure Push(const AValue: T);
    function Pop: T; inline;
    function Peek: T; inline;
    function Extract: T; inline;
    procedure TrimExcess; override;
  end;

  TObjectList<T: class> = class(TList<T>)
  private
    FObjectsOwner: Boolean;
  protected
    procedure Notify(const AValue: T; ACollectionNotification: TCollectionNotification); override;
  public
    constructor Create(AOwnsObjects: Boolean = True); overload;
    constructor Create(const AComparer: IComparer<T>; AOwnsObjects: Boolean = True); overload;
    constructor Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean = True); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean = True); overload;
    {$ENDIF}
    property OwnsObjects: Boolean read FObjectsOwner write FObjectsOwner;
  end;

  TObjectQueue<T: class> = class(TQueue<T>)
  private
    FObjectsOwner: Boolean;
  protected
    procedure Notify(const AValue: T; ACollectionNotification: TCollectionNotification); override;
  public
    constructor Create(AOwnsObjects: Boolean = True); overload;
    constructor Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean = True); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean = True); overload;
    {$ENDIF}
    procedure Dequeue;
    property OwnsObjects: Boolean read FObjectsOwner write FObjectsOwner;
  end;

  TObjectStack<T: class> = class(TStack<T>)
  private
    FObjectsOwner: Boolean;
  protected
    procedure Notify(const AValue: T; ACollectionNotification: TCollectionNotification); override;
  public
    constructor Create(AOwnsObjects: Boolean = True); overload;
    constructor Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean = True); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean = True); overload;
    {$ENDIF}
    function Pop: T;
    property OwnsObjects: Boolean read FObjectsOwner write FObjectsOwner;
  end;

  PObject = ^TObject;


{
    This file is part of the Free Pascal/NewPascal run time library.
    Copyright (c) 2014 by Maciej Izak (hnb)
    member of the NewPascal development team (http://newpascal.org)

    Copyright(c) 2004-2018 DaThoX

    It contains the generics collections library

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

    Acknowledgment

    Thanks to Sphere 10 Software (http://sphere10.com) for sponsoring
    many new types and major refactoring of entire library

    Thanks to mORMot (http://synopse.info) project for the best implementations
    of hashing functions like crc32c and xxHash32 :)

 **********************************************************************}

{$WARNINGS OFF}
type
  TEmptyRecord = record // special record for Dictionary TValue (Dictionary as Set)
  end;

  { TPair }

  TPair<TKey, TValue> = record
  public
    Key: TKey;
    Value: TValue;
    class function Create(AKey: TKey; AValue: TValue): TPair<TKey, TValue>; static;
  end;

  { TCustomDictionary }

  // bug #24283 and #24097 (forward declaration) - should be:
  // TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS> = class(TEnumerable<TPair<TKey, TValue> >);
  TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS> = class abstract
  public type
    //  workaround... no generics types in generics types
    TDictionaryPair = TPair<TKey, TValue>;
    PDictionaryPair = ^TDictionaryPair;
    PKey = ^TKey;
    PValue = ^TValue;
    THashFactoryClass = THashFactory;
  protected
    FEqualityComparer: IEqualityComparer<TKey>;
    FKeys: TEnumerable<TKey>;
    FValues: TEnumerable<TValue>;
    FMaxLoadFactor: single;
  protected
    procedure SetCapacity(ACapacity: SizeInt); virtual; abstract;
    // bug #24283. workaround for this class because can't inherit from TEnumerable
    function DoGetEnumerator: TEnumerator<TDictionaryPair>; virtual; abstract; {override;}

    procedure SetMaxLoadFactor(AValue: single); virtual; abstract;
    function GetLoadFactor: single; virtual; abstract;
    function GetCapacity: SizeInt; virtual; abstract;
  public
    property MaxLoadFactor: single read FMaxLoadFactor write SetMaxLoadFactor;
    property LoadFactor: single read GetLoadFactor;
    property Capacity: SizeInt read GetCapacity write SetCapacity;

    procedure Clear; virtual; abstract;
    procedure Add(const APair: TPair<TKey, TValue>); virtual; abstract;
  strict private // bug #24283. workaround for this class because can't inherit from TEnumerable
    function GetIsEmpty: Boolean; inline;
    function ToArray(ACount: SizeInt): TArray<TDictionaryPair>; overload;
  public
    function ToArray: TArray<TDictionaryPair>; virtual; final; {override; final; // bug #24283} overload;

    constructor Create; virtual; overload;
    constructor Create(ACapacity: SizeInt); virtual; overload;
    constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); virtual; overload;
    constructor Create(const AComparer: IEqualityComparer<TKey>); overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>); virtual; overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); virtual; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>); virtual; overload;
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); virtual; overload;
    {$ENDIF}
    constructor Create(const AItems: array of TDictionaryPair); overload;
    constructor Create(const AItems: array of TDictionaryPair; const AComparer: IEqualityComparer<TKey>); overload;
    { Delphi's Create(Collection) with another dictionary: this class is not a
      TEnumerable (see above), so the TEnumerable overload does not take one }
    constructor Create(ASource: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>); overload;

    destructor Destroy; override;
  private
    FOnKeyNotify: TCollectionNotifyEvent<TKey>;
    FOnValueNotify: TCollectionNotifyEvent<TValue>;
    { Notifications have an effect only when a handler is assigned, a
      descendant overrides KeyNotify/ValueNotify (TObjectDictionary) or both;
      FNotify caches that, so the hot paths skip the two virtual calls per
      operation that a plain TDictionary otherwise pays for nothing. }
    FNotify: Boolean;
    FNotifyOverride: Boolean;
  private type
    TKeyNotifyProc = procedure(const AKey: TKey; ACollectionNotification: TCollectionNotification) of object;
    TValueNotifyProc = procedure(const AValue: TValue; ACollectionNotification: TCollectionNotification) of object;
    TNotifyBase = TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>;
  private
    procedure SetOnKeyNotify(const AValue: TCollectionNotifyEvent<TKey>);
    procedure SetOnValueNotify(const AValue: TCollectionNotifyEvent<TValue>);
    procedure UpdateNotify; inline;
  protected
    procedure UpdateItemsThreshold(ASize: SizeInt); virtual; abstract;
    { the copy constructors merge their source like Delphi's: a repeated key
      keeps the last value instead of raising }
    procedure AddOrSetPair(const APair: TDictionaryPair); virtual; abstract;

    procedure KeyNotify(const AKey: TKey; ACollectionNotification: TCollectionNotification); virtual;
    procedure ValueNotify(const AValue: TValue; ACollectionNotification: TCollectionNotification); virtual;
    procedure PairNotify(const APair: TDictionaryPair; ACollectionNotification: TCollectionNotification); inline;
    procedure SetValue(var AValue: TValue; const ANewValue: TValue);
    property NotifyActive: Boolean read FNotify;
  public
    property OnKeyNotify: TCollectionNotifyEvent<TKey> read FOnKeyNotify write SetOnKeyNotify;
    property OnValueNotify: TCollectionNotifyEvent<TValue> read FOnValueNotify write SetOnValueNotify;
  protected // FItemsLength must be declared at the end of TCustomDictionary
    FItemsLength: SizeInt;
  public
    property Count: SizeInt read FItemsLength;
    property IsEmpty: Boolean read GetIsEmpty;
  end;

  { TCustomDictionaryEnumerator }

  TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS> = class abstract(TEnumerator< T >)
  protected
    FDictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>;
    FIndex: SizeInt;
  protected
    function DoGetCurrent: T; override;
    function GetCurrent: T; virtual;
  public
    constructor Create(ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
  end;

  { TDictionaryEnumerable }

  TDictionaryEnumerable<TDictionaryEnumerator: TObject; TDictionaryPointersEnumerator, // ... inherits from TCustomDictionaryEnumerator. workaround...
    T, CUSTOM_DICTIONARY_CONSTRAINTS> = class abstract(TEnumerableWithPointers<T>)
  private
    FDictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>;
    function GetCount: SizeInt;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
    function DoGetEnumerator: TDictionaryEnumerator; override;
  public
    constructor Create(ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
    function GetEnumerator: TDictionaryEnumerator; reintroduce; inline;
    function ToArray: TArray<T>; override; final;
    property Count: SizeInt read GetCount;
  end;

  // more info : http://en.wikipedia.org/wiki/Open_addressing

  { TOpenAddressingEnumerator }

  TOpenAddressingEnumerator<T, OPEN_ADDRESSING_CONSTRAINTS> = class abstract(TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>)
  protected
    function DirectMoveNext: Boolean; inline;
    function DoMoveNext: Boolean; override;
  end;

  TOpenAddressingPointersEnumerator<TItem, PDictionaryPair> = class abstract(TEnumerator<PDictionaryPair>)
  private var
    FItems: ^TArray<TItem>;
    FIndex: SizeInt;
  protected
    function DoMoveNext: boolean; override;
    function DoGetCurrent: PDictionaryPair; override;
    function GetCurrent: PDictionaryPair; virtual;
  public
    constructor Create(var AItems);
  end;

  TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair> = record
  private type
    PArray = ^TArray<TItem>;
    function Items: PArray; inline;
    function GetCount: SizeInt; inline;
  public
    function GetEnumerator: TPointersEnumerator;
    function ToArray: TArray<PDictionaryPair>;
    property Count: SizeInt read GetCount;
  end;

  TOnGetMemoryLayoutKeyPosition = procedure(Sender: TObject; AKeyPos: UInt32) of object;

  TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS> = class abstract(TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>)
  private type
    PItem = ^TItem;
    TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;

    TItemsArray = array of TItem;
    TPointersEnumerator = class(TOpenAddressingPointersEnumerator<TItem, PDictionaryPair>);
    TPointersCollection = TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair>;
  public type
    PPointersCollection = ^TPointersCollection;
  private var // FItems must be declared as first field
    FItems: TItemsArray;
    FItemsThreshold: SizeInt;

    procedure Resize(ANewSize: SizeInt);
    function PrepareAddingItem: boolean;
    procedure InternalDoAdd(const AKey: TKey; const AValue: TValue; AHash: UInt32; var ABucketIndex: SizeInt); inline;
  protected
    function RealItemsLength: SizeInt; virtual;
    function Rehash(ASizePow2: SizeInt; AForce: Boolean = False): boolean; virtual;
    function FindBucketIndex(const AKey: TKey): SizeInt; overload; inline;
    function FindBucketIndex(const AKey: TKey; out AHash: UInt32): SizeInt; overload; inline;
    function FindBucketIndex(const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt; virtual; abstract; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt; virtual;
    function GetKeyFromBucket(ABucketIndex: SizeInt): TKey; inline;
    function GetValueFromBucket(ABucketIndex: SizeInt): TValue; inline;
    function GetMutableValueFromBucket(ABucketIndex: SizeInt): PValue; inline;
  public
    type
      // Enumerators
      TPairEnumerator = class(TOpenAddressingEnumerator<TDictionaryPair, OPEN_ADDRESSING_CONSTRAINTS>)
      protected
        function DirectCurrent: TPair<TKey,TValue>; inline;
        function GetCurrent: TPair<TKey,TValue>; override;
      public
        function MoveNext: Boolean; reintroduce; inline;
        property Current: TPair<TKey,TValue> read DirectCurrent;
      end;

      TValueEnumerator = class(TOpenAddressingEnumerator<TValue, OPEN_ADDRESSING_CONSTRAINTS>)
      protected
        function DirectCurrent: TValue; inline;
        function GetCurrent: TValue; override;
      public
        function MoveNext: Boolean; reintroduce; inline;
        property Current: TValue read DirectCurrent;
      end;

      TPValueEnumerator = class(TOpenAddressingEnumerator<PValue, OPEN_ADDRESSING_CONSTRAINTS>)
      protected
        function GetCurrent: PValue; override;
      end;

      TKeyEnumerator = class(TOpenAddressingEnumerator<TKey, OPEN_ADDRESSING_CONSTRAINTS>)
      protected
        function DirectCurrent: TKey; inline;
        function GetCurrent: TKey; override;
      public
        function MoveNext: Boolean; reintroduce; inline;
        property Current: TKey read DirectCurrent;
      end;

      TPKeyEnumerator = class(TOpenAddressingEnumerator<PKey, OPEN_ADDRESSING_CONSTRAINTS>)
      protected
        function GetCurrent: PKey; override;
      end;

      // Collections
      TValueCollection = class(TDictionaryEnumerable<TValueEnumerator, TPValueEnumerator, TValue, CUSTOM_DICTIONARY_CONSTRAINTS>);

      TKeyCollection = class(TDictionaryEnumerable<TKeyEnumerator, TPKeyEnumerator, TKey, CUSTOM_DICTIONARY_CONSTRAINTS>);

    // bug #24283 - workaround related to lack of DoGetEnumerator
    function GetEnumerator: TPairEnumerator; reintroduce;
  private
    function GetKeys: TKeyCollection;
    function GetValues: TValueCollection;
    function GetPointers: PPointersCollection; inline;
  private
    function ContainsOrdinalValue(const AValue: TValue;
      const AEqualityComparer: IEqualityComparer<TValue>): Integer;
    function GetItem(const AKey: TKey): TValue; inline;
    procedure SetItem(const AKey: TKey; const AValue: TValue); inline;
    procedure AddItem(var AItem: TItem; const AKey: TKey; const AValue: TValue; const AHash: UInt32); inline;
  protected
     // useful for using dictionary as array
    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): TValue; virtual;
    function DoAdd(const AKey: TKey; const AValue: TValue; AHash: UInt32; ABucketIndex: SizeInt): SizeInt; virtual; overload;
    function DoAdd(const AKey: TKey; const AValue: TValue; AHash: UInt32): SizeInt; overload;
    function DoAdd(const AKey: TKey; const AValue: TValue): SizeInt; virtual; overload;

    procedure UpdateItemsThreshold(ASize: SizeInt); override;
    procedure AddOrSetPair(const APair: TDictionaryPair); override;

    procedure SetCapacity(ACapacity: SizeInt); override;
    // bug #24283 - can't descend from TEnumerable
    function DoGetEnumerator: TEnumerator<TDictionaryPair>; override;
    procedure SetMaxLoadFactor(AValue: single); override;
    function GetLoadFactor: single; override;
    function GetCapacity: SizeInt; override;
  public
    // many constructors because bug #25607
    constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); override; overload;

    procedure Add(const APair: TPair<TKey, TValue>); override; overload;
    procedure Add(const AKey: TKey; const AValue: TValue); overload; inline;
    procedure Remove(const AKey: TKey);
    function ExtractPair(const AKey: TKey): TPair<TKey, TValue>;
    procedure Clear; override;
    procedure TrimExcess;
    function GetOrAddMutableValue(const AKey: TKey): PValue; inline;
    function GetMutableValue(const AKey: TKey): PValue; inline;
    function TryGetMutableValue(const AKey: TKey; out APValue: PValue): Boolean;
    function TryGetValue(const AKey: TKey; var AValue: TValue): Boolean; inline;
    function TryAdd(const AKey: TKey; const AValue: TValue): Boolean;
    procedure AddOrSetValue(const AKey: TKey; const AValue: TValue);
    function ContainsKey(const AKey: TKey): Boolean; inline;
    function ContainsValue(const AValue: TValue): Boolean; overload;
    function ContainsValue(const AValue: TValue; const AEqualityComparer: IEqualityComparer<TValue>): Boolean; virtual; overload;

    property Items[Index: TKey]: TValue read GetItem write SetItem; default;
    property Keys: TKeyCollection read GetKeys;
    property Values: TValueCollection read GetValues;
    property Ptr: PPointersCollection read GetPointers;

    procedure GetMemoryLayout(const AOnGetMemoryLayoutKeyPosition: TOnGetMemoryLayoutKeyPosition);
  end;

  TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS> = class(TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>)
  private class var
    FUtf8SliceDefault: Pointer;
  private
    { Keep comparer initialization and its interface temporary off the hot path. }
    class function InitUtf8Slice: Pointer; static; noinline;
    function TryGetValueUtf8Converted(AKey: PAnsiChar; AByteLength: SizeInt; var AValue: TValue): Boolean;
  private type // for workaround Lazarus bug #25613
    _TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;
  protected
    function FindConvertedUtf8Key(const AKey: TKey): SizeInt; virtual;
    procedure NotifyIndexChange(AFrom, ATo: SizeInt); virtual;
    function Rehash(ASizePow2: SizeInt; AForce: Boolean = False): Boolean; override;
    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): TValue; override;
    function FindBucketIndex(const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt; override; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey;
      var AHash: UInt32): SizeInt; override;
  public
    { A borrowed UTF-8 slice, valid for this call only. No terminator is required.
      UTF8String/RawByteString with the default comparer use the bytes directly.
      Other AnsiString encodings, UnicodeString, WideString and custom comparers
      use a converted owning key. Other key kinds are rejected.
      nil is valid only with zero length. }
    function TryGetValueUtf8(AKey: PAnsiChar; AByteLength: SizeInt; var AValue: TValue): Boolean;
  end;

  // More info and TODO
  // https://github.com/OpenHFT/UntitledCollectionsProject/wiki/Tombstones-purge-from-hashtable:-theory-and-practice

  TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS> = class abstract(TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>)
  private
    FTombstonesCount: SizeInt;
  protected
    function Rehash(ASizePow2: SizeInt; AForce: Boolean = False): boolean; override;
    function RealItemsLength: SizeInt; override;

    function FindBucketIndexOrTombstone(const AItems: TArray<TItem>; const AKey: TKey;
      out AHash: UInt32): SizeInt; virtual; abstract;

    function DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): TValue; override;
    function DoAdd(const AKey: TKey; const AValue: TValue): SizeInt; override;
  public
    property TombstonesCount: SizeInt read FTombstonesCount;
    procedure ClearTombstones; virtual;
    procedure Clear; override;
  end;

  TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS> = class(TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>)
  private type // for workaround Lazarus bug #25613
    _TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;
  protected
    function FindBucketIndex(const AItems: TArray<TItem>; const AKey: TKey;
      out AHash: UInt32): SizeInt; override; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey;
      var AHash: UInt32): SizeInt; override;
    function FindBucketIndexOrTombstone(const AItems: TArray<TItem>; const AKey: TKey;
      out AHash: UInt32): SizeInt; override;
  end;

  TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS> = class(TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS>)
  private
    FPrimaryNumberAsSizeApproximation: SizeInt;
  protected
    procedure UpdateItemsThreshold(ASize: SizeInt); override;
    function FindBucketIndex(const AItems: TArray<TItem>;
      const AKey: TKey; out AHash: UInt32): SizeInt; override; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey;
      var AHash: UInt32): SizeInt; override;
    function FindBucketIndexOrTombstone(const AItems: TArray<TItem>;
      const AKey: TKey; out AHash: UInt32): SizeInt; override;
  end;

  TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS> = class(TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>)
  private type // for workaround Lazarus bug #25613
    _TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;
  private
    R: UInt32;
  protected
    procedure UpdateItemsThreshold(ASize: SizeInt); override;
    function FindBucketIndex(const AItems: TArray<TItem>; const AKey: TKey;
      out AHash: UInt32): SizeInt; override; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey;
      var AHash: UInt32): SizeInt; override;
    function FindBucketIndexOrTombstone(const AItems: TArray<TItem>; const AKey: TKey;
      out AHash: UInt32): SizeInt; override;
  strict protected
    constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); override; overload;
    constructor Create(const AComparer: IEqualityComparer<TKey>); reintroduce; overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); override; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); override; overload;
    {$ENDIF}
  public // bug #26181 (redundancy of constructors)
    constructor Create(ACapacity: SizeInt); override; overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>); override; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>); override; overload;
    {$ENDIF}
    constructor Create(ACapacity: SizeInt; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    constructor Create(const AComparer: IExtendedEqualityComparer<TKey>); overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    {$ENDIF}
  end;

  TDeamortizedDArrayCuckooMapEnumerator<T, CUCKOO_CONSTRAINTS> = class abstract(TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>)
  private type // for workaround Lazarus bug #25613
    TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;
    TItemsArray = array of TItem;
  private
    FMainIndex: SizeInt;
  protected
    function DoMoveNext: Boolean; override;
  public
    constructor Create(ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
  end;

  TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair> = class abstract(TEnumerator<PDictionaryPair>)
  private var // FItems must be declared as first field and FQueue as second
    FItems: ^TItemsDArray;
    FQueue: TQueueDictionary;
    FIndex: SizeInt;
    FMainIndex: SizeInt;
  protected
    function DoMoveNext: boolean; override;
    function DoGetCurrent: PDictionaryPair; override;
    function GetCurrent: PDictionaryPair; virtual;
  public
    constructor Create(var AItems; AQueue: TQueueDictionary; ACount: SizeInt);
  end;

  TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair> = record
  private type
    PArray = ^TItemsDArray;
    function Items: PArray; inline;
    function GetCount: SizeInt; inline;
    function GetQueue: TQueueDictionary; inline;
  public
    function GetEnumerator: TPointersEnumerator;
    function ToArray: TArray<PDictionaryPair>;
    property Count: SizeInt read GetCount;
  end;

  // more info :
  // http://arxiv.org/abs/0903.0391

  TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS> = class(TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>)
  private const // Lookup Result
    LR_NIL = -1;
    LR_QUEUE = -2;
  private type
    PItem = ^TItem;
    TItem = record
      Hash: UInt32;
      Pair: TPair<TKey, TValue>;
    end;
    TValueForQueue = TItem;

    TQueueDictionary = class(TOpenAddressingLP<TKey, TValueForQueue, TDefaultHashFactory, TLinearProbing>)
    private type // for workaround Lazarus bug #25613
      _TItem = record
        Hash: UInt32;
        Pair: TPair<TKey, TValueForQueue>;
      end;
    private
      FIdx: TList<UInt32>; // list to keep order
    protected
      procedure NotifyIndexChange(AFrom, ATo: SizeInt); override;
      function Rehash(ASizePow2: SizeInt; AForce: Boolean = False): Boolean; override;
    public
      procedure InsertIntoBack(AItem: Pointer);
      procedure InsertIntoHead(AItem: Pointer);
      function IsEmpty: Boolean;
      function Pop: Pointer;
      constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); override; overload;
      destructor Destroy; override;
    end;

    // cycle-detection mechanism class
    TCDM = class(TOpenAddressingSH<TKey, TEmptyRecord, TDefaultHashFactory, TLinearProbing>);
    TItemsArray = array of TItem;
    TItemsDArray = array[0..Pred(TCuckooCfg.D)] of TItemsArray;
    TPointersEnumerator = TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair>;
    TPointersCollection = TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>;
  public type
    PPointersCollection = ^TPointersCollection;
  private var
    FItems: TItemsDArray;
    FQueue: TQueueDictionary;  // probably can be optimized - hash TItem give information from TItem.Hash for cuckoo ...
      // currently is kept in "TQueueDictionary = class(TOpenAddressingSH<TKey, TItem, ...>"

    FCDM: TCDM; // cycle-detection mechanism
    FItemsThreshold: SizeInt;
  // sadly there is bug #24848 for class var ...
  {class} var
    CUCKOO_SIGN, CUCKOO_INDEX_SIZE, CUCKOO_HASH_SIGN: UInt32;
    // CUCKOO_MAX_ITEMS_LENGTH: <- to do : calc max length for items based on CUCKOO sign
    // maybe some CDM bloom filter?

    procedure Resize(ANewSize: SizeInt);
    procedure Rehash(ASizePow2: SizeInt);
    procedure PrepareAddingItem;
  protected
    procedure UpdateItemsThreshold(ASize: SizeInt); override;
    function Lookup(const AKey: TKey; var AHashListOrIndex: PUInt32): SizeInt; inline; overload;
    function Lookup(const AItems: TItemsDArray; const AKey: TKey; var AHashListOrIndex: PUInt32): SizeInt; virtual; overload;
  public
    type
      // Enumerators
      TPairEnumerator = class(TDeamortizedDArrayCuckooMapEnumerator<TDictionaryPair, CUCKOO_CONSTRAINTS>)
      protected
        function GetCurrent: TPair<TKey,TValue>; override;
      end;

      TValueEnumerator = class(TDeamortizedDArrayCuckooMapEnumerator<TValue, CUCKOO_CONSTRAINTS>)
      protected
        function GetCurrent: TValue; override;
      end;

      TPValueEnumerator = class(TDeamortizedDArrayCuckooMapEnumerator<PValue, CUCKOO_CONSTRAINTS>)
      protected
        function GetCurrent: PValue; override;
      end;

      TKeyEnumerator = class(TDeamortizedDArrayCuckooMapEnumerator<TKey, CUCKOO_CONSTRAINTS>)
      protected
        function GetCurrent: TKey; override;
      end;

      TPKeyEnumerator = class(TDeamortizedDArrayCuckooMapEnumerator<PKey, CUCKOO_CONSTRAINTS>)
      protected
        function GetCurrent: PKey; override;
      end;

      // Collections
      TValueCollection = class(TDictionaryEnumerable<TValueEnumerator, TPValueEnumerator, TValue, CUSTOM_DICTIONARY_CONSTRAINTS>);

      TKeyCollection = class(TDictionaryEnumerable<TKeyEnumerator, TPKeyEnumerator, TKey, CUSTOM_DICTIONARY_CONSTRAINTS>);

    // bug #24283 - workaround related to lack of DoGetEnumerator
    function GetEnumerator: TPairEnumerator; reintroduce;
  private
    function GetKeys: TKeyCollection;
    function GetValues: TValueCollection;
    function GetPointers: PPointersCollection; inline;
  private
    function GetItem(const AKey: TKey): TValue; inline;
    procedure SetItem(const AKey: TKey; const AValue: TValue); overload; inline;
    procedure SetItem(const AValue: TValue; const AHashListOrIndex: PUInt32; ALookupResult: SizeInt); overload;

    procedure AddItem(const AItems: TItemsDArray; const AKey: TKey; const AValue: TValue; const AHashList: PUInt32); overload;
    procedure DoAdd(const AKey: TKey; const AValue: TValue; const AHashList: PUInt32); overload; inline;
    function DoRemove(const AHashListOrIndex: PUInt32; ALookupResult: SizeInt;
      ACollectionNotification: TCollectionNotification): TValue;

    function GetQueueCount: SizeInt;
  protected
    procedure AddOrSetPair(const APair: TDictionaryPair); override;
    procedure SetCapacity(ACapacity: SizeInt); override;
    // bug #24283 - can't decadent from TEnumerable
    function DoGetEnumerator: TEnumerator<TDictionaryPair>; override;
    procedure SetMaxLoadFactor(AValue: single); override;
    function GetLoadFactor: single; override;
    function GetCapacity: SizeInt; override;
  strict protected // bug #26181
    constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); override; overload;
    constructor Create(const AComparer: IEqualityComparer<TKey>); reintroduce; overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); override; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>; const AComparer: IEqualityComparer<TKey>); override; overload;
    {$ENDIF}
  public
    // TODO: function TryFlushQueue(ACount: SizeInt): SizeInt;

    constructor Create; override; overload;
    constructor Create(ACapacity: SizeInt); override; overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>); override; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>); override; overload;
    {$ENDIF}
    constructor Create(ACapacity: SizeInt; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    constructor Create(const AComparer: IExtendedEqualityComparer<TKey>); overload;
    constructor Create(ACollection: TEnumerable<TDictionaryPair>; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<TDictionaryPair>; const AComparer: IExtendedEqualityComparer<TKey>); virtual; overload;
    {$ENDIF}
    destructor Destroy; override;

    procedure Add(const APair: TPair<TKey, TValue>); override; overload;
    procedure Add(const AKey: TKey; const AValue: TValue); overload;
    procedure Remove(const AKey: TKey);
    function ExtractPair(const AKey: TKey): TPair<TKey, TValue>;
    procedure Clear; override;
    procedure TrimExcess;
    function TryGetValue(const AKey: TKey; out AValue: TValue): Boolean;
    procedure AddOrSetValue(const AKey: TKey; const AValue: TValue);
    function ContainsKey(const AKey: TKey): Boolean; inline;
    function ContainsValue(const AValue: TValue): Boolean; overload;
    function ContainsValue(const AValue: TValue; const AEqualityComparer: IEqualityComparer<TValue>): Boolean; virtual; overload;

    property Items[Index: TKey]: TValue read GetItem write SetItem; default;
    property Keys: TKeyCollection read GetKeys;
    property Values: TValueCollection read GetValues;
    property Ptr: PPointersCollection read GetPointers;

    property QueueCount: SizeInt read GetQueueCount;
    procedure GetMemoryLayout(const AOnGetMemoryLayoutKeyPosition: TOnGetMemoryLayoutKeyPosition);
  end;

  TDictionaryOwnerships = set of (doOwnsKeys, doOwnsValues);

  TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS> = class(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>)
  private
    FOwnerships: TDictionaryOwnerships;
  protected
    procedure KeyNotify(const AKey: TKey; ACollectionNotification: TCollectionNotification); override;
    procedure ValueNotify(const AValue: TValue; ACollectionNotification: TCollectionNotification); override;
  public
    // can't be as "Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt = 0)"
    // because bug #25607
    constructor Create(AOwnerships: TDictionaryOwnerships); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships;
      const AComparer: IExtendedEqualityComparer<TKey>); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt;
      const AComparer: IExtendedEqualityComparer<TKey>); overload;
  end;

  TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS> = class(TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>)
  private
    FOwnerships: TDictionaryOwnerships;
  protected
    procedure KeyNotify(const AKey: TKey; ACollectionNotification: TCollectionNotification); override;
    procedure ValueNotify(const AValue: TValue; ACollectionNotification: TCollectionNotification); override;
  public
    // can't be as "Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt = 0)"
    // because bug #25607
    constructor Create(AOwnerships: TDictionaryOwnerships); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships;
      const AComparer: IEqualityComparer<TKey>); overload;
    constructor Create(AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt;
      const AComparer: IEqualityComparer<TKey>); overload;
  end;

  TOpenAddressingLinearLP<TKey, TValue, THashFactory> = class(
    TOpenAddressingLP<TKey, TValue, THashFactory, TLinearProbing>)
  private
    { Flat path: with the default equality comparer and a key kind whose
      equality is known at compile time (GetTypeKind folds at
      specialization), the lookup is one straight function - hash, probe
      loop, compare - without the interface calls into the comparer and the
      virtual FindBucketIndex hop.  Strings keep the factory hash of their
      content; ordinals and pointers are mixed by FlatHash, see there.  A
      custom comparer, a record or a float key take the comparer path. }
    FFlat: Boolean;
    class function FlatKind: Boolean; static; inline;
  private class var
    { Cache only the built-in factory's static comparer. Each copy of a
      specialization in another unit may initialize its own pointer. }
    FDefaultComparer: Pointer;
  private const
    { Key kinds whose flat hash and compare are a few instructions of their
      own: TryGetValue and ContainsKey paste the whole flat path into the
      caller.  A string's hash and compare are calls anyway, so its pasted
      probe loop saves one call and lengthens every caller; strings and the
      kinds of the comparer path look up through FindKey. }
    FlatInlineKinds = [tkInteger, tkInt64, tkQWord, tkEnumeration, tkBool,
      tkChar, tkWChar, tkClass, tkClassRef, tkPointer];
    { every kind the flat path serves: FFlat is False for any other key, so
      a method tests the kind first - a constant once the specialization
      is type checked - and the flat path is not even compiled for a record,
      a float, a Variant or an interface key }
    FlatKinds = FlatInlineKinds + [tkUString, tkAString];
  private
    function FlatHash(const AKey: TKey): UInt32; inline;
    function FlatEquals(const ALeft, ARight: TKey): Boolean; inline;
    function FlatFindForHash(const AItems: TArray<TItem>; const AKey: TKey; AHash: UInt32): SizeInt; inline;
    function FlatFind(const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt; inline;
    { the lookup behind one direct call; noinline because a generic method
      compiles in the user's module under the user's -O3 auto-inline, and
      this one exists to stay a call }
    function FindKey(const AKey: TKey): SizeInt; noinline;
  protected
    function FindConvertedUtf8Key(const AKey: TKey): SizeInt; override;
    function FindBucketIndex(const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt; override; overload;
    function FindBucketIndexForHash(const AItems: TArray<TItem>; const AKey: TKey;
      var AHash: UInt32): SizeInt; override;
    function GetItem(const AKey: TKey): TValue; inline;
    procedure SetItem(const AKey: TKey; const AValue: TValue); inline;
  public
    constructor Create(ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>); override; overload;
    function TryGetValue(const AKey: TKey; var AValue: TValue): Boolean; reintroduce; inline;
    function ContainsKey(const AKey: TKey): Boolean; reintroduce; inline;
    procedure AddOrSetValue(const AKey: TKey; const AValue: TValue); reintroduce;
    function TryAdd(const AKey: TKey; const AValue: TValue): Boolean; reintroduce;
    procedure Remove(const AKey: TKey); reintroduce;
    property Items[Index: TKey]: TValue read GetItem write SetItem; default;
    property Flat: Boolean read FFlat;
  end;

  // useful generics overloads
  TOpenAddressingLP<TKey, TValue, THashFactory> = class(TOpenAddressingLinearLP<TKey, TValue, THashFactory>);
  TOpenAddressingLP<TKey, TValue> = class(TOpenAddressingLinearLP<TKey, TValue, TDefaultHashFactory>);

  TObjectOpenAddressingLP<TKey, TValue, THashFactory> = class(TObjectOpenAddressingLP<TKey, TValue, THashFactory, TLinearProbing>);
  TObjectOpenAddressingLP<TKey, TValue> = class(TObjectOpenAddressingLP<TKey, TValue, TDefaultHashFactory, TLinearProbing>);

  // Linear Probing with Tombstones (LPT)
  TOpenAddressingLPT<TKey, TValue, THashFactory> = class(TOpenAddressingSH<TKey, TValue, THashFactory, TLinearProbing>);
  TOpenAddressingLPT<TKey, TValue> = class(TOpenAddressingSH<TKey, TValue, TDefaultHashFactory, TLinearProbing>);

  TOpenAddressingQP<TKey, TValue, THashFactory> = class(TOpenAddressingQP<TKey, TValue, THashFactory, TQuadraticProbing>);
  TOpenAddressingQP<TKey, TValue> = class(TOpenAddressingQP<TKey, TValue, TDefaultHashFactory, TQuadraticProbing>);

  TOpenAddressingDH<TKey, TValue, THashFactory> = class(TOpenAddressingDH<TKey, TValue, THashFactory, TDoubleHashing>);
  TOpenAddressingDH<TKey, TValue> = class(TOpenAddressingDH<TKey, TValue, TDelphiDoubleHashFactory, TDoubleHashing>);

  TCuckooD2<TKey, TValue, THashFactory> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D2>);
  TCuckooD2<TKey, TValue> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiDoubleHashFactory, TDeamortizedCuckooHashingCfg_D2>);

  TCuckooD4<TKey, TValue, THashFactory> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D4>);
  TCuckooD4<TKey, TValue> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiQuadrupleHashFactory, TDeamortizedCuckooHashingCfg_D4>);

  TCuckooD6<TKey, TValue, THashFactory> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D6>);
  TCuckooD6<TKey, TValue> = class(TDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiSixfoldHashFactory, TDeamortizedCuckooHashingCfg_D6>);

  TObjectCuckooD2<TKey, TValue, THashFactory> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D2>);
  TObjectCuckooD2<TKey, TValue> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiDoubleHashFactory, TDeamortizedCuckooHashingCfg_D2>);

  TObjectCuckooD4<TKey, TValue, THashFactory> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D4>);
  TObjectCuckooD4<TKey, TValue> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiQuadrupleHashFactory, TDeamortizedCuckooHashingCfg_D4>);

  TObjectCuckooD6<TKey, TValue, THashFactory> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, THashFactory, TDeamortizedCuckooHashingCfg_D6>);
  TObjectCuckooD6<TKey, TValue> = class(TObjectDeamortizedDArrayCuckooMap<TKey, TValue, TDelphiSixfoldHashFactory, TDeamortizedCuckooHashingCfg_D6>);

  // for normal programmers to normal use =)
  TDictionary<TKey, TValue> = class(TOpenAddressingLP<TKey, TValue>);
  TObjectDictionary<TKey, TValue> = class(TObjectOpenAddressingLP<TKey, TValue>);

  TFastHashMap<TKey, TValue> = class(TCuckooD2<TKey, TValue>);
  TFastObjectHashMap<TKey, TValue> = class(TObjectCuckooD2<TKey, TValue>);

  THashMap<TKey, TValue> = class(TCuckooD4<TKey, TValue>);
  TObjectHashMap<TKey, TValue> = class(TObjectCuckooD4<TKey, TValue>);

  { TCustomHashSet<T> }

  TCustomSet<T> = class(TEnumerableWithPointers<T>)
  protected
    FOnNotify: TCollectionNotifyEvent<T>;
  public type
    PT = ^T;
  protected type
    TCustomSetEnumerator = class(TEnumerator<T>)
    protected var
      FEnumerator: TEnumerator<T>;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: T; override;
      function GetCurrent: T; virtual; abstract;
    public
      constructor Create(ASet: TCustomSet<T>); virtual; abstract;
      destructor Destroy; override;
    end;
  protected
    function DoGetEnumerator: TEnumerator<T>; override;
    function GetCount: SizeInt; virtual; abstract;
    function GetCapacity: SizeInt; virtual; abstract;
    procedure SetCapacity(AValue: SizeInt); virtual; abstract;
    function GetOnNotify: TCollectionNotifyEvent<T>; virtual; abstract;
    procedure SetOnNotify(AValue: TCollectionNotifyEvent<T>); virtual; abstract;
  public
    constructor Create; virtual; abstract; overload;
    constructor Create(ACollection: TEnumerable<T>); overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    constructor Create(ACollection: TEnumerableWithPointers<T>); overload;
    {$ENDIF}
    function GetEnumerator: TCustomSetEnumerator; reintroduce; virtual; abstract;

    function Add(const AValue: T): Boolean; virtual; abstract;
    function Remove(const AValue: T): Boolean; virtual; abstract;
    function Extract(const AValue: T): T; virtual; abstract;

    procedure Clear; virtual; abstract;
    function Contains(const AValue: T): Boolean; virtual; abstract;
    function AddRange(const AValues: array of T): Boolean; overload;
    function AddRange(const AEnumerable: IEnumerable<T>): Boolean; overload;
    function AddRange(AEnumerable: TEnumerable<T>): Boolean; overload;
    {$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
    function AddRange(AEnumerable: TEnumerableWithPointers<T>): Boolean; overload;
    {$ENDIF}
    procedure UnionWith(AHashSet: TCustomSet<T>);
    procedure IntersectWith(AHashSet: TCustomSet<T>);
    procedure ExceptWith(AHashSet: TCustomSet<T>);
    procedure SymmetricExceptWith(AHashSet: TCustomSet<T>);

    property Count: SizeInt read GetCount;
    property Capacity: SizeInt read GetCapacity write SetCapacity;
    procedure TrimExcess; virtual; abstract;

    property OnNotify: TCollectionNotifyEvent<T> read GetOnNotify write SetOnNotify;
  end;

  { THashSet<T> }

  THashSet<T> = class(TCustomSet<T>)
  private
    procedure InternalDictionaryNotify(ASender: TObject; const AItem: T; AAction: TCollectionNotification);
  protected
    FInternalDictionary: TOpenAddressingLP<T, TEmptyRecord>;
  public type
    THashSetEnumerator = class(TCustomSetEnumerator)
    protected type
      TDictionaryEnumerator = TDictionary<T, TEmptyRecord>.TKeyEnumerator;
      function GetCurrent: T; override;
    public
      constructor Create(ASet: TCustomSet<T>); override;
    end;

    TPointersEnumerator = class(TCustomPointersEnumerator<T, PT>)
    protected
      FEnumerator: TEnumerator<PT>;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: PT; override;
    public
      constructor Create(AHashSet: THashSet<T>);
      destructor Destroy; override;
    end;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
    function GetCount: SizeInt; override;
    function GetCapacity: SizeInt; override;
    procedure SetCapacity(AValue: SizeInt); override;
    function GetOnNotify: TCollectionNotifyEvent<T>; override;
    procedure SetOnNotify(AValue: TCollectionNotifyEvent<T>); override;
  public
    constructor Create; override; overload;
    constructor Create(const AComparer: IEqualityComparer<T>); virtual; overload;
    destructor Destroy; override;
    function GetEnumerator: TCustomSetEnumerator; override;

    function Add(const AValue: T): Boolean; override;
    function Remove(const AValue: T): Boolean; override;
    function Extract(const AValue: T): T; override;

    procedure Clear; override;
    function Contains(const AValue: T): Boolean; override;

    procedure TrimExcess; override;
  end;

  TPair<TKey, TValue, TInfo> = record
  public
    Key: TKey;
    Value: TValue;
    Info: TInfo;
  end;

  TAVLTreeNode<TREE_CONSTRAINTS, TTree> = record
  private type
    TNodePair = TPair<TREE_CONSTRAINTS>;
  public type
    PNode = ^TAVLTreeNode<TREE_CONSTRAINTS, TTree>;
  public
    Parent, Left, Right: PNode;
    Balance: Integer;
    Data: TNodePair;
    function Successor: PNode;
    function Precessor: PNode;
    function TreeDepth: integer;
    procedure ConsistencyCheck(ATree: TObject); // workaround for internal error 2012101001 (no generic forward declarations)
    function GetCount: SizeInt;
    property Key: TKey read Data.Key write Data.Key;
    property Value: TValue read Data.Value write Data.Value;
    property Info: TInfo read Data.Info write Data.Info;
  end;

  TCustomTreeEnumerator<T, PNode, TTree> = class abstract(TEnumerator<T>)
  protected
    FCurrent: PNode;
    FTree: TTree;
    function DoGetCurrent: T; override;
    function GetCurrent: T; virtual; abstract;
  public
    constructor Create(ATree: TObject);
    property Current: T read GetCurrent;
  end;

  TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator,
    T, PT, PNode, TTree> = class abstract(TEnumerableWithPointers<T>)
  private
    FTree: TTree;
    function GetCount: SizeInt; inline;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
    function DoGetEnumerator: TTreeEnumerator; override;
  public
    constructor Create(ATree: TTree);
    function ToArray: TArray<T>; override; final;
    property Count: SizeInt read GetCount;
  end;

  TAVLTreeEnumerator<T, PNode, TTree> = class(TCustomTreeEnumerator<T, PNode, TTree>)
  protected
    FLowToHigh: boolean;
    function DoMoveNext: Boolean; override;
  public
    constructor Create(ATree: TObject; ALowToHigh: boolean = true);
    property LowToHigh: boolean read FLowToHigh;
  end;

  TNodeNotifyEvent<PNode> = procedure(ASender: TObject; ANode: PNode; AAction: TCollectionNotification; ADispose: boolean) of object;

  TCustomAVLTreeMap<TREE_CONSTRAINTS> = class
  private type
    TTree = TCustomAVLTreeMap<TREE_CONSTRAINTS>;
  public type
    TNode = TAVLTreeNode<TREE_CONSTRAINTS, TTree>;
    PNode = ^TNode;
    PPNode = ^PNode;
    TTreePair = TPair<TKey, TValue>;
    PKey = ^TKey;
    PValue = ^TValue;
  private type
    // type exist only for generic constraint in TNodeCollection (non functional - PPNode has no sense)
    TPNodeEnumerator = TAVLTreeEnumerator<PPNode, PNode, TTree>;
  private var
    FDuplicates: TDuplicates;
    FComparer: IComparer<TKey>;
  protected
    FCount: SizeInt;
    FRoot: PNode;
    FKeys: TEnumerable<TKey>;
    FValues: TEnumerable<TValue>;
    FOnNodeNotify: TNodeNotifyEvent<PNode>;
    FOnKeyNotify: TCollectionNotifyEvent<TKey>;
    FOnValueNotify: TCollectionNotifyEvent<TValue>;

    procedure NodeAdded(ANode: PNode); virtual;
    procedure DeletingNode(ANode: PNode; AOrigin: boolean); virtual;

    procedure DoRemove(ANode: PNode; ACollectionNotification: TCollectionNotification; ADispose: boolean);
    procedure DisposeAllNodes(ANode: PNode); overload;

    function Compare(const ALeft, ARight: TKey): Integer; inline;
    function FindPredecessor(ANode: PNode): PNode;
    function FindInsertNode(ANode: PNode; out AInsertNode: PNode): Integer;

    procedure RotateRightRight(ANode: PNode); virtual;
    procedure RotateLeftLeft(ANode: PNode); virtual;
    procedure RotateRightLeft(ANode: PNode); virtual;
    procedure RotateLeftRight(ANode: PNode); virtual;

    procedure KeyNotify(const AKey: TKey; ACollectionNotification: TCollectionNotification); inline;
    procedure ValueNotify(const AValue: TValue; ACollectionNotification: TCollectionNotification); inline;
    procedure NodeNotify(ANode: PNode; ACollectionNotification: TCollectionNotification; ADispose: boolean); inline;
    procedure SetValue(var AValue: TValue; const ANewValue: TValue);
    function GetItem(const AKey: TKey): TValue;
    procedure SetItem(const AKey: TKey; const AValue: TValue);

    property Items[Index: TKey]: TValue read GetItem write SetItem;
    // for reporting
    procedure WriteStr(AStream: TStream; const AText: string);
  public type
    TPairEnumerator = class(TAVLTreeEnumerator<TTreePair, PNode, TTree>)
    protected
      function GetCurrent: TTreePair; override;
    end;

    TNodeEnumerator = class(TAVLTreeEnumerator<PNode, PNode, TTree>)
    protected
      function GetCurrent: PNode; override;
    end;

    TKeyEnumerator = class(TAVLTreeEnumerator<TKey, PNode, TTree>)
    protected
      function GetCurrent: TKey; override;
    end;

    TPKeyEnumerator = class(TAVLTreeEnumerator<PKey, PNode, TTree>)
    protected
      function GetCurrent: PKey; override;
    end;

    TValueEnumerator = class(TAVLTreeEnumerator<TValue, PNode, TTree>)
    protected
      function GetCurrent: TValue; override;
    end;

    TPValueEnumerator = class(TAVLTreeEnumerator<PValue, PNode, TTree>)
    protected
      function GetCurrent: PValue; override;
    end;

    TNodeCollection = class(TTreeEnumerable<TNodeEnumerator, TPNodeEnumerator, PNode, PPNode, PNode, TTree>)
    private
      property Ptr; // PPNode has no sense, so hide enumerator for PPNode
    end;

    TKeyCollection = class(TTreeEnumerable<TKeyEnumerator, TPKeyEnumerator, TKey, PKey, PNode, TTree>);

    TValueCollection = class(TTreeEnumerable<TValueEnumerator, TPValueEnumerator, TValue, PValue, PNode, TTree>);
  private
    FNodes: TNodeCollection;
    function GetNodeCollection: TNodeCollection;
    procedure InternalAdd(ANode, AParent: PNode); overload;
    function InternalAdd(ANode: PNode; ADispisable: boolean): PNode; overload;
    procedure InternalDelete(ANode: PNode);
    function GetKeys: TKeyCollection;
    function GetValues: TValueCollection;
  public
    constructor Create; virtual; overload;
    constructor Create(const AComparer: IComparer<TKey>); virtual; overload;

    function NewNode: PNode;
    function NewNodeArray(ACount: SizeInt): PNode; overload;
    procedure NewNodeArray(out AArray: TArray<PNode>; ACount: SizeInt); overload;
    procedure DisposeNode(ANode: PNode);
    procedure DisposeNodeArray(ANode: PNode; ACount: SizeInt); overload;
    procedure DisposeNodeArray(var AArray: TArray<PNode>); overload;

    destructor Destroy; override;
    function AddNode(ANode: PNode): boolean; overload; inline;
    function Add(const APair: TTreePair): PNode; overload; inline;
    function Add(const AKey: TKey; const AValue: TValue): PNode; overload; inline;
    function Remove(const AKey: TKey; ADisposeNode: boolean = true): boolean;
    function ExtractPair(const AKey: TKey; ADisposeNode: boolean = true): TTreePair; overload;
    function ExtractPair(const ANode: PNode; ADispose: boolean = true): TTreePair; overload;
    function Extract(const AKey: TKey; ADisposeNode: boolean): PNode;
    function ExtractNode(ANode: PNode; ADispose: boolean): PNode;
    procedure Delete(ANode: PNode; ADispose: boolean = true); inline;

    function GetEnumerator: TPairEnumerator;
    property Nodes: TNodeCollection read GetNodeCollection;

    procedure Clear(ADisposeNodes: Boolean = true); virtual;

    function FindLowest: PNode;
    function FindHighest: PNode;

    property Count: SizeInt read FCount;

    property Root: PNode read FRoot;
    function Find(const AKey: TKey): PNode;
    function ContainsKey(const AKey: TKey; out ANode: PNode): boolean; overload; inline;
    function ContainsKey(const AKey: TKey): boolean; overload; inline;

    procedure ConsistencyCheck; virtual;
    procedure WriteTreeNode(AStream: TStream; ANode: PNode);
    procedure WriteReportToStream(AStream: TStream);
    function NodeToReportStr(ANode: PNode): string; virtual;
    function ReportAsString: string;

    property Keys: TKeyCollection read GetKeys;
    property Values: TValueCollection read GetValues;
    property Duplicates: TDuplicates read FDuplicates write FDuplicates;

    property OnNodeNotify: TNodeNotifyEvent<PNode> read FOnNodeNotify write FOnNodeNotify;
    property OnKeyNotify: TCollectionNotifyEvent<TKey> read FOnKeyNotify write FOnKeyNotify;
    property OnValueNotify: TCollectionNotifyEvent<TValue> read FOnValueNotify write FOnValueNotify;
  end;

  TAVLTreeMap<TKey, TValue> = class(TCustomAVLTreeMap<TKey, TValue, TEmptyRecord>)
  public
    property Items; default;
  end;

  TIndexedAVLTreeMap<TKey, TValue> = class(TCustomAVLTreeMap<TKey, TValue, SizeInt>)
  protected
    FLastNode: PNode;
    FLastIndex: SizeInt;

    procedure RotateRightRight(ANode: PNode); override;
    procedure RotateLeftLeft(ANode: PNode); override;
    procedure RotateRightLeft(ANode: PNode); override;
    procedure RotateLeftRight(ANode: PNode); override;

    procedure NodeAdded(ANode: PNode); override;
    procedure DeletingNode(ANode: PNode; AOrigin: boolean); override;
  public
    function GetNodeAtIndex(AIndex: SizeInt): PNode;
    function NodeToIndex(ANode: PNode): SizeInt;

    procedure ConsistencyCheck; override;
    function NodeToReportStr(ANode: PNode): string; override;
  end;

  TAVLTree<T> = class(TAVLTreeMap<T, TEmptyRecord>)
  protected
    property OnKeyNotify;
    property OnValueNotify;
    property Items;
  public type
    TItemEnumerator = TKeyEnumerator;
  public
    function Add(const AValue: T): PNode; reintroduce; inline;
    function AddNode(ANode: PNode): boolean; reintroduce; inline;

    property OnNotify: TCollectionNotifyEvent<T> read FOnKeyNotify write FOnKeyNotify;
  end;

  TIndexedAVLTree<T> = class(TIndexedAVLTreeMap<T, TEmptyRecord>)
  protected
    property OnKeyNotify;
    property OnValueNotify;
  public type
    TItemEnumerator = TKeyEnumerator;
  public
    function Add(const AValue: T): PNode; reintroduce; inline;
    function AddNode(ANode: PNode): boolean; reintroduce; inline;

    property OnNotify: TCollectionNotifyEvent<T> read FOnKeyNotify write FOnKeyNotify;
  end;

  TSortedSet<T> = class(TCustomSet<T>)
  private
    procedure InternalAVLTreeNotify(ASender: TObject; const AItem: T; AAction: TCollectionNotification);
  protected
    FInternalTree: TAVLTree<T>;
  public type
    TSortedSetEnumerator = class(TCustomSetEnumerator)
    protected type
      TTreeEnumerator = TAVLTree<T>.TItemEnumerator;
      function GetCurrent: T; override;
    public
      constructor Create(ASet: TCustomSet<T>); override;
    end;

    TPointersEnumerator = class(TCustomPointersEnumerator<T, PT>)
    protected
      FEnumerator: TEnumerator<PT>;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: PT; override;
    public
      constructor Create(ASortedSet: TSortedSet<T>);
      destructor Destroy; override;
    end;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
    function GetCount: SizeInt; override;
    function GetCapacity: SizeInt; override;
    procedure SetCapacity(AValue: SizeInt); override;
    function GetOnNotify: TCollectionNotifyEvent<T>; override;
    procedure SetOnNotify(AValue: TCollectionNotifyEvent<T>); override;
  public
    constructor Create; override; overload;
    constructor Create(const AComparer: IComparer<T>); virtual; overload;
    destructor Destroy; override;
    function GetEnumerator: TCustomSetEnumerator; override;

    function Add(const AValue: T): Boolean; override;
    function Remove(const AValue: T): Boolean; override;
    function Extract(const AValue: T): T; override;
    procedure Clear; override;
    function Contains(const AValue: T): Boolean; override;

    procedure TrimExcess; override;
  end;

  TSortedHashSet<T> = class(TCustomSet<T>)
  private
    procedure InternalDictionaryNotify(ASender: TObject; const AItem: PT; AAction: TCollectionNotification);
  protected
    FInternalDictionary: TOpenAddressingLP<PT, TEmptyRecord>;
    FInternalTree: TAVLTree<T>;
    function DoGetEnumerator: TEnumerator<T>; override;
    function GetCount: SizeInt; override;
    function GetCapacity: SizeInt; override;
    procedure SetCapacity(AValue: SizeInt); override;
    function GetOnNotify: TCollectionNotifyEvent<T>; override;
    procedure SetOnNotify(AValue: TCollectionNotifyEvent<T>); override;
  protected type
    TSortedHashSetEqualityComparer = class(TInterfacedObject, IEqualityComparer<PT>)
    private
      FComparer: IComparer<T>;
      FEqualityComparer: IEqualityComparer<T>;
      function Equals(const ALeft, ARight: PT): Boolean;
      function GetHashCode(const AValue: PT): Integer;
    public
      constructor Create(const AComparer: IComparer<T>); overload;
      constructor Create(const AEqualityComparer: IEqualityComparer<T>); overload;
      constructor Create(const AComparer: IComparer<T>; const AEqualityComparer: IEqualityComparer<T>); overload;
    end;
  public type
    TSortedHashSetEnumerator = class(TCustomSetEnumerator)
    protected type
      TTreeEnumerator = TAVLTree<T>.TItemEnumerator;
      function GetCurrent: T; override;
    public
      constructor Create(ASet: TCustomSet<T>); override;
    end;

    TPointersEnumerator = class(TCustomPointersEnumerator<T, PT>)
    protected
      FEnumerator: TEnumerator<PT>;
      function DoMoveNext: boolean; override;
      function DoGetCurrent: PT; override;
    public
      constructor Create(ASortedHashSet: TSortedHashSet<T>);
      destructor Destroy; override;
    end;
  protected
    function GetPtrEnumerator: TEnumerator<PT>; override;
  public
    constructor Create; override; overload;
    constructor Create(const AComparer: IEqualityComparer<T>); overload;
    constructor Create(const AComparer: IComparer<T>); overload;
    constructor Create(const AComparer: IComparer<T>; const AEqualityComparer: IEqualityComparer<T>); overload;
    destructor Destroy; override;
    function GetEnumerator: TCustomSetEnumerator; override;

    function Add(const AValue: T): Boolean; override;
    function Remove(const AValue: T): Boolean; override;
    function Extract(const AValue: T): T; override;
    procedure Clear; override;
    function Contains(const AValue: T): Boolean; override;

    procedure TrimExcess; override;
  end;

function InCircularRange(ABottom, AItem, ATop: SizeInt): Boolean;
procedure ErrorArgumentOutOfRange; overload;
procedure ErrorArgumentOutOfRange(aIndex, aMaxIndex: SizeInt; aListObj: TObject); overload;
procedure ErrorArgumentOutOfRange(aIndex, aMaxIndex: SizeInt); overload;

{ Proven-span gate (C-001): sign and origin first, then the count against
  the remainder - Index+Count is never computed, so negative or overflowing
  operands cannot cancel each other out. Index=Total with Count=0 is a
  valid empty slice, matching the measured DCC64 boundary. Declared in the
  interface because generic method bodies are specialized in other units. }
procedure CheckArraySlice(AIndex, ACount, ATotal: SizeInt); inline;

var
  EmptyRecord: TEmptyRecord;

{ bulk refcount bump for a run of managed elements; strings take the
  flattened loop with a hoisted multithread gate.  Declared in the
  interface because generic method bodies are specialized in other
  units and may only reference interface-visible symbols }
procedure fpc_addref_array(data, typeinfo: Pointer; count: SizeInt); external name 'FPC_ADDREF_ARRAY';

type
  { The specializations most code uses, made once here: a unit specializing one of them takes this unit's
    (the compiler looks in the generic's unit first, MoonCompiler doc/GENERIC_SHARING.md "Reuse while compiling")
    instead of generating its methods again. Chosen by counting the platform's sources (2026-12-07). Only the
    specializations matter: the names are not meant to be used. }
  TCommonSpecializations = record
  public type
    TStringList = TList<string>;
    TIntegerList = TList<Integer>;
    TStringStringMap = TDictionary<string, string>;
    TStringBooleanMap = TDictionary<string, Boolean>;
    TStringIntegerMap = TDictionary<string, Integer>;
    TIntegerIntegerMap = TDictionary<Integer, Integer>;
    TIntegerStringMap = TDictionary<Integer, string>;
  end;

implementation

{$REGION 'SortOrdinals'}

type
  { introsort with the element type's own < : median of three, insertion sort under 24, heap sort past the depth
    limit (no quadratic case) }
  TOrdinalSort<E> = record
  type
    PE = ^E;
    class procedure InsertionSort(AFirst: PE; ACount: SizeInt); static;
    class procedure HeapSort(AFirst: PE; ACount: SizeInt); static;
    class procedure Sort(AFirst: PE; ACount: SizeInt; ADepth: Integer); static;
  end;

class procedure TOrdinalSort<E>.InsertionSort(AFirst: PE; ACount: SizeInt);
var
  Index, Back: SizeInt;
  Item: E;
begin
  for Index := 1 to ACount - 1 do
  begin
    Item := AFirst[Index];
    Back := Index - 1;
    while (Back >= 0) and (Item < AFirst[Back]) do
    begin
      AFirst[Back + 1] := AFirst[Back];
      Dec(Back);
    end;
    AFirst[Back + 1] := Item;
  end;
end;

class procedure TOrdinalSort<E>.HeapSort(AFirst: PE; ACount: SizeInt);

  procedure SiftDown(ARoot, AEnd: SizeInt);
  var
    Child: SizeInt;
    Item: E;
  begin
    Item := AFirst[ARoot];
    repeat
      Child := 2 * ARoot + 1;
      if Child >= AEnd then
        Break;
      if (Child + 1 < AEnd) and (AFirst[Child] < AFirst[Child + 1]) then
        Inc(Child);
      if not (Item < AFirst[Child]) then
        Break;
      AFirst[ARoot] := AFirst[Child];
      ARoot := Child;
    until False;
    AFirst[ARoot] := Item;
  end;

var
  Index: SizeInt;
  Item: E;
begin
  for Index := ACount div 2 - 1 downto 0 do
    SiftDown(Index, ACount);
  for Index := ACount - 1 downto 1 do
  begin
    Item := AFirst[0];
    AFirst[0] := AFirst[Index];
    AFirst[Index] := Item;
    SiftDown(0, Index);
  end;
end;

class procedure TOrdinalSort<E>.Sort(AFirst: PE; ACount: SizeInt; ADepth: Integer);
var
  Left, Right: SizeInt;
  Pivot, Item: E;
  Low, Middle, High: E;
begin
  while ACount > 24 do
  begin
    if ADepth = 0 then
    begin
      HeapSort(AFirst, ACount);
      Exit;
    end;
    Dec(ADepth);

    { the median of the first, middle and last }
    Low := AFirst[0];
    Middle := AFirst[ACount div 2];
    High := AFirst[ACount - 1];
    if Middle < Low then
    begin
      Item := Low;
      Low := Middle;
      Middle := Item;
    end;
    if High < Middle then
    begin
      Middle := High;
      if Middle < Low then
        Middle := Low;
    end;
    Pivot := Middle;

    { Hoare's partition }
    Left := 0;
    Right := ACount - 1;
    repeat
      while AFirst[Left] < Pivot do
        Inc(Left);
      while Pivot < AFirst[Right] do
        Dec(Right);
      if Left <= Right then
      begin
        Item := AFirst[Left];
        AFirst[Left] := AFirst[Right];
        AFirst[Right] := Item;
        Inc(Left);
        Dec(Right);
      end;
    until Left > Right;

    { the smaller side by recursion, the larger by the loop: the stack stays logarithmic }
    if Right + 1 < ACount - Left then
    begin
      Sort(AFirst, Right + 1, ADepth);
      AFirst := @AFirst[Left];
      ACount := ACount - Left;
    end
    else
    begin
      Sort(@AFirst[Left], ACount - Left, ADepth);
      ACount := Right + 1;
    end;
  end;
  InsertionSort(AFirst, ACount);
end;

procedure SortOrdinals(AValues: Pointer; ACount: SizeInt; AWidth: Integer; ASigned: Boolean);
var
  Depth: Integer;
begin
  if ACount < 2 then
    Exit;
  Depth := 2 * BsrQWord(QWord(ACount));
  if AWidth = 8 then
    if ASigned then
      TOrdinalSort<Int64>.Sort(AValues, ACount, Depth)
    else
      TOrdinalSort<UInt64>.Sort(AValues, ACount, Depth)
  else
    if ASigned then
      TOrdinalSort<Int32>.Sort(AValues, ACount, Depth)
    else
      TOrdinalSort<UInt32>.Sort(AValues, ACount, Depth);
end;

{$ENDREGION}

procedure ErrorArgumentOutOfRange;

begin
  raise EArgumentOutOfRangeException.Create(SArgumentOutOfRange);
end;

procedure ErrorArgumentOutOfRange(aIndex, aMaxIndex: SizeInt; aListObj: TObject); overload;

begin
  raise EArgumentOutOfRangeException.Create(ListIndexErrorMsg(aIndex,aMaxIndex,aListObj));
end;

procedure ErrorArgumentOutOfRange(aIndex, aMaxIndex: SizeInt); overload;

begin
  raise EArgumentOutOfRangeException.Create(ListIndexErrorMsg(aIndex,aMaxIndex,''));
end;

procedure CheckArraySlice(AIndex, ACount, ATotal: SizeInt);
begin
  if (SizeUInt(AIndex)>SizeUInt(ATotal)) or
     (SizeUInt(ACount)>SizeUInt(ATotal-AIndex)) then
    ErrorArgumentOutOfRange;
end;

function InCircularRange(ABottom, AItem, ATop: SizeInt): Boolean;
begin
  Result :=
       (ABottom < AItem) and (AItem <= ATop )
    or (ATop < ABottom) and (AItem > ABottom)
    or (ATop < ABottom ) and (AItem <= ATop );
end;

{ TCustomArrayHelper<T> }

class function TCustomArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out AFoundIndex: SizeInt; const AComparer: IComparer<T>): Boolean;
begin
  Result := BinarySearch(AValues, AItem, AFoundIndex, AComparer, Low(AValues), Length(AValues));
end;

class function TCustomArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out AFoundIndex: SizeInt): Boolean;
begin
  Result := BinarySearch(AValues, AItem, AFoundIndex, TComparerBugHack.Default, Low(AValues), Length(AValues));
end;

class function TCustomArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out ASearchResult: TBinarySearchResult; const AComparer: IComparer<T>): Boolean;
begin
  Result := BinarySearch(AValues, AItem, ASearchResult, AComparer, Low(AValues), Length(AValues));
end;

class function TCustomArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out ASearchResult: TBinarySearchResult): Boolean;
begin
  Result := BinarySearch(AValues, AItem, ASearchResult, TComparerBugHack.Default, Low(AValues), Length(AValues));
end;

class procedure TCustomArrayHelper<T>.Sort(var AValues: array of T);
begin
  QuickSort(AValues, Low(AValues), High(AValues), TComparerBugHack.Default);
end;

class procedure TCustomArrayHelper<T>.Sort(var AValues: array of T;
  const AComparer: IComparer<T>);
begin
  QuickSort(AValues, Low(AValues), High(AValues), AComparer);
end;

class procedure TCustomArrayHelper<T>.Sort(var AValues: array of T;
  const AComparer: IComparer<T>; AIndex, ACount: SizeInt);
begin
  { validate before the trivial-count exit: a negative count is an error,
    not an empty sort (measured DCC64) }
  CheckArraySlice(AIndex,ACount,Length(AValues));
  if ACount <= 1 then
    Exit;
  { safe after the slice proof: AIndex+ACount <= Length }
  QuickSort(AValues, AIndex, Pred(AIndex + ACount), AComparer);
end;

class procedure TArray.Sort<T>(var AValues: array of T);
begin
  TArrayHelper<T>.Sort(AValues);
end;

class procedure TArray.Sort<T>(var AValues: array of T;
  const AComparer: IComparer<T>);
begin
  TArrayHelper<T>.Sort(AValues, AComparer);
end;

class procedure TArray.Sort<T>(var AValues: array of T;
  const AComparer: IComparer<T>; AIndex, ACount: SizeInt);
begin
  TArrayHelper<T>.Sort(AValues, AComparer, AIndex, ACount);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: SizeInt; const AComparer: IComparer<T>;
  AIndex, ACount: SizeInt): Boolean;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, AFoundIndex,
    AComparer, AIndex, ACount);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: SizeInt;
  const AComparer: IComparer<T>): Boolean;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, AFoundIndex,
    AComparer);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: SizeInt): Boolean;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, AFoundIndex);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: Integer; const AComparer: IComparer<T>;
  AIndex, ACount: Integer): Boolean;
var
  NativeIndex: SizeInt;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, NativeIndex,
    AComparer, AIndex, ACount);
  AFoundIndex := Integer(NativeIndex);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: Integer;
  const AComparer: IComparer<T>): Boolean;
var
  NativeIndex: SizeInt;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, NativeIndex,
    AComparer);
  AFoundIndex := Integer(NativeIndex);
end;

class function TArray.BinarySearch<T>(const AValues: array of T;
  const AItem: T; out AFoundIndex: Integer): Boolean;
var
  NativeIndex: SizeInt;
begin
  Result := TArrayHelper<T>.BinarySearch(AValues, AItem, NativeIndex);
  AFoundIndex := Integer(NativeIndex);
end;

class function TArray.IndexOf<T>(const AValues: array of T; const AItem: T): SizeInt;
begin
  Result := IndexOf<T>(AValues, AItem, TComparer<T>.Default);
end;

class function TArray.IndexOf<T>(const AValues: array of T; const AItem: T;
  const AComparer: IComparer<T>): SizeInt;
var
  I: SizeInt;
begin
  for I := 0 to High(AValues) do
    if AComparer.Compare(AValues[I], AItem) = 0 then
      Exit(I);
  Result := -1;
end;

class function TArray.LastIndexOf<T>(const AValues: array of T; const AItem: T): SizeInt;
begin
  Result := LastIndexOf<T>(AValues, AItem, TComparer<T>.Default);
end;

class function TArray.LastIndexOf<T>(const AValues: array of T; const AItem: T;
  const AComparer: IComparer<T>): SizeInt;
var
  I: SizeInt;
begin
  for I := High(AValues) downto 0 do
    if AComparer.Compare(AValues[I], AItem) = 0 then
      Exit(I);
  Result := -1;
end;

class function TArray.Contains<T>(const AValues: array of T; const AItem: T): Boolean;
begin
  Result := IndexOf<T>(AValues, AItem) >= 0;
end;

class function TArray.Contains<T>(const AValues: array of T; const AItem: T;
  const AComparer: IComparer<T>): Boolean;
begin
  Result := IndexOf<T>(AValues, AItem, AComparer) >= 0;
end;

class procedure TArray.Copy<T>(const ASource: array of T;
  var ADestination: array of T; ASourceIndex, ADestIndex,
  ACount: NativeInt);
begin
  TArrayHelper<T>.Copy(ASource, ADestination, ASourceIndex, ADestIndex,
    ACount);
end;

class procedure TArray.Copy<T>(const ASource: array of T;
  var ADestination: array of T; ACount: NativeInt);
begin
  TArrayHelper<T>.Copy(ASource, ADestination, ACount);
end;

class procedure TCustomList<T>.RelocateOwned(const Source; var Dest; Bytes: SizeInt);
begin
  if System.HasWeakRef(T) then
    System.WeakMoveOwned(Source,Dest,Bytes)
  else
    System.Move(Source,Dest,Bytes);
end;

{ TArrayHelper<T> }

class procedure TArrayHelper<T>.QSort(p: PT; n, reasonable: SizeUint; const cmp: IComparer<T>);
const
  INSERTION_SORT_THRESHOLD = 10;
var
  L, R: SizeInt;
  pivot, temp: T;
begin
  Prefetch(p);

  while (n > INSERTION_SORT_THRESHOLD) and (reasonable > 0) do
  begin
    { If 'reasonable' reaches zero, the algorithm changes to heapsort }
    Dec(reasonable);
    pivot := Median(p, n, cmp)^;

    R := 0;
    L := n - 1;
    repeat
      while cmp.Compare((p + R)^, pivot) < 0 do
        inc(R);
      while cmp.Compare(pivot, (p + L)^) < 0 do
        dec(L);
      if R <= L then
      begin
        temp := (p + R)^; (p + R)^ := (p + L)^; (p + L)^ := temp;
        inc(R);
        dec(L);
      end;
    until R > L;

    { [0 .. L], [R .. n - 1]. Possible edge cases are L = -1 or R = n. Recurse into the smaller half. }
    if n - R <= L then
    begin
      QSort(p + R, n - R, reasonable, cmp);
      n := L + 1;
    end else
    begin
      QSort(p, L + 1, reasonable, cmp);
      p := p + R;
      n := n - R;
    end;
  end;

  { When the partition is small, switch to insertion sort }
  if (n <= INSERTION_SORT_THRESHOLD) then
  begin
    L := 1;
    while L < n do
    begin
      pivot := (P + L)^;
      R := L - 1;
      while (R >= 0) and (cmp.compare((p + R)^, pivot) > 0) do
        begin
          (p + (R + 1))^ := (p + R)^;
          Dec(R);
        end;

      (p + (R + 1))^ := pivot;
      Inc(L);
    end;
  end else
    HeapSort(p, n, cmp);
end;

class function TArrayHelper<T>.Median(p: PT; n: SizeUint; const cmp: IComparer<T>): PT;
var
  a, b, c, temp: PT;
begin
  a := p;
  b := p + n div 2;
  c := p + (n - 1);
  if cmp.Compare(b^, a^) < 0 then begin temp := a; a := b; b := temp; end;
  if cmp.Compare(c^, b^) < 0 then begin temp := b; b := c; c := temp; end;
  if cmp.Compare(b^, a^) < 0 then result := a else result := b;
end;

class procedure TArrayHelper<T>.HeapSort(p: PT; n: SizeUint; const cmp: IComparer<T>);
var
  temp: T;
  i: SizeInt;
begin
  for i := SizeUint(n - 2) div 2 downto 0 do
  begin
    temp := (p + i)^;
    HeapReplacePessimistic(p, n, i, temp, cmp);
  end;

  for i := n - 1 downto 1 do
  begin
    temp := (p + i)^;
    (p + i)^ := p^;
    HeapReplacePessimistic(p, i, 0, temp, cmp);
  end;
end;

{ HeapReplacePessimistic replaces q[id] with 'item' by doing something like

  startId := id;
  q[id] := item;
  id := HeapDownThoroughly(q, nq, id);
  id := HeapUpToId(q, nq, id, startId);

  Where 'HeapDownThoroughly' sinks the element all the way down, without stopping at the correct position, so it must float up afterwards.
  See Python's 'heapq' module for explanation why this is an improvement over simple HeapDown.
  TL;DR: HeapDownThoroughly uses 1 fewer comparison per level, and the item usually ends up close to the bottom, so these savings pay off.

  Moreover, heap invariant assumed for q[id .. nq - 1] rather than whole q[0 .. nq - 1] which matters when heapifying the array from the end. }

class procedure TArrayHelper<T>.HeapReplacePessimistic(q: PT; nq, id: SizeUint; const item: T; const cmp: IComparer<T>);
var
  iChild, iParent, start: SizeUint;
begin
  start := id;
  repeat
    iChild := 2 * id + 1; { childs of q[id] are q[2 * id + 1] ... q[2 * id + 2]. }
    if iChild >= nq then
      break;
    if (iChild + 1 < nq) and (cmp.Compare((q + iChild)^, (q + iChild + 1)^) < 0) then
      iChild := iChild + 1;
    (q + id)^ := (q + iChild)^;
    id := iChild;
  until false;

  while id > start do
  begin
    iParent := SizeUint(id - 1) div 2;
    if cmp.Compare((q + iParent)^, item) >= 0 then
      break;
    (q + id)^ := (q + iParent)^;
    id := iParent;
  end;
  (q + id)^ := item;
end;

class procedure TArrayHelper<T>.QuickSort(var AValues: array of T; ALeft, ARight: SizeInt;
  const AComparer: IComparer<T>);
var
  N: SizeInt;
begin
  N := ARight - ALeft + 1;

  { 32- and 64-bit integers in their own order: without a comparer call per comparison (SortOrdinals). GetTypeKind
    is known while compiling: other types keep only the line below. }
  if (GetTypeKind(T) in [tkInteger, tkInt64, tkQWord]) and ((SizeOf(T) = 4) or (SizeOf(T) = 8)) and
     (Pointer(AComparer) = Pointer(TComparer<T>.Default)) then
  begin
    if N > 1 then
      SortOrdinals(@AValues[ALeft], N, SizeOf(T),
        (GetTypeKind(T) = tkInt64) or ((GetTypeKind(T) = tkInteger) and (GetTypeData(TypeInfo(T))^.OrdType = otSLong)));
    Exit;
  end;

  if N > 1 then
    { Use BSR as a base-2 logarithm }
    QSort(
      PT(AValues) + ALeft,
      N,
      2 * BsrQWord(QWord(N)),
      AComparer
    );
end;

class function TArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out ASearchResult: TBinarySearchResult; const AComparer: IComparer<T>;
  AIndex, ACount: SizeInt): Boolean;
var
  imin, imax, imid: SizeInt;
begin
  CheckArraySlice(AIndex,ACount,Length(AValues));
  { a zero count (including an empty array) searches nothing: no comparer
    call, no pointer formation; the candidate is the insertion point,
    aligned with the Delphi-compatible AFoundIndex overload }
  if ACount = 0 then
  begin
    ASearchResult.CompareResult := 0;
    ASearchResult.FoundIndex := -1;
    ASearchResult.CandidateIndex := AIndex;
    Exit(False);
  end;
  // continually narrow search until just one element remains
  imin := AIndex;
  imax := Pred(AIndex + ACount);

  // http://en.wikipedia.org/wiki/Binary_search_algorithm
  while (imin < imax) do
  begin
        imid := imin + ((imax - imin) shr 1);

        // code must guarantee the interval is reduced at each iteration
        // assert(imid < imax);
        // note: 0 <= imin < imax implies imid will always be less than imax

        ASearchResult.CompareResult := AComparer.Compare(AValues[imid], AItem);
        // reduce the search
        if (ASearchResult.CompareResult < 0) then
          imin := imid + 1
        else
        begin
          imax := imid;
          { Equality is not an exit: Delphi's BinarySearch is a lower-bound
            search and returns the first item from a run of equals. }
        end;
  end;
    // At exit of while:
    //   if A[] is empty, then imax < imin
    //   otherwise imax == imin

    // deferred test for equality

  { ACount>0 guarantees imin<=imax on entry and the loop keeps the
    invariant, so imax=imin holds here by construction }
  ASearchResult.CompareResult := AComparer.Compare(AValues[imin], AItem);
  ASearchResult.CandidateIndex := imin;
  if (ASearchResult.CompareResult = 0) then
  begin
    ASearchResult.FoundIndex := imin;
    Exit(True);
  end else
  begin
    ASearchResult.FoundIndex := -1;
    Exit(False);
  end;
end;


class procedure TArrayHelper<T>.Copy(const aSource: array of T; var aDestination: array of T; aCount: NativeInt);
begin
  Copy(aSource,aDestination,0,0,aCount);
end;

class procedure TArrayHelper<T>.Copy(const aSource: array of T; var aDestination: array of T; aSourceIndex, aDestIndex, aCount: SizeInt);

var
  I : SizeInt;

begin
  { the old NativeUInt(Index)+NativeUInt(Count) form wrapped for a negative
    index with a small count and admitted an out-of-bounds copy }
  CheckArraySlice(aSourceIndex,aCount,Length(aSource));
  CheckArraySlice(aDestIndex,aCount,Length(aDestination));
  if (Length(aSource)>0) and (Length(aDestination)>0) and
     (@aSource[0]=@aDestination[0]) then
    raise EArgumentException.Create(SErrSameArrays);
  if aCount=0 then
    exit;

  if IsManagedType(T) then
    begin
      for I:=0 to aCount-1 do
        aDestination[aDestIndex+i]:=aSource[aSourceIndex+i];
    end
  else
    Move(Pointer(@aSource[aSourceIndex])^, Pointer(@aDestination[aDestIndex])^, SizeOf(T)*aCount);
end;

class procedure TArrayHelper<T>.Reverse(const aSource: Tarray<T>; var aTarget: TArray<T>);

var
  lTmp : Array of T; // in case aSource=aTarget
  i,j, lLen : SizeInt;
begin
  lLen:=Length(aSource);
  SetLength(lTmp,lLen);
  j:=lLen-1;
  For I:=0 to lLen-1 do
    begin
    lTmp[j]:=aSource[i];
    Dec(j);
    end;
  aTarget:=lTmp;
end;


class function TArrayHelper<T>.Contains(const Args: array of T; const aItem: T; const AComparer: IComparer<T>): Boolean;
begin
  Result:=IndexOf(Args,aItem,aComparer)<>-1;
end;

class function TArrayHelper<T>.Concat(const Args: array of TArray<T>): TArray<T>;

var
  TotalLen: SizeInt;
  CurLen,Dest,i: SizeInt;

begin
  Result:=Nil;
  TotalLen:=0;
  for i:=0 to Length(Args)-1 do
    Inc(TotalLen,Length(Args[i]));
  SetLength(Result,TotalLen);
  Dest:=0;
  for i:=0 to Length(Args)-1 do
    begin
    CurLen:=Length(Args[i]);
    if CurLen>0 then
      begin
      Copy(Args[i],Result,0,Dest,CurLen);
      Inc(Dest,CurLen);
      end;
    end;
end;

class function TArrayHelper<T>.IndexOf(const Args: array of T; const aItem: T; const AComparer: IComparer<T>): SizeInt;
begin
  Result:=FirstIndexOf(Args,aItem,aComparer);
end;

class function TArrayHelper<T>.IndexOf(const Args: array of T; const aItem: T): SizeInt;
begin
  Result:=FirstIndexOf(Args,aItem,TComparer<T>.Default);
end;

class function TArrayHelper<T>.FirstIndexOf(const Args: array of T; const aItem: T; const AComparer: IComparer<T>): SizeInt;
var
  Len : SizeInt;
begin
  Result:=0;
  Len:=Length(Args);
  While (Result<Len) and (aComparer.Compare(Args[Result],aItem)<>0) do
    Inc(Result);
  if Result>=Len then
    Result:=-1;
end;

class function TArrayHelper<T>.FirstIndexOf(const Args: array of T; const aItem: T): SizeInt;
begin
  Result:=FirstIndexOf(Args,aItem,TComparer<T>.Default);
end;

class function TArrayHelper<T>.LastIndexOf(const Args: array of T; const aItem: T; const AComparer: IComparer<T>): SizeInt;

begin
  Result:=Length(Args)-1;
  While (Result>=0) and (aComparer.Compare(Args[Result],aItem)<>0) do
    Dec(Result);
end;

class function TArrayHelper<T>.LastIndexOf(const Args: array of T; const aItem: T): SizeInt;
begin
  Result:=LastIndexOf(Args,aItem,TComparer<T>.Default);
end;

class function TArrayHelper<T>.Min(const Args: array of T; const AComparer: IComparer<T>; const aDefault: T): T;
var
  Len : SizeInt;
begin
  Len:=Length(Args)-1;
  if Len>=0 then
    Result:=Args[Len]
  else
    Result:=aDefault;
  Dec(Len);
  While Len>=0 do
    begin
    if aComparer.Compare(Result,Args[Len])>0 then
      Result:=Args[Len];
    Dec(Len);
    end;
end;

class function TArrayHelper<T>.Min(const Args: array of T; const aDefault: T): T;
begin
  Result:=Min(Args,TComparer<T>.default,aDefault);
end;

class function TArrayHelper<T>.Max(const Args: array of T; const AComparer: IComparer<T>; const aDefault: T): T;
var
  Len : SizeInt;
begin
  Len:=Length(Args)-1;
  if Len>=0 then
    Result:=Args[Len]
  else
    Result:=aDefault;
  Dec(Len);
  While Len>=0 do
    begin
    if aComparer.Compare(Result,Args[Len])<0 then
      Result:=Args[Len];
    Dec(Len);
    end;
end;

class function TArrayHelper<T>.Max(const Args: array of T; const aDefault: T): T;
begin
  Result:=Max(Args,TComparer<T>.Default,aDefault);
end;

class function TArrayHelper<T>.BinarySearch(const AValues: array of T; const AItem: T;
  out AFoundIndex: SizeInt; const AComparer: IComparer<T>;
  AIndex, ACount: SizeInt): Boolean;
var
  imin, imax, imid: SizeInt;
  LCompare: SizeInt;
begin
  CheckArraySlice(AIndex,ACount,Length(AValues));
  { a zero count (including an empty array) searches nothing: no comparer
    call, no pointer formation; AFoundIndex is the insertion point - the
    measured DCC64 result (the old early exit returned -1 for an empty
    array and ran the comparer on AValues[AIndex] for a zero count, out
    of bounds when AIndex=Length) }
  if ACount = 0 then
  begin
    AFoundIndex := AIndex;
    Exit(False);
  end;

  // continually narrow search until just one element remains
  imin := AIndex;
  imax := Pred(AIndex + ACount);

  // http://en.wikipedia.org/wiki/Binary_search_algorithm
  while (imin < imax) do
  begin
        imid := imin + ((imax - imin) shr 1);

        // code must guarantee the interval is reduced at each iteration
        // assert(imid < imax);
        // note: 0 <= imin < imax implies imid will always be less than imax

        LCompare := AComparer.Compare(AValues[imid], AItem);
        // reduce the search
        if (LCompare < 0) then
          imin := imid + 1
        else
        begin
          imax := imid;
          { Keep narrowing left after equality, matching Delphi's
            first-equal result rather than returning an arbitrary match. }
        end;
  end;
    // At exit of while:
    //   if A[] is empty, then imax < imin
    //   otherwise imax == imin

    // deferred test for equality

  AFoundIndex := imin;
  LCompare := AComparer.Compare(AValues[imin], AItem);
  Result := (imax = imin) and (LCompare = 0);
  if not Result and (LCompare < 0) then
    Inc(AFoundIndex);
end;

{ TEnumerator<T> }

function TEnumerator<T>.DoMoveNext: boolean;
begin
  Result:=False;
end;

function TEnumerator<T>.MoveNext: boolean;
begin
  Exit(DoMoveNext);
end;

{ TEnumerable<T> }

function TEnumerable<T>.ToArrayImpl(ACount: SizeInt): TArray<T>;
var
  i: SizeInt;
  LEnumerator: TEnumerator<T>;
begin
  Result := nil;
  SetLength(Result, ACount);

  try
    LEnumerator := GetEnumerator;

    i := 0;
    while LEnumerator.MoveNext do
    begin
      Result[i] := LEnumerator.Current;
      Inc(i);
    end;
  finally
    LEnumerator.Free;
  end;
end;

function TEnumerable<T>.GetEnumerator: TEnumerator<T>;
begin
  Exit(DoGetEnumerator);
end;

function TEnumerable<T>.ToArray: TArray<T>;
var
  LEnumerator: TEnumerator<T>;
  LBuffer: TList<T>;
begin
  LBuffer := TList<T>.Create;
  try
    LEnumerator := GetEnumerator;

    while LEnumerator.MoveNext do
      LBuffer.Add(LEnumerator.Current);

    Result := LBuffer.ToArray;
  finally
    LBuffer.Free;
    LEnumerator.Free;
  end;
end;

{ TCustomPointersCollection<T, PT> }

function TCustomPointersCollection<T, PT>.Enumerable: TLocalEnumerable;
begin
  Result := TLocalEnumerable(@Self);
end;

function TCustomPointersCollection<T, PT>.GetEnumerator: TEnumerator<PT>;
begin
  Result := Enumerable.GetPtrEnumerator;
end;

{ TEnumerableWithPointers<T> }

function TEnumerableWithPointers<T>.GetPtr: PPointersCollection;
begin
  Result := PPointersCollection(Self);
end;

{ TCustomList<T> }

class function TCustomList<T>.GrowCapacity(ACapacity: SizeInt): SizeInt;
begin
  if ACapacity=High(SizeInt) then
    OutOfMemoryError;
  if Assigned(GrowCollectionFunc) then
    Exit(GrowCollection(ACapacity,ACapacity+1));
  if ACapacity > 64 then
    Result := ACapacity + ACapacity div 2
  else if ACapacity > 8 then
    Result := ACapacity + 16
  else
    Result := ACapacity + 4;
  if Result < ACapacity then
    OutOfMemoryError;
end;

function TCustomList<T>.PrepareAddingItem: SizeInt;
begin
  Result := FLength;
  if Result > High(FItems) then
  begin
    if Result = High(Result) then
      OutOfMemoryError;
    SetLength(FItems, GrowCapacity(Result));
  end;
  Inc(FLength);
end;

function TCustomList<T>.PrepareAddingRange(ACount: SizeInt): SizeInt;
var
  LRequired: SizeInt;
begin
  if ACount < 0 then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);
  if ACount = 0 then
    Exit(FLength - 1);

  if ACount > High(FLength) - FLength then
    OutOfMemoryError;
  LRequired := FLength + ACount;

  Result := Length(FItems);
  if (Result<LRequired) and Assigned(GrowCollectionFunc) then
    Result:=GrowCollection(Result,LRequired)
  else
    while Result < LRequired do
      Result := GrowCapacity(Result);
  if Result <> Length(FItems) then
    SetLength(FItems, Result);

  Result := FLength;
  FLength := LRequired;
end;

function TCustomList<T>.ToArray: TArray<T>;
begin
  Result := Copy(FItems, 0, FLength);
end;

function TCustomList<T>.GetCount: SizeInt;
begin
  Result := FLength;
end;

procedure TCustomList<T>.Notify(const AValue: T; ACollectionNotification: TCollectionNotification);
begin
  if Assigned(FOnNotify) then
    FOnNotify(Self, AValue, ACollectionNotification);
end;

function TCustomList<T>.DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T;
begin
  if (AIndex < 0) or (AIndex >= FLength) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := FItems[AIndex];
  Dec(FLength);

  { every capacity slot of the backing array stays ALIVE (the dynamic
    array init/finalizes its full capacity): the removed value dies here
    through the user's Finalize (Result took its own copy above), the
    shift MOVES ownership byte-wise, and the vacated tail slot is born
    again - the Delphi hook order (finalize removed, initialize vacated).
    For plain types all of this compiles to the bare Move (dvl-0059) }
  System.Finalize(FItems[AIndex]);
  if AIndex <> FLength then
    RelocateOwned(FItems[AIndex + 1], FItems[AIndex], (FLength - AIndex) * SizeOf(T));
  System.Initialize(FItems[FLength]);

  Notify(Result, ACollectionNotification);
end;

function TCustomList<T>.GetCapacity: SizeInt;
begin
  Result := Length(FItems);
end;

{ TCustomListEnumerator<T> }

function TCustomListEnumerator<T>.DoMoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FList.FLength <> 0) and (FIndex < FList.FLength)
end;

function TCustomListEnumerator<T>.DoGetCurrent: T;
begin
  Result := GetCurrent;
end;

function TCustomListEnumerator<T>.GetCurrent: T;
begin
  Result := FList.FItems[FIndex];
end;

function TCustomListEnumerator<T>.DirectCurrent: T;
begin
  Result := FList.FItems[FIndex];
end;

constructor TCustomListEnumerator<T>.Create(AList: TCustomList<T>);
begin
  inherited Create;
  FIndex := -1;
  FList := AList;
end;

{ TCustomListWithPointers<T>.TPointersEnumerator }

function TCustomListWithPointers<T>.TPointersEnumerator.DoMoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FList.FLength <> 0) and (FIndex < FList.FLength)
end;

function TCustomListWithPointers<T>.TPointersEnumerator.DoGetCurrent: PT;
begin
  Result := @FList.FItems[FIndex];;
end;

constructor TCustomListWithPointers<T>.TPointersEnumerator.Create(AList: TCustomListWithPointers<T>);
begin
  inherited Create;
  FIndex := -1;
  FList := AList;
end;

{ TCustomListWithPointers<T> }

function TCustomListWithPointers<T>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TPointersEnumerator.Create(Self);
end;

{ TList<T> }

function TList<T>.TEnumerator.MoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FList.FLength <> 0) and (FIndex < FList.FLength)
end;

procedure TList<T>.InitializeList;
begin
end;

constructor TList<T>.Create;
begin
  InitializeList;
  FComparer := TComparer<T>.Default;
  FUseDefaultComparer := True;
end;

constructor TList<T>.Create(const AComparer: IComparer<T>);
begin
  InitializeList;
  FComparer := AComparer;
  FUseDefaultComparer := False;
end;

constructor TList<T>.Create(ACollection: TList<T>);
begin
  Create;
  FItems := Copy(ACollection.FItems, 0, ACollection.FLength);
  FLength := Length(FItems);
end;

constructor TList<T>.Create(ACollection: TEnumerable<T>);
begin
  Create;
  InsertRange(0, ACollection);
end;

constructor TList<T>.Create(aValues : Array of T);
begin
  Create;
  AddRange(aValues);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TList<T>.Create(ACollection: TEnumerableWithPointers<T>);
var
  LItem: PT;
begin
  Create;
  for LItem in ACollection.Ptr^ do
    Add(LItem^);
end;
{$ENDIF}

destructor TList<T>.Destroy;
begin
  SetCapacity(0);
  inherited;
end;

procedure TList<T>.SetCapacity(AValue: SizeInt);
begin
  if AValue < Count then
    Count := AValue;

  SetLength(FItems, AValue);
end;

procedure TList<T>.SetCount(AValue: SizeInt);
begin
  if AValue < 0 then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  if AValue > Capacity then
    Capacity := AValue;
  if AValue < Count then
    DeleteRange(AValue, Count - AValue);

  FLength := AValue;
end;

function TList<T>.DirectStorage: Boolean;
begin
  Result := (ClassInfo = TypeInfo(TList<T>)) and not Assigned(FOnNotify);
end;

function TList<T>.GetItem(AIndex: SizeInt): T;
begin
  if SizeUInt(AIndex) >= SizeUInt(FLength) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := PT(PByte(Pointer(FItems)) + SizeUInt(AIndex) * SizeOf(T))^;
end;

procedure TList<T>.SetItem(AIndex: SizeInt; const AValue: T);
var
  Item: PT;
begin
  if SizeUInt(AIndex) >= SizeUInt(FLength) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);
  Item := PT(PByte(Pointer(FItems)) + SizeUInt(AIndex) * SizeOf(T));
  Notify(Item^, cnRemoved);
  Item^ := AValue;
  Notify(AValue, cnAdded);
end;

function TList<T>.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(Self);
end;

function TList<T>.DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>;
begin
  Result := GetEnumerator;
end;

{ Aggregate const parameters can borrow a slot. Scalars passed by value keep
  their original code, including in callers which inline Add. }
{$define ListItemMayAlias := ((SizeOf(T) > SizeOf(Pointer)) or (GetTypeKind(T) in [tkArray,tkRecord,tkObject,tkSString,tkVariant,tkSet,tkFile]))}

procedure TList<T>.OpenGap(AIndex, OldCount, ACount: SizeInt; InitializeGap: Boolean);
var
  I: SizeInt;
begin
  if AIndex = OldCount then Exit;
  { The backing array owns its spare slots too. Release the newly occupied
    tail before shifting ownership; only element-wise assignment needs live
    initialized destinations in the gap. }
  if IsManagedType(T) then
    for I := OldCount to OldCount + ACount - 1 do System.Finalize(FItems[I]);
  RelocateOwned(FItems[AIndex], FItems[AIndex + ACount], (OldCount - AIndex) * SizeOf(T));
  if IsManagedType(T) and InitializeGap then
    for I := AIndex to AIndex + ACount - 1 do System.Initialize(FItems[I]);
end;

procedure TList<T>.InsertFromStorage(AIndex: SizeInt; Value: Pointer; ElementSize: SizeUInt; ACount: SizeInt; SingleItem: Boolean);
var
  Saved: TArrayOfT;
  Source, OldCount, FirstSpare, LastSpare, I: SizeInt;
  Item: PT;
begin
  { Save the index before growth can replace the buffer. This path is only
    entered for a byte inside the allocation, which excludes empty records. }
  Source := (PtrUInt(Value) - PtrUInt(Pointer(FItems))) div ElementSize;
  OldCount := FLength;
  if Source < OldCount then
  begin
    FirstSpare := OldCount;
    LastSpare := Source + ACount;
  end
  else
  begin
    FirstSpare := Source;
    LastSpare := OldCount + ACount;
  end;
  if FirstSpare < LastSpare then SetLength(Saved, LastSpare - FirstSpare);

  if SingleItem then PrepareAddingItem else PrepareAddingRange(ACount);
  { These are the only source slots which will be overwritten. Take ownership
    without invoking a user Assign on a temporary. }
  for I := FirstSpare to LastSpare - 1 do
    SwapOwned(Saved[I - FirstSpare], FItems[I]);
  OpenGap(AIndex, OldCount, ACount, True);
  for I := 0 to ACount - 1 do
  begin
    if (Source >= FirstSpare) and (Source < LastSpare) then Item := @Saved[Source - FirstSpare]
    else if (Source >= AIndex) and (Source < OldCount) then Item := @FItems[Source + ACount]
    else Item := @FItems[Source];
    FItems[AIndex + I] := Item^;
    Notify(Item^, cnAdded);
    Inc(Source);
  end;
end;

{ Keep address-taking outside Add and InternalInsert. Even a constant-false
  generic branch taking @AValue makes the compiler spill an integer argument. }
function TList<T>.TryInsertBorrowed(AIndex: SizeInt; const AValue: T): Boolean;
var
  Source: Pointer;
begin
  Source := @AValue;
  {$push}{$Q-}{$R-}
  Result := ListItemMayAlias and (PtrUInt(Source) - PtrUInt(Pointer(FItems)) < SizeUInt(Length(FItems)) * SizeOf(T));
  {$pop}
  if not Result and IsManagedType(T) and not ListItemMayAlias and (AIndex < FLength) and (FLength <= High(FItems)) then
  begin
    { A by-value interface or string can still borrow the last strong owner
      in a spare slot which the insertion is about to release. }
    Source := @FItems[FLength];
    Result := (PPointer(@AValue)^ <> nil) and (PPointer(@AValue)^ = PPointer(Source)^);
  end;
  if Result then InsertFromStorage(AIndex, Source, SizeOf(T), 1, True);
end;

function TList<T>.Add(const AValue: T): SizeInt;
begin
  Result := FLength;
  { the two virtual calls below (PrepareAddingItem, Notify) cost more than
    the whole append for simple elements; exact TList<T> without a
    subscriber and with spare capacity takes the direct path.  No Exit in
    either branch: an early exit inlined into a caller's exception region
    is compiled as a local unwind call, which would cost more than the
    virtual calls this path removes }
  if (Result <= High(FItems)) and DirectStorage then
  begin
    Inc(FLength);
    FItems[Result] := AValue;
  end
  else if not ListItemMayAlias or not TryInsertBorrowed(Result, AValue) then
  begin
    Result := PrepareAddingItem;
    FItems[Result] := AValue;
    Notify(AValue, cnAdded);
  end;
end;

procedure TList<T>.AddRange(const AValues: array of T);
begin
  InsertRange(Count, AValues);
end;

procedure TList<T>.AddRange(const AEnumerable: IEnumerable<T>);
var
  LValue: T;
begin
  for LValue in AEnumerable do
    Add(LValue);
end;

procedure TList<T>.AddRange(AEnumerable: TEnumerable<T>);
begin
  InsertRange(Count, AEnumerable);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
procedure TList<T>.AddRange(AEnumerable: TEnumerableWithPointers<T>);
var
  LValue: PT;
begin
  for LValue in AEnumerable.Ptr^ do
    Add(LValue^);
end;
{$ENDIF}

procedure TList<T>.InternalInsert(AIndex: SizeInt; const AValue: T);
begin
  if (ListItemMayAlias or IsManagedType(T)) and TryInsertBorrowed(AIndex, AValue) then Exit;
  if (FLength <= High(FItems)) and DirectStorage then
  begin
    Inc(FLength);
    OpenGap(AIndex, FLength - 1, 1, True);
    FItems[AIndex] := AValue;
    { An assignment or a management operator may install a callback. The
      receiver here is exactly TList<T>, so Notify has no other observer. }
    if IsManagedType(T) and Assigned(FOnNotify) then Notify(AValue, cnAdded);
    Exit;
  end;

  OpenGap(AIndex, PrepareAddingItem, 1, True);
  FItems[AIndex] := AValue;
  Notify(AValue, cnAdded);
end;

{$undef ListItemMayAlias}

procedure TList<T>.Insert(AIndex: SizeInt; const AValue: T);
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  InternalInsert(AIndex, AValue);
end;

procedure TList<T>.InsertRange(AIndex: SizeInt; const AValues: array of T);
var
  i: SizeInt;
  LLength, OldCount, Spare: SizeInt;
  LValue: ^T;
  LDirect: Boolean;
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  LLength := Length(AValues);
  if LLength = 0 then
    Exit;
  { Unsigned distance tests membership with one comparison. A lower address
    wraps beyond the allocation; the product fits because FItems exists. }
  {$push}{$Q-}{$R-}
  if PtrUInt(@AValues[0]) - PtrUInt(Pointer(FItems)) < SizeUInt(Length(FItems)) * SizeOf(T) then
  {$pop}
  begin
    InsertFromStorage(AIndex, @AValues[0], SizeOf(T), LLength, False);
    Exit;
  end;

  { a managed RECORD - or a static ARRAY reaching one - may carry
    Copy/Assign management operators, which the byte-wise arm
    (Move + addref) would bypass: the user Assign lives in RTTI as
    mop Copy, and addref only runs mop AddRef, so a live-resource
    copy without the operator is double ownership.  Strings,
    interfaces and dynarrays keep the direct arm: their copy IS the
    addref.  DCC64 itself runs the operators here for both kinds
    (its pointer-sized managed-array crash is its own TListHelper
    misclassification, not a canon we reproduce) (dvl-0059) }
  LDirect := DirectStorage and not (IsManagedType(T) and (GetTypeKind(T) in [tkRecord, tkArray]));

  Spare := Length(FItems) - FLength;
  if LDirect and (LLength <= Spare) then
  begin
    OldCount := FLength;
    Inc(FLength, LLength);
  end
  else
    OldCount := PrepareAddingRange(LLength);
  OpenGap(AIndex, OldCount, LLength, not LDirect);

  { exact TList<T> without a subscriber never needs the virtual Notify
    call, so the elements go in as one block copy; the sources stay alive
    in AValues, so managed references are bumped once for the whole run
    (strings take the flattened loop with a hoisted multithread gate) }
  if LDirect then
  begin
    { Freshly grown slots are already empty. An append can overwrite owners
      in previously reserved slots; bulk Finalize skips trailing nils. }
    if IsManagedType(T) and (AIndex = OldCount) and (Spare > 0) then
    begin
      if Spare > LLength then Spare := LLength;
      System.Finalize(FItems[AIndex], Spare);
    end;
    System.Move(AValues[0], FItems[AIndex], LLength * SizeOf(T));
    if IsManagedType(T) then
      fpc_addref_array(@FItems[AIndex], TypeInfo(T), LLength);
    Exit;
  end;

  LValue := @AValues[0];
  for i := AIndex to Pred(AIndex + LLength) do
  begin
    FItems[i] := LValue^;
    Notify(LValue^, cnAdded);
    Inc(LValue);
  end;
end;

procedure TList<T>.InsertRange(AIndex: SizeInt; const AEnumerable: IEnumerable<T>);
var
  LValue: T;
  i: SizeInt;
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  i := 0;
  for LValue in AEnumerable do
  begin
    InternalInsert(Aindex + i, LValue);
    Inc(i);
  end;
end;

procedure TList<T>.InsertRange(AIndex: SizeInt; const AEnumerable: TEnumerable<T>);
var
  LList: TList<T>;
  LValue: T;
  LValues: TArray<T>;
  i:  SizeInt;
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  if AEnumerable is TList<T> then
  begin
    LList := TList<T>(AEnumerable);
    if LList = Self then
    begin
      LValues := ToArray;
      InsertRange(AIndex, LValues);
    end
    else
      InsertRange(AIndex, Slice(LList.FItems, LList.FLength));
    Exit;
  end;

  i := 0;
  for LValue in AEnumerable do
  begin
    InternalInsert(Aindex + i, LValue);
    Inc(i);
  end;
end;

procedure TList<T>.Pack;
var
  I, LOldLength, LWriteIndex: SizeInt;
begin
  if not IsManagedType(T) and DirectStorage and FUseDefaultComparer then
  begin
    LOldLength := FLength;
    LWriteIndex := 0;
    for I := 0 to LOldLength - 1 do
      if FComparer.Compare(FItems[I], Default(T)) <> 0 then
      begin
        if LWriteIndex <> I then
          FItems[LWriteIndex] := FItems[I];
        Inc(LWriteIndex);
      end;
    if LWriteIndex = LOldLength then
      Exit;
    FillChar(FItems[LWriteIndex],
      (LOldLength - LWriteIndex) * SizeOf(T), 0);
    FLength := LWriteIndex;
    Exit;
  end;

  Pack(
    function(const L, R: T): Boolean
    begin
      Result := FComparer.Compare(L, R) = 0;
    end);
end;

procedure TList<T>.Pack(const IsEmpty: TEmptyFunc);
var
  I: Integer;
begin
  for I := Count - 1 downto 0 do
    if IsEmpty(List[I], Default(T)) then
      DoRemove(I, cnRemoved);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
procedure TList<T>.InsertRange(AIndex: SizeInt; const AEnumerable: TEnumerableWithPointers<T>);
var
  LValue: PT;
  i:  SizeInt;
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  i := 0;
  for LValue in AEnumerable.Ptr^ do
  begin
    InternalInsert(Aindex + i, LValue^);
    Inc(i);
  end;
end;
{$ENDIF}

function TList<T>.Remove(const AValue: T): SizeInt;
begin
  Result := IndexOf(AValue);
  if Result >= 0 then
    DoRemove(Result, cnRemoved);
end;

function TList<T>.RemoveItem(const Value: T; Direction: TDirection): SizeInt;

begin
  if Direction=TDirection.FromBeginning then
    Result:=Remove(Value)
  else
    begin
    Result:=LastIndexOf(Value);
    if Result>=0 then
      DoRemove(Result, cnRemoved);
    end;
end;

{ the slow arm lives outside the inlined Delete on purpose: DoRemove is a
  FUNCTION returning the removed element, and a discarded record result
  needs a caller-frame managed temp - born in the prologue, buried in the
  unwind funclet - so keeping the call inside the inlined body charged
  every caller frame one user Initialize/Finalize pair even when this arm
  never ran (measured; meta-audit of dvl-0059).  Here the temp lives in
  this frame and is paid only when the arm actually runs }
procedure TList<T>.DeleteFallback(AIndex: SizeInt);
begin
  DoRemove(AIndex, cnRemoved);
end;

procedure TList<T>.Delete(AIndex: SizeInt);
begin
  { the virtual DoRemove materializes the removed element only to hand it
    to Notify; exact TList<T> without a subscriber skips that copy: the
    removed value dies through the user's Finalize, the shift moves
    ownership, the vacated tail slot is born again - the Delphi hook
    order, with no extra copy pair (dvl-0059).  Unmanaged elements past
    Count stay dead bytes (Delphi parity).  No Exit: this body is
    inlined, and an early exit inside a caller's exception region
    compiles into a local unwind call }
  if DirectStorage and (AIndex >= 0) and (AIndex < FLength) then
  begin
    System.Finalize(FItems[AIndex]);
    Dec(FLength);
    if AIndex <> FLength then
      RelocateOwned(FItems[AIndex + 1], FItems[AIndex],
        (FLength - AIndex) * SizeOf(T));
    System.Initialize(FItems[FLength]);
  end
  else
    DeleteFallback(AIndex);
end;

procedure TList<T>.DeleteRange(AIndex, ACount: SizeInt);
var
  LDeleted: array of T;
  i: SizeInt;
  LMoveDelta: SizeInt;
begin
  if (ACount < 0) or (AIndex < 0) or (AIndex > Count) or
      (ACount > Count - AIndex) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  if ACount = 0 then
    Exit;

  LMoveDelta := Count - (AIndex + ACount);
  if DirectStorage then
  begin
    { no subscriber - no snapshot needed.  The removed values die through
      the user's Finalize, the shift moves ownership, the vacated tail
      slots are born again; for plain types this is the bare Move
      (dvl-0059).  Unmanaged slots past Count stay dead bytes, as before }
    if IsManagedType(T) then
      for i := AIndex to Pred(AIndex + ACount) do
        System.Finalize(FItems[i]);
    if LMoveDelta <> 0 then
      RelocateOwned(FItems[AIndex + ACount], FItems[AIndex],
        LMoveDelta * SizeOf(T));
    if IsManagedType(T) then
      for i := Count - ACount to Pred(Count) do
        System.Initialize(FItems[i]);
    Dec(FLength, ACount);
    Exit;
  end;

  LDeleted := nil;
  SetLength(LDeleted, ACount);
  { our SetLength births every slot; the byte-wise Move below would bury
    those births alive - release them first, then the Move carries the
    ownership of the removed values into the snapshot (dvl-0059) }
  if IsManagedType(T) then
    for i := 0 to High(LDeleted) do
      System.Finalize(LDeleted[i]);
  RelocateOwned(FItems[AIndex], LDeleted[0], ACount * SizeOf(T));

  if LMoveDelta <> 0 then
    RelocateOwned(FItems[AIndex + ACount], FItems[AIndex], LMoveDelta * SizeOf(T));
  { the vacated tail slots are born again instead of zeroed; unmanaged
    slots past Count stay dead bytes }
  if IsManagedType(T) then
    for i := Count - ACount to Pred(Count) do
      System.Initialize(FItems[i]);

  Dec(FLength, ACount);

  for i := 0 to High(LDeleted) do
    Notify(LDeleted[i], cnRemoved);
end;

function TList<T>.ExtractIndex(const AIndex: SizeInt): T;
begin
  Result := DoRemove(AIndex, cnExtracted);
end;


function TList<T>.ExtractAt(const AIndex: SizeInt): T;
begin
  Result:=ExtractIndex(AIndex);
end;



function TList<T>.Extract(const AValue: T): T;
var
  LIndex: SizeInt;
begin
  LIndex := IndexOf(AValue);
  if LIndex < 0 then
    Exit(Default(T));

  Result := DoRemove(LIndex, cnExtracted);
end;

class procedure TList<T>.SwapUnmanaged(var Left, Right: T);
var
  Temp: T;
begin
  Temp := Left;
  Left := Right;
  Right := Temp;
end;

class procedure TList<T>.SwapManaged(var Left, Right: T);
var
  Temp: array[0..SizeOf(T)] of Byte;
begin
  { Move ownership without invoking Initialize, Finalize or a managed-record
    Assign operator.  The spare byte keeps zero-sized specializations legal;
    no move includes it. }
  RelocateOwned(Left, Temp, SizeOf(T));
  RelocateOwned(Right, Left, SizeOf(T));
  RelocateOwned(Temp, Right, SizeOf(T));
end;

class procedure TList<T>.SwapOwned(var Left, Right: T);
begin
  if IsManagedType(T) then
    SwapManaged(Left, Right)
  else
    SwapUnmanaged(Left, Right);
end;

procedure TList<T>.Exchange(AIndex1, AIndex2: SizeInt);
begin
  { DCC64 runs no checks here and corrupts the heap on an invalid index;
    that is a defect, not a contract - both indices are proven before the
    first FItems access (C-001/R-002) }
  if SizeUInt(AIndex1)>=SizeUInt(Count) then
    ErrorArgumentOutOfRange(AIndex1,Count-1,Self);
  if SizeUInt(AIndex2)>=SizeUInt(Count) then
    ErrorArgumentOutOfRange(AIndex2,Count-1,Self);
  SwapOwned(FItems[AIndex1], FItems[AIndex2]);
end;

procedure TList<T>.Move(AIndex, ANewIndex: SizeInt);
var
  { one extra byte keeps the declaration legal for SizeOf(T) = 0 (empty
    records back the set containers); the moves stay SizeOf(T) exact }
  LTemp: array[0..SizeOf(T)] of Byte;
begin
  { the equal-pair shortcut stays FIRST: DCC64 measures Move(i,i) with an
    invalid i as a no-op, not an error }
  if ANewIndex = AIndex then
    Exit;

  { source before destination - the DCC64 order, measured through the
    reported index of a both-invalid pair; the unchecked source used to
    read and shift through out-of-bounds memory }
  if SizeUInt(AIndex)>=SizeUInt(Count) then
    ErrorArgumentOutOfRange(AIndex,Count-1,Self);
  if SizeUInt(ANewIndex)>=SizeUInt(Count) then
    ErrorArgumentOutOfRange(ANewIndex,Count-1,Self);

  { a reorder is an ownership transfer, not a copy: DCC64 runs no user
    operator and no refcount traffic here - the value travels through a
    raw byte buffer, the shifted slots carry their values along, and
    every slot holds a live value throughout (dvl-0059 meta-audit; the
    old typed temp + Default reset + FillChar ran the operators over
    dead zeroes) }
  RelocateOwned(FItems[AIndex], LTemp, SizeOf(T));
  if AIndex < ANewIndex then
    RelocateOwned(FItems[Succ(AIndex)], FItems[AIndex], (ANewIndex - AIndex) * SizeOf(T))
  else
    RelocateOwned(FItems[ANewIndex], FItems[Succ(ANewIndex)], (AIndex - ANewIndex) * SizeOf(T));
  RelocateOwned(LTemp, FItems[ANewIndex], SizeOf(T));
end;

function TList<T>.First: T;
begin
  Result := Items[0];
end;

function TList<T>.Last: T;
begin
  Result := Items[Pred(Count)];
end;

procedure TList<T>.Clear;
begin
  if DirectStorage then
  begin
    FLength := 0;
    FItems := nil;
    Exit;
  end;

  SetCount(0);
  SetCapacity(0);
end;

procedure TList<T>.TrimExcess;
begin
  SetCapacity(Count);
end;

function TList<T>.Contains(const AValue: T): Boolean;
begin
  Result := IndexOf(AValue) >= 0;
end;

{ The kind of T is a constant of the specialization, the comparer flag is a field.
  The constant goes first: with short boolean evaluation a false constant on the
  left removes the whole arm from the specialization, while behind the field read
  it cannot (the read of Self.FUseDefaultComparer has to stay, and with it the
  arm, a test and a jump in every call of IndexOf for the other kinds). }
function TList<T>.IndexOf(const AValue: T): SizeInt;
var
  i: SizeInt;
  Items: Pointer;
  LCurrentUnicode: PUnicodeString;
  LUnicodeLength: SizeInt;
  LUnicodeValue: PUnicodeString;
begin
  if (GetTypeKind(T) = tkUString) and FUseDefaultComparer then
    begin
      if FLength=0 then
        Exit(-1);
      Items:=@FItems[0];
      LCurrentUnicode:=PUnicodeString(Items);
      LUnicodeValue:=PUnicodeString(@AValue);
      LUnicodeLength:=Length(LUnicodeValue^);
      for i:=0 to FLength-1 do
        if (Pointer(LCurrentUnicode[i])=Pointer(LUnicodeValue^)) or
           ((Length(LCurrentUnicode[i])=LUnicodeLength) and
            ((LUnicodeLength=0) or
             (System.CompareWord(LCurrentUnicode[i][1],LUnicodeValue^[1],
               LUnicodeLength)=0))) then
          Exit(i);
      Exit(-1);
    end;
  if (GetTypeKind(T) in [tkInteger,tkChar,tkEnumeration,tkSet,tkClass,
        tkWChar,tkBool,tkInt64,tkQWord,tkUChar,tkClassRef,tkPointer]) and
      (SizeOf(T) in [1,2,4,8]) and
      FUseDefaultComparer then
    begin
      if FLength=0 then
        Exit(-1);
      Items:=@FItems[0];
      case SizeOf(T) of
        1: Exit(System.IndexByte(Items^,FLength,PByte(@AValue)^));
        2: Exit(System.IndexWord(Items^,FLength,PWord(@AValue)^));
        4: Exit(System.IndexDWord(Items^,FLength,PCardinal(@AValue)^));
        8: Exit(System.IndexQWord(Items^,FLength,PQWord(@AValue)^));
      end;
      Exit(-1);
    end;
  for i := 0 to Count - 1 do
    if FComparer.Compare(AValue, FItems[i]) = 0 then
      Exit(i);
  Result := -1;
end;

function TList<T>.LastIndexOf(const AValue: T): SizeInt;
var
  i: SizeInt;
  Items: Pointer;
  LCurrentUnicode: PUnicodeString;
  LUnicodeLength: SizeInt;
  LUnicodeValue: PUnicodeString;
begin
  if (GetTypeKind(T) = tkUString) and FUseDefaultComparer then
    begin
      if FLength=0 then
        Exit(-1);
      Items:=@FItems[0];
      LCurrentUnicode:=PUnicodeString(Items);
      LUnicodeValue:=PUnicodeString(@AValue);
      LUnicodeLength:=Length(LUnicodeValue^);
      for i:=FLength-1 downto 0 do
        if (Pointer(LCurrentUnicode[i])=Pointer(LUnicodeValue^)) or
           ((Length(LCurrentUnicode[i])=LUnicodeLength) and
            ((LUnicodeLength=0) or
             (System.CompareWord(LCurrentUnicode[i][1],LUnicodeValue^[1],
               LUnicodeLength)=0))) then
          Exit(i);
      Exit(-1);
    end;
  if (GetTypeKind(T) in [tkInteger,tkChar,tkEnumeration,tkSet,tkClass,
        tkWChar,tkBool,tkInt64,tkQWord,tkUChar,tkClassRef,tkPointer]) and
      (SizeOf(T) in [1,2,4,8]) and
      FUseDefaultComparer then
    begin
      if FLength=0 then
        Exit(-1);
      Items:=@FItems[0];
      case SizeOf(T) of
        1:
          for i:=FLength-1 downto 0 do
            if PByte(Items)[i]=PByte(@AValue)^ then
              Exit(i);
        2:
          for i:=FLength-1 downto 0 do
            if PWord(Items)[i]=PWord(@AValue)^ then
              Exit(i);
        4:
          for i:=FLength-1 downto 0 do
            if PCardinal(Items)[i]=PCardinal(@AValue)^ then
              Exit(i);
        8:
          for i:=FLength-1 downto 0 do
            if PQWord(Items)[i]=PQWord(@AValue)^ then
              Exit(i);
      end;
      Exit(-1);
    end;
  for i := Count - 1 downto 0 do
    if FComparer.Compare(AValue, FItems[i]) = 0 then
      Exit(i);
  Result := -1;
end;

procedure TList<T>.Reverse;
var
  a, b: SizeInt;
begin
  a := 0;
  b := Count - 1;
  while a < b do
  begin
    SwapOwned(FItems[a], FItems[b]);
    Inc(a);
    Dec(b);
  end;
end;

procedure TList<T>.Sort;
begin
  TArrayHelperBugHack.Sort(FItems, FComparer, 0, Count);
end;

procedure TList<T>.Sort(const AComparer: IComparer<T>);
begin
  TArrayHelperBugHack.Sort(FItems, AComparer, 0, Count);
end;

function TList<T>.BinarySearch(const AItem: T; out AIndex: SizeInt): Boolean;
begin
  Result := TArrayHelperBugHack.BinarySearch(FItems, AItem, AIndex, FComparer, 0, Count);
end;

function TList<T>.BinarySearch(const AItem: T; out AIndex: SizeInt; const AComparer: IComparer<T>): Boolean;
begin
  Result := TArrayHelperBugHack.BinarySearch(FItems, AItem, AIndex, AComparer, 0, Count);
end;

function TList<T>.BinarySearch(const AItem: T; out AIndex: Integer): Boolean;
var
  NativeIndex: SizeInt;
begin
  Result := BinarySearch(AItem, NativeIndex, FComparer);
  AIndex := Integer(NativeIndex);
end;

function TList<T>.BinarySearch(const AItem: T; out AIndex: Integer;
  const AComparer: IComparer<T>): Boolean;
var
  NativeIndex: SizeInt;
begin
  Result := BinarySearch(AItem, NativeIndex, AComparer);
  AIndex := Integer(NativeIndex);
end;

{ TSortedList<T> }

procedure TSortedList<T>.InitializeList;
begin
  FSortStyle := cssAuto;
end;

function TSortedList<T>.Add(const AValue: T): SizeInt;
var
  LSearchResult: TBinarySearchResult;
begin
  if SortStyle <> cssAuto then
    Exit(inherited Add(AValue));
  if TArrayHelperBugHack.BinarySearch(FItems, AValue, LSearchResult, FComparer, 0, Count) then
  case FDuplicates of
    dupAccept: Result := LSearchResult.FoundIndex;
    dupIgnore: Exit(LSearchResult.FoundIndex);
    dupError: raise EListError.Create(SCollectionDuplicate);
  end
  else
  begin
    { a smaller candidate (CompareResult<0) inserts after itself; otherwise
      insert at CandidateIndex - on a miss CompareResult=0 means a
      zero-count search, whose CandidateIndex is already the insertion
      point (the old -1 empty sentinel is gone) }
    if LSearchResult.CompareResult < 0 then
      Result := LSearchResult.CandidateIndex + 1
    else
      Result := LSearchResult.CandidateIndex;
  end;

  InternalInsert(Result, AValue);
end;

procedure TSortedList<T>.Insert(AIndex: SizeInt; const AValue: T);
begin
  if FSortStyle = cssAuto then
    raise EListError.Create(SSortedListError)
  else
    inherited;
end;

procedure TSortedList<T>.Exchange(AIndex1, AIndex2: SizeInt);
begin
  if FSortStyle = cssAuto then
    raise EListError.Create(SSortedListError)
  else
    inherited;
end;

procedure TSortedList<T>.Move(AIndex, ANewIndex: SizeInt);
begin
  if FSortStyle = cssAuto then
    raise EListError.Create(SSortedListError)
  else
    inherited;
end;

procedure TSortedList<T>.AddRange(const AValues: array of T);
var
  i: T;
begin
  for i in AValues do
    Add(i);
end;

procedure TSortedList<T>.InsertRange(AIndex: SizeInt; const AValues: array of T);
var
  LValue: T;
  i:  SizeInt;
begin
  if (AIndex < 0) or (AIndex > Count) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  i := 0;
  for LValue in AValues do
  begin
    InternalInsert(AIndex + i, LValue);
    Inc(i);
  end;
end;

function TSortedList<T>.GetSorted: boolean;
begin
  Result := FSortStyle in [cssAuto, cssUser];
end;

procedure TSortedList<T>.SetSorted(AValue: boolean);
begin
  if AValue then
    SortStyle := cssAuto
  else
    SortStyle := cssNone;
end;

procedure TSortedList<T>.SetSortStyle(AValue: TCollectionSortStyle);
begin
  if FSortStyle = AValue then
    Exit;
  if AValue = cssAuto then
    Sort;
  FSortStyle := AValue;
end;

function TSortedList<T>.ConsistencyCheck(ARaiseException: boolean = true): boolean;
var
  i: Integer;
  LCompare: SizeInt;
begin
  if Sorted then
  for i := 0 to Count-2 do
  begin
    LCompare := FComparer.Compare(FItems[i], FItems[i+1]);
    if LCompare = 0 then
    begin
      if Duplicates <> dupAccept then
        if ARaiseException then
          raise EListError.Create(SCollectionDuplicate)
        else
          Exit(False)
    end
    else
      if LCompare > 0 then
        if ARaiseException then
          raise EListError.Create(SCollectionInconsistency)
        else
          Exit(False)
  end;
  Result := True;
end;

{ TThreadList<T> }

constructor TThreadList<T>.Create;
begin
  inherited Create;
  FDuplicates:=dupIgnore;
{$ifdef FPC_HAS_FEATURE_THREADING}
  InitCriticalSection(FLock);
{$endif}
  FList := TList<T>.Create;
end;

destructor TThreadList<T>.Destroy;
begin
  LockList;
  try
    FList.Free;
    inherited Destroy;
  finally
    UnlockList;
{$ifdef FPC_HAS_FEATURE_THREADING}
    DoneCriticalSection(FLock);
{$endif}
  end;
end;

procedure TThreadList<T>.Add(const AValue: T);
begin
  LockList;
  try
    if (Duplicates = dupAccept) or (FList.IndexOf(AValue) = -1) then
      FList.Add(AValue)
    else if Duplicates = dupError then
      raise EArgumentException.CreateRes(@SDuplicatesNotAllowed);
  finally
    UnlockList;
  end;
end;

procedure TThreadList<T>.Remove(const AValue: T);
begin
  LockList;
  try
    FList.Remove(AValue);
  finally
    UnlockList;
  end;
end;

procedure TThreadList<T>.Clear;
begin
  LockList;
  try
    FList.Clear;
  finally
    UnlockList;
  end;
end;

function TThreadList<T>.LockList: TList<T>;
begin
  Result:=FList;
{$ifdef FPC_HAS_FEATURE_THREADING}
  System.EnterCriticalSection(FLock);
{$endif}
end;

procedure TThreadList<T>.UnlockList;
begin
{$ifdef FPC_HAS_FEATURE_THREADING}
  System.LeaveCriticalSection(FLock);
{$endif}
end;

{ TQueue<T>.TPointersEnumerator }

{ MoonCompiler bounded producer/consumer queue. No worker threads or polling. }

constructor TThreadedQueue<T>.Create(AQueueDepth: Integer; PushTimeout, PopTimeout: Cardinal);
begin
  inherited Create;
  InitCriticalSection(FGuard);
  If AQueueDepth < 0 then
    raise EArgumentOutOfRangeException.Create('Queue depth must not be negative');
  SetLength(FBuffer, AQueueDepth);
  FPushTimeout := PushTimeout;
  FPopTimeout := PopTimeout;
  FReadable := BasicEventCreate(nil, False, False, '');
  FWritable := BasicEventCreate(nil, False, False, '');
  If (FReadable = nil) or (FWritable = nil) then
    raise EInvalidOperation.Create('Cannot create queue events');
end;

destructor TThreadedQueue<T>.Destroy;
begin
  { Object lifetime belongs to the caller; no thread may still use this instance. }
  If FReadable <> nil then
    BasicEventDestroy(FReadable);
  If FWritable <> nil then
    BasicEventDestroy(FWritable);
  DoneCriticalSection(FGuard);
  inherited Destroy;
end;

function TThreadedQueue<T>.WaitReady(Event: PEventState; var Waiters: NativeInt; Timeout: Cardinal; Started: QWord): TWaitResult;
var
  Elapsed: QWord;
begin
  If Timeout <> High(Cardinal) then begin
    Elapsed := GetTickCount64 - Started;
    If Elapsed >= Timeout then
      Exit(wrTimeout);
    Dec(Timeout, Elapsed);
  end;
  { Called with FGuard held; registration and predicate changes share this lock. }
  Inc(Waiters);
  LeaveCriticalSection(FGuard);
  try
    Result := TWaitResult(BasicEventWaitFor(Timeout, Event));
  finally
    EnterCriticalSection(FGuard);
    Dec(Waiters);
  end;
end;

function TThreadedQueue<T>.PushItem(const AItem: T; out AQueueSize: NativeInt): TWaitResult;
var
  Started: QWord;
  Tail: NativeInt;
begin
  Started := GetTickCount64;
  EnterCriticalSection(FGuard);
  try
    repeat
      AQueueSize := FCount;
      If FClosed then
        Exit(wrSignaled); // Shutdown rejects new items.
      If FCount < Length(FBuffer) then begin
        Tail := FHead + FCount;
        If Tail >= Length(FBuffer) then
          Dec(Tail, Length(FBuffer));
        FBuffer[Tail] := AItem;
        Inc(FCount);
        Inc(FPushed);
        AQueueSize := FCount;
        If FReaders > 0 then
          BasicEventSetEvent(FReadable);
        Exit(wrSignaled);
      end;
      Result := WaitReady(FWritable, FWriters, FPushTimeout, Started);
    until Result <> wrSignaled;
  finally
    { Coalesced readiness also passes on when assignment or waiting fails. }
    If (FWriters > 0) and (FClosed or (FCount < Length(FBuffer))) then
      BasicEventSetEvent(FWritable);
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.PopItem(out AQueueSize: NativeInt; var AItem: T): TWaitResult;
var
  Started: QWord;
begin
  AItem := Default(T);
  Started := GetTickCount64;
  EnterCriticalSection(FGuard);
  try
    repeat
      AQueueSize := FCount;
      If FCount > 0 then begin
        AItem := FBuffer[FHead];
        FBuffer[FHead] := Default(T);
        Inc(FHead);
        If FHead = Length(FBuffer) then
          FHead := 0;
        Dec(FCount);
        Inc(FPopped);
        AQueueSize := FCount;
        If FWriters > 0 then
          BasicEventSetEvent(FWritable);
        Exit(wrSignaled);
      end;
      If FClosed then
        Exit(wrSignaled);
      Result := WaitReady(FReadable, FReaders, FPopTimeout, Started);
    until Result <> wrSignaled;
  finally
    { Do not strand another reader if assignment consumed the wakeup and raised. }
    If (FReaders > 0) and (FClosed or (FCount > 0)) then
      BasicEventSetEvent(FReadable);
    LeaveCriticalSection(FGuard);
  end;
end;

procedure TThreadedQueue<T>.Grow(ADelta: NativeInt);
var
  Expanded: array of T;
  I, Source: NativeInt;
begin
  If ADelta = 0 then
    Exit;
  EnterCriticalSection(FGuard);
  try
    If ((ADelta > 0) and (ADelta > High(NativeInt) - Length(FBuffer))) or
      (ADelta < FCount - Length(FBuffer)) then
      raise EArgumentOutOfRangeException.Create('Queue capacity overflow');
    SetLength(Expanded, Length(FBuffer) + ADelta);
    Source := FHead;
    for I := 0 to FCount - 1 do begin
      Expanded[I] := FBuffer[Source];
      Inc(Source);
      If Source = Length(FBuffer) then
        Source := 0;
    end;
    FBuffer := Expanded;
    FHead := 0;
    If (FWriters > 0) and (FClosed or (FCount < Length(FBuffer))) then
      BasicEventSetEvent(FWritable);
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

procedure TThreadedQueue<T>.DoShutDown;
begin
  EnterCriticalSection(FGuard);
  try
    FClosed := True;
    If FReaders > 0 then
      BasicEventSetEvent(FReadable);
    If FWriters > 0 then
      BasicEventSetEvent(FWritable);
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.GetQueueSize: NativeInt;
begin
  EnterCriticalSection(FGuard);
  try
    Result := FCount;
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.GetShutDown: Boolean;
begin
  EnterCriticalSection(FGuard);
  try
    Result := FClosed;
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.GetTotalItemsPushed: UInt64;
begin
  EnterCriticalSection(FGuard);
  try
    Result := FPushed;
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.GetTotalItemsPopped: UInt64;
begin
  EnterCriticalSection(FGuard);
  try
    Result := FPopped;
  finally
    LeaveCriticalSection(FGuard);
  end;
end;

function TThreadedQueue<T>.PushItem(const AItem: T): TWaitResult;
var
  Count: NativeInt;
begin
  Result := PushItem(AItem, Count);
end;

function TThreadedQueue<T>.PopItem(var AItem: T): TWaitResult;
var
  Count: NativeInt;
begin
  Result := PopItem(Count, AItem);
end;

function TThreadedQueue<T>.PopItem: T;
var
  Count: NativeInt;
begin
  Result := Default(T);
  PopItem(Count, Result);
end;

function TThreadedQueue<T>.PopItem(out AQueueSize: NativeInt): T;
begin
  Result := Default(T);
  PopItem(AQueueSize, Result);
end;

function TThreadedQueue<T>.PushItem(const AItem: T; out AQueueSize: Integer): TWaitResult;
var
  Count: NativeInt;
begin
  Result := PushItem(AItem, Count);
  AQueueSize := Count;
end;

function TThreadedQueue<T>.PopItem(out AQueueSize: Integer; var AItem: T): TWaitResult;
var
  Count: NativeInt;
begin
  Result := PopItem(Count, AItem);
  AQueueSize := Count;
end;

function TThreadedQueue<T>.PopItem(out AQueueSize: Integer): T;
begin
  Result := Default(T);
  PopItem(AQueueSize, Result);
end;

function TQueue<T>.TPointersEnumerator.DoMoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FQueue.FLength <> 0) and (FIndex < FQueue.FLength)
end;

function TQueue<T>.TPointersEnumerator.DoGetCurrent: PT;
begin
  Result := @FQueue.FItems[FIndex];
end;

constructor TQueue<T>.TPointersEnumerator.Create(AQueue: TQueue<T>);
begin
  inherited Create;
  FIndex := Pred(AQueue.FLow);
  FQueue := AQueue;
end;

{ TQueue<T>.TEnumerator }

constructor TQueue<T>.TEnumerator.Create(AQueue: TQueue<T>);
begin
  inherited Create(AQueue);

  FIndex := Pred(AQueue.FLow);
end;

function TQueue<T>.TEnumerator.MoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FList.FLength <> 0) and (FIndex < FList.FLength)
end;

{ TQueue<T> }

function TQueue<T>.PrepareAddingItem: SizeInt;
begin
  repeat
    result := FLength;
    if result <= High(FItems) then
    begin
      FLength := result + 1;
      exit;
    end;

    if SizeUint(FLow) >= 4 + SizeUint(result) div 4 then
      // If the empty space at the beginning is comparable to queue size, convert
      //
      // .......QQQQQQQQQ
      //        ↑FLow    ↑FLength=length(FItems)
      //
      // to
      //
      // QQQQQQQQQ.......
      // ↑FLow=0
      //
      // and retry the shortcut above.
      MoveToFront
    else
      exit(inherited);
  until false;
end;

function TQueue<T>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TPointersenumerator.Create(Self);
end;

function TQueue<T>.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(Self);
end;

function TQueue<T>.DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>;
begin
  Result := GetEnumerator;
end;

function TQueue<T>.DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T;
begin
  if Count = 0 then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := FItems[AIndex];
  FItems[AIndex] := Default(T);
  Inc(FLow);
  if FLow = FLength then
  begin
    FLow := 0;
    FLength := 0;
  end;
  Notify(Result, ACollectionNotification);
end;

procedure TQueue<T>.MoveToFront;
var
  i: SizeInt;
begin
  if FLength > FLow then
  begin
    { Dequeued prefix slots are still alive (DoRemove assigns Default(T)).
      They are about to be overwritten by the active suffix, so bury those
      idle values first.  The overlapping remainder is an ownership move;
      the duplicated tail is re-born below. }
    if IsManagedType(T) and (FLow > 0) then
      for i := 0 to Pred(FLow) do
        System.Finalize(FItems[i]);
    RelocateOwned(FItems[FLow], FItems[0], (FLength - FLow) * SizeOf(T));
    { the shift moved the tail slots' ownership to the front; every
      capacity slot stays alive, so the vacated tail is born again
      instead of zeroed - zero slots would hand the user's Finalize
      dead zeroes when the array dies (dvl-0059 model, PENDING 10) }
    if IsManagedType(T) then
      for i := FLength - FLow to Pred(FLength) do
        System.Initialize(FItems[i]);
  end;

  FLength := FLength - FLow;
  FLow := 0;
end;

procedure TQueue<T>.SetCapacity(AValue: SizeInt);
begin
  if AValue < Count then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  if AValue = FLength then
    Exit;

  MoveToFront;
  SetLength(FItems, AValue);
end;

function TQueue<T>.GetCount: SizeInt;
begin
  Result := FLength - FLow;
end;

function TQueue<T>.ToArray: TArray<T>;
begin
  Result:=Copy(FItems,FLow,Count);
end;

constructor TQueue<T>.Create(ACollection: TEnumerable<T>);
var
  LItem: T;
begin
  for LItem in ACollection do
    Enqueue(LItem);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TQueue<T>.Create(ACollection: TEnumerableWithPointers<T>);
var
  LItem: PT;
begin
  for LItem in ACollection.Ptr^ do
    Enqueue(LItem^);
end;
{$ENDIF}

destructor TQueue<T>.Destroy;
begin
  Clear;
  Inherited;
end;

procedure TQueue<T>.Enqueue(const AValue: T);
var
  LIndex: SizeInt;
begin
  LIndex := PrepareAddingItem;
  FItems[LIndex] := AValue;
  Notify(AValue, cnAdded);
end;

function TQueue<T>.Dequeue: T;
begin
  Result := DoRemove(FLow, cnRemoved);
end;

function TQueue<T>.Extract: T;
begin
  Result := DoRemove(FLow, cnExtracted);
end;

function TQueue<T>.Peek: T;
begin
  if (Count = 0) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := FItems[FLow];
end;

procedure TQueue<T>.Clear;
begin
  while Count <> 0 do
    Dequeue;
  FLow := 0;
  FLength := 0;
end;

procedure TQueue<T>.TrimExcess;
begin
  SetCapacity(Count);
end;

{ TStack<T> }

function TStack<T>.TEnumerator.MoveNext: boolean;
begin
  Inc(FIndex);
  Result := (FList.FLength <> 0) and (FIndex < FList.FLength)
end;

function TStack<T>.GetEnumerator: TEnumerator;
begin
  Result := TEnumerator.Create(Self);
end;

function TStack<T>.DoGetEnumerator: {System.Generics.Collections.}TEnumerator<T>;
begin
  Result := GetEnumerator;
end;

constructor TStack<T>.Create(ACollection: TEnumerable<T>);
var
  LItem: T;
begin
  for LItem in ACollection do
    Push(LItem);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TStack<T>.Create(ACollection: TEnumerableWithPointers<T>);
var
  LItem: PT;
begin
  for LItem in ACollection.Ptr^ do
    Push(LItem^);
end;
{$ENDIF}

function TStack<T>.DoRemove(AIndex: SizeInt; ACollectionNotification: TCollectionNotification): T;
begin
  if (AIndex < 0) or (Count = 0) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := FItems[AIndex];
  FItems[AIndex] := Default(T);
  Dec(FLength);
  Notify(Result, ACollectionNotification);
end;

destructor TStack<T>.Destroy;
begin
  Clear;
  Inherited;
end;

procedure TStack<T>.Clear;
begin
  while Count <> 0 do
    Pop;
end;

procedure TStack<T>.SetCapacity(AValue: SizeInt);
begin
  if AValue < Count then
    AValue := Count;

  SetLength(FItems, AValue);
end;

procedure TStack<T>.Push(const AValue: T);
var
  LIndex: SizeInt;
begin
  LIndex := PrepareAddingItem;
  FItems[LIndex] := AValue;
  Notify(AValue, cnAdded);
end;

function TStack<T>.Pop: T;
begin
  Result := DoRemove(FLength - 1, cnRemoved);
end;

function TStack<T>.Peek: T;
begin
  if (Count = 0) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Result := FItems[FLength - 1];
end;

function TStack<T>.Extract: T;
begin
  Result := DoRemove(FLength - 1, cnExtracted);
end;

procedure TStack<T>.TrimExcess;
begin
  SetCapacity(Count);
end;

{ TObjectList<T> }

procedure TObjectList<T>.Notify(const AValue: T; ACollectionNotification: TCollectionNotification);
begin
  inherited Notify(AValue, ACollectionNotification);

  if FObjectsOwner and (ACollectionNotification = cnRemoved) then
    TObject(AValue).Free;
end;

constructor TObjectList<T>.Create(AOwnsObjects: Boolean);
begin
  inherited Create;

  FObjectsOwner := AOwnsObjects;
end;

constructor TObjectList<T>.Create(const AComparer: IComparer<T>; AOwnsObjects: Boolean);
begin
  inherited Create(AComparer);

  FObjectsOwner := AOwnsObjects;
end;

constructor TObjectList<T>.Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TObjectList<T>.Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;
{$ENDIF}

{ TObjectQueue<T> }

procedure TObjectQueue<T>.Notify(const AValue: T; ACollectionNotification: TCollectionNotification);
begin
  inherited Notify(AValue, ACollectionNotification);
  if FObjectsOwner and (ACollectionNotification = cnRemoved) then
    TObject(AValue).Free;
end;

constructor TObjectQueue<T>.Create(AOwnsObjects: Boolean);
begin
  inherited Create;

  FObjectsOwner := AOwnsObjects;
end;

constructor TObjectQueue<T>.Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TObjectQueue<T>.Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;
{$ENDIF}

procedure TObjectQueue<T>.Dequeue;
begin
  inherited Dequeue;
end;

{ TObjectStack<T> }

procedure TObjectStack<T>.Notify(const AValue: T; ACollectionNotification: TCollectionNotification);
begin
  inherited Notify(AValue, ACollectionNotification);
  if FObjectsOwner and (ACollectionNotification = cnRemoved) then
    TObject(AValue).Free;
end;

constructor TObjectStack<T>.Create(AOwnsObjects: Boolean);
begin
  inherited Create;

  FObjectsOwner := AOwnsObjects;
end;

constructor TObjectStack<T>.Create(ACollection: TEnumerable<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TObjectStack<T>.Create(ACollection: TEnumerableWithPointers<T>; AOwnsObjects: Boolean);
begin
  inherited Create(ACollection);

  FObjectsOwner := AOwnsObjects;
end;
{$ENDIF}

function TObjectStack<T>.Pop: T;
begin
  Result := inherited Pop;
end;


{
    This file is part of the Free Pascal/NewPascal run time library.
    Copyright (c) 2014 by Maciej Izak (hnb)
    member of the NewPascal development team (http://newpascal.org)

    Copyright(c) 2004-2018 DaThoX

    It contains the generics collections library

    See the file COPYING.FPC, included in this distribution,
    for details about the copyright.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

    Acknowledgment

    Thanks to Sphere 10 Software (http://sphere10.com) for sponsoring
    many new types and major refactoring of entire library

    Thanks to mORMot (http://synopse.info) project for the best implementations
    of hashing functions like crc32c and xxHash32 :)

 **********************************************************************}

{ TPair<TKey,TValue> }

class function TPair<TKey, TValue>.Create(AKey: TKey;
  AValue: TValue): TPair<TKey, TValue>;
begin
  Result.Key := AKey;
  Result.Value := AValue;
end;

{ TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS> }

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.PairNotify(const APair: TDictionaryPair;
  ACollectionNotification: TCollectionNotification);
begin
  if FNotify then
  begin
    KeyNotify(APair.Key, ACollectionNotification);
    ValueNotify(APair.Value, ACollectionNotification);
  end;
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.UpdateNotify;
begin
  FNotify := FNotifyOverride or Assigned(FOnKeyNotify) or Assigned(FOnValueNotify);
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.SetOnKeyNotify(const AValue: TCollectionNotifyEvent<TKey>);
begin
  FOnKeyNotify := AValue;
  UpdateNotify;
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.SetOnValueNotify(const AValue: TCollectionNotifyEvent<TValue>);
begin
  FOnValueNotify := AValue;
  UpdateNotify;
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.KeyNotify(const AKey: TKey;
  ACollectionNotification: TCollectionNotification);
begin
  if Assigned(FOnKeyNotify) then
    FOnKeyNotify(Self, AKey, ACollectionNotification);
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.SetValue(var AValue: TValue; const ANewValue: TValue);
var
  LOldValue: TValue;
begin
  if not FNotify then
  begin
    AValue := ANewValue;
    Exit;
  end;
  LOldValue := AValue;
  AValue := ANewValue;

  ValueNotify(LOldValue, cnRemoved);
  ValueNotify(ANewValue, cnAdded);
end;

function TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.GetIsEmpty: Boolean;
begin
  Result:=FItemsLength=0;
end;

procedure TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.ValueNotify(const AValue: TValue;
  ACollectionNotification: TCollectionNotification);
begin
  if Assigned(FOnValueNotify) then
    FOnValueNotify(Self, AValue, ACollectionNotification);
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create;
begin
  Create(0);
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACapacity: SizeInt); overload;
begin
  Create(ACapacity, TEqualityComparer<TKey>.Default(THashFactory));
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
var
  LKeyProc: TKeyNotifyProc;
  LValueProc: TValueNotifyProc;
  LBase: TMethod;
begin
  { a nil comparer means the default one, as in Delphi }
  if AComparer = nil then
    FEqualityComparer := TEqualityComparer<TKey>.Default(THashFactory)
  else
    FEqualityComparer := AComparer;
  { a descendant that overrides KeyNotify or ValueNotify (TObjectDictionary,
    user classes) must keep receiving them whether a handler is assigned or
    not: compare the instance's virtual slots with this class's methods }
  LKeyProc := KeyNotify;
  LBase.Code := @TNotifyBase.KeyNotify;
  FNotifyOverride := TMethod(LKeyProc).Code <> LBase.Code;
  LValueProc := ValueNotify;
  LBase.Code := @TNotifyBase.ValueNotify;
  FNotifyOverride := FNotifyOverride or (TMethod(LValueProc).Code <> LBase.Code);
  UpdateNotify;
  SetCapacity(ACapacity);
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(const AComparer: IEqualityComparer<TKey>);
begin
  Create(0, AComparer);
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>);
begin
  Create(ACollection, TEqualityComparer<TKey>.Default(THashFactory));
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>);
begin
  Create(ACollection, TEqualityComparer<TKey>.Default(THashFactory));
end;
{$ENDIF}

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>); overload;
var
  LItem: TDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection do
    AddOrSetPair(LItem);
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ASource: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
var
  LItems: TArray<TDictionaryPair>;
begin
  LItems := nil;
  if Assigned(ASource) then
    LItems := ASource.ToArray;
  Create(LItems, TEqualityComparer<TKey>.Default(THashFactory));
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(const AItems: array of TDictionaryPair);
begin
  Create(AItems, TEqualityComparer<TKey>.Default(THashFactory));
end;

constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(const AItems: array of TDictionaryPair;
  const AComparer: IEqualityComparer<TKey>);
var
  LItem: TDictionaryPair;
begin
  Create(Length(AItems), AComparer);
  for LItem in AItems do
    AddOrSetPair(LItem);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>); overload;
var
  LItem: PDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection.Ptr^ do
    AddOrSetPair(LItem^);
end;
{$ENDIF}

destructor TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.Destroy;
begin
  Clear;
  FKeys.Free;
  FValues.Free;
  inherited;
end;

function TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.ToArray(ACount: SizeInt): TArray<TDictionaryPair>;
var
  i: SizeInt;
  LEnumerator: TEnumerator<TDictionaryPair>;
begin
  Result := nil;
  SetLength(Result, ACount);
  LEnumerator := DoGetEnumerator;

  i := 0;
  while LEnumerator.MoveNext do
  begin
    Result[i] := LEnumerator.Current;
    Inc(i);
  end;
  LEnumerator.Free;
end;

function TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>.ToArray: TArray<TDictionaryPair>;
begin
  Result := ToArray(Count);
end;

{ TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS> }

constructor TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>.Create(
  ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
begin
  inherited Create;
  FIndex := -1;
  FDictionary := ADictionary;
end;

function TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>.DoGetCurrent: T;
begin
  Result := GetCurrent;
end;

function TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>.GetCurrent: T;

begin
  Result:=Default(T);
end;

{ TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS> }

function TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TDictionaryPointersEnumerator.Create(FDictionary);
end;

constructor TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.Create(
  ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
begin
  FDictionary := ADictionary;
end;

function TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.
  DoGetEnumerator: TDictionaryEnumerator;
begin
  Result := TDictionaryEnumerator(TDictionaryEnumerator.NewInstance);
  TCustomDictionaryEnumerator<T, CUSTOM_DICTIONARY_CONSTRAINTS>(Result).Create(FDictionary);
end;

function TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.
  GetEnumerator: TDictionaryEnumerator;
begin
  Result := DoGetEnumerator;
end;

function TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.GetCount: SizeInt;
begin
  Result := TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>(FDictionary).Count;
end;

function TDictionaryEnumerable<TDictionaryEnumerator, TDictionaryPointersEnumerator, T, CUSTOM_DICTIONARY_CONSTRAINTS>.ToArray: TArray<T>;
begin
  Result := ToArrayImpl(FDictionary.Count);
end;

{ TOpenAddressingEnumerator<T, DICTIONARY_CONSTRAINTS> }

function TOpenAddressingEnumerator<T, OPEN_ADDRESSING_CONSTRAINTS>.DirectMoveNext: Boolean;
var
  LLength: SizeInt;
begin
  Inc(FIndex);

  LLength := Length(TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems);

  if FIndex >= LLength then
    Exit(False);

  // maybe related to bug #24098
  // compiler error for (TDictionary<DICTIONARY_CONSTRAINTS>(FDictionary).FItems[FIndex].Hash and UInt32.GetSignMask) = 0
  while ((TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Hash) and UInt32.GetSignMask) = 0 do
  begin
    Inc(FIndex);
    if FIndex = LLength then
      Exit(False);
  end;

  Result := True;
end;

{ TOpenAddressingPointersEnumerator<TItem, PDictionaryPair> }

function TOpenAddressingPointersEnumerator<TItem, PDictionaryPair>.DoMoveNext: boolean;
var
  LLength: SizeInt;
begin
  Inc(FIndex);

  LLength := Length(FItems^);

  if FIndex >= LLength then
    Exit(False);

  // maybe related to bug #24098
  // compiler error for (TDictionary<DICTIONARY_CONSTRAINTS>(FDictionary).FItems[FIndex].Hash and UInt32.GetSignMask) = 0
  while (FItems^[FIndex].Hash and UInt32.GetSignMask) = 0 do
  begin
    Inc(FIndex);
    if FIndex = LLength then
      Exit(False);
  end;

  Result := True;
end;

function TOpenAddressingPointersEnumerator<TItem, PDictionaryPair>.DoGetCurrent: PDictionaryPair;
begin
  Result := GetCurrent;
end;

function TOpenAddressingPointersEnumerator<TItem, PDictionaryPair>.GetCurrent: PDictionaryPair;
begin
  Result := @FItems^[FIndex].Pair;
end;

constructor TOpenAddressingPointersEnumerator<TItem, PDictionaryPair>.Create(var AItems);
begin
  FIndex := -1;
  FItems := @AItems;
end;

{ TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair> }

function TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair>.Items: PArray;
begin
  Result := PArray(@((@Self)^));
end;

function TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair>.GetCount: SizeInt;
begin
  Result := PSizeInt(PByte(@((@Self)^))-SizeOf(SizeInt))^;
end;

function TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair>.GetEnumerator: TPointersEnumerator;
begin
  Result := TPointersEnumerator(TPointersEnumerator.NewInstance);
  TPointersEnumerator(Result).Create(Items^);
end;

function TOpenAddressingPointersCollection<TPointersEnumerator, TItem, PDictionaryPair>.ToArray: TArray<PDictionaryPair>;
{begin
  Result := ToArrayImpl(FList.Count);
end;}
var
  i: SizeInt;
  LEnumerator: TPointersEnumerator;
begin
  Result := nil;
  SetLength(Result, GetCount);

  try
    LEnumerator := GetEnumerator;

    i := 0;
    while LEnumerator.MoveNext do
    begin
      Result[i] := LEnumerator.Current;
      Inc(i);
    end;
  finally
    LEnumerator.Free;
  end;
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS> }

constructor TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
begin
  { the inherited constructor reserves ACapacity through SetCapacity, and
    the threshold of that table is a function of the load factor: set the
    factor first.  With it still zero the threshold came out as zero and
    the first Add took the table for a never-allocated one, replacing the
    reservation with eight slots. }
  FMaxLoadFactor := TProbeSequence.DEFAULT_LOAD_FACTOR;
  inherited Create(ACapacity, AComparer);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetKeys: TKeyCollection;
begin
  if not Assigned(FKeys) then
    FKeys := TKeyCollection.Create(Self);
  Result := TKeyCollection(FKeys);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetValues: TValueCollection;
begin
  if not Assigned(FValues) then
    FValues := TValueCollection.Create(Self);
  Result := TValueCollection(FValues);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AKey: TKey): SizeInt;
var
  LHash: UInt32;
begin
  Result := FindBucketIndex(FItems, AKey, LHash);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AKey: TKey;
  out AHash: UInt32): SizeInt;
begin
  Result := FindBucketIndex(FItems, AKey, AHash);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexForHash(const AItems: TArray<TItem>;
  const AKey: TKey; var AHash: UInt32): SizeInt;
begin
  Result := FindBucketIndex(AItems, AKey, AHash);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetKeyFromBucket(
  ABucketIndex: SizeInt): TKey;
begin
  Result := FItems[ABucketIndex].Pair.Key;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetValueFromBucket(
  ABucketIndex: SizeInt): TValue;
begin
  Result := FItems[ABucketIndex].Pair.Value;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetMutableValueFromBucket(
  ABucketIndex: SizeInt): PValue;
begin
  Result := @FItems[ABucketIndex].Pair.Value;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.PrepareAddingItem: boolean;
begin
  Result := False;
  if RealItemsLength > FItemsThreshold then
  begin
    Rehash(Length(FItems) shl 1);
    Result := True;
  end
  else if FItemsThreshold = 0 then
  begin
    SetLength(FItems, 8);
    UpdateItemsThreshold(8);
    Result := True;
  end
  else
  if FItemsLength = $40000001 then // High(TIndex) ... Error: Type mismatch
    OutOfMemoryError;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.InternalDoAdd(const AKey: TKey;
  const AValue: TValue; AHash: UInt32; var ABucketIndex: SizeInt);
begin
  if ABucketIndex >= 0 then
    raise EListError.CreateRes(@SDuplicatesNotAllowed);

  ABucketIndex := not ABucketIndex;
  AddItem(FItems[ABucketIndex], AKey, AValue, AHash);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.UpdateItemsThreshold(ASize: SizeInt);
begin
  if ASize = $40000000 then
    FItemsThreshold := $40000001
  else begin
    FItemsThreshold := Pred(Round(ASize * FMaxLoadFactor));
    if FItemsThreshold < 0 then
      FItemsThreshold := 0;
  end;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.AddItem(var AItem: TItem; const AKey: TKey;
  const AValue: TValue; const AHash: UInt32);
begin
  AItem.Hash := AHash;
  AItem.Pair.Key := AKey;
  AItem.Pair.Value := AValue;

  // ! very important. FItemsLength must be increased after above code (because const has meaning)
  Inc(FItemsLength);

  PairNotify(AItem.Pair, cnAdded);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetPointers: PPointersCollection;
begin
  Result := PPointersCollection(@FItems);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Add(const AKey: TKey; const AValue: TValue);
begin
  DoAdd(AKey, AValue);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Add(const APair: TPair<TKey, TValue>);
begin
  DoAdd(APair.Key, APair.Value);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.DoAdd(const AKey: TKey; const AValue: TValue;
  AHash: UInt32; ABucketIndex: SizeInt): SizeInt;
begin
  if not PrepareAddingItem then
    Result := ABucketIndex
  else
    Result := FindBucketIndexForHash(FItems, AKey, AHash);
  InternalDoAdd(AKey, AValue, AHash, Result);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.DoAdd(const AKey: TKey; const AValue: TValue;
  AHash: UInt32): SizeInt;
begin
  PrepareAddingItem;

  Result := FindBucketIndexForHash(FItems, AKey, AHash);
  InternalDoAdd(AKey, AValue, AHash, Result);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.DoAdd(const AKey: TKey; const AValue: TValue): SizeInt;
var
  LHash: UInt32;
begin
  PrepareAddingItem;

  Result := FindBucketIndex(FItems, AKey, LHash);
  InternalDoAdd(AKey, AValue, LHash, Result);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.DoRemove(AIndex: SizeInt;
  ACollectionNotification: TCollectionNotification): TValue;
var
  LItem: PItem;
  LPair: TPair<TKey, TValue>;
begin
  LItem := @FItems[AIndex];
  LItem.Hash := 0;
  Result := LItem.Pair.Value;
  LPair := LItem.Pair;
  LItem.Pair := Default(TPair<TKey, TValue>);
  Dec(FItemsLength);
  PairNotify(LPair, ACollectionNotification);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Remove(const AKey: TKey);
var
  LIndex: SizeInt;
begin
  LIndex := FindBucketIndex(AKey);
  if LIndex < 0 then
    Exit;

  DoRemove(LIndex, cnRemoved);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.ExtractPair(const AKey: TKey): TPair<TKey, TValue>;
var
  LIndex: SizeInt;
begin
  LIndex := FindBucketIndex(AKey);
  Result.Key := AKey;
  if LIndex < 0 then
    Result.Value := Default(TValue)
  else
    Result.Value := DoRemove(LIndex, cnExtracted);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Clear;
var
  LItem: PItem;
  i: SizeInt;
  LOldItems: array of TItem;
begin
  FItemsLength := 0;
  FItemsThreshold := 0;
  if not FNotify then
  begin
    FItems := nil;
    Exit;
  end;

  // ClearTombstones;
  LOldItems := FItems;
  FItems := nil;

  for i := 0 to High(LOldItems) do
  begin
    LItem := @LOldItems[i];
    if (LItem.Hash and UInt32.GetSignMask = 0) then
      Continue;

    PairNotify(LItem.Pair, cnRemoved);
  end;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.RealItemsLength: SizeInt;
begin
  Result := FItemsLength;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Rehash(ASizePow2: SizeInt; AForce: Boolean): Boolean;
var
  LNewItems: TArray<TItem>;
  LIndex: SizeInt;
  i: SizeInt;
  LItem, LNewItem: PItem;
begin
  if (ASizePow2 = Length(FItems)) and not AForce then
    Exit(False);
  if ASizePow2 < 0 then
    OutOfMemoryError;

  LNewItems := nil;
  SetLength(LNewItems, ASizePow2);
  UpdateItemsThreshold(ASizePow2);

  for i := 0 to High(FItems) do
  begin
    LItem := @FItems[i];

    if (LItem.Hash and UInt32.GetSignMask) <> 0 then
    begin
      LIndex := FindBucketIndexForHash(LNewItems, LItem.Pair.Key, LItem.Hash);
      LIndex := not LIndex;

      LNewItem := @LNewItems[LIndex];
      LNewItem.Hash := LItem.Hash;
      LNewItem.Pair := LItem.Pair;
    end;
  end;

  FItems := LNewItems;
  Result := True;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.DoGetEnumerator: TEnumerator<TDictionaryPair>;
begin
  Result := GetEnumerator;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.SetCapacity(ACapacity: SizeInt);
var
  LSize: SizeInt;
  LFactor: Single;
begin
  if ACapacity < FItemsLength then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  { Capacity is a number of items the table holds without growing (Delphi's
    contract: Create(N) followed by N adds never rehashes); the slot count
    is the power of two whose threshold covers it.  Capacity reads back as
    the slot count, as in Delphi. }
  if ACapacity = 0 then
    Resize(0)
  else
  begin
    LFactor := FMaxLoadFactor;
    if LFactor <= 0 then    { not set yet: a descendant constructing out of order }
      LFactor := TProbeSequence.DEFAULT_LOAD_FACTOR;
    LSize := 8;
    while (Round(LSize * LFactor) < ACapacity) and (LSize < $40000000) do
      LSize := LSize shl 1;
    Rehash(LSize);
  end;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.SetMaxLoadFactor(AValue: single);
var
  LItemsLength: SizeInt;
begin
  if (AValue > TProbeSequence.MAX_LOAD_FACTOR) or (AValue <= 0) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  FMaxLoadFactor := AValue;

  repeat
    LItemsLength := Length(FItems);
    UpdateItemsThreshold(LItemsLength);
    if RealItemsLength > FItemsThreshold then
      Rehash(LItemsLength shl 1);
  until RealItemsLength <= FItemsThreshold;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetLoadFactor: single;
begin
  Result := FItemsLength / Length(FItems);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetCapacity: SizeInt;
begin
  Result := Length(FItems);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.Resize(ANewSize: SizeInt);
var
  LNewSize: SizeInt;
begin
  if ANewSize < 0 then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  LNewSize := 0;
  if ANewSize > 0 then
  begin
    LNewSize := 8;
    while LNewSize < ANewSize do
      LNewSize := LNewSize shl 1;
  end;

  Rehash(LNewSize);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetEnumerator: TPairEnumerator;
begin
  Result := TPairEnumerator.Create(Self);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetItem(const AKey: TKey): TValue;
var
  LIndex: SizeInt;
  D : Rtti.TValue;
  K : TKey;

begin
  LIndex := FindBucketIndex(AKey);
  if LIndex < 0 then
    begin
      K:=aKey;
Rtti.TValue.Make(@K,TypeInfo(TKey),D);
      raise EListError.CreateFmt(SDictionaryKeyNNNDoesNotExist,[D.ToString]);
    end;
  Result := FItems[LIndex].Pair.Value;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TrimExcess;
begin
  SetCapacity(FItemsLength);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.SetItem(const AKey: TKey; const AValue: TValue);
var
  LIndex: SizeInt;
begin
  LIndex := FindBucketIndex(AKey);
  if LIndex < 0 then
    raise EListError.CreateRes(@SItemNotFound);

  SetValue(FItems[LIndex].Pair.Value, AValue);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetOrAddMutableValue(const AKey: TKey): PValue;
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    LIndex := DoAdd(AKey, Default(TValue), LHash, LIndex);
  Result := @FItems[LIndex].Pair.Value;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetMutableValue(const AKey: TKey): PValue;
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    Result := Nil
  else
    Result := @FItems[LIndex].Pair.Value;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TryGetMutableValue(const AKey: TKey; out APValue: PValue): Boolean;
var
  LPValue: PValue;
begin
  LPValue := GetMutableValue(AKey);
  APValue := LPValue;
  Result := LPValue <> Nil;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TryGetValue(const AKey: TKey; var AValue: TValue): Boolean;
var
  LIndex: SizeInt;
begin
  LIndex := FindBucketIndex(AKey);
  Result := LIndex >= 0;

  if Result then
    AValue := FItems[LIndex].Pair.Value
  else
    AValue := Default(TValue);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TryAdd(const AKey: TKey; const AValue: TValue): Boolean;
var
  LHash: UInt32;
  i: SizeInt;
begin
  i := FindBucketIndex(FItems, AKey, LHash);
  Result := i < 0;
  if Result then
    DoAdd(AKey, AValue, LHash, i);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.AddOrSetPair(const APair: TDictionaryPair);
begin
  AddOrSetValue(APair.Key, APair.Value);
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.AddOrSetValue(const AKey: TKey; const AValue: TValue);
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  LIndex := FindBucketIndex(FItems, AKey, LHash);

  if LIndex < 0 then
    DoAdd(AKey, AValue, LHash, LIndex)
  else
    SetValue(FItems[LIndex].Pair.Value, AValue);
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.ContainsKey(const AKey: TKey): Boolean;
var
  LIndex: SizeInt;
begin
  LIndex := FindBucketIndex(AKey);
  Result := LIndex >= 0;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.ContainsValue(const AValue: TValue): Boolean;
begin
  Result := ContainsValue(AValue, TEqualityComparer<TValue>.Default(THashFactory));
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.ContainsOrdinalValue(const AValue: TValue;
  const AEqualityComparer: IEqualityComparer<TValue>): Integer;
var
  i: SizeInt;
  LItem: PItem;
  LEquals: TOnEqualityComparison<TValue>;
  LCode: Pointer;
  LValue32: Cardinal;
  LValue64: QWord;
begin
  if AEqualityComparer = nil then Exit(-1);
  LEquals := AEqualityComparer.Equals;
  LCode := TMethod(LEquals).Code;
  if SizeOf(TValue) = 4 then
  begin
    if (LCode <> Pointer(@TEquals.Int32)) and (LCode <> Pointer(@TEquals.UInt32)) then Exit(-1);
    LValue32 := PCardinal(@AValue)^;
    if FItemsLength < (Length(FItems) shr 1) then
    begin
      for i := 0 to High(FItems) do
      begin
        LItem := @FItems[i];
        if (LItem.Hash and UInt32.GetSignMask) <> 0 then
          if LValue32 = PCardinal(@LItem.Pair.Value)^ then Exit(1);
      end;
      Exit(0);
    end;
    for i := 0 to High(FItems) do
    begin
      LItem := @FItems[i];
      if (Ord(LValue32 = PCardinal(@LItem.Pair.Value)^) and (LItem.Hash shr 31)) <> 0 then Exit(1);
    end;
  end
  else
  begin
    if (LCode <> Pointer(@TEquals.Int64)) and (LCode <> Pointer(@TEquals.UInt64)) then Exit(-1);
    LValue64 := PQWord(@AValue)^;
    if FItemsLength < (Length(FItems) shr 1) then
    begin
      for i := 0 to High(FItems) do
      begin
        LItem := @FItems[i];
        if (LItem.Hash and UInt32.GetSignMask) <> 0 then
          if LValue64 = PQWord(@LItem.Pair.Value)^ then Exit(1);
      end;
      Exit(0);
    end;
    for i := 0 to High(FItems) do
    begin
      LItem := @FItems[i];
      if (Ord(LValue64 = PQWord(@LItem.Pair.Value)^) and (LItem.Hash shr 31)) <> 0 then Exit(1);
    end;
  end;
  Result := 0;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.ContainsValue(const AValue: TValue;
  const AEqualityComparer: IEqualityComparer<TValue>): Boolean;
var
  i: SizeInt;
  LOrdinalResult: Integer;
  LItem: PItem;
begin
  if Length(FItems) = 0 then
    Exit(False);

  if (GetTypeKind(TValue) in [tkInteger,tkInt64,tkQWord]) and
     (SizeOf(TValue) in [4,8]) then
  begin
    LOrdinalResult := ContainsOrdinalValue(AValue,AEqualityComparer);
    if LOrdinalResult >= 0 then Exit(LOrdinalResult <> 0);
  end;

  for i := 0 to High(FItems) do
  begin
    LItem := @FItems[i];
    if (LItem.Hash and UInt32.GetSignMask) = 0 then
      Continue;

    if AEqualityComparer.Equals(AValue, LItem.Pair.Value) then
      Exit(True);
  end;
  Result := False;
end;

procedure TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.GetMemoryLayout(
  const AOnGetMemoryLayoutKeyPosition: TOnGetMemoryLayoutKeyPosition);
var
  i: SizeInt;
begin
  for i := 0 to High(FItems) do
    if (FItems[i].Hash and UInt32.GetSignMask) <> 0 then
      AOnGetMemoryLayoutKeyPosition(Self, i);
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPairEnumerator }

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPairEnumerator.GetCurrent: TPair<TKey, TValue>;
begin
  Result := DirectCurrent;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPairEnumerator.DirectCurrent: TPair<TKey, TValue>;
begin
  Result := TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Pair;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPairEnumerator.MoveNext: Boolean;
begin
  Result := DirectMoveNext;
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TValueEnumerator }

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TValueEnumerator.GetCurrent: TValue;
begin
  Result := DirectCurrent;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TValueEnumerator.DirectCurrent: TValue;
begin
  Result := TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Pair.Value;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TValueEnumerator.MoveNext: Boolean;
begin
  Result := DirectMoveNext;
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPValueEnumerator }

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPValueEnumerator.GetCurrent: PValue;
begin
  Result := @(TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Pair.Value);
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TKeyEnumerator }

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TKeyEnumerator.GetCurrent: TKey;
begin
  Result := DirectCurrent;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TKeyEnumerator.DirectCurrent: TKey;
begin
  Result := TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Pair.Key;
end;

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TKeyEnumerator.MoveNext: Boolean;
begin
  Result := DirectMoveNext;
end;

{ TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPKeyEnumerator }

function TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.TPKeyEnumerator.GetCurrent: PKey;
begin
  Result := @(TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>(FDictionary).FItems[FIndex].Pair.Key);
end;

{ TOpenAddressingLP<DICTIONARY_CONSTRAINTS> }

class function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.InitUtf8Slice: Pointer;
var
  LCodePage: TSystemCodePage;
begin
  Result := nil;
  if (GetTypeKind(TKey) = tkAString) and (TClass(THashFactory) = TDefaultHashFactory) then
  begin
    LCodePage := GetTypeData(TypeInfo(TKey))^.CodePage;
    if (LCodePage = CP_UTF8) or (LCodePage = CP_NONE) then
    begin
      Result := Pointer(TEqualityComparer<TKey>.Default);
      InterlockedCompareExchangePointer(FUtf8SliceDefault, Result, nil);
    end;
  end;
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.TryGetValueUtf8Converted(
  AKey: PAnsiChar; AByteLength: SizeInt; var AValue: TValue): Boolean;
var
  LUtf8: UTF8String;
  LKey: TKey;
  LCodePage: TSystemCodePage;
  LIndex: SizeInt;
begin
  SetString(LUtf8, AKey, AByteLength);
  case GetTypeKind(TKey) of
    tkAString:
      begin
        PRawByteString(@LKey)^ := LUtf8;
        LCodePage := GetTypeData(TypeInfo(TKey))^.CodePage;
        { CP_ACP/CP_NONE are dynamically encoded byte strings. A UTF-8 query
          retains its encoding; only a fixed target code page is transcoded. }
        if (LCodePage <> CP_NONE) and (LCodePage <> CP_ACP) then
          SetCodePage(PRawByteString(@LKey)^, LCodePage, True);
      end;
    tkUString: PUnicodeString(@LKey)^ := UTF8Decode(LUtf8);
    tkWString: PWideString(@LKey)^ := UTF8Decode(LUtf8);
  else
    raise EArgumentException.Create('TryGetValueUtf8 requires AnsiString, UnicodeString or WideString keys');
  end;
  LIndex := FindConvertedUtf8Key(LKey);
  Result := LIndex >= 0;
  if Result then
    AValue := FItems[LIndex].Pair.Value
  else
    AValue := Default(TValue);
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.FindConvertedUtf8Key(const AKey: TKey): SizeInt;
var
  LHash: UInt32;
begin
  { A comparer may resize the dictionary while hashing. Acquire the current
    table after that callback. The flat descendant uses its own hash policy. }
  LHash := UInt32(FEqualityComparer.GetHashCode(AKey)) or UInt32.GetSignMask;
  Result := FindBucketIndexForHash(FItems, AKey, LHash);
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.TryGetValueUtf8(
  AKey: PAnsiChar; AByteLength: SizeInt; var AValue: TValue): Boolean;
var
  LHash: UInt32;
  LIndex, LProbe, LMask: SizeInt;
  LDefault: Pointer;
  LItem: PItem;
  LCodePage: TSystemCodePage;
begin
  if (AByteLength < 0) or ((AKey = nil) and (AByteLength <> 0)) then
    raise EArgumentException.Create('Invalid UTF-8 key slice');
  if GetTypeKind(TKey) = tkAString then
  begin
    LDefault := FUtf8SliceDefault;
    if LDefault = nil then
      LDefault := InitUtf8Slice;
    if (LDefault <> nil) and (Pointer(FEqualityComparer) = LDefault) then
    begin
      LHash := THashFactory.GetHashCode(AKey, AByteLength, 0) or UInt32.GetSignMask;
      LMask := Length(FItems) - 1;
      if LMask >= 0 then
      begin
        LProbe := 0;
        LIndex := LHash and LMask;
        repeat
          LItem := @FItems[LIndex];
          if (LItem.Hash and UInt32.GetSignMask) = 0 then
            Break;
          if LItem.Hash = LHash then
          begin
            { RawByteString may hold another code page. Preserve the ordinary
              comparer contract instead of replacing conversion with memcmp. }
            LCodePage := StringCodePage(PRawByteString(@LItem.Pair.Key)^);
            if (AByteLength <> 0) and (LCodePage <> CP_UTF8) and (LCodePage <> CP_NONE) then
              Exit(TryGetValueUtf8Converted(AKey, AByteLength, AValue));
            if (Length(PRawByteString(@LItem.Pair.Key)^) = AByteLength) and
              ((AByteLength = 0) or CompareMem(Pointer(PRawByteString(@LItem.Pair.Key)^), AKey, AByteLength)) then
            begin
              AValue := LItem.Pair.Value;
              Exit(True);
            end;
          end;
          Inc(LProbe);
          LIndex := TProbeSequence.Probe(LProbe, LHash) and LMask;
        until False;
      end;
      AValue := Default(TValue);
      Exit(False);
    end;
  end;
  Result := TryGetValueUtf8Converted(AKey, AByteLength, AValue);
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.Rehash(
  ASizePow2: SizeInt; AForce: Boolean): Boolean;
var
  LNewItems: TArray<TItem>;
  LIndex, LLengthMask, LProbe, I: SizeInt;
  LItem: PItem;
begin
  if (ASizePow2 = Length(FItems)) and not AForce then
    Exit(False);
  if ASizePow2 < 0 then
    OutOfMemoryError;

  LNewItems := nil;
  SetLength(LNewItems, ASizePow2);
  UpdateItemsThreshold(ASizePow2);
  LLengthMask := ASizePow2 - 1;

  for I := 0 to High(FItems) do
  begin
    LItem := @FItems[I];
    if (LItem.Hash and UInt32.GetSignMask) = 0 then
      Continue;

    LProbe := 0;
    repeat
      LIndex := TProbeSequence.Probe(LProbe, LItem.Hash) and LLengthMask;
      Inc(LProbe);
    until (LNewItems[LIndex].Hash and UInt32.GetSignMask) = 0;
    { Relocation of plain managed references transfers their existing owner.
      Custom management and custom probes keep the assignment path: either can
      execute user code, and a throwing probe must not leave half a moved table. }
    if (IsManagedType(TKey) or IsManagedType(TValue)) and
      (not IsManagedType(TKey) or (GetTypeKind(TKey) in [tkAString, tkWString, tkUString, tkInterface, tkDynArray])) and
      (not IsManagedType(TValue) or (GetTypeKind(TValue) in [tkAString, tkWString, tkUString, tkInterface, tkDynArray])) and
      (TClass(TProbeSequence) = TLinearProbing) then
    begin
      System.Move(LItem^, LNewItems[LIndex], SizeOf(TItem));
      FillChar(LItem^, SizeOf(TItem), 0);
    end
    else
      LNewItems[LIndex] := LItem^;
  end;

  FItems := LNewItems;
  Result := True;
end;

function TOpenAddressingEnumerator<T, OPEN_ADDRESSING_CONSTRAINTS>.DoMoveNext: Boolean;
begin
  Result := DirectMoveNext;
end;

procedure TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.NotifyIndexChange(AFrom, ATo: SizeInt);
begin
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.DoRemove(AIndex: SizeInt;
  ACollectionNotification: TCollectionNotification): TValue;
var
  LItem: PItem;
  LKey: TKey;
  LLengthMask: SizeInt;
  i, LIndex, LGapIndex: SizeInt;
  LHash, LBucket: UInt32;
begin
  LItem := @FItems[AIndex];
  Result := LItem.Pair.Value;
  LKey := LItem.Pair.Key;

  // try fill gap
  LHash := LItem.Hash;
  LItem.Hash := 0; // prevents an infinite searching loop
  LLengthMask := Length(FItems) - 1;
  i := Succ(AIndex - (LHash and LLengthMask));
  LGapIndex := AIndex;
  repeat
    LIndex := TProbeSequence.Probe(i, LHash) and LLengthMask;
    LItem := @FItems[LIndex];

    // Empty position
    if (LItem.Hash and UInt32.GetSignMask) = 0 then
      Break; // breaking bad!

    LBucket := LItem.Hash and LLengthMask;
    if not InCircularRange(LGapIndex, LBucket, LIndex) then
    begin
      NotifyIndexChange(LIndex, LGapIndex);
      FItems[LGapIndex] := LItem^;
      LItem.Hash := 0; // new gap
      LGapIndex := LIndex;
    end;
    Inc(i);
  until false;

  LItem := @FItems[LGapIndex];
  LItem.Hash := 0;
  LItem.Pair := Default(TPair<TKey, TValue>);
  Dec(FItemsLength);

  if FNotify then
  begin
    KeyNotify(LKey, ACollectionNotification);
    ValueNotify(Result, ACollectionNotification);
  end;
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
begin
  AHash := UInt32(FEqualityComparer.GetHashCode(AKey));
  AHash := AHash or UInt32.GetSignMask;
  Result := FindBucketIndexForHash(AItems, AKey, AHash);
end;

function TOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexForHash(
  const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt;
var
  LLengthMask: SizeInt;
  i, m: SizeInt;
begin
  m := Length(AItems);

  if m = 0 then
    Exit(-1);

  LLengthMask := m - 1;
  Result := AHash and LLengthMask;

  i := 0;
  repeat
    with AItems[Result] do
    begin
      // Empty position
      if (Hash and UInt32.GetSignMask) = 0 then
        Exit(not Result); // insert!

      // Same position?
      if Hash = AHash then
        if FEqualityComparer.Equals(AKey, Pair.Key) then
          Exit;
    end;

    Inc(i);

    Result := TProbeSequence.Probe(i, AHash) and LLengthMask;

  until false;
end;

{ TOpenAddressingLinearLP: flat path }

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FindConvertedUtf8Key(const AKey: TKey): SizeInt;
begin
  if FFlat then
    Result := FindKey(AKey)
  else
    Result := inherited FindConvertedUtf8Key(AKey);
end;

class function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FlatKind: Boolean;
begin
  { key kinds whose default comparer is plain equality of the value
    (strings: of the content), so FlatEquals can stand in for it.  An
    enumeration without RTTI (one with gaps, such as (a = 0, b = 2)) is
    left out: its default comparer is not a static instance but a new
    TBinaryEqualityComparer object on every Default call, so the address
    cached in FDefaultComparer would name a freed object, and a user
    comparer allocated later at that address would pass for the default
    and lose its Equals/GetHashCode to the flat path. }
  Result := (GetTypeKind(TKey) in FlatKinds) and
    not ((GetTypeKind(TKey) = tkEnumeration) and not Assigned(TypeInfo(TKey)));
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FlatHash(const AKey: TKey): UInt32;
var
  LWide: UInt64;
begin
  case GetTypeKind(TKey) of
    tkUString:
      Result := THashFactory.GetHashCode(@PUnicodeString(@AKey)^[1],
        Length(PUnicodeString(@AKey)^) * SizeOf(UnicodeChar), 0);
    tkAString:
      Result := THashFactory.GetHashCode(@PAnsiString(@AKey)^[1],
        Length(PAnsiString(@AKey)^) * SizeOf(AnsiChar), 0);
  else
    { ordinals and pointers: the MurmurHash3 finalizer (two multiplies,
      three shift-xors) of the value itself.  Every input bit reaches every
      index bit, so aligned pointers (objects come from the allocator at a
      32/64-byte stride), sequential ids and keys that differ only in their
      high half all spread like random keys.  The CRC of the raw bytes that
      the default comparer computes collapses on the pointer population
      (two live buckets out of four, ten probes per lookup at 512 keys);
      a single Fibonacci multiply collapses on keys that differ only in
      their high 32 bits.  A flat table therefore does not share the hash
      values of the default comparer - the enumeration order of a
      dictionary with such keys differs from the comparer path, which the
      unordered container does not promise anyway. }
    case SizeOf(TKey) of
      1, 2, 4:
        begin
          case SizeOf(TKey) of
            1: Result := PByte(@AKey)^;
            2: Result := PWord(@AKey)^;
          else
            Result := PCardinal(@AKey)^;
          end;
          Result := Result xor (Result shr 16);
          Result := Result * UInt32($85EBCA6B);
          Result := Result xor (Result shr 13);
          Result := Result * UInt32($C2B2AE35);
          Result := Result xor (Result shr 16);
        end;
    else
      LWide := PQWord(@AKey)^;
      { a class key whose class overrides GetHashCode is hashed by that
        (Delphi's contract for object keys: Equals/GetHashCode decide);
        a plain object is its address - one VMT slot compare per hash }
      if (GetTypeKind(TKey) = tkClass) and (LWide <> 0) and
          (PVmt(PPointer(LWide)^)^.vGetHashCode <> CodePointer(@TObject.GetHashCode)) then
        LWide := UInt64(TObject(Pointer(LWide)).GetHashCode);
      LWide := LWide xor (LWide shr 33);
      LWide := LWide * UInt64($FF51AFD7ED558CCD);
      LWide := LWide xor (LWide shr 33);
      LWide := LWide * UInt64($C4CEB9FE1A85EC53);
      LWide := LWide xor (LWide shr 33);
      Result := UInt32(LWide);
    end;
  end;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FlatEquals(const ALeft, ARight: TKey): Boolean;
begin
  case GetTypeKind(TKey) of
    tkUString:
      Result := PUnicodeString(@ALeft)^ = PUnicodeString(@ARight)^;
    tkAString:
      Result := PAnsiString(@ALeft)^ = PAnsiString(@ARight)^;
  else
    case SizeOf(TKey) of
      1: Result := PByte(@ALeft)^ = PByte(@ARight)^;
      2: Result := PWord(@ALeft)^ = PWord(@ARight)^;
      4: Result := PCardinal(@ALeft)^ = PCardinal(@ARight)^;
      8:
        begin
          Result := PQWord(@ALeft)^ = PQWord(@ARight)^;
          { two distinct objects are equal when the left one's class says
            so (an overridden Equals); a plain object only equals itself }
          if (GetTypeKind(TKey) = tkClass) and not Result and
              (PQWord(@ALeft)^ <> 0) and (PQWord(@ARight)^ <> 0) and
              (PVmt(PPointer(PPointer(@ALeft)^)^)^.vEquals <> CodePointer(@TObject.Equals)) then
            Result := TObject(PPointer(@ALeft)^).Equals(TObject(PPointer(@ARight)^));
        end;
    else
      Result := CompareByte(ALeft, ARight, SizeOf(TKey)) = 0;
    end;
  end;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FlatFindForHash(
  const AItems: TArray<TItem>; const AKey: TKey; AHash: UInt32): SizeInt;
var
  LItem: PItem;
  m: SizeInt;
begin
  m := Length(AItems);
  { the probe is the body of the test and the empty table's -1 comes after
    it: the lookup falls through one conditional jump into the probe.  With
    Exit(-1) up front the store and a jump sat between the test and the
    probe, and every lookup took a branch over them unless the optimizer
    could move the store above the test - a matter of the caller's
    registers (Zen 5 mispredicts its probes after such a branch, u64-string
    misses); a store above a plain Exit costs two instructions per lookup }
  if m <> 0 then
  begin
    Result := AHash and (m - 1);
    LItem := @AItems[Result];
    repeat
      if (LItem.Hash and UInt32.GetSignMask) = 0 then
        Exit(not Result);
      if (LItem.Hash = AHash) and FlatEquals(AKey, LItem.Pair.Key) then
        Exit;
      Inc(Result);
      Inc(LItem);
      if Result = m then
      begin
        Result := 0;
        LItem := @AItems[0];
      end;
    until false;
  end;
  Result := -1;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FlatFind(
  const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt;
begin
  AHash := FlatHash(AKey) or UInt32.GetSignMask;
  Result := FlatFindForHash(AItems, AKey, AHash);
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FindKey(const AKey: TKey): SizeInt;
var
  LHash: UInt32;
  LBase, LItem: PItem;
  m: SizeInt;
  LProbeHash: UInt32;
begin
  if GetTypeKind(TKey) in [tkUString, tkAString] then
  begin
    if not FFlat then
      Exit(FindBucketIndex(FItems, AKey, LHash));
    { Keep the string hash and probe in one body: passing the unused hash
      through nested inline out parameters spills lookup state to the stack. }
    if GetTypeKind(TKey) = tkUString then
      LProbeHash := THashFactory.GetHashCode(@PUnicodeString(@AKey)^[1],
        Length(PUnicodeString(@AKey)^) * SizeOf(UnicodeChar), 0)
    else
      LProbeHash := THashFactory.GetHashCode(@PAnsiString(@AKey)^[1], Length(PAnsiString(@AKey)^), 0);
    LProbeHash := LProbeHash or UInt32.GetSignMask;
    { A user hash factory can resize the dictionary. Read its storage only
      after the callback, and keep the probe hash separate from the out slot. }
    LBase := Pointer(FItems);
    m := Length(FItems);
    if m <> 0 then
    begin
      Result := LProbeHash and (m - 1);
      LItem := @LBase[Result];
      repeat
        if (LItem.Hash and UInt32.GetSignMask) = 0 then
          Exit(not Result);
        if LItem.Hash = LProbeHash then
        begin
          if GetTypeKind(TKey) = tkUString then
          begin
            if PUnicodeString(@AKey)^ = PUnicodeString(@LItem.Pair.Key)^ then Exit;
          end
          else if PAnsiString(@AKey)^ = PAnsiString(@LItem.Pair.Key)^ then Exit;
        end;
        Inc(Result);
        Inc(LItem);
        if Result = m then
        begin
          Result := 0;
          LItem := LBase;
        end;
      until False;
    end;
    Exit(-1);
  end
  else
  begin
    if (GetTypeKind(TKey) in FlatKinds) and FFlat then
      Result := FlatFind(FItems, AKey, LHash)
    else
      Result := FindBucketIndex(FItems, AKey, LHash);
  end;
end;

constructor TOpenAddressingLinearLP<TKey, TValue, THashFactory>.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
var
  LDefault: Pointer;
  LEquals, LBuiltinEquals: TOnEqualityComparison<TKey>;
begin
  inherited Create(ACapacity, AComparer);
  { Only the built-in factory guarantees static comparers for FlatKind.
    User hash services may return a fresh instance on every Default call. }
  if FlatKind then
  begin
    if TClass(THashFactory) = TDefaultHashFactory then
    begin
      LDefault := FDefaultComparer;
      if LDefault = nil then
      begin
        LDefault := Pointer(TEqualityComparer<TKey>.Default(THashFactory));
        FDefaultComparer := LDefault;
      end;
      FFlat := Pointer(FEqualityComparer) = LDefault;
    end
    else
    begin
      { A factory's Default may itself have custom equality, even if it
        returns a stable instance. Only the built-in equality can be
        replaced by FlatEquals; the built-in hash services share its code. }
      LEquals := FEqualityComparer.Equals;
      LBuiltinEquals := TEqualityComparer<TKey>.Default.Equals;
      FFlat := TMethod(LEquals).Code = TMethod(LBuiltinEquals).Code;
    end;
  end;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FindBucketIndex(
  const AItems: TArray<TItem>; const AKey: TKey; out AHash: UInt32): SizeInt;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    Result := FlatFind(AItems, AKey, AHash)
  else
    Result := inherited FindBucketIndex(AItems, AKey, AHash);
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.FindBucketIndexForHash(
  const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt;
var
  LItem: PItem;
  m: SizeInt;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    Exit(FlatFindForHash(AItems, AKey, AHash));

  m := Length(AItems);

  if m = 0 then
    Exit(-1);

  Result := AHash and (m - 1);
  LItem := @AItems[Result];

  repeat
    if (LItem.Hash and UInt32.GetSignMask) = 0 then
      Exit(not Result);

    if (LItem.Hash = AHash) and
        FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
      Exit;

    Inc(Result);
    Inc(LItem);
    if Result = m then
    begin
      Result := 0;
      LItem := @AItems[0];
    end;
  until false;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.TryGetValue(const AKey: TKey; var AValue: TValue): Boolean;
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if not (GetTypeKind(TKey) in FlatInlineKinds) then
    LIndex := FindKey(AKey)
  else if FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  Result := LIndex >= 0;
  if Result then
    AValue := FItems[LIndex].Pair.Value
  else
    AValue := Default(TValue);
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.ContainsKey(const AKey: TKey): Boolean;
var
  LHash: UInt32;
begin
  if not (GetTypeKind(TKey) in FlatInlineKinds) then
    Result := FindKey(AKey) >= 0
  else if FFlat then
    Result := FlatFind(FItems, AKey, LHash) >= 0
  else
    Result := FindBucketIndex(FItems, AKey, LHash) >= 0;
end;

procedure TOpenAddressingLinearLP<TKey, TValue, THashFactory>.AddOrSetValue(const AKey: TKey; const AValue: TValue);
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    DoAdd(AKey, AValue, LHash, LIndex)
  else if NotifyActive then
    SetValue(FItems[LIndex].Pair.Value, AValue)
  else
    FItems[LIndex].Pair.Value := AValue;
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.TryAdd(const AKey: TKey; const AValue: TValue): Boolean;
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  Result := LIndex < 0;
  if Result then
    DoAdd(AKey, AValue, LHash, LIndex);
end;

procedure TOpenAddressingLinearLP<TKey, TValue, THashFactory>.Remove(const AKey: TKey);
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    Exit;
  DoRemove(LIndex, cnRemoved);
end;

function TOpenAddressingLinearLP<TKey, TValue, THashFactory>.GetItem(const AKey: TKey): TValue;
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    Exit(inherited GetItem(AKey));    // raises with the key text, as before
  Result := FItems[LIndex].Pair.Value;
end;

procedure TOpenAddressingLinearLP<TKey, TValue, THashFactory>.SetItem(const AKey: TKey; const AValue: TValue);
var
  LIndex: SizeInt;
  LHash: UInt32;
begin
  if (GetTypeKind(TKey) in FlatKinds) and FFlat then
    LIndex := FlatFind(FItems, AKey, LHash)
  else
    LIndex := FindBucketIndex(FItems, AKey, LHash);
  if LIndex < 0 then
    raise EListError.CreateRes(@SItemNotFound);
  if NotifyActive then
    SetValue(FItems[LIndex].Pair.Value, AValue)
  else
    FItems[LIndex].Pair.Value := AValue;
end;

{ TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS> }

function TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.Rehash(ASizePow2: SizeInt; AForce: Boolean): Boolean;
begin
  if inherited then
    FTombstonesCount := 0;
end;

function TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.RealItemsLength: SizeInt;
begin
  Result := FItemsLength + FTombstonesCount
end;

procedure TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.ClearTombstones;
begin
  Rehash(Length(FItems), True);
end;

procedure TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.Clear;
begin
  FTombstonesCount := 0;
  inherited;
end;

function TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.DoRemove(AIndex: SizeInt;
  ACollectionNotification: TCollectionNotification): TValue;
begin
  Result := inherited;

  FItems[AIndex].Hash := 1;
  Inc(FTombstonesCount);
end;

function TOpenAddressingTombstones<OPEN_ADDRESSING_CONSTRAINTS>.DoAdd(const AKey: TKey;
  const AValue: TValue): SizeInt;
var
  LHash: UInt32;
begin
  PrepareAddingItem;

  Result := FindBucketIndexOrTombstone(FItems, AKey, LHash);
  if Result >= 0 then
    raise EListError.CreateRes(@SDuplicatesNotAllowed);

  Result := not Result;
  // Can't override because we lost info about old hash
  if FItems[Result].Hash <> 0 then
    Dec(FTombstonesCount);

  AddItem(FItems[Result], AKey, AValue, LHash);
end;

{ TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS> }

function TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
begin
  AHash := UInt32(FEqualityComparer.GetHashCode(AKey));
  AHash := AHash or UInt32.GetSignMask;
  Result := FindBucketIndexForHash(AItems, AKey, AHash);
end;

function TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexForHash(
  const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  LLengthMask: SizeInt;
  i, m: SizeInt;
begin
  m := Length(AItems);
  if m = 0 then
    Exit(-1);

  LLengthMask := m - 1;
  Result := AHash and LLengthMask;

  i := 0;
  repeat
    LItem := _TItem(AItems[Result]);
    // Empty position
    if LItem.Hash = 0 then
      Exit(not Result); // insert!

    // Same position?
    if LItem.Hash = AHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;

    Inc(i);

    Result := TProbeSequence.Probe(i, AHash) and LLengthMask;

  until false;
end;

function TOpenAddressingSH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexOrTombstone(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  LLengthMask: SizeInt;
  i, m: SizeInt;
  LHash: UInt32;
begin
  m := Length(AItems);
  LLengthMask := m - 1;

  LHash := UInt32(FEqualityComparer.GetHashCode(AKey));

  i := 0;
  LHash := LHash or UInt32.GetSignMask;
  AHash := LHash;

  if m = 0 then
    Exit(-1);

  Result := LHash and LLengthMask;

  repeat
    LItem := _TItem(AItems[Result]);

    // Empty position or tombstone
    if LItem.Hash and UInt32.GetSignMask = 0 then
      Exit(not Result); // insert!

    // Same position?
    if LItem.Hash = LHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;

    Inc(i);

    Result := TProbeSequence.Probe(i, LHash) and LLengthMask;

  until false;
end;

{ TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS> }

procedure TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS>.UpdateItemsThreshold(ASize: SizeInt);
begin
  if ASize = $40000000 then
    FItemsThreshold := $40000001
  else
    begin
      FPrimaryNumberAsSizeApproximation := PrimaryNumbersJustLessThanPowerOfTwo[
        MultiplyDeBruijnBitPosition[UInt32(((ASize and -ASize) * $077CB531)) shr 27]];

      FItemsThreshold := Pred(Round(FPrimaryNumberAsSizeApproximation * FMaxLoadFactor));
    end;
end;

function TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
begin
  AHash := UInt32(FEqualityComparer.GetHashCode(AKey));
  AHash := AHash or UInt32.GetSignMask;
  Result := FindBucketIndexForHash(AItems, AKey, AHash);
end;

function TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexForHash(
  const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  i: SizeInt;
begin
  if Length(AItems) = 0 then
    Exit(-1);

  for i := 0 to FPrimaryNumberAsSizeApproximation - 1 do
  begin
    Result := TProbeSequence.Probe(i, AHash) mod FPrimaryNumberAsSizeApproximation;
    LItem := _TItem(AItems[Result]);

    // Empty position
    if LItem.Hash = 0 then
      Exit(not Result); // insert!

    // Same position?
    if LItem.Hash = AHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;
  end;

  Result := -1;
end;


function TOpenAddressingQP<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexOrTombstone(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  i: SizeInt;
  LHash: UInt32;
begin
  LHash := UInt32(FEqualityComparer.GetHashCode(AKey));

  i := 0;
  LHash := LHash or UInt32.GetSignMask;
  AHash := LHash;

  if Length(AItems) = 0 then
    Exit(-1);

  for i := 0 to FPrimaryNumberAsSizeApproximation - 1 do
  begin
    Result := TProbeSequence.Probe(i, LHash) mod FPrimaryNumberAsSizeApproximation;
    LItem := _TItem(AItems[Result]);

    // Empty position or tombstone
    if LItem.Hash and UInt32.GetSignMask = 0 then
      Exit(not Result); // insert!

    // Same position?
    if LItem.Hash = LHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;
  end;

  Result := -1;
end;

{ TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS> }

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
begin
end;

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(const AComparer: IEqualityComparer<TKey>);
begin
end;

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>);
begin
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>);
begin
end;
{$ENDIF}

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACapacity: SizeInt);
begin
  Create(ACapacity, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>);
begin
  Create(ACollection, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>);
begin
  Create(ACollection, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;
{$ENDIF}

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IExtendedEqualityComparer<TKey>);
begin
  FMaxLoadFactor := TProbeSequence.DEFAULT_LOAD_FACTOR;
  // Delphi creates one if you pass nil...
  if aComparer=Nil then
    FEqualityComparer := TExtendedEqualityComparer<TKey>.Default(THashFactory)
  else
    FEqualityComparer := AComparer;
  SetCapacity(ACapacity);
end;

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(const AComparer: IExtendedEqualityComparer<TKey>);
begin
  Create(0, AComparer);
end;

constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>;
  const AComparer: IExtendedEqualityComparer<TKey>);
var
  LItem: TDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection do
    Add(LItem);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>;
  const AComparer: IExtendedEqualityComparer<TKey>);
var
  LItem: PDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection.Ptr^ do
    Add(LItem^);
end;
{$ENDIF}

procedure TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.UpdateItemsThreshold(ASize: SizeInt);
begin
  inherited;
  R :=
    PrimaryNumbersJustLessThanPowerOfTwo[
      MultiplyDeBruijnBitPosition[UInt32(((ASize and -ASize) * $077CB531)) shr 27]]
end;

function TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndex(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  LLengthMask: SizeInt;
  i, m: SizeInt;
  LHash: array[-1..1] of UInt32;
  LHash1: UInt32 absolute LHash[0];
  LHash2: UInt32 absolute LHash[1];
begin
  m := Length(AItems);
  LLengthMask := m - 1;
  LHash[-1] := 2; // number of hashes

  IExtendedEqualityComparer<TKey>(FEqualityComparer).GetHashList(AKey, @LHash[-1]);

  i := 0;
  AHash := LHash1 or UInt32.GetSignMask;

  if m = 0 then
    Exit(-1);

  Result := LHash1 and LLengthMask;
  // second hash function must be special
  LHash2 := (R - (LHash2 mod R)) or 1;

  repeat
    LItem := _TItem(AItems[Result]);

    // Empty position
    if LItem.Hash = 0 then
      Exit(not Result);

    // Same position?
    if LItem.Hash = AHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;

    Inc(i);

    Result := TProbeSequence.Probe(i, AHash, LHash2) and LLengthMask;
  until false;
end;

function TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexForHash(
  const AItems: TArray<TItem>; const AKey: TKey; var AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  LLengthMask: SizeInt;
  m: SizeInt;
  LHash: UInt32;
begin
  m := Length(AItems);
  if m = 0 then
    Exit(-1);

  LLengthMask := m - 1;
  Result := AHash and LLengthMask;
  LItem := _TItem(AItems[Result]);
  // Empty position
  if LItem.Hash = 0 then
    Exit(not Result);

  Result := FindBucketIndex(AItems, AKey, LHash);
end;

function TOpenAddressingDH<OPEN_ADDRESSING_CONSTRAINTS>.FindBucketIndexOrTombstone(const AItems: TArray<TItem>;
  const AKey: TKey; out AHash: UInt32): SizeInt;
var
  LItem: {TOpenAddressing<OPEN_ADDRESSING_CONSTRAINTS>.}_TItem; // for workaround Lazarus bug #25613
  LLengthMask: SizeInt;
  i, m: SizeInt;
  LHash: array[-1..1] of UInt32;
  LHash1: UInt32 absolute LHash[0];
  LHash2: UInt32 absolute LHash[1];
begin
  m := Length(AItems);
  LLengthMask := m - 1;
  LHash[-1] := 2; // number of hashes

  IExtendedEqualityComparer<TKey>(FEqualityComparer).GetHashList(AKey, @LHash[-1]);

  i := 0;
  AHash := LHash1 or UInt32.GetSignMask;

  if m = 0 then
    Exit(-1);

  Result := LHash1 and LLengthMask;
  // second hash function must be special
  LHash2 := (R - (LHash2 mod R)) or 1;

  repeat
    LItem := _TItem(AItems[Result]);

    // Empty position or tombstone
    if LItem.Hash and UInt32.GetSignMask = 0 then
      Exit(not Result);

    // Same position?
    if LItem.Hash = AHash then
      if FEqualityComparer.Equals(AKey, LItem.Pair.Key) then
        Exit;

    Inc(i);

    Result := TProbeSequence.Probe(i, AHash, LHash2) and LLengthMask;
  until false;
end;

{ TDeamortizedDArrayCuckooMapEnumerator<T, CUCKOO_CONSTRAINTS> }

constructor TDeamortizedDArrayCuckooMapEnumerator<T, CUCKOO_CONSTRAINTS>.Create(
  ADictionary: TCustomDictionary<CUSTOM_DICTIONARY_CONSTRAINTS>);
begin
  inherited;
  if ADictionary.Count = 0 then
    FMainIndex := TCuckooCfg.D
  else
    FMainIndex := 0;
end;

function TDeamortizedDArrayCuckooMapEnumerator<T, CUCKOO_CONSTRAINTS>.DoMoveNext: Boolean;
var
  LLength: SizeInt;
  LArray: TItemsArray;
begin
  Inc(FIndex);

  if (FMainIndex = TCuckooCfg.D) then // queue
  begin
    LLength := Length(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems);
    if FIndex >= LLength then
      Exit(False);

    while ((TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Hash)
      and UInt32.GetSignMask) = 0 do
    begin
      Inc(FIndex);
      if FIndex = LLength then
        Exit(False);
    end;
  end
  else // d-array
  begin
    LArray := TItemsArray(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex]);
    LLength := Length(LArray);
    if FIndex >= LLength then
    begin
      Inc(FMainIndex);
      FIndex := -1;
      Exit(DoMoveNext);
    end;

    while ((LArray[FIndex].Hash) and UInt32.GetSignMask) = 0 do
    begin
      Inc(FIndex);
      if FIndex = LLength then
      begin
        Inc(FMainIndex);
        FIndex := -1;
        Exit(DoMoveNext);
      end;
    end;
  end;

  Result := True;
end;

{ TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair> }

function TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair>.DoMoveNext: boolean;
var
  LLength: SizeInt;
  LArray: TItemsArray;
begin
  Inc(FIndex);

  if (FMainIndex = TCuckooCfg.D) then // queue
  begin
    LLength := Length(FQueue.FItems);
    if FIndex >= LLength then
      Exit(False);

    while ((FQueue.FItems[FIndex].Hash)
      and UInt32.GetSignMask) = 0 do
    begin
      Inc(FIndex);
      if FIndex = LLength then
        Exit(False);
    end;
  end
  else // d-array
  begin
    LArray := FItems^[FMainIndex];
    LLength := Length(LArray);
    if FIndex >= LLength then
    begin
      Inc(FMainIndex);
      FIndex := -1;
      Exit(DoMoveNext);
    end;

    while (((LArray[FIndex]).Hash) and UInt32.GetSignMask) = 0 do
    begin
      Inc(FIndex);
      if FIndex = LLength then
      begin
        Inc(FMainIndex);
        FIndex := -1;
        Exit(DoMoveNext);
      end;
    end;
  end;

  Result := True;
end;

function TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair>.DoGetCurrent: PDictionaryPair;
begin
  Result := GetCurrent;
end;

function TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair>.GetCurrent: PDictionaryPair;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := @(FQueue.FItems[FIndex].Pair.Value.Pair)
  else
    Result := @((FItems^[FMainIndex])[FIndex].Pair);
end;

constructor TDeamortizedDArrayPointersEnumerator<TCuckooCfg, TItemsArray, TItemsDArray, TQueueDictionary, PDictionaryPair>.Create(var AItems; AQueue: TQueueDictionary; ACount: SizeInt);
begin
  FIndex := -1;
  if ACount = 0 then
    FMainIndex := TCuckooCfg.D
  else
    FMainIndex := 0;
  FQueue := AQueue;
  FItems := @AItems;
end;

{ TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItem, TQueueDictionary, PDictionaryPair> }

function TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>.Items: PArray;
begin
  Result := PArray(@((@Self)^));
end;

function TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>.GetCount: SizeInt;
begin
  Result := SizeInt((@PByte(@((@Self)^))[-SizeOf(SizeInt)])^);
end;

function TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>.GetQueue: TQueueDictionary;
begin
  Result := TQueueDictionary((@PByte(@((@Self)^))[SizeOf(TItemsDArray)])^);
end;

function TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>.GetEnumerator: TPointersEnumerator;
begin
  Result := TPointersEnumerator(TPointersEnumerator.NewInstance);
  TPointersEnumerator(Result).Create(Items^, GetQueue, GetCount);
end;

function TDeamortizedDArrayPointersCollection<TPointersEnumerator, TItemsDArray, TQueueDictionary, PDictionaryPair>.ToArray: TArray<PDictionaryPair>;
{begin
  Result := ToArrayImpl(FList.Count);
end;}
var
  i: SizeInt;
  LEnumerator: TPointersEnumerator;
begin
  SetLength(Result, GetCount);

  try
    LEnumerator := GetEnumerator;

    i := 0;
    while LEnumerator.MoveNext do
    begin
      Result[i] := LEnumerator.Current;
      Inc(i);
    end;
  finally
    LEnumerator.Free;
  end;
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS> }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.Rehash(ASizePow2: SizeInt;
  AForce: boolean): Boolean;
var
  FOldIdx: array of TKey;
  i: SizeInt;
begin
  SetLength(FOldIdx, FIdx.Count);
  for i := 0 to FIdx.Count - 1 do
    FOldIdx[i] := FItems[FIdx[i]].Pair.Key;

  Result := inherited Rehash(ASizePow2, AForce);

  for i := 0 to FIdx.Count - 1 do
    FIdx[i] := FindBucketIndex(FOldIdx[i]);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.NotifyIndexChange(AFrom, ATo: SizeInt);
var
  i: SizeInt;
begin
  // notify change position
  for i := 0 to FIdx.Count-1 do
    if FIdx[i] = AFrom then
    begin
      FIdx[i] := ATo;
      Exit;
    end;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.InsertIntoBack(AItem: Pointer);
//var
//  LItem: TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.PItem; absolute AItem; !!! bug #25917
var
  LItem: TQueueDictionary.PValue absolute AItem;
  LIndex: SizeInt;
begin
  LIndex := DoAdd(LItem.Pair.Key, LItem^);
  FIdx.Insert(0, LIndex);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.InsertIntoHead(AItem: Pointer);
//var
//  LItem: TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.PItem absolute AItem; !!! bug #25917
var
  LItem: TQueueDictionary.PValue absolute AItem;
  LIndex: SizeInt;
begin
  LIndex := DoAdd(LItem.Pair.Key, LItem^);
  FIdx.Add(LIndex);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.IsEmpty: Boolean;
begin
  Result := FIdx.Count = 0;
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.Pop: Pointer;
var
  AIndex: SizeInt;
  //LResult: TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TItem; !!!bug #25917
begin
  AIndex := FIdx.DoRemove(FIdx.Count - 1, cnExtracted);

  Result := New(TQueueDictionary.PValue);
  TQueueDictionary.PValue(Result)^ := DoRemove(AIndex, cnExtracted);
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
begin
  FIdx := TList<UInt32>.Create;
  inherited Create(ACapacity, AComparer);
end;

destructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TQueueDictionary.Destroy;
begin
  FIdx.Free;
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetQueueCount: SizeInt;
begin
  Result := FQueue.Count;
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IEqualityComparer<TKey>);
begin
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(const AComparer: IEqualityComparer<TKey>);
begin
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>);
begin
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>;
  const AComparer: IEqualityComparer<TKey>);
begin
end;
{$ENDIF}

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create;
begin
  Create(0);
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACapacity: SizeInt);
begin
  Create(ACapacity, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>);
begin
  Create(ACollection, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>);
begin
  Create(ACollection, TExtendedEqualityComparer<TKey>.Default(THashFactory));
end;
{$ENDIF}

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACapacity: SizeInt;
  const AComparer: IExtendedEqualityComparer<TKey>);
begin
  FMaxLoadFactor := TCuckooCfg.MAX_LOAD_FACTOR;
  FQueue := TQueueDictionary.Create;
  FCDM   := TCDM.Create;

  // to do - check constraint consts

  if TCuckooCfg.D > THashFactory.MAX_HASHLIST_COUNT then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  // should be moved to class constructor, but bug #24848
  CUCKOO_SIGN := UInt32.GetSizedSignMask(THashFactory.HASH_FUNCTIONS_MASK_SIZE + 1);
  CUCKOO_INDEX_SIZE := UInt32.GetBitsLength - (THashFactory.HASH_FUNCTIONS_MASK_SIZE + 1);
  CUCKOO_HASH_SIGN := THashFactory.HASH_FUNCTIONS_MASK shl CUCKOO_INDEX_SIZE;

  FEqualityComparer := AComparer;
  SetCapacity(ACapacity);
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(const AComparer: IExtendedEqualityComparer<TKey>);
begin
  Create(0, AComparer);
end;

constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerable<TDictionaryPair>;
  const AComparer: IExtendedEqualityComparer<TKey>);
var
  LItem: TDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection do
    Add(LItem);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(ACollection: TEnumerableWithPointers<TDictionaryPair>;
  const AComparer: IExtendedEqualityComparer<TKey>);
var
  LItem: PDictionaryPair;
begin
  Create(AComparer);
  for LItem in ACollection.Ptr^ do
    Add(LItem^);
end;
{$ENDIF}

destructor TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Destroy;
begin
  inherited;
  FQueue.Free;
  FCDM.Free;
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetKeys: TKeyCollection;
begin
  if not Assigned(FKeys) then
    FKeys := TKeyCollection.Create(Self);
  Result := TKeyCollection(FKeys);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetValues: TValueCollection;
begin
  if not Assigned(FValues) then
    FValues := TValueCollection.Create(Self);
  Result := TValueCollection(FValues);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetPointers: PPointersCollection;
begin
  Result := PPointersCollection(@FItems);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Lookup(const AKey: TKey;
  var AHashListOrIndex: PUInt32): SizeInt;
begin
  Result := Lookup(FItems, AKey, AHashListOrIndex);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Lookup(const AItems: TItemsDArray; const AKey: TKey;
  var AHashListOrIndex: PUInt32): SizeInt;
var
  LLengthMask: SizeInt;
  i, j, k: SizeInt;
  AHashList: PUInt32 absolute AHashListOrIndex;
  AHashListParams: PUInt16 absolute AHashListOrIndex;
  AIndex: PtrInt absolute AHashListOrIndex;
  // LBloomFilter: UInt32; // to rethink. now is useless
begin
  if Length(AItems[0]) = 0 then
    Exit(LR_NIL);

  LLengthMask := Length(AItems[0]) - 1;
  AHashListParams[0] := TCuckooCfg.D; // number of hashes

  i := 1; // ineks iteracji iteracji haszy
  k := 1; // indeks iteracji haszy
  // LBloomFilter := 0;
  repeat
    AHashListParams[1] := i; // iteration
    IExtendedEqualityComparer<TKey>(FEqualityComparer).GetHashList(AKey, AHashList);
    for j := 0 to THashFactory.HASHLIST_COUNT_PER_FUNCTION[i] - 1 do
    begin
      AHashList[k] := AHashList[k] or CUCKOO_SIGN;
      // LBloomFilter := LBloomFilter or AHashList[k];

      with AItems[k-1][AHashList[k] and LLengthMask] do
        if (Hash and UInt32.GetSignMask) <> 0 then
          if (AHashList[k] = Hash or CUCKOO_SIGN) and FEqualityComparer.Equals(AKey, Pair.Key) then
            Exit(k-1);

      Inc(k);
    end;
    Inc(i);
  until k > TCuckooCfg.D;

  i := FQueue.FindBucketIndex(AKey);
  if i >= 0 then
  begin
    AIndex := i;
    Exit(LR_QUEUE);
  end;

{  LBloomFilter := not LBloomFilter;
  for i := 0 to FDicQueueList.Count - 1 do
    // with FQueue[i] do
    if LBloomFilter and FQueue[i].Hash = 0 then
      for j := 1 to TCuckooCfg.D do
        if (FQueue[i].Hash or CUCKOO_SIGN = AHashList[j]) then
          if FEqualityComparer.Equals(AKey, FQueue[i].Pair.Key) then
          begin
            AIndex := i;
            Exit(LR_QUEUE);
          end;     }

  Result := LR_NIL;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.PrepareAddingItem;
var
  i: SizeInt;
begin
  if FItemsLength > FItemsThreshold then
    Rehash(Length(FItems[0]) shl 1)
  else if FItemsThreshold = 0 then
  begin
    for i := 0 to TCuckooCfg.D - 1 do
      SetLength(FItems[i], 4);
    UpdateItemsThreshold(4);
  end
  else if FItemsLength = $40000001 then // High(TIndex) ... Error: Type mismatch
    OutOfMemoryError;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.UpdateItemsThreshold(ASize: SizeInt);
var
  LLength: SizeInt;
begin
  LLength := ASize*TCuckooCfg.D;
  if LLength = $40000000 then
    FItemsThreshold := $40000001
  else
    FItemsThreshold := Pred(Round(LLength * FMaxLoadFactor));
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.AddItem(const AItems: TItemsDArray; const AKey: TKey;
  const AValue: TValue; const AHashList: PUInt32);
var
  LNewItem: TItem;
  LPNewItem: PItem;
  y: boolean = false;
  b: UInt32;
  LIndex: UInt32;
  i, LLengthMask: SizeInt;
  LTempItem: TItem;
  LHashList: array[0..1] of UInt32;
  LHashListParams: array[0..3] of UInt16 absolute LHashList;
begin
  LLengthMask := Length(AItems[0]) - 1;

  LNewItem.Pair.Key := AKey;
  LNewItem.Pair.Value := AValue;
  // by concept already sign bit is set
  LNewItem.Hash := ((not CUCKOO_HASH_SIGN) and AHashList[1]) or UInt32.GetSignMask; // start at array [0]
  FQueue.InsertIntoBack(@LNewItem);

  for i := 0 to TCuckooCfg.L - 1 do
  begin
    if not y then
      if FQueue.IsEmpty then
        Exit
      else
      begin
        LPNewItem := FQueue.Pop; // bug #25917 workaround
        LNewItem := LPNewItem^;
        Dispose(LPNewItem);
        b := (LNewItem.Hash and CUCKOO_HASH_SIGN) shr CUCKOO_INDEX_SIZE;
        y := true;
      end;
    LIndex := LNewItem.Hash and LLengthMask;
    if (AItems[b][LIndex].Hash and UInt32.GetSignMask) = 0 then // insert!
    begin
      AItems[b][LIndex] := LNewItem;
      FCDM.Clear;
      y := false;
    end
    else
    begin
      if FCDM.ContainsKey(LNewItem.Pair.Key) then // found second cycle
      begin
        FQueue.InsertIntoBack(@LNewItem);
        FCDM.Clear;
        y := false;
      end
      else
      begin
        LTempItem := AItems[b][LIndex];
        AItems[b][LIndex] := LNewItem;
        LNewItem.Hash := LNewItem.Hash or CUCKOO_SIGN;
        FCDM.AddOrSetValue(LNewItem.Pair.Key, EmptyRecord);

        LNewItem := LTempItem;
        b := b + 1;
        if b >= TCuckooCfg.D then
          b := 0;
        LHashListParams[0] := -Succ(b);
        IExtendedEqualityComparer<TKey>(FEqualityComparer).GetHashList(LNewItem.Pair.Key, @LHashList[0]);
        LNewItem.Hash := (LHashList[1] and not CUCKOO_SIGN) or (b shl CUCKOO_INDEX_SIZE) or UInt32.GetSignMask;
        //  y := True; // always true in this place
      end;
    end;
  end;
  if y then
    FQueue.InsertIntoHead(@LNewItem);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.DoAdd(const AKey: TKey; const AValue: TValue;
  const AHashList: PUInt32);
begin
  AddItem(FItems, AKey, AValue, AHashList);
  Inc(FItemsLength);
  KeyNotify(AKey, cnAdded);
  ValueNotify(AValue, cnAdded);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Add(const AKey: TKey; const AValue: TValue);
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
begin
  PrepareAddingItem;
  LHashListOrIndex := @LHashList[0];
  if Lookup(AKey, LHashListOrIndex) <> LR_NIL then
    raise EListError.CreateRes(@SDuplicatesNotAllowed);

  DoAdd(AKey, AValue, LHashListOrIndex);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Add(const APair: TPair<TKey, TValue>);
begin
  Add(APair.Key, APair.Value);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.DoRemove(const AHashListOrIndex: PUInt32;
  ALookupResult: SizeInt; ACollectionNotification: TCollectionNotification): TValue;
var
  LItem: PItem;
  LIndex: UInt32;
  LQueueIndex: SizeInt absolute AHashListOrIndex;
  LPair: TPair<TKey, TValue>;
begin
  case ALookupResult of
    LR_QUEUE:
      LPair := FQueue.FItems[LQueueIndex].Pair.Value.Pair;
    LR_NIL:
      raise ERangeError.Create(SItemNotFound);
  else
    LIndex := AHashListOrIndex[ALookupResult + 1] and (Length(FItems[0]) - 1);
    LItem := @FItems[ALookupResult][LIndex];
    LItem.Hash := 0;
    LPair := LItem.Pair;
    LItem.Pair := Default(TPair<TKey, TValue>);
  end;

  Result := LPair.Value;
  Dec(FItemsLength);
  if ALookupResult = LR_QUEUE then
  begin
    FQueue.FIdx.Remove(LQueueIndex);
    FQueue.DoRemove(LQueueIndex, cnRemoved);
  end;

  FCDM.Remove(LPair.Key); // item can exist in CDM

  PairNotify(LPair, ACollectionNotification);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Remove(const AKey: TKey);
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);
  if LLookupResult = LR_NIL then
    Exit;

  DoRemove(LHashListOrIndex, LLookupResult, cnRemoved);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.ExtractPair(const AKey: TKey): TPair<TKey, TValue>;
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);
  if LLookupResult = LR_NIL then
    Exit(Default(TPair<TKey, TValue>));

  Result.Key := AKey;
  Result.Value := DoRemove(LHashListOrIndex, LLookupResult, cnExtracted);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Clear;
var
  LItem: PItem;
  i, j: SizeInt;
  LOldItems: TItemsDArray;
  LOldQueueItems: TQueueDictionary.TItemsArray;
  LQueueItem: TQueueDictionary._TItem;
begin
  FItemsLength := 0;
  FItemsThreshold := 0;
  LOldItems := FItems;
  for i := 0 to TCuckooCfg.D - 1 do
    FItems[i] := nil;

  for i := 0 to TCuckooCfg.D - 1 do
  begin
    for j := 0 to High(LOldItems[0]) do
    begin
      LItem := @LOldItems[i][j];
      if (LItem.Hash and UInt32.GetSignMask <> 0) then
        PairNotify(LItem.Pair, cnRemoved);
    end;
  end;

  FCDM.Clear;

  // queue
  FQueue.FItemsLength := 0;
  FQueue.FItemsThreshold := 0;
  LOldQueueItems := FQueue.FItems;
  FQueue.FItems := nil;
  FQueue.FIdx.Clear;

  for i := 0 to High(LOldQueueItems) do
  begin
    LQueueItem := TQueueDictionary._TItem(LOldQueueItems[i]);
    if (LQueueItem.Hash and UInt32.GetSignMask = 0) then
      Continue;

    PairNotify(LQueueItem.Pair.Value.Pair, cnRemoved);
  end;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Rehash(ASizePow2: SizeInt);
var
  LNewItems: TItemsDArray;
  i, j: SizeInt;
  LItem: PItem;
  LOldQueue: TQueueDictionary;
var
  LHashList: array[0..1] of UInt32;
  LHashListParams: array[0..3] of Int16 absolute LHashList;
begin
  if ASizePow2 = Length(FItems[0]) then
    Exit;
  if ASizePow2 < 0 then
    OutOfMemoryError;

  for i := 0 to TCuckooCfg.D - 1 do
    SetLength(LNewItems[i], ASizePow2);

  LHashListParams[0] := -1;

  // opportunity to clear the queue
  LOldQueue := FQueue;
  FCDM.Clear;
  FQueue := TQueueDictionary.Create;
  for i := 0 to LOldQueue.FIdx.Count - 1 do
  begin
   LItem := @LOldQueue.FItems[LOldQueue.FIdx[i]].Pair.Value;
   LHashList[1] := UInt32(FEqualityComparer.GetHashCode(LItem.Pair.Key));
   AddItem(LNewItems, LItem.Pair.Key, LItem.Pair.Value, @LHashList[0]);
  end;
  LOldQueue.Free;

  // copy the old elements
  for i := 0 to TCuckooCfg.D - 1 do
    for j := 0 to High(FItems[0]) do
    begin
      LItem := @FItems[i][j];
      if (LItem.Hash and UInt32.GetSignMask) = 0 then
        Continue;

      // small optimization. most of items exist in table 0
      if LItem.Hash and CUCKOO_HASH_SIGN = 0 then
      begin
        LHashList[1] := LItem.Hash;
        AddItem(LNewItems, LItem.Pair.Key, LItem.Pair.Value, @LHashList[0]);
      end
      else
      begin
        LHashList[1] := UInt32(FEqualityComparer.GetHashCode(LItem.Pair.Key));
        AddItem(LNewItems, LItem.Pair.Key, LItem.Pair.Value, @LHashList[0]);
      end;
    end;

  FItems := LNewItems;
  UpdateItemsThreshold(ASizePow2);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.DoGetEnumerator: TEnumerator<TDictionaryPair>;
begin
  Result := GetEnumerator;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.SetCapacity(ACapacity: SizeInt);
begin
  if ACapacity < FItemsLength then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  Resize(ACapacity);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.SetMaxLoadFactor(AValue: single);
var
  LItemsLength: SizeInt;
begin
  if (AValue > TCuckooCfg.MAX_LOAD_FACTOR) or (AValue <= 0) then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  FMaxLoadFactor := AValue;

  repeat
    LItemsLength := Length(FItems[0]);
    UpdateItemsThreshold(LItemsLength);
    if FItemsLength > FItemsThreshold then
      Rehash(LItemsLength shl 1);
  until FItemsLength <= FItemsThreshold;
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetLoadFactor: single;
begin
  Result := FItemsLength / (Length(FItems[0]) * TCuckooCfg.D);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetCapacity: SizeInt;
begin
  Result := Length(FItems[0]) * TCuckooCfg.D;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Resize(ANewSize: SizeInt);
var
  LNewSize: SizeInt;
begin
  if ANewSize < 0 then
    raise EArgumentOutOfRangeException.CreateRes(@SArgumentOutOfRange);

  LNewSize := 0;
  if ANewSize > 0 then
  begin
    LNewSize := 4;
    while LNewSize * TCuckooCfg.D < ANewSize do
      LNewSize := LNewSize shl 1;
  end;

  Rehash(LNewSize);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetEnumerator: TPairEnumerator;
begin
  Result := TPairEnumerator.Create(Self);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetItem(const AKey: TKey): TValue;
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
  LIndex: UInt32;
  D : Rtti.TValue;
  K : TKey;

begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);

  case LLookupResult of
    LR_QUEUE:
      Result := FQueue.FItems[PtrInt(LHashListOrIndex)].Pair.Value.Pair.Value;
    LR_NIL:
      begin
      K:=aKey;
Rtti.TValue.Make(@K,TypeInfo(TKey),D);
      raise EListError.CreateFmt(SDictionaryKeyNNNDoesNotExist,[D.ToString]);
      end;
  else
    LIndex := LHashListOrIndex[LLookupResult + 1] and (Length(FItems[0]) - 1);
    Result := FItems[LLookupResult][LIndex].Pair.Value;
  end;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TrimExcess;
begin
  SetCapacity(Succ(FItemsLength));
  FQueue.TrimExcess;
  FQueue.FIdx.TrimExcess;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.SetItem(const AValue: TValue;
  const AHashListOrIndex: PUInt32; ALookupResult: SizeInt);
var
  LIndex: UInt32;
begin
  case ALookupResult of
    LR_QUEUE:
      SetValue(FQueue.FItems[PtrInt(AHashListOrIndex)].Pair.Value.Pair.Value, AValue);
    LR_NIL:
      raise EListError.CreateRes(@SItemNotFound);
  else
    LIndex := AHashListOrIndex[ALookupResult + 1] and (Length(FItems[0]) - 1);
    SetValue(FItems[ALookupResult][LIndex].Pair.Value, AValue);
  end;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.SetItem(const AKey: TKey; const AValue: TValue);
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);

  SetItem(AValue, LHashListOrIndex, LLookupResult);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TryGetValue(const AKey: TKey; out AValue: TValue): Boolean;
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
  LIndex: UInt32;
begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);

  Result := LLookupResult <> LR_NIL;

  case LLookupResult of
    LR_QUEUE:
      AValue := FQueue.FItems[PtrInt(LHashListOrIndex)].Pair.Value.Pair.Value;
    LR_NIL:
      AValue := Default(TValue);
  else
    LIndex := LHashListOrIndex[LLookupResult + 1] and (Length(FItems[0]) - 1);
    AValue := FItems[LLookupResult][LIndex].Pair.Value;
  end;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.AddOrSetPair(const APair: TDictionaryPair);
begin
  AddOrSetValue(APair.Key, APair.Value);
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.AddOrSetValue(const AKey: TKey; const AValue: TValue);
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
  LLookupResult: SizeInt;
begin
  LHashListOrIndex := @LHashList[0];
  LLookupResult := Lookup(AKey, LHashListOrIndex);

  if LLookupResult = LR_NIL then
    Add(AKey, AValue)
    // more optimal version for AddOrSetValue has some bug : see Test_CuckooD2_Notification
    //begin
    //  PrepareAddingItem;
    //  DoAdd(AKey, AValue, LHashListOrIndex);
    //end
  else
    SetItem(AValue, LHashListOrIndex, LLookupResult);
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.ContainsKey(const AKey: TKey): Boolean;
var
  LHashList: array[0..TCuckooCfg.D] of UInt32;
  LHashListOrIndex: PUint32;
begin
  LHashListOrIndex := @LHashList[0];
  Result := Lookup(AKey, LHashListOrIndex) <> LR_NIL;
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.ContainsValue(const AValue: TValue): Boolean;
begin
  Result := ContainsValue(AValue, TEqualityComparer<TValue>.Default(THashFactory));
end;

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.ContainsValue(const AValue: TValue;
  const AEqualityComparer: IEqualityComparer<TValue>): Boolean;
var
  i, j: SizeInt;
  LItem: PItem;
begin
  if Length(FItems[0]) = 0 then
    Exit(False);

  for i := 0 to TCuckooCfg.D - 1 do
    for j := 0 to High(FItems[0]) do
    begin
      LItem := @FItems[i][j];
      if (LItem.Hash and UInt32.GetSignMask) = 0 then
        Continue;

      if AEqualityComparer.Equals(AValue, LItem.Pair.Value) then
        Exit(True);
    end;
  Result := False;
end;

procedure TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.GetMemoryLayout(
  const AOnGetMemoryLayoutKeyPosition: TOnGetMemoryLayoutKeyPosition);
var
  i, j, k: SizeInt;
begin
  k := 0;
  for i := 0 to TCuckooCfg.D - 1 do
    for j := 0 to High(FItems[0]) do
    begin
      if FItems[i][j].Hash and UInt32.GetSignMask <> 0 then
        AOnGetMemoryLayoutKeyPosition(Self, k);
      inc(k);
    end;
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPairEnumerator }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPairEnumerator.GetCurrent: TPair<TKey, TValue>;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Pair.Value.Pair
  else
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex][FIndex].Pair;
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TValueEnumerator }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TValueEnumerator.GetCurrent: TValue;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Pair.Value.Pair.Value
  else
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex][FIndex].Pair.Value;
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPValueEnumerator }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPValueEnumerator.GetCurrent: PValue;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := @(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Pair.Value.Pair.Value)
  else
    Result := @(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex][FIndex].Pair.Value);
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TKeyEnumerator }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TKeyEnumerator.GetCurrent: TKey;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Pair.Value.Pair.Key
  else
    Result := TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex][FIndex].Pair.Key;
end;

{ TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPKeyEnumerator }

function TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.TPKeyEnumerator.GetCurrent: PKey;
begin
  if FMainIndex = TCuckooCfg.D then
    Result := @(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FQueue.FItems[FIndex].Pair.Value.Pair.Key)
  else
    Result := @(TDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>(FDictionary).FItems[FMainIndex][FIndex].Pair.Key);
end;

{ TObjectDictionary<DICTIONARY_CONSTRAINTS> }

procedure TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.KeyNotify(
  const AKey: TKey; ACollectionNotification: TCollectionNotification);
begin
  inherited;

  if (doOwnsKeys in FOwnerships) and (ACollectionNotification = cnRemoved) then
    TObject((@AKey)^).Free;
end;

procedure TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.ValueNotify(const AValue: TValue;
  ACollectionNotification: TCollectionNotification);
begin
  inherited;

  if (doOwnsValues in FOwnerships) and (ACollectionNotification = cnRemoved) then
    TObject((@AValue)^).Free;
end;

constructor TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(
  AOwnerships: TDictionaryOwnerships);
begin
  Create(AOwnerships, 0);
end;

constructor TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(
  AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt);
begin
  inherited Create(ACapacity);

  FOwnerships := AOwnerships;
end;

constructor TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(
  AOwnerships: TDictionaryOwnerships; const AComparer: IExtendedEqualityComparer<TKey>);
begin
  inherited Create(AComparer);

  FOwnerships := AOwnerships;
end;

constructor TObjectDeamortizedDArrayCuckooMap<CUCKOO_CONSTRAINTS>.Create(
  AOwnerships: TDictionaryOwnerships; ACapacity: SizeInt; const AComparer: IExtendedEqualityComparer<TKey>);
begin
  inherited Create(ACapacity, AComparer);

  FOwnerships := AOwnerships;
end;

procedure TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.KeyNotify(
  const AKey: TKey; ACollectionNotification: TCollectionNotification);
begin
  inherited;

  if (doOwnsKeys in FOwnerships) and (ACollectionNotification = cnRemoved) then
    TObject((@AKey)^).Free;
end;

procedure TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.ValueNotify(
  const AValue: TValue; ACollectionNotification: TCollectionNotification);
begin
  inherited;

  if (doOwnsValues in FOwnerships) and (ACollectionNotification = cnRemoved) then
    TObject((@AValue)^).Free;
end;

constructor TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.Create(AOwnerships: TDictionaryOwnerships);
begin
  Create(AOwnerships, 0);
end;

constructor TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.Create(AOwnerships: TDictionaryOwnerships;
  ACapacity: SizeInt);
begin
  inherited Create(ACapacity);

  FOwnerships := AOwnerships;
end;

constructor TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.Create(AOwnerships: TDictionaryOwnerships;
  const AComparer: IEqualityComparer<TKey>);
begin
  inherited Create(AComparer);

  FOwnerships := AOwnerships;
end;

constructor TObjectOpenAddressingLP<OPEN_ADDRESSING_CONSTRAINTS>.Create(AOwnerships: TDictionaryOwnerships;
  ACapacity: SizeInt; const AComparer: IEqualityComparer<TKey>);
begin
  inherited Create(ACapacity, AComparer);

  FOwnerships := AOwnerships;
end;

{ TCustomSet<T>.TCustomSetEnumerator }

function TCustomSet<T>.TCustomSetEnumerator.DoMoveNext: boolean;
begin
  Result := FEnumerator.DoMoveNext;
end;

function TCustomSet<T>.TCustomSetEnumerator.DoGetCurrent: T;
begin
  Result := FEnumerator.DoGetCurrent;
end;

destructor TCustomSet<T>.TCustomSetEnumerator.Destroy;
begin
  FEnumerator.Free;
  Inherited;
end;

{ TCustomSet<T> }

function TCustomSet<T>.DoGetEnumerator:  System.Generics.Collections.TEnumerator<T>;
begin
  Result := GetEnumerator;
end;

constructor TCustomSet<T>.Create(ACollection: TEnumerable<T>);
var
  i: T;
begin
  Create;
  for i in ACollection do
    Add(i);
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
constructor TCustomSet<T>.Create(ACollection: TEnumerableWithPointers<T>);
var
  i: PT;
begin
  Create;
  for i in ACollection.Ptr^ do
    Add(i^);
end;
{$ENDIF}

function TCustomSet<T>.AddRange(const AValues: array of T): Boolean;
var
  i: T;
begin
  Result := True;
  for i in AValues do
    Result := Add(i) and Result;
end;

function TCustomSet<T>.AddRange(const AEnumerable: IEnumerable<T>): Boolean;
var
  i: T;
begin
  Result := True;
  for i in AEnumerable do
    Result := Add(i) and Result;
end;

function TCustomSet<T>.AddRange(AEnumerable: TEnumerable<T>): Boolean;
var
  i: T;
begin
  Result := True;
  for i in AEnumerable do
    Result := Add(i) and Result;
end;

{$IFDEF ENABLE_METHODS_WITH_TEnumerableWithPointers}
function TCustomSet<T>.AddRange(AEnumerable: TEnumerableWithPointers<T>): Boolean;
var
  i: PT;
begin
  Result := True;
  for i in AEnumerable.Ptr^ do
    Result := Add(i^) and Result;
end;
{$ENDIF}

procedure TCustomSet<T>.UnionWith(AHashSet: TCustomSet<T>);
var
  i: PT;
begin
  for i in AHashSet.Ptr^ do
    Add(i^);
end;

procedure TCustomSet<T>.IntersectWith(AHashSet: TCustomSet<T>);
var
  LList: TList<PT>;
  i: PT;
begin
  LList := TList<PT>.Create;

  for i in Ptr^ do
    if not AHashSet.Contains(i^) then
      LList.Add(i);

  for i in LList do
    Remove(i^);

  LList.Free;
end;

procedure TCustomSet<T>.ExceptWith(AHashSet: TCustomSet<T>);
var
  i: PT;
begin
  for i in AHashSet.Ptr^ do
    Remove(i^);
end;

procedure TCustomSet<T>.SymmetricExceptWith(AHashSet: TCustomSet<T>);
var
  LList: TList<PT>;
  i: PT;
begin
  LList := TList<PT>.Create;

  for i in AHashSet.Ptr^ do
    if Contains(i^) then
      LList.Add(i)
    else
      Add(i^);

  for i in LList do
    Remove(i^);

  LList.Free;
end;

{ THashSet<T>.THashSetEnumerator }

function THashSet<T>.THashSetEnumerator.GetCurrent: T;
begin
  Result := TDictionaryEnumerator(FEnumerator).GetCurrent;
end;

constructor THashSet<T>.THashSetEnumerator.Create(ASet: TCustomSet<T>);
begin
  TDictionaryEnumerator(FEnumerator) := THashSet<T>(ASet).FInternalDictionary.Keys.DoGetEnumerator;
end;

{ THashSet<T>.TPointersEnumerator }

function THashSet<T>.TPointersEnumerator.DoMoveNext: boolean;
begin
  Result := FEnumerator.MoveNext;
end;

function THashSet<T>.TPointersEnumerator.DoGetCurrent: PT;
begin
  Result := FEnumerator.Current;
end;

constructor THashSet<T>.TPointersEnumerator.Create(AHashSet: THashSet<T>);
begin
  FEnumerator := AHashSet.FInternalDictionary.Keys.Ptr^.GetEnumerator;
end;

destructor THashSet<T>.TPointersEnumerator.Destroy;
begin
  FEnumerator.Free;
  inherited;
end;

{ THashSet<T> }

procedure THashSet<T>.InternalDictionaryNotify(ASender: TObject; const AItem: T; AAction: TCollectionNotification);
begin
  FOnNotify(Self, AItem, AAction);
end;

function THashSet<T>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TPointersEnumerator.Create(Self);
end;

function THashSet<T>.GetCount: SizeInt;
begin
  Result := FInternalDictionary.Count;
end;

function THashSet<T>.GetCapacity: SizeInt;
begin
  Result := FInternalDictionary.Capacity;
end;

procedure THashSet<T>.SetCapacity(AValue: SizeInt);
begin
  FInternalDictionary.Capacity := AValue;
end;

function THashSet<T>.GetOnNotify: TCollectionNotifyEvent<T>;
begin
  Result := FInternalDictionary.OnKeyNotify;
end;

procedure THashSet<T>.SetOnNotify(AValue: TCollectionNotifyEvent<T>);
begin
  FOnNotify := AValue;
  if Assigned(AValue) then
    FInternalDictionary.OnKeyNotify := InternalDictionaryNotify
  else
    FInternalDictionary.OnKeyNotify := nil;
end;

function THashSet<T>.GetEnumerator: TCustomSetEnumerator;
begin
  Result := THashSetEnumerator.Create(Self);
end;

constructor THashSet<T>.Create;
begin
  FInternalDictionary := TOpenAddressingLP<T, TEmptyRecord>.Create;
end;

constructor THashSet<T>.Create(const AComparer: IEqualityComparer<T>);
begin
  FInternalDictionary := TOpenAddressingLP<T, TEmptyRecord>.Create(AComparer);
end;

destructor THashSet<T>.Destroy;
begin
  FInternalDictionary.Free;
  Inherited;
end;

function THashSet<T>.Add(const AValue: T): Boolean;
begin
  Result := not FInternalDictionary.ContainsKey(AValue);
  if Result then
    FInternalDictionary.Add(AValue, EmptyRecord);
end;

function THashSet<T>.Remove(const AValue: T): Boolean;
var
  LIndex: SizeInt;
begin
  LIndex := FInternalDictionary.FindBucketIndex(AValue);
  Result := LIndex >= 0;
  if Result then
    FInternalDictionary.DoRemove(LIndex, cnRemoved);
end;

function THashSet<T>.Extract(const AValue: T): T;
var
  LIndex: SizeInt;
begin
  LIndex := FInternalDictionary.FindBucketIndex(AValue);
  if LIndex < 0 then
    Exit(Default(T));

  Result := AValue;
  FInternalDictionary.DoRemove(LIndex, cnExtracted);
end;

procedure THashSet<T>.Clear;
begin
  FInternalDictionary.Clear;
end;

function THashSet<T>.Contains(const AValue: T): Boolean;
begin
  Result := FInternalDictionary.ContainsKey(AValue);
end;

procedure THashSet<T>.TrimExcess;
begin
  FInternalDictionary.TrimExcess;
end;

{ TAVLTreeNode<TREE_CONSTRAINTS, TTree> }

function TAVLTreeNode<TREE_CONSTRAINTS, TTree>.Successor: PNode;
begin
  Result:=Right;
  if Result<>nil then begin
    while (Result.Left<>nil) do Result:=Result.Left;
  end else begin
    Result:=@Self;
    while (Result.Parent<>nil) and (Result.Parent.Right=Result) do
      Result:=Result.Parent;
    Result:=Result.Parent;
  end;
end;

function TAVLTreeNode<TREE_CONSTRAINTS, TTree>.Precessor: PNode;
begin
  Result:=Left;
  if Result<>nil then begin
    while (Result.Right<>nil) do Result:=Result.Right;
  end else begin
    Result:=@Self;
    while (Result.Parent<>nil) and (Result.Parent.Left=Result) do
      Result:=Result.Parent;
    Result:=Result.Parent;
  end;
end;

function TAVLTreeNode<TREE_CONSTRAINTS, TTree>.TreeDepth: integer;
// longest WAY down. e.g. only one node => 0 !
var LeftDepth, RightDepth: integer;
begin
  if Left<>nil then
    LeftDepth:=Left.TreeDepth+1
  else
    LeftDepth:=0;
  if Right<>nil then
    RightDepth:=Right.TreeDepth+1
  else
    RightDepth:=0;
  if LeftDepth>RightDepth then
    Result:=LeftDepth
  else
    Result:=RightDepth;
end;

procedure TAVLTreeNode<TREE_CONSTRAINTS, TTree>.ConsistencyCheck(ATree: TObject);
var
  LTree: TTree absolute ATree;
  LeftDepth: SizeInt;
  RightDepth: SizeInt;
begin
  // test left child
  if Left<>nil then begin
    if Left.Parent<>@Self then
      raise EAVLTree.Create('Left.Parent<>Self');
    if LTree.Compare(Left.Data.Key,Data.Key)>0 then
      raise EAVLTree.Create('Compare(Left.Data,Data)>0');
    Left.ConsistencyCheck(LTree);
  end;
  // test right child
  if Right<>nil then begin
    if Right.Parent<>@Self then
      raise EAVLTree.Create('Right.Parent<>Self');
    if LTree.Compare(Data.Key,Right.Data.Key)>0 then
      raise EAVLTree.Create('Compare(Data,Right.Data)>0');
    Right.ConsistencyCheck(LTree);
  end;
  // test balance
  if Left<>nil then
    LeftDepth:=Left.TreeDepth+1
  else
    LeftDepth:=0;
  if Right<>nil then
    RightDepth:=Right.TreeDepth+1
  else
    RightDepth:=0;
  if Balance<>(LeftDepth-RightDepth) then
    raise EAVLTree.CreateFmt('Balance[%d]<>(RightDepth[%d]-LeftDepth[%d])', [Balance, RightDepth, LeftDepth]);
end;

function TAVLTreeNode<TREE_CONSTRAINTS, TTree>.GetCount: SizeInt;
begin
  Result:=1;
  if Assigned(Left) then Inc(Result,Left.GetCount);
  if Assigned(Right) then Inc(Result,Right.GetCount);
end;

{ TCustomTreeEnumerator<T, PNode, TTree> }

function TCustomTreeEnumerator<T, PNode, TTree>.DoGetCurrent: T;
begin
  Result := GetCurrent;
end;

constructor TCustomTreeEnumerator<T, PNode, TTree>.Create(ATree: TObject);
begin
  TObject(FTree) := ATree;
end;

{ TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, TREE_CONSTRAINTS> }

function TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, PNode, TTree>.GetCount: SizeInt;
begin
  Result := FTree.Count;
end;

function TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, PNode, TTree>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TTreePointersEnumerator.Create(FTree);
end;

constructor TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, PNode, TTree>.Create(
  ATree: TTree);
begin
  FTree := ATree;
end;

function TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, PNode, TTree>.
  DoGetEnumerator: TTreeEnumerator;
begin
  Result := TTreeEnumerator.Create(FTree);
end;

function TTreeEnumerable<TTreeEnumerator, TTreePointersEnumerator, T, PT, PNode, TTree>.ToArray: TArray<T>;
begin
  Result := ToArrayImpl(FTree.Count);
end;

{ TAVLTreeEnumerator<T, PNode, TTree> }

function TAVLTreeEnumerator<T, PNode, TTree>.DoMoveNext: Boolean;
begin
  if FLowToHigh then begin
    if FCurrent<>nil then
      FCurrent:=FCurrent.Successor
    else
      FCurrent:=FTree.FindLowest;
  end else begin
    if FCurrent<>nil then
      FCurrent:=FCurrent.Precessor
    else
      FCurrent:=FTree.FindHighest;
  end;
  Result:=FCurrent<>nil;
end;

constructor TAVLTreeEnumerator<T, PNode, TTree>.Create(ATree: TObject; ALowToHigh: boolean);
begin
  inherited Create(ATree);
  FLowToHigh:=aLowToHigh;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TPairEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TPairEnumerator.GetCurrent: TTreePair;
begin
  Result := TTreePair((@FCurrent.Data)^);
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TNodeEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TNodeEnumerator.GetCurrent: PNode;
begin
  Result := FCurrent;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TKeyEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TKeyEnumerator.GetCurrent: TKey;
begin
  Result := FCurrent.Key;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TPKeyEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TPKeyEnumerator.GetCurrent: PKey;
begin
  Result := @FCurrent.Data.Key;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TValueEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TValueEnumerator.GetCurrent: TValue;
begin
  Result := FCurrent.Value;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS>.TValueEnumerator }

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.TPValueEnumerator.GetCurrent: PValue;
begin
  Result := @FCurrent.Data.Value;
end;

{ TCustomAVLTreeMap<TREE_CONSTRAINTS> }

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.NodeAdded(ANode: PNode);
begin
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DeletingNode(ANode: PNode; AOrigin: boolean);
begin
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DoRemove(ANode: PNode;
  ACollectionNotification: TCollectionNotification; ADispose: boolean);
begin
  if ANode=nil then
    raise EArgumentNilException.CreateRes(@SArgumentNilNode);

  if (ANode.Left = nil) or (ANode.Right = nil) then
    DeletingNode(ANode, true);

  InternalDelete(ANode);

  Dec(FCount);
  NodeNotify(ANode, ACollectionNotification, ADispose);

  if ADispose then
    Dispose(ANode);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DisposeAllNodes(ANode: PNode);
begin
  if ANode.Left<>nil then
    DisposeAllNodes(ANode.Left);
  if ANode.Right<>nil then
    DisposeAllNodes(ANode.Right);

  NodeNotify(ANode, cnRemoved, true);
  Dispose(ANode);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Compare(const ALeft, ARight: TKey): Integer; inline;
begin
  Result := FComparer.Compare(ALeft, ARight);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.FindPredecessor(ANode: PNode): PNode;
begin
  if ANode <> nil then
  begin
    if ANode.Left <> nil then
    begin
      ANode := ANode.Left;
      while ANode.Right <> nil do ANode := ANode.Right;
    end
    else
    repeat
      Result := ANode;
      ANode := ANode.Parent;
    until (ANode = nil) or (ANode.Right = Result);
  end;
  Result := ANode;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.FindInsertNode(ANode: PNode; out AInsertNode: PNode): Integer;
begin
  AInsertNode := FRoot;
  if AInsertNode = nil then // first item in tree
    Exit(0);

  repeat
    Result := Compare(ANode.Key,AInsertNode.Key);
    if Result < 0 then
    begin
      Result:=-1;
      if AInsertNode.Left = nil then
        Exit;
      AInsertNode := AInsertNode.Left;
    end
    else
    begin
      if Result > 0 then
        Result:=1;
      if AInsertNode.Right = nil then
        Exit;
      AInsertNode := AInsertNode.Right;
      if Result = 0 then
        Break;
    end;
  until false;

  // for equal items (when item already exist) we need to keep 0 result
  while true do
    if Compare(ANode.Key,AInsertNode.Key) < 0 then
    begin
      if AInsertNode.Left = nil then
        Exit;
      AInsertNode := AInsertNode.Left;
    end
    else
    begin
      if AInsertNode.Right = nil then
        Exit;
      AInsertNode := AInsertNode.Right;
    end;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.RotateRightRight(ANode: PNode);
var
  LNode, LParent: PNode;
begin
  LNode := ANode.Right;
  LParent := ANode.Parent;

  ANode.Right := LNode.Left;
  if ANode.Right <> nil then
    ANode.Right.Parent := ANode;

  LNode.Left := ANode;
  LNode.Parent := LParent;
  ANode.Parent := LNode;

  if LParent <> nil then
  begin
    if LParent.Left = ANode then
      LParent.Left := LNode
    else
      LParent.Right := LNode;
  end
  else
    FRoot := LNode;

  if LNode.Balance = -1 then
  begin
    ANode.Balance := 0;
    LNode.Balance := 0;
  end
  else
  begin
    ANode.Balance := -1;
    LNode.Balance := 1;
  end
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.RotateLeftLeft(ANode: PNode);
var
  LNode, LParent: PNode;
begin
  LNode := ANode.Left;
  LParent := ANode.Parent;

  ANode.Left := LNode.Right;
  if ANode.Left <> nil then
    ANode.Left.Parent := ANode;

  LNode.Right := ANode;
  LNode.Parent := LParent;
  ANode.Parent := LNode;

  if LParent <> nil then
  begin
    if LParent.Left = ANode then
      LParent.Left := LNode
    else
      LParent.Right := LNode;
  end
  else
    FRoot := LNode;

  if LNode.Balance = 1 then
  begin
    ANode.Balance := 0;
    LNode.Balance := 0;
  end
  else
  begin
    ANode.Balance := 1;
    LNode.Balance := -1;
  end
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.RotateRightLeft(ANode: PNode);
var
  LRight, LLeft, LParent: PNode;
begin
  LRight := ANode.Right;
  LLeft := LRight.Left;
  LParent := ANode.Parent;

  LRight.Left := LLeft.Right;
  if LRight.Left <> nil then
    LRight.Left.Parent := LRight;

  ANode.Right := LLeft.Left;
  if ANode.Right <> nil then
    ANode.Right.Parent := ANode;

  LLeft.Left := ANode;
  LLeft.Right := LRight;
  ANode.Parent := LLeft;
  LRight.Parent := LLeft;

  LLeft.Parent := LParent;

  if LParent <> nil then
  begin
    if LParent.Left = ANode then
      LParent.Left := LLeft
    else
      LParent.Right := LLeft;
  end
  else
    FRoot := LLeft;

  if LLeft.Balance = -1 then
    ANode.Balance := 1
  else
    ANode.Balance := 0;

  if LLeft.Balance = 1 then
    LRight.Balance := -1
  else
    LRight.Balance := 0;

  LLeft.Balance := 0;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.RotateLeftRight(ANode: PNode);
var
  LLeft, LRight, LParent: PNode;
begin
  LLeft := ANode.Left;
  LRight := LLeft.Right;
  LParent := ANode.Parent;

  LLeft.Right := LRight.Left;
  if LLeft.Right <> nil then
    LLeft.Right.Parent := LLeft;

  ANode.Left := LRight.Right;
  if ANode.Left <> nil then
    ANode.Left.Parent := ANode;

  LRight.Right := ANode;
  LRight.Left := LLeft;
  ANode.Parent := LRight;
  LLeft.Parent := LRight;

  LRight.Parent := LParent;

  if LParent <> nil then
  begin
    if LParent.Left = ANode then
      LParent.Left := LRight
    else
      LParent.Right := LRight;
  end
  else
    FRoot := LRight;

  if LRight.Balance =  1 then
    ANode.Balance := -1
  else
    ANode.Balance := 0;
  if LRight.Balance = -1 then
    LLeft.Balance :=  1
  else
    LLeft.Balance := 0;

  LRight.Balance := 0;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.KeyNotify(const AKey: TKey; ACollectionNotification: TCollectionNotification);
begin
  if Assigned(FOnKeyNotify) then
    FOnKeyNotify(Self, AKey, ACollectionNotification);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.ValueNotify(const AValue: TValue; ACollectionNotification: TCollectionNotification);
begin
  if Assigned(FOnValueNotify) then
    FOnValueNotify(Self, AValue, ACollectionNotification);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.NodeNotify(ANode: PNode; ACollectionNotification: TCollectionNotification; ADispose: boolean);
begin
  if Assigned(FOnNodeNotify) then
    FOnNodeNotify(Self, ANode, ACollectionNotification, ADispose);
  KeyNotify(ANode.Key, ACollectionNotification);
  ValueNotify(ANode.Value, ACollectionNotification);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.SetValue(var AValue: TValue; const ANewValue: TValue);
var
  LOldValue: TValue;
begin
  LOldValue := AValue;
  AValue := ANewValue;

  ValueNotify(LOldValue, cnRemoved);
  ValueNotify(ANewValue, cnAdded);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.WriteStr(AStream: TStream; const AText: string);
begin
  if AText='' then exit;
  AStream.Write(AText[1],Length(AText));
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.GetNodeCollection: TNodeCollection;
begin
  if not Assigned(FNodes) then
    FNodes := TNodeCollection.Create(TTree(Self));
  Result := FNodes;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.InternalAdd(ANode, AParent: PNode);
begin
  Inc(FCount);

  ANode.Parent := AParent;
  NodeAdded(ANode);

  if AParent=nil then
  begin
    FRoot := ANode;
    Exit;
  end;

  // balance after insert

  if AParent.Balance<>0 then
    AParent.Balance := 0
  else
  begin
    if AParent.Left = ANode then
      AParent.Balance := 1
    else
      AParent.Balance := -1;

    ANode := AParent.Parent;

    while ANode <> nil do
    begin
      if ANode.Balance<>0 then
      begin
        if ANode.Balance = 1 then
        begin
          if ANode.Right = AParent then
            ANode.Balance := 0
          else if AParent.Balance = -1 then
            RotateLeftRight(ANode)
          else
            RotateLeftLeft(ANode);
        end
        else
        begin
          if ANode.Left = AParent then
            ANode.Balance := 0
          else if AParent^.Balance = 1 then
            RotateRightLeft(ANode)
          else
            RotateRightRight(ANode);
        end;
        Break;
      end;

      if ANode.Left = AParent then
        ANode.Balance := 1
      else
        ANode.Balance := -1;

      AParent := ANode;
      ANode := ANode.Parent;
    end;
  end;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.InternalAdd(ANode: PNode; ADispisable: boolean): PNode;
var
  LParent: PNode;
begin
  Result := ANode;
  case FindInsertNode(ANode, LParent) of
    -1: LParent.Left := ANode;
    0:
      if Assigned(LParent) then
        case FDuplicates of
          dupAccept: LParent.Right := ANode;
          dupIgnore:
            begin
              LParent.Right := nil;
              if ADispisable then
                Dispose(ANode);
              Exit(LParent);
            end;
          dupError:
            begin
              LParent.Right := nil;
              if ADispisable then
                Dispose(ANode);
              Result := nil;
              raise EListError.Create(SCollectionDuplicate);
            end;
        end;
    1: LParent.Right := ANode;
  end;

  InternalAdd(ANode, LParent);
  NodeNotify(ANode, cnAdded, false);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.InternalDelete(ANode: PNode);
var
  t, y, z: PNode;
  LNest: boolean;
begin
  if (ANode.Left <> nil) and (ANode.Right <> nil) then
  begin
    y := FindPredecessor(ANode);
    y.Info := ANode.Info;
    DeletingNode(y, false);
    InternalDelete(y);
    LNest := false;
  end
  else
  begin
    if ANode.Left <> nil then
    begin
      y := ANode.Left;
      ANode.Left := nil;
    end
    else
    begin
      y := ANode.Right;
      ANode.Right := nil;
    end;
    ANode.Balance := 0;
    LNest  := true;
  end;

  if y <> nil then
  begin
    y.Parent := ANode.Parent;
    y.Left  := ANode.Left;
    if y.Left <> nil then
      y.Left.Parent := y;
    y.Right := ANode.Right;
    if y.Right <> nil then
      y.Right.Parent := y;
    y.Balance := ANode.Balance;
  end;

  if ANode.Parent <> nil then
  begin
    if ANode.Parent.Left = ANode then
      ANode.Parent.Left := y
    else
      ANode.Parent.Right := y;
  end
  else
    FRoot := y;

  if LNest then
  begin
    z := y;
    y := ANode.Parent;
    while y <> nil do
    begin
      if y.Balance = 0 then
      begin
        if y.Left = z then
          y.Balance := -1
        else
          y.Balance := 1;
        break;
      end
      else
      begin
        if ((y.Balance = 1) and (y.Left = z)) or ((y.Balance = -1) and (y.Right = z)) then
        begin
          y.Balance := 0;
          z := y;
          y := y.Parent;
        end
        else
        begin
          if y.Left = z then
            t := y.Right
          else
            t := y.Left;
          if t.Balance = 0 then
          begin
            if y.Balance = 1 then
              RotateLeftLeft(y)
            else
              RotateRightRight(y);
            break;
          end
          else if y.Balance = t.Balance then
          begin
            if y.Balance = 1 then
              RotateLeftLeft(y)
            else
              RotateRightRight(y);
            z := t;
            y := t.Parent;
          end
          else
          begin
            if y.Balance = 1 then
              RotateLeftRight(y)
            else
              RotateRightLeft(y);
            z := y.Parent;
            y := z.Parent;
          end
        end
      end
    end
  end;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.GetKeys: TKeyCollection;
begin
  if not Assigned(FKeys) then
    FKeys := TKeyCollection.Create(TTree(Self));
  Result := TKeyCollection(FKeys);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.GetValues: TValueCollection;
begin
  if not Assigned(FValues) then
    FValues := TValueCollection.Create(TTree(Self));
  Result := TValueCollection(FValues);
end;


function TCustomAVLTreeMap<TREE_CONSTRAINTS>.GetItem(const AKey: TKey): TValue;

var
  LNode: PNode;
  // Need to differentiate with TValue template type...
  D : Rtti.TValue;
  K : TKey;

begin
  LNode := Find(AKey);
  if not Assigned(LNode) then
    begin
      K:=aKey;
Rtti.TValue.Make(@K,TypeInfo(TKey),D);
      raise EAVLTree.CreateFmt(SDictionaryKeyNNNDoesNotExist,[D.ToString]);
    end;
  result := LNode.Value;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.SetItem(const AKey: TKey; const AValue: TValue);
begin
  Find(AKey).Value := AValue;
end;

constructor TCustomAVLTreeMap<TREE_CONSTRAINTS>.Create;
begin
  FComparer := TComparer<TKey>.Default;
end;

constructor TCustomAVLTreeMap<TREE_CONSTRAINTS>.Create(const AComparer: IComparer<TKey>);
begin
  FComparer := AComparer;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.NewNode: PNode;
begin
  Result := AllocMem(SizeOf(TNode));
  Initialize(Result^);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.NewNodeArray(ACount: SizeInt): PNode;
begin
  Result := AllocMem(ACount * SizeOf(TNode));
  Initialize(Result^, ACount);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.NewNodeArray(out AArray: TArray<PNode>; ACount: SizeInt);
var
  i: Integer;
begin
  SetLength(AArray, ACount);
  for i := 0 to ACount-1 do
    AArray[i] := NewNode;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DisposeNode(ANode: PNode);
begin
  Dispose(ANode);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DisposeNodeArray(ANode: PNode; ACount: SizeInt);
begin
  Finalize(ANode^, ACount);
  FreeMem(ANode);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.DisposeNodeArray(var AArray: TArray<PNode>);
var
  i: Integer;
begin
  for i := 0 to High(AArray) do
    Dispose(AArray[i]);
  AArray := nil;
end;

destructor TCustomAVLTreeMap<TREE_CONSTRAINTS>.Destroy;
begin
  FKeys.Free;
  FValues.Free;
  FNodes.Free;
  Clear;
  Inherited;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.AddNode(ANode: PNode): boolean;
begin
  Result := ANode=InternalAdd(ANode, false);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Add(const APair: TTreePair): PNode;
begin
  Result := NewNode;
  Result.Data.Key := APair.Key;
  Result.Data.Value := APair.Value;
  Result := InternalAdd(Result, true);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Add(const AKey: TKey; const AValue: TValue): PNode;
begin
  Result := NewNode;
  Result.Data.Key := AKey;
  Result.Data.Value := AValue;
  Result := InternalAdd(Result, true);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Remove(const AKey: TKey; ADisposeNode: boolean): boolean;
var
  LNode: PNode;
begin
  LNode:=Find(AKey);
  if LNode<>nil then begin
    Delete(LNode, ADisposeNode);
    Result:=true;
  end else
    Result:=false;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ExtractPair(const AKey: TKey; ADisposeNode: boolean): TTreePair;
var
  LNode: PNode;
begin
  LNode:=Find(AKey);
  if LNode<>nil then
  begin
    Result.Key := AKey;
    Result.Value := LNode.Value;
    DoRemove(LNode, cnExtracted, ADisposeNode);
  end else
    Result := Default(TTreePair);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ExtractPair(const ANode: PNode; ADispose: boolean = true): TTreePair;
begin
  Result.Key := ANode.Key;
  Result.Value := ANode.Value;
  DoRemove(ANode, cnExtracted, ADispose);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Extract(const AKey: TKey; ADisposeNode: boolean): PNode;
begin
  Result:=Find(AKey);
  if Result<>nil then
  begin
    DoRemove(Result, cnExtracted, false);
    if ADisposeNode then
      Result := nil;
  end;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ExtractNode(ANode: PNode; ADispose: boolean): PNode;
begin
  DoRemove(ANode, cnExtracted, ADispose);
  if ADispose then
    Result := nil
  else
    Result := ANode;
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.Delete(ANode: PNode; ADispose: boolean);
begin
  DoRemove(ANode, cnRemoved, ADispose);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.Clear(ADisposeNodes: Boolean);
begin
  if (FRoot<>nil) and ADisposeNodes then
    DisposeAllNodes(FRoot);
  fRoot:=nil;
  FCount:=0;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.GetEnumerator: TPairEnumerator;
begin
  Result := TPairEnumerator.Create(Self, true);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.FindLowest: PNode;
begin
  Result:=FRoot;
  if Result<>nil then
    while Result.Left<>nil do Result:=Result.Left;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.FindHighest: PNode;
begin
  Result:=FRoot;
  if Result<>nil then
    while Result.Right<>nil do Result:=Result.Right;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.Find(const AKey: TKey): PNode;
var
  LComp: SizeInt;
begin
  Result:=FRoot;
  while (Result<>nil) do
  begin
    LComp:=Compare(AKey,Result.Key);
    if LComp=0 then
      Exit;
    if LComp<0 then
      Result:=Result.Left
    else
      Result:=Result.Right
  end;
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ContainsKey(const AKey: TKey; out ANode: PNode): boolean;
begin
  ANode := Find(AKey);
  Result := Assigned(ANode);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ContainsKey(const AKey: TKey): boolean; overload; inline;
begin
  Result := Assigned(Find(AKey));
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.ConsistencyCheck;
var
  RealCount: SizeInt;
begin
  RealCount:=0;
  if FRoot<>nil then begin
    FRoot.ConsistencyCheck(Self);
    RealCount:=FRoot.GetCount;
  end;
  if Count<>RealCount then
    raise EAVLTree.Create('Count<>RealCount');
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.WriteTreeNode(AStream: TStream; ANode: PNode);
var
  b: String;
  IsLeft: boolean;
  LParent: PNode;
  WasLeft: Boolean;
begin
  if ANode=nil then exit;
  WriteTreeNode(AStream, ANode.Right);
  LParent:=ANode;
  WasLeft:=false;
  b:='';
  while LParent<>nil do begin
    if LParent.Parent=nil then begin
      if LParent=ANode then
        b:='--'+b
      else
        b:='  '+b;
      break;
    end;
    IsLeft:=LParent.Parent.Left=LParent;
    if LParent=ANode then begin
      if IsLeft then
        b:='\-'
      else
        b:='/-';
    end else begin
      if WasLeft=IsLeft then
        b:='  '+b
      else
        b:='| '+b;
    end;
    WasLeft:=IsLeft;
    LParent:=LParent.Parent;
  end;
  b:=b+NodeToReportStr(ANode)+LineEnding;
  WriteStr(AStream, b);
  WriteTreeNode(AStream, ANode.Left);
end;

procedure TCustomAVLTreeMap<TREE_CONSTRAINTS>.WriteReportToStream(AStream: TStream);
begin
  WriteStr(AStream, '-Start-of-AVL-Tree-------------------'+LineEnding);
  WriteTreeNode(AStream, fRoot);
  WriteStr(AStream, '-End-Of-AVL-Tree---------------------'+LineEnding);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.NodeToReportStr(ANode: PNode): string;
begin
  Result:=Format(' Self=%p  Parent=%p  Balance=%d', [ANode, ANode.Parent, ANode.Balance]);
end;

function TCustomAVLTreeMap<TREE_CONSTRAINTS>.ReportAsString: string;
var ms: TMemoryStream;
begin
  Result:='';
  ms:=TMemoryStream.Create;
  try
    WriteReportToStream(ms);
    ms.Position:=0;
    SetLength(Result,ms.Size);
    if Result<>'' then
      ms.Read(Result[1],length(Result));
  finally
    ms.Free;
  end;
end;

{ TIndexedAVLTreeMap<TKey, TValue> }

procedure TIndexedAVLTreeMap<TKey, TValue>.RotateRightRight(ANode: PNode);
var
  LOldRight: PNode;
begin
  LOldRight:=ANode.Right;
  inherited;
  Inc(LOldRight.Data.Info, (1 + ANode.Data.Info));
end;

procedure TIndexedAVLTreeMap<TKey, TValue>.RotateLeftLeft(ANode: PNode);
var
  LOldLeft: PNode;
begin
  LOldLeft:=ANode.Left;
  inherited;
  Dec(ANode.Data.Info, (1 + LOldLeft.Data.Info));
end;

procedure TIndexedAVLTreeMap<TKey, TValue>.RotateRightLeft(ANode: PNode);
var
  LB, LC: PNode;
begin
  LB := ANode.Right;
  LC := LB.Left;
  inherited;
  Dec(LB.Data.Info, 1+LC.Info);
  Inc(LC.Data.Info, 1+ANode.Info);
end;

procedure TIndexedAVLTreeMap<TKey, TValue>.RotateLeftRight(ANode: PNode);
var
  LB, LC: PNode;
begin
  LB := ANode.Left;
  LC := LB.Right;
  inherited;
  Inc(LC.Data.Info, 1+LB.Info);
  Dec(ANode.Data.Info, 1+LC.Info);
end;


procedure TIndexedAVLTreeMap<TKey, TValue>.NodeAdded(ANode: PNode);
var
  LParent, LNode: PNode;
begin
  FLastNode := nil;
  LNode := ANode;
  repeat
    LParent:=LNode.Parent;
    if (LParent=nil) then break;
    if LParent.Left=LNode then
      Inc(LParent.Data.Info);
    LNode:=LParent;
  until false;
end;

procedure TIndexedAVLTreeMap<TKey, TValue>.DeletingNode(ANode: PNode; AOrigin: boolean);
var
  LParent: PNode;
begin
  if not AOrigin then
    Dec(ANode.Data.Info);
  FLastNode := nil;
  repeat
    LParent:=ANode.Parent;
    if (LParent=nil) then exit;
    if LParent.Left=ANode then
      Dec(LParent.Data.Info);
    ANode:=LParent;
  until false;
end;

function TIndexedAVLTreeMap<TKey, TValue>.GetNodeAtIndex(AIndex: SizeInt): PNode;
begin
  if (AIndex<0) or (AIndex>=Count) then
    raise EIndexedAVLTree.CreateFmt('TIndexedAVLTree: AIndex %d out of bounds 0..%d', [AIndex, Count]);

  if FLastNode<>nil then begin
    if AIndex=FLastIndex then
      Exit(FLastNode)
    else if AIndex=FLastIndex+1 then begin
      FLastIndex:=AIndex;
      FLastNode:=FLastNode.Successor;
      Exit(FLastNode);
    end else if AIndex=FLastIndex-1 then begin
      FLastIndex:=AIndex;
      FLastNode:=FLastNode.Precessor;
      Exit(FLastNode);
    end;
  end;

  FLastIndex:=AIndex;
  Result:=FRoot;
  repeat
    if Result.Info>AIndex then
      Result:=Result.Left
    else if Result.Info=AIndex then begin
      FLastNode:=Result;
      Exit;
    end
    else begin
      Dec(AIndex, Result.Info+1);
      Result:=Result.Right;
    end;
  until false;
end;

function TIndexedAVLTreeMap<TKey, TValue>.NodeToIndex(ANode: PNode): SizeInt;
var
  LNode: PNode;
  LParent: PNode;
begin
  if ANode=nil then
    Exit(-1);

  if FLastNode=ANode then
    Exit(FLastIndex);

  LNode:=ANode;
  Result:=LNode.Info;
  repeat
    LParent:=LNode.Parent;
    if LParent=nil then break;
    if LParent.Right=LNode then
      inc(Result,LParent.Info+1);
    LNode:=LParent;
  until false;

  FLastNode:=ANode;
  FLastIndex:=Result;
end;

procedure TIndexedAVLTreeMap<TKey, TValue>.ConsistencyCheck;
var
  LNode: PNode;
  i: SizeInt;
  LeftCount: SizeInt = 0;
begin
  inherited ConsistencyCheck;
  i:=0;
  for LNode in Self.Nodes do
  begin
    if LNode.Left<>nil then
      LeftCount:=LNode.Left.GetCount
    else
      LeftCount:=0;

    if LNode.Info<>LeftCount then
      raise EIndexedAVLTree.CreateFmt('LNode.LeftCount=%d<>%d',[LNode.Info,LeftCount]);

    if GetNodeAtIndex(i)<>LNode then
      raise EIndexedAVLTree.CreateFmt('GetNodeAtIndex(%d)<>%P',[i,LNode]);
    FLastNode:=nil;
    if GetNodeAtIndex(i)<>LNode then
      raise EIndexedAVLTree.CreateFmt('GetNodeAtIndex(%d)<>%P',[i,LNode]);

    if NodeToIndex(LNode)<>i then
      raise EIndexedAVLTree.CreateFmt('NodeToIndex(%P)<>%d',[LNode,i]);
    FLastNode:=nil;
    if NodeToIndex(LNode)<>i then
      raise EIndexedAVLTree.CreateFmt('NodeToIndex(%P)<>%d',[LNode,i]);

    inc(i);
  end;
end;

function TIndexedAVLTreeMap<TKey, TValue>.NodeToReportStr(ANode: PNode): string;
begin
  Result:=Format(' Self=%p  Parent=%p  Balance=%d Idx=%d Info=%d',
             [ANode,ANode.Parent, ANode.Balance, NodeToIndex(ANode), ANode.Info]);
end;

{ TAVLTree<T> }

function TAVLTree<T>.Add(const AValue: T): PNode;
begin
  Result := inherited Add(AValue, EmptyRecord);
end;

function TAVLTree<T>.AddNode(ANode: PNode): boolean;
begin
  Result := inherited AddNode(ANode);
end;

{ TIndexedAVLTree<T> }

function TIndexedAVLTree<T>.Add(const AValue: T): PNode;
begin
  Result := inherited Add(AValue, EmptyRecord);
end;

function TIndexedAVLTree<T>.AddNode(ANode: PNode): boolean;
begin
  Result := inherited AddNode(ANode);
end;

{ TSortedSet<T>.TSortedSetEnumerator }

function TSortedSet<T>.TSortedSetEnumerator.GetCurrent: T;
begin
  Result := TTreeEnumerator(FEnumerator).GetCurrent;
end;

constructor TSortedSet<T>.TSortedSetEnumerator.Create(ASet: TCustomSet<T>);
begin
  TTreeEnumerator(FEnumerator) := TSortedSet<T>(ASet).FInternalTree.Keys.DoGetEnumerator;
end;

{ TSortedSet<T>.TPointersEnumerator }

function TSortedSet<T>.TPointersEnumerator.DoMoveNext: boolean;
begin
  Result := FEnumerator.MoveNext;
end;

function TSortedSet<T>.TPointersEnumerator.DoGetCurrent: PT;
begin
  Result := FEnumerator.Current;
end;

constructor TSortedSet<T>.TPointersEnumerator.Create(ASortedSet: TSortedSet<T>);
begin
  FEnumerator := ASortedSet.FInternalTree.Keys.Ptr^.GetEnumerator;
end;

destructor TSortedSet<T>.TPointersEnumerator.Destroy;
begin
  FEnumerator.Free;
  inherited;
end;

{ TSortedSet<T> }

procedure TSortedSet<T>.InternalAVLTreeNotify(ASender: TObject; const AItem: T; AAction: TCollectionNotification);
begin
  FOnNotify(Self, AItem, AAction);
end;

function TSortedSet<T>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TPointersEnumerator.Create(Self);
end;

function TSortedSet<T>.GetCount: SizeInt;
begin
  Result := FInternalTree.Count;
end;

function TSortedSet<T>.GetCapacity: SizeInt;
begin
  Result := FInternalTree.Count;
end;

procedure TSortedSet<T>.SetCapacity(AValue: SizeInt);
begin
end;

function TSortedSet<T>.GetOnNotify: TCollectionNotifyEvent<T>;
begin
  Result := FInternalTree.OnKeyNotify;
end;

procedure TSortedSet<T>.SetOnNotify(AValue: TCollectionNotifyEvent<T>);
begin
  FOnNotify := AValue;
  if Assigned(AValue) then
    FInternalTree.OnKeyNotify := InternalAVLTreeNotify
  else
    FInternalTree.OnKeyNotify := nil;
end;

function TSortedSet<T>.GetEnumerator: TCustomSetEnumerator;
begin
  Result := TSortedSetEnumerator.Create(Self);
end;

constructor TSortedSet<T>.Create;
begin
  FInternalTree := TAVLTree<T>.Create;
end;

constructor TSortedSet<T>.Create(const AComparer: IComparer<T>);
begin
  FInternalTree := TAVLTree<T>.Create(AComparer);
end;

destructor TSortedSet<T>.Destroy;
begin
  FInternalTree.Free;
  Inherited;
end;

function TSortedSet<T>.Add(const AValue: T): Boolean;
var
  LNodePtr, LParent: TAVLTree<T>.PNode;
  LNode: TAVLTree<T>.TNode;
  LCompare: Integer;
begin
  LNode.Data.Key := AValue;

  LCompare := FInternalTree.FindInsertNode(@LNode, LParent);

  Result := not((LCompare=0) and Assigned(LParent));
  if not Result then
    Exit;

  LNodePtr := FInternalTree.NewNode;
  LNodePtr^.Data.Key := AValue;

  case LCompare of
    -1: LParent.Left := LNodePtr;
    1: LParent.Right := LNodePtr;
  end;

  FInternalTree.InternalAdd(LNodePtr, LParent);
  FInternalTree.NodeNotify(LNodePtr, cnAdded, false);
end;

function TSortedSet<T>.Remove(const AValue: T): Boolean;
var
  LNode: TAVLTree<T>.PNode;
begin
  LNode := FInternalTree.Find(AValue);
  Result := Assigned(LNode);
  if Result then
    FInternalTree.Delete(LNode);
end;

function TSortedSet<T>.Extract(const AValue: T): T;
var
  LNode: TAVLTree<T>.PNode;
begin
  LNode := FInternalTree.Find(AValue);
  if not Assigned(LNode) then
    Exit(Default(T));

  Result := FInternalTree.ExtractPair(LNode).Key;
end;

procedure TSortedSet<T>.Clear;
begin
  FInternalTree.Clear;
end;

function TSortedSet<T>.Contains(const AValue: T): Boolean;
begin
  Result := FInternalTree.ContainsKey(AValue);
end;

procedure TSortedSet<T>.TrimExcess;
begin
end;

{ TSortedHashSet<T>.TSortedHashSetEqualityComparer }

function TSortedHashSet<T>.TSortedHashSetEqualityComparer.Equals(const ALeft, ARight: PT): Boolean;
begin
  if Assigned(FComparer) then
    Result := FComparer.Compare(ALeft^, ARight^) = 0
  else
    Result := FEqualityComparer.Equals(ALeft^, ARight^);
end;

function TSortedHashSet<T>.TSortedHashSetEqualityComparer.GetHashCode(const AValue: PT): Integer;
begin
  Result := FEqualityComparer.GetHashCode(AValue^);
end;

constructor TSortedHashSet<T>.TSortedHashSetEqualityComparer.Create(const AComparer: IComparer<T>);
begin
  FComparer := AComparer;
  FEqualityComparer := TEqualityComparer<T>.Default;
end;

constructor TSortedHashSet<T>.TSortedHashSetEqualityComparer.Create(const AEqualityComparer: IEqualityComparer<T>);
begin
  FEqualityComparer := AEqualityComparer;
end;

constructor TSortedHashSet<T>.TSortedHashSetEqualityComparer.Create(const AComparer: IComparer<T>; const AEqualityComparer: IEqualityComparer<T>);
begin
  FComparer := AComparer;
  FEqualityComparer := AEqualityComparer;
end;

{ TSortedHashSet<T>.TSortedHashSetEnumerator }

function TSortedHashSet<T>.TSortedHashSetEnumerator.GetCurrent: T;
begin
  Result := TTreeEnumerator(FEnumerator).Current;
end;

constructor TSortedHashSet<T>.TSortedHashSetEnumerator.Create(ASet: TCustomSet<T>);
begin
  FEnumerator := TSortedHashSet<T>(ASet).FInternalTree.Keys.GetEnumerator;
end;

{ TSortedHashSet<T>.TPointersEnumerator }

function TSortedHashSet<T>.TPointersEnumerator.DoMoveNext: boolean;
begin
  Result := FEnumerator.MoveNext;
end;

function TSortedHashSet<T>.TPointersEnumerator.DoGetCurrent: PT;
begin
  Result := FEnumerator.Current;
end;

constructor TSortedHashSet<T>.TPointersEnumerator.Create(ASortedHashSet: TSortedHashSet<T>);
begin
  FEnumerator := ASortedHashSet.FInternalTree.Keys.Ptr^.GetEnumerator;
end;

destructor TSortedHashSet<T>.TPointersEnumerator.Destroy;
begin
  FEnumerator.Free;
  inherited;
end;

{ TSortedHashSet<T> }

procedure TSortedHashSet<T>.InternalDictionaryNotify(ASender: TObject; const AItem: PT; AAction: TCollectionNotification);
begin
  FOnNotify(Self, AItem^, AAction);
end;

function TSortedHashSet<T>.GetPtrEnumerator: TEnumerator<PT>;
begin
  Result := TPointersEnumerator.Create(Self);
end;

function TSortedHashSet<T>.DoGetEnumerator: TEnumerator<T>;
begin
  Result := GetEnumerator;
end;

function TSortedHashSet<T>.GetCount: SizeInt;
begin
  Result := FInternalDictionary.Count;
end;

function TSortedHashSet<T>.GetCapacity: SizeInt;
begin
  Result := FInternalDictionary.Capacity;
end;

procedure TSortedHashSet<T>.SetCapacity(AValue: SizeInt);
begin
  FInternalDictionary.Capacity := AValue;
end;

function TSortedHashSet<T>.GetOnNotify: TCollectionNotifyEvent<T>;
begin
  Result := FInternalTree.OnKeyNotify;
end;

procedure TSortedHashSet<T>.SetOnNotify(AValue: TCollectionNotifyEvent<T>);
begin
  FOnNotify := AValue;
  if Assigned(AValue) then
    FInternalDictionary.OnKeyNotify := InternalDictionaryNotify
  else
    FInternalDictionary.OnKeyNotify := nil;
end;

function TSortedHashSet<T>.GetEnumerator: TCustomSetEnumerator;
begin
  Result := TSortedHashSetEnumerator.Create(Self);
end;

function TSortedHashSet<T>.Add(const AValue: T): Boolean;
var
  LNode: TAVLTree<T>.PNode;
begin
  Result := not FInternalDictionary.ContainsKey(@AValue);
  if Result then
  begin
    LNode := FInternalTree.Add(AValue);
    FInternalDictionary.Add(@LNode.Data.Key, EmptyRecord);
  end;
end;

function TSortedHashSet<T>.Remove(const AValue: T): Boolean;
var
  LIndex: SizeInt;
begin
  LIndex := FInternalDictionary.FindBucketIndex(@AValue);
  Result := LIndex >= 0;
  if Result then
  begin
    FInternalDictionary.DoRemove(LIndex, cnRemoved);
    FInternalTree.Remove(AValue);
  end;
end;

function TSortedHashSet<T>.Extract(const AValue: T): T;
var
  LIndex: SizeInt;
begin
  LIndex := FInternalDictionary.FindBucketIndex(@AValue);
  if LIndex >= 0 then
  begin
    FInternalDictionary.DoRemove(LIndex, cnExtracted);
    FInternalTree.Remove(AValue);
    Result := AValue;
  end else
    Result := Default(T);
end;

procedure TSortedHashSet<T>.Clear;
begin
  FInternalDictionary.Clear;
  FInternalTree.Clear;
end;

function TSortedHashSet<T>.Contains(const AValue: T): Boolean;
begin
  Result := FInternalDictionary.ContainsKey(@AValue);
end;

constructor TSortedHashSet<T>.Create;
begin
  FInternalTree := TAVLTree<T>.Create;
  FInternalDictionary := TOpenAddressingLP<PT, TEmptyRecord>.Create(TSortedHashSetEqualityComparer.Create(TEqualityComparer<T>.Default));
end;

constructor TSortedHashSet<T>.Create(const AComparer: IEqualityComparer<T>);
begin
  Create(TComparer<T>.Default, AComparer);
end;

constructor TSortedHashSet<T>.Create(const AComparer: IComparer<T>);
begin
  FInternalTree := TAVLTree<T>.Create(AComparer);
  FInternalDictionary := TOpenAddressingLP<PT, TEmptyRecord>.Create(TSortedHashSetEqualityComparer.Create(AComparer));
end;

constructor TSortedHashSet<T>.Create(const AComparer: IComparer<T>; const AEqualityComparer: IEqualityComparer<T>);
begin
  FInternalTree := TAVLTree<T>.Create(AComparer);
  FInternalDictionary := TOpenAddressingLP<PT, TEmptyRecord>.Create(TSortedHashSetEqualityComparer.Create(AComparer,AEqualityComparer));
end;

destructor TSortedHashSet<T>.Destroy;
begin
  FInternalDictionary.Free;
  FInternalTree.Free;
  inherited;
end;

procedure TSortedHashSet<T>.TrimExcess;
begin
  FInternalDictionary.TrimExcess;
end;

end.
