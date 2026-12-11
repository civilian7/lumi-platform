/// <summary>마크 데코 렌더러 — markArea(음영 밴드)/markLine(기준선·선분)/markPoint(핀).
/// TChartPipeline.RenderPlot 에서 순수 이동(로직 무변경). 스케일·plot rect 는 파이프라인이 주입.</summary>
unit Vcl.Chart.Render.Marks;

interface

{$REGION 'uses'}
uses
  System.Types,
  Vcl.Chart.Core.Types,
  Vcl.Chart.Core.Figure,
  Vcl.Chart.Core.Scale,
  Vcl.Canvas;
{$ENDREGION}

/// <summary>표시영역(markArea) — 트레이스 뒤 음영 밴드 + 상단 중앙 라벨. plot 에 클립.</summary>
procedure CPDrawMarkAreas(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale: TChartScale; const APlotRect: TRectF);

/// <summary>기준선(markLine) — 파선 + 끝 화살표 + 위치 지정 라벨. 라벨은 여백까지 나올 수 있어 비클립.</summary>
procedure CPDrawMarkLines(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale, AYScale: TChartScale; const APlotRect: TRectF);

/// <summary>표시점(markPoint) — 데이터 좌표에 핀. 물방울이 plot 위로 넘칠 수 있어 클립하지 않는다.</summary>
procedure CPDrawMarkPoints(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale, AYScale: TChartScale);

/// <summary>표시점 핀 — (APx,APy) 를 뾰족한 끝(데이터 좌표)으로, 위쪽 물방울 안에 값 라벨.
/// 라벨 폭에 맞춰 물방울 크기를 넓힌다. 폰트는 호출 전에 설정됨(라벨 측정에 사용).</summary>
procedure CPDrawMarkPin(const ACanvas: TCanvasBase; APx, APy: Single; const AText: string; AColor: TChartColor);

implementation

{$REGION 'uses'}
uses
  System.Math;
{$ENDREGION}

procedure CPDrawMarkAreas(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale: TChartScale; const APlotRect: TRectF);
begin
  if ALayout.MarkAreas.Count = 0 then
  begin
    Exit;
  end;

  ACanvas.SetFont(ALayout.XAxis.LabelFontName, 9);
  ACanvas.PushClip(APlotRect);
  try
    for var LMA in ALayout.MarkAreas do
    begin
      var LAX0 := AXScale.Map(LMA.XMin);
      var LAX1 := AXScale.Map(LMA.XMax);
      if LAX1 < LAX0 then
      begin
        var LTmp := LAX0;
        LAX0 := LAX1;
        LAX1 := LTmp;
      end;

      ACanvas.FillRect(TRectF.Create(LAX0, APlotRect.Top, LAX1, APlotRect.Bottom), LMA.Color);
      if LMA.Text <> '' then
      begin
        ACanvas.DrawText(LMA.Text, (LAX0 + LAX1) / 2, APlotRect.Top + 2, ALayout.LabelColor, ctaCenter);
      end;
    end;
  finally
    ACanvas.PopClip;
  end;
end;

{ 선분(시작점 + t·방향, t∈[0,1])이 사각형과 겹치는 t 구간(Liang–Barsky). 겹치지 않으면 False. }
function ClipSegmentToRect(AX, AY, ADx, ADy: Double; const ARect: TRectF; out AT0, AT1: Double): Boolean;
var
  LT0, LT1: Double;

  function Edge(AP, AQ: Double): Boolean;
  begin
    Result := True;
    if AP = 0 then
    begin
      Exit(AQ >= 0);
    end;

    var LR := AQ / AP;
    if AP < 0 then
    begin
      if LR > LT1 then
      begin
        Exit(False);
      end;

      if LR > LT0 then
      begin
        LT0 := LR;
      end;
    end
    else
    begin
      if LR < LT0 then
      begin
        Exit(False);
      end;

      if LR < LT1 then
      begin
        LT1 := LR;
      end;
    end;
  end;

begin
  LT0 := 0;
  LT1 := 1;
  Result := Edge(-ADx, AX - ARect.Left) and Edge(ADx, ARect.Right - AX)
    and Edge(-ADy, AY - ARect.Top) and Edge(ADy, ARect.Bottom - AY);
  AT0 := LT0;
  AT1 := LT1;
end;

procedure CPDrawMarkLines(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale, AYScale: TChartScale; const APlotRect: TRectF);
begin
  if ALayout.MarkLines.Count = 0 then
  begin
    Exit;
  end;

  ACanvas.SetFont(ALayout.XAxis.LabelFontName, 9);
  var LArrowW: Single := 8;
  for var LMark in ALayout.MarkLines do
  begin
    if LMark.Dir = cpmlHorizontal then
    begin
      var LPy := AYScale.Map(LMark.Value);
      if not ((LPy >= APlotRect.Top) and (LPy <= APlotRect.Bottom)) then
      begin
        Continue;
      end;

      // 파선(화살표 자리 남기고)
      var LTipX := APlotRect.Right;
      var LX := APlotRect.Left;
      while LX < LTipX - LArrowW do
      begin
        ACanvas.DrawLine(LX, LPy, Min(LX + 6, LTipX - LArrowW), LPy, LMark.Color, 1);
        LX := LX + 10;
      end;

      // 끝 화살표(→)
      ACanvas.DrawLine(LTipX, LPy, LTipX - LArrowW, LPy - 4, LMark.Color, 1.5);
      ACanvas.DrawLine(LTipX, LPy, LTipX - LArrowW, LPy + 4, LMark.Color, 1.5);

      if LMark.Text <> '' then
      begin
        var LTH := ACanvas.MeasureText('Ag').Height;
        // x 앵커 + 정렬
        var LLx: Single;
        var LAlign: TChartTextAlign;   { 아래 분기가 모두 정한다 — 초기값을 두면 그 값이 죽는다 }
        var LSideStart := LMark.LabelPos in [mlpStart, mlpInsideStart, mlpInsideStartTop, mlpInsideStartBottom];
        var LSideEnd := LMark.LabelPos in [mlpEnd, mlpInsideEnd, mlpInsideEndTop, mlpInsideEndBottom];
        var LInside := LMark.LabelPos in [mlpInsideStart, mlpInsideStartTop, mlpInsideStartBottom,
          mlpInsideMiddle, mlpInsideMiddleTop, mlpInsideMiddleBottom,
          mlpInsideEnd, mlpInsideEndTop, mlpInsideEndBottom];
        if LSideStart then
        begin
          if LInside then
          begin
            LLx := APlotRect.Left + 4;
            LAlign := ctaLeft;
          end
          else
          begin
            LLx := APlotRect.Left - 6;
            LAlign := ctaRight;
          end;
        end
        else
        if LSideEnd then
        begin
          if LInside then
          begin
            LLx := LTipX - LArrowW - 4;
            LAlign := ctaRight;
          end
          else
          begin
            LLx := LTipX + 6;
            LAlign := ctaLeft;
          end;
        end
        else
        begin
          LLx := (APlotRect.Left + LTipX) / 2;
          LAlign := ctaCenter;
        end;

        // y 오프셋(Top=위/Bottom=아래/그 외=위쪽 기본, inside-plain=선 중앙)
        var LTop := LMark.LabelPos in [mlpInsideStartTop, mlpInsideMiddleTop, mlpInsideEndTop];
        var LBottom := LMark.LabelPos in [mlpInsideStartBottom, mlpInsideMiddleBottom, mlpInsideEndBottom];
        var LPlain := LMark.LabelPos in [mlpInsideStart, mlpInsideMiddle, mlpInsideEnd];
        var LLy: Single;
        if LBottom then
        begin
          LLy := LPy + 2;
        end
        else
        if LPlain then
        begin
          LLy := LPy - LTH / 2;
        end
        else
        begin
          LLy := LPy - LTH - 1;
        end;

        ACanvas.DrawText(LMark.Text, LLx, LLy, LMark.Color, LAlign);
      end;
    end
    else
    if LMark.Dir = cpmlVertical then
    begin
      var LPx := AXScale.Map(LMark.Value);
      if not ((LPx >= APlotRect.Left) and (LPx <= APlotRect.Right)) then
      begin
        Continue;
      end;

      var LTipY := APlotRect.Top;
      var LY := APlotRect.Bottom;
      while LY > LTipY + LArrowW do
      begin
        ACanvas.DrawLine(LPx, LY, LPx, Max(LY - 6, LTipY + LArrowW), LMark.Color, 1);
        LY := LY - 10;
      end;

      // 끝 화살표(↑)
      ACanvas.DrawLine(LPx, LTipY, LPx - 4, LTipY + LArrowW, LMark.Color, 1.5);
      ACanvas.DrawLine(LPx, LTipY, LPx + 4, LTipY + LArrowW, LMark.Color, 1.5);

      if LMark.Text <> '' then
      begin
        ACanvas.DrawText(LMark.Text, LPx + 4, LTipY + 2, LMark.Color, ctaLeft);
      end;
    end
    else
    begin
      // 선분 markLine — 두 좌표 사이 파선 + 끝 화살표 + 선분 각도로 회전한 라벨.
      var LAx := AXScale.Map(LMark.X1);
      var LAy := AYScale.Map(LMark.Y1);
      var LBx := AXScale.Map(LMark.X2);
      var LBy := AYScale.Map(LMark.Y2);
      var LDx := LBx - LAx;
      var LDy := LBy - LAy;
      var LLen := Sqrt(LDx * LDx + LDy * LDy);
      if not ((LLen >= 1) and (LLen < MaxSingle)) then
      begin
        Continue;
      end;

      var LUx := LDx / LLen;
      var LUy := LDy / LLen;
      var LNx := -LUy;   // 수직 단위(라벨 Top 방향)
      var LNy := LUx;

      // 파선(끝 화살표 자리 남김).
      // 주의: 끝점이 도메인 밖 멀리 있으면 길이가 수십억 픽셀이다 — 대시를 처음부터 세면 렌더가 멈춘다.
      //   plot 둘레(plot 크기만큼 넓힌 사각형)와 겹치는 구간만 돈다. 보통 길이면 시작을 10px 주기에 맞춰
      //   무늬를 그대로 두고, 화면 몇 배를 넘는 선분은 대시 원점을 보이는 구간 시작으로 옮긴다
      //   (원점이 멀면 LSeg + 10 이 부동소수 정밀도에 묻혀 더해지지 않는다).
      var LDashArea := APlotRect;
      LDashArea.Inflate(Max(APlotRect.Width, 1), Max(APlotRect.Height, 1));
      var LT0: Double;
      var LT1: Double;
      var LOx: Double := LAx;
      var LOy: Double := LAy;
      var LSeg := 0.0;
      var LSegEnd: Double := LLen - LArrowW;
      if not ClipSegmentToRect(LAx, LAy, LDx, LDy, LDashArea, LT0, LT1) then
      begin
        LSegEnd := 0;
      end
      else
      if LLen > 1.0e6 then
      begin
        LOx := LAx + LDx * LT0;
        LOy := LAy + LDy * LT0;
        LSegEnd := Min((LT1 - LT0) * LLen, (1 - LT0) * LLen - LArrowW);
      end
      else
      begin
        LSeg := Max(0.0, Int(LT0 * LLen / 10) * 10);
        LSegEnd := Min(LSegEnd, LT1 * LLen + 10);
      end;

      while LSeg < LSegEnd do
      begin
        var LSegB := Min(LSeg + 6, LSegEnd);
        ACanvas.DrawLine(LOx + LUx * LSeg, LOy + LUy * LSeg,
          LOx + LUx * LSegB, LOy + LUy * LSegB, LMark.Color, 1);
        LSeg := LSeg + 10;
      end;

      // 끝 화살표(→ 선분 방향)
      ACanvas.DrawLine(LBx, LBy, LBx - LUx * LArrowW + LNx * 4, LBy - LUy * LArrowW + LNy * 4, LMark.Color, 1.5);
      ACanvas.DrawLine(LBx, LBy, LBx - LUx * LArrowW - LNx * 4, LBy - LUy * LArrowW - LNy * 4, LMark.Color, 1.5);

      if LMark.Text <> '' then
      begin
        var LTH := ACanvas.MeasureText('Ag').Height;
        // 선분 위 앵커: start=A, middle=중앙, end=B
        var LSideStart := LMark.LabelPos in [mlpStart, mlpInsideStart, mlpInsideStartTop, mlpInsideStartBottom];
        var LSideEnd := LMark.LabelPos in [mlpEnd, mlpInsideEnd, mlpInsideEndTop, mlpInsideEndBottom];
        var LFrac: Single := 0.5;
        if LSideStart then
        begin
          LFrac := 0.12;
        end
        else
        if LSideEnd then
        begin
          LFrac := 0.82;
        end;

        var LAnchorX := LAx + LUx * (LFrac * LLen);
        var LAnchorY := LAy + LUy * (LFrac * LLen);
        // Top/Bottom 수직 오프셋
        var LTop := LMark.LabelPos in [mlpInsideStartTop, mlpInsideMiddleTop, mlpInsideEndTop];
        var LBottom := LMark.LabelPos in [mlpInsideStartBottom, mlpInsideMiddleBottom, mlpInsideEndBottom];
        var LOff: Single := 0;
        if LTop then
        begin
          LOff := -LTH * 0.9;
        end
        else
        if LBottom then
        begin
          LOff := LTH * 0.9;
        end;

        LAnchorX := LAnchorX + LNx * LOff;
        LAnchorY := LAnchorY + LNy * LOff - LTH / 2;
        var LAngle := RadToDeg(ArcTan2(LDy, LDx));
        ACanvas.DrawText(LMark.Text, LAnchorX, LAnchorY, LMark.Color, ctaCenter, LAngle);
      end;
    end;
  end;
end;

procedure CPDrawMarkPoints(const ACanvas: TCanvasBase; ALayout: TChartLayout;
  AXScale, AYScale: TChartScale);
begin
  if ALayout.MarkPoints.Count = 0 then
  begin
    Exit;
  end;

  ACanvas.SetFont(ALayout.XAxis.LabelFontName, 9, True);
  for var LMP in ALayout.MarkPoints do
  begin
    var LPx := AXScale.Map(LMP.X);
    var LPy := AYScale.Map(LMP.Y);
    CPDrawMarkPin(ACanvas, LPx, LPy, LMP.Text, LMP.Color);
  end;
end;

procedure CPDrawMarkPin(const ACanvas: TCanvasBase; APx, APy: Single; const AText: string; AColor: TChartColor);
begin
  var LSize := ACanvas.MeasureText(AText);
  var LR := System.Math.Max(13, LSize.Width / 2 + 6);   // 물방울 반지름
  var LPinH := LR * 2.2;                                  // 끝점→물방울 중심 높이
  var LCx := APx;
  var LCy := APy - LPinH;

  // 물방울(teardrop) 경로 — 끝점에서 좌·상·우를 돌아 다시 끝점으로
  ACanvas.BeginPath;
  ACanvas.MoveTo(LCx, APy);
  ACanvas.BezierTo(LCx - LR * 0.5, APy - LPinH * 0.45, LCx - LR, LCy + LR * 0.35, LCx - LR, LCy);
  ACanvas.BezierTo(LCx - LR, LCy - LR * 0.55, LCx - LR * 0.55, LCy - LR, LCx, LCy - LR);
  ACanvas.BezierTo(LCx + LR * 0.55, LCy - LR, LCx + LR, LCy - LR * 0.55, LCx + LR, LCy);
  ACanvas.BezierTo(LCx + LR, LCy + LR * 0.35, LCx + LR * 0.5, APy - LPinH * 0.45, LCx, APy);
  ACanvas.ClosePath;
  ACanvas.FillPath(AColor);

  // 값 라벨 — 물방울 중앙에 흰색
  ACanvas.DrawText(AText, LCx, LCy - LSize.Height / 2, SCArgb($FFFFFFFF), ctaCenter);
end;

end.
