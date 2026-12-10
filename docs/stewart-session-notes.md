# Notes from Stewart's shared Claude Code session

Read December 10, 2026, from his read-only shared session "Atlantic inventory
purchase algorithm" (only the latest part of the conversation was loaded).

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
   Not tested for fill rate. Waiting on his yes.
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

- The open customer order lines with due dates are a new input. In DWStage
  they are `ORDET`/`ORHED` (open orders); we need their requested ship dates.
- `ORDER_MIN_WEEKS` and the due-date rule belong in `config.Setting` once he
  decides.
- The code itself was not readable from the share view (commands are
  collapsed), so the remaining rule gaps (item selection, cost conversion,
  lead spread, some demand lines) are still open.
