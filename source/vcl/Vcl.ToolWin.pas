unit Vcl.ToolWin;

{ Delphi's Vcl.ToolWin names SC uses, for MoonCompiler (FPC): the edge
  enumerations a bordered control is declared with. }

interface

type
  TEdgeBorder = (ebLeft, ebTop, ebRight, ebBottom);
  TEdgeBorders = set of TEdgeBorder;
  TEdgeStyle = (esNone, esRaised, esLowered);

implementation

end.
