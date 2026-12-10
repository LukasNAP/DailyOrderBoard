-- DWStage discovery, part 4: Paragon Films (vendor 500627) receipt history,
-- the vendor half of the lead time the simulation draws from.
-- Same rules as the item: at least 90% received, since 2023, drop-ship left out,
-- received after the order date, capped at 150 days, over a year ignored.
-- READ ONLY. Save as comma delimited (Ctrl+Shift+F, then F5) and attach the file.
-- The deck says Paragon averages about 12.6 days.

USE DWStage;

WITH r AS (
    SELECT PBWHID AS Warehouse,
           DATEDIFF(day,
                    DATEFROMPARTS(CAST(PBORCC * 100 + PBORDT / 10000 AS int),
                                  CAST((PBORDT / 100) % 100 AS int),
                                  CAST(PBORDT % 100 AS int)),
                    ZPBLRDT) AS Days
    FROM dbo.PHDET
    WHERE PBVNNO = '500627'
      AND PBDRSH <> 'Y'
      AND ZPBLRDT IS NOT NULL AND PBORDT > 0
      AND PBQRCD >= 0.9 * PBORQT
      AND PBORCC * 100 + PBORDT / 10000 >= 2023
),
ok AS (
    SELECT Warehouse, CASE WHEN Days > 150 THEN 150 ELSE Days END AS Days
    FROM r
    WHERE Days > 0 AND Days <= 365
)
-- 1. Summary: all warehouses, and warehouse 27 alone.
SELECT 'all warehouses' AS Scope, COUNT(*) AS Receipts,
       AVG(CAST(Days AS decimal(9,2))) AS AvgDays, STDEVP(Days) AS SpreadDays
FROM ok
UNION ALL
SELECT 'warehouse 27', COUNT(*), AVG(CAST(Days AS decimal(9,2))), STDEVP(Days)
FROM ok WHERE Warehouse = '27';

-- 2. How many receipts took each number of days, all warehouses and warehouse 27.
WITH r AS (
    SELECT PBWHID AS Warehouse,
           DATEDIFF(day,
                    DATEFROMPARTS(CAST(PBORCC * 100 + PBORDT / 10000 AS int),
                                  CAST((PBORDT / 100) % 100 AS int),
                                  CAST(PBORDT % 100 AS int)),
                    ZPBLRDT) AS Days
    FROM dbo.PHDET
    WHERE PBVNNO = '500627'
      AND PBDRSH <> 'Y'
      AND ZPBLRDT IS NOT NULL AND PBORDT > 0
      AND PBQRCD >= 0.9 * PBORQT
      AND PBORCC * 100 + PBORDT / 10000 >= 2023
)
SELECT CASE WHEN Days > 150 THEN 150 ELSE Days END AS Days,
       COUNT(*) AS AllWarehouses,
       SUM(CASE WHEN Warehouse = '27' THEN 1 ELSE 0 END) AS Warehouse27
FROM r
WHERE Days > 0 AND Days <= 365
GROUP BY CASE WHEN Days > 150 THEN 150 ELSE Days END
ORDER BY Days;
