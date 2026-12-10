-- DWStage discovery, part 5: open customer orders (ORDET/ORHED), the input to
-- Stewart's due-date rule for allocated and backordered stock.
-- READ ONLY. Save as comma delimited (Ctrl+Shift+F, then F5) and attach the file.

USE DWStage;

-- 1. Columns of the open order tables, one row per table.
SELECT c.TABLE_NAME AS ColTable,
       STRING_AGG(CAST(c.COLUMN_NAME + ' ' + c.DATA_TYPE AS nvarchar(max)), ', ')
         WITHIN GROUP (ORDER BY c.ORDINAL_POSITION) AS Columns
FROM INFORMATION_SCHEMA.COLUMNS c
WHERE c.TABLE_NAME IN ('ORDET', 'ORHED')
GROUP BY c.TABLE_NAME;

-- 2. Every open order line for 02-98870 at warehouse 13, all columns.
--    The board (December 10, 12:32 PM) says 250 are past due to customers,
--    with 250 allocated and 2,152 on hand.
SELECT * FROM dbo.ORDET WHERE ODITNO = '02-98870' AND ODWHID = '13';

-- 3. The headers of those orders, all columns.
SELECT h.*
FROM dbo.ORHED h
WHERE EXISTS (SELECT 1 FROM dbo.ORDET d
              WHERE d.ODITNO = '02-98870' AND d.ODWHID = '13'
                AND d.ODCONO = h.OHCONO AND d.ODORNO = h.OHORNO);
