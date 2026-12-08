{ Included by every platform package (.dpk), right after the package header.

  Package files carry no version number (rtl.fpl, vcl.fpl; 2026-12-06): an application is one .exe by default
  (.lumiproj "runtimePackages" off) and one that runs on packages carries its own beside it, so packages of two
  versions do not meet. Delphi's number (rtl290.bpl) is for packages shared between programs and sold built.
  Should that be needed, a LIBSUFFIX directive here gives every package's file the suffix (lumi reads it). The
  symbol files (.fcp) keep the plain name: `requires rtl`. }
