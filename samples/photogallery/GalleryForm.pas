unit GalleryForm;

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Vcl.Controls,
  Vcl.Base.Forms,
  Vcl.StatusBar,
  Vcl.Bar,
  Vcl.ToolButton,
  Vcl.Splitter,
  Vcl.ThumbView,
  Vcl.ImageBox,
  Vcl.SelectDirectory;
{$ENDREGION}

type
  TGalleryForm = class(TForm)
  published
    Tools: TToolBar;
    OpenButton: TToolButton;
    SmallerButton: TToolButton;
    LargerButton: TToolButton;
    Status: TStatusBar;
    Thumbs: TThumbView;
    Splitter: TSplitter;
    Preview: TImageBox;
    procedure FormCreate(Sender: TObject);
    procedure OpenButtonClick(Sender: TObject);
    procedure SmallerButtonClick(Sender: TObject);
    procedure LargerButtonClick(Sender: TObject);
    procedure ThumbsItemClick(ASender: TObject; AIndex: Integer);
    procedure ThumbsSelectionChange(Sender: TObject);
  private
    FFolder: string;
    procedure OpenFolder(const AFolder: string);
    procedure ResizeThumbs(ASize: Integer);
    procedure ShowPhoto(AIndex: Integer);
    procedure ShowStatus;
  end;

var
  Gallery: TGalleryForm;

implementation

{$R *.form}

const
  MIN_THUMB = 64;
  MAX_THUMB = 320;
  THUMB_STEP = 32;

procedure TGalleryForm.FormCreate(Sender: TObject);
begin
  { 명령줄의 첫 인자가 폴더면 그 폴더를, 아니면 사용자의 사진 폴더를 연다 }
  var Folder := ParamStr(1);
  if not DirectoryExists(Folder) then
    Folder := TPath.Combine(GetEnvironmentVariable('USERPROFILE'), 'Pictures');
  if DirectoryExists(Folder) then
    OpenFolder(Folder)
  else
    ShowStatus;
end;

procedure TGalleryForm.OpenButtonClick(Sender: TObject);
begin
  var Picked: string;
  if SCSelectDir('사진 폴더', FFolder, Picked) then
    OpenFolder(Picked);
end;

procedure TGalleryForm.SmallerButtonClick(Sender: TObject);
begin
  ResizeThumbs(Thumbs.ThumbWidth - THUMB_STEP);
end;

procedure TGalleryForm.LargerButtonClick(Sender: TObject);
begin
  ResizeThumbs(Thumbs.ThumbWidth + THUMB_STEP);
end;

procedure TGalleryForm.ThumbsItemClick(ASender: TObject; AIndex: Integer);
begin
  ShowPhoto(AIndex);
end;

procedure TGalleryForm.ThumbsSelectionChange(Sender: TObject);
begin
  ShowPhoto(Thumbs.SelectedIndex);
end;

procedure TGalleryForm.OpenFolder(const AFolder: string);
begin
  FFolder := AFolder;
  Thumbs.LoadFromDirectory(AFolder);
  Caption := '사진 갤러리 - ' + AFolder;
  if Thumbs.Count > 0 then
    Thumbs.SelectedIndex := 0;
  ShowStatus;
end;

procedure TGalleryForm.ResizeThumbs(ASize: Integer);
begin
  var Size := ASize;
  if Size < MIN_THUMB then
    Size := MIN_THUMB;
  if Size > MAX_THUMB then
    Size := MAX_THUMB;
  Thumbs.ThumbWidth := Size;
  Thumbs.ThumbHeight := Size;
  ShowStatus;
end;

procedure TGalleryForm.ShowPhoto(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= Thumbs.Count) then
    Exit;
  Preview.LoadFromFile(Thumbs.Items[AIndex].Key);
  ShowStatus;
end;

procedure TGalleryForm.ShowStatus;
begin
  Status.Panels[0].Text := Format('%d장', [Thumbs.Count]);
  Status.Panels[1].Text := Format('썸네일 %d px', [Thumbs.ThumbWidth]);
  var Index := Thumbs.SelectedIndex;
  if (Index >= 0) and (Index < Thumbs.Count) then
    Status.Panels[2].Text := ExtractFileName(Thumbs.Items[Index].Key)
  else
    Status.Panels[2].Text := '';
end;

end.
