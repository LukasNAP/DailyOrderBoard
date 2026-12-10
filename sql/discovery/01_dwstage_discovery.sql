-- DWStage discovery for the Daily Order Board. READ ONLY: every statement is a SELECT.
-- Run against DWStage on SQL03 (SQL Server Management Studio or Azure Data Studio),
-- then copy each result grid (right-click, Copy with Headers) back into the chat.
-- Each query returns a few dozen rows at most.

USE DWStage;

-- 1. Candidate tables and their row counts.
SELECT s.name AS SchemaName, t.name AS TableName,
       SUM(p.rows) AS RowCnt, t.modify_date
FROM sys.tables t
JOIN sys.schemas s    ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE t.name IN ('ITBAL','ITMST','HSHED','HSDET','POHED','PODET','PHHED','PHDET',
                 'RQHED','RQDET','IAHST','IAHST_ADJUSTMENTS','VENDR','ORHED','ORDET','ORCTL')
   OR t.name LIKE 'dw[_]%'
GROUP BY s.name, t.name, t.modify_date
ORDER BY t.name;

-- 2. Columns of the core tables, one row per table, in column order.
SELECT c.TABLE_NAME,
       STRING_AGG(CAST(c.COLUMN_NAME + ' ' + c.DATA_TYPE AS nvarchar(max)), ', ')
         WITHIN GROUP (ORDER BY c.ORDINAL_POSITION) AS Columns
FROM INFORMATION_SCHEMA.COLUMNS c
WHERE c.TABLE_NAME IN ('ITBAL','ITMST','HSHED','HSDET','POHED','PODET','PHHED','PHDET','VENDR')
GROUP BY c.TABLE_NAME
ORDER BY c.TABLE_NAME;

-- 3. Any column descriptions DWStage carries (may be empty if the replica has none).
SELECT OBJECT_NAME(ep.major_id) AS TableName, c.name AS ColumnName,
       CAST(ep.value AS nvarchar(200)) AS Description
FROM sys.extended_properties ep
JOIN sys.columns c ON c.object_id = ep.major_id AND c.column_id = ep.minor_id
WHERE ep.name = 'MS_Description'
  AND OBJECT_NAME(ep.major_id) IN ('ITBAL','HSDET','PODET','PHDET')
ORDER BY TableName, c.column_id;

-- 4. One known item, to tie columns to the board's numbers.
--    Stewart's deck: TL20578000 at warehouse 27 had 400 on hand and 400 on order
--    on December 7, from Paragon Films, $58.97 a roll.
SELECT * FROM dbo.ITBAL WHERE IBITNO = 'TL20578000' AND IBWHID = '27';
SELECT * FROM dbo.ITMST WHERE IMITNO = 'TL20578000';

-- 5. The open purchase order lines for that item (the deck says 400 due Dec 16).
SELECT TOP (20) * FROM dbo.PODET WHERE PDITNO = 'TL20578000';
