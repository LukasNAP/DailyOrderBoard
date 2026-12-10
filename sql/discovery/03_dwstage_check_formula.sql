-- DWStage discovery, part 3: the inputs to the demand and lead time formulas
-- for TL20578000 at warehouse 27, to check them against Stewart's deck.
-- READ ONLY. Run against DWStage on SQL03, then paste both results back.

USE DWStage;

-- 1. 52 complete weeks of shipments, one row per week including zero weeks.
--    Weeks run Monday to Sunday and are grouped by invoice date (confirmed
--    December 10). The deck: weighted average 192.4, spread 306.8, 26 selling weeks.
DECLARE @thisMonday date = DATEADD(day, -((DATEPART(weekday, GETDATE()) + @@DATEFIRST - 2) % 7), CAST(GETDATE() AS date));
WITH weeks AS (
    SELECT TOP (52) DATEADD(week, -ROW_NUMBER() OVER (ORDER BY (SELECT 1)), @thisMonday) AS WeekStarting
    FROM sys.all_objects
),
sales AS (
    SELECT DATEADD(day, -((DATEPART(weekday, ZOBIVDT) + @@DATEFIRST - 2) % 7), ZOBIVDT) AS WeekStarting,
           SUM(CASE WHEN OBDRSH = 'Y' THEN 0 ELSE OBQTSH END) AS Units
    FROM dbo.HSDET
    WHERE OBITNO = 'TL20578000' AND OBWHID = '27'
      AND ZOBIVDT >= DATEADD(week, -52, @thisMonday) AND ZOBIVDT < @thisMonday
    GROUP BY DATEADD(day, -((DATEPART(weekday, ZOBIVDT) + @@DATEFIRST - 2) % 7), ZOBIVDT)
)
SELECT w.WeekStarting, ISNULL(s.Units, 0) AS Units
FROM weeks w LEFT JOIN sales s ON s.WeekStarting = w.WeekStarting
ORDER BY w.WeekStarting;

-- 2. Every receipt since 2023, with the drop-ship and special-order flags,
--    to see which ones the deck's 44 receipts leave out.
SELECT PBCONO, PBORID, PBLNSQ, PBVNNO, PBDRSH AS DropShip, PBSOCD AS SpecialOrder,
       PBORQT AS Ordered, PBQRCD AS Received,
       DATEFROMPARTS(CAST(PBORCC * 100 + PBORDT / 10000 AS int),
                     CAST((PBORDT / 100) % 100 AS int),
                     CAST(PBORDT % 100 AS int)) AS OrderDate,
       ZPBLRDT AS LastReceipt,
       DATEDIFF(day, DATEFROMPARTS(CAST(PBORCC * 100 + PBORDT / 10000 AS int),
                                   CAST((PBORDT / 100) % 100 AS int),
                                   CAST(PBORDT % 100 AS int)), ZPBLRDT) AS Days
FROM dbo.PHDET
WHERE PBITNO = 'TL20578000' AND PBWHID = '27'
  AND ZPBLRDT IS NOT NULL AND PBORDT > 0
  AND PBQRCD >= 0.9 * PBORQT
  AND PBORCC * 100 + PBORDT / 10000 >= 2023
ORDER BY OrderDate;
