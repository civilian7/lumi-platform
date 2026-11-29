{ Included by every platform package (.dpk), right after the package header.

  Package files carry the platform's binary version, as Delphi's do
  (rtl290.bpl): an IDE loads design-time packages of one platform version
  together with the run-time packages they require, and several versions may
  sit side by side. A package names the packages it requires by these file
  names, so a package built for another version does not load, instead of
  loading against the wrong classes.

  Raise the number whenever the packages' binary interface changes. The
  symbol files (.fcp) keep the plain name: `requires rtl` stays the same. }
{$LIBSUFFIX '_1'}
