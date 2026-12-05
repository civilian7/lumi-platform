unit System.Generics.Collections;

{ Delphi's System.Generics.Collections: FPC's Generics.Collections (TList<T>, TDictionary<K, V>, ...) passed on
  under Delphi's name. The FPC unit keeps its own name - under this one the compiler does not take a class for an
  interface it implements across the two generic units (docs\compiler-backlog.md); tools\rtlimport RENAMES. }

interface

uses
  export Generics.Collections;

implementation

end.
