-- @databaseId sqlite
SELECT Id FROM Customer
WHERE Id IN (/*%for one : ids */ /* one:Long */1 /*%end*/)
ORDER BY Id;
