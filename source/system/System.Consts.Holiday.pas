{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit System.Consts.Holiday;

interface

/// <summary>이 유닛의 resourcestring 을 번역 등록표에 올린다. initialization 이 스스로 부르며, 다시 불러도 안전하다.</summary>
procedure Register;
/// <summary>등록표에서 이 유닛의 항목을 내린다. finalization 이 스스로 부른다.</summary>
/// <remarks>주의: 등록표의 키가 주소 자체라, 이 유닛이 담긴 BPL 이 언로드된 뒤에도 항목이 남으면
/// 같은 주소를 쓰는 다른 모듈의 문자열이 엉뚱한 키로 해석된다.</remarks>
procedure Unregister;

implementation

{$REGION 'uses'}
uses
  System.Lang,
  System.Holiday,
  System.Lunar;
{$ENDREGION}

{ filled by FillTables: a resourcestring of a unit in another package is in another module, whose
  address a typed constant cannot hold }
var
  CSCHolidayItems: array[0..14] of TResStringItem;
  CSCLunarItems: array[0..41] of TResStringItem;

procedure FillTables;
begin
  CSCHolidayItems[0].Res := @SHolidayYearOutOfRange; CSCHolidayItems[0].Name := 'SHolidayYearOutOfRange';
  CSCHolidayItems[1].Res := @SHolidayNewYearsDay; CSCHolidayItems[1].Name := 'SHolidayNewYearsDay';
  CSCHolidayItems[2].Res := @SHolidayIndependenceMovementDay; CSCHolidayItems[2].Name := 'SHolidayIndependenceMovementDay';
  CSCHolidayItems[3].Res := @SHolidayChildrensDay; CSCHolidayItems[3].Name := 'SHolidayChildrensDay';
  CSCHolidayItems[4].Res := @SHolidayMemorialDay; CSCHolidayItems[4].Name := 'SHolidayMemorialDay';
  CSCHolidayItems[5].Res := @SHolidayLiberationDay; CSCHolidayItems[5].Name := 'SHolidayLiberationDay';
  CSCHolidayItems[6].Res := @SHolidayNationalFoundationDay; CSCHolidayItems[6].Name := 'SHolidayNationalFoundationDay';
  CSCHolidayItems[7].Res := @SHolidayHangulDay; CSCHolidayItems[7].Name := 'SHolidayHangulDay';
  CSCHolidayItems[8].Res := @SHolidayChristmas; CSCHolidayItems[8].Name := 'SHolidayChristmas';
  CSCHolidayItems[9].Res := @SHolidaySeollalEve; CSCHolidayItems[9].Name := 'SHolidaySeollalEve';
  CSCHolidayItems[10].Res := @SHolidaySeollal; CSCHolidayItems[10].Name := 'SHolidaySeollal';
  CSCHolidayItems[11].Res := @SHolidayChuseokEve; CSCHolidayItems[11].Name := 'SHolidayChuseokEve';
  CSCHolidayItems[12].Res := @SHolidayChuseok; CSCHolidayItems[12].Name := 'SHolidayChuseok';
  CSCHolidayItems[13].Res := @SHolidayBuddhaBirthday; CSCHolidayItems[13].Name := 'SHolidayBuddhaBirthday';
  CSCHolidayItems[14].Res := @SHolidaySubstitute; CSCHolidayItems[14].Name := 'SHolidaySubstitute';
  CSCLunarItems[0].Res := @SLunarYearOutOfConversionRange; CSCLunarItems[0].Name := 'SLunarYearOutOfConversionRange';
  CSCLunarItems[1].Res := @SSolarDateOutOfConversionRange; CSCLunarItems[1].Name := 'SSolarDateOutOfConversionRange';
  CSCLunarItems[2].Res := @SLunarConversionFailed; CSCLunarItems[2].Name := 'SLunarConversionFailed';
  CSCLunarItems[3].Res := @SLunarMonthInvalid; CSCLunarItems[3].Name := 'SLunarMonthInvalid';
  CSCLunarItems[4].Res := @SLunarNoLeapMonth; CSCLunarItems[4].Name := 'SLunarNoLeapMonth';
  CSCLunarItems[5].Res := @SLunarDayOutOfRange; CSCLunarItems[5].Name := 'SLunarDayOutOfRange';
  CSCLunarItems[6].Res := @SLunarToString; CSCLunarItems[6].Name := 'SLunarToString';
  CSCLunarItems[7].Res := @SLunarLeapPrefix; CSCLunarItems[7].Name := 'SLunarLeapPrefix';
  CSCLunarItems[8].Res := @SLunarGan1; CSCLunarItems[8].Name := 'SLunarGan1';
  CSCLunarItems[9].Res := @SLunarGan2; CSCLunarItems[9].Name := 'SLunarGan2';
  CSCLunarItems[10].Res := @SLunarGan3; CSCLunarItems[10].Name := 'SLunarGan3';
  CSCLunarItems[11].Res := @SLunarGan4; CSCLunarItems[11].Name := 'SLunarGan4';
  CSCLunarItems[12].Res := @SLunarGan5; CSCLunarItems[12].Name := 'SLunarGan5';
  CSCLunarItems[13].Res := @SLunarGan6; CSCLunarItems[13].Name := 'SLunarGan6';
  CSCLunarItems[14].Res := @SLunarGan7; CSCLunarItems[14].Name := 'SLunarGan7';
  CSCLunarItems[15].Res := @SLunarGan8; CSCLunarItems[15].Name := 'SLunarGan8';
  CSCLunarItems[16].Res := @SLunarGan9; CSCLunarItems[16].Name := 'SLunarGan9';
  CSCLunarItems[17].Res := @SLunarGan10; CSCLunarItems[17].Name := 'SLunarGan10';
  CSCLunarItems[18].Res := @SLunarJi1; CSCLunarItems[18].Name := 'SLunarJi1';
  CSCLunarItems[19].Res := @SLunarJi2; CSCLunarItems[19].Name := 'SLunarJi2';
  CSCLunarItems[20].Res := @SLunarJi3; CSCLunarItems[20].Name := 'SLunarJi3';
  CSCLunarItems[21].Res := @SLunarJi4; CSCLunarItems[21].Name := 'SLunarJi4';
  CSCLunarItems[22].Res := @SLunarJi5; CSCLunarItems[22].Name := 'SLunarJi5';
  CSCLunarItems[23].Res := @SLunarJi6; CSCLunarItems[23].Name := 'SLunarJi6';
  CSCLunarItems[24].Res := @SLunarJi7; CSCLunarItems[24].Name := 'SLunarJi7';
  CSCLunarItems[25].Res := @SLunarJi8; CSCLunarItems[25].Name := 'SLunarJi8';
  CSCLunarItems[26].Res := @SLunarJi9; CSCLunarItems[26].Name := 'SLunarJi9';
  CSCLunarItems[27].Res := @SLunarJi10; CSCLunarItems[27].Name := 'SLunarJi10';
  CSCLunarItems[28].Res := @SLunarJi11; CSCLunarItems[28].Name := 'SLunarJi11';
  CSCLunarItems[29].Res := @SLunarJi12; CSCLunarItems[29].Name := 'SLunarJi12';
  CSCLunarItems[30].Res := @SLunarZodiac1; CSCLunarItems[30].Name := 'SLunarZodiac1';
  CSCLunarItems[31].Res := @SLunarZodiac2; CSCLunarItems[31].Name := 'SLunarZodiac2';
  CSCLunarItems[32].Res := @SLunarZodiac3; CSCLunarItems[32].Name := 'SLunarZodiac3';
  CSCLunarItems[33].Res := @SLunarZodiac4; CSCLunarItems[33].Name := 'SLunarZodiac4';
  CSCLunarItems[34].Res := @SLunarZodiac5; CSCLunarItems[34].Name := 'SLunarZodiac5';
  CSCLunarItems[35].Res := @SLunarZodiac6; CSCLunarItems[35].Name := 'SLunarZodiac6';
  CSCLunarItems[36].Res := @SLunarZodiac7; CSCLunarItems[36].Name := 'SLunarZodiac7';
  CSCLunarItems[37].Res := @SLunarZodiac8; CSCLunarItems[37].Name := 'SLunarZodiac8';
  CSCLunarItems[38].Res := @SLunarZodiac9; CSCLunarItems[38].Name := 'SLunarZodiac9';
  CSCLunarItems[39].Res := @SLunarZodiac10; CSCLunarItems[39].Name := 'SLunarZodiac10';
  CSCLunarItems[40].Res := @SLunarZodiac11; CSCLunarItems[40].Name := 'SLunarZodiac11';
  CSCLunarItems[41].Res := @SLunarZodiac12; CSCLunarItems[41].Name := 'SLunarZodiac12';
end;

procedure Register;
begin
  FillTables;
  SCRegisterResStrings('System.Holiday', CSCHolidayItems);
  SCRegisterResStrings('System.Lunar', CSCLunarItems);
end;

procedure Unregister;
begin
  SCUnregisterResStrings(CSCHolidayItems);
  SCUnregisterResStrings(CSCLunarItems);
end;

initialization
  Register;

finalization
  Unregister;

end.
