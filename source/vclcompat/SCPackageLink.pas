unit SCPackageLink;

{ What a run-time package needs that the compiler does not import from the packages it requires (remove
  each part when the toolchain does it - docs\compiler-backlog.md):

  1. The delay-load helper (FPC_DELAY_LOAD).

  A program gets it from its startup code (sysinit); a package has no such code, so a unit in a package
  that imports a function "delayed" (SC's ThorVG, WebView, Excel, image and script bindings) fails to
  link. The compiler references the helper as a raw symbol, so it is not imported from another package:
  each package with delayed imports contains its own copy (this unit, in the sc package). A static
  program must not use it (sysinit has the helper).

  2. Management operators the compiler calls implicitly: a managed record of a required package (rtl's
  TRttiContext) is initialized through its Initialize operator, and that call is not imported - so the
  operator is given here, doing what the RTL's does. }

interface

{$ifdef CPUX86_64}
{$i delayedh.inc}
{$endif}

implementation

{$ifdef CPUX86_64}
{$i delayed.inc}
{$endif}

{ rtti.pp: class operator TRttiContext.Initialize(var self) - self.FPoolIndex := -1 (FPoolIndex: Int32,
  the record's first field) }
procedure RttiContextInitialize(var AContext); public name 'RTTI$_$TRTTICONTEXT_$__$$_$initialize$TRTTICONTEXT';
begin
  PInt32(@AContext)^ := -1;
end;

end.
