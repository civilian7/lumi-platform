{ 이 파일은 gen-resstrings.ps1 이 생성합니다. 직접 고치지 마세요. }
unit SCResStrings.Holiday;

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
  SCLang,
  SCHoliday,
  SCLunar;
{$ENDREGION}

const
  CSCHolidayItems: array[0..14] of TSCResStringItem = (
    (Res: @SHolidayYearOutOfRange; Name: 'SHolidayYearOutOfRange'),
    (Res: @SHolidayNewYearsDay; Name: 'SHolidayNewYearsDay'),
    (Res: @SHolidayIndependenceMovementDay; Name: 'SHolidayIndependenceMovementDay'),
    (Res: @SHolidayChildrensDay; Name: 'SHolidayChildrensDay'),
    (Res: @SHolidayMemorialDay; Name: 'SHolidayMemorialDay'),
    (Res: @SHolidayLiberationDay; Name: 'SHolidayLiberationDay'),
    (Res: @SHolidayNationalFoundationDay; Name: 'SHolidayNationalFoundationDay'),
    (Res: @SHolidayHangulDay; Name: 'SHolidayHangulDay'),
    (Res: @SHolidayChristmas; Name: 'SHolidayChristmas'),
    (Res: @SHolidaySeollalEve; Name: 'SHolidaySeollalEve'),
    (Res: @SHolidaySeollal; Name: 'SHolidaySeollal'),
    (Res: @SHolidayChuseokEve; Name: 'SHolidayChuseokEve'),
    (Res: @SHolidayChuseok; Name: 'SHolidayChuseok'),
    (Res: @SHolidayBuddhaBirthday; Name: 'SHolidayBuddhaBirthday'),
    (Res: @SHolidaySubstitute; Name: 'SHolidaySubstitute')
  );
  CSCLunarItems: array[0..41] of TSCResStringItem = (
    (Res: @SLunarYearOutOfConversionRange; Name: 'SLunarYearOutOfConversionRange'),
    (Res: @SSolarDateOutOfConversionRange; Name: 'SSolarDateOutOfConversionRange'),
    (Res: @SLunarConversionFailed; Name: 'SLunarConversionFailed'),
    (Res: @SLunarMonthInvalid; Name: 'SLunarMonthInvalid'),
    (Res: @SLunarNoLeapMonth; Name: 'SLunarNoLeapMonth'),
    (Res: @SLunarDayOutOfRange; Name: 'SLunarDayOutOfRange'),
    (Res: @SLunarToString; Name: 'SLunarToString'),
    (Res: @SLunarLeapPrefix; Name: 'SLunarLeapPrefix'),
    (Res: @SLunarGan1; Name: 'SLunarGan1'),
    (Res: @SLunarGan2; Name: 'SLunarGan2'),
    (Res: @SLunarGan3; Name: 'SLunarGan3'),
    (Res: @SLunarGan4; Name: 'SLunarGan4'),
    (Res: @SLunarGan5; Name: 'SLunarGan5'),
    (Res: @SLunarGan6; Name: 'SLunarGan6'),
    (Res: @SLunarGan7; Name: 'SLunarGan7'),
    (Res: @SLunarGan8; Name: 'SLunarGan8'),
    (Res: @SLunarGan9; Name: 'SLunarGan9'),
    (Res: @SLunarGan10; Name: 'SLunarGan10'),
    (Res: @SLunarJi1; Name: 'SLunarJi1'),
    (Res: @SLunarJi2; Name: 'SLunarJi2'),
    (Res: @SLunarJi3; Name: 'SLunarJi3'),
    (Res: @SLunarJi4; Name: 'SLunarJi4'),
    (Res: @SLunarJi5; Name: 'SLunarJi5'),
    (Res: @SLunarJi6; Name: 'SLunarJi6'),
    (Res: @SLunarJi7; Name: 'SLunarJi7'),
    (Res: @SLunarJi8; Name: 'SLunarJi8'),
    (Res: @SLunarJi9; Name: 'SLunarJi9'),
    (Res: @SLunarJi10; Name: 'SLunarJi10'),
    (Res: @SLunarJi11; Name: 'SLunarJi11'),
    (Res: @SLunarJi12; Name: 'SLunarJi12'),
    (Res: @SLunarZodiac1; Name: 'SLunarZodiac1'),
    (Res: @SLunarZodiac2; Name: 'SLunarZodiac2'),
    (Res: @SLunarZodiac3; Name: 'SLunarZodiac3'),
    (Res: @SLunarZodiac4; Name: 'SLunarZodiac4'),
    (Res: @SLunarZodiac5; Name: 'SLunarZodiac5'),
    (Res: @SLunarZodiac6; Name: 'SLunarZodiac6'),
    (Res: @SLunarZodiac7; Name: 'SLunarZodiac7'),
    (Res: @SLunarZodiac8; Name: 'SLunarZodiac8'),
    (Res: @SLunarZodiac9; Name: 'SLunarZodiac9'),
    (Res: @SLunarZodiac10; Name: 'SLunarZodiac10'),
    (Res: @SLunarZodiac11; Name: 'SLunarZodiac11'),
    (Res: @SLunarZodiac12; Name: 'SLunarZodiac12')
  );

procedure Register;
begin
  SCRegisterResStrings('SCHoliday', CSCHolidayItems);
  SCRegisterResStrings('SCLunar', CSCLunarItems);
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
