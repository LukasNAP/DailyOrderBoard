"""Compare the rebuilt engine with the board's published rows, field by field."""
import collections
import json
import sys

import engine

rows = json.load(open(sys.argv[1]))
stocked = [r for r in rows if r["rop"] and r["dwk"] > 0
           and r["status"] in ("Order now", "Above stop-buying level", "OK")]

checks = collections.Counter()
misses = collections.defaultdict(list)
for r in stocked:
    rop, computed = engine.reorder_point(r)
    if computed:
        checks["reorder point (Smooth, computed)", abs(rop - r["rop"]) <= 1] += 1
        if abs(rop - r["rop"]) > 1:
            misses["reorder point"].append((r["item"], r["wh"], rop, r["rop"]))
    out = engine.evaluate(r, rop=r["rop"])  # downstream checked on the published reorder point
    for name, mine, theirs, tol in (
        ("order-up-to level", out["target"], r["target"], 1),
        ("status", out["status"], r["status"], 0),
        ("raw quantity", out["raw"], r["raw"], 1),
        ("rounded quantity", out["qty"], r["qty"], 1),
        ("urgent", out["urgent"], r["urgent"], 0),
        ("order size weeks", engine.order_weeks(r), r["qw"], 0.05),
    ):
        ok = mine == theirs if tol == 0 else abs(mine - theirs) <= tol
        checks[name, ok] += 1
        if not ok:
            misses[name].append((r["item"], r["wh"], r["cls"], mine, theirs))

print(f"{len(stocked)} stocked item-warehouse rows checked\n")
for name in dict.fromkeys(k[0] for k in checks):
    good, bad = checks[name, True], checks[name, False]
    print(f"{name:34s} {good:5d} match  {bad:4d} differ  ({good / (good + bad):.1%})")
for name, m in misses.items():
    print(f"\nfirst differences, {name}:")
    for x in m[:5]:
        print("  ", x)

# What the allocated and backordered fix would change.
before = after = 0
changed = []
for r in stocked:
    a = engine.evaluate(r, rop=r["rop"])
    b = engine.evaluate(r, rop=r["rop"], subtract_committed=True)
    before += a["status"] == "Order now"
    after += b["status"] == "Order now"
    if a["status"] != b["status"] or a["qty"] != b["qty"] or a["urgent"] != b["urgent"]:
        changed.append((r, a, b))
print(f"\nWith allocated and backordered taken out of the position:")
print(f"  Order now {before} -> {after}; rows that change {len(changed)}")
print(f"  newly Order now: {sum(1 for r, a, b in changed if b['status'] == 'Order now' and a['status'] != 'Order now')}")
print(f"  newly urgent: {sum(1 for r, a, b in changed if b['urgent'] and not a['urgent'])}")
print(f"  added order value: ${sum((b['qty'] - a['qty']) * r['unit'] for r, a, b in changed):,.0f}")
