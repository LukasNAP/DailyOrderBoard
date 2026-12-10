"""Check the demand and lead time rules against one item's DWStage history.

Usage: python3 engine/check_item.py data/03_results.rpt

The file is the output of sql/discovery/03_dwstage_check_formula.sql saved
from Management Studio as comma delimited text (it holds company data, so it
lives in data/, which is never committed).
"""
import csv
import sys

import inputs

lines = open(sys.argv[1], encoding="utf-8-sig").read().splitlines()


def block(header_start):
    i = next(k for k, l in enumerate(lines) if l.startswith(header_start))
    rows = []
    for l in lines[i + 1:]:
        if not l.strip() or l.startswith("("):
            break
        rows.append(next(csv.reader([l])))
    return rows


units = [float(r[1]) for r in block("WeekStarting")]
receipts = [{"drop_ship": r[4].strip(), "days": int(r[10])} for r in block("PBCONO")]

d, sd, selling = inputs.weekly_demand(units)
days = inputs.receipt_days(receipts)
print(f"weeks {len(units)}, selling weeks {selling}")
print(f"weekly demand {d:.1f} (deck 192.4), spread {sd:.1f} (deck 306.8)")
print(f"item receipts {len(days)} (deck 44), average {sum(days) / len(days):.2f} days (deck 14.0), "
      f"range {min(days)} to {max(days)} (deck 1 to 52)")
