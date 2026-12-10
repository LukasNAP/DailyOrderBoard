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

# Patterns whose order size is fixed rather than taken from lead time.
FIXED_ORDER_WEEKS = {"IntermittentB": 3, "IntermittentC": 2,
                     "LumpyA": 2, "LumpyB": 2, "LumpyC": 2}


def stop_days(cls):
    return PLAYBOOK_DAYS[cls] * STOP_SHARE  # not rounded: 90 days gives 76.5


def review_weeks(cls):
    return REVIEW_WEEKS.get(cls, 1)


def reorder_point(r):
    """Smooth items: demand over lead time plus review, plus 95% safety stock
    covering both demand and lead time variation. Other patterns use a rule we
    have not reproduced, so their published reorder point is returned as is."""
    if not r["cls"].startswith("Smooth"):
        return r["rop"], False
    lead_wk = r["lm"] / 7
    horizon = lead_wk + review_weeks(r["cls"])
    spread = math.sqrt(horizon * r["sdw"] ** 2 + (r["dwk"] * r["ls"] / 7) ** 2)
    return round(r["dwk"] * horizon + SERVICE_Z * spread), True


def order_weeks(r):
    if r["cls"] in FIXED_ORDER_WEEKS:
        return FIXED_ORDER_WEEKS[r["cls"]]
    return round(min(max(r["lm"] / 7, 3), 4), 1)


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
