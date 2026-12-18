unit Shapes;

{ Model View sample: a class hierarchy with an interface, a record and a generic list. }

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  TPoint2D = record
    X, Y: Double;
    function DistanceTo(const AOther: TPoint2D): Double;
  end;

  IDrawable = interface
    procedure Draw;
    function Describe: string;
  end;

  TShape = class(TInterfacedObject, IDrawable)
  private
    FName: string;
    FOrigin: TPoint2D;
  protected
    function GetArea: Double; virtual; abstract;
  public
    constructor Create(const AName: string; const AOrigin: TPoint2D);
    procedure Draw; virtual;
    function Describe: string;
    property Name: string read FName;
    property Origin: TPoint2D read FOrigin write FOrigin;
    property Area: Double read GetArea;
  end;

  TCircle = class(TShape)
  private
    FRadius: Double;
  protected
    function GetArea: Double; override;
  public
    constructor Create(const AOrigin: TPoint2D; ARadius: Double);
    property Radius: Double read FRadius write FRadius;
  end;

  TRectangle = class(TShape)
  private
    FWidth, FHeight: Double;
  protected
    function GetArea: Double; override;
  public
    constructor Create(const AOrigin: TPoint2D; AWidth, AHeight: Double);
    procedure Draw; override;
    property Width: Double read FWidth write FWidth;
    property Height: Double read FHeight write FHeight;
  end;

  TSquare = class(TRectangle)
  public
    constructor Create(const AOrigin: TPoint2D; ASide: Double);
  end;

  TShapeList = class(TObjectList<TShape>)
  public
    function TotalArea: Double;
    function Largest: TShape;
  end;

implementation

function TPoint2D.DistanceTo(const AOther: TPoint2D): Double;
begin
  Result := Sqrt(Sqr(X - AOther.X) + Sqr(Y - AOther.Y));
end;

constructor TShape.Create(const AName: string; const AOrigin: TPoint2D);
begin
  inherited Create;
  FName := AName;
  FOrigin := AOrigin;
end;

procedure TShape.Draw;
begin
  WriteLn(Describe);
end;

function TShape.Describe: string;
begin
  Result := Format('%s at (%.1f, %.1f), area %.2f', [FName, FOrigin.X, FOrigin.Y, Area]);
end;

constructor TCircle.Create(const AOrigin: TPoint2D; ARadius: Double);
begin
  inherited Create('Circle', AOrigin);
  FRadius := ARadius;
end;

function TCircle.GetArea: Double;
begin
  Result := Pi * Sqr(FRadius);
end;

constructor TRectangle.Create(const AOrigin: TPoint2D; AWidth, AHeight: Double);
begin
  inherited Create('Rectangle', AOrigin);
  FWidth := AWidth;
  FHeight := AHeight;
end;

function TRectangle.GetArea: Double;
begin
  Result := FWidth * FHeight;
end;

procedure TRectangle.Draw;
begin
  WriteLn('[]');
  inherited Draw;
end;

constructor TSquare.Create(const AOrigin: TPoint2D; ASide: Double);
begin
  inherited Create(AOrigin, ASide, ASide);
end;

function TShapeList.TotalArea: Double;
begin
  Result := 0;
  for var Shape in Self do
    Result := Result + Shape.Area;
end;

function TShapeList.Largest: TShape;
begin
  Result := nil;
  for var Shape in Self do
    if (Result = nil) or (Shape.Area > Result.Area) then
      Result := Shape;
end;

end.
