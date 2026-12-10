# Daily Order Board reorder engine (rebuilt)

A Python rebuild of the reorder logic in Stewart Whitmire's Daily Order Board,
worked out from the board's published data rather than from its source code,
which is not in the artifact. Validated against the board data dated
December 10, 2026 (688 stocked item and warehouse rows for buyer LLS).

```
python3 validate.py rows.json
```

## How well it matches

| Calculation | Match |
|---|---|
| Order size in weeks | 688 of 688 |
| Order-up-to level | 688 of 688 |
| Urgent flag | 688 of 688 |
| Raw order quantity | 687 of 688 |
| Status (Order now, OK, Above stop-buying) | 684 of 688 |
| Rounded order quantity | 683 of 688 |
| Reorder point, Smooth items | 230 of 249 within 0.5%, 239 within 2% |
| Reorder point, other patterns | simulation from Stewart's deck; on his worked example it gives 1,840 against his 1,880, inside its own run-to-run range (1,680 to 1,960). Exact match needs his code. |

The few rounded-quantity differences are most likely order multiples or
minimums the team set on the board, which live in its shared database and are
not in the published files.

## The rules

- **Reorder point (Smooth):** weekly demand times (lead time plus review
  period), plus 1.645 (95% service) times the combined spread of demand and
  lead time over that horizon.
- **Review period:** 1 week for Smooth A and B, Erratic A and B,
  Intermittent A; 2 weeks for Smooth C, Erratic C, Intermittent B; 4 weeks for
  Intermittent C and Lumpy.
- **Stop-buying level:** 85% of the Charlotte Reorder Playbook days (60, 90,
  75, 45 or 30 by pattern), never below the reorder point. Not rounded, so 90
  days becomes 76.5.
- **Order size:** lead time in weeks held between 3 and 4 (3 and 8 for Smooth C and Erratic C), rounded to a tenth;
  fixed at 3 weeks for Intermittent B and 2 weeks for Intermittent C and Lumpy.
- **Order-up-to level:** reorder point plus order size, capped at the
  stop-buying level, rounded up.
- **Status:** Order now when the position is at or below the reorder point and
  there is something to order; Above stop-buying when the position is over the
  stop-buying level; otherwise OK.
- **Quantity:** order-up-to minus position, raised to the minimum order
  quantity, rounded up to the order multiple.
- **Urgent:** position covers fewer days than the lead time.
- **Position:** on hand plus on order. Allocated and backordered are ignored.

## Inputs from DWStage

`inputs.py` computes weekly demand, its spread and the blended lead time from
DWStage history. Checked with `check_item.py` against Stewart's worked example
(TL20578000, warehouse 27): every figure matches.

## Open questions for Stewart

1. **Answered by his deck (December 10):** non-Smooth reorder points are
   simulated, 600 trials at a service level by pattern. See
   `docs/reorder-formula.md`. `simulated_reorder_point()` implements the
   method; matching his numbers exactly needs his code (random seed) and the
   52-week and receipt history.
2. **Weighted weekly demand, its spread, lead time and the pattern
   classification** are documented in the deck but computed upstream from
   history the artifact does not publish, so they are still inputs here.

## What the allocated and backordered fix would change

Run with `subtract_committed=True`, today's data would move from 310 to 344
items to order now, with 10 more urgent and about $537,000 more in suggested
orders. That is the size of the gap between how the board measures cover on
the Order today tab and the Open orders tab.
