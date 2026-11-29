"""Summarize the deterministic audit. No automatic stat edits."""
import csv
import sys
from collections import defaultdict
from pathlib import Path

rows=list(csv.DictReader(Path(sys.argv[1]).open()))
assert len(rows)==120
summary=defaultdict(lambda: [0,0,0,0])
for row in rows:
    n,w,l,d=(int(row[k]) for k in ("battles","wins","losses","draws"))
    assert n==w+l+d==12
    key=(row["team"],row["tier"])
    for i,v in enumerate((n,w,l,d)):
        summary[key][i]+=v
assert sum(v[0] for v in summary.values())==1440
print("| Team | Tier | Battles | Wins | Losses | Draws | Win rate |")
print("|---|---|---:|---:|---:|---:|---:|")
for (team,tier),(n,w,l,d) in summary.items():
    print(f"| {team} | {tier} | {n} | {w} | {l} | {d} | {w/n:.1%} |")
