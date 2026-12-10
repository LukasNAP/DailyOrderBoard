# The reorder formula, as Stewart documented it

Summarized from Stewart Whitmire's deck *Reorder_Formula_Explained_2026-12-07*
(built from the December 7, 2026 board for buyer LLS). The deck itself lives in
his OneDrive; this is the reference for the rebuild.

## 1. Weekly demand
- Units shipped from the warehouse each Monday-to-Sunday week, last 52 complete weeks.
- Drop-ship lines left out; credits count as negatives; a week never goes below zero.
- Any week above 5 times the median selling week is capped at that.
- Weeks weighted by age, halving every 26 weeks.
- Result: weighted average (weekly demand) and weighted spread.

## 2. Pattern and rank
- **How often it sells:** weeks observed divided by weeks with a sale, last 52. At most 3 means it sells at least 1 week in 3.
- **How evenly:** coefficient of variation squared of 4-week totals, threshold 0.49.
- Smooth (often, even), Erratic (often, uneven), Intermittent (gaps, even), Lumpy (gaps, uneven).
- **Rank** within each warehouse by 12-month cost of sales: first 80% A, next 15% B, rest C.
- **Stocking test:** at least 3 selling weeks in 52, more for slow B and C patterns. Failures are "Buy to order". Imports, new items and no-sales items are left to the buyer.

## 3. Lead time
- Every received purchase order line since 2023: days from order date to last receipt, counted once at least 90% has arrived.
- Receipts over 150 days capped; over a year ignored.
- Item history blended with the vendor's: item weight is n / (n + 4), n being the item's own receipts at that warehouse.
- The spread also includes how far the item and vendor averages differ.
- Fewer than 3 receipts anywhere: 30 days, give or take 10.

## 4. Reorder point
- **Smooth:** demand × (lead + review weeks) + z × √[(lead + review) × spread² + demand² × lead spread²]. Lead time at least 1 week.
- **Everything else, by simulation:** 600 trials. Each draws a real receipt time, rounds to whole weeks, adds review weeks, draws that many weeks from the last 52 (recent weeks more often, capped at 5 × median), and adds them up. The reorder point is the total at the service level (the 570th of 600 at 95%). Seeded from item and warehouse.

## Settings by pattern

| Pattern | Method | Service | Review weeks | Order weeks | Stop-buying limit |
|---|---|---|---|---|---|
| Smooth A, B | Formula | 95% | 1 | 3 to 4 | 51 days |
| Smooth C | Formula | 95% | 2 | 3 to 8 | 76.5 days |
| Erratic A, B | Simulation | 95% | 1 | 3 to 4 | 76.5 days |
| Erratic C | Simulation | 95% | 2 | 3 to 8 | 64 days |
| Intermittent A | Simulation | 95% | 1 | 3 to 4 | 76.5 days |
| Intermittent B | Simulation | 90% | 2 | 3 | 51 days |
| Intermittent C | Simulation | 80% | 4 | 2 | 38 days |
| Lumpy A | Simulation | 85% | 4 | 2 | 38 days |
| Lumpy B | Simulation | 80% | 4 | 2 | 25.5 days |

Stop-buying limits are 85% of the Playbook values (60, 90, 75, 45, 30 days),
set December 7. Lumpy C, imports, new items and no-sales items get no suggestion.

## 5. Target
The smaller of (reorder point + order weeks × weekly demand) and (limit days ×
daily demand). If the reorder point is above the limit, the limit rises to the
reorder point: protection wins over the cap.

## 6. Order quantity
Order when on hand + on order is at or below the reorder point. Quantity is the
target minus that position, raised to any A+ or team minimum, rounded up to the
order multiple. **Allocated stock is shown but deliberately not subtracted.**

The order multiple is estimated from the item's purchase order lines in the last
two years across all warehouses: the largest number dividing at least 90% of
them, with at least 6 lines and 3 different sizes. Buyers can confirm or
correct it; a saved value applies to every warehouse.

## 7. Urgent
On hand + on order is less than weekly demand × lead time in weeks. Urgent
changes the order of work, not the quantity.

## Why 95% service and the 85% limit (back-test)
Replay of the last 26 weeks of LLS demand, settings computed from data available
on June 1:

| Setting | Unit fill rate | Average inventory | Weeks of demand |
|---|---|---|---|
| Higher service (98%) | 96.5% | $9.43M | 8.3 |
| Playbook limits, 95% | 95.1% | $8.46M | 7.5 |
| **85% stop-buying limit (now)** | **95.4%** | **$7.82M** | **6.9** |
| 90% service instead of 95% | 94.1% | $7.69M | 6.8 |
| 75% stop-buying limit | 94.9% | $7.62M | 6.7 |

About $700,000 of inventory per point of fill rate. The 85% limit saves about
$640,000 at the same fill rate, in exchange for about 15% more, smaller purchase
order lines. Limits of the test: each line starts at its target, demand is what
shipped, and vendor minimums and truckloads are not modelled.

## Known weak spots (slide 19)
- Lead times to the last receipt include planned forward orders, which inflate the spread.
- Demand is what shipped, so stockout weeks understate true demand.
- Vendor minimums, truckloads and price breaks are not yet in the quantity.
