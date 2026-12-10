# Notes from Stewart's shared Claude Code session

Read December 10, 2026, from his read-only shared session "Atlantic inventory
purchase algorithm". The share starts at the Excel export work on December 10
(earlier work is not in it), and was read in full up to his "Yes, apply it" on
the due-date rule, which was still being built.

Order of the shared conversation: A+ entry Excel export, a manual refresh,
the buying schedule, the "Due for review this week" filter, expected delivery
dates on open purchase orders, his response to our review, the allocated and
backordered due-date rule, and his approval of that rule.

## How the board actually runs

- There are **two boards**: buyer LLS (Latanya) and buyer LC (Lori). On
  December 10, LLS had 307 order lines worth $2,675,940 (53 urgent,
  $635,935) and LC had 8 worth $33,930.
- The data refresh is a **5 AM scheduled task in the Claude desktop app on his
  PC**. It only runs if that PC is on and the app is open. It missed December 9
  and 10; he refreshed by hand on December 10. This is the main operational
  reason to move it to Azure.
- Each refresh pulls A+ data (about 3 minutes) and republishes both artifacts.

## Policy table, as his session states it

| Class | Review cycle | Order size | Service | Stop-buying limit | Must have sold in at least |
|---|---|---|---|---|---|
| Smooth A / B | weekly | 4 weeks | 95% (formula) | 51 days | 3 of 52 weeks |
| Smooth C | every 2 weeks | 8 weeks | 95% (formula) | 76.5 days | 3 weeks |
| Erratic A / B | weekly | 4 weeks | 95% (simulation) | 76.5 days | 3 weeks |
| Erratic C | every 2 weeks | 8 weeks | 95% (simulation) | 64 days | 3 weeks |
| Intermittent A | weekly | 4 weeks | 95% | 76.5 days | 3 weeks |
| Intermittent B | every 2 weeks | 3 weeks | 90% | 51 days | 6 weeks |
| Intermittent C | every 4 weeks | 2 weeks | 80% | 38 days | 4 weeks |
| Lumpy A | every 4 weeks | 2 weeks | 85% | 38 days | 3 weeks |
| Lumpy B | every 4 weeks | 2 weeks | 80% | 25.5 days | 6 weeks |

Lumpy C, imports, new items and no-sales items are not stocked by the board.

- For 4- and 8-week order sizes, the size shrinks toward the lead time in
  weeks, never below 3 weeks. (This is the 3-to-4 and 3-to-8 range.)
- The A+ minimum order quantity and the order multiple apply on top; the
  stop-buying limit caps the total.
- The review cycle is not enforced on the calendar: every item is checked
  every day. It only sets how much cover the reorder point carries.
- A new "class buffer" exists that keeps an item in its class until the weekly
  window moves; it had not held any item yet on December 10.

## Expected delivery dates on open purchase orders (applied December 10)

- A+ purchase order lines carry three delivery fields: due date (`PDDUDT`,
  which the board already used), requested receipt date (`PDRRDT`, almost
  always equal to the order date, so useless) and a vendor-promised flag
  (`PDDPVN`, set on 364 open lines company-wide but none for LLS or LC).
- The EDI acknowledgement (855) and ship-notice (856) tables exist in A+ but
  are not copied into DWStage.
- **A due date equal to the order date now counts as not entered.** Arrival is
  estimated as order date plus the item's lead time, shown as "estimated", and
  the buyer is asked to get a real date. 87 of Latanya's 257 open lines use an
  estimate. Overdue went 16 to 12, Stale stayed 12, Expedite went 60 to 69
  (those lines now arrive later than stock lasts).
- A green "Vendor confirmed" chip shows when `PDDPVN` is set.
- Order quantities are unchanged: they use the A+ on-order total.

## His response to our review (not yet applied to the boards)

1. **Allocated and backordered.** Confirmed ignored. On rows with them,
   allocations are about 2 weeks of demand (median). Subtracting everything
   would add 92 order-now items and about $570K. Stewart raised a better point:
   subtracting all of it double counts, because the forecast already expects
   those orders to ship. Proposed rule from the open customer order lines
   (303 lines, $1.5M):
   - past-due orders: subtract from the position;
   - orders due within lead time plus review: subtract only the part above the
     forecast for that window;
   - later orders: ignore until they come within lead time.
   Effect: about $255K instead of $570K; 127 items change, 17 newly order.
   Not tested for fill rate. **Stewart approved it ("Yes, apply it") on
   December 10; it was being wired in when we read the session.**
2. **Order size rarely applies.** Confirmed on 237 of 297 lines (median reorder
   point 78 days of demand against 25 to 77-day limits). Added setting
   `ORDER_MIN_WEEKS`, default off. 26-week replay for LLS:

   | Setting | Jun–Nov fill / avg inventory / POs | Dec–May fill / avg inventory / POs |
   |---|---|---|
   | Current | 95.1% / $7.87M / 4,526 | 95.5% / $7.00M / 4,321 |
   | 1-week minimum | 95.8% / $8.50M / 4,090 | 97.1% / $7.59M / 3,872 |
   | 2-week minimum | 96.5% / $9.21M / 3,380 | 96.6% / $8.32M / 3,192 |

   Recommendation in the session: the 1-week minimum.
3. **"Above stop-buying" overused** (same cause): only show it when the
   position is above both the stop-buying level and the reorder point plus the
   minimum.

## What this means for our rebuild

- Open purchase order due dates: apply the same "due date equal to order date
  means not entered" rule, and carry `PDDPVN`.
- The open customer order lines with due dates are a new input. In DWStage
  they are `ORDET`/`ORHED` (open orders); we need their requested ship dates.
- `ORDER_MIN_WEEKS` and the due-date rule belong in `config.Setting` once he
  decides.
- The code itself was not readable from the share view (commands are
  collapsed), so the remaining rule gaps (item selection, cost conversion,
  lead spread, some demand lines) are still open.
