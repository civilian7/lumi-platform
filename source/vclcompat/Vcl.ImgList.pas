unit Vcl.ImgList;

{ Delphi's Vcl.ImgList for MoonCompiler (FPC): an image list over the Windows
  image list (comctl32): images of one size, added as bitmaps or icons, drawn
  onto a GDI canvas. SC's own image lists (SCImageList) draw with Direct2D;
  this is for code that holds or passes a VCL TCustomImageList. }

interface

uses
  Winapi.Windows, Winapi.CommCtrl, SysUtils, Classes, System.UITypes, Vcl.Graphics;

type
  TImageIndex = System.UITypes.TImageIndex;

  TCustomImageList = class(TComponent)
  private
    FHandle: HIMAGELIST;
    FWidth: Integer;
    FHeight: Integer;
    FOnChange: TNotifyEvent;
    procedure SetWidth(AValue: Integer);
    procedure SetHeight(AValue: Integer);
    function GetCount: Integer;
    function GetHandle: HIMAGELIST;
    procedure Recreate;
  protected
    procedure Change; virtual;
  public
    constructor Create(AOwner: TComponent); override;
    constructor CreateSize(AWidth, AHeight: Integer);
    destructor Destroy; override;
    { the index of the added image; AMask may be nil (32-bit images carry alpha) }
    function Add(AImage, AMask: TBitmap): Integer;
    function AddIcon(AIcon: TIcon): Integer;
    procedure Delete(AIndex: Integer);
    procedure Clear;
    procedure Draw(ACanvas: TCanvas; X, Y, AIndex: Integer; AEnabled: Boolean = True);
    property Count: Integer read GetCount;
    property Handle: HIMAGELIST read GetHandle;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  published
    property Width: Integer read FWidth write SetWidth default 16;
    property Height: Integer read FHeight write SetHeight default 16;
  end;

  TImageList = class(TCustomImageList);

implementation

constructor TCustomImageList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FWidth := 16;
  FHeight := 16;
end;

constructor TCustomImageList.CreateSize(AWidth, AHeight: Integer);
begin
  Create(nil);
  FWidth := AWidth;
  FHeight := AHeight;
end;

destructor TCustomImageList.Destroy;
begin
  if FHandle <> 0 then
    ImageList_Destroy(FHandle);
  inherited Destroy;
end;

procedure TCustomImageList.Change;
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

{ a new, empty list for the current size (the images do not survive a resize, as in Delphi) }
procedure TCustomImageList.Recreate;
begin
  if FHandle <> 0 then
  begin
    ImageList_Destroy(FHandle);
    FHandle := 0;
  end;
  Change;
end;

procedure TCustomImageList.SetWidth(AValue: Integer);
begin
  if FWidth <> AValue then
  begin
    FWidth := AValue;
    Recreate;
  end;
end;

procedure TCustomImageList.SetHeight(AValue: Integer);
begin
  if FHeight <> AValue then
  begin
    FHeight := AValue;
    Recreate;
  end;
end;

function TCustomImageList.GetHandle: HIMAGELIST;
begin
  if FHandle = 0 then
    FHandle := ImageList_Create(FWidth, FHeight, ILC_COLOR32 or ILC_MASK, 4, 4);
  Result := FHandle;
end;

function TCustomImageList.GetCount: Integer;
begin
  Result := if FHandle = 0 then 0 else ImageList_GetImageCount(FHandle);
end;

function TCustomImageList.Add(AImage, AMask: TBitmap): Integer;
begin
  var Mask: HBITMAP := if Assigned(AMask) then AMask.Handle else 0;
  Result := ImageList_Add(Handle, AImage.Handle, Mask);
  Change;
end;

function TCustomImageList.AddIcon(AIcon: TIcon): Integer;
begin
  Result := ImageList_ReplaceIcon(Handle, -1, AIcon.Handle);
  Change;
end;

procedure TCustomImageList.Delete(AIndex: Integer);
begin
  if FHandle <> 0 then
    ImageList_Remove(FHandle, AIndex);
  Change;
end;

procedure TCustomImageList.Clear;
begin
  if FHandle <> 0 then
    ImageList_Remove(FHandle, -1);
  Change;
end;

procedure TCustomImageList.Draw(ACanvas: TCanvas; X, Y, AIndex: Integer; AEnabled: Boolean);
begin
  if (FHandle = 0) or (AIndex < 0) or (AIndex >= Count) or (ACanvas.Handle = 0) then
    Exit;
  var Style: UINT := ILD_NORMAL;
  if not AEnabled then
    Style := Style or ILD_BLEND50;
  ImageList_Draw(FHandle, AIndex, ACanvas.Handle, X, Y, Style);
end;

end.
