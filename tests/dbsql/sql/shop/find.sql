SELECT Id, Name, City FROM Customer
WHERE 1 = 1
/*%if city != null */
  AND City = /* city:String */'Seoul'
/*%end*/
/*%if minId != null */
  AND Id > /* minId:Long */1
/*%end*/
ORDER BY /*$ column */Id
