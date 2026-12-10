{ What Net.Winsock2 and Net.Wship6 (Indy's Winsock headers) test, as Delphi 13 on Win64 has it. SC's copy is Indy's
  whole compiler table (IdCompilerDefines): under the platform's compiler (an FPC) it takes FPC's branch - no
  UInt64, the redeclarations left out - so the platform keeps this one instead (tools\netport\port.py does not
  copy SC's). }

{$DEFINE DELPHI}
{$DEFINE UNICODE}
{$DEFINE USE_INLINE}
{$DEFINE HAS_UInt64}
{$DEFINE HAS_ULONG_PTR}
{$DEFINE HAS_PGUID}
{$DEFINE HAS_LPGUID}
{$DEFINE HAS_TInterlocked}
{$DEFINE HAS_ENUM_ELEMENT_VALUES}
{$DEFINE VCL_2007_OR_ABOVE}
{$DEFINE THANDLE_64}
