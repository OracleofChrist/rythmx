"""Edge research for V61: join FEAT lines (market context at entry) to trade results.

Usage: python mt5/tools/feat-edge.py <corelog.csv>:<label> [...]
Prints, per feature bucket and per period: trades, avg net R, profit factor.
Bucket edges come from the FIRST log given (the discovery period) so other periods are judged on the same cut points.
"""
import sys
from collections import defaultdict

NUMERIC_BUCKETS = 3


def load(path):
    rows, feat, go = [], None, None
    for line in open(path, encoding="utf-8", errors="replace"):
        parts = line.rstrip("\n").split(",")
        if len(parts) < 11 or parts[1] != "V61":
            continue
        ev = parts[2]
        if ev == "FEAT":
            feat = dict(kv.split("=") for kv in ",".join(parts[10:]).split(";") if "=" in kv)
            feat["dir"] = parts[3]
        elif ev == "GO_MARKET" and feat is not None:
            go = feat
            feat = None
        elif ev == "BLOCK":
            feat = None
        elif ev == "CLOSED" and go is not None:
            r = float(parts[9])
            rows.append((go, r, parts[0]))
            go = None
    return rows


def stats(rs):
    if not rs:
        return (0, 0.0, 0.0)
    w = sum(r for r in rs if r > 0)
    l = -sum(r for r in rs if r < 0)
    return (len(rs), sum(rs) / len(rs), (w / l if l > 0 else 99.0))


def main():
    sets = []
    for a in sys.argv[1:]:
        path, label = a.rsplit(":", 1)
        sets.append((label, load(path)))
    base = sets[0][1]
    keys = [k for k in base[0][0].keys()] if base else []
    print("period trades avgR PF")
    for label, rows in sets:
        n, avg, pf = stats([r for _, r, _ in rows])
        print(f"  ALL {label:8s} n={n:4d} avgR={avg:+.3f} PF={pf:.2f}")
    for k in keys:
        vals = []
        for f, _, _ in base:
            try:
                vals.append(float(f[k]))
            except (ValueError, KeyError):
                pass
        distinct = sorted(set(vals))
        if not vals:
            # categorical (dir)
            groups = sorted(set(f[k] for f, _, _ in base))
            edges = None
        elif len(distinct) <= 7:
            groups, edges = distinct, None
        else:
            sv = sorted(vals)
            edges = [sv[int(len(sv) * i / NUMERIC_BUCKETS)] for i in range(1, NUMERIC_BUCKETS)]
            groups = list(range(NUMERIC_BUCKETS))
        print(f"\n== {k}" + (f"  cut points {['%.2f' % e for e in edges]}" if edges else ""))
        for g in groups:
            line = f"  {str(g):>6s}"
            for label, rows in sets:
                rs = []
                for f, r, _ in rows:
                    if k not in f:
                        continue
                    if edges is None:
                        try:
                            ok = float(f[k]) == g
                        except ValueError:
                            ok = f[k] == g
                    else:
                        v = float(f[k])
                        b = sum(v >= e for e in edges)
                        ok = b == g
                    if ok:
                        rs.append(r)
                n, avg, pf = stats(rs)
                line += f" | {label} n={n:4d} {avg:+.3f} PF={pf:.2f}"
            print(line)


if __name__ == "__main__":
    main()
