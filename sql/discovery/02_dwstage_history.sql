-- DWStage discovery, part 2: column meanings, and sales and receipt history.
-- READ ONLY. Run against DWStage on SQL03, then paste each result back.

USE DWStage;

-- 1. What dw_TableDescriptions holds (first rows, to see its shape).
SELECT TOP (20) * FROM dbo.dw_TableDescriptions;

-- 2. Descriptions for the columns the board uses, if that table carries them.
--    If this errors, paste the error: the column names come from step 1.
SELECT *
FROM dbo.dw_TableDescriptions
WHERE TableName IN ('ITBAL','PODET','POHED','PHDET','HSDET','HSHED')
ORDER BY TableName;

-- 3. Weekly shipments of TL20578000 at warehouse 27, last 20 weeks.
--    Stewart's deck: about 192 rolls a week weighted, a 2,800-roll week in early September.
SELECT DATEADD(day, -((DATEPART(weekday, ZOBIVDT) + @@DATEFIRST - 2) % 7), ZOBIVDT) AS WeekStarting,
       SUM(OBQTSH) AS UnitsShipped,
       COUNT(*)    AS Lines,
       SUM(CASE WHEN OBDRSH = 'Y' THEN OBQTSH ELSE 0 END) AS DropShipUnits
FROM dbo.HSDET
WHERE OBITNO = 'TL20578000' AND OBWHID = '27'
  AND ZOBIVDT >= DATEADD(week, -20, CAST(GETDATE() AS date))
GROUP BY DATEADD(day, -((DATEPART(weekday, ZOBIVDT) + @@DATEFIRST - 2) % 7), ZOBIVDT)
ORDER BY WeekStarting;

-- 4. The date columns on the sales history header, for one recent order of that item,
--    to see whether a ship date differs from the invoice date.
SELECT TOP (5) h.OAORNO, h.OAORGN, h.ZOAENTD, h.ZOAPSPD, h.ZOASC9D, h.ZOAINVD, h.ZOARQSD,
       d.OBQTSH, d.ZOBIVDT
FROM dbo.HSDET d
JOIN dbo.HSHED h ON h.OAHSSQ = d.OBHSSQ
WHERE d.OBITNO = 'TL20578000' AND d.OBWHID = '27'
ORDER BY d.ZOBIVDT DESC;

-- 5. Receipt history for TL20578000 at warehouse 27 (lead time).
--    Stewart's deck: 44 receipts, average 14.0 days, range 1 to 52.
WITH r AS (
    SELECT DATEFROMPARTS(CAST(PBORCC * 100 + PBORDT / 10000 AS int),
                         CAST((PBORDT / 100) % 100 AS int),
                         CAST(PBORDT % 100 AS int)) AS OrderDate,   -- PHDET has no Z order date
           ZPBLRDT AS LastReceipt
    FROM dbo.PHDET
    WHERE PBITNO = 'TL20578000' AND PBWHID = '27'
      AND ZPBLRDT IS NOT NULL AND PBORDT > 0
      AND PBQRCD >= 0.9 * PBORQT
)
SELECT COUNT(*) AS Receipts,
       AVG(CAST(DATEDIFF(day, OrderDate, LastReceipt) AS decimal(9,2))) AS AvgDays,
       MIN(DATEDIFF(day, OrderDate, LastReceipt)) AS MinDays,
       MAX(DATEDIFF(day, OrderDate, LastReceipt)) AS MaxDays,
       MIN(OrderDate) AS FirstOrder, MAX(OrderDate) AS LastOrder
FROM r
WHERE OrderDate >= '2023-01-01';
