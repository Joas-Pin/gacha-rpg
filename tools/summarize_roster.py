import csv
import sys
from collections import defaultdict
with open(sys.argv[1],newline="") as f:
    rows=list(csv.DictReader(f))
assert len(rows)==11880
assert len({r["composition"] for r in rows})==495
assert len({(r["composition"],r["stage"],r["tier"]) for r in rows})==11880
stages=defaultdict(lambda:[0,0,0])
for row in rows:
    v=[int(row[k]) for k in ("wins","losses","draws")]
    assert sum(v)==3 and min(v)>=0
    key=(int(row["stage"]),int(row["tier"]))
    for i,n in enumerate(v):
        stages[key][i]+=n
assert sum(sum(v) for v in stages.values())==35640
print("| Stage | Tier | Wins | Losses | Draws | Win rate |")
print("|---|---|---:|---:|---:|---:|")
for (stage,tier),(w,l,d) in sorted(stages.items()):
    print(f"| {stage} | {tier} | {w} | {l} | {d} | {w/(w+l+d):.1%} |")
print()
for tier in (0,1):
    w,l,d=(sum(v[i] for k,v in stages.items() if k[1]==tier) for i in range(3))
    print(f"Tier {tier}: {w} wins, {l} losses, {d} draws ({w/(w+l+d):.1%}).")
# A diagnostic report, not an automatic claim of balanced gameplay.
