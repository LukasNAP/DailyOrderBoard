# DWStage mapping

DWStage on SQL03 (Windows sign-in). Tables are replicas of the A+ files with
the same column names, plus `STAMP` (last change), `RowID`, `CREATED`, and
`Z`-prefixed real `date` columns beside A+'s packed numeric dates
(`ZPDDUDT` for `PDDUDT`, and so on). Use the `Z` dates.

## Confirmed against the board (December 10, 2026)

Item TL20578000, warehouse 27. The board's values match DWStage exactly:

| Board field | Board value | DWStage column | Value |
|---|---|---|---|
| On hand | 760 | `ITBAL.IBOHQ1` | 760.000 |
| On order | 40 | `ITBAL.IBPOQ1` | 40.000 |
| Allocated | 0 | `ITBAL.IBAQT1` | 0.000 |
| Backordered | 0 | `ITBAL.IBBOQ1` | 0.000 |
| Unit cost | 59.6291 | `ITBAL.IBAVCS` (average cost) | 59.62911 |
| A+ minimum order quantity | 0 | `ITBAL.IBMNOQ` | 0 |
| Last PO 2026-12-02, 400 | | `PODET` PO 829303 line 10 | ordered 400, received 360 on 2026-12-07 |

On December 7 the board showed 400 on hand and 400 on order. The 360 rolls
received that day moved on hand to 760 and on order to 40, which is exactly
what `IBOHQ1` and `IBPOQ1` show now.

`IBPOQ1` excludes drop-ship purchase orders: PO 828413 (480 rolls, warehouse
27, `PDDRSH = Y`) is open but not counted.

## Tables

| Need | Table | Key columns | Notes |
|---|---|---|---|
| Item balance per warehouse | `ITBAL` (330,543 rows) | `IBITNO`, `IBWHID` | Quantities in unit 1 (stocking unit). `IBVNNO` primary vendor, `IBABCC` ABC code, `IBFCST` planned by IM&P, `IBMNO1`/`IBMXO1` A+ min and max on hand, `IBSUSP` suspend code, `IBDRSH` drop-ship. |
| Item master | `ITMST` (227,093) | `IMITNO` | `IMITD1`/`IMITD2` descriptions, `IMUNM1` stocking unit, `IMITCL` class, `IMSUSP` suspend (`S` = suspended), `IMVNNO` vendor. Mostly company 0. |
| Open purchase order lines | `PODET` (41,760) | `PDCONO`, `PDORID`, `PDLNSQ` | `PDITNO`, `PDWHID`, `PDVNNO`, `PDORQT` ordered, `PDQRCD` received, open = ordered minus received, `ZPDORDT` order date, `ZPDDUDT` due date, `ZPDLRDT` last receipt, `PDLNST` line status (`O` open), `PDDRSH` drop-ship, `PDSOCD` special order, `PDCAVC` cost. |
| Open purchase order headers | `POHED` (21,570) | `PHCONO`, `PHORID` | `PHBUYR` buyer code, `PHVNNO` vendor, `PHOUSR` entered by, `PHAPCD` approval code, `PHDRSH` drop-ship. |
| Closed purchase orders (lead time history) | `PHDET` (1.71 million) / `PHHED` (812,315) | `PBCONO`, `PBORID`, `PBLNSQ` | Same layout as `PODET`/`POHED` with `PB`/`PA` prefixes. `ZPBLRDT` last receipt minus order date gives lead time. `PABUYR` buyer. |
| Sales history (shipments) | `HSDET` (12.1 million) / `HSHED` (2.86 million) | `OBCONO`, `OBORNO`, `OBORGN`, `OBHSSQ` | `OBITNO`, `OBWHID`, `OBQTSH` quantity shipped, `OBCSNO` customer, `OBDRSH` drop-ship, `ZOBIVDT` invoice date. **Confirmed:** the board's weekly demand is `OBQTSH` grouped by `ZOBIVDT` into Monday-to-Sunday weeks (all 8 selling weeks of TL20578000/27 match its chart; an order shipped Oct 8 and invoiced Oct 12 counts in the week of Oct 12). `HSHED` joins on `OAHSSQ = OBHSSQ` and carries entered, pick, ship-confirm, invoice and requested dates. |
| Open customer orders | `ORDET` / `ORHED` (join on company, order, generation) | `ODCONO`, `ODORNO`, `ODORGN`, `ODORSQ` | `ODITNO`, `ODWHID`, `ODQTOR` ordered, `ODQTSH` quantity set to ship, `ODBOQT` backordered, `ODDUCC`/`ODDUDT` line due date (no `Z` column), `ODORTP` order type, `ODORST` line status, `ODDRSH` drop-ship. Header: `OHORST` status, `ZOHETDT` entered, `ZOHRSDT` requested ship, `ZOHPPDT` pick slip printed. **Confirmed:** 02-98870/13 order CG7M3, 250 set to ship, due 2026-11-25, unshipped, is the board's 250 past due. |
| Vendors | `VENDR` (24,170) | `PVVNNO` | `PVVNNM` name, `PVLDTM` vendor lead time, `PVMOVL` minimum order value, `PVBUYR` buyer, `PVEMPO` email. |
| Table descriptions | `dw_TableDescriptions` (3,728) | `Table_Name` | One description per A+ table (`Database`, `Schema`, `Table_Name`, `Table_Type`, `Description`, `SourceApplication`, `DateControlCol`, `LastUpdate`). No column descriptions. |

Not used: `IAHST` and `IAHST_ADJUSTMENTS` (inventory transactions), and the
older `DW_ITDMD_*`/`DW_ITMSA_*` tables, last refreshed in 2025. `dw_CustItemSalesInfo`
(1.5 million rows, refreshed daily) may be a ready-made sales summary; to check.

## Open questions

1. ~~Which date counts a week of shipments?~~ Invoice date (confirmed).
2. Do shipped-but-not-invoiced lines in `ORDET` need adding to `HSDET`?
3. The board's "next due" was blank today although 40 rolls are still due on
   PO 829303. It may only count lines with nothing received yet.

## Formula inputs reproduced exactly (TL20578000, warehouse 27)

| | Stewart's deck | DWStage, via `engine/inputs.py` |
|---|---|---|
| Selling weeks of 52 | 26 | 26 |
| Median selling week, cap | 320, 1,600 | 320, 1,600 |
| Weighted weekly demand | 192.4 | 192.4 |
| Weekly spread | 306.8 | 306.8 |
| Item receipts | 44 | 44 |
| Average days, range | 14.0, 1 to 52 | 14.02, 1 to 52 |
| Blended lead time (vendor about 12.6) | 13.9 | 13.9 |

Rules confirmed:

- **Demand:** `HSDET.OBQTSH`, drop-ship lines out, grouped by `ZOBIVDT` into
  Monday-to-Sunday weeks, the 52 complete weeks before this Monday, zero
  weeks included. Weeks capped at 5 times the median selling week. Weights
  halve every 26 weeks counting back from the newest week. The spread is the
  weighted population standard deviation.
- **Lead time:** `PHDET` lines at least 90% received, since 2023, days from
  order date (`PBORCC`/`PBORDT`, no `Z` column) to `ZPBLRDT`. **Drop-ship
  lines (`PBDRSH = Y`) and lines received on or before the order date are left
  out**: for this item that removes 28 drop-ship lines and 2 with receipts
  11 and 24 days before the order, taking 74 receipts to 44.

## Vendor lead time and the simulation check (December 10, 2026)

Paragon Films (500627), same receipt rules: 7,753 receipts across all
warehouses averaging 13.0 days, and 514 at warehouse 27 averaging 15.1. Only
the all-warehouses figure reproduces the board's blend: 44/48 × 14.02 +
4/48 × 13.05 = **13.94 days, spread 10.72** (board 13.9 and 10.8). So the
vendor history is the vendor across every warehouse. (The deck's "about 12.6"
is likely a rounded or slightly differently filtered figure.)

Simulation for TL20578000/27, 600 trials, run 200 times with different seeds,
median of the runs:

| Percentile | Deck | Lead rounded to nearest week | Lead rounded up |
|---|---|---|---|
| 50th | 480 | 400 | 480 |
| 80th | 1,000 | 880 | 1,000 |
| 90th | 1,520 | 1,400 | 1,600 |
| **95th (reorder point)** | **1,880** | **1,840** (runs range 1,680 to 1,960) | 2,000 |
| 99th | 2,320 | 2,600 | 2,800 |

The method reproduces the deck's reorder point within the simulation's own
run-to-run variation, but neither rounding rule matches every percentile, so
the exact sampling detail (rounding, and how weeks are drawn within a trial)
needs Stewart's code. `engine.simulated_reorder_point()` follows the deck:
nearest week, at least 1, plus review weeks.

## Open customer orders: which lines count as owed (December 10, 2026)

Tested against the owed quantities on Stewart's 12:32 PM board (`owePast` +
`oweIn` + `oweLater`). Best rule so far:

- **Order types `O` (regular) and `B` (back order).** Leave out `Q` (quote),
  `R` (return or credit, negative quantities), `I` (invoice only), `M` (master
  or blanket; releases are made against it) and `F` (future, not due yet).
- **Line status 1, 2 or 9.** Confirmed meanings (December 10, from a check of
  DWStage open orders): 1 = ready for pick slip, 2 = pick slip printed,
  3 = ready for invoice (shipped), 4 = invoiced and waiting for the overnight
  move to history, 9 = not released for picking. On regular orders, 9 means
  held (all but one carry a line hold code in `ODOHLD`, commonly RP, IV, PM,
  RG, LE, GM, CR); on back orders it is their normal resting state, waiting on
  stock or the requested ship date. Both are still owed, so 9 counts; 3 and 4
  are shipped, so they don't. Held orders are `OHORST = '9'` with a non-blank
  `ODOHLD` on at least one line.
- **Drop-ship lines (`ODDRSH = Y`) left out.** Lines with a blank drop-ship
  flag are non-item lines with no quantity.
- **Owed quantity = `ODQTSH` + `ODBOQT`.**

On the 216 item-warehouse rows both sides chose, this matches the board exactly
on 168. The misses checked so far are timing: **DWStage updates during the
day** (lines here have pick slips printed today), while the board's data was
pulled this morning, so lines that shipped or were entered since then differ.
A fair comparison needs both taken at the same time.

DWStage being near real time also means the nightly job is not tied to an
overnight load window.
