"""How far did trades go? For each leave-open run: share of trades that reached each R level before the stop,
and what a fixed target at that level would have averaged (simple: reached -> +R, else the trade's actual result
capped at the stop; costs not re-applied). Usage: python mt5/tools/rr-reach.py mt5/results/corelog_core_*OPEN*.csv"""
import csv, re, sys, glob
LEVELS = [0.5, 1, 1.5, 2, 2.5, 3, 4, 5]
files = [f for a in sys.argv[1:] for f in glob.glob(a)]
print("run,trades," + ",".join(f"reach_{l}R_pct" for l in LEVELS) + ",best_fixed_R,best_fixed_avgR,open_avgR")
for f in sorted(files):
    rows = []
    with open(f, encoding="latin-1", newline="") as h:
        for r in csv.DictReader(h):
            if r.get("event") != "CLOSED": continue
            m = re.search(r"mfe=(-?[\d.]+)", r.get("reason", ""))
            if m: rows.append((float(m.group(1)), float(r["result_R"])))
    n = len(rows)
    if n == 0: print(f"{f},0"); continue
    pct = [100 * sum(1 for mfe, _ in rows if mfe >= l) / n for l in LEVELS]
    ev = {l: sum((l if mfe >= l else max(res, -1.0)) for mfe, res in rows) / n for l in LEVELS}
    best = max(ev, key=ev.get)
    name = re.sub(r".*corelog_core_|\.csv$", "", f)
    print(f"{name},{n}," + ",".join(f"{p:.0f}" for p in pct) + f",{best},{ev[best]:.3f},{sum(r for _, r in rows)/n:.3f}")
