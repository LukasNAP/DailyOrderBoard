"""Read the buyer extract (sql/extract/01_extract_buyer.sql, saved from Management
Studio as comma delimited text) into Python structures."""
import csv
from collections import defaultdict
from datetime import date, timedelta

SECTIONS = ("SelItem", "BalItem", "WkItem", "RcItem", "VrVendor", "OpCompany", "CoItem", "CodeOrderType")


def read_sections(path):
    lines = open(path, encoding="utf-8-sig").read().splitlines()
    out, current = {}, None
    for line in lines:
        first = line.split(",", 1)[0]
        if first in SECTIONS:
            current = first
            out[current] = {"header": next(csv.reader([line])), "rows": []}
            continue
        if current is None:
            continue
        if not line.strip() or line.startswith("(") or line.startswith("Completion time"):
            current = None
            continue
        out[current]["rows"].append(next(csv.reader([line])))
    return {k: [dict(zip(v["header"], r)) for r in v["rows"]] for k, v in out.items()}


def num(x):
    x = (x or "").strip()
    return float(x) if x not in ("", "NULL") else 0.0


def load(path):
    s = read_sections(path)
    items = {r["SelItem"].strip(): r for r in s["SelItem"]}
    balances = {(r["BalItem"].strip(), r["Wh"].strip()): r for r in s["BalItem"]}

    weekly = defaultdict(dict)
    for r in s["WkItem"]:
        weekly[(r["WkItem"].strip(), r["Wh"].strip())][r["WeekStarting"][:10]] = num(r["Units"])

    receipts = defaultdict(list)
    for r in s["RcItem"]:
        receipts[(r["RcItem"].strip(), r["Wh"].strip())].append(
            {"drop_ship": r["DropShip"].strip(), "days": int(num(r["Days"]))})

    vendor_days = defaultdict(list)
    for r in s["VrVendor"]:
        vendor_days[r["VrVendor"].strip()].extend([int(num(r["Days"]))] * int(num(r["Receipts"])))

    open_lines = defaultdict(list)
    for r in s["OpCompany"]:
        open_lines[(r["Item"].strip(), r["Wh"].strip())].append(r)
    return items, balances, weekly, receipts, vendor_days, open_lines


def week_series(by_week, this_monday, n=52):
    """Units for the n complete weeks before this_monday, oldest first, zeros filled in."""
    start = this_monday - timedelta(weeks=n)
    return [by_week.get((start + timedelta(weeks=i)).isoformat(), 0.0) for i in range(n)]
