unit System.Generics.Defaults;

{ Delphi's System.Generics.Defaults: FPC's Generics.Defaults (the comparers: TComparer<T>, TIStringComparer, ...)
  passed on under Delphi's name. The FPC unit keeps its own name - under this one the compiler does not take a
  class for an interface it implements across the two generic units (docs\compiler-backlog.md);
  tools\rtlimport RENAMES. }

interface

uses
  export Generics.Defaults;

implementation

end.
