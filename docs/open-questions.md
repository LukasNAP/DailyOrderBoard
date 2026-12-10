# Open questions

## For Stewart (emailed December 10, 2026)

He replied the same day: nobody uses the board yet (December 9 orders were the
old way of buying), the code is on his laptop, and he will look at points 1 and
2. His deck (`docs/reorder-formula.md`) answers 3 and shows that 1 (allocated
not subtracted) and 2 (small top-up orders from the 85% limit) are deliberate,
backed by his back-test. Still open: whether to revisit 1 and 2, and getting
the code (asked to email a zip without passwords). The nightly job runs only on
his laptop, which is a single point of failure.


1. Allocated and backordered quantities are not subtracted from the position.
   On December 10 data, subtracting them moves Order now from 310 to 344 items,
   adds 10 urgent items and about $537,000 in suggested orders.
2. The order size rarely applies: in 243 of 307 suggestions the reorder point
   is already above the stop-buying level, so orders only top up to the
   reorder point.
3. Non-Smooth reorder points follow neither the 95% formula nor a simple
   percentile. Is the spread intentional, and how are they calculated?
4. Of 92 lines placed on December 9, 63 were Order now items, only 8 at the
   suggested quantity, and 10 were items the board said to hold.
5. The entry file's need-by date (board date plus lead time) has no way into
   A+ through irest today.
6. Where does the nightly job run, and can we have its code and queries?

## For Lynn (drafted December 10, 2026)

1. A key for the board: purchase orders only, buyers' companies, no finance
   authority.
2. Minimum order quantity (`IBMNOQ`) and order multiple in the item warehouse
   change. About 600 proposed updates are waiting.
3. A line due date on purchase order create.
4. Close or cancel a single purchase order line.
5. How many purchase order creates per day irest can take.
6. Reading a line fresh through irest before changing it.
