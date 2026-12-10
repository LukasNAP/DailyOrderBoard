"""Weekly demand and lead time from DWStage history.

Both rules reproduce Stewart's deck exactly for TL20578000 at warehouse 27
(December 10, 2026): weighted demand 192.4 and spread 306.8 from 52 weeks
of HSDET; lead time 13.9 days from 44 PHDET receipts blended with the vendor.
"""
import math
import statistics

HALF_LIFE_WEEKS = 26
WEEK_CAP_TIMES_MEDIAN = 5
LEAD_ITEM_WEIGHT_K = 4       # item weight n / (n + 4)
LEAD_DEFAULT_DAYS = 30
LEAD_DEFAULT_SPREAD = 10
LEAD_MIN_RECEIPTS = 3


def recency_weights(n_weeks, half_life=HALF_LIFE_WEEKS):
    """Weights for weeks listed oldest first: the newest is 1, halving every half_life weeks."""
    return [0.5 ** ((n_weeks - 1 - i) / half_life) for i in range(n_weeks)]


def cap_weeks(units):
    """Weeks below zero become zero; weeks above 5 times the median selling week are capped."""
    clean = [max(u, 0) for u in units]
    selling = [u for u in clean if u > 0]
    if not selling:
        return clean, 0
    cap = WEEK_CAP_TIMES_MEDIAN * statistics.median(selling)
    return [min(u, cap) for u in clean], cap


def weekly_demand(units):
    """Weighted average and weighted spread of 52 complete weeks, oldest first.

    units: quantity shipped per Monday-to-Sunday week, grouped by invoice date
    (HSDET.OBQTSH by ZOBIVDT), drop-ship lines left out, zero weeks included.
    Returns (weekly demand, weekly spread, selling weeks).
    """
    capped, _ = cap_weeks(units)
    w = recency_weights(len(capped))
    total = sum(w)
    mean = sum(a * b for a, b in zip(w, capped)) / total
    var = sum(a * (b - mean) ** 2 for a, b in zip(w, capped)) / total
    return mean, math.sqrt(var), sum(1 for u in units if u > 0)


def receipt_days(receipts):
    """Usable lead times in days from PHDET rows.

    Each receipt is a dict with 'days' (order date to last receipt) and
    'drop_ship' (PBDRSH). Drop-ship lines and lines received on or before
    the order date are left out, which is what brings TL20578000/27 from 74
    receipts to the deck's 44. Receipts over 150 days are capped; over a year ignored.
    """
    out = []
    for r in receipts:
        if r["drop_ship"] == "Y" or r["days"] <= 0 or r["days"] > 365:
            continue
        out.append(min(r["days"], 150))
    return out


def lead_time(item_days, vendor_days):
    """Blend the item's own receipts with the vendor's: item weight n / (n + 4).

    The spread includes how far the item and vendor averages differ.
    Returns (average days, spread days).
    """
    n = len(item_days)
    if n + len(vendor_days) < LEAD_MIN_RECEIPTS:
        return LEAD_DEFAULT_DAYS, LEAD_DEFAULT_SPREAD
    if not vendor_days:
        vendor_days = item_days
    if n == 0:
        return statistics.mean(vendor_days), statistics.pstdev(vendor_days)
    wi = n / (n + LEAD_ITEM_WEIGHT_K)
    mi, mv = statistics.mean(item_days), statistics.mean(vendor_days)
    vi, vv = statistics.pvariance(item_days), statistics.pvariance(vendor_days)
    mean = wi * mi + (1 - wi) * mv
    # Mixture variance: each source's spread plus how far its average sits from the blend.
    var = wi * (vi + (mi - mean) ** 2) + (1 - wi) * (vv + (mv - mean) ** 2)
    return mean, math.sqrt(var)
