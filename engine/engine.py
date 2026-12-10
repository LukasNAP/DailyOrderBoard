"""Daily Order Board reorder engine, rebuilt from the published output.

Reverse-engineered from Stewart Whitmire's Daily Order Board data (rows.json).
Inputs per item and warehouse: weighted weekly demand (dwk), weekly demand
standard deviation (sdw), lead time mean and standard deviation in days
(lm, ls), pattern class (cls), order increment (inc), minimum order quantity
(minoq), on hand (oh), on order (onpo), allocated (alloc), backordered (bo).

What is confirmed and what is not is listed in README.md.
"""
import math

# Review period in weeks, by pattern and rank.
REVIEW_WEEKS = {
    "SmoothA": 1, "SmoothB": 1, "SmoothC": 2,
    "ErraticA": 1, "ErraticB": 1, "ErraticC": 2,
    "IntermittentA": 1, "IntermittentB": 2, "IntermittentC": 4,
    "LumpyA": 4, "LumpyB": 4, "LumpyC": 4,
}

# Charlotte Reorder Playbook stop-buying days; the board uses 85% of each.
PLAYBOOK_DAYS = {
    "SmoothA": 60, "SmoothB": 60, "IntermittentB": 60,
    "SmoothC": 90, "ErraticA": 90, "ErraticB": 90, "IntermittentA": 90,
    "ErraticC": 75,
    "IntermittentC": 45, "LumpyA": 45,
    "LumpyB": 30,
}
STOP_SHARE = 0.85

SERVICE_Z = 1.645  # 95% service level, confirmed for Smooth items

# Service level by pattern (Stewart's deck, slide 8). Smooth uses the formula;
# the rest use the simulation in simulated_reorder_point().
SERVICE_LEVEL = {
    "SmoothA": 0.95, "SmoothB": 0.95, "SmoothC": 0.95,
    "ErraticA": 0.95, "ErraticB": 0.95, "ErraticC": 0.95,
    "IntermittentA": 0.95, "IntermittentB": 0.90, "IntermittentC": 0.80,
    "LumpyA": 0.85, "LumpyB": 0.80,
}

# Order weeks are lead time in weeks held inside this range (slide 8).
ORDER_WEEKS_RANGE = {"SmoothC": (3, 8), "ErraticC": (3, 8)}  # everything else (3, 4)
SIMULATION_TRIALS = 600
WEEK_CAP_TIMES_MEDIAN = 5

# Patterns whose order size is fixed rather than taken from lead time.
FIXED_ORDER_WEEKS = {"IntermittentB": 3, "IntermittentC": 2,
                     "LumpyA": 2, "LumpyB": 2, "LumpyC": 2}


def stop_days(cls):
    return PLAYBOOK_DAYS[cls] * STOP_SHARE  # not rounded: 90 days gives 76.5


def review_weeks(cls):
    return REVIEW_WEEKS.get(cls, 1)


def reorder_point(r):
    """Smooth items: demand over lead time plus review, plus 95% safety stock
    covering both demand and lead time variation (slide 6). Other patterns are
    simulated (simulated_reorder_point), which needs 52 weeks of history and
    the receipt times that the board does not publish, so their published
    reorder point is returned as is."""
    if not r["cls"].startswith("Smooth"):
        return r["rop"], False
    lead_wk = r["lm"] / 7
    horizon = lead_wk + review_weeks(r["cls"])
    spread = math.sqrt(horizon * r["sdw"] ** 2 + (r["dwk"] * r["ls"] / 7) ** 2)
    return round(r["dwk"] * horizon + SERVICE_Z * spread), True


def simulated_reorder_point(weekly_units, week_weights, lead_days, lead_weights,
                            pattern, item, warehouse):
    """Reorder point for Erratic, Intermittent and Lumpy items (slide 7).

    weekly_units: last 52 weeks of shipped units, oldest first.
    week_weights: recency weights for those weeks (halving every 26 weeks).
    lead_days, lead_weights: real receipt times and their weights
        (item receipts weighted n / (n + 4) against the vendor's).

    Each trial draws a lead time, rounds it to whole weeks, adds the review
    weeks, draws that many weeks of demand (recent weeks more often, capped
    at 5 times the median selling week) and adds them up. The reorder point
    is the total at the pattern's service level, for example the 570th of
    600 at 95%. The draw is seeded from the item and warehouse so the same
    data gives the same answer every day.

    Not yet validated: the board does not publish 52 weeks of history or the
    receipt times, and Stewart's random number generator and seed will differ,
    so results will be close but not identical until we have his code.
    """
    import hashlib
    import random
    selling = sorted(w for w in weekly_units if w > 0)
    cap = WEEK_CAP_TIMES_MEDIAN * selling[len(selling) // 2] if selling else 0
    capped = [min(max(w, 0), cap) for w in weekly_units]
    seed = int(hashlib.sha256(f"{item}|{warehouse}".encode()).hexdigest()[:16], 16)
    rng = random.Random(seed)
    review = review_weeks(pattern)
    totals = []
    for _ in range(SIMULATION_TRIALS):
        lead = rng.choices(lead_days, weights=lead_weights)[0]
        weeks = max(1, round(lead / 7)) + review
        totals.append(sum(rng.choices(capped, weights=week_weights, k=weeks)))
    totals.sort()
    index = math.ceil(SERVICE_LEVEL[pattern] * SIMULATION_TRIALS) - 1
    return totals[index]


def order_weeks(r):
    if r["cls"] in FIXED_ORDER_WEEKS:
        return FIXED_ORDER_WEEKS[r["cls"]]
    low, high = ORDER_WEEKS_RANGE.get(r["cls"], (3, 4))
    return round(min(max(r["lm"] / 7, low), high), 1)


def evaluate(r, rop=None, subtract_committed=False):
    """Status, quantity and urgency for one row.

    subtract_committed=False reproduces the board as published (position is
    on hand plus on order). True applies the fix: allocated and backordered
    quantities are already promised, so they are taken out of the position.
    """
    if rop is None:
        rop, _ = reorder_point(r)
    dwk = r["dwk"]
    stop_level = max(rop, stop_days(r["cls"]) * dwk / 7)
    target = math.ceil(min(rop + order_weeks(r) * dwk, stop_level) - 1e-9)
    position = r["oh"] + r["onpo"]
    if subtract_committed:
        position -= r["alloc"] + r["bo"]

    if position <= rop and target > position:
        status = "Order now"  # at or below the reorder point, with something to order
    elif position > stop_level:
        status = "Above stop-buying level"
    else:
        status = "OK"

    raw = max(target - position, 0) if status == "Order now" else 0
    qty = raw
    if qty > 0:
        if r["minoq"] > 0 and qty < r["minoq"]:
            qty = r["minoq"]
        inc = r["inc"] or 1
        if inc > 1:
            qty = math.ceil(qty / inc - 1e-9) * inc
    cover_days = position / dwk * 7 if dwk > 0 else None
    urgent = status == "Order now" and cover_days is not None and cover_days < r["lead"]
    return {
        "rop": rop, "stop_level": stop_level, "target": target,
        "position": position, "status": status, "raw": raw, "qty": qty,
        "urgent": urgent,
    }
