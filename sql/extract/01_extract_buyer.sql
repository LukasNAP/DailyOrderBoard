-- Daily Order Board extract for one buyer, from DWStage. READ ONLY: it reads
-- DWStage and writes only to temporary tables that vanish when the window closes.
--
-- Run against DWStage on SQL03 with Results to File (Ctrl+Shift+F, then F5),
-- comma delimited with headers. Expect a few minutes and a file of a few MB.
-- It returns eight result sets, each starting with a uniquely named first column.

USE DWStage;
SET NOCOUNT ON;

DECLARE @buyer char(3) = 'LLS';
DECLARE @thisMonday date = DATEADD(day, -((DATEPART(weekday, GETDATE()) + @@DATEFIRST - 2) % 7), CAST(GETDATE() AS date));
DECLARE @yearAgo date = DATEADD(month, -12, @thisMonday);

-- Purchase order lines in the last 12 months, open and closed, with their buyer.
IF OBJECT_ID('tempdb..#poLines') IS NOT NULL DROP TABLE #poLines;
SELECT d.PDITNO AS Item, d.PDWHID AS Wh, h.PHBUYR AS Buyer, d.ZPDORDT AS OrderDate
INTO #poLines
FROM dbo.PODET d JOIN dbo.POHED h ON h.PHCONO = d.PDCONO AND h.PHORID = d.PDORID
WHERE d.ZPDORDT >= @yearAgo
UNION ALL
SELECT d.PBITNO, d.PBWHID, h.PABUYR,
       DATEFROMPARTS(CAST(d.PBORCC * 100 + d.PBORDT / 10000 AS int), CAST((d.PBORDT / 100) % 100 AS int), CAST(d.PBORDT % 100 AS int))
FROM dbo.PHDET d JOIN dbo.PHHED h ON h.PACONO = d.PBCONO AND h.PAORID = d.PBORID
WHERE d.PBORDT > 0 AND d.PBORCC * 100 + d.PBORDT / 10000 >= YEAR(@yearAgo) - 1;
DELETE FROM #poLines WHERE OrderDate < @yearAgo;

-- Items where this buyer is on most of the item's purchase order lines.
IF OBJECT_ID('tempdb..#items') IS NOT NULL DROP TABLE #items;
SELECT Item,
       SUM(CASE WHEN Buyer = @buyer THEN 1 ELSE 0 END) AS BuyerLines,
       COUNT(*) AS AllLines
INTO #items
FROM #poLines
GROUP BY Item
HAVING SUM(CASE WHEN Buyer = @buyer THEN 1 ELSE 0 END) * 2 > COUNT(*);

-- 1. The items chosen, and this buyer's share.
SELECT RTRIM(Item) AS SelItem, BuyerLines, AllLines FROM #items ORDER BY Item;

-- 2. Item balance and item master for every warehouse those items are in.
SELECT RTRIM(b.IBITNO) AS BalItem, b.IBWHID AS Wh, RTRIM(b.IBVNNO) AS Vendor,
       b.IBOHQ1 AS OnHand, b.IBAQT1 AS Allocated, b.IBBOQ1 AS Backordered, b.IBPOQ1 AS OnOrder,
       b.IBAVCS AS AvgCost, b.IBMNOQ AS MinOrderQty, b.IBABCC AS AbcCode, b.IBSUSP AS WhSuspend,
       b.IBDRSH AS WhDropShip, b.IBFCST AS Forecast,
       RTRIM(m.IMITD1) AS Descr1, RTRIM(m.IMITD2) AS Descr2, RTRIM(m.IMUNM1) AS Uom,
       m.IMSUSP AS ItemSuspend, RTRIM(v.PVVNNM) AS VendorName
FROM dbo.ITBAL b
JOIN #items i ON i.Item = b.IBITNO
LEFT JOIN dbo.ITMST m ON m.IMITNO = b.IBITNO
LEFT JOIN dbo.VENDR v ON v.PVVNNO = b.IBVNNO
ORDER BY b.IBITNO, b.IBWHID;

-- 3. Weekly shipments, 52 complete weeks before this Monday, by invoice date,
--    drop-ship lines out. Only weeks with shipments; zero weeks are filled in later.
SELECT RTRIM(d.OBITNO) AS WkItem, d.OBWHID AS Wh,
       DATEADD(day, -((DATEPART(weekday, d.ZOBIVDT) + @@DATEFIRST - 2) % 7), d.ZOBIVDT) AS WeekStarting,
       SUM(d.OBQTSH) AS Units
FROM dbo.HSDET d
JOIN #items i ON i.Item = d.OBITNO
WHERE d.ZOBIVDT >= DATEADD(week, -52, @thisMonday) AND d.ZOBIVDT < @thisMonday
  AND d.OBDRSH <> 'Y'
GROUP BY d.OBITNO, d.OBWHID, DATEADD(day, -((DATEPART(weekday, d.ZOBIVDT) + @@DATEFIRST - 2) % 7), d.ZOBIVDT)
ORDER BY d.OBITNO, d.OBWHID, WeekStarting;

-- 4. Item receipts since 2023 (at least 90% received), with the drop-ship flag.
--    The engine leaves out drop-ship lines and receipts on or before the order date.
SELECT RTRIM(d.PBITNO) AS RcItem, d.PBWHID AS Wh, RTRIM(d.PBVNNO) AS Vendor, d.PBDRSH AS DropShip,
       DATEDIFF(day, DATEFROMPARTS(CAST(d.PBORCC * 100 + d.PBORDT / 10000 AS int),
                                   CAST((d.PBORDT / 100) % 100 AS int), CAST(d.PBORDT % 100 AS int)),
                d.ZPBLRDT) AS Days
FROM dbo.PHDET d
JOIN #items i ON i.Item = d.PBITNO
WHERE d.ZPBLRDT IS NOT NULL AND d.PBORDT > 0
  AND d.PBQRCD >= 0.9 * d.PBORQT
  AND d.PBORCC * 100 + d.PBORDT / 10000 >= 2023
ORDER BY d.PBITNO, d.PBWHID;

-- 5. Receipt days for each vendor of those items, all warehouses, same rules,
--    as counts per number of days.
WITH v AS (SELECT DISTINCT b.IBVNNO AS Vendor FROM dbo.ITBAL b JOIN #items i ON i.Item = b.IBITNO),
r AS (
    SELECT d.PBVNNO AS Vendor,
           DATEDIFF(day, DATEFROMPARTS(CAST(d.PBORCC * 100 + d.PBORDT / 10000 AS int),
                                       CAST((d.PBORDT / 100) % 100 AS int), CAST(d.PBORDT % 100 AS int)),
                    d.ZPBLRDT) AS Days
    FROM dbo.PHDET d JOIN v ON v.Vendor = d.PBVNNO
    WHERE d.PBDRSH <> 'Y' AND d.ZPBLRDT IS NOT NULL AND d.PBORDT > 0
      AND d.PBQRCD >= 0.9 * d.PBORQT
      AND d.PBORCC * 100 + d.PBORDT / 10000 >= 2023
)
SELECT RTRIM(Vendor) AS VrVendor, CASE WHEN Days > 150 THEN 150 ELSE Days END AS Days, COUNT(*) AS Receipts
FROM r
WHERE Days > 0 AND Days <= 365
GROUP BY Vendor, CASE WHEN Days > 150 THEN 150 ELSE Days END
ORDER BY Vendor, Days;

-- 6. Open purchase order lines for those items.
SELECT d.PDCONO AS OpCompany, RTRIM(d.PDORID) AS PoNumber, d.PDLNSQ AS Line,
       RTRIM(d.PDITNO) AS Item, d.PDWHID AS Wh, RTRIM(d.PDVNNO) AS Vendor, h.PHBUYR AS Buyer,
       RTRIM(h.PHOUSR) AS EnteredBy, d.PDORQT AS Ordered, d.PDQRCD AS Received,
       d.ZPDORDT AS OrderDate, d.ZPDDUDT AS DueDate, d.ZPDLRDT AS LastReceipt,
       d.PDLNST AS LineStatus, d.PDDRSH AS DropShip, d.PDCAVC AS Cost
FROM dbo.PODET d
JOIN dbo.POHED h ON h.PHCONO = d.PDCONO AND h.PHORID = d.PDORID
JOIN #items i ON i.Item = d.PDITNO
ORDER BY d.PDITNO, d.PDWHID, d.ZPDDUDT;

-- 7. Open customer order lines for those items (Stewart's due-date rule for
--    allocated and backordered stock). On an open order, ODQTSH is the quantity
--    set to ship and ODBOQT the backordered quantity. Due date from ODDUCC/ODDUDT.
SELECT RTRIM(d.ODITNO) AS CoItem, d.ODWHID AS Wh, d.ODCONO AS Company, RTRIM(d.ODORNO) AS OrderNo,
       d.ODORGN AS Gen, d.ODORSQ AS Seq, d.ODCSNO AS Customer, d.ODORTP AS OrderType, d.ODORST AS LineStatus,
       h.OHORST AS OrderStatus, d.ODDRSH AS DropShip,
       d.ODQTOR AS Ordered, d.ODQTSH AS ToShip, d.ODBOQT AS Backordered,
       CASE WHEN d.ODDUDT > 0 THEN DATEFROMPARTS(CAST(d.ODDUCC * 100 + d.ODDUDT / 10000 AS int),
                                                 CAST((d.ODDUDT / 100) % 100 AS int), CAST(d.ODDUDT % 100 AS int)) END AS DueDate,
       h.ZOHETDT AS Entered, h.ZOHRSDT AS RequestedShip, h.ZOHPPDT AS PickSlipPrinted
FROM dbo.ORDET d
JOIN dbo.ORHED h ON h.OHCONO = d.ODCONO AND h.OHORNO = d.ODORNO AND h.OHORGN = d.ODORGN
JOIN #items i ON i.Item = d.ODITNO
ORDER BY d.ODITNO, d.ODWHID, DueDate;

-- 8. The order type and status codes in use across all open orders, to read
--    which mean quotes, drop ships, and shipped or invoiced.
SELECT d.ODORTP AS CodeOrderType, d.ODORST AS LineStatus, h.OHORST AS OrderStatus,
       d.ODDRSH AS DropShip, COUNT(*) AS Lines,
       SUM(d.ODQTSH) AS ToShip, SUM(d.ODBOQT) AS Backordered
FROM dbo.ORDET d
JOIN dbo.ORHED h ON h.OHCONO = d.ODCONO AND h.OHORNO = d.ODORNO AND h.OHORGN = d.ODORGN
GROUP BY d.ODORTP, d.ODORST, h.OHORST, d.ODDRSH
ORDER BY Lines DESC;
