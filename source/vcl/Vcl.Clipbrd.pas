unit Vcl.Clipbrd;

{ Delphi's Vcl.Clipbrd for MoonCompiler (FPC): the platform's clipboard
  (Vcl.Clipboard) plus pictures - a TBitmap goes on the clipboard as a DIB
  (Clipboard.Assign(Bitmap)) and comes back from one (Bitmap.Assign(Clipboard)). }

interface

uses
  Winapi.Windows, SysUtils, Classes, Vcl.Graphics, Vcl.Clipboard;

const
  CF_TEXT = Vcl.Clipboard.CF_TEXT;
  CF_BITMAP = Vcl.Clipboard.CF_BITMAP;
  CF_DIB = Vcl.Clipboard.CF_DIB;
  CF_UNICODETEXT = Vcl.Clipboard.CF_UNICODETEXT;
  CF_LOCALE = 16;

type
  TClipboard = class(Vcl.Clipboard.TClipboard)
  protected
    procedure AssignTo(Dest: TPersistent); override;
  public
    procedure Assign(Source: TPersistent); override;
  end;

function Clipboard: TClipboard;

implementation

var
  TheClipboard: TClipboard;

function Clipboard: TClipboard;
begin
  if not Assigned(TheClipboard) then
    TheClipboard := TClipboard.Create;
  Result := TheClipboard;
end;

{ a bitmap as a packed DIB: the info header, then the rows (bottom-up) }
procedure TClipboard.Assign(Source: TPersistent);
begin
  if Source is TBitmap then
  begin
    var Stream := TMemoryStream.Create;
    try
      TBitmap(Source).SaveToStream(Stream);
      { a .bmp file is the file header and the packed DIB }
      var Bytes: TBytes;
      SetLength(Bytes, Stream.Size - SizeOf(TBitmapFileHeader));
      Move((PByte(Stream.Memory) + SizeOf(TBitmapFileHeader))^, Bytes[0], Length(Bytes));
      SetBytes(CF_DIB, Bytes);
    finally
      Stream.Free;
    end;
  end
  else
    inherited Assign(Source);
end;

procedure TClipboard.AssignTo(Dest: TPersistent);
var
  FileHeader: TBitmapFileHeader;
begin
  if Dest is TBitmap then
  begin
    var Dib := GetBytes(CF_DIB);
    if Length(Dib) < SizeOf(TBitmapInfoHeader) then
      raise EClipboardError.Create('No picture on the clipboard');
    var Info := PBitmapInfoHeader(@Dib[0]);
    var ColorTable := if Info^.biCompression = BI_BITFIELDS then 3 * SizeOf(DWORD) else 0;
    FileHeader := Default(TBitmapFileHeader);
    FileHeader.bfType := $4D42;
    FileHeader.bfOffBits := SizeOf(FileHeader) + Info^.biSize + DWORD(ColorTable);
    FileHeader.bfSize := SizeOf(FileHeader) + DWORD(Length(Dib));
    var Stream := TMemoryStream.Create;
    try
      Stream.WriteBuffer(FileHeader, SizeOf(FileHeader));
      Stream.WriteBuffer(Dib[0], Length(Dib));
      Stream.Position := 0;
      TBitmap(Dest).LoadFromStream(Stream);
    finally
      Stream.Free;
    end;
  end
  else
    inherited AssignTo(Dest);
end;

initialization

finalization
  FreeAndNil(TheClipboard);

end.
